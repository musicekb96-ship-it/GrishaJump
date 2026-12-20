# GRISHAJUMP — Godot runtime

This directory is the parallel Godot 4.8 migration foundation. The existing Kotlin application remains intact until the Godot Android export path is proven.

## Current milestone
- Android-first landscape project configuration and Mobile/Compatibility renderer profile.
- 3D world, fixed side camera, physics player root and modular obstacle generator.
- Touch HUD with jump, pause and jetpack activation controls.
- Run states: menu, active run, pause, game over and retry.
- Distance score, coin pickup, procedural obstacle patterns and collision handling.
- Collectible jetpack and super-boots gameplay abilities.
- Three distinct scrolling environment blockouts: street, factory and railway.
- Persistent wallet, best distance, lifetime statistics, map choice and upgrade levels with save integrity check.
- Upgrade shop with jump, jetpack-duration and coin-multiplier purchases.
- Persistent music/SFX toggles and volume controls; synthesized placeholder event SFX for jump, landing, coin, power-up, jetpack, death and purchase.
- Character animation state adapter prepared for imported Blender/Mixamo clips.
- Android landscape orientation, 60 FPS cap, Swappy frame pacing and keep-screen-on settings.
- 60 Hz physics configuration.

## Explicitly unfinished
The capsule player and box obstacles are temporary physics blockout only. They are not approved art assets and must not ship as final visuals. The hero character, production animation clips, PBR materials, final map kits, polished audio/music and Android export preset remain future implementation work. The shop and save systems are implemented as gameplay foundations; event SFX are synthesized placeholders, not final sound design.

## Art acceptance
Create the high-detail source character and environment assets in Blender, retopologize and bake PBR detail, then export glTF 2.0. Use Mixamo only as a motion source where appropriate; retarget and polish clips in Blender. Final assets must be reviewed in Godot at phone resolution before approval.

## Run
Open this folder as a Godot 4.8 project. The existing CI APK artifact is built from the legacy Kotlin Canvas prototype, not this Godot runtime. It is retained temporarily for regression reference only. The Godot project currently has editor validation and a headless main-scene smoke test; a dedicated Godot Android export preset, SDK/template setup, and verified Godot APK/AAB pipeline are still required.

## Current art status
The current 3D meshes and all three environments are explicitly greybox gameplay proxies. No final hero character, rig, Mixamo motion set, PBR texture set, or approved map environment is present yet. The art pass is not complete. Do not publish this Godot build as the finished game.

## Android orientation and frame pacing
The project uses Godot's landscape orientation enum value, 60 FPS cap, Android Swappy frame pacing, and keep-screen-on setting. These settings are configuration targets; actual frame rate still requires profiling on physical Android devices.
