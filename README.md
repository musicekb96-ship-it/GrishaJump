# GRISHAJUMP

Android-only mobile game. Target: premium-quality stylized 3D, landscape 2.5D side-scrolling endless runner.

## Platform requirements
- Android 10+ (minSdk 29).
- Landscape orientation only; touch-first phones and tablets.
- No desktop/PC release target.
- Android APK for testing and AAB for Play Store.

## Visual quality bar — mandatory
The final game must NOT use primitive Canvas drawings, circles, stick figures, placeholder geometry, or untextured low-detail meshes as final character/environment assets.

Target art direction: polished, colorful, stylized 3D mobile-game quality comparable in finish to leading commercial mobile runners:
- Grisha is a complete, recognizable 3D character with a designed face, expressive eyes, hair, detailed clothing, cap with readable "ПТТ" marking, sneakers, proper topology, UVs, PBR materials, rig and polished animation set.
- Character silhouette and facial features must remain readable at phone resolution.
- Environments use authored 3D modular assets, layered depth, detailed materials, intentional color scripts, baked/real-time lighting as device budget allows, shadows, ambient occlusion where practical, and atmospheric effects.
- Street, Factory and Railway must each have a distinct visual identity, landmark props, obstacle sets, particles and ambient effects.
- Jetpack flame, coin pickup, super-jump boots, dust, sparks, smoke and transitions need polished VFX.
- No asset is considered final until reviewed in-engine at target mobile resolution.

## 3D asset production pipeline
- Blender is the primary DCC tool for high-quality modeling, sculpting, retopology, UVs, materials, rigging, animation and export.
- Blender quality is not capped at primitive/low-poly placeholders. Use high-detail source meshes and bake detail into optimized game-ready meshes and texture maps.
- Export optimized glTF 2.0 assets for the game engine; preserve skeletons, animation clips, material assignments and texture references.
- Use LODs, texture atlases, mesh compression and sensible draw-call budgets for Android. "Blender at maximum" means maximum source-art quality, followed by deliberate mobile optimization—not shipping unoptimized film assets.
- Godot 4.8 is the target runtime engine; Blender is the asset-creation pipeline, not a replacement for the game engine.

## Gameplay/product specification
- Intro: Grisha dances, then transitions to the main menu.
- Menu, character selection with 3D preview/rotation/dance, map selection, upgrade shop and settings.
- Three distinct maps: Street, Factory, Railway.
- Side-view auto-running, fair procedural obstacle generation and progressive difficulty.
- Coins, jetpack, super-jump boots, upgradeable abilities and persistent economy.
- Pause, game-over, replay, menu return, music/SFX controls and saved settings/statistics.
- Android touch controls; no PC controls.

## Architecture direction
Replace the Kotlin Canvas prototype with a Godot 4.8 project. Keep gameplay systems modular: GameManager, PlayerController, CharacterAnimationController, ObstacleGenerator, CoinManager, BonusManager, JetpackController, SuperJumpController, ShopManager, CharacterSelection, MapManager, AudioManager, SaveManager, UIManager, DifficultyManager and PauseManager.

## Current implementation status
The repository still contains an early Kotlin Canvas prototype. It is not the final 3D game and does not yet meet the visual quality bar above. The next milestone is a Godot 4.8 Android project foundation, followed by a Blender-produced hero character and a representative polished 3D environment. Do not describe placeholder art as finished.

## Build and verification
Every milestone must be built and checked before it is called complete. A failed CI build is not a successful APK. Verify Android export/build and test touch controls, frame pacing, memory and thermal behavior on real Android devices.
