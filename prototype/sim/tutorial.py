"""Guided tutorial: a few scripted mini-missions on the real map. No pygame.

Each step drops the robot and goal at fixed spots and gives one instruction.
The player learns by doing; the banner text changes when they do the thing.
Coordinates match DEFAULT_LAYOUT in grid.py (roads: cols 4/14/24, rows 4/10/16;
the park at cols 16-22, rows 0-1 is a shortcut between road col 14 and col 24).
"""

CHEER_SECONDS = 1.3

STEPS = [
    {
        "robot": (4, 4), "goal": (10, 4), "heat": 0, "cars": 0,
        "text": "Drive to the gold circle. Use WASD, the arrow keys, or the on-screen pad.",
        "cheer": "Nice! Faster deliveries score more points.",
    },
    {
        "robot": (14, 1), "goal": (24, 1), "heat": 0, "cars": 0,
        "text": "The road is a long way round. Cut straight through the park!",
        "after_damage": "Faster! But broken tiles stay broken, and it added HEAT (top left).",
        "cheer": "Shortcuts are quick, but they heat things up.",
    },
    {
        "robot": (24, 4), "goal": (24, 10), "heat": 50, "cars": 0,
        "text": "Heat is high. Deliver WITHOUT breaking anything to cool it down.",
        "cheer": "Clean delivery: heat down, bonus points!",
    },
    {
        "robot": (4, 10), "goal": (4, 16), "heat": 0, "cars": 4,
        "text": "Cars stun you if they hit you. Dodge them and reach the circle.",
        "cheer": "You're ready.",
    },
]


class Tutorial:
    def __init__(self):
        self.index = -1
        self.cheer = 0.0
        self.cheer_text = ""
        self.damaged = False
        self.done = False

    @property
    def total(self):
        return len(STEPS)

    @property
    def label(self):
        return f"TUTORIAL {min(self.index + 1, self.total)}/{self.total}"

    @property
    def text(self):
        if self.cheer > 0:
            return self.cheer_text
        step = STEPS[self.index]
        if self.damaged and "after_damage" in step:
            return step["after_damage"]
        return step["text"]

    # --- flow ----------------------------------------------------------------
    def start(self, world):
        self.index = -1
        self.done = False
        self._next(world)

    def _next(self, world):
        self.index += 1
        self.cheer = 0.0
        self.damaged = False
        if self.index >= self.total:
            self.done = True
            return
        world.setup_scene(STEPS[self.index])

    def skip(self):
        self.done = True

    def update(self, dt, world, events):
        """Advance on delivery; after a short cheer, load the next step."""
        if self.done:
            return
        if self.cheer > 0:
            self.cheer -= dt
            if self.cheer <= 0:
                self._next(world)
            return
        for name, _ in events:
            if name == "damage":
                self.damaged = True
            elif name == "delivered":
                self.cheer = CHEER_SECONDS
                self.cheer_text = STEPS[self.index]["cheer"]
                return
