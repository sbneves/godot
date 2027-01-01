// The slash of the wind in the attacking hand: a blade of air that sweeps around in front of the
// knight. Made for this game with pixelfx's drawing tools.
// Drawn facing right, from the knight at 0, 0, swinging from -half (above) to half (below).

export const duration = 0.3;
// The blade hits at this pace: swing() in player/wind_slash.gd is the same.
const SWING_TIME = 0.12;
const swing = (t, ease) => ease.outQuad(Math.min(1, t / SWING_TIME));

const PALETTE = ["#2f6f9e", "#4aa3d0", "#73d0ee", "#a9ebfa", "#dcfbff", "#ffffff"];

export function create(fx, reach, half) {
  const { Particles, P, Rng, hex, ease } = fx;
  const C = PALETTE.map(hex), rng = new Rng(7), ps = new Particles({ rng });
  // Thin lines of air inside the blade, which follow it.
  const lines = [0.42, 0.55, 0.68].map((r) => ({ r: reach * r, long: rng.range(0.5, 0.9), late: rng.range(0.1, 0.3) }));
  let t = 0, thrown = 0;
  return {
    update(dt) {
      t += dt;
      // Flakes that the tip lets go of.
      for (; thrown < 14 && thrown / 14 < swing(t, ease); thrown++) {
        const a = -half + 2 * half * thrown / 14, r = reach * rng.range(0.55, 0.9), v = reach * rng.range(0.6, 1.5);
        ps.spawn(thrown % 3 ? P.FLAKE : P.VAPOUR, Math.cos(a) * r, Math.sin(a) * r, -Math.sin(a) * v, Math.cos(a) * v,
          rng.range(0.12, 0.2), rng.pick([C[2], C[3], C[4]]), rng.range(0.7, 1.6));
      }
      ps.update(dt);
    },
    draw(p) {
      ps.draw(p, "back");
      const head = -half + 2 * half * swing(t, ease);
      const gone = Math.max(0, (t - 0.07) / (duration - 0.07)); // the tail catches up
      const tail = -half + (head + half) * Math.min(1, ease.outQuad(Math.min(1, gone)));
      const long = head - tail;
      if (long > 0.03) {
        for (const edge of [true, false]) {
          for (const line of lines) {
            const from = head - long * line.long, to = head - long * line.late * 0.5;
            for (let a = from; a <= to; a += 0.5 / line.r) {
              if (edge) p.circle(Math.cos(a) * line.r, Math.sin(a) * line.r, 1, C[1]);
              else p.dot(Math.cos(a) * line.r, Math.sin(a) * line.r, C[3]);
            }
          }
          // The blade: thick near the head, pointed at both ends, its outer edge on the rim.
          const steps = Math.ceil(reach * long * 2) + 2, thick = reach * 0.11 * (1 - 0.55 * gone);
          for (let i = 0; i <= steps; i++) {
            const v = i / steps, w = thick * Math.pow(Math.sin(Math.PI * Math.pow(v, 1.9)), 0.8);
            if (w < 0.3) continue;
            const a = tail + long * v, r = reach - 1.6 - w;
            if (edge) p.circle(Math.cos(a) * (r - 0.8), Math.sin(a) * (r - 0.8), w + 1, v > 0.5 ? C[2] : C[1]);
            else p.circle(Math.cos(a) * r, Math.sin(a) * r, w * 0.85, v > 0.45 && gone < 0.6 ? C[5] : C[4]);
          }
        }
      }
      ps.draw(p, "front");
    },
  };
}
