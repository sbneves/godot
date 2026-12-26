#!/usr/bin/env python3
"""Generates the sounds of the enemies that attack (assets/sounds/<enemy>_attack.wav and
bone_break.wav), with the tools of make_spell_sounds.py. Change the numbers, run it again and
commit the .wav files. Usage: python3 tools/make_enemy_sounds.py
"""
import math
import random

from make_spell_sounds import RATE, band, crackle, mix, noise, save, shape, swell


def knocks(length, times, pitch, fall, rng):
    """Dry knocks, like bone on bone: short tones that don't fit together."""
    out = [0.0] * int(length * RATE)
    for start, gain in times:
        tones = [(pitch * k * rng.uniform(0.97, 1.03), 1.0 / k) for k in (1.0, 2.76, 5.4)]
        first = int(start * RATE)
        for i in range(first, len(out)):
            t = (i - first) / RATE
            out[i] += gain * math.exp(-t * fall) * min(t / 0.001, 1.0) \
                * sum(g * math.sin(2.0 * math.pi * f * t) for f, g in tones)
    return out


def maw_attack(rng):
    """A growl as it lunges, and the jaws that shut 0.2 s later (SNAP_AT in maw.gd)."""
    length = 0.42
    growl = band(noise(length, rng), lambda t: 230.0 + 500.0 * t, 2.0)
    growl = shape(growl, lambda t: (0.6 + 0.4 * math.sin(2.0 * math.pi * 34.0 * t)) * swell(0.12, 0.26, 1.2)(t))
    snap = knocks(length, [(0.2, 1.0), (0.212, 0.6)], 310.0, 60.0, rng)
    top = max(map(abs, growl))
    save("maw_attack.wav", mix((0.55 / top, growl), (0.5, snap)), 0.3, 2.0)


def bones_attack(rng):
    """Something light thrown, with a rattle."""
    length = 0.3
    air = band(noise(length, rng), lambda t: 700.0 + 900.0 * math.sin(math.pi * t / length), 1.4)
    air = shape(air, swell(0.07, length, 2.0))
    rattle = knocks(length, [(0.0, 0.5), (0.045, 0.35), (0.08, 0.25)], 620.0, 70.0, rng)
    top = max(map(abs, air))
    save("bones_attack.wav", mix((0.8 / top, air), (0.6, rattle)), 0.22, 1.5)


def bone_break(rng):
    length = 0.26
    crack = knocks(length, [(0.0, 1.0), (0.03, 0.5), (0.07, 0.35), (0.12, 0.2)], 480.0, 55.0, rng)
    save("bone_break.wav", mix((1.0, crack), (0.5, shape(crackle(length, 90, rng), swell(0.004, length, 2.0)))), 0.2, 1.8)


def tar_attack(rng):
    """Something wet that comes off the ground: "blop", rising."""
    length = 0.34
    out, phase = [], 0.0
    for i in range(int(length * RATE)):
        t = i / RATE
        phase += 2.0 * math.pi * (95.0 + 330.0 * (t / length) ** 1.6) / RATE
        out.append(math.sin(phase + 0.8 * math.sin(phase * 0.5)))
    blop = shape(out, swell(0.03, length, 1.8))
    wet = band(noise(length, rng), lambda t: 500.0 + 1400.0 * t, 2.5)
    top = max(map(abs, wet))
    save("tar_attack.wav", mix((1.0, blop), (0.5 / top, shape(wet, swell(0.05, length, 2.0)))), 0.26, 1.5)


def wraith_attack(rng):
    """A moan that falls as it dives."""
    length = 0.7
    out, a, b = [], 0.0, 0.0
    for i in range(int(length * RATE)):
        t = i / RATE
        pitch = 520.0 - 330.0 * (t / length) + 9.0 * math.sin(2.0 * math.pi * 7.0 * t)
        a += 2.0 * math.pi * pitch / RATE
        b += 2.0 * math.pi * pitch * 1.19 / RATE
        out.append(math.sin(a) + 0.6 * math.sin(b))
    breath = band(noise(length, rng), lambda t: 1300.0 - 900.0 * t, 1.6)
    top = max(map(abs, breath))
    envelope = swell(0.12, length, 1.5)
    save("wraith_attack.wav", mix((0.45, shape(out, envelope)), (0.9 / top, shape(breath, envelope))), 0.2, 1.2)


if __name__ == "__main__":
    maw_attack(random.Random(1))
    bones_attack(random.Random(2))
    bone_break(random.Random(3))
    tar_attack(random.Random(4))
    wraith_attack(random.Random(5))
