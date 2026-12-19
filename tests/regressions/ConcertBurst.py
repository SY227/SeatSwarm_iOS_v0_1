"""Exercise the production burst with a recording SpriteKit substitute."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[2]
source = (root / 'app/Render/Gameplay/Cabin.swift').read_text()
motion = source[source.index('    private let dustMotion'):source.index('    private struct Spark')]
burst = source[source.index('    func burst('):source.index('    func draw(')]
assert 'for _ in 0..<42 {' in source

probe = """
import Foundation
enum Art { case star, heart, coral, gold, cream }
final class SKAction {
    enum Timing { case linear, easeOut }
    enum Kind {
        case move(CGFloat, CGFloat, Double), scale(CGFloat, Double), fade(Double)
        case sequence([SKAction]), group([SKAction])
    }
    static var made = 0
    let kind: Kind
    var timingMode: Timing = .linear
    init(_ kind: Kind) { self.kind = kind; Self.made += 1 }
    static func moveBy(x: CGFloat, y: CGFloat, duration: Double) -> SKAction { SKAction(.move(x, y, duration)) }
    static func scale(to: CGFloat, duration: Double) -> SKAction { SKAction(.scale(to, duration)) }
    static func fadeOut(withDuration: Double) -> SKAction { SKAction(.fade(withDuration)) }
    static func group(_ parts: [SKAction]) -> SKAction { SKAction(.group(parts)) }
    static func sequence(_ parts: [SKAction]) -> SKAction { SKAction(.sequence(parts)) }
}
final class Fleck {
    var texture: Art?, color: Art?, size = CGSize.zero, position = CGPoint.zero
    var alpha: CGFloat = 0, scale: CGFloat = 0
    var action: SKAction?
    var cleared = 0, runs = 0
    func removeAllActions() { action = nil; cleared += 1 }
    func setScale(_ s: CGFloat) { scale = s }
    func run(_ next: SKAction) { precondition(action == nil); action = next; runs += 1 }
}
final class Cabin {
    let flecks = (0..<42).map { _ in Fleck() }
    var sparks = [Int?](repeating: 1, count: 42)
    var nextFleck = 39
""" + motion + burst + """
}
let cabin = Cabin()
let warm = SKAction.made
var cursor = 39
var seen = [Int: SKAction]()
for celebrate in [true, false, false, true, true, false] {
    let origin = CGPoint(x: cursor * 3, y: -cursor)
    let count = celebrate ? 14 : 7
    cabin.burst(at: origin, celebrate: celebrate)
    guard SKAction.made == warm else {
        print("FAIL constructed", SKAction.made - warm, "actions during burst")
        exit(1)
    }
    for n in 0..<count {
        let node = cabin.flecks[cursor]
        let heart = celebrate && n % 3 == 0
        precondition(cabin.sparks[cursor] == nil && node.runs == node.cleared)
        precondition(node.position == origin && node.alpha == 1 && node.scale == 0.2)
        precondition(node.texture == (heart ? .heart : .star))
        precondition(node.color == (heart ? .coral : (n % 2 == 0 ? .cream : .gold)))
        precondition(node.size == CGSize(width: heart ? 44 : 28, height: heart ? 40 : 28))
        let action = node.action!
        let key = count + n
        if let prior = seen[key] { precondition(prior === action) }
        seen[key] = action
        guard case let .sequence(outer) = action.kind, outer.count == 1,
              case let .group(parts) = outer[0].kind, parts.count == 2,
              case let .move(x, y, duration) = parts[0].kind,
              case let .sequence(fade) = parts[1].kind, fade.count == 2,
              case .scale(1, 0.18) = fade[0].kind, case .fade(0.67) = fade[1].kind
        else { fatalError("Burst action graph changed") }
        let angle = CGFloat(n) * 2.4, radius: CGFloat = celebrate ? 249 : 118
        precondition(x == cos(angle) * radius && y == sin(angle) * radius * 0.72 + 85)
        precondition(duration == 0.85 && parts[0].timingMode == .easeOut)
        precondition(([action, outer[0], parts[1]] + fade).allSatisfy { $0.timingMode == .linear })
        cursor = (cursor + 1) % 42
    }
    precondition(cabin.nextFleck == cursor)
}
precondition(seen.count == 21 && cabin.flecks.map { $0.runs }.reduce(0, +) == 63)
print("Concert burst PASS · 21 reusable action graphs, 63 launches across pool wrap, 0 actions built during burst")
"""
with tempfile.TemporaryDirectory() as folder:
    path = Path(folder) / 'main.swift'
    binary = Path(folder) / 'burst'
    path.write_text(probe)
    subprocess.run(['swiftc', '-swift-version', '5', str(path), '-o', str(binary)], check=True, timeout=90)
    subprocess.run([str(binary)], check=True, timeout=15)
