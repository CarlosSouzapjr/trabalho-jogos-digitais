"""Check the Godot demo against the pack's own files.

    python3 compare.py layout               # write layout.json for the render
    python3 compare.py pixels [render.png]  # Godot render vs frame PNGs, pixel for pixel
    python3 compare.py timing [timing.json] # played frame lengths vs frameDurationsMs, loop flags

The expected image is pasted from frames/<effect>/NN.png (the single-frame
files), not from the sheets Godot reads, so a wrong rect, origin or filter shows up.
"""
import json
import sys
from pathlib import Path

from PIL import Image

here = Path(__file__).resolve().parent
pack = here / 'pack'
atlas = json.loads((pack / 'atlas.json').read_text())
BG = (34, 32, 52, 255)
CELL, COLS = 48, 24


def layout():
    ox, oy = atlas['origin']
    cells = []
    n = 0
    for key, e in atlas['effects'].items():
        for i in range(e['frameCount']):
            x, y = (n % COLS) * CELL, (n // COLS) * CELL
            # the frame's top-left must land on (x, y) when the node sits at its origin
            cells.append({'key': key, 'frame': i, 'x': x, 'y': y, 'ox': x + ox, 'oy': y + oy})
            n += 1
    rows = (n + COLS - 1) // COLS
    out = {'w': COLS * CELL, 'h': rows * CELL, 'cells': cells}
    (here / 'layout.json').write_text(json.dumps(out))
    print(f'layout: {n} frames, {out["w"]}x{out["h"]}')


def pixels(render):
    lay = json.loads((here / 'layout.json').read_text())
    exp = Image.new('RGBA', (lay['w'], lay['h']), BG)
    for c in lay['cells']:
        fr = Image.open(pack / 'frames' / c['key'] / f'{c["frame"]:02}.png').convert('RGBA')
        exp.alpha_composite(fr, (c['x'], c['y']))
    got = Image.open(render).convert('RGBA')
    assert got.size == exp.size, (got.size, exp.size)
    ge, gg = exp.tobytes(), got.tobytes()
    bad, total, w = {}, 0, lay['w']
    for idx in range(0, len(ge), 4):
        if ge[idx:idx + 4] != gg[idx:idx + 4]:
            total += 1
            p = idx // 4
            n = (p // w // CELL) * COLS + (p % w) // CELL
            if n < len(lay['cells']):
                k = lay['cells'][n]['key']
                bad[k] = bad.get(k, 0) + 1
    report = {'render': Path(render).name, 'frames': len(lay['cells']), 'pixels': len(ge) // 4,
              'mismatched_pixels': total, 'animations_with_mismatches': len(bad),
              'worst': sorted(bad.items(), key=lambda kv: -kv[1])[:5]}
    print(json.dumps(report, indent=1))
    (here / f'compare-{Path(render).stem}.json').write_text(json.dumps(report, indent=1) + '\n')
    return report


def close(got, want):
    """Godot advances frames with a 32-bit float accumulator, so a played frame
    can be a tick or so short. SpriteFrames data must match exactly; playback
    within 2 ms or 1%."""
    return abs(got - want) <= max(2, want * 0.01)


def timing(path):
    log = json.loads(Path(path).read_text())['log']
    bad, checked, worst = [], 0, 0
    for key, e in atlas['effects'].items():
        want = e['frameDurationsMs']
        sf_ms = [round(v, 6) for v in log[key]['spriteFramesMs']]
        if sf_ms != [float(v) for v in want] or log[key]['spriteFramesLoop'] != e['loop']:
            bad.append((key, 'SpriteFrames data', {'ms': sf_ms, 'loop': log[key]['spriteFramesLoop']}))
        ch, fin = [], log[key]['finished']
        for c in log[key]['changes']:      # play() may re-announce frame 0 at tick 0
            if not ch or c != ch[-1]:
                ch.append(c)
        nf = len(want)
        starts = [t for t, f in ch[:nf]]
        starts[0] = 1    # play() is called in _ready; the sprite first advances on tick 1
        frames = [f for t, f in ch[:nf]]
        if frames != list(range(nf)):
            bad.append((key, 'frame order', frames))
            continue
        if e['loop']:
            if len(ch) <= nf or ch[nf][1] != 0:
                bad.append((key, 'did not loop', ch[:nf + 1]))
                continue
            end = ch[nf][0]
            if fin != -1:
                bad.append((key, 'looping animation finished', fin))
        else:
            if fin == -1 or len(ch) != nf:
                bad.append((key, 'one-shot did not stop on last frame', (fin, ch[-1])))
                continue
            end = fin
        got = [b - a for a, b in zip(starts, starts[1:] + [end])]
        checked += 1
        worst = max([worst] + [abs(g - w) for g, w in zip(got, want)])
        if not all(close(g, w) for g, w in zip(got, want)):
            bad.append((key, 'durations', {'got': got, 'want': want}))
    report = {'log': Path(path).name, 'animations': checked, 'mismatches': len(bad),
              'worst_playback_drift_ms': worst, 'first': bad[:5]}
    print(json.dumps(report, indent=1, default=str))
    (here / f'compare-{Path(path).stem}.json').write_text(json.dumps(report, indent=1, default=str) + '\n')
    return report


if __name__ == '__main__':
    mode = sys.argv[1]
    if mode == 'layout':
        layout()
    elif mode == 'pixels':
        r = pixels(sys.argv[2] if len(sys.argv) > 2 else here / 'render-1x.png')
        sys.exit(1 if r['mismatched_pixels'] else 0)
    elif mode == 'timing':
        r = timing(sys.argv[2] if len(sys.argv) > 2 else here / 'timing.json')
        sys.exit(1 if r['mismatches'] else 0)
