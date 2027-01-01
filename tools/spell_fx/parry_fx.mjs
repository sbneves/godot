// The parry (player/parry.gd): the gust that catches a blow in mid-air, the shot that answers it and
// where that shot lands. Made for this game with pixelfx's drawing tools.
// The parry is white and wind-blue, all thin blades and curls; the shot is fire with the parry's wind still
// wound around it, and it lands as a cross of light with the flames driven on the way it was flying.
// With the hands swapped: the same gust in the colors of the fire, the cuts of the wind, and the dash before them.

const TAU = Math.PI * 2;
const WIND = ["#1f4f7d", "#3f97c8", "#73d0ee", "#b4f0fb", "#ffffff"];
const FIRE = ["#7a1a1c", "#c9281f", "#f2561d", "#ff9a2e", "#ffd84f", "#fff3a6", "#ffffff"];

// From one point to the other: thick at `fat` (0 to 1 of the way), a point at both ends.
function blade(p, x0, y0, x1, y1, width, color, fat = 0.35) {
  const n = Math.ceil(Math.hypot(x1 - x0, y1 - y0) * 1.5) + 1;
  for (let i = 0; i <= n; i++) {
    const v = i / n, r = width * (v < fat ? v / fat : (1 - v) / (1 - fat));
    const x = x0 + (x1 - x0) * v, y = y0 + (y1 - y0) * v;
    if (r > 0.6) p.circle(x, y, r, color); else p.px(x, y, color);
  }
}

// A curl of air: a piece of a spiral, thin at its tail.
function curl(p, a, length, r0, r1, width, color) {
  const n = Math.ceil(length * Math.max(r0, r1) * 1.6);
  for (let i = 0; i <= n; i++) {
    const v = i / n, r = r0 + (r1 - r0) * v, w = width * Math.sin(Math.PI * Math.min(1, 0.12 + v * 0.8));
    const x = Math.cos(a + length * v) * r, y = Math.sin(a + length * v) * r;
    if (w > 0.6) p.circle(x, y, w, color); else p.px(x, y, color);
  }
}

/** Fast at first and then hanging in the air, as the game does: it is played in real time. */
const stopped = (colors) => ({
  duration: 0.8,
  create(fx, seed) {
    const { Rng, hex, ease, clamp } = fx, C = colors.map(hex), rng = new Rng(seed);
    const blades = Array.from({ length: 10 }, (_, i) => ({
      a: (i + rng.range(0.2, 0.8)) / 10 * TAU, far: rng.range(17, 30), long: rng.range(7, 13), life: rng.range(0.2, 0.34),
    }));
    const curls = Array.from({ length: 4 }, (_, i) => ({ a: i / 4 * TAU + rng.range(0, 0.6), far: rng.range(17, 24), long: rng.range(0.9, 1.4) }));
    const motes = Array.from({ length: 16 }, (_, i) => ({
      a: (i + rng.range(0, 1)) / 16 * TAU, far: rng.range(14, 33), life: rng.range(0.45, 0.78), wave: rng.range(0, TAU), big: i % 4 === 0,
    }));
    let t = 0;
    return {
      update(dt) { t += dt; },
      draw(p) {
        // The ring, which breaks up into pieces.
        const ring = clamp(t / 0.36);
        if (ring < 1) {
          const r = 5 + 19 * ease.outCubic(ring), w = 2.2 * (1 - ring);
          for (const [grow, color] of [[0.9, C[1]], [0, ring < 0.35 ? C[4] : C[3]]]) {
            for (let i = 0; i < 150; i++) {
              if (ring > 0.4 && (i * 7 + seed * 5) % 30 < 34 * (ring - 0.35)) continue;
              const a = i / 150 * TAU;
              if (w + grow > 0.6) p.circle(Math.cos(a) * r, Math.sin(a) * r, w + grow, color); else p.px(Math.cos(a) * r, Math.sin(a) * r, color);
            }
          }
        }
        // The air that was coming, turned aside.
        for (const c of curls) {
          const u = clamp((t - 0.03) / 0.62);
          if (u <= 0 || u >= 1) continue;
          const spin = c.a + 2.6 * ease.outCubic(u), r = 6 + (c.far - 6) * ease.outCubic(u), long = c.long * (1 - u * 0.75);
          curl(p, spin, long, r * 0.72, r, 1.9 * (1 - u) + 0.5, C[1]);
          curl(p, spin, long, r * 0.72, r, 1.2 * (1 - u), u < 0.4 ? C[4] : C[3]);
        }
        for (const edge of [true, false]) {
          for (const b of blades) {
            const u = clamp(t / b.life);
            if (u >= 1) continue;
            const far = 4 + (b.far - 4) * ease.outCubic(u), near = Math.max(2, far - b.long * (1 - 0.7 * u)), x = Math.cos(b.a), y = Math.sin(b.a);
            blade(p, x * near, y * near, x * far, y * far, (1 - u) * 1.6 + (edge ? 0.9 : 0), edge ? C[1] : u < 0.6 ? C[4] : C[3], 0.7);
          }
        }
        for (const m of motes) {
          const u = clamp(t / m.life);
          if (u >= 1 || t < 0.05) continue;
          const r = 6 + (m.far - 6) * ease.outCubic(clamp(t / 0.5)), x = Math.cos(m.a) * r, y = Math.sin(m.a) * r - 5 * u * u + Math.sin(m.wave + t * 9) * 0.8;
          const color = u < 0.5 ? C[4] : u < 0.8 ? C[3] : C[2];
          p.px(x, y, color);
          // A twinkle.
          if (m.big && u < 0.7) for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) p.px(x + dx, y + dy, C[2]);
        }
        // The glint of the blow stopped: four long points, that shrink one way first.
        const glint = clamp(t / 0.26);
        if (glint < 1) {
          const long = 31 * (1 - ease.inQuad(glint)), short = 17 * (1 - glint), w = 3.2 * (1 - glint);
          for (const [grow, color] of [[1, C[2]], [0, C[4]]]) {
            for (const s of [-1, 1]) {
              blade(p, 0, 0, s * long, -s * long * 0.32, w + grow, color, 0.05);
              blade(p, 0, 0, s * short * 0.32, s * short, w * 0.8 + grow, color, 0.05);
            }
          }
          p.circle(0, 0, 5.5 * (1 - glint) + 1, C[3]);
          p.circle(0, 0, 5.5 * (1 - glint), C[4]);
        }
      },
    };
  },
});
export const parry = stopped(WIND);
/** The same blow stopped by the flames of his flight. */
export const parryFire = stopped(["#7a1a1c", "#f2561d", "#ff9a2e", "#ffd84f", "#ffffff"]);

/** The shot on its way, pointing right with its head at the origin: a loop. */
export const bolt = {
  duration: 8 / 30,
  create(fx) {
    const { hex } = fx, F = FIRE.map(hex), W = WIND.map(hex);
    let frame = -1;
    return {
      update() { frame++; },
      draw(p) {
        const turn = frame / 8;
        // Two ribbons of wind around a tail of fire; what is behind is drawn first.
        const ribbon = (front) => {
          for (const k of [0, 0.5]) {
            for (let x = 3; x < 25; x += 0.5) {
              const a = (x / 13 + turn + k) * TAU;
              if (Math.sin(a) > 0 !== front) continue;
              const y = Math.cos(a) * (5.6 - x * 0.1);
              p.px(-x, y, x < 10 ? W[4] : x < 18 ? W[3] : W[2]);
              if (front && x < 14) p.px(-x, y + 1, W[2]);
            }
          }
        };
        ribbon(false);
        for (const [size, long, color] of [[4.6, 25, F[1]], [3.8, 20, F[3]], [2.8, 14, F[4]], [1.9, 8, F[6]]]) {
          for (let x = 0; x <= long; x++) {
            const v = x / long, r = size * (1 - v) ** 0.8, y = Math.sin(x * 0.5 - turn * TAU) * v * 2.2;
            if (r > 0.6) p.circle(-x, y, r, color); else p.px(-x, y, color);
          }
        }
        ribbon(true);
      },
    };
  },
};

/** Where it lands, flying to the right. */
export const critical = {
  duration: 0.7,
  create(fx, seed) {
    const { Rng, hex, ease, clamp } = fx, F = FIRE.map(hex), W = WIND.map(hex), rng = new Rng(seed);
    // Most of the flames go on the way of the shot.
    const flames = Array.from({ length: 13 }, (_, i) => {
      const a = (i / 12 - 0.5) * 2.5 + rng.range(-0.1, 0.1), ahead = Math.cos(a) ** 2;
      return { a, far: 14 + 27 * ahead * rng.range(0.75, 1), size: rng.range(2.6, 4) + 1.6 * ahead, life: rng.range(0.32, 0.5) };
    });
    const back = Array.from({ length: 7 }, (_, i) => ({ a: Math.PI + (i / 6 - 0.5) * 3 + rng.range(-0.15, 0.15), far: rng.range(13, 23), life: rng.range(0.2, 0.3) }));
    const embers = Array.from({ length: 30 }, () => {
      const a = rng.range(-1.5, 1.5), v = rng.range(50, 150);
      return { vx: Math.cos(a) * v, vy: Math.sin(a) * v - 18, life: rng.range(0.35, 0.68), wind: rng.range(0, 1) < 0.3 };
    });
    let t = 0;
    return {
      update(dt) { t += dt; },
      draw(p) {
        // Tongues of fire: from red outside to white inside, the inside gone first.
        for (const [grow, late, color] of [[1.2, 0, F[1]], [0.2, 0.06, F[2]], [-0.9, 0.14, F[3]], [-1.9, 0.24, F[5]], [-2.8, 0.36, F[6]]]) {
          for (const f of flames) {
            const u = clamp(t / f.life);
            if (u >= 1 - late) continue;
            const far = f.far * ease.outCubic(clamp(u * 1.7)), near = far * ease.inQuad(u) * 0.9, size = f.size * (1 - u * u) + grow;
            for (let i = 0; i <= 30; i++) {
              const v = i / 30, r = size * (1 - v * 0.75), d = near + (far - near) * v;
              const bend = f.a + Math.sin(v * 3 + f.far) * 0.07;
              if (r > 0.6) p.circle(Math.cos(bend) * d, Math.sin(bend) * d - 5 * u * u, r, color);
            }
          }
        }
        // The wind that was around the shot opens into a ring.
        const ring = clamp((t - 0.02) / 0.34);
        if (ring > 0 && ring < 1) {
          const r = 6 + 24 * ease.outCubic(ring), w = 1.7 * (1 - ring);
          for (const [grow, color] of [[0.8, W[1]], [0, ring < 0.5 ? W[4] : W[3]]]) {
            for (let i = 0; i < 160; i++) {
              if (ring > 0.35 && (i * 11 + seed) % 40 < 48 * (ring - 0.3)) continue;
              const a = i / 160 * TAU, x = Math.cos(a) * r * 0.62, y = Math.sin(a) * r;
              if (w + grow > 0.6) p.circle(x, y, w + grow, color); else p.px(x, y, color);
            }
          }
        }
        for (const b of back) {
          const u = clamp(t / b.life);
          if (u >= 1) continue;
          const far = b.far * ease.outCubic(u), near = far * u, x = Math.cos(b.a), y = Math.sin(b.a);
          blade(p, x * near, y * near, x * far, y * far, 1.5 * (1 - u) + 0.7, F[3], 0.6);
          blade(p, x * near, y * near, x * far, y * far, 1.5 * (1 - u), F[6], 0.6);
        }
        for (const e of embers) {
          const u = clamp(t / e.life);
          if (u >= 1 || t < 0.04) continue;
          const drag = (1 - Math.exp(-4.5 * t)) / 4.5, x = e.vx * drag, y = e.vy * drag + 45 * t * t;
          p.px(x, y, e.wind ? W[u < 0.6 ? 4 : 2] : F[u < 0.3 ? 6 : u < 0.6 ? 4 : u < 0.85 ? 2 : 1]);
          if (u < 0.35) p.px(x - 1, y, e.wind ? W[3] : F[4]);
        }
        // The cross of light, on the diagonals.
        const cross = clamp(t / 0.24);
        if (cross < 1) {
          const long = 34 * (0.55 + 0.45 * ease.outCubic(clamp(t / 0.05))) * (1 - ease.inQuad(cross)), w = 4 * (1 - cross);
          for (const [grow, color] of [[1.3, F[3]], [0, F[6]]]) {
            for (const [x, y, k] of [[0.8, -0.6, 1], [-0.8, 0.6, 1], [0.8, 0.6, 0.72], [-0.8, -0.6, 0.72]]) {
              blade(p, 0, 0, x * long * k, y * long * k, w * k + grow, color, 0.05);
            }
          }
          p.circle(0, 0, 9 * (1 - cross) + 1.3, F[4]);
          p.circle(0, 0, 9 * (1 - cross), F[6]);
        }
      },
    };
  },
};

/** The critical hit of the wind, flying to the right: two crossed cuts, and the air they open blown ahead. */
export const criticalWind = {
  duration: 0.7,
  create(fx, seed) {
    const { Rng, hex, ease, clamp } = fx, W = WIND.map(hex), rng = new Rng(seed);
    const gusts = Array.from({ length: 11 }, (_, i) => {
      const a = (i / 10 - 0.5) * 2.1 + rng.range(-0.08, 0.08), ahead = Math.cos(a) ** 2;
      return { a, far: 18 + 30 * ahead * rng.range(0.75, 1), long: rng.range(10, 17), life: rng.range(0.28, 0.48), wide: 1.2 + 1.1 * ahead };
    });
    const curls = Array.from({ length: 5 }, (_, i) => ({ a: i / 5 * TAU + rng.range(0, 0.8), far: rng.range(18, 27), long: rng.range(0.9, 1.5), way: i % 2 ? 1 : -1 }));
    const motes = Array.from({ length: 26 }, () => {
      const a = rng.range(-1.4, 1.4), v = rng.range(60, 170);
      return { vx: Math.cos(a) * v, vy: Math.sin(a) * v - 10, life: rng.range(0.35, 0.68) };
    });
    let t = 0;
    // A cut: a crescent, its point running from one end to the other before it thins out.
    const cut = (p, start, turn, tilt) => {
      const run = ease.outCubic(clamp((t - start) / 0.09)), gone = clamp((t - start - 0.06) / 0.3);
      if (run <= 0 || gone >= 1) return;
      for (const [grow, color] of [[1.3, W[2]], [0, W[4]]]) {
        for (let i = 0; i <= 110; i++) {
          const v = i / 110;
          if (v > run || v < gone * 0.8) continue;
          const a = (v - 0.5) * 2.3 * turn, width = (3.6 * Math.sin(Math.PI * v) ** 0.8) * (1 - gone) + grow * (1 - gone);
          // On a big circle whose middle is behind, so that it passes over the enemy.
          const x0 = Math.cos(a) * 34 - 30, y0 = Math.sin(a) * 34;
          const x = x0 * Math.cos(tilt) - y0 * Math.sin(tilt), y = x0 * Math.sin(tilt) + y0 * Math.cos(tilt);
          if (width > 0.6) p.circle(x, y, width, color); else p.px(x, y, color);
        }
      }
    };
    return {
      update(dt) { t += dt; },
      draw(p) {
        for (const edge of [true, false]) {
          for (const g of gusts) {
            const u = clamp((t - 0.03) / g.life);
            if (u <= 0 || u >= 1) continue;
            const far = 6 + (g.far - 6) * ease.outCubic(u), near = Math.max(3, far - g.long * (1 - 0.6 * u)), x = Math.cos(g.a), y = Math.sin(g.a);
            blade(p, x * near, y * near, x * far, y * far, g.wide * (1 - u) + (edge ? 0.9 : 0), edge ? W[1] : u < 0.5 ? W[4] : W[3], 0.7);
          }
        }
        for (const c of curls) {
          const u = clamp((t - 0.06) / 0.56);
          if (u <= 0 || u >= 1) continue;
          const spin = c.a + c.way * 2.4 * ease.outCubic(u), r = 7 + (c.far - 7) * ease.outCubic(u), long = c.way * c.long * (1 - u * 0.75);
          const n = 40;
          for (let i = 0; i <= n; i++) {
            const v = i / n, d = r * (0.72 + 0.28 * v), w = (1.6 * (1 - u)) * Math.sin(Math.PI * v), x = Math.cos(spin + long * v) * d + 6 * u, y = Math.sin(spin + long * v) * d;
            if (w > 0.6) p.circle(x, y, w, u < 0.4 ? W[3] : W[2]); else p.px(x, y, W[2]);
          }
        }
        for (const m of motes) {
          const u = clamp(t / m.life);
          if (u >= 1 || t < 0.04) continue;
          const drag = (1 - Math.exp(-4.5 * t)) / 4.5;
          p.px(m.vx * drag, m.vy * drag, W[u < 0.5 ? 4 : u < 0.8 ? 3 : 2]);
        }
        cut(p, 0, 1, -0.45);
        cut(p, 0.07, -1, 0.45);
        // The cross of light of the other critical hit, in the colors of the wind.
        const cross = clamp(t / 0.24);
        if (cross < 1) {
          const long = 34 * (0.55 + 0.45 * ease.outCubic(clamp(t / 0.05))) * (1 - ease.inQuad(cross)), w = 3.2 * (1 - cross);
          for (const [grow, color] of [[1.2, W[2]], [0, W[4]]]) {
            for (const [x, y, k] of [[0.8, -0.6, 1], [-0.8, 0.6, 1], [0.8, 0.6, 0.72], [-0.8, -0.6, 0.72]]) {
              blade(p, 0, 0, x * long * k, y * long * k, w * k + grow, color, 0.05);
            }
          }
          p.circle(0, 0, 7 * (1 - cross) + 1.2, W[3]);
          p.circle(0, 0, 7 * (1 - cross), W[4]);
        }
      },
    };
  },
};

/** A piece of the air that the dash leaves behind, going to the right: thin streaks that stretch and break up. */
export const dash = {
  duration: 0.34,
  create(fx, seed) {
    const { Rng, hex, ease, clamp } = fx, W = WIND.map(hex), rng = new Rng(seed);
    const streaks = Array.from({ length: 6 }, (_, i) => ({
      y: (i - 2.5) * 3.4 + rng.range(-1, 1), x: rng.range(-8, 8), long: rng.range(12, 22), life: rng.range(0.2, 0.34), wide: rng.range(0.7, 1.5),
    }));
    let t = 0;
    return {
      update(dt) { t += dt; },
      draw(p) {
        for (const edge of [true, false]) {
          for (const s of streaks) {
            const u = clamp(t / s.life);
            if (u >= 1) continue;
            const head = s.x + 6 - 10 * ease.outCubic(u), tail = head - s.long * (1 - 0.7 * u), y = s.y * (1 + 0.25 * u);
            if (edge && s.wide < 1.1) continue;
            blade(p, tail, y, head, y, s.wide * (1 - u) + (edge ? 0.8 : 0), edge ? W[1] : u < 0.35 ? W[4] : u < 0.7 ? W[3] : W[2], 0.8);
          }
        }
      },
    };
  },
};
