"""Robot position and movement rules. No pygame."""
import config
from sim.grid import Tile, WALKABLE_SHORTCUTS

DIRS = ((1, 0), (-1, 0), (0, 1), (0, -1))


class Robot:
    def __init__(self, x, y):
        self.x = x
        self.y = y
        self.cooldown = 0.0
        self.stun_timer = 0.0   # >0 while frozen by a car
        self.grace_timer = 0.0  # >0 while immune to being stunned again

    @property
    def pos(self):
        return (self.x, self.y)

    @property
    def stunned(self):
        return self.stun_timer > 0

    def update(self, dt):
        self.cooldown = max(0.0, self.cooldown - dt)
        self.stun_timer = max(0.0, self.stun_timer - dt)
        self.grace_timer = max(0.0, self.grace_timer - dt)

    def stun(self):
        """A car ran into us: freeze briefly. Ignored during the grace window."""
        if self.grace_timer > 0:
            return False
        self.stun_timer = config.ROBOT_STUN_SECONDS
        self.grace_timer = config.ROBOT_STUN_SECONDS + config.ROBOT_STUN_GRACE
        self.cooldown = max(self.cooldown, config.ROBOT_STUN_SECONDS)
        return True

    def is_stuck(self, grid, traffic):
        """Stuck = a car blocks the way and no non-damaging move is free."""
        car_adjacent = False
        for dx, dy in DIRS:
            x, y = self.x + dx, self.y + dy
            if not grid.in_bounds(x, y):
                continue
            tile = grid.tile(x, y)
            has_car = traffic.car_at(x, y) is not None
            if tile == Tile.ROAD:
                if has_car:
                    car_adjacent = True
                else:
                    return False
            elif tile == Tile.DAMAGED and not has_car:
                return False
        return car_adjacent

    def try_move(self, dx, dy, grid, traffic):
        """Try one step. Returns a list of (x, y, old_tile) for tiles newly damaged."""
        if self.cooldown > 0:
            return []
        x, y = self.x + dx, self.y + dy
        if not grid.in_bounds(x, y):
            return []
        tile = grid.tile(x, y)
        if tile == Tile.BUILDING or traffic.car_at(x, y) is not None:
            return []

        if tile == Tile.FENCE:
            # Fences are only breakable when the robot is stuck.
            if not self.is_stuck(grid, traffic):
                return []
            old = grid.damage(x, y)
            self.cooldown = config.ROBOT_STEP_FENCE
            return [(x, y, old)] if old is not None else []

        self.x, self.y = x, y
        if tile == Tile.ROAD:
            self.cooldown = config.ROBOT_STEP_ROAD
        elif tile == Tile.DAMAGED:
            self.cooldown = config.ROBOT_STEP_DAMAGED
        else:
            self.cooldown = config.ROBOT_STEP_WALK

        if tile in WALKABLE_SHORTCUTS:
            old = grid.damage(x, y)
            if old is not None:
                return [(x, y, old)]
        return []
