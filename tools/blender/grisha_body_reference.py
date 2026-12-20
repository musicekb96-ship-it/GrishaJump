import bpy
from mathutils import Vector

# Blender 3.6+ / 4.x
# Запускать на пустой сцене. Скрипт создаёт цельное тело и базовый риг.

# Очистка сцены
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)

skin = bpy.data.materials.new("Кожа")
skin.diffuse_color = (0.68, 0.38, 0.25, 1)
skin.roughness = 0.72

def add_volume(name, location, scale):
    """Добавляет объём-источник для последующего объединения."""
    bpy.ops.mesh.primitive_uv_sphere_add(
        segments=24, ring_count=16, location=location
    )
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return obj

# Объёмы тела перекрываются, чтобы после remesh образовать непрерывную форму.
parts = []

# Голова, челюсть, шея
parts.append(add_volume("Голова", (0, 0, 3.62), (0.39, 0.34, 0.52)))
parts.append(add_volume("Челюсть", (0, -0.015, 3.39), (0.29, 0.30, 0.24)))
parts.append(add_volume("Шея", (0, 0, 3.13), (0.17, 0.17, 0.30)))

# Грудная клетка, живот и таз
parts.append(add_volume("Грудная клетка", (0, 0, 2.63), (0.48, 0.30, 0.52)))
parts.append(add_volume("Живот", (0, -0.015, 2.20), (0.39, 0.28, 0.42)))
parts.append(add_volume("Таз", (0, 0, 1.82), (0.40, 0.30, 0.31)))

# Плечи, руки и кисти
for s in (-1, 1):
    parts.append(add_volume("Плечо", (s * 0.48, 0, 2.78), (0.24, 0.25, 0.25)))
    parts.append(add_volume("Плечо руки", (s * 0.65, 0, 2.48), (0.17, 0.18, 0.34)))
    parts.append(add_volume("Локоть", (s * 0.72, 0, 2.16), (0.14, 0.15, 0.16)))
    parts.append(add_volume("Предплечье", (s * 0.76, -0.01, 1.91), (0.12, 0.13, 0.30)))
    parts.append(add_volume("Кисть", (s * 0.77, -0.04, 1.65), (0.13, 0.09, 0.18)))

# Ноги и ступни
for s in (-1, 1):
    x = s * 0.21
    parts.append(add_volume("Бедро", (x, 0, 1.43), (0.21, 0.22, 0.53)))
    parts.append(add_volume("Колено", (x, -0.005, 0.94), (0.15, 0.17, 0.18)))
    parts.append(add_volume("Голень", (x, 0, 0.58), (0.14, 0.15, 0.43)))
    parts.append(add_volume("Ступня", (x, -0.12, 0.15), (0.15, 0.27, 0.14)))

# Объединить исходные объёмы в один объект
bpy.ops.object.select_all(action="DESELECT")
for obj in parts:
    obj.select_set(True)

bpy.context.view_layer.objects.active = parts[0]
bpy.ops.object.join()
body = bpy.context.object
body.name = "Персонаж_Цельное_Тело"

# Сварить пересекающиеся объёмы в единую поверхность
remesh = body.modifiers.new("Объединение объёмов", "REMESH")
remesh.mode = "VOXEL"
remesh.voxel_size = 0.035
remesh.use_smooth_shade = True
bpy.ops.object.modifier_apply(modifier=remesh.name)

# Смягчить поверхность и нормали
smooth = body.modifiers.new("Сглаживание формы", "SMOOTH")
smooth.factor = 1.25
smooth.iterations = 4
bpy.ops.object.modifier_apply(modifier=smooth.name)

for poly in body.data.polygons:
    poly.use_smooth = True

body.data.materials.append(skin)

# Создать базовый скелет
arm_data = bpy.data.armatures.new("Персонаж_Скелет")
rig = bpy.data.objects.new("Персонаж_Rig", arm_data)
bpy.context.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
rig.select_set(True)
rig.show_in_front = True
arm_data.display_type = "OCTAHEDRAL"

bpy.ops.object.mode_set(mode="EDIT")
eb = arm_data.edit_bones

def make_bone(name, head, tail, parent=None, connected=False):
    b = eb.new(name)
    b.head = head
    b.tail = tail
    if parent:
        b.parent = eb[parent]
        b.use_connect = connected
    return b

make_bone("root", (0, 0, 0.05), (0, 0, 0.35))
make_bone("spine", (0, 0, 1.65), (0, 0, 2.25), "root")
make_bone("chest", (0, 0, 2.25), (0, 0, 2.83), "spine", True)
make_bone("neck", (0, 0, 2.83), (0, 0, 3.23), "chest", True)
make_bone("head", (0, 0, 3.23), (0, 0, 3.92), "neck", True)

for s, side in ((-1, "L"), (1, "R")):
    make_bone(f"upper_arm.{side}", (s*0.43, 0, 2.82),
              (s*0.72, 0, 2.16), "chest")
    make_bone(f"forearm.{side}", (s*0.72, 0, 2.16),
              (s*0.76, 0, 1.80), f"upper_arm.{side}", True)
    make_bone(f"hand.{side}", (s*0.76, 0, 1.80),
              (s*0.77, -0.05, 1.60), f"forearm.{side}", True)

    x = s * 0.21
    make_bone(f"thigh.{side}", (x, 0, 1.75), (x, 0, 0.94), "root")
    make_bone(f"shin.{side}", (x, 0, 0.94), (x, 0, 0.28),
              f"thigh.{side}", True)
    make_bone(f"foot.{side}", (x, 0, 0.28), (x, -0.25, 0.12),
              f"shin.{side}", True)

bpy.ops.object.mode_set(mode="OBJECT")

# Автоматическая привязка цельного меша к ригу
bpy.ops.object.select_all(action="DESELECT")
body.select_set(True)
rig.select_set(True)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.parent_set(type="ARMATURE_AUTO")

# Выделить риг в режиме позы
bpy.ops.object.select_all(action="DESELECT")
rig.select_set(True)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="POSE")
