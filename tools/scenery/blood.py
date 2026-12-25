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
TERRAIN = [
    (0, 6, 13), (6, 14, 0), (14, 17, -2), (17, 20, 0), (20, 22, 2), (22, 29, 1), (29, 31, 3), (31, 38, 1),        # the breach in the outer wall
    (42, 45, 1), (49, 51, 2), (54, 56, 3), (64, 70, 3),                                 # what is left of a bridge
    (70, 74, 7), (74, 80, 8), (80, 83, 6), (83, 90, 8), (90, 94, 4), (94, 98, 1), (98, 104, 3),                   # over the battlements
    (113, 115, 3), (121, 124, 2), (128, 133, 2),                                        # the abyss
    (133, 141, 0), (141, 144, -2), (144, 152, 0), (152, 156, 4), (156, 162, 5), (162, 164, 3), (164, 170, 5), (170, 175, 2),                         # the battlefield and the keep
    (178, 180, 3), (183, 185, 4), (188, 190, 5), (196, 199, 5), (207, 214, 4), (214, 217, 2),          # the pillars under the moon
    (217, 219, 4), (219, 229, 5), (229, 231, 14)]                                                      # the throne
BRIDGE = [(42, 45), (64, 70), (207, 214)]
TILES, BOTTOM = 231, 7                    # width, and the row where the ground ends
TOP = -208                                # y of the top row of the picture in the level
STAGE = Stage(LEVEL, TERRAIN, BRIDGE, BOTTOM, TOP)
# from tile, how many, height. Always at the bottom of a hole, 2 tiles under the path or more, wall to wall (there is a test).
THORNS = [(14, 3, -2), (80, 3, 6), (94, 4, 1), (141, 3, -2), (162, 2, 3), (214, 3, 2)]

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


def thorns(L):
    """Iron spikes in a hedge of brambles, with pale tips: they have to read as danger against the ruins."""
    r = np.random.default_rng(3)
    for a, n, h in THORNS:
        y = STAGE.y_of(h); x0, x1 = a * 16 + 1, (a + n) * 16 - 1
        for x in range(x0, x1): L.put(L.box(x, y - 3 - int(2.5 * abs(math.sin(x * .37))), x + 1, y), .14 + .12 * (x % 5 == 0))
        for k, x in enumerate(range(x0 + 3, x1 - 2, 6)):
            t, lean = 13 - 4 * (k % 2) + int(r.integers(0, 2)), int(r.integers(-1, 2))
            for q in range(t):                             # one row at a time, so that no spike has a ragged edge
                half = 2 if q < t * .3 else 1 if q < t * .7 else 0
                X, Y = x + round(lean * q / t), y - 1 - q
                L.put(L.box(X - half - 1, Y, X + half + 2, Y + 1), .02)
                L.put(L.box(X - half, Y, X + half + 1, Y + 1), .4)
                L.put(L.box(X - half, Y, X - half + 1, Y + 1), .66 if q < t - 4 else .95)


def ground():
    canvas(TILES * 16, BOTTOM * 16 - TOP)
    H, WW, XX, YY = pix.H, pix.WW, pix.XX, pix.YY
    y_of, solid = STAGE.y_of, STAGE.solid()
    D = STAGE.darkness(solid, '080305')
    pits = [(a, n, h) for a, n, h in THORNS if a != 94]    # dug in the ground: dark stone behind them. The other one is between two ruins
    for a, n, h in pits: D.a &= ~((XX >= a * 16) & (XX < (a + n) * 16))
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

    for a, n, h in pits:
        q = R.box(a * 16, y_of(h + 2), (a + n) * 16, y_of(h)); R.masonry(q, .13, 7, 11, a, .02, .06, .02); R.add(q & (YY < y_of(h + 2) + 5), -.05)
    wall(96, 200, 0, 96, 4, [(150, 20, 66, 44)], ends=(4, 40)); field(248, 312, 0, 3); banner(300, 0, 44)      # the breach
    dead_tree(388, 1, 42, 3, .1); field(410, 460, 1, 4); keep(480, 26, 3, 52, 5, 'broken'); field(506, 600, 1, 5); dead_tree(584, 1, 38, 11, -.1)
    for a, b in BRIDGE:                                    # posts under what is left of the bridges, and torn ropes
        for cx in (a * 16 + 10, b * 16 - 10):
            q = R.box(cx - 5, y_of(1), cx + 5, H) & ~solid; R.masonry(q, .2, 7, 10, cx, .03, .08, .03); R.rim(q, -1, 0, .12); R.add(q, -np.clip((YY - y_of(0)) / 60, 0, 1) * .2)
    keep(1052, 30, 3, 88, 7); banner(1090, 3, 46)
    for x in [*range(1188, 1270, 22), *range(1332, 1430, 22)]: q = R.box(x, y_of(8) - 13, x + 12, y_of(8)); R.masonry(q, .24, 6, 9, x, .03, .08, .04); R.rim(q, 0, -1, .18); R.rim(q, -1, 0, .12)
    banner(1200, 8, 52); keep(1400, 34, 8, 70, 9, 'broken')
    wall(1444, 1500, 4, 58, 12, [(1474, 14, 42, 26)]); wall(1572, 1660, 3, 82, 13, [(1614, 20, 60, 42)]); banner(1650, 3, 40)
    keep(1824, 20, 3, 60, 14, 'broken'); dead_tree(1968, 2, 34, 17, .05); wall(2052, 2126, 2, 76, 15, [(2090, 18, 54, 36)])
    field(2140, 2250, 0, 6); banner(2190, 0, 52); dead_tree(2240, 0, 48, 8, .1); field(2310, 2420, 0, 7); banner(2350, 0, 40); wall(2376, 2440, 0, 58, 16, ends=(30, 4))
    keep(2470, 30, 4, 96, 17); wall(2508, 2716, 5, 74, 18, [(2560, 18, 54, 36), (2626, 18, 54, 36), (2684, 16, 50, 32)]); banner(2572, 5, 56)
    wall(2722, 2796, 2, 88, 19, [(2758, 18, 62, 42)])
    keep(2864, 16, 3, 40, 20, 'broken'); keep(3160, 24, 5, 56, 21, 'broken'); field(3330, 3420, 4, 8); banner(3408, 4, 44)
    y = y_of(5)                                            # the throne, between two towers
    keep(3496, 34, 4, 134, 22, 'spire'); keep(3640, 34, 5, 126, 23, 'spire'); wall(3514, 3622, 5, 70, 24, ends=(8, 8), base=.17)
    f = round_arch(3568, 62, y - 78, y); R.masonry(f, .28, 6, 7, 25, .03, .09, .04, .9); R.put(round_arch(3568, 50, y - 72, y), .05)
    q = R.poly([(3552, y), (3552, y - 44), (3558, y - 56), (3568, y - 48), (3578, y - 56), (3584, y - 44), (3584, y)]); R.masonry(q, .32, 9, 12, 26, .03, .1, .05); R.rim(q, 0, -1, .2); R.rim(q, -1, 0, .14)
    R.put(R.box(3558, y - 38, 3578, y - 14), .44); q = R.box(3546, y - 14, 3590, y); R.masonry(q, .36, 7, 14, 27, .03, .1, .05); R.rim(q, 0, -1, .2)
    for x in (3524, 3610): banner(x, 5, 62)

    P = STAGE.stone(solid, STONE)
    T = Layer(SPIKES, .3); thorns(T)
    return stack(D, R, P, T)


if __name__ == '__main__':
    OUT.mkdir(parents=True, exist_ok=True)
    STAGE.write_tiles()
    for name, im in {**background(), 'ground': ground(), 'platform': platform(STONE)}.items(): im.save(OUT / f'{name}.png')
