# Neon Racers

A simple arcade racing game built with **Godot 4.3**, set on a neon-lit night road.
Race a hovering hot hatch from the start line to the finish along a winding 4-lane
road with curves, straights and hills, past checkpoints. Dodge oncoming traffic,
beat the AI rivals, drift for boosts and save your nitro for the right moment.
There are **10 built-in levels** that get longer and busier as you go, a **level
select** screen that remembers your **best time and best placement** per level, and
an in-game **level creator** so you can build and play your own tracks. Plays with
a keyboard on desktop or with touch controls on Android phones and tablets.

## Controls

### Keyboard

| Key | Action |
|-----|--------|
| **W** / **↑** | Throttle |
| **S** / **↓** | Brake |
| **A** / **←**, **D** / **→** | Steer across the lanes (a tap nudges, holding builds to full lock) |
| **SPACE** (or **SHIFT**) + steer | Drift; release to boost |
| **E** (or **ENTER**) | Fire a nitro charge |
| **ESC** | Back one screen (race → level select → start screen) |

### Touch (mobile mode)

| Button | Where | Action |
|--------|-------|--------|
| **Steering bar** | bottom left (left thumb) | Neon slider: put your thumb on it and slide left/right; the further from the centre, the sharper the turn. Let go to straighten up |
| **GAS** | bottom right (right thumb) | Throttle |
| **BRAKE** | right, next to GAS | Brake |
| **DRIFT** + steer | right, above BRAKE | Drift; let go to boost |
| **NITRO** | right, above GAS | Fire a nitro charge (the button shows how many you have) |
| **II** | top right | Back one screen (the Android back button does the same) |

Controls are multitouch: steer with one thumb while holding GAS (or firing NITRO)
with the other. Once your thumb is on the steering bar it keeps steering even if
it slips off the bar, until you lift it. On the start screen the Android back button quits the app.

**Mobile mode** is on automatically in phone/tablet builds (Android) and can be
toggled with the *Mobile mode (touch controls)* switch on the start screen. On
desktop, mouse clicks act as touches (`emulate_touch_from_mouse`), so you can try the
touch layout without a phone.

## Screens and flow

```
Start screen  →  Level select  →  Race
                     │
                     └──  + Create Level  →  Level creator  →  Playtest / Save
```

- **Start screen** — title, mobile-mode toggle and a **Start** button that opens the
  level select. The player car slowly rotates on a neon turntable in the corner.
- **Level select** — every built-in level plus your own saved levels, each showing its
  best time and placement. Pick one to race, or press **+ CREATE LEVEL** to build one.
- **Race** — the generic race scene (`scenes/race.tscn`) drives whichever level you
  picked. Finishing records your best time and placement. **ESC / II** returns to the
  level select.
- **Level creator** — the grid-based track editor (see below). **Back** returns to the
  level select.

## Game mechanics

### Race rules
- **Point to point**: the road runs from a START gate to a FINISH gate (checkered
  white/magenta bar). There are no laps.
- A **3-2-1-GO** countdown holds every car on the grid. You start at the back, behind
  the rivals.
- **Checkpoints** (cyan gates) along the way; passing one flashes your split time.
  The number of checkpoints comes from the level file.
- The HUD shows race time, checkpoints passed, race position (`POS 4/16` on level 10),
  speed in km/h, nitro charges and DRIFT / BOOST / NITRO!! status.
- Crossing the finish line shows your finishing place and time, **saves it as your
  record for that level**, then every car brakes to a stop on the run-off straight.

### Driving
- **Speed**: in world units per second (1 unit ≈ 1 m, the road is 24 wide; km/h on
  the HUD = speed × 5.4). You start from standstill. Throttle is punchy and tapers off
  toward a ~250 km/h top speed. Let go and drag slows you to a ~43 km/h crawl. The
  brake is strong.
- **Steering**: the car follows the road; steering moves it sideways across the
  4 lanes. Steering input eases in: tapping a key nudges the car, holding builds to
  full lock in about 0.3 s, and letting go or reversing eases out twice as fast. The
  touch bar is analog, with a gentle curve so small thumb movements give fine
  corrections. Sideways speed then builds smoothly and carries a little momentum;
  counter-steer catches quicker, and you get slightly more steering at higher speed.
- **Body motion**: the car follows the road over hills (nose up on climbs, down on
  descents). On top of that the nose points along the actual direction of travel
  (exaggerated for arcade feel), the body banks into turns, squats on throttle and
  dives on the brake, and the car hovers with a gentle bob.
- **Walls**: hitting a road edge bounces you back with a small speed loss and a
  camera jolt; gently leaning on it just slides you along without losing speed.

### Drift boost
- Hold **SPACE** (or SHIFT) while steering above ~110 km/h to drift: the tail swings
  out further, steering gets slidier and the thrusters pulse.
- Release after at least 0.5 s (`DRIFT READY` in the HUD) for a **boost** up to
  ~350 km/h. Longer drifts give longer boosts (about 1 to 2.2 s).

### Nitro
- **Nitro stars**: spinning gold neon stars sit on the road (3 in level 1, 4 on later
  levels). Some are in the **oncoming lanes**, so grabbing them means crossing into
  traffic.
- Drive through a star to collect a charge (carry up to 3). A collected star takes
  25 s to come back. Choosing when to grab and when to burn is the strategy.
- Press **E** (or ENTER) to burn a charge: 2.2 s of thrust up to ~450 km/h, a much
  wider field of view, camera rumble, nose lift and blazing thrusters.
- **Nitro speed lines** appear only while nitro burns: ~110 neon dashes laid along the
  road ahead stream toward the car and bend with its curves and hills.
- Hitting traffic cancels the burn (and any drift boost).

### Rivals, traffic and collisions
- **Rivals**: AI racers going your way on the two right lanes (3 in level 1, up to 12
  on level 10). They rubber-band (push harder when you're ahead, ease off with a big
  lead), pull out to overtake slower cars (including you) when the other lane is clear,
  otherwise tuck in behind, and swap lanes now and then. They lean and point their nose
  into lane changes like the player car. Throttle alone gives a photo finish on the
  early levels; use drift boosts and nitro to win clearly on the busy ones.
- **Oncoming traffic**: white sedans drive towards you in the two left lanes (4 in
  level 1, up to 13 on level 10) and swap lanes occasionally, never right in front of
  you. When one reaches the start of the road it reappears ~260 units ahead of you.
- **Hits**: touching a car shoves you sideways and costs speed (30% from a rival,
  55% head-on with oncoming traffic), shakes the camera and pushes the other car
  aside. A short cooldown prevents repeat hits.

### Camera
- Low, close arcade chase cam that stays locked to the car at any speed.
- Widens its field of view and pulls back as you speed up (more on boost, most on
  nitro), trails slightly to the side so the car swings in frame on lane changes,
  rolls with the car's bank and shakes on impacts.

## Tracks and levels

### The 10 built-in levels
Levels get progressively longer and busier. Each is a JSON file in `levels/`:

| Level | Name | Track length | Turns | Rivals | Oncoming traffic |
|-------|------|--------------|-------|--------|------------------|
| 1 | Neon Valley | 1,435 | 9 | 3 | 4 |
| 2 | Neon Valley 2 | 1,610 | 13 | 4 | 5 |
| 3 | Neon Valley 3 | 1,965 | 16 | 5 | 6 |
| 4 | Neon Valley 4 | 2,499 | 19 | 6 | 7 |
| 5 | Neon Valley 5 | 3,212 | 22 | 7 | 8 |
| 6 | Neon Valley 6 | 4,103 | 25 | 8 | 9 |
| 7 | Neon Valley 7 | 5,177 | 28 | 9 | 10 |
| 8 | Neon Valley 8 | 6,424 | 31 | 10 | 11 |
| 9 | Neon Valley 9 | 7,850 | 34 | 11 | 12 |
| 10 | Neon Valley 10 | 9,462 | 37 | 12 | 13 |

(Length is in road units, ≈ metres. Level 10 is a ~13-car field over ~9,500 units.)

### Road pieces
Every track is a list of standard road pieces laid end to end
(`scripts/track/road_pieces.gd`):

| Piece | Length | Turn | Rise |
|-------|--------|------|------|
| `straight` | 60 | 0° | 0 |
| `light_left` / `light_right` | 70 | -35° / +35° | 0 |
| `sharp_left` / `sharp_right` | 55 | -90° / +90° | 0 |
| `hill_up` / `hill_down` | 60 | 0° | +5 / -5 |

Any field can be overridden per entry, e.g. `{"piece": "straight", "length": 120}`
or a climbing curve `{"piece": "light_left", "rise": 4}`. Turns spread evenly over
the piece. Rises are eased in and out (smoothstep), so crests and dips are smooth.
Keep turn radius (length ÷ turn in radians) above ~30, or the inside of a 24-wide
road folds over itself.

### Level files
A level is a JSON file. Only `pieces` is required; everything else falls back to the
defaults in `scripts/track/level_data.gd`:

```json
{
	"name": "Neon Valley",
	"description": "Optional text shown on the level select button.",
	"start_s": 40,                   // start line, units from the beginning of the road
	"runoff": 90,                    // straight added after the finish to stop on
	"checkpoints": [0.25, 0.5, 0.75],// fractions of the race (0 = start, 1 = finish)
	"pieces": [{"piece": "straight", "length": 90}, {"piece": "light_right"}, ...],
	"player": {"s": 18, "lane": 3},
	"rivals": [{"s": 34, "lane": 9, "speed": 41, "color": "#40ff59"}, ...],
	"traffic": [{"at": 0.15, "lane": -3, "speed": 24}, ...],
	"nitro": [{"at": 0.2, "lane": 9}, ...],
	"lamp_spacing": 110
}
```
(Real JSON has no comments; they're only here to explain the fields.)

- Positions along the road are `s` (units from the start of the road) or `at`
  (fraction of the race).
- Lanes are sideways offsets: `-9` / `-3` are the oncoming lanes on the left; `3` /
  `9` go your way.
- Speeds are units per second (46 = player top speed).
- `description` is optional and only used by the level select / creator UI.

### Adding a built-in level
Built-in levels are just JSON files, so adding one is two steps:
1. Copy an existing file, e.g. `levels/level_3.json` → `levels/level_11.json`, and
   change the pieces, checkpoints, cars and stars.
2. It appears in the level select automatically — `LevelRecords.level_paths()` scans
   `res://levels/` for `level_*.json` and sorts them by number. No scene file is
   needed: every level runs through the generic `scenes/race.tscn`, which reads the
   chosen file from `GameSettings.selected_level`.

`levels/*.json` is included in the Android export (`include_filter` in
`export_presets.cfg`).

## Level select and records

### Level select screen (`scenes/level_select.tscn`)
- Lists every built-in level, then a **YOUR LEVELS** section with your saved tracks.
- Each button shows the level name and its record: `Best: 1:08.42 · 1ST place`, or
  `No record yet`. A level's `description` shows as the button tooltip.
- **+ CREATE LEVEL** opens the level creator. **ESC / II** (or Android back) returns
  to the start screen.

### Best time & placement records (`scripts/core/level_records.gd`)
- Finishing a race calls `LevelRecords.record(level_file, finish_time, place)`.
- Records are saved to local storage at `user://level_records.json`, keyed by the
  level file name (`level_1`, `level_2`, …). Only the **lowest time** and the
  **best placement** (1st = best) are kept, so a record improves only when you beat
  it.
- The same helper exposes `LevelRecords.level_paths()` (built-in levels) and
  `LevelRecords.user_level_paths()` (your saved levels).

## Level creator (`scenes/level_creator.tscn`)

Build your own track on a grid:

- **Grid map** — a 12×6 grid of squares.
- **Pick a piece, then click a square** — choose a road piece from the colour-coded
  palette (Straight, Light L/R, Sharp L/R, Hill Up/Down), then click any square to
  place it. Clicking a filled square with a different piece selected **replaces** it.
- **Erase** — the red Erase tool removes a piece from a square.
- **Name & description** — both are saved with the level (the description shows as the
  level-select tooltip).
- **Live info** — a readout of how many pieces and roughly how many metres of track
  the current grid makes.
- **Playtest** — runs the current grid immediately from a scratch file
  (`user://playtest_level.json`) without cluttering your saved levels.
- **Save** — writes the level to **`user://your_levels/<name>.json`**, a folder
  separate from the built-in `levels/`. Saved levels appear under **YOUR LEVELS** in
  the level select and are fully playable (and get their own records).
- **Clear all** empties the grid; **Back** returns to the level select.

User levels store `name`, `description` and `pieces`; the rest of the race settings
use the `LevelData` defaults, so a created track always plays.

## Look and world

### Start screen (`scenes/start_screen.tscn`)
- Dark purple background, "Neon Racers" title in neon cyan, and a **Start** button
  that opens the level select (keyboard focus starts on it, so ENTER/SPACE works).
- *Mobile mode (touch controls)* toggle.
- Controls hint in the bottom left: keyboard controls, or touch controls when mobile
  mode is on.
- The player car slowly rotating and hovering on a magenta neon turntable in the
  bottom-right corner (a 3D `SubViewport` built with the same car builder as the race).

### Race (generic `scenes/race.tscn`)
Everything is generated from the level file when the race loads:

- **Road**: 4 lanes (2 per direction) with a shiny dark surface.
  - Glowing neon edge strips: magenta on the left, cyan on the right.
  - A solid white centre line between the two directions, and dashed white dividers
    between lanes going the same way.
  - Dark verges with embankment walls down to the ground, so hills look like raised
    road.
  - Built in 80-unit chunks for culling and lighting.
- **Fences**: posts with double rails on both sides, topped with neon strips in the
  same colour as that side's edge strip.
- **Overhead lights**: lamp posts every ~110 units, alternating sides. Each has a
  glowing head, a spotlight, neon edges on the post and arm, and a white neon rim
  around the head.
- **Gates**: START (white), CHECKPOINT gates (cyan) and FINISH (checkered), each with
  a floating label.
- **Cars** (built by `scripts/cars/car_builder.gd` from the shapes in
  `scripts/cars/car_shapes.gd`): body meshes lofted from side-profile control points.
  - Black glossy paint with glass windows under a "floating" black roof.
  - Neon feature lines, swept-back headlights and tail lights.
  - Glowing disc thrusters where the wheels would be.
  - **Player**: Chevy Bolt EV / VW Golf hot-hatch shape (short nose, steep
    windshield, tall greenhouse, straight window line, near-vertical hatch). Blue
    roof rail and window frames, purple shoulder and rocker, red GTI-style grille
    stripe, wrap-around red tail lights, cyan thrusters.
  - **AI**: Tesla Model S-style long, low fastback sedans. Rivals glow in their own
    colour; oncoming cars are white with amber thrusters.
- **Sky**: night-sky gradient, 350 stars on a dome and a large moon. The dome follows
  the camera, so it never runs out on a long road.
- **Atmosphere**: fog, bloom/glow, filmic tonemapping.

### Tuning
Gameplay numbers are constants at the top of each script:

| Where | Constants | What they control |
|-------|-----------|-------------------|
| `race/player_car.gd` | `SPEED_MAX`, `SPEED_BOOST`, `SPEED_NITRO` | Top speed normally, on drift boost and on nitro |
| `race/player_car.gd` | `ACCEL`, `BRAKE`, `DRAG` | Throttle, brake and coasting slowdown |
| `race/player_car.gd` | `STEER_SPEED`, `STEER_RESPONSE`, `GRIP` | Sideways speed, how fast it builds, how fast it dies |
| `race/player_car.gd` | `STEER_RAMP_IN`, `STEER_RAMP_OUT`, `STEER_CURVE` | How quickly key steering eases in/out; response curve for analog (touch) steering |
| `ui/touch_controls.gd` | `STEER_BAR`, `STEER_DEADZONE` | Steering bar size/position and the straight-ahead zone in its middle |
| `race/player_car.gd` | `DRIFT_CHARGE_MIN`, `BOOST_TIME`, `NITRO_TIME`, `NITRO_MAX` | Drift and nitro |
| `race/nitro.gd` | `NITRO_RESPAWN`, `LINE_COUNT` | Star respawn time, speed-line density |
| `race/ai_traffic.gd` | `HIT_ALONG`, `HIT_ACROSS`, `RESPAWN_AHEAD` | Collision box, oncoming respawn distance |
| `race/race.gd` | `COUNTDOWN` | Countdown length |
| `track/road_pieces.gd` | `PIECES` | Standard piece sizes |
| `levels/*.json` | everything else | Track layout, checkpoints, rivals, traffic, stars |

## Project structure

The code is split into small, single-purpose files, so each one is easy to read and
change on its own, including with a local AI model.

```
neonRacer/
├── project.godot              # Godot 4.3 project config (main scene: start screen,
│                              #   landscape, canvas_items stretch, touch settings)
├── export_presets.cfg         # Android export preset (debug APK -> build/)
├── icon.svg                   # App icon (neon hatchback on a night road)
├── levels/
│   └── level_1.json … level_10.json   # The 10 built-in levels
├── scenes/
│   ├── start_screen.tscn      # Menu: title + Start button (rest added by script)
│   ├── level_select.tscn      # Level list with records + Create Level button
│   ├── level_creator.tscn     # Grid-based track editor
│   ├── race.tscn              # Generic race scene (reads GameSettings.selected_level)
│   └── level_1.tscn           # Legacy shortcut that loads level_1.json directly
├── scripts/
│   ├── core/
│   │   ├── game_settings.gd   # Mobile-mode flag, input actions, selected_level
│   │   ├── level_records.gd   # Best time/placement + level & user-level paths
│   │   └── neon.gd            # Neon/solid materials, batched tube lines
│   ├── cars/
│   │   ├── car_shapes.gd      # Side-profile shapes: HATCH (player), SEDAN (AI)
│   │   └── car_builder.gd     # Lofts a shape into a neon car with thrusters/lights
│   ├── track/
│   │   ├── road_pieces.gd     # Standard road pieces (straight, turns, hills)
│   │   ├── track_path.gd      # Pieces -> sampled centreline; position(s, lateral)
│   │   ├── level_data.gd      # Load/save level JSON, defaults, race fractions
│   │   ├── road_builder.gd    # Road surface, edges, lines, verges, embankments
│   │   ├── roadside_builder.gd # Fences and overhead lamps
│   │   └── gates_builder.gd   # START / CHECKPOINT / FINISH gates with labels
│   ├── world/
│   │   └── environment_builder.gd # Sky, fog, glow, ground, stars, moon
│   ├── race/
│   │   ├── race.gd            # Level controller: build, countdown, checkpoints,
│   │   │                      #   finish + record saving
│   │   ├── player_car.gd      # Player handling, drift, nitro, walls, placement
│   │   ├── ai_car.gd          # One AI car: state + placement
│   │   ├── ai_traffic.gd      # Rival/traffic decisions, collisions, race position
│   │   ├── nitro.gd           # Nitro stars + nitro speed lines
│   │   ├── chase_camera.gd    # Speed-reactive chase camera
│   │   └── hud.gd             # Status line, centre messages, touch overlay
│   └── ui/
│       ├── start_screen.gd    # Start button, mobile toggle, controls hint, car showcase
│       ├── level_select.gd    # Level list, records display, Create Level button
│       ├── level_creator.gd   # Grid editor: place/replace/erase, name, save, playtest
│       └── touch_controls.gd  # Multitouch steering bar and buttons for mobile mode
├── tools/
│   └── screenshot_tool.gd     # Captures start screen, level select and a race level
├── screenshots/               # Captured game screenshots (dated filenames)
└── .gitignore                 # Excludes the .godot/ cache, *.import, build/, logs
```

How the pieces fit together:
- Scripts reference each other with `const X = preload("res://scripts/...")` (no
  `class_name` globals), so they also work from command-line tools.
- The level select sets `GameSettings.selected_level` and loads the generic
  `scenes/race.tscn`; `race.gd` picks that level up in `_ready` (and clears it).
- `race.gd` loads the level file, builds a `TrackPath` from its pieces, runs the
  builders (environment, road, roadside, gates) and spawns the components (player,
  AI, nitro, camera, HUD). Each frame it calls `drive` / `update` / `follow` on them.
- Everything on the road is addressed by `s` (distance along the road) and `lateral`
  (sideways offset), so hits, overtakes and pickups are simple 1D comparisons.
- Inputs are named actions (`accelerate`, `brake`, `steer_left`, `steer_right`,
  `drift`, `nitro`, `menu`) registered in `core/game_settings.gd`. The keyboard and
  the touch buttons both drive them, so the race code doesn't care which is used.

## Running

Open the project in the Godot 4.3 editor, or run from the command line:

```bash
godot --path .            # launches the start screen
```

### Android

Requirements (set once in the Godot editor under *Editor Settings → Export →
Android*): Android SDK, a JDK (17+), a debug keystore, and the Godot 4.3 export
templates (*Editor → Manage Export Templates*). With those in place, build a signed
debug APK from the command line:

```bash
godot --headless --path . --export-debug "Android" build/neon_racers.apk
adb install -r build/neon_racers.apk   # install on a USB-connected phone
```

Or in the editor: *Project → Export… → Android → Export Project*, or use the
one-click deploy button with a phone connected. The preset builds for arm64-v8a and
armeabi-v7a, runs fullscreen (immersive) in landscape, includes the `levels/*.json`
files and leaves `screenshots/`, `tools/` and `build/` out of the package. The package name is the placeholder
`com.example.neonracers`; change it (and set up a release keystore) before
publishing to the Play Store.

### Taking screenshots

Take fresh screenshots of the start screen, the level select and a race level with:

```bash
DISPLAY=:0 godot --path . --script res://tools/screenshot_tool.gd
```

(Needs a real display; it will not work fully headless.)

## Screenshots

| File | Captured | Shows |
|------|----------|-------|
| `screenshots/start_screen_2026-12-14_10-11-26.png` | 2026-12-14 10:11:26 | Start screen with title and button |
| `screenshots/level_1_2026-12-14_10-11-30.png` | 2026-12-14 10:11:30 | Level 1: player car purple/blue silhouette, green/yellow/teal AI cars, track, lamps, stars |
| `screenshots/start_screen_2026-12-14_10-17-06.png` | 2026-12-14 10:17:06 | Start screen with title and button |
| `screenshots/level_1_2026-12-14_10-17-09.png` | 2026-12-14 10:17:09 | Level 1: Volvo-sedan cars with magnetic thruster lights, close chase cam, AI rivals ahead |
| `screenshots/start_screen_2026-12-14_10-24-17.png` | 2026-12-14 10:24:17 | Start screen with title and button |
| `screenshots/level_1_2026-12-14_10-24-43.png` | 2026-12-14 10:24:43 | Level 1: 4-lane track, solid white divider, oncoming traffic on the left, rivals ahead |
| `screenshots/start_screen_2026-12-14_10-36-12.png` | 2026-12-14 10:36:12 | Start screen with title and button |
| `screenshots/level_1_2026-12-14_10-36-15.png` | 2026-12-14 10:36:15 | Level 1: car reflections on the track, dashed lane dividers, solid center line |
| `screenshots/start_screen_2026-12-14_10-42-15.png` | 2026-12-14 10:42:15 | Start screen with title and button |
| `screenshots/level_1_2026-12-14_10-42-18.png` | 2026-12-14 10:42:18 | Level 1: opaque track, lane markings kept, reflections removed |
| `screenshots/start_screen_2026-12-14_10-58-49.png` | 2026-12-14 10:58:49 | Start screen with title and button |
| `screenshots/level_1_2026-12-14_10-58-53.png` | 2026-12-14 10:58:53 | Level 1: drivable car with HUD timer/laps, checkpoint gates, control hints |
| `screenshots/start_screen_2026-12-14_11-27-59.png` | 2026-12-14 11:27:59 | Start screen with title and button |
| `screenshots/level_1_2026-12-14_11-28-02.png` | 2026-12-14 11:28:02 | Level 1: cars just above the road, low close arcade chase cam |
| `screenshots/start_screen_2026-12-14_11-38-18.png` | 2026-12-14 11:38:18 | Start screen with title and button |
| `screenshots/level_1_2026-12-14_11-38-22.png` | 2026-12-14 11:38:22 | Level 1: rounded Golf-hatchback player car with neon rings |
| `screenshots/start_screen_2026-12-14_12-00-27.png` | 2026-12-14 12:00:27 | Start screen with title and button |
| `screenshots/level_1_2026-12-14_12-00-29.png` | 2026-12-14 12:00:29 | Level 1: Bolt EV / Golf hot-hatch player car with neon feature lines |
| `screenshots/start_screen_2026-12-14_12-13-28.png` | 2026-12-14 12:13:28 | Start screen with title and button |
| `screenshots/level_1_2026-12-14_12-13-30.png` | 2026-12-14 12:13:30 | Level 1: hatchback player car with neon disc thrusters at the wheel positions |
| `screenshots/start_screen_2026-12-14_12-28-17.png` | 2026-12-14 12:28:17 | Start screen with title and button |
| `screenshots/level_1_2026-12-14_12-28-19.png` | 2026-12-14 12:28:19 | Level 1: straight-window hatchback, Model S-style traffic, km/h HUD and drift/boost hint |
| `screenshots/start_screen_2026-12-14_12-33-43.png` | 2026-12-14 12:33:43 | Start screen with title and button |
| `screenshots/level_1_2026-12-14_12-33-45.png` | 2026-12-14 12:33:45 | Level 1: gold nitro stars on the track, nitro charges in the HUD |
| `screenshots/start_screen_2026-12-14_12-38-02.png` | 2026-12-14 12:38:02 | Start screen with title and button |
| `screenshots/level_1_2026-12-14_12-38-04.png` | 2026-12-14 12:38:04 | Level 1: only 3 nitro stars for strategic nitro use |
| `screenshots/start_screen_2026-12-14_12-44-08.png` | 2026-12-14 12:44:08 | Start screen with title and button |
| `screenshots/level_1_2026-12-14_12-44-10.png` | 2026-12-14 12:44:10 | Level 1: lamp posts traced with magenta neon outlines |
| `screenshots/start_screen_2026-12-14_12-58-21.png` | 2026-12-14 12:58:21 | Start screen: keyboard controls hint, mobile mode toggle, rotating player car on a neon turntable |
| `screenshots/level_1_2026-12-14_12-58-23.png` | 2026-12-14 12:58:23 | Level 1 (desktop mode) |
| `screenshots/level_1_mobile_2026-12-14_13-01-24.png` | 2026-12-14 13:01:24 | Level 1 in mobile mode: touch buttons (steer, GAS held, BRAKE, DRIFT, NITRO, pause) |
| `screenshots/start_screen_2026-12-14_13-33-53.png` | 2026-12-14 13:33:53 | Start screen (after splitting the code into small files) |
| `screenshots/level_1_2026-12-14_13-33-56.png` | 2026-12-14 13:33:56 | Level 1 "Neon Valley": countdown on the start grid, START gate, rivals ahead |
| `screenshots/start_screen_2026-12-14_20-57-00.png` | 2026-12-14 20:57:00 | Start screen (Start now opens the level select) |
| `screenshots/level_select_2026-12-14_20-57-00.png` | 2026-12-14 20:57:00 | Level select: all 10 levels with "No record yet" |
| `screenshots/level_10_2026-12-14_20-57-05.png` | 2026-12-14 20:57:05 | Level 10 "Neon Valley 10": 13-car field, POS 8/13 in the HUD |
| `screenshots/level_creator_2026-12-14_21-36-09.png` | 2026-12-14 21:36:09 | Level creator: grid with placed pieces, palette, name + description, track-length readout |
| `screenshots/level_select_2026-12-14_21-36-10.png` | 2026-12-14 21:36:10 | Level select scrolled to the YOUR LEVELS section + Create Level button |
| `screenshots/nitro_start_2026-12-14_22-14-52.png` | 2026-12-14 22:14:52 | Race start: HUD shows NITRO ★☆☆ (you begin with one nitro charge) |
| `screenshots/player_tailights_2026-12-14_22-14-52.png` | 2026-12-14 22:14:52 | Player car rear: tail lights are now a horizontal bar (vertical segment removed) |
| `screenshots/steer_bar_right_2026-12-15_10-42-42.png` | 2026-12-15 10:42:42 | Mobile mode: neon steering bar slid right, car moving across the lanes |
| `screenshots/steer_bar_left_2026-12-15_10-42-42.png` | 2026-12-15 10:42:42 | Mobile mode: steering bar slid left |
| `screenshots/bend_no_chevrons_2026-12-15_10-42-42.png` | 2026-12-15 10:42:42 | Level 1 bend after removing the floating curve chevrons |

## Git structure

- The repo root is the parent folder: `~/Documents/GitHub/local-playground`
- Remote: `https://github.com/kjartan-neon/local-playground.git` (branch `main`)
- `neonRacer/` lives as a subdirectory of that repo; the `.godot/` editor cache
  is ignored via `neonRacer/.gitignore`
- Commit messages follow the existing repo style, e.g. `feat(neonRacer): ...`

## Ideas for next steps

- Obstacles on the track
- Sound and music
- Crash/spin-out effect on contact instead of just slowdown
- Sharing exported level files (export/import `your_levels` JSON)
- More road piece types (banks, tunnels, jumps) for the creator