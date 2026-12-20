# GRISHAJUMP — Godot runtime

This directory is the parallel Godot 4.8 migration foundation. The existing Kotlin application remains intact until the Godot Android export path is proven.

## Current milestone
- Android-first landscape project configuration and Mobile/Compatibility renderer profile.
- 3D world, fixed side camera, physics player root and modular obstacle generator.
- Touch HUD with jump and pause controls.
- 60 Hz physics configuration.

## Explicitly unfinished
The capsule player and box obstacles are temporary physics blockout only. They are not approved art assets and must not ship as final visuals. The hero character, animation clips, PBR materials, map kits, power-ups, audio, shop, save system and Android export preset remain future implementation work.

## Art acceptance
Create the high-detail source character and environment assets in Blender, retopologize and bake PBR detail, then export glTF 2.0. Use Mixamo only as a motion source where appropriate; retarget and polish clips in Blender. Final assets must be reviewed in Godot at phone resolution before approval.

## Run
Open this folder as a Godot 4.8 project. The Android release build is not yet configured or verified. Do not treat editor execution or the existing Kotlin APK workflow as proof of a Godot Android APK.
