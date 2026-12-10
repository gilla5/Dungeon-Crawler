#!/usr/bin/env python3
"""Synthesise the game's sound effects as 16-bit mono 22.05 kHz PCM WAV files.

Pure standard library (wave + struct + math). Deterministic: running it twice
gives byte-identical files, so regenerated assets do not show up as git diffs.

    python tool/gen_sfx.py assets/audio
"""
import math
import os
import struct
import sys
import wave

RATE = 22050
TAU = 2.0 * math.pi


class Noise:
    """Tiny LCG white-noise source in [-1, 1); seeded so output is stable."""

    def __init__(self, seed):
        self.state = seed & 0xFFFFFFFF

    def next(self):
        self.state = (1664525 * self.state + 1013904223) & 0xFFFFFFFF
        return (self.state >> 8) / 8388608.0 - 1.0


def n_samples(seconds):
    return int(round(seconds * RATE))


def silence(seconds):
    return [0.0] * n_samples(seconds)


def osc(shape, phase):
    """One cycle of a waveform; phase is in cycles (not radians)."""
    p = phase - math.floor(phase)
    if shape == 'sine':
        return math.sin(TAU * p)
    if shape == 'square':
        return 1.0 if p < 0.5 else -1.0
    if shape == 'saw':
        return 2.0 * p - 1.0
    if shape == 'tri':
        return 4.0 * abs(p - 0.5) - 1.0
    raise ValueError(shape)


def tone(seconds, f0, f1=None, shape='sine', vibrato_hz=0.0, vibrato_depth=0.0):
    """A tone gliding exponentially from f0 to f1 (phase-continuous)."""
    f1 = f0 if f1 is None else f1
    n = n_samples(seconds)
    out, phase = [], 0.0
    for i in range(n):
        t = i / max(1, n - 1)
        f = f0 * (f1 / f0) ** t
        if vibrato_hz:
            f *= 1.0 + vibrato_depth * math.sin(TAU * vibrato_hz * i / RATE)
        phase += f / RATE
        out.append(osc(shape, phase))
    return out


def noise(seconds, seed):
    src = Noise(seed)
    return [src.next() for _ in range(n_samples(seconds))]


def lowpass(samples, cut0, cut1=None):
    """One-pole low-pass whose cutoff glides from cut0 to cut1 (Hz)."""
    cut1 = cut0 if cut1 is None else cut1
    n, y, out = len(samples), 0.0, []
    for i, x in enumerate(samples):
        cut = cut0 * (cut1 / cut0) ** (i / max(1, n - 1))
        a = 1.0 - math.exp(-TAU * cut / RATE)
        y += a * (x - y)
        out.append(y)
    return out


def highpass(samples, cut):
    low = lowpass(samples, cut)
    return [x - l for x, l in zip(samples, low)]


def env(samples, attack=0.005, decay_rate=6.0):
    """Linear attack then exponential decay; decay_rate ~ e-folds per sound."""
    n = len(samples)
    a = max(1, n_samples(attack))
    out = []
    for i, x in enumerate(samples):
        g = min(1.0, i / a) * math.exp(-decay_rate * i / n)
        out.append(x * g)
    return out


def gain(samples, g):
    return [x * g for x in samples]


def mix(*tracks):
    n = max(len(t) for t in tracks)
    out = [0.0] * n
    for t in tracks:
        for i, x in enumerate(t):
            out[i] += x
    return out


def concat(*tracks):
    out = []
    for t in tracks:
        out.extend(t)
    return out


def at(offset_seconds, samples):
    return silence(offset_seconds) + samples


def note(freq, seconds, shape='square', decay=4.0):
    """A plucked note with a soft octave harmonic."""
    body = mix(tone(seconds, freq, shape=shape),
               gain(tone(seconds, freq * 2.0, shape='sine'), 0.3))
    return env(body, attack=0.004, decay_rate=decay)


def finish(samples, peak=0.89, fade=0.003):
    """Remove DC, fade the edges (no clicks) and normalise to `peak`."""
    mean = sum(samples) / len(samples)
    s = [x - mean for x in samples]
    f = min(n_samples(fade), len(s) // 2)
    for i in range(f):
        s[i] *= i / f
        s[-1 - i] *= i / f
    top = max(1e-9, max(abs(x) for x in s))
    return [x * peak / top for x in s]


def write_wav(path, samples):
    pcm = struct.pack('<%dh' % len(samples),
                      *(int(round(max(-1.0, min(1.0, x)) * 32767)) for x in samples))
    with wave.open(path, 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)   # 16-bit
        w.setframerate(RATE)
        w.writeframes(pcm)


# ---------------------------------------------------------------- effects --

def sword_swing():
    # Air whoosh: noise through a filter that opens then closes.
    d = 0.20
    half = lowpass(noise(d / 2, 11), 500, 5000) + lowpass(noise(d / 2, 12), 5000, 700)
    body = highpass(half, 300)
    n = len(body)
    return [x * math.sin(math.pi * i / n) ** 1.5 for i, x in enumerate(body)]


def hit():
    # Crunch (bright noise) on top of a thump (falling sine).
    crunch = env(lowpass(noise(0.09, 21), 6000, 900), attack=0.001, decay_rate=7.0)
    thump = env(tone(0.14, 190, 55), attack=0.001, decay_rate=5.0)
    return mix(gain(crunch, 0.8), thump)


def enemy_death():
    fall = env(tone(0.45, 420, 70, shape='saw', vibrato_hz=28, vibrato_depth=0.04),
               attack=0.005, decay_rate=3.5)
    grit = env(lowpass(noise(0.30, 31), 3000, 400), attack=0.002, decay_rate=5.0)
    return mix(lowpass(fall, 3500), gain(grit, 0.5))


def player_hurt():
    yelp = env(tone(0.26, 330, 140, shape='square', vibrato_hz=35, vibrato_depth=0.06),
               attack=0.003, decay_rate=4.0)
    thud = env(tone(0.10, 120, 60), attack=0.001, decay_rate=5.0)
    return mix(lowpass(yelp, 2600), gain(thud, 0.7))


def pickup():
    return concat(note(1318.5, 0.07, shape='tri', decay=2.5),
                  note(1975.5, 0.14, shape='tri', decay=4.5))


def level_up():
    freqs = [523.25, 659.25, 783.99, 1046.5]            # C5 E5 G5 C6
    step = 0.09
    parts = [at(i * step, note(f, 0.20, decay=3.0)) for i, f in enumerate(freqs)]
    parts.append(at(len(freqs) * step, note(1318.5, 0.45, shape='tri', decay=4.0)))
    return lowpass(mix(*parts), 5000)


def boss_slam():
    boom = env(tone(0.65, 95, 32), attack=0.002, decay_rate=4.5)
    rumble = env(lowpass(noise(0.55, 41), 900, 120), attack=0.002, decay_rate=5.0)
    crack = env(lowpass(noise(0.05, 42), 7000, 2000), attack=0.001, decay_rate=6.0)
    return mix(boom, gain(rumble, 0.9), gain(crack, 0.5))


def victory():
    seq = [(392.00, 0.12), (523.25, 0.12), (659.25, 0.12), (783.99, 0.24),
           (659.25, 0.12), (783.99, 0.60)]              # G4 C5 E5 G5 E5 G5
    parts, t = [], 0.0
    for f, d in seq:
        parts.append(at(t, note(f, d + 0.10, decay=3.0)))
        parts.append(at(t, gain(note(f / 2.0, d + 0.10, shape='tri', decay=3.0), 0.5)))
        t += d
    return lowpass(mix(*parts), 4500)


def defeat():
    seq = [(329.63, 0.26), (293.66, 0.26), (261.63, 0.26), (220.00, 0.80)]  # E4 D4 C4 A3
    parts, t = [], 0.0
    for f, d in seq:
        parts.append(at(t, note(f, d + 0.12, shape='tri', decay=2.5)))
        parts.append(at(t, gain(note(f / 2.0, d + 0.12, shape='saw', decay=2.5), 0.25)))
        t += d
    return lowpass(mix(*parts), 2200)


def ambience_loop():
    # Seamless loop: every partial completes a whole number of cycles in `d`
    # seconds, and the noise bed is cross-faded onto its own start.
    d = 6.0
    n = n_samples(d)
    drone = []
    for i in range(n):
        t = i / RATE
        lfo = 0.75 + 0.25 * math.sin(TAU * 0.5 * t)       # 3 cycles
        drone.append(lfo * (math.sin(TAU * 55.0 * t)      # 330 cycles
                            + 0.5 * math.sin(TAU * 82.5 * t)   # 495 cycles
                            + 0.25 * math.sin(TAU * 110.0 * t)))
    xf = n_samples(0.5)
    bed = lowpass(noise(d + 0.5, 51), 400)
    wind = bed[:n]
    for i in range(xf):
        k = i / xf
        wind[i] = bed[n + i] * (1.0 - k) + bed[i] * k
    return mix(drone, gain(wind, 2.0))


EFFECTS = {
    'sword_swing': (sword_swing, 0.89),
    'hit': (hit, 0.89),
    'enemy_death': (enemy_death, 0.89),
    'player_hurt': (player_hurt, 0.89),
    'pickup': (pickup, 0.70),
    'level_up': (level_up, 0.80),
    'boss_slam': (boss_slam, 0.89),
    'victory': (victory, 0.80),
    'defeat': (defeat, 0.80),
}


def main(out_dir):
    os.makedirs(out_dir, exist_ok=True)
    for name, (make, peak) in EFFECTS.items():
        write_wav(os.path.join(out_dir, name + '.wav'), finish(make(), peak=peak))
    # No edge fade on the loop: it must wrap without a dip.
    write_wav(os.path.join(out_dir, 'ambience_loop.wav'),
              finish(ambience_loop(), peak=0.50, fade=0.0))


if __name__ == '__main__':
    main(sys.argv[1] if len(sys.argv) > 1 else os.path.join('assets', 'audio'))
