import bpy, math, os
from mathutils import Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "godot", "assets", "environments")
os.makedirs(OUT, exist_ok=True)

def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for datablocks in (bpy.data.meshes, bpy.data.materials, bpy.data.curves):
        for block in list(datablocks):
            if block.users == 0:
                datablocks.remove(block)

def mat(name, color, metallic=0.0, rough=0.7, emission=0.0):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*color, 1)
    m.use_nodes = True
    nodes = m.node_tree.nodes
    links = m.node_tree.links
    p = nodes.get("Principled BSDF")
    p.inputs["Metallic"].default_value = metallic
    p.inputs["Roughness"].default_value = rough

    # A packed, image-based surface map: subtle material grain, mottling and wear.
    # Unlike procedural shader nodes, this texture is exported into the GLB and
    # remains available in Godot's mobile renderer.
    import numpy as np
    seed = sum((i + 1) * ord(ch) for i, ch in enumerate(name)) & 0xffffffff
    rng = np.random.default_rng(seed)
    size = 512
    noise = rng.normal(0.0, 0.035 if metallic < 0.5 else 0.022, (size, size, 1))
    fine = rng.normal(0.0, 0.018, (size, size, 1))
    y, x = np.mgrid[0:size, 0:size]
    if "Glass" in name or "Neon" in name or "Signal" in name:
        pattern = 0.018 * np.sin(y[..., None] * 0.11)
    elif "Wood" in name or "Brick" in name or "Concrete" in name:
        pattern = 0.025 * np.sin((x[..., None] + y[..., None] * 0.22) * 0.075)
    else:
        pattern = 0.012 * np.sin(y[..., None] * 0.24)
    base = np.array(color, dtype=np.float32).reshape((1, 1, 3))
    rgb = np.clip(base * (1.0 + noise + fine + pattern), 0.0, 1.0)
    rgba = np.concatenate((rgb, np.ones((size, size, 1), dtype=np.float32)), axis=2)
    image = bpy.data.images.new(name + "_BaseColor_256", width=size, height=size, alpha=True)
    image.pixels.foreach_set(rgba.astype(np.float32).ravel())
    image.pack()

    tex = nodes.new("ShaderNodeTexImage")
    tex.name = name + "_Packed_BaseColor"
    tex.image = image
    tex.interpolation = "Linear"
    uv = nodes.new("ShaderNodeTexCoord")
    links.new(uv.outputs["UV"], tex.inputs["Vector"])
    links.new(tex.outputs["Color"], p.inputs["Base Color"])

    # Packed glTF metallic/roughness texture. glTF reads roughness from G
    # and metallic from B; a non-color image prevents accidental sRGB gamma.
    rough_noise = rng.normal(0.0, 0.035, (size, size))
    rough_pattern = 0.025 * np.sin((x + y * 0.31) * 0.055)
    roughness = np.clip(rough + rough_noise + rough_pattern, 0.08, 1.0)
    metallic_channel = np.full((size, size), np.clip(metallic, 0.0, 1.0), dtype=np.float32)
    mr_rgba = np.stack((np.zeros_like(roughness), roughness, metallic_channel, np.ones_like(roughness)), axis=2)
    mr_image = bpy.data.images.new(name + "_MetallicRoughness_256", width=size, height=size, alpha=True)
    mr_image.pixels.foreach_set(mr_rgba.astype(np.float32).ravel())
    mr_image.colorspace_settings.name = "Non-Color"
    mr_image.pack()
    mr_tex = nodes.new("ShaderNodeTexImage")
    mr_tex.name = name + "_Packed_MetallicRoughness"
    mr_tex.image = mr_image
    mr_tex.interpolation = "Linear"
    links.new(uv.outputs["UV"], mr_tex.inputs["Vector"])
    separate = nodes.new("ShaderNodeSeparateColor")
    separate.mode = "RGB"
    links.new(mr_tex.outputs["Color"], separate.inputs["Color"])
    links.new(separate.outputs["Green"], p.inputs["Roughness"])
    links.new(separate.outputs["Blue"], p.inputs["Metallic"])

    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.12 if metallic < 0.5 else 0.075
    bump.inputs["Distance"].default_value = 0.035
    links.new(tex.outputs["Color"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], p.inputs["Normal"])

    if emission:
        p.inputs["Emission Color"].default_value = (*color, 1)
        p.inputs["Emission Strength"].default_value = emission
    return m

def cube(name, loc, scale, material, bevel=0.08):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    o = bpy.context.object
    o.name = name
    o.dimensions = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    o.data.materials.append(material)
    if bevel:
        mod = o.modifiers.new("Machined_Edges", "BEVEL")
        mod.width = bevel
        mod.segments = 3
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.modifier_apply(modifier=mod.name)
        o.modifiers.new("Weighted_Corner_Normals", "WEIGHTED_NORMAL")
    return o

def cylinder(name, loc, radius, depth, material, rotation=(0,0,0), vertices=32):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=loc, rotation=rotation)
    o = bpy.context.object
    o.name = name
    o.data.materials.append(material)
    bevel = o.modifiers.new("Edge_Rounds", "BEVEL")
    bevel.width = min(radius * 0.12, 0.045)
    bevel.segments = 2
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_apply(modifier=bevel.name)
    o.modifiers.new("Weighted_Normals", "WEIGHTED_NORMAL")
    return o

def export_biome(name):
    # The environment is authored in a convenient Y-up layout, like the hero.
    # Blender is Z-up; rotate the scene root before glTF's Z-up -> Y-up export
    # so Godot receives upright buildings, rails and road geometry.
    axis_root = bpy.data.objects.new(name.title() + "_GLTF_Axis_Conversion", None)
    axis_root.empty_display_type = "PLAIN_AXES"
    axis_root.location = (0.0, 0.0, 0.0)
    axis_root.rotation_euler = (math.pi / 2.0, 0.0, 0.0)
    bpy.context.collection.objects.link(axis_root)
    for obj in list(bpy.context.scene.objects):
        if obj is axis_root:
            continue
        obj.parent = axis_root
        obj.matrix_parent_inverse = __import__("mathutils").Matrix.Identity(4)
    bpy.context.view_layer.update()
    bpy.ops.object.select_all(action="SELECT")
    bpy.context.view_layer.objects.active = axis_root
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(OUT, name + ".glb"),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_image_format="AUTO",
    )
    print("ENVIRONMENT_EXPORTED=" + name)

def street():
    concrete=mat("Street_Concrete",(0.24,0.28,0.32),rough=0.9)
    brick=mat("Warm_Brick",(0.34,0.19,0.14),rough=0.88)
    glass=mat("Blue_Tinted_Glass",(0.025,0.18,0.25),metallic=0.35,rough=0.2)
    metal=mat("Street_Metal",(0.12,0.15,0.18),metallic=0.8,rough=0.3)
    neon=mat("Amber_Neon",(1.0,0.31,0.045),emission=2.2)
    for i,x in enumerate(range(-20,31,10)):
        cube("Shop_Building_%02d"%i,(x,2.1,-5.2),(8.2,4.2,1.8),brick,0.14)
        cube("Storefront_Base_%02d"%i,(x,0.95,-4.18),(7.7,1.9,0.12),metal,0.04)
        for row in range(2):
            for col in range(4):
                wx=x-3.0+col*2.0
                cube("Shop_Glass_%02d_%d_%d"%(i,row,col),(wx,1.25+row*1.35,-4.08),(1.35,0.92,0.07),glass,0.035)
                cube("Window_Frame_%02d_%d_%d"%(i,row,col),(wx,1.25+row*1.35,-4.13),(1.48,1.05,0.045),metal,0.025)
        cube("Shop_Sign_%02d"%i,(x,3.55,-4.12),(4.1,0.55,0.12),neon,0.06)
        for dx in (-3.7,3.7):
            cylinder("Street_Lamp_Pole",(x+dx,2.6,-2.8),0.075,5.2,metal)
            cube("Street_Lamp_Head",(x+dx,5.2,-2.8),(0.85,0.16,0.38),neon,0.05)
    for i in range(22):
        cube("Road_Dash_%02d"%i,(-22+i*2.45,0.025,0.0),(1.25,0.04,0.18),neon,0.015)
    for i in range(9):
        cylinder("Road_Bollard_%02d"%i,(-20+i*6.2,0.55,4.7),0.13,1.1,metal)

def factory():
    concrete=mat("Factory_Concrete",(0.19,0.22,0.23),metallic=0.12,rough=0.86)
    steel=mat("Brushed_Steel",(0.43,0.49,0.51),metallic=0.82,rough=0.28)
    rust=mat("Oxidized_Orange",(0.58,0.20,0.075),metallic=0.55,rough=0.58)
    hazard=mat("Hazard_Yellow",(0.96,0.56,0.045),metallic=0.25,rough=0.4)
    dark=mat("Industrial_Dark",(0.055,0.075,0.085),metallic=0.68,rough=0.42)
    for i,x in enumerate(range(-20,31,10)):
        cube("Factory_Hall_%02d"%i,(x,2.5,-5.4),(9.0,5.0,2.2),concrete,0.12)
        for j in range(5):
            cube("Factory_Window_%02d_%d"%(i,j),(x-3.4+j*1.7,3.45,-4.25),(1.1,0.82,0.08),steel,0.035)
        for z in (-3.7,-3.0):
            cylinder("Overhead_Pipe_%02d"%i,(x,4.2,z),0.17,8.5,steel,(0,math.pi/2,0))
        for dx in (-3.2,3.2):
            cylinder("Pressure_Vessel_%02d"%i,(x+dx,1.7,-3.6),0.78,3.4,rust)
            cylinder("Vessel_Rim_%02d"%i,(x+dx,3.42,-3.6),0.83,0.12,steel)
            for k in range(3):
                cube("Tank_Leg_%02d_%d"%(i,k),(x+dx+(-0.45+k*0.45),0.45,-3.6),(0.12,0.9,0.14),dark,0.025)
        cube("Hazard_Beam_%02d"%i,(x,0.75,-4.0),(8.6,0.2,0.16),hazard,0.025)
    for i in range(30):
        cube("Floor_Safety_Mark_%02d"%i,(-22+i*1.6,0.035,4.55),(0.75,0.04,0.45),hazard if i%2==0 else dark,0.01)

def railway():
    steel=mat("Rail_Steel",(0.42,0.49,0.54),metallic=0.9,rough=0.25)
    wagon=mat("Freight_Paint",(0.12,0.26,0.29),metallic=0.48,rough=0.48)
    dark=mat("Wheel_Charcoal",(0.045,0.055,0.065),metallic=0.8,rough=0.34)
    yellow=mat("Signal_Amber",(1.0,0.52,0.025),emission=1.5)
    red=mat("Signal_Red",(0.8,0.035,0.025),emission=1.3)
    wood=mat("Sleeper_Wood",(0.19,0.12,0.075),rough=0.9)
    for i,x in enumerate(range(-20,31,10)):
        cube("Freight_Wagon_%02d"%i,(x,2.0,-5.2),(9.0,3.4,2.0),wagon,0.16)
        cube("Wagon_Underframe_%02d"%i,(x,0.55,-4.1),(8.4,0.28,1.45),dark,0.05)
        for dx in (-3.0,-1.9,1.9,3.0):
            cylinder("Freight_Wheel_%02d_%s"%(i,str(dx)),(x+dx,0.48,-3.95),0.48,0.2,dark,(math.pi/2,0,0),32)
        for j in range(5):
            cube("Wagon_Rib_%02d_%d"%(i,j),(x-3.3+j*1.65,2.0,-4.12),(0.12,2.9,0.09),steel,0.025)
        cube("Wagon_Number_Plate_%02d"%i,(x+2.6,2.8,-4.08),(1.15,0.42,0.09),yellow,0.025)
    for z in (-0.9,-1.75):
        cube("Continuous_Rail",(5.0,0.14,z),(58.0,0.18,0.22),steel,0.035)
    for i in range(28):
        cube("Rail_Sleeper_%02d"%i,(-22+i*2.05,0.02,-1.3),(0.42,0.12,3.2),wood,0.025)
    for i,x in enumerate(range(-18,29,12)):
        cylinder("Rail_Signal_Pole_%02d"%i,(x,2.0,-2.9),0.095,4.0,dark)
        cube("Rail_Signal_Housing_%02d"%i,(x,3.8,-2.9),(0.68,1.05,0.38),dark,0.09)
        cylinder("Signal_Red_Lens_%02d"%i,(x,4.05,-2.68),0.19,0.08,red,(math.pi/2,0,0))
        cylinder("Signal_Amber_Lens_%02d"%i,(x,3.55,-2.68),0.19,0.08,yellow,(math.pi/2,0,0))

for biome, builder in (("street",street),("factory",factory),("railway",railway)):
    clear_scene()
    builder()
    export_biome(biome)
