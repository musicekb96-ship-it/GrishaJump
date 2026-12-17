# GRISHA JUMP — gameplay and visual reference breakdown

## Reference target
Use Subway Surfers as a reference for the readable mobile endless-runner loop and presentation, not as a source of copied characters, logos, sounds, maps, meshes, textures, or UI artwork. GRISHA JUMP keeps its own container-terminal identity, characters, signage, props, effects, and audio.

## What makes the reference work

### 1. Screen composition
- Portrait, full-screen playfield. The runner is the visual anchor in the lower-middle of the screen.
- Third-person chase camera, slightly elevated and pitched down, with the horizon and distant scenery visible.
- Three lanes converge toward a clear vanishing point. Obstacles are large enough to read before the decision window closes.
- HUD is pinned to screen edges and never changes the 3D camera framing.
- The playfield must use the device's available portrait aspect ratio. Never render a square viewport inside a tall phone display or stretch the 3D image non-uniformly.

### 2. Core movement loop
- Forward motion is automatic.
- Swipe left/right changes one lane; swipe up jumps; swipe down rolls and can cancel a jump.
- Input is buffered enough to feel responsive but lane changes remain discrete and predictable.
- Every obstacle has a readable response: jump over low blockers, slide under overhead blockers, switch lanes around large hazards.
- Difficulty increases through speed, shorter decision windows, and more complex obstacle combinations, not through unfair unavoidable spawns.

Official controls reference: SYBO Help Center, Basics.

### 3. Obstacle and reward grammar
- Use repeating but varied obstacle groups across three lanes: single-lane blockers, lane changes, jump/slide sequences, parked freight, moving hazards, and safe reward routes.
- Never seal all three lanes at the same time. Every pattern must have at least one provably safe route at the required reaction distance.
- Coins form readable lines and arcs that teach the intended route. Do not place rewards behind an unavoidable hazard.
- Power-ups are distinct silhouettes with clear activation feedback: magnet attracts coins; jetpack lifts the player above the hazard field; hoverboard protects against one crash for a limited duration.
- Reward pickup feedback combines a brief sound, particle burst, HUD update, and readable timer/icon.

### 4. Art direction for GRISHA JUMP
- Bright, saturated, stylized 3D with smooth rounded silhouettes, clean material separation, soft daylight, readable shadows, and restrained bloom.
- Strong near/mid/far depth: detailed foreground rails and sleepers, playable hazards in the middle distance, cranes/containers/yard structures fading toward the horizon.
- Character silhouettes and animation must read at phone size. Use a real rig and authored run, jump, fall, slide, turn, pickup, and power-up poses.
- Container terminal replaces the subway setting: ISO containers, twist-locks, gantry cranes, reach stackers, ladders, maintenance platforms, pipe bundles, pallets, warning beacons, and yard lights.
- Keep the interface chunky and thumb-friendly, but create an original HubContainer/GRISHA JUMP visual identity rather than copying the reference's logo or UI assets.

### 5. Production quality gates
1. Confirm the game renders edge-to-edge in portrait on multiple aspect ratios; verify on a physical Android device.
2. Confirm camera composition is portrait and the runner occupies the intended lower-middle region.
3. Record a 60-second run: lane changes, jumps, slides, collision rules, coins, magnet, jetpack, hoverboard, increasing speed.
4. Test obstacle patterns automatically for a safe lane and sufficient reaction distance.
5. Capture gameplay screenshots/video at native device resolution and inspect character readability, aliasing, shadows, clipping, and frame pacing.
6. Only call the build release-ready after a signed APK installs and runs on a physical device without black bars, square viewport, broken touch input, or severe frame drops.

## Current implementation gaps to close
- The current project has three lanes, swipe movement, jump/slide, coins, magnet and jetpack, but its environment is still heavily procedural primitive geometry.
- Hoverboard crash protection and its activation/visual feedback need to be implemented and tested.
- Obstacle generation currently creates a single main hazard per pattern; expand it into tested multi-lane patterns with guaranteed safe routes.
- Character models and animations need a higher-quality art pass; a successful export is not a visual-quality pass.
- The recent stretch-mode change is a candidate fix for viewport scaling, not proof. Test it on-device at 720x1280 and common tall-phone aspect ratios.

## Official / supporting references
- SYBO Help Center — Basics: https://sybo.helpshift.com/hc/de/5-subway-surfers/faq/205-basics/
- SYBO Help Center — Hoverboards and their powers: https://sybo.helpshift.com/hc/en/5-subway-surfers/faq/208-hoverboards-their-powers/
- Official Google Play listing: https://play.google.com/store/apps/details?id=com.kiloo.subwaysurf
- Official trailer: https://www.youtube.com/watch?v=fGy-x3H-nxU
