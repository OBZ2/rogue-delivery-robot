import Foundation

/// Heat value and gain/decay rules. Port of sim/heat.py.
public final class Heat {
    public private(set) var value = 0.0
    public private(set) var sinceDamage = 0.0  // seconds since the last new damage
    private let config: Config

    public init(config: Config) { self.config = config }

    /// Any damage resets the cooling delay; only a new damage area adds heat.
    public func addDamage(newArea: Bool = true) {
        if newArea { value = min(config.heatMax, value + config.heatPerDamage) }
        sinceDamage = 0
    }

    public func onDelivery(clean: Bool) {
        if clean { value = max(0, value + config.heatCleanDelivery) }
    }

    public var isHot: Bool { value > config.heatHotThreshold }

    /// Passive cooling: after a quiet spell, heat slowly falls.
    public func update(_ dt: Double) {
        sinceDamage += dt
        if sinceDamage >= config.heatDecayDelay {
            value = max(0, value - config.heatDecayPerSecond * dt)
        }
    }

    /// Test hook.
    public func set(_ v: Double) { value = v }
    public func resetDamageTimer() { sinceDamage = 0 }
}

/// Faster is better, clean pays a bonus, a hot city multiplies it. Port of sim/score.py.
public final class Score {
    public private(set) var total = 0
    public private(set) var lastAward = 0
    private let config: Config

    public init(config: Config) { self.config = config }

    /// Score one delivery. Pass heat as it was on arrival, before cooling.
    @discardableResult
    public func award(deliveryTime: Double, clean: Bool, heat: Double) -> Int {
        var base = max(config.scoreMinBase, config.scoreBase - config.scoreTimePenalty * deliveryTime)
        if clean { base += config.scoreCleanBonus }
        let multiplier = 1.0 + (heat / config.heatMax) * config.scoreHeatBonus
        lastAward = Int((base * multiplier).rounded())
        total += lastAward
        return lastAward
    }

    /// Test hook.
    public func setTotal(_ v: Int) { total = v }
}

/// Delivery target spawning and delivery timer. Port of sim/goal.py.
public final class Goal {
    public private(set) var target: Point?
    public private(set) var elapsed = 0.0
    public private(set) var deliveries = 0
    public private(set) var lastTime: Double?
    public private(set) var bestTime: Double?
    public private(set) var totalTime = 0.0
    /// Set whenever the robot damages anything during the current delivery.
    public private(set) var damagedThisDelivery = false
    private let config: Config
    private let rng: GameRandom

    public init(config: Config, rng: GameRandom) {
        self.config = config
        self.rng = rng
    }

    public var averageTime: Double? { deliveries > 0 ? totalTime / Double(deliveries) : nil }

    public func markDamaged() { damagedThisDelivery = true }
    public func update(_ dt: Double) { elapsed += dt }
    public func setTarget(_ p: Point) { target = p }

    /// Call when the robot reaches the target. Returns (time, wasClean).
    public func complete() -> (time: Double, clean: Bool) {
        let t = elapsed
        let clean = !damagedThisDelivery
        deliveries += 1
        lastTime = t
        if bestTime == nil || t < bestTime! { bestTime = t }
        totalTime += t
        return (t, clean)
    }

    /// Place a new target on a free road tile and reset the delivery state.
    public func spawn(grid: Grid, robotPos: Point, traffic: Traffic) {
        let roads = grid.roadTiles()
        for minDist in [config.goalMinDistance, config.goalMinDistance / 2, 0] {
            let options = roads.filter {
                $0.manhattan(to: robotPos) >= minDist && traffic.carAt($0) == nil && $0 != target
            }
            if let pick = rng.choice(options) {
                target = pick
                break
            }
        }
        elapsed = 0
        damagedThisDelivery = false
    }
}
