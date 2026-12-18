GROUND READ: PIXEL ATTACK WARNING SHAPES
12 shapes, 43 clips, 3 looks. Each clip: warning fill, hold, cancel.

Open index.html to play every clip offline at normal speed.

FOLDERS
  atlas/<look>.png          every clip in one sheet: 15 columns, one row per clip
  sheets/<look>/<clip>.png  one clip as a 15x1 strip
  ground-read.json          rows, pivots, frame durations, trigger index
  index.html, preview/      the offline preview (not needed in your game)
  source/                   the Python generator (needs Pillow)

SHEET FORMAT
  Cells are 64x64 with no margin or spacing. Art pixels are 2x2. Alpha is binary.
  Scale by whole numbers with nearest-neighbour filtering. Rotating a sheet by 90
  degree steps keeps the grid. Rotating by any other angle breaks it, so use the
  supplied direction rows.

LOOKS
  mono         solid fill, neutral greys. Multiply by any tint.
  mono_stripe  light + dark stripes with floor showing between them. Multiply by any tint.
  danger       red hazard stripes with a cream rim. Ready to use without a tint.

  Each frame has opaque pixels only. For a see-through warning, lower the sprite's
  opacity in your engine. Draw warnings on the floor layer, under characters.

FRAMES (the same in every clip)
  0-7   warning fill, 100 ms each. The outline is complete from frame 0.
  8     hold, the armed image. 160 ms by default; keep it up as long as you need.
  9-14  cancel: the outline breaks into dashes and fades. 60, 60, 60, 80, 80, 100 ms.

  To change the warning length, scale frames 0-7 evenly: 1200 ms is 150 ms per frame.

TRIGGER INDEX
  ground-read.json has "trigger_index": 8. That is a number for your own code to read:
  when playback reaches frame 8, apply your attack, then stop drawing the warning. If
  the attack is called off instead, play frames 9-14. This pack has no damage system,
  hit detection or game logic.

PIVOTS
  Each clip has its own "pivot_px" in the cell, measured from the top-left corner. Line
  that point up with the attack's origin: the centre of a disk, the tip of a cone, the
  start of a line, the inner corner of a corner sweep. Pivots do not move between frames.

SHAPES
  Disk
  Ring
  Narrow cone (8 directions)
  Wide cone (8 directions)
  Line (8 directions)
  Rectangle (8 directions)
  Cross
  X
  Corner sweep (4 directions)
  Expanding ring
  Target
  Tile cluster

LIMITS
  These are raster sheets, so sizes come in whole-number multiples of 64px. Corner
  sweeps fill clockwise only. No impact effects are included.

LICENSE
  See LICENSE.txt.

----
This pack's page: https://colefoster.itch.io/ground-read-attack-warnings
New versions go up there, and a rating helps other devs find it.
Follow me on itch to hear when new tools and packs go up:
https://colefoster.itch.io
