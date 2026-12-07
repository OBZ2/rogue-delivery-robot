"""Pygame loop: input, update, draw. Run from this directory: python main.py"""
import asyncio
import sys

import pygame

import config
from audio import Audio
from effects import Effects
from hints import Hints
from render import Renderer
from sim.grid import Tile
from sim.tutorial import Tutorial
from touch import Touch
from sim.world import World

KEY_DIRS = {
    pygame.K_w: (0, -1), pygame.K_UP: (0, -1),
    pygame.K_s: (0, 1), pygame.K_DOWN: (0, 1),
    pygame.K_a: (-1, 0), pygame.K_LEFT: (-1, 0),
    pygame.K_d: (1, 0), pygame.K_RIGHT: (1, 0),
}


class _NoHints:
    seen = set()

    def trigger(self, *args):
        pass


def handle_events(events, effects, hints, audio, quiet=False):
    """Route sim events to visual effects, sounds and first-time hints."""
    for name, data in events:
        effects.handle(name, data)
        if quiet:  # tutorial: the banner teaches, pop-up hints would fight it
            hints = _NoHints()

        if name == "damage":
            audio.play("fence" if data["old"] == Tile.FENCE else "break")
            if data["new_area"]:
                audio.play("heat")
                hints.trigger("damage", f"You broke something! +{config.HEAT_PER_DAMAGE} heat. "
                                        "Tiles touching damage are free.")
            else:
                hints.trigger("damage", "You broke something! Damage is permanent.")
            if data["old"] == Tile.FENCE:
                hints.trigger("fence", "Fence broken. You're free, but it counts as damage.")
        elif name == "reroute":
            hints.trigger("reroute", "Cars can't drive on broken roads. Watch them reroute.")
        elif name == "stun":
            audio.play("stun")
            hints.trigger("stun", "A car hit you: stunned for a moment. Stay off busy roads.")
        elif name == "hot":
            audio.play("hot")
            hints.trigger("hot", f"Heat above {config.HEAT_HOT_THRESHOLD}: traffic is ramping up. "
                                 "Deliver cleanly to cool down.")
        elif name == "delivered":
            audio.play("delivered_clean" if data["clean"] else "delivered")
            hints.trigger("delivered", "Delivered! Clean deliveries pay a bonus and cool heat.")
        elif name == "tick":
            audio.play("tick")
            hints.trigger("busted", f"Heat is maxed! Stop breaking things or you're busted "
                                    f"in {config.HEAT_CAUGHT_SECONDS:.0f}s.")
        elif name == "over":
            audio.play("busted" if data["reason"] == "BUSTED" else "timeup")


def toggle_fullscreen():
    """Toggle fullscreen; ignored if the display doesn't support it."""
    try:
        pygame.display.toggle_fullscreen()
    except pygame.error:
        pass


def check_world_hints(world, hints):
    """Hints driven by world state, not events."""
    # Shortcut tip: a far target, and the player hasn't discovered breaking yet.
    if "shortcut" in hints.seen or "damage" in hints.seen or world.goal.target is None:
        return
    rx, ry = world.robot.pos
    tx, ty = world.goal.target
    if abs(rx - tx) + abs(ry - ty) >= config.HINT_SHORTCUT_DISTANCE:
        hints.trigger("shortcut", "Tip: cutting through a park or sidewalk is faster, "
                                  "but it breaks things.")


async def main():
    pygame.init()
    # SCALED keeps the logical 960x704 canvas and letterboxes it to any window size.
    # RESIZABLE enables the window's native zoom / green fullscreen button.
    screen = pygame.display.set_mode(
        (config.SCREEN_W, config.SCREEN_H), pygame.SCALED | pygame.RESIZABLE
    )
    pygame.display.set_caption("Rogue Delivery Robot - prototype")
    cursor_hidden = False
    clock = pygame.time.Clock()
    renderer = Renderer(screen)
    effects = Effects()
    hints = Hints()
    audio = Audio()

    world = World()
    debug = False
    state = "title"  # title -> tutorial -> ready -> play
    tutorial = Tutorial()
    touch = Touch()
    held = []  # movement keys in press order; the latest wins

    while True:
        for event in pygame.event.get():
            if event.type == pygame.QUIT:
                pygame.quit()
                sys.exit()
            elif touch.handle(event):
                if event.type == pygame.MOUSEBUTTONDOWN and not touch.on_pad:
                    if state == "title":
                        state = "tutorial"
                        world = World(tutorial=True)
                        tutorial.start(world)
                    elif state == "ready":
                        state = "play"
                        world = World()
                        effects.clear()
                        hints.dismiss()
                        held.clear()
                        hints.trigger("start", "Reach the gold circle. The arrow points the way.")
                    elif state == "tutorial" and touch.skip_tapped:
                        tutorial.skip()
                    elif state == "play" and world.over:
                        world = World()
                        effects.clear()
                        hints.dismiss()
                        held.clear()
                    touch.tapped = False
            elif event.type == pygame.KEYDOWN:
                if event.key in (pygame.K_f, pygame.K_F11):
                    toggle_fullscreen()
                    continue
                if event.key == pygame.K_ESCAPE:
                    if pygame.display.is_fullscreen():  # first Esc leaves fullscreen
                        toggle_fullscreen()
                        continue
                    pygame.quit()
                    sys.exit()
                if state == "title":
                    state = "tutorial"
                    world = World(tutorial=True)
                    tutorial.start(world)
                    continue
                if state == "ready":
                    state = "play"
                    world = World()
                    effects.clear()
                    hints.dismiss()
                    held.clear()
                    hints.trigger("start", "Reach the gold circle. The arrow points the way.")
                    continue
                if state == "tutorial" and event.key == pygame.K_RETURN:
                    tutorial.skip()
                    continue
                if event.key == pygame.K_r and state == "play":
                    world = World()
                    effects.clear()
                    hints.dismiss()
                    held.clear()
                elif event.key == pygame.K_m:
                    audio.toggle_mute()
                elif event.key == pygame.K_TAB:  # D is a movement key, so debug is on Tab
                    debug = not debug
                elif event.key in KEY_DIRS:
                    if event.key not in held:
                        held.append(event.key)
            elif event.type == pygame.KEYUP and event.key in held:
                held.remove(event.key)

        # Hide the cursor in fullscreen however it was entered (F key or green button).
        want_hidden = pygame.display.is_fullscreen()
        if want_hidden != cursor_hidden:
            pygame.mouse.set_visible(not want_hidden)
            cursor_hidden = want_hidden

        dt = min(clock.tick(config.FPS) / 1000.0, 0.1)

        if state in ("title", "ready"):
            renderer.draw_title() if state == "title" else renderer.draw_ready()
            await asyncio.sleep(0)  # yield to the browser (no-op on desktop)
            continue
        if state == "tutorial" and tutorial.done:
            state = "ready"
            held.clear()
            continue

        help_card = pygame.key.get_pressed()[pygame.K_h] or touch.help_held
        if not help_card:  # holding H pauses the game while the guide is shown
            if held:
                world.move_robot(*KEY_DIRS[held[-1]])
            elif touch.direction:
                world.move_robot(*touch.direction)
            world.update(dt)
            events = world.pop_events()
            handle_events(events, effects, hints, audio, quiet=state == "tutorial")
            if state == "tutorial":
                tutorial.update(dt, world, events)
            else:
                check_world_hints(world, hints)
                hints.update(dt)
            effects.update(dt)
        renderer.draw(world, debug, effects, hints, help_card,
                      tutorial if state == "tutorial" else None,
                      touch if touch.enabled else None)
        touch.end_frame()
        await asyncio.sleep(0)  # yield to the browser (no-op on desktop)


if __name__ == "__main__":
    asyncio.run(main())
