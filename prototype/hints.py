"""First-time hints. Each hint shows once per launch, one at a time. No pygame."""
import config


class Hints:
    def __init__(self):
        self.seen = set()
        self.queue = []
        self.current = None
        self.timer = 0.0

    def trigger(self, key, text):
        """Queue a hint the first time its key fires; later calls are ignored."""
        if key in self.seen:
            return
        self.seen.add(key)
        self.queue.append(text)

    def update(self, dt):
        if self.current is not None:
            self.timer -= dt
            if self.timer <= 0:
                self.current = None
        if self.current is None and self.queue:
            self.current = self.queue.pop(0)
            self.timer = config.HINT_SECONDS

    def dismiss(self):
        self.current = None
