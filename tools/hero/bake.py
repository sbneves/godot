#!/usr/bin/env python3
"""Makes the hero's images and player/hero_frames.gd. Needs Python with Pillow, Node and pixelfx:

    git clone https://github.com/patch-gg/pixelfx /some/where/pixelfx
    (cd /some/where/pixelfx && git checkout 5294518ce7c72e48b6100a744596e0acf57f2826)
    python3 tools/hero/bake.py /some/where/pixelfx

poses.py draws the body and hero_fx.mjs the effects; the game only uses the results:
- hero_body.png: every pose without hands, packed. hero_frames.gd says where each one is.
- hero_hands.png: 24 columns (15 fps), one row per element and kind of hand, then the bare hands.
- hero_charge.png, hero_swap.png, hero_cast.png, hero_fade.png: the effects, one element after the other.
- hero_grip.png: the wind that holds his hand to a wall.
"""
import math
import subprocess
import sys
import tempfile
from pathlib import Path
from PIL import Image
import poses as p
from poses import lerp

ROOT = p.HERE.parent.parent / 'brackleys-beginner-tutorial'
SPRITES = ROOT / 'assets/sprites'
ELEMENTS = ['fire', 'wind']          # the order in the sheets, also in player/hero.gd
RAMPS = {'fire': [(168, 20, 0), (220, 44, 0), (248, 106, 0), (255, 174, 16), (255, 240, 154)],
         'wind': [(42, 106, 108), (95, 176, 166), (151, 220, 200), (212, 248, 232), (255, 255, 255)]}
GREYS = {(126, 126, 124): 1, (179, 178, 175): 2, (208, 208, 204): 4}

# --- hands -----------------------------------------------------------------
# kinds: still, running (its effect trails behind), sprint (smaller)
STILL, RUNNING, SPRINT = range(3)


def _fist(rows, x0, y0):
    colours = {'g': (126, 126, 124, 255), 'h': (179, 178, 175, 255), 'H': (208, 208, 204, 255)}
    part = {(x + x0, y + y0): colours[c] for y, r in enumerate(rows) for x, c in enumerate(r) if c != '.'}
    layer = {}
    p.outline(layer, part)
    return {**layer, **part}


FIST = _fist(['.hh.', 'ghHh', 'ghhg', '.gg.'], -2, -2)
HANDS = [FIST, FIST, _fist(['hh.', 'hHh', 'ghg'], -1, -1)]


def bare_hand(at):
    return {(x + at[0], y + at[1]): c for (x, y), c in FIST.items()}


def trailing(cell):
    """Running drags the flames backwards, more the higher they are."""
    r = Image.new('RGBA', cell.size)
    for y in range(32):
        r.paste(cell.crop((0, y, 32, y + 1)), (-max(0, 17 - y), y))
    return r


def hand(kind, element=None, sheet=None, frame=0):
    """A 32x32 cell with the hand at (16, 18)."""
    im = Image.new('RGBA', (32, 32))
    behind = front = None
    if element:
        behind, front = (sheet.crop((frame * 32, row * 32, frame * 32 + 32, row * 32 + 32)) for row in (0, 1))
        if element == 'fire' and kind in (RUNNING, SPRINT):
            behind, front = trailing(behind), trailing(front)
        im.alpha_composite(behind)
    for (x, y), c in HANDS[kind].items():
        at = (x + 16, y + 18)
        if c[:3] not in GREYS:       # the outline gives way where a flame touches the hand
            if element == 'fire' and behind.getpixel(at)[3] == 255:
                continue
        elif element:
            shade = GREYS[c[:3]]
            c = RAMPS[element][3 if shade == 2 and (kind == SPRINT or (x + y) % 2) else shade] + (255,)
        im.putpixel(at, c)
    if front:
        im.alpha_composite(front)
    return im


# --- poses ------------------------------------------------------------------
REST = {'stand': ((-7, 6.4), (7.6, 3.4)), 'air': ((-7, 1), (8, 1))}
LEGS = ['stand'] + ['run%d' % i for i in range(8)] + ['push', 'tuck', 'apex', 'fall']
LIFT = {'push': 1.3, 'tuck': .4, 'apex': .7, 'fall': 1.6}
# near fist, far fist, lean, head down for the frames of a cast; the last one is on the way back
CASTS = {
    'front': [((8.6, 3.4), (9.4, .4), 4, 0), ((9.4, 3.6), (10.2, .6), 4, 0), ((9, 3.6), (9.6, .6), 3, 0), ((5.5, 4.4), (8.6, 1.4), 2, 0)],
    'up': [((6.4, -10), (4.6, -13), -2, 1), ((6.6, -11), (4.8, -14), -2, 1), ((6.4, -10.4), (4.6, -13.4), -1.5, 1), ((6, -3), (8, -6), -.5, 0)],
    'up_front': [((9, -3.6), (9.6, -7), 0, 0), ((9.8, -4.2), (10.4, -7.6), 0, 0), ((9.4, -3.8), (10, -7), -.5, 0), ((6.4, 0), (9, -3), 0, 0)],
    'down_front': [((6, 8), (9, 6), 3.5, 0), ((6.4, 8.2), (9.4, 6.2), 3.5, 0), ((6, 8), (9, 6), 3, 0), ((3, 6.6), (8.6, 3.6), 1.5, 0)],
    'down': [((-1, 9), (6, 8), 2, 0), ((-1, 9), (6, 8), 2, 0), ((-1, 8.6), (6, 7.6), 2, 0), ((-3, 7), (7, 4), 1, 0)],
    'down_back': [((-7, 6), (-5, 8), 2.5, 0), ((-7.6, 6.4), (-5.6, 8.4), 2.5, 0), ((-7.4, 6.2), (-5.4, 8), 2.5, 0), ((-6, 6), (1, 8), 2, 0)],
    'back': [((-8.4, 2.4), (-7, 5), 3, 0), ((-9, 2.4), (-7.6, 5.2), 3, 0), ((-8.8, 2.6), (-7.4, 5.2), 3, 0), ((-7, 4.6), (0, 7.6), 2, 0)],
    'up_back': [((-8, -3), (-7.6, .4), 1.5, 0), ((-8.6, -3.6), (-8, 0), 1.5, 0), ((-8.2, -3.2), (-7.8, .2), 1.5, 0), ((-7, 2), (0, 6), 1.5, 0)],
}
# A quick cast takes only the hand of its element, with the same blow. The other fist
# meanwhile: the near one of a cast by the far hand, which is the fire's, and the reverse, the wind's.
FIRE = {'front': (-8, 3.6), 'up': (-6, 7.4), 'up_front': (-7.4, 5.6), 'down_front': (-8, 1), 'down': (-8, 0),
        'down_back': (-5, 6), 'back': (-5, 6), 'up_back': (-5, 6)}
WIND = {'front': (5, 7), 'up': (7.6, 4.4), 'up_front': (6, 7), 'down_front': (8.6, -1), 'down': (8.8, .4),
        'down_back': (8.6, .6), 'back': (8.4, 2), 'up_back': (8, 4)}
# Casting behind him as he goes, he twists from the waist up (poses.twisted()) and his legs go on: the
# fist that throws, the other one if it throws too, both from their own shoulders, over the 4 frames of
# the blow; and the one that doesn't, ahead of him. On a wall it is the CASTS above.
BEHIND = {
    'back': [((-9, .4), (-9, 3)), ((-9.8, .4), (-9.6, 3)), ((-9.4, .6), (-9.2, 3.2)), ((-6.6, 3), (-5, 5))],
    'up_back': [((-7.4, -6.6), (-8.4, -.6)), ((-8, -7.2), (-9, -1)), ((-7.6, -6.8), (-8.6, -.6)), ((-6.6, -1.6), (-5, 3))],
    'down_back': [((-6.4, 6), (-7.4, 7)), ((-7, 6.6), (-7.8, 7.6)), ((-6.8, 6.2), (-7.6, 7.2)), ((-4.6, 6.4), (-4, 7.4))],
}
AHEAD = (4.6, 4.4)
anims = {}          # name -> frames: (behind the far hand, in front of it, near, far, kind near, kind far, far hand in front)


def body(legs, bob, lean, near, far, *rest, **options):
    """p.body(), with the near arm under the cloak where it rests."""
    if legs[0] == 'stand' and math.dist(near, REST['stand'][0]) < 2:
        options['tucked'] = True
    return p.body(legs, bob, lean, near, far, *rest, **options)


def add(name, pose, kinds=(STILL, STILL), over=False):
    if name.startswith(('land', 'recover_run', 'dying')):              # bent so low, his foot would go into the ground
        pose = (pose[0], {z: c for z, c in pose[1].items() if z[1] <= p.GROUND + 1}, *pose[2:])
    anims.setdefault(name, []).append((p.to_image(pose[0]), p.to_image(pose[1]), pose[2], pose[3], *kinds, over))


def add_image(name, im):          # a pose with its hands drawn
    anims.setdefault(name, []).append((None, im, (0, 0), (0, 0), -1, -1, False))


def ease(k, n):
    return 1 - (1 - min(1, (k + 1) / n)) ** 2


def cast_behind(direction, element, k, legs, bob, phase, lift, wave):
    """A frame of the blow, before he turns back. element: whose hand throws alone, or None = both."""
    blow, second = BEHIND[direction][k]
    ahead = (AHEAD[0] + (1 if k == 1 else 0), AHEAD[1])
    near, far = {'fire': (ahead, blow), 'wind': (blow, ahead), None: (blow, second)}[element]
    return p.twisted(legs, bob, 1, near, far, element == 'fire', phase, lift, wave)


def legs_of(name):
    """-> legs for body(), bob, resting lean, resting fists, cloak lift, its ripple, phase, kinds of hands"""
    if name.startswith('run'):
        i = int(name[3])
        return ('run', i), p.BOB[i], 2.5, p.run_arms(i), 1., 1., i / 8, (RUNNING, RUNNING)
    if name == 'stand':
        return (name,), 0, 0, REST['stand'], .35, .5, 0, (STILL, STILL)
    return (name,), 0, 1, REST['air'], LIFT[name], .7, 0, (STILL, STILL)


def bake_poses():
    for i in range(p.IDLE):
        add('idle', p.idle(i, *REST['stand']))
    for i in range(8):
        add('run', p.run(i), (SPRINT, SPRINT))
    # in the air: pushing off, rising, at the top, falling
    add('air_push', body(('push',), 0, 1.4, (-4, 7.4), (6, 7), lift=.7, wave=.7))
    for k in range(3):
        w = ease(k, 3)
        add('air_rise', body(('tuck',), 0, 1.6, lerp((-4, 7.4), (-6.4, 4), w), lerp((6, 7), (8.4, -2.4), w), k / 8, .5, .7))
    add('cast_rise', body(('tuck',), 0, 1.4, (-2.6, 7.6), (6.6, 6), lift=.1, wave=.7))
    for name, near, far in (('air_top', (-6.4, 4), (8.4, -2.4)), ('cast_top', (-2.6, 7.6), (6.6, 6))):
        for k in range(5):
            w = k / 4
            add(name, body(('apex',), 0, 1.2, lerp(near, (-7, 1), w), lerp(far, (8, 0), w), k / 8, .6 + .4 * w, .7))
    for k in range(11):          # 3 to get there, 8 with the cloak waving
        w = min(1, (k + 1) / 4)
        add('air_fall', body(('fall',), 0, 1, lerp((-7, 1), (-7, -3), w), lerp((8, 0), (8, -3), w), k / 8, 1 + 1.1 * w, .7))
    # down a wall: the near hand always holds on, the far one balances, charges and casts
    rest = (7, 3)
    for k in range(10):          # 2 to grab it, 8 with the cloak waving
        w = min(1, (k + 1) / 3)
        add('slide', p.on_wall(lerp((-7, -1), p.GRIP, w), lerp((8, -3), (7, 3 + .6 * math.sin(math.pi * k / 4)), w), k / 8))
    for k in range(19):          # as the other charges: 3, then 8 still and shaking
        w, shake, ph = (ease(k, 4), 0, k / 8) if k < 3 else (1, (k - 3) % 2, (k - 3) // 2 / 8)
        add('charge_slide', p.on_wall(p.GRIP, lerp(rest, (6.4, 4 - shake), w), ph))
    for direction, blow in CASTS.items():
        for k in range(7):
            (near, far, _, look), w = blow[min(k, 3)], ease(k - 4, 4) if k > 3 else 0
            over = direction.endswith('back') and k < 3
            add(direction + '_slide', p.on_wall(p.GRIP, lerp(far, rest, w), k / 8, look, over), over=over)
    for i in range(8):           # off a ledge, from each frame of the run
        near, far = p.run_arms(i)
        for k in range(3):
            w = ease(k, 3)
            add('ledge', body(('apex',), 0, 1.2, lerp(near, (-6.7, 2), w), lerp(far, (8.2, -1), w), i / 8, .85, .7), (RUNNING, RUNNING))
    # landing: his knees take the blow, then he gets up; the cloak comes down after him
    for k, sink in enumerate((3, 6, 7, 6, 4, 2, 1)):
        w, up = ease(k, 2), max(0, (k - 4) / 3)
        near, far = lerp((-7, -1), (-5.5, 3 + sink * .3), w), lerp((8, -1), (7.5, 2 + sink * .4), w)
        add('land', body(('stand',), sink, 1 + sink * .6, lerp(near, REST['stand'][0], up), lerp(far, REST['stand'][1], up),
                           k / 8, .35 + [1.2, .9, .5, .2, 0, 0, 0][k], .7, round(sink / 4)))
    for i in range(8):           # the same while running, from each frame of the run
        near, far = p.run_arms(i)
        for k, sink in enumerate((2, 4, 5, 4, 3, 2, 1)):
            w = ease(k, 2)
            add('land_run', body(('run', i, sink), p.BOB[i] + sink, 2.5 + sink * .6, lerp((-7, -1), near, w), lerp((8, -1), far, w),
                                   i / 8, 1 + [1, .7, .4, .2, 0, 0, 0][k], .8, round(sink / 3)), (RUNNING, RUNNING))
    # charging: 3 frames to join the hands behind him, then held: 8 with the cloak waving, each
    # still and shaking (2 while running, whose legs already move)
    for name in LEGS + ['low']:
        legs, bob, lean, rest, lift, wave, phase, kinds = legs_of('stand' if name == 'low' else name)
        run = legs[0] == 'run'
        end_bob, end_lean = {'stand': (1, 0), 'low': (3, 1.5)}.get(name, (bob, 2.5 if run else 1.5))
        steps = [(ease(k, 4), 0, phase + (0 if run else k / 8)) for k in range(3)]
        steps += [(1, s, phase) for s in (0, 1)] if run else [(1, s, k / 8) for k in range(8) for s in (0, 1)]
        for w, shake, ph in steps:
            add('charge_' + name, body(legs, bob + round((end_bob - bob) * w), lean + (end_lean - lean) * w,
                                         lerp(rest[0], (-8, 3.4), w), lerp(rest[1], (-7, 6.6 - shake), w), ph, lift, wave,
                                         behind=w > .5), kinds, w > .5)
    # casting: 4 frames of the blow, 3 to come back
    for direction, blow in CASTS.items():
        for name in LEGS:
            legs, bob, lean, rest, lift, wave, phase, kinds = legs_of(name)
            run, low = legs[0] == 'run', direction.startswith('down')
            for k in range(7):
                near, far, tilt, look = blow[min(k, 3)]
                w = ease(k - 4, 4) if k > 3 else 0
                sink = (0 if run else 3 if low else 1) if name == 'stand' or run else 0
                if direction in BEHIND and k < 4:
                    add('%s_%s' % (direction, name), cast_behind(
                        direction, None, k, legs, bob + sink, phase + (0 if run else k / 8), lift + .35, wave), kinds, True)
                    continue
                add('%s_%s' % (direction, name), body(
                    legs, bob + (0 if k > 3 else sink), tilt + (1.2 if run and direction.startswith('up') and k < 3 else 0) + (lean - tilt) * w,
                    lerp(near, rest[0], w), lerp(far, rest[1], w), phase + (0 if run else k / 8),
                    lift + (.35 if k < 3 else 0), wave, look), kinds)
    # the same with one hand
    for element, others in (('fire', FIRE), ('wind', WIND)):
        for direction, other in others.items():
            for name in LEGS:
                legs, bob, lean, rest, lift, wave, phase, kinds = legs_of(name)
                run, low = legs[0] == 'run', direction.startswith('down')
                for k in range(7):
                    near, far, tilt, look = CASTS[direction][min(k, 3)]
                    if element == 'fire':
                        near = lerp(other, rest[0], .5 if k == 3 else .3 if run else 0)
                    else:
                        far = lerp(other, rest[1], .5 if k == 3 else .3 if run else 0)
                    w = ease(k - 4, 4) if k > 3 else 0
                    sink = (0 if run else 3 if low else 1) if name == 'stand' or run else 0
                    if direction in BEHIND and k < 4:
                        add('%s_%s_%s' % (element, direction, name), cast_behind(
                            direction, element, k, legs, bob + sink, phase + (0 if run else k / 8), lift + .35, wave), kinds, True)
                        continue
                    add('%s_%s_%s' % (element, direction, name), body(
                        legs, bob + (0 if k > 3 else sink), tilt + (1.2 if run and direction.startswith('up') and k < 3 else 0) + (lean - tilt) * w,
                        lerp(near, rest[0], w), lerp(far, rest[1], w), phase + (0 if run else k / 8),
                        lift + (.35 if k < 3 else 0), wave, look), kinds)
    # hurt: thrown back twice, touching the ground, stumbling; then getting up again
    for w in (1, .6):
        add('hurt', body(('hurt',), 0, -4 * w, (5.6, 3), (9, -1.6), .25, -.35, .4))
    add('hurt', body(('stand',), 4, 2.5, (-1.6, 7.4), (4.6, 7), .25, .6, .5))
    for name in LEGS[:9]:
        legs, bob, lean, rest, lift, wave, phase, kinds = legs_of(name)
        for k in range(4):
            w = ease(k, 4)
            add('recover_' + name, body(legs, round(3 * (1 - w)) + bob, 2.5 + (lean - 2.5) * w, lerp((-1.6, 7.4), rest[0], w),
                                          lerp((4.6, 7), rest[1], w), phase, lift, .5), kinds)
    # the white flash of a hit, with the hands
    back, front, near, far = body(('hurt',), 0, -4, (5.6, 3), (9, -1.6), .25, -.35, .4)
    im = p.to_image({**back, **bare_hand(far), **front, **bare_hand(near)})
    add_image('hit', Image.merge('RGBA', [im.getchannel('A')] * 4))
    # death: thrown up, then limp until he is on the ground
    add('death', body(('hurt',), 0, -4, (5.6, 3), (9, -1.6), .25, -.35, .4))
    add('death', body(('hurt',), 0, -2.4, (3, 2), (8.4, -2.6), .5, .2, .4, 1))
    for k in range(4):
        add('death', body(('fall',), 0, -.5, (-4, -1.5), (7, -3), k / 4, 1.3, .8, 1))
    # his legs give way, he stays on his knees, and falls on his face
    for frames, legs, bob, lean, near, far, look, lift in (
            (1, 'stand', 3, 1.5, (-3, 5), (6, 3), 1, 1.1), (2, 'stand', 6, 3, (-2, 7.4), (5, 6.6), 2, .6),
            (1, 'kneel', 4, 2.5, (-2, 7.8), (4, 7.5), 2, .5), (4, 'kneel', 3, .5, (-2.6, 7.6), (3, 7.6), 1, .15),
            (4, 'kneel', 4, 1.5, (-1.8, 7.8), (3.4, 7.6), 2, .15), (2, 'kneel', 4, 5, (1.5, 7.6), (6, 6.8), 3, .4),
            (1, 'kneel', 6, 9, (6, 5), (9, 4), 6, .8)):
        for _ in range(frames):
            add('dying', body((legs,), bob, lean, near, far, len(anims.get('dying', ())) * .075, lift, .4, look))
    for settle in (2, 1, 0):
        add_image('dead', p.prone(settle, bare_hand))


def key_of(im, box):
    return box[2] - box[0], im.crop(box).tobytes()


def pack(width=1024):
    """-> the sheet and, per frame, the numbers of hero_frames.gd"""
    images, places = {}, {}
    for frames in anims.values():
        for frame in frames:
            for im in frame[:2]:
                box = im.getbbox() if im else None
                if box:
                    images.setdefault(key_of(im, box), im.crop(box))
    x = y = row = 0
    for key, im in sorted(images.items(), key=lambda k: (-k[1].height, -k[1].width)):
        if x + im.width > width:
            x, y, row = 0, y + row + 1, 0
        places[key] = (x, y)
        x, row = x + im.width + 1, max(row, im.height)
    sheet = Image.new('RGBA', (width, y + row))
    for key, im in images.items():
        sheet.paste(im, places[key])

    def numbers(im):
        box = im.getbbox() if im else None
        if not box:
            return [0] * 6
        key = key_of(im, box)
        return [*places[key], box[2] - box[0], box[3] - box[1], box[0] - p.ORIGIN[0], box[1] - p.ORIGIN[1]]
    return sheet, {name: [[*numbers(f[0]), *numbers(f[1]), *f[2], *f[3], f[4], f[5], int(f[6])] for f in frames]
                   for name, frames in anims.items()}


def main():
    if len(sys.argv) != 2:
        sys.exit('usage: python3 tools/hero/bake.py <pixelfx folder>')
    with tempfile.TemporaryDirectory() as tmp:
        subprocess.run(['node', p.HERE / 'hero_fx.mjs', sys.argv[1], tmp], check=True)
        fx = {(n, e): Image.open(Path(tmp) / f'{n}_{e}.png').convert('RGBA')
              for n in ('hand', 'charge', 'swap', 'cast', 'fade') for e in ELEMENTS}
        Image.open(Path(tmp) / 'grip.png').convert('RGBA').save(SPRITES / 'hero_grip.png')
    hands = Image.new('RGBA', (24 * 32, (len(ELEMENTS) * len(HANDS) + 1) * 32))
    for i, element in enumerate(ELEMENTS):
        for kind in range(len(HANDS)):
            for frame in range(24):
                hands.paste(hand(kind, element, fx['hand', element], frame), (frame * 32, (i * len(HANDS) + kind) * 32))
    for kind in range(len(HANDS)):
        hands.paste(hand(kind), (kind * 32, len(ELEMENTS) * len(HANDS) * 32))
    hands.save(SPRITES / 'hero_hands.png')
    for name in ('charge', 'swap', 'cast', 'fade'):
        parts = [fx[name, e] for e in ELEMENTS]
        sheet = Image.new('RGBA', (parts[0].width, sum(im.height for im in parts)))
        for i, im in enumerate(parts):
            sheet.paste(im, (0, i * im.height))
        sheet.save(SPRITES / f'hero_{name}.png')
    bake_poses()
    sheet, frames = pack()
    sheet.save(SPRITES / 'hero_body.png')
    lines = ['class_name HeroFrames', '## Made by tools/hero/bake.py: do not edit.',
             '## Per frame: the part behind the far hand and the part in front of it (x, y, width, height in',
             '## hero_body.png, x, y in the pose), near hand x, y, far hand x, y, kind of near and far hand (-1 =',
             '## drawn in the pose), 1 if the far hand goes in front too. In the pose, his feet are on y = %d, facing right.' % (p.GROUND + 1),
             '', 'const POSES := {']
    for name, rows in frames.items():
        lines += ['\t"%s": [' % name] + ['\t\t[%s],' % ', '.join(map(str, r)) for r in rows] + ['\t],']
    (ROOT / 'player/hero_frames.gd').write_text('\n'.join(lines) + '\n}\n')
    print(sheet.size, sum(map(len, frames.values())), 'frames')


if __name__ == '__main__':
    main()
