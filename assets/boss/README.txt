Voxel Dungeon Bosses 1.3.1
==========================

Three animated top-down bosses: the Minotaur, the Lich and the Elder Treant. They are 2D
sprites (PNG), rendered from voxel models with the same camera, 2x2 art-pixel grid, palette
ramps and outline rule as the free Voxel Dungeon, Voxel Crypt and Voxel Forest Ruins packs,
so they sit in those rooms without looking pasted in. They also work on their own.

Every boss has three facings (down, side, up), two palettes (phase 1 and phase 2), a
phase-transition animation that changes palette part-way through, its own effects in both
palettes, a floor shadow, and a pivot point so it stands in the same place whichever way it
faces.

The Lich (crypt)   folder lich/
  phase 1 asset: lich    phase 2 asset: lich_enraged    pivot: 72, 131    shadow: 52 x 20 px
  animation        frames  loops  length   hit frames
  idle                  8  yes    1.18 s   
  move                  6  yes    0.62 s   
  cast                 10  no     1.04 s   4
  summon               12  no     1.63 s   6
  nova                 12  no     1.36 s   5, 6, 7, 8
  hurt                  4  no     0.42 s   
  enrage               12  no     1.47 s   
  death                13  no     1.92 s   
  effects (fx/):
    lich_bolt_fly                       6 frames  48 px cell  pivot 26, 44  loops
    lich_rune_summon                   10 frames  96 px cell  pivot 48, 72
    lich_nova_burst                     8 frames  144 px cell  pivot 72, 108
    lich_bolt_enraged_fly               6 frames  48 px cell  pivot 26, 44  loops
    lich_rune_enraged_summon           10 frames  96 px cell  pivot 48, 72
    lich_nova_enraged_burst             8 frames  144 px cell  pivot 72, 108

The Minotaur (stone dungeon)   folder minotaur/
  phase 1 asset: minotaur    phase 2 asset: minotaur_enraged    pivot: 72, 123    shadow: 64 x 24 px
  animation        frames  loops  length   hit frames
  idle                  8  yes    1.59 s   
  walk                  8  yes    0.92 s   
  cleave               10  no     1.59 s   4, 5
  charge_windup         4  no     0.92 s   
  charge                8  yes    0.58 s   0, 1, 2, 3, 4, 5, 6, 7
  roar                  8  no     1.33 s   2, 3, 4
  enrage               12  no     1.90 s   5
  hurt                  4  no     0.48 s   
  death                11  no     2.24 s   
  effects (fx/):
    minotaur_shockwave_play             8 frames  96 px cell  pivot 48, 80
    minotaur_dust_play                  6 frames  40 px cell  pivot 22, 36
    minotaur_shockwave_enraged_play     8 frames  96 px cell  pivot 48, 80
    minotaur_dust_enraged_play          6 frames  40 px cell  pivot 22, 36

The Elder Treant (forest ruins)   folder treant/
  phase 1 asset: treant    phase 2 asset: treant_blighted    pivot: 72, 118    shadow: 60 x 24 px
  animation        frames  loops  length   hit frames
  idle                 12  yes    2.20 s   
  walk                  8  yes    1.12 s   
  sweep                11  no     2.08 s   4, 5
  root_burst           12  no     2.30 s   5, 6, 7
  leaf_storm           12  no     1.91 s   3, 4, 5, 6, 7, 8
  hurt                  3  no     0.42 s   
  enrage               12  no     1.95 s   
  death                13  no     2.39 s   
  effects (fx/):
    treant_roots_burst                  8 frames  96 px cell  pivot 48, 76
    treant_leaves_fall                  6 frames  56 px cell  pivot 30, 44
    treant_blighted_roots_burst         8 frames  96 px cell  pivot 48, 76
    treant_blighted_leaves_fall         6 frames  56 px cell  pivot 30, 44

Folders
-------
  <boss>/atlas.png            every frame of the boss in one texture (4032 px at most)
  <boss>/atlas.json           frame rects, per-frame durations, loop flags, hit frames, pivot, shadow
  <boss>/atlas.aseprite.json  the same atlas in Aseprite's JSON layout (frames + frameTags),
                              for Phaser and other loaders that read that format
  <boss>/<boss>.tres          Godot 4 SpriteFrames over atlas.png, with the exact timings
  <boss>/shadow.png           floor shadow
  <boss>/sheets/              one PNG per animation: a single row of 144 px cells
  <boss>/frames/<asset>/      every frame as its own PNG, numbered 00, 01, 02 ...
  <boss>/gifs/                2x previews of every animation
  <boss>/aseprite/            .aseprite files: one per palette and per effect, indexed colour,
                              one tag per animation, shipped frame durations
  <boss>/fx/                  the boss's effects, with the same set of files
  preview/                    contact sheets: every frame of every animation, labelled
  demo/, project.godot        a small Godot 4 project that plays everything (see below)

Names
-----
An animation is <asset>_<facing>_<animation>, for example lich_down_cast or
minotaur_enraged_side_cleave. The asset is the boss name for phase 1 and the phase-2 name
from the tables above for phase 2. Facings: down = toward the viewer, up = away, side =
facing right. Flip the side facing horizontally for left.

Placing a boss
--------------
Each frame is a 144 x 144 px cell. atlas.json gives a pivot [x, y] in pixels from the
top-left of the cell: the point on the floor under the middle of the body. It is the same
pixel in every facing and every animation, so draw each frame with the pivot on the boss's
position and it will not slide when it turns or changes animation. The pivot's x is the
middle of the cell (x = 72 of 144), so a horizontal flip keeps the body in place.

shadow.png is a flat shadow. Draw it under the boss, centred on the pivot, at about half
opacity. The Lich hovers; its shadow marks where it is on the floor.

Effects have their own pivot per effect in fx/atlas.json: put it on the floor spot where
the effect should appear (the bolt is a projectile, so move it yourself).

Timing, loops and hits
----------------------
frameDurationsMs in atlas.json has one value per frame. Attacks hold their wind-up frame
so the player can see them coming. "loop" says whether the animation repeats. "hitFrames"
lists the frames on which an attack should deal damage or release its projectile. Frames
count from 0 everywhere: in hitFrames, in the tables above and in the file names.

Phases
------
Phase 2 is the second asset of each boss: the same animations in a second palette.
Phase 2 also has a few parts of its own: soul-fire on the Lich's crown and shoulders; a
burning mane, horn embers and a flaming axe on the Minotaur; and a thinned crown of dead
leaves on the Treant.
To change phase, play <boss>_<facing>_enrage once: its first frames use the phase-1 palette
and the rest use the phase-2 palette (atlas.json, phaseTransition.paletteSwitchFrame), then
carry on with the phase-2 animations. The effects come in both palettes too.

Baked into the frames
---------------------
The first frame of hurt and of death is a white flash. If you flash sprites in a shader,
skip that frame. The palette-switch frame of enrage is a white flash too.
Some attacks carry small effects in the frame itself: dust and shards where the Minotaur's
axe or hooves land and its breath when it roars; the ring under the Lich while it summons,
the spark where its staff lands and the glow of its orb; the Treant's sweep arc, its
leaves and dust. The separate effects in fx/ are for things that happen away from
the body: the bolt, the summoning rune, the nova ring (spawn it on the Lich's pivot, under
the Lich, on nova's first hit frame), the shockwave, the erupting roots, falling leaves.

Godot 4
-------
This folder is a Godot 4 project. Open project.godot and press Play:
  Left / Right  animation      Up / Down  facing        F  flip the side facing
  P             phase 1 / 2    T          transition    E  effects on / off
  H             mark the hit frames       Space  replay
demo/boss_gallery.gd reads the pivot, shadow, loop flags and hit frames from atlas.json,
so it is also a worked example of placing a boss.
To use a boss in your own project, copy its folder in and assign <boss>.tres to an
AnimatedSprite2D. Keep texture filtering on Nearest (the demo project sets it). The
sheets/, frames/, gifs/ and preview/ folders carry a .gdignore file so Godot does not
import a thousand PNGs it does not need; delete the .gdignore if you want them.
Tested in Godot 4.7.2: every resource loads, every frame resolves and the demo runs
with no errors or warnings.

Other engines
-------------
Phaser: this.load.aseprite('lich', 'lich/atlas.png', 'lich/atlas.aseprite.json'), then
this.anims.createFromAseprite('lich').
Unity, GameMaker and anything else: slice sheets/*.png on a 144 px grid (one animation
per file), or read atlas.json. Unity's Aseprite Importer and Godot's Aseprite Wizard can
read the files in <boss>/aseprite/ directly, with tags and timings.
Not tested here: imports into Unity, GameMaker or Phaser. The Aseprite files are checked
by having Aseprite itself re-export every frame and comparing it with the PNGs.

Grid and scale
--------------
One art pixel is 2x2 output pixels, the same as the free packs, which use 32 px tiles.
Scale by whole numbers. If your game draws one art pixel as one screen pixel, scale
everything to 50% with nearest-neighbour: each 2x2 block is one colour, so nothing is lost.

Aseprite tag names
------------------
In the .aseprite files the tags are <facing>_<animation> (down_idle), without the asset
name that atlas.json and the .tres put in front (lich_down_idle).

Changes in 1.3.1
----------------
The Lich's phase-2 soul-fire is redrawn as pointed tongues that taper from a yellow-hot root
through orange to red tips (at 1x the rounded 1.3 tongues read as red petals). Only the
Lich's phase-2 art changed: its phase-2 and post-switch enrage frames, the Lich atlas image,
sheets, GIFs, contact sheets and both Lich Aseprite files. The Minotaur, the Treant, every
effect, atlas.json and every .tres are byte-identical to 1.3.

Changes in 1.3
--------------
Art fixes. The phase-2 Elder Treant has rotting brown bark, dead gold leaves and purple
fungus (its grey bark read as stone). The Lich's phase-2 soul-fire burns in solid red,
orange and yellow tongues (its dark tips broke up into specks). The Minotaur has a pale
blaze down its face and dark eye sockets, so the face reads at 1x, and from behind its
burning mane shows separate flames. Animations, timings, pivots, file names and folder
layout are the same as 1.2.

License
-------
CC0 1.0 (see LICENSE.txt). Commercial use is fine and credit is optional.
