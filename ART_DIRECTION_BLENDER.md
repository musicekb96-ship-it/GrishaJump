# GRISHAJUMP — Art Direction & Blender Production Standard

## Non-negotiable quality target
Premium stylized 3D mobile-runner presentation. No primitive Canvas shapes, stick-figure characters, flat placeholder silhouettes, default materials, or visibly crude low-poly assets in any player-facing final scene.

## Hero character: Grisha
- Original, recognizable character design; appealing proportions and readable silhouette at small mobile-screen scale.
- Fully modeled head and face: eyes, eyelids, brows, nose, mouth, ears, hair; expressive facial rig where practical.
- Detailed clothing with seams, folds, layered fabric, accessories and believable material response.
- Cap must carry legible Cyrillic "ПТТ" lettering, integrated as geometry/decal/texture.
- Detailed sneakers with separate sole, upper, laces and accent materials.
- Clean topology, deformation-friendly edge loops, UV unwrap, normal/roughness/AO maps, optimized game mesh.
- Rigged skeleton with root motion strategy and animation clips: idle, run, jump, fall, land, jetpack start/loop/end, super jump, dance, hit/death and transitions.
- Character preview must support smooth touch rotation and looping idle/dance.

## Blender workflow
1. Establish concept sheet and proportions before modeling.
2. Sculpt high-detail source model; do not constrain source sculpt to mobile polygon budget.
3. Retopologize into a clean deformable game mesh.
4. UV unwrap; bake normal, AO and curvature/detail from high to low.
5. Author PBR materials with controlled roughness/metallic values and hand-painted/stylized detail.
6. Rig and weight-paint; validate deformation at shoulders, elbows, knees, hips and face.
7. Animate and polish timing, anticipation, follow-through and foot contact.
8. Export glTF 2.0 with embedded or correctly referenced textures and animation clips.
9. Validate materials, skeleton, animation and scale in Godot 4.8.
10. Create mobile LODs and profile performance on representative Android devices.

## Environments
- Street: layered city block, storefronts, road markings, sidewalk, traffic, street furniture, signage and background skyline.
- Factory: modular industrial structures, pipes, tanks, conveyors, containers, warning signage, steam, sparks and volumetric-looking atmosphere within mobile limits.
- Railway: detailed track/sleepers/ballast, freight wagons, platforms, signals, overhead structures and moving background elements.
- Each level needs its own palette, lighting mood, obstacle language, ambience and VFX.

## Technical presentation
- Stylized physically based materials, authored lighting, readable shadows, reflection probes where useful, restrained bloom/glow and particle systems.
- Camera is side-on for gameplay but scenes remain fully 3D with foreground/midground/background depth.
- Use instancing, occlusion/frustum culling, LODs, texture atlases and object pooling.
- Target 60 FPS where device capability allows; scalable quality presets for weaker Android devices.
- Source assets may be extremely detailed. Runtime assets must be optimized; never sacrifice visual identity just to hit an arbitrary polygon count.

## Acceptance gate
An asset is not accepted because it merely imports. It must be inspected in-engine at the intended camera distance and phone resolution. Reject obvious faceting, blurry textures, broken deformation, unreadable face/branding, clipping, poor lighting, placeholder materials and weak silhouettes.
