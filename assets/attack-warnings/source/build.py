#!/usr/bin/env python3
"""Build the Ground Read pack: art, metadata, offline preview, buyer ZIP and free sample.

Usage: python3 build.py [--out DIR]
Needs Pillow only. Two runs with the same Pillow version give identical ZIP bytes.
"""
import argparse
import json
import shutil
import sys
import zipfile
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT / 'src'))
import groundread as G  # noqa: E402
import floors  # noqa: E402

PACK = 'ground-read-attack-warnings'
SAMPLE = 'ground-read-free-sample'
ZIP_TIME = (2026, 11, 5, 0, 0, 0)
SAMPLE_SHAPES = ('disk', 'cone_narrow')
SHAPE_LABELS = {
    'disk': 'Disk', 'ring': 'Ring', 'cone_narrow': 'Narrow cone', 'cone_wide': 'Wide cone',
    'line': 'Line', 'rectangle': 'Rectangle', 'cross': 'Cross', 'x': 'X',
    'corner_sweep': 'Corner sweep', 'expanding_ring': 'Expanding ring',
    'target': 'Target', 'tile_cluster': 'Tile cluster',
}


def art_image(frame, look):
    pal = [G.rgba(c) for c in G.LOOKS[look]['colors']]
    im = Image.new('RGBA', (G.ART, G.ART), (0, 0, 0, 0))
    for (x, y), tone in frame.items():
        im.putpixel((x, y), pal[tone])
    return im.resize((G.CELL, G.CELL), Image.NEAREST)


def save_png(im, path):
    path.parent.mkdir(parents=True, exist_ok=True)
    im.save(path, optimize=True)


def clip_record(clip, geo, row):
    px, py = geo['pivot']
    return {
        'name': clip['name'], 'shape': clip['shape'], 'direction': clip['direction'],
        'row': row, 'pivot_px': [px * G.SCALE, py * G.SCALE], 'fill_mode': clip['fill_mode'],
    }


def manifest(clips):
    return {
        'name': 'Ground Read', 'version': '1.0',
        'cell_px': G.CELL, 'art_pixel_px': G.SCALE,
        'frames_per_clip': G.FRAMES,
        'phases': {
            'warning': {'first': 0, 'count': G.WARN_FRAMES},
            'hold': {'first': G.TRIGGER_INDEX, 'count': 1},
            'cancel': {'first': G.TRIGGER_INDEX + 1, 'count': G.CANCEL_FRAMES},
        },
        'durations_ms': G.DURATIONS_MS,
        'trigger_index': G.TRIGGER_INDEX,
        'trigger_note': (
            'Application data: the frame index where your own game applies its attack. '
            'Nothing in this pack deals damage, detects hits or runs any game logic.'),
        'looks': {
            name: {'tintable': look['tintable'],
                   'atlas': f'atlas/{name}.png',
                   'colors': [c for c in look['colors'] if c]}
            for name, look in G.LOOKS.items()},
        'shapes': {s: SHAPE_LABELS[s] for s in G.SHAPES},
        'clips': clips,
    }


README = """GROUND READ: PIXEL ATTACK WARNING SHAPES
{summary}

Open index.html to play every clip offline at normal speed.

FOLDERS
  atlas/<look>.png          every clip in one sheet: {frames} columns, one row per clip
  sheets/<look>/<clip>.png  one clip as a {frames}x1 strip
  ground-read.json          rows, pivots, frame durations, trigger index
  index.html, preview/      the offline preview (not needed in your game)
{extra_folders}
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
{shape_list}
LIMITS
  These are raster sheets, so sizes come in whole-number multiples of 64px. Corner
  sweeps fill clockwise only. No impact effects are included.

LICENSE
  See LICENSE.txt.
"""

LICENSE = """Ground Read: Pixel Attack Warning Shapes

Art, sheets, JSON data and preview floors: CC0 1.0 Universal.
https://creativecommons.org/publicdomain/zero/1.0/
Use them in personal or commercial projects and modify them. Credit is welcome and not required.

Generator source and preview code: MIT License.

Copyright (c) 2026 Cole Foster

Permission is hereby granted, free of charge, to any person obtaining a copy of this
software and associated documentation files (the "Software"), to deal in the Software
without restriction, including without limitation the rights to use, copy, modify,
merge, publish, distribute, sublicense, and/or sell copies of the Software, and to
permit persons to whom the Software is furnished to do so, subject to the following
conditions:

The above copyright notice and this permission notice shall be included in all copies
or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED,
INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR
PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE
FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR
OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER
DEALINGS IN THE SOFTWARE.
"""


def shape_list(shapes, clips):
    lines = []
    for shape in shapes:
        dirs = [c['direction'] for c in clips if c['shape'] == shape and c['direction']]
        suffix = f" ({len(dirs)} directions)" if dirs else ''
        lines.append(f'  {SHAPE_LABELS[shape]}{suffix}')
    return '\n'.join(lines) + '\n'


def write_package(root, clips_in, is_sample, rendered):
    if root.exists():
        shutil.rmtree(root)
    root.mkdir(parents=True)
    records = []
    for look in G.LOOKS:
        atlas = Image.new('RGBA', (G.FRAMES * G.CELL, len(clips_in) * G.CELL), (0, 0, 0, 0))
        for row, clip in enumerate(clips_in):
            strip = Image.new('RGBA', (G.FRAMES * G.CELL, G.CELL), (0, 0, 0, 0))
            for col, im in enumerate(rendered[clip['name']][look]):
                strip.paste(im, (col * G.CELL, 0))
            save_png(strip, root / 'sheets' / look / f"{clip['name']}.png")
            atlas.paste(strip, (0, row * G.CELL))
        save_png(atlas, root / 'atlas' / f'{look}.png')
    for row, clip in enumerate(clips_in):
        records.append(clip_record(clip, rendered[clip['name']]['geo'], row))
    data = manifest(records)
    shapes = [s for s in G.SHAPES if any(c['shape'] == s for c in clips_in)]
    data['shapes'] = {s: SHAPE_LABELS[s] for s in shapes}
    (root / 'ground-read.json').write_text(json.dumps(data, indent=2) + '\n')

    preview = root / 'preview'
    preview.mkdir()
    (preview / 'data.js').write_text('window.GROUND_READ = ' + json.dumps(data) + ';\n')
    shutil.copy(ROOT / 'src' / 'preview.js', preview / 'preview.js')
    shutil.copy(ROOT / 'src' / 'preview.css', preview / 'preview.css')
    shutil.copy(ROOT / 'src' / 'index.html', root / 'index.html')
    for name, im in floors.all_floors().items():
        save_png(im, preview / f'floor-{name}.png')

    if is_sample:
        summary = ('Free sample: disk and narrow cone, in all three looks, with the same format '
                   'as the full pack.\nThe full pack has 12 shapes and 43 clips.')
        extra = ''
    else:
        summary = '12 shapes, 43 clips, 3 looks. Each clip: warning fill, hold, cancel.'
        extra = '  source/                   the Python generator (needs Pillow)\n'
        source = root / 'source'
        (source / 'src').mkdir(parents=True)
        shutil.copy(ROOT / 'build.py', source / 'build.py')
        for f in ('groundread.py', 'floors.py', 'preview.js', 'preview.css', 'index.html'):
            shutil.copy(ROOT / 'src' / f, source / 'src' / f)
    (root / 'README.txt').write_text(README.format(
        summary=summary, frames=G.FRAMES, extra_folders=extra,
        shape_list=shape_list(shapes, clips_in)))
    (root / 'LICENSE.txt').write_text(LICENSE)


def write_zip(root, path):
    path.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(path, 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for f in sorted(p for p in root.rglob('*') if p.is_file()):
            info = zipfile.ZipInfo(f'{root.name}/{f.relative_to(root).as_posix()}', ZIP_TIME)
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o644 << 16
            z.writestr(info, f.read_bytes())


def build(out):
    clips = G.build_clips()
    rendered = {}
    for clip in clips:
        entry = {}
        for look in G.LOOKS:
            frames, geo = G.clip_frames(clip, look)
            entry[look] = [art_image(f, look) for f in frames]
            entry['geo'] = geo
        rendered[clip['name']] = entry
    full, sample = out / PACK, out / SAMPLE
    write_package(full, clips, False, rendered)
    write_package(sample, [c for c in clips if c['shape'] in SAMPLE_SHAPES], True, rendered)
    write_zip(full, out / f'{PACK}.zip')
    write_zip(sample, out / f'{SAMPLE}.zip')
    return len(clips)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--out', type=Path, default=ROOT / 'product')
    args = parser.parse_args()
    count = build(args.out.resolve())
    print(f'Built {count} clips into {args.out}')
