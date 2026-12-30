// The touch buttons of the spells (ui/magic_button.gd), in the colours and shapes of the spells
// themselves: the flame that burns in his hand and the crescents of air of the wind. Made with
// pixelfx's drawing tools. One pixel here is one pixel of the game: 4 units of the screen (SCALE).
//
// For each element (fire, wind):
// - button_<element>_base.png: the dark disc and its rim, already enlarged, because the size of
//   this image is the size of the button.
// - button_<element>.png: 48x48 cells, button in the middle, 12 columns. First row: the spell at rest, which
//   doesn't move (it would distract), and what is under it when pressed. Second: the ring that beats around it when
//   fully charged. Then the rim that lights up with the charge, STEPS cells. Then LEVELS rows of the spell moving, for
//   when it is pressed, from not charged to fully charged. The ring and the spell are loops of 15 fps.
// For both: button_wait.png (36x36 cells, STEPS columns: the shade of the cooldown),
// button_aim.png (80x80 cells: the disc shown while aiming, one row per element),
// button_crosshair.png and button_charge.png (8x8 cells, 5 columns: a charge that comes back, one row per element).
// The cells, rows and STEPS are also in ui/magic_button.gd.

const SCALE = 4, SIZE = 36, CELL = 48, COLUMNS = 12, FPS = 15, BEAT_ROW = 1, LIT_ROW = 2, STEPS = 24;
const ICON_ROW = LIT_ROW + STEPS / COLUMNS, LEVELS = 5;
const D = COLUMNS / FPS, R = SIZE / 2, TOP = -Math.PI / 2;

export function sheets(fx, fire, encodePNG) {
  const { hex, rng, rand, TAU, clamp } = fx;
  const ramp = (s) => s.split(" ").map(hex);
  const N = fire.noiseFor(D);
  const FIRE = ramp("#ffffff #fff3a6 #ffe26b #ffc23d #ff8a2a #f2561d #c9281f #8a1f17 #4a1712");
  const WIND = ramp("#2f6f9e #4aa3d0 #73d0ee #a9ebfa #dcfbff #ffffff");
  const INK = hex("#0b0a12");

  // draw(p, column, row) for each cell; the origin is the middle of the cell.
  const grid = (cell, columns, rows, draw) => {
    const W = cell * columns, image = new Uint8ClampedArray(W * cell * rows * 4);
    const frame = fx.createFrame(cell, cell), p = fx.painterFor(frame);
    for (let r = 0; r < rows; r++) for (let c = 0; c < columns; c++) {
      fx.clearFrame(frame);
      p.reset().place(cell / 2, cell / 2);
      draw(p, c, r);
      const px = fx.composite(frame, new Uint8ClampedArray(cell * cell * 4), null);
      for (let y = 0; y < cell; y++) image.set(px.subarray(y * cell * 4, (y + 1) * cell * 4), ((r * cell + y) * W + c * cell) * 4);
    }
    return { W, H: cell * rows, image };
  };
  const enlarge = ({ W, H, image }, k) => {
    const big = new Uint8ClampedArray(W * H * k * k * 4);
    for (let y = 0; y < H * k; y++) for (let x = 0; x < W * k; x++) {
      const from = (Math.floor(y / k) * W + Math.floor(x / k)) * 4;
      big.set(image.subarray(from, from + 4), (y * W * k + x) * 4);
    }
    return { W: W * k, H: H * k, image: big };
  };
  // Every pixel of the disc: fn(x, y, distance to the middle, turn from the top 0..1, clockwise).
  const disc = (p, r, fn) => p.each(-r, -r, r, r, (x, y) => {
    const d = Math.hypot(x, y);
    if (d <= r) fn(x, y, d, ((Math.atan2(y, x) - TOP + TAU) % TAU) / TAU);
  });

  const ELEMENTS = {
    fire: {
      ground: hex("#1c0805"),
      // Embers: some parts hotter than others.
      rim: (turn) => FIRE[[6, 5, 4, 5, 6, 5][Math.floor(rand(Math.floor(turn * 40), 3) * 6)]],
      pressed: (turn) => FIRE[[5, 4, 3, 4, 5, 4][Math.floor(rand(Math.floor(turn * 40), 3) * 6)]],
      still: 3, // the column of the movement that is drawn at rest (STILL in magic_button.gd)
      lit: (p, turn, x, y, d) => p.px(x, y, FIRE[d > R - 2 ? 3 : 1]),
      // Small flames that rise from the rim, where it is already lit.
      over: (p, upTo) => {
        for (let i = 0; i < 16; i++) {
          const turn = (i + 0.5) / 16;
          if (turn > upTo) continue;
          const a = TOP + turn * TAU, h = 2 + Math.floor(rand(i, 9) * 3);
          for (let k = 0; k < h; k++) for (let w = 0; w < (k < h - 1 ? 2 : 1); w++) {
            p.px(Math.cos(a) * (R - 1) + w, Math.sin(a) * (R - 1) - k, FIRE[k === h - 1 ? 5 : 4]);
          }
        }
      },
      icon: (p, t, k) => {
        const f = 0.85 + 0.15 * N(t, 5, 3), h = 1 + 0.32 * k;
        p.glow(0, 2, 13 + 3 * k, FIRE[4], (0.22 + 0.2 * k) * f);
        // The ball of fire he throws, with its flames: all of it one layer at a time, so it is one flame.
        const T = [[1, 1, 6], [0.86, 0.9, 5], [0.7, 0.78, 4], [0.52, 0.62, 3], [0.35, 0.44, 1], [0.18, 0.26, 0]];
        const ball = 7.2 + 1.5 * k, y = 6 - 0.5 * k;
        for (const layer of T) {
          const L = [layer];
          fire.flameTongue(p, -4.5, y, (12 + 3 * N(t, 4, 11)) * h, 2.8 + k, -2.5 + N(t, 2, 12), N, 31, FIRE, L, 0.15, 1);
          fire.flameTongue(p, 4.5, y, (11 + 3 * N(t, 3.6, 14)) * h, 2.8 + k, 2 + N(t, 2, 15), N, 47, FIRE, L, 0.15, 1);
          fire.flameTongue(p, 0, y, (19 + 2 * N(t, 2.5, 1)) * h, 5.6 + 1.2 * k, 1 + N(t, 2.5, 2) * 2.5, N, 7, FIRE, L, 0.25, 1.5);
          fire.solid(p, 0, y + (1 - layer[0]) * 1.5, ball * layer[0], FIRE[layer[2]]);
        }
        const sparks = 4 + Math.round(6 * k);
        for (let i = 0; i < sparks; i++) {
          const q = rng(21, i), u = (t / D + i / sparks) % 1;
          p.px(q.range(-8, 8) + Math.sin(u * 6 + i) * 1.2, 4 - (15 + 6 * k) * u, FIRE[u < 0.35 ? 2 : u < 0.7 ? 4 : 6]);
        }
      },
    },
    wind: {
      ground: hex("#06121c"),
      // Three gusts that run around it, thin at the tail.
      rim: (turn) => { const u = (turn * 3) % 1; return WIND[u < 0.2 ? 0 : u < 0.5 ? 1 : u < 0.85 ? 2 : 3]; },
      pressed: (turn) => { const u = (turn * 3) % 1; return WIND[u < 0.2 ? 1 : u < 0.5 ? 2 : u < 0.85 ? 3 : 4]; },
      still: 0,
      lit: (p, turn, x, y, d) => p.px(x, y, WIND[d > R - 2 ? 4 : 5]),
      // Loose ends of air that leave the rim, where it is already lit.
      over: (p, upTo) => {
        for (let i = 0; i < 6; i++) for (let v = 0; v < 1; v += 0.04) {
          const turn = (i + v * 0.75) / 6;
          if (turn <= upTo) p.px(Math.cos(TOP + turn * TAU) * (R - 1 + 4 * v), Math.sin(TOP + turn * TAU) * (R - 1 + 4 * v), WIND[v < 0.6 ? 3 : 2]);
        }
      },
      icon: (p, t, k) => {
        p.glow(0, 0, 13 + 3 * k, WIND[2], 0.16 + 0.2 * k);
        // The crescents of the spell, turning: first their blue edge, then the white.
        const blades = 4, spin = (t / D) * TAU / blades * (k >= 1 ? 2 : 1), far = 12.5 + 1.5 * k;
        for (const edge of [true, false]) for (let i = 0; i < blades; i++) for (let v = 0; v <= 1; v += 0.02) {
          const a = spin + i * TAU / blades + v * 2.1, r = 2.5 + (far - 2.5) * Math.pow(v, 0.8);
          const w = (1.5 + 0.7 * k) * Math.sin(Math.PI * Math.pow(v, 0.75)), x = Math.cos(a) * r, y = Math.sin(a) * r;
          if (edge) p.circle(x, y, w + 0.9, WIND[v < 0.35 || v > 0.85 ? 0 : 1]);
          else if (w > 0.35) p.circle(x, y, w, WIND[v < 0.3 ? 3 : v < 0.5 ? 4 : 5]);
        }
        const motes = 4 + Math.round(5 * k);
        for (let i = 0; i < motes; i++) {
          const q = rng(5, i), u = (t / D + i / motes) % 1, a = q.range(0, TAU) + u * 1.6, r = 5 + 11 * u;
          p.px(Math.cos(a) * r, Math.sin(a) * r, WIND[u < 0.5 ? 4 : 2]);
        }
      },
    },
  };

  const out = [];
  const add = (name, { W, H, image }) => out.push([name, encodePNG(W, H, image)]);
  for (const [name, e] of Object.entries(ELEMENTS)) {
    add(`button_${name}_base`, enlarge(grid(SIZE, 1, 1, (p) => disc(p, R, (x, y, d, turn) => {
      if (d > R - 1) p.px(x, y, INK);
      else if (d > R - 3) p.px(x, y, e.rim(turn));
      else p.blend(x, y, d > R - 4 ? INK : e.ground, d > R - 4 ? 0.8 : 0.62);
    })), SCALE));
    add(`button_${name}`, grid(CELL, COLUMNS, ICON_ROW + LEVELS, (p, c, r) => {
      if (r === 0) {
        if (c > 1) return;
        if (c === 1) { // sunk: a shade from the edge above, a lighter rim, and the drawing (ICON_ROW) a pixel lower
          disc(p, R, (x, y, d, turn) => {
            if (d > R - 1) return;
            if (d > R - 3) p.px(x, y, e.pressed(turn));
            else if (Math.hypot(x, y - 3) > R - 3) p.blend(x, y, INK, 0.75);
          });
        } else e.icon(p, e.still / FPS, 0);
        return;
      }
      if (r >= ICON_ROW) {
        p.place(CELL / 2, CELL / 2 + 1);
        e.icon(p, c / FPS, (r - ICON_ROW) / (LEVELS - 1));
        return;
      }
      if (r === BEAT_ROW) {
        const u = (c / COLUMNS * 2) % 1;
        p.ring(0, 0, R + 1 + 4 * u, 1, name === "fire" ? FIRE[u < 0.4 ? 1 : 4] : WIND[u < 0.4 ? 5 : 2], 1 - 0.8 * u);
        return;
      }
      const upTo = ((r - LIT_ROW) * COLUMNS + c + 1) / STEPS;
      e.over(p, upTo);
      disc(p, R, (x, y, d, turn) => { if (d > R - 3 && d <= R - 1 && turn <= upTo) e.lit(p, turn, x, y, d); });
    }));
  }
  add("button_wait", grid(SIZE, STEPS, 1, (p, c) => {
    const left = (c + 1) / STEPS;
    disc(p, R, (x, y, d, turn) => { if (turn >= 1 - left) p.blend(x, y, INK, 0.62); });
  }));
  const both = Object.keys(ELEMENTS);
  add("button_aim", grid(80, 1, 2, (p, c, r) => {
    const C = both[r] === "fire" ? [FIRE[4], FIRE[3], FIRE[5]] : [WIND[2], WIND[3], WIND[1]];
    disc(p, 39, (x, y, d, turn) => {
      if (d > 38) p.px(x, y, C[1]);
      else if (d > 37) p.blend(x, y, C[2], 0.7);
      else p.blend(x, y, C[0], 0.2);
    });
  }));
  add("button_crosshair", grid(16, 1, 1, (p) => {
    const shape = (x, y) => {
      const ax = Math.abs(x), ay = Math.abs(y), d = Math.hypot(x, y);
      return (d > 4 && d < 5.1) || (Math.min(ax, ay) < 1 && Math.max(ax, ay) > 3 && Math.max(ax, ay) < 7) || d < 1;
    };
    disc(p, 12, (x, y) => {
      if (shape(x, y)) p.px(x, y, FIRE[0]);
      else if (Math.hypot(x, y) > 5 && (shape(x - 1, y) || shape(x + 1, y) || shape(x, y - 1) || shape(x, y + 1))) p.px(x, y, INK);
    });
  }));
  add("button_charge", grid(8, 5, 2, (p, c, r) => {
    const C = both[r] === "fire" ? [FIRE[3], FIRE[5]] : [WIND[4], WIND[1]];
    disc(p, 3.7, (x, y, d) => {
      if (d > 2.7) p.px(x, y, INK);
      else p.px(x, y, y > 2.7 - 5.4 * clamp(c / 4) ? C[c === 4 ? 0 : 1] : hex("#2b2630"));
    });
  }));
  return out;
}
