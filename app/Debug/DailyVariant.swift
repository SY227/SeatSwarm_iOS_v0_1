#if targetEnvironment(simulator)
    import UIKit

    extension RideController {
        /// Exercise the same constructor, bundled templates and solver as the archive.
        /// No flags are injected here. The target chooses its own compiled model.
        func qaDailyVariant() -> String {
            do {
                let calendar = try DailySeat()
                var groups = [DailyFamily: Int]()
                var pars = Set<Int>()
                var seen = Set<UInt64>()
                for date in 0..<30 {
                    let puzzle = try calendar.generate(date: date)
                    let par = puzzle.stage.lanterns.moves
                    precondition(puzzle.family == DailySeat.family(date: date))
                    precondition(puzzle.solution.count == par)
                    precondition(puzzle.stage.events.allSatisfy { !$0.change.isTransit })
                    precondition(seen.insert(puzzle.stage.fingerprint).inserted)
                    groups[puzzle.family, default: 0] += 1
                    pars.insert(par)
                }
                precondition(groups.count >= 4 && pars == Set(6...12))
                precondition(groups.values.allSatisfy { $0 <= 10 })
                let counts = groups.keys.sorted { $0.rawValue < $1.rawValue }.map { family in
                    family.rawValue + "=" + String(groups[family, default: 0])
                }
                return "S-H \(DailySeat.defaultModel) 30/30 dates · \(groups.count) families · 7 pars · "
                    + counts.joined(separator: " ")
            } catch {
                preconditionFailure("S-H failed to produce a legal daily puzzle: \(error)")
            }
        }
    }
#endif
