"""Synthesized sound effects. No audio files; everything is generated in code.

If no audio device is available the module goes silent instead of crashing.
"""
import math
import random
import time
from array import array

import pygame

import config

RATE = 22050


def _tone(freq, dur, vol=0.5, wave="sine", slide=0.0):
    """One decaying tone. slide = Hz change over the tone's length."""
    n = int(RATE * dur)
    out = array("h")
    phase = 0.0
    for i in range(n):
        t = i / n
        phase += 2 * math.pi * (freq + slide * t) / RATE
        if wave == "square":
            s = 1.0 if math.sin(phase) >= 0 else -1.0
        elif wave == "noise":
            s = random.uniform(-1.0, 1.0)
        else:
            s = math.sin(phase)
        out.append(int(32767 * vol * s * (1.0 - t)))
    return out


def _seq(*parts):
    out = array("h")
    for p in parts:
        out.extend(p)
    return out


def _mix(a, b):
    """Overlay two tones (sum, clipped)."""
    n = max(len(a), len(b))
    out = array("h")
    for i in range(n):
        v = (a[i] if i < len(a) else 0) + (b[i] if i < len(b) else 0)
        out.append(max(-32767, min(32767, v)))
    return out


def _build():
    return {
        "break": _mix(_tone(0, 0.09, 0.5, "noise"), _tone(130, 0.1, 0.5)),
        "heat": _tone(240, 0.2, 0.3, "square", slide=-140),
        "fence": _mix(_tone(0, 0.14, 0.6, "noise"), _tone(90, 0.14, 0.5)),
        "stun": _mix(_tone(210, 0.28, 0.35, "square", slide=-130), _tone(0, 0.06, 0.4, "noise")),
        "delivered": _seq(_tone(440, 0.09, 0.4), _tone(523, 0.14, 0.4)),
        "delivered_clean": _seq(
            _tone(523, 0.08, 0.4), _tone(659, 0.08, 0.4), _tone(784, 0.18, 0.45)
        ),
        "hot": _seq(
            _tone(600, 0.2, 0.3, "square", slide=300), _tone(900, 0.2, 0.3, "square", slide=-300)
        ),
        "tick": _tone(880, 0.06, 0.3, "square"),
        "busted": _tone(420, 0.7, 0.45, "square", slide=-340),
        "timeup": _seq(_tone(784, 0.12, 0.4), _tone(659, 0.12, 0.4), _tone(523, 0.35, 0.45)),
    }


# Minimum seconds between plays of the same sound (stops walking from spamming).
_COOLDOWN = {"break": 0.06, "heat": 0.1, "tick": 0.3}


class Audio:
    def __init__(self):
        self.enabled = False
        self.muted = False
        self.sounds = {}
        self._last = {}
        if not config.AUDIO_ENABLED:
            return
        try:
            pygame.mixer.init(frequency=RATE, size=-16, channels=1, buffer=512)
            for name, samples in _build().items():
                sound = pygame.mixer.Sound(buffer=samples.tobytes())
                sound.set_volume(config.AUDIO_VOLUME)
                self.sounds[name] = sound
            self.enabled = True
        except (pygame.error, OSError):
            self.enabled = False  # no audio device: stay silent

    def toggle_mute(self):
        self.muted = not self.muted

    def play(self, name):
        if not self.enabled or self.muted or name not in self.sounds:
            return
        now = time.monotonic()
        if now - self._last.get(name, 0.0) < _COOLDOWN.get(name, 0.0):
            return
        self._last[name] = now
        self.sounds[name].play()
