extends Node3D
class_name GrishaMapManager

const MAP_PALETTES := [
	{"skyline": Color(0.20, 0.25, 0.34), "accent": Color(0.95, 0.55, 0.20), "ground": Color(0.14, 0.16, 0.19)},
	{"skyline": Color(0.22, 0.24, 0.27), "accent": Color(0.96, 0.38, 0.12), "ground": Color(0.16, 0.17, 0.18)},
	{"skyline": Color(0.19, 0.23, 0.29), "accent": Color(0.95, 0.72, 0.18), "ground": Color(0.13, 0.15, 0.18)}
]

var selected_map := 0
var scroll_speed := 2.6
var scrolling := false
var _moving_props: Array[Node3D] = []

func configure(map_id: int) -> void:
	selected_map = clampi(map_id, 0, 2)
	# Detach old biome packs immediately; release their resources at frame end.
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_moving_props.clear()
	var environment_paths := [
		"res://assets/environments/street.glb",
		"res://assets/environments/factory.glb",
		"res://assets/environments/railway.glb"
	]
	var packed_environment := load(environment_paths[selected_map]) as PackedScene
	if packed_environment != null:
		# Two full-width environment packs overlap end-to-end. Recycle each only
		# after it has moved one complete loop behind the camera.
		for pack_index in range(2):
			var environment_root := packed_environment.instantiate() as Node3D
			environment_root.name = "Biome_Art_Pack_%d" % pack_index
			environment_root.position.x = float(pack_index) * 52.0
			add_child(environment_root)
			_moving_props.append(environment_root)
	else:
		# Development fallback while the Blender environment pack is being generated.
		_build_skyline()
		match selected_map:
			0:
				_build_street()
			1:
				_build_factory()
			2:
				_build_railway()

func set_scrolling(value: bool) -> void:
	scrolling = value

func _process(delta: float) -> void:
	if not scrolling:
		return
	for prop in _moving_props:
		if not is_instance_valid(prop):
			continue
		prop.position.x -= scroll_speed * delta
		if prop.name.begins_with("Biome_Art_Pack"):
			if prop.position.x < -52.0:
				prop.position.x += 104.0
		elif prop.position.x < -24.0:
			prop.position.x += 52.0

func _build_skyline() -> void:
	var palette: Dictionary = MAP_PALETTES[selected_map]
	for index in range(12):
		var building := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		var width := 3.2 + float((index * 7) % 4) * 0.55
		var height := 3.1 + float((index * 5) % 5) * 0.7
		mesh.size = Vector3(width, height, 1.0)
		building.mesh = mesh
		var material := StandardMaterial3D.new()
		material.albedo_color = palette.skyline.lightened(float(index % 3) * 0.035)
		material.roughness = 0.9
		building.material_override = material
		building.position = Vector3(-18.0 + float(index) * 4.2, height * 0.5 - 0.1, -6.0)
		add_child(building)
		_moving_props.append(building)

func _build_street() -> void:
	# Dashed road center line scrolls toward the player.
	for index in range(24):
		var dash := _box_prop(Vector3(1.45, 0.035, 0.12), Color(0.88, 0.78, 0.52), Vector3(-19.0 + float(index) * 2.25, 0.015, 0.0))
		_moving_props.append(dash)
	for side in [-1.0, 1.0]:
		var curb := _box_prop(Vector3(100.0, 0.16, 0.42), Color(0.48, 0.49, 0.47), Vector3(0.0, 0.08, side * 5.3))
		curb.name = "Street_Curb"
	for index in range(5):
		var x := -16.0 + float(index) * 11.0
		var shop := _box_prop(Vector3(5.0, 2.8, 1.0), Color(0.27, 0.31, 0.37), Vector3(x, 1.4, -4.6))
		_moving_props.append(shop)
		var sign := _box_prop(Vector3(2.1, 0.38, 0.12), Color(0.95, 0.48, 0.12), Vector3(x, 2.35, -3.95))
		_moving_props.append(sign)
		# Lit shopfront glazing, mullions and entrance break up the old flat blockout.
		for row in range(2):
			for column in range(3):
				var window := _box_prop(Vector3(0.72, 0.62, 0.055), Color(0.10, 0.34, 0.48), Vector3(x - 1.55 + float(column) * 1.25, 1.25 + float(row) * 0.88, -3.94))
				_moving_props.append(window)
		var doorway := _box_prop(Vector3(0.72, 1.55, 0.08), Color(0.10, 0.13, 0.17), Vector3(x + 1.72, 0.82, -3.91))
		_moving_props.append(doorway)
		var pole := _cylinder_prop(0.075, 4.5, Color(0.12, 0.14, 0.17), Vector3(x + 3.2, 2.25, -2.9))
		_moving_props.append(pole)
		var lamp := _box_prop(Vector3(0.9, 0.16, 0.24), Color(0.94, 0.82, 0.55), Vector3(x + 2.8, 4.45, -2.9))
		_moving_props.append(lamp)

func _build_factory() -> void:
	# Industrial floor edge markings.
	for index in range(30):
		var stripe_color := Color(0.95, 0.62, 0.12) if index % 2 == 0 else Color(0.12, 0.14, 0.15)
		var stripe := _box_prop(Vector3(0.72, 0.025, 0.42), stripe_color, Vector3(-20.0 + float(index) * 1.45, 0.018, 4.7))
		_moving_props.append(stripe)
	for index in range(5):
		var x := -17.0 + float(index) * 11.0
		var shed := _box_prop(Vector3(6.2, 3.2, 1.2), Color(0.25, 0.29, 0.31), Vector3(x, 1.6, -5.0))
		_moving_props.append(shed)
		var stripe := _box_prop(Vector3(6.2, 0.22, 0.08), Color(0.95, 0.55, 0.12), Vector3(x, 0.65, -4.25))
		_moving_props.append(stripe)
		var tank := _cylinder_prop(1.0, 3.8, Color(0.42, 0.48, 0.5), Vector3(x + 3.6, 2.0, -3.6))
		tank.rotation_degrees.z = 90.0
		_moving_props.append(tank)
		var pipe := _cylinder_prop(0.12, 7.0, Color(0.68, 0.72, 0.72), Vector3(x, 3.9, -3.2))
		pipe.rotation_degrees.z = 90.0
		_moving_props.append(pipe)
		var lower_pipe := _cylinder_prop(0.085, 6.4, Color(0.82, 0.43, 0.12), Vector3(x, 3.25, -3.0))
		lower_pipe.rotation_degrees.z = 90.0
		_moving_props.append(lower_pipe)
		for support_x in [x - 2.7, x + 2.7]:
			var support := _box_prop(Vector3(0.16, 3.8, 0.18), Color(0.30, 0.34, 0.36), Vector3(support_x, 1.9, -3.15))
			_moving_props.append(support)
		var hazard_panel := _box_prop(Vector3(1.35, 0.68, 0.10), Color(0.92, 0.48, 0.08), Vector3(x - 1.75, 2.0, -3.72))
		_moving_props.append(hazard_panel)

func _build_railway() -> void:
	for index in range(5):
		var x := -18.0 + float(index) * 11.0
		var wagon := _box_prop(Vector3(7.5, 2.4, 1.2), Color(0.28, 0.39, 0.42), Vector3(x, 1.45, -5.0))
		_moving_props.append(wagon)
		var stripe := _box_prop(Vector3(7.5, 0.18, 0.08), Color(0.94, 0.68, 0.16), Vector3(x, 0.55, -4.25))
		_moving_props.append(stripe)
		var signal_post := _cylinder_prop(0.09, 3.8, Color(0.2, 0.22, 0.23), Vector3(x + 4.1, 1.9, -2.9))
		_moving_props.append(signal_post)
		var signal_light := _box_prop(Vector3(0.55, 0.75, 0.22), Color(0.75, 0.12, 0.08), Vector3(x + 4.1, 3.75, -2.9))
		_moving_props.append(signal_light)
		# Freight wagon bogies and visible steel wheels add a readable rail profile.
		for wheel_x in [x - 2.5, x - 1.65, x + 1.65, x + 2.5]:
			var wheel := _cylinder_prop(0.34, 0.16, Color(0.12, 0.14, 0.16), Vector3(wheel_x, 0.43, -4.18))
			wheel.rotation_degrees.x = 90.0
			_moving_props.append(wheel)
		var wagon_door := _box_prop(Vector3(1.25, 1.65, 0.08), Color(0.19, 0.29, 0.32), Vector3(x, 1.55, -4.24))
		_moving_props.append(wagon_door)
		var wagon_number := _box_prop(Vector3(0.92, 0.28, 0.07), Color(0.88, 0.78, 0.49), Vector3(x + 2.35, 1.55, -4.22))
		_moving_props.append(wagon_number)

	# Rails and sleepers are a separate recognizable railway silhouette.
	for rail_z in [-0.9, -1.7]:
		var rail := _box_prop(Vector3(100.0, 0.12, 0.16), Color(0.55, 0.59, 0.62), Vector3(0.0, 0.08, rail_z))
		rail.name = "Rail"
	for index in range(24):
		var sleeper := _box_prop(Vector3(0.42, 0.09, 3.0), Color(0.28, 0.2, 0.15), Vector3(-18.0 + float(index) * 2.2, 0.0, -1.3))
		sleeper.name = "Sleeper"
		_moving_props.append(sleeper)

func _box_prop(size: Vector3, color: Color, at: Vector3) -> MeshInstance3D:
	var prop := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	prop.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.82
	prop.material_override = material
	prop.position = at
	add_child(prop)
	return prop

func _cylinder_prop(radius: float, height: float, color: Color, at: Vector3) -> MeshInstance3D:
	var prop := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	prop.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.35
	material.roughness = 0.62
	prop.material_override = material
	prop.position = at
	add_child(prop)
	return prop
