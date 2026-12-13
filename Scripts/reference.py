"""Generate portable numeric test cases with Otter's published Python encoder and both networks.

This developer tool is not part of the package target. Run from the package root with
the pinned dependencies in reference-requirements.txt and both verified weight files.
"""
import argparse
import hashlib
import json
from pathlib import Path

import fastchess
import numpy as np
import onnxruntime as ort
import torch
from otter_chess.api import (
    OtterModel, canonicalize_move, elo_to_bucket, encode_history, get_legal_move_mask,
    time_control_to_bucket,
)

FP16 = Path("Resources/Models/model_fp16.onnx")
FP32 = Path(".build/reference/model.safetensors")
FIXTURE = Path("Tests/OtterEmbeddedTests/Fixtures/Reference.json")
INITIAL = fastchess.Board().fen()
CASTLES = "r3k2r/8/8/8/8/8/8/R3K2R"
SPANISH = (
    "e2e4 e7e5 g1f3 b8c6 f1b5 a7a6 b5a4 g8f6 e1g1 f8e7 f1e1 b7b5 "
    "a4b3 d7d6 c2c3 e8g8 h2h3 c6b8 d2d4 b8d7 b1d2 c8b7 b3c2"
)


def case(name, moves="", fen=INITIAL, active=1600, opponent=1600, tc="600+0", fraction=0.5):
    return dict(name=name, fen=fen, moves=moves.split(), active=active,
                opponent=opponent, tc=tc, fraction=fraction)


CASES = [
    case("start"),
    case("black", "e2e4"),
    case("earlier-black", "e2e4 c7c5 g1f3", active=1050, opponent=2120, tc="60+0", fraction=0.75),
    case("white-castles", fen=f"{CASTLES} w KQkq - 0 10"),
    case("black-castles", fen=f"{CASTLES} b KQkq - 0 10"),
    case("black-first", "e8c8 e1g1", f"{CASTLES} b Kq - 0 10"),
    case("asymmetric-rights", fen=f"{CASTLES} b Kq - 0 10"),
    case("white-ep", "e2e4 a7a6 e4e5 d7d5"),
    case("black-ep", fen="4k3/8/8/8/3Pp3/8/8/4K3 b - d3 0 12"),
    case("pinned-ep", fen="k3r3/8/8/3pP3/8/8/8/4K3 w - d6 0 12"),
    case("white-promotion", fen="1r2k3/P7/8/8/8/8/8/4K3 w - - 0 32"),
    case("black-promotion", fen="4k3/8/8/8/8/8/p7/1R2K3 b - - 0 32"),
    case("underpromotion-history", "a2b1n", "4k3/8/8/8/8/7P/p7/1R2K3 b - - 0 32"),
    case("forced", fen="8/8/8/8/8/3k4/8/4K2r w - - 1 50"),
    case("history-overflow", SPANISH, active=1999, opponent=1199, tc="1800+0", fraction=1),
    case("history-exact", " ".join(SPANISH.split()[:20]), tc="180+2", fraction=0.125),
    case("check", "e2e4 d7d5 f1b5", active=2000, opponent=800, tc="30+0", fraction=0),
]
CASES.extend(case(f"band-{i}", "d2d4 g8f6 c2c4", active=1000+i*100, opponent=2000-i*100)
             for i in range(11))


def reference(row, model, session):
    board = fastchess.Board(row["fen"])
    canonical = []
    for uci in row["moves"]:
        assert uci in board.legal_moves_uci(), (row["name"], uci)
        canonical.append(canonicalize_move(uci, board.turn))
        board.push_uci(uci)

    # Use the mover at each ply, even when the supplied initial FEN starts with Black.
    ids, mask = encode_history(canonical, model.history_to_id, 20)
    planes = board.to_tensor(canonical=True)
    feeds = {
        "board": planes[None].astype(np.float16),
        "history_ids": ids[None].numpy(),
        "history_mask": mask[None].numpy(),
        "active_elo": np.array([elo_to_bucket(row["active"])], dtype=np.int64),
        "opponent_elo": np.array([elo_to_bucket(row["opponent"])], dtype=np.int64),
        "tc": np.array([time_control_to_bucket(row["tc"])], dtype=np.int64),
        "clock": np.array([[row["fraction"], 0]], dtype=np.float16),
    }
    logits16 = session.run(["policy_logits"], feeds)[0][0]
    tensors = [torch.from_numpy(v.astype(np.float32) if v.dtype == np.float16 else v)
               for v in feeds.values()]
    with torch.inference_mode():
        logits32 = model.model(*tensors)[0][0]
    legal = get_legal_move_mask(board, model.policy_to_id)
    pairs = sorted((u, model.policy_to_id[canonicalize_move(u, board.turn)])
                   for u in board.legal_moves_uci())
    assert len(pairs) == int(legal.sum()) > 0

    def probabilities(logits):
        scores = torch.as_tensor(logits).double().masked_fill(~legal, -torch.inf)
        weights = torch.softmax(scores, dim=-1)
        return [round(float(weights[index]), 10) for _, index in pairs]

    return dict(**row, nonzero=np.flatnonzero(planes).tolist(), history=ids.tolist(),
                legal=[move for move, _ in pairs], indices=[index for _, index in pairs],
                fp16=probabilities(logits16), fp32=probabilities(logits32))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--write", action="store_true", help="Regenerate the tracked test data")
    args = parser.parse_args()
    for path, digest in (
        (FP16, "d9067fafb23f13f12eb92683ca412eda6e6b8ea3b09f3fb9b504404871014536"),
        (FP32, "53dc65068c88e298de5abe3dfd93141ea1e3bf795961a686f239b5574804757d"),
    ):
        if hashlib.sha256(path.read_bytes()).hexdigest() != digest:
            raise ValueError(f"Wrong model digest: {path}")

    torch.set_num_threads(1)
    model = OtterModel(checkpoint_path=str(FP32))
    moves = Path("Sources/OtterEmbedded/Resources/Policy.txt").read_text().splitlines()
    assert model.policy_to_id == {m: i for i, m in enumerate(moves)}
    assert model.history_to_id == {"PAD": 0, **{m: i+1 for i, m in enumerate(moves)}}
    options = ort.SessionOptions()
    options.graph_optimization_level = ort.GraphOptimizationLevel.ORT_ENABLE_BASIC
    options.intra_op_num_threads = 2
    session = ort.InferenceSession(str(FP16), options, providers=["CPUExecutionProvider"])
    rows = [reference(row, model, session) for row in CASES]
    if args.write:
        FIXTURE.write_text("[\n" + ",\n".join(json.dumps(r, separators=(",", ":")) for r in rows) + "\n]\n")
    saved = json.loads(FIXTURE.read_text())
    assert len(rows) == len(saved)
    for actual, expected in zip(rows, saved):
        for key, value in actual.items():
            if key in {"fp16", "fp32"}:
                np.testing.assert_allclose(value, expected[key], rtol=0, atol=0.0005)
            else:
                assert value == expected[key], (actual["name"], key)
    error = max(abs(a-b) for r in rows for a, b in zip(r["fp16"], r["fp32"]))
    top = sum(np.argmax(r["fp16"]) == np.argmax(r["fp32"]) for r in rows)
    print(f"{len(rows)} positions; {sum(len(r['legal']) for r in rows)} legal moves; "
          f"FP16 vs PyTorch: max |Δp| {error:.7f}; top matches {top}/{len(rows)}")


if __name__ == "__main__":
    main()
