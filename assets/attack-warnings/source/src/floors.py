"""Plain test floors for the preview: 32x32 repeating tiles on the same 2px grid."""
from PIL import Image

ART = 16


def _hex(value):
    return tuple(bytes.fromhex(value[1:])) + (255,)


def _flagstone(base, seam, fleck):
    """Two offset slabs per tile, with a few fixed flecks."""
    im = Image.new('RGBA', (ART, ART), _hex(base))
    for x in range(ART):
        im.putpixel((x, 0), _hex(seam))
        im.putpixel((x, 8), _hex(seam))
    for y in range(0, 8):
        im.putpixel((5, y), _hex(seam))
    for y in range(8, ART):
        im.putpixel((12, y), _hex(seam))
    for x, y in ((2, 3), (9, 5), (13, 2), (3, 12), (8, 11), (14, 14)):
        im.putpixel((x, y), _hex(fleck))
    return im.resize((ART * 2, ART * 2), Image.NEAREST)


def all_floors():
    return {
        'dark': _flagstone('#2b2b38', '#22222c', '#34343f'),
        'light': _flagstone('#d6ceba', '#c4bba4', '#ded7c6'),
    }
