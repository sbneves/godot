// The wind spell where it meets the ground or a wall: the air rolls away to both
// sides. Made for this game with pixelfx's drawing tools. The surface is at y = 0
// and `half` px wide to each side; up is away from it.

export const duration = 0.4;
export const seed = 3;

const PALETTE = ["#4aa3d0", "#73d0ee", "#a9ebfa", "#dcfbff", "#ffffff"];

export function create(fx, half) {
  const { Particles, P, Rng, hex, ease } = fx;
  const C = PALETTE.map(hex), rng = new Rng(seed);
  const ps = new Particles({ rng });
  for (let i = 0; i < half * 0.9; i++) {
    const side = i % 2 ? 1 : -1;
    ps.spawn(P.VAPOUR, side * rng.range(0, half * 0.3), -rng.range(1, 3), side * half * rng.range(1, 3.4), -half * rng.range(0, 0.5),
      rng.range(0.18, 0.36), rng.pick([C[1], C[2], C[3]]), 1.2 + half * rng.range(0.04, 0.1));
  }
  for (let i = 0; i < half * 0.4; i++) {
    const side = i % 2 ? 1 : -1;
    ps.spawn(P.FLAKE, side * 2, -2, side * half * rng.range(1.2, 3), -half * rng.range(0.4, 1.6), rng.range(0.18, 0.34), rng.pick([C[3], C[4]]), 1);
  }
  let t = 0;
  return {
    update(dt) {
      t += dt;
      ps.update(dt);
    },
    draw(p) {
      ps.draw(p, "back");
      const u = t / 0.34;
      if (u < 1) {
        // A curl rolling away on each side, with its tail along the ground.
        const r = 2 + half * 0.13 * (1 - 0.3 * u), x = half * (0.2 + 0.58 * ease.outCubic(u));
        for (const [grow, color] of [[1, C[0]], [0, C[4]]]) {
          for (const side of [-1, 1]) {
            // Open at the bottom, towards the middle.
            const open = 2.6 - 1.6 * u;
            const [a, b] = side > 0 ? [-open, Math.PI / 2] : [Math.PI / 2, Math.PI + open];
            p.arc(side * x, -r - 1, r, 1.3 + grow * 1.4, a, b, color, 1.3 - u);
            p.line(side * x * (0.2 + 0.6 * u), -1, side * x, -1, color, 1.3 - u);
          }
        }
      }
      ps.draw(p, "front");
    },
  };
}
