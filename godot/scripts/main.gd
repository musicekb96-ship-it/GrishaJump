extends Node3D

const RUN_SPEED := 8.0
const JUMP_VELOCITY := 11.5
const GRAVITY := 26.0
const TRACK_LENGTH := 180.0

var player: CharacterBody3D
var camera: Camera3D
var world_root: Node3D
var obstacle_timer := 0.0
var score := 0.0
var game_started := false
var game_over := false
var hud: Label
var message: Label
var obstacle_nodes: Array[Node3D] = []
var leg_left: Node3D
var leg_right: Node3D
var run_clock := 0.0

func _ready() -> void:
	_build_environment()
	_build_track()
	_build_player()
	_build_camera()
	_build_hud()
	_build_start_prompt()

func _build_environment() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.025, 0.07, 0.14)
	sky_mat.sky_horizon_color = Color(0.32, 0.43, 0.53)
	sky_mat.ground_bottom_color = Color(0.035, 0.045, 0.06)
	sky_mat.ground_horizon_color = Color(0.16, 0.2, 0.23)
	e.sky.sky_material = sky_mat
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.62, 0.72)
	e.ambient_light_energy = 0.7
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -28, 0)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	add_child(sun)

	world_root = Node3D.new()
	world_root.name = "World"
	add_child(world_root)

func _mat(color: Color, metallic := 0.0, roughness := 0.75) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	return m

func _box(parent: Node3D, size: Vector3, pos: Vector3, material: Material, name := "Mesh") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = material
	mi.name = name
	parent.add_child(mi)
	return mi

func _build_track() -> void:
	var floor_body := StaticBody3D.new()
	floor_body.name = "TrackCollision"
	floor_body.position = Vector3(65, -0.25, 0)
	var floor_shape := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(TRACK_LENGTH, 0.5, 8)
	floor_shape.shape = floor_box
	floor_body.add_child(floor_shape)
	world_root.add_child(floor_body)
	var ballast := _mat(Color(0.12, 0.14, 0.16))
	var sleeper := _mat(Color(0.22, 0.13, 0.08))
	var steel := _mat(Color(0.43, 0.52, 0.59), 0.82, 0.28)
	_box(world_root, Vector3(TRACK_LENGTH, 0.5, 8), Vector3(65, -0.45, 0), ballast, "TrackBed")
	for x in range(-10, 190, 3):
		_box(world_root, Vector3(0.28, 0.16, 7.2), Vector3(float(x), -0.12, 0), sleeper, "Sleeper")
	for z in [-2.25, 2.25]:
		_box(world_root, Vector3(TRACK_LENGTH, 0.18, 0.18), Vector3(65, 0.02, z), steel, "Rail")
	# Industrial terminal silhouettes on both sides of the run.
	var concrete := _mat(Color(0.23, 0.29, 0.32))
	var orange := _mat(Color(0.9, 0.31, 0.09))
	for i in range(12):
		var x := float(i * 15 - 5)
		_box(world_root, Vector3(7, 5, 5), Vector3(x, 2.1, -8.0), concrete, "FreightContainer")
		_box(world_root, Vector3(7, 5, 5), Vector3(x + 7.5, 2.1, 8.0), orange if i % 3 == 0 else concrete, "FreightContainer")
		for rib in range(1, 7):
			_box(world_root, Vector3(0.055, 4.7, 0.06), Vector3(x - 3.35 + rib, 2.1, -5.47), steel, "ContainerRib")

func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Grisha"
	player.position = Vector3(0, 0.0, 0)
	add_child(player)

	var skin := _mat(Color(0.91, 0.66, 0.46))
	var hoodie := _mat(Color(0.88, 0.9, 0.92))
	var dark := _mat(Color(0.08, 0.12, 0.18))
	var orange := _mat(Color(1.0, 0.31, 0.055), 0.1, 0.35)
	var pants := _mat(Color(0.11, 0.17, 0.25))
	var body := MeshInstance3D.new()
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.34
	body_mesh.height = 0.95
	body.mesh = body_mesh
	body.position = Vector3(0, 0.95, 0)
	body.material_override = hoodie
	player.add_child(body)
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.31
	head_mesh.height = 0.62
	head.mesh = head_mesh
	head.position = Vector3(0, 1.72, 0)
	head.material_override = skin
	player.add_child(head)
	var cap := MeshInstance3D.new()
	var cap_mesh := CylinderMesh.new()
	cap_mesh.top_radius = 0.28
	cap_mesh.bottom_radius = 0.32
	cap_mesh.height = 0.16
	cap.mesh = cap_mesh
	cap.position = Vector3(0, 2.03, 0)
	cap.material_override = dark
	player.add_child(cap)
	_box(player, Vector3(0.42, 0.08, 0.22), Vector3(0.18, 1.98, 0), dark, "CapBrim")
	_box(player, Vector3(0.52, 0.55, 0.22), Vector3(0, 0.93, -0.34), orange, "Backpack")
	for side in [-1.0, 1.0]:
		var ear := MeshInstance3D.new()
		var ear_mesh := SphereMesh.new()
		ear_mesh.radius = 0.13
		ear_mesh.height = 0.26
		ear.mesh = ear_mesh
		ear.position = Vector3(side * 0.31, 1.7, 0)
		ear.material_override = orange
		player.add_child(ear)
	leg_left = _box(player, Vector3(0.2, 0.52, 0.22), Vector3(-0.15, 0.32, 0), pants, "LeftLeg")
	leg_right = _box(player, Vector3(0.2, 0.52, 0.22), Vector3(0.15, 0.32, 0), pants, "RightLeg")
	_box(player, Vector3(0.28, 0.12, 0.38), Vector3(-0.15, 0.07, 0.06), orange, "LeftSneaker")
	_box(player, Vector3(0.28, 0.12, 0.38), Vector3(0.15, 0.07, 0.06), orange, "RightSneaker")
	# Collision shape is deliberately separate from visible character meshes.
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.95
	collision.shape = capsule
	collision.position = Vector3(0, 1.0, 0)
	player.add_child(collision)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.position = Vector3(-4.0, 4.2, 15.5)
	camera.rotation_degrees = Vector3(-8, -12, 0)
	camera.fov = 58
	camera.current = true
	add_child(camera)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Label.new()
	hud.position = Vector2(28, 22)
	hud.add_theme_font_size_override("font_size", 28)
	hud.add_theme_color_override("font_color", Color.WHITE)
	layer.add_child(hud)
	message = Label.new()
	message.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	message.position = Vector2(-260, -55)
	message.size = Vector2(520, 110)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	message.add_theme_font_size_override("font_size", 30)
	message.add_theme_color_override("font_color", Color.WHITE)
	layer.add_child(message)

func _build_start_prompt() -> void:
	message.text = "GRISHA JUMP 3D\nНажми / коснись, чтобы начать"

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE or event.keycode == KEY_UP:
			_jump_or_start()
		elif event.keycode == KEY_DOWN and game_started and not game_over:
			player.position.y = maxf(0.65, player.position.y - 0.35)
	if event is InputEventScreenTouch and event.pressed:
		_jump_or_start()
	if event is InputEventMouseButton and event.pressed:
		_jump_or_start()

func _jump_or_start() -> void:
	if not game_started:
		game_started = true
		message.text = ""
		player.velocity.y = JUMP_VELOCITY
	elif game_over:
		get_tree().reload_current_scene()
	elif is_on_floor():
		player.velocity.y = JUMP_VELOCITY

func is_on_floor() -> bool:
	return player.is_on_floor()

func _spawn_obstacle(at_x: float) -> void:
	var obstacle := StaticBody3D.new()
	obstacle.position = Vector3(at_x, 0.75, 0)
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.1, 1.5, 1.1)
	mesh.mesh = box
	mesh.material_override = _mat(Color(0.77, 0.29, 0.09))
	obstacle.add_child(mesh)
	var shape := CollisionShape3D.new()
	var collider := BoxShape3D.new()
	collider.size = box.size
	shape.shape = collider
	obstacle.add_child(shape)
	world_root.add_child(obstacle)
	obstacle_nodes.append(obstacle)

func _process(delta: float) -> void:
	if not game_started or game_over:
		return
	score += RUN_SPEED * delta
	run_clock += delta
	player.velocity.x = RUN_SPEED
	player.velocity.y -= GRAVITY * delta
	player.move_and_slide()
	if player.get_slide_collision_count() > 0:
		for i in range(player.get_slide_collision_count()):
			var collider := player.get_slide_collision(i).get_collider()
			if collider is StaticBody3D and collider.name != "TrackCollision":
				game_over = true
				message.text = "ЗАБЕГ ОКОНЧЕН\nДистанция: %dm\nКоснись, чтобы повторить" % int(score)
				return
	if player.is_on_floor():
		player.velocity.y = 0.0
	if leg_left and leg_right and player.is_on_floor():
		leg_left.rotation.z = sin(run_clock * 13.0) * 0.48
		leg_right.rotation.z = -sin(run_clock * 13.0) * 0.48
	obstacle_timer -= delta
	if obstacle_timer <= 0.0:
		_spawn_obstacle(player.position.x + 26.0)
		obstacle_timer = randf_range(2.2, 3.4)
	camera.position.x = player.position.x - 4.0
	hud.text = "ДИСТАНЦИЯ  %dm" % int(score)
	for obstacle in obstacle_nodes.duplicate():
		if not is_instance_valid(obstacle):
			obstacle_nodes.erase(obstacle)
		elif obstacle.position.x < player.position.x - 8.0:
			obstacle.queue_free()
			obstacle_nodes.erase(obstacle)
	if player.position.x > 150.0:
		player.position.x -= 120.0
		for obstacle in obstacle_nodes:
			obstacle.position.x -= 120.0
		camera.position.x = player.position.x - 4.0
