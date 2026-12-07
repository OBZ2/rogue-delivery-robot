"""Composes the sim systems and wires their events together. No pygame.

The world records plain-data events (name, dict) that the UI and audio layers
read with pop_events(). Nothing in sim/ knows about drawing or sound.
"""
import math
import random

import config
from sim.goal import Goal
from sim.grid import Grid, WALKABLE_SHORTCUTS
from sim.heat import Heat
from sim.robot import DIRS, Robot
from sim.score import Score
from sim.traffic import Traffic


class World:
    def __init__(self, seed=None, tutorial=False):
        self.tutorial = tutorial  # scripted scenes: no timer, no busting, no random goals
        self.rng = random.Random(seed)
        self.grid = Grid()
        self.robot = Robot(*config.ROBOT_START)
        self.traffic = Traffic(self.grid, self.rng)
        self.heat = Heat()
        self.goal = Goal(self.rng)
        self.score = Score()
        self.flash = 0.0           # "+delivered" flash, counts down from 1.0
        self.flash_clean = True
        self.run_elapsed = 0.0
        self.caught_timer = 0.0    # seconds heat has been held at max
        self.over = None           # None while playing, else "BUSTED" / "TIME'S UP"
        self.events = []
        self._last_reroutes = 0
        self._was_hot = False
        self._last_tick = None
        if not tutorial:
            self.traffic.populate(self.robot.pos)
            self.goal.spawn(self.grid, self.robot.pos, self.traffic)

    def setup_scene(self, step):
        """Tutorial: reset to a fresh city with the robot, goal, heat and cars of one step."""
        version = self.grid.version
        self.grid = Grid()
        self.grid.version = version + 1  # forces the renderer to redraw the tiles
        self.traffic = Traffic(self.grid, self.rng)
        self._last_reroutes = 0
        self.robot = Robot(*step["robot"])
        self.heat = Heat()
        self.heat.value = step["heat"]
        self.goal.target = step["goal"]
        self.goal.elapsed = 0.0
        self.goal.damaged_this_delivery = False
        self.traffic.robot_pos = self.robot.pos
        for _ in range(step["cars"]):
            self.traffic._spawn(self.robot.pos)
        self.events.clear()

    # --- events ------------------------------------------------------------
    def emit(self, name, **data):
        self.events.append((name, data))

    def pop_events(self):
        events, self.events = self.events, []
        return events

    # --- queries -----------------------------------------------------------
    @property
    def time_left(self):
        return max(0.0, config.RUN_SECONDS - self.run_elapsed)

    @property
    def busted_in(self):
        """Seconds until busted, or None if heat isn't maxed."""
        if self.caught_timer <= 0:
            return None
        return max(0.0, config.HEAT_CAUGHT_SECONDS - self.caught_timer)

    # --- input -------------------------------------------------------------
    def move_robot(self, dx, dy):
        if self.over:
            return
        for x, y, old in self.robot.try_move(dx, dy, self.grid, self.traffic):
            self._on_damage(x, y, old)
            if old in WALKABLE_SHORTCUTS:
                self._maybe_debris(x, y)

    # --- damage ------------------------------------------------------------
    def _on_damage(self, x, y, old):
        """Any new damaged tile caused by the robot: heat + damage flag + wrecks.

        Heat is per damage *area*: a tile touching existing damage joins that
        area for free; a tile with no damaged neighbor starts a new area (+heat).
        """
        # The tile itself is already DAMAGED, so only its neighbors count here.
        new_area = not self.grid.touches_damage(x, y)
        self.heat.add_damage(new_area=new_area)
        self.goal.mark_damaged()
        self.traffic.on_tile_damaged(x, y)
        self.emit("damage", x=x, y=y, old=old, new_area=new_area)

    def _maybe_debris(self, x, y):
        if config.ROAD_DEBRIS_CHANCE <= 0:
            return
        roads = [
            (x + dx, y + dy)
            for dx, dy in DIRS
            if self.grid.is_road(x + dx, y + dy)
            and (x + dx, y + dy) != self.robot.pos
        ]
        if roads and self.rng.random() < config.ROAD_DEBRIS_CHANCE:
            rx, ry = self.rng.choice(roads)
            old = self.grid.damage(rx, ry)
            if old is not None:
                self._on_damage(rx, ry, old)

    # --- update ------------------------------------------------------------
    def update(self, dt):
        if self.over:
            return  # run is finished; the world freezes until restart
        self.robot.update(dt)

        if self.traffic.update(dt, self.robot.pos, self.heat.is_hot):
            # A car met the robot: robot is stunned, nothing gets damaged.
            if self.robot.stun():
                self.emit("stun", x=self.robot.x, y=self.robot.y)
        if self.traffic.reroutes > self._last_reroutes:
            self._last_reroutes = self.traffic.reroutes
            self.emit("reroute")

        self.goal.update(dt)
        self.heat.update(dt)
        self.flash = max(0.0, self.flash - dt)

        if self.heat.is_hot and not self._was_hot:
            self.emit("hot")
        self._was_hot = self.heat.is_hot

        if self.robot.pos == self.goal.target:
            time_taken, clean = self.goal.complete()
            points = self.score.award(time_taken, clean, self.heat.value)  # heat before cooling
            self.heat.on_delivery(clean)
            self.flash = 1.0
            self.flash_clean = clean
            self.emit("delivered", x=self.robot.x, y=self.robot.y, points=points, clean=clean)
            if self.tutorial:
                self.goal.target = None  # the tutorial places the next goal itself
            else:
                self.goal.spawn(self.grid, self.robot.pos, self.traffic)

        if self.tutorial:
            return  # no timer or busting while learning
        # Run end: busted (heat held at max) or out of time.
        self.run_elapsed += dt
        if self.heat.value >= config.HEAT_MAX:
            self.caught_timer += dt
        else:
            self.caught_timer = 0.0

        remaining = self.busted_in
        if remaining is None:
            self._last_tick = None
        else:
            tick = math.ceil(remaining)
            if tick != self._last_tick:
                self._last_tick = tick
                self.emit("tick", n=tick)

        if self.caught_timer >= config.HEAT_CAUGHT_SECONDS:
            self.over = "BUSTED"
        elif self.run_elapsed >= config.RUN_SECONDS:
            self.over = "TIME'S UP"
        if self.over:
            self.emit("over", reason=self.over)
