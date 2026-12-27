# Add a weapon in Godot 4.6

1. Open Frosthunt/project.godot.
2. Duplicate weapons/carbine.tres, weapons/barrett.tres or weapons/double.tres.
3. Give the new resource a unique filename and title.
4. Set Weight Kg and Power. Use 1.0 power for the standard rifle.
5. Assign a first-person scene to View Model. Set World Model for the remote hunter. Use a Node3D root with the grip aligned to the hunter’s hands.
6. Set the resting pose, sight position, muzzle and ejection port in metres. Use radians for rotations. Aim down local negative Z.
7. Set Action Node to the bolt or hinge path. Clear it for a fixed model. The shotgun uses optional Hand, HullL and HullR nodes.
8. Set Capacity, Interval and reload times in seconds. Enable Single Load for individual rounds. Enable Automatic for held fire. Disable Manual Action for self-loading weapons.
9. Set Projectiles to 1 for a bullet. For a shotgun, adjust the pellet count, Cone in radians and Pellet Power per pellet.
10. Assign mono recordings for Report, Low End, Reflection and Mechanism. Closure plays when a hinged weapon shuts.
11. Open hunt.tscn. Select Hunt. Append the resource to Weapons in the Inspector. Array order sets keys 1 through 9.
12. Save the scene. Test drawing, aiming, switching, reloading and inspecting a kill. Export the same profiles in the same order for all players.

Weight changes draw speed, aim time, sway, recoil and recovery. Power changes kick, sound, penetration and damage. Recoil Gain and Shake Gain tune the two effects independently. Set Shake Gain to zero to remove the vibration. The game uses approximate values for play balance.

## Free aim

Set Hip Spread and Sight Spread in radians. These control the spread around the current aim direction. Free aim applies the same angular displacement to the resting weapon pose and the projectile direction. Keep Rest Rotation for visual alignment. Sprint Yaw also changes the shot direction during a sprint. Mouse input turns the camera directly. The hip offset persists after a turn. Only the temporary spread penalty fades. Set the horizontal and vertical limits in radians with TRAVEL in free_aim.gd. Raising the sights removes the offset progressively. Lowering them keeps the new direction. The shotgun keeps its pellet cone.

## Impact settings

Set Projectile Grams for one bullet or one pellet. Set Drag Per Metre to tune momentum loss with distance. The game uses the remaining penetration budget to estimate momentum carried out by an exiting projectile. Each impact acts on the first body part it hits.

The game uses 350 kg for the full ragdoll. This is a tuning choice. A hit away from the centre can rotate a body part. The animal’s running speed contributes most of its forward motion during the fall.

## Weapon art in version 46

Run `python3 art/blender/finish46.py` with Pillow and NumPy to build the 512 × 512 atlas. Run `blender -b --python-exit-code 1 --python art/blender/field_models.py` with Blender 5.3. The generator uses the pivots and arm rigs from Models-17. It exports all six first-person and multiplayer GLBs. Import the project in Godot after both steps.

Keep the Field46 material on the weapon surfaces. The atlas supplies grooves, worn edges, wood grain and sight markings. The unshaded finish.gdshader uses local normals for fixed shading. Keep the silhouettes and moving parts in the mesh. The rifle uses 808 triangles, the Barrett uses 748 and the shotgun uses 692. Counts exclude arms and the loose rifle cartridge.

## Animation

Keep all node names and origins when you change the meshes. Godot animates them in weapons/handling.gd.

- Use Grip for the right hand and Hand for the support hand.
- Keep LeftArm and RightArm separate. Their local positive Z axes in Godot point from the wrist to the elbow.
- Use Round and Bolt for the rifle. Set Reload First to include the initial bolt movement. Set Reload Next for each additional cartridge.
- Use Magazine and Bolt for the Barrett. Test both an empty and a partial reload.
- Use Barrels, HullL and HullR for the shotgun. Test firing one barrel before reloading.
- Adjust the wrist offsets in fit_sleeves if the glove geometry changes. Check the sleeve ends at full recoil and during weapon changes.
