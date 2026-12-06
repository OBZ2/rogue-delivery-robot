import XCTest
@testable import GameCore

final class GameCoreTests: XCTestCase {
    /// Config with no traffic and no debris, so rules can be tested in isolation.
    private func quietConfig() -> Config {
        var c = Config()
        c.carCount = 0
        c.roadDebrisChance = 0
        return c
    }

    private func step(_ w: World, _ dx: Int, _ dy: Int) {
        w.robot.clearCooldown()
        w.moveRobot(dx: dx, dy: dy)
    }

    // MARK: Layout

    func testLayoutIsRectangular() {
        let g = Grid()
        XCTAssertEqual(g.width, 30)
        XCTAssertEqual(g.height, 20)
        XCTAssertTrue(Grid.defaultLayout.allSatisfy { $0.count == 30 })
        XCTAssertEqual(g.tile(4, 4), .road)  // robot start
    }

    // MARK: Heat

    func testHeatPerAreaNotPerTile() {
        let w = World(config: quietConfig(), seed: 1)
        w.robot.place(Point(4, 3))            // road column crossing a sidewalk row
        step(w, 1, 0)                         // first sidewalk tile: new area
        XCTAssertEqual(w.heat.value, 10)
        step(w, 1, 0)                         // adjacent: same area, free
        step(w, 1, 0)
        XCTAssertEqual(w.heat.value, 10)
        w.robot.place(Point(14, 3))           // different street
        step(w, 1, 0)
        XCTAssertEqual(w.heat.value, 20)
        XCTAssertTrue(w.goal.damagedThisDelivery)
    }

    func testPassiveDecayWaitsForDelay() {
        let h = Heat(config: Config())
        for _ in 0..<5 { h.addDamage() }
        XCTAssertEqual(h.value, 50)
        for _ in 0..<240 { h.update(1.0 / 60) }   // 4s: inside the delay
        XCTAssertEqual(h.value, 50, accuracy: 0.001)
        for _ in 0..<600 { h.update(1.0 / 60) }   // +10s: ~9s of decay
        XCTAssertGreaterThan(h.value, 40)
        XCTAssertLessThan(h.value, 42)
        h.addDamage()
        XCTAssertEqual(h.sinceDamage, 0)
    }

    // MARK: Score

    func testScoreFormula() {
        let s = Score(config: Config())
        XCTAssertEqual(s.award(deliveryTime: 10, clean: true, heat: 0), 120)
        XCTAssertEqual(s.award(deliveryTime: 10, clean: false, heat: 100), 140)
        XCTAssertEqual(s.award(deliveryTime: 60, clean: true, heat: 50), 90)
        XCTAssertEqual(s.total, 350)
    }

    // MARK: Robot and traffic

    func testRobotCannotEnterBuildingsOrFences() {
        let w = World(config: quietConfig(), seed: 1)
        w.robot.place(Point(4, 1))
        step(w, -1, 0); step(w, -1, 0)        // walks off the road toward x=3 sidewalk, then x=2 building
        let before = w.robot.pos
        step(w, -1, 0)
        XCTAssertEqual(w.robot.pos, before)   // building blocks
    }

    func testCarDetoursAroundRobot() {
        var ok = 0, fail = 0
        for seed in UInt64(0)..<20 {
            let w = World(seed: seed)
            guard let car = w.traffic.cars.first(where: { !$0.isIdle && !$0.path.isEmpty }) else { continue }
            let blocked = car.path[0]
            if w.traffic.carAt(blocked) != nil { continue }
            w.robot.place(blocked)
            _ = w.traffic.update(dt: 1.0, robotPos: blocked, hot: false)
            if car.alive, !car.isIdle, let first = car.path.first, first != blocked { ok += 1 } else { fail += 1 }
        }
        XCTAssertGreaterThan(ok, 0, "some cars should find a way around (ok=\(ok), fail=\(fail))")
    }

    func testStunHasGraceWindow() {
        let w = World(config: quietConfig(), seed: 1)
        XCTAssertTrue(w.robot.stun())
        XCTAssertTrue(w.robot.isStunned)
        XCTAssertFalse(w.robot.stun(), "no re-stun during grace")
        w.robot.update(0.6)
        XCTAssertFalse(w.robot.isStunned)
        XCTAssertFalse(w.robot.stun(), "still in grace after stun ends")
        w.robot.update(1.0)
        XCTAssertTrue(w.robot.stun())
    }

    // MARK: End states

    func testBustedWhenHeatHeldAtMax() {
        let w = World(config: quietConfig(), seed: 1)
        for _ in 0..<(60 * 7) { w.heat.set(100); w.heat.resetDamageTimer(); w.update(1.0 / 60) }
        XCTAssertNil(w.over)
        XCTAssertNotNil(w.bustedIn)
        w.heat.set(60); w.update(1.0 / 60)    // cooled below max: countdown resets
        XCTAssertNil(w.bustedIn)
        for _ in 0..<(60 * 9) { w.heat.set(100); w.heat.resetDamageTimer(); w.update(1.0 / 60) }
        XCTAssertEqual(w.over, .busted)
        let t = w.runElapsed
        w.update(1.0)
        XCTAssertEqual(w.runElapsed, t, "world is frozen after game over")
    }

    func testTimeUp() {
        let w = World(config: quietConfig(), seed: 2)
        for _ in 0..<(60 * 181) { w.update(1.0 / 60) }
        XCTAssertNotNil(w.over)
        XCTAssertEqual(w.timeLeft, 0)
    }

    // MARK: Whole-sim smoke test

    func testRandomPlaySurvivesHundredSeconds() {
        var cfg = Config()
        cfg.roadDebrisChance = 0.3
        let w = World(config: cfg, seed: 1)
        let rng = GameRandom(seed: 2)
        let dirs = [(1, 0), (-1, 0), (0, 1), (0, -1)]
        var d = dirs[0]
        var eventCount = 0
        for i in 0..<6000 {
            if rng.double() < 0.1 { d = rng.choice(dirs)! }
            w.moveRobot(dx: d.0, dy: d.1)
            w.update(1.0 / 60)
            eventCount += w.popEvents().count
            // Invariants: no two cars share a tile; no car sits on a non-road tile.
            if i % 120 == 0 {
                var seen = Set<Point>()
                for car in w.traffic.cars {
                    XCTAssertTrue(seen.insert(car.pos).inserted, "two cars on \(car.pos)")
                    XCTAssertTrue(w.grid.isRoad(car.pos), "car off road at \(car.pos)")
                }
            }
            if w.over != nil { break }
        }
        XCTAssertGreaterThan(eventCount, 0)
    }
}
