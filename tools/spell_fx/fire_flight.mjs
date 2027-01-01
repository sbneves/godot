// The knight in flames, flying: fire that streams back from him, in a loop, and the puffs that stay
// behind. Made for this game with pixelfx's drawing tools; the colours are the ones of fire_burst.mjs.
// Drawn flying to the right, with the middle of his body at 0, 0.

const RAMP = ["#ffffff", "#fff3a6", "#ffe26b", "#ffc23d", "#ff8a2a", "#f2561d", "#c9281f", "#8a1f17"];
// Around and behind him, and the licks in front of him, which let him be seen.
export const LAYERS = [
  { seed: 3, balls: 60, size: [3.6, 6.6], spread: 10.5, back: 33 },
  { seed: 8, balls: 18, size: [1.3, 2.4], spread: 12, back: 26 },
];

export const flight = {
  duration: 0.4,
  create(fx, layer) {
    const { Rng, hex, ease } = fx;
    const C = RAMP.map(hex), rng = new Rng(layer.seed), balls = [];
    for (let i = 0; i < layer.balls; i++) {
      balls.push({
        phase: i / layer.balls, laps: rng.pick([1, 2]), y: rng.range(-1, 1), size: rng.range(...layer.size),
        back: layer.back * rng.range(0.6, 1), wave: rng.range(0, 6.28), heat: rng.range(-0.05, 0.12),
      });
    }
    let t = 0;
    return {
      update(dt) { t += dt; },
      draw(p) {
        // Each ball starts on his front and is left behind, a whole number of times per loop.
        const live = balls.map((b) => {
          const u = (t / 0.4 * b.laps + b.phase) % 1;
          const front = 9 * Math.sqrt(1 - b.y * b.y * 0.8);
          return {
            x: front - (front + b.back) * ease.inQuad(u) * 0.75 - b.back * 0.25 * u,
            y: b.y * layer.spread * (1 - 0.75 * u * u) + 1.6 * u * Math.sin(b.wave + t / 0.4 * 6.2832),
            r: b.size * Math.min(1, 0.55 + u * 3) * (1 - ease.inQuad(u)),
            i: Math.min(5, Math.floor((u * 0.95 + b.heat + 0.1 * Math.abs(b.y)) * 6)),
          };
        });
        for (const b of live) if (b.r > 0.5) p.circle(b.x, b.y, b.r, C[Math.min(7, Math.max(0, b.i) + 2)]);
        for (const b of live) if (b.r > 0.9) p.circle(b.x + b.r * 0.1, b.y, b.r * 0.75, C[Math.max(1, b.i)]);
        for (const b of live) if (b.r > 2 && b.i < 4) p.circle(b.x + b.r * 0.2, b.y, b.r * 0.4, C[Math.max(0, b.i - 1)]);
      },
    };
  },
};

export const puff = {
  duration: 0.4,
  create(fx, seed) {
    const { Particles, P, Rng, hex, ease } = fx;
    const C = RAMP.map(hex), rng = new Rng(seed), ps = new Particles({ rng }), balls = [];
    for (let i = 0; i < 6; i++) {
      balls.push({ x: rng.range(-4, 4), y: rng.range(-4, 4), r: rng.range(1.6, 3.4), life: rng.range(0.2, 0.38), rise: rng.range(4, 10) });
    }
    for (let i = 0; i < 4; i++) {
      ps.spawn(P.EMBER, rng.range(-5, 5), rng.range(-5, 3), rng.range(-8, 8), rng.range(-24, -8), rng.range(0.2, 0.38), C[3], 1);
    }
    let t = 0;
    return {
      update(dt) { t += dt; ps.update(dt); },
      draw(p) {
        for (const pass of [2, 0]) {
          for (const b of balls) {
            const u = t / b.life;
            if (u >= 1) continue;
            const r = b.r * (1 - ease.inQuad(u)) * (pass ? 1 : 0.65);
            if (r > 0.5) p.circle(b.x, b.y - b.rise * u, r, C[Math.min(7, 2 + Math.floor(u * 4) + pass)]);
          }
        }
        ps.draw(p, "front");
      },
    };
  },
};
