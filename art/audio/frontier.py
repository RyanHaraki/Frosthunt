"""Build Frozen Frontier's mono wind and intermittent lake ice loops."""
from pathlib import Path
import numpy as np
from scipy.io.wavfile import read, write
from scipy.signal import butter, sosfiltfilt

here = Path(__file__).resolve().parent
out = here.parents[1] / "Frosthunt/audio/ambient"
rate, source = read(here / "winter_breeze.wav")
rng = np.random.default_rng(713)


def band(signal, low, high):
    filt = butter(2, [low, high], fs=rate, btype="bandpass", output="sos")
    y = sosfiltfilt(filt, signal)
    return y / y.std()


def save(name, signal, rms_db):
    y = signal * (10 ** (rms_db / 20) / signal.std())
    assert np.max(np.abs(y)) < .9
    write(out / (name + ".wav"), rate, np.int16(y * 32767))


# Keep the distant pine rustle and soften the whistle with broader, slow air.
t = np.arange(len(source)) / rate
air = band(rng.normal(size=len(t)), 110, 540)
breeze = .56 * band(source, 140, 3500) + .21 * band(source, 1200, 3700)
breeze += air * (.67 + .095 * np.sin(t * .51) + .12 * np.cos(t * .84))
# Equal-power overlap. Cut the loop inside the original continuous signal.
n = 4 * rate
angle = np.linspace(0, np.pi / 2, n)
join = breeze[-n:] * np.cos(angle) + breeze[:n] * np.sin(angle)
save("spindrift", np.r_[breeze[n:-n], join], -23)

# Short, distant flexes of lake ice. No continuous bass under the wind.
t = np.arange(rate * 41) / rate
ice = np.zeros_like(t)
for start, pitch in [(5.1, 321), (5.54, 271), (26.7, 246)]:
    u = np.maximum(t - start, 0)
    tail = (1 - np.exp(-u * 12)) * np.exp(-u * 2.6)
    grain = band(rng.normal(size=len(t)), pitch * .65, pitch * 1.84)
    ice += tail * (.9 * grain + .18 * np.sin(2 * np.pi * (pitch * u - 11 * u**2)))
save("icefield", ice, -39)
