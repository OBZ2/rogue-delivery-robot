import Foundation

public final class Car {
    public fileprivate(set) var x: Int
    public fileprivate(set) var y: Int
    public fileprivate(set) var dest: Point?
    public fileprivate(set) var path: [Point] = []   // remaining tiles, next step first
    fileprivate var timer = 0.0                      // time since last step
    fileprivate var wait = 0.0                       // time spent blocked
    public fileprivate(set) var isIdle = false       // trapped: no route to destination
    fileprivate var retry = 0.0                      // countdown to the next recheck while idle
    fileprivate var seenVersion = -1                 // grid version the path was last validated against
    public fileprivate(set) var alive = true

    init(x: Int, y: Int) { self.x = x; self.y = y }

    public var pos: Point { Point(x, y) }
}

/// Cars, pathfinding, rerouting. Port of sim/traffic.py.
public final class Traffic {
    public private(set) var cars: [Car] = []
    /// Times a car's route was cut by damage (lets the UI show a first-time hint).
    public private(set) var reroutes = 0

    private var occ: [Point: Car] = [:]
    private var spawnTimer = 0.0
    private var robotPos: Point?
    private let grid: Grid
    private let rng: GameRandom
    private let config: Config

    public init(grid: Grid, rng: GameRandom, config: Config) {
        self.grid = grid
        self.rng = rng
        self.config = config
    }

    public func carAt(_ p: Point) -> Car? { occ[p] }

    // MARK: Setup

    public func populate(robotPos: Point) {
        self.robotPos = robotPos
        for _ in 0..<config.carCount { _ = spawn(robotPos: robotPos) }
    }

    @discardableResult
    private func spawn(robotPos: Point) -> Car? {
        let roads = grid.roadTiles()
        if roads.isEmpty { return nil }
        for _ in 0..<60 {
            guard let p = rng.choice(roads) else { return nil }
            if occ[p] != nil { continue }
            if p.manhattan(to: robotPos) < config.carSpawnMinRobotDistance { continue }
            let car = Car(x: p.x, y: p.y)
            cars.append(car)
            occ[p] = car
            choose(car, parent: search(from: car.pos))
            return car
        }
        return nil
    }

    private func remove(_ car: Car) {
        car.alive = false
        if occ[car.pos] === car { occ[car.pos] = nil }
        cars.removeAll { $0 === car }
    }

    /// A car sitting on a tile that just got damaged is wrecked.
    public func onTileDamaged(_ p: Point) {
        if let car = occ[p] { remove(car) }
    }

    // MARK: Pathfinding

    /// BFS over road tiles. Idle cars and the robot block tiles.
    /// Returns {tile: parent}; its keys are every reachable tile.
    private func search(from start: Point) -> [Point: Point?] {
        var blocked = Set(cars.filter { $0.isIdle && $0.pos != start }.map { $0.pos })
        if let r = robotPos { blocked.insert(r) }  // the robot counts as a blocked road
        blocked.remove(start)

        var parent: [Point: Point?] = [start: nil]
        var queue = [start]
        var head = 0
        while head < queue.count {
            let cur = queue[head]
            head += 1
            for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
                let n = Point(cur.x + dx, cur.y + dy)
                if parent[n] != nil || blocked.contains(n) || !grid.isRoad(n) { continue }
                parent[n] = .some(cur)
                queue.append(n)
            }
        }
        return parent
    }

    private func path(_ parent: [Point: Point?], to dest: Point) -> [Point] {
        var out: [Point] = []
        var cur = dest
        while let next = parent[cur], let p = next {
            out.append(cur)
            cur = p
        }
        out.reverse()
        return out
    }

    private func setIdle(_ car: Car) {
        car.isIdle = true
        car.path = []
        car.retry = config.carRetrySeconds
    }

    /// Pick a random reachable destination, or go idle if none exist.
    private func choose(_ car: Car, parent: [Point: Point?]) {
        // Sorted so a seed reproduces a run (dictionary order is not stable).
        let candidates = parent.keys.filter { $0 != car.pos }.sorted { ($0.y, $0.x) < ($1.y, $1.x) }
        guard let dest = rng.choice(candidates) else {
            car.dest = nil
            setIdle(car)
            return
        }
        car.dest = dest
        car.path = path(parent, to: dest)
        car.isIdle = false
        car.wait = 0
        car.seenVersion = grid.version
    }

    /// Recompute the route to the current destination (idle if none).
    private func reroute(_ car: Car) {
        let parent = search(from: car.pos)
        if car.dest == nil || car.dest == car.pos {
            choose(car, parent: parent)
        } else if let dest = car.dest, parent[dest] != nil {
            car.path = path(parent, to: dest)
            car.isIdle = false
            car.wait = 0
            car.seenVersion = grid.version
        } else {
            setIdle(car)
        }
    }

    /// Try a new route to the same destination around the robot. True if found.
    private func detour(_ car: Car) -> Bool {
        guard let dest = car.dest else { return false }
        let parent = search(from: car.pos)
        if parent[dest] == nil { return false }
        car.path = path(parent, to: dest)
        car.seenVersion = grid.version
        return true
    }

    // MARK: Update

    /// Advance all cars. Returns tiles where a car met the robot head-on.
    public func update(dt: Double, robotPos: Point, hot: Bool) -> [Point] {
        self.robotPos = robotPos
        var contacts: [Point] = []

        for car in rng.shuffled(cars) {
            if !car.alive { continue }

            if car.isIdle {
                car.retry -= dt
                if car.retry <= 0 { reroute(car) }
                continue
            }

            // Damage somewhere on the map: recompute if our route is cut.
            if car.seenVersion != grid.version {
                car.seenVersion = grid.version
                if car.path.contains(where: { !grid.isRoad($0) }) {
                    reroutes += 1
                    reroute(car)
                    if car.isIdle { continue }
                }
            }

            car.timer += dt
            if car.timer < config.carStepSeconds { continue }

            if car.path.isEmpty {  // arrived
                car.dest = nil
                reroute(car)
                if car.isIdle || car.path.isEmpty { continue }
            }

            let nxt = car.path[0]
            let other = occ[nxt]
            if nxt == robotPos {
                // Robot in the way: it gets stunned, the car routes around it.
                // If there's no way around, the car waits (no damage either way).
                contacts.append(nxt)
                if !detour(car) { waitOrGiveUp(car, dt: dt) }
            } else if other == nil {
                move(car, to: nxt)
            } else if let o = other, !o.isIdle, o.path.first == car.pos {
                swap(car, o)  // head-on in a one-tile road: pass through
            } else {
                waitOrGiveUp(car, dt: dt)
            }
        }

        spawnReplacements(dt: dt, robotPos: robotPos, hot: hot)
        return contacts
    }

    private func waitOrGiveUp(_ car: Car, dt: Double) {
        car.wait += dt
        if car.wait > config.carPatience {
            car.dest = nil  // give up, pick somewhere else
            reroute(car)
        }
    }

    private func move(_ car: Car, to nxt: Point) {
        occ[car.pos] = nil
        car.x = nxt.x
        car.y = nxt.y
        occ[nxt] = car
        car.path.removeFirst()
        car.timer = 0
        car.wait = 0
    }

    private func swap(_ a: Car, _ b: Car) {
        let pa = a.pos, pb = b.pos
        a.x = pb.x; a.y = pb.y
        b.x = pa.x; b.y = pa.y
        occ[pa] = b
        occ[pb] = a
        a.path.removeFirst()
        b.path.removeFirst()
        a.timer = 0; b.timer = 0
        a.wait = 0; b.wait = 0
    }

    private func spawnReplacements(dt: Double, robotPos: Point, hot: Bool) {
        let active = cars.filter { !$0.isIdle }.count
        let target = hot ? config.carCountHot : config.carCount
        let interval = hot ? config.carSpawnIntervalHot : config.carSpawnInterval
        spawnTimer = min(spawnTimer + dt, interval)
        if active < target && cars.count < config.carMax && spawnTimer >= interval {
            spawn(robotPos: robotPos)
            spawnTimer = 0
        }
    }
}
