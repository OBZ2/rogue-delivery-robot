import Foundation

public enum Tile: Int {
    case road, sidewalk, park, building, damaged, fence
}

/// Tiles, types, damage state. Port of sim/grid.py.
public final class Grid {
    public let width: Int
    public let height: Int
    public private(set) var tiles: [[Tile]]
    /// Bumps on every change so other systems know to re-validate.
    public private(set) var version = 0
    /// Road tiles that were wrecked (for warning markers).
    public private(set) var brokenRoads = Set<Point>()

    private var roadCache: [Point] = []
    private var roadCacheVersion = -1

    public init(layout: [String] = Grid.defaultLayout) {
        height = layout.count
        width = layout[0].count
        tiles = layout.map { row in
            row.map { ch -> Tile in
                switch ch {
                case "R": return .road
                case "S": return .sidewalk
                case "P": return .park
                case "F": return .fence
                default: return .building
                }
            }
        }
    }

    public func inBounds(_ x: Int, _ y: Int) -> Bool { x >= 0 && x < width && y >= 0 && y < height }
    public func tile(_ x: Int, _ y: Int) -> Tile { tiles[y][x] }
    public func tile(_ p: Point) -> Tile { tiles[p.y][p.x] }
    public func isRoad(_ x: Int, _ y: Int) -> Bool { inBounds(x, y) && tiles[y][x] == .road }
    public func isRoad(_ p: Point) -> Bool { isRoad(p.x, p.y) }

    /// Mark a tile damaged. Returns the previous tile, or nil if nothing changed.
    @discardableResult
    public func damage(_ x: Int, _ y: Int) -> Tile? {
        let old = tiles[y][x]
        if old == .building || old == .damaged { return nil }
        tiles[y][x] = .damaged
        if old == .road { brokenRoads.insert(Point(x, y)) }
        version += 1
        return old
    }

    /// True if any 4-neighbor is already damaged (same damage area).
    public func touchesDamage(_ x: Int, _ y: Int) -> Bool {
        for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
            if inBounds(x + dx, y + dy) && tiles[y + dy][x + dx] == .damaged { return true }
        }
        return false
    }

    public func roadTiles() -> [Point] {
        if roadCacheVersion != version {
            var out: [Point] = []
            for y in 0..<height {
                for x in 0..<width where tiles[y][x] == .road { out.append(Point(x, y)) }
            }
            roadCache = out
            roadCacheVersion = version
        }
        return roadCache
    }

    // MARK: Layout

    private static func block(_ a: String, _ b: String, _ c: String, _ d: String,
                              w1: String = "SRS", w2: String = "SRS", w3: String = "SRS") -> String {
        a + w1 + b + w2 + c + w3 + d
    }

    private static let sidewalkRow = "SSSS" + "R" + "SSSSSSSSS" + "R" + "SSSSSSSSS" + "R" + "SSSSS"
    private static let roadRow = String(repeating: "R", count: 30)

    /// Roads: columns 4, 14, 24 and rows 4, 10, 16. Sidewalks flank every road.
    public static let defaultLayout: [String] = [
        block("BBB", "BBBBBBB", "PPPPPPP", "BBBB"),
        block("BBB", "BBBBBBB", "PPPPPPP", "BBBB"),
        block("BBB", "BBBBBBB", "FFFFFFF", "BBBB"),
        sidewalkRow,
        roadRow,
        sidewalkRow,
        block("BBB", "BBPPPBB", "BBBBBBB", "BBBB"),
        block("PPP", "BBPPPBB", "BBBBBBB", "BBBB"),
        block("PPP", "BBBBBBB", "BBBBBBB", "PPPP"),
        sidewalkRow,
        roadRow,
        sidewalkRow,
        block("BBB", "PPPPPPP", "BBBBBBB", "BBBB", w2: "FRS"),
        block("BBB", "PPPPPPP", "BBBBBBB", "BPPB", w2: "FRS"),
        block("BBB", "PPPPPPP", "BBBBBBB", "BPPB", w2: "FRS"),
        sidewalkRow,
        roadRow,
        sidewalkRow,
        block("BBB", "BBBBBBB", "BBBBBBB", "BBBB"),
        block("BBB", "BBBBBBB", "BBBBBBB", "BBBB"),
    ]
}
