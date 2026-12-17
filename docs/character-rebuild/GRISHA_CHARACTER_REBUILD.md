# GRISHA JUMP — Character Rebuild Brief

Status: art direction and import contract. This is not a completed 3D asset.
Target branch: `art/grisha-character-rebuild`

## Visual direction

Use the new Grisha concept render as the visual target:
- youthful stylized hero, readable silhouette and expressive face;
- tousled dark-brown hair with designed clumps, not separate primitive spheres;
- teal bomber jacket over a warm-white hoodie, charcoal cargo joggers;
- compact backpack, high-top sneakers, orange accent hardware;
- believable hands, ears, facial planes, layered garment construction and footwear;
- polished stylized-game finish with clean material separation.

The concept image is a design reference only, not production geometry.

## Model-generation route

1. Generate a humanoid base from the approved concept using a dedicated character-generation/rigging tool. Meshy is the first candidate; Character Creator + AccuRIG is the controllable fallback.
2. Keep the character in a neutral A-pose or T-pose. Use coherent humanoid geometry and separate material regions for skin, hair, jacket, hoodie, trousers, backpack and shoes.
3. Inspect face, hands/fingers, silhouette, garment intersections, topology and UVs. Correct defects in a DCC tool before export. Do not accept the first generated mesh automatically.
4. Rig as a humanoid with deformation-friendly shoulders, elbows, wrists, hips, knees, ankles and feet.
5. Export GLB/glTF 2.0 with embedded textures and named animation clips.

## Godot integration contract

- Target: Godot 4.x, Compatibility renderer, Android arm64.
- Format: GLB/glTF 2.0.
- Keep existing resource paths until the replacement passes validation:
  - `godot/assets/characters/grisha.glb`
  - `godot/assets/characters/pursuer.glb`
- Replacement Grisha must expose a humanoid skeleton and clips compatible with the project's AnimationPlayer/AnimationTree setup.
- Required clips: `Grisha_Run`, `Grisha_LaneChange`, `Grisha_JumpTakeoff`, `Grisha_Airborne`, `Grisha_Landing`, `Grisha_Slide`, `Grisha_Stumble`, `Grisha_JetpackFlight`, `Grisha_CoinPickup`, `Grisha_Chase`, `Grisha_GameOverFall`.
- Preserve looping on the run cycle. One-shot clips must not accidentally loop.
- Match current in-game height, forward axis and pivot after import. Do not silently change collision dimensions or gameplay offsets.
- First-pass mobile budget: aim for roughly 8k–15k triangles for the hero, one 1K or 2K texture set where practical, compressed textures, and no costly real-time cloth/hair simulation. Profile on an actual Android device.

## Acceptance gates

1. **Visual review:** front, side, rear and three-quarter views; face and hands readable at gameplay scale. No approval is implied by this brief.
2. **Mesh review:** clean silhouette, no holes, broken fingers, self-intersections or obvious clothing/body penetration; sensible topology and UVs.
3. **Rig review:** test shoulder raises, arm swing, hip flexion, knee bend, ankle roll and torso twist. No severe deformation.
4. **Animation review:** run loop, lane change, jump, landing and slide first; then remaining gameplay clips. No foot skating or sudden pose snaps.
5. **Godot review:** import GLB, inspect materials and skeleton, run animation smoke tests and gameplay scene test.
6. **Android review:** install APK on a physical device; inspect visual quality, frame time, memory and thermal behavior.
7. Only after all gates pass, replace the current in-game character asset. Keep the current asset available for rollback.

## External dependency

The repository has no Meshy or Character Creator account/API integration. The model must be generated/exported through the selected character tool, then added to this branch. Until that GLB exists and passes the gates above, the old Blender-generated character remains active. The procedural Blender script is retained only as a fallback, not as the source of the new hero model.
