extends Node3D
class_name GrishaObstacleGenerator

signal obstacle_hit
signal coin_collected
signal powerup_collected(kind: String)

@export var spawn_distance: float = 25.0
@export var despawn_distance: float = -14.0
@export var base_speed: float = 10.0
@export var spawn_interval_min: float = 1.45
@export var spawn_interval_max: float = 2.1

var _timer := 0.9
var _rng := RandomNumberGenerator.new()
var _active := true
var _spawn_count := 0
var _animation_clock := 0.0
var _last_pattern := -1
var _same_pattern_streak := 0
var _coin_mesh: CylinderMesh
var _coin_material: StandardMaterial3D
var _coin_collision_shape: SphereShape3D
var _powerup_mesh: SphereMesh
var _powerup_collision_shape: SphereShape3D
var _powerup_materials: Dictionary = {}
var _obstacle_mesh_cache: Dictionary = {}
var _obstacle_material_cache: Dictionary = {}
var _obstacle_collision_cache: Dictionary = {}
var _hazard_plate_mesh_cache: Dictionary = {}
var _pickup_particle_material_cache: Dictionary = {}
var _pickup_spark_mesh_cache: Dictionary = {}
var _hazard_plate_material: StandardMaterial3D
var current_map := 0

func _ready() -> void:
	_rng.randomize()
	# Coin visuals and collision geometry are identical for every pickup.
	# Reuse immutable resources instead of allocating meshes/materials per coin.
	_coin_mesh = CylinderMesh.new()
	_coin_mesh.top_radius = 0.28
	_coin_mesh.bottom_radius = 0.28
	_coin_mesh.height = 0.09
	_coin_mesh.radial_segments = 20
	_coin_material = StandardMaterial3D.new()
	_coin_material.albedo_color = Color(1.0, 0.72, 0.12)
	_coin_material.metallic = 0.78
	_coin_material.roughness = 0.24
	_coin_material.emission_enabled = true
	_coin_material.emission = Color(0.9, 0.48, 0.06)
	_coin_material.emission_energy_multiplier = 0.22
	_coin_collision_shape = SphereShape3D.new()
	_coin_collision_shape.radius = 0.42
	_powerup_mesh = SphereMesh.new()
	_powerup_mesh.radius = 0.42
	_powerup_mesh.height = 0.84
	_powerup_mesh.radial_segments = 24
	_powerup_collision_shape = SphereShape3D.new()
	_powerup_collision_shape.radius = 0.58
	_hazard_plate_material = StandardMaterial3D.new()
	_hazard_plate_material.albedo_color = Color(1.0, 0.68, 0.12)
	_hazard_plate_material.metallic = 0.28
	_hazard_plate_material.roughness = 0.32
	_hazard_plate_material.emission_enabled = true
	_hazard_plate_material.emission = Color(0.55, 0.22, 0.015)
	_hazard_plate_material.emission_energy_multiplier = 0.35

func _process(delta: float) -> void:
	if not _active:
		return
	_animation_clock += delta
	_timer -= delta
	if _timer <= 0.0:
		_spawn_pattern()
		# Keep world-space gaps readable as the runner accelerates. The old fixed
		# interval made obstacles drift farther apart at high speed, reducing challenge.
		var speed_ratio := inverse_lerp(10.0, 19.0, base_speed)
		var target_interval := lerpf(1.95, 1.30, speed_ratio)
		_timer = _rng.randf_range(maxf(1.12, target_interval - 0.12), target_interval + 0.12)

	for item in get_children():
		item.position.x -= base_speed * delta
		if item.name == "Coin" or item.name.begins_with("Powerup_"):
			if item.get_child_count() > 0:
				item.get_child(0).rotation.y += delta * (4.8 if item.name == "Coin" else 2.4)
				var base_height := float(item.get_meta("base_height", item.position.y))
				var phase := float(item.get_meta("float_phase", 0.0))
				var amplitude := 0.10 if item.name == "Coin" else 0.18
				var frequency := 3.4 if item.name == "Coin" else 2.1
				item.position.y = base_height + sin(_animation_clock * frequency + phase) * amplitude
		if item.position.x < despawn_distance:
			item.queue_free()

func set_run_active(value: bool) -> void:
	_active = value

func set_map(map_id: int) -> void:
	current_map = clampi(map_id, 0, 2)

func set_difficulty_speed(value: float) -> void:
	base_speed = clampf(value, 7.0, 22.0)

func reset() -> void:
	# Detach immediately so a restarted run never counts or moves stale pickups.
	for item in get_children():
		remove_child(item)
		item.queue_free()
	_timer = 0.8
	_spawn_count = 0
	_last_pattern = -1
	_same_pattern_streak = 0
	_active = true
	base_speed = 10.0

func _spawn_pattern() -> void:
	_spawn_count += 1
	# Avoid repeating the same silhouette too often; a short streak cap keeps
	# procedural runs varied without relying on unfair random obstacle walls.
	var pattern := _rng.randi_range(0, 5)
	# Every sixth encounter introduces a high clearance gate: the player must slide,
	# not jump. The fixed cadence teaches the new action before difficulty ramps.
	if _spawn_count % 6 == 0:
		pattern = 6
	if pattern == _last_pattern:
		_same_pattern_streak += 1
	else:
		_same_pattern_streak = 0
	if _same_pattern_streak >= 2:
		pattern = (pattern + _rng.randi_range(1, 4)) % 6
		_same_pattern_streak = 0
	_last_pattern = pattern

	var obstacle_x := spawn_distance
	if pattern == 6:
		_spawn_overhead_barrier(obstacle_x)
	else:
		var is_tall := pattern == 4
		_spawn_obstacle(obstacle_x, is_tall)

	# Coin formations communicate jump timing: low trails are safe approach
	# rewards, while raised arcs reward clearing the obstacle.
	match pattern:
		1:
			_spawn_coin_line(obstacle_x + 3.2, 5, 0.92)
		2:
			_spawn_coin_arc(obstacle_x - 0.8, 5, 1.45, 0.42)
		3:
			_spawn_coin_line(obstacle_x + 4.0, 4, 1.05)
		4:
			_spawn_coin_arc(obstacle_x - 1.0, 6, 1.65, 0.52)
		5:
			_spawn_coin_line(obstacle_x + 2.2, 3, 0.78)
		6:
			# Low reward trail encourages committing to the slide under the gate.
			_spawn_coin_line(obstacle_x + 3.2, 4, 0.72)

	# Power-ups are deliberately spaced farther apart than coin formations.
	if _spawn_count % 8 == 0:
		_spawn_powerup(obstacle_x + 8.0, "jetpack" if _spawn_count % 16 == 0 else "boots")

func _spawn_overhead_barrier(world_x: float) -> void:
	var gate := Area3D.new()
	gate.name = "Overhead_Slide_Gate"
	gate.position = Vector3(world_x, 1.68, 0.0)
	gate.collision_layer = 0
	gate.collision_mask = 1
	var beam := MeshInstance3D.new()
	var beam_mesh := BoxMesh.new()
	beam_mesh.size = Vector3(1.72, 0.44, 1.0)
	beam.mesh = beam_mesh
	beam.material_override = _get_obstacle_material(true)
	gate.add_child(beam)
	var warning := MeshInstance3D.new()
	warning.name = "Slide_Warning_Stripe"
	var stripe_mesh := BoxMesh.new()
	stripe_mesh.size = Vector3(1.42, 0.10, 0.035)
	warning.mesh = stripe_mesh
	warning.material_override = _hazard_plate_material
	warning.position = Vector3(0.0, -0.08, 0.52)
	gate.add_child(warning)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.72, 0.46, 1.0)
	collision.shape = shape
	gate.add_child(collision)
	gate.body_entered.connect(_on_obstacle_body_entered)
	add_child(gate)

func _spawn_coin_arc(start_x: float, count: int, base_height: float, peak: float) -> void:
	for index in range(count):
		var coin := Area3D.new()
		coin.name = "Coin"
		var t := float(index) / float(maxi(1, count - 1))
		var arc_height := sin(t * PI) * peak
		coin.position = Vector3(start_x + float(index) * 1.05, base_height + arc_height, 0.0)
		coin.set_meta("base_height", coin.position.y)
		coin.set_meta("float_phase", float(index) * 0.48)
		coin.collision_layer = 0
		coin.collision_mask = 1
		var mesh_instance := MeshInstance3D.new()
		mesh_instance.mesh = _coin_mesh
		mesh_instance.material_override = _coin_material
		mesh_instance.rotation_degrees.x = 90.0
		coin.add_child(mesh_instance)
		var collision := CollisionShape3D.new()
		collision.shape = _coin_collision_shape
		coin.add_child(collision)
		coin.body_entered.connect(_on_coin_body_entered.bind(coin))
		add_child(coin)

func _spawn_obstacle(z_pos: float, tall: bool) -> void:
	var area := Area3D.new()
	area.name = "Obstacle"
	var obstacle_height := 1.15 if not tall else 1.28
	area.position = Vector3(z_pos, obstacle_height * 0.5, 0.0)
	area.collision_layer = 0
	area.collision_mask = 1
	area.monitoring = true
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1.05, obstacle_height, 0.9)
	mesh_instance.mesh = _make_obstacle_mesh(tall, mesh.size)
	mesh_instance.material_override = _get_obstacle_material(tall)
	mesh_instance.position.y = 0.0
	area.add_child(mesh_instance)
	# Reflective hazard plate gives each obstacle a readable front-facing detail.
	var warning_plate := MeshInstance3D.new()
	warning_plate.name = "Reflective_Hazard_Plate"
	warning_plate.mesh = _get_hazard_plate_mesh(mesh_instance.mesh.get_aabb().size.x)
	warning_plate.material_override = _hazard_plate_material
	var obstacle_bounds := mesh_instance.mesh.get_aabb()
	warning_plate.position = Vector3(0.0, obstacle_height * 0.18, obstacle_bounds.size.z * 0.5 + 0.025)
	area.add_child(warning_plate)
	var collision := CollisionShape3D.new()
	var shape_key := "%d_%d_%d" % [current_map, int(tall), _spawn_count % 3]
	if not _obstacle_collision_cache.has(shape_key):
		var cached_shape: Shape3D
		# Match the collision primitive to the visible silhouette. A generic
		# box around round obstacles creates unfair hits at their empty corners.
		if mesh_instance.mesh is SphereMesh:
			var sphere_mesh := mesh_instance.mesh as SphereMesh
			var sphere_shape := SphereShape3D.new()
			# SphereMesh can be vertically compressed through its height property.
			# Use the inscribed radius so the hit volume never exceeds the artwork.
			sphere_shape.radius = minf(sphere_mesh.radius, sphere_mesh.height * 0.5) * 0.96
			cached_shape = sphere_shape
		elif mesh_instance.mesh is CylinderMesh:
			var cylinder_mesh := mesh_instance.mesh as CylinderMesh
			var cylinder_shape := CylinderShape3D.new()
			cylinder_shape.radius = maxf(cylinder_mesh.top_radius, cylinder_mesh.bottom_radius) * 0.96
			cylinder_shape.height = cylinder_mesh.height * 0.96
			cached_shape = cylinder_shape
		else:
			var box_shape := BoxShape3D.new()
			box_shape.size = mesh_instance.mesh.get_aabb().size * 0.96
			cached_shape = box_shape
		_obstacle_collision_cache[shape_key] = cached_shape
	collision.shape = _obstacle_collision_cache[shape_key]
	area.add_child(collision)
	area.body_entered.connect(_on_obstacle_body_entered)
	add_child(area)

func _get_hazard_plate_mesh(obstacle_width: float) -> BoxMesh:
	# Keep the reflective strip proportional to each obstacle silhouette.
	# Quantized widths let identical variants share one immutable mesh.
	var width := snappedf(maxf(0.35, obstacle_width) * 0.72, 0.01)
	var key := "%.2f" % width
	if not _hazard_plate_mesh_cache.has(key):
		var plate := BoxMesh.new()
		plate.size = Vector3(width, 0.12, 0.035)
		_hazard_plate_mesh_cache[key] = plate
	return _hazard_plate_mesh_cache[key]

func _spawn_coin_line(z_pos: float, count: int, height: float) -> void:
	for index in range(count):
		var coin := Area3D.new()
		coin.name = "Coin"
		coin.position = Vector3(z_pos + float(index) * 1.1, height + (0.25 if index % 2 == 0 else 0.0), 0.0)
		coin.set_meta("base_height", coin.position.y)
		coin.set_meta("float_phase", float(index) * 0.72)
		coin.collision_layer = 0
		coin.collision_mask = 1
		var mesh_instance := MeshInstance3D.new()
		mesh_instance.mesh = _coin_mesh
		mesh_instance.material_override = _coin_material
		mesh_instance.rotation_degrees.x = 90.0
		coin.add_child(mesh_instance)
		var collision := CollisionShape3D.new()
		collision.shape = _coin_collision_shape
		coin.add_child(collision)
		coin.body_entered.connect(_on_coin_body_entered.bind(coin))
		add_child(coin)

func _spawn_powerup(z_pos: float, kind: String) -> void:
	var pickup := Area3D.new()
	pickup.name = "Powerup_" + kind
	pickup.position = Vector3(z_pos, 1.15, 0.0)
	pickup.set_meta("base_height", pickup.position.y)
	pickup.set_meta("float_phase", _rng.randf_range(0.0, TAU))
	pickup.collision_layer = 0
	pickup.collision_mask = 1
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = _powerup_mesh
	mesh_instance.material_override = _get_powerup_material(kind)
	pickup.add_child(mesh_instance)
	var collision := CollisionShape3D.new()
	collision.shape = _powerup_collision_shape
	pickup.add_child(collision)
	pickup.body_entered.connect(_on_powerup_body_entered.bind(pickup, kind))
	add_child(pickup)

func _on_powerup_body_entered(body: Node3D, pickup: Area3D, kind: String) -> void:
	if body is GrishaPlayerController and is_instance_valid(pickup) and not bool(pickup.get_meta("collected", false)):
		pickup.set_meta("collected", true)
		pickup.set_deferred("monitoring", false)
		powerup_collected.emit(kind)
		_spawn_pickup_burst(pickup.global_position, Color(0.18, 0.88, 1.0) if kind == "jetpack" else Color(0.48, 1.0, 0.24))
		pickup.queue_free()

func _on_obstacle_body_entered(body: Node3D) -> void:
	if body is GrishaPlayerController and _active:
		_active = false
		obstacle_hit.emit()

func _on_coin_body_entered(body: Node3D, coin: Area3D) -> void:
	if body is GrishaPlayerController and is_instance_valid(coin) and not bool(coin.get_meta("collected", false)):
		coin.set_meta("collected", true)
		coin.set_deferred("monitoring", false)
		coin_collected.emit()
		_spawn_pickup_burst(coin.global_position, Color(1.0, 0.72, 0.16))
		coin.queue_free()

func _make_obstacle_mesh(tall: bool, size: Vector3) -> Mesh:
	# Cache immutable geometry by biome, height class and silhouette variant.
	var variant := _spawn_count % 3
	var cache_key := "%d_%d_%d" % [current_map, int(tall), variant]
	if _obstacle_mesh_cache.has(cache_key):
		return _obstacle_mesh_cache[cache_key]
	var mesh := _build_obstacle_mesh(tall, size, variant)
	_obstacle_mesh_cache[cache_key] = mesh
	return mesh

func _build_obstacle_mesh(tall: bool, size: Vector3, variant: int) -> Mesh:
	# Three readable silhouettes per biome; collision stays conservative and predictable.
	match current_map:
		0:
			if tall:
				var barrier := BoxMesh.new()
				barrier.size = Vector3(size.x * 1.35, size.y * 0.82, size.z * 0.82)
				return barrier
			if variant == 0:
				var crate := BoxMesh.new()
				crate.size = size
				return crate
			if variant == 1:
				var stone := SphereMesh.new()
				stone.radius = 0.58
				stone.height = 0.88
				stone.radial_segments = 12
				stone.rings = 6
				return stone
			var road_block := BoxMesh.new()
			road_block.size = Vector3(size.x * 0.82, size.y * 0.72, size.z * 1.12)
			return road_block
		1:
			if tall or variant == 1:
				var drum := CylinderMesh.new()
				drum.top_radius = 0.48
				drum.bottom_radius = 0.48
				drum.height = size.y
				drum.radial_segments = 20
				return drum
			if variant == 2:
				var pipe_bundle := CylinderMesh.new()
				pipe_bundle.top_radius = 0.62
				pipe_bundle.bottom_radius = 0.62
				pipe_bundle.height = size.y * 0.78
				pipe_bundle.radial_segments = 16
				return pipe_bundle
			var industrial_crate := BoxMesh.new()
			industrial_crate.size = size
			return industrial_crate
		2:
			if tall:
				var signal_mesh := BoxMesh.new()
				signal_mesh.size = Vector3(size.x * 0.7, size.y, size.z * 0.7)
				return signal_mesh
			if variant == 1:
				var freight_bale := BoxMesh.new()
				freight_bale.size = Vector3(size.x * 1.2, size.y * 0.78, size.z * 1.08)
				return freight_bale
			if variant == 2:
				var rail_wheel := CylinderMesh.new()
				rail_wheel.top_radius = 0.52
				rail_wheel.bottom_radius = 0.52
				rail_wheel.height = size.y * 0.8
				rail_wheel.radial_segments = 18
				return rail_wheel
			var cargo := BoxMesh.new()
			cargo.size = size
			return cargo
	return BoxMesh.new()

func _get_obstacle_material(tall: bool) -> StandardMaterial3D:
	var key := "%d_%d" % [current_map, int(tall)]
	if not _obstacle_material_cache.has(key):
		var palettes := [
			[Color(0.67, 0.31, 0.15), Color(0.93, 0.55, 0.12)],
			[Color(0.42, 0.48, 0.52), Color(0.95, 0.55, 0.12)],
			[Color(0.28, 0.42, 0.48), Color(0.95, 0.72, 0.18)]
		]
		var material := StandardMaterial3D.new()
		material.albedo_color = palettes[current_map][1 if tall else 0]
		material.metallic = 0.42 if current_map != 0 else 0.08
		material.roughness = 0.72
		_obstacle_material_cache[key] = material
	return _obstacle_material_cache[key]

func _get_powerup_material(kind: String) -> StandardMaterial3D:
	if not _powerup_materials.has(kind):
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.1, 0.8, 1.0) if kind == "jetpack" else Color(0.45, 1.0, 0.28)
		material.emission_enabled = true
		material.emission = material.albedo_color
		material.emission_energy_multiplier = 0.65
		material.metallic = 0.35
		_powerup_materials[kind] = material
	return _powerup_materials[kind]

func _get_pickup_particle_material(tint: Color) -> ParticleProcessMaterial:
	var key := _pickup_color_key(tint)
	if not _pickup_particle_material_cache.has(key):
		var process_material := ParticleProcessMaterial.new()
		process_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT
		process_material.direction = Vector3(0.0, 1.0, 0.0)
		process_material.spread = 180.0
		process_material.initial_velocity_min = 1.4
		process_material.initial_velocity_max = 3.0
		process_material.gravity = Vector3(0.0, -4.0, 0.0)
		process_material.scale_min = 0.035
		process_material.scale_max = 0.09
		process_material.color = tint
		_pickup_particle_material_cache[key] = process_material
	return _pickup_particle_material_cache[key]

func _get_pickup_spark_mesh(tint: Color) -> SphereMesh:
	var key := _pickup_color_key(tint)
	if not _pickup_spark_mesh_cache.has(key):
		var spark_mesh := SphereMesh.new()
		spark_mesh.radius = 0.065
		spark_mesh.height = 0.13
		spark_mesh.radial_segments = 6
		spark_mesh.rings = 3
		var spark_material := StandardMaterial3D.new()
		spark_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		spark_material.albedo_color = tint
		spark_material.emission_enabled = true
		spark_material.emission = tint
		spark_material.emission_energy_multiplier = 1.4
		spark_mesh.material = spark_material
		_pickup_spark_mesh_cache[key] = spark_mesh
	return _pickup_spark_mesh_cache[key]

func _pickup_color_key(tint: Color) -> String:
	return "%.3f_%.3f_%.3f_%.3f" % [tint.r, tint.g, tint.b, tint.a]

func _spawn_pickup_burst(at: Vector3, tint: Color) -> void:
	var burst := GPUParticles3D.new()
	burst.name = "Pickup_Burst"
	burst.position = at
	burst.amount = 12
	burst.lifetime = 0.28
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.emitting = true
	burst.visibility_aabb = AABB(Vector3(-2.0, -2.0, -2.0), Vector3(4.0, 4.0, 4.0))
	# Particle resources are immutable after caching; each burst owns only its
	# lightweight emitter node while sharing color-matched simulation and mesh data.
	burst.process_material = _get_pickup_particle_material(tint)
	burst.draw_pass_1 = _get_pickup_spark_mesh(tint)
	add_child(burst)
	burst.finished.connect(burst.queue_free)
