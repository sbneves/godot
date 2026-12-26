// The enemies that attack: the maw (bites), the bones (throw bones), the tar (leaps) and the
// wraith (flies and dives). They are not effects of pixelfx, but they are drawn here because
// their goo is the one of their deaths (slime_death.mjs). All face right, with the feet at y = 0.
// Each one has the same rows, one column per drawing (ROWS in enemies/hunter.gd): moving, about to
// attack, attacking and hurt.

const FPS = 30, COLUMNS = 8, HURT = 4;
const TAU = Math.PI * 2;

/** The colors of the goo: outline, darkest, body, light, glint, and the thinner goo of the death.
 * EYE and EYE_CORE shine by themselves: components/flash.gdshader has them too (SHINING). */
export const MAW = { OUTLINE: "#07090a", DEEP: "#191f1d", RIM: "#323b33", LIGHT: "#515e4a", GLINT: "#a9b886", BODY: "#46523f", EYE: "#8fae2c", EYE_CORE: "#e8ff6a" };
export const BONES = { OUTLINE: "#050c0d", DEEP: "#12302f", RIM: "#1f534c", LIGHT: "#4a9482", GLINT: "#d6f7e4", BODY: "#357a6c", EYE: "#ff4a2a", EYE_CORE: "#ffc27a" };
export const TAR = { OUTLINE: "#07060d", DEEP: "#1c192b", RIM: "#342e4a", LIGHT: "#5d5680", GLINT: "#b4b0d8", BODY: "#4a4368", EYE: "#ff3a24", EYE_CORE: "#ffd08a" };
export const WRAITH = { OUTLINE: "#000000", DEEP: "#1f1224", RIM: "#312338", LIGHT: "#423949", GLINT: "#6e5278", BODY: "#3c3342", EYE: "#ff5a6e", EYE_CORE: "#ffc2c8" };
export const BONE = "#e6dfc6", BONE_SHADE = "#a59d84";

const poses = (moving, ready, attack, hurt) => [
  (i) => moving(i / COLUMNS), (i) => ready(i / (COLUMNS - 1)), (i) => attack(i / (COLUMNS - 1)), (i) => hurt((i % HURT) / HURT)];
const foe = (draw, rows) => ({
  duration: COLUMNS / FPS, rows,
  create(fx, at) {
    let t = 0;
    return { update(dt) { t += dt; }, draw(p) { draw(canvas(fx, p), at(Math.floor(t * FPS))); } };
  },
});

// --- shapes: distances, negative inside. y goes up here, from the ground ----

const mix = (a, b, t) => a + (b - a) * t;
const clamp = (v) => Math.min(1, Math.max(0, v));

const circle = (x, y, r, wide = 1, tall = 1) => (px, py) =>
  (Math.hypot((px - x) / wide, (py - y) / tall) - r) * Math.min(wide, tall);

// From a to b, getting thinner.
function limb(ax, ay, ar, bx, by, br) {
  const dx = bx - ax, dy = by - ay, long = dx * dx + dy * dy || 1;
  return (px, py) => {
    const t = clamp(((px - ax) * dx + (py - ay) * dy) / long);
    return Math.hypot(px - ax - dx * t, py - ay - dy * t) - mix(ar, br, t);
  };
}

// Parts melt into each other over `k` px.
const melted = (parts, k) => (x, y) => parts.reduce((d, part) => {
  const e = part(x, y), h = Math.max(0, k - Math.abs(d - e)) / k;
  return Math.min(d, e) - h * h * k / 4;
}, 99);

function canvas(fx, p) {
  const solid = new Set();
  const c = {
    px(x, y, color) {
      x = Math.floor(x); y = Math.floor(y);
      solid.add(`${x},${y}`);
      p.px(x, -1 - y, fx.hex(color));
    },
    has: (x, y) => solid.has(`${Math.floor(x)},${Math.floor(y)}`),
    art(rows, x0, top, colors) {
      rows.forEach((row, i) => [...row].forEach((ch, k) => {
        if (ch !== ".") c.px(x0 + k, top - i, colors[ch]);
      }));
    },
    // Lit from above and a little from the front; the edge turned to the light is wet.
    // `clear`: see-through goo, dark in the middle and bright at the edges.
    mass(shape, color, { glint = () => false, clear = false, floor = 1 } = {}) {
      const inside = (x, y) => y >= floor && shape(x + 0.5, y + 0.5) < 0;
      for (let y = 0; y < 34; y++) {
        for (let x = -20; x < 20; x++) {
          if (!inside(x, y)) {
            if (inside(x - 1, y) || inside(x + 1, y) || inside(x, y - 1) || inside(x, y + 1)) c.px(x, y, color.OUTLINE);
            continue;
          }
          const edge = -shape(x + 0.5, y + 0.5), e = 0.6;
          const nx = shape(x + 0.5 + e, y + 0.5) - shape(x + 0.5 - e, y + 0.5), ny = shape(x + 0.5, y + 0.5 + e) - shape(x + 0.5, y + 0.5 - e);
          const light = (nx * 0.25 + ny) / (Math.hypot(nx, ny) + 0.001);
          let tone = y < 2 || (light < -0.1 && edge < 2) ? color.DEEP : color.RIM;
          if (clear) tone = edge < 1.1 ? color.LIGHT : edge < 2.6 || y < 3 ? color.RIM : color.DEEP;
          else if (light > 0.45 && edge < 1.7) tone = color.LIGHT;
          if (light > 0.7 && edge < 1.2 && glint(x, y)) tone = color.GLINT;
          c.px(x, y, tone);
        }
      }
    },
  };
  return c;
}

// --- the maw: low and long, almost only a mouth ------------------------------

const maw = foe((c, s) => {
  const jaw = 1 + 3.6 * s.bite, top = 8.2 + 2.4 * s.bite + s.rise, r = s.reach, a = s.wave;
  c.mass(melted([
    circle(3.4 + r, top, 4.4, 1.3, 0.8), circle(-3 + r * 0.35 + 0.5 * Math.sin(a - 1), 5.2 + s.rise * 0.6, 5.4),
    circle(4 + r * 0.8, 2, 3.4, 1.7, 0.8),
    limb(-6 + r * 0.3, 7, 2, -9.5 + s.spine[0], 9 + Math.sin(a) + s.spine[1], 0.3),
    limb(-3 + r * 0.4, 9, 1.8, -5.5 + s.spine[0], 13 + Math.sin(a - 0.6) + s.spine[1], 0.3),
    limb(s.back, 0.9, 1, s.front, 0.9, 1.2),
  ], 2.4), MAW, { glint: (x) => x > -3 + r && x < 1 + r });
  // The mouth widens to the front.
  const mid = top - 3.6 - jaw / 2 + 0.6, x0 = Math.round(r);
  for (let x = -2; x < 9; x++) {
    const h = jaw * (0.45 + 0.055 * (x + 2)), up = Math.round(mid + h / 2), down = Math.max(1, Math.round(mid - h / 2));
    for (let y = down; y <= up; y++) if (c.has(x0 + x, y) || x > 4) c.px(x0 + x, y, x > 1 ? "#3f0d18" : "#1a070d");
    if (x % 2 === 0 && x > -1) {
      c.px(x0 + x, up, "#e9e2c8");
      if (h > 3 && x > 1) c.px(x0 + x, up - 1, "#e9e2c8");
    } else if (x > -1 && h > 1.6) c.px(x0 + x, down, "#cfc6a6");
  }
  const ey = Math.round(top);
  for (const [x, y] of [[0, 0], [3, 1], [6, 0]]) {
    if (s.eyes === "shut") {
      c.px(x0 + x, ey + y, MAW.OUTLINE);
      c.px(x0 + x + 1, ey + y, MAW.OUTLINE);
      continue;
    }
    c.px(x0 + x, ey + y, MAW.EYE_CORE);
    c.px(x0 + x + 1, ey + y, s.eyes === "wide" ? MAW.EYE_CORE : MAW.EYE);
    if (s.eyes === "wide") c.px(x0 + x, ey + y + 1, MAW.EYE);
  }
}, poses(
  (t) => {
    const a = t * TAU;
    return { wave: a, bite: 0.22 + 0.22 * Math.sin(a), reach: 0.6 * Math.sin(a - 0.6), rise: 0, spine: [0, 0], back: -10 + Math.sin(a - 2), front: 9.6 + 0.7 * Math.sin(a), eyes: "open" };
  },
  // Pulls back like a spring, the mouth opens and the spines stand up.
  (t) => {
    const u = clamp(t * 1.6), shake = t > 0.5 ? (Math.round(t * 7) % 2 ? 0.7 : -0.3) : 0;
    return { wave: 0, bite: mix(0.1, 1, u), reach: mix(0, -3.4, u) + shake, rise: mix(0, -0.8, u), spine: [2 * u, 2.2 * u], back: mix(-10, -10.6, u), front: mix(9.6, 6.5, u), eyes: "wide" };
  },
  // Thrown forward with the mouth open, which snaps shut on the fourth drawing.
  (t) => {
    const shut = t > 0.4;
    const u = clamp((t - 0.43) / 0.57);
    return { wave: 0, bite: shut ? 0.15 * u : 1.25, reach: shut ? mix(5, 0.5, u * u) : 4.6, rise: shut ? mix(-1.4, 0, u) : 0.8, spine: shut ? [mix(-1, 0, u), 0] : [-2.4, -1.4], back: shut ? mix(-7.5, -10, u) : -8, front: mix(12.5, 9.6, u), eyes: shut ? "open" : "wide" };
  },
  (t) => {
    const shake = Math.round(Math.sin(t * TAU + 0.4));
    return { wave: t * TAU, bite: 0.9, reach: -1.6 + 0.6 * shake, rise: 0.6, spine: [-shake, 1.6], back: -9.4, front: 8.6, eyes: "shut" };
  },
));

// --- the bones: clear goo that swallowed somebody and spits him out in pieces --

const SKULL = [".bbbb.", "bbbbbb", "bkkbkk", "bkgbkg", "sbbkbb", ".sbbbb"];
const SKULL_LIT = [".bbbb.", "bbbbbb", "bggbgg", "bgybgy", "sbbkbb", ".sbbbb"];
const JAW = [".b.b.b"];
const bones = foe((c, s) => {
  const a = s.wave, lean = s.lean, shapes = [
    circle(lean, 7.4 + s.tall * 0.5, 7.6 + s.tall * 0.25), circle(0, 3, 8, 1.12, 0.55),
    limb(-8.4 + Math.sin(a - 2), 0.9, 1.1, 8.4 + Math.sin(a - 0.8), 0.9, 1.2)];
  // The arm of goo that throws.
  if (s.arm) shapes.push(limb(lean + s.arm[0] * 0.3, 11, 3, lean + s.arm[0], s.arm[1], 1.3));
  const shape = melted(shapes, 3);
  c.mass(shape, BONES, { clear: true, glint: (x) => x > -5 + lean && x < lean });
  const color = { b: BONE, s: BONE_SHADE, k: "#071314", g: BONES.EYE, y: BONES.EYE_CORE };
  const x = Math.round(-1 + s.skull[0]), y = Math.round(12 + s.skull[1]);
  c.art(s.lit ? SKULL_LIT : SKULL, x, y, color);
  c.art(JAW, x, y - 7 - s.gape, color);
  if (s.loose) {
    c.art(["s..", ".s.", "..s"], -6 + Math.round(0.6 * Math.sin(a - 2.4)), 8, color);
    c.art(["b...", ".bb.", "...b"], 2 - Math.round(0.6 * Math.sin(a)), 4, color);
  } else c.art(["b...", ".bb.", "...b"], -3, 4, color);
  if (s.held) c.art(["bb..", "sbb.", "..bb", "..sb"], Math.round(lean + s.arm[0]) - 2, Math.round(s.arm[1]) + 3, color);
  for (const [bx, phase] of [[-4, 0], [5, 0.5]]) {  // bubbles that rise
    const by = 3 + 9 * ((a / TAU + phase) % 1);
    if (shape(bx + 0.5, by + 0.5) < -1.5) c.px(bx, by, "#8fd6bd");
  }
}, poses(
  (t) => {
    const a = t * TAU;
    return { wave: a, lean: 1.1 * Math.sin(a), tall: 0.7 * Math.cos(a), skull: [0.9 * Math.sin(a - 1.2), 0.8 * Math.cos(a - 1)], gape: 0, loose: true };
  },
  // A bone climbs up its back into an arm of goo, and the eyes light up.
  (t) => {
    const u = clamp(t * 1.5), shake = t > 0.6 ? (Math.round(t * 7) % 2 ? 0.6 : -0.6) : 0;
    return { wave: t * TAU, lean: -1.6 * u + shake, tall: 0.6 - 0.8 * u, skull: [-0.4 * u + shake, 0.4 * u], gape: Math.round(u), arm: [mix(-3, -8, u), mix(10, 17.5, u)], held: true, lit: t > 0.4 };
  },
  // The arm whips over the head: the bone leaves on the first drawing.
  (t) => {
    const u = clamp(t * 2.6), back = clamp((t - 0.45) / 0.55);
    return { wave: t * TAU, lean: mix(2.6 * u, 0, back), tall: mix(-0.8, 0.4, back), skull: [mix(1.6, 0, back), mix(-1, 0, back)], gape: back < 0.5 ? 1 : 0, arm: back < 0.75 ? [mix(mix(4, 11.5, u), 5, back), mix(mix(18, 11, u), 9, back)] : null, lit: t < 0.5, loose: back >= 0.75 };
  },
  (t) => {
    const shake = Math.round(Math.sin(t * TAU + 0.4));
    return { wave: t * TAU, lean: -0.8 + 0.6 * shake, tall: 1.2, skull: [-1 + shake, 1], gape: 1, loose: true };
  },
));

// --- the tar: a hunched head with a crest, burning eyes and a torn mouth -------

const TAR_EYES = { open: ["ee....", ".ece.e", "..e.c."], hurt: ["e....e", ".ee.e.", "e....e"], wide: ["ee...e", "ecce.c", ".ee.ec"] };
const tar = foe((c, s) => {
  const [hx, hy] = s.head, f = s.lift;  // `lift`: off the ground, the skirt trails behind
  const shape = melted([
    circle(hx, hy, 4.1),
    limb(hx - 0.5, hy, 3.8, s.hump[0], s.hump[1], 4.8),
    limb(s.hump[0], s.hump[1], 4.4, -f * 2, 2.6 + f, 5.6 - f * 1.6),
    limb(hx - 1.5, hy + 1.8, 2.4, s.crest[0], s.crest[1], 0.5),
    limb(s.hump[0] - 2.5, s.hump[1] + 1, 1.8, s.spine[0], s.spine[1], 0.2),
    limb(s.back, 0.8 + f, 1.1, s.front, 0.8 + f, 1.2),
    circle(-5.4 + 0.6 * Math.sin(s.wave), 1.8 + f, 2.3 + 0.5 * Math.cos(s.wave)),
    circle(5 - f * 5 + 0.6 * Math.sin(s.wave + 2), 1.5 + f, 2 + 0.5 * Math.cos(s.wave + 2)),
  ], 3);
  c.mass(shape, TAR, { glint: (x, y) => x > hx - 3 && x < hx + 1 && y > 9 });
  for (const [x, phase] of [[-5, 0], [-2, 0.55], [7, 0.3]]) {  // drops that run down its back
    const y = Math.round(7 - 6 * ((s.wave / TAU + phase) % 1));
    if (y > 0 && shape(x + 0.5, y + 0.5) < 0 && shape(x + 0.5, y + 1.5) < 0) {
      c.px(x, y + 1, TAR.LIGHT);
      c.px(x, y, TAR.GLINT);
    }
  }
  const x0 = Math.round(hx) - 1, eyes = Math.round(hy) + 1, open = Math.round(s.mouth), top = eyes - 4;
  for (let x = -1; x < 6; x++) {
    const depth = open - (x === -1 || x === 5 ? 1 : 0) + (x === 2 ? 1 : 0);
    for (let y = 0; y < depth; y++) if (c.has(x0 + x, top - y) && top - y > 0) c.px(x0 + x, top - y, "#0e0a16");
    if (depth > 0 && x % 2 === 0 && top > 0) c.px(x0 + x, top, "#c9c2b4");
    if (depth > 2 && x % 2 !== 0 && top - depth + 1 > 0) c.px(x0 + x, top - depth + 1, "#c9c2b4");
  }
  c.art(TAR_EYES[s.eyes], x0, eyes, { e: TAR.EYE, c: TAR.EYE_CORE });
}, poses(
  (t) => {
    const a = t * TAU, reach = Math.sin(a), rise = Math.cos(a);
    return {
      head: [2.1 + 0.9 * reach, 9.6 + 0.7 * rise], hump: [-1 + 0.4 * reach, 6.2 + 0.5 * rise],
      front: 7.4 + Math.sin(a - 0.9), back: -7.6 + Math.sin(a - 2.2),
      crest: [-4.6 - 0.9 * Math.sin(a - 1.1), 14 + 0.7 * Math.cos(a - 1.3)], spine: [-6.6 - 0.7 * Math.sin(a - 1.7), 8 + 0.7 * Math.cos(a - 2)],
      mouth: 1.7 + 0.8 * Math.cos(a + 0.6), wave: a, eyes: "open", lift: 0,
    };
  },
  // Flattens into a puddle with a face, wound up.
  (t) => {
    const u = clamp(t * 1.5), shake = t > 0.6 ? (Math.round(t * 7) % 2 ? 0.6 : -0.6) : 0;
    return {
      head: [mix(2.1, 0.8, u) + shake, mix(9.6, 6, u)], hump: [mix(-1, -2, u), mix(6.2, 3.6, u)], front: mix(7.4, 10.6, u), back: mix(-7.6, -10.6, u),
      crest: [mix(-4.6, -7, u) + shake, mix(14, 9.6, u)], spine: [mix(-6.6, -9.4, u), mix(8, 5.4, u)], mouth: mix(1.7, 1, u), wave: 0, eyes: "wide", lift: 0,
    };
  },
  // In the air: stretched, screaming, the skirt pulled behind.
  (t) => {
    const w = Math.sin(t * TAU * 2);
    return {
      head: [4, 12.4], hump: [0, 8], front: 1.5 + 0.6 * w, back: -7 + 0.6 * w, crest: [-4.4, 14.6 + w], spine: [-8.4, 8.4 - w], mouth: 3.6, wave: t * TAU, eyes: "wide", lift: 1.8,
    };
  },
  (t) => {
    const shake = Math.sin(t * TAU);
    return {
      head: [0.4 + 0.5 * shake, 10.4], hump: [-0.6, 6], front: 7, back: -7, crest: [-1.6 + 1.6 * shake, 15.2], spine: [-7.2, 10 + shake], mouth: 4, wave: t * TAU, eyes: "hurt", lift: 0,
    };
  },
));

// --- the wraith: a hood with nobody inside ------------------------------------

// The head is the drawing made with PixelLab, with brighter eyes; the rags below are new.
const HOOD = [
  "..........####..........",
  "........##aaab##........",
  ".......#aaaabddb#.......",
  "......#aaaafabaff#......",
  ".....#aabaab#aaaaff#....",
  "....#aibahbhbaabaab#....",
  "....#aiaihaaakaaabb#....",
  "....#iiiiabbkmniaaai#...",
  "...#iphi#abkmnrsiani#...",
  "...#iiii#bb#uvrrsirn#...",
  "...#ipii#ab#unnvnrnb#...",
  "...#iiii#ab#knvnvEnk#...",
  "....#ipi#ia##Eekvnh#....",
  "....#iii#ihi#kknkih#....",
  ".....#ip#ihh####iii#....",
];
const HOOD_COLORS = { "#": WRAITH.OUTLINE, a: "#423949", b: "#433a49", d: WRAITH.GLINT, e: "#000002", f: "#6a586d", h: "#362d3d", i: WRAITH.DEEP, k: "#1d1022", m: "#391e3d", n: "#4a0a22", p: "#2c1a30", r: WRAITH.EYE, s: "#8a1c34", u: "#482449", v: "#660625", E: WRAITH.EYE_CORE };
const RAGS = [[-7, 9, 2.1], [-3.4, 12, 2.4], [0.6, 10, 2.2], [4.2, 11, 2], [7, 7, 1.5]];
const wraith = foe((c, s) => {
  // The rags: each hangs from the hood and its tip is late.
  const base = 13 + s.up, shapes = [];
  for (const [i, [x, long, r]] of RAGS.entries()) {
    const late = i * 0.7, len = long * s.long, sway = (k) => s.sway * k * Math.sin(s.wave - k * 2.2 - late) - s.drag * k * k;
    const at = (k) => [x + s.slant * (1 - k) * 0 + sway(k), base - len * k];
    const mid = at(0.5), tip = at(1);
    shapes.push(limb(x, base + 1, r, mid[0], mid[1], r * 0.75), limb(mid[0], mid[1], r * 0.75, tip[0], Math.max(tip[1], 1.4), 0.3));
  }
  c.mass(melted(shapes, 1.2), { ...WRAITH, RIM: "#2a1d31", LIGHT: "#4e4659" }, { floor: 1 });
  HOOD.forEach((row, i) => {
    // Leaning forward, the top goes ahead.
    const shift = Math.round(s.slant * (1 - i / HOOD.length) + s.x);
    [...row].forEach((ch, k) => {
      if (ch === ".") return;
      let color = HOOD_COLORS[ch];
      if (s.eyes === "wide" && (ch === "s" || ch === "v")) color = WRAITH.EYE;
      if (s.eyes === "wide" && ch === "r") color = WRAITH.EYE_CORE;
      if (s.eyes === "shut" && (ch === "r" || ch === "E")) color = "#8a1c34";
      c.px(k - 12 + shift, base + 14 - i, color);
    });
  });
}, poses(
  (t) => ({ wave: t * TAU, up: Math.round(0.5 * Math.sin(t * TAU)), long: 1, sway: 2.2, drag: 1.5, slant: 0, x: 0, eyes: "open" }),
  // Rises, gathers its rags and its eyes blaze.
  (t) => {
    const u = clamp(t * 1.5), shake = t > 0.5 ? (Math.round(t * 7) % 2 ? 1 : -1) : 0;
    return { wave: t * TAU, up: Math.round(3 * u), long: 1 - 0.25 * u, sway: 1.2, drag: -1.5 * u, slant: -2 * u, x: shake * 0.6, eyes: t > 0.25 ? "wide" : "open" };
  },
  (t) => ({ wave: t * TAU * 2, up: 0, long: 0.95, sway: 1.4, drag: 7.5, slant: 3.4, x: 1, eyes: "wide" }),
  (t) => ({ wave: t * TAU, up: 1, long: 1, sway: 3, drag: -2, slant: -2.4, x: Math.round(Math.sin(t * TAU + 0.4)), eyes: "shut" }),
));

/** Every body: its sheet is <name>_body.png. */
export const FOES = { maw, bones, tar, wraith };
