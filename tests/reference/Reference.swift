@testable import SeatCore

/// Slow oracle. Scan each cabin afresh and use only the seat order and the
/// two environmental inputs. Do not reuse production neighbor masks, reason
/// codes, score accumulation, goal detection or projection.
struct Reference {
    let values: [UInt16]
    let score: Int
    let happy: Bool

    init(_ state: State) {
        let layout = state.occupants
        let board = [Array(layout[0..<5]), Array(layout[5..<10])]
        var ratings = Array(repeating: UInt16(0), count: animals.count)
        var seated = 0
        var content = 0
        var needsMet = true
        for (row, bench) in board.enumerated() {
            for (column, seat) in bench.enumerated() {
                guard let who = seat else { continue }
                seated += 1
                let neighbors = bench.enumerated().compactMap { index, rider in
                    abs(index - column) == 1 ? rider : nil
                }
                let satisfied: Bool
                switch who {
                case .cat:
                    let atStop = !layout.contains(.dog) || !layout.contains(.skunk)
                    let window =
                        [0, 4].contains(column) && (atStop || state.sun == nil || column == state.sun)
                    let view = row == 0 || board[0][column] != .dog
                    let freshAir = !neighbors.contains(.skunk)
                    let parts = [window, window, view, freshAir].filter { $0 }.count
                    ratings[who.rawValue] = UInt16(parts * 65_535 / 4)
                    if !window { needsMet = false }
                    if parts == 4 { content += 1 }
                    continue
                case .owl:
                    let chatter = bench.enumerated().contains { index, occupant in
                        occupant == .parrot && abs(index - column) <= 2
                    }
                    satisfied = state.noisyRow != row && !chatter
                case .bunny: satisfied = neighbors.isEmpty
                case .duckling: satisfied = neighbors.contains(.parentDuck)
                case .parentDuck: satisfied = neighbors.contains(.duckling)
                case .parrot, .skunk, .dog: satisfied = !neighbors.isEmpty
                }
                if satisfied {
                    ratings[who.rawValue] = .max
                    content += 1
                } else if [.owl, .bunny, .duckling, .parentDuck].contains(who) {
                    needsMet = false
                }
            }
        }
        values = ratings
        score = ratings.reduce(0) { $0 + Int($1) }
        happy = needsMet && content * 5 >= seated * 4
    }
}
