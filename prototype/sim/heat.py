"""Heat value and gain/decay rules. No pygame."""
import config


class Heat:
    def __init__(self):
        self.value = 0.0
        self.since_damage = 0.0  # seconds since the last new damage

    def add_damage(self, new_area=True):
        """Any damage resets the cooling delay; only a new damage area adds heat."""
        if new_area:
            self.value = min(config.HEAT_MAX, self.value + config.HEAT_PER_DAMAGE)
        self.since_damage = 0.0

    def on_delivery(self, clean):
        if clean:
            self.value = max(0.0, self.value + config.HEAT_CLEAN_DELIVERY)

    @property
    def is_hot(self):
        return self.value > config.HEAT_HOT_THRESHOLD

    def update(self, dt):
        """Passive cooling: after a quiet spell, heat slowly falls."""
        self.since_damage += dt
        if self.since_damage >= config.HEAT_DECAY_DELAY:
            self.value = max(0.0, self.value - config.HEAT_DECAY_PER_SECOND * dt)
