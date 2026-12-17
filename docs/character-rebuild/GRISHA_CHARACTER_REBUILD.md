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

## Meshy API route verified on 2026-12-17

The official Meshy API supports image-to-3D in GLB, with PBR texturing, A-pose output and topology/low-poly options. The API runs asynchronously: create a task, poll its task resource, then download the GLB from the successful result. Meshy also exposes a separate rigging endpoint for textured humanoid GLB models and returns a rigged GLB plus basic walk/run animation assets.

Important technical constraints:
- Use Image-to-3D API v2: `POST https://api.meshy.ai/openapi/v2/image-to-3d`.
- Supply the concept as a public image URL or base64 data URI. The image must be PNG/JPEG/WebP and no larger than 20 MB.
- Use `ai_model: "meshy-7.5"`, `texture_model` as required for textured v2 generation, `target_formats: ["glb"]`, and an A-pose where supported.
- For a game-ready mesh, evaluate Smart Topology (Meshy T2.5/T3 preview) or low-poly output rather than blindly accepting a dense sculpt mesh. Verify the actual triangle count and topology after export.
- Meshy rigging currently documents `POST /openapi/v1/rigging`; it accepts a textured humanoid GLB and requires clear biped anatomy. For a URL input, the character must face +Z. Rigging rejects models over 300,000 faces when submitted through an input task ID; remesh first if needed.
- Meshy-generated download URLs are temporary. Download and archive successful GLB outputs immediately.
- API usage consumes credits. No API key is stored in this repository.

## External dependency and security

The repository has no connected Meshy account or API credential. Never commit an API key or paste it into source files. To automate generation, the owner must add `MESHY_API_KEY` as a GitHub Actions repository secret or run the generation client locally with the key supplied through an environment variable. The concept image must also be made available to that run as a repository asset or a secure input.

Until a real GLB exists and passes the gates above, the old Blender-generated character remains active. The procedural Blender script is retained only as a fallback, not as the source of the new hero model.

Official references:
- Image to 3D API v2: https://docs.meshy.ai/en/api/v2/image-to-3d
- Rigging API: https://docs.meshy.ai/en/api/rigging
- Meshy API pricing: https://www.meshy.ai/api
