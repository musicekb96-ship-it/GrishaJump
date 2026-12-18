extends Node3D

const LANES := [-2.4, 0.0, 2.4]
const TRACK_LENGTH := 90.0
const PLAYER_Z := 5.0
const BASE_SPEED := 18.0
const MAX_SPEED := 30.0

var lane := 1
var target_x := 0.0
var jump_velocity := 0.0
var vertical := 0.0
var jump_buffer_time := 0.0
var coyote_time := 0.0
var lane_velocity := 0.0
var lane_bank := 0.0
var player_visual: Node3D
const JUMP_GRAVITY := 18.5
const JUMP_LAUNCH_SPEED := 7.6
const LANE_SPRING_STRENGTH := 72.0
const LANE_SPRING_DAMPING := 17.0
const LANE_MAX_SPEED := 10.0
var animation_lock_time := 0.0
var landing_time := 0.0
var landing_strength := 0.0
var camera_shake_time := 0.0
var camera_shake_strength := 0.0
var slide_time := 0.0
var jet_time := 0.0
var magnet_time := 0.0
var board_time := 0.0
var board_visual: Node3D
var ladder_time := 0.0
var score := 0
var score_fraction := 0.0
var best_score := 0
var coins := 0
var run_time := 0.0
var current_speed := BASE_SPEED
var game_over := false
var world_items: Array[Node3D] = []
var spawn_clock := 0.0
var hud: Label
var hud_coin_label: Label
var hud_power_label: Label
var fps_label: Label
var hud_logo_label: Label
var game_over_stats_label: Label
var ui_layer: CanvasLayer
var world_environment: Environment
var sun_light: DirectionalLight3D
var quality_profile := "high"
var quality_buttons: Array[Button] = []
var settings_quality_buttons: Array[Button] = []
var settings_screen: Control
var shop_screen: Control
var sound_enabled := true
var music_enabled := true
var total_coins := 0
var magnet_upgrade := 0
var jet_upgrade := 0
var board_upgrade := 0
var shop_status_label: Label
var shop_buttons: Dictionary = {}
var pickup_particle_amount := 18
var menu_screen: Control
var character_screen: Control
var game_hud: Control
var selected_character_id := "grisha"
var _character_drag_active := false
var _character_drag_last := Vector2.ZERO
var game_started := false
var paused := false
var pause_screen: Control
var game_over_screen: Control
var player: Node3D
var chaser: Node3D
var camera: Camera3D
var player_animator: AnimationPlayer
var chaser_animator: AnimationPlayer
var jet_trail: GPUParticles3D
var jet_trail_left: GPUParticles3D
var jet_trail_right: GPUParticles3D
var backpack_visual: Node3D
var magnet_field: Node3D
var rng := RandomNumberGenerator.new()
var player_arms: Array[Node3D] = []
var player_legs: Array[Node3D] = []
var chaser_arms: Array[Node3D] = []
var chaser_legs: Array[Node3D] = []
var menu_music: AudioStreamPlayer
var run_music: AudioStreamPlayer
var active_music_mode := ""
var dynamic_track_root: Node3D
var static_environment_root: Node3D
var track_segments: Array[Node3D] = []
var scenery_segments: Array[Node3D] = []
const SCENERY_SEGMENT_LENGTH := 54.0
const TRACK_SEGMENT_LENGTH := 40.0
const TRACK_SEGMENT_COUNT := 3

func _ready() -> void:
	rng.randomize()
	_load_progress()
	_build_world()
	_build_player()
	_build_chaser()
	_build_camera()
	_build_hud()
	_build_music_players()
	_spawn_initial_items()
	_show_main_menu()
	_set_music_mode("menu")

func _build_world() -> void:
	var env := WorldEnvironment.new()
	world_environment = Environment.new()
	var environment := world_environment
	# Use an actual procedural sky material. An empty Sky resource renders black.
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.075, 0.12, 0.24)
	sky_material.sky_horizon_color = Color(0.96, 0.48, 0.24)
	sky_material.ground_bottom_color = Color(0.10, 0.12, 0.17)
	sky_material.ground_horizon_color = Color(0.48, 0.28, 0.24)
	sky_material.sun_angle_max = 18.0
	sky_material.sun_curve = 0.12
	sky.sky_material = sky_material
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.76, 0.62, 0.52)
	environment.ambient_light_energy = 1.12
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 1.15
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.66, 0.74, 0.82)
	environment.fog_density = 0.008
	environment.glow_enabled = true
	environment.glow_intensity = 0.62
	environment.glow_bloom = 0.08
	environment.adjustment_enabled = true
	environment.adjustment_brightness = 1.035
	environment.adjustment_contrast = 1.08
	environment.adjustment_saturation = 1.14
	env.environment = environment
	add_child(env)

	sun_light = DirectionalLight3D.new()
	sun_light.rotation_degrees = Vector3(-48, -28, 0)
	sun_light.light_color = Color(1.0, 0.76, 0.58)
	sun_light.light_energy = 1.65
	sun_light.shadow_enabled = true
	add_child(sun_light)
	_apply_quality_profile(quality_profile)

	dynamic_track_root = Node3D.new()
	dynamic_track_root.name = "DynamicTrack"
	add_child(dynamic_track_root)
	static_environment_root = Node3D.new()
	static_environment_root.name = "StaticEnvironment"
	add_child(static_environment_root)
	_build_track_segments()
	_build_scrolling_scenery()
	_build_static_rail_yard()

func _build_track_segments() -> void:
	track_segments.clear()
	for i in range(TRACK_SEGMENT_COUNT):
		var segment := Node3D.new()
		segment.position.z = 5.0 - float(i) * TRACK_SEGMENT_LENGTH
		dynamic_track_root.add_child(segment)
		track_segments.append(segment)
		var ground := _box(Vector3(0, -0.62, 0), Vector3(24, 0.8, TRACK_SEGMENT_LENGTH), Color(0.20, 0.22, 0.23))
		segment.add_child(ground)
		# Wide service shoulders and reflective safety lines frame the rail corridor.
		for side in [-1.0, 1.0]:
			segment.add_child(_box(Vector3(side * 6.1, -0.17, 0), Vector3(3.2, 0.10, TRACK_SEGMENT_LENGTH), Color(0.13, 0.16, 0.18)))
			segment.add_child(_box(Vector3(side * 4.85, -0.10, 0), Vector3(0.075, 0.035, TRACK_SEGMENT_LENGTH), Color(0.86, 0.54, 0.13), 0.3))
		# Four continuous rail lines are built from a recognisable rail profile:
		# wide foot, narrow web and polished crown. Separate instanced profiles
		# keep the steel silhouette while avoiding dozens of individual nodes.
		var rail_foot_transforms: Array[Transform3D] = []
		var rail_web_transforms: Array[Transform3D] = []
		var rail_head_transforms: Array[Transform3D] = []
		for x in [-3.6, -1.2, 1.2, 3.6]:
			rail_foot_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x, -0.105, 0)))
			rail_web_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x, -0.005, 0)))
			rail_head_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x, 0.065, 0)))
		_add_multimesh_box(segment, Vector3(0.30, 0.07, TRACK_SEGMENT_LENGTH), Color(0.28, 0.32, 0.36), rail_foot_transforms, 0.78)
		_add_multimesh_box(segment, Vector3(0.115, 0.17, TRACK_SEGMENT_LENGTH), Color(0.34, 0.38, 0.42), rail_web_transforms, 0.82)
		_add_multimesh_box(segment, Vector3(0.24, 0.075, TRACK_SEGMENT_LENGTH), Color(0.68, 0.72, 0.76), rail_head_transforms, 0.94)
		var sleeper_transforms: Array[Transform3D] = []
		var plate_transforms: Array[Transform3D] = []
		var clip_transforms: Array[Transform3D] = []
		for z in range(-18, 20, 2):
			sleeper_transforms.append(Transform3D(Basis.IDENTITY, Vector3(0, -0.30, float(z))))
			for x in [-3.6, -1.2, 1.2, 3.6]:
				plate_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x, -0.145, float(z))))
				for side in [-1.0, 1.0]:
					clip_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x + side * 0.16, -0.095, float(z) - 0.12)))
		_add_multimesh_box(segment, Vector3(8.8, 0.22, 0.42), Color(0.34, 0.25, 0.19), sleeper_transforms)
		_add_multimesh_box(segment, Vector3(0.42, 0.065, 0.5), Color(0.25, 0.28, 0.30), plate_transforms, 0.72)
		_add_multimesh_box(segment, Vector3(0.12, 0.07, 0.12), Color(0.48, 0.52, 0.55), clip_transforms, 0.82)
		# Instanced ballast stones preserve surface variation with one draw call.
		var stone_transforms: Array[Transform3D] = []
		for stone_index in range(12):
			var stone_basis := Basis.from_euler(Vector3(rng.randf_range(0, 0.6), rng.randf_range(0, TAU), rng.randf_range(0, 0.6)))
			stone_basis = stone_basis.scaled(Vector3(rng.randf_range(0.10, 0.24), rng.randf_range(0.06, 0.13), rng.randf_range(0.12, 0.28)))
			stone_transforms.append(Transform3D(stone_basis, Vector3(rng.randf_range(-4.2, 4.2), -0.19, rng.randf_range(-19.0, 19.0))))
		_add_multimesh_box(segment, Vector3.ONE, Color(0.34, 0.36, 0.37), stone_transforms)

func _build_scrolling_scenery() -> void:
	scenery_segments.clear()
	for segment_index in range(6):
		var segment := Node3D.new()
		segment.name = "ContainerPortScenery_%d" % segment_index
		segment.position.z = 5.0 - float(segment_index) * SCENERY_SEGMENT_LENGTH
		static_environment_root.add_child(segment)
		scenery_segments.append(segment)
		var left_base := _add_container(-8.5, -12.0, 1.0, Color(0.08, 0.27, 0.42), segment)
		var right_base := _add_container(8.5, -28.0, 1.0, Color(0.68, 0.24, 0.12), segment)
		var left_top := _add_container(-8.5, -42.0, 0.78, Color(0.58, 0.38, 0.12), segment)
		var right_top := _add_container(8.5, -44.0, 0.78, Color(0.10, 0.34, 0.29), segment)
		left_top.position.y = 2.66
		right_top.position.y = 2.66
		# Fixed gantry portal with braced legs, bridge, trolley and hazard lights.
		for side in [-1.0, 1.0]:
			_part(segment, Vector3(side * 8.9, 4.1, -25.0), Vector3(0.42, 8.2, 0.48), Color(0.82, 0.43, 0.10), false)
			_part(segment, Vector3(side * 8.9, 0.35, -25.0), Vector3(1.4, 0.42, 1.8), Color(0.18, 0.22, 0.26), false)
			var brace := _part(segment, Vector3(side * 6.7, 4.0, -25.0), Vector3(0.16, 7.0, 0.16), Color(0.22, 0.27, 0.30), false)
			brace.rotation_degrees.z = side * 18.0
			var warning := _part(segment, Vector3(side * 8.9, 8.35, -25.0), Vector3(0.25, 0.22, 0.25), Color(1.0, 0.20, 0.04), true)
			warning.material_override = _mat(Color(1.0, 0.20, 0.04), 0.1, 0.2)
		_part(segment, Vector3(0.0, 8.45, -25.0), Vector3(18.0, 0.62, 0.72), Color(0.78, 0.43, 0.12), false)
		_part(segment, Vector3(0.0, 8.82, -25.0), Vector3(18.2, 0.12, 0.82), Color(0.18, 0.23, 0.28), false)
		_part(segment, Vector3(0.6, 8.95, -25.0), Vector3(2.1, 0.32, 1.25), Color(0.18, 0.23, 0.28), false)
		# Fixed wet-yard floodlights and cable conduits.
		for side in [-1.0, 1.0]:
			_part(segment, Vector3(side * 10.1, 4.0, -6.0), Vector3(0.12, 8.0, 0.12), Color(0.20, 0.24, 0.28), false)
			var lamp := _part(segment, Vector3(side * 10.1, 8.1, -6.0), Vector3(0.92, 0.16, 0.32), Color(1.0, 0.78, 0.48), false)
			lamp.material_override = _mat(Color(1.0, 0.72, 0.42), 0.05, 0.25)
		# Pipe racks and timber cargo pallets break up repeated container silhouettes.
		for pipe_index in range(3):
			var pipe := MeshInstance3D.new()
			var pipe_mesh := CylinderMesh.new()
			pipe_mesh.top_radius = 0.15
			pipe_mesh.bottom_radius = 0.15
			pipe_mesh.height = 3.2
			pipe.mesh = pipe_mesh
			pipe.rotation_degrees.z = 90.0
			pipe.position = Vector3(-6.4, 0.55 + float(pipe_index) * 0.34, -38.0)
			pipe.material_override = _mat(Color(0.38, 0.46, 0.52), 0.76, 0.28)
			segment.add_child(pipe)
		for slat in range(5):
			_part(segment, Vector3(6.5, 0.18 + float(slat) * 0.06, -40.0), Vector3(1.7, 0.07, 0.14), Color(0.48, 0.30, 0.16), false)

func _build_static_rail_yard() -> void:
	# Side tracks and freight wagons belong to StaticEnvironment, never DynamicTrack.
	for side in [-1.0, 1.0]:
		var rail_x: float = side * 13.2
		for rail_offset in [-0.72, 0.72]:
			_part(static_environment_root, Vector3(rail_x + rail_offset, -0.02, -302.0), Vector3(0.14, 0.20, 600.0), Color(0.38, 0.43, 0.47), false)
		var sleeper_transforms: Array[Transform3D] = []
		for sleeper_index in range(150):
			var z: float = -598.0 + float(sleeper_index) * 4.0
			sleeper_transforms.append(Transform3D(Basis.IDENTITY, Vector3(rail_x, -0.16, z)))
		_add_multimesh_box(static_environment_root, Vector3(2.2, 0.18, 0.42), Color(0.30, 0.22, 0.17), sleeper_transforms)
		for wagon_index in range(4):
			var wagon_z := -24.0 - float(wagon_index) * 38.0
			_add_static_freight_wagon(rail_x, wagon_z, side, wagon_index)
	_build_distant_industrial_backdrop()

func _build_distant_industrial_backdrop() -> void:
	# Fixed low-poly industrial skyline extends the stationary world to the fog line.
	# These structures are built once and never enter the moving-track recycle loop.
	var warehouse_colors := [Color(0.20, 0.25, 0.30), Color(0.27, 0.29, 0.30), Color(0.31, 0.25, 0.21)]
	for side in [-1.0, 1.0]:
		for building_index in range(6):
			var building := Node3D.new()
			building.name = "DistantWarehouse_%s_%d" % ["L" if side < 0.0 else "R", building_index]
			var z: float = -65.0 - float(building_index) * 92.0
			var x: float = side * (29.0 + float(building_index % 2) * 5.0)
			building.position = Vector3(x, 0.0, z)
			static_environment_root.add_child(building)
			var width := 18.0 + float(building_index % 3) * 4.0
			var height := 8.0 + float((building_index + 1) % 3) * 3.0
			_part(building, Vector3(0.0, height * 0.5, 0.0), Vector3(width, height, 48.0), warehouse_colors[building_index % warehouse_colors.size()], false)
			_part(building, Vector3(0.0, height + 0.35, 0.0), Vector3(width + 0.8, 0.7, 49.0), Color(0.14, 0.18, 0.22), false)
			for bay_index in range(3):
				_part(building, Vector3(-width * 0.32 + float(bay_index) * width * 0.32, 2.0, 24.15), Vector3(3.2, 3.8, 0.18), Color(0.10, 0.15, 0.19), false)
			# Roof ventilation blocks add scale cues without expensive animated effects.
			for vent_index in range(2):
				_part(building, Vector3(-width * 0.25 + float(vent_index) * width * 0.5, height + 1.0, -8.0), Vector3(2.0, 1.4, 3.0), Color(0.38, 0.42, 0.44), false)

func _add_static_freight_wagon(center_x: float, center_z: float, side: float, wagon_index: int) -> void:
	var wagon := Node3D.new()
	wagon.name = "StaticFreightWagon_%s_%d" % ["L" if side < 0.0 else "R", wagon_index]
	wagon.position = Vector3(center_x, 0.0, center_z)
	static_environment_root.add_child(wagon)
	var paint_colors := [Color(0.12, 0.28, 0.40), Color(0.58, 0.20, 0.12), Color(0.34, 0.38, 0.30), Color(0.62, 0.43, 0.16)]
	var paint: Color = paint_colors[wagon_index % paint_colors.size()]
	# Freight container body, frame, corner posts and side ribs.
	_part(wagon, Vector3(0.0, 2.05, 0.0), Vector3(2.55, 3.65, 10.8), paint, false)
	_part(wagon, Vector3(0.0, 0.20, 0.0), Vector3(3.0, 0.34, 12.0), Color(0.16, 0.19, 0.22), false)
	var rib_transforms: Array[Transform3D] = []
	for x_side in [-1.0, 1.0]:
		for rib_index in range(21):
			var rib_z := -5.15 + float(rib_index) * 0.515
			rib_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x_side * 1.30, 2.05, rib_z)))
		for z_end in [-5.35, 5.35]:
			_part(wagon, Vector3(x_side * 1.34, 2.05, z_end), Vector3(0.12, 3.75, 0.16), Color(0.18, 0.21, 0.24), false)
	_add_multimesh_box(wagon, Vector3(0.07, 3.42, 0.075), paint.lightened(0.12), rib_transforms)
	# Underframe and two bogies with visible wheelsets.
	for bogie_z in [-4.25, 4.25]:
		_part(wagon, Vector3(0.0, 0.48, bogie_z), Vector3(2.65, 0.34, 2.0), Color(0.15, 0.18, 0.21), false)
		for wheel_x in [-0.72, 0.72]:
			for wheel_z in [bogie_z - 0.62, bogie_z + 0.62]:
				var wheel := MeshInstance3D.new()
				var wheel_mesh := CylinderMesh.new()
				wheel_mesh.top_radius = 0.43
				wheel_mesh.bottom_radius = 0.43
				wheel_mesh.height = 0.24
				wheel.mesh = wheel_mesh
				wheel.position = Vector3(wheel_x, 0.45, wheel_z)
				wheel.rotation_degrees.z = 90.0
				wheel.material_override = _mat(Color(0.10, 0.12, 0.14), 0.72, 0.30)
				wagon.add_child(wheel)
	_part(wagon, Vector3(0.0, 0.42, 0.0), Vector3(0.16, 0.40, 10.2), Color(0.24, 0.27, 0.29), false)

func _add_multimesh_box(parent: Node3D, box_size: Vector3, color: Color, transforms: Array[Transform3D], metallic: float = 0.05) -> void:
	if transforms.is_empty():
		return
	var box := BoxMesh.new()
	box.size = box_size
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = box
	multi.instance_count = transforms.size()
	for index in range(transforms.size()):
		multi.set_instance_transform(index, transforms[index])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multi
	instance.material_override = _mat(color, metallic)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)

func _advance_track(delta: float) -> void:
	for segment in track_segments:
		segment.position.z += current_speed * delta
	# Recycle the frontmost segment behind the rearmost one. Repeating this
	# preserves exact segment spacing even after a long frame or a hitch.
	var recycle_guard := 0
	while recycle_guard < TRACK_SEGMENT_COUNT * 4:
		var front_segment: Node3D = null
		var rear_z := INF
		var front_z := 25.0
		for segment in track_segments:
			rear_z = minf(rear_z, segment.position.z)
			if segment.position.z > front_z:
				front_z = segment.position.z
				front_segment = segment
		if front_segment == null:
			break
		front_segment.position.z = rear_z - TRACK_SEGMENT_LENGTH
		recycle_guard += 1

func _add_container(x: float, z: float, scale_factor: float, paint: Color, parent: Node3D = null) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(x, 0.0, z)
	root.scale = Vector3.ONE * scale_factor
	var container_parent: Node3D = self if parent == null else parent
	container_parent.add_child(root)
	var length := 6.1
	var width := 2.45
	var height := 2.65
	_part(root, Vector3(0, height * 0.5, 0), Vector3(width, height, length), paint, false)
	var rib_transforms: Array[Transform3D] = []
	for side in [-1.0, 1.0]:
		for i in range(19):
			var rib_z := -length * 0.47 + float(i) * (length * 0.94 / 18.0)
			rib_transforms.append(Transform3D(Basis.IDENTITY, Vector3(side * (width * 0.5 + 0.018), height * 0.5, rib_z)))
		for edge_z in [-length * 0.48, length * 0.48]:
			_part(root, Vector3(side * (width * 0.5 + 0.07), height * 0.5, edge_z), Vector3(0.15, height + 0.10, 0.16), Color(0.20, 0.23, 0.25), false)
	_add_multimesh_box(root, Vector3(0.045, height * 0.91, 0.075), paint.lightened(0.13), rib_transforms)
	_part(root, Vector3(0, height * 0.5, length * 0.5 + 0.035), Vector3(width * 0.88, height * 0.88, 0.07), paint.darkened(0.10), false)
	for side in [-1.0, 1.0]:
		_part(root, Vector3(side * 0.42, height * 0.5, length * 0.5 + 0.09), Vector3(0.055, height * 0.82, 0.055), Color(0.68, 0.71, 0.72), false)
		for y in range(1, 5):
			_part(root, Vector3(side * 0.42, float(y) * height / 5.0, length * 0.5 + 0.13), Vector3(0.12, 0.07, 0.07), Color(0.72, 0.74, 0.75), false)
	for y in [0.12, height - 0.12]:
		_part(root, Vector3(0, y, 0), Vector3(width + 0.12, 0.13, length + 0.12), Color(0.20, 0.23, 0.25), false)
	_text3d(root, "HUB LOGISTICS", Vector3(0, height * 0.60, -length * 0.12), 0.20, Color(0.88, 0.91, 0.92))
	# Reinforced corner castings, locking hardware and weathered identification plates.
	for end_z in [-length * 0.49, length * 0.49]:
		for side_x in [-width * 0.49, width * 0.49]:
			_part(root, Vector3(side_x, 0.10, end_z), Vector3(0.22, 0.20, 0.22), Color(0.27, 0.30, 0.32), false)
			_part(root, Vector3(side_x, height - 0.10, end_z), Vector3(0.22, 0.20, 0.22), Color(0.27, 0.30, 0.32), false)
	var rivet_transforms: Array[Transform3D] = []
	for side in [-1.0, 1.0]:
		for rivet_row in range(8):
			for end_offset in [-1.0, 1.0]:
				rivet_transforms.append(Transform3D(Basis.IDENTITY, Vector3(side * (width * 0.5 + 0.045), 0.22 + float(rivet_row) * 0.30, end_offset * (length * 0.43))))
	for side in [-1.0, 1.0]:
		# Small serial plate and safety label on both visible long sides.
		_part(root, Vector3(side * (width * 0.5 + 0.055), 0.42, -length * 0.20), Vector3(0.035, 0.30, 0.72), Color(0.82, 0.78, 0.62), false)
		for stripe in range(4):
			_part(root, Vector3(side * (width * 0.5 + 0.06), 0.30 + float(stripe) * 0.055, -length * 0.20), Vector3(0.025, 0.018, 0.60), Color(0.18, 0.20, 0.21), false)
	_add_multimesh_box(root, Vector3(0.055, 0.055, 0.055), Color(0.68, 0.70, 0.70), rivet_transforms, 0.82)
	return root

func _add_pipe_bundle(x: float, z: float) -> void:
	var root := Node3D.new()
	root.position = Vector3(x, 0.0, z)
	add_child(root)
	for row in range(3):
		for col in range(4):
			var pipe := MeshInstance3D.new()
			var cylinder := CylinderMesh.new()
			cylinder.top_radius = 0.19
			cylinder.bottom_radius = 0.19
			cylinder.height = 3.2
			pipe.mesh = cylinder
			pipe.rotation_degrees.z = 90
			pipe.position = Vector3(float(col) * 0.42 - 0.63, 0.35 + float(row) * 0.37, 0.0)
			pipe.material_override = _mat(Color(0.36, 0.42, 0.46), 0.72, 0.30)
			root.add_child(pipe)
	_part(root, Vector3(0, 0.28, 0), Vector3(2.0, 0.16, 3.5), Color(0.42, 0.27, 0.16), false)

func _add_pallet_stack(x: float, z: float) -> void:
	var root := Node3D.new()
	root.position = Vector3(x, 0.0, z)
	add_child(root)
	for level in range(2):
		for i in range(3):
			_part(root, Vector3(float(i) * 0.62 - 0.62, 0.48 + float(level) * 0.78, 0), Vector3(0.58, 0.72, 1.25), Color(0.52, 0.34, 0.20), false)
			for slat in range(3):
				_part(root, Vector3(float(i) * 0.62 - 0.62, 0.12 + float(level) * 0.78, -0.48 + float(slat) * 0.48), Vector3(0.62, 0.10, 0.10), Color(0.68, 0.48, 0.29), false)

func _add_crane(x: float, z: float, scale_factor: float) -> void:
	var rig := Node3D.new()
	rig.position = Vector3(x, 0, z)
	rig.scale = Vector3.ONE * scale_factor
	add_child(rig)
	# Heavy truck chassis, cab glazing and four detailed road wheels.
	_part(rig, Vector3(0, 1.0, 0), Vector3(2.8, 1.8, 4.5), Color(0.95, 0.55, 0.06))
	_part(rig, Vector3(0, 1.92, 1.15), Vector3(1.75, 0.82, 1.35), Color(0.98, 0.64, 0.12))
	_part(rig, Vector3(0, 2.05, 1.86), Vector3(1.35, 0.52, 0.08), Color(0.18, 0.42, 0.56), 0.65)
	_part(rig, Vector3(0, 2.25, 0), Vector3(2.6, 0.08, 3.8), Color(0.13, 0.16, 0.18))
	_part(rig, Vector3(0, 3.4, -0.6), Vector3(0.35, 3.2, 0.35), Color(0.95, 0.61, 0.08))
	_part(rig, Vector3(1.7, 4.8, -0.6), Vector3(3.8, 0.22, 0.25), Color(1.0, 0.68, 0.12))
	_part(rig, Vector3(3.2, 3.8, -0.6), Vector3(0.10, 2.0, 0.10), Color(0.22, 0.24, 0.25))
	# Service ladder on the telescopic mast, with separate rails and anti-slip rungs.
	for rail_x in [-0.20, 0.20]:
		_part(rig, Vector3(rail_x, 3.35, -0.83), Vector3(0.055, 2.65, 0.07), Color(0.18, 0.21, 0.23), false)
	for rung in range(10):
		_part(rig, Vector3(0.0, 2.12 + float(rung) * 0.27, -0.87), Vector3(0.43, 0.055, 0.08), Color(0.78, 0.62, 0.24), false)
	# Outriggers and stabilizer feet.
	for side in [-1.0, 1.0]:
		_part(rig, Vector3(side * 1.75, 0.72, -0.9), Vector3(1.15, 0.16, 0.18), Color(0.18, 0.20, 0.22), 0.7)
		_part(rig, Vector3(side * 2.25, 0.18, -0.9), Vector3(0.48, 0.16, 0.48), Color(0.10, 0.12, 0.14), 0.55)
		for wz in [-1.35, 1.35]:
			_part(rig, Vector3(side * 1.05, 0.35, wz), Vector3(0.72, 0.72, 0.34), Color(0.07, 0.08, 0.09), true)
			_part(rig, Vector3(side * 1.05, 0.35, wz + 0.18), Vector3(0.30, 0.30, 0.36), Color(0.52, 0.55, 0.58), true)

func _add_lift(x: float, z: float, scale_factor: float) -> void:
	var rig := Node3D.new()
	rig.position = Vector3(x, 0, z)
	rig.scale = Vector3.ONE * scale_factor
	add_child(rig)
	# Articulated access-platform truck with a glazed cab and stabilizers.
	_part(rig, Vector3(0, 0.85, 0), Vector3(2.7, 1.5, 4.0), Color(0.95, 0.29, 0.06))
	_part(rig, Vector3(0, 1.55, 1.05), Vector3(1.7, 0.9, 1.45), Color(0.98, 0.43, 0.08))
	_part(rig, Vector3(0, 1.67, 1.80), Vector3(1.35, 0.55, 0.08), Color(0.16, 0.40, 0.54), 0.65)
	_part(rig, Vector3(0, 1.8, -0.2), Vector3(0.24, 2.1, 0.24), Color(0.96, 0.55, 0.08))
	var boom := _part(rig, Vector3(0, 2.8, -0.8), Vector3(0.32, 3.0, 0.32), Color(0.98, 0.63, 0.08))
	boom.rotation_degrees.x = -28
	_part(rig, Vector3(0, 4.2, -1.5), Vector3(2.1, 0.18, 1.5), Color(0.18, 0.22, 0.24))
	for side in [-1.0, 1.0]:
		_part(rig, Vector3(side * 1.72, 0.58, -0.75), Vector3(1.0, 0.14, 0.18), Color(0.18, 0.20, 0.22), 0.7)
		_part(rig, Vector3(side * 2.12, 0.16, -0.75), Vector3(0.42, 0.14, 0.42), Color(0.10, 0.12, 0.14), 0.5)
		for wz in [-1.15, 1.15]:
			_part(rig, Vector3(side * 1.02, 0.32, wz), Vector3(0.66, 0.66, 0.34), Color(0.08, 0.09, 0.10), true)
			_part(rig, Vector3(side * 1.02, 0.32, wz + 0.18), Vector3(0.28, 0.28, 0.36), Color(0.52, 0.55, 0.58), true)
	# Guardrails around the elevated work basket.
	for rail_x in [-0.92, 0.92]:
		_part(rig, Vector3(rail_x, 4.65, -1.5), Vector3(0.10, 0.82, 0.10), Color(0.96, 0.63, 0.08))
	for z_offset in [-2.18, -0.82]:
		_part(rig, Vector3(0, 5.02, z_offset), Vector3(1.9, 0.10, 0.10), Color(0.96, 0.63, 0.08))
	# Fixed access ladder from the chassis up to the elevated work basket.
	for rail_x in [-0.36, 0.36]:
		_part(rig, Vector3(rail_x, 2.75, -2.25), Vector3(0.065, 2.65, 0.07), Color(0.20, 0.23, 0.25), false)
	for rung in range(11):
		_part(rig, Vector3(0.0, 1.55 + float(rung) * 0.24, -2.29), Vector3(0.78, 0.065, 0.09), Color(0.88, 0.59, 0.12), false)
	# Side safety decals make the ladder and platform readable at runner distance.
	for side in [-1.0, 1.0]:
		for stripe in range(4):
			_part(rig, Vector3(side * 1.37, 0.88, -1.35 + float(stripe) * 0.34), Vector3(0.035, 0.18, 0.16), Color(0.98, 0.78, 0.16), false)

func _add_gantry_crane(center_x: float, z: float, scale_factor: float) -> void:
	# Portal-style container gantry crane: twin legs, braced crossbeam, trolley and suspended spreader.
	var rig := Node3D.new()
	rig.position = Vector3(center_x, 0.0, z)
	rig.scale = Vector3.ONE * scale_factor
	add_child(rig)
	var steel := Color(0.82, 0.48, 0.12)
	var dark_steel := Color(0.20, 0.25, 0.29)
	var safety := Color(0.96, 0.72, 0.12)
	for side in [-1.0, 1.0]:
		var leg_x: float = float(side) * 8.0
		_part(rig, Vector3(leg_x, 5.2, 0.0), Vector3(0.62, 10.4, 0.78), steel, false)
		_part(rig, Vector3(leg_x, 0.48, 0.0), Vector3(2.2, 0.55, 2.8), dark_steel, false)
		_part(rig, Vector3(leg_x, 10.0, 0.0), Vector3(1.0, 0.5, 1.2), safety, false)
		# Diagonal portal bracing on both faces.
		for face_z in [-0.48, 0.48]:
			var brace := _part(rig, Vector3(leg_x * 0.78, 5.4, face_z), Vector3(0.22, 8.0, 0.22), dark_steel, false)
			brace.rotation_degrees.z = side * 13.0
		# Access ladder and service platform.
		_part(rig, Vector3(leg_x - side * 0.52, 4.7, 0.0), Vector3(0.10, 7.8, 0.10), dark_steel, false)
		for rung in range(18):
			_part(rig, Vector3(leg_x - side * 0.52, 1.0 + float(rung) * 0.42, 0.0), Vector3(0.12, 0.07, 0.55), safety, false)
	# Main bridge and top machinery rails.
	_part(rig, Vector3(0.0, 10.9, 0.0), Vector3(17.2, 1.05, 1.25), steel, false)
	_part(rig, Vector3(0.0, 11.52, 0.0), Vector3(17.5, 0.18, 1.42), dark_steel, false)
	for x in [-7.3, -5.8, 5.8, 7.3]:
		_part(rig, Vector3(x, 11.65, 0.0), Vector3(0.18, 0.25, 1.5), safety, false)
	# Trolley carriage, cable drums and four hanging hoist lines.
	_part(rig, Vector3(0.8, 11.85, 0.0), Vector3(2.2, 0.65, 1.7), dark_steel, false)
	_part(rig, Vector3(0.8, 12.22, 0.0), Vector3(1.2, 0.16, 1.2), safety, false)
	for x_offset in [-0.72, 0.72]:
		for z_offset in [-0.48, 0.48]:
			_part(rig, Vector3(0.8 + x_offset, 7.3, z_offset), Vector3(0.055, 8.7, 0.055), Color(0.10, 0.12, 0.14), false)
	_part(rig, Vector3(0.8, 2.85, 0.0), Vector3(4.0, 0.22, 2.0), safety, false)
	for x_offset in [-1.75, 1.75]:
		_part(rig, Vector3(0.8 + x_offset, 2.55, 0.0), Vector3(0.16, 0.55, 0.16), dark_steel, false)
	# Warning lamps on the bridge ends.
	for side in [-1.0, 1.0]:
		var lamp := _part(rig, Vector3(side * 7.8, 11.75, 0.72), Vector3(0.24, 0.24, 0.24), Color(1.0, 0.24, 0.06), true)
		lamp.material_override = _mat(Color(1.0, 0.24, 0.06), 0.3, 0.12)

func _add_yard_lights() -> void:
	for z in [-12.0, -38.0, -64.0]:
		var pole := _part(self, Vector3(-8.5, 4.5, z), Vector3(0.12, 9.0, 0.12), Color(0.22, 0.24, 0.26))
		_part(self, Vector3(-8.5, 9.0, z), Vector3(1.1, 0.18, 0.35), Color(0.95, 0.88, 0.65))

func _build_player() -> void:
	player = Node3D.new()
	player.position = Vector3(0, 0, PLAYER_Z)
	add_child(player)
	var character_scene: PackedScene = load("res://assets/characters/grisha.glb")
	if character_scene == null:
		push_error("Missing generated Grisha character asset")
		return
	var model := character_scene.instantiate()
	model.name = "GrishaRiggedModel"
	player_visual = model
	# Blender-authored characters face +Z after glTF axis conversion. The runner travels toward -Z.
	# Turn the complete rig once so the face leads and the back lettering faces the chase camera.
	model.rotation_degrees.y = 180.0
	player.add_child(model)
	player_animator = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_play_imported_run_animation(player_animator, "Grisha_Run", "Grisha")
	backpack_visual = _make_jetpack_visual()
	backpack_visual.name = "GrishaJetpack"
	backpack_visual.position = Vector3(0.0, 1.02, 0.34)
	backpack_visual.visible = false
	player.add_child(backpack_visual)
	jet_trail_left = _make_thruster_particles(player, Vector3(-0.27, 0.67, 0.55), Color(1.0, 0.34, 0.045), 28)
	jet_trail_right = _make_thruster_particles(player, Vector3(0.27, 0.67, 0.55), Color(1.0, 0.34, 0.045), 28)
	jet_trail = jet_trail_left
	jet_trail.emitting = false
	jet_trail_right.emitting = false
	_apply_quality_profile(quality_profile)
	board_visual = _make_hoverboard_visual()
	board_visual.name = "HoverboardVisual"
	board_visual.position = Vector3(0, -0.13, 0.10)
	board_visual.visible = false
	player.add_child(board_visual)
	magnet_field = Node3D.new()
	magnet_field.name = "MagnetField"
	magnet_field.position = Vector3(0, 0.9, 0)
	magnet_field.visible = false
	player.add_child(magnet_field)
	for ring_index in range(3):
		var field_ring := MeshInstance3D.new()
		var field_mesh := TorusMesh.new()
		field_mesh.inner_radius = 0.72 + float(ring_index) * 0.12
		field_mesh.outer_radius = 0.77 + float(ring_index) * 0.12
		field_ring.mesh = field_mesh
		field_ring.rotation_degrees = Vector3(18.0 + float(ring_index) * 55.0, 0, 0)
		field_ring.material_override = _mat(Color(0.10, 0.72, 1.0, 0.48), 0.35, 0.22)
		magnet_field.add_child(field_ring)

func _build_chaser() -> void:
	chaser = Node3D.new()
	chaser.position = Vector3(0, 0, 9.0)
	add_child(chaser)
	var character_scene: PackedScene = load("res://assets/characters/pursuer.glb")
	if character_scene == null:
		push_error("Missing generated pursuer character asset")
		return
	var model := character_scene.instantiate()
	model.name = "PursuerRiggedModel"
	# Keep the pursuer facing the running direction as well.
	model.rotation_degrees.y = 180.0
	chaser.add_child(model)
	chaser_animator = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_play_imported_run_animation(chaser_animator, "Pursuer_Run", "Pursuer")


func _play_imported_run_animation(animator: AnimationPlayer, preferred_name: String, character_name: String) -> void:
	if animator == null:
		push_warning(character_name + ": imported GLB has no AnimationPlayer")
		return
	var clips := animator.get_animation_list()
	if clips.is_empty():
		push_warning(character_name + ": imported GLB contains no animation clips")
		return
	var selected_clip := preferred_name if animator.has_animation(preferred_name) else str(clips[0])
	# GLB actions arrive as one-shot clips unless their loop mode is explicitly
	# set in Godot. A runner must keep its locomotion cycle alive indefinitely.
	var run_animation := animator.get_animation(selected_clip)
	if run_animation != null:
		run_animation.loop_mode = Animation.LOOP_LINEAR
	animator.play(selected_clip)
	print(character_name + " animation started: " + selected_clip + " | available: " + str(clips))

func _play_character_clip(animator: AnimationPlayer, clip_name: String, fallback: String = "Run") -> void:
	if animator == null:
		return
	var prefix := "Grisha_" if animator == player_animator else "Pursuer_"
	var full_name := prefix + clip_name
	if animator.has_animation(full_name):
		if clip_name in ["Idle", "Run", "Chase"]:
			var loop_clip := animator.get_animation(full_name)
			if loop_clip != null:
				loop_clip.loop_mode = Animation.LOOP_LINEAR
		if animator.current_animation != full_name:
			animator.play(full_name, 0.16)
	elif animator.has_animation(prefix + fallback):
		var fallback_name := prefix + fallback
		if animator.current_animation != fallback_name:
			animator.play(fallback_name, 0.16)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.position = Vector3(0, 5.2, 13.0)
	# Tilt down toward the track. Positive X was aiming above the horizon.
	camera.rotation_degrees = Vector3(-15, 0, 0)
	camera.fov = 66
	add_child(camera)
	camera.current = true

func _build_hud() -> void:
	ui_layer = CanvasLayer.new()
	add_child(ui_layer)

	game_hud = Control.new()
	game_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# A full-screen HUD Control must not swallow touch/swipe events before _unhandled_input.
	game_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(game_hud)

	var pause_button := Button.new()
	pause_button.text = "Ⅱ"
	pause_button.set_anchors_preset(Control.PRESET_TOP_LEFT)
	pause_button.offset_left = 18
	pause_button.offset_top = 18
	pause_button.offset_right = 76
	pause_button.offset_bottom = 76
	pause_button.add_theme_font_size_override("font_size", 27)
	pause_button.pressed.connect(_pause_game)
	game_hud.add_child(pause_button)

	hud = Label.new()
	hud.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	hud.offset_left = -280
	hud.offset_top = 18
	hud.offset_right = -18
	hud.offset_bottom = 100
	hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud.add_theme_font_size_override("font_size", 30)
	hud.add_theme_color_override("font_color", Color.WHITE)
	hud.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	hud.add_theme_constant_override("shadow_offset_x", 2)
	hud.add_theme_constant_override("shadow_offset_y", 2)
	game_hud.add_child(hud)

	hud_coin_label = Label.new()
	hud_coin_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	hud_coin_label.offset_left = -205
	hud_coin_label.offset_top = 88
	hud_coin_label.offset_right = -16
	hud_coin_label.offset_bottom = 128
	hud_coin_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud_coin_label.add_theme_font_size_override("font_size", 24)
	hud_coin_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.20))
	game_hud.add_child(hud_coin_label)

	hud_power_label = Label.new()
	hud_power_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	hud_power_label.offset_left = -230
	hud_power_label.offset_top = 140
	hud_power_label.offset_right = -16
	hud_power_label.offset_bottom = 290
	hud_power_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud_power_label.add_theme_font_size_override("font_size", 19)
	hud_power_label.add_theme_color_override("font_color", Color(0.72, 0.92, 1.0))
	hud_power_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	hud_power_label.add_theme_constant_override("shadow_offset_x", 2)
	hud_power_label.add_theme_constant_override("shadow_offset_y", 2)
	game_hud.add_child(hud_power_label)

	fps_label = Label.new()
	fps_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	fps_label.offset_left = -132
	fps_label.offset_top = -42
	fps_label.offset_right = -14
	fps_label.offset_bottom = -12
	fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fps_label.add_theme_font_size_override("font_size", 15)
	fps_label.add_theme_color_override("font_color", Color(0.78, 0.90, 0.98, 0.82))
	fps_label.add_theme_color_override("font_shadow_color", Color(0.02, 0.04, 0.07, 0.9))
	fps_label.add_theme_constant_override("shadow_offset_x", 1)
	fps_label.add_theme_constant_override("shadow_offset_y", 1)
	game_hud.add_child(fps_label)
	_update_hud()


	menu_screen = _make_screen()
	ui_layer.add_child(menu_screen)
	var menu_box := _make_menu_box(menu_screen)
	_add_menu_title(menu_box, "GRISHA JUMP", "ЖЕЛЕЗНОДОРОЖНЫЙ РАННЕР")
	_add_menu_button(menu_box, "ИГРАТЬ", _start_game)
	_add_menu_button(menu_box, "ВЫБРАТЬ ПЕРСОНАЖА", _show_character_select)
	_add_menu_button(menu_box, "МАГАЗИН ПРОКАЧКИ", _show_shop)
	_add_menu_button(menu_box, "НАСТРОЙКИ", _show_settings)
	_add_menu_button(menu_box, "ВЫХОД", _quit_game)

	settings_screen = _make_screen()
	ui_layer.add_child(settings_screen)
	var settings_box := _make_menu_box(settings_screen)
	_add_menu_title(settings_box, "НАСТРОЙКИ", "Звук, музыка и качество графики")
	_add_menu_button(settings_box, "ЗВУК: ВКЛ", _toggle_sound)
	_add_menu_button(settings_box, "МУЗЫКА: ВКЛ", _toggle_music)
	var quality_title := Label.new()
	quality_title.text = "КАЧЕСТВО ГРАФИКИ"
	quality_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	quality_title.add_theme_font_size_override("font_size", 20)
	quality_title.add_theme_color_override("font_color", Color.WHITE)
	settings_box.add_child(quality_title)
	for profile in ["low", "medium", "high"]:
		var quality_button := Button.new()
		quality_button.custom_minimum_size = Vector2(0, 54)
		quality_button.add_theme_font_size_override("font_size", 20)
		quality_button.add_theme_color_override("font_color", Color.WHITE)
		quality_button.add_theme_stylebox_override("normal", _menu_button_style(Color(0.12, 0.26, 0.34, 0.98)))
		quality_button.pressed.connect(_select_quality_profile.bind(profile))
		settings_box.add_child(quality_button)
		settings_quality_buttons.append(quality_button)
	_add_menu_button(settings_box, "НАЗАД", _show_main_menu)
	_update_settings_labels()

	shop_screen = _make_screen()
	ui_layer.add_child(shop_screen)
	var shop_box := _make_menu_box(shop_screen)
	_add_menu_title(shop_box, "МАГАЗИН ПРОКАЧКИ", "Усиливай бонусы за собранные монеты")
	shop_status_label = Label.new()
	shop_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shop_status_label.add_theme_font_size_override("font_size", 22)
	shop_status_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.20))
	shop_box.add_child(shop_status_label)
	_add_shop_upgrade(shop_box, "magnet", "МАГНИТ", "Увеличивает время действия магнита")
	_add_shop_upgrade(shop_box, "jet", "РЕАКТИВНЫЙ РАНЕЦ", "Увеличивает время полёта")
	_add_shop_upgrade(shop_box, "board", "ХОВЕРБОРД", "Увеличивает время защиты")
	_add_menu_button(shop_box, "НАЗАД", _show_main_menu)
	_update_shop_labels()

	character_screen = _make_screen()
	ui_layer.add_child(character_screen)
	var select_box := VBoxContainer.new()
	select_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	select_box.anchor_left = 0.08
	select_box.anchor_right = 0.92
	select_box.anchor_top = 0.57
	select_box.anchor_bottom = 0.98
	select_box.offset_left = 0
	select_box.offset_right = 0
	select_box.offset_top = 0
	select_box.offset_bottom = -12
	select_box.alignment = BoxContainer.ALIGNMENT_END
	select_box.add_theme_constant_override("separation", 8)
	character_screen.add_child(select_box)
	_add_menu_title(select_box, "ВЫБОР ПЕРСОНАЖА", "Проведи пальцем по герою, чтобы осмотреть его со всех сторон")
	_add_grisha_photo_card(character_screen)
	_add_character_card(select_box, "grisha", "ГРИША", "Доступен", true)
	_add_menu_button(select_box, "ИСПОЛЬЗОВАТЬ ПЕРСОНАЖА", func(): _select_character(selected_character_id))
	_add_menu_button(select_box, "НАЗАД", _show_main_menu)

	pause_screen = _make_screen()
	pause_screen.process_mode = Node.PROCESS_MODE_ALWAYS
	ui_layer.add_child(pause_screen)
	var pause_box := _make_menu_box(pause_screen)
	_add_menu_title(pause_box, "ПАУЗА", "Забег приостановлен")
	_add_menu_button(pause_box, "ПРОДОЛЖИТЬ", _resume_game)
	_add_quality_button(pause_box)
	_add_menu_button(pause_box, "В ГЛАВНОЕ МЕНЮ", _return_to_menu)
	pause_screen.visible = false

	game_over_screen = _make_screen()
	ui_layer.add_child(game_over_screen)
	var over_box := _make_menu_box(game_over_screen)
	_add_menu_title(over_box, "ЗАБЕГ ОКОНЧЕН", "Результат забега")
	game_over_stats_label = Label.new()
	game_over_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game_over_stats_label.add_theme_font_size_override("font_size", 27)
	game_over_stats_label.add_theme_color_override("font_color", Color.WHITE)
	game_over_stats_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	over_box.add_child(game_over_stats_label)
	_add_menu_button(over_box, "ЕЩЁ РАЗ", _restart_run)
	_add_menu_button(over_box, "В ГЛАВНОЕ МЕНЮ", _return_to_menu)
	game_over_screen.visible = false
	_apply_3d_menu_button_styles()

func _make_screen() -> Control:
	var screen := Control.new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_STOP
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.025, 0.045, 0.075, 0.78)
	screen.add_child(backdrop)
	return screen

func _make_menu_box(parent: Control) -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(center)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(540, 0)
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)
	return box

func _add_menu_title(parent: VBoxContainer, heading: String, subtitle: String) -> void:
	var title := Label.new()
	title.text = heading
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 42)
	title.add_theme_color_override("font_color", Color(1.0, 0.78, 0.18))
	parent.add_child(title)
	var sub := Label.new()
	sub.text = subtitle
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 18)
	sub.add_theme_color_override("font_color", Color(0.78, 0.85, 0.92))
	parent.add_child(sub)
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 12
	parent.add_child(spacer)

func _add_menu_button(parent: VBoxContainer, caption: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(0, 62)
	button.add_theme_font_size_override("font_size", 22)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _menu_button_style(Color(0.10, 0.30, 0.48, 0.96)))
	button.add_theme_stylebox_override("hover", _menu_button_style(Color(0.16, 0.45, 0.66, 1.0)))
	button.add_theme_stylebox_override("pressed", _menu_button_style(Color(0.08, 0.22, 0.36, 1.0)))
	button.pressed.connect(callback)
	parent.add_child(button)

func _add_quality_button(parent: VBoxContainer) -> void:
	var button := Button.new()
	button.custom_minimum_size = Vector2(0, 62)
	button.add_theme_font_size_override("font_size", 20)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _menu_button_style(Color(0.12, 0.26, 0.34, 0.98)))
	button.add_theme_stylebox_override("hover", _menu_button_style(Color(0.16, 0.39, 0.48, 1.0)))
	button.add_theme_stylebox_override("pressed", _menu_button_style(Color(0.08, 0.20, 0.28, 1.0)))
	button.pressed.connect(_cycle_quality_profile)
	parent.add_child(button)
	quality_buttons.append(button)
	_update_quality_button_labels()

func _cycle_quality_profile() -> void:
	var levels := ["low", "medium", "high"]
	var current_index := levels.find(quality_profile)
	quality_profile = levels[(current_index + 1) % levels.size()]
	_apply_quality_profile(quality_profile)
	_save_progress()

func _apply_quality_profile(profile: String) -> void:
	quality_profile = profile if profile in ["low", "medium", "high"] else "high"
	var viewport := get_viewport()
	match quality_profile:
		"low":
			viewport.msaa_3d = Viewport.MSAA_DISABLED
			world_environment.glow_enabled = false
			world_environment.fog_density = 0.012
			sun_light.shadow_enabled = false
			pickup_particle_amount = 10
			if jet_trail_left != null:
				jet_trail_left.amount = 18
			if jet_trail_right != null:
				jet_trail_right.amount = 18
		"medium":
			viewport.msaa_3d = Viewport.MSAA_2X
			world_environment.glow_enabled = true
			world_environment.glow_intensity = 0.38
			world_environment.fog_density = 0.009
			sun_light.shadow_enabled = true
			pickup_particle_amount = 16
			if jet_trail_left != null:
				jet_trail_left.amount = 26
			if jet_trail_right != null:
				jet_trail_right.amount = 26
		"high":
			viewport.msaa_3d = Viewport.MSAA_4X
			world_environment.glow_enabled = true
			world_environment.glow_intensity = 0.62
			world_environment.fog_density = 0.008
			sun_light.shadow_enabled = true
			pickup_particle_amount = 22
			if jet_trail_left != null:
				jet_trail_left.amount = 34
			if jet_trail_right != null:
				jet_trail_right.amount = 34
	_update_quality_button_labels()
	_update_settings_labels()

func _update_quality_button_labels() -> void:
	var labels := {"low": "НИЗКАЯ", "medium": "СРЕДНЯЯ", "high": "ВЫСОКАЯ"}
	for button in quality_buttons:
		button.text = "КАЧЕСТВО ГРАФИКИ: " + str(labels.get(quality_profile, "СРЕДНЯЯ"))

func _add_character_card(parent: VBoxContainer, character_id: String, title: String, status: String, available: bool) -> void:
	var button := Button.new()
	button.custom_minimum_size = Vector2(0, 74)
	button.text = title + "     |     " + status
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", 20)
	button.add_theme_color_override("font_color", Color.WHITE if available else Color(0.62, 0.66, 0.70))
	button.add_theme_stylebox_override("normal", _menu_button_style(Color(0.12, 0.22, 0.31, 0.98) if available else Color(0.10, 0.13, 0.17, 0.95)))
	if available:
		button.pressed.connect(func(): _select_character(character_id))
	else:
		button.disabled = true
	parent.add_child(button)

func _add_grisha_photo_card(parent: Control) -> void:
	var frame := PanelContainer.new()
	frame.name = "GrishaPhotoCard"
	frame.anchor_left = 1.0
	frame.anchor_top = 0.13
	frame.anchor_right = 1.0
	frame.anchor_bottom = 0.51
	frame.offset_left = -244
	frame.offset_top = 0
	frame.offset_right = -18
	frame.offset_bottom = 0
	frame.custom_minimum_size = Vector2(226, 0)
	var frame_style := StyleBoxFlat.new()
	frame_style.bg_color = Color(0.035, 0.075, 0.11, 0.96)
	frame_style.border_color = Color(1.0, 0.68, 0.16, 0.98)
	frame_style.set_border_width_all(3)
	frame_style.set_corner_radius_all(14)
	frame_style.content_margin_left = 9
	frame_style.content_margin_right = 9
	frame_style.content_margin_top = 9
	frame_style.content_margin_bottom = 9
	frame.add_theme_stylebox_override("panel", frame_style)
	parent.add_child(frame)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 7)
	frame.add_child(content)
	var heading := Label.new()
	heading.text = "НАСТОЯЩИЙ ГРИША"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 17)
	heading.add_theme_color_override("font_color", Color(1.0, 0.79, 0.27))
	content.add_child(heading)
	var portrait := TextureRect.new()
	portrait.name = "GrishaPortrait"
	portrait.custom_minimum_size = Vector2(196, 220)
	portrait.size_flags_vertical = Control.SIZE_EXPAND_FILL
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var photo_texture := load("res://assets/characters/grisha_photo.webp") as Texture2D
	if photo_texture != null:
		portrait.texture = photo_texture
	else:
		push_error("GRISHA_PHOTO: portrait texture resource is missing")
	content.add_child(portrait)
	var caption := Label.new()
	caption.text = "ПЕРСОНАЖ ИЗ ИГРЫ"
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", 12)
	caption.add_theme_color_override("font_color", Color(0.76, 0.84, 0.91))
	content.add_child(caption)

func _apply_3d_menu_button_styles() -> void:
	for node in ui_layer.find_children("*", "Button", true, false):
		var button := node as Button
		if button == null or button.has_meta("3d_menu_style"):
			continue
		button.set_meta("3d_menu_style", true)
		var caption := button.text.to_upper()
		var base := Color(0.10, 0.39, 0.60, 1.0)
		if "ИГРАТЬ" in caption or "ЕЩЁ РАЗ" in caption or "ПРОДОЛЖИТЬ" in caption:
			base = Color(0.86, 0.30, 0.07, 1.0)
		elif "МАГАЗИН" in caption or "МАГНИТ" in caption or "РАНЕЦ" in caption or "ХОВЕРБОРД" in caption:
			base = Color(0.39, 0.20, 0.68, 1.0)
		elif "ПЕРСОНАЖ" in caption or "ГРИША" in caption or "ИСПОЛЬЗОВАТЬ" in caption:
			base = Color(0.04, 0.49, 0.48, 1.0)
		elif "НАСТРОЙКИ" in caption or "ЗВУК" in caption or "МУЗЫКА" in caption or "КАЧЕСТВО" in caption:
			base = Color(0.10, 0.32, 0.64, 1.0)
		elif "ВЫХОД" in caption:
			base = Color(0.58, 0.13, 0.18, 1.0)
		var normal := _make_3d_button_style(base, Color(1.0, 0.79, 0.34, 0.98), 7)
		var hover := _make_3d_button_style(base.lightened(0.22), Color(1.0, 0.91, 0.58, 1.0), 9)
		var pressed := _make_3d_button_style(base.darkened(0.24), Color(0.65, 0.79, 0.90, 0.95), 2)
		var disabled := _make_3d_button_style(Color(0.12, 0.16, 0.20, 0.95), Color(0.35, 0.42, 0.48, 0.75), 2)
		button.add_theme_stylebox_override("normal", normal)
		button.add_theme_stylebox_override("hover", hover)
		button.add_theme_stylebox_override("pressed", pressed)
		button.add_theme_stylebox_override("focus", hover)
		button.add_theme_stylebox_override("disabled", disabled)
		button.add_theme_color_override("font_hover_color", Color(1.0, 0.97, 0.83))
		button.add_theme_color_override("font_pressed_color", Color.WHITE)
		button.resized.connect(_update_3d_button_pivot.bind(button))
		call_deferred("_update_3d_button_pivot", button)
		button.button_down.connect(_animate_3d_button_down.bind(button))
		button.button_up.connect(_animate_3d_button_up.bind(button))

func _make_3d_button_style(fill: Color, edge: Color, depth: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(13)
	style.border_width_left = 2
	style.border_width_right = 2
	style.border_width_top = 3
	style.border_width_bottom = 3
	style.border_color = edge
	style.shadow_color = Color(0.008, 0.018, 0.035, 0.88)
	style.shadow_size = depth
	style.shadow_offset = Vector2(0, depth)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 7 + depth * 0.25
	style.content_margin_bottom = 7
	return style

func _update_3d_button_pivot(button: Button) -> void:
	if is_instance_valid(button):
		button.pivot_offset = button.size * 0.5

func _animate_3d_button_down(button: Button) -> void:
	if not is_instance_valid(button) or button.disabled:
		return
	var tween := button.create_tween()
	tween.set_trans(Tween.TRANS_BACK)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(button, "scale", Vector2(0.955, 0.925), 0.075)
	tween.parallel().tween_property(button, "modulate", Color(1.12, 1.12, 1.12, 1.0), 0.075)

func _animate_3d_button_up(button: Button) -> void:
	if not is_instance_valid(button):
		return
	var tween := button.create_tween()
	tween.set_trans(Tween.TRANS_BACK)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(button, "scale", Vector2.ONE, 0.15)
	tween.parallel().tween_property(button, "modulate", Color.WHITE, 0.15)

func _menu_button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.corner_radius_top_left = 12
	style.corner_radius_top_right = 12
	style.corner_radius_bottom_left = 12
	style.corner_radius_bottom_right = 12
	style.border_width_left = 2
	style.border_width_right = 2
	style.border_width_top = 2
	style.border_width_bottom = 2
	style.border_color = Color(0.36, 0.64, 0.82, 0.8)
	style.content_margin_left = 18
	style.content_margin_right = 18
	return style


func _try_jump() -> void:
	if ladder_time <= 0.0 and jet_time <= 0.0 and slide_time <= 0.0:
		# A short input buffer makes jumps register even when the swipe lands
		# a few milliseconds before the runner reaches the ground.
		jump_buffer_time = 0.14

func _try_slide() -> void:
	slide_time = 0.8
	animation_lock_time = 0.0
	_play_character_clip(player_animator, "Slide")

func _show_main_menu() -> void:
	get_tree().paused = false
	paused = false
	game_started = false
	_character_drag_active = false
	player.position = Vector3(0, 0, PLAYER_Z)
	player_visual.rotation_degrees = Vector3(0, 180, 0)
	camera.position = Vector3(0, 5.2, 13.0)
	camera.rotation_degrees = Vector3(-15, 0, 0)
	camera.fov = 66
	_play_character_clip(player_animator, "Idle")
	_play_character_clip(chaser_animator, "Idle")
	_set_music_mode("menu")
	menu_screen.visible = true
	character_screen.visible = false
	settings_screen.visible = false
	shop_screen.visible = false
	game_hud.visible = false
	pause_screen.visible = false
	game_over_screen.visible = false

func _show_settings() -> void:
	menu_screen.visible = false
	character_screen.visible = false
	shop_screen.visible = false
	settings_screen.visible = true
	_update_settings_labels()

func _show_shop() -> void:
	menu_screen.visible = false
	character_screen.visible = false
	settings_screen.visible = false
	shop_screen.visible = true
	_update_shop_labels()

func _toggle_sound() -> void:
	sound_enabled = not sound_enabled
	_save_progress()
	_update_settings_labels()

func _toggle_music() -> void:
	music_enabled = not music_enabled
	active_music_mode = ""
	_set_music_mode("menu" if not game_started else "run")
	_save_progress()
	_update_settings_labels()

func _update_settings_labels() -> void:
	if settings_screen == null:
		return
	for child in settings_screen.find_children("*", "Button", true, false):
		if child is Button:
			if child.pressed.is_connected(_toggle_sound):
				child.text = "ЗВУК: " + ("ВКЛ" if sound_enabled else "ВЫКЛ")
			elif child.pressed.is_connected(_toggle_music):
				child.text = "МУЗЫКА: " + ("ВКЛ" if music_enabled else "ВЫКЛ")
	var labels := {"low": "НИЗКОЕ", "medium": "СРЕДНЕЕ", "high": "ВЫСОКОЕ"}
	for index in range(settings_quality_buttons.size()):
		var profile: String = ["low", "medium", "high"][index]
		settings_quality_buttons[index].text = ("✓ " if quality_profile == profile else "") + str(labels[profile])

func _select_quality_profile(profile: String) -> void:
	_apply_quality_profile(profile)
	_save_progress()

func _add_shop_upgrade(parent: VBoxContainer, upgrade_id: String, title: String, description: String) -> void:
	var button := Button.new()
	button.custom_minimum_size = Vector2(0, 72)
	button.add_theme_font_size_override("font_size", 18)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _menu_button_style(Color(0.12, 0.26, 0.34, 0.98)))
	button.pressed.connect(_purchase_upgrade.bind(upgrade_id))
	parent.add_child(button)
	shop_buttons[upgrade_id] = button
	var detail := Label.new()
	detail.text = description
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail.add_theme_font_size_override("font_size", 14)
	detail.add_theme_color_override("font_color", Color(0.78, 0.85, 0.92))
	parent.add_child(detail)

func _upgrade_level(upgrade_id: String) -> int:
	match upgrade_id:
		"magnet": return magnet_upgrade
		"jet": return jet_upgrade
		"board": return board_upgrade
	return 0

func _purchase_upgrade(upgrade_id: String) -> void:
	if upgrade_id not in ["magnet", "jet", "board"]:
		return
	var level := _upgrade_level(upgrade_id)
	var price := 50 + level * 75
	if total_coins < price or level >= 5:
		return
	total_coins -= price
	match upgrade_id:
		"magnet": magnet_upgrade += 1
		"jet": jet_upgrade += 1
		"board": board_upgrade += 1
	_save_progress()
	_update_shop_labels()

func _update_shop_labels() -> void:
	if shop_status_label == null:
		return
	shop_status_label.text = "МОНЕТЫ: %d" % total_coins
	for upgrade_id in ["magnet", "jet", "board"]:
		var level := _upgrade_level(upgrade_id)
		var price := 50 + level * 75
		var title: String = str({"magnet": "МАГНИТ", "jet": "РЕАКТИВНЫЙ РАНЕЦ", "board": "ХОВЕРБОРД"}[upgrade_id])
		var button: Button = shop_buttons[upgrade_id]
		button.text = "%s  •  УРОВЕНЬ %d/5  •  %s" % [title, level, "МАКС." if level >= 5 else "%d МОНЕТ" % price]
		button.disabled = level >= 5 or total_coins < price

func _show_character_select() -> void:
	_character_drag_active = false
	player.position = Vector3(0, 0, 0)
	player_visual.rotation_degrees = Vector3(0, 0, 0)
	camera.position = Vector3(0, 1.65, 7.2)
	camera.look_at(Vector3(0, 1.05, 0), Vector3.UP)
	camera.fov = 43
	_play_character_clip(player_animator, "Idle")
	_play_character_clip(chaser_animator, "Idle")
	menu_screen.visible = false
	character_screen.visible = true
	game_hud.visible = false

func _select_character(character_id: String) -> void:
	selected_character_id = character_id
	_show_main_menu()

func _start_game() -> void:
	get_tree().paused = false
	paused = false
	_reset_run_state()
	game_over = false
	game_over_screen.visible = false
	menu_screen.visible = false
	character_screen.visible = false
	game_hud.visible = true
	game_started = true
	_set_music_mode("run")

func _reset_run_state(spawn_items: bool = true) -> void:
	score = 0
	score_fraction = 0.0
	coins = 0
	run_time = 0.0
	current_speed = BASE_SPEED
	spawn_clock = 0.0
	vertical = 0.0
	jump_velocity = 0.0
	jump_buffer_time = 0.0
	coyote_time = 0.0
	lane_velocity = 0.0
	lane_bank = 0.0
	landing_time = 0.0
	landing_strength = 0.0
	camera_shake_time = 0.0
	camera_shake_strength = 0.0
	slide_time = 0.0
	animation_lock_time = 0.0
	jet_time = 0.0
	if backpack_visual != null:
		backpack_visual.visible = false
	if jet_trail_left != null:
		jet_trail_left.emitting = false
	if jet_trail_right != null:
		jet_trail_right.emitting = false
	magnet_time = 0.0
	board_time = 0.0
	if board_visual != null:
		board_visual.visible = false
	ladder_time = 0.0
	lane = 1
	target_x = LANES[1]
	player.position = Vector3(0, 0, PLAYER_Z)
	player.scale = Vector3.ONE
	chaser.position = Vector3(0, 0, 9.0)
	for item in world_items:
		if is_instance_valid(item):
			item.queue_free()
	world_items.clear()
	if spawn_items:
		_spawn_initial_items()
	# Every new run must begin in the running state, not inherit the previous
	# run's fall, stumble, jetpack or game-over animation.
	_play_character_clip(player_animator, "Run")
	_play_character_clip(chaser_animator, "Run")

func _restart_run() -> void:
	game_over_screen.visible = false
	_start_game()

func _pause_game() -> void:
	if not game_started or game_over or paused:
		return
	paused = true
	pause_screen.visible = true
	if run_music != null:
		run_music.volume_db = -20.0
	get_tree().paused = true

func _resume_game() -> void:
	pause_screen.visible = false
	paused = false
	get_tree().paused = false
	if run_music != null:
		run_music.volume_db = -11.0

func _return_to_menu() -> void:
	# Return in-place instead of reloading the scene. Reloading could re-enter
	# startup/input callbacks while the previous run was still being torn down.
	get_tree().paused = false
	paused = false
	game_started = false
	game_over = false
	for item in world_items:
		if is_instance_valid(item):
			item.queue_free()
	world_items.clear()
	for child in get_children():
		if child.has_meta("debris_fragment") or child.name == "PickupBurst":
			child.queue_free()
	_reset_run_state(false)
	_show_main_menu()

func _quit_game() -> void:
	get_tree().quit()

func _spawn_initial_items() -> void:
	for i in range(8):
		_spawn_pattern(-12.0 - i * 10.0)

func _spawn_pattern(z: float) -> void:
	# Most waves block one lane. Harder waves block two lanes at the same
	# distance, always preserving one completely open route through the yard.
	var blocked_lanes: Array[int] = _roll_blocked_lanes()
	for obstacle_index in range(blocked_lanes.size()):
		# Two-lane waves deliberately combine different reactions: jump one
		# obstacle and slide under the other instead of repeating one hazard.
		var obstacle_kind := rng.randi_range(0, 5)
		if blocked_lanes.size() == 2:
			obstacle_kind = 0 if obstacle_index == 0 else 2
		var obstacle := _make_obstacle(obstacle_kind)
		obstacle.position = Vector3(LANES[blocked_lanes[obstacle_index]], 0, z)
		add_child(obstacle)
		world_items.append(obstacle)

	var safe_lanes: Array[int] = []
	for candidate_lane in range(3):
		if not blocked_lanes.has(candidate_lane):
			safe_lanes.append(candidate_lane)

	# Prefer the open lane nearest the runner's current lane to avoid
	# unnecessary last-second lane changes while retaining a guaranteed route.
	var coin_lane: int = _choose_safe_lane(safe_lanes, lane)
	for i in range(3):
		var coin := _make_coin()
		coin.position = Vector3(LANES[coin_lane], 1.2, z - 2.4 - i * 2.0)
		coin.set_meta("base_height", 1.2)
		add_child(coin)
		world_items.append(coin)

	if rng.randf() < 0.20:
		var roll := rng.randf()
		var pickup_kind := "board" if roll < 0.18 else ("jet" if roll < 0.59 else "magnet")
		var pickup := _make_pickup(pickup_kind)
		pickup.position = Vector3(LANES[coin_lane], 1.3, z - 7.0)
		add_child(pickup)
		world_items.append(pickup)
	elif rng.randf() < 0.12:
		var ladder := _make_ladder_rig()
		ladder.position = Vector3(LANES[coin_lane], 0, z - 8.0)
		add_child(ladder)
		world_items.append(ladder)

func _choose_safe_lane(safe_lanes: Array[int], current_lane: int) -> int:
	if safe_lanes.is_empty():
		return clampi(current_lane, 0, 2)
	var chosen_lane: int = safe_lanes[0]
	for candidate_lane in safe_lanes:
		if absi(candidate_lane - current_lane) < absi(chosen_lane - current_lane):
			chosen_lane = candidate_lane
	return chosen_lane

func _roll_blocked_lanes() -> Array[int]:
	var blocked: Array[int] = []
	var blocked_count := 2 if rng.randf() < 0.28 else 1
	while blocked.size() < blocked_count:
		var candidate := rng.randi_range(0, 2)
		if not blocked.has(candidate):
			blocked.append(candidate)
	return blocked

func _make_obstacle(kind: int) -> Node3D:
	var root := Node3D.new()
	root.set_meta("obstacle", true)
	root.set_meta("obstacle_kind", kind)
	root.set_meta("destructible", kind in [0, 1, 3, 4])
	if kind == 0:
		# Wooden sleeper stack: must be jumped over.
		root.set_meta("required_action", "jump")
		_part(root, Vector3(0, 0.55, 0), Vector3(2.0, 1.1, 0.65), Color(0.55, 0.36, 0.22))
		for x in [-0.7, -0.35, 0, 0.35, 0.7]:
			_part(root, Vector3(x, 0.58, 0.36), Vector3(0.09, 1.0, 0.08), Color(0.72, 0.54, 0.35))
		for y in [0.18, 0.92]:
			for x in [-0.78, 0.78]:
				_part(root, Vector3(x, y, 0.405), Vector3(0.12, 0.12, 0.035), Color(0.24, 0.19, 0.14), true)
	elif kind == 1:
		# Warning barrier: also requires a jump.
		root.set_meta("required_action", "jump")
		_part(root, Vector3(0, 0.55, 0), Vector3(2.1, 1.1, 0.35), Color(0.9, 0.23, 0.08))
		for x in [-0.7, 0.0, 0.7]:
			var stripe := _part(root, Vector3(x, 0.55, 0.2), Vector3(0.45, 1.0, 0.08), Color(1.0, 0.85, 0.16))
			stripe.rotation_degrees.z = -18.0
		for x in [-0.94, 0.94]:
			_part(root, Vector3(x, 0.12, 0.0), Vector3(0.22, 0.20, 0.62), Color(0.18, 0.22, 0.26), false)
	elif kind == 2:
		# Overhead clearance bar: slide underneath; jumping does not help.
		root.set_meta("required_action", "slide")
		_part(root, Vector3(0, 1.65, 0), Vector3(2.1, 0.28, 0.42), Color(0.35, 0.38, 0.40))
		for x in [-0.92, 0.92]:
			_part(root, Vector3(x, 0.95, 0), Vector3(0.14, 1.9, 0.14), Color(0.65, 0.68, 0.7))
	elif kind == 3:
		# Bundled industrial pipes on a low steel cradle; jump over the bundle.
		root.set_meta("required_action", "jump")
		_part(root, Vector3(0, 0.48, 0), Vector3(2.0, 0.18, 0.82), Color(0.22, 0.27, 0.30))
		for row in range(2):
			for col in range(4):
				var pipe := MeshInstance3D.new()
				var pipe_mesh := CylinderMesh.new()
				pipe_mesh.top_radius = 0.19
				pipe_mesh.bottom_radius = 0.19
				pipe_mesh.height = 1.85
				pipe.mesh = pipe_mesh
				pipe.rotation_degrees.z = 90
				pipe.position = Vector3(float(col) * 0.34 - 0.51, 0.68 + float(row) * 0.34, 0.0)
				pipe.material_override = _mat(Color(0.40 + float(col) * 0.035, 0.46, 0.50), 0.78, 0.28)
				root.add_child(pipe)
				for end_sign in [-1.0, 1.0]:
					var collar := MeshInstance3D.new()
					var collar_mesh := TorusMesh.new()
					collar_mesh.inner_radius = 0.16
					collar_mesh.outer_radius = 0.205
					collar_mesh.rings = 16
					collar_mesh.ring_segments = 8
					collar.mesh = collar_mesh
					collar.rotation_degrees.y = 90.0
					collar.position = Vector3(pipe.position.x, pipe.position.y, end_sign * 0.91)
					collar.material_override = _mat(Color(0.20, 0.25, 0.29), 0.86, 0.24)
					root.add_child(collar)
	elif kind == 4:
		# Low concrete cable-protection block with a reflective top edge.
		root.set_meta("required_action", "jump")
		_part(root, Vector3(0, 0.58, 0), Vector3(2.05, 1.16, 0.92), Color(0.42, 0.45, 0.46))
		_part(root, Vector3(0, 1.18, 0), Vector3(2.08, 0.08, 0.96), Color(0.88, 0.68, 0.16))
		for x in [-0.72, -0.24, 0.24, 0.72]:
			_part(root, Vector3(x, 0.62, 0.48), Vector3(0.20, 0.46, 0.035), Color(0.95, 0.82, 0.28))
	else:
		# Hanging chain curtain: low clearance, requiring a slide.
		root.set_meta("required_action", "slide")
		_part(root, Vector3(0, 2.0, 0), Vector3(2.0, 0.18, 0.24), Color(0.24, 0.29, 0.33))
		for x in [-0.82, -0.41, 0.0, 0.41, 0.82]:
			for y in range(5):
				var link := _part(root, Vector3(x, 1.78 - float(y) * 0.27, 0.0), Vector3(0.055, 0.25, 0.055), Color(0.62, 0.66, 0.68), true)
				link.rotation_degrees.z = 18.0 if y % 2 == 0 else -18.0
	# Reflective hazard stripes and a warning lamp make the required action
	# readable from a distance before the player reaches the obstacle.
	for x in [-0.72, 0.0, 0.72]:
		var warning := _part(root, Vector3(x, 1.98 if kind == 2 else 1.16, 0.24), Vector3(0.32, 0.10, 0.055), Color(1.0, 0.78, 0.12), false)
		warning.material_override = _mat(Color(1.0, 0.78, 0.12), 0.12, 0.3)
	var beacon := _part(root, Vector3(0.0, 2.12 if kind == 2 else 1.28, -0.02), Vector3(0.18, 0.18, 0.18), Color(1.0, 0.20, 0.045), true)
	beacon.material_override = _mat(Color(1.0, 0.20, 0.045), 0.1, 0.2)
	return root

func _destroy_obstacle(obstacle: Node3D) -> void:
	var impact_position := obstacle.position + Vector3(0.0, 0.62, 0.0)
	var obstacle_kind := int(obstacle.get_meta("obstacle_kind", 0))
	var debris_color := Color(0.50, 0.32, 0.19)
	if obstacle_kind == 1:
		debris_color = Color(0.92, 0.28, 0.08)
	elif obstacle_kind == 3:
		debris_color = Color(0.42, 0.50, 0.55)
	elif obstacle_kind == 4:
		debris_color = Color(0.48, 0.50, 0.50)
	for index in range(12):
		var fragment := RigidBody3D.new()
		fragment.name = "ObstacleDebris"
		fragment.set_meta("debris_fragment", true)
		fragment.mass = rng.randf_range(0.18, 0.62)
		fragment.linear_damp = 0.22
		fragment.angular_damp = 0.18
		var shard_size := Vector3(rng.randf_range(0.12, 0.34), rng.randf_range(0.10, 0.28), rng.randf_range(0.12, 0.32))
		var shard_mesh := BoxMesh.new()
		shard_mesh.size = shard_size
		var shard_visual := MeshInstance3D.new()
		shard_visual.mesh = shard_mesh
		shard_visual.material_override = _mat(debris_color.darkened(rng.randf_range(0.0, 0.16)), 0.12, 0.78)
		fragment.add_child(shard_visual)
		var collision := CollisionShape3D.new()
		var collision_shape := BoxShape3D.new()
		collision_shape.size = shard_size
		collision.shape = collision_shape
		fragment.add_child(collision)
		add_child(fragment)
		fragment.position = impact_position + Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(-0.15, 0.8), rng.randf_range(-0.48, 0.48))
		fragment.rotation = Vector3(rng.randf_range(-0.7, 0.7), rng.randf_range(0.0, TAU), rng.randf_range(-0.7, 0.7))
		fragment.apply_central_impulse(Vector3(rng.randf_range(-3.8, 3.8), rng.randf_range(2.0, 5.2), rng.randf_range(-2.2, 2.2)))
		fragment.apply_torque_impulse(Vector3(rng.randf_range(-1.8, 1.8), rng.randf_range(-1.8, 1.8), rng.randf_range(-1.8, 1.8)))
		get_tree().create_timer(2.8).timeout.connect(fragment.queue_free)
	_spawn_pickup_burst(impact_position, Color(1.0, 0.66, 0.24))
	_play_pickup_sound("break")
	camera_shake_time = 0.18
	camera_shake_strength = 0.075

func _make_ladder_rig() -> Node3D:
	var root := Node3D.new()
	root.set_meta("ladder_entry", true)
	# Compact maintenance platform with a visible access ladder.
	for x in [-0.62, 0.62]:
		_part(root, Vector3(x, 1.0, 0.0), Vector3(0.10, 2.0, 0.12), Color(0.72, 0.76, 0.79), false)
	for y in range(0, 9):
		_part(root, Vector3(0, 0.18 + float(y) * 0.22, 0.0), Vector3(1.25, 0.07, 0.13), Color(0.88, 0.62, 0.12), false)
	_part(root, Vector3(0, 2.18, -0.75), Vector3(2.5, 0.18, 2.0), Color(0.22, 0.28, 0.32), false)
	for x in [-1.12, 1.12]:
		_part(root, Vector3(x, 2.55, -0.75), Vector3(0.10, 0.72, 0.10), Color(0.92, 0.58, 0.08), false)
	_part(root, Vector3(0, 2.90, -0.75), Vector3(2.35, 0.10, 0.10), Color(0.92, 0.58, 0.08), false)
	return root

func _make_coin() -> Node3D:
	var root := Node3D.new()
	root.set_meta("coin", true)
	var coin_material := _mat(Color(1.0, 0.68, 0.035), 0.82, 0.16)
	coin_material.emission_enabled = true
	coin_material.emission = Color(0.72, 0.32, 0.015)
	coin_material.emission_energy_multiplier = 0.22
	var mesh := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.42
	cylinder.bottom_radius = 0.42
	cylinder.height = 0.14
	cylinder.radial_segments = 48
	cylinder.rings = 4
	mesh.mesh = cylinder
	mesh.material_override = coin_material
	mesh.rotation_degrees.x = 90
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mesh)
	var rim := MeshInstance3D.new()
	var rim_mesh := TorusMesh.new()
	rim_mesh.inner_radius = 0.34
	rim_mesh.outer_radius = 0.43
	rim_mesh.rings = 32
	rim_mesh.ring_segments = 12
	rim.mesh = rim_mesh
	rim.material_override = _mat(Color(1.0, 0.88, 0.30), 0.92, 0.12)
	rim.rotation_degrees.x = 90
	rim.position.z = 0.078
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(rim)
	var back_rim := MeshInstance3D.new()
	var back_rim_mesh := TorusMesh.new()
	back_rim_mesh.inner_radius = 0.34
	back_rim_mesh.outer_radius = 0.405
	back_rim_mesh.rings = 32
	back_rim_mesh.ring_segments = 12
	back_rim.mesh = back_rim_mesh
	back_rim.material_override = _mat(Color(0.78, 0.48, 0.08), 0.88, 0.18)
	back_rim.rotation_degrees.x = 90
	back_rim.position.z = -0.078
	back_rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(back_rim)
	var star := Label3D.new()
	star.text = "★"
	star.font_size = 92
	star.pixel_size = 0.006
	star.position = Vector3(0, 0, 0.083)
	star.rotation_degrees.x = 90
	star.modulate = Color(1.0, 0.91, 0.42)
	star.outline_size = 8
	star.modulate = Color(1.0, 0.96, 0.68)
	star.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	root.add_child(star)
	return root

func _play_coin_pickup_feedback(world_position: Vector3) -> void:
	# Coin-pickup pose has a short protected window so Airborne/Run cannot
	# overwrite the gesture in the same physics tick.
	animation_lock_time = maxf(animation_lock_time, 0.36)
	_play_character_clip(player_animator, "CoinPickup")
	_spawn_pickup_burst(world_position, Color(1.0, 0.78, 0.12))
	_play_pickup_sound("coin")

func _trigger_hoverboard_hit(world_position: Vector3) -> void:
	# A board absorbs one crash, but the character still reacts visibly.
	board_time = 0.0
	if board_visual != null:
		board_visual.visible = false
	animation_lock_time = maxf(animation_lock_time, 0.62)
	_play_character_clip(player_animator, "Stumble")
	_spawn_pickup_burst(world_position, Color(0.05, 0.78, 1.0))
	_play_pickup_sound("board")
	camera_shake_time = maxf(camera_shake_time, 0.22)
	camera_shake_strength = maxf(camera_shake_strength, 0.09)

func _build_music_players() -> void:
	menu_music = AudioStreamPlayer.new()
	menu_music.name = "MenuMusic"
	menu_music.stream = _make_original_music(false)
	menu_music.volume_db = -11.0
	menu_music.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(menu_music)

	run_music = AudioStreamPlayer.new()
	run_music.name = "RunMusic"
	run_music.stream = _make_original_music(true)
	run_music.volume_db = -11.0
	run_music.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(run_music)


func _set_music_mode(mode: String) -> void:
	if active_music_mode == mode:
		return
	active_music_mode = mode
	if menu_music == null or run_music == null:
		return
	menu_music.stop()
	run_music.stop()
	if not music_enabled:
		return
	if mode == "menu":
		menu_music.play()
	elif mode == "run":
		run_music.play()


func _make_original_music(chase_theme: bool) -> AudioStreamWAV:
	# Procedural, original 16-second loop. The menu theme is major and buoyant;
	# the chase theme uses a minor ostinato, driving percussion and rising accents.
	var sample_rate: int = 11025
	var duration: float = 16.0
	var sample_count: int = int(sample_rate * duration)
	var data := PackedByteArray()
	data.resize(sample_count * 2)
	var menu_scale: Array[float] = [261.63, 293.66, 329.63, 392.00, 440.00, 523.25, 493.88, 392.00]
	var chase_scale: Array[float] = [220.00, 261.63, 293.66, 329.63, 392.00, 349.23, 293.66, 261.63]
	var beat_duration: float = 0.5
	for index in range(sample_count):
		var time_sec: float = float(index) / float(sample_rate)
		var beat_position: float = time_sec / beat_duration
		var beat_index: int = int(floor(beat_position))
		var beat_phase: float = fposmod(beat_position, 1.0)
		var bar_step: int = int(floor(beat_position * 2.0)) % 16
		var note_index: int = (bar_step + int(floor(float(bar_step) / 4.0))) % 8
		var melody_frequency: float = chase_scale[note_index] if chase_theme else menu_scale[note_index]
		var melody_gate: float = 1.0 - clampf(fposmod(beat_position * 2.0, 1.0) * 5.0, 0.0, 1.0)
		var melody: float = sin(TAU * melody_frequency * time_sec) * melody_gate * (0.105 if chase_theme else 0.095)
		var bass_frequency: float = melody_frequency * 0.5
		var bass: float = sin(TAU * bass_frequency * time_sec) * 0.12
		var kick: float = 0.0
		if beat_phase < 0.18 and (beat_index % 4 == 0 or (chase_theme and beat_index % 4 == 2)):
			var kick_envelope: float = exp(-beat_phase * 25.0)
			kick = sin(TAU * (58.0 - beat_phase * 90.0) * time_sec) * kick_envelope * (0.34 if chase_theme else 0.25)
		var snare: float = 0.0
		if beat_phase < 0.12 and beat_index % 4 == 2:
			var snare_envelope: float = exp(-beat_phase * 32.0)
			var noise_value: float = sin(float(index) * 12.9898) * sin(float(index) * 78.233)
			snare = noise_value * snare_envelope * (0.16 if chase_theme else 0.09)
		var hat_phase: float = fposmod(beat_position * 2.0, 1.0)
		var hat: float = 0.0
		if hat_phase < 0.10:
			hat = sin(float(index) * 91.7) * exp(-hat_phase * 55.0) * (0.045 if chase_theme else 0.025)
		var accent: float = 0.0
		if chase_theme and bar_step % 8 == 7:
			accent = sin(TAU * melody_frequency * 2.0 * time_sec) * 0.055
		elif not chase_theme and bar_step % 8 == 6:
			accent = sin(TAU * melody_frequency * 1.5 * time_sec) * 0.045
		var mixed: float = clampf((melody + bass + kick + snare + hat + accent) * 0.72, -0.92, 0.92)
		# Tiny fade at both loop edges prevents clicks while preserving the beat.
		var edge_fade: float = minf(1.0, minf(time_sec / 0.035, (duration - time_sec) / 0.035))
		mixed *= maxf(0.0, edge_fade)
		data.encode_s16(index * 2, int(mixed * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = data
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = sample_count
	return stream


func _play_pickup_sound(kind: String) -> void:
	if not sound_enabled:
		return
	# Short synthesized UI/gameplay chime; no external copyrighted audio asset required.
	var sample_rate := 22050
	var duration := 0.24 if kind == "break" else (0.16 if kind == "coin" else 0.28)
	var sample_count := int(sample_rate * duration)
	var samples := PackedByteArray()
	samples.resize(sample_count * 2)
	var start_frequency := 880.0
	var end_frequency := 1320.0
	if kind == "break":
		start_frequency = 170.0
		end_frequency = 72.0
	elif kind == "magnet":
		start_frequency = 440.0
		end_frequency = 740.0
	elif kind == "jet":
		start_frequency = 260.0
		end_frequency = 980.0
	for i in range(sample_count):
		var t := float(i) / float(sample_rate)
		var progress := float(i) / float(sample_count)
		var frequency := lerpf(start_frequency, end_frequency, progress)
		var envelope := (1.0 - progress) * minf(1.0, progress * 18.0)
		var wave := sin(TAU * frequency * t) * envelope * 0.34
		samples.encode_s16(i * 2, int(clampf(wave, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = samples
	var audio := AudioStreamPlayer.new()
	audio.stream = stream
	audio.volume_db = -7.0
	add_child(audio)
	audio.finished.connect(audio.queue_free)
	audio.play()

func _spawn_pickup_burst(world_position: Vector3, tint: Color) -> void:
	var burst := GPUParticles3D.new()
	burst.name = "PickupBurst"
	burst.position = world_position
	burst.amount = pickup_particle_amount
	burst.lifetime = 0.48
	burst.one_shot = true
	burst.explosiveness = 0.92
	burst.emitting = true
	var process_material := ParticleProcessMaterial.new()
	process_material.direction = Vector3(0, 1, 0)
	process_material.spread = 180.0
	process_material.initial_velocity_min = 2.2
	process_material.initial_velocity_max = 5.2
	process_material.gravity = Vector3(0, -3.0, 0)
	process_material.scale_min = 0.045
	process_material.scale_max = 0.11
	process_material.color = tint
	burst.process_material = process_material
	var spark_mesh := SphereMesh.new()
	spark_mesh.radius = 0.055
	spark_mesh.height = 0.11
	var spark_material := StandardMaterial3D.new()
	spark_material.albedo_color = tint
	spark_material.emission_enabled = true
	spark_material.emission = tint
	spark_material.emission_energy_multiplier = 1.8
	spark_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mesh.material = spark_material
	burst.draw_pass_1 = spark_mesh
	add_child(burst)
	burst.finished.connect(burst.queue_free)

func _make_thruster_particles(parent: Node3D, local_position: Vector3, tint: Color, particle_count: int) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.position = local_position
	particles.amount = particle_count
	particles.lifetime = 0.42
	particles.explosiveness = 0.0
	particles.emitting = false
	var process_material := ParticleProcessMaterial.new()
	process_material.direction = Vector3(0, -1, 0)
	process_material.spread = 19.0
	process_material.initial_velocity_min = 3.8
	process_material.initial_velocity_max = 7.2
	process_material.gravity = Vector3(0, -2.2, 0)
	process_material.damping_min = 0.35
	process_material.damping_max = 0.8
	process_material.scale_min = 0.055
	process_material.scale_max = 0.17
	process_material.color = tint
	particles.process_material = process_material
	var flame_mesh := SphereMesh.new()
	flame_mesh.radius = 0.09
	flame_mesh.height = 0.18
	var flame_material := StandardMaterial3D.new()
	flame_material.albedo_color = tint
	flame_material.emission_enabled = true
	flame_material.emission = tint
	flame_material.emission_energy_multiplier = 3.2
	flame_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_mesh.material = flame_material
	particles.draw_pass_1 = flame_mesh
	var core_mesh := SphereMesh.new()
	core_mesh.radius = 0.045
	core_mesh.height = 0.09
	var core_material := StandardMaterial3D.new()
	core_material.albedo_color = Color(1.0, 0.92, 0.62)
	core_material.emission_enabled = true
	core_material.emission = Color(1.0, 0.62, 0.12)
	core_material.emission_energy_multiplier = 4.0
	core_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mesh.material = core_material
	particles.draw_passes = 2
	particles.draw_pass_2 = core_mesh
	parent.add_child(particles)
	return particles

func _make_jetpack_visual() -> Node3D:
	var root := Node3D.new()
	# Compact industrial flight pack, visibly strapped to Grisha's back.
	var shell := _part(root, Vector3(0, 0.0, 0.0), Vector3(0.78, 0.78, 0.34), Color(0.16, 0.21, 0.27), false)
	shell.material_override = _mat(Color(0.16, 0.21, 0.27), 0.58, 0.42)
	var center_panel := _part(root, Vector3(0, 0.02, 0.185), Vector3(0.48, 0.50, 0.045), Color(0.88, 0.36, 0.08), false)
	center_panel.material_override = _mat(Color(0.88, 0.36, 0.08), 0.36, 0.28)
	for side in [-1.0, 1.0]:
		var canister := MeshInstance3D.new()
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = 0.15
		cylinder.bottom_radius = 0.15
		cylinder.height = 0.82
		cylinder.radial_segments = 24
		canister.mesh = cylinder
		canister.position = Vector3(side * 0.29, -0.02, 0.0)
		canister.material_override = _mat(Color(0.42, 0.49, 0.55), 0.82, 0.36)
		root.add_child(canister)
		var nozzle := MeshInstance3D.new()
		var nozzle_mesh := CylinderMesh.new()
		nozzle_mesh.top_radius = 0.09
		nozzle_mesh.bottom_radius = 0.17
		nozzle_mesh.height = 0.20
		nozzle_mesh.radial_segments = 20
		nozzle.mesh = nozzle_mesh
		nozzle.position = Vector3(side * 0.29, -0.48, 0.0)
		nozzle.material_override = _mat(Color(0.12, 0.15, 0.19), 0.88, 0.48)
		root.add_child(nozzle)
		for y in [-0.30, 0.30]:
			_part(root, Vector3(side * 0.43, y, 0.02), Vector3(0.10, 0.12, 0.42), Color(0.08, 0.11, 0.15), false)
	return root

func _make_hoverboard_visual() -> Node3D:
	var root := Node3D.new()
	var deck := _part(root, Vector3(0, 0, 0), Vector3(0.82, 0.10, 1.48), Color(0.08, 0.72, 0.95), false)
	deck.material_override = _mat(Color(0.08, 0.72, 0.95), 0.48, 0.24)
	var nose := _part(root, Vector3(0, 0.015, -0.62), Vector3(0.62, 0.08, 0.22), Color(1.0, 0.48, 0.08), false)
	nose.material_override = _mat(Color(1.0, 0.48, 0.08), 0.28, 0.28)
	for x in [-0.29, 0.29]:
		var wheel := MeshInstance3D.new()
		var wheel_mesh := CylinderMesh.new()
		wheel_mesh.top_radius = 0.105
		wheel_mesh.bottom_radius = 0.105
		wheel_mesh.height = 0.11
		wheel.mesh = wheel_mesh
		wheel.position = Vector3(x, -0.09, 0.35)
		wheel.rotation_degrees.z = 90
		wheel.material_override = _mat(Color(0.035, 0.045, 0.06), 0.05, 0.78)
		root.add_child(wheel)
	return root

func _make_pickup(kind: String) -> Node3D:
	var root := Node3D.new()
	root.set_meta("pickup", kind)
	if kind == "board":
		var deck := _part(root, Vector3(0, 0, 0), Vector3(0.62, 0.12, 1.05), Color(0.05, 0.72, 0.96), false)
		deck.material_override = _mat(Color(0.05, 0.72, 0.96), 0.5, 0.22)
		_part(root, Vector3(0, 0.09, -0.30), Vector3(0.42, 0.035, 0.22), Color(1.0, 0.52, 0.08), false)
		for x in [-0.24, 0.24]:
			var wheel := MeshInstance3D.new()
			var wheel_mesh := CylinderMesh.new()
			wheel_mesh.top_radius = 0.09
			wheel_mesh.bottom_radius = 0.09
			wheel_mesh.height = 0.10
			wheel.mesh = wheel_mesh
			wheel.position = Vector3(x, -0.10, 0.25)
			wheel.rotation_degrees.z = 90
			wheel.material_override = _mat(Color(0.04, 0.05, 0.07), 0.02, 0.8)
			root.add_child(wheel)
	elif kind == "magnet":
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.20
		torus.outer_radius = 0.34
		ring.mesh = torus
		ring.material_override = _mat(Color(0.12, 0.78, 1.0), 0.62, 0.2)
		root.add_child(ring)
		_part(root, Vector3(-0.27, -0.05, 0), Vector3(0.16, 0.42, 0.22), Color(0.92, 0.18, 0.22))
		_part(root, Vector3(0.27, -0.05, 0), Vector3(0.16, 0.42, 0.22), Color(0.92, 0.18, 0.22))
		_part(root, Vector3(-0.27, 0.20, 0), Vector3(0.16, 0.12, 0.22), Color(0.12, 0.78, 1.0))
		_part(root, Vector3(0.27, 0.20, 0), Vector3(0.16, 0.12, 0.22), Color(0.12, 0.78, 1.0))
	else:
		_part(root, Vector3(0, 0, 0.18), Vector3(0.52, 0.62, 0.24), Color(0.95, 0.43, 0.07))
		_part(root, Vector3(0, 0.34, 0.18), Vector3(0.42, 0.16, 0.22), Color(0.18, 0.22, 0.26))
		for side in [-1.0, 1.0]:
			_part(root, Vector3(side * 0.32, -0.12, 0.18), Vector3(0.18, 0.48, 0.22), Color(0.62, 0.68, 0.72))
			var flame := MeshInstance3D.new()
			var cone := CylinderMesh.new()
			cone.top_radius = 0.035
			cone.bottom_radius = 0.13
			cone.height = 0.42
			flame.mesh = cone
			flame.position = Vector3(side * 0.32, -0.48, 0.18)
			flame.material_override = _mat(Color(1.0, 0.34, 0.035), 0.05, 0.24)
			root.add_child(flame)
	root.scale = Vector3.ONE * 0.92
	return root

func _process(delta: float) -> void:
	if not game_started or paused:
		return
	if game_over:
		return
	if fps_label != null:
		var fps := Engine.get_frames_per_second()
		fps_label.text = "FPS %d" % fps
		fps_label.modulate = Color(0.55, 1.0, 0.62) if fps >= 55 else (Color(1.0, 0.78, 0.28) if fps >= 40 else Color(1.0, 0.38, 0.32))
	run_time += delta
	_advance_track(delta)
	score_fraction += delta * 12.0
	if score_fraction >= 1.0:
		var gained := int(score_fraction)
		score += gained
		score_fraction -= gained
	current_speed = minf(MAX_SPEED, BASE_SPEED + run_time * 0.22)
	spawn_clock += delta
	if spawn_clock > 1.35:
		spawn_clock = 0.0
		_spawn_pattern(-88.0)
	for item in world_items.duplicate():
		item.position.z += current_speed * delta
		# Only collectibles animate in place. Rotating the whole obstacle/ladder root
		# caused access ladders and their platforms to spin as they approached.
		if item.has_meta("coin"):
			var spin_phase := run_time * 4.2 + float(item.get_instance_id() % 17) * 0.21
			item.rotation.y = spin_phase
			item.position.y = float(item.get_meta("base_height", 1.2)) + sin(run_time * 3.8 + float(item.get_instance_id() % 13)) * 0.075
		elif item.has_meta("pickup"):
			item.rotate_y(delta * 1.8)
		if item.position.z > 9.0:
			world_items.erase(item)
			item.queue_free()
			continue
		if item.position.z > PLAYER_Z - 1.0 and item.position.z < PLAYER_Z + 1.0 and abs(item.position.x - player.position.x) < 1.0:
			if item.has_meta("ladder_entry"):
				ladder_time = 3.2
				vertical = 0.0
				jump_velocity = 0.0
				world_items.erase(item)
				item.queue_free()
			elif item.has_meta("pickup"):
				var type: String = item.get_meta("pickup")
				if type == "board":
					board_time = 12.0 + float(board_upgrade) * 2.0
					board_visual.visible = true
					_spawn_pickup_burst(item.global_position, Color(0.05, 0.78, 1.0))
					_play_pickup_sound("board")
				elif type == "jet":
					jet_time = 6.0 + float(jet_upgrade) * 1.0
					if backpack_visual != null:
						backpack_visual.visible = true
					if jet_trail_left != null:
						jet_trail_left.emitting = true
					if jet_trail_right != null:
						jet_trail_right.emitting = true
					_play_character_clip(player_animator, "JetpackFlight")
					_spawn_pickup_burst(item.global_position, Color(1.0, 0.38, 0.06))
					_play_pickup_sound("jet")
				else:
					magnet_time = 8.0 + float(magnet_upgrade) * 1.5
					_spawn_pickup_burst(item.global_position, Color(0.12, 0.78, 1.0))
					_play_pickup_sound("magnet")
				world_items.erase(item)
				item.queue_free()
			elif item.has_meta("coin"):
				coins += 1
				total_coins += 1
				_save_progress()
				_update_shop_labels()
				_play_coin_pickup_feedback(item.global_position)
				world_items.erase(item)
				item.queue_free()
			elif jet_time <= 0.0 and ladder_time <= 0.0 and item.has_meta("obstacle"):
				var required_action: String = str(item.get_meta("required_action", "jump"))
				var successful_jump := required_action == "jump" and vertical >= 0.95
				var failed_jump := required_action == "jump" and not successful_jump
				var failed_slide := required_action == "slide" and slide_time <= 0.0
				if successful_jump and bool(item.get_meta("destructible", false)):
					_destroy_obstacle(item)
					world_items.erase(item)
					item.queue_free()
				elif failed_jump or failed_slide:
					if board_time > 0.0:
						_trigger_hoverboard_hit(player.global_position)
						world_items.erase(item)
						item.queue_free()
					else:
						_finish_run()
	if magnet_time > 0.0:
		magnet_time = maxf(0.0, magnet_time - delta)
		for item in world_items:
			if item.has_meta("coin") and abs(item.position.z - PLAYER_Z) < 9.0:
				item.position.x = lerpf(item.position.x, player.position.x, delta * 2.2)
	if jet_time > 0.0:
		jet_time = maxf(0.0, jet_time - delta)
		if jet_time <= 0.0:
			# Retract the pack and exhausts together when powered flight expires.
			if backpack_visual != null:
				backpack_visual.visible = false
			if jet_trail_left != null:
				jet_trail_left.emitting = false
			if jet_trail_right != null:
				jet_trail_right.emitting = false
			# Ease out of powered flight with a small downward velocity instead of freezing mid-air.
			jump_velocity = -1.6
			_play_character_clip(player_animator, "Airborne")
	if board_time > 0.0:
		board_time = maxf(0.0, board_time - delta)
		board_visual.visible = board_time > 0.0
	if board_visual != null:
		if board_time > 0.0:
			# Subtle hover suspension and responsive banking sell the ride
			# without changing the runner's collision capsule or lane position.
			board_visual.position.y = -0.13 + sin(run_time * 9.0) * 0.045
			board_visual.rotation.z = sin(run_time * 5.0) * 0.055
		else:
			board_visual.position.y = -0.13
			board_visual.rotation = Vector3.ZERO
	if jet_trail_left != null:
		jet_trail_left.emitting = jet_time > 0.0
	if jet_trail_right != null:
		jet_trail_right.emitting = jet_time > 0.0
	if magnet_field != null:
		magnet_field.visible = magnet_time > 0.0
		if magnet_time > 0.0:
			magnet_field.rotation.y += delta * 2.8
	if camera_shake_time > 0.0:
		camera_shake_time = maxf(0.0, camera_shake_time - delta)
		var shake_fade := camera_shake_time / 0.18
		camera.position.y = 5.2 + sin(run_time * 78.0) * camera_shake_strength * shake_fade
		camera.rotation_degrees.z = sin(run_time * 64.0) * camera_shake_strength * 18.0 * shake_fade
	else:
		camera.position.y = lerpf(camera.position.y, 5.2, 1.0 - exp(-9.0 * delta))
		camera.rotation_degrees.z = lerpf(camera.rotation_degrees.z, 0.0, 1.0 - exp(-9.0 * delta))
	_animate_runners()
	_update_hud()

func _animate_runners() -> void:
	var phase := run_time * (8.5 + current_speed * 0.12)
	var stride := sin(phase) * 0.62
	var arm_swing := cos(phase) * 0.48
	if ladder_time > 0.0:
		# Reach upward while climbing, then settle into a balanced platform stance.
		var climb_phase := run_time * 10.0
		for i in range(player_arms.size()):
			player_arms[i].rotation.x = -1.15 + sin(climb_phase + float(i) * PI) * 0.28
			player_arms[i].rotation.z = (0.28 if i == 0 else -0.28)
		for i in range(player_legs.size()):
			player_legs[i].rotation.x = sin(climb_phase + float(i) * PI) * 0.42
			player_legs[i].rotation.z = 0.0
	elif jet_time > 0.0:
		for i in range(player_arms.size()):
			player_arms[i].rotation.x = -0.95
			player_arms[i].rotation.z = 0.0
		for i in range(player_legs.size()):
			player_legs[i].rotation.x = 0.25
			player_legs[i].rotation.z = 0.0
	else:
		for i in range(player_legs.size()):
			player_legs[i].rotation.x = stride if i == 0 else -stride
			player_legs[i].rotation.z = 0.0
		for i in range(player_arms.size()):
			player_arms[i].rotation.x = arm_swing if i == 0 else -arm_swing
			player_arms[i].rotation.z = 0.0
	var chase_phase := phase * 1.08 + 0.6
	for i in range(chaser_legs.size()):
		chaser_legs[i].rotation.x = sin(chase_phase) * 0.58 * (1.0 if i == 0 else -1.0)
	for i in range(chaser_arms.size()):
		chaser_arms[i].rotation.x = cos(chase_phase) * 0.44 * (1.0 if i == 0 else -1.0)

func _update_hud() -> void:
	if hud == null:
		return
	var multiplier := 1 + int(run_time / 30.0)
	hud.text = "ОЧКИ  %06d\nМНОЖИТЕЛЬ  x%d" % [score, multiplier]
	if hud_coin_label != null:
		hud_coin_label.text = "★  %d" % coins
	if hud_power_label != null:
		var active_powerups: Array[String] = []
		if board_time > 0.0:
			active_powerups.append("ХОВЕРБОРД  %.1fс" % board_time)
		if ladder_time > 0.0:
			active_powerups.append("ПОДЪЁМ  %.1fс" % ladder_time)
		hud_power_label.text = "\n".join(active_powerups)

func _finish_run() -> void:
	if game_over:
		return
	_play_character_clip(player_animator, "GameOverFall")
	_play_character_clip(chaser_animator, "Chase")
	game_over = true
	var previous_best := best_score
	var is_new_record := score > previous_best
	best_score = maxi(best_score, score)
	if game_over_stats_label != null:
		var record_line := "НОВЫЙ РЕКОРД!" if is_new_record else "ЛУЧШИЙ РЕЗУЛЬТАТ: %06d" % previous_best
		game_over_stats_label.text = "ОЧКИ: %06d\nМОНЕТЫ: %d\n%s" % [score, coins, record_line]
	_save_progress()
	game_hud.visible = false
	game_over_screen.visible = true

func _load_progress() -> void:
	var data := ConfigFile.new()
	if data.load("user://grisha_progress.cfg") == OK:
		best_score = int(data.get_value("stats", "best_score", 0))
		total_coins = int(data.get_value("wallet", "coins", 0))
		magnet_upgrade = int(data.get_value("upgrades", "magnet", 0))
		jet_upgrade = int(data.get_value("upgrades", "jet", 0))
		board_upgrade = int(data.get_value("upgrades", "board", 0))
		quality_profile = str(data.get_value("settings", "quality_profile", "high"))
		sound_enabled = bool(data.get_value("settings", "sound_enabled", true))
		music_enabled = bool(data.get_value("settings", "music_enabled", true))
	_sanitize_progress()

func _sanitize_progress() -> void:
	# Defend persistent progression from truncated, edited or corrupted save data.
	best_score = maxi(0, best_score)
	total_coins = maxi(0, total_coins)
	magnet_upgrade = clampi(magnet_upgrade, 0, 5)
	jet_upgrade = clampi(jet_upgrade, 0, 5)
	board_upgrade = clampi(board_upgrade, 0, 5)
	if quality_profile not in ["low", "medium", "high"]:
		quality_profile = "high"

func _save_progress() -> void:
	var data := ConfigFile.new()
	data.set_value("stats", "best_score", best_score)
	data.set_value("wallet", "coins", total_coins)
	data.set_value("upgrades", "magnet", magnet_upgrade)
	data.set_value("upgrades", "jet", jet_upgrade)
	data.set_value("upgrades", "board", board_upgrade)
	data.set_value("settings", "quality_profile", quality_profile)
	data.set_value("settings", "sound_enabled", sound_enabled)
	data.set_value("settings", "music_enabled", music_enabled)
	data.save("user://grisha_progress.cfg")

func _input(event: InputEvent) -> void:
	if not game_started and character_screen != null and character_screen.visible:
		if event is InputEventScreenTouch:
			if event.pressed and event.position.y < get_viewport().get_visible_rect().size.y * 0.57:
				_character_drag_active = true
				_character_drag_last = event.position
			elif not event.pressed:
				_character_drag_active = false
		elif event is InputEventScreenDrag and _character_drag_active:
			var drag_delta: Vector2 = event.position - _character_drag_last
			player_visual.rotate_y(-drag_delta.x * 0.012)
			_character_drag_last = event.position
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and event.position.y < get_viewport().get_visible_rect().size.y * 0.57:
				_character_drag_active = true
				_character_drag_last = event.position
			else:
				_character_drag_active = false
		elif event is InputEventMouseMotion and _character_drag_active:
			var mouse_delta: Vector2 = event.position - _character_drag_last
			player_visual.rotate_y(-mouse_delta.x * 0.012)
			_character_drag_last = event.position
		return
	if not game_started or paused:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if game_over:
				_restart_run()
				return
			_touch_start = event.position
			_touch_tracking = true
			_swipe_consumed = false
		else:
			# Some Android devices deliver a short swipe mainly as touch press/release.
			if _touch_tracking and not _swipe_consumed:
				_process_swipe(event.position - _touch_start)
			_touch_tracking = false
			_swipe_consumed = false
	elif event is InputEventScreenDrag and _touch_tracking:
		var drag_delta: Vector2 = event.position - _touch_start
		if not _swipe_consumed and _is_swipe_action_ready(drag_delta):
			_process_swipe(drag_delta)
			_swipe_consumed = true
	elif event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_LEFT: _change_lane(-1)
			KEY_RIGHT: _change_lane(1)
			KEY_SPACE: _try_jump()

var _touch_start := Vector2.ZERO
var _touch_tracking := false
var _swipe_consumed := false

func _is_swipe_action_ready(delta: Vector2) -> bool:
	# Use the threshold for the dominant axis. A short vertical drag must not
	# be consumed as a swipe before it reaches the jump/slide threshold.
	if absf(delta.x) > absf(delta.y):
		return absf(delta.x) >= 48.0
	return absf(delta.y) >= 65.0

func _process_swipe(delta: Vector2) -> void:
	if absf(delta.x) > absf(delta.y) and absf(delta.x) >= 48.0:
		_change_lane(1 if delta.x > 0.0 else -1)
	elif delta.y <= -65.0:
		_try_jump()
	elif delta.y >= 65.0:
		_try_slide()

func _physics_process(delta: float) -> void:
	if not game_started or game_over or paused:
		return

	# Lateral movement is simulated on the fixed physics clock. A damped
	# spring gives lane changes acceleration and a clean settle without
	# frame-rate-dependent lerp or abrupt snapping.
	var lane_error := target_x - player.position.x
	var lane_acceleration := lane_error * LANE_SPRING_STRENGTH - lane_velocity * LANE_SPRING_DAMPING
	lane_velocity = clampf(lane_velocity + lane_acceleration * delta, -LANE_MAX_SPEED, LANE_MAX_SPEED)
	player.position.x += lane_velocity * delta
	if absf(lane_error) < 0.018 and absf(lane_velocity) < 0.12:
		player.position.x = target_x
		lane_velocity = 0.0
	lane_bank = lerpf(lane_bank, clampf(-lane_velocity * 0.026, -0.22, 0.22), 1.0 - exp(-12.0 * delta))
	if player_visual != null:
		player_visual.rotation.z = lane_bank
	chaser.position.x = lerpf(chaser.position.x, player.position.x, 1.0 - exp(-3.2 * delta))
	chaser.position.z = lerpf(chaser.position.z, 8.0 if game_over else 9.0, 1.0 - exp(-3.0 * delta))
	camera.position.x = lerpf(camera.position.x, player.position.x * 0.18, 1.0 - exp(-4.2 * delta))

	jump_buffer_time = maxf(0.0, jump_buffer_time - delta)
	if vertical <= 0.05 and jump_velocity <= 0.0 and ladder_time <= 0.0 and jet_time <= 0.0:
		coyote_time = 0.10
	else:
		coyote_time = maxf(0.0, coyote_time - delta)
	if jump_buffer_time > 0.0 and coyote_time > 0.0 and slide_time <= 0.0 and ladder_time <= 0.0 and jet_time <= 0.0:
		jump_velocity = JUMP_LAUNCH_SPEED
		jump_buffer_time = 0.0
		coyote_time = 0.0
		landing_time = 0.0
		animation_lock_time = 0.18
		_play_character_clip(player_animator, "JumpTakeoff")

	if ladder_time > 0.0:
		ladder_time = maxf(0.0, ladder_time - delta)
		vertical = lerpf(vertical, 2.25 if ladder_time > 0.35 else 0.0, 1.0 - exp(-4.2 * delta))
		jump_velocity = 0.0
	elif jet_time > 0.0:
		vertical = lerpf(vertical, 1.4, 1.0 - exp(-8.5 * delta))
		jump_velocity = 0.0
	elif landing_time > 0.0:
		# Keep the landing pose alive for its full recovery window; the root is already
		# grounded, while the rig and body squash blend back into the run cycle.
		landing_time = maxf(0.0, landing_time - delta)
		vertical = lerpf(vertical, 0.0, 1.0 - exp(-15.0 * delta))
	elif vertical > 0.0 or jump_velocity > 0.0:
		# Semi-implicit integration is stable at the fixed 60 Hz physics rate.
		jump_velocity -= JUMP_GRAVITY * delta
		vertical += jump_velocity * delta
		if vertical <= 0.0 and jump_velocity < 0.0:
			landing_strength = clampf(absf(jump_velocity) / JUMP_LAUNCH_SPEED, 0.25, 1.0)
			vertical = 0.0
			jump_velocity = 0.0
			landing_time = 0.18 + landing_strength * 0.10
			animation_lock_time = landing_time
			_play_character_clip(player_animator, "Landing")
		elif vertical > 0.25 and animation_lock_time <= 0.0:
			_play_character_clip(player_animator, "Airborne")
	player.position.y = vertical
	if slide_time > 0.0:
		slide_time = maxf(0.0, slide_time - delta)
		player.scale.y = lerpf(player.scale.y, 0.55, 1.0 - exp(-20.0 * delta))
	elif landing_time > 0.0:
		var squash := 1.0 - sin((landing_time / 0.24) * PI) * 0.10 * landing_strength
		player.scale.y = lerpf(player.scale.y, squash, 1.0 - exp(-22.0 * delta))
	else:
		player.scale.y = lerpf(player.scale.y, 1.0, 1.0 - exp(-13.0 * delta))

	# Return to the looping run cycle only after the landing recovery finishes.
	if animation_lock_time > 0.0:
		animation_lock_time = maxf(0.0, animation_lock_time - delta)
	elif vertical <= 0.05 and landing_time <= 0.0 and slide_time <= 0.0 and jet_time <= 0.0 and ladder_time <= 0.0:
		_play_character_clip(player_animator, "Run")

func _change_lane(direction: int) -> void:
	var previous_lane := lane
	lane = clampi(lane + direction, 0, 2)
	if lane != previous_lane:
		target_x = LANES[lane]
		animation_lock_time = 0.22
		_play_character_clip(player_animator, "LaneChange")

func _box(pos: Vector3, size: Vector3, color: Color, metallic: float = 0.15) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.position = pos
	mesh.material_override = _mat(color, metallic)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh

func _part(parent: Node3D, pos: Vector3, size: Vector3, color: Color, sphere: bool = false) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	if sphere:
		var ball := SphereMesh.new()
		ball.radius = maxf(size.x, maxf(size.y, size.z)) * 0.5
		ball.height = ball.radius * 2.0
		mesh.mesh = ball
	else:
		var box := BoxMesh.new()
		box.size = size
		mesh.mesh = box
	mesh.position = pos
	mesh.material_override = _mat(color)
	# The procedural yard contains many small static pieces. Their individual
	# shadow maps are expensive on mobile and add little at runner camera distance.
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)
	return mesh

func _mat(color: Color, metallic: float = 0.05, roughness: float = 0.65) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material

func _text3d(parent: Node3D, value: String, pos: Vector3, size: float, color: Color) -> void:
	var label := Label3D.new()
	label.text = value
	label.position = pos
	label.font_size = 64
	label.pixel_size = size / 64.0
	label.modulate = color
	label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	parent.add_child(label)