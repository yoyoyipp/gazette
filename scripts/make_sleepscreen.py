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

GROUND = 1110

# Stars, scattered across the sky above and beside Mote.
for cx, cy, s_ in ((200, 330, 10), (430, 270, 6), (640, 400, 8), (880, 300, 10), (1060, 450, 6),
                   (300, 560, 6), (990, 640, 8), (150, 760, 6), (510, 640, 5), (760, 540, 6),
                   (380, 820, 5), (860, 800, 5)):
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

# The quote.
italic = ImageFont.truetype(os.path.join(FONTS, "LibreCaslonText-Italic.ttf"), 38)
mono = ImageFont.truetype(os.path.join(FONTS, "DMMono-Regular.ttf"), 22)
y = 1250
for line in QUOTE:
    line = line.replace("st", "s‌t")  # Libre Caslon italic would join "st" into one letter
    w = d.textlength(line, font=italic)
    d.text(((W - w) / 2, y), line, font=italic, fill=MID)
    y += 58
y += 22
w = d.textlength(CREDIT, font=mono)
d.text(((W - w) / 2, y), CREDIT, font=mono, fill=SOFT)

out = os.path.join(ROOT, "sleepscreen", "mote-asleep.png")
img.save(out, optimize=True)
print(out, img.size)
