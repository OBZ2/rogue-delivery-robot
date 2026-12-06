"""Delivery target spawning and delivery timer. No pygame."""
import config


class Goal:
    def __init__(self, rng):
        self.rng = rng
        self.target = None
        self.elapsed = 0.0
        self.deliveries = 0
        self.last_time = None
        self.best_time = None
        self.total_time = 0.0
        # Set whenever the robot damages anything during the current delivery.
        self.damaged_this_delivery = False

    @property
    def average_time(self):
        return self.total_time / self.deliveries if self.deliveries else None

    def mark_damaged(self):
        self.damaged_this_delivery = True

    def update(self, dt):
        self.elapsed += dt

    def complete(self):
        """Call when the robot reaches the target. Returns (time, was_clean)."""
        time_taken = self.elapsed
        clean = not self.damaged_this_delivery
        self.deliveries += 1
        self.last_time = time_taken
        if self.best_time is None or time_taken < self.best_time:
            self.best_time = time_taken
        self.total_time += time_taken
        return time_taken, clean

    def spawn(self, grid, robot_pos, traffic):
        """Place a new target on a free road tile and reset the delivery state."""
        roads = grid.road_tiles()
        rx, ry = robot_pos
        for min_dist in (config.GOAL_MIN_DISTANCE, config.GOAL_MIN_DISTANCE // 2, 0):
            options = [
                (x, y)
                for (x, y) in roads
                if abs(x - rx) + abs(y - ry) >= min_dist
                and traffic.car_at(x, y) is None
                and (x, y) != self.target
            ]
            if options:
                self.target = self.rng.choice(options)
                break
        self.elapsed = 0.0
        self.damaged_this_delivery = False
