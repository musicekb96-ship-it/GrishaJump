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

## Blender workflow — maximum source-art quality
1. Establish a character concept sheet, turnaround views, color palette and proportions before modeling.
2. Sculpt a high-detail source model in Blender. Do not limit sculpt quality to mobile polygon budgets.
3. Build clean retopology with deformation-friendly edge flow; preserve silhouette and facial expression.
4. UV unwrap with deliberate texel density and minimal stretching. Create separate UV sets only where technically justified.
5. Bake high-to-low detail: tangent-space normal, ambient occlusion, curvature and other useful masks.
6. Build layered PBR materials for skin, fabric, leather, rubber, painted metal and polished metal. Author base color, roughness, metallic and normal maps; add AO/detail masks where useful. Avoid a single flat material for the whole character.
7. Use high-resolution source textures (typically 2K for hero-character material sets, 4K only where close-up detail genuinely benefits); create optimized mobile texture variants and atlases after approval.
8. Rig and weight-paint the character. Validate shoulders, elbows, wrists, hips, knees, ankles, facial deformation and foot contact.
9. Prepare animation-ready skeleton and clean bind pose for Mixamo compatibility. Upload a suitable character mesh to Mixamo, apply selected animation clips, then retarget/clean them in Blender. Mixamo is an animation source, not a substitute for custom animation polish.
10. Create and refine the full required animation set: idle, run, jump, fall, landing, jetpack start/loop/end, super jump, dance, hit/death and transitions. Fix foot sliding, ground penetration, joint pops and abrupt transitions in Blender.
11. Export glTF 2.0 with correct scale, skeleton, animation clips, material assignments and texture references. Validate the exported file, not just the Blender scene.
12. Review every asset in Godot 4.8 under the actual side camera and target phone resolution. Then produce LODs, compressed textures and mobile-ready variants.
13. Profile on representative Android hardware; tune draw calls, overdraw, shader cost, memory and frame pacing without visibly damaging the approved art direction.

## Mixamo animation pipeline
- Use Mixamo for suitable humanoid motion clips such as idle, run, jump, fall, landing and dance when the motion matches Grisha's design.
- Keep one consistent character skeleton/scale and naming convention across clips.
- Retarget clips to the production rig; inspect bone orientation, root motion, foot contact and loop seams.
- Hand-correct animation curves in Blender. Add custom animation for signature actions such as jetpack deployment, super-jump boots, branded dance and game-specific transitions.
- Do not ship raw Mixamo clips without review. The final motion must feel like one coherent character performance.
- Confirm the applicable Mixamo/Adobe usage terms before distribution of exported assets.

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
