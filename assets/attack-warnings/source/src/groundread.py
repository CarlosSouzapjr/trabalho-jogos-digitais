"""Ground Read art: every frame is a pure function of (clip, look, frame index).

Art is computed on a 32x32 grid and exported at exactly 2x, so a 64px cell always
holds uniform 2x2 blocks. Pivots are integers on that grid, which makes the 90
degree rotations of a directional shape exact.
"""
import math
from collections import deque

ART = 32
SCALE = 2
CELL = ART * SCALE
WARN_FRAMES = 8
CANCEL_FRAMES = 6
FRAMES = WARN_FRAMES + 1 + CANCEL_FRAMES
TRIGGER_INDEX = WARN_FRAMES  # the hold frame
DURATIONS_MS = [100] * WARN_FRAMES + [160] + [60, 60, 60, 80, 80, 100]

SQ = math.sqrt(0.5)
DIR8 = {
    'e': (1, 0), 'se': (SQ, SQ), 's': (0, 1), 'sw': (-SQ, SQ),
    'w': (-1, 0), 'nw': (-SQ, -SQ), 'n': (0, -1), 'ne': (SQ, -SQ),
}
DIR4 = ('ne', 'se', 'sw', 'nw')

# Index meanings for a look's palette.
OUT, RIM, FILL, FILL2, FRONT, DIM = range(6)

LOOKS = {
    # Neutral values only, so a multiply tint keeps the dark edge and the light rim.
    # Fill is dark enough to clear 3:1 on the light floor untinted.
    'mono': {
        'tintable': True, 'stripes': None,
        'colors': ['#282828', '#ffffff', '#6c6c6c', None, '#e4e4e4', '#787878'],
    },
    'mono_stripe': {
        'tintable': True, 'stripes': 'pair',
        'colors': ['#282828', '#ffffff', '#d0d0d0', '#484848', '#ffffff', '#787878'],
    },
    'danger': {
        'tintable': False, 'stripes': 'hazard',
        'colors': ['#2a1320', '#ffe9b8', '#d8433b', '#7e2138', '#ff9a3d', '#8d6a70'],
    },
}

BAYER = ((0, 8, 2, 10), (12, 4, 14, 6), (3, 11, 1, 9), (15, 7, 13, 5))
CANCEL_DASH = ((4, 2), (3, 3), (2, 4), (2, 4), (1, 5), (1, 7))
CANCEL_DOTS = (7, 4, 2, 0, 0, 0)
CANCEL_RIM = (RIM, RIM, RIM, DIM, DIM, DIM)


def rgba(hex_color):
    if hex_color is None:
        return (0, 0, 0, 0)
    return tuple(bytes.fromhex(hex_color[1:])) + (255,)


def clockwise(dx, dy, start=0.0):
    """Fraction of a turn clockwise from north (screen coordinates), offset by start."""
    return ((math.atan2(dx, -dy) / math.tau) - start) % 1.0


# Each geometry returns (inside, progress, region, lines):
#   inside(dx, dy)   pixel belongs to the shape
#   progress(dx, dy) 0..1 order in which the warning fill reaches the pixel
#   region(dx, dy)   pixel may receive fill (defaults to all of the interior)
#   lines(dx, dy)    fixed interior line that is drawn like the rim
def disk():
    R = 14
    return (lambda x, y: x * x + y * y <= R * R,
            lambda x, y: math.hypot(x, y) / R, None, None)


def ring():
    R0, R1 = 9, 14
    return (lambda x, y: R0 * R0 < x * x + y * y <= R1 * R1,
            lambda x, y: clockwise(x, y), None, None)


def cone(half_slope, reach):
    def make(ux, uy):
        def uv(x, y):
            return x * ux + y * uy, -x * uy + y * ux

        def inside(x, y):
            u, v = uv(x, y)
            return u > 0 and abs(v) <= u * half_slope and x * x + y * y <= reach * reach

        return inside, (lambda x, y: math.hypot(x, y) / reach), None, None
    return make


def line(ux, uy):
    def inside(x, y):
        u, v = x * ux + y * uy, -x * uy + y * ux
        if u < 0 or u > 28:
            return False
        return abs(v) <= 3 if u <= 22 else abs(v) <= 28 - u

    return inside, (lambda x, y: (x * ux + y * uy) / 28), None, None


def rectangle(ux, uy):
    def inside(x, y):
        u, v = x * ux + y * uy, -x * uy + y * ux
        return 0 <= u <= 24 and abs(v) <= 8

    return inside, (lambda x, y: (x * ux + y * uy) / 24), None, None


def cross():
    W, L = 4, 14
    return (lambda x, y: (abs(x) <= W and abs(y) <= L) or (abs(y) <= W and abs(x) <= L),
            lambda x, y: max(abs(x), abs(y)) / L, None, None)


def x_cross():
    W, L = 3.5, 16

    def uv(x, y):
        return (x + y) * SQ, (x - y) * SQ

    def inside(x, y):
        u, v = uv(x, y)
        return (abs(u) <= W and abs(v) <= L) or (abs(v) <= W and abs(u) <= L)

    def progress(x, y):
        u, v = uv(x, y)
        return max(abs(u), abs(v)) / L

    return inside, progress, None, None


def corner_sweep(direction):
    # A curved band swung around the corner. The pocket at the pivot stays safe, which
    # also keeps this apart from a wide cone aimed along the same diagonal.
    R0, R = 14, 27
    sx = 1 if 'e' in direction else -1
    sy = 1 if 's' in direction else -1
    start = {'ne': 0.0, 'se': 0.25, 'sw': 0.5, 'nw': 0.75}[direction]

    def inside(x, y):
        return x * sx > 0 and y * sy > 0 and R0 * R0 < x * x + y * y <= R * R

    return inside, (lambda x, y: clockwise(x, y, start) / 0.25), None, None


def expanding_ring():
    # Handled in travelling(): the band moves outward, so fill does not accumulate.
    R = 14
    return (lambda x, y: x * x + y * y <= R * R,
            lambda x, y: math.hypot(x, y) / R, None, None)


def target():
    R = 14

    def in_core(x, y):
        return x * x + y * y <= 4.5 * 4.5

    def in_tick(x, y):
        r = math.hypot(x, y)
        return 7 < r < 13 and (abs(x) < 1 or abs(y) < 1)

    def lines(x, y):
        r2 = x * x + y * y
        return 5.0 * 5.0 < r2 <= 6.2 * 6.2

    def progress(x, y):
        r = math.hypot(x, y)
        if r <= 4.5:
            return 0.45 + 0.55 * (1 - r / 4.5)
        return 1 - (r - 7) / 6 if r > 7 else 1.0

    return (lambda x, y: x * x + y * y <= R * R, progress,
            lambda x, y: in_core(x, y) or in_tick(x, y), lines)


TILE_LAYOUT = {(1, 1): 0, (2, 1): 1, (0, 0): 2, (2, 0): 3, (1, 2): 4, (0, 2): 5}


def tile_cluster():
    PITCH, TILE, ORIGIN = 9, 8, -13

    def locate(x, y):
        fx, fy = math.floor(x - ORIGIN), math.floor(y - ORIGIN)
        if not (0 <= fx < 27 and 0 <= fy < 27):
            return None
        col, row = fx // PITCH, fy // PITCH
        if fx % PITCH >= TILE or fy % PITCH >= TILE or (col, row) not in TILE_LAYOUT:
            return None
        return TILE_LAYOUT[(col, row)], fy % PITCH

    def progress(x, y):
        order, sub = locate(x, y)
        return (order + (sub + 1) / TILE) / len(TILE_LAYOUT)

    return (lambda x, y: locate(x, y) is not None, progress, None, None)


def _clip(name, shape, direction, factory, fill_mode):
    return {'name': name, 'shape': shape, 'direction': direction,
            'factory': factory, 'fill_mode': fill_mode}


def build_clips():
    clips = [_clip('disk', 'disk', None, disk, 'radial_out'),
             _clip('ring', 'ring', None, ring, 'clockwise')]
    narrow, wide = cone(1 / 3, 28), cone(1, 20)
    for shape, make, mode in (
            ('cone_narrow', narrow, 'radial_out'), ('cone_wide', wide, 'radial_out'),
            ('line', line, 'along_axis'), ('rectangle', rectangle, 'along_axis')):
        for d, (ux, uy) in DIR8.items():
            clips.append(_clip(f'{shape}_{d}', shape, d, (lambda m=make, a=ux, b=uy: m(a, b)), mode))
    clips.append(_clip('cross', 'cross', None, cross, 'arms_out'))
    clips.append(_clip('x', 'x', None, x_cross, 'arms_out'))
    for d in DIR4:
        clips.append(_clip(f'corner_sweep_{d}', 'corner_sweep', d,
                           (lambda c=d: corner_sweep(c)), 'clockwise'))
    clips.append(_clip('expanding_ring', 'expanding_ring', None, expanding_ring, 'travelling_band'))
    clips.append(_clip('target', 'target', None, target, 'ticks_close'))
    clips.append(_clip('tile_cluster', 'tile_cluster', None, tile_cluster, 'tile_order'))
    return clips


SHAPES = ['disk', 'ring', 'cone_narrow', 'cone_wide', 'line', 'rectangle',
          'cross', 'x', 'corner_sweep', 'expanding_ring', 'target', 'tile_cluster']


def neighbours(x, y):
    return ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1))


def geometry(clip):
    """Rasterise a clip's masks, centring its outlined bounding box in the cell."""
    inside, progress, region, lines = clip['factory']()
    raw = {(x, y) for x in range(-40, 40) for y in range(-40, 40) if inside(x + .5, y + .5)}
    grown = raw | {n for p in raw for n in neighbours(*p)}
    x0, x1 = min(p[0] for p in grown), max(p[0] for p in grown)
    y0, y1 = min(p[1] for p in grown), max(p[1] for p in grown)
    # Pixels x0..x1 span x1 - x0 + 1 columns; split the spare columns evenly.
    px = (ART - (x1 - x0 + 1)) // 2 - x0
    py = (ART - (y1 - y0 + 1)) // 2 - y0
    mask = {(x + px, y + py) for x, y in raw}
    outline = {n for p in mask for n in neighbours(*p)} - mask
    interior = {p for p in mask if all(n in mask for n in neighbours(*p))}
    rim = mask - interior
    prog, fillable, inner_lines = {}, set(), set()
    for x, y in interior:
        dx, dy = x - px + .5, y - py + .5
        if lines and lines(dx, dy):
            inner_lines.add((x, y))
        elif region is None or region(dx, dy):
            fillable.add((x, y))
            prog[(x, y)] = max(0.0, min(1.0, progress(dx, dy)))
    # Fixed interior lines get a dark edge on their outer side, so they read on any floor.
    inner_edge = {n for p in inner_lines for n in neighbours(*p)
                  if n in interior and n not in inner_lines and n not in fillable}
    return {
        'pivot': (px, py), 'mask': mask, 'outline': outline, 'rim': rim,
        'interior': interior, 'fillable': fillable, 'prog': prog,
        'inner_lines': inner_lines, 'inner_edge': inner_edge,
    }


def radius_of(q, geo):
    return math.hypot(q[0] - geo['pivot'][0] + .5, q[1] - geo['pivot'][1] + .5)


def draw_band(px, geo, inner, outer):
    """A bright band with a dark trailing edge, so it reads on light and dark floors."""
    for q in geo['interior']:
        d = radius_of(q, geo)
        if d > 3.5 and inner <= d <= outer:
            px[q] = OUT if d < inner + 1 else FRONT


def fill_tone(q, clip, look):
    """Palette index for a filled pixel, or None where a stripe gap shows the floor."""
    x, y = q
    # Stripes always cross a diagonal shape's axis instead of running along it.
    t = x - y if clip['direction'] in ('ne', 'sw') else x + y
    if look['stripes'] == 'pair':  # light + dark + gap: visible on any floor
        return {0: FILL, 1: FILL2}.get(t % 4)
    if look['stripes'] == 'hazard':
        return FILL if t // 2 % 2 == 0 else FILL2
    return FILL


def warn_frame(clip, geo, look, i):
    p = i / (WARN_FRAMES - 1)
    px = {q: OUT for q in geo['outline']}
    px.update({q: RIM for q in geo['rim']})
    px.update({q: OUT for q in geo['inner_edge']})
    px.update({q: RIM for q in geo['inner_lines']})
    if clip['fill_mode'] == 'travelling_band':
        # A fixed pip marks the pivot, so this never reads as an empty disk.
        for q in geo['interior']:
            d = radius_of(q, geo)
            if d <= 3.5:
                px[q] = RIM if d <= 2.5 else OUT
        if i:  # frame 0 is outline and pip only, like every other shape's first frame
            radius = 3.5 + p * 8.5
            draw_band(px, geo, radius - 1.5, radius + 1.5)
        return px
    # Scale progress to pixels this look actually draws, so frame 1 always shows fill.
    drawn = [v for q, v in geo['prog'].items() if fill_tone(q, clip, look) is not None]
    low, high = min(drawn), max(drawn)
    reach = low + p * (high - low)
    for q in geo['fillable']:
        v = geo['prog'][q]
        if p > 0 and v <= reach + 1e-9:
            if clip['fill_mode'] == 'ticks_close' and radius_of(q, geo) > 7:
                # Ticks are too thin for a stripe pattern: a dark + bright pair instead.
                dx, dy = q[0] - geo['pivot'][0] + .5, q[1] - geo['pivot'][1] + .5
                px[q] = OUT if (dx if abs(dx) < 1 else dy) < 0 else FRONT
                continue
            tone = fill_tone(q, clip, look)
            if tone is None:
                continue
            px[q] = FRONT if tone == FILL and i < WARN_FRAMES - 1 and v > reach - 0.15 * (high - low) else tone
    return px


def hold_frame(clip, geo, look):
    px = warn_frame(clip, geo, look, WARN_FRAMES - 1)
    if clip['fill_mode'] == 'travelling_band':
        draw_band(px, geo, 11.5, 15)
        return px
    # The armed state: a second bright rim just inside the first, on every look.
    for q in geo['fillable']:
        if clip['fill_mode'] == 'ticks_close' and radius_of(q, geo) > 7:
            continue
        if any(n in geo['rim'] or n in geo['inner_lines'] for n in neighbours(*q)):
            px[q] = FRONT
    return px


def rim_walk(rim_pixels):
    """Distance along the rim from a fixed start, so dashes follow the contour."""
    order, seen = {}, set()
    for start in sorted(rim_pixels):
        if start in seen:
            continue
        queue = deque([(start, 0)])
        seen.add(start)
        while queue:
            (x, y), dist = queue.popleft()
            order[(x, y)] = dist
            for ax, ay in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)):
                n = (x + ax, y + ay)
                if n in rim_pixels and n not in seen:
                    seen.add(n)
                    queue.append((n, dist + 1))
    return order


def cancel_frame(clip, geo, look, c, hold):
    """Cancel breaks the outline into dashes. Warning frames always keep it unbroken."""
    on, off = CANCEL_DASH[c]
    rim_pixels = geo['rim'] | geo['inner_lines']
    walk = rim_walk(rim_pixels)
    kept = {q for q, dist in walk.items() if dist % (on + off) < on}
    px = {q: CANCEL_RIM[c] for q in kept}
    for q in kept:
        for n in neighbours(*q):
            if n not in rim_pixels and n in hold and hold[n] == OUT:
                px[n] = OUT
    level = CANCEL_DOTS[c]
    if level:
        for q, tone in hold.items():
            if tone in (FILL, FILL2, FRONT) and BAYER[q[1] % 4][q[0] % 4] < level:
                px[q] = DIM
    return px


def clip_frames(clip, look_name):
    """Return FRAMES dictionaries of {(x, y): palette index} and the clip's geometry."""
    look = LOOKS[look_name]
    geo = geometry(clip)
    frames = [warn_frame(clip, geo, look, i) for i in range(WARN_FRAMES)]
    hold = hold_frame(clip, geo, look)
    frames.append(hold)
    frames.extend(cancel_frame(clip, geo, look, c, hold) for c in range(CANCEL_FRAMES))
    return frames, geo


def phase_of(index):
    if index < WARN_FRAMES:
        return 'warning'
    return 'hold' if index == WARN_FRAMES else 'cancel'
