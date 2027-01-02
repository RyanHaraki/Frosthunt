"""Cut three dry sniff cues from the nine-second Sound session WAV."""
from pathlib import Path
import sys

import numpy as np
from scipy import signal
from scipy.io import wavfile

out = Path(__file__).resolve().parents[2] / "Frosthunt/audio/observe"
out.mkdir(exist_ok=True)
rate, raw = wavfile.read(sys.argv[1])
raw = raw.astype(float).mean(axis=1)
hz = 44100

# Retain the onset of the inhale. A lower register adds chest resonance.
for i, (start, end, speed) in enumerate(((.09, .63, .85), (1.49, 2.11, .90), (7.46, 8.07, .86)), 1):
    sample = raw[round(rate*start):round(rate*end)]
    size = round(len(sample)*hz/(rate*speed))
    x = signal.resample(sample, size)
    low = signal.resample(sample, round(size*1.56))[:size]
    x += .66 * low
    x = signal.sosfilt(signal.butter(3, [72, 7200], "bandpass", fs=hz, output="sos"), x)
    t = np.arange(size) / hz
    fade = np.minimum(1., np.minimum(t/.03, (t[-1]-t)/.10))
    clip = np.tanh(x / np.std(x) * .24) * fade
    wavfile.write(out / f"sniff{i}.wav", hz, np.int16(clip * 28500))
