#!/usr/bin/env node
// Draws the bursts of the spells into sprite sheets, with pixelfx
// (https://github.com/patch-gg/pixelfx, MIT). The game only uses the images.
//
//   git clone https://github.com/patch-gg/pixelfx /some/where/pixelfx
//   (cd /some/where/pixelfx && git checkout 5294518ce7c72e48b6100a744596e0acf57f2826)
//   node tools/spell_fx/render.mjs /some/where/pixelfx
//
// Each sheet has one row per radius of RADII and one column per frame. Every
// cell is a square of 2 * (radius + MARGIN) px with the burst in the middle, in
// a column as wide as the largest one. Nothing is drawn outside the radius,
// because the drawing shows the area that the spell affects.
// RADII, MARGIN and FPS are also in player/spell_blast.gd: change both.

import { writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import * as fire from "./fire_burst.mjs";
import * as wind from "./wind_burst.mjs";

const RADII = [18, 23, 29, 36, 44, 52];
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
const { encodePNG } = await load("tools/lib/png.mjs");

function sheet(effect) {
  const columns = Math.round(effect.duration * FPS), cell = 2 * (RADII.at(-1) + MARGIN);
  const width = columns * cell, height = RADII.reduce((sum, r) => sum + 2 * (r + MARGIN), 0);
  const image = new Uint8ClampedArray(width * height * 4);
  let top = 0;
  for (const radius of RADII) {
    const size = 2 * (radius + MARGIN), frame = fx.createFrame(size, size);
    const burst = fx.createFx(
      { meta: { duration: effect.duration, options: {} }, create: () => effect.create(fx, radius) },
      { x: size / 2, y: size / 2 });
    for (let column = 0; column < columns; column++) {
      // The first frame is already a little into the burst.
      burst.update(column ? 1 / FPS : 1 / 60);
      fx.clearFrame(frame);
      burst.draw(frame);
      const pixels = fx.composite(frame, new Uint8ClampedArray(size * size * 4), null);
      for (let y = 0; y < size; y++) {
        for (let x = 0; x < size; x++) {
          if (Math.hypot(x + 0.5 - size / 2, y + 0.5 - size / 2) > radius) continue;
          const from = (y * size + x) * 4;
          image.set(pixels.subarray(from, from + 4), ((top + y) * width + column * cell + x) * 4);
        }
      }
    }
    top += size;
  }
  return encodePNG(width, height, image);
}

for (const [name, effect] of [["fire_burst", fire], ["wind_burst", wind]]) {
  const file = join(out, `${name}.png`), png = sheet(effect);
  writeFileSync(file, png);
  console.log(`${file}  ${(png.length / 1024).toFixed(0)} KB`);
}
