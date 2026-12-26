"""Level 4, "crypt": pitch dark, except for a few candles and for the magic in his hands. Makes its terrain and all of
its pictures from the map below, like moonlight.py does for level 1.
    python3 tools/scenery/crypt.py
Writes the ground tiles of levels/level_04.tscn (collision only, invisible) and assets/scenery/crypt/*.png.
Everything else in the level (enemies, coins, checkpoints, blocks) is placed by hand in the .tscn. The candles are in
both: CANDLES below paints them, the Lamp nodes of the level are their light. So are the thorns: THORNS below paints them,
the Thorns nodes of the level hurt him (there are tests).

These pictures don't hold colours, because the light moves: they are data for levels/darkness.gdshader, which has the
colours. Red: how pale the stone is (0 = the void). Blue: flames.
With --preview, writes to /tmp/crypt/ what they look like with no light at all."""
import sys
sys.dont_write_bytecode = True
from pathlib import Path
import pix
from pix import *
from stage import *

GAME = Path(__file__).resolve().parents[2] / 'brackleys-beginner-tutorial'
OUT, LEVEL = GAME / 'assets/scenery/crypt', GAME / 'levels/level_04.tscn'

# --- the map: from tile, to tile, height in tiles. The top of height 0 is y = 32 in the level.
# It goes down and up by shafts, and asks for no fine movement: nothing narrow to land on, nothing that moves, and
# every fall has a floor with a way back up (there is a test). Where he arrives blind, up a shaft or down a drop, there
# is a clear ledge, and the enemies are on lower ground after it, where he sees them first. No two climbs or drops are alike.
TERRAIN = [
    (0, 6, 26), (6, 22, 13),                                                # the way in, far above the ossuary
    (22, 27, 2), (27, 36, 1), (36, 44, 3), (44, 57, 1),                     # a drop down a shaft, and the ossuary
    (57, 62, 12), (62, 75, 11), (75, 78, 2), (78, 85, 4), 
    (85, 90, 3), (90, 95, 4), (95, 98, 3),                                  # climb 1, the plain one; down again, over thorns; the catacombs
    (98, 104, -1), (104, 115, 2),                                           # a wide pit, for charged wind
    (115, 127, 12), (127, 134, 21), (134, 145, 19),                         # climbs 2 and 3, up to the highest gallery
    (145, 151, 13), (151, 156, 8), (156, 161, 4), (161, 181, 2),          # giant steps down an open cavern, to the well of bones
    (181, 187, 16), (187, 195, 12), (195, 200, 14), (200, 206, 7),          # climb 4, away from the tars in the well; a den he looks down on: fight, or leap over it
    (206, 209, -1), (209, 215, 12), (215, 226, 11), (226, 228, 22)]          # a leap up over an abyss, which he climbs out of if he falls, and the altar
TILES, BOTTOM = 228, 7                    # width, and the row where the ground ends
TOP = -416                                # y of the top row of the picture in the level


def hanging(a, b, low, high=None):
    """A wall that doesn't get to the floor, between two heights: he walks in under it. With no `high`, up to the ceiling."""
    return a, b, TOP // 16 if high is None else 2 - high, 2 - low


# The other side of each shaft. He climbs from wall to wall with the wind, 3 tiles apart: at 4 a slow tap gains almost nothing.
BLOCKS = [hanging(26, 29, 5), hanging(78, 81, 7),
          hanging(52, 54, 4, 16),                                           # climb 1: from the floor to the top
          hanging(110, 112, 8, 17),                                         # climb 2: it hangs so high that only charged wind gets him between the walls
          hanging(118, 124, 15, 18),                                       # climb 3: it lets him out on the left, on top of this slab; from there, back over the shaft
          # climb 4: the tallest, with a niche halfway up, open to the shaft: he rests there, where no tar can leap
          hanging(173, 178, 5, 8), hanging(173, 174, 8, 11), hanging(173, 178, 11)]
STAGE = Stage(LEVEL, TERRAIN, [], BOTTOM, TOP, BLOCKS)
# from tile, how many, height. Always at the bottom of a hole, 2 tiles under the path or more, wall to wall (there is a test).
THORNS = [(75, 3, 2)]
# x of the first candle, height of the ground, how many.
CANDLES = [(120, 13, 3), (330, 13, 2), (372, 2, 3), (590, 3, 2), (742, 1, 3), (880, 1, 2), (922, 12, 3), (1180, 11, 2), (1262, 4, 3), (1520, 3, 2),
           (1608, -1, 4), (1680, 2, 2), (1812, 2, 3), (1852, 12, 2), (2004, 12, 3), (2042, 21, 3), (2170, 19, 2), (2300, 19, 2), (2340, 13, 3), (2440, 8, 2),
           (2520, 4, 3), (2700, 2, 2), (2802, 8, 2), (2874, 2, 3), (2936, 16, 3), (3008, 12, 1), (3128, 14, 2), (3210, 7, 3), (3300, -1, 3), (3354, 12, 2), (3468, 11, 5), (3556, 11, 5)]
FLAME = (1, 9)                            # of the first one's flame, from the ground

GREY = '000000 ffffff'                    # the layers here only hold values
WIDTH = 792                               # of the strips of the background
ABOVE = 170                               # the camera climbs a lot here


def data(layers, flames=None):
    """The layers, back to front, as data for the shader."""
    V, a = np.zeros((pix.H, pix.WW)), np.zeros((pix.H, pix.WW), bool)
    for L in layers:
        V = np.where(L.a, np.clip(L.v, .02, 1) if L.ramp.any() else 0, V); a |= L.a
    E = np.where(flames.a, flames.v, 0) if flames else np.zeros_like(V)
    return Image.fromarray((np.dstack([V, np.zeros_like(V), E, a | (E > 0)]) * 255 + .5).astype(np.uint8), 'RGBA')


def skull(L, x, y, v):
    """x, y: the middle of its jaw."""
    L.put(L.disc(x, y - 4, 2.9, 2.7) | L.box(x - 1, y - 3, x + 2, y), v)
    L.v[y - 4, x - 1] = L.v[y - 4, x + 1] = .03


def chain(L, x, top, bottom, v=.27, ring=True):
    for y in range(top, bottom, 3): L.put(L.box(x + (y // 3) % 2, y, x + 1 + (y // 3) % 2, y + 3), v)
    if ring: L.put(abs(np.hypot(pix.XX - x - .5, pix.YY - bottom - 4) - 4) < .8, v + .03)


def niche(L, k, cx, top, bottom, seed, v=.27, w=38):
    """An arch in the wall: shelves of skulls, bent bars or a statue without its head."""
    XX, YY = pix.XX, pix.YY
    o = round_arch(cx, w, top, bottom); fr = round_arch(cx, w + 10, top - 5, bottom) & ~o
    L.masonry(fr, v, 6, 7, seed, .03, .1, .05, 1)
    L.put(o, .06 + .03 * noise(seed, 9, 9, 1))
    r = np.random.default_rng(seed)
    if k == 0:
        for y in range(top + 28, bottom - 8, 18):
            L.put(L.box(cx - w // 2, y, cx + w // 2, y + 2), v)
            for x in range(cx - w // 2 + 4, cx + w // 2 - 3, 7):
                if r.random() < .75: skull(L, x + 1, y, v + .04 + r.random() * .08)
    elif k == 1:
        for x in range(cx - w // 2 + 3, cx + w // 2 - 1, 6):
            L.put(o & (abs(XX - x - 2.5 * np.sin(YY / 17 + x) * ((x - cx) % 10 == 2)) < .9), v - .06)
        L.put(o & (abs(YY - (top + bottom) // 2) < 1), v - .06)
    else:
        q = L.poly([(cx - 9, bottom), (cx - 6, bottom - 46), (cx - 4, bottom - 54), (cx + 4, bottom - 54), (cx + 6, bottom - 46), (cx + 9, bottom)]) | L.box(cx - 12, bottom - 8, cx + 12, bottom)
        q &= YY < bottom; L.put(q, v - .05 - .04 * np.sin(XX * 1.3)); L.rim(q, 0, -1, .1)


def background():
    canvas(WIDTH, 300 + ABOVE)
    H, WW, XX, YY, U = pix.H, pix.WW, pix.XX, pix.YY, ABOVE
    A = Layer(GREY)                                        # the wall, with its niches
    wall = np.ones((H, WW), bool)
    A.masonry(wall, .19, 10, 19, 4, .035, .08, .04, .8)
    A.add(wall, .1 * (noise(7, 50, 40) - .5))
    for i, cx in enumerate(range(33, WW, 66)):
        niche(A, i % 3, cx, U + 38, U + 120, i)
        if i % 4 != 1: niche(A, (i + 1) % 3, cx, U - 62, U + 12, 20 + i)
        if i % 3 != 2: niche(A, i % 2, cx, U - 160, U - 86, 40 + i)
    for y in (U + 20, U - 78): A.put(A.box(0, y, WW, y + 4), .27); A.rim(A.box(0, y, WW, y + 4), 0, -1, .08); A.put(A.box(0, y + 4, WW, y + 5), .06)
    A.add(wall, -.12 * np.clip((YY - U - 116) / 40, 0, 1))
    pictures = {'wall': data([A])}
    C = Layer(GREY)                                        # columns closer to him
    for i in range(6):
        x, cut = 66 + 132 * i, (None, None, 74, None, 40, None)[i]
        b = C.box(x - 11, 0, x + 11, U + 140) if cut is None else broken(x - 11, x + 11, U + cut, 14, i, 4, (0, 12)) & (YY < U + 140)
        b |= C.box(x - 15, U + 126, x + 15, U + 140)
        if cut is None: b |= C.box(x - 15, U + 2, x + 15, U + 10)
        C.masonry(b, .16, 12, 22, i, .03, .07, .05, 1); C.rim(b, 1, 0, .08); C.rim(b, -1, 0, .08)
        if i % 2: chain(C, x + 50, 0, U + 30 + i * 7)
    q = YY >= U + 140; C.put(q, .1); C.add(q, -.09 * np.clip((YY - U - 140) / 30, 0, 1))
    pictures['pillars'] = data([C])
    return pictures


def ground():
    canvas(TILES * 16, BOTTOM * 16 - TOP)
    H, WW, XX, YY = pix.H, pix.WW, pix.XX, pix.YY
    y_of, solid = STAGE.y_of, STAGE.solid()
    D = STAGE.darkness(solid, '000000')
    R = Layer(GREY)                                        # what stands right behind the path, not solid

    def tomb(x, h, w=40, open_lid=False):
        y = y_of(h)
        q = R.box(x, y - 15, x + w, y); R.masonry(q, .3, 15, 13, x, .02, .1, .05, 1); R.rim(q, -1, 0, .08)
        for i in range(x + 7, x + w - 4, 13): R.put(R.box(i - 1, y - 11, i + 1, y - 3) | R.box(i - 3, y - 9, i + 3, y - 7), .4)
        lid = R.poly([(x - 3, y - 19), (x + w + 2, y - 19), (x + w + 2, y - 15), (x - 3, y - 15)]) if not open_lid else R.poly([(x + 6, y - 15), (x + w + 7, y - 24), (x + w + 9, y - 20), (x + 9, y - 13)])
        R.put(lid, .38); R.rim(lid, 0, -1, .12)

    def statue(x, h, tall=46, head=True):
        y = y_of(h)
        b = R.box(x - 11, y - 9, x + 11, y); R.masonry(b, .3, 9, 22, x, .02, .1, .06, 1)
        q = R.poly([(x - 9, y - 9), (x - 6, y - tall + 6), (x - 3, y - tall), (x + 3, y - tall), (x + 6, y - tall + 6), (x + 9, y - 9)])
        R.put(q, .27 - .05 * np.sin(XX * 1.3)); R.rim(q, 0, -1, .1)
        if head: q = R.disc(x, y - tall - 3, 5, 6); R.put(q, .27); R.put(R.disc(x + 1, y - tall - 2, 2.4, 3.6), .06); R.rim(q, 0, -1, .1)
        R.put(R.box(x - 1, y - tall + 12, x + 1, y - 10), .4)          # the sword he leans on
        R.put(R.box(x - 4, y - tall + 14, x + 4, y - tall + 16), .4)

    def pile(x, h, w, seed):
        """Bones and skulls in a heap."""
        r = np.random.default_rng(seed); y = y_of(h)
        q = R.disc(x, y, w, w * .42) & (YY < y); R.put(q, .16 + .1 * noise(seed, 5, 4, 1))
        for _ in range(int(w * 1.1)):
            u = r.uniform(-1, 1); X = int(x + u * w * .9); Y = int(y - r.random() * w * .36 * (1 - u * u))
            if r.random() < .45: skull(R, X, Y, r.uniform(.3, .46))
            else: R.line(X - 3, Y - int(r.integers(-2, 3)), X + 3, Y, r.uniform(.28, .4))

    def column(x, h, seed, top=None):
        y = y_of(h)
        b = R.box(x - 9, 0, x + 9, y) if top is None else broken(x - 9, x + 9, y - top, 12, seed, 4, (0, 10)) & (YY < y)
        b |= R.box(x - 13, y - 11, x + 13, y); R.masonry(b, .25, 11, 18, seed, .03, .09, .05, 1); R.rim(b, -1, 0, .09); R.rim(b, 1, 0, .09)

    def shelves(k, x, h, seed): niche(R, k, x, y_of(h) - 72, y_of(h), seed, .3)

    y = y_of(13)                                           # the way in: a grille, shut behind him
    g = round_arch(116, 44, y - 58, y); R.masonry(round_arch(116, 56, y - 64, y) & ~g, .33, 6, 8, 2, .03, .1, .06, 1); R.put(g, .05)
    for x in range(97, 138, 7): R.put(g & R.box(x, 0, x + 2, H), .3)
    for up in (18, 40): R.put(g & R.box(0, y - up, WW, y - up + 2), .3)
    shelves(0, 190, 13, 31); column(250, 13, 5); shelves(0, 300, 13, 32)
    pile(480, 1, 18, 3); shelves(0, 520, 1, 33); tomb(620, 3); column(684, 3, 6, 66); shelves(0, 776, 1, 40)
    statue(962, 12); tomb(1010, 11); shelves(1, 1090, 11, 34); tomb(1130, 11, 34, True); column(1186, 11, 7, 50)
    statue(1340, 4); shelves(0, 1400, 3, 35); tomb(1444, 4, 34, True); pile(1498, 4, 14, 4); column(1540, 3, 8, 60)
    pile(1636, -1, 14, 9); tomb(1704, 2); statue(1748, 2, 42, False)
    shelves(0, 1868, 12, 36); statue(1976, 12)
    column(2088, 21, 9, 58); tomb(2104, 21, 34); shelves(1, 2200, 19, 37); tomb(2246, 19, 40, True)
    column(2392, 13, 14, 44); shelves(0, 2468, 8, 38); statue(2558, 4)
    shelves(0, 2620, 2, 41); pile(2616, 2, 26, 6); pile(2720, 2, 32, 7); shelves(1, 2772, 2, 42); pile(2794, 2, 18, 8)
    tomb(2946, 16); column(3030, 12, 11, 50); shelves(1, 3084, 12, 43); tomb(3146, 14); shelves(0, 3228, 7, 39); pile(3326, -1, 12, 5)
    y = y_of(11)                                           # the altar
    column(3460, 11, 12); column(3596, 11, 13)
    g = round_arch(3528, 60, y - 92, y); R.masonry(round_arch(3528, 74, y - 100, y) & ~g, .36, 7, 9, 14, .03, .1, .06, 1); R.put(g, .08 + .03 * noise(15, 9, 9, 1))
    for x in (3508, 3548): statue(x, 11, 40)
    q = R.box(3496, y - 13, 3560, y); R.masonry(q, .36, 13, 16, 16, .02, .1, .06, 1); q = R.box(3492, y - 17, 3564, y - 13); R.put(q, .46); R.rim(q, 0, -1, .14)
    for x, h, up in ((420, 1, 150), (640, 3, 118), (980, 12, 132), (1470, 3, 126), (1616, -1, 170), (1740, 2, 120), (2220, 19, 104), (2380, 13, 120), (2500, 8, 150), (2740, 2, 140), (3070, 12, 104)):
        chain(R, x, 0, y_of(h) - up + 60)

    P = Layer(GREY)
    Q = STAGE.stone(solid, GREY); P.v, P.a = Q.v, solid          # no grass down here
    P.v[solid] *= .8                                       # dimmer than in the other levels, but it always shows
    r = np.random.default_rng(8)
    deep = solid.copy()
    for _ in range(9): deep = deep & shift(deep, 1, 0) & shift(deep, -1, 0) & shift(deep, 0, 1) & shift(deep, 0, -1)
    ys, xs = np.where(deep & (P.v > .1))
    for k in r.integers(0, len(ys), 190): skull(P, xs[k], ys[k], .34)      # bones in the ground
    STAGE.thorns(P, THORNS)
    F = Layer(GREY)
    for x, h, many in CANDLES:
        for i in range(many):
            X, y = x + i * 6 + (i * i) % 3, y_of(h); tall = 6 if i == 0 else 3 + (x + i * 5) % 7
            P.put(P.box(X, y - tall, X + 3, y), .62); P.put(P.box(X - (i % 2), y - 1, X + 4, y), .5)
            F.put(F.box(X + 1, y - tall - 4, X + 2, y - tall), .66); F.put(F.box(X + 1, y - tall - 3, X + 2, y - tall - 1), 1); F.put(F.box(X, y - tall - 2, X + 1, y - tall - 1), .55)
    return data([D, R, P], F)


def preview(pictures):
    cold, warm = (hexs(s) for s in ('030406 06090d 0b1016 121a21 1b272e 28383e 3b5052 587070 86998e c2cbb4', '050304 110809 25120e 432014 6d351c 9d5427 cd8036 efb457 ffe08f fff6cf'))
    Path('/tmp/crypt').mkdir(exist_ok=True)
    for name, im in pictures.items():
        a = np.array(im) / 255; v, e = a[..., 0], a[..., 2]
        b = np.tile(B, (v.shape[0] // 4 + 1, v.shape[1] // 4 + 1))[:v.shape[0], :v.shape[1]]
        i = np.clip(np.floor(v * 9 + (b - .5) * .45 + .5), 0, 9).astype(int)
        c = np.where((e > 0)[..., None], warm[(e * 9 + .5).astype(int)], cold[i])
        Image.fromarray(np.dstack([c, a[..., 3] * 255]).astype(np.uint8), 'RGBA').save(f'/tmp/crypt/{name}.png')


def block():
    """The blocks and the platforms that move: a picture like stage.platform(), as data."""
    canvas(32, 16)
    P = Layer(GREY)
    m = P.box(1, 0, 31, 9) | P.box(4, 9, 14, 12) | P.box(18, 9, 27, 11) | P.box(7, 12, 11, 14)
    P.masonry(m, .36, 5, 9, 4, .05); P.v[m & (pix.YY < 3)] = .42; P.v[m & (pix.YY == 0)] = .66; P.v[m & (pix.YY == 3)] = .12
    P.rim(m, 1, 0, .2); P.rim(m, 0, 1, -.1)
    return data([P])


if __name__ == '__main__':
    pictures = {**background(), 'ground': ground(), 'platform': block()}
    if '--preview' in sys.argv: preview(pictures)
    OUT.mkdir(parents=True, exist_ok=True)
    STAGE.write_tiles()
    for name, im in pictures.items(): im.save(OUT / f'{name}.png')
