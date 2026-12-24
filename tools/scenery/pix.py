"""Little pixel art engine for the scenery. A Layer holds light values (0..1) and a colour ramp turns
them into pixels at the end. 1 px = 1 game px. Call canvas() before drawing: every layer has its size.
Python with numpy and Pillow."""
import math
import numpy as np
from PIL import Image, ImageDraw

H = WW = 0
YY = XX = None
B = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16 + 1 / 32


def canvas(width, height):
    global H, WW, YY, XX
    H, WW = height, width
    YY, XX = np.mgrid[0:H, 0:WW]


def bayer():
    return np.tile(B, (H // 4 + 1, WW // 4 + 1))[:H, :WW]


hexs = lambda s: np.array([[int(c[i:i + 2], 16) for i in (0, 2, 4)] for c in s.split()], np.uint8)


def shift(m, dx, dy, fill=False):
    o = np.full_like(m, fill)
    h, w = m.shape
    o[max(dy, 0):h + min(dy, 0), max(dx, 0):w + min(dx, 0)] = m[max(-dy, 0):h + min(-dy, 0), max(-dx, 0):w + min(-dx, 0)]
    return o


def noise(seed, sx, sy, octaves=3):
    """Smooth noise, 0..1, that loops sideways."""
    r, out, amp = np.random.default_rng(seed), np.zeros((H, WW)), 1.0
    for _ in range(octaves):
        gw, gh = max(round(WW / sx), 1), int(H / sy) + 3
        g = r.random((gh, gw))
        x, y = XX * gw / WW, YY / sy
        i, j = x.astype(int), y.astype(int)
        fx, fy = x - i, y - j
        fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
        out += amp * ((g[j, i] * (1 - fx) + g[j, (i + 1) % gw] * fx) * (1 - fy) + (g[j + 1, i] * (1 - fx) + g[j + 1, (i + 1) % gw] * fx) * fy)
        amp, sx, sy = amp / 2, max(sx / 2, 1), max(sy / 2, 1)
    out -= out.min()
    return out / out.max()


class Layer:
    def __init__(s, ramp, dither=.55, warm=None):
        """warm: the ramp of what a lamp lights up, see lamp()."""
        s.warm, s.glow = warm and hexs(warm), None
        s.v, s.a = np.zeros((H, WW)), np.zeros((H, WW), bool)
        s.ramp, s.dither = hexs(ramp), dither

    def image(s):
        n = len(s.ramp)
        i = np.clip(np.floor(s.v * (n - 1) + (bayer() - .5) * s.dither + .5), 0, n - 1).astype(int)
        colours = s.ramp[i]
        if s.glow is not None:
            n = len(s.warm)
            i = np.clip(np.floor(s.v * (n - 1) + (bayer() - .5) * s.dither + .5), 0, n - 1).astype(int)
            colours = np.where((s.glow * 2.2 > bayer())[..., None], s.warm[i], colours)
        return Image.fromarray(np.dstack([colours, s.a * 255]).astype(np.uint8), 'RGBA')

    def lamp(s, x, y, reach, strength):
        """A lamp that shines on what is already drawn: it shows the texture, it doesn't wash it out."""
        g = np.clip(1 - np.hypot(XX - x, (YY - y) * 1.1) / reach, 0, 1) ** 1.5 * strength
        s.v = np.where(g > 0, np.maximum(s.v, np.minimum(s.v + g * (.28 + 1.5 * s.v), .74 + .12 * s.v)), s.v)
        s.glow = g if s.glow is None else np.maximum(s.glow, g)

    def poly(s, pts):
        im = Image.new('1', (WW, H)); ImageDraw.Draw(im).polygon([tuple(p) for p in pts], fill=1)
        return np.array(im)

    def box(s, x0, y0, x1, y1):
        return (XX >= x0) & (XX < x1) & (YY >= y0) & (YY < y1)

    def disc(s, x, y, r, ry=None):
        return ((XX - x) / r) ** 2 + ((YY - y) / (ry or r)) ** 2 <= 1

    def put(s, m, v):
        s.v[m] = v[m] if isinstance(v, np.ndarray) else v
        s.a |= m

    def cut(s, m): s.a &= ~m
    def add(s, m, d): s.v[m] += d[m] if isinstance(d, np.ndarray) else d

    def line(s, x0, y0, x1, y1, v, w=1):
        im = Image.new('1', (WW, H)); ImageDraw.Draw(im).line([(x0, y0), (x1, y1)], fill=1, width=w)
        s.put(np.array(im), v)

    def masonry(s, m, base, bh, bw, seed, var=.1, mortar=.14, light=.06, keep=.8):
        """Courses of stones of different lengths; some joints are worn away."""
        r = np.random.default_rng(seed)
        ys, xs = np.where(m)
        if not len(ys): return
        v = np.full((H, WW), float(base))
        X0, X1 = xs.min(), xs.max() + 1
        for k, y in enumerate(range(ys.min() // bh * bh, ys.max() + 1, bh)):
            x = X0 - int(r.integers(0, bw))
            while x < X1:
                w = int(r.integers(max(3, int(bw * .65)), int(bw * 1.4) + 1))
                a, b, c, d = max(x, 0), min(max(x + w, 0), WW), max(y, 0), min(y + bh, H)
                if b > a and d > c:
                    v[c:d, a:b] = base + r.normal(0, var)
                    if r.random() < keep:
                        v[d - 1, a:b] -= mortar; v[c:d, b - 1] -= mortar
                        v[c, a:b - 1] += light
                    if r.random() < .16 and w > 5 and bh > 5:      # a crack
                        cx, cy = r.integers(a, b), c
                        while cy < d:
                            v[cy, min(max(cx, 0), WW - 1)] -= mortar; cy += 1; cx += r.integers(-1, 2)
                x += w
        s.put(m, v)

    def rim(s, m, dx, dy, d):
        """Edges of m that face the light, which is towards (dx, dy)."""
        s.add(m & ~shift(m, -dx, -dy, True), d)


def broken(x0, x1, top, amp, seed, step=5, drop=None):
    """A wall whose top crumbled away in steps. drop: extra height lost at each end (left, right)."""
    r = np.random.default_rng(seed)
    m, x, y = np.zeros((H, WW), bool), x0, float(r.uniform(0, amp))
    while x < x1:
        w = int(r.integers(2, step + 1))
        y = min(max(y + r.normal(0, amp / 2.5), 0), amp)
        u = (x - x0) / max(x1 - x0, 1)
        e = 0 if not drop else drop[0] * max(0, 1 - u * 2.2) ** 1.4 + drop[1] * max(0, u * 2.2 - 1.2) ** 1.4
        m[max(int(top + y + e), 0):, max(x, 0):max(min(x + w, x1), 0)] = True
        x += w
    return m


def lancet(cx, w, top, bottom):
    """A pointed window: two arcs over a rectangle."""
    r = w * 1.05
    spring = top + math.sqrt(max(r * r - (r - w / 2) ** 2, 0))
    arc = ((XX - (cx + r - w / 2)) ** 2 + (YY - spring) ** 2 <= r * r) & ((XX - (cx - r + w / 2)) ** 2 + (YY - spring) ** 2 <= r * r) & (YY <= spring)
    return (arc | (abs(XX - cx) <= w / 2) & (YY > spring)) & (YY <= bottom)


def round_arch(cx, w, top, bottom):
    s = top + w / 2
    return (((XX - cx) ** 2 + (YY - s) ** 2 <= w * w / 4) & (YY <= s) | (abs(XX - cx) <= w / 2) & (YY > s)) & (YY <= bottom)


def tree(L, x, y, size, seed, v, lean=0., w=5, light=(1, .2)):
    """A dead tree: crooked branches that fork and thin out."""
    r = np.random.default_rng(seed)
    im = Image.new('1', (WW, H)); d = ImageDraw.Draw(im)

    def grow(x, y, a, length, w, depth):
        n = max(int(length / 4), 2)
        for i in range(n):
            a += r.normal(0, .2)
            X, Y = x + math.cos(a) * length / n, y + math.sin(a) * length / n
            d.line([(x, y), (X, Y)], fill=1, width=max(int(round(w * (1 - .3 * i / n))), 1))
            x, y = X, Y
            if depth and i and r.random() < .33:
                grow(x, y, a + r.choice([-1, 1]) * r.uniform(.6, 1.2), length * .45, w * .4, depth - 1)
        if depth:
            f = r.uniform(.35, .6)
            grow(x, y, a - f, length * r.uniform(.6, .8), w * .62, depth - 1)
            grow(x, y, a + f * 1.1, length * r.uniform(.55, .75), w * .55, depth - 1)
    grow(x, y, -math.pi / 2 + lean, size, w, 4)
    for k in (-1, 1):
        d.polygon([(x - k * 1, y - 5), (x + k * (w * .5 + 3), y + 1), (x - k, y + 1)], fill=1)
    m = np.array(im)
    L.put(m, v)
    L.rim(m, light[0], 0, light[1])
    return m


def tufts(L, solid, seed, v, density=.3, tall=4, tip=.12):
    """Blades of dry grass on every top edge."""
    r = np.random.default_rng(seed)
    top = solid & ~shift(solid, 0, 1, True)
    for y, x in zip(*np.where(top)):
        if r.random() < density:
            h = int(r.integers(1, tall + 1)); lean = r.choice([-1, 0, 1])
            for i in range(1, h + 1):
                X = x + (lean if i > h * .6 else 0)
                if 0 <= X < WW and y - i >= 0:
                    L.a[y - i, X] = True; L.v[y - i, X] = v + tip * i / h


def fog(ramp, y, height, seed, strength=1., below=1.):
    """Banks of mist as a see-through (dithered) layer."""
    L = Layer(ramp, 0)
    n = noise(seed, 90, 9)
    d = np.clip(1 - np.where(YY < y, (y - YY) / height, (YY - y) / (height * below)), 0, 1)
    k = d * (.45 + .9 * n) * strength
    L.a = k > bayer() * .9 + .1
    L.v = np.clip(k * 1.1 - .25, 0, 1)
    return L


def stack(*layers):
    """The layers, back to front, in one picture."""
    out = Image.new('RGBA', (WW, H))
    for L in layers: out.alpha_composite(L if isinstance(L, Image.Image) else L.image())
    return out
