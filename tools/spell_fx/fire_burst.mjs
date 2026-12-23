// The burst of the fire spell: balls of flame that merge into one cloud, cool
// down from white to red and leave a little smoke. The way a ball cools down its
// ramp and the smoke follow pixelfx's explosions, adapted there from Sprite Fusion's
// open-source explosion (https://www.spritefusion.com/pixel-art-vfx/explosion),
// MIT License, Copyright (c) 2026 Hugo Duprez.

export const duration = 0.6;
export const seed = 11;

/** From white-hot to smouldering. */
const RAMP = ["#ffffff", "#fff3a6", "#ffe26b", "#ffc23d", "#ff8a2a", "#f2561d", "#c9281f", "#8a1f17"];

export function create(fx, R) {
  const { Particles, Lights, P, Rng, hex, flare, clamp, ease, TAU, WHITE } = fx;
  const C = RAMP.map(hex), rng = new Rng(seed);
  const ps = new Particles({ rng, sparks: [WHITE, C[1], C[2], C[5]] }), lights = new Lights();
  const big = R / 52;
  const balls = [];
  const ball = (a, reach, size, life, delay) => balls.push({
    ca: Math.cos(a), sa: Math.sin(a), reach: Math.min(reach, R - size * 0.8), size, life, delay,
    heat: rng.range(-0.06, 0.1),
  });
  // Big ones near the edge, more in the middle, and small ragged ones between.
  const rim = Math.round(8 + 5 * big);
  for (let i = 0; i < rim; i++) {
    ball((i / rim) * TAU + rng.range(-0.25, 0.25), R * rng.range(0.6, 0.85), R * rng.range(0.17, 0.27), rng.range(0.28, 0.42), 0);
  }
  for (let i = 0; i < 8 + 6 * big; i++) {
    ball(rng.range(0, TAU), R * rng.range(0.1, 0.5), R * rng.range(0.2, 0.3), rng.range(0.26, 0.42), rng.range(0, 0.03));
  }
  for (let i = 0; i < 8 + 14 * big; i++) {
    ball(rng.range(0, TAU), R * rng.range(0.75, 1), R * rng.range(0.06, 0.13), rng.range(0.2, 0.46), rng.range(0, 0.04));
  }
  for (let i = 0; i < 4 + 7 * big; i++) {
    const a = rng.range(0, TAU), d = R * rng.range(0.1, 0.65);
    ps.spawn(P.SMOKE, Math.cos(a) * d, Math.sin(a) * d, Math.cos(a) * 8, Math.sin(a) * 8 - 14, rng.range(0.24, 0.34), "#b0a09c", 1.5 + R * 0.13, rng.range(0.16, 0.24));
  }
  for (let i = 0; i < 8 + 18 * big; i++) {
    const a = rng.range(0, TAU), v = R * rng.range(3, 7);
    ps.spawn(P.MOTE, 0, 0, Math.cos(a) * v, Math.sin(a) * v, rng.range(0.14, 0.3), rng.pick([C[1], C[2], C[4]]), 1);
  }
  for (let i = 0; i < 5 + 12 * big; i++) {
    const a = rng.range(0, TAU), v = R * rng.range(0.6, 1.6);
    ps.spawn(P.EMBER, Math.cos(a) * R * 0.4, Math.sin(a) * R * 0.4, Math.cos(a) * v, Math.sin(a) * v, rng.range(0.35, 0.58), C[3], 1);
  }
  lights.add(0, 0, R, C[4], 0.8, 0.35);
  lights.add(0, 0, R * 0.6, WHITE, 0.7, 0.09);
  let t = 0;

  // The balls in three passes (rim, body, heart), so neighbours merge.
  const drawBalls = (p) => {
    const live = [];
    for (const b of balls) {
      const u = (t - b.delay) / b.life;
      if (u <= 0 || u >= 1) continue;
      const out = b.reach * ease.outCubic(clamp((t - b.delay) / 0.2)), rise = 7 * big * u * u;
      live.push({
        x: b.ca * out, y: Math.max(b.sa * out - rise, -R + b.size * 0.5),
        r: b.size * (0.6 + 0.4 * clamp(u * 6)) * (u < 0.45 ? 1 : 1 - ease.inQuad((u - 0.45) / 0.55)),
        i: Math.min(5, Math.floor(clamp(Math.pow(u, 0.75) + b.heat + 0.12 * (b.reach / R)) * 6.5)),
      });
    }
    for (const b of live) if (b.r > 0.5) p.circle(b.x, b.y, b.r, C[Math.min(7, b.i + 2)]);
    for (const b of live) if (b.r > 0.9) p.circle(b.x - b.r * 0.08, b.y - b.r * 0.12, b.r * 0.8, C[b.i]);
    for (const b of live) if (b.r > 1.8 && b.i < 5) p.circle(b.x - b.r * 0.2, b.y - b.r * 0.26, b.r * 0.42, C[Math.max(0, b.i - 2)]);
  };

  return {
    update(dt) {
      t += dt;
      ps.update(dt);
      lights.update(dt);
    },
    draw(p) {
      ps.draw(p, "back");
      drawBalls(p);
      ps.draw(p, "front");
      if (t < 0.03) {
        p.circle(0, 0, R * 0.55, C[1]);
        p.circle(0, 0, R * 0.46, WHITE);
      }
      if (t < 0.14) flare(p, 0, 0, R * 0.95 * (1 - t / 0.14), 1 - t / 0.14, [...C].reverse());
      // The edge of the area.
      const u = t / 0.36;
      if (u < 1) {
        const r = R * Math.min(1, 0.5 + 0.5 * ease.outCubic(Math.min(1, t / 0.1))) - 0.5;
        p.ring(0, 0, r, Math.max(1, (1 + 2 * big) * (1 - u)), u < 0.3 ? WHITE : u < 0.65 ? C[2] : C[4], Math.min(1, 1.7 - 1.6 * u));
        p.glowRing(0, 0, r, 4, C[4], 0.45 * (1 - u));
      }
      lights.draw(p);
    },
  };
}
