// The effects on the hero's hands, drawn with pixelfx (https://github.com/patch-gg/pixelfx, MIT):
//   node tools/hero/hero_fx.mjs <pixelfx folder> <output folder>
// bake.py puts them together into the sheets that the game uses; see there.
// hand_<element>.png: 24 columns (15 fps, 1.6 s loop), 2 rows (behind the hand, in front of it), 32x32 cells, hand at (16,18).
// charge_<element>.png: 12 columns (15 fps, 0.8 s loop), 6 rows (charge 0, 0.2 ... 1), 40x40 cells, middle (20,20).
// swap_<element>.png: 6 columns (30 fps), 24x24 cells, middle (12,12): a hand changes to that element.
// cast_<element>.png: 7 columns (30 fps), 2 rows (quick, charged), 48x48 cells, hand at (16,24), pointing right.
// grip.png: 12 columns (15 fps, 0.8 s loop), 3 rows (sliding ... braking), 40x40 cells, hand at (12,26), wall on its left.
// fade_<element>.png: 10 columns (15 fps), 32x32 cells, hand at (16,22): a hand goes out.
import { writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { pathToFileURL } from "node:url";
const root = resolve(process.argv[2]), out = process.argv[3];
const load = (f) => import(pathToFileURL(join(root, f)).href);
const fx = await load("src/core/index.js"), fire = await load("src/fx/fire/_lib.js"), volt = await load("src/fx/lightning/_lib.js");
const { encodePNG } = await load("tools/lib/png.mjs");
const { hex, rng, TAU, WHITE, clamp } = fx;
const D = 1.6, FPS = 15, N = 24, S = 32, OX = 16, OY = 18;
const ramp = (s) => s.split(" ").map(hex);

// n particles, each living once per loop, so the loop has no seam. fn(age, life 0..1, its own rng)
function each(t, n, seed, life, fn) {
  for (let i = 0; i < n; i++) {
    const q = rng(seed, i), L = q.range(...life), age = (((t - (i + q.range(0, 0.6)) / n * D) % D) + D) % D;
    if (age < L) fn(age, age / L, q);
  }
}
const FIRE = ramp("#ffffff #fff3a6 #ffe26b #ffc23d #ff8a2a #f2561d #c9281f #8a1f17 #4a1712");
const NL = fire.noiseFor(D);
const effects = {
  fire: {
    back(p, t) {
      const f = 0.85 + 0.15 * NL(t, 5, 3);
      p.glow(0, -2, 9, FIRE[4], 0.4 * f);
      // a tall tongue with a shorter one on each side, all fed by the fist
      const T = [[1, 1, 6], [0.82, 0.86, 5], [0.62, 0.7, 4], [0.42, 0.52, 3], [0.24, 0.34, 2]];
      fire.flameTongue(p, -1.8, 1, 4.4 + 1.3 * NL(t, 4, 11), 1.5, -0.6 + NL(t, 2, 12), NL, 31, FIRE, T, 0.15, 0.5);
      fire.flameTongue(p, 1.7, 1, 4.8 + 1.4 * NL(t, 3.6, 14), 1.5, 0.4 + NL(t, 2, 15), NL, 47, FIRE, T, 0.15, 0.5);
      fire.flameTongue(p, 0, 1, 8 + 1.6 * NL(t, 2.5, 1), 2.3, NL(t, 1.4, 2) * 1.8, NL, 7, FIRE, T, 0.15, 0.9);
      each(t, 7, 21, [0.45, 0.8], (a, u, q) => {
        const x = q.range(-2.5, 2.5) + Math.sin(a * 8 + q.range(0, 6)) * 1.1, y = -3 - 10 * u;
        p.px(x, y, FIRE[u < 0.35 ? 3 : u < 0.7 ? 4 : 6]);
      });
    },
    front(p, t) {
      // embers that spill over the knuckles
      each(t, 4, 33, [0.3, 0.5], (a, u, q) => p.px(q.range(-2, 2), 1 - 5 * u, FIRE[u < 0.4 ? 1 : 3]));
    },
  },
  wind: {
    C: ramp("#2a6a6c #5fb0a6 #97dcc8 #d4f8e8 #ffffff"),
    gusts(p, t, near) {
      const C = this.C;
      // three streaks circling the hand on tilted orbits; the near half passes in front
      for (let i = 0; i < 2; i++) {
        const head = (t / D) * TAU * 2 + i * TAU / 2, R = 4.9 + 0.7 * Math.sin(head + i), tilt = [-0.5, 0.45][i];
        for (let d = 0; d < 1.7; d += 0.1) {
          const a = head - d, z = Math.sin(a);
          if ((z > 0) !== near) continue;
          const x = Math.cos(a) * R, y = z * 2.3, X = x * Math.cos(tilt) - y * Math.sin(tilt), Y = x * Math.sin(tilt) + y * Math.cos(tilt);
          p.px(X, Y, C[d < 0.35 ? 4 : d < 0.9 ? 3 : d < 1.4 ? 2 : 1]);
        }
      }
    },
    back(p, t) {
      p.glow(0, 0, 8, this.C[2], 0.22);
      this.gusts(p, t, false);
      each(t, 4, 5, [0.6, 0.9], (a, u, q) => {
        // wisps that peel off and drift back, over the cape
        const y = q.range(-6, 3) - 2 * u, x = 3 - 12 * u, C = this.C;
        for (let k = 0; k < 3 - 2 * u; k++) p.px(x + k, y + Math.sin((x + k) * 0.6), C[u < 0.5 ? 3 : 2]);
      });
    },
    front(p, t) { this.gusts(p, t, true); },
  },
  lightning: {
    C: ramp("#5a3a00 #7a5200 #d09a00 #ffc800 #ffe83a #fff6a0 #fffbd8 #ffffff"),
    back(p, t) {
      const f = Math.round(t * FPS), on = [1, 0.7, 0.35, 0.9, 0.5, 0.25][f % 6];
      p.glow(0, 0, 7.5, this.C[4], 0.12 + 0.28 * on);
      this.arcs(p, f, 0, 2);
    },
    arcs(p, f, salt, n) {
      const C = this.C, k = Math.floor(f / 2), r = rng(91, salt, k), old = f % 2;
      for (let i = 0; i < n; i++) {
        if (r.next() < 0.35) continue;
        const a = r.range(0, TAU), l = r.range(2.5, 5.2), b = a + r.range(-0.6, 0.6);
        const z = volt.zigzag(r, Math.cos(a) * 2, Math.sin(a) * 2, Math.cos(b) * (2 + l), Math.sin(b) * (2 + l), 0.5, 0);
        const pts = z.paths[0].pts;
        p.polyline(pts, old ? C[3] : C[5]);
        const [x, y] = pts.at(-1);
        if (!old) p.px(x, y, WHITE), p.glow(x, y, 3, C[5], 0.5);
      }
    },
    front(p, t) {
      const f = Math.round(t * FPS);
      this.arcs(p, f, 7, 1);
      // a short arc that crawls over the fist
      const r = rng(17, Math.floor(f / 2));
      p.polyline([[-2, r.range(-1.5, 1.5)], [-0.5, r.range(-1.5, 1.5)], [1.6, r.range(-1.5, 1.5)]], f % 2 ? this.C[5] : WHITE);
    },
  },
  water: {
    C: ramp("#0c2a78 #1e78e0 #38a8f8 #84dcff #cdf1ff #ffffff"),
    beads(p, t, near) {
      const C = this.C;
      // a ribbon of water turning around the hand, with a bright crest
      for (let d = 0; d < 4.2; d += 0.1) {
        const a = (t / D) * TAU - d, z = Math.sin(a);
        if ((z > 0) !== near) continue;
        const x = Math.cos(a) * 5, y = z * 2 + Math.sin(a * 2 + (t / D) * TAU) * 0.9;
        p.px(x, y, C[d < 0.3 ? 5 : d < 1.4 ? 3 : 2]);
        if (d < 2.6) p.px(x, y + 1, C[d < 1 ? 2 : 1]);
      }
    },
    back(p, t) { p.glow(0, 0, 8, this.C[2], 0.25); this.beads(p, t, false); },
    front(p, t) {
      const C = this.C;
      this.beads(p, t, true);
      // drops: swell under the fist, then fall
      each(t, 3, 8, [0.8, 0.8], (a, u, q) => {
        const x = [-1.5, 1.5, 0.2][q.int(0, 2)], fall = Math.max(0, a - 0.3), y = 3 + 24 * fall * fall;
        p.px(x, y, C[a < 0.15 ? 2 : 3]);
        if (a > 0.15) p.px(x, y - 1, C[fall > 0.2 ? 2 : 4]);
        if (fall > 0.3) p.px(x, y - 2, C[1]);
      });
    },
  },
  earth: {
    C: ramp("#3f2812 #74481f #a8733a #d8a860 #f0cc88"),
    G: ramp("#4d7a22 #86b040 #cfe67c"),
    stones(p, t, near) {
      const C = this.C, G = this.G;
      // five stones orbiting the fist, bobbing, each lit from above
      for (let i = 0; i < 5; i++) {
        const a = (t / D) * TAU + i * TAU / 5, z = Math.sin(a);
        if ((z > 0) !== near) continue;
        const x = Math.round(Math.cos(a) * 6), y = Math.round(z * 2.4 + Math.sin((t / D) * TAU * 2 + i * 2) * 0.8 - 0.5);
        if (i % 2 === 0) p.sprite(["ab", "bc"], { a: i === 2 ? G[2] : C[4], b: i === 2 ? G[1] : C[2], c: C[1] }, x - 1, y - 1);
        else p.px(x, y, i === 1 ? G[1] : C[3]), p.px(x, y + 1, C[1]);
      }
    },
    back(p, t) { p.glow(0, 0, 7, this.C[3], 0.14); this.stones(p, t, false); },
    front(p, t) {
      this.stones(p, t, true);
      each(t, 5, 12, [0.5, 0.8], (a, u, q) => p.px(q.range(-3.5, 3.5), 3 + 9 * u * u, u < 0.6 ? this.C[3] : this.C[2]));
    },
  },
};
for (const [name, e] of Object.entries(effects)) {
  const W = S * N, H = S * 2, img = new Uint8ClampedArray(W * H * 4), frame = fx.createFrame(S, S), p = fx.painterFor(frame);
  for (let f = 0; f < N; f++) for (const [row, layer] of [[0, "back"], [1, "front"]]) {
    fx.clearFrame(frame);
    p.reset().place(OX, OY);
    e[layer](p, f / FPS);
    const px = fx.composite(frame, new Uint8ClampedArray(S * S * 4), null);
    for (let y = 0; y < S; y++) img.set(px.subarray(y * S * 4, (y + 1) * S * 4), ((row * S + y) * W + f * S) * 4);
  }
  writeFileSync(join(out, `hand_${name}.png`), encodePNG(W, H, img));
}

// --- charge, change, cast and fade: fire and wind only, for now
const E = {
  fire: { C: ramp("#ffffff #fff3a6 #ffc23d #ff8a2a #f2561d #c9281f") },
  wind: { C: ramp("#ffffff #d4f8e8 #97dcc8 #5fb0a6 #3f8c88 #2a6a6c") },
};
const DC = 0.8, NC = fire.noiseFor(DC);
function disc(p, r, c) {
  for (let y = -Math.ceil(r); y <= r; y++) for (let x = -Math.ceil(r); x <= r; x++) if (x * x + y * y <= r * r) p.px(x, y, c);
}
function charge(p, t, k, name) {
  const C = E[name].C, R = 1.3 + 3.6 * k, full = k >= 1;
  p.glow(0, 0, R * 2.6, C[2], 0.25 + 0.25 * k);
  if (name === "fire") {
    // a ball with small flames that lick around it
    for (let i = 0; i < 26; i++) {
      const a = (i / 26) * TAU, l = R + 0.4 + (0.6 + 1.6 * k) * NC(t, 6, 40 + (i % 13));
      for (let r = R * 0.6; r < l; r += 0.5) p.px(Math.cos(a) * r, Math.sin(a) * r, C[r > R + 0.6 ? 5 : r > R ? 4 : 3]);
    }
    disc(p, R * 0.85, C[2]);
    disc(p, R * 0.6, C[1]);
  } else {
    // a ball of air: bands that turn around it
    disc(p, R, C[3]);
    for (let i = 0; i < 3; i++) for (let d = 0; d < 1.9; d += 0.07) {
      const a = (t / DC) * TAU + (i * TAU) / 3 - d, r = R * (1 - d * 0.28) + 0.5;
      p.px(Math.cos(a) * r, Math.sin(a) * r, C[d < 0.6 ? 0 : d < 1.2 ? 1 : 2]);
    }
    disc(p, R * 0.42, C[1]);
  }
  disc(p, R * 0.3, C[0]);
  // sparks that fly into it; when full, a ring that beats instead
  if (!full) for (let i = 0; i < 7; i++) {
    const q = rng(7, i), u = (t / DC + i / 7 + q.range(0, 0.1)) % 1, a = q.range(0, TAU) + u * 1.2, r = 13 + (R - 13) * u;
    p.px(Math.cos(a) * r, Math.sin(a) * r, C[u < 0.4 ? 4 : u < 0.75 ? 2 : 1]);
    if (u > 0.3) p.px(Math.cos(a - 0.08) * (r + 1.2), Math.sin(a - 0.08) * (r + 1.2), C[u < 0.75 ? 4 : 3]);
  } else {
    const u = (t / DC * 2) % 1, r = R + 2 + 4 * u;
    for (let a = 0; a < TAU; a += 0.06) if (u < 0.55 || Math.sin(a * 6) > 0) p.px(Math.cos(a) * r, Math.sin(a) * r, C[u < 0.3 ? 0 : u < 0.6 ? 1 : 3]);
  }
}
function swap(p, u, name) {
  const C = E[name].C, r = 2 + 5 * Math.sqrt(u);
  if (u < 0.35) p.glow(0, 0, 8, C[1], 0.7 - u);
  for (let i = 0; i < 8; i++) {
    const a = (i / 8) * TAU + 0.3;
    for (let k = 0; k < 2.2 * (1 - u); k += 0.6) p.px(Math.cos(a) * (r - k), Math.sin(a) * (r - k), C[u < 0.3 ? 0 : u < 0.6 ? 1 : 3]);
  }
}
function cast(p, u, k, name) {
  const C = E[name].C, L = k ? 24 : 14, W = k ? 9 : 5, f = 1 - (1 - u) ** 2;
  if (u < 0.4) p.glow(2, 0, W * 1.6, C[1], 0.8 - u);
  // streaks thrown forward in a fan, and a short ring around the fist
  for (let i = 0; i < (k ? 11 : 7); i++) {
    const q = rng(3, i, k), a = q.range(-0.62, 0.62), far = L * q.range(0.55, 1) * f, near = Math.max(1, far - (1 - u) * L * 0.5);
    for (let r = near; r < far; r += 0.6) p.px(Math.cos(a) * r, Math.sin(a) * r, C[u < 0.3 ? 0 : r > far - 2 ? 1 : u < 0.6 ? 2 : 4]);
  }
  if (u < 0.75) for (let a = 0; a < TAU; a += 0.1) p.px(3 + 1.5 * f * 2 + Math.cos(a) * W * 0.35 * f, Math.sin(a) * W * f, C[u < 0.35 ? 0 : u < 0.55 ? 1 : 3]);
}
// a hand goes out: what was around it breaks up, rises and turns to smoke
function fade(p, u, name) {
  const C = E[name].C, S = ["#8d97a6", "#5d6675", "#3d4452"].map(hex);
  for (let i = 0; i < 9; i++) {
    const q = rng(11, i), a = q.range(0, TAU), k = 1 - (1 - u) ** 2, x = Math.cos(a) * (2 + 5 * k) + Math.sin(u * 5 + i), y = Math.sin(a) * (2 + 2 * k) - 12 * u * q.range(0.5, 1);
    if (u > q.range(0.6, 1)) continue;
    const c = u < 0.25 ? C[1] : u < 0.45 ? C[3] : S[u < 0.6 ? 0 : u < 0.8 ? 1 : 2];
    p.px(x, y, c); if (i % 3 === 0 && u > 0.2) p.px(x + 1, y, c), p.px(x, y - 1, c);
  }
}
// the wind that holds his hand to a wall as he slides down it. k: 0 = only sliding, 1 = braking
function grip(p, t, k) {
  const C = E.wind.C, u0 = t / DC, WALL = -2;
  p.glow(WALL + 1, 0, 6 + 4 * k, C[2], 0.2 + 0.25 * k);
  // an eddy flat against the wall, seen from its side: it sucks the hand to it
  for (let ring = 0; ring < 1 + Math.round(k); ring++) {
    const H = 5.5 + 1.5 * k + 2 * ring, W = 1.8 + 0.6 * k + ring;
    for (let i = 0; i < 2; i++) for (let d = 0; d < (ring ? 0.9 : 1.5 + 0.4 * k); d += 0.05) {
      const a = (ring ? -1 : 1) * (u0 * TAU + i * Math.PI - d);
      p.px(WALL + 1 + Math.cos(a) * W, Math.sin(a) * H, C[d < 0.4 ? 0 : d < 0.9 ? 1 : d < 1.5 ? 2 : 3]);
    }
  }
  // the air he leaves behind, up the wall
  const n = 3 + Math.round(2 * k);
  for (let i = 0; i < n; i++) {
    const q = rng(41, i), u = (u0 + i / n) % 1, x = WALL + 1 + q.range(0, 2 + 2.5 * k), y = -5 - (12 + 4 * k) * u, L = (3.5 + 1.5 * k) * (1 - u * 0.6);
    for (let l = 0; l < L; l++) p.px(x + 0.9 * Math.sin((y + l) * 0.5 + i), y + l, C[u < 0.35 ? 1 : u < 0.7 ? 2 : 4]);
  }
  // braking, it piles up under the hand and curls away from the wall
  if (k > 0) for (let i = 0; i < 2; i++) {
    const u = (u0 * 2 + i / 2) % 1, R = 3 + 4 * k * u;
    for (let a = 0; a < 1.9 * k; a += 0.08) {
      if (u > 0.6 && Math.sin(a * 9) < 0) continue;
      p.px(WALL + Math.sin(a) * R, 4 + Math.cos(a) * R * 0.75, C[u < 0.3 ? 0 : u < 0.6 ? 1 : 3]);
    }
  }
}
function sheet(file, S, cols, rows, ox, oy, draw) {
  const W = S * cols, H = S * rows, img = new Uint8ClampedArray(W * H * 4), frame = fx.createFrame(S, S), p = fx.painterFor(frame);
  for (let r = 0; r < rows; r++) for (let c = 0; c < cols; c++) {
    fx.clearFrame(frame);
    p.reset().place(ox, oy);
    draw(p, c, r);
    const px = fx.composite(frame, new Uint8ClampedArray(S * S * 4), null);
    for (let y = 0; y < S; y++) img.set(px.subarray(y * S * 4, (y + 1) * S * 4), ((r * S + y) * W + c * S) * 4);
  }
  writeFileSync(join(out, file), encodePNG(W, H, img));
}
sheet("grip.png", 40, 12, 3, 12, 26, (p, c, r) => grip(p, c / 15, r / 2));
for (const n of ["fire", "wind"]) {
  sheet(`charge_${n}.png`, 40, 12, 6, 20, 20, (p, c, r) => charge(p, c / 15, r / 5, n));
  sheet(`fade_${n}.png`, 32, 10, 1, 16, 22, (p, c) => fade(p, c / 10, n));      // 10 columns, 15 fps, middle (16,22)
  sheet(`swap_${n}.png`, 24, 6, 1, 12, 12, (p, c) => swap(p, c / 6, n));
  sheet(`cast_${n}.png`, 48, 7, 2, 16, 24, (p, c, r) => cast(p, (c + 1) / 8, r, n));
}
