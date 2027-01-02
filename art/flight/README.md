# Boundary cinematic

Blender Cycles renders the first 526 frames at 1280 × 720 and 24 fps.
Godot plays them against the local radio soundtrack. Only the eliminated
hunter sees the film. Other players see the live aircraft and impact.

| Frames | Shot |
| --- | --- |
| 1–108 | Approach |
| 109–204 | Both pilots in the shared flight deck |
| 205–300 | Copilot response with the pilot at frame left |
| 301–420 | Rear chase |
| 421–526 | Bay opening and release at frame 505 |

At 21.92 seconds the camera returns to the hunter. Godot follows the payload
until impact at 24.5 seconds. The local camera temporarily clears vegetation
from the sightline. It restores those instances before the shock reaches them.
The damage to vegetation and ground is local to the death scene. Other players
keep their cover and collision.

## Render the film

Run these commands from the repository root. Use Blender 5.3 with Metal on Mac.
The two render scripts load the editable Blender models. Each pilot wears an opaque
wraparound visor. The visor reflects the sky and cockpit. Neither model
uses a face mesh or a portrait texture.

`Crew.blend` supplies the pilot model. `crewfilm.py` places two copies in one
cabin and animates both heads on the same timeline. Keep the camera forward
of the seats in both shots so the pilots face each other across the cut.

```sh
blender -b --python-exit-code 1 -P art/flight/airfilm.py
blender -b --python-exit-code 1 -P art/flight/crewfilm.py -- ../work/crewfilm
python3 art/flight/pack_film.py ../work/airfilm ../work/crewfilm Frosthunt/models/flight/strike.film
```

The film stores a frame index and individual JPEGs. A late frame can skip
directly to the soundtrack position. Both export presets must include
`models/flight/*.film`. Keep subtitles and radio audio in Godot.

## Rebuild base models

These commands overwrite the corresponding Blender files. The second command
also exports the two live meshes for the flyover.

```sh
blender -b --python-exit-code 1 -P art/flight/crew.py
blender -b --python-exit-code 1 -P art/flight/airframe.py
```
