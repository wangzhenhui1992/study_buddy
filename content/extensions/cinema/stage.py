"""The bridge timeline. Time-based poses also supply independent local stills."""

from functools import lru_cache
from math import cos, pi, sin

from PIL import Image

from cutouts import (COCOA, CREAM, HONEY, TEAL, WIDTH, Paper,
                     arc, background, fox, glint, lantern, mark, paste, plaque, tile)
from lesson import TITLE

# Timestamp, first number, direction, starts of the successive hops, arc duration.
DEMONSTRATIONS = [
    (30, 2, 1, (38, 40, 42), 1.30),
    (47, 5, -1, (54.5, 56.5), 1.30),
    (64, 7, -1, (77, 78.6, 80.2), 1.00),
]
# A cue beginning with a formula always has a separate question phase.
CARDS = [
    (0, TITLE, "mǐ lì de xīng dēng qiáo"),
    (15, "认识数射线", "rèn shi shù shè xiàn"),
    (22.5, "每格一样宽", "měi gé yí yàng kuān"),
    (25, "向右，数变大", "xiàng yòu   shù biàn dà"),
    (27.5, "向左，数变小", "xiàng zuǒ   shù biàn xiǎo"),
    (30, "起点不算一步", "qǐ diǎn bú suàn yí bù"),
    (35.5, "向右跳三格", "xiàng yòu tiào sān gé"),
    (38, "2 + 3 = ?", "向右跳三格"),
    (44, "2 + 3 = 5", "刚好三跳"),
    (47, "接住小树叶", "jiē zhù xiǎo shù yè"),
    (50.5, "向左跳两格", "xiàng zuǒ tiào liǎng gé"),
    (54.5, "5 − 2 = ?", "向左跳两格"),
    (58.5, "5 − 2 = 3", "接住啦"),
    (62.5, "轮到你啦！", "lún dào nǐ la"),
    (64, "7 − 3 = ?", "从七向左跳三格"),
    (81.8, "7 − 3 = 4", "落在四"),
    (84.5, "星灯亮啦！", "xīng dēng liàng la"),
    (86, "跳格小口诀", "tiào gé xiǎo kǒu jué"),
    (88, "先站好起点", "xiān zhàn hǎo qǐ diǎn"),
    (91, "加向右，减向左", "jiā xiàng yòu   jiǎn xiàng zuǒ"),
    (94, "跳一格，记一步", "tiào yì gé    jì yí bù"),
    (96.5, "一起去闯关", "yì qǐ qù chuǎng guān"),
]


def clamp(n):
    return min(1., max(0., n))


def ease(n):
    n = clamp(n)
    return n * n * (3 - 2 * n)


@lru_cache(maxsize=4)
def sign(direction):
    p = Paper((96, 58))
    for pad, ink in ((0, COCOA), (4, HONEY if direction > 0 else "#a8e9dc")):
        p.box((5+pad, 18+pad, 62, 40-pad), 5, ink)
        p.poly([(52+pad, 3+pad), (92-2*pad, 29), (52+pad, 55-pad)], ink)
    if direction < 0:
        p.page = p.page.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    return p.finish()


@lru_cache(maxsize=60)
def trail(direction, fraction):
    """One interval on the number ray. Draw only the part already traversed."""
    p = Paper((120, 90))
    points = arc((8, 72), (112, 72), 49, 28)[:fraction+1]
    if len(points) > 1:
        p.line(points, "#81392e", 11, True)
        p.line(points, "#ffe082" if direction == 1 else "#86eacb", 6, True)
        if fraction == 28:
            p.poly([(90, 65), (113, 76), (114, 53)], "#81392e")
    if direction < 0:
        p.page = p.page.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    return p.finish()


@lru_cache(maxsize=48)
def leaf(angle):
    p = Paper((58, 58), 3)
    p.poly([(6, 12), (21, 9), (35, 14), (43, 25), (45, 46),
            (25, 42), (12, 34), (6, 24)], "#96512c")
    p.poly([(9, 14), (22, 12), (33, 16), (40, 25), (42, 43),
            (26, 39), (14, 32), (9, 22)], "#f6a340")
    p.line([(12, 16), (49, 49)], "#91472f", 2, True)
    p.line([(13, 26), (26, 28), (24, 17)], "#ab5831", 2, True)
    return p.finish().rotate(angle, resample=Image.Resampling.BICUBIC)


@lru_cache(maxsize=40)
def origin(n, arrived):
    p = Paper((96, 50))
    p.box((3, 3, 93, 47), 18, TEAL if arrived else "#8b432e", CREAM, 2)
    p.text(48, 24, "落点" if arrived else "起点", 23, CREAM, stroke=.5)
    return p.finish()


@lru_cache(maxsize=30)
def shadow(width):
    p = Paper((150, 20))
    p.oval(75, 10, width, 8, "#342a425e")
    return p.finish()


def companion(image, number, height=0, t=0, facing=1, pose="idle", lamp=True, step=None):
    """Foot contact stays on the bridge, including anticipation and landing."""
    x = mark(number)
    y = 308 - height
    tail = round(2*sin(t*3.2))
    blink = (t+.5) % 4.3 < .16
    paste(image, shadow(round(63-height*.23)), x, 419)
    paste(image, fox(pose, blink, facing < 0, tail, step), x, y)
    if lamp:
        dy = 56 if pose == "jump" else 90
        paste(image, lantern(41), x + facing*(62 + tail), y+dy)


def draw_hops(image, t, demo):
    _, start, direction, jumps, duration = demo
    landed = sum(t >= when+duration for when in jumps)
    current = start + direction*landed
    pose = "idle"
    position = current
    height = 0.
    active = current
    for i, when in enumerate(jumps):
        p = (t-when)/duration
        a = start + direction*i
        if -.26 < p < 0 or 1 <= p < 1.17:
            pose = "crouch"
        if 0 <= p < 1:
            # Equal horizontal steps with constant downward acceleration.
            position = a + direction*p
            height = 48 * 4 * p*(1-p)
            pose = "jump"
            active = None
        if p > 0:
            paste(image, trail(direction, round(28*clamp(p))), mark(a+direction*.5), 386)
        if 1 <= p <= 1.5:
            rise = (p-1)*70
            for sign_x in (-1, 1):
                paste(image, glint(10), mark(a+direction)+sign_x*(58+rise*.5), 392-rise)
    for i in range(11):
        if i == active:
            kind = "active"
        elif i == start:
            kind = "source"
        elif 0 < (i-start)*direction <= landed:
            kind = "visited"
        else:
            kind = "plain"
        paste(image, tile(i, kind), mark(i), 484)
    paste(image, origin(start, False), mark(start), 568)
    if landed == len(jumps):
        paste(image, origin(current, True), mark(current), 568)
    elif t < jumps[0] and (t >= 35.5):
        paste(image, sign(direction), mark(start)+direction*(135 + 6*sin(t*3)), 292)
    # Count landings on the string above the tree, away from the arc and ears.
    for i in range(landed):
        x, y = [(87, 64), (175, 86), (264, 76)][i]
        progress = ease((t-jumps[i]-duration)/.38)
        paste(image, lantern(round(12+44*progress)), x, y+31*progress)
    companion(image, position, height, t, direction, pose, lamp=t < 84.5)
    if 47 <= t < 62.5:
        progress = clamp((t-47)/11.5)
        x = 120 + 325*progress**2 - 38*sin(progress*pi*3)
        y = 160 + 70*progress + 14*sin(progress*pi*4)
        paste(image, leaf(round(15*sin(min(t, 58.5)*2.8))*4), x, y)


def draw_intro(image, t):
    if t < 15:
        n = 2
        for i in range(11):
            if i <= (t-6)*2.4:
                paste(image, tile(i, "active" if i == n else "plain"), mark(i), 484)
        if t > 5.5:
            fire = min(10., (t-5.5)*2.4)
            paste(image, glint(13), mark(fire), 431)
        # The fox walks onto the unnumbered bridge before the numbers appear.
        stride = ease((t-.3)/4.7)
        step = round(stride*32) % 8 if 0 < stride < 1 else None
        companion(image, .25+stride*1.75, 3*abs(sin(pi*stride*8)), t, step=step)
        return
    if t < 22.5:
        pointer = 10 * clamp((t-15.25)/6.5)
    elif t < 25:
        pointer = 5.
    elif t < 27.5:
        pointer = 5+4*ease((t-25)/2.4)
    else:
        pointer = 9-5*ease((t-27.5)/2.3)
    for i in range(11):
        paste(image, tile(i, "active" if i == round(pointer) else "plain"), mark(i), 484)
    companion(image, 2, t=t)
    if 22.5 <= t < 25:
        for i in range(4, 7):
            paste(image, trail(1, 28), mark(i+.5), 386)
    else:
        side = 1 if t < 27.5 else -1
        if t >= 25:
            paste(image, sign(side), mark(pointer), 320)
        paste(image, glint(18), mark(pointer), 429)


def draw_finale(image, t):
    for i in range(11):
        kind = "active" if i == 4 else "plain"
        paste(image, tile(i, kind), mark(i), 484)
    if t < 91:
        paste(image, origin(4, False), mark(4), 568)
    if 91 <= t < 96.5:
        if t >= 92.5:
            paste(image, sign(-1), mark(2.45)-8*sin(t*4), 308)
        paste(image, sign(1), mark(5.55)+8*sin(t*4), 308)
    companion(image, 4, t=t, pose="wave" if t >= 96.5 else "idle", lamp=False)
    for i, n in enumerate((1, 7, 9, 3, 6, 2, 8, 5, 0, 10)):
        age = t-96.35-.2*i
        if age < 0:
            continue
        x = mark(n)+16*sin(age*2+i)
        y = 378 - 101*age
        paste(image, lantern(45), x, y)
        paste(image, glint(7), x+27, y+20)


def frame(t):
    image = background().copy()
    for i, (x, y) in enumerate([(251, 129), (173, 256), (802, 228), (964, 168),
                                (1091, 225), (1124, 336), (64, 114), (821, 369)]):
        # Fireflies wander slowly at the edge of the stage.
        phase = i*1.6 + t*.78
        paste(image, glint(6+round(2*sin(phase))), x+12*sin(phase), y+11*cos(phase))
    _, heading, pronunciation = next(item for item in reversed(CARDS) if t >= item[0])
    if t < 30:
        draw_intro(image, t)
    elif t < 86:
        demo = next(item for item in reversed(DEMONSTRATIONS) if t >= item[0])
        draw_hops(image, t, demo)
        if 84.5 <= t < 86:
            progress = ease((t-84.5)/1.5)
            paste(image, lantern(41), mark(4)-62-56*progress, 398-290*progress)
    else:
        draw_finale(image, t)
    # The last lanterns float behind the sign so its words stay legible.
    paste(image, plaque(heading, pronunciation, "=" in heading), WIDTH//2, 80)
    return image


def practice(start, direction, goal=None):
    """A short, wide crop for the embedded question. Never draw the solution."""
    image = background().copy()
    for n in range(11):
        paste(image, tile(n, "active" if n == start else "plain"), mark(n), 484)
    companion(image, start, facing=direction, lamp=False)
    paste(image, sign(direction), mark(start)+direction*128, 319)
    if goal is not None:
        paste(image, lantern(72), mark(goal), 333)
    return image.crop((0, 164, WIDTH, 565))
