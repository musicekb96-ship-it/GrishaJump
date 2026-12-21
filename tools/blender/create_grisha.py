import bpy
import bmesh
import math
import os
import numpy as np
from mathutils import Vector, Matrix

# GRISHAJUMP hero asset generator.
# Run: blender --background --python tools/blender/create_grisha.py
# Produces a rigged, textured GLB with named animation clips.

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "godot", "assets", "characters", "grisha.glb")
PREVIEW_OUT = os.path.join(ROOT, "godot", "assets", "characters", "grisha_preview.png")
TEX_DIR = os.path.join(ROOT, "godot", "assets", "characters", "textures")
os.makedirs(os.path.dirname(OUT), exist_ok=True)
os.makedirs(TEX_DIR, exist_ok=True)

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
for datablocks in (bpy.data.materials, bpy.data.meshes, bpy.data.curves, bpy.data.armatures, bpy.data.actions, bpy.data.images):
    for block in list(datablocks):
        if block.users == 0:
            datablocks.remove(block)

def clamp(v, lo=0.0, hi=1.0):
    return max(lo, min(hi, v))

def texture_image(name, base, mode, seed):
    # 1K material maps keep face and clothing details crisp on modern Android displays.
    # NumPy vectorization avoids the cost of nested Python pixel loops at this resolution.
    size = 1024
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    n = np.sin((x + seed * 13) * 0.17) * np.sin((y + seed * 7) * 0.13)
    n += 0.35 * np.sin((x + y + seed * 3) * 0.31)
    if mode == "base":
        factor = 0.965 + n * 0.018
        rgb = np.clip(np.asarray(base, dtype=np.float32)[None, None, :] * factor[:, :, None], 0.0, 1.0)
    elif mode == "rough":
        value = np.clip(float(base[0]) + n * 0.035, 0.0, 1.0)
        rgb = np.repeat(value[:, :, None], 3, axis=2)
    else:
        rgb = np.stack((np.clip(0.5 + n * 0.025, 0.0, 1.0), np.clip(0.5 - n * 0.018, 0.0, 1.0), np.ones_like(n)), axis=2)
    rgba = np.concatenate((rgb, np.ones((size, size, 1), dtype=np.float32)), axis=2)
    image = bpy.data.images.new(name, width=size, height=size, alpha=False)
    image.pixels.foreach_set(rgba.astype(np.float32, copy=False).ravel())
    image.filepath_raw = os.path.join(TEX_DIR, name + ".png")
    image.file_format = "PNG"
    image.save()
    image.pack()
    return image

def pbr_material(name, color, roughness, metallic=0.0, seed=1):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color, 1.0)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = metallic
    base_img = texture_image(name + "_BaseColor", color, "base", seed)
    rough_img = texture_image(name + "_Roughness", [roughness] * 3, "rough", seed + 2)
    normal_img = texture_image(name + "_Normal", [0.5, 0.5, 1.0], "normal", seed + 4)
    base_node = nodes.new("ShaderNodeTexImage")
    base_node.image = base_img
    base_node.label = "Baked Base Color"
    links.new(base_node.outputs["Color"], bsdf.inputs["Base Color"])
    rough_node = nodes.new("ShaderNodeTexImage")
    rough_node.image = rough_img
    rough_node.image.colorspace_settings.name = "Non-Color"
    rough_node.label = "Roughness Map"
    links.new(rough_node.outputs["Color"], bsdf.inputs["Roughness"])
    normal_node = nodes.new("ShaderNodeTexImage")
    normal_node.image = normal_img
    normal_node.image.colorspace_settings.name = "Non-Color"
    normal_node.label = "Normal Map"
    normal_map = nodes.new("ShaderNodeNormalMap")
    links.new(normal_node.outputs["Color"], normal_map.inputs["Color"])
    links.new(normal_map.outputs["Normal"], bsdf.inputs["Normal"])
    return mat

def simple_material(name, color, roughness=0.55, metallic=0.0, emission=0.0):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color, 1.0)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*color, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission
    return mat

skin = pbr_material("PBR_Skin", (0.72, 0.43, 0.29), 0.58, 0.0, 1)
jacket = pbr_material("PBR_Jacket_Teal", (0.035, 0.22, 0.30), 0.76, 0.0, 2)
pants = pbr_material("PBR_Pants_Charcoal", (0.075, 0.09, 0.12), 0.84, 0.0, 3)
shoes = pbr_material("PBR_Sneaker_Leather", (0.83, 0.86, 0.84), 0.42, 0.04, 4)
cap_mat = pbr_material("PBR_Cap_Orange", (0.92, 0.22, 0.045), 0.62, 0.0, 5)
rubber = pbr_material("PBR_Rubber", (0.035, 0.045, 0.055), 0.9, 0.0, 6)
metal = pbr_material("PBR_Machined_Metal", (0.28, 0.34, 0.39), 0.31, 0.78, 7)
trim = pbr_material("PBR_Accent_Gold", (1.0, 0.58, 0.09), 0.42, 0.35, 8)
hair = pbr_material("PBR_Hair", (0.075, 0.045, 0.03), 0.88, 0.0, 9)
white = simple_material("Eye_White", (0.96, 0.93, 0.84), 0.25)
iris = simple_material("Iris_Deep_Brown", (0.10, 0.045, 0.02), 0.24)
black = simple_material("Pupil", (0.012, 0.009, 0.008), 0.18)
mouth_mat = simple_material("Face_Detail", (0.22, 0.055, 0.045), 0.65)

# Create a compact humanoid skeleton first; mesh islands receive stable rigid weights.
arm_data = bpy.data.armatures.new("Grisha_Rig")
arm = bpy.data.objects.new("Grisha_Rig", arm_data)
bpy.context.collection.objects.link(arm)
bpy.context.view_layer.objects.active = arm
arm.select_set(True)
bpy.ops.object.mode_set(mode="EDIT")
edit = arm_data.edit_bones

def add_bone(name, head, tail, parent=None):
    bone = edit.new(name)
    bone.head = head
    bone.tail = tail
    if parent:
        bone.parent = edit.get(parent)
        bone.use_connect = False
    return bone

add_bone("root", (0, 0.05, 0), (0, 1.0, 0))
add_bone("spine", (0, 1.0, 0), (0, 2.34, 0), "root")
add_bone("neck", (0, 2.34, 0), (0.02, 2.58, 0), "spine")
add_bone("head", (0.02, 2.58, 0), (0.08, 3.25, 0), "neck")
for side, sign in (("L", -1.0), ("R", 1.0)):
    add_bone("upper_arm." + side, (0, 2.18, sign * 0.32), (0.07, 1.72, sign * 0.49), "spine")
    add_bone("forearm." + side, (0.07, 1.72, sign * 0.49), (0.17, 1.29, sign * 0.53), "upper_arm." + side)
    add_bone("hand." + side, (0.17, 1.29, sign * 0.53), (0.24, 1.10, sign * 0.53), "forearm." + side)
    add_bone("thigh." + side, (0, 1.23, sign * 0.17), (0.02, 0.66, sign * 0.18), "root")
    add_bone("shin." + side, (0.02, 0.66, sign * 0.18), (0.10, 0.18, sign * 0.18), "thigh." + side)
    add_bone("foot." + side, (0.10, 0.18, sign * 0.18), (0.43, 0.11, sign * 0.18), "shin." + side)
bpy.ops.object.mode_set(mode="OBJECT")
arm.show_in_front = True

def mesh_object(name, vertices, faces, uv_values, material, bone_name):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    uv_layer = mesh.uv_layers.new(name="UVMap")
    for poly in mesh.polygons:
        for loop_index in poly.loop_indices:
            vertex_index = mesh.loops[loop_index].vertex_index
            uv_layer.data[loop_index].uv = uv_values[vertex_index]
            poly.use_smooth = True
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(material)
    group = obj.vertex_groups.new(name=bone_name)
    group.add(list(range(len(vertices))), 1.0, "REPLACE")
    modifier = obj.modifiers.new("Deform_" + bone_name, "ARMATURE")
    modifier.object = arm
    obj.parent = arm
    return obj

def ellipsoid(name, center, scale, material, bone_name, segments=32, rings=20):
    vertices, faces, uvs = [], [], []
    for j in range(rings + 1):
        phi = math.pi * j / rings
        for i in range(segments):
            theta = 2.0 * math.pi * i / segments
            x = math.sin(phi) * math.cos(theta)
            z = math.sin(phi) * math.sin(theta)
            y = math.cos(phi)
            vertices.append((center[0] + x * scale[0], center[1] + y * scale[1], center[2] + z * scale[2]))
            uvs.append((i / segments, 1.0 - j / rings))
    for j in range(rings):
        for i in range(segments):
            a = j * segments + i
            b = j * segments + (i + 1) % segments
            c = (j + 1) * segments + (i + 1) % segments
            d = (j + 1) * segments + i
            faces.append((a, b, c, d))
    return mesh_object(name, vertices, faces, uvs, material, bone_name)

def loft(name, ring_data, material, bone_name, segments=32):
    # ring_data entries: (height, radius_x, radius_z, center_x, center_z)
    vertices, faces, uvs = [], [], []
    for row, (y, rx, rz, cx, cz) in enumerate(ring_data):
        for i in range(segments):
            theta = 2.0 * math.pi * i / segments
            vertices.append((cx + math.cos(theta) * rx, y, cz + math.sin(theta) * rz))
            uvs.append((i / segments, row / max(1, len(ring_data) - 1)))
    for row in range(len(ring_data) - 1):
        for i in range(segments):
            a = row * segments + i
            b = row * segments + (i + 1) % segments
            c = (row + 1) * segments + (i + 1) % segments
            d = (row + 1) * segments + i
            faces.append((a, b, c, d))
    return mesh_object(name, vertices, faces, uvs, material, bone_name)

def tapered_limb(name, start, end, radius_start, radius_end, material, bone_name, segments=20, rings=8):
    a, b = Vector(start), Vector(end)
    axis = (b - a).normalized()
    reference = Vector((0, 0, 1))
    if abs(axis.dot(reference)) > 0.92:
        reference = Vector((1, 0, 0))
    u = axis.cross(reference).normalized()
    v = axis.cross(u).normalized()
    vertices, faces, uvs = [], [], []
    for row in range(rings + 1):
        t = row / rings
        radius = radius_start * (1.0 - t) + radius_end * t
        center = a.lerp(b, t)
        for i in range(segments):
            angle = 2.0 * math.pi * i / segments
            point = center + u * (math.cos(angle) * radius) + v * (math.sin(angle) * radius * 0.86)
            vertices.append(tuple(point))
            uvs.append((i / segments, t))
    for row in range(rings):
        for i in range(segments):
            a_i = row * segments + i
            b_i = row * segments + (i + 1) % segments
            c_i = (row + 1) * segments + (i + 1) % segments
            d_i = (row + 1) * segments + i
            faces.append((a_i, b_i, c_i, d_i))
    return mesh_object(name, vertices, faces, uvs, material, bone_name)

def curve_object(name, points, material, bevel=0.012, bone_parent=True):
    curve = bpy.data.curves.new(name + "_Curve", "CURVE")
    curve.dimensions = "3D"
    curve.resolution_u = 16
    curve.bevel_depth = bevel
    curve.bevel_resolution = 4
    spline = curve.splines.new("BEZIER")
    spline.bezier_points.add(len(points) - 1)
    for point, co in zip(spline.bezier_points, points):
        point.co = co
        point.handle_left_type = "AUTO"
        point.handle_right_type = "AUTO"
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(material)
    if bone_parent:
        obj.parent = arm
    return obj

def text_object(name, body, location, rotation, size, material):
    font = bpy.data.curves.new(name + "_Font", "FONT")
    font.body = body
    font.size = size
    cyrillic_font_path = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
    if os.path.exists(cyrillic_font_path):
        font.font = bpy.data.fonts.load(cyrillic_font_path)
    font.extrude = 0.002
    font.bevel_depth = 0.0008
    font.align_x = "CENTER"
    font.align_y = "CENTER"
    obj = bpy.data.objects.new(name, font)
    bpy.context.collection.objects.link(obj)
    obj.location = location
    obj.rotation_euler = rotation
    obj.data.materials.append(material)
    obj.parent = arm
    return obj

# Torso, neck and head: smooth custom lofts and high-resolution organic surfaces.
loft("Jacket_Torso", [
    (1.18, 0.19, 0.29, 0.00, 0.0),
    (1.28, 0.23, 0.35, 0.00, 0.0),
    (1.48, 0.25, 0.38, 0.00, 0.0),
    (1.92, 0.27, 0.39, 0.00, 0.0),
    (2.18, 0.25, 0.37, 0.00, 0.0),
    (2.34, 0.20, 0.31, 0.00, 0.0),
], jacket, "spine")
ellipsoid("Shirt_Collar", (0.02, 2.32, 0), (0.19, 0.09, 0.28), trim, "spine")
tapered_limb("Neck", (0.02, 2.30, 0), (0.04, 2.65, 0), 0.15, 0.13, skin, "neck")
ellipsoid("Head", (0.055, 2.83, 0), (0.34, 0.43, 0.315), skin, "head", 48, 32)
ellipsoid("Hair_Back", (-0.12, 2.91, 0), (0.22, 0.36, 0.30), hair, "head")
for sign, side in ((-1, "L"), (1, "R")):
    ellipsoid("Ear_" + side, (0.02, 2.82, sign * 0.302), (0.10, 0.13, 0.075), skin, "head")
    ellipsoid("EyeWhite_" + side, (0.105, 2.91, sign * 0.305), (0.060, 0.066, 0.035), white, "head", 24, 16)
    ellipsoid("Iris_" + side, (0.105, 2.91, sign * 0.335), (0.034, 0.039, 0.018), iris, "head", 20, 12)
    ellipsoid("Pupil_" + side, (0.105, 2.91, sign * 0.349), (0.020, 0.024, 0.010), black, "head", 16, 10)
    curve_object("Eyebrow_" + side, [(0.015, 3.005, sign * 0.315), (0.105, 3.035, sign * 0.34), (0.195, 3.01, sign * 0.315)], hair, 0.018)
ellipsoid("Nose", (0.386, 2.78, 0), (0.075, 0.085, 0.07), skin, "head", 24, 16)
curve_object("Smile", [(0.015, 2.675, 0.305), (0.105, 2.645, 0.333), (0.195, 2.675, 0.305)], mouth_mat, 0.012)

# Signature cap, curved visor and readable Cyrillic mark.
ellipsoid("Cap_Crown", (0.015, 3.205, 0), (0.385, 0.205, 0.35), cap_mat, "head", 40, 24)
ellipsoid("Cap_Visor", (0.30, 3.145, 0), (0.34, 0.052, 0.34), cap_mat, "head", 40, 16)
curve_object("Cap_Seam", [(0.29, 3.22, -0.22), (0.34, 3.22, 0), (0.29, 3.22, 0.22)], trim, 0.009)
text_object("Cap_PTT_Logo", "ПТТ", (0.02, 3.205, 0.352), (0, 0, 0), 0.115, white)

# Pants and articulated legs.
loft("Shorts_Waist", [
    (0.98, 0.19, 0.30, 0, 0),
    (1.12, 0.20, 0.31, 0, 0),
    (1.28, 0.18, 0.29, 0, 0),
], pants, "root")
for sign, side in ((-1, "L"), (1, "R")):
    z = sign * 0.18
    tapered_limb("Trouser_Thigh_" + side, (0.0, 1.12, z), (0.02, 0.64, z), 0.17, 0.135, pants, "thigh." + side)
    tapered_limb("Trouser_Shin_" + side, (0.02, 0.67, z), (0.10, 0.19, z), 0.13, 0.095, pants, "shin." + side)
    ellipsoid("Knee_Panel_" + side, (0.13, 0.66, z + sign * 0.012), (0.045, 0.13, 0.115), rubber, "shin." + side)
    ellipsoid("Sneaker_Sole_" + side, (0.23, 0.095, z), (0.39, 0.075, 0.18), rubber, "foot." + side)
    ellipsoid("Sneaker_Upper_" + side, (0.22, 0.19, z), (0.34, 0.14, 0.17), shoes, "foot." + side)
    ellipsoid("Sneaker_Toe_" + side, (0.43, 0.19, z), (0.16, 0.12, 0.17), shoes, "foot." + side)
    curve_object("Shoe_Stripe_" + side, [(0.12, 0.27, z + sign * 0.13), (0.25, 0.29, z + sign * 0.15), (0.35, 0.25, z + sign * 0.14)], trim, 0.018)
    curve_object("Shoe_Laces_" + side, [(0.19, 0.29, z - 0.04), (0.25, 0.31, z), (0.31, 0.29, z + 0.04)], rubber, 0.012)

# Sleeves, forearms and hands, posed with a slight runner's bend.
for sign, side in ((-1, "L"), (1, "R")):
    shoulder = (0.0, 2.17, sign * 0.32)
    elbow = (0.09, 1.72, sign * 0.49)
    wrist = (0.19, 1.30, sign * 0.53)
    tapered_limb("Jacket_Sleeve_Upper_" + side, shoulder, elbow, 0.17, 0.135, jacket, "upper_arm." + side)
    tapered_limb("Jacket_Sleeve_Forearm_" + side, elbow, wrist, 0.135, 0.095, jacket, "forearm." + side)
    ellipsoid("Cuff_" + side, wrist, (0.105, 0.07, 0.11), trim, "forearm." + side)
    ellipsoid("Hand_" + side, (0.22, 1.17, sign * 0.53), (0.105, 0.13, 0.09), skin, "hand." + side)
    curve_object("Sleeve_Seam_" + side, [(0.02, 2.04, sign * 0.40), (0.06, 1.94, sign * 0.43), (0.10, 1.84, sign * 0.46)], trim, 0.009)

# Front-facing jacket detailing, zipper, pockets and drawstrings.
curve_object("Jacket_Zipper", [(0.252, 1.38, 0), (0.279, 1.78, 0), (0.258, 2.20, 0)], metal, 0.014)
for sign, side in ((-1, "L"), (1, "R")):
    curve_object("Pocket_Outline_" + side, [(0.247, 1.60, sign * 0.10), (0.265, 1.48, sign * 0.12), (0.245, 1.47, sign * 0.24)], trim, 0.012)
    curve_object("Hoodie_Drawstring_" + side, [(0.275, 2.19, sign * 0.075), (0.29, 2.02, sign * 0.08), (0.28, 1.91, sign * 0.08)], white, 0.009)
text_object("Chest_Mark", "G", (0.0, 1.91, 0.395), (0, 0, 0), 0.14, trim)

# Compact twin-cylinder jetpack mounted on the back.
ellipsoid("Jetpack_Core", (-0.28, 1.82, 0), (0.18, 0.42, 0.28), metal, "spine")
for sign, side in ((-1, "L"), (1, "R")):
    ellipsoid("Jetpack_Tank_" + side, (-0.34, 1.82, sign * 0.19), (0.17, 0.34, 0.105), metal, "spine")
    ellipsoid("Jetpack_Nozzle_" + side, (-0.48, 1.55, sign * 0.19), (0.13, 0.12, 0.105), rubber, "spine")
    ellipsoid("Jetpack_Rim_" + side, (-0.51, 1.50, sign * 0.19), (0.08, 0.035, 0.085), trim, "spine")
curve_object("Jetpack_Harness", [(-0.15, 2.12, -0.24), (-0.12, 1.85, -0.30), (-0.12, 1.55, -0.23)], rubber, 0.035)

# Lighting and camera are not exported as runtime requirements; they are for review in Blender.
scene = bpy.context.scene
scene.render.resolution_x = 1024
scene.render.resolution_y = 1024
scene.render.resolution_percentage = 100
scene.world.color = (0.055, 0.07, 0.09)

# Create separate named actions and store each as its own NLA strip for glTF export.
arm.animation_data_create()
arm.animation_data.action = None

def add_action(name, frame_end, keyframes):
    action = bpy.data.actions.new(name)
    arm.animation_data.action = action
    for frame, poses in keyframes:
        scene.frame_set(frame)
        for pose_bone in arm.pose.bones:
            pose_bone.rotation_mode = "XYZ"
            pose_bone.rotation_euler = (0.0, 0.0, 0.0)
        for bone_name, rotation in poses.items():
            pose_bone = arm.pose.bones.get(bone_name)
            if pose_bone:
                pose_bone.rotation_mode = "XYZ"
                pose_bone.rotation_euler = rotation
                pose_bone.keyframe_insert(data_path="rotation_euler", frame=frame, group=bone_name)
    track = arm.animation_data.nla_tracks.new()
    track.name = name
    strip = track.strips.new(name, 1, action)
    strip.action_frame_start = 1
    strip.action_frame_end = frame_end
    strip.blend_type = "REPLACE"
    arm.animation_data.action = None

zero = (0.0, 0.0, 0.0)
add_action("Idle", 48, [
    (1, {"spine": zero, "head": zero}),
    (24, {"spine": (0.0, 0.018, 0.0), "head": (0.0, -0.025, 0.0)}),
    (48, {"spine": zero, "head": zero}),
])
# Upright locomotion: explicitly key the torso chain and root at every phase.
add_action("Run", 24, [
    (1, {"root": zero, "spine": zero, "neck": zero, "head": zero,
         "upper_arm.L": (0.22, 0.0, -0.18), "upper_arm.R": (-0.22, 0.0, 0.18),
         "forearm.L": (-0.28, 0.0, 0.0), "forearm.R": (-0.28, 0.0, 0.0),
         "thigh.L": (-0.38, 0.0, 0.0), "thigh.R": (0.38, 0.0, 0.0),
         "shin.L": (0.12, 0.0, 0.0), "shin.R": (-0.12, 0.0, 0.0)}),
    (7, {"root": zero, "spine": zero, "neck": zero, "head": zero,
         "upper_arm.L": (0.0, 0.0, 0.0), "upper_arm.R": (0.0, 0.0, 0.0),
         "forearm.L": (-0.38, 0.0, 0.0), "forearm.R": (-0.38, 0.0, 0.0),
         "thigh.L": (0.0, 0.0, 0.0), "thigh.R": (0.0, 0.0, 0.0),
         "shin.L": (0.42, 0.0, 0.0), "shin.R": (0.42, 0.0, 0.0)}),
    (13, {"root": zero, "spine": zero, "neck": zero, "head": zero,
          "upper_arm.L": (-0.22, 0.0, 0.18), "upper_arm.R": (0.22, 0.0, -0.18),
          "forearm.L": (-0.28, 0.0, 0.0), "forearm.R": (-0.28, 0.0, 0.0),
          "thigh.L": (0.38, 0.0, 0.0), "thigh.R": (-0.38, 0.0, 0.0),
          "shin.L": (-0.12, 0.0, 0.0), "shin.R": (0.12, 0.0, 0.0)}),
    (19, {"root": zero, "spine": zero, "neck": zero, "head": zero,
          "upper_arm.L": (0.0, 0.0, 0.0), "upper_arm.R": (0.0, 0.0, 0.0),
          "forearm.L": (-0.38, 0.0, 0.0), "forearm.R": (-0.38, 0.0, 0.0),
          "thigh.L": (0.0, 0.0, 0.0), "thigh.R": (0.0, 0.0, 0.0),
          "shin.L": (0.42, 0.0, 0.0), "shin.R": (0.42, 0.0, 0.0)}),
    (24, {"root": zero, "spine": zero, "neck": zero, "head": zero,
          "upper_arm.L": (0.22, 0.0, -0.18), "upper_arm.R": (-0.22, 0.0, 0.18),
          "forearm.L": (-0.28, 0.0, 0.0), "forearm.R": (-0.28, 0.0, 0.0),
          "thigh.L": (-0.38, 0.0, 0.0), "thigh.R": (0.38, 0.0, 0.0),
          "shin.L": (0.12, 0.0, 0.0), "shin.R": (-0.12, 0.0, 0.0)}),
])
add_action("Jump", 16, [
    (1, {"spine": (-0.10, 0.0, 0.0), "upper_arm.L": (-0.45, 0.0, 0.0), "upper_arm.R": (-0.45, 0.0, 0.0), "thigh.L": (0.12, 0.0, 0.0), "thigh.R": (-0.12, 0.0, 0.0)}),
    (8, {"spine": (-0.18, 0.0, 0.0), "upper_arm.L": (-0.9, 0.0, 0.0), "upper_arm.R": (-0.9, 0.0, 0.0)}),
    (16, {"spine": (-0.10, 0.0, 0.0), "upper_arm.L": (-0.45, 0.0, 0.0), "upper_arm.R": (-0.45, 0.0, 0.0)}),
])
add_action("Fall", 12, [
    (1, {"spine": (0.12, 0.0, 0.0), "upper_arm.L": (0.25, 0.0, 0.0), "upper_arm.R": (0.25, 0.0, 0.0)}),
    (12, {"spine": (0.20, 0.0, 0.0), "upper_arm.L": (0.48, 0.0, 0.0), "upper_arm.R": (0.48, 0.0, 0.0)}),
])
add_action("Landing", 12, [
    (1, {"spine": (0.18, 0.0, 0.0), "thigh.L": (0.25, 0.0, 0.0), "thigh.R": (0.25, 0.0, 0.0)}),
    (6, {"spine": (-0.10, 0.0, 0.0), "thigh.L": (-0.12, 0.0, 0.0), "thigh.R": (-0.12, 0.0, 0.0)}),
    (12, {"spine": zero, "thigh.L": zero, "thigh.R": zero}),
])
add_action("Slide", 20, [
    (1, {"root": zero, "spine": (0.28, 0.0, 0.0), "neck": (-0.08, 0.0, 0.0), "head": (-0.08, 0.0, 0.0),
         "upper_arm.L": (0.62, 0.0, -0.22), "upper_arm.R": (0.62, 0.0, 0.22),
         "forearm.L": (-0.82, 0.0, 0.0), "forearm.R": (-0.82, 0.0, 0.0),
         "thigh.L": (-0.82, 0.0, 0.0), "thigh.R": (-0.82, 0.0, 0.0),
         "shin.L": (1.18, 0.0, 0.0), "shin.R": (1.18, 0.0, 0.0)}),
    (8, {"root": zero, "spine": (0.34, 0.0, 0.0), "neck": (-0.10, 0.0, 0.0), "head": (-0.10, 0.0, 0.0),
         "upper_arm.L": (0.72, 0.0, -0.24), "upper_arm.R": (0.72, 0.0, 0.24),
         "forearm.L": (-0.92, 0.0, 0.0), "forearm.R": (-0.92, 0.0, 0.0),
         "thigh.L": (-0.90, 0.0, 0.0), "thigh.R": (-0.90, 0.0, 0.0),
         "shin.L": (1.28, 0.0, 0.0), "shin.R": (1.28, 0.0, 0.0)}),
    (14, {"root": zero, "spine": (0.28, 0.0, 0.0), "neck": (-0.08, 0.0, 0.0), "head": (-0.08, 0.0, 0.0),
          "upper_arm.L": (0.62, 0.0, -0.22), "upper_arm.R": (0.62, 0.0, 0.22),
          "forearm.L": (-0.82, 0.0, 0.0), "forearm.R": (-0.82, 0.0, 0.0),
          "thigh.L": (-0.82, 0.0, 0.0), "thigh.R": (-0.82, 0.0, 0.0),
          "shin.L": (1.18, 0.0, 0.0), "shin.R": (1.18, 0.0, 0.0)}),
    (20, {"root": zero, "spine": (0.28, 0.0, 0.0), "neck": (-0.08, 0.0, 0.0), "head": (-0.08, 0.0, 0.0),
          "upper_arm.L": (0.62, 0.0, -0.22), "upper_arm.R": (0.62, 0.0, 0.22),
          "forearm.L": (-0.82, 0.0, 0.0), "forearm.R": (-0.82, 0.0, 0.0),
          "thigh.L": (-0.82, 0.0, 0.0), "thigh.R": (-0.82, 0.0, 0.0),
          "shin.L": (1.18, 0.0, 0.0), "shin.R": (1.18, 0.0, 0.0)}),
])
add_action("JetpackStart", 12, [
    (1, {"upper_arm.L": (-0.25, 0.0, 0.0), "upper_arm.R": (-0.25, 0.0, 0.0)}),
    (12, {"upper_arm.L": (-0.85, 0.0, 0.0), "upper_arm.R": (-0.85, 0.0, 0.0), "spine": (-0.08, 0.0, 0.0)}),
])
add_action("JetpackFly", 24, [
    (1, {"upper_arm.L": (-0.72, 0.0, -0.12), "upper_arm.R": (-0.72, 0.0, 0.12), "thigh.L": (0.22, 0.0, 0.0), "thigh.R": (0.22, 0.0, 0.0)}),
    (24, {"upper_arm.L": (-0.72, 0.0, -0.12), "upper_arm.R": (-0.72, 0.0, 0.12), "thigh.L": (0.22, 0.0, 0.0), "thigh.R": (0.22, 0.0, 0.0)}),
])
add_action("JetpackEnd", 12, [
    (1, {"upper_arm.L": (-0.75, 0.0, 0.0), "upper_arm.R": (-0.75, 0.0, 0.0)}),
    (12, {"upper_arm.L": zero, "upper_arm.R": zero, "spine": zero}),
])
add_action("SuperJump", 14, [
    (1, {"spine": (-0.18, 0.0, 0.0), "upper_arm.L": (-0.5, 0.0, 0.0), "upper_arm.R": (-0.5, 0.0, 0.0)}),
    (7, {"spine": (-0.24, 0.0, 0.0), "upper_arm.L": (-1.05, 0.0, 0.0), "upper_arm.R": (-1.05, 0.0, 0.0)}),
    (14, {"spine": (-0.08, 0.0, 0.0), "upper_arm.L": (-0.65, 0.0, 0.0), "upper_arm.R": (-0.65, 0.0, 0.0)}),
])
add_action("Dance", 48, [
    (1, {"upper_arm.L": (-1.0, 0.0, -0.2), "upper_arm.R": (0.65, 0.0, 0.35), "spine": (-0.05, 0.0, 0.0)}),
    (12, {"upper_arm.L": (-0.55, 0.0, -0.5), "upper_arm.R": (-0.55, 0.0, 0.5), "spine": (0.08, 0.0, 0.0), "head": (0.0, 0.12, 0.0)}),
    (24, {"upper_arm.L": (0.65, 0.0, -0.35), "upper_arm.R": (-1.0, 0.0, 0.2), "spine": (-0.05, 0.0, 0.0), "head": (0.0, -0.12, 0.0)}),
    (36, {"upper_arm.L": (-0.55, 0.0, -0.5), "upper_arm.R": (-0.55, 0.0, 0.5), "spine": (0.08, 0.0, 0.0)}),
    (48, {"upper_arm.L": (-1.0, 0.0, -0.2), "upper_arm.R": (0.65, 0.0, 0.35), "spine": (-0.05, 0.0, 0.0)}),
])
add_action("Death", 24, [
    (1, {"spine": zero, "upper_arm.L": zero, "upper_arm.R": zero}),
    (12, {"spine": (0.65, 0.0, 0.0), "upper_arm.L": (0.7, 0.0, -0.4), "upper_arm.R": (0.7, 0.0, 0.4), "head": (0.25, 0.0, 0.0)}),
    (24, {"spine": (1.1, 0.0, 0.0), "upper_arm.L": (1.0, 0.0, -0.6), "upper_arm.R": (1.0, 0.0, 0.6), "head": (0.35, 0.0, 0.0)}),
])

scene.frame_start = 1
scene.frame_end = 48
scene.render.fps = 24
scene.frame_set(1)

# Convert text and bevelled curves to real meshes so glTF contains all cap, face and clothing details.
for source_obj in list(scene.objects):
    if source_obj.type == "CURVE":
        bpy.ops.object.select_all(action="DESELECT")
        source_obj.select_set(True)
        bpy.context.view_layer.objects.active = source_obj
        bpy.ops.object.convert(target="MESH")

# Give converted face/clothing details bone weights as well.
def detail_bone(name):
    upper = name.upper()
    if upper.startswith(("CAP_", "EYE", "IRIS", "PUPIL", "EYEBROW", "NOSE", "EAR_", "HAIR_", "SMILE")):
        return "head"
    if upper.startswith(("SNEAKER_", "SHOE_")):
        return "foot.L" if upper.endswith("_L") else "foot.R"
    if upper.startswith(("SLEEVE_SEAM_",)):
        return "upper_arm.L" if upper.endswith("_L") else "upper_arm.R"
    if upper.startswith(("JACKET_", "POCKET_", "HOODIE_", "CHEST_", "JETPACK_")):
        return "spine"
    return "spine"

for obj in list(scene.objects):
    if obj.type != "MESH":
        continue
    if not any(mod.type == "ARMATURE" for mod in obj.modifiers):
        bone_name = detail_bone(obj.name)
        group = obj.vertex_groups.new(name=bone_name)
        group.add(list(range(len(obj.data.vertices))), 1.0, "REPLACE")
        modifier = obj.modifiers.new("Deform_" + bone_name, "ARMATURE")
        modifier.object = arm
        obj.parent = arm

# Merge mesh islands by material to reduce mobile draw calls while retaining bone groups.
material_groups = {}
for obj in list(scene.objects):
    if obj.type == "MESH":
        material_name = obj.data.materials[0].name if obj.data.materials else "Unassigned"
        material_groups.setdefault(material_name, []).append(obj)

for material_name, objects in material_groups.items():
    if len(objects) < 2:
        continue
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    merged = bpy.context.view_layer.objects.active
    merged.name = "Grisha_" + material_name
    merged.parent = arm
    armature_modifiers = [mod for mod in merged.modifiers if mod.type == "ARMATURE"]
    if armature_modifiers:
        keep = armature_modifiers[0]
        keep.object = arm
        for extra in armature_modifiers[1:]:
            merged.modifiers.remove(extra)
    else:
        modifier = merged.modifiers.new("Grisha_Armature", "ARMATURE")
        modifier.object = arm


# Integrate the user's supplied Grisha body as the anatomical base mesh.
# The reference script is evaluated in an isolated scene so its scene cleanup
# cannot delete the production character assembled above.
reference_path = os.path.join(ROOT, "tools", "blender", "grisha_body_reference.py")
if not os.path.isfile(reference_path):
    raise RuntimeError("User Grisha body reference script is missing: " + reference_path)

production_scene = bpy.context.scene
staging_scene = bpy.data.scenes.new("Grisha_UserBody_Staging")
bpy.context.window.scene = staging_scene
reference_scope = {"__name__": "__main__"}
with open(reference_path, "r", encoding="utf-8") as reference_file:
    exec(compile(reference_file.read(), reference_path, "exec"), reference_scope, reference_scope)

source_body = reference_scope.get("body")
source_rig = reference_scope.get("rig")
if source_body is None or source_rig is None:
    raise RuntimeError("User body script did not expose body and rig objects")

if source_rig.mode != "OBJECT":
    bpy.ops.object.mode_set(mode="OBJECT")

# Rebase the source mesh at world origin, then convert Z-up to the game's Y-up.
bpy.context.scene.cursor.location = (0.0, 0.0, 0.0)
bpy.ops.object.select_all(action="DESELECT")
source_body.select_set(True)
bpy.context.view_layer.objects.active = source_body
bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
source_body.rotation_euler.x = -math.pi / 2.0
source_body.scale = (0.80, 0.80, 0.80)
bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)

# Keep the supplied anatomical mesh, but use the production rig so all game
# animation clips drive one consistent skeleton. The head is supplied by the
# detailed production face/cap assembly; trim the redundant source head.
bm = bmesh.new()
bm.from_mesh(source_body.data)
remove_verts = [v for v in bm.verts if v.co.y > 2.48]
if remove_verts:
    bmesh.ops.delete(bm, geom=remove_verts, context="VERTS")
bm.to_mesh(source_body.data)
bm.free()
source_body.data.update()

# Map the source chest weights onto the production spine bone.
chest_group = source_body.vertex_groups.get("chest")
spine_group = source_body.vertex_groups.get("spine")
if chest_group and spine_group:
    for vertex in source_body.data.vertices:
        for assignment in vertex.groups:
            if assignment.group == chest_group.index and assignment.weight > 0.0:
                try:
                    spine_group.add([vertex.index], assignment.weight, "ADD")
                except RuntimeError:
                    pass
    source_body.vertex_groups.remove(chest_group)

# Transfer the body object into the production scene and discard its temporary rig.
staging_scene.collection.objects.unlink(source_body)
production_scene.collection.objects.link(source_body)
bpy.data.objects.remove(source_rig, do_unlink=True)
bpy.data.scenes.remove(staging_scene)
bpy.context.window.scene = production_scene

source_body.name = "Grisha_User_Anatomical_Base"
source_body.data.name = "Grisha_User_Anatomical_Base_Mesh"
source_body.data.materials.clear()
source_body.data.materials.append(skin)
source_body.parent = arm
source_body.matrix_parent_inverse = arm.matrix_world.inverted()
source_body.location = (0.0, 0.0, 0.0)
source_body.rotation_euler = (0.0, 0.0, 0.0)
source_body.scale = (1.0, 1.0, 1.0)
body_modifier = source_body.modifiers.new("Grisha_Production_Armature", "ARMATURE")
body_modifier.object = arm

print("GRISHA_USER_BODY_INTEGRATED=1")
print("GRISHA_USER_BODY_VERTICES=" + str(len(source_body.data.vertices)))

# Render a neutral review image so the hero silhouette and branding can be checked.
scene.render.engine = "BLENDER_WORKBENCH"
scene.render.resolution_x = 1024
scene.render.resolution_y = 1024
scene.render.resolution_percentage = 100
scene.display.shading.light = "STUDIO"
scene.display.shading.color_type = "MATERIAL"
scene.display.shading.show_shadows = True
scene.display.shading.show_cavity = True
scene.display.shading.cavity_type = "WORLD"
scene.display.shading.background_type = "WORLD"
scene.world.color = (0.025, 0.035, 0.055)
camera_data = bpy.data.cameras.new("Grisha_Review_Camera")
camera = bpy.data.objects.new("Grisha_Review_Camera", camera_data)
bpy.context.collection.objects.link(camera)
camera.location = (5.8, 2.8, 7.0)
camera_target = Vector((0.0, 1.75, 0.0))
camera.rotation_euler = (camera_target - camera.location).to_track_quat("-Z", "Y").to_euler()
camera_data.type = "ORTHO"
camera_data.ortho_scale = 4.25
scene.camera = camera
scene.render.image_settings.file_format = "PNG"
scene.render.filepath = PREVIEW_OUT
bpy.ops.render.render(write_still=True)
bpy.data.objects.remove(camera, do_unlink=True)
scene.camera = None

# IMPORTANT: the authoring rig is deliberately Y-up, while Blender's native scene
# convention is Z-up. The glTF exporter applies Z-up -> glTF Y-up automatically.
# Rotate the complete rig hierarchy to Blender Z-up immediately before export;
# the exporter's conversion then restores the intended upright Y-up model in Godot.
axis_root = bpy.data.objects.new("Grisha_GLTF_Axis_Conversion", None)
axis_root.empty_display_type = "PLAIN_AXES"
axis_root.location = (0.0, 0.0, 0.0)
axis_root.rotation_euler = (math.pi / 2.0, 0.0, 0.0)
bpy.context.collection.objects.link(axis_root)
arm.parent = axis_root
arm.matrix_parent_inverse = Matrix.Identity(4)
bpy.context.view_layer.update()
print("GRISHA_GLTF_AXIS_CONVERSION=Y_UP_TO_Z_UP_BEFORE_GLTF_EXPORT")

# Select the complete character and export embedded PBR textures plus NLA animations.
bpy.ops.object.select_all(action="SELECT")
bpy.context.view_layer.objects.active = arm
bpy.ops.export_scene.gltf(
    filepath=OUT,
    export_format="GLB",
    use_selection=False,
    export_apply=True,
    export_animations=True,
    export_nla_strips=True,
    export_force_sampling=True,
    export_yup=True,
    export_image_format="AUTO",
)
print("GRISHA_ASSET_EXPORTED=" + OUT)
print("GRISHA_MESH_OBJECTS=" + str(sum(1 for obj in bpy.context.scene.objects if obj.type == "MESH")))
print("GRISHA_ANIMATION_TRACKS=" + str(len(arm.animation_data.nla_tracks)))
