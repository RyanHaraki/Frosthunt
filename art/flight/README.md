# Flight sequence models

Open Crew.blend, Airframe.blend or Payload.blend in Blender. The crew file keeps the individual parts separate. The export script joins the crew into four meshes to reduce draw calls.

Run the scripts from the repository root to regenerate the Blender files and the runtime meshes. This overwrites edits made directly in the Blender files. The scripts were tested in Blender 5.3.1.

```sh
blender --background --python-exit-code 1 --python art/flight/crew.py
blender --background --python-exit-code 1 --python art/flight/airframe.py
```

Keep the names Face, Glass, Helmet and Suit. Godot uses them to assign the moving parts and shaders. The face shader selects one half of the flight_crew.png atlas per seat. The glass shader displays the order above the eyes. Godot adds cockpit equipment, exhaust, bay hardware, moving doors and fins at runtime.
