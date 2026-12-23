// The burst of the wind spell: streaks of air that whirl out to the edge of the
// area, over puffs of mist. Made for this game with pixelfx's drawing tools.

export const duration = 0.5;
export const seed = 5;

const PALETTE = ["#2f6f9e", "#4aa3d0", "#73d0ee", "#a9ebfa", "#dcfbff", "#ffffff"];

export function create(fx, R) {
  const { Particles, Lights, P, Rng, hex, ease, clamp, TAU, WHITE } = fx;
  const C = PALETTE.map(hex), rng = new Rng(seed);
  const ps = new Particles({ rng }), lights = new Lights();
  const big = R / 52;
  for (let i = 0; i < 6 + 10 * big; i++) {
    const a = rng.range(0, TAU), v = R * rng.range(1.6, 3.4);
    ps.spawn(P.VAPOUR, 0, 0, Math.cos(a) * v, Math.sin(a) * v, rng.range(0.28, 0.46), rng.pick([C[2], C[3], C[4]]), 1.5 + R * rng.range(0.13, 0.2));
  }
  for (let i = 0; i < 5 + 13 * big; i++) {
    const a = rng.range(0, TAU), v = R * rng.range(1.5, 3.2);
    ps.spawn(P.FLAKE, 0, 0, Math.cos(a) * v, Math.sin(a) * v, rng.range(0.25, 0.46), rng.pick([C[3], C[4], C[5]]), rng.range(0.6, 1.5));
  }
  // Each streak follows a spiral; its tail is where it has just been.
  const streaks = [];
  const count = Math.round(5 + 5 * big);
  for (let i = 0; i < count; i++) {
    streaks.push({
      a: (i / count) * TAU + rng.range(-0.15, 0.15),
      reach: i % 2 ? rng.range(0.55, 0.72) : rng.range(0.84, 0.93),
      turn: rng.range(2, 2.7),
      tail: rng.range(0.1, 0.14),
      delay: i % 2 ? 0.03 : 0,
      width: i % 2 ? 0.7 : 1,
    });
  }
  const at = (s, t) => {
    const u = clamp((t - s.delay) / 0.34), r = R * (0.12 + (s.reach - 0.12) * ease.outCubic(u));
    const a = s.a + s.turn * ease.outQuad(u);
    return [Math.cos(a) * r, Math.sin(a) * r];
  };
  lights.add(0, 0, R * 0.9, C[2], 0.45, 0.3);
  lights.add(0, 0, R * 0.5, WHITE, 0.6, 0.09);
  let t = 0;
  return {
    update(dt) {
      t += dt;
      ps.update(dt);
      lights.update(dt);
    },
    draw(p) {
      ps.draw(p, "back");
      // Sickles of air: widest behind the head, thin at the tail. First a blue
      // edge, so they stand out from a bright sky, then the white body.
      for (const edge of [true, false]) {
        for (const s of streaks) {
          const life = clamp((t - s.delay) / 0.45);
          if (t <= s.delay || life >= 1) continue;
          const steps = Math.ceil(R * 1.5), tail = (s.tail + 0.16 * life) * (1 - 0.8 * life * life);
          const wide = (0.7 + 1.5 * big) * s.width * (1 - 0.6 * life * life);
          for (let i = steps; i >= 0; i--) {
            const v = i / steps, [x, y] = at(s, Math.max(s.delay, t - tail * v));
            const r = wide * Math.min(1, v * 6 + 0.35) * (1 - v);
            if (edge) p.circle(x, y, r + 0.8, C[v < 0.5 ? 1 : 2]);
            else if (r > 0.25) p.circle(x, y, r, v < 0.45 ? C[5] : C[4]);
          }
        }
      }
      ps.draw(p, "front");
      if (t < 0.03) p.circle(0, 0, R * 0.36, WHITE);
      // The edge of the area.
      const u = t / 0.34;
      if (u < 1) {
        const r = R * Math.min(1, 0.5 + 0.5 * ease.outCubic(Math.min(1, t / 0.1))) - 0.5;
        p.ring(0, 0, r, Math.max(1, (1 + big) * (1 - u)), u < 0.35 ? WHITE : u < 0.7 ? C[4] : C[3], Math.min(1, 1.6 - 1.5 * u));
        p.ring(0, 0, r - 1, 1, C[1], 0.8 - u);
        p.glowRing(0, 0, r, 4, C[2], 0.4 * (1 - u));
      }
      lights.draw(p);
    },
  };
}
