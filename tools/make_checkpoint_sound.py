#!/usr/bin/env python3
"""Generates the sound of the checkpoint (assets/sounds/checkpoint.wav).

Two soft bell notes, made here from scratch, so there is no third-party asset
or license involved. Usage: python3 tools/make_checkpoint_sound.py
"""
import math

from make_spell_sounds import RATE, save

LENGTH = 0.7
## (start in seconds, pitch in Hz): D5 and A5, a rising fifth.
NOTES = [(0.0, 587.3), (0.11, 880.0)]
## (times the pitch, volume, how fast it dies away)
PARTIALS = [(1.0, 1.0, 7.0), (2.0, 0.35, 11.0), (3.0, 0.12, 16.0)]


def bell(t, pitch):
    if t < 0.0:
        return 0.0
    attack = min(t / 0.005, 1.0)
    return attack * sum(volume * math.exp(-fall * t) * math.sin(2.0 * math.pi * pitch * times * t)
        for times, volume, fall in PARTIALS)


if __name__ == "__main__":
    samples = []
    for i in range(int(LENGTH * RATE)):
        t = i / RATE
        fade_out = min((LENGTH - t) / 0.05, 1.0)
        samples.append(fade_out * sum(bell(t - start, pitch) for start, pitch in NOTES))
    save("checkpoint.wav", samples, 0.35, 0.5)
