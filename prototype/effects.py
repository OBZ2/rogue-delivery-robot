"""Short-lived visual effects (popups, particles) driven by sim events."""
import math
import random

import pygame

import config
from sim.grid import Tile

T = config.TILE


def _px(x, y):
    """Screen position of a tile's center."""
    return (x * T + T // 2, config.HUD_H + y * T + T // 2)


class Effects:
    def __init__(self):
        self.font = pygame.font.SysFont(None, 26)
        self.popups = []     # dicts: x, y, text, color, age, life
        self.particles = []  # dicts: x, y, vx, vy, age, life, color, size

    def clear(self):
        self.popups.clear()
        self.particles.clear()

    # --- spawning -------------------------------------------------------------
    def _popup(self, pos, text, color, life=1.1):
        self.popups.append({"x": pos[0], "y": pos[1] - 10, "text": text,
                            "color": color, "age": 0.0, "life": life})

    def _burst(self, pos, color, count, speed=70, life=0.55, size=4):
        for _ in range(count):
            angle = random.uniform(0, 2 * math.pi)
            v = random.uniform(speed * 0.4, speed)
            self.particles.append({
                "x": pos[0], "y": pos[1],
                "vx": math.cos(angle) * v, "vy": math.sin(angle) * v,
                "age": 0.0, "life": life * random.uniform(0.7, 1.2),
                "color": color, "size": size,
            })

    def handle(self, name, data):
        if name == "damage":
            pos = _px(data["x"], data["y"])
            old = data["old"]
            if old == Tile.ROAD:
                self._popup(pos, "ROAD WRECKED", (255, 170, 60), life=1.4)
                self._burst(pos, (255, 150, 50), 16, speed=110, size=5)
            elif old == Tile.FENCE:
                self._popup(pos, "FENCE BROKEN", config.COLOR_FENCE)
                self._burst(pos, config.COLOR_FENCE, 12, speed=90)
            else:
                self._burst(pos, (190, 170, 150), 7)
            if data["new_area"]:
                self._popup((pos[0], pos[1] - 18), f"+{config.HEAT_PER_DAMAGE} HEAT",
                            config.COLOR_HEAT_HOT)
        elif name == "delivered":
            pos = _px(data["x"], data["y"])
            self._burst(pos, config.COLOR_GOAL, 22, speed=130, life=0.8, size=5)
            if data["clean"]:
                self._burst(pos, config.COLOR_HEAT_OK, 10, speed=100, life=0.8)
        elif name == "stun":
            pos = _px(data["x"], data["y"])
            self._popup(pos, "STUNNED!", (255, 255, 255))
            self._burst(pos, (255, 255, 255), 8, speed=80, life=0.4, size=3)

    # --- update / draw ----------------------------------------------------------
    def update(self, dt):
        for p in self.popups:
            p["age"] += dt
            p["y"] -= 38 * dt
        self.popups = [p for p in self.popups if p["age"] < p["life"]]
        for q in self.particles:
            q["age"] += dt
            q["x"] += q["vx"] * dt
            q["y"] += q["vy"] * dt
            q["vx"] *= 0.94
            q["vy"] *= 0.94
        self.particles = [q for q in self.particles if q["age"] < q["life"]]

    def draw(self, screen):
        for q in self.particles:
            k = 1.0 - q["age"] / q["life"]
            r = max(1, int(q["size"] * k))
            pygame.draw.circle(screen, q["color"], (int(q["x"]), int(q["y"])), r)
        for p in self.popups:
            k = p["age"] / p["life"]
            label = self.font.render(p["text"], True, p["color"])
            shadow = self.font.render(p["text"], True, (0, 0, 0))
            alpha = int(255 * (1.0 - k * k))
            label.set_alpha(alpha)
            shadow.set_alpha(alpha)
            pos = (int(p["x"] - label.get_width() / 2), int(p["y"]))
            screen.blit(shadow, (pos[0] + 1, pos[1] + 1))
            screen.blit(label, pos)
