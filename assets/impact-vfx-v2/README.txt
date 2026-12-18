IMPACT VFX V2

13 effects, 49 animations, 48x48 cells.
One-shots: the last frame is fully transparent; play once, then remove.
Loops (fire, poison, shield loop, projectiles): repeat; frame 00 follows the last.
Variants: v2 files end in _a/_b/_c/_d; atlas.json marks the primary of each effect.
Shield: play shield_bubble_start_X, loop shield_bubble_loop_X, end with shield_bubble_break_X.
Slash: right/down/up sheets; mirror slash_arc_right_X horizontally for left.
Projectile and impact pairs share a letter: fireball a/b/d, magic orb a/b/c.
fireball_impact_c has no projectile of its own; pair it with fireball_projectile_d.
Exact copies, kept so each set has a matching letter: fireball_impact_d = fireball_impact_a,
  shield_bubble_break_c = shield_bubble_break_a.
Projectiles face right; rotate the sprite to the travel direction.
Read atlas.json for rects and variable millisecond durations.
aseprite/<effect>.aseprite: one file per effect, a tag per clip, per-frame ms
  (loops repeat forever, one-shots play once) for Aseprite and the Unity/GameMaker importers.
examples/godot: Godot 4 project that loads atlas.json; run sh examples/godot/run_demo.sh.
Origin (24,24); no sheet margin or spacing; nearest filtering; no mipmaps.
Binary alpha, 2x2 output pixels per art pixel, 26-color master palette.
GIF previews loop on dark background for inspection only. PNGs are transparent.
CC0 1.0 (public domain): use freely, commercial included; credit optional.
No image generation or third-party art.
