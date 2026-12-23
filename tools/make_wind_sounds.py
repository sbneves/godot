#!/usr/bin/env python3
"""Generates the sounds of the wind spell (assets/sounds/wind_*.wav).

They are filtered noise, made here from scratch, so there is no third-party
asset or license involved. Change the numbers, run it again and commit the
.wav files. Usage: python3 tools/make_wind_sounds.py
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


def cast(rng):
    """A quick "fwip": the pitch goes up and comes back down."""
    length = 0.32
    bump = lambda t: math.sin(math.pi * min(t / length, 1.0) ** 0.7)
    air = band(noise(length, rng), lambda t: 600.0 + 1900.0 * bump(t), 2.2)
    hiss = band(noise(length, rng), lambda t: 2500.0 + 2500.0 * bump(t), 1.0)
    save("wind_cast.wav", shape(mix((1.0, air), (0.25, hiss)), swell(0.05, length, 1.8)), 0.7)


def burst(rng):
    """A gust: a soft thump and air that rushes out and settles."""
    length = 0.75
    air = band(noise(length, rng), lambda t: 350.0 + 1700.0 * math.exp(-t * 6.0), 1.3)
    whistle = band(noise(length, rng), lambda t: 750.0 + 1100.0 * math.exp(-t * 4.0), 9.0)
    body = shape(mix((1.0, air), (0.9, whistle)), swell(0.025, length, 2.2))
    # The pitch of the thump falls from 210 to 70 Hz.
    thump = []
    phase = 0.0
    for i in range(len(body)):
        t = i / RATE
        phase += 2.0 * math.pi * (70.0 + 140.0 * math.exp(-t * 22.0)) / RATE
        thump.append(math.sin(phase) * math.exp(-t * 16.0) * min(t / 0.004, 1.0))
    save("wind_burst.wav", mix((1.0, body), (0.35, thump)), 0.85)


def charge(rng):
    """Wind that whirls, in a seamless loop: the game raises pitch and volume."""
    length, overlap = 1.2, 0.2
    turn = lambda t: math.sin(2.0 * math.pi * 5.0 * t / length)
    total = length + overlap
    air = band(noise(total, rng), lambda t: 750.0 + 200.0 * turn(t), 2.5)
    whistle = band(noise(total, rng), lambda t: 1250.0 + 250.0 * turn(t), 10.0)
    raw = shape(mix((1.0, air), (0.8, whistle)), lambda t: 0.8 + 0.2 * turn(t))
    # What comes after the end fades into the beginning.
    n, fade = int(length * RATE), int(overlap * RATE) - 1
    loop = raw[:n]
    for i in range(fade):
        a = 0.5 * math.pi * i / fade
        loop[i] = raw[i] * math.sin(a) + raw[n + i] * math.cos(a)
    save("wind_charge.wav", loop, 0.6)


if __name__ == "__main__":
    cast(random.Random(1))
    burst(random.Random(2))
    charge(random.Random(3))
