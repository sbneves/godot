#!/usr/bin/env python3
"""Generates the sounds of the parry (assets/sounds/parry.wav, parry_critical.wav; player/parry.gd).

Made here from scratch, with no recordings: no third-party asset or license involved. Both ring with
the same notes, so the critical hit sounds like the answer to the parry. Change the numbers, run it
again and commit the .wav files. Needs numpy. Usage: python3 tools/make_parry_sounds.py
"""
import wave
from pathlib import Path

import numpy as np

RATE = 44100
OUT = Path(__file__).resolve().parent.parent / "brackleys-beginner-tutorial/assets/sounds"
ROOT = 587.33  # D5


def times(length):
    return np.arange(int(length * RATE)) / RATE


def tone(freq, t):
    """`freq`: a number, or one per sample."""
    return np.sin(2 * np.pi * np.cumsum(np.broadcast_to(freq, t.shape)) / RATE)


def filtered(length, low, high, rng):
    """Noise between two frequencies, with soft edges."""
    n = int(length * RATE)
    freqs = np.fft.rfftfreq(n, 1 / RATE) + 1e-9
    gain = 1 / (1 + (low / freqs) ** 4) / (1 + (freqs / high) ** 4)
    out = np.fft.irfft(np.fft.rfft(rng.uniform(-1, 1, n)) * gain, n)
    return out / np.abs(out).max()


def sweep(length, start, end, rng, bands=14):
    """Noise whose pitch glides from `start` to `end` Hz: narrow bands that take turns."""
    t = times(length)
    centers = np.geomspace(start, end, bands)
    out = np.zeros(len(t))
    for i, center in enumerate(centers):
        turn = np.clip(1 - np.abs(t / length * (bands - 1) - i) / 1.6, 0, 1) ** 2
        out += filtered(length, center * 0.75, center * 1.35, rng) * turn
    return out / np.abs(out).max()


def ring(length, notes, fall, rng):
    """Glass and steel: each note is a pair slightly out of tune, and the high ones die first."""
    t = times(length)
    out = np.zeros(len(t))
    for freq, gain in notes:
        for detune in (1.0, 1.0035):
            out += gain * np.sin(2 * np.pi * freq * detune * t + rng.uniform(0, 6)) * np.exp(-t * fall * (freq / ROOT) ** 0.6)
    return out * np.minimum(t / 0.0015, 1)


def place(length, *layers):
    """(gain, start in seconds, samples)"""
    out = np.zeros(int(length * RATE))
    for gain, start, samples in layers:
        at = int(start * RATE)
        part = samples[:len(out) - at]
        out[at:at + len(part)] += gain * part
    return out


def room(dry, amount, decay, rng):
    """A stone hall."""
    t = times(decay)
    echo = filtered(decay, 250, 5200, rng) * np.exp(-t * 6.0 / decay) * np.minimum(t / 0.012, 1)
    n = len(dry) + len(echo)
    wet = np.fft.irfft(np.fft.rfft(dry, n) * np.fft.rfft(echo, n), n)[:len(dry)]
    return dry + amount * wet * np.abs(dry).max() / np.abs(wet).max()


def save(name, samples, peak, drive):
    samples = np.tanh(drive * samples / np.abs(samples).max()) / np.tanh(drive)
    samples[-2000:] *= np.linspace(1, 0, 2000)
    with wave.open(str(OUT / name), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((samples * peak * 32767).astype("<i2").tobytes())


def parry(rng):
    """The blow stopped: a bright clash that rings, and the air (and the time) that slows down after it."""
    length = 1.5
    t = times(length)
    click = filtered(0.05, 1800, 9000, rng) * np.exp(-times(0.05) * 120)
    clash = ring(length, [(ROOT * 2, 1.0), (ROOT * 3, 0.8), (ROOT * 4.02, 0.55), (ROOT * 5.43, 0.4), (ROOT * 7.6, 0.25)], 3.4, rng)
    knock = tone(150 + 260 * np.exp(-t * 45), t) * np.exp(-t * 17)
    gust = sweep(0.75, 2600, 260, rng) * np.sin(np.pi * np.linspace(0, 1, int(0.75 * RATE)) ** 0.45) ** 1.5
    slowing = tone(210 * 2 ** (-1.6 * np.minimum(t / 0.9, 1)), t) * np.sin(np.pi * np.minimum(t / 1.1, 1)) ** 2
    dry = place(length, (0.9, 0, click), (0.42, 0, clash), (0.9, 0, knock), (0.6, 0.015, gust), (0.28, 0.05, slowing))
    save("parry.wav", room(dry, 0.35, 0.9, rng), 0.45, 1.6)


def critical(rng):
    """The answer: a crack, a heavy blow that sinks, the same ring a fifth higher and fire that roars away."""
    length = 1.5
    t = times(length)
    crack = filtered(0.09, 900, 8000, rng) * np.exp(-times(0.09) * 60)
    blow = np.tanh(3 * tone(48 + 230 * np.exp(-t * 20), t)) * np.exp(-t * 7.5)
    body = filtered(0.5, 160, 1500, rng) * np.exp(-times(0.5) * 11)
    steel = ring(length, [(ROOT * 3, 1.0), (ROOT * 4.5, 0.7), (ROOT * 6.03, 0.45), (ROOT * 8.1, 0.3)], 3.0, rng)
    flutter = 1 + 0.35 * np.sin(2 * np.pi * 17 * times(1.0)) * np.sin(2 * np.pi * 6.3 * times(1.0))
    roar = sweep(1.0, 1900, 220, rng) * np.exp(-times(1.0) * 3.4) * np.minimum(times(1.0) / 0.05, 1) * flutter
    dry = place(length, (1.0, 0, crack), (0.8, 0.004, blow), (1.1, 0, body), (0.2, 0.01, steel), (0.75, 0.03, roar))
    save("parry_critical.wav", room(dry, 0.3, 0.8, rng), 0.49, 2.2)


if __name__ == "__main__":
    parry(np.random.default_rng(3))
    critical(np.random.default_rng(5))
