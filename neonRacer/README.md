# Neon Racers

A simple arcade racing game built with **Godot 4.3**, set on a neon-lit night track.

## Current state

### Start screen (`scenes/start_screen.tscn`)
- Dark purple background
- "Neon Racers" title in neon cyan
- **Start** button that loads Level 1

### Level 1 (`scenes/level_1.tscn`)
Everything is generated procedurally in `scripts/level_1.gd`, so the track shape,
colors and counts are easy to tweak via the constants at the top of the script:

- **Track**: 4-lane oval racing surface (2 lanes per direction) with a shiny dark
  material, glowing neon edge strips (magenta outside, cyan inside), a solid white
  center line between opposite directions and dashed white dividers between lanes
  going the same way
- **Fences**: posts with double rails on both sides, topped with matching neon strips
- **Overhead lights**: 8 lamp posts with glowing lamp heads and spotlights over the track
- **Cars**: boxy old-Volvo-sedan shape (low slab body + upright greenhouse cabin),
  black glossy paint, neon silhouette outlines, headlights and tail lights, and
  magnetic thruster glow discs where the wheels would have been
- **Player car**: rounded VW Golf-hatchback shape (ellipsoid body + cabin hugged by
  purple/blue neon rings), red tail lights, cyan thrusters; hovers just above the
  road surface and a low, close arcade chase cam keeps it big in frame. The AI cars
  keep the boxy Volvo-sedan look
  **Drivable**: W/S (or arrows) throttle and brake, A/D (or arrows) steer sideways
  across the lanes; hitting traffic briefly kills speed, so dodging matters
- **AI cars**: 3 computer-controlled rivals with green, yellow and teal silhouettes
  and matching thruster lights, racing in different lanes at different speeds
- **Oncoming traffic**: 4 white-silhouette cars with amber thruster lights drive
  towards the player in the left 2 lanes
- **Sky**: night-sky gradient, 350 stars on a dome, and a large moon
- **Atmosphere**: fog, bloom/glow, filmic tonemapping
- **Race rules**: 4 neon checkpoint gates (white start/finish gate, cyan checkpoints),
  HUD with timer, lap counter and checkpoint progress; the level is complete after
  **3 rounds**, showing a finish overlay with the final time
- **ESC** returns to the start screen

## Project structure

```
neonRacer/
├── project.godot              # Godot 4.3 project config (main scene: start screen)
├── scenes/
│   ├── start_screen.tscn      # Menu: title + Start button
│   └── level_1.tscn           # Level 1 (built by script)
├── scripts/
│   ├── start_screen.gd        # Wires the Start button -> level_1
│   └── level_1.gd             # Procedural track, fences, lights, sky, car
├── tools/
│   └── screenshot_tool.gd     # Captures timestamped PNGs of both scenes
├── screenshots/               # Captured game screenshots (dated filenames)
└── .gitignore                 # Excludes the .godot/ cache
```

## Running

Open the project in the Godot 4.3 editor, or run from the command line:

```bash
godot --path .            # launches the start screen
```

Take fresh screenshots with:

```bash
godot --path . --script res://tools/screenshot_tool.gd
```

## Screenshots

| File | Captured | Shows |
|------|----------|-------|
| `screenshots/start_screen_2026-12-14_10-11-26.png` | 2026-12-14 10:11:26 | Start screen with title and button |
| `screenshots/level_1_2026-12-14_10-11-30.png` | 2026-12-14 10:11:30 | Level 1: player car purple/blue silhouette, green/yellow/teal AI cars, track, lamps, stars |
| `screenshots/start_screen_2026-12-14_10-17-06.png` | 2026-12-14 10:17:06 | Start screen with title and button |
| `screenshots/level_1_2026-12-14_10-17-09.png` | 2026-12-14 10:17:09 | Level 1: Volvo-sedan cars with magnetic thruster lights, close chase cam, AI rivals ahead |
| `screenshots/start_screen_2026-12-14_10-24-40.png` | 2026-12-14 10:24:40 | Start screen with title and button |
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

## Git structure

- The repo root is the parent folder: `~/Documents/GitHub/local-playground`
- Remote: `https://github.com/kjartan-neon/local-playground.git` (branch `main`)
- `neonRacer/` lives as a subdirectory of that repo; the `.godot/` editor cache
  is ignored via `neonRacer/.gitignore`
- Commit messages follow the existing repo style, e.g. `feat(neonRacer): ...`

## Ideas for next steps

- Boost pads and obstacles
- Sound and music
- Crash/spin-out effect on contact instead of just slowdown
- More track shapes (the oval is fully parameterized)
- Best-time tracking across rounds