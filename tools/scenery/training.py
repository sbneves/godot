"""The levels where he learns and practises: the tutorial, under the moonlight of level 1, the combat sandbox, a hall of
the cathedral of level 2, and the movement sandbox, a street of the village of level 3. They use the backgrounds of
those levels; this makes their terrain and the picture of it, like moonlight.py does for level 1.
    python3 tools/scenery/training.py
Writes the ground tiles of levels/tutorial.tscn and levels/sandbox_*.tscn (collision only, invisible),
assets/scenery/training/*.png and the picture of the gate. The tutorial's distances are calculated (see CLAUDE.md):
don't move its ground without running its tests. In the maps: tiles, and the rows of the tiles (0 = the first
ground of the level, negative = up)."""
import sys
sys.dont_write_bytecode = True
from pathlib import Path
import pix
from pix import *
from stage import *
import moonlight, cathedral, village

GAME = Path(__file__).resolve().parents[2] / 'brackleys-beginner-tutorial'
OUT = GAME / 'assets/scenery/training'


def up(*ground):
    """From (from tile, to tile, row) to what the Stage wants, a height."""
    return [(a, b, 2 - row) for a, b, row in ground]


TUTORIAL = Stage(GAME / 'levels/tutorial.tscn', up(
    (-12, 0, -30), (0, 24, 0), (24, 32, -2), (32, 44, -4),                # walking, quick wind
    (44, 48, -9), (48, 51, -7), (51, 61, -9), (61, 65, -7), (65, 97, -9), # charged wind, the two ditches, aiming
    (97, 128, 1), (128, 141, -9), (141, 153, -30)), [], 6, -480, [        # the pit and the goal
    (55, 57, -30, -12), (69, 71, -30, -12), (71, 72, -12, -11),           # over the gates, and the enemies' ledges
    (84, 85, -13, -12), (85, 87, -30, -12),
    (101, 108, -9, -8), (116, 120, -9, -8), (104, 129, -30, -14)], -3)    # the long jumps, under a low ceiling
COMBAT = Stage(GAME / 'levels/sandbox_combat.tscn', up((-4, 0, -16), (0, 32, 0), (32, 36, -16)), [], 7, -208, [(0, 32, -16, -12)], -1)
SHELVES = [(1, 5, -7), (13, 19, -7), (27, 31, -7), (8, 14, -5), (18, 24, -5), (3, 9, -3), (13, 19, -3), (23, 29, -3)]      # the Bridges of the level: from tile, to tile, row
MOVEMENT = Stage(GAME / 'levels/sandbox_movement.tscn', up((-20, -16, -32), (-16, 72, 0), (72, 75, -1), (75, 236, 0), (236, 240, -32)), [], 7, -288, [
    (-12, -10, -14, -2), (-7, -5, -14, -2),               # the two walls to climb between with the wind
    (14, 17, -2, -1), (18, 21, -2, -1), (23, 26, -2, -1), (29, 32, -2, -1), (36, 39, -2, -1), (44, 47, -2, -1), (53, 56, -2, -1), (63, 66, -2, -1),
    (78, 81, -2, -1), (84, 87, -3, -2), (90, 93, -4, -3), (100, 103, -2, -1), (105, 108, -4, -3), (110, 112, -6, -5), (114, 116, -8, -7), (118, 121, -10, -9),
    (125, 128, -10, -9), (133, 136, -8, -7), (142, 145, -6, -5), (152, 155, -2, -1), (160, 161, -2, -1), (163, 164, -2, -1), (167, 168, -3, -2), (171, 172, -4, -3),
    (174, 175, -3, -2), (178, 179, -2, -1), (184, 189, -3, -2), (191, 196, -3, -2), (197, 202, -4, -3), (221, 227, -7, -6), (230, 233, -4, -3)], -17)
LAMPS = [(90, 1), (670, 1), (1096, -1), (1670, 1), (2070, 1), (2510, -1), (2900, 1), (3250, 1), (3750, -1), (-24, -1)]      # of the movement sandbox: x of the post, side; the Lamp nodes light the characters


class Ruins(Layer):
    """What stands behind the path, not solid. x is the one of the level; y, the row where it stands."""

    def __init__(s, stage, ramp, light, base, warm=None):
        super().__init__(ramp, .5, warm)
        s.stage, s.light, s.base = stage, light, base

    def x(s, x): return x - s.stage.left * 16
    def y(s, row): return row * 16 - s.stage.top

    def shine(s, m, y):
        s.rim(m, s.light, 0, .14); s.rim(m, 0, -1, .15); s.add(m, np.clip(1 - (y - pix.YY) / 34, 0, 1) * .1)

    def wall(s, a, b, row, top, seed, windows=(), ends=(10, 14)):
        """windows: (middle, width, how high it begins, height)."""
        a, b, y = s.x(a), s.x(b), s.y(row)
        m = broken(a, b, y - top, 14, seed, 6, ends) & (pix.YY < y)
        windows = [(s.x(cx), w, y - h, y - h + tall) for cx, w, h, tall in windows]
        for w in windows: m &= ~lancet(*w)
        s.masonry(m, s.base, 6, 11, seed, .035, .07, .03, .6)
        for cx, w, t, e in windows:
            s.masonry(lancet(cx, w + 6, t - 4, e + 3) & ~lancet(cx, w, t, e) & m, s.base + .07, 5, 5, seed, .02, .08, .04, .9)
        s.shine(m, y)

    def column(s, x, row, tall, seed, whole=False):
        x, y = s.x(x), s.y(row)
        m = s.box(x - 5, y - tall, x + 5, y) if whole else broken(x - 5, x + 5, y - tall, 7, seed, 3, (5, 0)) & (pix.YY < y)
        s.masonry(m, s.base + .03, 9, 10, seed, .02, .09, .04, 1)
        for dx in (-3, 0, 3): s.add(m & (pix.XX == x + dx), -.05)
        for q in [s.box(x - 8, y - 5, x + 8, y)] + ([s.box(x - 8, y - tall, x + 8, y - tall + 5)] if whole else []):
            s.masonry(q, s.base + .05, 5, 18, seed, .02, .08, .05, 1); m |= q
        s.shine(m, y)

    def pier(s, a, b, row, foot):
        """What holds a ledge up."""
        m = s.box(s.x(a), s.y(row), s.x(b), s.y(foot))
        s.masonry(m, s.base + .02, 8, 12, a, .03, .08, .03); s.rim(m, s.light, 0, .12)
        s.add(m, -np.clip((pix.YY - s.y(row)) / 160, 0, 1) * .08); s.add(m & (pix.YY < s.y(row) + 5), -.1)

    def dead_tree(s, x, row, size, seed, lean=0.): tree(s, s.x(x), s.y(row) + 1, size, seed, .1, lean, 6, (s.light, .22))

    def gatehouse(s, a, b, row, gate, seed):
        """The tower that a gate belongs to: gate is where its middle is."""
        y, x = s.y(row), s.x(gate)
        m = s.box(s.x(a), 0, s.x(b), y); s.masonry(m, s.base, 7, 12, seed, .035, .07, .03, .6)
        s.masonry(round_arch(x, 40, y - 62, y), s.base + .1, 6, 7, seed, .03, .09, .04, .9); s.put(round_arch(x, 28, y - 55, y), .03)
        for k in range(1, 5):
            for side in (a + 13, b - 13): s.put(lancet(s.x(side), 6, y - 70 - 78 * k, y - 54 - 78 * k), .04)
        s.shine(m, y)

    def banner(s, x, y, w, tall):
        """y: of the picture, where it hangs from."""
        x = s.x(x); m = s.box(x - w // 2, y, x + w // 2, y + tall) & (pix.YY < y + tall - 7 * abs(np.sin(pix.XX * .7)))
        s.put(m, s.base + .1); s.add(m, .06 * np.sin(pix.XX * .8)); s.put(m & (abs(np.hypot(pix.XX - x, pix.YY - y - tall * .4) - w * .25) < 1), s.base + .32); s.rim(m, 0, -1, .2)


def graves(P, stage, spots):
    for x, row, tall in spots:
        x, y = x - stage.left * 16, row * 16 - stage.top
        m = lancet(x, 9 if tall > 11 else 7, y - tall, y - 1)
        P.put(m, .3); P.rim(m, 1, 0, .4); P.rim(m, 0, -1, .3); P.v[y - tall + 5, x - 2:x + 2] = .1; P.v[y - tall + 7, x - 2:x + 2] = .1


def stone(stage, ramp):
    P = stage.stone(stage.solid(), ramp)
    P.rim(stage.solid(), 0, 1, .1)                         # the underside of what hangs
    return P


def tutorial():
    """The way to the graveyard of level 1: an old road that climbs through the gatehouses of a wall."""
    S = TUTORIAL; canvas((144 - S.left) * 16, S.bottom * 16 - S.top)
    R = Ruins(S, moonlight.AIR, 1, .17)
    y = R.y(0)                                             # the door he came through, shut
    q = round_arch(R.x(30), 40, y - 62, y) & (pix.XX >= R.x(0)); R.masonry(q, .27, 6, 7, 3, .03, .09, .04, .9)
    q = round_arch(R.x(30), 30, y - 55, y) & (pix.XX >= R.x(0)); R.put(q, .13); R.add(q & (pix.XX % 6 == 0), -.07)
    for h in (12, 38): R.put(q & (abs(pix.YY - y + h) < 1.5), .3)
    R.wall(46, 170, 0, 84, 7, [(112, 20, 62, 44)], (0, 40)); R.dead_tree(226, 0, 44, 3, .1); R.column(290, 0, 50, 4, True); R.column(330, 0, 28, 5)
    R.dead_tree(410, -2, 34, 11, -.1); R.column(484, -2, 40, 6)
    R.wall(536, 700, -4, 104, 12, [(580, 22, 78, 56), (640, 22, 78, 56)], (46, 0))
    R.wall(708, 764, -9, 46, 14, ends=(6, 20))
    R.wall(778, 850, -7, 78, 16, [(812, 16, 60, 34)], (30, 0)); R.gatehouse(850, 926, -9, 888, 21); R.dead_tree(950, -9, 34, 17, .08)
    R.wall(980, 1040, -7, 60, 18, ends=(24, 10)); R.gatehouse(1074, 1150, -9, 1112, 22)
    R.column(1186, -9, 46, 30, True); R.wall(1204, 1300, -9, 70, 24, [(1250, 24, 56, 40)], (26, 26)); R.column(1316, -9, 30, 31)
    R.gatehouse(1330, 1406, -9, 1368, 23); R.dead_tree(1450, -9, 42, 5, -.06); R.column(1500, -9, 34, 32); R.column(1536, -9, 48, 33)
    for a, b in ((1640, 1660), (1690, 1710), (1866, 1886), (1892, 1912)): R.pier(a, b, -9, 1)       # under the long jumps
    for x in (1674, 1716, 1872, 1908): R.column(x, -9, 80, x, True)      # they hold up what is left of the vault
    R.wall(1740, 1850, 1, 74, 26, [(1794, 20, 56, 38)], (20, 30)); R.wall(1930, 2040, 1, 60, 27, [(1986, 18, 46, 32)], (30, 10))
    y = R.y(-9)                                            # the gate of the graveyard
    R.dead_tree(2084, -9, 40, 8, -.08)
    for x in range(2060, 2250, 6):
        if 2146 <= x < 2210: continue
        X = R.x(x); p = R.box(X, y - 19, X + 1, y) | R.box(X - 1, y - 18, X + 2, y - 17) | R.box(X - 3, y - 14, X + 4, y - 13) | R.box(X - 3, y - 4, X + 4, y - 3)
        R.put(p, .16); R.rim(p, 0, -1, .1)
    for x in (2150, 2202):
        X = R.x(x); p = R.box(X - 5, y - 44, X + 6, y); R.masonry(p, .22, 6, 11, x, .03, .08, .04); R.put(R.box(X - 7, y - 47, X + 8, y - 44), .3); R.rim(p, 1, 0, .16)
    iron = (abs(np.hypot(pix.XX - R.x(2176), (pix.YY - y + 46) * 1.2) - 25) < 1.2) & (pix.YY < y - 45); R.put(iron, .28)
    P = stone(S, moonlight.STONE)
    graves(P, S, [(204, 0, 12), (252, 0, 14), (440, -2, 13), (932, -9, 12), (1424, -9, 14), (1476, -9, 11), (2116, -9, 13), (2234, -9, 15)])
    return stack(R), stack(P)                              # apart, because the gates are between them


def combat():
    """A hall of the cathedral, walled up. The shelves hang from its vault."""
    S = COMBAT; canvas((33 - S.left) * 16, S.bottom * 16 - S.top)
    R = Ruins(S, cathedral.WALL, 1, .22)
    top = R.y(-12)
    for x in (8, 176, 336, 504): R.column(x, 0, 192, x, True)
    for x in (92, 256, 420): R.banner(x, top, 24, 58)
    for x in (52, 126, 226, 286, 386, 460):                # candles
        X, y = R.x(x), R.y(0); m = R.box(X, y - 24, X + 1, y) | R.box(X - 5, y - 24, X + 6, y - 23) | R.box(X - 3, y - 1, X + 4, y)
        R.put(m, .44)
        for dx, t in ((-5, 4), (0, 6), (5, 3)): R.put(R.box(X + dx, y - 24 - t, X + dx + 1, y - 24), .74)
    P = stone(S, cathedral.STONE)
    solid = S.solid(); cathedral.ivy(P, solid, 9, .26, 20, 14, True)
    C = Layer(cathedral.STONE, .45)
    for a, b, row in SHELVES:
        x0, x1, y = R.x(a * 16), R.x(b * 16), R.y(row) + 8
        for x in (x0 + 6, x1 - 7):                         # its chains, up to the next shelf or the vault
            above = [R.y(r) + 16 for A, B, r in SHELVES if r < row and A * 16 <= x + S.left * 16 < B * 16]
            chain = R.box(x, max(above, default=top), x + 1, y); C.put(chain & (pix.YY % 4 < 3), .4); C.put((shift(chain, 1, 0) | shift(chain, -1, 0)) & (pix.YY % 4 == 1), .3)
        m = R.box(x0, y, x1, y + 6); C.masonry(m, .36, 6, 13, a, .04, .1); C.v[m & (pix.YY < y + 3)] = .5; C.v[m & (pix.YY == y)] = .82; C.v[m & (pix.YY == y + 3)] = .14
        for x in (x0 + 4, x1 - 9): C.put(R.box(x, y, x + 5, y + 8), .3); C.put(R.box(x, y, x + 5, y + 1), .82)
    return stack(R, C, P)


def movement():
    """An empty street of the village: roofs, lamps and stones that float."""
    S = MOVEMENT; canvas((237 - S.left) * 16, S.bottom * 16 - S.top)
    R = Ruins(S, village.NIGHT, -1, .22, village.EMBER)
    lit, y = np.zeros((pix.H, pix.WW), bool), R.y(0)
    r = np.random.default_rng(8)
    for i, x in enumerate(range(170, 3700, 236)):          # houses, trees and fences, one after the other
        x += int(r.integers(-24, 25))
        lit |= village.house(R, R.x(x), int(r.integers(66, 86)), int(r.integers(48, 66)), int(r.integers(26, 34)), 7 + i, .2, r.uniform(-.06, .06), y, i % 3 == 0)
        if i % 2: R.dead_tree(x + 118, 0, int(r.integers(36, 46)), 30 + i, r.uniform(-.12, .12))
        for q in range(x + 62, x + (100 if i % 2 else 160), 8):
            if r.random() < .2: continue
            X, t = R.x(q), int(r.integers(12, 19)); R.put(R.box(X, y - t, X + 3, y), .17); R.put(R.box(X, y - t, X + 3, y - t + 1), .32); R.put(R.box(X, y - 10, X + 9, y - 8), .22)
    R.dead_tree(-226, 0, 44, 29, .08)
    P = Layer(village.STONE, .45, village.STONE_WARM)
    Q = stone(S, village.STONE); P.v, P.a = Q.v, Q.a
    F = Layer(village.FLAMES, 1)
    for x, side in LAMPS:
        X = R.x(x); village.lamp_post(R, F, X, y, side)
        for L, power in ((R, .62), (P, .75)): L.lamp(X + side * village.FLAME[0], y - village.FLAME[1], 72, power)
    ys, xs = np.where(lit)
    for x, y in {(int(x) // 24 * 24 + 12, int(y) // 24 * 24 + 12) for x, y in zip(xs, ys)}: R.lamp(x, y, 24, .28)
    return stack(R, village.panes(lit), P, F)


def gate():
    """An iron portcullis, 3 tiles tall. Pale, because it has to be seen that the way is shut."""
    canvas(16, 48)
    G = Layer('05090c 14272d 28494f 5b8481 9dbdad dcebcf', .2)
    for x in (1, 5, 9, 13):
        G.put(G.box(x, 0, x + 2, 46), .62); G.put(G.box(x + 1, 0, x + 2, 46), .3); G.put(G.box(x, 46, x + 1, 48), .8)
    for y in (3, 15, 27, 39):
        G.put(G.box(0, y, 16, y + 3), .42); G.put(G.box(0, y, 16, y + 1), .72)
        for x in (1, 5, 9, 13): G.put(G.box(x, y, x + 1, y + 1), 1)
    return stack(G)


if __name__ == '__main__':
    OUT.mkdir(parents=True, exist_ok=True)
    for stage in (TUTORIAL, COMBAT, MOVEMENT): stage.write_tiles()
    ruins, road = tutorial()
    for name, im in {'tutorial_ruins': ruins, 'tutorial': road, 'combat': combat(), 'movement': movement(), 'gate': gate()}.items(): im.save(OUT / f'{name}.png')
