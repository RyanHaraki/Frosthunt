"""Periodic wind and resonant blue ice. Render at 22.05 kHz."""
from pathlib import Path
import numpy as np
from scipy.io.wavfile import write
out=Path(__file__).resolve().parents[2]/'Frosthunt/audio/ambient'
rng=np.random.default_rng(713)
rate=22050
t=np.arange(rate*18)/rate
def band(center,width):
    f=np.fft.rfftfreq(len(t),1/rate)
    noise=np.fft.rfft(rng.normal(size=len(t)))
    y=np.fft.irfft(noise*np.exp(-((f-center)/width)**2))
    return y/y.std()
def save(name,y):
    write(out/(name+'.wav'),rate,np.int16(y/max(abs(y))*23500))
swell=.52+.2*np.cos(t*np.pi/3)+.23*np.sin(t*np.pi/9)
save('spindrift',band(167,110)*.24+swell*(band(463,211)*.31+band(821,38)*.057+band(2400,1400)*.09))
ice=band(86,37)*.26+band(300,180)*.045
for i in range(4):
    u=(t-rng.uniform(0,18))%18
    ice+=np.sin(2*np.pi*(rng.uniform(134,240)*u-3*u*u))*np.exp(-u*1.42)*np.minimum(1,u*7)*.46
save('icefield',ice)
