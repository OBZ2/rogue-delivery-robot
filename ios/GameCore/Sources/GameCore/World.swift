import Foundation

/// Composes the sim systems and wires their events together. Port of sim/world.py.
///
/// The world records plain-data events that the UI and audio layers read with
/// `popEvents()`. Nothing in GameCore knows about drawing or sound.
public final class World {
    public let config: Config
    public let grid: Grid
    public let robot: Robot
    public let traffic: Traffic
    public let heat: Heat
    public let goal: Goal
    public let score: Score
    private let rng: GameRandom

    /// "+delivered" flash, counts down from 1.0.
    public private(set) var flash = 0.0
    public private(set) var flashClean = true
    public private(set) var runElapsed = 0.0
    /// Seconds heat has been held at max.
    public private(set) var caughtTimer = 0.0
    /// nil while playing.
    public private(set) var over: EndReason?

    private var events: [GameEvent] = []
    private var lastReroutes = 0
    private var wasHot = false
    private var lastTick: Int?

    public init(config: Config = Config(), seed: UInt64? = nil) {
        self.config = config
        rng = GameRandom(seed: seed)
        grid = Grid()
        robot = Robot(at: config.robotStart, config: config)
        traffic = Traffic(grid: grid, rng: rng, config: config)
        heat = Heat(config: config)
        goal = Goal(config: config, rng: rng)
        score = Score(config: config)
        traffic.populate(robotPos: robot.pos)
        goal.spawn(grid: grid, robotPos: robot.pos, traffic: traffic)
    }

    // MARK: Events

    public func popEvents() -> [GameEvent] {
        let e = events
        events = []
        return e
    }

    // MARK: Queries

    public var timeLeft: Double { max(0, config.runSeconds - runElapsed) }

    /// Seconds until busted, or nil if heat isn't maxed.
    public var bustedIn: Double? {
        caughtTimer <= 0 ? nil : max(0, config.heatCaughtSeconds - caughtTimer)
    }

    // MARK: Input

    public func moveRobot(dx: Int, dy: Int) {
        if over != nil { return }
        for d in robot.tryMove(dx: dx, dy: dy, grid: grid, traffic: traffic) {
            onDamage(x: d.x, y: d.y, old: d.old)
            if d.old == .sidewalk || d.old == .park { maybeDebris(x: d.x, y: d.y) }
        }
    }

    // MARK: Damage

    /// Any new damaged tile caused by the robot: heat + damage flag + wrecks.
    ///
    /// Heat is per damage *area*: a tile touching existing damage joins that
    /// area for free; a tile with no damaged neighbor starts a new area (+heat).
    private func onDamage(x: Int, y: Int, old: Tile) {
        // The tile itself is already damaged, so only its neighbors count here.
        let newArea = !grid.touchesDamage(x, y)
        heat.addDamage(newArea: newArea)
        goal.markDamaged()
        traffic.onTileDamaged(Point(x, y))
        events.append(.damage(x: x, y: y, old: old, newArea: newArea))
    }

    private func maybeDebris(x: Int, y: Int) {
        if config.roadDebrisChance <= 0 { return }
        let roads = [(1, 0), (-1, 0), (0, 1), (0, -1)]
            .map { Point(x + $0.0, y + $0.1) }
            .filter { grid.isRoad($0) && $0 != robot.pos }
        if !roads.isEmpty && rng.double() < config.roadDebrisChance,
           let p = rng.choice(roads), let old = grid.damage(p.x, p.y) {
            onDamage(x: p.x, y: p.y, old: old)
        }
    }

    // MARK: Update

    public func update(_ dt: Double) {
        if over != nil { return }  // run is finished; the world freezes until restart
        robot.update(dt)

        let contacts = traffic.update(dt: dt, robotPos: robot.pos, hot: heat.isHot)
        if !contacts.isEmpty, robot.stun() {
            // A car met the robot: robot is stunned, nothing gets damaged.
            events.append(.stun(x: robot.x, y: robot.y))
        }
        if traffic.reroutes > lastReroutes {
            lastReroutes = traffic.reroutes
            events.append(.reroute)
        }

        goal.update(dt)
        heat.update(dt)
        flash = max(0, flash - dt)

        if heat.isHot && !wasHot { events.append(.hot) }
        wasHot = heat.isHot

        if robot.pos == goal.target {
            let result = goal.complete()
            let points = score.award(deliveryTime: result.time, clean: result.clean, heat: heat.value)
            heat.onDelivery(clean: result.clean)  // score used heat before cooling
            flash = 1.0
            flashClean = result.clean
            events.append(.delivered(x: robot.x, y: robot.y, points: points, clean: result.clean))
            goal.spawn(grid: grid, robotPos: robot.pos, traffic: traffic)
        }

        // Run end: busted (heat held at max) or out of time.
        runElapsed += dt
        if heat.value >= config.heatMax { caughtTimer += dt } else { caughtTimer = 0 }

        if let remaining = bustedIn {
            let tick = Int(remaining.rounded(.up))
            if tick != lastTick {
                lastTick = tick
                events.append(.tick(tick))
            }
        } else {
            lastTick = nil
        }

        if caughtTimer >= config.heatCaughtSeconds {
            over = .busted
        } else if runElapsed >= config.runSeconds {
            over = .timeUp
        }
        if let reason = over { events.append(.over(reason)) }
    }
}
