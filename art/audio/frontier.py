"""Build Frozen Frontier's mono wind and intermittent lake ice loops."""
from pathlib import Path
import numpy as np
from scipy.io.wavfile import read, write
from scipy.signal import butter, sosfiltfilt

here = Path(__file__).resolve().parent
out = here.parents[1] / "Frosthunt/audio/ambient"
rate, source = read(here / "winter_breeze.wav")


def band(signal, low, high):
    filt = butter(2, [low, high], fs=rate, btype="bandpass", output="sos")
    y = sosfiltfilt(filt, signal)
    return y / y.std()


def save(name, signal, rms_db):
    y = signal * (10 ** (rms_db / 20) / signal.std())
    assert np.max(np.abs(y)) < .9
    write(out / (name + ".wav"), rate, np.int16(y * 32767))


# Leave the clearing still between two passing breezes. Keep only the soft
# upper rustle from the recording, without a continuous synthetic wind bed.
t = np.arange(len(source)) / rate
rustle = band(source, 850, 3150)
breeze = np.zeros_like(t)
for start, duration, strength in [(4.2, 5.6, .76), (21.7, 7.2, 1.)]:
    phase = np.clip((t - start) / duration, 0, 1)
    breeze += strength * rustle * np.sin(np.pi * phase)**2
save("spindrift", breeze, -39)

# Preserve the independent ice recording when changing the wind.
rng = np.random.default_rng(713)
rng.standard_normal(len(source))

# Short, distant flexes of lake ice. No continuous bass under the wind.
t = np.arange(rate * 41) / rate
ice = np.zeros_like(t)
for start, pitch in [(5.1, 321), (5.54, 271), (26.7, 246)]:
    u = np.maximum(t - start, 0)
    tail = (1 - np.exp(-u * 12)) * np.exp(-u * 2.6)
    grain = band(rng.normal(size=len(t)), pitch * .65, pitch * 1.84)
    ice += tail * (.9 * grain + .18 * np.sin(2 * np.pi * (pitch * u - 11 * u**2)))
save("icefield", ice, -39)
