#!/usr/bin/env python3
"""Generates the sounds of the spells (assets/sounds/wind_*.wav, fire_*.wav).

They are filtered noise, made here from scratch, so there is no third-party
asset or license involved. Change the numbers, run it again and commit the
.wav files. Usage: python3 tools/make_spell_sounds.py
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


def seamless(raw, length):
    """A loop of `length`: what comes after the end fades into the beginning."""
    n = int(length * RATE)
    fade = len(raw) - n
    loop = raw[:n]
    for i in range(fade):
        a = 0.5 * math.pi * i / fade
        loop[i] = raw[i] * math.sin(a) + raw[n + i] * math.cos(a)
    return loop


def breath(noise, freq, q):
    """`band` twice: no hiss left above and no rumble below, just soft air."""
    return band(band(noise, freq, q), freq, q)


# The wind is also the jump, heard many times a minute, so its sounds have no
# hard edges: slow attacks, no thump, no whistle, and low volumes (`save` with
# little `drive`). The power comes from a full low-mid body, which phone
# speakers can still play.


def wind_cast(rng):
    """A light breath that leads into the gust."""
    length = 0.3
    bump = lambda t: math.sin(math.pi * min(t / length, 1.0) ** 0.7)
    air = breath(noise(length, rng), lambda t: 450.0 + 500.0 * bump(t), 0.9)
    save("wind_cast.wav", shape(air, swell(0.09, length, 2.0)), 0.2, 0.5)


def wind_burst(rng):
    """A soft gust: air that swells, opens up and settles, "fuuu"."""
    length = 0.8
    air = breath(noise(length, rng), lambda t: 320.0 + 480.0 * math.exp(-((t - 0.1) / 0.14) ** 2), 0.8)
    body = breath(noise(length, rng), lambda t: 260.0 - 80.0 * t, 1.0)
    gust = mix((1.0, shape(air, swell(0.08, length, 2.6))),
        (0.8, shape(body, swell(0.12, length, 2.0))))
    save("wind_burst.wav", gust, 0.36, 0.5)


def wind_charge(rng):
    """Wind that whirls, in a seamless loop: the game raises pitch and volume."""
    length, overlap = 1.2, 0.2
    turn = lambda t: math.sin(2.0 * math.pi * 3.0 * t / length)
    total = length + overlap
    air = breath(noise(total, rng), lambda t: 520.0 + 130.0 * turn(t), 1.3)
    raw = shape(air, lambda t: 0.8 + 0.2 * turn(t))
    save("wind_charge.wav", seamless(raw, length), 0.32, 0.5)


def wind_slam(rng):
    """An enemy thrown against a wall: a dull thud, with the air knocked out of it."""
    length = 0.32
    puff = band(noise(length, rng), lambda t: 240.0 + 900.0 * math.exp(-t * 26.0), 0.8)
    kick = thump(int(length * RATE), 70.0, 170.0, 15.0)
    save("wind_slam.wav", mix((0.8, shape(puff, swell(0.003, length, 3.5))), (0.9, kick)), 0.32, 2.0)


# The fire is a little louder than the wind, but no louder than the rest of the
# game: about the loudness of the hurt and checkpoint sounds at full charge.


def fire_cast(rng):
    """A flame that lights up and flies off: "fwoosh", falling in pitch."""
    length = 0.38
    flame = band(noise(length, rng), lambda t: 500.0 + 1500.0 * math.exp(-t * 9.0), 1.0)
    roar = band(noise(length, rng), lambda t: 420.0 - 400.0 * t, 1.5)
    sparks = crackle(length, 60, rng)
    body = mix((1.0, flame), (0.8, roar), (0.3, sparks))
    save("fire_cast.wav", shape(body, swell(0.02, length, 1.6)), 0.25, 2.0)


def fire_burst(rng):
    """An explosion: a hard, dirty blast, then embers that crackle."""
    length = 0.85
    blast = band(noise(length, rng), lambda t: 280.0 + 2200.0 * math.exp(-t * 14.0), 0.7)
    rumble = band(noise(length, rng), lambda t: 180.0 + 250.0 * math.exp(-t * 5.0), 1.2)
    body = shape(mix((1.0, blast), (1.0, rumble)), swell(0.004, length, 3.0))
    embers = shape(crackle(length, 70, rng), swell(0.12, length, 1.3))
    kick = thump(len(body), 55.0, 190.0, 11.0)
    save("fire_burst.wav", mix((1.0, body), (0.6, kick), (0.22, embers)), 0.3, 3.0)


def fire_charge(rng):
    """A fire that roars and crackles, in a seamless loop like the wind one."""
    length, overlap = 1.6, 0.2
    total = length + overlap
    # Two flickers that fit the loop a whole number of times.
    flicker = lambda t: 0.6 * math.sin(2.0 * math.pi * 11.0 * t / length) \
        + 0.4 * math.sin(2.0 * math.pi * 17.0 * t / length + 1.0)
    roar = band(noise(total, rng), lambda t: 480.0 + 90.0 * flicker(t), 1.2)
    raw = shape(roar, lambda t: 0.75 + 0.25 * flicker(t))
    raw = mix((1.0, raw), (0.45, crackle(total, 28, rng)))
    save("fire_charge.wav", seamless(raw, length), 0.3, 2.5)


if __name__ == "__main__":
    wind_cast(random.Random(1))
    wind_burst(random.Random(2))
    wind_charge(random.Random(3))
    fire_cast(random.Random(4))
    fire_burst(random.Random(5))
    fire_charge(random.Random(6))
    wind_slam(random.Random(7))
