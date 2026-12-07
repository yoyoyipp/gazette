"""Draws Mote's sleep screen for KOReader: 1236x1648 greyscale PNG.
Mote asleep in a little pixel garden under the stars, with one quote.
Usage: python3 -I scripts/make_sleepscreen.py  (needs Pillow; reads Mote's sprite via luajit)."""
import os, subprocess
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PLUG = os.path.join(ROOT, "kindle", "gazette.koplugin")
FONTS = os.path.join(PLUG, "fonts")
W, H = 1236, 1648
INK, MID, SOFT, PAPER = 0, 0x33, 0x55, 255
COLOURS = {"#": INK, "o": PAPER, "g": 0x77}  # same as the app's PixelArt

QUOTE = [
    "Through primrose tufts, in that green bower,",
    "The periwinkle trailed its wreaths;",
    "And ’tis my faith that every flower",
    "Enjoys the air it breathes.",
]
CREDIT = "WILLIAM WORDSWORTH"

MOTE = subprocess.run(["luajit", "-e",
    'package.path="' + PLUG + '/?.lua;"..package.path; '
    'for _,r in ipairs(require("creature").sprite("asleep")) do print(r) end'],
    capture_output=True, text=True, check=True).stdout.split()

# Original pixel plants. '#' ink, 'g' grey, '.' empty. Bottom row sits on the ground.
TREE = """
#....#...#...
.#...#..#..#.
..#..#.#..#..
#..#.###.#...
.#..#####...#
..#..###..##.
...#..#..#...
....#.#.#....
.....###.....
......#......
......#......
......#......
.....###.....
....#####....
""".split()
PINE = """
....#....
...###...
..#####..
....#....
..#####..
.#######.
....#....
.#######.
#########
....#....
....#....
...###...
""".split()
TULIP = """
.#.#.#.
.#####.
.#####.
..###..
...#...
.#.#...
..##.#.
...##..
...#...
...#...
""".split()
PRIMROSE = """
..#.#..
.#####.
##.#.##
.#####.
..#.#..
...#...
...#.#.
...##..
...#...
""".split()
CACTUS = """
...##...
...##...
#..##...
#..##..#
##.##..#
.####.##
...####.
...##...
...##...
..####..
""".split()
MUSHROOM = """
..####..
.#.##.#.
########
...##...
...##...
""".split()
BUSH = """
...#.#.#...
..#.#.#.#..
.#.#.#.#.#.
#.#.#.#.#.#
.#.#.#.#.#.
..#.#.#.#..
....###....
.....#.....
""".split()
FERN = """
....#....
#...#...#
.#..#..#.
..#.#.#..
#..###..#
.#..#..#.
..#.#.#..
...###...
....#....
....#....
""".split()
SPROUTS = """
#.#...#.#
.#.....#.
.#.....#.
""".split()
GRASS = """
#..#.#..#
.#.#.#.#.
.#.#.##..
""".split()
VINE = """
.#.#..........#.#....
..#....##.....#.#....
.#.#..#..#.....#..##.
#.....#...#...#..#..#
.#....#....###...#...
..###.#..........#...
.....##...........###
""".split()

img = Image.new("L", (W, H), PAPER)
d = ImageDraw.Draw(img)

def sprite(rows, x, ground, px, colours=None):
    """Draw rows with the bottom row resting on y=ground, left edge at x."""
    colours = colours or {"#": INK, "g": 0x77}
    top = ground - len(rows) * px
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            if ch in colours:
                d.rectangle([x + i * px, top + j * px, x + (i + 1) * px - 1, top + (j + 1) * px - 1], fill=colours[ch])
    return len(rows[0]) * px

def star(cx, cy, s):
    for dx, dy in ((0, 0), (-1, 0), (1, 0), (0, -1), (0, 1)):
        d.rectangle([cx + dx * s, cy + dy * s, cx + dx * s + s - 1, cy + dy * s + s - 1], fill=INK)

GROUND = 1390

# Stars, tucked between the falling lines.
for cx, cy, s_ in ((1080, 190, 9), (110, 330, 6), (1060, 560, 6), (90, 640, 8), (1100, 760, 6),
                   (430, 860, 5), (820, 930, 8), (250, 1000, 6), (1010, 1080, 5), (560, 140, 5)):
    star(cx, cy, s_)

# Mote in the middle, smaller than in the app.
mpx = 13
mw = len(MOTE[0]) * mpx
mx = (W - mw) // 2
sprite(MOTE, mx, GROUND, mpx, COLOURS)

# One row of plants, no overlaps: laid out outwards from Mote on each side.
GAP = 18
left = [(FERN, 9), (TULIP, 11), (GRASS, 8), (TREE, 11)]   # nearest Mote first
right = [(MUSHROOM, 10), (PRIMROSE, 10), (CACTUS, 11), (PINE, 13)]
x = mx - GAP + 10   # Mote's sprite has a little empty margin
for rows, px in left:
    w = len(rows[0]) * px
    x -= w
    sprite(rows, x, GROUND, px)
    x -= GAP
x = mx + mw + GAP - 10
for rows, px in right:
    x += sprite(rows, x, GROUND, px) + GAP

# A few pebbles on the ground line.
for gx in (110, 240, 470, 560, 690, 760, 905, 1000):
    d.rectangle([gx, GROUND + 14, gx + 7, GROUND + 19], fill=0x77)

# The quote: small lines drifting down the page like falling leaves.
italic = ImageFont.truetype(os.path.join(FONTS, "LibreCaslonText-Italic.ttf"), 27)
mono = ImageFont.truetype(os.path.join(FONTS, "DMMono-Regular.ttf"), 17)

def drifting(text, f, x, y, angle, fill):
    box = d.textbbox((0, 0), text, font=f)
    tw, th = box[2] - box[0] + 20, box[3] - box[1] + 20
    layer = Image.new("L", (tw, th), 0)
    ImageDraw.Draw(layer).text((10 - box[0], 10 - box[1]), text, font=f, fill=255)
    layer = layer.rotate(angle, resample=Image.BICUBIC, expand=True)
    img.paste(Image.new("L", layer.size, fill), (x, y), layer)

PLACES = [(110, 230, 4), (520, 400, -5), (170, 580, 3), (560, 760, -4)]  # x, y, tilt in degrees
for line, (x, y, a) in zip(QUOTE, PLACES):
    drifting(line.replace("st", "s\u200ct"), italic, x, y, a, MID)
drifting(CREDIT, mono, 830, 850, -4, SOFT)

# A few pixel leaves falling with them.
LEAF = """
..##
.###
###.
#...
""".split()
for x, y, flip in ((780, 180, False), (930, 360, True), (120, 470, True), (1000, 640, False), (420, 720, False), (700, 1040, True)):
    rows = [r[::-1] for r in LEAF] if flip else LEAF
    sprite(rows, x, y, 7, {"#": 0x77})

out = os.path.join(ROOT, "sleepscreen", "mote-asleep.png")
img.save(out, optimize=True)
print(out, img.size)
