"""On-screen touch controls: d-pad, hold-for-help button, tap-to-continue. Mouse events only.

Browsers (and SDL) turn finger touches into mouse events, so one code path covers
phones, tablets and desktop mice. The pad is hidden until a touch screen is detected.
"""
import pygame

import config

PAD_CX, PAD_CY, PAD_STEP, PAD_BTN = 845, 585, 64, 60
HELP_CENTER, HELP_R = (909, 452), 26
BANNER_W, BANNER_H = 660, 96
SKIP_RECT = pygame.Rect(40 + BANNER_W - 100, config.SCREEN_H - BANNER_H - 12 + 6, 90, 28)

_DIRS = {
    "up": (0, -1), "down": (0, 1), "left": (-1, 0), "right": (1, 0),
}


def pad_rects():
    c = (PAD_CX, PAD_CY)
    offs = {"up": (0, -PAD_STEP), "down": (0, PAD_STEP),
            "left": (-PAD_STEP, 0), "right": (PAD_STEP, 0)}
    rects = {}
    for name, (ox, oy) in offs.items():
        r = pygame.Rect(0, 0, PAD_BTN, PAD_BTN)
        r.center = (c[0] + ox, c[1] + oy)
        rects[name] = r
    return rects


def detect_touch_screen():
    """True on browsers/devices reporting touch points. Safe to call anywhere."""
    try:
        import platform
        return int(platform.window.navigator.maxTouchPoints) > 0  # pygbag only
    except Exception:
        return False


class Touch:
    def __init__(self):
        self.enabled = detect_touch_screen()
        self.rects = pad_rects()
        self.down = False
        self.pos = (0, 0)
        self.tapped = False  # a fresh press happened this frame
        self.skip_tapped = False

    def handle(self, event):
        """Feed mouse and finger events. Returns True if the event was consumed."""
        if event.type in (pygame.FINGERDOWN, pygame.FINGERMOTION, pygame.FINGERUP):
            self.enabled = True  # a real touch screen
            return True  # positions come from the emulated mouse events
        if event.type == pygame.MOUSEBUTTONDOWN:
            self.down, self.pos, self.tapped = True, event.pos, True
            if SKIP_RECT.collidepoint(event.pos):
                self.skip_tapped = True
            return True
        if event.type == pygame.MOUSEMOTION and self.down:
            self.pos = event.pos
            return True
        if event.type == pygame.MOUSEBUTTONUP:
            self.down = False
            return True
        return False

    def end_frame(self):
        self.tapped = False
        self.skip_tapped = False

    @property
    def direction(self):
        if not (self.enabled and self.down):
            return None
        for name, r in self.rects.items():
            if r.collidepoint(self.pos):
                return _DIRS[name]
        return None

    @property
    def help_held(self):
        if not (self.enabled and self.down):
            return False
        hx, hy = HELP_CENTER
        return (self.pos[0] - hx) ** 2 + (self.pos[1] - hy) ** 2 <= HELP_R ** 2

    @property
    def on_pad(self):
        return self.direction is not None or self.help_held
