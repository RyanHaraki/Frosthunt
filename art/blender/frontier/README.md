# The Frozen Frontier

Run these commands from the repository root. Use Blender 5 and Python with NumPy, SciPy and Pillow.

```sh
python3 art/maps/frontier.py
python3 art/maps/alpine.py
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

## Passive wildlife

Run Blender 5 with `--background --python art/blender/tundra/build.py` for the three mammals. Run it with `--background --python art/blender/raven/build.py` for the raven. Import both sets in Godot before testing. Keep the bone names consistent with `fauna.gd` and `wildlife_fall.gd`. The raven uses a separate flight cycle in `models/raven/pose.gd`.

Frozen Frontier uses the existing host simulation and eight-value wildlife snapshot. Keep the species IDs in order. Hares and foxes roam the snow, saiga graze on the steppe, and ravens circle overhead. Shorebirds still appear near Mirror Lake. The mammoth herd remains a separate landmark animation.

The game plays short mono effects generated with Sound. The hare uses soft bounds in snow. The fox, raven and saiga have distinct calls. Each client draws up to 192 local snow impressions for 35 seconds. These marks do not enter the scanner history or network stream.

Run `tests/run.py` to check spawns, the three-metre startle distance, shot reactions, snapshots, sound selection, impacts, ragdoll creation and tracks. Inspect feet at rest and while feeding from both sides.

The short steppe grass and tall cover use the same terrain triangles as the tracks. Keep the roots below the ground across the full width of each strip. Check from downhill at standing and crouching height. Only reduce ornamental grass on steep rock. The tall cover must match the concealment checks.

Run `python3 art/audio/frontier.py` with NumPy and SciPy to rebuild the winter sounds from the original stereo takes in `art/audio/winter/`. Preserve their RMS levels on import. The 22-second wind, 17-second spruce and 31-second ice loops play independently. Tree cover, altitude, ice and shelter control the mix. Keep the three bird calls separate from the spruce loop. Check the ridge, forest, Mirror Lake, Blue Cathedral, Station Polaris and the lodge after changing the mix.
