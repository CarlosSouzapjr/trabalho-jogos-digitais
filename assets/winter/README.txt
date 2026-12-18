Voxel Winter Ruins Pack

CC0 frozen ruins and winter creatures. Rime trolls, frost goblins and shamans, frozen skeletons, ice spiders, blizzard wraiths and an ice golem; snow-capped walls, frozen pools and snowdrifts; twelve archetype geometries plus twelve palette variants.

24 named creature designs / variants; 10 props; 12 creature model families / geometries.
Every creature is one of the dungeon pack's archetype bodies (orc, goblin, mage, skeleton, knight, rat, spider, bat, ghost, slime, mimic, golem) with winter palettes and parts; named variants are palette swaps.
369 animation strips, 2631 sprite frames.
283 distinct environment tiles (337 images including animation frames).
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
- frost_brazier flicker and ruin_door open (were 6) have 8 frames now: read frameCount from atlas.json.
  New: ruin_door close, frozen_chest open and close, ice_crystal shimmer, and a quick attack (attack_quick) for
  frostguard_knight and winter_warden.
- props/atlas.png has a new layout to hold them. Replace it together with props/atlas.json.
- Re-animated with new poses and frame timings: rime_troll, glacier_troll, frost_goblin, tundra_goblin, frost_shaman,
  aurora_shaman, frozen_skeleton, rimebound_skeleton, frostguard_knight and winter_warden.
- Their cells are the same size. Idle poses stand where they did, within 2 px; the two goblins stand 4 to 5 px further
  left. In 1.0 the death clips of the trolls, goblins, skeletons and knights sat 24 to 32 px lower than their idle.
  They now start on the idle ground line and fall there, so remove any offset you added for them. The bodies of
  frost_shaman and aurora_shaman come to rest up to 22 px higher or 14 px lower than before.

fx/snowfall_overlay: a transparent 128x128 (4x4-tile) snowfall stamp, 16 frames at 120 ms; tile it over the whole map.
Winter tile groups: water = frozen pools (flat ice; v1 cracks, v2 frost, v3 bubbles), lava = snowdrifts, pit = ice crevasses.
They are single static tiles, so use their names without a frame suffix. floor_stone = frosted flagstones, floor_moss = snow-drifted.
water_caustic_* is a 4-frame frost-glint overlay for interior ice cells.

preview/: contact sheets, tile overview, animated showcase and cover.
Made from procedural voxel model programs using the shared dungeon renderer.
No image-generation model or third-party art was used.

rime_troll: idle, walk, attack, hurt, death
glacier_troll: idle, walk, attack, hurt, death
frost_goblin: idle, walk, attack, hurt, death
tundra_goblin: idle, walk, attack, hurt, death
frost_shaman: idle, walk, cast, hurt, death
aurora_shaman: idle, walk, cast, hurt, death
frozen_skeleton: idle, walk, attack, hurt, death
rimebound_skeleton: idle, walk, attack, hurt, death
frostguard_knight: idle, walk, attack, hurt, death, attack_quick
winter_warden: idle, walk, attack, hurt, death, attack_quick
snow_vole: idle, walk, attack, hurt, death
ermine: idle, walk, attack, hurt, death
ice_spider: idle, walk, attack, hurt, death
frost_spider: idle, walk, attack, hurt, death
frost_bat: fly, attack, hurt, death
snow_bat: fly, attack, hurt, death
blizzard_wraith: idle, attack, hurt, death
aurora_wraith: idle, attack, hurt, death
rime_slime: hop, idle, attack, hurt, death
slush_slime: hop, idle, attack, hurt, death
frozen_mimic: idle, hop, bite, hurt, death
icebound_mimic: idle, hop, bite, hurt, death
ice_golem: idle, walk, slam, hurt, death
frostbitten_golem: idle, walk, slam, hurt, death
snow_pillar: still
snow_pine: still
snow_pine_small: still
snowman: still
ice_spikes: still
ice_crystal: still, shimmer
frost_brazier: flicker
cold_rubble: still
frozen_chest: still, open, close
ruin_door: open, close
snowfall_overlay: fall

----
This pack's page: https://colefoster.itch.io/voxel-winter-ruins-pack
New versions go up there, and a rating helps other devs find it.
Follow me on itch to hear when new tools and packs go up:
https://colefoster.itch.io
More packs in the same voxel style: https://itch.io/c/8582573/voxel-worlds
