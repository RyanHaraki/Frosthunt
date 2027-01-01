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

## Trigger profiles

Keep the shared WeaponProfile resources free of player state. The host maintains an ActionState per player and slot in `weapons/action_state.gd`. Switching slots cancels unfinished bursts and charging. Each slot retains its ammunition and heat. Cooling continues while stowed.

- Duplicate `pistol.tres` for a semiautomatic sidearm. Use Pistol Grip for a magazine that enters the grip.
- Duplicate `thompson.tres` for a burst. Set Burst Count, Interval, Burst Recovery, Burst Climb and Burst Scatter. Each round has its own projectile, report and recoil. For automatic fire, set Burst Count to one and enable Automatic.
- Duplicate `plasma.tres` for a release trigger. Assign a separate WeaponProfile to Charge Profile. Keep this secondary profile outside the loadout. It supplies shot properties, sound, heat cost and ammo cost. The primary profile controls the model, capacity, handling, charge time, windup radius, cooling and vent duration. Use a nonzero Charge Seconds value. The host rejects nested charge profiles.
- Use Hearing Metres to override the calculated sound radius. Use Mixed Report for a recording that already includes reflections and bass. Regenerate the six new clips with `python3 art/audio/weapons.py` and NumPy and SciPy.
- Set Damage Power to override Power for wounds. Bleed Scale changes blood loss. Stagger Seconds interrupts pursuit on a surviving hit. Set Gravity Scale and Zero Distance to zero for the straight Energy Bolt visual.

## Shot direction

Set Hip Spread and Sight Spread in radians. Both apply around the camera direction. Sprint Yaw changes the weapon animation only. The shotgun adds its pellet cone around each shot direction.

## Impact settings

Set Projectile Grams for one bullet or one pellet. Set Drag Per Metre to tune momentum loss with distance. The game uses the remaining penetration budget to estimate momentum carried out by an exiting projectile. Set Impact Gain to tune the visible shove independently of wound damage. A pass-through retains at least 38% of the full shove for visibility. The shotgun uses a gain of 1.4 per pellet. Only pellets that hit contribute to the shove.

The game combines simultaneous hits before starting a fall. Smaller bodies move farther. Speed limits keep the joints stable. Death from blood loss applies no new shot force.

The game uses 350 kg for the raptor and 80 kg for the hunter. This is a tuning choice. A hit away from the centre can rotate a body part. The animal’s running speed contributes most of its forward motion during the fall.

## Weapon art

Run `python3 art/blender/finish46.py` with Pillow and NumPy to build the 512 × 512 atlas. Run `blender -b --python-exit-code 1 --python art/blender/field_models.py` with Blender 5.3. The generator uses the pivots and arm rigs from Models-17. It exports twelve GLBs for six weapons. Import the project in Godot after both steps.

Keep the Field46 material on the weapon surfaces. The atlas supplies grooves, worn edges, wood grain and sight markings. The unshaded finish.gdshader uses local normals for fixed shading. Keep the silhouettes and moving parts in the mesh. The rifle uses 808 triangles, the Sniper uses 748 and the shotgun uses 692. The pistol uses 500 triangles, the Tommy Gun uses 676 and the plasma pistol uses 852. Arc53 applies the plasma finish. Counts exclude arms and the loose rifle cartridge.

## Animation

Keep all node names and origins when you change the meshes. Godot animates them in weapons/handling.gd.

- Use Grip for the right hand and Hand for the support hand.
- Keep LeftArm and RightArm separate. Their local positive Z axes in Godot point from the wrist to the elbow.
- Use Round and Bolt for the rifle. Set Reload First to include the initial bolt movement. Set Reload Next for each additional cartridge.
- Use Magazine and Bolt for the Sniper. Test both an empty and a partial reload.
- Use Barrels, HullL and HullR for the shotgun. Test firing one barrel before reloading.
- Adjust the wrist offsets in fit_sleeves if the glove geometry changes. Check the sleeve ends at full recoil and during weapon changes.

## Plasma burns

Energy bolts deposit heat at first contact on the struck target. Set Burn Radius in metres on each profile. Standard shots use 16 cm. Charged shots use 29 cm. Organ damage falls off with the distance to the closest point on each organ. Burns cause no bleeding. The inspector shows the heat distribution on tissue and a scorch on the skin.

## Plasma kills

A fully charged bolt removes all remaining health on any direct hit, including limb and tail hits. Standard bolts retain thermal damage falloff. Friendly fire rules still apply.

The host records the shot that reduces health to zero. A lethal plasma hit replaces the physical body with a brief green silhouette and particles. Charged shots emit more sparks. A later kill with a conventional weapon still creates a ragdoll.

Hunter snapshots use negative death values for plasma kills. The values are -1 for standard shots and -2 for charged shots. Each client plays the effect once per hunter. Raptor and wildlife deaths use reliable events. Range resets clear the effect and restore the target.

## Impact marks

The host stores each mark relative to the struck joint. Clients use the current pose to draw the latest 12 marks per target. A positive radius draws a puncture and blood. A negative radius draws a plasma scorch. The limit applies only to the visible marks. The inspector keeps the complete wound history.

In the shooting range, check the raptor and hunter with the pistol, DB shotgun and plasma gun. Rotate each target. Check the marks after a fall. Press G to confirm the fresh target has clean skin.
