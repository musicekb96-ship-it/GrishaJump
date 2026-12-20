# GRISHAJUMP — Godot runtime

This directory is the parallel Godot 4.8 migration foundation. The existing Kotlin application remains intact until the Godot Android export path is proven.

## Current milestone
- Android-first landscape project configuration and Mobile/Compatibility renderer profile.
- 3D world, fixed side camera, physics player root and modular obstacle generator.
- Touch HUD with jump, pause and jetpack activation controls, including a live jetpack timer.
- Startup dance intro before the main menu; main menu character dance loop.
- One-character selection panel with touch rotation, dance preview, saved selection identity and run statistics; architecture can be extended with more characters.
- Android exit control and run states: menu, active run, pause, game over and retry.
- Distance score, coin pickup, procedural obstacle patterns and collision handling.
- Collectible jetpack and super-boots gameplay abilities.
- Three distinct scrolling environment blockouts: street, factory and railway.
- Persistent wallet, best distance, lifetime statistics, map choice and upgrade levels with save integrity check.
- Upgrade shop with jump, jetpack-duration and coin-multiplier purchases.
- Persistent music/SFX toggles and volume controls; synthesized placeholder event SFX for jump, landing, coin, power-up, jetpack, death and purchase.
- Blender-generated Grisha hero GLB is integrated: skinned rig, 11 named animation clips, material-merged mesh parts and embedded 512px PBR maps.
- Character animation controller binds imported GLB clips to intro, run, jump, fall, landing, jetpack, super-jump and death states.
- Android landscape orientation, 60 FPS cap, Swappy frame pacing and keep-screen-on settings.
- 60 Hz physics configuration.

## Explicitly unfinished
The Blender hero is the first integrated art draft, not yet final art-approved: its rig uses rigidly weighted mesh sections and its motion clips need visual review and cleanup in Godot. The three environments and obstacles remain greybox proxies; final street/factory/railway art kits, polished audio/music, and a dedicated Godot Android export preset remain unfinished. The shop and save systems are implemented as gameplay foundations; event SFX are synthesized placeholders, not final sound design.

## Art acceptance
Create the high-detail source character and environment assets in Blender, retopologize and bake PBR detail, then export glTF 2.0. Use Mixamo only as a motion source where appropriate; retarget and polish clips in Blender. Final assets must be reviewed in Godot at phone resolution before approval.

## Run
Open this folder as a Godot 4.8 project. The existing APK artifact in the legacy Android workflow is built from the Kotlin Canvas prototype, not this Godot runtime; it is retained temporarily for regression reference only. The Godot project has editor validation and a headless main-scene smoke test. A separate workflow now installs the Android SDK and Godot 4.8 export templates, then attempts a native Godot arm64 debug APK export. That export is not considered complete until the workflow produces and validates the APK.

## Current art status
The hero model, rig, animation clips and PBR maps are now present in the Godot project. The art pass is still incomplete: the hero requires in-engine visual QA and animation polish, and all three environment kits remain greybox. An Android arm64 APK export preset and dedicated CI workflow have been added; the first successful Godot APK export is still pending. A Play Store AAB release pipeline is not yet configured. Do not publish this build as the finished game.

## Android orientation and frame pacing
The project uses Godot's landscape orientation enum value, 60 FPS cap, Android Swappy frame pacing, and keep-screen-on setting. These settings are configuration targets; actual frame rate still requires profiling on physical Android devices.

## Blender hero asset pipeline
Run `blender --background --python tools/blender/create_grisha.py` to regenerate the hero GLB. The Blender CI workflow installs Blender and NumPy, generates the model, validates its GLB skin/animation/texture structure, imports it into Godot 4.8, smoke-tests the main scene, then commits the generated GLB. The current validated asset revision contains 15 material-merged meshes, one skin, 11 named animation clips and 27 embedded PBR images.
