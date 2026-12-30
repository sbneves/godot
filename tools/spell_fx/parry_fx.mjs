// The parry (player/parry.gd): the blow stopped in mid-air, what goes with the shot that answers it and
// where that shot lands. Made for this game with pixelfx's drawing tools.
// They belong to no element, because any of them may parry or answer: a colour of their own, magenta over
// dark ink, and only straight edges (panes of glass that break), where the spells are all curls and flames.
// Whatever is of the element, its shot and its burst, is drawn by the spell itself.

const TAU = Math.PI * 2;
const GLASS = ["#1c0b2b", "#5a1a86", "#b02be0", "#ff4fd2", "#ffb8f2", "#ffffff"];

function triangle(p, points, color) {
  const [[ax, ay], [bx, by], [cx, cy]] = points;
  const area = (bx - ax) * (cy - ay) - (by - ay) * (cx - ax);
  if (Math.abs(area) < 0.5) return;
  const xs = points.map((q) => q[0]), ys = points.map((q) => q[1]);
  for (let y = Math.floor(Math.min(...ys)); y <= Math.max(...ys) + 1; y++) {
    for (let x = Math.floor(Math.min(...xs)); x <= Math.max(...xs) + 1; x++) {
      const u = ((bx - x) * (cy - y) - (by - y) * (cx - x)) / area;
      const v = ((cx - x) * (ay - y) - (cy - y) * (ax - x)) / area;
      if (u >= -0.02 && v >= -0.02 && u + v <= 1.02) p.px(x, y, color);
    }
  }
}

function line(p, x0, y0, x1, y1, color) {
  const n = Math.ceil(Math.max(Math.abs(x1 - x0), Math.abs(y1 - y0))) || 1;
  for (let i = 0; i <= n; i++) p.px(x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n, color);
}

// A sliver around the origin on the direction `a`: a point at both ends, `width` at the middle.
function sliver(p, x, y, a, back, front, width, color) {
  const c = Math.cos(a), s = Math.sin(a), tail = [x - c * back, y - s * back], tip = [x + c * front, y + s * front];
  for (const side of [-1, 1]) triangle(p, [tail, tip, [x - s * width * side, y + c * width * side]], color);
  line(p, ...tail, ...tip, color);
}

// A piece of glass: dark edge, coloured face and one bright side.
function shard(p, x, y, turn, size, face, shine, edge) {
  const at = (r, a) => [x + Math.cos(turn + a) * r, y + Math.sin(turn + a) * r];
  const corners = [at(size, 0), at(size * 0.75, 2.3), at(size * 0.62, -2.0)];
  if (edge && size > 1.6) triangle(p, [at(size + 1.5, 0), at(size * 0.75 + 1.4, 2.3), at(size * 0.62 + 1.4, -2.0)], edge);
  if (size > 1.2) triangle(p, corners, face); else p.px(x, y, face);
  if (size > 1.6) line(p, ...corners[0], ...corners[1], shine);
}

// The outline of a square standing on a corner (turn 0) or on a side (TAU / 8).
function pane(p, r, turn, width, color, squeeze = 1) {
  for (let w = 0; w < width; w += 0.5) {
    const c = [0, 1, 2, 3].map((i) => [Math.cos(turn + i * TAU / 4) * (r - w) * squeeze, Math.sin(turn + i * TAU / 4) * (r - w)]);
    for (let i = 0; i < 4; i++) line(p, ...c[i], ...c[(i + 1) % 4], color);
  }
}

/** Two panes slam open, crack and hang in the air in pieces, as the game does: it is played in real time. */
export const parry = {
  duration: 0.8,
  create(fx, seed) {
    const { Rng, hex, ease, clamp } = fx, C = GLASS.map(hex), rng = new Rng(seed);
    // The pieces start on the sides of the pane.
    const pieces = Array.from({ length: 16 }, (_, i) => {
      const side = Math.floor(i / 4), v = (i % 4 + rng.range(0.25, 0.75)) / 4;
      const a = side * TAU / 4, b = a + TAU / 4;
      return {
        x: Math.cos(a) + (Math.cos(b) - Math.cos(a)) * v, y: Math.sin(a) + (Math.sin(b) - Math.sin(a)) * v,
        size: rng.range(2.4, 5), turn: rng.range(0, TAU), spin: rng.range(-1.6, 1.6), far: rng.range(1.15, 1.45), life: rng.range(0.55, 0.78),
      };
    });
    const chips = Array.from({ length: 14 }, () => ({ a: rng.range(0, TAU), far: rng.range(12, 32), life: rng.range(0.3, 0.7), big: rng.range(0, 1) < 0.4 }));
    const BREAK = 0.13, R = 21;
    let t = 0;
    return {
      update(dt) { t += dt; },
      draw(p) {
        const open = R * (0.35 + 0.65 * ease.outCubic(clamp(t / BREAK)));
        if (t < BREAK + 0.03) {
          pane(p, open + 1.5, 0, 4.5, C[0]);
          pane(p, open, 0, 2.5, C[3]);
          pane(p, open, 0, 1, C[5]);
          pane(p, open * 0.74, TAU / 8, 1.5, C[2]);
        } else {
          for (const q of pieces) {
            const u = clamp((t - BREAK) / q.life);
            if (u >= 1) continue;
            const r = R * (1 + (q.far - 1) * ease.outCubic(clamp(u * 1.6))), size = q.size * (1 - u * u);
            shard(p, q.x * r, q.y * r + 5 * u * u, q.turn + q.spin * u, size, u < 0.3 ? C[4] : u < 0.65 ? C[3] : C[2], u < 0.65 ? C[5] : C[4], C[0]);
          }
        }
        for (const c of chips) {
          const u = clamp(t / c.life);
          if (u >= 1 || t < 0.04) continue;
          const r = 5 + (c.far - 5) * ease.outCubic(u), x = Math.round(Math.cos(c.a) * r), y = Math.round(Math.sin(c.a) * r);
          const color = u < 0.4 ? C[5] : u < 0.75 ? C[3] : C[2];
          p.px(x, y, color);
          if (c.big && u < 0.6) { p.px(x + 1, y, color); p.px(x, y + 1, color); p.px(x + 1, y + 1, C[2]); }
        }
        // Where the blow stopped: eight straight slivers, long ones on the diagonals of the pane.
        const hit = clamp(t / 0.24);
        if (hit < 1) {
          for (const [grow, color] of [[1.6, C[0]], [0.6, C[3]], [-0.4, C[5]]]) {
            for (let i = 0; i < 8; i++) {
              const long = (i % 2 ? 13 : 25) * (1 - ease.inQuad(hit)), width = (i % 2 ? 1.6 : 2.6) * (1 - hit) + grow;
              if (width > 0) sliver(p, Math.cos(i * TAU / 8) * 4, Math.sin(i * TAU / 8) * 4, i * TAU / 8, 4, long, width, color);
            }
          }
        }
      },
    };
  },
};

/**
 * Around the shot of any element on its way, pointing right with its head at the origin: a loop. The middle is
 * empty, for the shot itself to be seen: a pane broken open by it, and splinters that stream behind.
 */
export const mark = {
  duration: 8 / 30,
  create(fx) {
    const { hex } = fx, C = GLASS.map(hex);
    let frame = -1;
    return {
      update() { frame++; },
      draw(p) {
        const turn = (frame % 8) / 8;
        for (const [lane, late, size] of [[-7, 0, 3.4], [7, 0.5, 3.4], [-5, 0.55, 2.4], [5, 0.05, 2.4]]) {
          const v = (turn + late) % 1, x = -5 - v * 18;
          shard(p, x, lane * (1 - v * 0.45), Math.PI + v * 2, size * (1 - v * 0.6), v < 0.5 ? C[3] : C[2], C[4], C[0]);
        }
        // The head: two straight sides that meet ahead of the shot.
        const beat = frame % 4 < 2 ? 0 : 1;
        for (const s of [-1, 1]) {
          for (const [back, color] of [[-1, C[0]], [2, C[0]], [0, C[5]], [1, C[3]]]) line(p, 6 + beat - back, 0, -3 + beat - back, 8 * s, color);
        }
      },
    };
  },
};

/** Where it lands, flying to the right: a cut, straight through, and everything that breaks off goes on ahead. */
export const critical = {
  duration: 0.7,
  create(fx, seed) {
    const { Rng, hex, ease, clamp } = fx, C = GLASS.map(hex), rng = new Rng(seed);
    const CUT = -1.02 + rng.range(-0.08, 0.08);  // its slope
    const shards = Array.from({ length: 17 }, (_, i) => {
      const a = (i / 16 - 0.5) * 2.7 + rng.range(-0.1, 0.1), ahead = Math.cos(a) ** 2;
      return { a, far: 13 + 32 * ahead * rng.range(0.6, 1), size: rng.range(3.2, 5) + 3.5 * ahead * rng.range(0.4, 1), turn: rng.range(-0.5, 0.5), spin: rng.range(-2.5, 2.5), life: rng.range(0.42, 0.68) };
    });
    const back = Array.from({ length: 5 }, (_, i) => ({ a: Math.PI + (i / 4 - 0.5) * 1.9 + rng.range(-0.15, 0.15), far: rng.range(16, 30), life: rng.range(0.16, 0.26) }));
    const chips = Array.from({ length: 22 }, () => ({ a: rng.range(-1.4, 1.4), far: rng.range(16, 46), life: rng.range(0.3, 0.66) }));
    let t = 0;
    return {
      update(dt) { t += dt; },
      draw(p) {
        // A pane seen almost edge-on, that the shot goes through.
        const open = clamp(t / 0.3);
        if (open < 1) {
          const r = 9 + 17 * ease.outCubic(open), w = 3 * (1 - open);
          pane(p, r + 1, 0, w + 2, C[0], 0.45);
          pane(p, r, 0, w + 0.5, open < 0.4 ? C[4] : C[2], 0.45);
        }
        for (const s of shards) {
          const u = clamp(t / s.life);
          if (u >= 1) continue;
          const r = 5 + (s.far - 5) * ease.outCubic(clamp(u * 1.3)), size = s.size * (1 - u * u);
          shard(p, Math.cos(s.a) * r, Math.sin(s.a) * r + 6 * u * u, s.a + s.turn + s.spin * u, size, u < 0.25 ? C[4] : u < 0.6 ? C[3] : C[2], u < 0.6 ? C[5] : C[3], C[0]);
        }
        for (const b of back) {
          const u = clamp(t / b.life);
          if (u < 1) sliver(p, Math.cos(b.a) * b.far * 0.4, Math.sin(b.a) * b.far * 0.4, b.a, 5, b.far * 0.6 * (1 - u), 1.5 * (1 - u) + 0.5, C[4]);
        }
        for (const c of chips) {
          const u = clamp(t / c.life);
          if (u >= 1 || t < 0.04) continue;
          const r = 5 + (c.far - 5) * ease.outCubic(u);
          p.px(Math.cos(c.a) * r, Math.sin(c.a) * r + 7 * u * u, u < 0.4 ? C[5] : u < 0.75 ? C[3] : C[2]);
        }
        // The cut: white with a dark edge, and at the end only a thin dark line.
        const cut = clamp(t / 0.3);
        if (cut < 1) {
          const long = 31 * (0.6 + 0.4 * ease.outCubic(clamp(t / 0.05))), w = 4 * (1 - cut) ** 1.5;
          for (const [grow, color] of [[2, C[0]], [0.9, C[3]], [-0.3, C[5]]]) if (w + grow > 0.4) sliver(p, 0, 0, CUT, long, long, w + grow, color);
          // Across it, the way it flew.
          for (const [grow, color] of [[1.2, C[0]], [0.3, C[3]], [-0.7, C[5]]]) {
            const width = w * 0.6 + grow;
            if (width > 0.2) sliver(p, 4, 0, 0, 22 * (1 - cut), 38 * (1 - cut * 0.4), width, color);
          }
        }
      },
    };
  },
};
