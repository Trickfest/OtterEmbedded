import ChessCore

/// One complete, immutable inference frame. All replay state is local to the request.
struct EncodedPosition {
    struct LegalMove {
        let uci: String
        let index: Int
    }

    let board: [UInt16]
    let history: [Int64]
    let mask: [UInt8]
    let legal: [LegalMove]
    let active: Int64
    let opponent: Int64
    let timeControl: Int64
    let clock: [UInt16]

    init(_ request: OtterRequest) throws {
        guard let initial = try? FENSerializer().validatedPosition(from: request.initialFEN) else {
            throw OtterError.invalidPosition
        }
        let vocab = try Vocabulary.bundled.get()
        let game = Game(position: initial)
        let start = max(request.moves.count - 20, 0)
        var ids: [Int64] = []
        for (ply, uci) in request.moves.enumerated() {
            try Task.checkCancellation()
            let mover = game.position.state.turn
            guard game.outcome == nil, let move = try? Move(string: uci),
                  game.legalMoves.contains(move) else {
                throw OtterError.illegalMove(ply: ply + 1, uci: uci)
            }
            if request.useHistory && ply >= start {
                ids.append(Int64(try vocab.index(of: move, for: mover)) + 1)
            }
            game.apply(move: move)
        }

        guard game.outcome == nil else { throw OtterError.gameOver }
        let position = game.position
        legal = try game.legalMoves.map { move in
            LegalMove(uci: move.description, index: try vocab.index(of: move, for: position.state.turn))
        }
        board = Self.planes(position)
        history = Array(repeating: 0, count: 20 - ids.count) + ids
        mask = history.map { $0 == 0 ? 0 : 1 }
        active = Int64(request.activeRating.rawValue)
        opponent = Int64(request.opponentRating.rawValue)
        timeControl = request.clock.bucket
        clock = [Float16(request.clock.fraction).bitPattern, 0]
    }

    private static func planes(_ position: Position) -> [UInt16] {
        let mover = position.state.turn
        let one = Float16(1).bitPattern
        var planes = [UInt16](repeating: 0, count: 18 * 64)
        // Row zero is the far rank, file zero is always the a-file.
        func offset(_ square: Square) -> Int {
            (mover == .white ? 7 - square.rank : square.rank) * 8 + square.file
        }
        for (square, piece) in position.board.enumeratedPieces() {
            let kind: Int = switch piece.kind {
            case .pawn: 0
            case .knight: 1
            case .bishop: 2
            case .rook: 3
            case .queen: 4
            case .king: 5
            }
            let channel = (piece.color == mover ? 0 : 6) + kind
            planes[channel * 64 + offset(square)] = one
        }

        func fill(_ channel: Int) {
            for i in 0..<64 { planes[channel * 64 + i] = one }
        }
        for right in position.state.castlingRights {
            let base = right.color == mover ? 12 : 14
            fill(right.kind == .king ? base : base + 1)
        }
        // A FEN target alone isn't enough: a pinned capturing pawn doesn't count.
        if let ep = GameRepetitionKey(position: position).enPassant {
            planes[16 * 64 + offset(ep)] = one
        }
        if mover == .white { fill(17) }
        return planes
    }
}
