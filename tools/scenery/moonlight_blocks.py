"""The blocks of the first biome of the roguelite, "Luar": the graveyard and the castle of level 1.
    python3 tools/scenery/moonlight_blocks.py
Writes assets/scenery/moonlight/blocks/*.png and run/blocks_moonlight.gd. To change a block, change it here and run it."""
import sys
sys.dont_write_bytecode = True
from pathlib import Path
import pix
from pix import *
from stage import tower
from blocks import Block, TOP, write

GAME = Path(__file__).resolve().parents[2] / 'brackleys-beginner-tutorial'
OUT, SCRIPT = GAME / 'assets/scenery/moonlight/blocks', GAME / 'run/blocks_moonlight.gd'
AIR = '071017 0b1a22 11262f 1a363e 28494f 3c6264 5b8481 86aba0 b9d2bd e6efd6'
STONE = '030608 05090c 081015 0d1a20 14272d 21403f 3f6a66 7fa89b c6dcc4'
SPIKES = '030608 0b1a22 1a363e 3c6264 86aba0 e6efd6'


class Ruins:
    """What stands behind the path, not solid: paler towards its feet, where the mist is. Tiles and heights."""

    def __init__(s, block):
        s.R, s.P, s.y_of = Layer(AIR), None, block.stage.y_of
        s.graves = []

    def finish(s, m, y, mist=.13, reach=34):
        s.R.rim(m, 1, 0, .14); s.R.rim(m, 0, -1, .15)
        s.R.add(m, np.clip(1 - (y - pix.YY) / reach, 0, 1) * mist)

    def wall(s, a, b, h, tall, seed, windows=(), ends=(10, 14), arches=()):
        """windows: x, width, up to, height. arches: x, width, height: holes down to the ground. px over the ground."""
        y = s.y_of(h); m = broken(int(a * 16), int(b * 16), y - tall, 12, seed, 6, ends) & (pix.YY < y)
        for cx, w, up, height in windows: m &= ~lancet(cx * 16, w, y - up, y - up + height)
        for cx, w, up in arches: m &= ~round_arch(cx * 16, w, y - up, y)
        s.R.masonry(m, .17, 6, 11, seed, .035, .07, .03, .6)
        for cx, w, up, height in windows:
            f = lancet(cx * 16, w + 6, y - up - 4, y - up + height + 3) & m
            s.R.masonry(f, .24, 5, 5, seed, .02, .08, .04, .9)
        s.finish(m, y)

    def column(s, x, h, tall, seed, whole=False):
        x = int(x * 16); y = s.y_of(h); R = s.R
        m = R.box(x - 5, y - tall, x + 5, y) if whole else broken(x - 5, x + 5, y - tall, 7, seed, 3, (5, 0)) & (pix.YY < y)
        R.masonry(m, .2, 9, 10, seed, .02, .09, .04, 1)
        for q in [R.box(x - 8, y - 5, x + 8, y)] + ([R.box(x - 8, y - tall - 4, x + 8, y - tall)] if whole else []):
            R.masonry(q, .22, 5, 18, seed, .02, .08, .05, 1); m |= q
        s.finish(m, y, .1, 24)

    def tree(s, x, h, size, seed, lean=0.): tree(s.R, int(x * 16), s.y_of(h) + 1, size, seed, .1, lean, 6, (1, .24))

    def fence(s, a, b, h, gaps=42):
        y = s.y_of(h)
        for x in range(int(a * 16) + 4, int(b * 16) - 4, 6):
            if x % gaps < 6: continue
            p = s.R.box(x, y - 19, x + 1, y) | s.R.box(x - 1, y - 18, x + 2, y - 17) | s.R.box(x - 3, y - 14, x + 4, y - 13) | s.R.box(x - 3, y - 4, x + 4, y - 3)
            s.R.put(p, .16); s.R.rim(p, 0, -1, .1)

    def tomb(s, x, h, w=44, seed=5):
        """A small mausoleum."""
        x = int(x * 16); y = s.y_of(h); R = s.R; k = w // 2
        m = R.box(x - k, y - 38, x + k, y) | R.poly([(x - k - 6, y - 38), (x, y - 56), (x + k + 6, y - 38)]) | R.box(x - 1, y - 64, x + 1, y - 54) | R.box(x - 4, y - 61, x + 4, y - 59)
        R.masonry(m, .19, 6, 12, seed, .03, .08, .04, .8); R.put(round_arch(x, 16, y - 26, y), .04)
        for c in (x - k + 4, x + k - 9): R.put(R.box(c, y - 36, c + 5, y), .25); R.rim(R.box(c, y - 36, c + 5, y), 1, 0, .12)
        s.finish(m, y, .08, 26)

    def pit(s, a, b, high, low, seed):
        """The far side of a hole, or the back of a room under the stone: rough, darker towards the floor."""
        R = s.R; m = R.box(int(a * 16), s.y_of(high) + 3, int(b * 16), s.y_of(low)); R.masonry(m, .13, 7, 12, seed, .03, .05, .02, .5)
        R.add(m, -np.clip((pix.YY - s.y_of(high)) / (s.y_of(low) - s.y_of(high)), 0, 1) * .05); R.rim(m, 0, -1, .1)

    def pillars(s, a, b, h, low, seed):
        """What holds a slab whose underside is at the height h."""
        R = s.R; y = s.y_of(low)
        for cx in (int(a * 16) + 12, int(b * 16) - 12):
            m = R.box(cx - 8, s.y_of(h), cx + 8, y); R.masonry(m, .2, 7, 11, seed + cx, .03, .08, .03); R.rim(m, 1, 0, .12); R.rim(m, -1, 0, .05)
            R.add(m, np.clip(1 - (y - pix.YY) / 26, 0, 1) * .07)
        m = R.box(int(a * 16) + 20, s.y_of(h), int(b * 16) - 20, s.y_of(h) + 24) & ~round_arch(int((a + b) * 8), int((b - a) * 16) - 46, s.y_of(h) + 6, pix.H)
        R.masonry(m, .17, 5, 8, seed, .03, .08, .03); R.rim(m, 0, 1, -.06)

    def parapet(s, a, b, h):
        for x in range(int(a * 16) + 6, int(b * 16) - 8, 26):
            t = 13 if (x // 26) % 3 else 6; p = s.R.box(x, s.y_of(h) - t, x + 7, s.y_of(h))
            s.R.masonry(p, .22, 5, 7, x, .02, .08, .04); s.R.rim(p, 1, 0, .16); s.R.rim(p, 0, -1, .16)

    def posts(s, a, b, h, low):
        """Under ledges that are jumped through."""
        for x in range(int(a * 16) + 6, int(b * 16), 57):
            m = s.R.box(x, s.y_of(h) + 8, x + 5, s.y_of(low)); s.R.masonry(m, .3, 9, 6, x, .02, .08, .04); s.R.rim(m, 1, 0, .16)
            s.R.put(s.R.box(x - 3, s.y_of(h) + 8, x + 8, s.y_of(h) + 11), .34)

    def banner(s, x, h, up=40):
        x = int(x * 16); y = s.y_of(h) - up + 40
        b = s.R.box(x - 6, y - 40, x + 7, y) & (pix.YY < y - 10 - 6 * abs(np.sin(pix.XX * .9))); s.R.put(b, .27); s.R.add(b, .05 * np.sin(pix.XX * .8))

    def stones(s, *where):
        """Gravestones: tile, height, px tall."""
        s.graves += where

    def paint_graves(s, P):
        for x, h, tall in s.graves:
            x = int(x * 16); y = s.y_of(h); m = lancet(x, 9 if tall > 11 else 7, y - tall, y - 1)
            P.put(m, .3); P.rim(m, 1, 0, .4); P.rim(m, 0, -1, .3); P.v[y - tall + 5, x - 2:x + 2] = .1; P.v[y - tall + 7, x - 2:x + 2] = .1


# --- what is behind each block
def start(r):
    r.wall(6, 13.5, 0, 96, 3, [(9.2, 16, 70, 30)], (0, 40)); r.stones((14.5, 0, 12))


def doors(r):
    r.wall(1.5, 20, 0, 118, 62, [(5.2, 14, 96, 30), (18.4, 12, 92, 26)], (26, 0)); r.banner(6.9, 0, 66); r.banner(18.4, 0, 66)


def degraus(r):
    r.fence(0, 6, 0); r.stones((3.2, 0, 14), (8, 2, 11), (11, 2, 14), (19, 4, 13), (25, 3, 15)); r.tomb(15, 4); r.tree(22.6, 3, 42, 11, .12)


def baixada(r):
    r.stones((2.4, 0, 12), (8.6, -3, 13), (15.8, -3, 10)); r.tree(12.2, -3, 46, 3, .1); r.fence(18, 24, -1); r.column(6.3, -3, 40, 31)


def capela(r):
    r.wall(4, 22, 0, 176, 7, [(8.4, 20, 150, 58), (12.4, 22, 152, 52), (15.8, 22, 152, 52), (12.6, 18, 50, 30), (16.4, 18, 50, 30)], (0, 0)); r.banner(18.9, 5, 60); r.banner(18.9, 0, 50)
    r.posts(6.1, 9.8, 4, 0); r.parapet(6, 22, 12); r.stones((2, 0, 12), (26, 5, 14)); r.tree(24.6, 5, 38, 17, .05)


def ponte(r):
    r.pillars(8, 15, -1, -3, 1); r.pillars(19, 25, -1, -3, 2); r.parapet(8, 15, 0); r.parapet(19, 25, 0); r.column(2.6, 0, 40, 31); r.tree(34, -2, 36, 21, -.1); r.stones((29.4, -3, 10), (17, -3, 9))


def torre(r):
    r.wall(9, 31, 0, 206, 41, [(13.6, 14, 46, 30), (21.5, 14, 100, 30), (13.2, 16, 162, 40), (18.6, 18, 172, 42), (26.6, 18, 172, 42)], (0, 0)); r.banner(16.6, 0); r.banner(22.7, 8, 50)
    r.parapet(11, 31, 13); r.wall(33, 42, 6, 82, 43, [(35.6, 14, 52, 32), (39.4, 14, 52, 32)], (0, 0)); r.parapet(33, 42, 12); r.tree(44.2, 6, 46, 8, -.05); r.stones((3, 0, 13), (45, 6, 11))


def plataforma(r):
    r.wall(9, 25, 0, 100, 23, [(11.6, 16, 78, 34), (15.4, 16, 78, 34), (21.6, 18, 66, 40)], (0, 0)); r.parapet(9, 25, 7); r.pit(27, 30, 0, -2, 71); r.fence(30, 38, 0); r.stones((2, 0, 12), (4.4, 0, 15), (32.3, 0, 13), (35.2, 0, 16))


def tres(r):
    r.wall(8, 11, 1, 126, 9, (), (0, 0)); r.pit(5, 21, 0, -9, 74); r.column(12.6, -9, 60, 33, True); r.column(8, -9, 60, 35, True); r.banner(14, -4, 44); r.parapet(11, 21, 1); r.stones((2.4, 0, 12), (24.6, -8, 14))


def fosso(r):
    r.pit(9, 12, -2, -4, 72); r.pit(18, 20, -2, -4, 73); r.column(13.2, -2, 44, 50, True); r.column(16.7, -2, 26, 51); r.wall(1, 8, 0, 74, 52, [(4.5, 16, 56, 28)]); r.tree(24, 0, 40, 5, .1)


def atalho(r):
    for a in (8, 16, 24): r.pit(a, a + 3, 0, -2, a)
    r.pillars(11, 16, 5, 0, 4); r.pillars(19, 24, 5, 0, 5); r.posts(1, 6.5, 4, 0); r.posts(1, 6.5, 2, 0); r.parapet(7, 27, 6); r.stones((30.6, 0, 13))


def poco(r):
    r.pit(8, 22, 0, -5, 71); r.pit(14, 17, -5, -7, 76); r.tree(4, 0, 44, 19, .1); r.stones((2, 0, 11), (24.4, 0, 14), (26.4, 0, 11)); r.column(19, 0, 30, 33); r.column(16, 0, 44, 34, True)


def muro(r):
    r.wall(13.5, 24, 0, 106, 15, [(16.6, 20, 78, 40), (20.4, 16, 78, 34)], (0, 0)); r.fence(0, 6, 0); r.stones((9, 2, 12), (11, 2, 15), (26.2, 0, 14)); r.parapet(20, 24, 7); r.tree(26.4, 0, 34, 19, .1)


def costas(r):
    r.pillars(1, 7, 6, 0, 7); r.parapet(1, 7, 7); r.tomb(16, 4, 44, 9); r.stones((10.4, 2, 13), (21.2, 2, 11), (23.8, 2, 15))


def barranco(r):
    r.pit(7, 20, 1, -6, 16); r.column(10.6, -6, 60, 33, True); r.column(16, -6, 60, 34, True); r.parapet(9, 20, 1); r.tree(3, 0, 42, 11, .12); r.stones((5.6, 0, 13), (23.6, -4, 12)); r.fence(20, 27, -4)


def aqueduto(r):
    for a in (11, 20, 29): r.pillars(a, a + 5, 3, -1, a); r.parapet(a, a + 5, 4)
    r.stones((6.6, 2, 12), (18, 1, 11), (27.4, 1, 14), (37, 0, 13)); r.tree(17.8, 1, 34, 21, -.1)


def jazigo(r):
    r.pit(6, 20, 1, -3, 77); r.column(7.5, 2, 30, 35); r.column(18.6, 2, 42, 36, True); r.tree(2.6, 0, 40, 8, -.05); r.stones((23, 0, 15), (25, 0, 11))


def patio(r):
    y = r.y_of(0); tower(r.R, 11 * 16, 46, y - 126, 61, .17, 'crenel', 6, 10, 1, .1, 3, y); tower(r.R, 37 * 16, 46, y - 116, 64, .17, 'crenel', 6, 10, 1, .1, 3, y)
    r.wall(12.5, 35.5, 0, 88, 62, [(18, 14, 66, 30), (30, 14, 66, 30)], (0, 0), [(24, 58, 62)]); r.banner(15.4, 0, 60); r.banner(32.6, 0, 60); r.posts(12, 17.5, 2, 0); r.posts(30, 35.5, 2, 0); r.posts(21, 26.5, 4, 0)


BLOCKS = {
    # --- where every room begins and ends: nothing in them but him, the prize and the doors
    'start': Block('', [(0, 6, 14), (6, 16, 0)], start, spawn=[8.5, 0]),
    'doors': Block('', [(0, 20, 0), (20, 26, 14)], doors, prize=[3.4, 0], doors=[[8.6, 0], [12.2, 0], [15.8, 0]]),
    # --- the blocks that are drawn, 15: three rooms of five
    'degraus': Block('Degraus do cemitério', [(0, 6, 0), (6, 12, 2), (12, 20, 4), (20, 27, 3)], degraus,
        coins=[(17, 4)],
        foes=[('b', 10.8, 2, 0), ('w', 16, 4, 0), ('b', 25, 3, 0), ('m', 17, 4, 1), ('t', 18.5, 4, 1), ('t', 22.5, 3, 2), ('s', 15, 4, 2),
              ('w', 24, 3, 3), ('s', 9.5, 2, 3)]),
    'baixada': Block('Baixada', [(0, 5, 0), (5, 18, -3), (18, 24, -1)], baixada,
        coins=[(9, -3)],
        foes=[('s', 11, -3, 0), ('b', 21, -1, 0), ('w', 14, -3, 0), ('t', 12.5, -3, 1), ('b', 16, -3, 1), ('w', 10, -3, 2), ('m', 15, -3, 2),
              ('b', 22.3, -1, 3), ('s', 13.5, -3, 3)],
        ambush=[[('s', 10, -3, 0), ('t', 15, -3, 0), ('w', 13, -3, 0), ('b', 20, -1, 0), ('m', 12, -3, 1), ('s', 16.5, -3, 2), ('w', 8, -3, 3)],
            [('m', 9, -3, 0), ('b', 20, -1, 0), ('w', 12, -3, 0), ('t', 16, -3, 1), ('b', 6.5, -3, 1), ('m', 14, -3, 2), ('w', 17, -3, 3)]]),
    'capela': Block('Capela', [(0, 20, 0), (20, 28, 5)], capela,
        slabs=[(4, 6, 12, 9), (6, 22, 12, 2), (10, 20, 5, 1)], ledges=[(6.1, 2, 2), (6.1, 4, 2)], extra=[(15, 0), (18.6, 0)],
        foes=[('b', 16.5, 0, 0), ('m', 14.5, 5, 0), ('b', 18.5, 5, 0), ('t', 14, 0, 1), ('w', 13, 5, 1), ('m', 18, 0, 2), ('s', 16.5, 5, 2),
              ('t', 11.5, 0, 3), ('w', 25, 5, 3)],
        ambush=[[('m', 14, 5, 0), ('t', 13, 0, 0), ('b', 18, 5, 0), ('m', 17, 0, 0), ('w', 12, 5, 1), ('b', 18.6, 0, 2), ('s', 16, 5, 3)],
            [('b', 18.6, 0, 0), ('t', 11, 0, 0), ('w', 15, 5, 0), ('m', 17, 5, 1), ('t', 15, 0, 1), ('b', 13, 5, 2), ('w', 9, 0, 3)]]),
    'ponte': Block('Ponte quebrada', [(0, 5, 0), (5, 31, -3), (31, 37, -2)], ponte,
        slabs=[(8, 15, 0, 1), (19, 25, 0, 1)], extra=[(11.5, -3), (22, -3)],
        foes=[('b', 22, 0, 0), ('t', 17, -3, 0), ('w', 29, -3, 0), ('b', 34, -2, 1), ('m', 12, -3, 1), ('t', 23, -3, 2), ('w', 14, 0, 2),
              ('b', 12, -3, 3), ('m', 28, -3, 3)]),
    'torre': Block('Torre de vigia', [(0, 20, 0), (20, 24, 2), (24, 31, 8), (31, 46, 6)], torre,
        slabs=[(9, 11, 13, 10), (11, 31, 13, 1), (11, 18, 4, 1), (11, 15, 6, 2), (17, 24, 8, 1), (33, 42, 12, 2)], coins=[(27, 8)], late=True,
        foes=[('b', 16.5, 0, 0), ('s', 13, 6, 0), ('b', 28, 8, 0), ('t', 38, 6, 1), ('b', 42, 6, 1), ('w', 27, 8, 2), ('m', 14, 0, 2),
              ('b', 36, 6, 3), ('m', 22, 8, 3)]),
    'plataforma': Block('Galeria e cova', [(0, 8, 0), (8, 18, 2), (18, 27, 0), (27, 30, -2), (30, 38, 0)], plataforma,
        slabs=[(9, 25, 7, 2)], extra=[(27.8, -2), (29.2, -2)],
        foes=[('m', 14, 2, 0), ('t', 23, 0, 0), ('b', 34, 0, 0), ('w', 32, 0, 1), ('s', 16, 2, 1), ('t', 25, 0, 2), ('b', 36, 0, 2),
              ('b', 28.5, -2, 3), ('m', 33, 0, 3)]),
    'tres': Block('Porão de três andares', [(0, 5, 0), (5, 21, -9), (21, 27, -8)], tres,
        slabs=[(8, 11, 9, 10), (11, 21, 1, 2), (5, 17, -4, 1)], coins=[(18.5, -9)],
        foes=[('m', 14, -4, 0), ('b', 10, -9, 0), ('b', 24, -8, 0), ('t', 16, -9, 1), ('w', 19, -9, 1), ('b', 15.5, -4, 2), ('m', 12, -9, 2),
              ('t', 12, -4, 3), ('w', 23, -8, 3)],
        ambush=[[('m', 13, -4, 0), ('b', 15.5, -4, 0), ('b', 10, -9, 0), ('t', 14, -9, 0), ('s', 11, -4, 1), ('w', 19, -9, 2), ('m', 17, -9, 3)],
            [('t', 12, -4, 0), ('b', 8, -9, 0), ('w', 23, -8, 0), ('m', 14, -9, 1), ('b', 16, -4, 1), ('b', 24, -8, 2), ('t', 18, -9, 3)]]),
    'fosso': Block('Fosso do castelo', [(0, 9, 0), (9, 12, -4), (12, 18, -2), (18, 20, -4), (20, 27, 0)], fosso,
        coins=[(15, -2)],
        foes=[('b', 25, 0, 0), ('w', 16, -2, 0), ('s', 15, -2, 0), ('t', 16.5, -2, 1), ('b', 22.5, 0, 1), ('w', 22, 0, 2), ('m', 24, 0, 2),
              ('b', 10.5, -4, 3), ('w', 12.5, -2, 3)]),
    'atalho': Block('Atalho dos espinhos', [(0, 8, 0), (8, 11, -2), (11, 16, 0), (16, 19, -2), (19, 24, 0), (24, 27, -2), (27, 33, 0)], atalho,
        slabs=[(7, 27, 6, 1)], ledges=[(1, 2, 3), (1, 4, 3)], thorns=[(8, 3, -2), (16, 3, -2), (24, 3, -2)], extra=[(13.5, 0), (21.5, 0)],
        foes=[('b', 23, 6, 0), ('b', 14, 0, 0), ('b', 30, 0, 0), ('w', 17, 6, 1), ('t', 21.5, 0, 1), ('m', 20, 6, 2), ('t', 13.5, 0, 2),
              ('w', 29, 0, 3), ('b', 15, 6, 3)]),
    'poco': Block('Poço seco', [(0, 8, 0), (8, 14, -5), (14, 17, -7), (17, 22, -5), (22, 29, 0)], poco,
        slabs=[(12, 22, 0, 1)], thorns=[(14, 3, -7)], extra=[(18, -5)], treasure=(19.6, -5), late=True,
        foes=[('b', 11, -5, 0), ('w', 17, 0, 0), ('m', 24, 0, 0), ('t', 20, -5, 1), ('b', 27, 0, 1), ('w', 24.5, 0, 2), ('b', 19, 0, 2),
              ('t', 12.5, -5, 3), ('m', 21, 0, 3)]),
    'muro': Block('Muro tombado', [(0, 6, 0), (6, 13, 2), (13, 22, 1), (22, 28, 0)], muro,
        slabs=[(14, 24, 7, 2), (22, 24, 5, 2)], extra=[(14.8, 7)], treasure=(17, 7),
        foes=[('b', 15, 1, 0), ('m', 19, 1, 0), ('b', 25, 0, 0), ('w', 10, 2, 1), ('t', 17, 1, 1), ('s', 20.5, 1, 2), ('w', 25, 0, 2),
              ('b', 17.5, 7, 3), ('t', 24.5, 0, 3)],
        ambush=[[('m', 17, 1, 0), ('t', 20, 1, 0), ('b', 24.5, 0, 0), ('w', 10, 2, 0), ('s', 15, 1, 1), ('b', 9, 2, 2), ('m', 21, 1, 3)],
            [('b', 10, 2, 0), ('t', 16, 1, 0), ('w', 24.5, 0, 0), ('m', 19, 1, 1), ('b', 23.5, 0, 1), ('t', 21, 1, 2), ('w', 11, 2, 3)]]),
    'costas': Block('Costas da entrada', [(0, 8, 0), (8, 13, 2), (13, 19, 4), (19, 26, 2)], costas,
        slabs=[(1, 7, 7, 1)], extra=[(5.6, 7)], treasure=(2.8, 7),
        foes=[('w', 16, 4, 0), ('b', 23, 2, 0), ('t', 11, 2, 0), ('m', 16.5, 4, 1), ('b', 14.3, 4, 1), ('t', 22, 2, 2), ('w', 21, 2, 2),
              ('b', 17.5, 4, 3), ('w', 9, 2, 3)]),
    'barranco': Block('Barranco', [(0, 7, 0), (7, 20, -6), (20, 27, -4)], barranco,
        slabs=[(9, 20, 1, 3)], extra=[(13, 1), (18.5, 1)],
        foes=[('m', 14, -6, 0), ('b', 18.5, -6, 0), ('b', 16, 1, 0), ('w', 13, 1, 1), ('t', 17, -6, 1), ('b', 23, -4, 2), ('s', 12.5, -6, 2),
              ('w', 22, -4, 3), ('m', 18, 1, 3)],
        ambush=[[('m', 13, -6, 0), ('t', 17, -6, 0), ('b', 23, -4, 0), ('b', 14, 1, 0), ('s', 11.5, -6, 1), ('w', 18, 1, 2), ('m', 15.5, -6, 3)],
            [('t', 11, -6, 0), ('b', 18.5, -6, 0), ('w', 22, -4, 0), ('m', 15, -6, 1), ('w', 13, 1, 1), ('b', 23.5, -4, 2), ('t', 13, -6, 3)]]),
    'aqueduto': Block('Aqueduto', [(0, 4, 0), (4, 9, 2), (9, 16, -1), (16, 20, 1), (20, 25, -1), (25, 29, 1), (29, 34, -1), (34, 40, 0)], aqueduto,
        slabs=[(11, 16, 4, 1), (20, 25, 4, 1), (29, 34, 4, 1)], extra=[(13.5, 4)], treasure=(32, 4),
        foes=[('b', 22.5, 4, 0), ('t', 13, -1, 0), ('w', 27, 1, 0), ('b', 36.5, 0, 1), ('t', 22, -1, 1), ('w', 18, 1, 2), ('m', 31, -1, 2),
              ('b', 30.5, 4, 3), ('b', 14, 4, 3)]),
    'jazigo': Block('Jazigo sem porta', [(0, 6, 0), (6, 20, -3), (20, 27, 0)], jazigo,
        slabs=[(6, 11, 2, 2), (15, 20, 2, 2)], extra=[(7.8, -3)], treasure=(18.4, -3), late=True,
        foes=[('b', 9, -3, 0), ('b', 18, 2, 0), ('m', 24, 0, 0), ('t', 16.5, -3, 1), ('w', 23, 0, 1), ('b', 25.5, 0, 2), ('m', 12, -3, 2),
              ('w', 9, 2, 3), ('t', 18, -3, 3)]),
    # --- the end of the biome, on its own: the waves are here only until there is a boss
    'patio': Block('Pátio do castelo', [(0, 6, 14), (6, 42, 0), (42, 48, 14)], patio, ledges=[(12, 2, 3), (30, 2, 3), (21, 4, 3)], spawn=[8.5, 0], goal=[24, 0],
        waves=[[('s', 22, 0), ('b', 32, 0), ('m', 28, 0), ('w', 36, 0), ('s', 38, 0)],
            [('m', 18, 0), ('b', 38, 0), ('t', 26, 0), ('b', 12, 0), ('s', 33, 0), ('w', 24, 0)],
            [('t', 16, 0), ('t', 32, 0), ('b', 24, 0), ('m', 37, 0), ('w', 12, 0), ('s', 28, 0)],
            [('w', 18, 0), ('w', 32, 0), ('b', 11, 0), ('b', 38, 0), ('m', 24, 0), ('t', 28, 0)],
            [('m', 14, 0), ('b', 19, 0), ('t', 23, 0), ('w', 28, 0), ('b', 39, 0), ('m', 35, 0), ('w', 12, 0)]]),
}


def picture(block):
    r = Ruins(block)
    block.paint(r)
    P = block.stage.stone(block.stage.solid(), STONE)
    r.paint_graves(P)
    layers = [r.R, P]
    if block.thorns:
        T = Layer(SPIKES, .3); block.stage.thorns(T, block.thorns); layers.append(T)
    return stack(*layers)


if __name__ == '__main__':
    write(BLOCKS, SCRIPT, 'moonlight_blocks.py', OUT, picture)
