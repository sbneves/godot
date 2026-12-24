"""Draws the hooded hero, one pose at a time, by hand-placed parts: the hood and cloak come from
run_source.png (drawn with PixelLab) and base.png; legs, torso and arms are drawn here.

Coordinates: pixels, facing right, feet on y = GROUND. A layer is {(x, y): colour}. The hands are not
drawn: body() only says where they are, because their effects are animated on their own (bake.py)."""
import math
from pathlib import Path
from PIL import Image

HERE = Path(__file__).parent
GROUND = 35
CANVAS = (80, 72)
ORIGIN = (22, 20)          # where (0, 0) is in the canvas

K = (2, 2, 2, 255)         # outline
DARK, MID, LIGHT = (37, 53, 59, 255), (65, 94, 97, 255), (105, 138, 133, 255)   # clothes
NEAR_LEG = ((69, 66, 107, 255), (101, 75, 59, 255), (62, 40, 30, 255))          # trousers, boot, sole
FAR_LEG = ((43, 36, 58, 255), (66, 42, 33, 255), (46, 28, 24, 255))
BELT = {'m': (75, 51, 38, 255), 'g': (132, 77, 29, 255), 'y': (249, 197, 100, 255)}
TORSO = ['.dttl', 'ddttl', 'ddttl', 'ddtt.', 'ddtt.', 'mmgy.']
EYELID = (35, 28, 26, 255)

_strip = Image.open(HERE / 'run_source.png').convert('RGBA')
SOURCE = [_strip.crop((40 * i, 0, 40 * i + 40, 40)) for i in range(8)]
BASE = Image.open(HERE / 'base.png').convert('RGBA')

# --- the run: 8 frames, 52 px of ground -------------------------------------
BOB = [1, 1, 0, -2] * 2
# knee and ankle from the hip: landing, middle, push, flight, heel up, folded, knee up, reaching
STRIDE = [((3.2, 2.4), (3.8, 6)), ((2.6, 3), (-.2, 6)), ((-1.4, 3.6), (-5, 6.6)), ((-2.6, 3.2), (-7, 4.8)),
          ((-1.2, 3.8), (-5.4, 2.6)), ((2, 3.4), (-1.8, 3)), ((4, 1.4), (1.6, 4.4)), ((4.2, 1.6), (5.8, 4.8))]
SOLES = [[(2, 0)], [(2, 0)], [(0, 1), (1, 1)], [(-1, 0), (-1, 1), (0, 1)], [(-1, 0), (-1, -1), (-1, 1)],
         [(-1, 0), (-1, 1), (0, 1)], [(0, 1), (1, 1)], [(2, 0), (2, -1)]]
# --- feet from the hip (far, near) in the air
AIR = {'push': ((1.2, 8), (-3, 8.4)), 'tuck': ((4.2, 3.6), (.4, 5.4)), 'apex': ((3.6, 5), (-1.6, 6)),
       'fall': ((3, 6.6), (-2.6, 6.4)), 'hurt': ((5.4, 5), (2.6, 6.6)), 'limp': ((0, 8), (-2, 7.6))}


def lerp(a, b, t):
    return tuple(p + (q - p) * t for p, q in zip(a, b))


def is_cloth(c):
    return c[3] and c[1] >= c[0] and c[2] >= c[1] - 12 and 36 < max(c[:3]) and max(c[:3]) - min(c[:3]) > 5


def segment(layer, a, b, colour, width):
    for k in range(13):
        x, y = a[0] + (b[0] - a[0]) * k / 12, a[1] + (b[1] - a[1]) * k / 12
        for i in range(width):
            layer[(math.floor(x) + i, math.floor(y))] = colour


def outline(layer, part, skip=lambda z: False):
    """Outlines `part` on `layer`, except where `skip` says."""
    for (x, y) in part:
        for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            z = (x + a, y + b)
            if z not in part and not skip(z):
                layer[z] = K


def close_outline(layer):
    for (x, y), c in list(layer.items()):
        if max(c[:3]) > 12:
            for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                layer.setdefault((x + a, y + b), K)


def joint(a, b, length, side):
    """The knee or elbow between a and b, both bones of the same length; side picks which way it bends."""
    dx, dy = b[0] - a[0], b[1] - a[1]
    d = max(.01, math.hypot(dx, dy))
    k = min(d, 2 * length - .01) / 2
    h = math.sqrt(max(0, length * length - k * k))
    return a[0] + dx / d * k - dy / d * h * side, a[1] + dy / d * k + dx / d * h * side


def leg(hip, foot, near, flat):
    layer = {}
    trousers, boot, sole = NEAR_LEG if near else FAR_LEG
    knee = joint(hip, foot, 4.2, -1)
    segment(layer, hip, knee, trousers, 2)
    shin = lerp(knee, foot, .35)
    segment(layer, knee, shin, trousers, 2)
    segment(layer, shin, foot, boot, 2)
    x, y = math.floor(foot[0]), math.floor(foot[1])
    for z in ((x + 2, y),) if flat else ((x + 1, y + 1), (x + 2, y + 1)):
        layer[z] = sole
    return layer


def running_leg(phase, hip, near):
    (kx, ky), (ax, ay) = STRIDE[phase]
    layer = {}
    knee, ankle = (hip[0] + kx, hip[1] + ky), (hip[0] + ax, hip[1] + ay)
    trousers, boot, sole = NEAR_LEG if near else FAR_LEG
    segment(layer, hip, knee, trousers, 2)
    shin = lerp(knee, ankle, .35)
    segment(layer, knee, shin, trousers, 2)
    segment(layer, shin, ankle, boot, 2)
    x, y = math.floor(ankle[0]), math.floor(ankle[1])
    for a, b in SOLES[phase]:
        layer[(x + a, y + b)] = sole
    return layer


def swing(u):
    """The arm while running, u from -1 (back) to 1 (forward): elbow and fist from the shoulder."""
    keys = [(-1, (-3.6, 1.6), (-3.2, 5.2)), (0, (-1.6, 3.4), (1.4, 4.8)), (1, (1.2, 3.2), (5, 1.2))]
    a, b = (keys[0], keys[1]) if u < 0 else (keys[1], keys[2])
    return lerp(a[1], b[1], u - a[0]), lerp(a[2], b[2], u - a[0])


def cloak(source, bob, shift, lift, wave):
    """lift: 1 = streaming behind, 0 = hanging, more = blown up. wave(u): ripple u px behind the back."""
    cloth = {(x, y): source.getpixel((x, y)) for x in range(19) for y in range(20, 36)
             if is_cloth(source.getpixel((x, y)))}
    layer = {}
    for x in range(2, 21):
        u = 20 - x
        up = .36 * u * lift + min(1, u / 6) * wave(u)
        for y in range(-2, 40):
            c = cloth.get((round(18 - u / 1.18), y - bob + round(up)))
            if c:
                layer[(x + shift, y)] = c
    return layer


def torso(bob, lean):
    colours = {'d': DARK, 't': MID, 'l': LIGHT, **BELT}
    return {(18 + round((5 - j) / 5 * lean) + k, 21 + bob + j): colours[ch]
            for j, row in enumerate(TORSO) for k, ch in enumerate(row) if ch != '.'}


def head(shift, dy):
    return {(x + shift, y + dy): SOURCE[0].getpixel((x, y)) for x in range(27) for y in range(20)
            if SOURCE[0].getpixel((x, y))[3]}


def body(legs, bob, lean, near, far, phase=0., lift=1., wave=1., head_down=0, behind=False):
    """legs: ('run', 0..7), ('stand',) or (a key of AIR,). near, far: fists from the shoulder.
    behind: the far arm passes in front of the belly, to the back.
    -> the layer behind the far hand, the one in front of it, the near fist and the far fist."""
    tilt = lean - 2
    hip, shoulder = (19, 27 + bob), (22 + round(tilt * .8), 21 + bob)
    back, front = {}, {}
    near, far = ((shoulder[0] + p[0], shoulder[1] + p[1]) for p in (near, far))

    def put(part, own=()):
        outline(front, part, lambda z: z in own)
        front.update(part)

    def far_arm(start):
        layer = {}
        elbow = joint(start, far, 4.6, 1)
        segment(layer, start, elbow, DARK, 2)
        segment(layer, elbow, far, DARK, 2)
        return layer

    if not behind:
        arm = far_arm((shoulder[0] + 1, shoulder[1]))
        outline(back, arm)
        back.update(arm)
    put(cloak(SOURCE[0], bob, round(tilt * .4), lift, lambda u: wave * math.sin(2 * math.pi * phase + u * .55)))
    far_hip = (hip[0] + 1, hip[1])
    if legs[0] == 'run':
        put(running_leg((legs[1] + 4) % 8, far_hip, False))
        put(running_leg(legs[1], hip, True))
    elif legs[0] == 'stand':
        put(leg(far_hip, (23.2, GROUND - 1), False, True))
        put(leg(hip, (15.2, GROUND - 1), True, True))
    else:
        f, n = AIR[legs[0]]
        put(leg(far_hip, (far_hip[0] + f[0], far_hip[1] + f[1]), False, False))
        put(leg(hip, (hip[0] + n[0], hip[1] + n[1]), True, False))
    chest = torso(bob, lean)
    put(chest, {z for z in front if z[0] <= 18 + max(0, lean)})
    shift = 3 + round(tilt * .8)
    front.update(head(shift, bob + head_down))
    for x in range(17 + shift, 23 + shift):
        for y in (20 + bob, 20 + bob + head_down):
            front.setdefault((x, y), DARK)
    if behind:
        arm = far_arm((shoulder[0] + 1, shoulder[1] + 1))
        outline(front, arm, lambda z: z in chest and z[1] < shoulder[1] + 2)
        front.update(arm)
    arm = {}
    elbow = joint(shoulder, near, 4.6, 1)
    segment(arm, shoulder, elbow, MID, 2)
    segment(arm, elbow, near, MID, 2)
    outline(front, arm, lambda z: z in chest and z[1] < shoulder[1] + 1)
    front.update(arm)
    close_outline(front)
    return back, front, (round(near[0]), round(near[1])), (round(far[0]), round(far[1]))


def run_arms(i):
    """-> near and far fists of frame i of the run, from the shoulder"""
    u = math.cos(2 * math.pi * (i - .5) / 8)       # the near leg lands at frame 0: its arm is back
    return swing(-u)[1], swing(u)[1]


def run(i):
    bob, front, back = BOB[i], {}, {}
    hip, shoulder = (19, 27 + bob), (22, 21 + bob)
    u = math.cos(2 * math.pi * (i - .5) / 8)
    (far_elbow, far), (near_elbow, near) = ([(shoulder[0] + p[0], shoulder[1] + p[1]) for p in swing(v)] for v in (u, -u))

    def put(part, own=()):
        outline(front, part, lambda z: z in own)
        front.update(part)

    arm, right = {}, lambda p: (p[0] + 1, p[1])
    segment(arm, right(shoulder), right(far_elbow), DARK, 2)
    segment(arm, right(far_elbow), right(far), DARK, 2)
    outline(back, arm)
    back.update(arm)
    put(cloak(SOURCE[i], bob, 0, 1, lambda k: 1.1 * math.sin(2 * math.pi * i / 4 + k * .55)))
    put(running_leg((i + 4) % 8, right(hip), False))
    put(running_leg(i, hip, True))
    chest = torso(bob, 2.5)
    put(chest, {z for z in front if z[0] <= 19})
    front.update(head(3, bob))
    for x in range(20, 26):
        front.setdefault((x, 20 + bob), DARK)
    arm = {}
    segment(arm, shoulder, near_elbow, MID, 2)
    segment(arm, near_elbow, near, MID, 2)
    outline(front, arm, lambda z: z in chest and z[1] < shoulder[1] + 1)
    front.update(arm)
    close_outline(front)
    return back, front, (round(near[0]) + 1, round(near[1])), (round(far[0] + 1) + 1, round(far[1]))


# --- standing still: moves the parts of base.png ------------------------------
def _cells(x0, y0, rows):
    return {(x0 + i, y0 + j) for j, r in enumerate(rows) for i, k in enumerate(r) if k != '.'}


_base = {(x, y): BASE.getpixel((x, y)) for x in range(32) for y in range(32) if BASE.getpixel((x, y))[3]}
# the two fists of base.png, outline included, around (25, 16) and (13, 22)
IDLE_FAR = {z: _base[z] for z in _cells(22, 13, ['..KKK', '.KKKKK', 'KKKKKK', '.KKKKK', '.KKKK', '..KK']) if z in _base}
IDLE_NEAR = {z: _base[z] for z in _cells(10, 20, ['.KKKK', 'KKKKKK', 'KKKKKK', '.KKKK', '..KK']) if z in _base}
BREATH = [0, 0, 0, 1, 1, 1, 1, 0]


def idle(i):
    sink, layer = BREATH[i], {}
    hands = IDLE_FAR.keys() | IDLE_NEAR.keys()
    is_leg = lambda x, y: (y >= 22 and x >= 12 or y >= 26 and x >= 11) and (x, y) not in IDLE_NEAR
    is_cloak = lambda x, y: x <= 10 and y >= 16 and (x, y) not in IDLE_NEAR
    put = lambda x, y, c: layer.__setitem__((x + 3, y + 6), c)
    for z, c in _base.items():
        if is_leg(*z):
            put(*z, c)
    for (x, y), c in _base.items():
        if is_cloak(x, y):
            put(x, y + sink + round(min(1., (11 - x) / 4) * 1.25 * math.sin(2 * math.pi * i / 8 + x * .75)), c)
    for (x, y), c in _base.items():
        if not is_leg(x, y) and not is_cloak(x, y) and (x, y) not in hands:
            put(x, y + sink, c)
    for x in range(11, 16):          # the sleeve and the cloak behind the fists
        for y in range(19, 22):
            put(x, y + sink, DARK if y < 21 else K)
    put(22, 16 + sink, MID)
    if i == 6:
        put(19, 12 + sink, EYELID)   # blink
    lag = BREATH[(i - 1) % 8]        # the hands follow one frame later
    return {}, layer, (16, 28 + lag), (28, 22 + lag)


# --- death ---------------------------------------------------------------------
def to_image(layer):
    im = Image.new('RGBA', CANVAS)
    for (x, y), c in layer.items():
        if 0 <= x + ORIGIN[0] < CANVAS[0] and 0 <= y + ORIGIN[1] < CANVAS[1]:
            im.putpixel((x + ORIGIN[0], y + ORIGIN[1]), c)
    return im


def falling_back(angle, fist):
    """Limp and turned back by `angle`, hands drawn, the lowest pixel on the ground."""
    back, front, near, far = body(('limp',), 0, 0, (-1.5, 8.4), (3.6, 8), lift=-.55, wave=0)
    im = to_image(back)
    for layer in (fist(far), front, fist(near)):
        im.alpha_composite(to_image(layer))
    im = im.rotate(angle, Image.NEAREST, center=(ORIGIN[0] + 20, ORIGIN[1] + 24))
    r = Image.new('RGBA', CANVAS)
    r.paste(im, (0, ORIGIN[1] + GROUND + 1 - im.getchannel('A').getbbox()[3]))
    return r


def lying(settle, fist):
    """On his back over the cloak, head to the left, eyes closed."""
    layer, g = {}, GROUND

    def put(part):
        outline(layer, part)
        layer.update(part)

    put({(x, y): MID if y == g - 1 and x % 5 else DARK for x in range(9, 31) for y in (g - 1, g) if y == g or x <= 28})
    put({(x, y): FAR_LEG[x >= 25] for x in range(20, 29) for y in (g - 5, g - 4)}
        | {(29, g - 5): FAR_LEG[2], (29, g - 6): FAR_LEG[2]})
    put({(x, y): NEAR_LEG[x >= 25] for x in range(20, 30) for y in (g - 3, g - 2)}
        | {(30, g - 3): NEAR_LEG[2], (30, g - 4): NEAR_LEG[2]})
    put({(x, y): [LIGHT, MID, MID, DARK, DARK][y - g + 6] for x in range(12, 20) for y in range(g - 6, g - 1)}
        | {(19, y): BELT['g'] for y in range(g - 5, g - 1)} | {(19, g - 6): BELT['y']})
    h = Image.new('RGBA', (40, 40))
    for (x, y), c in head(0, 0).items():
        h.putpixel((x, y), EYELID if x >= 18 and y >= 8 and min(c) > 205 else c)
    h = h.rotate(90)
    h = h.crop(h.getchannel('A').getbbox())
    layer.update({(x + 14 - h.width, y + g + 1 - h.height): h.getpixel((x, y))
                  for x in range(h.width) for y in range(h.height) if h.getpixel((x, y))[3]})
    arm = {}
    segment(arm, (15, g - 4), (20, g - 2 - settle), MID, 2)
    outline(layer, arm, lambda z: z[1] < g - 4)
    layer.update(arm)
    im = to_image(layer)
    for at in ((17, g - 8 + settle), (22, g - 1 - settle)):
        im.alpha_composite(to_image(fist(at)))
    return im
