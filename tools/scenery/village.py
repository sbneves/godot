"""Level 3, "village": a village that everybody left, except for whoever keeps its lamps burning. Makes its terrain
and all of its pictures from the map below, like moonlight.py does for level 1.
    python3 tools/scenery/village.py
Writes the ground tiles of levels/level_03.tscn (collision only, invisible) and assets/scenery/village/*.png.
Everything else in the level (enemies, coins, checkpoints, blocks) is placed by hand in the .tscn. The lamps are in
both: LAMPS below paints them and their light, the Lamp nodes of the level light the characters (there is a test)."""
import sys
sys.dont_write_bytecode = True
from pathlib import Path
import pix
from pix import *
from stage import *

GAME = Path(__file__).resolve().parents[2] / 'brackleys-beginner-tutorial'
OUT, LEVEL = GAME / 'assets/scenery/village', GAME / 'levels/level_03.tscn'

# --- the map: from tile, to tile, height in tiles. The top of height 0 is y = 32 in the level.
# What is new here is the kick: a hop at a wall and one tap of wind off it, up to a ledge 4 tiles high, which a quick hop
# doesn't reach. Each kick has an idea of its own, and there is always a wide floor under it (see "Level design" in CLAUDE.md).
TERRAIN = [
    (0, 6, 14), (6, 20, 2), (20, 41, 1),                                    # the road, the square with the well, and a back yard
    (41, 54, 5), (54, 57, 1), (57, 66, 6), (66, 70, 2), (70, 78, 4),        # over the roofs, with an alley between two houses
    (78, 84, 2), (84, 105, 1), (105, 111, 8),                               # the windmill, up through its floors
    (111, 118, 9), (118, 123, 6), (123, 128, 8), (128, 133, 7), (133, 136, 8), (136, 142, 10), (142, 146, 9),      # a dale, and a house in the middle of it
    (146, 155, 8), (155, 158, 4), (158, 165, 13),                           # the gatehouse of the bridge, and its pier
    (165, 170, 10), (170, 178, 8), (178, 184, 9), (184, 196, 7),            # the other bank
    (196, 202, 9), (202, 208, 11), (208, 226, 13), (226, 228, 23)]          # the steps of the graveyard, and the church
TILES, BOTTOM = 228, 7                    # width, and the row where the ground ends
TOP = -352                                # y of the top row of the picture in the level


def slab(a, b, low, high):
    """Stone in the air: from tile, to tile, between two heights."""
    return a, b, 2 - high, 2 - low


BLOCKS = [slab(36, 38, 3, 13),                                              # kick 1: the back of a house. He comes through its door and kicks off it, up to the terrace
          slab(92, 94, 3, 14), slab(94, 102, 4, 5), slab(97, 105, 7, 8),    # kicks 2 and 3: the windmill. Off its far wall and back over the way in, then off the wall with the door and out
          slab(146, 149, 11, 20), slab(157, 158, 9, 13)]                                           # kick 4: through the gatehouse, off the pier over the ravine, and back onto what is left of the deck (the Blocks in the .tscn)
STAGE = Stage(LEVEL, TERRAIN, [], BOTTOM, TOP, BLOCKS)
# x of the post, height of the ground, side where the lamp hangs
LAMPS = [(212, 2, 1), (438, 1, 1), (690, 5, 1), (944, 6, -1), (1290, 2, 1), (1546, 1, 1), (1706, 8, 1), (1858, 9, -1), (2010, 8, 1), (2226, 10, 1),
         (2362, 8, 1), (2560, 13, 1), (2696, 10, -1), (2990, 7, 1), (3266, 11, 1), (3456, 13, 1), (3596, 13, -1)]
FLAME = (9, 36)                           # of the flame, from the foot of the post

NIGHT = '0b0815 140f24 1f1835 2e2449 40335f 594876 7a6490 a588ab d3b6c8 f5e3df'
EMBER = '180a12 33131a 5c2320 93402a cc6e35 f0a54a ffd880 fff6cf'
STONE = '08060f 100c1b 1b152b 2a213e 3d3156 57476f 7d678e b196af e5cfd0'
STONE_WARM = '100609 260f13 4b1e1b 7d3725 b86030 e09a45 f7cd74 fff0bf fff6cf'
FLAMES = '93402a cc6e35 f0a54a ffd880 fff6cf'
DARK = '0a0712'
WIDTH = 768                               # of the strips of the background
ABOVE = 110


def house(L, x, w, wall, roof, seed, base, lean, bottom, lamp=False, chimney=True):
    """A crooked house with holes in its roof. Returns its lit windows."""
    H, WW, XX, YY = pix.H, pix.WW, pix.XX, pix.YY
    r = np.random.default_rng(seed)
    y0, w2 = bottom - wall, w // 2
    M = Layer('000000 000000', 1)
    body = M.box(x - w2, y0, x + w2, bottom)
    M.masonry(body, base, 5, 9, seed, .05, .08, .03, .4)
    M.add(body, -.05 * (XX - x) / w2)
    beams = M.box(x - w2, y0, x - w2 + 3, bottom) | M.box(x + w2 - 3, y0, x + w2, bottom) | M.box(x - w2, y0, x + w2, y0 + 3) | M.box(x - w2, y0 + wall // 2, x + w2, y0 + wall // 2 + 2)
    beams |= body & (abs((XX - x + w2) - (YY - y0)) < 1.6) & (YY < y0 + wall // 2)
    M.put(beams, base - .1); M.rim(beams, 0, -1, .12)
    lit = np.zeros_like(body)
    for i, wx in enumerate((x - w // 4, x + w // 4)):
        for j, wy in enumerate((y0 + 6, y0 + wall // 2 + 6)):
            if j and i == 0:
                d = round_arch(wx, 13, wy - 1, bottom); M.put(round_arch(wx, 17, wy - 3, bottom), base - .12); M.put(d, .04); M.put(d & (XX % 4 == 0), .08); continue
            q = M.box(wx - 4, wy, wx + 4, wy + 9); M.put(M.box(wx - 5, wy - 1, wx + 5, wy + 10), base - .12); M.put(q, .05)
            if lamp and (i + j + seed) % 3 != 1: lit |= q; continue
            for k in range(2):                             # boarded up
                M.put(q & (abs((YY - wy - 2 - 4 * k) - (XX - wx) * r.uniform(-.4, .4)) < 1.2), base + .07)
    rf = M.poly([(x - w2 - 6, y0 + 3), (x - w2 + 4, y0 - roof), (x + w2 - 4 - r.integers(0, 6), y0 - roof), (x + w2 + 6, y0 + 3)])
    if seed % 2: rf |= M.poly([(x - 8, y0 - roof + 2), (x, y0 - roof - 9), (x + 8, y0 - roof + 2)])
    if chimney:
        cx = x + w2 // 2; c = M.box(cx - 4, y0 - roof - 14, cx + 4, y0 - roof + 8) & ~M.box(cx, y0 - roof - 14, cx + 4, y0 - roof - 10)
        M.masonry(c & ~rf, base + .02, 3, 5, seed, .05, .1, .03); M.rim(c & ~rf, 0, -1, .15)
    M.masonry(rf, base - .04, 4, 4, seed + 1, .06, .1, .07, .9)
    hole = rf & (YY < y0 - 3) & (YY > y0 - roof + 2) & (noise(seed + 50, 17, 12, 2) > .6)
    M.put(hole, .04); M.put(hole & (((XX + (YY - y0) // 3) % 8) < 2), base - .08)      # rafters
    M.rim(rf, 0, -1, .2)
    all_of_it = np.zeros((H, WW), bool)
    for y in range(max(0, y0 - roof - 26), min(bottom, H)):      # it leans: each row slides
        d = int(round((bottom - y) * lean)); a = np.roll(M.a[y], d)
        L.v[y] = np.where(a, np.roll(M.v[y], d), L.v[y]); L.a[y] |= a; all_of_it[y] = a; lit[y] = np.roll(lit[y], d)
    L.rim(all_of_it, -1, 0, .16)
    return lit


def panes(lit):
    W = Layer(FLAMES, .4)
    W.put(lit, .62 + .3 * noise(3, 4, 4, 1)); W.put(lit & (pix.YY % 9 == 4), .1)
    return W


def lamp_post(R, F, x, y, side):
    """The post goes on R and the flame on F. Light it up with lamp() once everything is drawn."""
    for i in range(43): R.put(R.box(x - side * (i // 16), y - i - 1, x - side * (i // 16) + 2, y - i), .3)
    top, lx = x - side * 2, x + side * FLAME[0]
    R.put(R.box(min(top, lx), y - 44, max(top, lx) + 2, y - 42), .34); R.put(R.box(lx - 2, y - 40, lx + 4, y - 31), .12); R.put(R.box(lx - 1, y - 42, lx + 3, y - 40), .34)
    F.put(F.box(lx - 1, y - 39, lx + 3, y - 32), .7); F.put(F.box(lx, y - 37, lx + 2, y - 33), 1)


def background():
    canvas(WIDTH, 300)
    H, WW, XX, YY = pix.H, pix.WW, pix.XX, pix.YY
    S = Layer(NIGHT, .6)
    S.v = np.repeat(np.interp(np.arange(H) / 162, [0, .5, .85, 1], [.1, .3, .52, .58])[:, None], WW, 1)
    S.v += .34 * np.clip(noise(14, 128, 12, 4) - .5, -.3, .5)
    S.a[:] = True
    r = np.random.default_rng(14)
    for _ in range(170): S.v[int(r.integers(0, 100) * r.random() ** .4), r.integers(0, WW)] = r.choice([.68, .84, 1.], p=[.55, .33, .12])
    M = Layer('40335f 594876 7a6490 a588ab d3b6c8 f5e3df fff6ea', .3)
    x, y, rad = 150, 36, 16
    d = np.hypot(XX - x, YY - y); k = np.clip(1 - (d - rad) / 32, 0, 1) ** 1.7 * .6
    M.a = k > bayer(); M.v[:] = .1 + .2 * k
    dark = (d <= rad) & (np.hypot(XX - x - 7, YY - y + 3) <= rad * .95)
    M.cut(dark); M.put((d <= rad) & ~dark, .97 - .3 * (noise(6, 10, 10) > .6))
    pictures = {'sky': stack(S, M)}

    A = Layer(NIGHT, .5)                                   # hills and crooked roofs, far away
    A.put(YY > 100 - 30 * noise(21, 128, 400, 2)[0], .36)
    r = np.random.default_rng(5); x = 4
    while x < WW - 40:
        w, h = int(r.integers(16, 34)), int(r.integers(14, 40))
        b = A.box(x, 114 - h, x + w, H) | A.poly([(x - 3, 115 - h), (x + w * r.uniform(.3, .7), 114 - h - w * r.uniform(.5, 1.1)), (x + w + 3, 115 - h)])
        A.put(b, .43 - .06 * r.random()); A.rim(b, -1, -1, .1)
        if r.random() < .3: A.put(A.box(x + w // 2, 122 - h, x + w // 2 + 2, 125 - h), .95)
        x += int(w * r.uniform(.8, 1.6))
    tower(A, 318, 17, 46, 3, .39, 'spire', 4, 8, -1, 0, 1)
    F = fog(NIGHT, 112, 24, 33, .85, 1.5); F.v = F.v * .28 + .44
    F.a |= YY > 132; F.v[YY > 132] = .46
    pictures['far'] = stack(A, F)

    C = Layer(NIGHT, .5, EMBER)                            # the houses across the road
    lit, homes = np.zeros((H, WW), bool), [(70, 56, 52, 24, .06, 0), (196, 50, 40, 20, -.05, 1), (326, 62, 60, 26, -.07, 1), (450, 52, 46, 22, .07, 0), (574, 58, 56, 24, -.05, 1), (694, 50, 44, 22, .06, 0)]
    for i, (x, w, wl, rf, ln, lamp) in enumerate(homes): lit |= house(C, x, w, wl, rf, 7 + i, .27, ln, 140, bool(lamp))
    for x, *_, lamp in homes:
        if lamp: C.lamp(x, 104, 50, .42)
    F = fog(NIGHT, 136, 24, 8, .85, 1.3); F.v = F.v * .25 + .34
    F.a |= YY > 154; F.v[YY > 154] = .34
    pictures['mid'] = stack(C, panes(lit), F)

    N = Layer(NIGHT, .5)                                   # the fence and the trees
    tree(N, 260, 148, 42, 31, .1, .1, 6, (-1, .2)); tree(N, 610, 148, 40, 17, .1, -.1, 6, (-1, .2))
    g = YY > 148 - 5 * noise(12, 30, 200, 2)[0]; N.put(g, .1); tufts(N, g, 4, .12, .4, 5)
    r = np.random.default_rng(2)
    for x in range(0, WW - 6, 7):
        if (x // 90) % 3 == 1 or r.random() < .15: continue
        h = int(r.integers(13, 18)); k = N.box(x, 137 - h, x + 3, 152) | N.box(x + 1, 136 - h, x + 2, 152)
        N.put(k, .13); N.rim(k, -1, 0, .13)
        if r.random() < .85: N.put(N.box(x, 128, x + 8, 130), .16)
    N.v[YY > 154] = np.clip(.1 - (YY - 154) / 300, .02, 1)[YY > 154]
    pictures['near'] = stack(N)
    return pictures


def ground():
    canvas(TILES * 16, BOTTOM * 16 - TOP)
    H, WW, XX, YY = pix.H, pix.WW, pix.XX, pix.YY
    y_of, solid = lambda h: int(STAGE.y_of(h)), STAGE.solid()
    D = STAGE.darkness(solid, DARK)
    R = Layer(NIGHT, .5, EMBER)                            # what stands right behind the path, not solid
    lit = np.zeros((H, WW), bool)

    def home(x, h, w, wall, roof, seed, lean=0., lamp=False, base=.23):
        nonlocal lit
        lit |= house(R, x, w, wall, roof, seed, base, lean, y_of(h), lamp)

    def planks(x0, y0, x1, y1, v=.2, bar=5):
        q = R.box(x0, y0, x1, y1); R.put(q, v); R.add(q & ((XX - x0) % bar == bar - 1), -.1); R.rim(q, 0, -1, .2); R.rim(q, -1, 0, .1); return q

    def fence(a, b, h, seed):
        r = np.random.default_rng(seed); y = y_of(h)
        for x in range(a, b, 8):
            if r.random() < .2: continue
            t = int(r.integers(12, 19)); lean = int(r.integers(-1, 2))
            for i in range(t): R.put((YY == y - 1 - i) & (XX >= x + i * lean // 9) & (XX < x + 3 + i * lean // 9), .17 + .14 * (i == t - 1))
            if r.random() < .8: R.put(R.box(x, y - 10, x + 9, y - 8), .22)

    def dead_tree(x, h, size, seed, lean=0.): tree(R, x, y_of(h) + 1, size, seed, .11, lean, 6, (-1, .22))

    def barrel(x, h):
        y = y_of(h); q = R.disc(x, y - 7, 6.5, 9) & (YY >= y - 14) & (YY < y); R.put(q, .22); R.add(q & (XX % 3 == 0), -.07); R.put(q & ((YY == y - 11) | (YY == y - 4)), .1); R.rim(q, -1, 0, .16); R.rim(q, 0, -1, .2)

    def crate(x, h, up=0): 
        y = y_of(h) - up; q = planks(x, y - 13, x + 14, y, .2, 4); R.put(q & ((abs((XX - x) - (YY - y + 13)) < 1.2) | (YY == y - 13) | (YY == y - 1) | (XX == x) | (XX == x + 13)), .29)

    def hall(a, b, low, high, seed, windows):
        """The inside of a building, between two walls he can touch: from tile, to tile, between two heights."""
        nonlocal lit
        x0, x1, y0, y1 = a * 16, b * 16, y_of(high), y_of(low)
        q = R.box(x0, y0, x1, y1); R.masonry(q, .17, 6, 11, seed, .03, .07, .02, .6)
        for y in range(y1 - 64, y0, -64): R.put(R.box(x0, y, x1, y + 4), .1); R.rim(R.box(x0, y, x1, y + 4), 0, -1, .14)
        for x in range(x0 + 20, x1 - 4, 44): R.put(R.box(x, y0, x + 4, y1), .1); R.rim(R.box(x, y0, x + 4, y1), -1, 0, .1)
        for x, h in windows:
            y = y_of(h); w = R.box(x - 6, y - 14, x + 6, y); R.put(R.box(x - 8, y - 16, x + 8, y + 2), .28); R.put(w, .05); lit |= w

    def grave(x, h):
        y = y_of(h); m = lancet(x, 9, y - 14, y - 1); R.put(m, .26); R.rim(m, -1, 0, .3); R.rim(m, 0, -1, .3)

    y = y_of(2)                                            # the road in: a palisade, shut behind him
    for i, x in enumerate(range(96, 134, 7)):
        t = 44 + i * 5 % 9; q = R.box(x, y - t, x + 6, y) | R.poly([(x, y - t), (x + 3, y - t - 6), (x + 5, y - t)]); R.put(q, .19); R.rim(q, -1, 0, .15); R.rim(q, 1, 0, -.08)
    for up in (12, 34): R.put(R.box(96, y - up, 138, y - up + 3), .27)
    dead_tree(160, 2, 46, 3, .12)
    q = planks(180, y - 24, 206, y - 15, .28, 30); R.put(R.box(191, y - 15, 194, y), .2); R.put(q & (YY % 3 == 0) & (XX > 184) & (XX < 202) & (XX % 5 != 0), .1)        # a signpost
    home(284, 2, 66, 56, 30, 8, -.05, True); y = y_of(1)
    w = R.box(364, y - 15, 398, y); R.masonry(w, .28, 5, 8, 4, .04, .1, .05); R.rim(w, 0, -1, .2)       # the well
    for x in (366, 393): R.put(R.box(x, y - 40, x + 3, y - 15), .2)
    q = R.poly([(358, y - 38), (381, y - 53), (404, y - 38)]); R.masonry(q, .24, 3, 5, 7, .05, .1, .05); R.rim(q, 0, -1, .2)
    R.put(R.box(381, y - 38, 382, y - 24), .3); R.put(R.box(378, y - 24, 386, y - 17), .3)
    hall(31, 38, 1, 12, 41, [(522, 8), (556, 8), (556, 4)])                    # the house with the door
    q = R.poly([(484, y_of(12) + 4), (530, y_of(12) - 40), (606, y_of(12) - 40), (624, y_of(12) + 4)]); R.masonry(q, .19, 4, 5, 42, .05, .1, .06, .9); R.rim(q, 0, -1, .2)
    q = R.box(496, y_of(12), 500, y); R.put(q, .1); R.rim(q, -1, 0, .16)
    barrel(518, 1); barrel(532, 1); crate(640, 1)
    home(756, 5, 74, 50, 28, 9, .04); fence(806, 862, 5, 5)
    home(984, 6, 70, 52, 28, 11, -.05, True); crate(1034, 6); barrel(888, 1)
    home(1186, 4, 72, 52, 28, 13, -.06); fence(1072, 1110, 2, 6); dead_tree(1316, 2, 40, 12, -.1); fence(1340, 1400, 1, 7)
    x0, x1, y = 94 * 16, 107 * 16, y_of(14)                # the windmill, with its sails torn
    hall(92, 105, 1, 8, 21, [(1630, 5), (1520, 8)]); hall(94, 107, 8, 14, 22, [(1560, 11)])
    q = round_arch(1668, 44, y_of(11.6), y_of(8)); R.masonry(round_arch(1668, 54, y_of(12), y_of(8)) & ~q, .28, 5, 6, 23, .03, .1, .04, .9); R.cut(q)      # the way out
    c = R.poly([(x0 - 40, y + 4), (x0 + 20, y - 56), (x1 - 40, y - 56), (x1 + 10, y + 4)]); R.masonry(c, .2, 4, 6, 24, .05, .09, .05); R.rim(c, 0, -1, .2)
    for k in range(4):
        an = .5 + k * np.pi / 2; dx, dy = np.cos(an), np.sin(an); X, Y = XX - 1600, YY - y - 6; u = X * dx + Y * dy; v = -X * dy + Y * dx
        R.put((u > 0) & (u < 92) & (abs(v) < 1.8), .36)
        sail = (u > 16) & (u < 88) & (v > 0) & (v < 20); R.put(sail & ((u.astype(int) % 9 < 2) | (v > 18)), .3); R.put(sail & (noise(70 + k, 15, 15, 2) > .55), .26)
    R.put(R.disc(1600, y + 6, 5), .45); barrel(1550, 1); barrel(1564, 1); crate(1590, 5); crate(1620, 8)
    fence(1730, 1776, 8, 9); dead_tree(1812, 9, 38, 19, .1)
    home(2010, 8, 58, 50, 26, 14, .06); barrel(1900, 6); crate(2066, 7)                                 # the dale
    q = R.box(2096, y_of(7) - 12, 2124, y_of(7) - 5); R.put(q, .22); R.rim(q, 0, -1, .2)              # a cart without a wheel
    d = np.hypot(XX - 2102, YY - y_of(7) + 7); R.put((abs(d - 6) < 1.2) | (d < 6) & (abs(np.sin(np.arctan2(YY - y_of(7) + 7, XX - 2102) * 3)) * d < .8), .32)
    home(2190, 10, 60, 48, 26, 15, .05); fence(2240, 2268, 10, 8); fence(2280, 2330, 9, 8)
    hall(146, 149, 8, 19, 25, [(2360, 15)])                # the gatehouse, and the posts that held the bridge
    q = R.poly([(2328, y_of(19)), (2360, y_of(19) - 46), (2392, y_of(19))]); R.masonry(q, .2, 4, 6, 26, .05, .09, .05); R.rim(q, 0, -1, .2)
    for x in (2404, 2436, 2468):
        q = R.box(x - 3, y_of(12) + 8, x + 3, y_of(8)); R.put(q, .2); R.rim(q, -1, 0, .14)
        for k in (-1, 1): R.line(x, y_of(12) + 26, x + 13 * k, y_of(12) + 10, .22, 3)
    for x in range(2394, 2478, 18):
        if (x // 18) % 4 != 1: R.put(q := R.box(x, y_of(12) - 13, x + 3, y_of(12)), .2); R.rim(q, 0, -1, .2)
    for x in range(2532, 2634, 20): R.put(q := R.box(x, y_of(13) - 13, x + 3, y_of(13)), .2); R.rim(q, 0, -1, .2)
    R.put(R.box(2532, y_of(13) - 10, 2592, y_of(13) - 8), .24)
    home(2668, 10, 56, 48, 26, 16, -.04); home(2790, 8, 78, 58, 30, 17, .05, True); crate(2726, 8); barrel(2836, 8); fence(2850, 2940, 9, 11)
    dead_tree(3018, 7, 42, 23, -.08); fence(2950, 2984, 7, 12); fence(3040, 3090, 7, 13); barrel(3122, 7)
    for x, h in ((3156, 9), (3182, 9), (3208, 9), (3250, 11), (3300, 11), (3342, 13), (3368, 13), (3400, 13)): grave(x, h)
    dead_tree(3324, 11, 34, 31, .08)
    y, o = y_of(13), 1026                                   # the church, the last lit house
    tower(R, 2430 + o, 36, y - 104, 33, .22, 'spire', 6, 10, -1, 0, 0, y)
    q = R.box(2446 + o, y - 62, 2540 + o, y); R.masonry(q, .23, 6, 10, 34, .04, .08, .03, .6); R.rim(q, -1, 0, .1)
    q = R.poly([(2440 + o, y - 60), (2456 + o, y - 92), (2532 + o, y - 92), (2548 + o, y - 60)]); R.masonry(q, .19, 4, 5, 35, .05, .1, .06, .9); R.rim(q, 0, -1, .2)
    R.put(R.box(2429 + o, y - 88, 2432 + o, y - 74) | R.box(2425 + o, y - 84, 2436 + o, y - 82), .5)
    for x in (2464 + o, 2522 + o): R.put(lancet(x, 14, y - 50, y - 20), .1); lit |= lancet(x, 10, y - 47, y - 22)
    R.masonry(round_arch(2493 + o, 30, y - 40, y), .32, 5, 5, 36, .03, .1, .04, .9); R.put(q := round_arch(2493 + o, 22, y - 35, y), .1); R.add(q & (XX % 4 == 0), -.05)

    P = Layer(STONE, .45, STONE_WARM)                      # the road he walks on
    Q = STAGE.stone(solid, STONE); P.v, P.a = Q.v, Q.a
    F = Layer(FLAMES, 1)
    ys, xs = np.where(lit)
    for x, h, side in LAMPS:
        lamp_post(R, F, x, y_of(h), side)
    for x, h, side in LAMPS:
        for L, power in ((R, .62), (P, .75)): L.lamp(x + side * FLAME[0], y_of(h) - FLAME[1], 72, power)
    for x, y in {(int(x) // 24 * 24 + 12, int(y) // 24 * 24 + 12) for x, y in zip(xs, ys)}: R.lamp(x, y, 24, .28)
    return stack(D, R, panes(lit), P, F)


if __name__ == '__main__':
    OUT.mkdir(parents=True, exist_ok=True)
    STAGE.write_tiles()
    for name, im in {**background(), 'ground': ground(), 'platform': platform(STONE)}.items(): im.save(OUT / f'{name}.png')
