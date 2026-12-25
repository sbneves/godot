// The slime: clotted blood around one eye. Tentacles wave on its head, and it drags a
// skirt of goo along the ground. It is not an effect of pixelfx, but it is drawn here because
// its goo is the same as the one of its death (slime_death.mjs). It faces right, with its feet at
// y = 0. With the outline it is 21 px wide and 15 px tall, 20 with the tentacles.

export const OUTLINE = "#0a0408", DEEP = "#210c17", BODY = "#431629", LIGHT = "#7e2a3f", GLINT = "#c9656a";
/** The eye shines by itself: components/flash.gdshader keeps these two colors in any light. */
export const EYE = "#e08a1e", EYE_CORE = "#ffe27a";
const FPS = 30;

/** One row per kind of drawing, one column per drawing: the game plays them at its own pace.
 * The second row is the first one with the eye closing. The hurt one has only 4, repeated. */
const WALK = 8, HIT = 4;
export const POSES = [(i) => walking(i / WALK, "open"), (i) => walking(i / WALK, i % 2 ? "half" : "shut"), (i) => hurt(i % HIT / HIT)];
export const body = { duration: WALK / FPS, create: pose };

// --- shapes: distances, negative inside. y goes up here, from the ground ----

const circle = (x, y, r, wide = 1, tall = 1) => (px, py) =>
  (Math.hypot((px - x) / wide, (py - y) / tall) - r) * Math.min(wide, tall);

// From a to b, getting thinner.
function limb(ax, ay, ar, bx, by, br) {
  const dx = bx - ax, dy = by - ay, long = dx * dx + dy * dy;
  return (px, py) => {
    const t = Math.min(1, Math.max(0, ((px - ax) * dx + (py - ay) * dy) / long));
    return Math.hypot(px - ax - dx * t, py - ay - dy * t) - (ar + (br - ar) * t);
  };
}

// A tentacle bends in the middle: its tip is late.
const tentacle = (x, y, r, [mx, my], [tx, ty]) => [limb(x, y, r, mx, my, r * 0.5), limb(mx, my, r * 0.5, tx, ty, 0.35)];

// Parts melt into each other over `k` px.
const melted = (parts, k) => (x, y) => parts.reduce((d, part) => {
  const e = part(x, y), h = Math.max(0, k - Math.abs(d - e)) / k;
  return Math.min(d, e) - h * h * k / 4;
}, 99);

// --- poses -------------------------------------------------------------------

// Where the tentacles are on the head, and their tips from there.
const TENTACLES = [[-3.2, 9.6, 1.9, -4, 6.6], [0.2, 10.6, 2, -1, 8], [3.6, 9.4, 1.7, 2, 7]];

// It drags itself: the front reaches out and the head goes down after it, then it rises while
// the back catches up. The tentacles are dragged behind, their tips the last.
function walking(t, lid) {
  const a = t * Math.PI * 2, wave = (late) => Math.sin(a - late);
  return {
    head: [0.7 + 1.2 * wave(0.7), 7.3 - 0.8 * wave(0.2)], fat: 6 + 0.25 * wave(0.2),
    front: 7.8 + 1.1 * wave(0), back: -7.8 + 1.1 * wave(2.4),
    bend: [-0.3 - 0.7 * wave(0.9), 0], tip: [-0.4 - 1.6 * wave(1.7), 0.7 * wave(2.6)],
    drops: t, lid, look: 0,
  };
}

// Thrown back, its eye wide open and its tentacles on end.
function hurt(t) {
  const shake = Math.round(Math.sin(t * Math.PI * 2 + 0.4));
  return {
    head: [-0.4 + 0.4 * shake, 7.6], fat: 6.1, front: 7.6, back: -7.6,
    bend: [0.7 * shake, 0.6], tip: [-1.6 * shake, 1.4],
    drops: t, lid: "wide", look: shake,
  };
}

// --- drawing -----------------------------------------------------------------

const EYES = {
  open: [".kkkkk.", "kaaykak", "aayykya", "aayykya", "kaaykak", ".kkkkk."],
  half: [".......", ".kkkkk.", "kkkkkkk", "aayykya", "kaaykak", ".kkkkk."],
  shut: [".......", ".......", ".......", "kbbbbbk", ".kkkkk.", "......."],
  wide: [".kkkkk.", "kaaaaak", "aayyyaa", "aayyyaa", "kaaaaak", ".kkkkk."],
};

function pose(fx, at) {
  let t = 0;
  return { update(dt) { t += dt; }, draw(p) { drawSlime(fx, p, at(Math.floor(t * FPS))); } };
}

function drawSlime(fx, p, s) {
  const [hx, hy] = s.head, color = fx.hex;
  const shape = melted([
    circle(hx, hy, s.fat),
    circle((s.front + s.back) / 2, 2.6, 7.4, 1.1, 0.6),
    ...TENTACLES.flatMap(([x, y, r, tx, ty], i) => {
      const from = [hx + x, hy + y - 7.4], late = 1 + (i - 1) * 0.25;
      return tentacle(from[0], from[1], r,
        [from[0] + tx * 0.5 + s.bend[0] * late, from[1] + ty * 0.55 + s.bend[1]],
        [from[0] + tx + s.tip[0] * late, from[1] + ty + s.tip[1]]);
    }),
    limb(s.back, 0.9, 1.1, s.front, 0.9, 1.2),
  ], 2);
  const inside = (x, y) => y > 0 && shape(x + 0.5, y + 0.5) < 0;  // y: rows from the ground
  for (let y = 0; y < 27; y++) {
    for (let x = -15; x < 15; x++) {
      if (!inside(x, y)) {
        if (inside(x - 1, y) || inside(x + 1, y) || inside(x, y - 1) || inside(x, y + 1)) p.px(x, -1 - y, color(OUTLINE));
        continue;
      }
      // Lit from above and a little from the front; the edge turned to the light is wet.
      const edge = -shape(x + 0.5, y + 0.5), e = 0.6;
      const nx = shape(x + 0.5 + e, y + 0.5) - shape(x + 0.5 - e, y + 0.5), ny = shape(x + 0.5, y + 0.5 + e) - shape(x + 0.5, y + 0.5 - e);
      const light = (nx * 0.25 + ny) / (Math.hypot(nx, ny) + 0.001);
      let c = y < 2 || (light < -0.1 && edge < 2) ? DEEP : BODY;
      if (light > 0.45 && edge < 1.7) c = LIGHT;
      if (light > 0.7 && edge < 1.2 && y > 9 && x < hx) c = GLINT;
      p.px(x, -1 - y, color(c));
    }
  }
  // Drops that run down, and shine.
  for (const [x, phase] of [[-6, 0.2], [-4, 0.75], [6, 0.45]]) {
    const y = Math.round(6 - 5 * ((s.drops + phase) % 1));
    if (inside(x, y) && inside(x, y + 1)) {
      p.px(x, -2 - y, color(LIGHT));
      p.px(x, -1 - y, color(GLINT));
    }
  }
  const x0 = Math.round(hx) - 2, top = Math.round(hy) + 3, lids = { k: OUTLINE, a: EYE, y: EYE_CORE, b: LIGHT };
  EYES[s.lid].forEach((row, i) => [...row].forEach((ch, k) => {
    if (ch !== ".") p.px(x0 + k, -1 - (top - i), color(lids[ch]));
  }));
  // Wide open, the pupil is only a dot that shakes.
  if (s.lid === "wide") for (const y of [2, 3]) p.px(x0 + 3 + s.look, -1 - (top - y), color(OUTLINE));
}
