"""Short, dry spring and latch sounds for the equipment strip."""
import math
import random
import struct
import wave
from pathlib import Path

out = Path(__file__).resolve().parents[2]/"Frosthunt/audio"
rng = random.Random(60)
for name, notes in [('scroll', [(0, 1580, .008)]),
                    ('equip', [(0, 930, .012), (.043, 390, .021)])]:
    data = bytearray()
    for i in range(7200):
        value = 0
        for start, freq, decay in notes:
            t = i/48000 - start
            if t >= 0:
                a = math.tau * freq * t
                value += (.36*math.sin(a)+.18*math.sin(2.38*a)+
                          .4*rng.uniform(-1,1)*math.exp(-t/.006))*math.exp(-t/decay)
        data.extend(struct.pack('<h', int(value*32000)))
    with wave.open(str(out/(name+'.wav')), 'wb') as w:
        w.setparams((1, 2, 48000, 0, 'NONE', ''))
        w.writeframes(data)
