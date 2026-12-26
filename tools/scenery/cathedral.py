"""Level 2, "cathedral": a ruined nave open to the night. Makes its terrain and all of its pictures from the
map below, like moonlight.py does for level 1.
    python3 tools/scenery/cathedral.py
Writes the ground tiles of levels/level_02.tscn (collision only, invisible) and assets/scenery/cathedral/*.png.
Everything else in the level (enemies, coins, checkpoints, blocks) is placed by hand in the .tscn."""
import sys
sys.dont_write_bytecode = True
from pathlib import Path
import pix
from pix import *
from stage import *

GAME = Path(__file__).resolve().parents[2] / 'brackleys-beginner-tutorial'
OUT, LEVEL = GAME / 'assets/scenery/cathedral', GAME / 'levels/level_02.tscn'

# --- the map: from tile, to tile, height in tiles. The top of height 0 is y = 32 in the level.
# The level of the charged jump: every obstacle asks for charged wind, each in its own way, and the maws hurry him while he
# charges. No fine movement: nothing narrow to land on, nothing that moves, and every fall has a floor and a way out.
TERRAIN = [
    (0, 6, 11), (6, 12, 1), (12, 21, 0),                                    # the shut doors; the step keeps the slime away from the start
    (21, 31, 4),                                                            # 1. a wall, straight up
    (31, 47, 0), (47, 53, 2),                                               # the nave, seen from above; a gallery over it, for those who leap that far
    (53, 75, 0), (75, 84, 5),                                               # 2. a low aisle: the way out is a hole in its roof
    (84, 90, 0), (90, 105, 5),                                              # 3. across the pit of the bell, to a guarded choir
    (105, 115, 7), (115, 124, 16),                                          # 4. the bell tower: up through its wooden floors
    (124, 131, 9), (131, 139, 13),                                          # 5. a leap far and down
    (139, 159, 11), (159, 168, 16),                                         # a closed chapel: he has to find the time to charge
    (168, 176, 12), (176, 182, 16),                                         # 6. too wide for wind shot straight down: it has to be aimed
    (182, 198, 18), (198, 200, 28)]                                         # the altar


def slab(a, b, h):
    """A stretch of upper floor, 2 tiles thick, whose top is at the height h."""
    return a, b, 2 - h, 4 - h


BLOCKS = [slab(36, 42, 6),                                                  # the gallery
          slab(57, 62, 5), slab(68, 75, 5),                                 # the roof of the aisle, with its hole
          (105, 107, 2 - 19, 2 - 10)]                                       # the near wall of the tower; he walks in under it
TILES, BOTTOM = 200, 7                    # width, and the row where the ground ends
TOP = -416                                # y of the top row of the picture in the level
STAGE = Stage(LEVEL, TERRAIN, [], BOTTOM, TOP, BLOCKS)

WALL = '0a0f16 111a23 1a2732 263743 354a55 4a626a 688283 90a89d c0d0b8 e8edd2'
STONE = '06090e 0c131a 14202a 20303b 30454f 466068 66827f 93ab9b c8d6bb'
DARK = '070b11'

ABOVE = 110                               # rows of the strips above the top of a phone's screen ("above" in the Backdrop)
WIDTH = 770                               # of the strips: 11 windows, 7 pillars


def ivy(L, m, seed, v, n, length=22, keep_edge=False):
    """Creepers that hang from the top edges of m."""
    r = np.random.default_rng(seed)
    top = m & ~shift(m, 0, 1, True)
    ys, xs = np.where(top)
    for k in r.integers(0, len(ys), n):
        x, y = int(xs[k]), int(ys[k])
        for i in range(int(keep_edge), int(r.integers(4, length))):
            if r.random() < .25: x += int(r.choice([-1, 1]))
            for dx in (-1, 0, 1):
                X, Y = x + dx, y + i
                if 0 <= X < pix.WW and Y < pix.H and m[Y, X] and not (keep_edge and top[Y, X]) and r.random() < .6:
                    L.v[Y, X] = v + r.random() * .1


def tracery(cx, top, w, seed, gone=.52):
    """The stone lace of a window, in pieces: a mullion, two small arches and a ring."""
    XX, YY = pix.XX, pix.YY
    q = w / 34
    small = lambda x: (abs(np.hypot(XX - x, YY - top - 38 * q) - 8 * q) < .8) & (YY < top + 38 * q)
    t = (abs(XX - cx) < 1) & (YY > top + 24 * q) | (abs(YY - top - 50 * q) < 1) | (abs(np.hypot(XX - cx, YY - top - 18 * q) - 7 * q) < 1) | small(cx - 8 * q) | small(cx + 8 * q)
    return t & (noise(200 + seed, 14, 14, 2) < gone)


# --- the background: strips that loop sideways
def background():
    canvas(WIDTH, 300)
    H, WW, XX, YY = pix.H, pix.WW, pix.XX, pix.YY
    S = Layer('070b17 0c1426 142238 20344d 324d64 4c6d7e 7a9a9c c9dbc8', .6)
    S.v = np.repeat(np.interp(np.arange(H) / 162, [0, .6, 1], [.1, .4, .56])[:, None], WW, 1)
    S.v += .16 * np.clip(noise(9, 128, 14, 4) - .5, -.2, .5)
    S.a[:] = True
    r = np.random.default_rng(9)
    for _ in range(190): S.v[int(r.integers(0, 110) * r.random() ** .4), r.integers(0, WW)] = r.choice([.68, .84, 1.], p=[.55, .33, .12])
    M = Layer('20344d 324d64 4c6d7e 7a9a9c aec4b4 dbe6cd f7f8e6', .3)
    x, y, rad = 236, 40, 24
    d = np.hypot(XX - x, YY - y); k = np.clip(1 - (d - rad) / 40, 0, 1) ** 1.6 * .6
    M.a = k > bayer(); M.v[:] = .12 + .25 * k
    n = noise(4, rad / 1.6, rad / 1.6)
    M.put(d <= rad, .97 - .25 * (n > .56) - .14 * (n > .7) - .22 * np.clip((XX - x + YY - y) / rad / 1.4, 0, 1))
    pictures = {'sky': stack(S, M)}

    # the wall of the side aisle, with its windows. The strip is cut where it fell down, so the loop doesn't show
    canvas(WIDTH, 300 + ABOVE)
    H, WW, XX, YY = pix.H, pix.WW, pix.XX, pix.YY
    U = ABOVE
    A = C = Layer(WALL, .5)
    m = broken(0, WW, U + 2, 34, 31, 7) | broken(96, 180, U - 22, 22, 6, 6, (34, 26)) | broken(385, 520, U - 28, 24, 12, 6, (34, 14)) | broken(600, 655, U - 14, 20, 15, 6, (20, 30))
    for a, b, seed in ((0, 40, 1), (232, 330, 2), (550, 600, 3), (735, WW, 4)): m &= ~C.box(a, 0, b, H) | broken(a, b, U + 58, 40, seed, 6)     # where it fell down
    holes, lace, frames = np.zeros_like(m), np.zeros_like(m), np.zeros_like(m)
    centres = [35 + 70 * i for i in range(11)]
    for k, cx in enumerate(centres):
        o = lancet(cx, 34, U + 28, U + 104); holes |= o
        frames |= lancet(cx, 42, U + 22, U + 107) & ~o
        lace |= tracery(cx, U + 28, 34, k) & o
    A.masonry(m & ~holes, .35, 6, 11, 4, .04, .09, .03, .6)
    A.masonry(frames & m, .45, 5, 5, 5, .04, .11, .04, .9)
    A.put(lace & m, .34); A.rim(lace & m, -1, 0, .14)
    wall = A.a.copy()
    A.rim(wall, 0, -1, .18); A.rim(wall, -1, 0, .1)
    A.add(wall, -.1 * np.clip((YY - U - 70) / 60, 0, 1) + .08 * (noise(8, 40, 30) - .5))
    A.add(wall & (YY == U + 109), .1); A.add(wall & (YY == U + 111), -.1)
    ivy(A, wall, 3, .18, 34, 30)
    BM = Layer('1a2732 263743 354a55 4a626a 688283 90a89d', 1)      # moonbeams through the windows
    for cx in centres:
        if not (frames & m & (abs(XX - cx) < 19) & (YY < U + 40)).sum() > 60: continue      # no window left
        beam = (abs(XX - cx - (YY - U - 60) * .55) < 15) & (YY > U + 46)
        k = np.clip(1 - (YY - U - 46) / 105, 0, 1) * .6 * (.75 + .5 * noise(cx, 20, 60, 1))
        BM.a |= beam & (k > bayer()); BM.v[beam] = (.35 + .5 * k)[beam]
    F = fog(WALL, U + 124, 30, 9, .8, 1.4); F.v = F.v * .2 + .32
    F.a |= YY > U + 142; F.v[YY > U + 142] = .3
    pictures['wall'] = stack(A, BM, F)

    # the pillars of the nave; the arches between them fell, here and there
    C = Layer(WALL, .5)
    r = np.random.default_rng(2)
    for i in range(7):
        x, cut = 55 + 110 * i, [None, 70, None, None, 92, None, 48][i]
        body = C.box(x - 9, U + 20, x + 9, U + 134) if cut is None else broken(x - 9, x + 9, U + cut, 14, i, 4, (0, 12)) & (YY < U + 134)
        C.masonry(body, .23, 11, 18, 50 + i, .03, .09, .04, 1)
        for dx in (-5, 0, 5): C.add(body & (XX == x + dx), -.06); C.add(body & (XX == x + dx + 1), .05)
        for q in (C.box(x - 13, U + 122, x + 13, U + 134), C.box(x - 11, U + 117, x + 11, U + 122)):
            C.masonry(q, .25, 6, 26, i, .02, .1, .06, 1)
        if cut is None:
            C.masonry(C.box(x - 12, U + 20, x + 12, U + 25) | C.box(x - 14, U + 15, x + 14, U + 20), .29, 5, 28, i, .02, .1, .07, 1)
            up = broken(x - 9, x + 9, U - 40, 34, 70 + i, 4) & (YY < U + 15)       # the wall over the arches
            C.masonry(up, .22, 7, 11, 90 + i, .03, .08, .03, .8)
            for side in (-1, 1):
                rr = np.hypot(XX - x - side * 62, (YY - U - 16) * 1.1)
                rib = (abs(rr - 50) < 4.5) & (YY < U + 16) & ((XX - x) * side > 6) & ((XX - x) * side < [55, 30, 38, 55, 22][(i * 2 + (side > 0)) % 5])
                C.masonry(rib, .27, 6, 6, i, .04, .1, .05, .8)
    C.rim(C.a.copy(), 1, 0, .17); C.rim(C.a.copy(), 0, -1, .13)
    ivy(C, C.a.copy(), 5, .15, 12, 36)
    C.add(C.a & (YY > U + 134), -.1)
    F = fog(WALL, U + 134, 28, 21, .85, 1.2); F.v = F.v * .2 + .4
    F.a |= YY > U + 150; F.v[YY > U + 150] = .34
    pictures['pillars'] = stack(C, F)
    return pictures


# --- the level itself
def ground():
    canvas(TILES * 16, BOTTOM * 16 - TOP)
    H, WW, XX, YY = pix.H, pix.WW, pix.XX, pix.YY
    y_of, solid = STAGE.y_of, STAGE.solid()
    D = STAGE.darkness(solid, DARK)                        # 1. the bottom of the gaps

    R = Layer(WALL)                                        # 2. what stands right behind the path, not solid

    def feet(m, y, reach=30, much=.1): R.add(m, np.clip(1 - (y - YY) / reach, 0, 1) * much)

    def wall(a, b, h, top, seed, windows=(), base=.2, ends=(10, 14)):
        y = y_of(h); m = broken(a, b, y - top, 16, seed, 6, ends) & (YY < y)
        for cx, w, up, tall in windows: m &= ~lancet(cx, w, y - up, y - up + tall)
        R.masonry(m, base, 6, 11, seed, .035, .08, .03, .6)
        for cx, w, up, tall in windows:
            hole = lancet(cx, w, y - up, y - up + tall)
            R.masonry(lancet(cx, w + 7, y - up - 4, y - up + tall + 3) & ~hole & m, base + .09, 5, 5, seed, .02, .09, .04, .9)
            t = tracery(cx, y - up, w, seed + cx) & hole; R.put(t, base + .08); R.rim(t, 1, 0, .12)
        R.rim(m, 1, 0, .13); R.rim(m, 0, -1, .16); feet(m, y)
        ivy(R, m, seed, .14, (b - a) // 14, 34)
        return m

    def pillar(x, h, tall, seed, whole=False):
        y = y_of(h); m = R.box(x - 7, y - tall, x + 7, y) if whole else broken(x - 7, x + 7, y - tall, 9, seed, 3, (7, 0)) & (YY < y)
        R.masonry(m, .23, 10, 14, seed, .02, .09, .04, 1)
        for dx in (-4, 0, 4): R.add(m & (XX == x + dx), -.06); R.add(m & (XX == x + dx + 1), .04)
        for q in [R.box(x - 11, y - 6, x + 11, y), R.box(x - 9, y - 10, x + 9, y - 6)] + ([R.box(x - 10, y - tall - 4, x + 10, y - tall), R.box(x - 12, y - tall - 8, x + 12, y - tall - 4)] if whole else []):
            R.masonry(q, .26, 5, 24, seed, .02, .09, .05, 1); m |= q
        R.rim(m, 1, 0, .17); R.rim(m, 0, -1, .14); feet(m, y, 24)

    def pew(x, h, seed, tipped=False):
        y = y_of(h)
        m = R.box(x, y - 8, x + 22, y - 6) | R.box(x, y - 8, x + 2, y) | R.box(x + 19, y - 8, x + 21, y) | R.box(x - 1, y - 16, x + 1, y - 6)
        if tipped: m = R.poly([(x, y - 1), (x + 20, y - 9), (x + 21, y - 6), (x + 2, y)]) | R.poly([(x + 13, y - 6), (x + 17, y - 15), (x + 19, y - 14), (x + 16, y - 6)])
        R.put(m, .13); R.rim(m, 0, -1, .3); R.rim(m, 1, 0, .1)

    def candles(x, h, tall=26):
        y = y_of(h); m = R.box(x, y - tall, x + 1, y) | R.box(x - 7, y - tall, x + 8, y - tall + 1) | R.box(x - 3, y - 1, x + 4, y) | R.box(x - 2, y - 2, x + 3, y - 1)
        for dx, t in ((-7, 5), (-4, 2), (0, 6), (3, 4), (7, 3)):
            c = R.box(x + dx, y - tall - t, x + dx + 1, y - tall); R.put(c, .74)
        R.put(m, .3); R.rim(m, 0, -1, .16)

    def statue(x, h, seed, headless=False):
        """A hooded saint on a plinth."""
        y = y_of(h); q = R.box(x - 9, y - 14, x + 9, y); R.masonry(q, .24, 7, 18, seed, .02, .09, .05, 1); R.masonry(t := R.box(x - 10, y - 17, x + 10, y - 14), .3, 3, 20, seed, .01, .05, .05, 1)
        b = R.poly([(x - 8, y - 18), (x - 6, y - 40), (x - 3, y - 45), (x + 3, y - 45), (x + 6, y - 40), (x + 8, y - 18)])
        if not headless: b |= R.disc(x, y - 48, 4.5, 6)
        R.put(b, .31); R.add(b, .05 * np.sin((XX - x) * 1.3) * (YY > y - 38)); R.add(b, np.clip((XX - x) / 9, -1, 1) * .08)
        if not headless: R.put(R.disc(x, y - 47, 2.2, 3.4), .06)
        hands = R.box(x - 3, y - 35, x + 3, y - 32); R.put(hands, .42)
        m = q | t | b; R.rim(m, 1, 0, .2); R.rim(m, 0, -1, .2)

    y = y_of(0)                                            # the doors, shut behind him (the wall of the first tiles)
    wall(96, 250, 0, 190, 21, [(206, 30, 104, 62)], ends=(0, 60))
    y = y_of(1)
    f = lancet(122, 50, y - 84, y) & (XX >= 96); R.masonry(f, .33, 6, 6, 3, .03, .1, .05, .9)
    q = lancet(122, 38, y - 74, y) & (XX >= 96); R.put(q, .13)
    R.add(q & (XX % 6 == 0), -.07); R.put(q & (abs(XX - 122) < 1), .03)
    for up in (12, 34, 52): R.put(q & (abs(YY - y + up) < 1.5), .3)
    pillar(262, 0, 70, 4); pew(282, 0, 0); pew(306, 0, 1, True)
    pillar(366, 4, 96, 5, True); statue(458, 4, 6)

    wall(496, 752, 0, 168, 24, [(536, 26, 128, 84), (712, 26, 118, 74)], ends=(40, 50))      # the nave and its gallery
    pillar(588, 0, 56, 9, True); pillar(660, 0, 56, 10, True)
    for i, x in enumerate((520, 612, 690)): pew(x, 0, i, i == 2)
    statue(820, 2, 8, True); candles(774, 2, 22)

    wall(848, 1200, 0, 88, 33, [(888, 18, 40, 30), (1032, 24, 72, 50), (1130, 18, 40, 30)], .15, (10, 0))      # the low aisle
    for x in (922, 982, 1098, 1180): pillar(x, 0, 40, x, True)
    pew(1010, 0, 3, True); candles(1150, 0, 18)
    wall(1112, 1344, 5, 112, 41, [(1160, 24, 92, 58), (1224, 24, 92, 58)], ends=(50, 30))
    pillar(1312, 5, 82, 11, True); pew(1184, 5, 4)

    y = y_of(0)                                            # the bell that brought the floor down
    wall(1344, 1440, 0, 58, 34, (), .13, (0, 0))
    m = R.poly([(1370, y - 1), (1374, y - 26), (1381, y - 38), (1392, y - 42), (1403, y - 38), (1410, y - 26), (1416, y - 1)]) | R.box(1388, y - 48, 1396, y - 41)
    R.put(m, .3); R.add(m, np.clip((XX - 1392) / 24, -1, 1) * .16); R.rim(m, 1, 0, .3); R.rim(m, 0, -1, .24)
    for up in (6, 9, 30): R.add(m & (YY == y - up), -.14)
    R.put(m & (abs(XX - 1385 - (y - YY) * .25 + 2 * np.sin(YY * .8)) < 1) & (YY > y - 24), .04)      # its crack

    wall(1448, 1690, 5, 118, 44, (), ends=(50, 0))         # the choir and its organ
    y = y_of(5)
    for i in range(17):
        x = 1516 + i * 7; t = 40 + int(26 * abs(i - 8) / 8) + (i % 2) * 3
        if i in (5, 11): t = 24
        p = R.box(x, y - 18 - t, x + 5, y - 16); R.put(p, .34); R.add(p & (XX == x), -.14); R.add(p & (XX == x + 3), .2); R.put(R.box(x + 1, y - 25, x + 4, y - 23), .05); R.rim(p, 0, -1, .2)
    m = R.box(1510, y - 18, 1640, y); R.masonry(m, .16, 9, 26, 6, .02, .08, .03, 1); R.rim(m, 0, -1, .22)
    m = R.box(1556, y - 13, 1594, y - 11); R.put(m, .62); R.add(m & (XX % 3 == 0), -.4)

    wall(1680, 1856, 7, 232, 47, [(1776, 26, 70, 54), (1776, 34, 158, 66)], .15, (10, 24))      # the bell tower, without its bell
    for up in (80, 196):                                   # what its floors rest on
        m = R.box(1712, y_of(7) - up + 8, 1840, y_of(7) - up + 13); R.put(m, .2); R.rim(m, 0, -1, .16); R.add(m & (XX % 29 == 0), -.1)
    m = R.box(1775, y_of(7) - 190, 1777, y_of(7) - 108); R.put(m, .3); R.add(m & (YY % 4 == 0), -.14)      # the rope
    pillar(1862, 16, 64, 14); statue(1948, 16, 12)

    wall(1984, 2096, 9, 84, 52, [(2040, 22, 66, 44)], .14, (0, 20))
    pillar(2118, 13, 92, 15, True); candles(2196, 13)

    wall(2216, 2552, 11, 150, 57, [(2262, 26, 118, 76), (2330, 26, 118, 76), (2440, 26, 118, 76), (2508, 26, 118, 76)], ends=(50, 0))      # the chapel
    pillar(2296, 11, 104, 17, True); pillar(2474, 11, 104, 18, True)
    for i, x in enumerate((2240, 2318, 2420, 2492)): pew(x, 11, i, i in (1, 3))
    candles(2566, 16); pillar(2654, 16, 88, 19, True); statue(2590, 16, 9, True)

    wall(2688, 2816, 12, 52, 61, (), .13, (0, 0))
    m = R.box(2704, y_of(12) - 10, 2736, y_of(12)); R.masonry(m, .24, 5, 12, 4, .02, .09, .05, 1); R.rim(m, 0, -1, .2)      # a tomb
    pillar(2836, 16, 70, 20)
    y = y_of(18)                                            # the altar, under the rose window
    wall(2864, 3208, 18, 142, 51, [(2924, 24, 96, 62), (3144, 24, 96, 62)], ends=(70, 0))
    cx, cy = 3040, y - 88
    d, ang = np.hypot(XX - cx, YY - cy), np.arctan2(YY - cy, XX - cx)
    R.masonry(d < 45, .33, 6, 6, 7, .03, .1, .05, .9); R.cut(d < 38)
    lace = (d < 38) & ((abs(d - 12) < 1.4) | (d > 12) & (abs(np.sin(ang * 6)) * d < 1.6) | (abs(np.hypot(XX - cx - 29 * np.cos(np.round(ang * 6 / np.pi - .5) * np.pi / 6 + np.pi / 12), YY - cy - 29 * np.sin(np.round(ang * 6 / np.pi - .5) * np.pi / 6 + np.pi / 12)) - 6) < .9))
    lace &= noise(77, 26, 26, 2) < .68
    R.put(lace, .3); R.rim(lace, 1, 0, .2); R.rim(lace, 0, -1, .2)
    ring = (d < 45) & (d >= 38); R.rim(ring, 0, -1, .14); R.rim(ring, 1, 0, .1)
    glow = Layer('354a55 4a626a 688283 90a89d c0d0b8', 1)               # the moon comes in through it
    beam = (abs(XX - cx + (YY - cy) * .3) < 36 + (YY - cy) * .16) & (YY > cy) & (YY < y) & (d > 44)
    k = np.clip(1 - (YY - cy) / 104, 0, 1) * .5; glow.a = beam & (k > bayer()); glow.v[:] = .2 + .7 * k
    for x in (2996, 3084): candles(x, 18, 30)
    statue(2960, 18, 14); statue(3120, 18, 15)
    m = R.box(3010, y - 17, 3070, y); R.masonry(m, .27, 8, 20, 8, .02, .09, .05, 1); R.masonry(t := R.box(3006, y - 20, 3074, y - 17), .44, 3, 60, 2, .01, .02, .05, 1); R.rim(m | t, 0, -1, .2)
    R.put(R.box(3039, y - 42, 3041, y - 20) | R.box(3033, y - 36, 3047, y - 34), .5)
    for x in (2896, 3176):                                 # torn banners
        b = R.box(x - 8, y - 104, x + 9, y) & (YY < y - 44 - 7 * abs(np.sin(XX * .8)))
        R.put(b, .15); R.add(b, .05 * np.sin(XX * .8)); R.rim(b, 0, -1, .2); R.put(b & (abs(np.hypot(XX - x, YY - y + 76) - 5) < 1), .4)

    P = STAGE.stone(solid, STONE)                          # 3. the stone he walks on
    ivy(P, solid, 9, .26, 70, 16, True)
    top = solid & ~shift(solid, 0, 1, True)
    for x, seed in [(240, 1), (400, 2), (510, 3), (740, 4), (900, 5), (1070, 6), (1250, 7), (1356, 8), (1430, 9), (1500, 10), (1700, 11), (1900, 12), (2000, 13), (2084, 14), (2170, 15), (2360, 16), (2530, 17), (2620, 18), (2800, 19), (2890, 20), (3180, 21)]:
        r = np.random.default_rng(seed)                    # rubble; it isn't solid, so it is darker than the slab
        for _ in range(8):
            w, h = int(r.integers(3, 8)), int(r.integers(2, 5)); X = x + int(r.normal(0, 8))
            ys = np.where(top[:, min(max(X, 0), WW - 1)])[0]
            if len(ys) and top[ys[0], min(X + w, WW - 1)]:
                b = P.box(X, ys[0] - h, X + w, ys[0]); P.put(b, .36 + r.normal(0, .05)); P.rim(b, 0, -1, .2); P.rim(b, 0, 1, -.16)
    return stack(D, R, glow, P)


if __name__ == '__main__':
    OUT.mkdir(parents=True, exist_ok=True)
    STAGE.write_tiles()
    for name, im in {**background(), 'ground': ground(), 'platform': platform(STONE)}.items(): im.save(OUT / f'{name}.png')
