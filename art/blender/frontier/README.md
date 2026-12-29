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

The packed Blender file contains eight editable sites. The exporter writes the meshes and collision data together. The steppe hide UVs store local coordinates for idle motion. The excavation uses a separate frozen pose.
