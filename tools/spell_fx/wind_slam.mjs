// The blow of an enemy thrown by the wind against a wall or another enemy: a white flash,
// a ring of air squeezed out along the wall and sharp streaks that fly away from it.
// Made for this game with pixelfx's drawing tools. The wall is at y = 0 and up is away from
// it; between two enemies (`wall` false) it goes to every side.

export const duration = 0.34;
export const KINDS = [
  { wall: true, size: 12, streaks: 6, seed: 2 },
  { wall: true, size: 18, streaks: 9, seed: 5 },
  { wall: false, size: 13, streaks: 8, seed: 8 },
];

const PALETTE = ["#2f6f9e", "#4aa3d0", "#73d0ee", "#a9ebfa", "#dcfbff", "#ffffff"];

export function create(fx, { wall, size, streaks, seed }) {
  const { Rng, hex, ease, clamp } = fx;
  const C = PALETTE.map(hex), rng = new Rng(seed);
  const arc = wall ? Math.PI : 2 * Math.PI;
  const rays = Array.from({ length: streaks }, (_, i) => ({
    angle: -(i + rng.range(0.25, 0.75)) / streaks * arc,
    reach: size * rng.range(0.95, 1.25), long: size * rng.range(0.45, 0.75), life: rng.range(0.2, 0.32),
  }));
  let t = 0;
  // From one point to the other, thicker in the middle.
  const streak = (p, x0, y0, x1, y1, w, color) => {
    const n = Math.ceil(Math.hypot(x1 - x0, y1 - y0)) + 1;
    for (let i = 0; i <= n; i++) {
      const v = i / n, r = w * Math.sin(Math.PI * (0.15 + 0.75 * v));
      if (r > 0.25) p.circle(x0 + (x1 - x0) * v, y0 + (y1 - y0) * v, r, color);
    }
  };
  return {
    update(dt) { t += dt; },
    draw(p) {
      const ring = clamp(t / 0.26);
      for (const edge of [true, false]) {
        if (ring < 1) {
          // Flat against the wall; round between two enemies.
          const rx = size * (0.3 + 0.55 * ease.outCubic(ring)), ry = rx * (wall ? 0.42 : 0.9);
          const w = (size > 15 ? 1.5 : 1.2) * (1 - ring);
          for (let i = 0; i < 90; i++) {
            const a = -i / 90 * arc, x = Math.cos(a) * rx, y = Math.sin(a) * ry;
            // Broken up as it thins out.
            if (ring > 0.55 && (i + seed) % 12 < 12 * (ring - 0.4)) continue;
            if (edge) p.circle(x, y, w + 0.7, C[1]);
            else p.circle(x, y, w, ring < 0.5 ? C[5] : C[3]);
          }
        }
        for (const ray of rays) {
          const u = clamp(t / ray.life);
          if (u >= 1) continue;
          const far = ray.reach * (0.3 + 0.7 * ease.outCubic(u)), near = Math.max(0, far - ray.long * (1 - u));
          const x = Math.cos(ray.angle), y = Math.sin(ray.angle), w = 1.5 * (1 - u);
          streak(p, x * near, y * near, x * far, y * far, edge ? w + 0.7 : w, edge ? C[2] : u < 0.6 ? C[5] : C[4]);
        }
      }
      const flash = clamp(t / 0.08);
      if (flash < 1) {
        p.circle(0, wall ? -1 : 0, size * 0.42 * (1 - 0.5 * flash) + 1, C[3]);
        p.circle(0, wall ? -1 : 0, size * 0.42 * (1 - 0.5 * flash), C[5]);
      }
    },
  };
}
