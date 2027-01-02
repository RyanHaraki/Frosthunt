"""Bake the Blackwater vocal session. Run after spino.py with the new Sound reel."""
from pathlib import Path
import sys

import numpy as np
from scipy import signal
from scipy.io import wavfile

out = Path(__file__).resolve().parents[2] / "Frosthunt/audio/spino"
rate, raw = wavfile.read(sys.argv[1])
raw = raw.astype(float).mean(axis=1)
hz = 44100

def band(x, lo=39, hi=7800):
    sos = signal.butter(3, [lo, hi], btype="bandpass", fs=hz, output="sos")
    return signal.sosfilt(sos, x)

def unit(x):
    return x / max(np.std(x), 1e-8)

def mix(x, y, delay, gain):
    start = round(hz * delay)
    n = min(len(y), len(x) - start)
    x[start:start+n] += y[:n] * gain

def save(name, x, gain):
    t = np.arange(len(x)) / hz
    edge = np.minimum(1, np.minimum(t / .016, (t[-1]-t) / .16))
    wave = np.tanh(unit(x) * gain) * edge
    wavfile.write(out / (name+".wav"), hz, np.int16(wave * 28500))

def take(a, b, speed, tremolo):
    x = raw[round(rate*a):round(rate*b)]
    t = np.arange(round(len(x)*hz/(rate*speed))) / hz
    # A slight pulse in the sustained part of the whistle.
    wobble = np.sin(t * 31. + .6*np.sin(7.*t)) * tremolo
    index = (t + wobble * np.minimum(t, 1.)) * rate * speed
    return unit(band(np.interp(index, np.arange(len(x)), x)))

def reflections(dry):
    # A few early bank returns and a softer, diffuse treeline return.
    echo = band(dry, 85, 2350)
    wet = np.pad(dry, (0, round(.84*hz)))
    for delay, gain in ((.115,.18),(.223,.13),(.367,.075)):
        mix(wet, echo, delay, gain)
    t = np.arange(hz) / hz
    ir = np.random.default_rng(99).normal(size=hz) * np.exp(-4*t)
    ir *= np.minimum(t*9, 1.)
    mix(wet, signal.fftconvolve(echo, ir/np.linalg.norm(ir)), .07, .26)
    return wet

for i, (a,b,s) in enumerate(((.42,3.7,.81),(4.97,8.68,.76),(10.04,13.62,.85))):
    x = take(a,b,s,.00066)
    # The lower register pushes through before the higher note opens up.
    lower = take(a,b,s*.496,.00084)
    t = np.arange(len(x))/hz
    x += lower[:len(x)] * (.64-.34*np.minimum(t/2.,1.)) * np.minimum(1.,(t[-1]-t)*1.5)
    x = band(x + .13*np.tanh(x*2), 55, 4900)
    save(f"call{i}", reflections(x), .23)
    # The field caller plays a shorter, small speaker rendition.
    speaker = signal.resample(x, round(len(x)*.79))
    speaker = unit(band(speaker, 270, 3000))
    save(f"lure{i}", band(np.tanh(.65*speaker),245,3200),.22)

for i,(a,b,s) in enumerate(((15.08,16.61,.91),(18.5,20.45,.78),(22.05,23.78,.93))):
    warning = take(a,b,s,.00016)
    mix(warning, take(a,b,s*.496,0), .025, .22)
    save(f"warn{i}", reflections(warning), .26)

for i,(a,b,s) in enumerate(((25.52,26.21,.65),(27.78,28.6,.78),(30.12,30.87,.82))):
    breath = take(a,b,s,0)
    if i == 0:
        mix(breath, take(27.82,28.5,.81,0), .07, 1.4)
    save(f"huff{i}", breath, .18)
