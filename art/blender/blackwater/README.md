# Blackwater Basin sites

Open Blackwater.blend in Material Preview to inspect the eight meshes side by side. The file includes both texture atlases. Godot places each mesh at its own map origin.

Edit build.py to change geometry, UVs, shading, collision boxes, walkable surfaces or lights. Back up manual edits before rebuilding. The generator replaces Blackwater.blend, sites.glb and sites.gd.

Run from the repository root.

```sh
blender --background --python-exit-code 1 --python art/blender/blackwater/build.py
godot --headless --path Frosthunt --import
```

The generator reads surfaces.png and details.png from Frosthunt/models/blackwater. The GLB carries UVs and baked vertex shading. Frosthunt/scripts/world/blackwater.gd assigns the shared materials and adds the water and vegetation. Check traversal with tests/basin.gd after each rebuild.
