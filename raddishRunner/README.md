# 🥕 Radish Runner

A cozy 3D hopping game made with **Godot 4.3**. You are a brave little radish
with a leafy top and a big smile. Your job: hop across sunny floating islands,
rescue all the scattered veggies, and then walk over to the friendly bunny to
say goodbye.

## How to play

| Action | Controls |
|---|---|
| Move | `W A S D` or Arrow keys |
| Jump | `Space` |
| Pause | `Esc` |

1. **Rescue the veggies** — carrots, tomatoes, corn and eggplants bob happily
   on the islands. Touch them to collect (+100 points each).
2. **Reach the bunny** — once every veggie is rescued, the on-screen hint tells
   you to hop over to the bunny. The bunny wiggles excitedly while you approach.
3. **Get thanked** — walk up to the bunny and it wiggles with joy:
   *"Thank you for saving all my friends!"* You earn a healthy-hopper bonus
   (+100 per remaining life) and move to the next level.

There are **no enemies** — the bunny is the goal, not a hazard. The only way to
lose a life is tumbling off the path. You get 3 lives per level, a gentle
respawn at the start, and a short invincibility blink after respawning, so the
game is friendly and easy to pick up.

## Levels

1. **Sunny Sprout Meadow** — 6 veggies on a gentle chain of grassy islands,
   with one side island that rewards exploring.
2. **Wiggly Windy Ridge** — 8 veggies on a zig-zag climb with smaller
   platforms, bigger gaps, and two bunny posts (reaching either one finishes
   the level).

Finish both levels to see the victory screen with your final score.

## Running from source

```bash
godot --path .            # play in the editor/runtime
```

## Building for the web

The `build/` directory contains a ready-to-deploy web export (Godot 4.3,
compatibility renderer):

```bash
godot --headless --path . --export-release "Web" build/index.html
```

## Deploying to Netlify

Drag-and-drop the `build/` folder onto Netlify, or connect the repo — the
included `netlify.toml` publishes `build/` and sets the cross-origin isolation
headers (`Cross-Origin-Opener-Policy: same-origin`,
`Cross-Origin-Embedder-Policy: require-corp`) that Godot's threaded web export
requires. A copy of those headers also lives in `build/_headers` for
drag-and-drop deploys.

## Deploying to GitHub Pages

Enable GitHub Pages once in the repository's **Settings → Pages**, selecting
**GitHub Actions** as the build and deployment source. The `Deploy Radish Runner
to GitHub Pages` workflow then publishes `build/` whenever it changes on
`main`. You can also run it manually from the Actions tab. The game will be
available at <https://kjartan-neon.github.io/local-playground/>.

## Tech notes

- Everything is procedural: meshes, materials and sound effects are generated
  in code (no asset files). Audio is synthesized sine chirps/arpeggios baked
  into 16-bit WAV at runtime (`scripts/sfx.gd`).
- `scripts/game.gd` — menu, HUD, level flow, score, lives, and a built-in
  `--autoplay` bot used for automated testing (`godot --headless --path . -- --autoplay`
  exits 0 on a full win, 1 on failure).