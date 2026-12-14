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

- **Track**: oval racing surface with a shiny dark reflective material, glowing
  neon edge strips (magenta outside, cyan inside) and dashed center-line markers
- **Fences**: posts with double rails on both sides, topped with matching neon strips
- **Overhead lights**: 8 lamp posts with glowing lamp heads and spotlights over the track
- **Player car**: black glossy body wrapped in a thin purple/blue neon silhouette
  outline, red tail lights with glow and a cyan hover glow underneath; it bobs while
  flying, auto-loops the track, and a chase camera follows it
- **AI cars**: 3 computer-controlled rivals with green, yellow and teal neon
  silhouettes, racing in different lanes at different speeds
- **Sky**: night-sky gradient, 350 stars on a dome, and a large moon
- **Atmosphere**: fog, bloom/glow, filmic tonemapping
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

## Git structure

- The repo root is the parent folder: `~/Documents/GitHub/local-playground`
- Remote: `https://github.com/kjartan-neon/local-playground.git` (branch `main`)
- `neonRacer/` lives as a subdirectory of that repo; the `.godot/` editor cache
  is ignored via `neonRacer/.gitignore`
- Commit messages follow the existing repo style, e.g. `feat(neonRacer): ...`

## Ideas for next steps

- Drivable car with arcade controls (steer / throttle / hover)
- Checkpoints, laps and a timer with HUD
- Boost pads and obstacles
- Sound and music
- More track shapes (the oval is fully parameterized)