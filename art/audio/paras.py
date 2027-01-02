"""Synthesize contact, alarm and distress calls from a breath-driven reed."""
from pathlib import Path

import numpy as np
from scipy import signal
from scipy.io import wavfile

folder = Path(__file__).resolve().parents[2] / "Frosthunt/audio/paras"
folder.mkdir(exist_ok=True)
rate = 44100
rng = np.random.default_rng(6115)


def breath(t, band):
    air = signal.sosfilt(signal.butter(2, band, btype="bandpass", fs=rate,
                                      output="sos"), rng.normal(size=len(t)))
    return air / air.std()


def call(name, times, pitches, volumes, grit):
    t = np.arange(round(times[-1] * rate)) / rate
    air = np.interp(t, times, volumes)
    base = np.interp(t, times, pitches)
    base += (2. + 5.*grit)*np.sin(t*12. + np.sin(7.*t))
    base *= 1. + (.018 + .014 * grit) * np.sin(2.*np.pi*t*(6.5 + np.sin(t*3.)))
    # Small pitch breaks from changing pressure, with a rough low register.
    f = base * (1 + .013 * breath(t, [4, 11]) + grit * .011 * breath(t, [48, 110]))
    phase = np.cumsum(f) * (2 * np.pi / rate)
    # Use irregular folds and a higher unstable whistle against the low drone.
    tremor = breath(t, [6, 24])
    split = .035*breath(t, [8, 28]) + .09 * np.sin(.38*phase + .4*tremor)
    reed = np.tanh(2.75 * np.sin(phase + split) + .84 * np.sin(2*phase + .3))
    upper = np.cumsum(f * (2.27 + .18*np.sin(7.*t))) * (2 * np.pi / rate)
    reed += (.75 + .14*tremor) * np.sin(upper + .08*tremor + .15*np.sin(phase*.55))
    reed += .24 * np.sin(.72*phase + .18*tremor)
    reed += .24 * np.sin(phase*.5) * grit
    reed *= 1 + .068*breath(t, [6, 20]) + .14*grit*np.sin(phase*.5)
    reed += .25 * breath(t, [170, 2050]) * (1.45 - air)
    reed += .12 * breath(t, [90, 400])
    # A fixed column of air in the crest reinforces successive harmonics.
    voice = reed * .24
    for hz, level in [(147, .36), (292, .77), (460, .72), (760, .47), (1110, .41)]:
        voice += level * signal.lfilter(*signal.iirpeak(hz, 4., fs=rate), reed)
    clip = np.tanh(1.1*voice * air)
    # Breath at the start and tail, followed by short, diffuse reflections.
    clip += breath(t, [220, 1680])*.045*np.interp(t/t[-1], [0, .06, .21, .72, .88, 1.], [0, 1, .33, .33, 1, 0])
    impulse = signal.sosfilt(signal.butter(2, 2200, fs=rate, output="sos"), rng.normal(size=len(t))) * np.exp(-14.*t)
    tail = signal.fftconvolve(clip, impulse)[:len(t)]
    clip += tail * .32 * clip.std() / tail.std()
    clip *= np.minimum(1., np.minimum(t / .03, (t[-1] - t) / .1))
    wavfile.write(folder / f"{name}.wav", rate, np.int16(24800 * clip / np.max(np.abs(clip))))


call("contact", [0, .17, .37, .69, 1.05, 1.5, 1.85],
     [60, 72, 88, 92, 79, 66, 60], [0, .54, 1, .68, .59, .16, 0], .42)
call("alarm", [0, .06, .19, .33, .42, .48, .61, .94, 1.17, 1.45],
     [88, 122, 143, 127, 92, 130, 152, 140, 125, 79],
     [0, .81, 1, .64, .05, .72, 1, .92, .78, 0], .95)
call("distress", [0, .09, .26, .56, .82, 1.06, 1.33],
     [86, 173, 162, 135, 102, 67, 56], [0, 1, .99, .64, .72, .34, 0], 1.6)

# A hunter blows a shorter reed. The weak fundamental and brighter formants
# distinguish this imitation from a contact call heard across a clearing.
_, raw = wavfile.read(folder / "contact.wav")
for i, speed in enumerate((1.19, 1.09, 1.16)):
    length = round(len(raw) / speed)
    t = np.arange(length) / rate
    position = np.linspace(0, 1, length)
    pitch = speed + np.interp(position, [0, .2, .54, .8, 1],
                              [[0, .07, .04, -.06, -.08], [.04, -.03, .08, .02, -.11],
                               [-.1, -.08, .13, .05, 0]][i])
    source = np.interp(np.cumsum(pitch), np.arange(len(raw)), raw, right=0) / 32768.
    source = signal.sosfilt(signal.butter(2, 190, fs=rate, btype="highpass", output="sos"), source)
    source += .73 * signal.lfilter(*signal.iirpeak(405, 3, fs=rate), source)
    source += .011 * breath(t, [340, 1400]) * np.interp(position, [0, .09, .8, 1], [0, 1., .38, 0])
    source *= np.minimum(1., np.minimum(t / .04, (t[-1] - t) / .085))
    wavfile.write(folder / f"lure{i}.wav", rate, np.int16(source * (20200 / np.max(np.abs(source)))))
