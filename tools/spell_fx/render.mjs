#!/usr/bin/env node
// Draws the burst of the fire, the cone of the wind, the dust of a wall, the slam of thrown enemies, the enemies, their deaths, what he collects and the touch buttons into sprite sheets, with pixelfx
// (https://github.com/patch-gg/pixelfx, MIT). The game only uses the images.
//
//   git clone https://github.com/patch-gg/pixelfx /some/where/pixelfx
//   (cd /some/where/pixelfx && git checkout 5294518ce7c72e48b6100a744596e0acf57f2826)
//   node tools/spell_fx/render.mjs /some/where/pixelfx
//
// Each sheet has one row per size and one column per frame, as wide as the
// largest size. Nothing is drawn outside the burst's radius, the cone or the strip
// of the splash, because the drawing shows the area that the spell affects.
// The sizes, MARGIN and FPS are also in the game, change both: RADII in
// player/spell_blast.gd, LENGTHS and HALF_ANGLES in player/wind_cone.gd and
// REACHES and SPLASH_HEIGHT (HEIGHT) in player/wind_splash.gd. For the slimes
// (SLIME_BODY, DEATH), the cells and origins are in enemies/slime/slime.tscn, slime_splat.gd and
// slime_drops.gd.

import { writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import * as collectibles from "./collectibles.mjs";
import * as fire from "./fire_burst.mjs";
import * as fireFlight from "./fire_flight.mjs";
import { FOES } from "./foe_bodies.mjs";
import * as foeFx from "./foe_fx.mjs";
import * as buttons from "./magic_buttons.mjs";
import * as parryFx from "./parry_fx.mjs";
import { body, POSES } from "./slime_body.mjs";
import * as death from "./slime_death.mjs";
import * as wallDust from "./wall_dust.mjs";
import * as windCone from "./wind_cone.mjs";
import * as windSlam from "./wind_slam.mjs";
import * as windSlash from "./wind_slash.mjs";
import * as windSplash from "./wind_splash.mjs";

const RADII = [18, 23, 29, 36, 44, 52];
const LENGTHS = [36, 48, 60, 72, 84, 96];
const HALF_ANGLES = [24, 25.6, 27.2, 28.8, 30.4, 32];
// The slash of the wind in the attacking hand. In player/wind_slash_arc.gd too.
const SLASHES = [34, 44, 56];
const SLASH_ANGLE = 75;
const REACHES = [18, 26, 38, 52];
const SPLASH_HEIGHT = 0.4;
const SLIME_BODY = { width: 32, height: 28, x: 16, y: 28, rows: POSES };
// The other enemies. CELL in enemies/hunter.gd.
const FOE_BODY = { width: 40, height: 34, x: 20, y: 34 };
// What they throw and leave: the cells are in the scripts that draw them (enemies/foe_effect.gd).
const FOE_FX = {
  bone_shot: [foeFx.shot, { width: 16, height: 16, x: 8, y: 8, rows: [0] }],
  bone_shatter: [foeFx.shatter, { width: 32, height: 32, x: 16, y: 16, rows: [1, 2, 3] }], // seeds
  maw_bite: [foeFx.bite, { width: 24, height: 24, x: 2, y: 12, rows: [0] }],
  wraith_fade: [foeFx.fade, { width: 48, height: 48, x: 24, y: 28, rows: [2, 7] }], // seeds
};
// The parry, the shot that follows (a loop) and where it lands. In player/parry.gd too.
const PARRY_FX = {
  parry_burst: [parryFx.parry, { width: 72, height: 72, x: 36, y: 36, rows: [3, 9] }], // seeds
  parry_bolt: [parryFx.bolt, { width: 36, height: 18, x: 29, y: 9, rows: [0] }],
  parry_critical: [parryFx.critical, { width: 96, height: 80, x: 40, y: 40, rows: [4, 12] }], // seeds
  parry_burst_fire: [parryFx.parryFire, { width: 72, height: 72, x: 36, y: 36, rows: [3, 9] }], // seeds
  parry_critical_wind: [parryFx.criticalWind, { width: 96, height: 80, x: 40, y: 40, rows: [4, 12] }], // seeds
  wind_dash: [parryFx.dash, { width: 48, height: 28, x: 30, y: 14, rows: [1, 2, 3] }], // seeds. In player/wind_slash.gd
};
// The flames of his flight, behind and in front of him (a loop), and what they leave. In player/fire_flight.gd too.
const FLIGHT_FX = {
  fire_flight: [fireFlight.flight, { width: 64, height: 44, x: 44, y: 22, rows: fireFlight.LAYERS }],
  fire_flight_puff: [fireFlight.puff, { width: 24, height: 28, x: 12, y: 18, rows: [1, 2, 3] }], // seeds
};
// Cell and origin of each part of the death of a slime (or another enemy made of goo), and what
// the rows are.
const DEATH = {
  burst: { width: 72, height: 42, x: 36, y: 41, rows: [5, 8] }, // seeds: as many different bursts
  melt: { width: 40, height: 34, x: 20, y: 33, rows: [13] },
  drop: { width: 14, height: 14, x: 7, y: 7, rows: death.DROPS },
  splat: { width: 16, height: 8, x: 8, y: 7, rows: death.DROPS },
  drip: { width: 8, height: 24, x: 0, y: 7, rows: death.DROPS },
};
// The dust of a slide down a wall: the wall is on the right of x. In player/wall_dust.gd too.
const DUST = { width: 16, height: 26, x: 14, y: 20, rows: [1, 2, 3] }; // seeds
// Enemies thrown by the wind against a wall (a quick wind, a charged one) and against each other.
// The wall is under y. In player/wind_slam.gd too.
const SLAM = { width: 64, height: 64, x: 32, y: 32, rows: windSlam.KINDS };
// What he collects, and the chests. In objects/collectible.gd and objects/chest.gd too.
const SMALL_BIG = [0, 1];
const COLLECTIBLES = {
  aether: [collectibles.aether, { width: 36, height: 40, x: 18, y: 22, rows: SMALL_BIG }],
  aether_mote: [collectibles.aetherMote, { width: 8, height: 8, x: 4, y: 4, rows: [0] }],
  aether_take: [collectibles.aetherTake, { width: 40, height: 40, x: 20, y: 20, rows: SMALL_BIG }],
  soul_ember: [collectibles.ember, { width: 36, height: 44, x: 18, y: 36, rows: SMALL_BIG }],
  soul_ember_take: [collectibles.emberTake, { width: 36, height: 48, x: 18, y: 46, rows: SMALL_BIG }],
  rune: [collectibles.rune, { width: 32, height: 36, x: 16, y: 20, rows: [0, 1, 2] }], // the writing
  rune_take: [collectibles.runeTake, { width: 40, height: 48, x: 20, y: 28, rows: [0] }],
  collect_hold: [collectibles.hold, { width: 32, height: 32, x: 16, y: 16, rows: [0, 1] }], // ember, rune
  collect_light: [collectibles.light, { width: 80, height: 80, x: 40, y: 40, rows: [0] }],
  collect_icons: [collectibles.icon, { width: 16, height: 16, x: 8, y: 8, rows: [0, 1, 2] }], // aether, ember, rune
  chest: [collectibles.chest, { width: 40, height: 36, x: 20, y: 35, rows: [0] }],
};
const MARGIN = 1;
const FPS = 30;

if (!process.argv[2]) {
  console.error("usage: node tools/spell_fx/render.mjs <pixelfx folder> [output folder]");
  process.exit(1);
}
const here = dirname(fileURLToPath(import.meta.url));
const load = (file) => import(pathToFileURL(join(resolve(process.argv[2]), file)).href);
const out = process.argv[3] ?? join(here, "../../brackleys-beginner-tutorial/assets/sprites");
const fx = { ...(await load("src/core/index.js")), ...(await load("src/fx/explosions/_lib.js")) };
fx.fire = await load("src/fx/fire/_lib.js");
const { encodePNG } = await load("tools/lib/png.mjs");

// One row per size, one column per frame. A size has its cell (width, height),
// the origin of the effect in it, `inside(x, y)` (from the origin) and `make()`.
function sheet(duration, sizes) {
  const columns = Math.round(duration * FPS), column = Math.max(...sizes.map((s) => s.width));
  const width = columns * column, height = sizes.reduce((sum, s) => sum + s.height, 0);
  const image = new Uint8ClampedArray(width * height * 4);
  let top = 0;
  for (const size of sizes) {
    const frame = fx.createFrame(size.width, size.height);
    const effect = fx.createFx(
      { meta: { duration, options: {} }, create: size.make }, { x: size.x, y: size.y });
    for (let i = 0; i < columns; i++) {
      // The first frame is already a little into the effect.
      effect.update(i ? 1 / FPS : 1 / 60);
      fx.clearFrame(frame);
      effect.draw(frame);
      const pixels = fx.composite(frame, new Uint8ClampedArray(size.width * size.height * 4), null);
      for (let y = 0; y < size.height; y++) {
        for (let x = 0; x < size.width; x++) {
          if (!size.inside(x + 0.5 - size.x, y + 0.5 - size.y)) continue;
          const from = (y * size.width + x) * 4;
          image.set(pixels.subarray(from, from + 4), ((top + y) * width + i * column + x) * 4);
        }
      }
    }
    top += size.height;
  }
  return encodePNG(width, height, image);
}

const burst = (effect) => sheet(effect.duration, RADII.map((radius) => ({
  width: 2 * (radius + MARGIN), height: 2 * (radius + MARGIN), x: radius + MARGIN, y: radius + MARGIN,
  inside: (x, y) => Math.hypot(x, y) <= radius,
  make: () => effect.create(fx, radius),
})));

const cone = (effect) => sheet(effect.duration, LENGTHS.map((length, i) => {
  const angle = HALF_ANGLES[i] * Math.PI / 180, half = Math.ceil(length * Math.sin(angle));
  return {
    width: length + 2 * MARGIN, height: 2 * (half + MARGIN), x: MARGIN, y: half + MARGIN,
    inside: (x, y) => Math.hypot(x, y) <= length && Math.abs(Math.atan2(y, x)) <= angle,
    make: () => effect.create(fx, length, angle),
  };
}));

const slash = (effect) => sheet(effect.duration, SLASHES.map((reach) => {
  const angle = SLASH_ANGLE * Math.PI / 180;
  return {
    width: reach + 2 * MARGIN, height: 2 * (reach + MARGIN), x: MARGIN, y: reach + MARGIN,
    inside: (x, y) => Math.hypot(x, y) <= reach && Math.abs(Math.atan2(y, x)) <= angle,
    make: () => effect.create(fx, reach, angle),
  };
}));

const splash = (effect) => sheet(effect.duration, REACHES.map((half) => ({
  width: 2 * half, height: Math.floor(half * SPLASH_HEIGHT), x: half, y: Math.floor(half * SPLASH_HEIGHT),
  inside: () => true,
  make: () => effect.create(fx, half, half * SPLASH_HEIGHT),
})));

const part = (effect, { rows, ...cell }) => sheet(effect.duration, rows.map((row) => ({
  ...cell, inside: () => true, make: () => effect.create(fx, row),
})));

const dust = ({ rows, ...cell }) => sheet(wallDust.duration, rows.map((seed) => ({
  ...cell, inside: (x) => x < 0, make: () => wallDust.create(fx, seed),
})));

const slam = ({ rows, ...cell }) => sheet(windSlam.duration, rows.map((kind) => ({
  ...cell, inside: (x, y) => !kind.wall || y < 0, make: () => windSlam.create(fx, kind),
})));

const sheets = [["fire_burst", burst(fire)], ["wind_cone", cone(windCone)], ["wind_splash", splash(windSplash)],
  ["wall_dust", dust(DUST)], ["wind_slam", slam(SLAM)], ["wind_slash", slash(windSlash)]];
sheets.push(["slime_body", part(body, SLIME_BODY)]);
for (const [name, foe] of Object.entries(FOES)) sheets.push([`${name}_body`, part(foe, { ...FOE_BODY, rows: foe.rows })]);
for (const [name, colors] of Object.entries(death.GOOS)) {
  const parts = death.partsOf(colors);
  for (const [key, cell] of Object.entries(DEATH)) sheets.push([`${name}_${key}`, part(parts[key], cell)]);
}
for (const [name, [effect, cell]] of Object.entries({ ...FOE_FX, ...PARRY_FX, ...FLIGHT_FX, ...COLLECTIBLES })) sheets.push([name, part(effect, cell)]);
sheets.push(...buttons.sheets(fx, fx.fire, encodePNG));
for (const [name, png] of sheets) {
  const file = join(out, `${name}.png`);
  writeFileSync(file, png);
  console.log(`${file}  ${(png.length / 1024).toFixed(0)} KB`);
}
