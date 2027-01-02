"""Cut the 30 s Sound session into individual dry, mono calls.

Pass the original session WAV as argument. The checked-in game clips are
ready to use. The reed from paras.py adds a quiet shared crest resonance.
"""
import sys
from pathlib import Path
import numpy as np
from scipy import signal
from scipy.io import wavfile

folder = Path(__file__).resolve().parents[2] / "Frosthunt/audio/paras"
rate, raw = wavfile.read(sys.argv[1])
raw = raw.astype(float).mean(axis=1)
starts = [0, 2.96, 5.96, 9.04, 11.95, 14.94, 17.96, 21.04, 23.96, 27.18]
ends = [2.06, 3.88, 7.94, 10.72, 13.62, 15.94, 19.49, 23.05, 25.99, 29.21]
speeds = [1., 1.03, .95, 1.07, 1.09, .89, .94, 1.04, .98, 1.]
for i, (start, end, speed) in enumerate(zip(starts, ends, speeds)):
    name, index = ("contact", i) if i < 4 else ("alarm", i-4) if i < 7 else ("distress", i-7)
    hz, reed = wavfile.read(folder / (name + ".wav"))
    sample = raw[round(rate*start):round(rate*end)]
    clip = signal.resample(sample, round(len(sample)*hz/(rate*speed)))
    clip = signal.sosfilt(signal.butter(2, 42, "highpass", fs=hz, output="sos"), clip)
    clip /= np.std(clip)
    # Keep the breath breaks of each take when blending in upper harmonics.
    envelope = signal.sosfiltfilt(signal.butter(2, 14, fs=hz, output="sos"), abs(clip))
    tint = signal.resample(reed.astype(float), len(clip))
    clip += .22 * tint / np.std(tint) * np.maximum(envelope, 0.)
    t = np.arange(len(clip)) / hz
    clip = np.tanh(clip * .37) * np.minimum(1., np.minimum(t/.015, (t[-1]-t)/.09))
    wavfile.write(folder / f"{name}{index}.wav", hz, np.int16(clip*26400))
