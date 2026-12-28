"""Draws the hooded hero, one pose at a time, by hand-placed parts: the hood and cloak come from
run_source.png (drawn with PixelLab); legs, torso and arms are drawn here.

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

# --- the run: 8 frames, 52 px of ground -------------------------------------
BOB = [1, 1, 0, -2] * 2
# knee and ankle from the hip: landing, middle, push, flight, heel up, folded, knee up, reaching
STRIDE = [((3.2, 2.4), (3.8, 6)), ((2.6, 3), (-.2, 6)), ((-1.4, 3.6), (-5, 6.6)), ((-2.6, 3.2), (-7, 4.8)),
          ((-1.2, 3.8), (-5.4, 2.6)), ((2, 3.4), (-1.8, 3)), ((4, 1.4), (1.6, 4.4)), ((4.2, 1.6), (5.8, 4.8))]
SOLES = [[(2, 0)], [(2, 0)], [(0, 1), (1, 1)], [(-1, 0), (-1, 1), (0, 1)], [(-1, 0), (-1, -1), (-1, 1)],
         [(-1, 0), (-1, 1), (0, 1)], [(0, 1), (1, 1)], [(2, 0), (2, -1)]]
# --- feet from the hip (far, near) in the air
AIR = {'push': ((1.2, 8), (-3, 8.4)), 'tuck': ((4.2, 3.6), (.4, 5.4)), 'apex': ((3.6, 5), (-1.6, 6)),
       'fall': ((3, 6.6), (-2.6, 6.4)), 'hurt': ((5.4, 5), (2.6, 6.6))}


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


def standing_leg(hip, foot, near):
    """One straight line from the hip to the ankle, 2 px wide in both legs, and the whole boot on the
    ground: the heel 1 px behind the ankle and the toe 1 px ahead."""
    layer = {}
    trousers, boot, sole = NEAR_LEG if near else FAR_LEG
    x, y = math.floor(foot[0]), math.floor(foot[1])
    top = math.floor(hip[1])
    end = (x, y) if near else (x + 1, y - 1)
    for row in range(top, y):
        left = round(hip[0] + (end[0] - hip[0]) * (row - top) / (end[1] - top))
        layer[(left, row)] = layer[(left + 1, row)] = boot if row > y - 4 else trousers
    layer[(x, y)] = layer[(x + 1, y)] = boot
    layer[(x + 2, y)] = layer[(x + 3, y)] = sole
    return layer


def running_leg(phase, hip, near, sink=0):
    """sink: how much lower than usual the hip is. The feet stay where the run puts them and the knees bend."""
    (kx, ky), (ax, ay) = STRIDE[phase]
    layer = {}
    knee, ankle = (hip[0] + kx, hip[1] + ky), (hip[0] + ax, hip[1] + ay)
    if sink:
        ankle = (ankle[0], min(ankle[1], GROUND - (1 if SOLES[phase][0][1] == 0 and len(SOLES[phase]) == 1 else 2)) if phase < 3
                 else min(ankle[1] - sink * .5, GROUND - 2))
        knee = joint(hip, ankle, 4.2, -1)
        knee = (knee[0], min(knee[1], GROUND - 2))
    trousers, boot, sole = NEAR_LEG if near else FAR_LEG
    segment(layer, hip, knee, trousers, 2)
    shin = lerp(knee, ankle, .35)
    segment(layer, knee, shin, trousers, 2)
    segment(layer, shin, ankle, boot, 2)
    x, y = math.floor(ankle[0]), math.floor(ankle[1])
    for a, b in SOLES[phase]:
        layer[(x + a, y + b)] = sole
    return layer


def kneeling_leg(hip, near, toes=-7):
    """The knee on the ground under the hip, the shin behind it."""
    layer = {}
    trousers, boot, sole = NEAR_LEG if near else FAR_LEG
    knee = (hip[0] + 1.5, GROUND - 1)
    segment(layer, hip, knee, trousers, 2)
    segment(layer, knee, (hip[0] - 2, GROUND - 1), trousers, 2)
    segment(layer, (hip[0] - 2, GROUND - 1), (hip[0] + toes, GROUND - 1), boot, 2)
    for x in (0, 1):
        layer[(math.floor(hip[0] + toes) + x, GROUND)] = sole
    return layer


def swing(u):
    """The arm while running, u from -1 (back) to 1 (forward): elbow and fist from the shoulder."""
    keys = [(-1, (-3.6, 1.6), (-3.2, 5.2)), (0, (-1.6, 3.4), (1.4, 4.8)), (1, (1.2, 3.2), (5, 1.2))]
    a, b = (keys[0], keys[1]) if u < 0 else (keys[1], keys[2])
    return lerp(a[1], b[1], u - a[0]), lerp(a[2], b[2], u - a[0])


def cloak(source, bob, shift, lift, wave, width=18):
    """lift: 1 = streaming behind, 0 = hanging, more = blown up. wave(u): ripple u px behind the back.
    width: how far behind him it goes, less than 18 = pressed against a wall."""
    cloth = {(x, y): source.getpixel((x, y)) for x in range(19) for y in range(20, 36)
             if is_cloth(source.getpixel((x, y)))}
    layer = {}
    for x in range(20 - width, 21):
        u = (20 - x) * 18 / width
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


def body(legs, bob, lean, near, far, phase=0., lift=1., wave=1., head_down=0, behind=False, tucked=False):
    """legs: ('run', 0..7), ('run', 0..7, sink), ('stand',), ('kneel',) or (a key of AIR,). near, far: fists from the shoulder.
    behind: the far arm passes in front of the belly, to the back. tucked: the cloak covers most of the near arm.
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
        put(running_leg((legs[1] + 4) % 8, far_hip, False, *legs[2:]))
        put(running_leg(legs[1], hip, True, *legs[2:]))
    elif legs[0] == 'kneel':
        put(kneeling_leg((far_hip[0] + 2, far_hip[1]), False))
        put(kneeling_leg(hip, True))
    elif legs[0] == 'stand':
        draw = standing_leg if bob <= 1 else lambda *a: leg(*a, True)
        put(draw(far_hip, (22.6, GROUND - 1), False))
        put(draw(hip, (15.8, GROUND - 1), True))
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
    if tucked:           # a fold of the cloak falls over it, down to the forearm
        arm = {z: DARK if z[1] < shoulder[1] + 2 else c for z, c in arm.items()}
        fold = {(x, y - 1) for x, y in arm if (x, y - 1) not in arm and x < shoulder[0] - 1}
        outline(front, arm, lambda z: z in fold or z in chest)
        front.update({z: LIGHT if z[1] > shoulder[1] + 2 else MID for z in fold})
    else:
        outline(front, arm, lambda z: z in chest and z[1] < shoulder[1] + 1)
    front.update(arm)
    close_outline(front)
    return back, front, (round(near[0]), round(near[1])), (round(far[0]), round(far[1]))


CHEST = ['dttttd', 'dttttd', 'dttttd', '.dttd.', '.dttd.', '.mygm.']      # from the front

def twisted(legs, bob, lean, near, far, back_turned, phase=0., lift=1., wave=1., head_down=0):
    """Going right and casting to the left: the legs of body(), and from the waist up he turns around, the
    head looking back. One shoulder is behind him and the other ahead. back_turned: he turns away from us, so
    the far shoulder is the one behind; otherwise towards us, and it is the near one. near, far: fists, each from
    its own shoulder. -> as body(), with both arms in front."""
    hip = (19, 27 + bob)
    middle = 20 + round(lean * .5)
    behind, ahead = (middle - 3, 21 + bob), (middle + 3, 21 + bob)
    near_shoulder, far_shoulder = (ahead, behind) if back_turned else (behind, ahead)
    near, far = ((s[0] + f[0], s[1] + f[1]) for s, f in ((near_shoulder, near), (far_shoulder, far)))
    front = {}

    def put(part, own=()):
        outline(front, part, lambda z: z in own)
        front.update(part)

    def arm(shoulder, fist, colour, side):
        layer, elbow = {}, joint(shoulder, fist, 4.6, side)
        segment(layer, shoulder, elbow, colour, 2)
        segment(layer, elbow, fist, colour, 2)
        return layer

    put(cloak(SOURCE[0], bob, round((lean - 2) * .4), lift, lambda u: wave * math.sin(2 * math.pi * phase + u * .55)))
    far_hip = (hip[0] + 1, hip[1])
    if legs[0] == 'run':
        put(running_leg((legs[1] + 4) % 8, far_hip, False))
        put(running_leg(legs[1], hip, True))
    elif legs[0] == 'stand':
        draw = standing_leg if bob <= 1 else lambda *a: leg(*a, True)
        put(draw(far_hip, (22.6, GROUND - 1), False))
        put(draw(hip, (15.8, GROUND - 1), True))
    else:
        f, n = AIR[legs[0]]
        put(leg(far_hip, (far_hip[0] + f[0], far_hip[1] + f[1]), False, False))
        put(leg(hip, (hip[0] + n[0], hip[1] + n[1]), True, False))
    colours = {'d': DARK, 't': MID, 'l': LIGHT, **BELT}
    chest = {(18 + round((5 - j) / 5 * (middle - 20)) + k, 21 + bob + j): colours[ch]
             for j, row in enumerate(CHEST) for k, ch in enumerate(row) if ch != '.'}
    if back_turned:              # the cloak falls over his back, its folds pulled towards the throw
        for (x, y) in chest:
            j = y - 21 - bob
            if j < 5:
                chest[(x, y)] = (LIGHT if (x + j) % 4 == 0 else DARK if (x + j) % 4 == 2 else MID)
    put(chest, {z for z in front if z[0] <= 18})
    put(arm(ahead, near if back_turned else far, MID if back_turned else DARK, 1), chest)
    # the arm that throws goes over the cloak, under the hood
    put(arm(behind, far if back_turned else near, MID, -1), chest)
    skull = {(2 * middle + 1 - x - 3, y): c for (x, y), c in head(0, bob + head_down).items()}
    front.update(skull)
    for x in range(middle - 2, middle + 4):
        for y in (20 + bob, 20 + bob + head_down):
            front.setdefault((x, y), DARK)
    close_outline(front)
    return {}, front, (round(near[0]), round(near[1])), (round(far[0]), round(far[1]))


def wall_leg(hip, foot, near):
    """A leg with the foot braking on a wall behind him, the sole against it."""
    layer = {}
    trousers, boot, sole = NEAR_LEG if near else FAR_LEG
    knee = joint(hip, foot, 4.4, -1)
    segment(layer, hip, knee, trousers, 2)
    shin = lerp(knee, foot, .3)
    segment(layer, knee, shin, trousers, 2)
    segment(layer, shin, foot, boot, 2)
    x, y = math.floor(foot[0]), math.floor(foot[1])
    layer[(x, y + 1)] = boot
    for dy in (-1, 0, 1):
        layer[(x - 1, y + dy)] = sole
    return layer


WALL_SHOULDER = (24, 21)
GRIP = (-9, -7)            # the near fist, on the wall over his head


def on_wall(near, far, phase=0., head_down=0, behind=False):
    """Sliding down a wall behind him, at x = 13: he hangs from the near hand, leaning out, and brakes with
    the feet. near, far: fists from the shoulder. The rest is as in body()."""
    hip, shoulder = (18, 27), WALL_SHOULDER
    back, front = {}, {}
    near, far = ((shoulder[0] + f[0], shoulder[1] + f[1]) for f in (near, far))

    def put(part, own=()):
        outline(front, part, lambda z: z in own)
        front.update(part)

    start = (shoulder[0] + 1, shoulder[1] + (1 if behind else 0))
    elbow, far_arm = joint(start, far, 4.6, 1), {}
    segment(far_arm, start, elbow, DARK, 2)
    segment(far_arm, elbow, far, DARK, 2)
    if not behind:
        outline(back, far_arm)
        back.update(far_arm)
    # the cloak, blown up by the fall, fills the gap between his back and the wall
    put(cloak(SOURCE[0], 0, 1, 2.2, lambda u: .8 * math.sin(2 * math.pi * phase + u * .55), 7))
    put(wall_leg((hip[0] + 1, hip[1]), (21, 31), False))
    put(wall_leg(hip, (15, 34), True))
    colours = {'d': DARK, 't': MID, 'l': LIGHT, **BELT}
    chest = {(hip[0] - 1 + round((5 - j) / 5 * (shoulder[0] - hip[0] - 2)) + k, 21 + j): colours[ch]
             for j, row in enumerate(TORSO) for k, ch in enumerate(row) if ch != '.'}
    put(chest, {z for z in front if z[0] <= hip[0]})
    front.update(head(5, head_down))
    for x in range(22, 28):
        for y in (20, 20 + head_down):
            front.setdefault((x, y), DARK)
    if behind:
        outline(front, far_arm, lambda z: z in chest and z[1] < shoulder[1] + 2)
        front.update(far_arm)
    arm, elbow = {}, joint(shoulder, near, 5.6, 1)
    segment(arm, shoulder, elbow, MID, 2)
    segment(arm, elbow, near, MID, 2)
    outline(front, arm, lambda z: z in chest)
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


# --- standing still ------------------------------------------------------------
IDLE = 16          # frames of 0.1 s: one breath


def idle(i, near, far):
    """near, far: resting fists. He breathes, his hands follow a little later, the cloak sways."""
    turn = 2 * math.pi * i / IDLE
    sink, late = round((1 - math.cos(turn)) / 2), (1 - math.cos(turn - .6)) / 2
    drop = late - sink + .2
    pose = body(('stand',), sink, 0, (near[0], near[1] + drop), (far[0], far[1] + drop), i / IDLE,
                .35 + .12 * math.sin(turn), .8, tucked=True)
    if i in (11, 12):                # blink
        front = pose[1]
        for (x, y), c in front.items():
            if x > 18 and y < 21 + sink and min(c[:3]) > 205:
                front[(x, y)] = EYELID
    return pose


# --- death ---------------------------------------------------------------------
def to_image(layer):
    im = Image.new('RGBA', CANVAS)
    for (x, y), c in layer.items():
        if 0 <= x + ORIGIN[0] < CANVAS[0] and 0 <= y + ORIGIN[1] < CANVAS[1]:
            im.putpixel((x + ORIGIN[0], y + ORIGIN[1]), c)
    return im


def prone(settle, fist):
    """Face down, head to the right, the cloak over him. settle: 2 = the cloak still full of air, 0 = at rest."""
    layer, g = {}, GROUND

    def put(part):
        outline(layer, part)
        layer.update(part)

    for dy, (trousers, boot, sole) in ((-2, FAR_LEG), (0, NEAR_LEG)):
        put({(x, y + dy): trousers if x > 9 else boot for x in range(5, 17) for y in (g - 1, g)}
            | {(4, g - 1 + dy): sole, (4, g + dy): sole})
    arm = {}
    segment(arm, (32, g - 1), (41, g - 1), MID, 2)
    put(arm)
    mound = {}
    for x in range(10, 31):          # low over the legs, higher over the back, down to the neck
        u = (x - 10) / 20
        top = g - round(2.6 + 3.2 * math.sin(math.pi * min(1, .12 + u * .8)) + settle * .9 * math.sin(math.pi * u))
        for y in range(top, g + 1):
            fold = (x + (y - top) // 2) % 7 == 0 and y > top
            mound[(x, y)] = LIGHT if y == top and .3 < u < .9 else DARK if fold or y >= g - 1 else MID
    put(mound)
    layer.update({(x + 16, y + g - 19): EYELID if x >= 18 and y >= 8 and min(c[:3]) > 205 and x < 23 and y > 16 else c
                  for (x, y), c in head(0, 0).items()})
    close_outline(layer)
    im = to_image({z: c for z, c in layer.items() if z[1] <= g + 1})
    im.alpha_composite(to_image(fist((43, g - 1))))
    return im
