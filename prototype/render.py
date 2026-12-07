"""Draws the grid, cars, robot, HUD, guide screens. Reads state only; never mutates it."""
import math

import pygame

import config
import touch as touch_mod
from sim.grid import Tile

T = config.TILE

TILE_COLORS = {
    Tile.ROAD: config.COLOR_ROAD,
    Tile.SIDEWALK: config.COLOR_SIDEWALK,
    Tile.PARK: config.COLOR_PARK,
    Tile.BUILDING: config.COLOR_BUILDING,
    Tile.DAMAGED: config.COLOR_DAMAGED,
    Tile.FENCE: config.COLOR_SIDEWALK,
}

DIM_TEXT = (150, 150, 160)


def _tile_rect(x, y):
    return pygame.Rect(x * T, config.HUD_H + y * T, T, T)


def _center(x, y):
    return (x * T + T // 2, config.HUD_H + y * T + T // 2)


def _how_to_rows(full=False):
    """Title screen shows the short list. Hold-H shows every rule, one short line each."""
    if not full:
        return [
            ("goal", "Drive to the gold circle. Faster = more points."),
            ("walk", "Cut through parks and sidewalks to save time."),
            ("damaged", "But they break for good, and breaking adds HEAT."),
            ("busted", "Heat maxed out = BUSTED. Clean deliveries cool it."),
        ]
    return [
        ("robot", "You're the cyan robot. Move with WASD or arrows."),
        ("goal", "Reach the gold circle. Faster = more points."),
        ("walk", "Parks and sidewalks are shortcuts."),
        ("damaged", "Shortcuts break for good. Cars must go around."),
        ("heat", f"Each new break adds HEAT. Over {config.HEAT_HOT_THRESHOLD} = more traffic."),
        ("fence", "Boxed in? Walk into a yellow fence to break out."),
        ("clean", "Deliver without breaking anything: bonus, less heat."),
        ("busted", f"Max heat for {config.HEAT_CAUGHT_SECONDS:.0f}s = BUSTED. "
                   f"A run lasts {config.RUN_SECONDS // 60} min."),
    ]


class Renderer:
    def __init__(self, screen):
        self.screen = screen
        self.font = pygame.font.SysFont(None, 24)
        self.row_font = pygame.font.SysFont(None, 27)
        self.big_font = pygame.font.SysFont(None, 40)
        self.how_font = pygame.font.SysFont(None, 36)
        self.huge_font = pygame.font.SysFont(None, 84)
        self.grid_surface = pygame.Surface((config.SCREEN_W, config.SCREEN_H))
        self._grid_version = -1
        self.vignette = self._make_vignette()

    def _make_vignette(self):
        h = config.GRID_H * T
        surf = pygame.Surface((config.SCREEN_W, h), pygame.SRCALPHA)
        for i in range(22):
            alpha = int(170 * (1 - i / 22) ** 2)
            pygame.draw.rect(surf, (225, 40, 30, alpha),
                             pygame.Rect(0, 0, config.SCREEN_W, h).inflate(-4 * i, -4 * i), 4)
        return surf

    # --- grid (cached, rebuilt when damage changes) --------------------------
    def _rebuild_grid(self, grid):
        s = self.grid_surface
        s.fill(config.COLOR_BG)
        for y in range(grid.height):
            for x in range(grid.width):
                tile = grid.tile(x, y)
                rect = _tile_rect(x, y)
                pygame.draw.rect(s, TILE_COLORS[tile], rect)
                if tile == Tile.FENCE:
                    pygame.draw.rect(s, config.COLOR_FENCE, rect.inflate(-4, -4), 3)
                    pygame.draw.line(s, config.COLOR_FENCE, rect.midleft, rect.midright, 3)
                elif tile == Tile.DAMAGED:
                    pygame.draw.line(s, (90, 30, 20), rect.topleft, rect.bottomright, 2)
                    pygame.draw.line(s, (90, 30, 20), rect.topright, rect.bottomleft, 2)
                    if (x, y) in grid.broken_roads:
                        self._warning_marker(s, rect)
                elif tile == Tile.ROAD:
                    pygame.draw.rect(s, (44, 44, 50), rect, 1)
        self._grid_version = grid.version

    @staticmethod
    def _warning_marker(surface, rect):
        """Yellow warning triangle on a wrecked road tile."""
        cx = rect.centerx
        pts = [(cx, rect.top + 5), (rect.left + 5, rect.bottom - 6), (rect.right - 5, rect.bottom - 6)]
        pygame.draw.polygon(surface, (245, 205, 40), pts)
        pygame.draw.polygon(surface, (60, 40, 0), pts, 2)
        pygame.draw.line(surface, (60, 40, 0), (cx, rect.top + 13), (cx, rect.bottom - 13), 2)
        pygame.draw.circle(surface, (60, 40, 0), (cx, rect.bottom - 10), 1)

    # --- main draw -----------------------------------------------------------
    def draw(self, world, debug=False, effects=None, hints=None, help_card=False, tutorial=None, touch=None):
        screen = self.screen
        if self._grid_version != world.grid.version:
            self._rebuild_grid(world.grid)
        screen.blit(self.grid_surface, (0, 0))

        if debug:
            self._draw_paths(world)
        self._draw_goal(world)
        self._draw_cars(world)
        self._draw_robot(world)
        if effects is not None:
            effects.draw(screen)
        self._draw_vignette(world)
        self._draw_hud(world)
        self._draw_flash(world)
        if tutorial is not None:
            self._draw_tutorial(tutorial)
        elif hints is not None:
            self._draw_hint(hints)
        self._draw_game_over(world)
        if touch is not None and not help_card:
            self._draw_touch(touch)
        if help_card:
            self._draw_card("HOW TO PLAY", "Release H to continue", overlay=True)
        pygame.display.flip()

    def draw_title(self):
        self._draw_card("ROGUE DELIVERY ROBOT", "Press any key or tap to start", overlay=False,
                        tagline="WASD or arrows to move. Hold H any time for help.")
        pygame.display.flip()

    def draw_ready(self):
        """Shown after the tutorial: the rules that need a real run to see."""
        self._draw_card("READY FOR A REAL RUN?", "Press any key or tap to start", overlay=False,
                        tagline="Same city, no hand-holding.", rows=[
            ("goal", "Deliver as many as you can before time runs out."),
            ("heat", f"Over {config.HEAT_HOT_THRESHOLD} heat, way more cars show up."),
            ("fence", "Boxed in by cars? Walk into a yellow fence."),
            ("busted", f"Max heat for {config.HEAT_CAUGHT_SECONDS:.0f}s = BUSTED. "
                       f"Runs last {config.RUN_SECONDS // 60} min."),
        ])
        pygame.display.flip()

    def _draw_tutorial(self, tutorial):
        """Instruction banner at the bottom of the map (narrow: the touch pad sits on the right)."""
        panel = pygame.Surface((touch_mod.BANNER_W, touch_mod.BANNER_H), pygame.SRCALPHA)
        pygame.draw.rect(panel, (10, 10, 16, 235), panel.get_rect(), border_radius=12)
        pygame.draw.rect(panel, config.COLOR_GOAL, panel.get_rect(), 2, border_radius=12)
        panel.blit(self.font.render(f"{tutorial.label}    Enter = skip", True, DIM_TEXT), (16, 8))
        skip = pygame.Rect(panel.get_width() - 100, 6, 90, 28)
        pygame.draw.rect(panel, (60, 60, 70), skip, border_radius=6)
        label = self.font.render("SKIP", True, config.COLOR_TEXT)
        panel.blit(label, (skip.centerx - label.get_width() // 2, skip.centery - label.get_height() // 2))
        y = 40
        for line in self._wrap(tutorial.text, self.row_font, panel.get_width() - 32):
            panel.blit(self.row_font.render(line, True, config.COLOR_TEXT), (16, y))
            y += 26
        self.screen.blit(panel, (40, config.SCREEN_H - touch_mod.BANNER_H - 12))

    @staticmethod
    def _wrap(text, font, width):
        lines, cur = [], ""
        for word in text.split():
            trial = f"{cur} {word}".strip()
            if font.size(trial)[0] <= width:
                cur = trial
            else:
                lines.append(cur)
                cur = word
        return lines + [cur]

    def _draw_touch(self, touch):
        """Translucent d-pad and help button."""
        layer = pygame.Surface((config.SCREEN_W, config.SCREEN_H), pygame.SRCALPHA)
        arrows = {"up": (0, -1), "down": (0, 1), "left": (-1, 0), "right": (1, 0)}
        for name, rect in touch.rects.items():
            pressed = touch.direction == arrows[name]
            pygame.draw.rect(layer, (255, 255, 255, 120 if pressed else 55), rect, border_radius=12)
            pygame.draw.rect(layer, (255, 255, 255, 150), rect, 2, border_radius=12)
            ux, uy = arrows[name]
            cx, cy = rect.center
            tip = (cx + ux * 16, cy + uy * 16)
            a = (cx - ux * 10 - uy * 14, cy - uy * 10 - ux * 14)
            b = (cx - ux * 10 + uy * 14, cy - uy * 10 + ux * 14)
            pygame.draw.polygon(layer, (255, 255, 255, 220), [tip, a, b])
        hc = touch_mod.HELP_CENTER
        pygame.draw.circle(layer, (255, 255, 255, 120 if touch.help_held else 55), hc, touch_mod.HELP_R)
        pygame.draw.circle(layer, (255, 255, 255, 150), hc, touch_mod.HELP_R, 2)
        q = self.big_font.render("?", True, (255, 255, 255))
        layer.blit(q, (hc[0] - q.get_width() // 2, hc[1] - q.get_height() // 2))
        self.screen.blit(layer, (0, 0))

    # --- world layers --------------------------------------------------------
    def _draw_paths(self, world):
        for car in world.traffic.cars:
            if car.idle or not car.path:
                continue
            points = [_center(*car.pos)] + [_center(*t) for t in car.path]
            if len(points) > 1:
                pygame.draw.lines(self.screen, config.COLOR_PATH, False, points, 1)

    def _draw_goal(self, world):
        if world.goal.target is None:
            return
        cx, cy = _center(*world.goal.target)
        pulse = 2 * math.sin(pygame.time.get_ticks() / 150)
        pygame.draw.circle(self.screen, config.COLOR_GOAL, (cx, cy), int(T * 0.38 + pulse))
        pygame.draw.circle(self.screen, (60, 45, 0), (cx, cy), int(T * 0.38 + pulse), 2)
        self._draw_arrow(world, (cx, cy))

    def _draw_arrow(self, world, goal_px):
        """Gold arrow next to the robot pointing at the target."""
        rx, ry = _center(*world.robot.pos)
        dx, dy = goal_px[0] - rx, goal_px[1] - ry
        dist = math.hypot(dx, dy)
        if dist < T * 3:
            return
        ux, uy = dx / dist, dy / dist
        wobble = 2 * math.sin(pygame.time.get_ticks() / 200)
        px, py = rx + ux * (26 + wobble), ry + uy * (26 + wobble)
        tip = (px + ux * 9, py + uy * 9)
        base = (px - ux * 4, py - uy * 4)
        left = (base[0] - uy * 7, base[1] + ux * 7)
        right = (base[0] + uy * 7, base[1] - ux * 7)
        pygame.draw.polygon(self.screen, config.COLOR_GOAL, [tip, left, right])
        pygame.draw.polygon(self.screen, (60, 45, 0), [tip, left, right], 1)

    def _draw_cars(self, world):
        for car in world.traffic.cars:
            color = config.COLOR_CAR_IDLE if car.idle else config.COLOR_CAR
            rect = _tile_rect(*car.pos).inflate(-8, -8)
            pygame.draw.rect(self.screen, color, rect, border_radius=4)
            pygame.draw.rect(self.screen, (30, 20, 10), rect, 1, border_radius=4)

    def _draw_robot(self, world):
        rect = _tile_rect(*world.robot.pos).inflate(-6, -6)
        stunned = world.robot.stunned
        color = (255, 255, 255) if stunned and (pygame.time.get_ticks() // 80) % 2 else config.COLOR_ROBOT
        pygame.draw.rect(self.screen, color, rect, border_radius=6)
        pygame.draw.rect(self.screen, (10, 60, 70), rect, 2, border_radius=6)
        if stunned:
            radius = int(T * 0.7 + 3 * math.sin(pygame.time.get_ticks() / 60))
            pygame.draw.circle(self.screen, (255, 255, 255), rect.center, radius, 2)
        if world.robot.is_stuck(world.grid, world.traffic):
            label = self.font.render("STUCK - walk into a fence to break it", True, config.COLOR_FENCE)
            self.screen.blit(label, (config.SCREEN_W // 2 - label.get_width() // 2, config.HUD_H + 6))

    def _draw_vignette(self, world):
        """Pulsing red screen edge while heat is above the hot threshold."""
        heat = world.heat.value
        if heat <= config.HEAT_HOT_THRESHOLD:
            return
        over = (heat - config.HEAT_HOT_THRESHOLD) / (config.HEAT_MAX - config.HEAT_HOT_THRESHOLD)
        pulse = 0.65 + 0.35 * math.sin(pygame.time.get_ticks() / 220)
        self.vignette.set_alpha(int(255 * (0.45 + 0.55 * over) * pulse))
        self.screen.blit(self.vignette, (0, config.HUD_H))

    # --- HUD -----------------------------------------------------------------
    def _draw_hud(self, world):
        screen = self.screen
        pygame.draw.rect(screen, config.COLOR_HUD_BG, (0, 0, config.SCREEN_W, config.HUD_H))

        heat = world.heat.value
        if heat > config.HEAT_HOT_THRESHOLD:
            heat_color = config.COLOR_HEAT_HOT
        elif heat > config.HEAT_WARN_THRESHOLD:
            heat_color = config.COLOR_HEAT_WARN
        else:
            heat_color = config.COLOR_HEAT_OK
        bar = pygame.Rect(70, 12, 220, 18)
        pygame.draw.rect(screen, (60, 60, 68), bar)
        fill = bar.copy()
        fill.width = int(bar.width * heat / config.HEAT_MAX)
        pygame.draw.rect(screen, heat_color, fill)
        pygame.draw.rect(screen, config.COLOR_TEXT, bar, 1)
        self._text("HEAT", (12, 12))
        self._text(f"{int(heat)}", (bar.right + 8, 12))

        # Busted countdown, flashing under the heat bar while heat is maxed.
        busted_in = world.busted_in
        if busted_in is not None and not world.over:
            flash = (pygame.time.get_ticks() // 250) % 2
            color = config.COLOR_HEAT_HOT if flash else config.COLOR_TEXT
            self._text(f"BUSTED IN {busted_in:.1f}s", (70, 38), color)

        goal = world.goal
        self._text(f"Delivery {goal.elapsed:5.1f}s", (350, 12))
        last = f"{goal.last_time:.1f}s" if goal.last_time is not None else "-"
        self._text(f"Score {world.score.total}", (500, 12), config.COLOR_GOAL)
        self._text(f"Del {goal.deliveries}  Last {last}", (620, 12))
        left = int(world.time_left + 0.999)
        clock_color = config.COLOR_HEAT_HOT if left <= 20 else config.COLOR_TEXT
        clock = self.font.render(f"Left {left // 60}:{left % 60:02d}", True, clock_color)
        screen.blit(clock, (config.SCREEN_W - clock.get_width() - 12, 12))
        hint = self.font.render("WASD move  H help  F fullscreen  Tab debug  M mute  R restart", True, DIM_TEXT)
        screen.blit(hint, (config.SCREEN_W - hint.get_width() - 12, 38))

    def _draw_flash(self, world):
        if world.flash <= 0:
            return
        points = world.score.last_award
        text = f"+{points} clean!" if world.flash_clean else f"+{points}"
        color = config.COLOR_HEAT_OK if world.flash_clean else config.COLOR_HEAT_WARN
        label = self.big_font.render(text, True, color)
        label.set_alpha(int(255 * min(1.0, world.flash * 2)))
        x = config.SCREEN_W // 2 - label.get_width() // 2
        y = config.HUD_H + 30 - int((1.0 - world.flash) * 20)
        self.screen.blit(label, (x, y))

    def _draw_hint(self, hints):
        """Bottom banner with the current first-time hint, fading in and out."""
        if hints.current is None:
            return
        fade = min(1.0, hints.timer / 0.4, (config.HINT_SECONDS - hints.timer) / 0.3 + 0.01)
        fade = max(0.0, min(1.0, fade))
        label = self.row_font.render(hints.current, True, config.COLOR_TEXT)
        panel = pygame.Surface((label.get_width() + 36, label.get_height() + 18), pygame.SRCALPHA)
        pygame.draw.rect(panel, (15, 15, 22, 225), panel.get_rect(), border_radius=10)
        pygame.draw.rect(panel, config.COLOR_GOAL, panel.get_rect(), 2, border_radius=10)
        panel.blit(label, (18, 9))
        panel.set_alpha(int(255 * fade))
        x = config.SCREEN_W // 2 - panel.get_width() // 2
        y = config.SCREEN_H - panel.get_height() - 16
        self.screen.blit(panel, (x, y))

    def _draw_game_over(self, world):
        if not world.over:
            return
        shade = pygame.Surface((config.SCREEN_W, config.SCREEN_H), pygame.SRCALPHA)
        shade.fill((0, 0, 0, 170))
        self.screen.blit(shade, (0, 0))
        goal = world.goal
        best = f"{goal.best_time:.1f}s" if goal.best_time is not None else "-"
        avg = f"{goal.average_time:.1f}s" if goal.average_time is not None else "-"
        title_color = config.COLOR_HEAT_HOT if world.over == "BUSTED" else config.COLOR_GOAL
        lines = [
            (self.huge_font, world.over, title_color),
            (self.big_font, f"Final score  {world.score.total}", config.COLOR_TEXT),
            (self.font, f"Deliveries {goal.deliveries}    Best {best}    Avg {avg}", config.COLOR_TEXT),
            (self.font, "Press R or tap to restart", (160, 160, 170)),
        ]
        y = config.SCREEN_H // 2 - 100
        for font, text, color in lines:
            label = font.render(text, True, color)
            self.screen.blit(label, (config.SCREEN_W // 2 - label.get_width() // 2, y))
            y += label.get_height() + 14

    # --- guide card (title screen + hold-H overlay) ----------------------------
    def _draw_card(self, title, footer, overlay, tagline=None, rows=None):
        screen = self.screen
        if overlay:
            shade = pygame.Surface((config.SCREEN_W, config.SCREEN_H), pygame.SRCALPHA)
            shade.fill((8, 8, 14, 235))
            screen.blit(shade, (0, 0))
        else:
            screen.fill(config.COLOR_BG)

        label = self.huge_font.render(title, True, config.COLOR_GOAL)
        if label.get_width() > config.SCREEN_W - 40:  # long title: use the smaller font
            label = self.big_font.render(title, True, config.COLOR_GOAL)
        y = 40
        screen.blit(label, (config.SCREEN_W // 2 - label.get_width() // 2, y))
        y += label.get_height() + 8
        if tagline:
            tag = self.row_font.render(tagline, True, DIM_TEXT)
            screen.blit(tag, (config.SCREEN_W // 2 - tag.get_width() // 2, y))
        full = overlay  # hold-H card lists every rule; title stays short
        y = 140 if full else 200
        step = 58 if full else 90
        font = self.row_font if full else self.how_font

        for kind, text in (rows or _how_to_rows(full)):
            icon = pygame.Rect(70, y, 34, 34)
            self._icon(kind, icon)
            screen.blit(font.render(text, True, config.COLOR_TEXT), (124, y + 6))
            y += step

        flash = 0.55 + 0.45 * math.sin(pygame.time.get_ticks() / 280)
        foot = self.big_font.render(footer, True, config.COLOR_TEXT)
        foot.set_alpha(int(255 * flash))
        screen.blit(foot, (config.SCREEN_W // 2 - foot.get_width() // 2, config.SCREEN_H - 62))

    def _icon(self, kind, r):
        s = self.screen
        if kind == "robot":
            pygame.draw.rect(s, config.COLOR_ROBOT, r.inflate(-6, -6), border_radius=6)
            pygame.draw.rect(s, (10, 60, 70), r.inflate(-6, -6), 2, border_radius=6)
        elif kind == "goal":
            pygame.draw.circle(s, config.COLOR_GOAL, r.center, 14)
            pygame.draw.circle(s, (60, 45, 0), r.center, 14, 2)
        elif kind == "walk":
            pygame.draw.rect(s, config.COLOR_SIDEWALK, pygame.Rect(r.left, r.top, 17, 34))
            pygame.draw.rect(s, config.COLOR_PARK, pygame.Rect(r.left + 17, r.top, 17, 34))
        elif kind == "damaged":
            pygame.draw.rect(s, config.COLOR_DAMAGED, r)
            pygame.draw.line(s, (90, 30, 20), r.topleft, r.bottomright, 2)
            pygame.draw.line(s, (90, 30, 20), r.topright, r.bottomleft, 2)
        elif kind == "heat":
            pygame.draw.rect(s, (60, 60, 68), r.inflate(0, -18))
            pygame.draw.rect(s, config.COLOR_HEAT_HOT, pygame.Rect(r.left, r.top + 9, 24, 16))
            pygame.draw.rect(s, config.COLOR_TEXT, r.inflate(0, -18), 1)
        elif kind == "fence":
            pygame.draw.rect(s, config.COLOR_SIDEWALK, r)
            pygame.draw.rect(s, config.COLOR_FENCE, r.inflate(-4, -4), 3)
            pygame.draw.line(s, config.COLOR_FENCE, r.midleft, r.midright, 3)
        elif kind == "clean":
            pygame.draw.circle(s, config.COLOR_HEAT_OK, r.center, 15)
            pygame.draw.lines(s, (10, 40, 15), False,
                              [(r.left + 9, r.centery), (r.centerx - 2, r.bottom - 10),
                               (r.right - 8, r.top + 10)], 4)
        elif kind == "busted":
            pygame.draw.circle(s, config.COLOR_HEAT_HOT, r.center, 15)
            pygame.draw.line(s, (255, 255, 255), (r.centerx, r.top + 8), (r.centerx, r.centery + 3), 4)
            pygame.draw.circle(s, (255, 255, 255), (r.centerx, r.bottom - 9), 2)

    def _text(self, text, pos, color=config.COLOR_TEXT):
        self.screen.blit(self.font.render(text, True, color), pos)
