// What the enemies of foe_bodies.mjs throw and leave: the bone and its pieces, the snap of the
// jaws and the end of the wraith. Made for this game with pixelfx's drawing tools, no bigger than the
// enemy that they come from.

import { BONE, BONE_SHADE, BONES, MAW, WRAITH } from "./foe_bodies.mjs";

const TAU = Math.PI * 2;
const TURNS = 16;

/** One frame per turn, the first pointing right. The marrow glows, to be seen in the dark. */
export const shot = {
  duration: TURNS / 30,
  create(fx) {
    let t = 0;
    const { hex } = fx;
    return {
      update(dt) { t += dt; },
      draw(p) {
        const a = Math.floor(t * 30) / TURNS * TAU, ux = Math.cos(a), uy = Math.sin(a);
        const at = (along, side) => [along * ux - side * uy, along * uy + side * ux];
        // From the shaft to the knobs, in halves of a pixel so that no turn has holes.
        const inside = (x, y) => {
          const along = x * ux + y * uy, side = -x * uy + y * ux;
          return (Math.abs(along) < 4 && Math.abs(side) < 1.05)
            || [-1, 1].some((s) => [-1, 1].some((k) => Math.hypot(along - s * 4, side - k * 1.25) < 1.45));
        };
        for (let y = -8; y < 8; y++) {
          for (let x = -8; x < 8; x++) {
            const on = (dx, dy) => inside(x + dx + 0.5, y + dy + 0.5);
            if (on(0, 0)) p.px(x, y, hex(on(0, 1) ? BONE : BONE_SHADE));
            else if (on(1, 0) || on(-1, 0) || on(0, 1) || on(0, -1)) p.px(x, y, hex(BONES.OUTLINE));
          }
        }
        for (const along of [-1.4, 0, 1.4]) p.px(...at(along, 0), hex(along ? BONES.EYE : BONES.EYE_CORE));
      },
    };
  },
};

/** The bone breaks: a flash, splinters that fly and fall, and a little dust. */
export const shatter = {
  duration: 0.45,
  create(fx, seed) {
    const { Rng, clamp, hex } = fx, rng = new Rng(seed);
    const pieces = Array.from({ length: 7 }, (_, i) => {
      const a = (i + rng.range(0.1, 0.9)) / 7 * TAU, v = rng.range(45, 95);
      return { vx: Math.cos(a) * v, vy: Math.sin(a) * v - 25, turn: rng.range(0, TAU), spin: rng.range(-16, 16), long: rng.range(0.8, 2.2), life: rng.range(0.26, 0.44) };
    });
    let t = 0;
    return {
      update(dt) { t += dt; },
      draw(p) {
        if (t < 0.07) {
          for (let k = 0; k < 8; k++) {
            const a = k / 8 * TAU, from = 1 + t * 40, to = (k % 2 ? 4 : 7) - t * 10;
            for (let r = from; r < to; r += 0.5) p.px(Math.cos(a) * r, Math.sin(a) * r, hex(r < 3 ? "#ffffff" : BONES.EYE_CORE));
          }
        }
        for (const f of pieces) {
          if (t > f.life) continue;
          const drag = (1 - Math.exp(-5 * t)) / 5, x = f.vx * drag, y = f.vy * drag + 130 * t * t, a = f.turn + f.spin * t;
          const long = f.long * (1 - 0.5 * clamp(t / f.life));
          for (let r = -long; r <= long; r += 0.5) p.px(x + Math.cos(a) * r, y + Math.sin(a) * r, hex(r < 0 ? BONE_SHADE : BONE));
        }
      },
    };
  },
};

/** The jaws snap shut in front of the maw, which is on the left of x = 0: two rows of teeth
 * that meet, and the spit that flies out. */
export const bite = {
  duration: 0.3,
  create(fx) {
    const { clamp, ease, hex, Rng } = fx, rng = new Rng(4);
    const spit = Array.from({ length: 6 }, (_, i) => {
      const a = (i / 5 - 0.5) * 2.2;
      return { vx: Math.cos(a) * rng.range(45, 80), vy: Math.sin(a) * rng.range(50, 90), life: rng.range(0.16, 0.28) };
    });
    let t = 0;
    return {
      update(dt) { t += dt; },
      draw(p) {
        const shut = ease.inQuad(clamp(t / 0.07)), gone = clamp((t - 0.13) / 0.14);
        for (let x = 0; x < 13; x++) {
          // Curved like the mouth, wider at the front.
          const gap = (1 - shut) * (3 + x * 0.35), curve = 1.5 * Math.sin(x / 12 * Math.PI), tooth = x % 3 === 1 ? 3 : x % 3 === 2 ? 2 : 1;
          if (x / 13 < gone * 1.1) continue;
          for (let k = 0; k < tooth + 1; k++) {
            const color = hex(k === tooth ? MAW.GLINT : k ? "#e9e2c8" : "#ffffff");
            p.px(x, -1 - gap - curve - k + (tooth - 1), color);
            p.px(x, 1 + gap + curve + k - (tooth - 1), color);
          }
        }
        if (t > 0.06) {
          for (const s of spit) {
            const u = t - 0.06;
            if (u < s.life) p.px(8 + s.vx * u, s.vy * u + 160 * u * u, hex(u < s.life / 2 ? MAW.EYE_CORE : MAW.EYE));
          }
        }
      },
    };
  },
};

/** The wraith comes apart: the hood opens into rags of smoke that rise, and its eyes stay a
 * moment longer before they go out. The origin is the middle of its body. */
export const fade = {
  duration: 0.9,
  create(fx, seed) {
    const { Rng, clamp, ease, hex } = fx, rng = new Rng(seed);
    const puffs = Array.from({ length: 13 }, (_, i) => {
      const a = rng.range(0, TAU), r = 7 * Math.sqrt(rng.range(0, 1));
      return { x: Math.cos(a) * r, y: Math.sin(a) * r * 1.25, r: rng.range(2.6, 4.6), out: rng.range(4, 9), up: rng.range(5, 17), wave: rng.range(0, TAU), life: rng.range(0.45, 0.85), late: i % 3 * 0.03 };
    });
    let t = 0;
    return {
      update(dt) { t += dt; },
      draw(p) {
        const live = [];
        for (const f of puffs) {
          const u = clamp((t - f.late) / f.life);
          if (u >= 1) continue;
          const far = Math.hypot(f.x, f.y) || 1, push = f.out * ease.outCubic(u);
          live.push({ x: f.x + f.x / far * push + 1.6 * Math.sin(f.wave + u * 6) * u, y: f.y + f.y / far * push * 0.5 - f.up * u * u, r: f.r * (1 + 0.25 * ease.outCubic(clamp(u * 4))) * (1 - u * u) });
        }
        for (const [grow, color, up] of [[1, WRAITH.OUTLINE, 0], [0, WRAITH.DEEP, 0], [-1.1, WRAITH.RIM, 0.5], [-2.2, WRAITH.GLINT, 1.1]]) {
          for (const f of live) if (f.r + grow > 0.5) p.circle(f.x - (grow < 0 ? 0.4 : 0), f.y - up, f.r + grow, hex(color));
        }
        const open = t < 0.1 ? 1 : 1 - clamp((t - 0.32) / 0.2);
        if (open > 0) {
          for (const x of [1, 5]) {
            const y = -3 - 4 * ease.outCubic(clamp(t / 0.5));
            p.px(x, y, hex(WRAITH.EYE_CORE));
            if (open > 0.4) { p.px(x + 1, y, hex(WRAITH.EYE)); p.px(x, y + 1, hex(WRAITH.EYE)); }
            if (open > 0.8) p.px(x + 1, y + 1, hex(WRAITH.EYE));
          }
        }
      },
    };
  },
};
