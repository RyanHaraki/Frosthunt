"""Bake Spinosaurus game clips from the 44-second Sound vocal session.

Pass the original WAV as the first argument. The shipped clips are standalone.
The caller plays band-limited recordings through a small speaker. Footfalls
combine the existing ground scuff and stride recordings with a low pad impact.
"""
import sys
from pathlib import Path
import numpy as np
from scipy import signal
from scipy.io import wavfile

base = Path(__file__).resolve().parents[2] / 'Frosthunt/audio'
out = base / 'spino'
out.mkdir(exist_ok=True)
hz = 44100
rate, reel = wavfile.read(sys.argv[1])
reel = reel.astype(float).mean(axis=1)

def band(x, low, high):
    return signal.sosfilt(signal.butter(2, [low, high], btype='bandpass', fs=hz, output='sos'), x)

def unit(x):
    return x / np.std(x)

def sample(a, b, pace=1.):
    x = reel[round(a*rate):round(b*rate)]
    return unit(band(signal.resample(x, round((b-a)*hz/pace)), 36, 11500))

def save(name, clip, gain, fade=.008):
    t = np.arange(len(clip))/hz
    clip = np.tanh(unit(clip)*gain)
    clip *= np.minimum(1., np.minimum(t/fade, (t[-1]-t)/.082))
    wavfile.write(out / (name+'.wav'), hz, np.int16(clip*27100))

def layer(clip, extra, amount, delay):
    offset = round(delay*hz)
    n = min(len(extra), len(clip)-offset)
    clip[offset:offset+n] += amount*extra[:n]

# Keep the lip break and trailing breath in each source recording.
takes = {
    'call': [(0,2.12,.86),(3,5.34,.94),(7.04,9.24,.82)],
    'warn': [(9.54,11.46,.77),(11.98,14.52,.91),(15.,16.71,.82)],
    'pain': [(17.97,19.96,.96),(21.21,22.84,.92),(23.98,25.63,.87)],
    'huff': [(27.,27.73,.86),(30.16,31.12,.72),(33.16,34.12,.91)],
    'snap': [(39.10,39.79,.97),(42.05,42.72,.81),(39.12,39.87,.72)],
}
for family, notes in takes.items():
    for i, (start,end,pace) in enumerate(notes):
        clip = sample(start, end, pace)
        if family == 'snap':
            # Tooth contact first, then the grunt of the closing throat.
            grunt = sample(36.21,36.99,[.96,.74,1.14][i])
            layer(clip, grunt, [.27,.18,.64][i], [.038,.11,.01][i])
        if family == 'warn' and i != 2:
            roll = sample(15.06,15.69,.82)
            roll *= signal.windows.tukey(len(roll),.32)
            layer(clip,roll,.28,[.38,1.24][i])
        if family == 'huff' and i:
            t = np.arange(len(clip))/hz
            clip *= np.exp(-6*np.maximum(0,t-.38))
        if family == 'call':
            # A compressed speaker cannot reproduce the bellow's chest tones.
            source = sample(start,end,pace*1.19)
            speaker = unit(band(source,245,3180))
            cone = signal.lfilter(*signal.iirpeak(620,3.,fs=hz),speaker)
            save(f'lure{i}', band(np.tanh(.69*(speaker+cone)),205,3700),.26)
        save(f'{family}{i}',clip,.32 if family in ('call','warn','pain') else .24)

for i, pace in enumerate([.65,.69,.61,.74]):
    clip = np.zeros(round(.59*hz))
    for name, speed, level, delay in [
        (f'raptors/stride{i%3}',pace,1.,0.),
        (f'movement/foot{(i+1)%3}',.78+.06*i,.6,.036+.006*i)
    ]:
        rate, data = wavfile.read(base/(name+'.wav'))
        x = signal.resample(data.astype(float),round(len(data)*hz/(rate*speed)))
        layer(clip,unit(x),level,delay)
    t = np.arange(len(clip))/hz
    impact = np.sin(2*np.pi*((48.+i*2.)*t+.97*(1-np.exp(-47*t)))) * np.exp(-16*t)
    save(f'step{i}',band(clip+.75*unit(impact),35,7700),.22,.004)
