import Foundation
#if SWIFT_PACKAGE
    import SeatCore
#endif

/// Two frozen Build 8 clocks end on a change, before the persona samples it.
/// Declare those boundaries without editing the original campaign JSON. This
/// uses the replay FNV-1a algorithm on the entire file, including whitespace.
/// RL-7 also pins the SHA-256 of each file. Any edited file needs an inline gate.
enum FrozenLanterns {
    private static let boundaries: [UInt64: LanternGate] = [
        0x9ad4a6aa41ef38bf: .event(tick: 1340),  // Theater
        0x25e73ace8ef6eeca: .event(tick: 2811),  // Ferry
    ]

    static func gate(for bytes: Data) -> LanternGate? {
        let digest = bytes.reduce(UInt64(14695981039346656037)) { ($0 ^ UInt64($1)) &* 1099511628211 }
        return boundaries[digest]
    }
}
