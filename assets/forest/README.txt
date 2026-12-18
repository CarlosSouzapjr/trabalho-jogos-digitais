Voxel Forest & Overgrown Ruins Pack

CC0 woodland creatures and reclaimed stone ruins. Branching treants, antlered grove stags, stag beetles, ivy sentinels and mossy ruin inhabitants; twelve geometries plus twelve explicit palette variants.

24 named creature designs / variants; 6 props; 12 creature model families / geometries.
Procedural voxel models; named material and equipment variants share model programs.
350 animation strips, 2248 sprite frames.
283 distinct environment tiles (1269 images including animation frames).
CC0 1.0: free for personal and commercial use; credit welcome, never required. See LICENSE.txt.

creatures/ and props/: sheets/*.png (horizontal animation strips), frames/<asset>/*.png,
gifs/*.gif (4x previews), atlas.json (frame rectangles) and its images, named by page in atlas.json.
In atlas.json each clip has page (the image it is in), rects (one per frame), frameDurationsMs, loop, hitFrame
(the frame a blow lands on) and anchors (per frame: the ground point the creature stands on and turns around, in
cell pixels from the top left). Draw a frame at position - anchor. When you flip a side frame to face left, the
anchor is [w - x, y]. For a flying creature it is the floor below it. A missing field is not defined for that clip.
Creatures: down (toward viewer), up (away), side (right; mirror for left).
Use nearest-neighbour filtering and integer scales. Art pixels occupy a uniform 2x2 output grid.

environment/: 32x32 tiles, tileset.png/json, environment.tsx (Tiled Wang sets + animations),
environment.tres (Godot 4 terrains + animations), autotile.json (blob47), sample.tmx.
The sample layout demonstrates placement. Water/lava/pits retain stable exporter group names;
their themed material colours are visible in tiles.png. Put their transparent edges above the floor.
For Godot: copy the entire environment/ folder into your project, then load environment.tres.
For Tiled: open sample.tmx or add environment.tsx as an external tileset.

UPDATING FROM VERSION 1.0 (the download with creatures/atlas.png)
- No file was renamed except that atlas. Creatures keep their clip names, cell sizes and frame counts.
- creatures/atlas.png was too tall for many graphics cards, so it is now one image per creature. Load the file named
  by page and take rects from the new atlas.json. Always replace an atlas and its atlas.json together.
- Water and lava have 8 frames instead of 4. Every tile keeps its id and its place in tileset.png, which is taller.
  The Tiled and Godot files are updated. If your own code loops _f0 to _f3, loop to _f7.
- altar pulse (was 4) and door_wood open (was 6) have 8 frames now: read frameCount from atlas.json.
  New: door_wood close and grove_crystal shimmer.

preview/: contact sheets, tile overview, animated showcase and cover.
Made from procedural voxel model programs using the shared dungeon renderer.
No image-generation model or third-party art was used.

oak_treant: idle, walk, attack, hurt, death
autumn_treant: idle, walk, attack, hurt, death
ivy_sentinel: idle, walk, attack, hurt, death
flowering_sentinel: idle, walk, attack, hurt, death
grove_stag: idle, walk, attack, hurt, death
silver_grove_stag: idle, walk, attack, hurt, death
stag_beetle: idle, walk, attack, hurt, death
amber_beetle: idle, walk, attack, hurt, death
fly_agaric: idle, hop, hurt, death
violet_toadstool: idle, hop, hurt, death
moss_slime: hop, idle, attack, hurt, death
sap_slime: hop, idle, attack, hurt, death
canopy_spider: idle, walk, attack, hurt, death
birch_spider: idle, walk, attack, hurt, death
orchard_bat: fly, attack, hurt, death
dusk_bat: fly, attack, hurt, death
woodland_rat: idle, walk, attack, hurt, death
hazel_rat: idle, walk, attack, hurt, death
ruin_golem: idle, walk, slam, hurt, death
autumn_ruin_golem: idle, walk, slam, hurt, death
rootbound_mimic: idle, hop, bite, hurt, death
blossom_mimic: idle, hop, bite, hurt, death
grove_watcher: idle, attack, hurt, death
autumn_watcher: idle, attack, hurt, death
rubble: still
pillar: still
altar: pulse
door_wood: open, close
woodland_mushroom: still
grove_crystal: still, shimmer

----
This pack's page: https://colefoster.itch.io/voxel-forest-ruins-pack
New versions go up there, and a rating helps other devs find it.
Follow me on itch to hear when new tools and packs go up:
https://colefoster.itch.io
More packs in the same voxel style: https://itch.io/c/8582573/voxel-worlds
