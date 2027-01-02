# Add a huntable animal

Start with [the species contract](../Frosthunt/scripts/animals/species.gd). Use [Parasaurolophus](../Frosthunt/scripts/paras/species.gd) for a skinned herd animal. Use [Utahraptor](../Frosthunt/scripts/raptors/species.gd) for a predator with rigid limb meshes.

## Register the species

1. Create a folder under `Frosthunt/scripts` for the species.
2. Extend `res://scripts/animals/species.gd`. Implement each abstract method.
3. Add one entry to [catalog.gd](../Frosthunt/scripts/animals/catalog.gd). Use a unique key, display name, script and unused positive power of two.
4. Set a positive count for each supported reserve. Omit all other reserves.
5. Keep existing bits and catalog order stable. Update the multiplayer version when the catalog or network format changes.

| Reserve | ID |
| --- | --- |
| Frostpine Valley | 0 |
| Blackwater Basin | 4 |
| The Ashlands | 5 |
| The Frozen Frontier | 6 |

The catalog supplies the menu, replay selection, caller order, expected survey size and network slots. The host sends the selected bits and anchors. Each peer builds the same contiguous slots in catalog order. Use `first` and `count` for a species range. Use `d.id` for a global slot.

## Create an animal

- Return exactly `count` walkable XZ anchors from `roll(game)`. The host chooses the locations.
- Use `Entity.create(i,self,point,State.new())` in `spawn`. Extend [state.gd](../Frosthunt/scripts/animals/state.gd) for additional perception state.
- Keep individual state on the returned dictionary. All members of one species share the same behavior object.
- Use `setup_sites` and `survey_sites` for custom feeding signs. The defaults use ground positions without bones.
- Set `vision_scale` to scale the animal’s sight range after mist attenuation. The default is 1. Keep hearing and hunter optics independent.
- Set `print_scale` for size. Use bit 64 for a hadrosaur hind print. Add bit 128 for the smaller front print. Keep bits 0–5 for side, gait, blood and soil.
- Override `record_feet` for live foot contacts and `survey_feet` for pre-hunt clues. Set `survey_step` to the distance between hind steps for a centerline path. Zero keeps the sparse biped trail.
- Share gait phase and stance measurements with the model. The Parasaurolophus reconstruction uses the broad digits and two-lobed heel of [Hadrosauropodus](https://journals.plos.org/plosone/article?id=10.1371/journal.pone.0115477). The exact track maker is uncertain.

## Route ground movement

Every call to `Entity.create` gives the animal a private [navigation controller](../Frosthunt/scripts/animals/navigation.gd). Use it for patrol, pursuit and escape. Keep species decisions about goals, speed, turning and attacks in the behavior code.

1. Set `body_radius` in metres for spacing and clearance. Set `max_grade_squared` to limit land slopes. The default permits all grades.
2. Call `d.navigation.guide(game,d,goal,dt)` once per movement tick. Use its returned heading to turn the animal. The controller sets `d.waypoint` and `d.steering` for the host and debug clients.
3. Call `d.navigation.travel(game.valley,d.p,target,d.kind)` for the proposed step. Check `d.navigation.space_free(game.pack,d,next)` before moving. Add `dt` to `d.navigation.blocked` when movement fails. Reset it to zero when movement succeeds.
4. Skip navigation while the animal rests. A new goal resets the progress check. After 0.35 seconds of blocked movement or 3 seconds without enough progress, the controller discards the route and checks nearby animals again.

The controller checks up to 32 m ahead. It tries curves around isolated obstacles and uses a local A* grid for dense cover or recovery. It checks shortcuts against the actual rock hulls and trunk clearances. The debug line shows the checked section of the route.

## Share wading and swimming

Set `float_depth` in metres from the standing foot anchor to the swimming waterline. Set `swim_speed` in metres per second. The defaults are 1.60 m and 3.4 m/s. Parasaurolophus uses 2.05 m and 2.8 m/s. Spinosaurus uses 2.65 m and 5.1 m/s.

- Use [Water.pace](../Frosthunt/scripts/animals/water.gd) on the target speed before acceleration. Advance the normal gait phase during swimming.
- Use the resolved position for deck crossings. The navigation controller limits descent to the float depth. The host and guests derive `d.wade` and `d.swim` from that same position.
- Blend the rig with [WaterPose](../Frosthunt/scripts/animals/water_pose.gd). Lift the feet during wading. Use the shared paddle, roll, tail lift and bob functions as `d.swim` approaches 1.
- Stop footfall sounds at `d.swim >= .5`. The hunt handles stroke sounds, ripples and track suppression. Disable attacks that need firm footing.
- Call `buoyancy()` from the ragdoll physics tick before applying bone transforms.
- Test each new rig in `tests/limb_clearance.gd`. Include a crossing and a floating ragdoll in `tests/animal_water.gd`. Use a test spawn for species outside the Blackwater roster.

## Add behavior and sound

### Inspect a clue

Call [`d.hunt.observe.search(game,d,dt)`](../Frosthunt/scripts/animals/observe.gd) each tick at a reachable clue. Stop movement first. Continue the search while it returns true. Advance to the next behavior when it returns false. Stop calling it on contact, flight or a new destination. The shared controller cancels the pose on that tick.

Use `d.hunt.head_yaw` for the head and `d.hunt.observe.lift` for nose elevation. Keep both in the captured death pose. Set `sniff_pitch` on the species. The host selects two different takes from three positional sounds. The network pose carries lift and yaw in the same float. A sniff adds no scent detection.


Run decisions in `think` on the host. Advance bleeding, death timers and respawns. Update position, yaw, speed, gait phase and activity. Use the terrain and cover queries in the hunt. Handle nearby shots in `startled` and hits in `after_hit`.

Set `caller_plate`, `caller_range` and a nonempty `caller_sounds` array. Implement `hear_caller` for the response. The host selects each sound variation. For animal calls, send `game.hunt_event(game.animal_call,d.id,d.p,event,0,take,pitch)`. Use a separate set of recordings for each call type. Use the cue generator for variations. Parasaurolophus cycles through four contact calls, three alarms and three distress calls per herd. See [the audio preparation script](../art/audio/herd_voices.py). Resolve the event in `play_call`. Use `ambient` for occasional movement cues. Set `predator` and implement `hear_alarm` to investigate herd calls.

Use `art/caller_controls.py` for the caller display. The reference sound generator is `art/audio/paras.py`.

## Add animation, shots and death

- Create the rig in `model`. Put the origin at ground level. Face local negative Z. Use metres.
- Pose the rig in `animate`. Return chest and head positions in world space from `landmarks`. Return the body position from `center`.
- Set `anatomy` and `organs`. Extend [wounds.gd](../Frosthunt/scripts/animals/wounds.gd) for the shared penetration, heat and blood loss rules. Return sorted entry and exit spans and model-space joint transforms from `trace`.
- Apply impact marks in `marks`. Set `trace_radius` to include the entire silhouette.
- Save serializable pose data in `capture`. Rebuild the pose in `restore`. Use the same joint transforms for inspection, or store animation inputs in the shot pose under `animation`.
- Return a physics rig from `new_ragdoll`. Extend [ragdoll.gd](../Frosthunt/scripts/animals/ragdoll.gd). Implement `setup`, `strike` and `shove`.
- Start the rig from the current pose and velocity. Map impacts to the same joint names and local coordinates as the hit volumes.
- Keep leg contact with the torso enabled. Trim colliders at embedded pivots. Use `hinge` for joints that flex in one plane.
- Join the skull and neck with shared vertices. Check the jaw limits during a call and after a fall. See [the Parasaurolophus geometry checks](../tests/para_fall.gd).
- Apply the final transforms before calling `freeze_pose()` and emitting `settled`. The host sends this pose to guests.
- Include the settled joints in `capture` and `restore`. The shared code restores late joins and restarts physics on another hit.
- Use `update_body` for skin or wound updates. The shared code handles impacts and cleanup.
- Set `exam_distance` and `exam_pivot` for the inspection camera.

The default network pose carries the activity number. Override `encode_pose` and `decode_pose` together for a more complex pose. Each animal has one float for this value. The host sends pages of up to 24 animals.

## Verify the integration

Run these commands from the repository root with Godot 4.6.1 on PATH. Set `GODOT` to its full executable path if necessary.

```sh
python3 tests/run.py
python3 tests/restart.py --lan --quarry mixed
python3 tests/restart.py --lan --quarry herd
```

Run `tests/dense.gd` through the suite to compare 80 herd crossings and four open controls. The test uses 20 fixed layouts, two directions and both walking and fleeing speeds.

Add a case in `tests/limb_clearance.gd` for every catalog entry. Check each leg against the torso in model space. Include knee, ankle and foot positions. The test samples 32 poses at each speed and follows the ragdoll through settlement. Check the actual skin from both sides in the game. Joint samples cannot detect every mesh intersection.

Add a solo and mixed case in `tests/species.gd`. Check the model, caller, tracks, wound path, score and body cleanup. Check late joins and both replay orders. Verify that an excluded species has no live slots or caller entry.

For a local smoke test, use `godot --path Frosthunt -- solo map=0 animals=3`. The selection bits are 1 for Utahraptor, 2 for Parasaurolophus and 4 for Spinosaurus. The shooting range and lobby retain their Utahraptor specimen.

## Spinosaurus

Use [Spinosaurus](../Frosthunt/scripts/spino/species.gd) as a skinned predator example. The shared scripts in `scripts/animals` handle the species interface (`skinned_species.gd`), hit volumes (`skinned_anatomy.gd`) and ragdoll (`skinned_fall.gd`). For tracks, bit 128 without bit 64 selects a folded hand.

The proportions follow [Ibrahim et al. (2014), figure 2A](https://d3qi0qp55mx5f5.cloudfront.net/paulsereno/i/docs/14-SCI-Spinosaurus.pdf#page=3). The four-legged gait and folded hands are artistic choices. [Sereno et al. (2022)](https://elifesciences.org/articles/80092) support a two-legged stance.

Use `godot --path Frosthunt -- solo map=4 animals=4` for a single Spinosaurus. Use `animals=5` to include Utahraptors. Check encounters with `tests/spinosaurus.gd` and slope falls with `tests/spino_fall.gd`. Run `python3 tests/restart.py --lan --quarry basin` to check roster changes between hunts.

### Blackwater visibility and calls

Keep the Basin mist pass below the river surface. Otherwise the depth buffer can reveal a submerged torso. Render surface ripples and spray after the water. Check the same swimmer from the bank, at the surface and underwater. At full depth, neither the body nor a wake should reveal the approach. Keep the grip visible at close range.

The scarred muzzle and dark sail use the existing skinned rig. Check the teeth at rest, during a call and in the bite pose.

The long call rises into a wavering whistle. A faster sequence of hoots signals a territorial display. The sound design takes inspiration from [Studio’s Spinosaurus study at 6:59](https://www.youtube.com/watch?v=XcBoY_aEVj8&t=419s). The game uses original audio. Use `art/audio/spino_river.py` with the 32-second Sound session to replace the calls, warnings, huffs and field caller after the original bake. The game loads the shipped WAV files directly. Check the take order and jaw timing with `tests/spino_voice.gd`.

### Ambushes and feeding

On each cross-river patrol, Spinosaurus heads for a deep section of the channel. It spends 15–25 seconds diving and waiting before it resumes the crossing. The bed limits dive depth. A splash can interrupt the wait. The animal follows the sound underwater and rises near the clue to inspect it.

The host sets `d.dive` in metres below the normal swimming position. `Water.sample` limits the dive to the riverbed. Guests recover depth from the transmitted foot position. Keep `d.p`, the rig and shot geometry together. Use `Water.stroke` for one faint ripple as the sail rises. Limit these ripples to one every 10 seconds. A dive follows the last recognized position and subsequent audible strokes. A submerged animal does not sample the hunter’s current position by sight.

[Stalking](../Frosthunt/scripts/spino/stalk.gd) uses the shared navigation system to flank the last known position. The host checks depth along possible routes. A suitable route adds 15–21 seconds of stalking before the final approach. The animal briefly raises its sail once or twice. The shared water code moves the entire rig, including the hit volumes. Close encounters and shallow routes skip the delay.

The territory extends 38 m from each of the three deep points in the home pool. A display starts a 24-second defense period. The animal can still attack nearby threats outside the territory.

- [Fishing](../Frosthunt/scripts/spino/fishing.gd) selects live wildlife IDs. The host retires the ID on a catch. Guests ignore later snapshots for that fish.
- [Predation](../Frosthunt/scripts/spino/predation.gd) tracks a prey slot, then the serial of its ragdoll. The host records a predator kill with owner 0. Feeding uses the same impact events as other carcass damage.
- [Swimmer drag](../Frosthunt/scripts/hunters/drag.gd) ties a grip to a player ID and life. Only the host advances the timer and accepts escape inputs. The restraint uses the existing player snapshot.

During a land attack, the host samples visible motion and leads the hunter through shared navigation. The final strike locks the direction. A missed attack gives the hunter a short window to break sight before a second pass. A submerged approach still uses the last splash. The grip timer continues when either participant surfaces.

Run `tests/spino_land.gd`, `tests/spino_ambush.gd`, `tests/spino_fishing.gd`, `tests/spino_predation.gd` and `tests/drag.gd` through `python3 tests/run.py`. The Basin LAN restart test also verifies guest escape.
