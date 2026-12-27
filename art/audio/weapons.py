"""Rebuild six mono effects from the project's shot and bolt takes.
Run with Python 3, NumPy and SciPy. No random input or network access required.
"""
from pathlib import Path

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfiltfilt

AUDIO = Path(__file__).resolve().parents[2] / "Frosthunt" / "audio" / "weapons"
RATE = 32000
TAU = 2 * np.pi


def read(name):
    rate, data = wavfile.read(AUDIO / (name + ".wav"))
    assert rate == RATE and data.ndim == 1
    return data.astype(float)


SHOT, BOLT = read("shot"), read("bolt")


def time(seconds):
    return np.arange(round(seconds * RATE)) / RATE


def band(x, low, high):
    sections = butter(3, [low, high], btype="bandpass", fs=RATE, output="sos")
    y = sosfiltfilt(sections, x)
    return y / np.max(np.abs(y))


def take(t, sample, pitch, start, low, high, delay=0):
    pointer = ((t - delay) * pitch + start) * RATE
    cut = np.interp(pointer, np.arange(len(sample)), sample, left=0, right=0)
    return band(cut * np.clip((t - delay) / .0004, 0, 1), low, high)


def osc(hz):
    return np.sin(np.cumsum(hz) * TAU / RATE)


def noise(t, low, high):
    # Fixed seed keeps rendered clips repeatable.
    return band(np.random.default_rng(53).normal(size=len(t)), low, high)


def outdoor(x, taps):
    y = x.copy()
    for delay, level in taps:
        i = round(delay * RATE)
        y[i:] += level * x[:-i]
    return y


def save(name, y, fade=.05, peak=.78):
    y = band(np.tanh(y), 34, 13100)
    t = time(len(y) / RATE)
    y *= np.clip(np.minimum(t / .00035, (t[-1] - t) / fade), 0, 1)
    y *= peak / np.max(np.abs(y))
    print(name, len(y), "samples, RMS", round(10 * np.log10(np.mean(y*y)), 1), "dBFS")
    wavfile.write(AUDIO / (name + ".wav"), RATE, np.rint(32767 * y).astype("<i2"))


def pistol():
    t = time(.58)
    crack = take(t, SHOT, 1.26, .015, 400, 11000)
    body = take(t, SHOT, .41, .017, 100, 540)
    slide = take(t, BOLT, 1.22, .017, 600, 9500, .038)
    punch = osc(121 + 180 * np.exp(-t / .012)) * np.exp(-t / .028)
    dry = 1.2 * crack + .69 * body * np.exp(-t / .10) + .42 * punch + .27 * slide
    save("pistol", outdoor(dry, [(.081, .18), (.172, -.105), (.232, .058)]))


def thompson():
    # A compact low report and a distinct metal return between successive shots.
    t = time(.216)
    edge = take(t, SHOT, .88, .016, 550, 5700)
    core = take(t, SHOT, .285, .017, 80, 520)
    action = take(t, BOLT, .75, .063, 900, 5800, .05)
    kick = osc(86 + 139 * np.exp(-t / .009)) * np.exp(-t / .022)
    dry = (1.17 * edge + 1.04 * core) * np.exp(-t / .047) + .53 * kick + .43 * action
    save("thompson", outdoor(dry, [(.066, .13), (.103, -.07)]), peak=.70)


def plasma(charged):
    t = time(1.12 if charged else .55)
    v = t / (1.72 if charged else 1.)
    pitch = (124 + 1410 * np.exp(-v / .028) + 226 * np.exp(-v / .135))
    pitch *= .73 if charged else 1.
    arc = osc(pitch + 53 * osc(pitch * 1.51)) + .45 * osc(pitch * 1.034)
    arc += .24 * osc(pitch * 2.51) + .18 * osc(pitch * 3.87)
    snap = take(t, SHOT, 1.48, .016, 1100, 11500)
    low = osc(68 + 151 * np.exp(-v / .024)) * np.exp(-v / .068)
    dry = .6 * arc * np.exp(-v / .083) + .84 * snap + .56 * low
    if charged:
        # Charged discharge fractures into two secondary arcs with a low rumbling tail.
        dry *= .84
        dry += 1.06 * take(t, SHOT, .27, .016, 65, 650) * np.exp(-t / .27)
        for delay, hz in [(.032, 1800), (.091, 910)]:
            age = np.maximum(t - delay, 0.)
            flash = osc(90 + hz * np.exp(-age / .017))
            dry += .35 * flash * np.clip(age / .002, 0., 1.) * np.exp(-age / .063)
        dry += .74 * noise(t, 49, 145) * np.exp(-t / .26)
        dry += .57 * noise(t, 940, 7000) * np.exp(-t / .17)
    save("charged" if charged else "plasma", outdoor(dry, [(.103, .19), (.162, -.105), (.29, .054)]))


def windup():
    t = time(1.4)
    f = t / 1.4
    pitch = 94 + 292 * f + 182 * f ** 3
    ripple = .76 + .24 * osc(6 + 23 * f ** 2)
    coils = .4 * osc(pitch) + .18 * osc(2.012 * pitch) + .12 * osc(2.986 * pitch)
    whine = .12 * osc(3.015 * pitch + 30 * osc(.49 * pitch))
    motor = .19 * noise(t, 280, 3700) + .15 * osc(88 + 19 * f)
    start = take(t, BOLT, .72, .06, 180, 6800)
    save("windup", .39 * start + ((coils + whine) * ripple + motor) * (.15 + .69 * f), peak=.57)


def vent():
    t = time(1.18)
    valve = take(t, BOLT, .72, .016, 260, 7500)
    lock = take(t, BOLT, .52, .062, 320, 4100, .88)
    hiss = noise(t, 1500, 10100) + .51 * noise(t, 395, 1580)
    turbine = osc(99 + 535 * np.exp(-t / .34))
    pressure = np.clip((t - .041) / .03, 0, 1) * np.exp(-t / .335)
    save("vent", .54 * valve + .29 * lock + (hiss + .13 * turbine) * pressure, peak=.6)


if __name__ == "__main__":
    pistol()
    thompson()
    plasma(False)
    plasma(True)
    windup()
    vent()
