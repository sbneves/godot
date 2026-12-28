"""Level 5, "blood": the ruins of a castle under a huge red moon. Makes its terrain and all of its pictures from the
map below, like moonlight.py does for level 1.
    python3 tools/scenery/blood.py
Writes the ground tiles of levels/level_05.tscn (collision only, invisible) and assets/scenery/blood/*.png.
Everything else in the level (enemies, coins, checkpoints, blocks) is placed by hand in the .tscn. The thorns are in
both: THORNS below paints them, the Thorns nodes of the level hurt him (there is a test)."""
import sys
sys.dont_write_bytecode = True
from pathlib import Path
import pix
from pix import *
from stage import *

GAME = Path(__file__).resolve().parents[2] / 'brackleys-beginner-tutorial'
OUT, LEVEL = GAME / 'assets/scenery/blood', GAME / 'levels/level_05.tscn'

# --- the map: from tile, to tile, height in tiles. The top of height 0 is y = 32 in the level.
# Every stretch joins mechanics of the levels before it, and none asks for fine movement (there is a test): see "Fase 5" in CLAUDE.md.
TERRAIN = [
    (0, 6, 26), (6, 16, 2), (16, 22, 4), (22, 44, 2),                       # the breach in the outer wall, and a gatehouse to hide under
    (44, 58, 3), (58, 64, 15),                                              # there and back: up to a ledge behind him, and from it over the wall
    (64, 78, 1), (78, 86, -2), (86, 112, 1),                                # the cellar, under the two floors of the keep
    (112, 118, -2), (118, 136, 1), (136, 150, 3),                           # the battlefield, with a crater
    (150, 158, 13), (158, 174, 4), (174, 183, 11),                          # a wide shaft, for charged kicks; the abyss, with a chimney on the other side
    (183, 206, 8), (206, 216, 10), (216, 218, 26)]                         # the throne
TILES, BOTTOM = 218, 7                    # width, and the row where the ground ends
TOP = -416                                # y of the top row of the picture in the level


def slab(a, b, low, high):
    """Stone that hangs in the air, between two heights."""
    return a, b, 2 - high, 2 - low


ROOFS = [slab(27, 33, 6, 7), slab(67, 73, 18, 19), slab(80, 86, 18, 19), slab(91, 97, 18, 19)]      # where the wraiths can't dive
BLOCKS = ROOFS + [
    slab(47, 54, 9, 10),                                                    # the ledge behind him
    slab(64, 90, 12, 14), slab(90, 97, 13, 14), slab(72, 86, 6, 7), slab(86, 95, 6, 8),                               # the floors of the keep: he goes right on one, left on the other
    slab(95, 99, 4, 6), slab(99, 103, 4, 24),                               # thorns under the drop, and the wall to kick off
    slab(141, 143, 6, 14),                                                  # the other side of the wide shaft
    slab(166, 171, 7, 12)]                                                 # the far side of the abyss, and the wall of its chimney
STAGE = Stage(LEVEL, TERRAIN, [], BOTTOM, TOP, BLOCKS)
# from tile, how many, height. Always at the bottom of a hole, 2 tiles under the path or more, wall to wall (there is a test).
THORNS = [(95, 4, 6)]

SKY = '0a0406 16070b 280c12 41121a 631a21 8c2a2a b54838 d9774f f2b07a ffe3b8'
STONE = '050304 0c0608 160b0e 251116 3c1a1e 5f2a29 95443a d17f5c f8c792'
SPIKES = '0a0406 1c080d 3a0f15 631a21 b54838 f2b07a ffe3b8'
WIDTH = 768                               # of the strips of the background


def spears(L, mask, xs, seed, v, y_of_ground):
    """Broken spears, swords and crosses, left standing where they fell."""
    r = np.random.default_rng(seed)
    for x in xs:
        y = y_of_ground(x) + 2; h, lean = int(r.integers(14, 27)), r.uniform(-.3, .3)
        L.line(x, y, x + lean * h, y - h, v, 2)
        k = r.integers(0, 3); X, Y = x + lean * h * .72, y - h * .72
        if k < 2: L.line(X - 5 + k, Y - lean * 5, X + 5 - k, Y + lean * 5, v, 2)


def rope_bridge(L, a, b, y, sag, v, torn=None):
    """Planks that hang between two towers. torn: where it broke."""
    XX = pix.XX
    for x in range(a, b):
        Y = int(y + sag * math.sin((x - a) / (b - a) * math.pi))
        if torn is not None:
            if abs(x - torn) < 11: continue
            Y += int(max(0, 26 - abs(x - torn)) ** 1.5 * .28)
        L.put(L.box(x, Y, x + 1, Y + 2), v); L.put(L.box(x, Y - 7, x + 1, Y - 6), v)
        if x % 5 == 0: L.put(L.box(x, Y - 6, x + 1, Y), v)


def background():
    canvas(WIDTH, 300)
    H, WW, XX, YY = pix.H, pix.WW, pix.XX, pix.YY
    S = Layer(SKY, .6)
    S.v = np.repeat(np.interp(np.arange(H) / 162, [0, .4, .75, 1], [.14, .33, .58, .66])[:, None], WW, 1)
    S.v += .5 * 2 * np.clip(noise(24, 150, 11, 4) - .5, -.2, .5) * np.interp(np.arange(H), [0, 162], [1, .4])[:, None]
    S.a[:] = True
    M = Layer('41121a 631a21 8c2a2a b54838 d9774f f2b07a ffd9a0 ffeecb', .3)
    x, y, rad = 132, 66, 45
    d = np.hypot(XX - x, YY - y); k = np.clip(1 - (d - rad) / 44, 0, 1) ** 1.7 * .62
    M.a = k > bayer(); M.v[:] = .18 + .2 * k
    n = noise(34, rad / 1.6, rad / 1.6)
    M.put(d <= rad, .95 - .32 * (n > .56) - .16 * (n > .7) - .25 * np.clip((XX - x + YY - y) / rad / 1.4, 0, 1))
    pictures = {'sky': stack(S, M)}

    A = Layer(SKY, .1)                                     # mountains
    peaks = YY > 118 - 44 * noise(41, 46, 300, 4)[0]
    A.put(peaks, .5); A.rim(peaks, -1, -1, .08)
    F = fog(SKY, 116, 24, 6, .8, 1.3); F.v = F.v * .25 + .52
    F.a |= YY > 136; F.v[YY > 136] = .54
    pictures['far'] = stack(A, F)

    C = Layer(SKY, .25)                                    # the castle, torn apart, and its rope bridges
    for i, (x, w, t, kind) in enumerate([(20, 28, 72, 'broken'), (46, 13, 58, 'spire'), (226, 30, 58, 'broken'), (252, 15, 34, 'spire'), (272, 26, 64, 'crenel'), (298, 19, 46, 'broken'),
                                         (324, 34, 76, 'broken'), (352, 13, 50, 'spire'), (452, 30, 50, 'broken'), (478, 16, 36, 'spire'), (508, 34, 70, 'crenel'), (642, 24, 56, 'crenel'), (668, 14, 44, 'spire'), (700, 32, 78, 'broken')]):
        tower(C, x, w, t, 40 + i, .25, kind, 4, 8, -1, .1, 2)
    rope_bridge(C, 60, 212, 92, 13, .2, 138); rope_bridge(C, 360, 438, 84, 10, .2); rope_bridge(C, 526, 630, 92, 14, .2, 590)
    F = fog(SKY, 126, 22, 16, .9, 1.4); F.v = F.v * .25 + .42
    F.a |= YY > 146; F.v[YY > 146] = .42
    pictures['mid'] = stack(C, F)

    N = Layer(SKY, .5)                                     # the field of the last battle
    g = YY > 142 - 14 * noise(77, 60, 200, 3)[0]
    N.put(g, .1); N.rim(g, 0, -1, .16)
    r = np.random.default_rng(6)
    spears(N, g, [int(q + r.integers(-9, 9)) for q in range(20, WW - 30, 37)], 6, .1, lambda q: int(np.where(g[:, q])[0].min()))
    tree(N, 345, 142, 46, 44, .08, -.15, 7, (-1, .22)); tree(N, 610, 142, 44, 12, .08, .1, 7, (-1, .22))
    N.v[YY > 150] = np.clip(.1 - (YY - 150) / 300, .02, 1)[YY > 150]
    E = Layer('8c2a2a d9774f ffd08a', 1)                   # ash on the wind
    for _ in range(80):
        x, y = r.integers(0, WW - 2), r.integers(0, 130); E.put(E.box(x, y, x + 1 + int(r.random() < .3), y + 1), r.random())
    pictures['near'] = stack(N, E)
    return pictures


def ground():
    canvas(TILES * 16, BOTTOM * 16 - TOP)
    H, WW, XX, YY = pix.H, pix.WW, pix.XX, pix.YY
    y_of, solid = STAGE.y_of, STAGE.solid()
    D = STAGE.darkness(solid, '080305')
    R = Layer(SKY, .4)                                     # what stands right behind the path, not solid

    def wall(a, b, h, top, seed, windows=(), base=.2, ends=(10, 14)):
        y = y_of(h); m = broken(a, b, y - top, 14, seed, 6, ends) & (YY < y)
        for cx, w, up, tall in windows: m &= ~lancet(cx, w, y - up, y - up + tall)
        R.masonry(m, base, 6, 11, seed, .035, .07, .03, .6)
        for cx, w, up, tall in windows:
            f = lancet(cx, w + 6, y - up - 4, y - up + tall + 3) & ~lancet(cx, w, y - up, y - up + tall) & m
            R.masonry(f, base + .07, 5, 5, seed, .02, .08, .04, .9)
        R.rim(m, -1, 0, .16); R.rim(m, 0, -1, .16)

    def keep(x, w, h, tall, seed, kind='crenel'): tower(R, x, w, y_of(h) - tall, seed, .2, kind, 6, 10, -1, 0, 3, y_of(h))

    def banner(x, h, tall):
        y = y_of(h); R.put(R.box(x, y - tall, x + 2, y), .28)
        wave = (YY > y - tall + 1) & (YY < y - tall + 21 - 5 * abs(np.sin(XX * .7))) & (XX >= x + 2) & (XX < x + 15 + 2 * np.sin(YY * .5)); R.put(wave, .46); R.add(wave, .07 * np.sin(XX * .8 + YY * .3)); R.rim(wave, 0, -1, .14)

    def field(a, b, h, seed):
        r = np.random.default_rng(seed); spears(R, None, [int(x + r.integers(-6, 6)) for x in range(a, b, 27)], seed, .16, lambda x: y_of(h) - 2)

    def dead_tree(x, h, size, seed, lean=0.): tree(R, x, y_of(h) + 1, size, seed, .1, lean, 6, (-1, .24))

    def inside(a, b, low, high, seed, base=.13, windows=()):
        """The wall at the back of a room, between two heights, darker than what stands in the open."""
        y0, y1 = y_of(high), y_of(low); m = R.box(a * 16, y0, b * 16, y1)
        for t, h, w, tall in windows: m &= ~lancet(int(t * 16), w, y_of(h) - tall, y_of(h))
        R.masonry(m, base, 7, 12, seed, .02, .06, .02)
        R.add(m, -.05 * np.clip(1 - (YY - y0) / 14, 0, 1))
        for t, h, w, tall in windows:
            f = lancet(int(t * 16), w + 6, y_of(h) - tall - 4, y_of(h) + 3) & m; R.masonry(f, base + .1, 5, 5, seed, .02, .08, .04, .9)

    def pillar(t, low, high, v=.22, w=10):
        """Holds up a slab."""
        x, y0, y1 = int(t * 16), y_of(high), y_of(low)
        q = R.box(x - w // 2, y0, x + w // 2, y1); R.masonry(q, v, 8, w, x, .02, .08, .03); R.rim(q, -1, 0, .13)
        for yy in (y0, y1 - 4): c = R.box(x - w // 2 - 2, yy, x + w // 2 + 2, yy + 4); R.put(c, v + .06); R.rim(c, 0, -1, .14)

    wall(96, 200, 2, 96, 4, [(150, 20, 66, 44)], ends=(4, 40)); banner(244, 2 + 2, 44); field(270, 344, 4, 3)      # the breach
    dead_tree(392, 2, 42, 3, .1)                                                                                   # the gatehouse
    inside(28, 32, 2, 6, 5, .16, [(30, 2, 34, 50)]); pillar(27.5, 2, 6); pillar(32.5, 2, 6)
    for x in range(27 * 16 + 2, 33 * 16 - 8, 18): q = R.box(x, y_of(7) - 9, x + 10, y_of(7)); R.masonry(q, .24, 5, 8, x, .03, .08, .04); R.rim(q, 0, -1, .18); R.rim(q, -1, 0, .12)
    field(550, 690, 2, 4); banner(664, 2, 40)
    inside(47, 54, 3, 9, 6, .15, [(49, 5, 12, 34), (52, 5, 12, 34)]); wall(47 * 16, 54 * 16, 10, 40, 7, ends=(26, 4))          # there and back
    banner(934, 15, 50); keep(990, 26, 15, 66, 8, 'broken')
    wall(64 * 16, 97 * 16, 14, 86, 12, [(1128, 18, 52, 40), (1224, 24, 60, 46), (1336, 18, 52, 40), (1428, 22, 58, 44), (1510, 16, 48, 36)], base=.17, ends=(8, 16))      # the gallery
    for a, b, *_ in ROOFS[1:]: pillar(a + .7, 14, 18, .27); pillar(b - .7, 14, 18, .27)
    inside(64, 99, 7, 12, 13, .14, [(67, 8.5, 14, 36), (75, 8, 14, 40), (80, 8, 14, 40), (91, 9, 12, 36)]); inside(90, 97, 12, 13, 13, .12); inside(97, 99, 12, 14, 13, .12)
    inside(64, 103, -2, 7, 14, .1)                                                                                 # the cellar
    for t in (73.5, 87.5, 93.5): pillar(t, 1, 6 if t < 95 else 4, .16, 12)
    banner(1350, 7, 44)
    inside(112, 118, -2, 1, 15, .1); field(1660, 1780, 1, 5); dead_tree(1730, 1, 48, 8, .1); field(1900, 2050, 1, 6); banner(1965, 1, 52); dead_tree(2080, 1, 38, 11, -.1); field(2060, 2160, 1, 7)      # the battlefield
    inside(143, 150, 3, 13, 15, .13, [(146.5, 5, 18, 44), (146.5, 9.5, 14, 36)]); wall(141 * 16, 150 * 16, 13, 26, 16, base=.15, ends=(4, 16)); pillar(141.8, 3, 6, .2, 14)      # the wide shaft
    banner(2408, 13, 46); keep(2478, 30, 13, 70, 9, 'broken')
    keep(2596, 34, 4, 96, 17, 'broken'); field(2540, 2620, 4, 9)                                                   # the abyss
    inside(166, 174, 4, 7, 18, .11); inside(171, 174, 7, 11, 18, .11); wall(166 * 16, 171 * 16, 12, 44, 19, [(2696, 16, 32, 26)], ends=(6, 20))
    banner(2800, 11, 50); wall(2830, 2926, 11, 70, 20, [(2880, 18, 54, 36)], ends=(6, 24))
    field(2950, 3040, 8, 10); dead_tree(3060, 8, 40, 17, .05); wall(3090, 3210, 8, 70, 21, [(3130, 18, 50, 36), (3176, 18, 50, 36)], ends=(18, 8)); banner(3228, 8, 52); field(3214, 3290, 8, 12)
    y = y_of(10)                                           # the throne, between two towers
    keep(3320, 34, 10, 134, 22, 'spire'); keep(3440, 30, 10, 126, 23, 'spire'); wall(3338, 3446, 10, 70, 24, ends=(8, 8), base=.17)
    f = round_arch(3392, 62, y - 78, y); R.masonry(f, .28, 6, 7, 25, .03, .09, .04, .9); R.put(round_arch(3392, 50, y - 72, y), .05)
    q = R.poly([(3376, y), (3376, y - 44), (3382, y - 56), (3392, y - 48), (3402, y - 56), (3408, y - 44), (3408, y)]); R.masonry(q, .32, 9, 12, 26, .03, .1, .05); R.rim(q, 0, -1, .2); R.rim(q, -1, 0, .14)
    R.put(R.box(3382, y - 38, 3402, y - 14), .44); q = R.box(3370, y - 14, 3414, y); R.masonry(q, .36, 7, 14, 27, .03, .1, .05); R.rim(q, 0, -1, .2)
    for x in (3345, 3424): banner(x, 10, 62)

    P = STAGE.stone(solid, STONE)
    T = Layer(SPIKES, .3); STAGE.thorns(T, THORNS)
    return stack(D, R, P, T)


if __name__ == '__main__':
    OUT.mkdir(parents=True, exist_ok=True)
    STAGE.write_tiles()
    for name, im in {**background(), 'ground': ground(), 'platform': platform(STONE)}.items(): im.save(OUT / f'{name}.png')
