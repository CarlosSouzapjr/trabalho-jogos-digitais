Voxel Dungeon Pack - full
108 sprites, 495 animation strips, 3295 frames; 283 distinct environment tiles (1269 images including liquid animation frames).
License: CC0 1.0 (see LICENSE.txt). Credit is welcome but not required.

loot/ creatures/ props/ fx/ items/: sheets/ = one row of frames per animation, frames/ = single frames,
gifs/ = 4x previews, atlas.json = frame rects for atlas.png (creatures/: one atlas_<name>.png per creature).
In atlas.json each clip has page (the image it is in), rects (one per frame), frameDurationsMs, loop, hitFrame
(the frame a blow lands on) and anchors (per frame: the ground point the creature stands on and turns around, in
cell pixels from the top left). Draw a frame at position - anchor. When you flip a side frame to face left, the
anchor is [w - x, y]. For a flying creature it is the floor below it. A missing field is not defined for that clip.
Animations have their own frame counts: read frameCount from atlas.json.
Creatures come in three facings: down (toward the viewer), up (away), side (facing right;
mirror for left). Files are named <asset>_<facing>_<animation>.

ui/: a UI kit (nine-slice panels, buttons, bars, slots, icons, cursors): elements/*.png, ui.png + ui.json.

environment/: 32x32 tiles, tileset.png + tileset.json, environment.tsx (Tiled: wang sets, liquid
animations), environment.tres (Godot 4 TileSet: terrains + animated liquids), autotile.json (the
47-tile blob rule as plain data) and sample.tmx (a room built from the rule).
Place water, lava and pits on a layer above the floor: surroundings are transparent.
Water v1-v3 are quiet alternatives to the bright base tile; use variants to reduce repeats.

UPDATING FROM VERSION 1.1 (creatures/ already has one atlas image per creature)
- No file was renamed. Creatures keep their clip names, cell sizes and frame counts.
- No creature timing changed since 1.1.
- Water and lava have 8 frames instead of 4. Every tile keeps its id and its place in tileset.png, which is taller.
  The Tiled and Godot files are updated. If your own code loops _f0 to _f3, loop to _f7.
- These strips have 8 frames now: altar pulse (was 4), brazier and torch_deco flicker, door_wood and door_iron open,
  portcullis raise (were 6). Read frameCount from atlas.json. New: close, drop and shimmer strips, and chest_deco open.
- The loot chest opens in 720 ms (was 960), the lantern flicker runs at 100 ms a frame (was 90), and the candle,
  lantern and torch flames are redrawn. Water and lava run at their own speeds: read frameMs in tileset.json.
- Some death and hurt frames moved 2 to 6 px so nothing is cut off at the cell edge; their anchors in atlas.json
  moved with them. The eye floats 2 px lower over the same ground point.

UPDATING FROM VERSION 1.0 (the download with creatures/atlas.png): everything above except the timing line, and
- creatures/atlas.png was too tall for many graphics cards, so it is now one image per creature. Load the file named
  by page and take rects from the new atlas.json. Always replace an atlas and its atlas.json together.
- The knight, skeleton, goblin, orc and mage, and their recolours, are re-animated with new frame timings.
- The knight and dark knight have a second, faster attack: attack_quick.

Made from voxel model programs rendered by a small software renderer.
No image-generation model and no third-party art were used.

chest: open(8), spin(8), close(7)
barrel: spin(8)
torch: flicker(8), spin(8)
candle: flicker(8), spin(8)
lantern: flicker(8), spin(8)
crystal: glint(8), spin(8)
potion: float(8), glint(8)
sword: float(8), spin(8)
axe: float(8), spin(8)
key: float(8), spin(8)
shield: spin(8)
anvil: spin(8)
bucket: spin(8)
mage: idle(6), walk(6), cast(8), hurt(3), death(8) [side/down/up]
mage_frost: idle(6), walk(6), cast(8), hurt(3), death(8) [side/down/up]
orc: idle(6), walk(8), attack(8), hurt(3), death(8) [side/down/up]
orc_chieftain: idle(6), walk(8), attack(8), hurt(3), death(8) [side/down/up]
scorpion: idle(4), walk(6), attack(6), hurt(3), death(8) [side/down/up]
scorpion_red: idle(4), walk(6), attack(6), hurt(3), death(8) [side/down/up]
mimic: idle(4), hop(6), bite(6), hurt(3), death(8) [side/down/up]
mimic_gold: idle(4), hop(6), bite(6), hurt(3), death(8) [side/down/up]
golem: idle(6), walk(8), slam(10), hurt(3), death(12) [side/down/up]
golem_magma: idle(6), walk(8), slam(10), hurt(3), death(12) [side/down/up]
knight: idle(8), walk(8), attack(8), hurt(8), death(8), attack_quick(6) [side/down/up]
dark_knight: idle(8), walk(8), attack(8), hurt(8), death(8), attack_quick(6) [side/down/up]
skeleton: idle(8), walk(8), attack(8), hurt(8), death(8) [side/down/up]
goblin: idle(8), walk(8), attack(8), hurt(8), death(8) [side/down/up]
hobgoblin: idle(8), walk(8), attack(8), hurt(8), death(8) [side/down/up]
bat: fly(8), attack(8), hurt(8), death(8) [side/down/up]
ghost: idle(8), attack(8), hurt(8), death(8) [side/down/up]
rat: idle(8), walk(8), attack(8), hurt(8), death(8) [side/down/up]
spider: idle(4), walk(6), attack(6), hurt(3), death(8) [side/down/up]
eye: idle(8), attack(8), hurt(8), death(8) [side/down/up]
trex: idle(8), roar(8) [side/down/up]
slime_green: hop(8), idle(8), attack(8), hurt(8), death(8) [side/down/up]
slime_blue: hop(8), idle(8), attack(8), hurt(8), death(8) [side/down/up]
slime_red: hop(8), idle(8), attack(8), hurt(8), death(8) [side/down/up]
slime_purple: hop(8), idle(8), attack(8), hurt(8), death(8) [side/down/up]
mushroom_red: idle(8), hop(8), hurt(8), death(8) [side/down/up]
mushroom_blue: idle(8), hop(8), hurt(8), death(8) [side/down/up]
mushroom_purple: idle(8), hop(8), hurt(8), death(8) [side/down/up]
crate: still(1)
table: still(1)
bookshelf: still(1)
banner: still(1)
bones: still(1)
rubble: still(1)
pillar: still(1)
weaponrack: still(1)
altar: pulse(8)
brazier: flicker(8)
door_wood: open(8), close(6)
door_iron: open(8), close(6)
portcullis: raise(8), drop(6)
barrel_deco: still(1)
shield_deco: still(1)
bucket_deco: still(1)
chest_deco: still(1), open(8), close(7)
crystal_deco: still(1), shimmer(8)
torch_deco: flicker(8)
hit_spark: play(5)
venom_spit: play(4)
fireball: play(4)
explosion: play(7)
frost_shard: play(4)
lightning: play(4)
heal: play(8)
arrow: play(2)
dust_puff: play(6)
smoke: play(6)
slash: play(4)
magic_circle: play(8)
sparkle: play(6)
poison_cloud: play(6)
shield_bubble: play(6)
teleport: play(8)
level_up: play(8)
dagger: icon(1)
mace: icon(1)
bow: icon(1)
staff: icon(1)
staff_fire: icon(1)
spear: icon(1)
warhammer: icon(1)
helmet: icon(1)
chestplate: icon(1)
boots: icon(1)
ring_ruby: icon(1)
ring_silver: icon(1)
amulet_emerald: icon(1)
amulet_ruby: icon(1)
scroll: icon(1)
book_purple: icon(1)
book_red: icon(1)
book_blue: icon(1)
coin: icon(1)
coin_stack: icon(1)
gem_ruby: icon(1)
gem_emerald: icon(1)
gem_sapphire: icon(1)
potion_red: icon(1)
potion_blue: icon(1)
potion_green: icon(1)
potion_yellow: icon(1)
bread: icon(1)
meat: icon(1)
apple_red: icon(1)
apple_green: icon(1)

----
This pack's page: https://colefoster.itch.io/voxel-dungeon-pack
New versions go up there, and a rating helps other devs find it.
Follow me on itch to hear when new tools and packs go up:
https://colefoster.itch.io
More packs in the same voxel style: https://itch.io/c/8582573/voxel-worlds
