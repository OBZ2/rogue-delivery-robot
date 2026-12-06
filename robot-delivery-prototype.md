# Robot Delivery Game: Pygame Prototype Spec

## Fantasy
> You're a rogue delivery robot who takes shortcuts through the city, and the city reacts by rerouting traffic and sending repair drones.

## Hypothesis to test
**Is it fun to break the city to go faster, then watch it react?**

The core tension: *every shortcut saves time now but makes the city harder later.*

If the prototype isn't fun with cubes and colors, more features won't fix it.

---

## Scope

### In
- Top-down 2D grid city
- Simple A→B goal
- Shortcut damage (persistent)
- Traffic that reroutes around damage
- Heat meter

### Out (for now)
- Repair drones (heat is only a meter for now)
- Tips, ratings, packages
- Art, sound, menus
- Unity port

---

## The grid
- Size: about 30×20 tiles, 32 px each
- Tile types:

| Tile | Robot can enter? | Cars can enter? | Color |
|---|---|---|---|
| Road | Yes (fast) | Yes | Dark grey |
| Sidewalk | Yes (shortcut) | No | Light grey |
| Park | Yes (shortcut) | No | Green |
| Building | No | No | Black |
| Damaged | Yes (slow) | No (blocked) | Red / brown |
| Fence | Only by breaking it (when stuck) | No | Yellow |

- Start with one hand-made layout (a 2D array in code). Add random generation later.

---

## Systems

### 1. Goal (bare-bones deliveries)
- A target tile spawns on a road.
- Reach it, and a new target spawns somewhere else.
- A timer shows seconds per delivery.
- **Score per delivery:** `(100 - 3 × seconds, min 10, + 50 if clean) × (1 + heat/100)`, using heat on arrival, before cooling. Faster is better, clean pays a bonus, and a hot city multiplies it. All values are in `config.py`.

### 2. Shortcuts & damage
- The robot moves tile by tile (arrow keys / WASD).
- Entering a **sidewalk or park** tile marks it as **damaged**.
- **Car meets robot:** if a car's next tile is the robot's tile, the car treats the robot as a blocked road and reroutes around it (waits only if there is no way around), and the robot is **stunned** for `ROBOT_STUN_SECONDS` (0.5s). No damage, no heat. After a stun the robot is immune for `ROBOT_STUN_GRACE` (1.0s) so it can walk away.
- Roads get damaged only via `ROAD_DEBRIS_CHANCE`: when the robot damages a sidewalk/park tile, an adjacent road tile may also be wrecked.
- **Damage persists.** It never resets on its own in this prototype.
- **Damage flag:** each delivery carries a `damaged_this_delivery` flag. It's set to true whenever the robot damages a tile (including breaking a fence) and reset when a new target spawns. Heat uses it: a delivery is "clean" only if the flag is still false on arrival.
- **Stuck robot:** if cars block every non-damaging way forward, the robot can break an adjacent **fence** tile to escape. The fence becomes **damaged** (+10 heat, sets the damage flag). Fences are placed by hand in the layout, mainly beside road crossings.

### 3. Traffic
- Spawn about 10–20 cars on road tiles.
- Each car picks a random road destination and pathfinds there (BFS or A* on road tiles).
- **Damaged tiles are blocked for cars.** When a car's path hits damage, it recalculates its route.
- If a car can't move (the next tile is occupied), it waits, and jams form naturally.
- **Trapped car:** if damage leaves a car with no route to its destination, it idles in place. It rechecks for a path every `CAR_RETRY_SECONDS` (in `config.py`), so it resumes if the way reopens.
- Cars block the robot (the robot can't enter a tile with a car).

### 4. Heat
- Each new damage **area**: **+10 heat**. Connected damaged tiles (4-neighbors) form one area. A new damaged tile that touches existing damage joins that area for free; a tile with no damaged neighbor starts a new area and costs +10. Any damage still marks the delivery as not clean and resets the cooling delay.
- Each clean delivery (`damaged_this_delivery` is false on arrival): **−15 heat**
- Heat range: 0–100
- **Passive decay:** after `HEAT_DECAY_DELAY` (5s) with no new damage, heat falls by `HEAT_DECAY_PER_SECOND` (1/s). This stops a hot run from being stuck at 100.
- For the prototype, heat only does two things:
  - It's shown as a bar on screen.
  - At high heat (>70), cars get more aggressive: they spawn faster, which means more traffic.

---

## Run end
- **Time limit:** each run lasts `RUN_SECONDS` (180s). When the clock hits 0 the run ends and the final score is the result ("TIME'S UP").
- **Busted:** if heat is held at 100 for `HEAT_CAUGHT_SECONDS` (8s), the run ends early ("BUSTED"). A flashing countdown appears under the heat bar while heat is maxed. Heat dropping below 100 (a clean delivery or passive decay) resets the countdown.
- On game over the world freezes and shows final score, deliveries, best and average delivery time. `R` restarts.

---

## Architecture
Keep the **rules** separate from **Pygame**, so the logic ports to Unity later.

```
/prototype
  main.py          # Pygame loop: input, update, draw
  config.py        # all tunable numbers (heat values, car count, speeds)
  /sim             # NO pygame imports in here
    grid.py        # tiles, types, damage state
    robot.py       # position, movement rules
    traffic.py     # cars, pathfinding, rerouting
    heat.py        # heat value, gain/decay rules
    goal.py        # target spawning, delivery timer
  render.py        # draws the grid, cars, robot, HUD
```

- `sim/` holds plain Python classes, with one `update(dt)` per system.
- `render.py` only reads state; it never changes it.
- Every magic number lives in `config.py` so you can tune without digging through the code.

---

## Feedback (minimum)
- Tile changes color the moment it's damaged
- Heat bar at the top, turning yellow then red as it rises
- Delivery timer plus a "+delivered" flash
- Cars rerouting: optionally draw their path as faint lines (debug toggle with `D`)

---

## Build order
1. Grid + rendering (static map on screen)
2. Robot movement on the grid
3. Goal: target spawns, reach it, timer
4. Damage on sidewalk/park tiles
5. Cars with pathfinding on roads
6. Cars rerouting around damage, plus jams
7. Heat meter + rules
8. **Playtest** (see below)
9. Tune numbers in `config.py`, then playtest again

---

## Playtest questions
After each session, answer honestly:
1. Did I ever **hesitate** before taking a shortcut? (Is the trade-off real?)
2. Did something happen that I **didn't plan**? (Is there emergence?)
3. Did my old damage ever **come back to bite me**? (Does memory matter?)
4. Did I want to play **one more delivery**?

If 1–3 are mostly "no," tweak the rules before adding anything new.

---

## Next, once the core is fun
- Repair drones (chase + repair + cones that block roads)
- Real deliveries: tips, ratings, timers per package
- Port `sim/` logic to Unity C#
