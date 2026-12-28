# The Ashlands

Run the following commands from the repository root. Use Python with NumPy, SciPy and Pillow for the terrain and sound tools. Use Blender 5 for the rigs and sites.

```sh
python3 art/maps/ashlands.py
python3 art/audio/ashlands.py
blender -b -P art/blender/ashlands/build.py
blender -b -P art/blender/fauna/island.py
godot --headless --path Frosthunt --import
python3 tests/run.py
```

The packed Blender files keep the editable meshes side by side. The game uses local metres with positive Z south. The water surface lies at 20 m. Set the terrain pads and site origins together. The Blender exporter writes deck slopes and collision shapes alongside the meshes. The basalt material uses world position in Godot. Shared surfaces use the existing Blackwater atlases.
