# Memory — Radish Runner (agent notes)

Context for AI agents working on this project on other machines.

## What this is

- **Radish Runner**: a cozy 3D platformer/collectathon built with **Godot 4.3**
  (project config `config/features=PackedStringArray("4.3")`). Godot binary on
  this kind of machine: `~/.local/bin/godot` (v4.3 stable). Web export
  templates installed under `~/.local/share/godot/export_templates/4.3.stable`.
- Player = a cute radish. Goal = collect every veggie on a level, then walk to
  the bunny. The bunny is **the goal, never a hazard** (this was an explicit
  design decision — do not reintroduce enemies without asking).

## Layout

- `main.tscn` — single `Game` node with `scripts/game.gd` attached; everything
  else (world, HUD, players, veggies, bunnies) is built **in code**.
- `project.godot` — autoload `Sfx` (`scripts/sfx.gd`), 1280x720 canvas_items
  stretch, **gl_compatibility renderer** (chosen for reliable web export).
- `scripts/game.gd` — state machine `MENU/PLAYING/LEVEL_CLEAR/GAME_OVER/WIN`,
  HUD, overlays, score/lives, level flow, and the `--autoplay` test bot.
- `scripts/player.gd` — `CharacterBody3D` radish: speed 7, jump 10, gravity 24,
  camera-relative movement, squash-and-stretch, fall respawn (costs a life,
  1.5s invincibility blink). Also has a harmless-but-present "hazard" area
  handler (no hazards exist; kept for future use).
- `scripts/rabbit.gd` — `CharacterBody3D` bunny, group `"bunny"`.
  collision_layer=0 (player walks through it), collision_mask=1 (lands on
  platforms). Idles with gentle hops; once `game.veggies_collected >=
  game.veggies_total` it wiggles excitedly and calls `game.bunny_reached()`
  when the player comes within `THANK_DISTANCE` (1.8). Flag `thanked` prevents
  re-triggering. Static `make_model()` reused by the menu scene.
- `scripts/levels.gd` — static builders. Level 0 "Sunny Sprout Meadow"
  (7 platforms, 6 veggies, 1 bunny at (0, 2.2, -6)); level 1 "Wiggly Windy
  Ridge" (9 platforms, 8 veggies, 2 bunnies — reaching either completes the
  level). `make_platform()` also used for the menu island.
- `scripts/veggie.gd` — `Area3D`, group `"veggie"`, collision_layer=0/mask=1 so
  it detects the player's sensor area; kinds carrot/tomato/corn/eggplant, 100
  points, sparkle burst, calls `game._on_veggie_collected()`.
- `scripts/sfx.gd` — autoload; procedural 16-bit WAV synth (22050 Hz), 8-player
  round-robin pool, cached streams. API: jump/collect/hit/fall/clear/win/game_over.

## Game flow (important)

Collecting the last veggie does **not** end the level. `game._on_veggie_collected`
→ `_all_veggies_saved()` just shows a persistent hint ("Now hop over to the
bunny"). When the player reaches a bunny → `game.bunny_reached()`: pause,
+100/life bonus, thank-you overlay ("Thank you for helping me!"), then Continue
→ next level, or `show_win()` after the final level. Falling off (y < -10)
costs a life; 0 lives → game over overlay → retry restores level-start score.

## Testing / iteration loop

Headless autoplay bot is the regression test:

```bash
godot --headless --path . -- --autoplay   # note the `--` separator
```

- Exits **0** on a full win (both levels + bunny thank-yous), **1** on too many
  game overs or 180s timeout. Logs `[AUTOPLAY] ...` lines with position/score.
- The bot heads for the nearest uncollected veggie, then for the first node in
  group `"bunny"`. It uses `player.set_debug_input(dir, jump)` (world-space
  direction + jump bool) and ray-probes ground ahead to decide jumps.
- Ignore `ERROR: Parameter "m" is null` mesh spam in headless runs — that's the
  dummy rendering server, harmless.
- After edits, always re-run autoplay and check `GAME EXIT` + zero
  `SCRIPT ERROR` lines.

## Web build / deploy

```bash
godot --headless --path . --export-release "Web" build/index.html
```

- Preset in `export_presets.cfg` (name "Web", export_path build/index.html,
  `html/export_icon=false`). Produces index.html/js/pck/png/wasm (~35 MB wasm).
- Netlify: `netlify.toml` publishes `build/` and sets COOP/COEP headers
  (required for Godot 4 threaded web export). `build/_headers` mirrors them for
  drag-and-drop deploys. If you change the export path, keep both in sync.

## Gotchas learned the hard way

- GDScript `:=` cannot infer `game != null and game.x >= game.y` (dynamic
  access on `Node`) — this parse error silently broke the whole Rabbit script
  before (levels failed to build, player never spawned). Type such vars
  explicitly (`var all_saved: bool = ...`).
- Any new `CharacterBody3D` needs a `CollisionShape3D` or it falls through the
  world (the bunny originally had none).
- Veggie/hazard detection relies on area↔area overlap: the player's sensor
  `Area3D` (group "player", layer 1) must be monitored by the veggie/bunny
  (layer 0, mask 1). Keep those layer/mask values consistent.
- Input actions are registered in code (`_setup_input`), not in project.godot.
- `.godot/` is editor cache; safe to ignore/regenerate.