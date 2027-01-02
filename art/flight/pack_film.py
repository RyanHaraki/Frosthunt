"""Pack the two Cycles renders into a seekable 24 fps sequence for Godot."""
import argparse
from pathlib import Path
import struct

parser = argparse.ArgumentParser()
parser.add_argument('flight', type=Path)
parser.add_argument('crew', type=Path)
parser.add_argument('output', type=Path)
args = parser.parse_args()

# Store the offsets before the frames. The game reads only the frame for
# the current audio sample, even after a dropped frame or a pause.
count = 526
offsets = []
args.output.parent.mkdir(exist_ok=True, parents=True)
temp = args.output.with_suffix('.tmp')
with temp.open('wb') as out:
    out.write(b'FH24')
    out.write(struct.pack('<I', count))
    out.seek(8 + 4 * (count + 1))
    for frame in range(1, count + 1):
        src = (args.crew / f'{frame-108:04}.jpg' if 109 <= frame <= 300
               else args.flight / f'{frame:04}.jpg')
        data = src.read_bytes()
        if not data.startswith(b'\xff\xd8') or not data.endswith(b'\xff\xd9'):
            raise ValueError(f'Incomplete JPEG: {src}')
        offsets.append(out.tell())
        out.write(data)
    offsets.append(out.tell())
    out.seek(8)
    out.write(struct.pack(f'<{count+1}I', *offsets))
temp.replace(args.output)
