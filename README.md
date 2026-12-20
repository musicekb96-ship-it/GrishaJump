# GRISHAJUMP

Android-only mobile game. The target experience is a landscape 2.5D side-scrolling endless runner with a fully animated 3D character and three themed environments.

## Platform requirements

- Android 10+ (minSdk 29).
- Landscape orientation only.
- Touch-first controls for phones and tablets.
- No desktop or PC build target.
- Debug APK produced by GitHub Actions on pushes to `main`.

## Product specification

The full product target includes:
- Main menu, character selection with 3D rotation and dance animation.
- Three maps: Street, Factory, Railway.
- Side-view auto-running gameplay and fair procedural obstacle generation.
- Coins, jetpack flight bonus and super-jump boots.
- Upgrade shop: jump power, jetpack duration and coin bonus.
- Pause, game-over, replay and return-to-menu flows.
- Separate menu/game music, sound effects and persistent settings.
- Persistent coins, upgrades, selected character/map and best score.

## Current implementation status

The repository currently contains an early Kotlin Canvas prototype. It is not yet the final 2.5D game: the current character is temporary, the gameplay model is vertical, and the three final maps, 3D character, bonus systems and shop have not been implemented.

The next major engineering task is to replace the prototype gameplay foundation with the specified 2.5D side-runner architecture. Do not treat the current prototype as feature-complete.

## Android build

A GitHub Actions workflow builds a debug APK after pushes to `main` or `master`. Open the repository's **Actions** tab, select **Build Grisha Jump APK**, and download the **GrishaJump-debug-apk** artifact after a successful run.
