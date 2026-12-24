"""Level 1, "moonlight": makes its terrain and all of its pictures from the map below, so the stone he
sees and the stone he touches are always the same.
    python3 tools/scenery/moonlight.py
Writes the ground tiles of levels/level_01.tscn (collision only, invisible) and assets/scenery/moonlight/*.png.
Everything else in the level (enemies, coins, checkpoints, blocks) is placed by hand in the .tscn."""
import base64, re, struct, sys
sys.dont_write_bytecode = True
from pathlib import Path
import pix
from pix import *

GAME = Path(__file__).resolve().parents[2] / 'brackleys-beginner-tutorial'
OUT, LEVEL = GAME / 'assets/scenery/moonlight', GAME / 'levels/level_01.tscn'

# --- the map: from tile, to tile, height in tiles. The top of height 0 is y = 32 in the level.
TERRAIN = [
    (0, 15, 0), (15, 19, 1), (19, 24, 0), (24, 29, 1), (29, 34, 2),      # graveyard and its hill
    (34, 49, 0), (49, 53, 1), (53, 57, -1), (57, 70, 1), (70, 74, 2),    # the ruined chapel
    (76, 83, 2), (85, 92, 2),                                            # the broken bridge
    (95, 101, 1), (101, 107, 2), (107, 119, 1), (119, 127, 2),           # the watchtower
    (127, 138, 0), (138, 150, 2),                                        # the hollow
    (153, 160, 1), (162, 168, 1), (168, 190, 2),                         # the road to the castle
    (188, 190, 10)]
BRIDGE = [(76, 83), (85, 92)]             # only 2 tiles thick, on pillars
TILES, BOTTOM = 190, 7                    # width, and the row where the ground ends
TOP = -160                                # y of the top row of the picture in the level
TILE = (6, 1)                             # any solid tile of world_tiles.tres: it isn't seen

AIR = '071017 0b1a22 11262f 1a363e 28494f 3c6264 5b8481 86aba0 b9d2bd e6efd6'
STONE = '030608 05090c 081015 0d1a20 14272d 21403f 3f6a66 7fa89b c6dcc4'


def cells():
    out = set()
    for a, b, h in TERRAIN:
        rows = 2 if (a, b) in BRIDGE else 99
        out |= {(x, y) for x in range(a, b) for y in range(2 - h, min(BOTTOM, 2 - h + rows))}
    return out


def height(x):
    return max([h for a, b, h in TERRAIN if a <= x < b and h < 9], default=None)


def write_tiles():
    data = struct.pack('<H', 0) + b''.join(struct.pack('<hhHHHH', x, y, 0, *TILE, 0) for x, y in sorted(cells()))
    text = LEVEL.read_text()
    new, n = re.subn(r'(\[node name="Ground" type="TileMapLayer".*?tile_map_data = PackedByteArray\(")[^"]*', lambda m: m[1] + base64.b64encode(data).decode(), text, count=1, flags=re.S)
    assert n == 1, 'no Ground layer in the level'
    LEVEL.write_text(new)


# --- buildings
def tower(L, x, w, top, seed, base, kind='broken', bh=4, bw=7, light=1, gloom=0., wins=2, bottom=None):
    """A tower or stretch of wall whose top is a spire, battlements or rubble. light: side of the moon."""
    r = np.random.default_rng(seed)
    H, XX, YY = pix.H, pix.XX, pix.YY
    x0, x1, bottom = x - w // 2, x + (w + 1) // 2, bottom or H
    if kind == 'broken':
        body = broken(x0, x1, top, w * .5, seed, 4, (0, w * .9) if light < 0 else (w * .9, 0))
    else:
        body = L.box(x0, top, x1, H) | L.box(x0 - 2, top, x1 + 2, top + 4)
    if kind == 'crenel':
        for i in range(x0 - 2, x1 + 2, 5):
            if r.random() < .8: body |= L.box(i, top - 4, i + 3, top)
    if kind == 'spire':
        tip = top - w * r.uniform(1.5, 2.1)
        body |= L.poly([(x0 - 2, top), (x + r.integers(-1, 2), tip), (x1 + 1, top)]) | L.box(x, int(tip) - 5, x + 1, int(tip) + 2)
    body &= YY < bottom
    L.masonry(body, base, bh, bw, seed, .05, mortar=.09, light=.03, keep=.55)
    L.add(body, np.clip((XX - x) / (w / 2) * light, -1, 1) * .07)
    if gloom: L.add(body, np.clip((YY - top) / (bottom - top), 0, 1) * gloom)
    L.rim(body, light, 0, .16); L.rim(body, 0, -1, .13)
    for i in range(wins):
        wx, wy = x + int(r.integers(-w // 4, w // 4 + 1)), top + 7 + i * int(r.integers(13, 20))
        win = lancet(wx, max(w // 6, 2) + 1, wy, wy + max(w // 3, 5))
        if kind == 'broken': L.cut(win)
        else: L.put(win & body, max(base - .2, 0))
    return body


# --- the background: strips that loop sideways. The horizon is near y = 114, where the ground of
# height 0 is on the screen; below it they go on, for screens that are taller than a phone's.
def background():
    canvas(768, 300)
    H, WW, XX, YY = pix.H, pix.WW, pix.XX, pix.YY
    S = Layer(AIR, .6)
    S.v = np.repeat(np.interp(np.arange(H) / 150, [0, .45, .8, 1], [.1, .27, .5, .56])[:, None], WW, 1)
    S.v += .1 * np.clip(noise(5, 128, 14, 4) - .5, -.2, .5) * 2 * np.linspace(1, .2, H)[:, None]
    S.a[:] = True
    r = np.random.default_rng(5)
    for _ in range(170):
        S.v[int(r.integers(0, 92) * r.random() ** .4), r.integers(0, WW)] = r.choice([.62, .8, 1.], p=[.55, .33, .12])
    M = Layer('1a363e 28494f 3c6264 5b8481 86aba0 b9d2bd e6efd6 f6f7e4', .3)
    x, y, rad = 242, 46, 33
    d = np.hypot(XX - x, YY - y); k = np.clip(1 - (d - rad) / 44, 0, 1) ** 1.7 * .62
    M.a = k > bayer(); M.v[:] = .18 + .2 * k
    n = noise(8, rad / 1.6, rad / 1.6)
    M.put(d <= rad, .95 - .32 * (n > .56) - .16 * (n > .7) - .25 * np.clip((XX - x + YY - y) / rad / 1.4, 0, 1))
    pictures = {'sky': stack(S, M)}

    A = Layer(AIR)                                        # the castle, far away
    A.put(YY > 102 - 24 * noise(4, 80, 200)[0], .42)
    for i, (x, w, t, kind) in enumerate([(196, 13, 62, 'crenel'), (212, 17, 48, 'spire'), (229, 26, 58, 'crenel'), (243, 11, 38, 'spire'), (256, 21, 66, 'broken'), (272, 9, 56, 'spire'),
                                         (287, 24, 78, 'broken'), (30, 14, 66, 'spire'), (44, 20, 76, 'broken'), (430, 16, 58, 'spire'), (450, 26, 70, 'crenel'), (560, 18, 72, 'broken'), (660, 13, 60, 'spire'), (678, 26, 74, 'broken')]):
        tower(A, x, w, t, 20 + i, .37, kind, 3, 6, -1 if x > 242 else 1, .12, 1)
    F = fog(AIR, 106, 26, 3, .85, 1.4); F.v = F.v * .3 + .5
    F.a |= YY > 128; F.v[YY > 128] = .56
    pictures['far'] = stack(A, F)

    C = Layer(AIR)                                        # an aqueduct in pieces
    for i, x in enumerate(range(0, WW, 48)):
        if i % 6 == 3: continue
        m = broken(x, x + 48, 82, 7, 60 + i, 6) & ~round_arch(x + 24, 31, 91, H)
        C.masonry(m, .27, 4, 8, i, .03, .06, .02, .5); C.rim(m, 0, -1, .16); C.rim(m, 1, 0, .1); C.rim(m, -1, 0, .05)
    for i, (x, w, t, kind) in enumerate([(72, 30, 40, 'broken'), (318, 34, 46, 'broken'), (470, 26, 44, 'spire'), (590, 36, 48, 'broken')]):
        tower(C, x, w, t, 80 + i, .26, kind, 4, 8, 1, .06, 2)
    F = fog(AIR, 116, 28, 9, .95, 1.5); F.v = F.v * .3 + .42
    F.a |= YY > 138; F.v[YY > 138] = .44
    pictures['mid'] = stack(C, F)

    N = Layer(AIR)                                        # dead trees
    for x, s, sd, ln in [(60, 40, 2, .1), (210, 34, 11, -.12), (372, 42, 5, -.1), (520, 40, 8, .1), (668, 38, 14, 0)]:
        tree(N, x, 128, s, sd, .12, ln, 6, (1, .22))
    g = YY > 128 - 6 * noise(12, 30, 200, 2)[0]
    N.put(g, .12); N.rim(g, 0, -1, .14); tufts(N, g, 4, .14, .35, 5)
    N.v[YY > 136] = np.clip(.12 - (YY - 136) / 300, .03, 1)[YY > 136]
    pictures['near'] = stack(N)
    return pictures


# --- the level itself
def ground():
    canvas(TILES * 16, BOTTOM * 16 - TOP)
    H, WW, XX, YY = pix.H, pix.WW, pix.XX, pix.YY
    y_of = lambda h: 32 - 16 * h - TOP
    solid = np.zeros((H, WW), bool)
    for x, y in cells(): solid[y * 16 - TOP:y * 16 + 16 - TOP, x * 16:x * 16 + 16] = True

    # 1. the darkness at the bottom of the gaps
    D = Layer('05090c 05090c', 0)
    gap = ~solid[y_of(-1) + 8]                             # the columns without ground, and under the bridge
    D.a = (np.clip((YY - y_of(0) + 14) / 30, 0, 1) > bayer()) & gap

    # 2. ruins right behind the path, not solid: paler towards their feet, where the mist is
    R = Layer(AIR)

    def wall(a, b, h, top, seed, windows=(), base=.17, ends=(10, 14)):
        y = y_of(h); m = broken(a, b, y - top, 14, seed, 6, ends) & (YY < y)
        for cx, w, up, tall in windows: m &= ~lancet(cx, w, y - up, y - up + tall)
        R.masonry(m, base, 6, 11, seed, .035, .07, .03, .6)
        for cx, w, up, tall in windows:
            f = lancet(cx, w + 6, y - up - 4, y - up + tall + 3) & ~lancet(cx, w, y - up, y - up + tall) & m
            R.masonry(f, base + .07, 5, 5, seed, .02, .08, .04, .9)
            R.put(lancet(cx, w, y - up, y - up + tall) & ((abs(XX - cx) < 1) | (abs(YY - (y - up + tall * .55)) < 1)) & (noise(seed + cx, 9, 9, 2) < .55), base + .05)
        R.rim(m, 1, 0, .14); R.rim(m, 0, -1, .15)
        R.add(m, np.clip(1 - (y - YY) / 34, 0, 1) * .13)
        return m

    def column(x, h, tall, seed, whole=False):
        y = y_of(h); m = R.box(x - 5, y - tall, x + 5, y) if whole else broken(x - 5, x + 5, y - tall, 7, seed, 3, (5, 0)) & (YY < y)
        R.masonry(m, .2, 9, 10, seed, .02, .09, .04, 1)
        for dx in (-3, 0, 3): R.add(m & (XX == x + dx), np.full((H, WW), -.05))
        for q in [R.box(x - 8, y - 5, x + 8, y)] + ([R.box(x - 8, y - tall - 4, x + 8, y - tall)] if whole else []):
            R.masonry(q, .22, 5, 18, seed, .02, .08, .05, 1); m |= q
        R.rim(m, 1, 0, .17); R.rim(m, 0, -1, .13); R.add(m, np.clip(1 - (y - YY) / 24, 0, 1) * .1)

    def dead_tree(x, h, size, seed, lean=0.): tree(R, x, y_of(h) + 1, size, seed, .1, lean, 6, (1, .24))

    dead_tree(24, 0, 44, 3, .1)
    y = y_of(0)                                            # the graveyard's fence, and its gate, shut behind him (LeftWall in the level)
    for x in range(0, 236, 6):
        if 66 <= x < 114 or x % 42 == 0: continue
        p = R.box(x, y - 19, x + 1, y) | R.box(x - 1, y - 18, x + 2, y - 17) | R.box(x - 3, y - 14, x + 4, y - 13) | R.box(x - 3, y - 4, x + 4, y - 3)
        R.put(p, .16); R.rim(p, 0, -1, .1)
    for x in (70, 106):
        p = R.box(x - 4, y - 34, x + 5, y); R.masonry(p, .2, 6, 9, x, .03, .08, .04); R.put(R.box(x - 6, y - 37, x + 7, y - 34), .27); R.rim(p, 1, 0, .16)
    iron = (abs(np.hypot(XX - 88, (YY - y + 36) * 1.2) - 17) < 1) & (YY < y - 34); R.put(iron, .22)
    for x in range(77, 102, 4): R.put(R.box(x, y - 47 + abs(x - 89) // 3, x + 1, y), .24)
    for up in (34, 18, 5): R.put(R.box(75, y - up, 102, y - up + 1), .24)
    y = y_of(1)                                            # a small mausoleum on the step
    m = R.box(250, y - 38, 294, y) | R.poly([(244, y - 38), (272, y - 56), (300, y - 38)]) | R.box(271, y - 64, 273, y - 54) | R.box(268, y - 61, 276, y - 59)
    R.masonry(m, .19, 6, 12, 5, .03, .08, .04, .8); R.put(round_arch(272, 16, y - 26, y), .04)
    for x in (254, 286): R.put(R.box(x, y - 36, x + 5, y), .25); R.rim(R.box(x, y - 36, x + 5, y), 1, 0, .12)
    R.rim(m, 1, 0, .16); R.rim(m, 0, -1, .16); R.add(m, np.clip(1 - (y - YY) / 26, 0, 1) * .08)
    dead_tree(350, 0, 40, 11, .12)
    dead_tree(498, 2, 40, 5, -.1)
    wall(560, 776, 0, 84, 7, [(604, 22, 62, 46), (656, 22, 62, 46), (708, 22, 62, 46)])        # the chapel
    wall(790, 846, 1, 58, 12, [(818, 14, 44, 32)], ends=(20, 26))
    for i, (x, t) in enumerate([(930, 52), (976, 34), (1022, 60), (1068, 24), (1104, 46)]): column(x, 1, t, 30 + i, i in (0, 2))
    R.masonry(q := R.box(922, y_of(1) - 64, 1030, y_of(1) - 56) & (noise(3, 12, 12) < .75), .21, 8, 16, 3, .03, .08, .05); R.rim(q, 0, -1, .14)
    dead_tree(1160, 2, 38, 17, .05)
    for a, b in BRIDGE:                                    # the pillars of the bridge, down into the dark
        for cx in (a * 16 + 14, (a + b) * 8, b * 16 - 14):
            m = R.box(cx - 9, y_of(1), cx + 9, H); R.masonry(m, .24, 7, 11, cx, .03, .08, .03); R.rim(m, 1, 0, .12)
            R.add(m, -np.clip((YY - y_of(1)) / 70, 0, 1) * .24)
        for cx in ((3 * a + b) * 4 + 4, (a + 3 * b) * 4 - 4):
            m = R.box(cx - 24, y_of(0), cx + 24, y_of(0) + 24) & ~round_arch(cx, 34, y_of(0) + 6, H) & (XX >= a * 16) & (XX < b * 16)
            R.masonry(m, .2, 5, 8, cx, .03, .08, .03); R.rim(m, 0, 1, -.06)
        for x in range(a * 16 + 6, b * 16 - 4, 26):       # what is left of its parapet
            t = 13 if (x // 26) % 3 else 6; p = R.box(x, y_of(2) - t, x + 7, y_of(2)); R.masonry(p, .22, 5, 7, x, .02, .08, .04); R.rim(p, 1, 0, .16); R.rim(p, 0, -1, .16)
    dead_tree(1545, 1, 36, 21, -.1)
    wall(1700, 1916, 1, 118, 41, [(1738, 16, 96, 34), (1800, 26, 74, 56), (1866, 16, 96, 34)], ends=(16, 50))     # the watchtower
    dead_tree(1985, 2, 42, 8, -.05)
    y = y_of(0)                                            # an arch over the hollow
    m = broken(2036, 2204, y - 78, 10, 9, 6, (0, 30)) & ~round_arch(2084, 66, y - 62, y) & ~round_arch(2162, 60, y - 58, y) & (YY < y)
    R.masonry(m, .17, 6, 10, 9, .035, .07, .03, .6); R.rim(m, 1, 0, .14); R.rim(m, 0, -1, .15); R.rim(m, 0, 1, .06); R.add(m, np.clip(1 - (y - YY) / 34, 0, 1) * .13)
    dead_tree(2300, 2, 44, 2, .08); dead_tree(2375, 2, 30, 44, -.1)
    for i, (x, t) in enumerate([(2470, 48), (2512, 28), (2610, 50), (2652, 36)]): column(x, 1, t, 50 + i, i in (0, 2))
    y = y_of(2)                                            # the castle: a wall, two towers and the gate
    tower(R, 2752, 40, y - 116, 61, .17, 'crenel', 6, 10, 1, .1, 3, y); tower(R, 2972, 46, y - 126, 64, .17, 'crenel', 6, 10, 1, .1, 3, y)
    m = R.box(2772, y - 76, 2950, y)
    for x in range(2774, 2950, 12): m |= R.box(x, y - 83, x + 7, y - 76)
    R.masonry(m, .18, 6, 11, 62, .035, .07, .03, .6); R.rim(m, 0, -1, .16); R.add(m, np.clip(1 - (y - YY) / 34, 0, 1) * .1)
    f = round_arch(2860, 58, y - 62, y); R.masonry(f, .26, 6, 7, 63, .03, .09, .04, .9); R.put(q := round_arch(2860, 46, y - 56, y), .03)
    R.put(q & ((XX % 8 < 1) | ((YY % 9) < 1)) & (YY < y - 28), .2)      # a raised portcullis
    for x in (2806, 2914):                                 # torn banners
        b = R.box(x - 7, y - 70, x + 8, y - 26 + 0) & (YY < y - 30 - 6 * abs(np.sin(XX * .9)))
        R.put(b, .27); R.add(b, .05 * np.sin(XX * .8)); R.put(b & (abs(np.hypot(XX - x, YY - y + 54) - 4) < 1), .5)

    # 3. the stone he walks on: a pale worn slab, blocks under it, black deep inside
    P = Layer(STONE, .45)
    P.masonry(solid, .33, 8, 13, 3, .05)
    depth, k = np.zeros((H, WW)), solid.copy()
    for _ in range(26):
        k = k & shift(k, 1, 0, True) & shift(k, -1, 0, True) & shift(k, 0, 1, True) & shift(k, 0, -1, True); depth += k
    P.v[solid] *= (1 - .93 * depth / 26)[solid]
    edge = solid & ~shift(solid, 0, 1, True)
    slab = edge | shift(edge, 0, 1) | shift(edge, 0, 2) | shift(edge, 0, 3)
    P.v[slab] = P.v[slab] * .35 + .46; P.v[edge] = .74
    r = np.random.default_rng(4)
    for x in range(WW):                                    # joints in the slab
        if r.random() < .1:
            for y in np.where(edge[:, x])[0]: P.v[y:y + 4, x] = .12
    under = shift(edge, 0, 4) & solid; P.v[under] *= .45
    P.rim(solid, -1, 0, .1); P.rim(solid, 1, 0, .16)
    for a, b in BRIDGE: P.rim(solid & (XX >= a * 16) & (XX < b * 16), 0, 1, .12)
    r, where = np.random.default_rng(9), noise(6, 40, 200, 2)[0]      # moss hanging from some edges
    for y, x in zip(*np.where(edge)):
        if where[x] > .6 and r.random() < .35:
            for i in range(1, int(r.integers(3, 12))):         # never on the edge, which shows where the stone ends
                if solid[min(y + i, H - 1), x]: P.v[min(y + i, H - 1), x] = .5 - i * .022
    tufts(P, solid, 7, .2, .4, 5, .45)
    for x, h, tall in [(30, 0, 13), (46, 0, 16), (176, 0, 15), (192, 0, 11), (210, 0, 14), (322, 0, 14), (396, 1, 13), (420, 1, 10), (482, 2, 15), (522, 2, 12), (584, 0, 11),
                       (1134, 2, 13), (1530, 1, 14), (1562, 1, 11), (1578, 1, 15), (1924, 2, 12), (1950, 2, 15), (2246, 2, 14), (2330, 2, 11), (2346, 2, 15), (2480, 1, 10), (2712, 2, 12)]:
        y = y_of(h); m = lancet(x, 9 if tall > 11 else 7, y - tall, y - 1)  # gravestones
        P.put(m, .3); P.rim(m, 1, 0, .4); P.rim(m, 0, -1, .3); P.v[y - tall + 5, x - 2:x + 2] = .1; P.v[y - tall + 7, x - 2:x + 2] = .1
    return stack(D, R, P)


def platform():
    """The blocks that he can jump through from below: 30 px wide, the top is where he stands."""
    canvas(32, 16)
    P = Layer(STONE, .45)
    m = P.box(1, 0, 31, 9) | P.box(4, 9, 14, 12) | P.box(18, 9, 27, 11) | P.box(7, 12, 11, 14)
    P.masonry(m, .36, 5, 9, 4, .05); P.v[m & (pix.YY < 3)] = .46; P.v[m & (pix.YY == 0)] = .8; P.v[m & (pix.YY == 3)] = .12
    P.rim(m, 1, 0, .2); P.rim(m, 0, 1, -.1)
    return stack(P)


if __name__ == '__main__':
    OUT.mkdir(parents=True, exist_ok=True)
    write_tiles()
    for name, im in {**background(), 'ground': ground(), 'platform': platform()}.items(): im.save(OUT / f'{name}.png')
