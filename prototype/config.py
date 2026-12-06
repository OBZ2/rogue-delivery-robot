"""All tunable numbers live here. No pygame imports."""

# --- Grid / window ---------------------------------------------------------
GRID_W = 30
GRID_H = 20
TILE = 32
HUD_H = 64
SCREEN_W = GRID_W * TILE
SCREEN_H = GRID_H * TILE + HUD_H
FPS = 60

# --- Robot (seconds per tile step) -----------------------------------------
ROBOT_START = (4, 4)
ROBOT_STEP_ROAD = 0.09
ROBOT_STEP_WALK = 0.14      # sidewalk / park
ROBOT_STEP_DAMAGED = 0.30   # damaged tiles are slow
ROBOT_STEP_FENCE = 0.25     # time spent breaking a fence
ROBOT_STUN_SECONDS = 0.5    # frozen when a car runs into the robot
ROBOT_STUN_GRACE = 1.0      # immune to another stun for this long afterwards

# --- Goal ------------------------------------------------------------------
GOAL_MIN_DISTANCE = 10      # min manhattan distance from robot when spawning

# --- Traffic ---------------------------------------------------------------
CAR_COUNT = 14              # active cars when heat is normal
CAR_COUNT_HOT = 28          # active cars when heat > HEAT_HOT_THRESHOLD
CAR_MAX = 60                # hard cap, idle cars included
CAR_STEP_SECONDS = 0.28     # seconds per tile
CAR_PATIENCE = 2.0          # seconds blocked before picking a new destination
CAR_RETRY_SECONDS = 5.0     # idle (trapped) cars recheck for a path this often
CAR_SPAWN_INTERVAL = 3.0    # seconds between replacement spawns
CAR_SPAWN_INTERVAL_HOT = 1.0
CAR_SPAWN_MIN_ROBOT_DIST = 5

# Chance that damaging a sidewalk/park tile also wrecks an adjacent road tile.
# 0.0 = spec as written (shortcuts never affect traffic directly).
# 0.3 = shortcuts regularly wreck adjacent road tiles (current setting).
ROAD_DEBRIS_CHANCE = 0.3

# --- Heat ------------------------------------------------------------------
HEAT_MAX = 100
HEAT_PER_DAMAGE = 10        # per new damage AREA (connected damaged tiles = one area)
HEAT_CLEAN_DELIVERY = -15
HEAT_DECAY_DELAY = 5.0      # seconds without new damage before heat starts falling
HEAT_DECAY_PER_SECOND = 1.0 # passive cooling once the delay has passed
HEAT_WARN_THRESHOLD = 40    # bar turns yellow
HEAT_HOT_THRESHOLD = 70     # bar turns red, traffic ramps up

# --- Run end ---------------------------------------------------------------
RUN_SECONDS = 180               # time limit; final score is the result
HEAT_CAUGHT_SECONDS = 8.0       # heat held at max this long = busted, run over

# --- Score -----------------------------------------------------------------
# points = (max(SCORE_MIN_BASE, SCORE_BASE - SCORE_TIME_PENALTY * seconds)
#           + SCORE_CLEAN_BONUS if clean) * (1 + heat / HEAT_MAX * SCORE_HEAT_BONUS)
SCORE_BASE = 100
SCORE_TIME_PENALTY = 3.0    # points lost per second of delivery time
SCORE_MIN_BASE = 10
SCORE_CLEAN_BONUS = 50
SCORE_HEAT_BONUS = 1.0      # at heat 100 the multiplier is 1 + this (x2.0)

# --- Audio / guide ---------------------------------------------------------
AUDIO_ENABLED = True
AUDIO_VOLUME = 0.6          # master volume, 0.0 - 1.0 (M key mutes)
HINT_SECONDS = 5.0          # how long each first-time hint stays on screen
HINT_SHORTCUT_DISTANCE = 12 # target this far (manhattan) triggers the shortcut tip

# --- Colors (r, g, b) ------------------------------------------------------
COLOR_BG = (20, 20, 24)
COLOR_ROAD = (50, 50, 56)
COLOR_SIDEWALK = (170, 170, 175)
COLOR_PARK = (60, 150, 70)
COLOR_BUILDING = (8, 8, 10)
COLOR_DAMAGED = (150, 55, 40)
COLOR_FENCE = (225, 190, 40)
COLOR_ROBOT = (60, 210, 230)
COLOR_GOAL = (255, 215, 60)
COLOR_CAR = (235, 130, 40)
COLOR_CAR_IDLE = (150, 100, 170)
COLOR_PATH = (90, 130, 190)
COLOR_HUD_BG = (28, 28, 34)
COLOR_TEXT = (230, 230, 235)
COLOR_HEAT_OK = (70, 190, 90)
COLOR_HEAT_WARN = (235, 200, 50)
COLOR_HEAT_HOT = (225, 65, 55)
