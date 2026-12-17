# GRISHA JUMP 3D

This directory is the separate Godot 4.x 3D rebuild. The existing Android/Kotlin prototype on `main` is preserved and is not represented as the 3D release.

## Current state

- Godot project configuration and a main 3D scene are present.
- A first procedural 3D character blockout exists (hoodie, cap, orange headphones, backpack and sneakers).
- A railway-terminal blockout, track geometry, lighting, camera and basic touch/keyboard input are present.
- A basic endless-runner loop and distance HUD are started.

## Not release-ready

This is a foundation/vertical-slice stage, not the finished game. The character is still a procedural blockout, not a production rigged model. Final animation clips, polished modular terminal assets, destruction, coin/buff systems, multiple fully authored levels, menus/shop/progression, original audio, accessibility/performance tuning and device QA remain unfinished. No APK is published from this Godot branch yet.

## Open in Godot

Open `godot/project.godot` with Godot 4.x. Main scene: `res://scenes/main.tscn`.

Do not confuse a successful project import or APK export with a finished, tested game.
