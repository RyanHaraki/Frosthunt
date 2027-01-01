"""Shape a hunter's reed imitation from each raptor contact call."""
from pathlib import Path

import numpy as np
from scipy import signal
from scipy.io import wavfile

audio = Path(__file__).resolve().parents[2] / "Frosthunt/audio"
for take, filename in enumerate(("caller0.wav", "caller.wav", "caller2.wav")):
    rate, raw = wavfile.read(audio / f"raptors/contact{take}.wav")
    source = raw.astype(float) / 32768
    t = np.arange(round(len(source) * .851)) / rate

    phase = t * 1.56 / (len(t) / rate)
    # Pitch rises with breath pressure and falls off during the last trill.
    speed = np.interp(phase, [0, .18, .39, .87, 1.43], [1.04, 1.27, 1.38, 1.20, 1.03])
    voice = np.interp(np.cumsum(speed), np.arange(len(source)), source, right=0.)
    voice = signal.sosfilt(signal.butter(3, [225, 2700], btype="bandpass",
                                         fs=rate, output="sos"), voice)
    # A narrow resonant bore and a trace of air distinguish the caller from a reply.
    air = np.random.default_rng(412).normal(size=len(t))
    air = signal.sosfilt(signal.butter(2, [800, 3200], btype="bandpass",
                                       fs=rate, output="sos"), air)
    air *= np.interp(phase, [0, .07, .25, 1.1, 1.36, 1.55], [0, .041, .013, .01, .026, 0])
    bore = signal.lfilter(*signal.iirpeak(465, 3.8, fs=rate), voice + air)
    call = np.tanh(1.24 * (voice + .78 * bore + air))
    call *= np.minimum(1., np.minimum(t / .035, (t[-1] - t) / .085))
    wavfile.write(audio / filename, rate, np.int16(call * (20200 / np.max(np.abs(call)))))
