import ChessCore
import Darwin
import Foundation
import OtterEmbedded

private let helpText = """
Usage: otter-smoke [--model PATH] [--fen FEN] [--active ELO] [--opponent ELO]
                   [--temperature NUMBER] [--seed NUMBER] [UCI_MOVES ...]
       otter-smoke --soak GAMES [--plies LIMIT] [--seed NUMBER] [--model PATH]
Defaults: bundled FP16 model, standard chess, ratings 1600, temperature 1.
Use --model PATH to verify and run an explicit local copy of the same network.
Soak: starts from the standard board, cycles rating bands and temperatures,
checks every returned move against ChessCore, and unloads after each game.
"""

private enum Failure: LocalizedError {
    case usage
    case invalidPolicy

    var errorDescription: String? {
        switch self {
        case .usage: helpText
        case .invalidPolicy: "Legal move or probability check failed"
        }
    }
}

private struct Options {
    var model: String?
    var fen = Position.standardStartingFEN
    var moves: [String] = []
    var active = 1600
    var opponent: Int?
    var temperature = 1.0
    var seed: UInt64?
    var games: Int?
    var limit = 160

    init() throws {
        var args = CommandLine.arguments.dropFirst().makeIterator()
        func value<T: LosslessStringConvertible>() throws -> T {
            guard let text = args.next(), let result = T(text) else { throw Failure.usage }
            return result
        }
        var singleOnly = false
        var soakOnly = false
        while let arg = args.next() {
            switch arg {
            case "--model": model = try value() as String
            case "--fen": fen = try value(); singleOnly = true
            case "--active": active = try value(); singleOnly = true
            case "--opponent": opponent = try value() as Int; singleOnly = true
            case "--temperature": temperature = try value(); singleOnly = true
            case "--seed": seed = try value()
            case "--soak":
                let count: Int = try value()
                guard count > 0 else { throw Failure.usage }
                games = count
            case "--plies": limit = try value(); soakOnly = true
            case "--help", "-h": print(helpText); exit(0)
            default:
                guard !arg.hasPrefix("-") else { throw Failure.usage }
                moves.append(arg)
                singleOnly = true
            }
        }
        if limit <= 0 || (games != nil ? singleOnly : soakOnly) { throw Failure.usage }
    }
}

private func milliseconds(since start: ContinuousClock.Instant) -> Double {
    let parts = start.duration(to: .now).components
    return Double(parts.seconds) * 1000 + Double(parts.attoseconds) * 1e-15
}

private func memoryMiB() -> Double {
    var info = mach_task_basic_info()
    var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: info) / MemoryLayout<integer_t>.size)
    let capacity = Int(count)
    let result = withUnsafeMutablePointer(to: &info) {
        $0.withMemoryRebound(to: integer_t.self, capacity: capacity) {
            task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
        }
    }
    return result == KERN_SUCCESS ? Double(info.resident_size) / 1_048_576 : .nan
}

private func showPrediction(_ engine: OtterEngine, options: Options) async throws {
    let request = OtterRequest(
        initialFEN: options.fen, moves: options.moves,
        activeRating: .init(elo: options.active), opponentRating: options.opponent.map(OtterRating.init(elo:))
    )
    let prediction = try await engine.predict(request)
    let policy = try prediction.distribution(temperature: options.temperature)
    for move in policy.prefix(5) {
        print(move.uci, String(format: "%.6f", move.probability))
    }
    let sampled = try prediction.sample(temperature: options.temperature, seed: options.seed)
    print("Sample:", sampled.uci)
}

@MainActor
private func soak(_ engine: OtterEngine, count: Int, options: Options) async throws {
    var times = [Double]()
    var loads = [Double]()
    var maxRSS = memoryMiB()
    print(String(format: "Baseline RSS %.1f MiB", maxRSS))
    for number in 0..<count {
        let start = ContinuousClock.now
        try await engine.prepare()
        loads.append(milliseconds(since: start))
        let game = Game()
        var history: [String] = []
        let bands = OtterRating.allCases
        let white = bands[number % bands.count]
        let black = bands[bands.count - 1 - number % bands.count]
        let temperature = [0.8, 1.0, 1.2][number % 3]
        while game.outcome == nil && history.count < options.limit {
            let whitePlays = game.position.state.turn == .white
            let request = OtterRequest(moves: history, activeRating: whitePlays ? white : black,
                                       opponentRating: whitePlays ? black : white)
            let before = ContinuousClock.now
            let prediction = try await engine.predict(request)
            let elapsed = milliseconds(since: before)
            times.append(elapsed)
            maxRSS = max(maxRSS, memoryMiB())
            let legal = Set(game.legalMoves.map(\.description))
            guard prediction.moves.count == legal.count, Set(prediction.moves.map(\.uci)) == legal,
                  abs(prediction.moves.reduce(0) { $0 + $1.probability } - 1) < 1e-10 else {
                throw Failure.invalidPolicy
            }
            let seed = (options.seed ?? 42) &+ UInt64(times.count)
            let move = try prediction.sample(temperature: temperature, seed: seed)
            try game.applyLegal(move: move.uci)
            history.append(move.uci)
        }
        await engine.unload()
        let status = game.outcome.map { String(describing: $0) } ?? "ply limit"
        print("Game \(number + 1): \(history.count) plies; \(status);",
              String(format: "RSS after unload %.1f MiB", memoryMiB()))
    }

    print(String(format: "%d predictions; first load %.1f ms; mean load %.1f ms; first prediction %.1f ms;",
                 times.count, loads[0], loads.reduce(0, +) / Double(loads.count), times[0]),
          String(format: "mean %.2f ms; worst %.2f ms; sampled max RSS %.1f MiB",
                 times.reduce(0, +) / Double(times.count), times.max() ?? 0, maxRSS))
}

do {
    let options = try Options()
    let engine = options.model.map { OtterEngine(modelURL: URL(fileURLWithPath: $0)) } ?? OtterEngine()
    if let count = options.games {
        try await soak(engine, count: count, options: options)
    } else {
        try await showPrediction(engine, options: options)
    }
    await engine.unload()
} catch {
    FileHandle.standardError.write(Data("otter-smoke: \(error.localizedDescription)\n".utf8))
    exit(1)
}
