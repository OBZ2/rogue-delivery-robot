"""Tiles, types, damage state. No pygame."""
from enum import IntEnum

import config


class Tile(IntEnum):
    ROAD = 0
    SIDEWALK = 1
    PARK = 2
    BUILDING = 3
    DAMAGED = 4
    FENCE = 5


_CHAR_TO_TILE = {
    "R": Tile.ROAD,
    "S": Tile.SIDEWALK,
    "P": Tile.PARK,
    "B": Tile.BUILDING,
    "F": Tile.FENCE,
}

# Tiles the robot can damage by entering them.
WALKABLE_SHORTCUTS = (Tile.SIDEWALK, Tile.PARK)


def _block(a, b, c, d, w1="SRS", w2="SRS", w3="SRS"):
    """One interior row: 3 + road/sidewalk + 7 + road/sidewalk + 7 + road/sidewalk + 4."""
    return a + w1 + b + w2 + c + w3 + d


_SIDEWALK_ROW = "SSSS" + "R" + "SSSSSSSSS" + "R" + "SSSSSSSSS" + "R" + "SSSSS"
_ROAD_ROW = "R" * 30

# Roads: columns 4, 14, 24 and rows 4, 10, 16. Sidewalks flank every road.
DEFAULT_LAYOUT = [
    _block("BBB", "BBBBBBB", "PPPPPPP", "BBBB"),
    _block("BBB", "BBBBBBB", "PPPPPPP", "BBBB"),
    _block("BBB", "BBBBBBB", "FFFFFFF", "BBBB"),
    _SIDEWALK_ROW,
    _ROAD_ROW,
    _SIDEWALK_ROW,
    _block("BBB", "BBPPPBB", "BBBBBBB", "BBBB"),
    _block("PPP", "BBPPPBB", "BBBBBBB", "BBBB"),
    _block("PPP", "BBBBBBB", "BBBBBBB", "PPPP"),
    _SIDEWALK_ROW,
    _ROAD_ROW,
    _SIDEWALK_ROW,
    _block("BBB", "PPPPPPP", "BBBBBBB", "BBBB", w2="FRS"),
    _block("BBB", "PPPPPPP", "BBBBBBB", "BPPB", w2="FRS"),
    _block("BBB", "PPPPPPP", "BBBBBBB", "BPPB", w2="FRS"),
    _SIDEWALK_ROW,
    _ROAD_ROW,
    _SIDEWALK_ROW,
    _block("BBB", "BBBBBBB", "BBBBBBB", "BBBB"),
    _block("BBB", "BBBBBBB", "BBBBBBB", "BBBB"),
]

assert len(DEFAULT_LAYOUT) == config.GRID_H
assert all(len(r) == config.GRID_W for r in DEFAULT_LAYOUT)


class Grid:
    def __init__(self, layout=None):
        layout = layout or DEFAULT_LAYOUT
        self.height = len(layout)
        self.width = len(layout[0])
        self.tiles = [[_CHAR_TO_TILE[ch] for ch in row] for row in layout]
        # Bumps on every change so other systems know to re-validate.
        self.version = 0
        self.broken_roads = set()  # road tiles that were wrecked (for warning markers)
        self._road_cache = None
        self._road_cache_version = -1

    def in_bounds(self, x, y):
        return 0 <= x < self.width and 0 <= y < self.height

    def tile(self, x, y):
        return self.tiles[y][x]

    def is_road(self, x, y):
        return self.in_bounds(x, y) and self.tiles[y][x] == Tile.ROAD

    def robot_passable(self, x, y):
        """Robot can walk here (fences are handled separately: breakable only)."""
        if not self.in_bounds(x, y):
            return False
        return self.tiles[y][x] not in (Tile.BUILDING, Tile.FENCE)

    def damage(self, x, y):
        """Mark a tile damaged. Returns the previous Tile, or None if no change."""
        old = self.tiles[y][x]
        if old in (Tile.BUILDING, Tile.DAMAGED):
            return None
        self.tiles[y][x] = Tile.DAMAGED
        if old == Tile.ROAD:
            self.broken_roads.add((x, y))
        self.version += 1
        return old

    def touches_damage(self, x, y):
        """True if any 4-neighbor is already damaged (same damage area)."""
        return any(
            self.in_bounds(x + dx, y + dy) and self.tiles[y + dy][x + dx] == Tile.DAMAGED
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))
        )

    def road_tiles(self):
        if self._road_cache_version != self.version:
            self._road_cache = [
                (x, y)
                for y in range(self.height)
                for x in range(self.width)
                if self.tiles[y][x] == Tile.ROAD
            ]
            self._road_cache_version = self.version
        return self._road_cache
