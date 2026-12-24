// The wind spell where it meets the ground or a wall: two low waves of air that
// roll away to both sides, up to the end of the strip it affects. Made for this
// game with pixelfx's drawing tools. The surface is at y = 0, `reach` px wide to
// each side; up is away from it, and nothing gets higher than `height`.

export const duration = 0.43;
export const seed = 3;

const PALETTE = ["#2f6f9e", "#4aa3d0", "#73d0ee", "#a9ebfa", "#dcfbff", "#ffffff"];

export function create(fx, reach, height) {
  const { Particles, P, Rng, hex, ease, clamp } = fx;
  const C = PALETTE.map(hex), rng = new Rng(seed);
  const ps = new Particles({ rng });
  const big = (reach - 18) / 34;
  for (let i = 0; i < 12 + 22 * big; i++) {
    const side = i % 2 ? 1 : -1;
    ps.spawn(P.VAPOUR, side * reach * rng.range(0, 0.3), -height * rng.range(0.05, 0.35), side * reach * rng.range(0.8, 3.4), -height * rng.range(0, 0.4),
      rng.range(0.2, 0.4), rng.pick([C[2], C[3], C[4]]), 1.2 + height * rng.range(0.1, 0.24));
  }
  for (let i = 0; i < 6 + 12 * big; i++) {
    const side = i % 2 ? 1 : -1;
    ps.spawn(P.FLAKE, side * 2, -height * rng.range(0.1, 0.7), side * reach * rng.range(1.4, 3), -height * rng.range(0, 0.6), rng.range(0.2, 0.36), rng.pick([C[4], C[5]]), 1);
  }
  // Two waves on each side: a big one in front and a smaller one after it.
  const waves = [{ delay: 0, size: 1, end: 0.97 }, { delay: 0.08, size: 0.65, end: 0.66 }];
  let t = 0;
  return {
    update(dt) {
      t += dt;
      ps.update(dt);
    },
    draw(p) {
      ps.draw(p, "back");
      for (const edge of [true, false]) {
        for (const wave of waves) {
          const u = clamp((t - wave.delay) / 0.34);
          if (t <= wave.delay || u >= 1) continue;
          // The first wave is the front of the wind, and the game throws the
          // enemies at its pace: front() in player/wind_splash.gd.
          const front = reach * wave.end * (0.25 + 0.75 * ease.outCubic(u));
          const tall = (height - 1.5) * wave.size * (0.55 + 0.45 * Math.sin(Math.PI * Math.min(1, 0.25 + u))) * (1 - 0.35 * u);
          const wide = (0.8 + 1.1 * big) * wave.size * (1 - 0.7 * u * u);
          // A crest that leans forward and curls at the top, with a tail along
          // the ground behind it. v: 0 at the tail, 1 at the tip of the curl.
          for (let i = 0; i <= 40 + reach; i++) {
            const v = i / (40 + reach);
            let x, y;
            if (v < 0.45) {
              const k = v / 0.45;
              x = front - tall * 0.5 - (1 - k) * front * 0.55 * (1 - u * 0.4);
              y = -tall * 0.12 * k * k;
            } else {
              const a = Math.PI / 2 - (v - 0.45) / 0.55 * 4.1, r = tall / 2;
              x = front - r + Math.cos(a) * r;
              y = -r + Math.sin(a) * r;
            }
            const w = wide * Math.min(1, v * 2.5) * (v > 0.8 ? (1 - v) * 5 : 1);
            for (const side of [-1, 1]) {
              if (edge) p.circle(side * x, y - 0.8, w + 0.8, C[v > 0.45 ? 1 : 2]);
              else if (w > 0.25) p.circle(side * x, y - 0.8, w, u < 0.65 ? C[5] : C[4]);
            }
          }
        }
      }
      ps.draw(p, "front");
    },
  };
}
