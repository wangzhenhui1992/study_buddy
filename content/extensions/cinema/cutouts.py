"""Original paper-cut stars, forest, bridge and articulated fox. No network IO."""

from functools import lru_cache
from math import sin, cos, pi
from pathlib import Path
from random import Random

from PIL import Image, ImageDraw, ImageFont, ImageOps

WIDTH, HEIGHT = 1280, 720
FONT_DIR = Path(__file__).resolve().parents[3] / "app/assets/fonts"
CREAM = "#fff4d2"
HONEY = "#ffcb58"
COCOA = "#61382e"
INK = "#203552"
TEAL = "#245e66"
BARK = "#80503c"
ORANGE = "#eb743b"
SCARLET = "#c74c3d"
SNOW = "#fffaf0"


@lru_cache(maxsize=40)
def font(face, size):
    name = "NotoSansSC-Regular.otf" if face == "zh" else "Roboto-Bold.ttf"
    return ImageFont.truetype(FONT_DIR / name, size)


def arc(a, b, height, count=30):
    return [(a[0] + (b[0] - a[0]) * i / count,
             a[1] + (b[1] - a[1]) * i / count - height * 4 * i * (count - i) / count**2)
            for i in range(count + 1)]


class Paper:
    """Draw at two or three times the final scale and rasterize only once."""

    def __init__(self, size, scale=2, base=None):
        self.size = size
        self.s = scale
        self.page = base if base is not None else Image.new("RGBA", tuple(x * scale for x in size))
        self.draw = ImageDraw.Draw(self.page)

    def scaled(self, pt):
        return tuple(round(x * self.s) for x in pt)

    def oval(self, x, y, rx, ry, color, edge=None, width=1):
        self.draw.ellipse(self.scaled((x-rx, y-ry, x+rx, y+ry)), fill=color,
                          outline=edge, width=round(width * self.s))

    def box(self, xy, rad, color, edge=None, width=1):
        self.draw.rounded_rectangle(self.scaled(xy), round(rad*self.s), color,
                                    edge, width=round(width*self.s))

    def line(self, points, color, width=2, caps=False):
        self.draw.line([self.scaled(p) for p in points], color, round(width*self.s), joint="curve")
        if caps:
            for x, y in (points[0], points[-1]):
                self.oval(x, y, width/2, width/2, color)

    def poly(self, points, color):
        self.draw.polygon([self.scaled(p) for p in points], fill=color)

    def star(self, x, y, r, color, points=5, angle=0):
        pairs = []
        for i in range(2 * points):
            a = angle + i * pi / points
            radius = (1 if i % 2 == 0 else .51 if points == 5 else .34) * r
            pairs.append((x + radius * sin(a), y - radius * cos(a)))
        self.poly(pairs, color)

    def text(self, x, y, value, size, color, face="zh", stroke=0):
        lettering = font(face, int(size * self.s))
        l, t, r, b = self.draw.textbbox((0, 0), value, font=lettering)
        self.draw.text((round(x*self.s-(l+r)/2), round(y*self.s-(t+b)/2)),
                       value, fill=color, font=lettering, stroke_width=round(stroke*self.s))

    def finish(self):
        return self.page.resize(self.size, Image.Resampling.LANCZOS)


def mark(n):
    return round(115 + n * 104)


def conifer(paper, x, y, h, colors):
    paper.box((x-h*.03, y-h*.46, x+h*.03, y+6), 2, colors[0])
    for layer, color in enumerate(colors):
        width = h * (.32 - .046 * layer)
        low = y - h * (.16 + layer * .19)
        sides = [(x, low - .47*h)]
        for sign in (1, -1):
            end = x + sign * width
            if sign > 0:
                sides += arc((x, low - .47*h), (end, low), -.045*h, 12)
            else:
                sides += arc((end, low), (x, low - .47*h), -.045*h, 12)
        paper.poly(sides, color)
        paper.oval(x, low, width, .044*h, color)


def cottage(p, x, y, roof):
    p.box((x-47, y-92, x+47, y+1), 9, "#b07548", "#644044", 5)
    for row in range(3):
        p.line([(x-42, y-49+row*19), (x+42, y-49+row*19)], "#9c5f48", 3)
    p.box((x+14, y-133, x+32, y-94), 2, "#935145")
    p.box((x+10, y-137, x+36, y-127), 2, "#d99554")
    p.poly([(x-61, y-70), (x-48, y-91), (x-22, y-110), (x, y-147),
            (x+19, y-114), (x+42, y-95), (x+60, y-70)], roof)
    p.oval(x, y-70, 60, 8, "#7a4540")
    p.oval(x, y-70, 59, 4, "#ef9d57")
    p.oval(x, y-95, 11, 11, HONEY, "#703f37", 3)
    p.box((x-14, y-42, x+13, y), 8, "#604540")
    for delta in (-29, 29):
        p.box((x+delta-8, y-42, x+delta+8, y-19), 5, "#ffcb72", COCOA, 2)
        p.line([(x+delta, y-41), (x+delta, y-20)], COCOA, 2)


@lru_cache(maxsize=1)
def background():
    sky = ImageOps.colorize(Image.linear_gradient("L"), "#244173", "#ffc680",
                            "#a77b9a", midpoint=98, whitepoint=160)
    p = Paper((WIDTH, HEIGHT), base=sky.resize((WIDTH*2, HEIGHT*2)))
    rng = Random(89)
    for _ in range(112):
        x, y = rng.randrange(WIDTH), rng.randrange(290)
        radius = rng.choice([.8, 1, 1.1, 1.4, 1.8, 2.2])
        p.oval(x, y, radius, radius, rng.choice(["#ffdca4", "#f5dfce", "#adabc8"]))
    p.oval(1045, 105, 49, 49, "#f8e4ad")
    p.oval(1062, 89, 42, 42, "#545889")
    for x, y in [(151, 148), (214, 72), (936, 79), (1080, 183), (347, 120), (702, 175)]:
        p.star(x, y, 8, "#fee5ab", 4)
    for x, y in [(249, 202), (553, 180), (1005, 214)]:
        for dx, dy, r in [(-52, 2, 23), (-17, -10, 39), (20, 0, 33), (52, 3, 21)]:
            p.oval(x+dx, y+dy, r, r*.68, "#eab1a4")
        p.box((x-104, y+4, x+90, y+14), 6, "#eab1a4")
    for y, color, phase in [(282, "#857790", 0), (314, "#496c80", 2.1),
                            (362, "#315871", 4.7)]:
        p.poly([(0, 450)] + [(x, y + 21*sin(x/95+phase)+16*cos(x/66+phase))
                             for x in range(0, WIDTH+5, 5)] + [(WIDTH, 450)], color)
    for x in range(0, WIDTH+34, 35):
        conifer(p, x, 395, rng.randrange(60, 130), ("#284d60", "#28566a", "#356575"))
    # Water and long, broken reflections are painted into the static layer.
    p.box((0, 382, WIDTH, HEIGHT), 0, "#265970")
    for i in range(76):
        x, y, length = rng.randrange(WIDTH), rng.randrange(387, HEIGHT), rng.randrange(10, 85)
        p.line([(x, y), (x+length, y)], rng.choice(["#407482", "#32667b", "#204a65"]), 3, True)
    for x in (43, 58, 651, 1020, 1230):
        for j in range(12):
            span = rng.randrange(7, 33)
            y = 395 + j*29
            p.line([(x-span, y), (x+span, y)], "#c79975", 2, True)
    for x in [12, 60, 108, 150, 1127, 1169, 1240, 1280]:
        conifer(p, x, 387, rng.randrange(150, 231), ("#174054", "#1b5262", "#296661"))
    cottage(p, 1203, 379, "#d0574a")
    for edge, direction in [(0, 1), (WIDTH, -1)]:
        p.oval(edge, 386, 215, 28, "#22485a")
        p.oval(edge, 379, 197, 17, "#518664")
        conifer(p, edge + 18*direction, 387, 276, ("#123d47", "#154c4b", "#226660"))
        p.box((edge-35, -20, edge+37, 358), 22, "#462f44")
        for dx, y, radius in [(192, -10, 63), (100, 12, 86), (48, 76, 71),
                              (8, 126, 90), (0, 194, 52)]:
            p.oval(edge+dx*direction, y, radius, radius*.78, "#143a44")
            p.oval(edge+(dx+4)*direction, y-21, radius*.86, radius*.67, "#215654")
        for _ in range(42):
            dx = rng.uniform(10, 165)
            y = rng.uniform(1, 142 * (1-dx/190))
            p.oval(edge+direction*dx, y, 6, 3, "#397560")
        cord = arc((edge+direction*36, 24), (edge+direction*415, -26), -71)
        p.line(cord, "#5f4543", 3)
        for i in (4, 11, 18, 25):
            x, y = cord[i]
            p.line([(x, y), (x, y+10)], "#573a33", 2)
            p.oval(x, y+14, 5, 7, "#f9c067")
            p.oval(x, y+13, 3, 5, "#ffeb9c")
    # Sturdy piers under the mathematical number line.
    for i in range(0, 11, 2):
        x = mark(i)
        p.box((x-28, 514, x+28, 697), 9, "#503a43", INK, 5)
        p.box((x-20, 540, x-9, 685), 5, "#814f46")
        for y in (559, 569):
            p.box((x-34, y, x+34, y+8), 4, "#a46c48")
        if i < 10:
            rope = arc((x, 548), (mark(i+2), 548), -54)
            p.line(rope, "#43323a", 7)
            p.line(rope, "#9a654d", 3)
            for j in (7, 15, 23):
                xx, yy = rope[j]
                p.oval(xx, yy+8, 5, 7, "#ffc667")
    p.box((-25, 431, WIDTH+25, 549), 23, "#67403c", INK, 6)
    p.box((-16, 420, WIDTH+16, 448), 11, "#bd794a")
    for i in range(-1, 12):
        x = mark(i)
        p.box((x-50, 426, x+50, 539), 11, "#ab6644")
        p.box((x-50, 421, x+50, 529), 9, "#f0b667", BARK, 2)
        p.box((x-46, 424, x+46, 519), 7, "#ffe3a3")
        for dx in (-39, 39):
            p.oval(x+dx, 511, 2.6, 2.6, "#bb8147")
    p.line([(mark(0), 439), (1220, 439)], COCOA, 4)
    p.poly([(1237, 439), (1215, 428), (1215, 450)], COCOA)
    for i in range(11):
        p.line([(mark(i), 429), (mark(i), 449)], COCOA, 5, True)
    for edge in (0, WIDTH):
        for _ in range(17):
            dx, y, rr = rng.randrange(-185, 185), rng.randrange(706, 793), rng.randrange(36, 75)
            p.oval(edge+dx, y, rr, rr, rng.choice(["#123845", "#20504e", "#276059"]))
    return p.finish()


@lru_cache(maxsize=64)
def tile(n, kind):
    p = Paper((96, 72))
    if kind != "plain":
        fill = {"active": "#fffef7", "source": "#ffe2a3", "visited": "#a1e1c8"}[kind]
        edge = "#d3653b" if kind in ("source", "active") else "#418875"
        p.oval(48, 36, 35, 34, fill, edge, 4)
    p.text(48, 36, str(n), 51, COCOA if kind == "plain" else INK, face="latin")
    return p.finish()


@lru_cache(maxsize=4)
def lantern(size):
    p = Paper((80, 106), 3)
    p.oval(40, 23, 15, 20, COCOA)
    p.oval(40, 23, 11, 16, (0, 0, 0, 0))
    p.line([(40, 77), (40, 99)], "#bb5938", 5, True)
    p.oval(40, 59, 34, 30, "#ff9d39", COCOA, 4)
    p.oval(40, 58, 23, 29, "#ffda60", "#f9ad3c", 2)
    p.star(40, 58, 19, "#fffad8")
    for y in [29, 83]:
        p.box((21, y-4, 59, y+4), 3, SCARLET, COCOA, 2)
    return p.finish().resize((size, round(size*106/80)), Image.Resampling.LANCZOS)


def paste(img, sprite, x, y):
    img.paste(sprite, (round(x - sprite.width/2), round(y - sprite.height/2)), sprite)


@lru_cache(maxsize=144)
def fox(pose, blink, looking_left, tail, step=None):
    """Neutral, crouched, leaping and waving silhouettes with moving ears/tail."""
    p = Paper((276, 238))
    line = "#713f31"
    lifted = pose == "jump"
    crouch = pose == "crouch"
    down = 12 if crouch else 0
    # Brush, cream tip, then body so the brush passes behind the coat.
    tip = (37, 139 + tail * 4 - (13 if lifted else 0))
    p.line([(131, 188), (101, 192), (73, 181), tip], line, 50, True)
    p.line([(131, 188), (101, 192), (73, 181), tip], ORANGE, 43, True)
    p.line([(tip[0]+9, tip[1]+11), tip], CREAM, 42, True)
    p.oval(tip[0]+9, tip[1]+15, 10, 9, CREAM)
    for sign in (-1, 1):
        x = 138 + sign * (35 if lifted else 20)
        y = 205 if lifted else 218
        if step is not None:
            # Swing only the approaching foot up while the other pushes back.
            phase = step*pi/4
            x -= sign * 12*cos(phase)
            y -= max(0, sign * 10*sin(phase))
        p.line([(138+sign*17, 188), (x, y-2)], line, 19, True)
        p.oval(x+sign*4, y, 13, 7, line)
    p.oval(138, 169+down*.35, 39, 46-down*.33, ORANGE, line, 4)
    p.oval(138, 175, 26, 32, CREAM)
    for sign in (-1, 1):
        x = 138 + sign * (62 if lifted or sign > 0 else 35)
        y = 143 if lifted else 177
        if pose == "wave" and sign < 0:
            x, y = 70, 128 + tail * 3
        p.line([(138+sign*23, 158+down*.45), (x, y)], line, 21, True)
        p.line([(138+sign*23, 158+down*.45), (x, y)], ORANGE, 14, True)
        p.oval(x, y, 11, 10, line)
    p.box((98, 136+down, 178, 156+down), 9, "#117d81", line, 3)
    p.box((155, 148+down, 170, 177+down), 6, TEAL)
    p.line([(157, 167+down), (167, 167+down)], "#5dd1b4", 4)
    for sign in (-1, 1):
        x = 138 + sign * 58
        y = 23+down+tail*2
        p.poly([(x, y), (x+sign*11, 90+down), (138+sign*11, 64+down)], line)
        p.poly([(x, y+8), (x+sign*7, 87+down), (138+sign*19, 62+down)], ORANGE)
        p.poly([(x, y+20), (x+sign*4, 76+down), (138+sign*37, 63+down)], "#ffbf9d")
    p.oval(138, 97+down, 71, 55, ORANGE, line, 4)
    p.oval(138, 120+down, 51, 28, CREAM)
    for sign in (-1, 1):
        x = 138+sign*30
        p.oval(x, 117+down, 31, 20, CREAM)
        p.oval(x+sign*9, 119+down, 10, 5, "#ffa587")
        if blink or pose == "wave":
            p.line(arc((x-8, 102+down), (x+8, 102+down), 6), "#442d2c", 4, True)
        else:
            p.oval(x+2, 100+down, 9.5, 11.5, "#392736")
            p.oval(x, 96+down, 3.5, 3.5, SNOW)
            p.oval(x+6, 103+down, 1.6, 1.6, SNOW)
        p.line([(x-4, 79+down), (x+4, 76+down)], line, 3, True)
    p.oval(140, 112+down, 8, 5, "#422e32")
    p.line(arc((132, 122+down), (149, 122+down), -5), line, 3, True)
    if lifted or pose == "wave":
        p.oval(141, 126+down, 8, 6, line)
        p.oval(141, 129+down, 5, 3, "#ff9476")
    p.line(arc((137, 51+down), (144+tail, 21+down), 6), "#397350", 6, True)
    p.oval(153+tail*2, 19+down, 15, 8, "#7ccd73", "#336d49", 2)
    p.oval(134+tail*2, 28+down, 10, 6, "#a5cf67", "#336d49", 2)
    p.page = p.page.transpose(Image.Transpose.FLIP_LEFT_RIGHT) if looking_left else p.page
    return p.finish()


@lru_cache(maxsize=48)
def plaque(title, reading, math=False):
    p = Paper((616, 150))
    p.box((11, 16, 605, 143), 42, "#342d49")
    p.box((11, 7, 605, 134), 40, "#ed9952", COCOA, 4)
    p.box((21, 15, 595, 125), 33, CREAM)
    for x in [59, 557]:
        p.star(x, 70, 23, "#f5b344", 5)
        p.star(x, 70, 13, "#fff5b9", 5)
    if reading:
        p.text(308, 42, reading, 24, TEAL, "zh", .5)
    p.text(308, 88 if reading else 70, title, 58 if math else 46, INK,
           "latin" if math else "zh", 0 if math else 1)
    return p.finish()


@lru_cache(maxsize=16)
def glint(radius):
    r = radius
    p = Paper((r*2+2, r*2+2))
    p.star(r+1, r+1, r, HONEY, 4)
    p.star(r+1, r+1, .54*r, SNOW, 4)
    return p.finish()
