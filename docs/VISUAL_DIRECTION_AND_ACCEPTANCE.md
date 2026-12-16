# GRISHA JUMP — Visual Direction & Acceptance Specification

Status: mandatory production reference  
Primary reference: user-provided portrait screenshot (container terminal at sunset, Grisha running in foreground, bald UTZ Gruzdev pursuer, cranes, trucks, rails, coins and power-ups).

## Non-negotiable art direction
- Portrait 9:16 third-person endless runner.
- Premium stylized-realistic 3D presentation; polished game-ready models, not primitive blockout geometry.
- Warm sunset lighting, blue/purple sky, industrial port atmosphere, layered depth, detailed rail infrastructure, containers, gantry cranes, mobile cranes, aerial lifts, trucks, pipes and construction materials.
- Three clearly readable lanes, centered vanishing point, player occupies the lower center, pursuer visible in the lower foreground.
- No empty black sky, no flat unlit materials, no floating placeholder shapes, no repetitive bare track.

## Characters
### Grisha
- Full humanoid game-ready 3D character with rigged skeleton and deformation.
- White hoodie, black sleeveless vest with large readable Cyrillic “ПТТ” on the back, black track pants with white side stripes, detailed sneakers.
- Separate animation clips: run, lane-change lean, jump takeoff, airborne, landing, slide, stumble/hit, jetpack flight, coin pickup and game-over fall.
- Back-facing gameplay camera must keep the back logo visible and legible.

### Pursuer
- Full humanoid, bald, broad-built male character.
- Dark workwear with high-visibility yellow reflective stripe and readable “УТЗ Груздев” back marking.
- Rigged run/chase animation and reactive stumble/chase beats.

## Environment and gameplay objects
- Modular rail track with physically plausible rails, sleepers, ballast, fasteners and junction details.
- Art-directed container yard with varied container sizes, corrugation, corner castings, locking bars, wear, logos and stacked arrangements.
- Cranes, boom lifts, trucks, pipe bundles, pallets, concrete blocks, barriers and overhead gantries as distinct models with proper materials and collision shapes.
- Obstacles must be recognizable silhouettes at gameplay distance and provide fair reaction time.
- Gold coins are thick, beveled, reflective 3D tokens with embossed star, spin animation, pickup sparkle and sound.
- Jetpack and magnet power-ups have distinct 3D icons, timed HUD states, particles and audio feedback.

## HUD
- Upper-left pause icon and GRISHA JUMP portrait logo.
- Upper-right multiplier and score; coin counter below.
- Right-side timed power-up indicators for jetpack and magnet.
- No movement buttons or virtual D-pad.
- Minimal, readable, polished interface with consistent iconography.

## Controls
- Swipe left/right: move exactly one lane.
- Swipe up: jump.
- Swipe down: slide.
- No on-screen movement buttons.
- Touch handling must be robust on Android; avoid duplicate lane changes during a single gesture.

## Quality and performance
- Use rigged skeletal animation and authored assets; do not use primitive meshes as final character art.
- Use high-quality materials and textures, proper lighting/shadows, particles and controlled post-processing.
- Provide scalable quality profiles for Android. Do not impose an arbitrary tiny APK size limit; package or deliver assets responsibly.
- Performance must be measured on target devices. Visual fidelity must not be claimed as complete based only on a successful export.

## Acceptance gates
1. Character silhouettes, clothing and back markings match the reference.
2. All listed character animations are implemented and tested.
3. Three lanes, fair obstacle patterns, coins and both power-ups work.
4. Industrial environment has coherent scale, detail, depth and lighting.
5. HUD layout matches the reference and has no movement controls.
6. Android swipe input is verified on-device.
7. APK installs, launches, plays, and is tested for stability/performance.
8. No blockout-only geometry, black-sky defect, missing materials or placeholder art in a release candidate.

A successful APK export is a build milestone, not proof that the game meets this visual acceptance specification.
