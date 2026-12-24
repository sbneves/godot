// The cone of the wind spell: crescents of air that race from the knight to the
// far side of the cone, over puffs of mist. Made for this game with pixelfx's drawing tools.
// Drawn blowing to the right, from the tip at 0, 0.

export const duration = 0.43;
export const seed = 11;
// How far the wind has got after t seconds, as a part of the length. The game
// throws the enemies at this pace: front() in player/wind_cone.gd is the same.
const FRONT_TIME = 0.216;
const front = (t, ease) => 0.1 + 0.9 * ease.outCubic(Math.min(1, t / FRONT_TIME));

const PALETTE = ["#2f6f9e", "#4aa3d0", "#73d0ee", "#a9ebfa", "#dcfbff", "#ffffff"];

export function create(fx, length, half) {
  const { Particles, Lights, P, Rng, hex, ease } = fx;
  const C = PALETTE.map(hex), rng = new Rng(seed);
  const ps = new Particles({ rng }), lights = new Lights();
  const big = (length - 36) / 60;
  const spray = (kind, count, colors, size) => {
    for (let i = 0; i < count; i++) {
      const a = half * rng.range(-0.8, 0.8), from = length * rng.range(0, 0.25), v = length * rng.range(1.4, 3.2);
      ps.spawn(kind, Math.cos(a) * from, Math.sin(a) * from, Math.cos(a) * v, Math.sin(a) * v,
        rng.range(0.2, 0.4), rng.pick(colors), size());
    }
  };
  spray(P.VAPOUR, 16 + 26 * big, [C[2], C[3], C[4]], () => 2 + length * rng.range(0.05, 0.1));
  spray(P.FLAKE, 6 + 14 * big, [C[3], C[4], C[5]], () => rng.range(0.6, 1.5));
  // Crescents of air that fly out one after the other, spread over the cone and
  // growing as it opens. In between, a few loose streaks.
  const gusts = [], streaks = [];
  const count = Math.round(5 + 4 * big);
  for (let i = 0; i < count; i++) {
    gusts.push({
      a: half * (0.68 * (((i * 0.618) % 1) * 2 - 1)),
      open: half * rng.range(0.26, 0.38),
      reach: rng.range(0.86, 0.97),
      delay: 0.17 * i / count,
      width: rng.range(0.75, 1.1),
    });
  }
  for (let i = 0; i < 3 + 3 * big; i++) {
    streaks.push({ a: half * rng.range(-0.85, 0.85), reach: rng.range(0.7, 0.95), wave: rng.range(-2, 2) * (1 + big), delay: rng.range(0, 0.09) });
  }
  lights.add(length * 0.25, 0, length * 0.4, C[2], 0.4, 0.25);
  let t = 0;
  return {
    update(dt) {
      t += dt;
      ps.update(dt);
      lights.update(dt);
    },
    draw(p) {
      ps.draw(p, "back");
      // First a blue edge, so they stand out from a bright sky, then the white.
      for (const edge of [true, false]) {
        for (const s of streaks) {
          const u = (t - s.delay) / 0.3;
          if (u <= 0 || u >= 1) continue;
          const head = length * s.reach * ease.outCubic(u), tail = head * (0.45 + 0.5 * u);
          for (let r = tail; r <= head; r += 0.5) {
            const side = s.wave * Math.sin(r / length * 7);
            const x = Math.cos(s.a) * r - Math.sin(s.a) * side, y = Math.sin(s.a) * r + Math.cos(s.a) * side;
            if (edge) p.circle(x, y, 1.1, C[2]);
            else p.dot(x, y, C[4]);
          }
        }
        for (const g of gusts) {
          const u = (t - g.delay) / 0.27;
          if (u <= 0 || u >= 1) continue;
          const r = length * (0.1 + (g.reach - 0.1) * ease.outCubic(Math.min(1, u * 1.25)));
          const wide = (1 + 1.2 * big) * g.width * (1 - 0.85 * u * u), steps = Math.ceil(r * g.open * 4) + 4;
          // Thick in the middle and pointed, with the tips swept back.
          for (let i = 0; i <= steps; i++) {
            const v = 2 * i / steps - 1, w = wide * (1 - v * v), back = r * (1 - 0.09 * v * v);
            const x = Math.cos(g.a + g.open * v) * back, y = Math.sin(g.a + g.open * v) * back;
            if (edge) p.circle(x - Math.cos(g.a) * 0.8, y - Math.sin(g.a) * 0.8, w + 0.9, C[Math.abs(v) < 0.6 ? 1 : 2]);
            else if (w > 0.3) p.circle(x, y, w, u < 0.65 ? C[5] : C[4]);
          }
        }
      }
      ps.draw(p, "front");
      // The edge of the area, opening with the front of the wind.
      const u = t / 0.32;
      if (u < 1) {
        const r = length * front(t, ease);
        const alpha = Math.min(1, 1.5 - 1.5 * u);
        for (const side of [-1, 1]) {
          const a = side * (half - 0.8 / length);
          p.line(3 * Math.cos(a), 3 * Math.sin(a), r * Math.cos(a), r * Math.sin(a), u < 0.4 ? C[4] : C[3], 0.7 * alpha);
        }
        p.arc(0, 0, r - 0.8, 1.2, -half, half, u < 0.4 ? C[4] : C[3], 0.8 * alpha);
      }
      lights.draw(p);
    },
  };
}
