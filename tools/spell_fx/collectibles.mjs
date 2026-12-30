// What he collects and the chests that hide it (objects/): aether, soul embers and runes. Made for this
// game with pixelfx's drawing tools. Every effect is a function of its age, so the loops close.
// The cells and origins are in render.mjs (COLLECTIBLES) and in objects/collectible.gd, objects/chest.gd.

const TAU = Math.PI * 2;
export const AETHER = "#2a1650 #5a2fa8 #9a62f0 #cfa8ff #f3e6ff #ffffff";
export const SOUL = "#24380f #5c7f2a #a5c85a #dcf0a0 #faffdc #ffffff";
export const RUNE = "#6a3a08 #c8841c #ffd060 #fff2b8";
const STONE = "#0c0b12 #23222e #3a3a4a #595a6c #7f8294";
const WOOD = "#110a10 #24131a #3a1f1f #552d24 #73402c";
const LOOP = 0.8; // 24 frames, played at half speed

const effect = (duration, draw) => ({
  duration,
  create(fx, row) {
    let t = 0;
    const ramp = (s) => s.split(" ").map(fx.hex);
    return { update(dt) { t += dt; }, draw(p) { draw(p, Math.min(Math.floor(t * 30) / (duration * 30), 1), fx, ramp, row); } };
  },
});

const wisp = (p, u, x, y, k, C, turn = 0) => {
  const sway = (v) => Math.sin(v * 4 + turn + u * TAU) * 2.2 * v * k;
  for (let v = 0; v < 1; v += 0.04) p.circle(x + sway(v), y - 10 * v * k, 2.6 * k * (1 - v) + 0.4, C[v < 0.5 ? 2 : 1]);
};

/** A drop of light whose tail curls up. row: 0 small, 1 big (with two more tails and a ring). */
export const aether = effect(LOOP, (p, u, fx, ramp, big) => {
  const C = ramp(AETHER), k = big ? 1.5 : 1, beat = 0.5 + 0.5 * Math.sin(u * TAU);
  p.glow(0, 0, big ? 17 : 12, C[2], 0.45 + 0.15 * beat);
  if (big) { wisp(p, u, -3.5, -1, 1, C, 2); wisp(p, u, 3.5, -1, 1, C, 4); }
  wisp(p, u, 0, 0, k, C);
  p.circle(0, 0, 4 * k, C[2]); p.circle(0, 0, 3.2 * k, C[3]); p.circle(-0.4, -0.4, (1.9 + 0.4 * beat) * k, C[5]);
  if (big) for (let i = 0; i < 26; i++) {
    const a = i / 26 * TAU, z = Math.sin(a);
    if ((i + Math.floor(u * 26)) % 13 < 5 && (z > 0 || Math.abs(Math.cos(a)) > 0.7)) p.px(Math.cos(a) * 10, z * 3.2, C[z > 0 ? 4 : 2]);
  }
  for (let i = 0; i < (big ? 9 : 5); i++) { // specks drawn into it
    const q = fx.rng(3 + big, i), v = (u + q.range(0, 1)) % 1, a = q.range(0, TAU) + v * 2, r = (big ? 15 : 11) * (1 - v) + 2;
    if (v > 0.1) p.px(Math.cos(a) * r, Math.sin(a) * r * 0.8 - 1, C[v > 0.6 ? 4 : 2]);
  }
});

/** What the aether leaves on its way to him. */
export const aetherMote = effect(0.3, (p, u, fx, ramp) => {
  const C = ramp(AETHER);
  p.circle(0, -2 * u, 2.4 * (1 - u) + 0.3, C[u < 0.3 ? 3 : u < 0.65 ? 2 : 1]);
});

/** It goes into him. row: 0 small, 1 big. */
export const aetherTake = effect(0.4, (p, u, fx, ramp, big) => {
  const C = ramp(AETHER), R = big ? 14 : 10, e = 1 - (1 - u) ** 3;
  p.glow(0, 0, R + 3, C[2], 0.8 * (1 - u));
  p.ring(0, 0, 2 + R * e, u < 0.5 ? 1.4 : 0.8, C[u < 0.35 ? 5 : u < 0.65 ? 3 : 1], 1 - u * 0.5);
  if (u < 0.35) p.circle(0, 0, (big ? 6 : 4) * (1 - u / 0.35), C[5]);
  for (let i = 0; i < (big ? 10 : 6); i++) {
    const q = fx.rng(11, i), a = (i + q.range(0, 0.8)) / (big ? 10 : 6) * TAU, r = R * e * q.range(0.6, 1.1);
    if (u < q.range(0.6, 1)) p.px(Math.cos(a) * r, Math.sin(a) * r - 4 * u, C[u < 0.5 ? 4 : 2]);
  }
});

/** A flame of the soul over an ember. The origin is the bottom of the flame. row: 0 small, 1 big. */
export const ember = effect(LOOP, (p, u, fx, ramp, big) => {
  const C = ramp(SOUL), H = [C[5], C[4], C[4], C[3], C[3], C[2], C[1], C[0], C[0]], k = big ? 1.45 : 1;
  const N = fx.fire.noiseFor(LOOP), t = u * LOOP, n = (rate, seed, off = 0) => N(t, rate, seed, off);
  p.glow(0, -5 * k, big ? 18 : 13, C[2], 0.4 + 0.1 * n(4, 90));
  const tongues = big ? [[-4, 0, 9, 2.6], [4, 0, 10, 2.6], [0, 0, 18, 4.4]] : [[0, 0, 12, 3.3]];
  const L = [[1, 1, 7], [0.85, 0.9, 6], [0.68, 0.78, 5], [0.48, 0.58, 3], [0.28, 0.36, 0]];
  for (const l of L) tongues.forEach(([x, y, h, w], i) => {
    fx.fire.flameTongue(p, x, y - 2, h * (0.92 + 0.14 * n(5, 40 + i)), w, 2.4 * Math.sin((u + i / 3) * TAU), n, 7 + i * 9, H, [l], 0.25, 1.5);
    fx.fire.solid(p, x, y - 2, w * 1.1 * l[0], H[l[2]]);
  });
  for (let i = 0; i < (big ? 6 : 4); i++) {
    const q = fx.rng(20 + big, i), v = (u + q.range(0, 1)) % 1;
    p.px(q.range(-5, 5) * k + Math.sin(v * 6 + i) * 1.5, -(8 + 14 * v) * k, C[v < 0.5 ? 3 : v < 0.8 ? 2 : 1]);
  }
});

/** It burns up around him, from his feet (the origin). row: 0 small, 1 big. */
export const emberTake = effect(0.6, (p, u, fx, ramp, big) => {
  const C = ramp(SOUL), up = Math.sin(Math.min(1, u * 1.15) * Math.PI), top = big ? 24 : 16;
  p.glow(0, -10, 16, C[2], 0.6 * up);
  for (let i = 0; i < 9; i++) {
    const x = -10 + i * 2.5, h = (3 + top * Math.sin((i + 0.6) / 9 * Math.PI) * (i % 2 ? 1 : 0.7)) * up;
    for (let v = 0; v < h; v++) p.px(x + Math.sin(v * 0.5 + i * 2 + u * 12), -v - 8 * u * u * 2, C[v > h - 2 ? 1 : v > h * 0.55 ? 2 : v > h * 0.25 ? 3 : 4]);
  }
  for (let i = 0; i < 10; i++) { const q = fx.rng(31, i), v = u * q.range(0.7, 1.2); if (v < 0.95) p.px(q.range(-11, 11), -30 * v - 2, C[v < 0.5 ? 4 : 2]); }
});

// Rows of the runes. The stone and the writing may get other colours when there are kinds of them.
export const GLYPHS = [
  ["#.#.#", "#.#.#", ".###.", "..#..", "..#.."],
  ["..#..", ".#.#.", "#...#", ".#.#.", "#...#"],
  ["#...#", "##.##", "#.#.#", "##.##", "#...#"],
];
const write = (p, x, y, G, color) => G.forEach((r, j) => [...r].forEach((c, k) => { if (c === "#") p.px(x - 2 + k, y - 2 + j, color(j, k)); }));

/** A broken stone in the air, with its writing lit. The origin is its middle. */
export const rune = effect(LOOP, (p, u, fx, ramp, row) => {
  const S = ramp(STONE), C = ramp(RUNE), beat = 0.5 + 0.5 * Math.sin(u * TAU);
  const f = [[-5, -5], [1, -7], [5.6, -3], [4.6, 3.4], [0.6, 6.6], [-5.4, 4.4]].map(([x, y], k) => [x * [1, 0.9, 1.05][row] + ((k * 7 + row * 5) % 3 - 1) * 0.7, y + ((k * 5 + row * 3) % 3 - 1) * 0.6]);
  const grow = (o) => f.map(([x, y]) => { const d = Math.hypot(x, y); return [x * (1 + o / d), y * (1 + o / d)]; });
  p.glow(0, 0, 14, C[1], 0.35 + 0.15 * beat);
  p.poly(grow(1.2), S[0]); p.poly(f, S[3]); p.poly(grow(-1.2).map(([x, y]) => [x + 0.7, y + 0.8]), S[2]);
  p.line(...f[0], ...f[1], S[4]); p.line(...f[3], ...f[4], S[1]);
  write(p, 0, 0, GLYPHS[row], (j, k) => C[(j * 2 + k + Math.floor(u * 12)) % 12 < 3 ? 3 : 2]);
  p.glow(0, 0, 7, C[1], 0.3 * beat);
  for (let i = 0; i < 3; i++) { // splinters that go around it
    const a = (u + i / 3) * TAU / 3 + i * TAU * 2 / 9, x = Math.cos(a + i) * 9.5, y = Math.sin(a + i) * 8;
    if (u < 0.08 || u > 0.92) continue;
    p.px(x, y, S[4]); p.px(x, y + 1, S[1]);
  }
  for (let i = 0; i < 4; i++) { const q = fx.rng(40 + row, i), v = (u + q.range(0, 1)) % 1; p.px(q.range(-6, 6), -7 - 8 * v, C[v < 0.5 ? 2 : 1]); }
});

/** Rings of its writing close on him. */
export const runeTake = effect(0.6, (p, u, fx, ramp) => {
  const C = ramp(RUNE), e = 1 - (1 - u) ** 3, r = 15 - 5 * e;
  p.glow(0, 0, 17, C[1], 0.7 * (1 - u));
  p.ring(0, 0, r, 1, C[u < 0.6 ? 2 : 1], 1 - u * 0.6); p.ring(0, 0, r - 3, 1, C[1], 0.7 * (1 - u));
  for (let i = 0; i < 8; i++) { const a = i * TAU / 8 + e, c = Math.cos(a), s = Math.sin(a); p.line(c * (r - 2), s * (r - 2), c * r, s * r, C[u < 0.5 ? 3 : 1]); }
  if (u < 0.8) GLYPHS.forEach((G, i) => write(p, Math.cos(i * TAU / 3 - 1.57) * 5 * (1 - e), -4 - 14 * u + i * 3 * (1 - u), G, () => C[u < 0.4 ? 3 : 2]));
});

/** The time that he has to stay, going around what he takes. One frame for each step; row: 0 ember, 1 rune. */
export const hold = effect(24 / 30, (p, u, fx, ramp, row) => {
  const C = ramp(row ? RUNE : SOUL), done = Math.floor(u * 24) + 1, R = 13;
  for (let i = 0; i < 24; i++) {
    const a = -TAU / 4 + (i + 0.5) / 24 * TAU, on = i < done, c = Math.cos(a), s = Math.sin(a);
    for (const r of on ? [R - 1, R, R + 0.6] : [R]) p.px(c * r, s * r, on ? C[i === done - 1 ? C.length - 1 : 2] : C[0]);
  }
});

/** The chest opens; the first frame is closed, the last one, without its light, stays. The origin is the middle of its bottom. */
export const chest = effect(16 / 30, (p, u, fx, ramp) => {
  const W = ramp(WOOD), S = ramp(STONE), C = ramp(RUNE), f = Math.round(u * 16), HW = 11, FH = 8;
  const open = f <= 1 ? 0 : Math.min(1, (f - 1) / 5), back = open > 0.5, light = Math.max(0, open * 1.2 - 0.2) * Math.min(1, (15 - f) / 4);
  const settle = f === 1 ? 1 : 0; // it shakes before it opens
  const box = (x0, y0, x1, y1, fn) => { for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) { const c = fn(x, y); if (c) p.px(x, y, c); } };
  const strap = (x) => x === -7 || x === -6 || x === 5 || x === 6;
  if (light) { p.glow(0, -FH - 2, 9 + 7 * light, C[1], 0.55 * light); }
  const lidH = back ? Math.round(3 + 5 * (open - 0.5) * 2) : Math.round(6 * (1 - open * 0.9));
  if (back) { // the inside of the lid, standing behind
    box(-HW, -FH - lidH - 1, HW - 1, -FH, (x, y) => (x === -HW || x === HW - 1 || y === -FH - lidH - 1) ? S[(x < 0 ? 2 : 1)] : W[(y + 40) % 3 === 0 ? 0 : y > -FH - 4 ? 2 : 1]);
    box(-HW - 1, -FH - lidH, -HW - 1, -FH, () => S[0]); box(HW, -FH - lidH, HW, -FH, () => S[0]);
    box(-HW, -FH - lidH - 2, HW - 1, -FH - lidH - 2, () => S[0]);
  } else { // the lid, rounded
    const y0 = -FH - lidH - Math.round(open * 5) - settle;
    box(-HW, y0, HW - 1, -FH - 1 - Math.round(open * 5) - settle, (x, y) => {
      const edge = y === y0 && (x < -HW + 2 || x > HW - 3);
      if (edge) return S[0];
      if (x === -HW || x === HW - 1 || strap(x)) return S[y === y0 ? 4 : x < 0 ? 3 : 2];
      return W[y === y0 ? 4 : y === y0 + 1 ? 4 : y === y0 + 3 ? 1 : 3];
    });
    box(-HW + 2, y0 - 1, HW - 3, y0 - 1, () => S[0]);
    box(-HW - 1, y0 + 1, -HW - 1, -FH - 1, () => S[0]); box(HW, y0 + 1, HW, -FH - 1, () => S[0]);
  }
  // The light that is inside.
  if (open > 0) box(-HW + 1, -FH - 2 - (back ? 0 : Math.round(open * 3)), HW - 2, -FH - 1, (x, y) => light > 0.5 || !back ? C[y === -FH - 1 ? 3 : 2] : light > 0 ? C[y === -FH - 1 ? 2 : 1] : W[0]);
  // The front.
  box(-HW - 1, -FH, HW, 0, (x, y) => {
    if (x === -HW - 1 || x === HW || y === 0) return S[0];
    if (x === -HW || x === HW - 1 || strap(x) || y === -FH) return S[y === -FH ? 4 : (x === -7 || x === 5) && (y === -6 || y === -2) ? 4 : x < 0 ? 3 : 2];
    return W[y === -4 ? 0 : y === -7 || y === -3 ? 3 : (x * 7 + y * 3) % 11 === 0 ? 1 : 2];
  });
  // The lock.
  const drop = open > 0.3 ? 1 : 0;
  box(-2, -FH - 1 + drop, 1, -5 + drop, (x, y) => (y === -6 + drop && x > -2 && x < 1) ? S[0] : C[x === -2 || y === -FH - 1 + drop ? 2 : 1]);
  if (light > 0) for (let i = 0; i < 6; i++) { const q = fx.rng(61, i), v = (u + q.range(0, 1)) % 1; p.px(q.range(-9, 9), -FH - 3 - 12 * v, C[v < 0.5 ? 3 : 1]); }
});

/** The three of them without their light, for the screen, the doors and the shop: 16x16. row: aether, ember, rune. */
export const icon = effect(1 / 30, (p, u, fx, ramp, row) => {
  const C = ramp([AETHER, SOUL, RUNE][row]), S = ramp(STONE);
  if (row === 0) {
    for (const o of [1, 0]) { for (let v = 0; v < 1; v += 0.04) p.circle(Math.sin(v * 5) * 2 * v, 2 - 8.5 * v, 2.8 * (1 - v) + 0.4 + o, o ? C[0] : C[v < 0.5 ? 2 : 1]); p.circle(0, 2.5, 4.2 + o, o ? C[0] : C[2]); }
    p.circle(0, 2.5, 3.2, C[3]); p.circle(-0.5, 2, 1.8, C[5]);
  } else if (row === 1) {
    const N = fx.fire.noiseFor(0), n = (r, s, o = 0) => N(0.4, r, s, o), H = [C[5], C[4], C[4], C[3], C[3], C[2], C[1], C[0], C[0]];
    for (const l of [[1.3, 1.1, 7], [1, 0.95, 6], [0.8, 0.8, 5], [0.55, 0.6, 3], [0.32, 0.4, 0]]) { fx.fire.flameTongue(p, 0, 4, 12, 3.8, 2, n, 7, H, [l], 0.2, 1.2); fx.fire.solid(p, 0, 3.5, 4 * l[0], H[l[2]]); }
  } else {
    const f = [[-6, -5], [1, -7], [6, -3], [5, 4], [1, 7], [-6, 5]];
    p.poly(f.map(([x, y]) => [x * 1.17, y * 1.15]), S[0]); p.poly(f, S[3]); p.poly(f.map(([x, y]) => [x * 0.8 + 0.6, y * 0.8 + 0.7]), S[2]); p.line(-6, -5, 1, -7, S[4]);
    write(p, 0, 0, GLYPHS[0], () => C[2]);
  }
});

/** The light on what is around: white, painted in steps, in the colour that the game gives it. */
export const light = effect(1 / 30, (p, u, fx) => {
  const W = fx.hex("#ffffff"), R = 40;
  for (let y = -R; y < R; y++) for (let x = -R; x < R; x++) {
    const d = Math.hypot(x + 0.5, y + 0.5) / R, k = (1 - d) * 6 + ((x + y) & 1 ? 0.25 : -0.25);
    if (k > 1) p.blend(x, y, W, Math.floor(k) / 6);
  }
});
