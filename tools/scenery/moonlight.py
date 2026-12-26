"""Level 1, "moonlight": makes its terrain and all of its pictures from the map below, so the stone he
sees and the stone he touches are always the same.
    python3 tools/scenery/moonlight.py
Writes the ground tiles of levels/level_01.tscn (collision only, invisible) and assets/scenery/moonlight/*.png.
Everything else in the level (enemies, coins, checkpoints, blocks) is placed by hand in the .tscn."""
import sys
sys.dont_write_bytecode = True
from pathlib import Path
import pix
from pix import *
from stage import *

GAME = Path(__file__).resolve().parents[2] / 'brackleys-beginner-tutorial'
OUT, LEVEL = GAME / 'assets/scenery/moonlight', GAME / 'levels/level_01.tscn'

# --- the map: from tile, to tile, height in tiles. The top of height 0 is y = 32 in the level.
# The level of the simple jump: quick wind is all it takes, and each stretch asks for another kind of jump. Nothing
# narrow to land on, nothing that moves, and every hole has a floor and a way out (there are tests).
TERRAIN = [
    (0, 14, 0), (14, 21, 1), (21, 29, 3), (29, 41, 0), (41, 51, 2),          # graveyard: hops up, and a dip to shoot down into
    (51, 72, 1), (72, 80, 3),                                                # the chapel: over the enemies by the loft, or through them
    (80, 102, -3), (102, 106, -1), (106, 126, 1),                            # the broken bridge, over a dry river with steps out of it
    (126, 130, 3), (130, 137, 9), (137, 146, 6), (146, 154, 1),              # the watchtower: up its floors, right, left and right; down the other side
    (154, 164, 3), (164, 173, 1),                                            # a ledge with someone on it: he waits for the moment to hop up
    (173, 176, -1), (176, 185, 1), (185, 198, 0), (198, 207, 2),             # an open grave to jump over, and the hollow
    (207, 210, -2), (210, 216, 0), (216, 218, -2), (218, 240, 2),            # the moat: down to what is left of the drawbridge, and up again
    (238, 240, 10)]
DECKS = [(83, 90, 3), (94, 100, 1)]       # what stands of the bridge, 2 tiles thick, on pillars; the second ends short of the step out of the river
TILES, BOTTOM = 240, 13                   # width, and the row where the ground ends
TOP = -304                                # y of the top row of the picture in the level


def slab(a, b, top, thick=1): return a, b, 2 - top, 2 - top + thick


BLOCKS = [slab(a, b, h, 2) for a, b, h in DECKS] + [
    slab(115, 117, 14, 10),                                                  # the tower's near wall, over its door
    slab(117, 124, 5), slab(117, 121, 7, 2), slab(123, 130, 9)]              # its floors
LOFT = 864, 1104, 3                       # x from, x to, height: the blocks of the chapel's loft in the level

AIR = '071017 0b1a22 11262f 1a363e 28494f 3c6264 5b8481 86aba0 b9d2bd e6efd6'
STONE = '030608 05090c 081015 0d1a20 14272d 21403f 3f6a66 7fa89b c6dcc4'


STAGE = Stage(LEVEL, TERRAIN, [], BOTTOM, TOP, BLOCKS)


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
    y_of, solid = STAGE.y_of, STAGE.solid()
    # 1. ruins right behind the path, not solid: paler towards their feet, where the mist is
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

    def pit(a, b, high, low, seed):
        """The far side of a hole: rough stone, darker towards the floor."""
        m = R.box(a * 16, y_of(high) + 3, b * 16, y_of(low)); R.masonry(m, .13, 7, 12, seed, .03, .05, .02, .5)
        R.add(m, -np.clip((YY - y_of(high)) / (y_of(low) - y_of(high)), 0, 1) * .05); R.rim(m, 0, -1, .1)

    pit(173, 176, 1, -1, 71); pit(207, 210, 0, -2, 72); pit(216, 218, 0, -2, 73)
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
    m = R.box(258, y - 38, 302, y) | R.poly([(252, y - 38), (280, y - 56), (308, y - 38)]) | R.box(279, y - 64, 281, y - 54) | R.box(276, y - 61, 284, y - 59)
    R.masonry(m, .19, 6, 12, 5, .03, .08, .04, .8); R.put(round_arch(280, 16, y - 26, y), .04)
    for x in (262, 294): R.put(R.box(x, y - 36, x + 5, y), .25); R.rim(R.box(x, y - 36, x + 5, y), 1, 0, .12)
    R.rim(m, 1, 0, .16); R.rim(m, 0, -1, .16); R.add(m, np.clip(1 - (y - YY) / 26, 0, 1) * .08)
    dead_tree(410, 3, 42, 11, .12)
    m = broken(478, 560, y_of(0) - 44, 16, 15, 6, (0, 26)) & (YY < y_of(0)); R.masonry(m, .16, 6, 11, 15, .035, .07, .03, .6)    # a wall by the dip
    R.rim(m, 1, 0, .14); R.rim(m, 0, -1, .15); R.add(m, np.clip(1 - (y_of(0) - YY) / 34, 0, 1) * .12)
    dead_tree(620, 0, 34, 19, .1)
    dead_tree(770, 2, 42, 5, -.1)
    wall(822, 1140, 1, 122, 7, [(884, 22, 100, 46), (944, 22, 100, 46), (1024, 26, 106, 52), (1088, 18, 96, 40)])      # the chapel
    for x in range(LOFT[0] + 6, LOFT[1], 57):              # the posts of its loft, against the wall: it is jumped through
        m = R.box(x, y_of(LOFT[2]) + 8, x + 5, y_of(1)); R.masonry(m, .3, 9, 6, x, .02, .08, .04); R.rim(m, 1, 0, .16)
        R.put(R.box(x - 3, y_of(LOFT[2]) + 8, x + 8, y_of(LOFT[2]) + 11), .34)
    dead_tree(1186, 3, 38, 17, .05)
    column(1244, 3, 40, 31)
    y = y_of(-3)                                           # the bridge's pillars, down to the bed of the river, and its arches
    for a, b, h in DECKS:
        for cx in (a * 16 + 12, b * 16 - 12):
            m = R.box(cx - 9, y_of(h - 2), cx + 9, y); R.masonry(m, .2, 7, 11, cx, .03, .08, .03); R.rim(m, 1, 0, .12); R.rim(m, -1, 0, .05)
            R.add(m, np.clip(1 - (y - YY) / 26, 0, 1) * .07)
        m = R.box(a * 16 + 21, y_of(h - 2), b * 16 - 21, y_of(h - 2) + 26) & ~round_arch((a + b) * 8, (b - a) * 16 - 48, y_of(h - 2) + 6, H)
        R.masonry(m, .17, 5, 8, a, .03, .08, .03); R.rim(m, 0, 1, -.06)
        for x in range(a * 16 + 6, b * 16 - 8, 26):        # what is left of its parapet
            t = 13 if (x // 26) % 3 else 6; p = R.box(x, y_of(h) - t, x + 7, y_of(h)); R.masonry(p, .22, 5, 7, x, .02, .08, .04); R.rim(p, 1, 0, .16); R.rim(p, 0, -1, .16)
    m = broken(1452, 1488, y - 26, 9, 52, 5, (8, 12)) & (YY < y); R.masonry(m, .2, 6, 10, 52, .04, .08, .04); R.rim(m, 1, 0, .14); R.rim(m, 0, -1, .15)      # what fell from it
    dead_tree(1776, 1, 36, 21, -.1)
    wall(1846, 2112, 1, 236, 41, [(1914, 14, 46, 30), (2040, 14, 106, 30), (1934, 14, 158, 32), (2042, 20, 200, 50)], ends=(4, 40))     # the watchtower, seen from inside
    for x, h in ((1990, 1), (1944, 5), (2060, 9)):         # torn banners on its walls
        b = R.box(x - 6, y_of(h) - 40, x + 7, y_of(h)) & (YY < y_of(h) - 10 - 6 * abs(np.sin(XX * .9))); R.put(b, .27); R.add(b, .05 * np.sin(XX * .8))
    for i, (x, t) in enumerate([(2226, 46), (2282, 28)]): column(x, 6, t, 30 + i, i == 0)
    dead_tree(2400, 1, 46, 8, -.05)
    m = broken(2478, 2612, y_of(3) - 66, 12, 23, 6, (30, 10)) & ~round_arch(2546, 70, y_of(3) - 46, y_of(3)) & (YY < y_of(3))      # a lone arch over the ledge
    R.masonry(m, .17, 6, 10, 23, .035, .07, .03, .6); R.rim(m, 1, 0, .14); R.rim(m, 0, -1, .15); R.add(m, np.clip(1 - (y_of(3) - YY) / 34, 0, 1) * .12)
    dead_tree(2716, 1, 38, 2, .08)
    for x in range(2824, 2950, 6):                         # a fence again, past the open grave
        if x % 42 == 0 or 2870 < x < 2890: continue
        y = y_of(1); p = R.box(x, y - 19, x + 1, y) | R.box(x - 1, y - 18, x + 2, y - 17) | R.box(x - 3, y - 14, x + 4, y - 13) | R.box(x - 3, y - 4, x + 4, y - 3)
        R.put(p, .16); R.rim(p, 0, -1, .1)
    y = y_of(0)                                            # an arch over the hollow
    m = broken(2976, 3144, y - 78, 10, 9, 6, (0, 30)) & ~round_arch(3024, 66, y - 62, y) & ~round_arch(3102, 60, y - 58, y) & (YY < y)
    R.masonry(m, .17, 6, 10, 9, .035, .07, .03, .6); R.rim(m, 1, 0, .14); R.rim(m, 0, -1, .15); R.rim(m, 0, 1, .06); R.add(m, np.clip(1 - (y - YY) / 34, 0, 1) * .13)
    dead_tree(3230, 2, 44, 44, -.1)
    for i, (x, t) in enumerate([(3372, 44), (3444, 26)]): column(x, 0, t, 50 + i, i == 0)
    y = y_of(2)                                            # the castle: a wall, two towers and the gate
    tower(R, 3552, 40, y - 116, 61, .17, 'crenel', 6, 10, 1, .1, 3, y); tower(R, 3772, 46, y - 126, 64, .17, 'crenel', 6, 10, 1, .1, 3, y)
    m = R.box(3572, y - 76, 3750, y)
    for x in range(3574, 3750, 12): m |= R.box(x, y - 83, x + 7, y - 76)
    R.masonry(m, .18, 6, 11, 62, .035, .07, .03, .6); R.rim(m, 0, -1, .16); R.add(m, np.clip(1 - (y - YY) / 34, 0, 1) * .1)
    f = round_arch(3660, 58, y - 62, y); R.masonry(f, .26, 6, 7, 63, .03, .09, .04, .9); R.put(q := round_arch(3660, 46, y - 56, y), .03)
    R.put(q & ((XX % 8 < 1) | ((YY % 9) < 1)) & (YY < y - 28), .2)      # a raised portcullis
    for x in (3606, 3714):                                 # torn banners
        b = R.box(x - 7, y - 70, x + 8, y - 26 + 0) & (YY < y - 30 - 6 * abs(np.sin(XX * .9)))
        R.put(b, .27); R.add(b, .05 * np.sin(XX * .8)); R.put(b & (abs(np.hypot(XX - x, YY - y + 54) - 4) < 1), .5)

    # 2. the stone he walks on: a pale worn slab, blocks under it, black deep inside
    P = STAGE.stone(solid, STONE)
    for x, h, tall in [(30, 0, 13), (46, 0, 16), (176, 0, 15), (192, 0, 11), (210, 0, 14), (360, 3, 14), (376, 3, 11), (440, 3, 15), (586, 0, 13), (640, 0, 10),
                       (672, 2, 12), (800, 2, 15), (1166, 3, 11), (1712, 1, 14), (1812, 1, 11), (2316, 6, 12), (2352, 1, 14), (2440, 1, 11), (2640, 1, 12), (2656, 1, 15),
                       (2756, 1, 16), (2836, 1, 13), (2880, 1, 16), (2940, 1, 11), (3186, 2, 14), (3290, 2, 12), (3512, 2, 12)]:
        y = y_of(h); m = lancet(x, 9 if tall > 11 else 7, y - tall, y - 1)  # gravestones
        P.put(m, .3); P.rim(m, 1, 0, .4); P.rim(m, 0, -1, .3); P.v[y - tall + 5, x - 2:x + 2] = .1; P.v[y - tall + 7, x - 2:x + 2] = .1
    return stack(R, P)


if __name__ == '__main__':
    OUT.mkdir(parents=True, exist_ok=True)
    STAGE.write_tiles()
    for name, im in {**background(), 'ground': ground(), 'platform': platform(STONE)}.items(): im.save(OUT / f'{name}.png')
