"""Edit the three original Sound takes into stereo winter ambience at 22.05 kHz."""
from pathlib import Path

import numpy as np
from scipy.io.wavfile import read, write
from scipy.signal import butter, sosfiltfilt, stft, istft

here = Path(__file__).resolve().parent
out = here.parents[1] / "Frosthunt/audio/ambient"
rate = 22050


def take(name, low, high):
    hz, pcm = read(here / "winter" / (name + ".wav"))
    assert hz == rate and pcm.shape[1] == 2
    filt = butter(3, [low, high], fs=hz, btype="bandpass", output="sos")
    return sosfiltfilt(filt, pcm.astype(float), axis=0)


def clip(signal, start, end):
    return signal[round(start * rate):round(end * rate)]


def blend(left, right, seconds):
    n = round(seconds * rate)
    angle = np.linspace(0, np.pi / 2, n)[:, None]
    join = left[-n:] * np.cos(angle) + right[:n] * np.sin(angle)
    return np.concatenate([left[:-n], join, right[n:]])


def loop(signal, seconds):
    n = round(seconds * rate)
    return blend(signal[n:], signal[:n], seconds)


def save(name, signal, rms_db):
    y = signal * (10 ** (rms_db / 20) / signal.std())
    assert np.max(np.abs(y)) < .94, name
    write(out / (name + ".wav"), rate, np.int16(y * 32767))


# Skip microphone taps at the start and a busy stretch near the end.
wind = take("plain", 245, 2700)
save("spindrift", loop(blend(clip(wind, 1, 13), clip(wind, 18, 33), 2), 3), -32)

# Separate the diffuse canopy from the calls so they can play independently.
needles = take("pines", 400, 3000)
save("spruce", loop(blend(clip(needles, 5, 14), clip(needles, 27, 39), 2), 2), -34)
birds = take("pines", 2900, 7500)
for index, (start, end) in enumerate([(14.35, 15.86), (17.7, 19.84), (24.8, 26.34)]):
    channels = []
    for channel in clip(birds, start, end).T:
        _, _, spectrum = stft(channel, rate, nperseg=512)
        # Suppress the air behind each call so it cannot double the wind.
        floor = np.median(abs(spectrum), axis=1, keepdims=True)
        spectrum *= np.maximum(0, 1 - (2.5 * floor / np.maximum(abs(spectrum), 1e-9))**2)
        channels.append(istft(spectrum, rate, nperseg=512)[1])
    call = np.stack(channels, axis=1)
    fade = np.linspace(0, 1, rate // 4)[:, None]
    call[:len(fade)] *= fade
    call[-len(fade):] *= fade[::-1]
    save(f"chickadee{index}", call, -26)

# Keep three distant ice movements. Trim out sharp foreground pops.
ice = take("lake", 150, 950)
settling = np.zeros((31 * rate, 2))
for at, start, duration in [(3, .3, 2.7), (14, 26.9, 2.3), (24, 32.6, 2.7)]:
    piece = clip(ice, start, start + duration)
    softened = np.tanh(piece / (3 * piece.std()))
    envelope = np.sin(np.linspace(0, np.pi, len(piece)))**2
    settling[at * rate:at * rate + len(piece)] = softened * envelope[:, None]
save("icefield", settling, -42)
