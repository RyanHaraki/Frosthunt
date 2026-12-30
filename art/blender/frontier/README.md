# The Frozen Frontier

Run these commands from the repository root. Use Blender 5 and Python with NumPy, SciPy and Pillow.

```sh
python3 art/maps/frontier.py
python3 art/audio/frontier.py
blender -b -P art/blender/frontier/build.py
godot --headless --path Frosthunt --import
python3 tests/run.py
godot --path Frosthunt -- solo map=6
```

Use the same coordinates in the terrain generator and the Blender site origins. Positive Z points south. The blue altitude channel controls the ice surface. Mirror Lake sits at 34 m. The Frostfall bridge spans the gorge at 80 m. The deck data includes the slope of each section along the X axis.

The packed Blender file contains eight editable sites. The exporter writes the meshes and collision data together. Each of the four steppe mammoths has a separate mesh. Its hide UVs store local coordinates for the gait and trunk motion. The game transforms each collision box with its mesh. The excavation uses a separate frozen pose.

The winter sky and lake reflection share the alpine panorama. The glacier and frozen crust use the rime texture. The steppe uses the tussock cutout. These three generated source images live in `Frosthunt/textures/maps/frontier`. Rebuilding the terrain leaves them in place.

The mountain panorama belongs to the sky and lake reflection. Keep the fog independent of that image. Its shading and the distant ridge mesh use the same heightfield and world span as the playable terrain.

Keep the mammoth coat on the continuous hide mesh. The material samples the coat before the gait animation. The lodge uses two Godot particle emitters for the hearth. Keep the emitter origin aligned with the rotated log bed when editing the lodge. The camera at the dig faces north. The excavator at Station Polaris parks with its bucket down.

Frontier travel checks foot clearance and headroom. It also tests a short walk in both directions along at least one axis. Use the same movement rules for travel and walking when editing cliffs and decks.

Keep the north, south and east entrances of the Blue Cathedral open. The Blender crest overlaps the slopes in `art/maps/frontier.py`. Rebuild both assets after changing the ridge. Check all three approaches and the rear slope at Mammoth’s Rest. The ice mask excludes loose twigs and stones from Mirror Lake.
