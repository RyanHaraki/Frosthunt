# Blackwater Basin sites

Open Blackwater.blend in Material Preview to inspect the eight meshes side by side. The file includes all three texture atlases. Godot places each mesh at its own map origin.

Edit scenes.py to change the set dressing. Edit build.py to change geometry, UVs, shading, collision boxes, walkable surfaces or lights. Back up manual edits before rebuilding. The generator replaces Blackwater.blend, sites.glb and sites.gd.

Run from the repository root.

```sh
blender --background --python-exit-code 1 --python art/blender/blackwater/build.py
godot --headless --path Frosthunt --import
```

The generator reads surfaces.png, details.png and records.png from Frosthunt/models/blackwater. The GLB carries UVs and baked vertex shading. Frosthunt/scripts/world/blackwater.gd assigns the shared materials and adds the water and vegetation. Check traversal with tests/basin.gd after each rebuild.

Edit evidence.py to update the field records. Run it with Pillow and Arial Bold on macOS before the Blender export.

The Ancients trail camera, Observation Post spotting scope and Boneyard survey level use the coated glass in records.png cell 13. Keep the barrel cap behind the glass. Inspect the objective, rear controls and mounts from both sides after export.

The short reed mesh uses terrain height at its roots and centre strip. Keep the short grass material separate from foliage mounted on walls and logs. Check the binding after terrain changes with tests/reserves.gd.
