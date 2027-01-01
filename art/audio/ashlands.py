"""Loopable, band-limited volcanic beds and a two-note coastal bird call."""
from pathlib import Path
import numpy as np
from scipy.io.wavfile import write
out=Path(__file__).resolve().parents[2]/'Frosthunt/audio'
rng=np.random.default_rng(908)
rate=22050
def save(path,data,peak=26500):
    write(out/path,rate,np.int16(data/np.max(abs(data))*peak))
t=np.arange(rate*12)/rate
def band(freq,w):
    f=np.fft.rfftfreq(len(t),1/rate)
    y=np.fft.irfft(np.fft.rfft(rng.standard_normal(len(t)))*np.exp(-((f-freq)/w)**2))
    return y/y.std()
rock=band(63,33)*(.58+.025*np.sin(t*np.pi/3))+band(142,88)*.19
for i in range(11):
    u=(t-rng.uniform(0,12))%12
    rock+=np.sin(6.28*rng.uniform(75,147)*u)*np.exp(-u*9)*np.minimum(1,u*130)*.51
save('ambient/caldera.wav',rock,22500)
# Preserve the original random sequence for the bird and surf.
# vent.wav is a separate field-style Sound take, crossfaded over two seconds.
rng.standard_normal((3,len(t)))
t=t[:rate]
sound=t*0
for x,pitch,duration in [(.04,1130,.36),(.49,870,.42)]:
    u=np.clip((t-x)/duration,0,1)
    phase=np.cumsum(2*np.pi/rate*(pitch*(1-.23*u+.17*np.sin(4*u))+17*np.sin(65*t)))
    sound+=(np.sin(phase)+.38*np.sin(2*phase)+.18*np.sin(3*phase))*np.sin(np.pi*u)**1.7
save('fauna/shore.wav',sound)
# Swash and backwash break at different intervals.
t=np.arange(rate*12)/rate
swell=(.5+.5*np.sin(np.pi*t/3+.41*np.cos(np.pi*t/2)))**1.6
save('ambient/surf.wav',band(117,96)*(.55+.32*swell)+band(930,882)*(.11+.81*swell)+band(3520,1840)*swell*.21)
