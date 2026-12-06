import Foundation

public struct TileDamage {
    public let x: Int
    public let y: Int
    public let old: Tile
}

/// Robot position and movement rules. Port of sim/robot.py.
public final class Robot {
    public private(set) var x: Int
    public private(set) var y: Int
    public private(set) var cooldown = 0.0
    public private(set) var stunTimer = 0.0   // >0 while frozen by a car
    public private(set) var graceTimer = 0.0  // >0 while immune to being stunned again
    private let config: Config

    public init(at p: Point, config: Config) {
        x = p.x
        y = p.y
        self.config = config
    }

    public var pos: Point { Point(x, y) }
    public var isStunned: Bool { stunTimer > 0 }

    /// Move without rules (tests, teleports).
    public func place(_ p: Point) { x = p.x; y = p.y }
    public func clearCooldown() { cooldown = 0 }

    public func update(_ dt: Double) {
        cooldown = max(0, cooldown - dt)
        stunTimer = max(0, stunTimer - dt)
        graceTimer = max(0, graceTimer - dt)
    }

    /// A car ran into us: freeze briefly. Ignored during the grace window.
    @discardableResult
    public func stun() -> Bool {
        if graceTimer > 0 { return false }
        stunTimer = config.robotStunSeconds
        graceTimer = config.robotStunSeconds + config.robotStunGrace
        cooldown = max(cooldown, config.robotStunSeconds)
        return true
    }

    /// Stuck = a car blocks the way and no non-damaging move is free.
    public func isStuck(grid: Grid, traffic: Traffic) -> Bool {
        var carAdjacent = false
        for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
            let nx = x + dx, ny = y + dy
            if !grid.inBounds(nx, ny) { continue }
            let tile = grid.tile(nx, ny)
            let hasCar = traffic.carAt(Point(nx, ny)) != nil
            if tile == .road {
                if hasCar { carAdjacent = true } else { return false }
            } else if tile == .damaged && !hasCar {
                return false
            }
        }
        return carAdjacent
    }

    /// Try one step. Returns the tiles newly damaged by it.
    public func tryMove(dx: Int, dy: Int, grid: Grid, traffic: Traffic) -> [TileDamage] {
        if cooldown > 0 { return [] }
        let nx = x + dx, ny = y + dy
        if !grid.inBounds(nx, ny) { return [] }
        let tile = grid.tile(nx, ny)
        if tile == .building || traffic.carAt(Point(nx, ny)) != nil { return [] }

        if tile == .fence {
            // Fences are only breakable when the robot is stuck.
            if !isStuck(grid: grid, traffic: traffic) { return [] }
            guard let old = grid.damage(nx, ny) else { return [] }
            cooldown = config.robotStepFence
            return [TileDamage(x: nx, y: ny, old: old)]
        }

        x = nx
        y = ny
        switch tile {
        case .road: cooldown = config.robotStepRoad
        case .damaged: cooldown = config.robotStepDamaged
        default: cooldown = config.robotStepWalk
        }

        if tile == .sidewalk || tile == .park, let old = grid.damage(nx, ny) {
            return [TileDamage(x: nx, y: ny, old: old)]
        }
        return []
    }
}
