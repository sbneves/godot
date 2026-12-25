// The dust that his hand and foot scrape off a wall while he slides down it: a small
// puff that is left behind, thins out and rises a little, and a few grains that fall.
// Made for this game with pixelfx's drawing tools. The wall is at x = 0, on the right.

export const duration = 0.4;

const PALETTE = ["#3f4650", "#6b737c", "#959b9f", "#c0c3c0"];

export function create(fx, seed) {
  const { Rng, hex, ease, clamp } = fx;
  const C = PALETTE.map(hex), rng = new Rng(seed);
  const puffs = Array.from({ length: 5 }, () => ({
    x: rng.range(-1.5, -0.5), y: rng.range(-3, 1), out: rng.range(0.5, 7), up: rng.range(2, 14),
    r: rng.range(1.1, 2.4), life: rng.range(0.24, 0.4),
  }));
  const grains = Array.from({ length: 3 }, () => ({
    x: -1, y: rng.range(-2, 2), vx: -rng.range(6, 22), vy: -rng.range(0, 25), life: rng.range(0.2, 0.38),
  }));
  let t = 0;
  return {
    update(dt) { t += dt; },
    draw(p) {
      for (const edge of [true, false]) {
        for (const puff of puffs) {
          const u = clamp(t / puff.life);
          if (u >= 1) continue;
          const x = puff.x - puff.out * ease.outCubic(u), y = puff.y - puff.up * ease.outCubic(u);
          const r = puff.r * (0.7 + 0.5 * ease.outCubic(clamp(u * 3))) * (1 - u * u);
          if (edge) p.circle(x, y + 0.6, r, C[1]);
          else if (r > 0.6) p.circle(x, y, r - 0.4, u < 0.45 ? C[3] : C[2]);
        }
      }
      for (const g of grains) {
        if (t < g.life) p.px(g.x + g.vx * t, g.y + g.vy * t + 160 * t * t, t < g.life / 2 ? C[3] : C[1]);
      }
    },
  };
}
