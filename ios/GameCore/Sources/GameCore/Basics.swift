import Foundation

public struct Point: Hashable {
    public var x: Int
    public var y: Int
    public init(_ x: Int, _ y: Int) { self.x = x; self.y = y }

    public func manhattan(to other: Point) -> Int { abs(x - other.x) + abs(y - other.y) }
}

/// Deterministic SplitMix64 generator so a seed reproduces a run. One shared
/// instance is passed to every system that needs randomness.
public final class GameRandom {
    private var state: UInt64

    public init(seed: UInt64? = nil) {
        state = seed ?? UInt64.random(in: 0...UInt64.max)
    }

    private func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// Uniform Double in [0, 1).
    public func double() -> Double { Double(next() >> 11) / Double(UInt64(1) << 53) }

    public func int(below n: Int) -> Int { n <= 1 ? 0 : Int(next() % UInt64(n)) }

    public func choice<T>(_ items: [T]) -> T? {
        items.isEmpty ? nil : items[int(below: items.count)]
    }

    public func shuffled<T>(_ items: [T]) -> [T] {
        var a = items
        if a.count < 2 { return a }
        for i in stride(from: a.count - 1, to: 0, by: -1) {
            a.swapAt(i, int(below: i + 1))
        }
        return a
    }
}

/// Plain-data events the UI and audio layers read via `World.popEvents()`.
public enum GameEvent {
    case damage(x: Int, y: Int, old: Tile, newArea: Bool)
    case delivered(x: Int, y: Int, points: Int, clean: Bool)
    case stun(x: Int, y: Int)
    case reroute
    case hot
    case tick(Int)
    case over(EndReason)
}

public enum EndReason: String {
    case busted = "BUSTED"
    case timeUp = "TIME'S UP"
}
