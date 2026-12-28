#!/usr/bin/env python3
"""Generates wind_slam.wav, and has the tools the other sound scripts use.

It is filtered noise, made here from scratch, so there is no third-party asset or license
involved. The other sounds of the spells came from ElevenMusic (see CLAUDE.md). Change the
numbers, run it again and commit the .wav file. Usage: python3 tools/make_spell_sounds.py
"""
import math
import random
import struct
import wave
from pathlib import Path

RATE = 44100
OUT = Path(__file__).resolve().parent.parent / "brackleys-beginner-tutorial/assets/sounds"


def band(noise, freq, q):
    """Band-pass (state variable filter). `freq(t)` in Hz can move over time."""
    low = mid = 0.0
    out = []
    for i, x in enumerate(noise):
        g = math.tan(math.pi * min(freq(i / RATE), RATE * 0.45) / RATE)
        k = 1.0 / q
        v = (mid + g * (x - low)) / (1.0 + g * (g + k))
        w = low + g * v
        mid, low = 2.0 * v - mid, 2.0 * w - low
        out.append(v * k)
    return out


def noise(seconds, rng):
    return [rng.uniform(-1.0, 1.0) for _ in range(int(seconds * RATE))]


def mix(*layers):
    return [sum(gain * s[i] for gain, s in layers) for i in range(len(layers[0][1]))]


def shape(samples, envelope):
    return [s * envelope(i / RATE) for i, s in enumerate(samples)]


def swell(attack, length, curve):
    """Rises until `attack` and dies away until `length`."""
    def envelope(t):
        if t < attack:
            return math.sin(0.5 * math.pi * t / attack) ** 2
        return max(0.0, 1.0 - (t - attack) / (length - attack)) ** curve
    return envelope


def save(name, samples, peak, drive=1.5):
    """`drive` flattens the highest peaks, so it sounds louder and fuller."""
    top = max(abs(s) for s in samples)
    data = [int(32767 * peak * math.tanh(drive * s / top) / math.tanh(drive)) for s in samples]
    with wave.open(str(OUT / name), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(struct.pack("<%dh" % len(data), *data))


def thump(count, low, drop, decay):
    """A soft kick whose pitch falls to `low` Hz."""
    out = []
    phase = 0.0
    for i in range(count):
        t = i / RATE
        phase += 2.0 * math.pi * (low + drop * math.exp(-t * 22.0)) / RATE
        out.append(math.sin(phase) * math.exp(-t * decay) * min(t / 0.004, 1.0))
    return out


def crackle(seconds, per_second, rng):
    """Sparks: tiny bursts of noise at random moments, each at its own pitch."""
    out = [0.0] * int(seconds * RATE)
    for _ in range(int(seconds * per_second)):
        start = rng.randrange(len(out))
        size = rng.uniform(0.2, 1.0) ** 2
        fall = rng.uniform(300.0, 900.0)
        pitch = 2.0 * math.pi * rng.uniform(1200.0, 4500.0)
        for i in range(start, min(start + int(0.015 * RATE), len(out))):
            t = (i - start) / RATE
            out[i] += size * math.exp(-t * fall) * (math.sin(pitch * t) + rng.uniform(-0.6, 0.6))
    return out


def wind_slam(rng):
    """An enemy thrown against a wall: a dull thud, with the air knocked out of it."""
    length = 0.32
    puff = band(noise(length, rng), lambda t: 240.0 + 900.0 * math.exp(-t * 26.0), 0.8)
    kick = thump(int(length * RATE), 70.0, 170.0, 15.0)
    save("wind_slam.wav", mix((0.8, shape(puff, swell(0.003, length, 3.5))), (0.9, kick)), 0.32, 2.0)


if __name__ == "__main__":
    wind_slam(random.Random(7))
