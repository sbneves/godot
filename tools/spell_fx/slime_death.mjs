// The death of a slime: its goo bursts into a crown of strings and blobs, the face
// is thrown out of it, falls back and sinks in the puddle that is left, and drops
// fly off and stick to the ground and walls. Everything is one kind of goo, in the colors
// of the slime (slime_body.mjs) and shaded like it: a black outline, a darker rim
// below and on the right, a pale glint at the top left. Made for this game with
// pixelfx's drawing tools. The ground is at y = 0. There is only as much goo as fits in
// the slime, 20 px wide and 16 px tall: nothing here should look bigger than it was.

import { BODY as RIM, DEEP, EYE, EYE_CORE, GLINT, LIGHT, OUTLINE } from "./slime_body.mjs";

// Thin goo lets more light through than the slime.
const BODY = "#4a4368";
/** Its eyes go out as it sinks. */
const EYE_OUT = "#7a1c20";
const GRAVITY = 620;
/** The head of the slime, as in its sprite. */
const FACE = [
  "..########..",
  "##lllwwwll#.",
  ".#dbblllbbl#",
  ".#dbbbbbbbb#",
  ".#dbeebbbbe#",
  "#ddbbeceebe#",
  "#ddbbbbebcb#",
  "#dbbt#t#t#t#",
  ".#db######d#",
  "..#d#dt#t##.",
  "...#.#.#....",
];

/** Radius of the drops, from small to big. */
export const DROPS = [0.9, 1.3, 1.8];
export const DIRECTIONS = 16;

export const burst = { duration: 0.6, create: makeBurst };
export const melt = { duration: 1.6, create: makeMelt };
/** One frame per direction in which the drop flies, clockwise from the right. */
export const drop = { duration: DIRECTIONS / 30, create: makeDrop };
export const splat = { duration: 1.2, create: (fx, radius) => makeSplat(fx, radius, false) };
/** On a wall on the left of x = 0, where it runs down. */
export const drip = { duration: 1.2, create: (fx, radius) => makeSplat(fx, radius, true) };

// Paints the goo that covers the cells where `inside(x, y)`. The part under the ground is not drawn.
function goo(fx, p, box, inside, outline = true, floor = 0) {
  const [x0, y0, x1, y1] = box, color = [OUTLINE, RIM, BODY, GLINT].map(fx.hex);
  const at = (x, y) => y < floor && inside(x + 0.5, y + 0.5);
  for (let y = y0; y < Math.min(y1, floor); y++) {
    for (let x = x0; x < x1; x++) {
      const up = at(x, y - 1), down = at(x, y + 1), left = at(x - 1, y), right = at(x + 1, y);
      if (!at(x, y)) {
        if (outline && (up || down || left || right)) p.px(x, y, color[0]);
      } else if (!right || (!down && y + 1 < floor)) p.px(x, y, color[1]);
      else if ((!up && (!left || !at(x - 2, y))) || (!left && !at(x, y - 2))) p.px(x, y, color[3]);
      else p.px(x, y, color[2]);
    }
  }
}

// Balls that melt into each other when they are close.
const balls = (list) => (x, y) => {
  let sum = 0;
  for (const b of list) {
    const d = (x - b.x) ** 2 + (y - b.y) ** 2;
    if (d < b.r * b.r * 6) sum += (b.r * b.r / (d + 0.01)) ** 2;
  }
  return sum > 1;
};

const dome = (middle, half, height) => (x, y) =>
  half > 0.4 && Math.abs(x - middle) < half && -y < height * Math.sqrt(1 - ((x - middle) / half) ** 2);

function makeBurst(fx, seed) {
  const { Rng, clamp, ease, hex } = fx, rng = new Rng(seed);
  const jets = [], count = 7;
  for (let i = 0; i < count; i++) {
    const a = -Math.PI * (0.1 + 0.8 * (i + rng.range(0.2, 0.8)) / count);
    // Up more than to the sides: a crown.
    const v = rng.range(100, 160);
    jets.push({ vx: Math.cos(a) * v * 0.62, vy: Math.sin(a) * v * (0.75 + 0.25 * Math.abs(Math.sin(a))) - 25, x: Math.cos(a) * 4, r: rng.range(1.3, 2.3), snap: rng.range(0.13, 0.2) });
  }
  const flecks = Array.from({ length: 6 }, () => {
    const a = -Math.PI * rng.range(0.04, 0.96), v = rng.range(80, 140);
    return { vx: Math.cos(a) * v, vy: Math.sin(a) * v, life: rng.range(0.16, 0.36) };
  });
  const place = (j, t) => ({ x: j.x + j.vx * t, y: -5 + j.vy * t + GRAVITY * t * t / 2 });
  let t = 0;
  return {
    update(dt) { t += dt; },
    draw(p) {
      const list = [];
      // The body: bulges, and sinks into the puddle.
      const body = 5.4 * (0.7 + 0.5 * ease.outCubic(clamp(t / 0.06))) * (1 - ease.inQuad(clamp((t - 0.05) / 0.2)));
      if (body > 1) for (const x of [-0.75, 0, 0.75]) list.push({ x: x * body, y: -body * 0.55, r: body * 0.72 });
      for (const j of jets) {
        const head = place(j, t), size = j.r * (1 - 0.35 * clamp(t / 0.5));
        if (head.y < 1) list.push({ ...head, r: size });
        // The string behind the head gets thin, breaks into beads and is drawn up by it.
        const age = t / j.snap, links = 7;
        for (let k = 1; k <= links; k++) {
          const u = k / links, back = t * (1 - u) + (age > 1 ? (t - j.snap) * u * 0.8 : 0);
          const bead = age > 0.75 ? 0.45 + 0.75 * (k % 3 === 0) : 1;
          const r = j.r * (0.85 - 0.25 * u) * (1.15 - 0.62 * Math.min(1.5, age)) * bead;
          if (r > 0.66) {
            const at = place(j, back);
            if (at.y < 1) list.push({ ...at, r });
          }
        }
      }
      for (const f of flecks) {
        if (t > f.life) continue;
        const x = f.vx * t, y = -5 + f.vy * t + GRAVITY * t * t / 2;
        if (y < -1) p.px(x, y, hex(t < f.life * 0.6 ? GLINT : BODY));
      }
      goo(fx, p, [-36, -41, 36, 0], balls(list));
      // The skin of the bubble that bursts: a dome that opens and comes apart.
      const u = t / 0.15;
      if (u < 1) {
        const r = 10.5 + 8 * ease.outCubic(u), pieces = 7;
        for (let a = 0; a < Math.PI; a += 0.5 / r) {
          const piece = (a / Math.PI * pieces + seed * 0.37) % 1;
          if (Math.abs(piece - 0.5) < 0.52 * (1 - u)) p.px(Math.cos(a) * r, -Math.sin(a) * r * 0.9 - 1, hex(u < 0.55 ? GLINT : BODY));
        }
      }
    },
  };
}

function makeMelt(fx, half) {
  const { clamp, ease, lerp, hex } = fx;
  const palette = { "#": OUTLINE, d: DEEP, b: RIM, l: LIGHT, w: GLINT, t: "#c9c2b4", e: EYE, c: EYE_CORE };
  // Where, when it swells, when it pops, and its size.
  const bubbles = [[-0.6, 0.45, 0.72, 1.7], [0.55, 0.66, 0.94, 2.1], [-0.1, 1, 1.26, 1.8]];
  const FALL = 0.4, SUNK = 1.05, DRY = 1.2, EYES_OUT = 0.72;
  let t = 0;
  const face = () => {
    if (t < FALL) return -1 - 124 * t + GRAVITY * t * t / 2;  // its lower edge
    const u = (t - FALL) / (SUNK - FALL);
    return lerp(0, 14, u * u) + 2.2 * Math.sin(u * Math.PI * 2.5) * (1 - u);
  };
  return {
    update(dt) { t += dt; },
    draw(p) {
      const spread = half * (t < 0.2 ? lerp(0.45, 1.05, ease.outCubic(t / 0.2)) : 1.05 - 0.13 * clamp((t - 0.2) / 0.3));
      const dry = clamp((t - DRY) / (1.6 - DRY)), plop = clamp(1 - Math.abs(t - FALL - 0.07) / 0.09);
      const height = lerp(4.4, 2.7, clamp(t / 0.35));
      // It dries up from the ends, and at last it is only a few patches.
      const parts = dry < 0.35 ? [dome(0, spread * (1 - dry * 0.6), height * (1 - dry))]
        : [[-0.42, 0.34], [0.05, 0.3], [0.5, 0.24]].map(([x, w]) => dome(x * spread, w * spread * 1.25 * (1 - (dry - 0.35) / 0.65), 2.5 * (1.1 - dry * 0.6)));
      const wave = (x) => 0.5 * Math.sin(x * 0.55 - t * 17) * (1 - clamp(t / 0.9)) + plop * 2 * Math.exp(-(((Math.abs(x) - 8) / 1.8) ** 2));
      const inside = (x, y) => parts.some((part) => part(x, y + wave(x)));
      const bottom = Math.round(face());
      if (t < SUNK) {
        FACE.forEach((row, i) => [...row].forEach((ch, k) => {
          const y = bottom - FACE.length + i;
          const out = t > EYES_OUT && (ch === "e" || ch === "c");
          if (ch !== "." && y < 0) p.px(k - 6, y, hex(out ? EYE_OUT : palette[ch]));
        }));
      }
      goo(fx, p, [-half - 6, -16, half + 6, 0], inside);
      for (const [place, start, end, size] of bubbles) {
        const u = (t - start) / (end - start), x = Math.round(place * half), y = -1.5;
        if (u <= 0) continue;
        if (u < 1) {
          const r = size * (0.35 + 0.65 * ease.outCubic(u));
          p.circle(x, y - r * 0.4, r + 1, hex(OUTLINE));
          p.circle(x, y - r * 0.4, r, hex(RIM));
          p.circle(x - 0.4, y - r * 0.4 - 0.4, r - 0.9, hex(BODY));
          p.px(x - r * 0.5, y - r * 0.9, hex(GLINT));
        } else if (t - end < 0.12) {
          const out = size + (t - end) * 20;
          for (const a of [-0.3, -1.1, -2, -2.8]) p.px(x + Math.cos(a) * out, y - 1 + Math.sin(a) * out, hex(t - end < 0.05 ? GLINT : BODY));
        }
      }
    },
  };
}

// A drop with its tail behind it.
function makeDrop(fx, radius) {
  let t = 0;
  return {
    update(dt) { t += dt; },
    draw(p) {
      const a = Math.floor(t * 30) / DIRECTIONS * Math.PI * 2, list = [];
      for (let k = 0; k < 5; k++) {
        const back = k * radius * 0.62;
        list.push({ x: Math.cos(a) * (radius * 0.6 - back), y: Math.sin(a) * (radius * 0.6 - back), r: radius * (1 - k * 0.2) * 0.86 });
      }
      goo(fx, p, [-8, -8, 8, 8], balls(list), radius > 1, 8);
    },
  };
}

function makeSplat(fx, radius, on_wall) {
  const { clamp, ease, lerp } = fx, big = radius > 1;
  let t = 0;
  return {
    update(dt) { t += dt; },
    draw(p) {
      const flat = clamp(t / 0.1), back = Math.sin(clamp((t - 0.1) / 0.2) * Math.PI), dry = clamp((t - 0.8) / 0.4);
      const half = radius * lerp(1.4, 2.2, ease.outCubic(flat)) * (1 - 0.22 * back) * (1 - dry);
      const height = Math.max(1.2, radius * lerp(1.2, 0.75, flat) * (1 + 0.8 * back) * (1 - 0.5 * dry));
      if (dry >= 1) return;
      if (!on_wall) return goo(fx, p, [-9, -7, 9, 0], dome(0, half, height), big);
      // The surface is on its side, and a bead runs down from it.
      const run = radius * 4.6 * ease.outCubic(clamp((t - 0.08) / 0.75)), spot = dome(0, half, height);
      const thin = radius * 0.55 * (1 - dry), bead = radius * 0.8 * (1 - dry);
      goo(fx, p, [0, -8, 8, 18], (x, y) => x > 0 && (spot(y, -x)
        || (y > 0 && y < run && x < thin) || Math.hypot(x - bead * 0.35, y - run) < bead), big, 18);
    },
  };
}
