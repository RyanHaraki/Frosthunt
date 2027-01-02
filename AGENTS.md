# Frosthunt updates

For each completed update, commit the source, required assets, tests and documentation. Push the commit to the private GitHub repository `RyanHaraki/Frosthunt`. Verify that the remote commit matches the local commit before reporting delivery.

Keep generated builds out of Git. Create a release tag and publish a GitHub release only when the user requests a release. Attach release downloads to the matching version on GitHub Releases.

Include a clickable **▶ Play latest build** link to the absolute path of `builds/local/Latest.app` in each chat reply. Point this local symlink at the latest verified Mac game after each build. Check that the target exists.

## Design with purpose

- Give each feature, visual detail, sound and line of text a clear purpose. Keep changes within the requested scope.
- Remove redundant designs and unnecessary context. Apply this rule to layouts, props, interactions, menus, HUD elements, audio and explanatory text.
- Ask what the player would lose if you removed an element. Keep details that help players act, navigate or understand the setting.
- Let the scene communicate what happened. Avoid adding a label, prompt or prop that repeats information the player already has.
- Keep repetition when it serves a purpose, such as marking a safe route through a storm.

## Subagents and quality review

- Use subagents to build features, models and maps. Assign independent work in parallel when possible.
- Give each subagent the relevant references, player expectations, scope, files to edit and acceptance checks. Define how the pieces must work together.
- Ask each subagent to test its work and return evidence, including gameplay captures for visual changes. Ask it to flag unresolved issues.
- The lead agent owns integration and the final quality decision. Inspect the combined result directly in the game. Check it against the user’s request, approved concepts and prior feedback.
- Identify specific gaps in appearance, behavior and performance. Fix them directly or assign revisions. Repeat the relevant checks on the integrated result before presenting it.
- Treat passing tests and subagent reports as supporting evidence. If a check is blocked, state what remains unverified.

## Creature movement and death

- Give every new huntable species a physics ragdoll. Use the shared animal death code.
- Keep legs clear of the torso and each other. Use the same joint positions for the mesh, gait, hit volumes and physics.
- Add limb checks for each species in `tests/limb_clearance.gd`. Test walking, running, falling and the resting pose.
- Inspect both sides in the game. Check the longest stride, folded knees and falls on slopes. Fix visible clipping before delivery.

## Art direction

- Use early-2000s hunting games and shooters as the visual reference. Keep shapes simple, proportions credible and materials consistent.
- Model the parts that change the outline, cast a visible shadow, move independently or explain how an object works.
- Paint seams, fur, grain, scratches, grooves, fasteners and shallow recesses into textures. Use light and dark edges to suggest depth.
- Check each asset in the game lighting. Match texture scale, contrast and sharpness to nearby assets. Avoid one photographic surface among painted props.
- Use continuous shapes for trunks, limbs and bodies. Check joints during animation. Give animals distinct profiles and recognizable gaits.
- For a camera, model the lens, grip, viewfinder and tripod head. For an excavator, model the tracks, cab, boom, joints and bucket. Check both from the back.
- Reuse materials without repeating obvious marks. Vary stone widths, courses, texture offsets and wear. Keep grain and seams aligned with the surface.

## Places and props

- Start each new reserve with concepts for its landmarks. Identify the shapes, light, paths and details that make each location recognizable.
- Give every prop a reason to be there. Connect pipes, support lamps, seat objects on surfaces and give waterfalls an upstream source.
- Use signs only where a person would need them. Put screen content on the screen. Keep map IDs on the map.
- Match tracks and dirt to the surface. Use flat, fading marks for wet boots. Keep deep impressions in soft ground.
- Use restrained motion for fire, mist, spray, wind and wildlife. Check close views, distant views and the transition between them.
- Let terrain hide the sky. Check fog from above and below a slope, while moving and through optics.

## Movement and encounters

- Make openings match collision. Keep rocks, trunks and walls solid. Test the edges of bridges, stairs, caves, roots and platforms in both directions.
- Validate travel with the actual movement code. Check headroom, footing and a route out. Test cliff edges, roofs and restricted areas.
- Test predators from both sides of cover and on different floors. Block attacks through walls, stairs and platforms. Give predators a route to reachable players.
- Keep sight rules consistent with fog, cover and stance. Test grass and bamboo from inside and outside.
- Preserve movement while the map is open. Keep status indicators small and contextual. Give menu actions clear clickable controls.

## Sound

- Give each habitat its own soundscape. Crossfade at boundaries. Leave pauses between occasional sounds.
- Match footsteps to surface, speed, stance and weight. Compare quiet wading with running. Check player and animal sounds separately.
- Listen through several cycles. Check for clicks, harsh transients, audible loops and unrelated effects.

## Acceptance checks

- Compare each changed site with its reference at player height. Check it from the approach, at arm’s length and from an unexpected angle.
- Walk the route in both directions. Inspect transitions while moving. Check the view with the HUD, weapon and normal field of view.
- Capture real gameplay before and after from comparable positions. Label debug captures and any changes to camera settings.
- Test the affected rules and shared systems. Measure performance in the busiest relevant scene. Report what remains untested.
