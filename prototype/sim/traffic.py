"""Cars, pathfinding, rerouting. No pygame."""
from collections import deque

import config

DIRS = ((1, 0), (-1, 0), (0, 1), (0, -1))


class Car:
    def __init__(self, x, y):
        self.x = x
        self.y = y
        self.dest = None
        self.path = []          # remaining tiles, next step first
        self.timer = 0.0        # time since last step
        self.wait = 0.0         # time spent blocked
        self.idle = False       # trapped: no route to destination
        self.retry = 0.0        # countdown to the next path recheck while idle
        self.seen_version = -1  # grid version the path was last validated against
        self.alive = True

    @property
    def pos(self):
        return (self.x, self.y)


class Traffic:
    def __init__(self, grid, rng):
        self.grid = grid
        self.rng = rng
        self.cars = []
        self.occ = {}  # (x, y) -> Car
        self.spawn_timer = 0.0
        self.robot_pos = None
        self.reroutes = 0  # times a car's route was cut by damage (for UI hints)

    # --- queries -----------------------------------------------------------
    def car_at(self, x, y):
        return self.occ.get((x, y))

    # --- setup -------------------------------------------------------------
    def populate(self, robot_pos):
        self.robot_pos = robot_pos
        for _ in range(config.CAR_COUNT):
            self._spawn(robot_pos)

    def _spawn(self, robot_pos):
        roads = self.grid.road_tiles()
        if not roads:
            return None
        rx, ry = robot_pos
        for _ in range(60):
            x, y = self.rng.choice(roads)
            if (x, y) in self.occ:
                continue
            if abs(x - rx) + abs(y - ry) < config.CAR_SPAWN_MIN_ROBOT_DIST:
                continue
            car = Car(x, y)
            self.cars.append(car)
            self.occ[(x, y)] = car
            self._choose(car, self._search(car.pos))
            return car
        return None

    def _remove(self, car):
        car.alive = False
        if self.occ.get(car.pos) is car:
            del self.occ[car.pos]
        if car in self.cars:
            self.cars.remove(car)

    def on_tile_damaged(self, x, y):
        """A car sitting on a tile that just got damaged is wrecked."""
        car = self.occ.get((x, y))
        if car is not None:
            self._remove(car)

    # --- pathfinding -------------------------------------------------------
    def _search(self, start):
        """BFS over road tiles from start. Idle (trapped) cars block tiles.

        Returns {tile: parent_tile}; its keys are every reachable tile.
        """
        blocked = {c.pos for c in self.cars if c.idle and c.pos != start}
        if self.robot_pos is not None:
            blocked.add(self.robot_pos)  # the robot counts as a blocked road
        blocked.discard(start)
        parent = {start: None}
        queue = deque([start])
        while queue:
            cx, cy = queue.popleft()
            for dx, dy in DIRS:
                n = (cx + dx, cy + dy)
                if n in parent or n in blocked or not self.grid.is_road(*n):
                    continue
                parent[n] = (cx, cy)
                queue.append(n)
        return parent

    @staticmethod
    def _path(parent, dest):
        path = []
        cur = dest
        while parent[cur] is not None:
            path.append(cur)
            cur = parent[cur]
        path.reverse()
        return path

    def _set_idle(self, car):
        car.idle = True
        car.path = []
        car.retry = config.CAR_RETRY_SECONDS

    def _choose(self, car, parent):
        """Pick a random reachable destination, or go idle if none exist."""
        candidates = [t for t in parent if t != car.pos]
        if not candidates:
            car.dest = None
            self._set_idle(car)
            return
        car.dest = self.rng.choice(candidates)
        car.path = self._path(parent, car.dest)
        car.idle = False
        car.wait = 0.0
        car.seen_version = self.grid.version

    def _reroute(self, car):
        """Recompute the route to the current destination (idle if none)."""
        parent = self._search(car.pos)
        if car.dest is None or car.dest == car.pos:
            self._choose(car, parent)
        elif car.dest in parent:
            car.path = self._path(parent, car.dest)
            car.idle = False
            car.wait = 0.0
            car.seen_version = self.grid.version
        else:
            self._set_idle(car)

    def _detour(self, car):
        """Try a new route to the same destination around the robot. True if found."""
        if car.dest is None:
            return False
        parent = self._search(car.pos)
        if car.dest not in parent:
            return False
        car.path = self._path(parent, car.dest)
        car.seen_version = self.grid.version
        return True

    # --- update ------------------------------------------------------------
    def update(self, dt, robot_pos, hot):
        """Advance all cars. Returns tiles where a car met the robot head-on."""
        self.robot_pos = robot_pos
        contacts = []
        cars = self.cars[:]
        self.rng.shuffle(cars)

        for car in cars:
            if not car.alive:
                continue

            if car.idle:
                car.retry -= dt
                if car.retry <= 0:
                    self._reroute(car)
                continue

            # Damage somewhere on the map: recompute if our route is cut.
            if car.seen_version != self.grid.version:
                car.seen_version = self.grid.version
                if any(not self.grid.is_road(*t) for t in car.path):
                    self.reroutes += 1
                    self._reroute(car)
                    if car.idle:
                        continue

            car.timer += dt
            if car.timer < config.CAR_STEP_SECONDS:
                continue

            if not car.path:  # arrived
                car.dest = None
                self._reroute(car)
                if car.idle or not car.path:
                    continue

            nxt = car.path[0]
            other = self.occ.get(nxt)
            if nxt == robot_pos:
                # Robot in the way: it gets stunned, the car routes around it.
                # If there's no way around, the car waits (no damage either way).
                contacts.append(nxt)
                if not self._detour(car):
                    car.wait += dt
                    if car.wait > config.CAR_PATIENCE:
                        car.dest = None
                        self._reroute(car)
            elif other is None:
                self._move(car, nxt)
            elif not other.idle and other.path and other.path[0] == car.pos:
                self._swap(car, other)  # head-on in a one-tile road: pass through
            else:
                car.wait += dt
                if car.wait > config.CAR_PATIENCE:
                    car.dest = None  # give up, pick somewhere else
                    self._reroute(car)

        self._spawn_replacements(dt, robot_pos, hot)
        return contacts

    def _move(self, car, nxt):
        del self.occ[car.pos]
        car.x, car.y = nxt
        self.occ[nxt] = car
        car.path.pop(0)
        car.timer = 0.0
        car.wait = 0.0

    def _swap(self, a, b):
        pa, pb = a.pos, b.pos
        a.x, a.y = pb
        b.x, b.y = pa
        self.occ[pa] = b
        self.occ[pb] = a
        a.path.pop(0)
        b.path.pop(0)
        a.timer = b.timer = 0.0
        a.wait = b.wait = 0.0

    def _spawn_replacements(self, dt, robot_pos, hot):
        active = sum(1 for c in self.cars if not c.idle)
        target = config.CAR_COUNT_HOT if hot else config.CAR_COUNT
        interval = config.CAR_SPAWN_INTERVAL_HOT if hot else config.CAR_SPAWN_INTERVAL
        self.spawn_timer = min(self.spawn_timer + dt, interval)
        if (
            active < target
            and len(self.cars) < config.CAR_MAX
            and self.spawn_timer >= interval
        ):
            self._spawn(robot_pos)
            self.spawn_timer = 0.0
