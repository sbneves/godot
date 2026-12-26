"""What every scenery has in common: the map of a level, the stone he walks on and the pieces of buildings.
Each scenery (moonlight.py, cathedral.py) has its own map, colours and pictures, and uses this."""
import base64, math, re, struct
import numpy as np
import pix
from pix import *

TILE = (6, 1)                             # any solid tile of world_tiles.tres: it isn't seen


class Stage:
    """The ground of a level. terrain: from tile, to tile, height in tiles; the top of height 0 is y = 32.
    bridge: stretches only 2 tiles thick. bottom: the row where the ground ends. top: y of the top row of the picture.
    blocks: what hangs in the air: from tile, to tile, from row, to row. left: the tile where the picture begins."""

    def __init__(s, level, terrain, bridge, bottom, top, blocks=(), left=0):
        s.level, s.terrain, s.bridge, s.bottom, s.top, s.blocks, s.left = level, terrain, bridge, bottom, top, blocks, left

    def cells(s):
        out = set()
        for a, b, h in s.terrain:
            rows = 2 if (a, b) in s.bridge else 99
            out |= {(x, y) for x in range(a, b) for y in range(2 - h, min(s.bottom, 2 - h + rows))}
        for a, b, c, d in s.blocks: out |= {(x, y) for x in range(a, b) for y in range(c, d)}
        return out

    def y_of(s, h):
        """The row of the picture where the ground of height h begins."""
        return 32 - 16 * h - s.top

    def write_tiles(s):
        data = struct.pack('<H', 0) + b''.join(struct.pack('<hhHHHH', x, y, 0, *TILE, 0) for x, y in sorted(s.cells()))
        text = s.level.read_text()
        new, n = re.subn(r'(\[node name="Ground" type="TileMapLayer".*?tile_map_data = PackedByteArray\(")[^"]*', lambda m: m[1] + base64.b64encode(data).decode(), text, count=1, flags=re.S)
        assert n == 1, 'no Ground layer in the level'
        s.level.write_text(new)

    def solid(s):
        out = np.zeros((pix.H, pix.WW), bool)
        for x, y in s.cells():
            X = (x - s.left) * 16
            if X >= 0: out[max(y * 16 - s.top, 0):max(y * 16 + 16 - s.top, 0), X:X + 16] = True
        return out

    def darkness(s, solid, colour):
        """Hides the bottom of the columns without ground, and what is under the bridges."""
        D = Layer(f'{colour} {colour}', 0)
        D.a = (np.clip((pix.YY - s.y_of(0) + 14) / 30, 0, 1) > bayer()) & ~solid[s.y_of(-1) + 8]
        return D

    def stone(s, solid, ramp):
        """The stone he walks on: a pale worn slab, blocks under it, black deep inside."""
        H, WW, XX = pix.H, pix.WW, pix.XX
        P = Layer(ramp, .45)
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
        for a, b in s.bridge: P.rim(solid & (XX >= a * 16) & (XX < b * 16), 0, 1, .12)
        r, where = np.random.default_rng(9), noise(6, 40, 200, 2)[0]      # moss hanging from some edges
        for y, x in zip(*np.where(edge)):
            if where[x] > .6 and r.random() < .35:
                for i in range(1, int(r.integers(3, 12))):         # never on the edge, which shows where the stone ends
                    if solid[min(y + i, H - 1), x]: P.v[min(y + i, H - 1), x] = .5 - i * .022
        tufts(P, solid, 7, .2, .4, 5, .45)
        return P

    def thorns(s, L, where):
        """Iron spikes in a hedge of brambles, with pale tips: they have to read as danger against the ruins."""
        r = np.random.default_rng(3)
        for a, n, h in where:
            y = s.y_of(h); x0, x1 = a * 16 + 1, (a + n) * 16 - 1
            for x in range(x0, x1): L.put(L.box(x, y - 3 - int(2.5 * abs(math.sin(x * .37))), x + 1, y), .14 + .12 * (x % 5 == 0))
            for k, x in enumerate(range(x0 + 3, x1 - 2, 6)):
                t, lean = 13 - 4 * (k % 2) + int(r.integers(0, 2)), int(r.integers(-1, 2))
                for q in range(t):                             # one row at a time, so that no spike has a ragged edge
                    half = 2 if q < t * .3 else 1 if q < t * .7 else 0
                    X, Y = x + round(lean * q / t), y - 1 - q
                    L.put(L.box(X - half - 1, Y, X + half + 2, Y + 1), .02)
                    L.put(L.box(X - half, Y, X + half + 1, Y + 1), .4)
                    L.put(L.box(X - half, Y, X - half + 1, Y + 1), .66 if q < t - 4 else .95)


def platform(ramp):
    """The blocks that he can jump through from below: 30 px wide, the top is where he stands."""
    canvas(32, 16)
    P = Layer(ramp, .45)
    m = P.box(1, 0, 31, 9) | P.box(4, 9, 14, 12) | P.box(18, 9, 27, 11) | P.box(7, 12, 11, 14)
    P.masonry(m, .36, 5, 9, 4, .05); P.v[m & (pix.YY < 3)] = .46; P.v[m & (pix.YY == 0)] = .8; P.v[m & (pix.YY == 3)] = .12
    P.rim(m, 1, 0, .2); P.rim(m, 0, 1, -.1)
    return stack(P)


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
