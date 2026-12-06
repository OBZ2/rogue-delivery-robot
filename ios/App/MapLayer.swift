import SpriteKit
import GameCore

/// Draws the grid, cars, robot, goal and target arrow in map coordinates
/// (origin bottom-left, 960x640 logical units). Reads world state only.
final class MapLayer: SKNode {
    private let gridW: Int
    private let gridH: Int
    private var tileNodes: [[SKNode]] = []
    private var shownTiles: [[Tile?]] = []
    private var shownVersion = -1

    private let carLayer = SKNode()
    private var carNodes: [ObjectIdentifier: SKShapeNode] = [:]

    private let robotNode: SKShapeNode
    private let stunRing: SKShapeNode
    private let goalNode: SKShapeNode
    private let arrowNode: SKShapeNode
    private let pathLayer = SKNode()
    var showPaths = false

    private var robotTarget = CGPoint.zero
    private var robotInitialized = false

    init(world: World) {
        gridW = world.grid.width
        gridH = world.grid.height

        let t = Theme.tile
        robotNode = SKShapeNode(rectOf: CGSize(width: t - 6, height: t - 6), cornerRadius: 6)
        robotNode.fillColor = Theme.robot
        robotNode.strokeColor = Theme.robotEdge
        robotNode.lineWidth = 2
        robotNode.zPosition = 30

        stunRing = SKShapeNode(circleOfRadius: t * 0.7)
        stunRing.strokeColor = .white
        stunRing.lineWidth = 2
        stunRing.fillColor = .clear
        stunRing.isHidden = true
        stunRing.zPosition = 31

        goalNode = SKShapeNode(circleOfRadius: t * 0.38)
        goalNode.fillColor = Theme.goal
        goalNode.strokeColor = Theme.goalEdge
        goalNode.lineWidth = 2
        goalNode.zPosition = 10
        goalNode.run(.repeatForever(.sequence([
            .scale(to: 1.12, duration: 0.45), .scale(to: 0.92, duration: 0.45),
        ])))

        let tri = CGMutablePath()
        tri.move(to: CGPoint(x: 9, y: 0))
        tri.addLine(to: CGPoint(x: -4, y: 7))
        tri.addLine(to: CGPoint(x: -4, y: -7))
        tri.closeSubpath()
        arrowNode = SKShapeNode(path: tri)
        arrowNode.fillColor = Theme.goal
        arrowNode.strokeColor = Theme.goalEdge
        arrowNode.lineWidth = 1
        arrowNode.zPosition = 32
        arrowNode.isHidden = true

        super.init()

        buildTiles(world.grid)
        carLayer.zPosition = 20
        pathLayer.zPosition = 15
        [pathLayer, carLayer, goalNode, robotNode, stunRing, arrowNode].forEach(addChild)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not used") }

    // MARK: Coordinates

    /// Center of a tile in map coordinates.
    func center(_ x: Int, _ y: Int) -> CGPoint {
        CGPoint(x: CGFloat(x) * Theme.tile + Theme.tile / 2,
                y: CGFloat(gridH - 1 - y) * Theme.tile + Theme.tile / 2)
    }

    func center(_ p: Point) -> CGPoint { center(p.x, p.y) }

    // MARK: Tiles

    private func buildTiles(_ grid: Grid) {
        let tilesNode = SKNode()
        tilesNode.zPosition = 0
        addChild(tilesNode)
        tileNodes = (0..<gridH).map { y in
            (0..<gridW).map { x in
                let node = SKNode()
                node.position = center(x, y)
                tilesNode.addChild(node)
                return node
            }
        }
        shownTiles = Array(repeating: Array(repeating: nil, count: gridW), count: gridH)
        refreshTiles(grid)
    }

    private func sprite(_ color: SKColor, _ w: CGFloat, _ h: CGFloat) -> SKSpriteNode {
        SKSpriteNode(color: color, size: CGSize(width: w, height: h))
    }

    /// Rebuild only the tiles whose type changed since the last refresh.
    private func refreshTiles(_ grid: Grid) {
        let t = Theme.tile
        for y in 0..<gridH {
            for x in 0..<gridW {
                let tile = grid.tile(x, y)
                if shownTiles[y][x] == tile { continue }
                shownTiles[y][x] = tile

                let node = tileNodes[y][x]
                node.removeAllChildren()
                switch tile {
                case .road:
                    node.addChild(sprite(Theme.roadEdge, t, t))
                    node.addChild(sprite(Theme.road, t - 2, t - 2))
                case .sidewalk:
                    node.addChild(sprite(Theme.sidewalk, t, t))
                case .park:
                    node.addChild(sprite(Theme.park, t, t))
                case .building:
                    node.addChild(sprite(Theme.building, t, t))
                case .fence:
                    node.addChild(sprite(Theme.sidewalk, t, t))
                    node.addChild(sprite(Theme.fence, t - 4, t - 4))
                    node.addChild(sprite(Theme.sidewalk, t - 10, t - 10))
                    node.addChild(sprite(Theme.fence, t - 4, 3))
                case .damaged:
                    node.addChild(sprite(Theme.damaged, t, t))
                    for angle in [CGFloat.pi / 4, -CGFloat.pi / 4] {
                        let line = sprite(Theme.damagedMark, t * 1.35, 2)
                        line.zRotation = angle
                        node.addChild(line)
                    }
                    if grid.brokenRoads.contains(Point(x, y)) { node.addChild(warningMarker()) }
                }
            }
        }
        shownVersion = grid.version
    }

    /// Yellow warning triangle on a wrecked road tile.
    private func warningMarker() -> SKShapeNode {
        let t = Theme.tile
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: t / 2 - 5))
        path.addLine(to: CGPoint(x: -(t / 2 - 5), y: -(t / 2 - 6)))
        path.addLine(to: CGPoint(x: t / 2 - 5, y: -(t / 2 - 6)))
        path.closeSubpath()
        let tri = SKShapeNode(path: path)
        tri.fillColor = Theme.rgb(245, 205, 40)
        tri.strokeColor = Theme.rgb(60, 40, 0)
        tri.lineWidth = 2
        tri.zPosition = 2
        let bar = sprite(Theme.rgb(60, 40, 0), 2, 9)
        bar.position = CGPoint(x: 0, y: -1)
        bar.zPosition = 3
        let dot = sprite(Theme.rgb(60, 40, 0), 3, 3)
        dot.position = CGPoint(x: 0, y: -8)
        dot.zPosition = 3
        tri.addChild(bar)
        tri.addChild(dot)
        return tri
    }

    // MARK: Per-frame sync

    func sync(world: World, dt: Double, time: TimeInterval) {
        if shownVersion != world.grid.version { refreshTiles(world.grid) }

        // Goal
        if let target = world.goal.target {
            goalNode.position = center(target)
            goalNode.isHidden = false
        } else {
            goalNode.isHidden = true
        }

        // Cars: add new, update positions with a little smoothing, drop dead ones.
        var live = Set<ObjectIdentifier>()
        let follow = CGFloat(min(1.0, dt * 16))
        for car in world.traffic.cars {
            let id = ObjectIdentifier(car)
            live.insert(id)
            let node: SKShapeNode
            if let existing = carNodes[id] {
                node = existing
            } else {
                node = SKShapeNode(rectOf: CGSize(width: Theme.tile - 8, height: Theme.tile - 8), cornerRadius: 4)
                node.strokeColor = Theme.carEdge
                node.lineWidth = 1
                node.position = center(car.pos)
                carLayer.addChild(node)
                carNodes[id] = node
            }
            node.fillColor = car.isIdle ? Theme.carIdle : Theme.car
            let target = center(car.pos)
            node.position = CGPoint(x: node.position.x + (target.x - node.position.x) * follow,
                                    y: node.position.y + (target.y - node.position.y) * follow)
        }
        for (id, node) in carNodes where !live.contains(id) {
            node.removeFromParent()
            carNodes[id] = nil
        }

        // Robot
        robotTarget = center(world.robot.pos)
        if !robotInitialized {
            robotNode.position = robotTarget
            robotInitialized = true
        }
        let rfollow = CGFloat(min(1.0, dt * 22))
        robotNode.position = CGPoint(x: robotNode.position.x + (robotTarget.x - robotNode.position.x) * rfollow,
                                     y: robotNode.position.y + (robotTarget.y - robotNode.position.y) * rfollow)
        if world.robot.isStunned {
            robotNode.fillColor = Int(time * 12.5) % 2 == 0 ? .white : Theme.robot
            stunRing.isHidden = false
            stunRing.position = robotNode.position
            stunRing.setScale(1 + 0.08 * CGFloat(sin(time * 16)))
        } else {
            robotNode.fillColor = Theme.robot
            stunRing.isHidden = true
        }

        updateArrow(world: world, time: time)
        updatePaths(world: world)
    }

    /// Gold arrow next to the robot pointing at the target.
    private func updateArrow(world: World, time: TimeInterval) {
        guard let target = world.goal.target else { arrowNode.isHidden = true; return }
        let goalPos = center(target)
        let dx = goalPos.x - robotNode.position.x
        let dy = goalPos.y - robotNode.position.y
        let dist = hypot(dx, dy)
        if dist < Theme.tile * 3 { arrowNode.isHidden = true; return }
        let ux = dx / dist, uy = dy / dist
        let offset = 26 + 2 * CGFloat(sin(time * 5))
        arrowNode.isHidden = false
        arrowNode.position = CGPoint(x: robotNode.position.x + ux * offset,
                                     y: robotNode.position.y + uy * offset)
        arrowNode.zRotation = atan2(uy, ux)
    }

    /// Debug overlay: each moving car's remaining route.
    private func updatePaths(world: World) {
        pathLayer.removeAllChildren()
        guard showPaths else { return }
        for car in world.traffic.cars where !car.isIdle && !car.path.isEmpty {
            let path = CGMutablePath()
            path.move(to: center(car.pos))
            car.path.forEach { path.addLine(to: center($0)) }
            let line = SKShapeNode(path: path)
            line.strokeColor = Theme.rgb(90, 130, 190)
            line.lineWidth = 1
            pathLayer.addChild(line)
        }
    }
}
