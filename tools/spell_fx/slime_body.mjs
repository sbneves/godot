// The slime: tar that crept out of the ruins. A hunched head with a crest that trails
// behind it, burning eyes and a torn mouth, over a skirt of goo that drags along the
// ground. It is not an effect of pixelfx, but it is drawn here because its goo is the same as
// the one of its death (slime_death.mjs). It faces right, with its feet at y = 0, and is
// 20 px wide and 16 px tall with the outline.

export const OUTLINE = "#07060d", DEEP = "#1c192b", BODY = "#342e4a", LIGHT = "#5d5680", GLINT = "#b4b0d8";
/** They shine by themselves: components/flash.gdshader keeps these two colors in any light. */
export const EYE = "#ff3a24", EYE_CORE = "#ffd08a";
const TEETH = "#c9c2b4", THROAT = "#0e0a16";
const FPS = 30;

/** One row per animation, one column per drawing: the game plays them at its own pace. The
 * hurt one has only 4 drawings, repeated. */
const WALK = 8, HIT = 4;
export const POSES = [(i) => walking(i / WALK), (i) => hurt(i % HIT / HIT)];
export const body = { duration: WALK / FPS, create: pose };

// --- shapes: distances, negative inside. y goes up here, from the ground ----

const circle = (x, y, r) => (px, py) => Math.hypot(px - x, py - y) - r;

// From a to b, getting thinner.
function limb(ax, ay, ar, bx, by, br) {
  const dx = bx - ax, dy = by - ay, long = dx * dx + dy * dy;
  return (px, py) => {
    const t = Math.min(1, Math.max(0, ((px - ax) * dx + (py - ay) * dy) / long));
    return Math.hypot(px - ax - dx * t, py - ay - dy * t) - (ar + (br - ar) * t);
  };
}

// Parts melt into each other over `k` px.
const melted = (parts, k) => (x, y) => parts.reduce((d, part) => {
  const e = part(x, y), h = Math.max(0, k - Math.abs(d - e)) / k;
  return Math.min(d, e) - h * h * k / 4;
}, 99);

// --- poses -------------------------------------------------------------------

// It drags itself: the head reaches forward and sinks, then the skirt catches up.
function walking(t) {
  const a = t * Math.PI * 2, reach = Math.sin(a), rise = Math.cos(a);
  return {
    head: [2.1 + 0.9 * reach, 9.6 + 0.7 * rise], hump: [-1 + 0.4 * reach, 6.2 + 0.5 * rise],
    front: 7.4 + 1 * Math.sin(a - 0.9), back: -7.6 + 1 * Math.sin(a - 2.2),
    crest: [-4.6 - 0.9 * Math.sin(a - 1.1), 14 + 0.7 * Math.cos(a - 1.3)],
    spine: [-6.6 - 0.7 * Math.sin(a - 1.7), 8 + 0.7 * Math.cos(a - 2)],
    mouth: 1.7 + 0.8 * Math.cos(a + 0.6), wave: a, eyes: "open",
  };
}

// Thrown back, screaming.
function hurt(t) {
  const shake = Math.sin(t * Math.PI * 2);
  return {
    head: [0.4 + 0.5 * shake, 10.4], hump: [-0.6, 6], front: 7, back: -7,
    crest: [-1.6 + 1.6 * shake, 15.2], spine: [-7.2, 10 + shake],
    mouth: 4, wave: t * Math.PI * 2, eyes: "hurt",
  };
}

// --- drawing -----------------------------------------------------------------

const EYES = {
  open: ["ee....", ".ece.e", "..e.c."],
  hurt: ["e....e", ".ee.e.", "e....e"],
};

function pose(fx, at) {
  let t = 0;
  return { update(dt) { t += dt; }, draw(p) { drawSlime(fx, p, at(Math.floor(t * FPS))); } };
}

function drawSlime(fx, p, s) {
  const [hx, hy] = s.head, color = fx.hex;
  const shape = melted([
    circle(hx, hy, 4.1),
    limb(hx - 0.5, hy, 3.8, s.hump[0], s.hump[1], 4.8),
    limb(s.hump[0], s.hump[1], 4.4, 0, 2.6, 5.6),
    limb(hx - 1.5, hy + 1.8, 2.4, s.crest[0], s.crest[1], 0.5),
    limb(s.hump[0] - 2.5, s.hump[1] + 1, 1.8, s.spine[0], s.spine[1], 0.2),
    limb(s.back, 0.8, 1.1, s.front, 0.8, 1.2),
    // Lumps that roll along the skirt.
    circle(-5.4 + 0.6 * Math.sin(s.wave), 1.8, 2.3 + 0.5 * Math.cos(s.wave)),
    circle(5 + 0.6 * Math.sin(s.wave + 2), 1.5, 2 + 0.5 * Math.cos(s.wave + 2)),
  ], 3);
  const inside = (x, y) => y > 0 && shape(x + 0.5, y + 0.5) < 0;
  for (let y = 0; y < 20; y++) {
    for (let x = -14; x < 14; x++) {
      if (!inside(x, y)) {
        if (inside(x - 1, y) || inside(x + 1, y) || inside(x, y - 1) || inside(x, y + 1)) p.px(x, -1 - y, color(OUTLINE));
        continue;
      }
      // Lit from above and a little from the front; the edge turned to the light is wet.
      const d = shape(x + 0.5, y + 0.5), e = 0.6;
      const nx = shape(x + 0.5 + e, y + 0.5) - shape(x + 0.5 - e, y + 0.5), ny = shape(x + 0.5, y + 0.5 + e) - shape(x + 0.5, y + 0.5 - e);
      const light = (nx * 0.25 + ny) / (Math.hypot(nx, ny) + 0.001);
      const edge = -d;
      let c = y < 2 || (light < -0.1 && edge < 2) ? DEEP : BODY;
      if (light > 0.45 && edge < 1.7) c = LIGHT;
      if (light > 0.75 && edge < 1 && x > hx - 3 && x < hx + 1) c = GLINT;
      // Folds that run down the skirt.
      if (y < 6 && y > 0 && Math.sin(x * 1.25 + 0.5 * Math.sin(s.wave)) > 0.55 && c === BODY) c = DEEP;
      p.px(x, -1 - y, color(c));
    }
  }
  // Drops that run down its back, and shine.
  for (const [x, phase] of [[-5, 0], [-2, 0.55], [7, 0.3]]) {
    const y = Math.round(7 - 6 * ((s.wave / (Math.PI * 2) + phase) % 1));
    if (inside(x, y) && inside(x, y + 1)) {
      p.px(x, -2 - y, color(LIGHT));
      p.px(x, -1 - y, color(GLINT));
    }
  }
  const x0 = Math.round(hx) - 1, eyes = Math.round(hy) + 1;
  // The mouth: a hole with strings of goo and teeth across it.
  const open = Math.round(s.mouth), top = eyes - 4;
  for (let x = -1; x < 6; x++) {
    const depth = open - (x === -1 || x === 5 ? 1 : 0) + (x === 2 ? 1 : 0);
    for (let y = 0; y < depth; y++) {
      const place = [x0 + x, top - y];
      if (inside(place[0], place[1])) p.px(place[0], -1 - place[1], color(THROAT));
    }
    if (depth > 0 && x % 2 === 0) p.px(x0 + x, -1 - top, color(TEETH));
    if (depth > 2 && x % 2 !== 0) p.px(x0 + x, -1 - (top - depth + 1), color(TEETH));
  }
  EYES[s.eyes].forEach((row, i) => [...row].forEach((ch, k) => {
    if (ch !== ".") p.px(x0 + k, -1 - (eyes - i), color(ch === "c" ? EYE_CORE : EYE));
  }));
}
