"""Score: faster is better, clean pays a bonus, a hot city multiplies it. No pygame."""
import config


class Score:
    def __init__(self):
        self.total = 0
        self.last_award = 0

    def award(self, delivery_time, clean, heat_value):
        """Score one delivery. Pass heat as it was on arrival, before cooling."""
        base = max(
            config.SCORE_MIN_BASE,
            config.SCORE_BASE - config.SCORE_TIME_PENALTY * delivery_time,
        )
        if clean:
            base += config.SCORE_CLEAN_BONUS
        multiplier = 1.0 + (heat_value / config.HEAT_MAX) * config.SCORE_HEAT_BONUS
        self.last_award = int(round(base * multiplier))
        self.total += self.last_award
        return self.last_award
