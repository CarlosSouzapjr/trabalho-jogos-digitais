# Godot 4 example (tested)

Tested on Godot **4.7.2** (Compatibility renderer, macOS, Apple Silicon).

The whole import is `build_library()` and `make_sprite()` in `main.gd`:

- **One `SpriteFrames` per effect.** Each effect from `atlas.json` gets a
  `SpriteFrames` with one animation, `play`, and one `AtlasTexture` per rect.
- **Per-frame durations.** Animation speed is 1000 fps and each frame's duration
  is its `frameDurationsMs` value, so a frame lasts exactly that many milliseconds.
- **Loops.** The loop flag comes from `loop`. One-shots stop on their last frame,
  which is transparent. Free the node on `animation_finished`.
- **Origin.** `centered = false` and `offset = -origin`, where origin is
  (24, 24). The node's position is then the centre of the effect.
- **Shield.** For `shield_bubble_start_X`, play `next` (the matching loop)
  when it finishes.

## Run the check

```
sh run_demo.sh            # needs python3 with Pillow
sh run_demo.sh --perturb  # negative control: must fail
```

The script copies the pack into `pack/`, imports it, and runs two checks.

1. **Pixels.** Godot draws all 434 frames of all 49 animations at their origin
   into one 1152×912 viewport. `compare.py` pastes the single-frame PNGs from
   `frames/` at the same places and compares the two images.
   Result: **0 of 1,050,624 pixels differ.**
2. **Timing.** All 49 animations play at once, headless, with
   `--fixed-fps 1000`, so one tick is 1 ms.
   - The `SpriteFrames` durations and loop flags match `atlas.json` exactly.
   - Played frame lengths are within 2 ms of nominal. Godot accumulates frame
     progress in a 32-bit float, so a frame can play a tick short.
   - Loops wrap.
   - One-shots fire `animation_finished` and hold their last frame.

**Negative control (`--perturb`).** It moves `fire_loop_b` 1 px right and makes
frame 1 of `lightning_strike_a` 10 ms longer. Both checks must then fail:

- The pixel check finds 4,166 differing pixels, all in `fire_loop_b`.
- The timing check flags `lightning_strike_a`, in both the `SpriteFrames` data
  and the playback.
- `run_demo.sh --perturb` exits 1.

The render can't use `--headless`, because its dummy renderer can't read pixels
back. Instead it opens an OpenGL window, placed off-screen, for about a second.
