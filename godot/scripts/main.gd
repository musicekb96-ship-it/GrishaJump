extends Node3D

const PLAYER_SCRIPT := preload("res://scripts/player_controller.gd")
const GENERATOR_SCRIPT := preload("res://scripts/obstacle_generator.gd")

var player: GrishaPlayerController
var obstacle_generator: GrishaObstacleGenerator
var run_active := true
var distance_score := 0.0
var hud_score: Label
var pause_button: Button
var jump_button: Button

func _ready() -> void:
	_build_world()
	_build_player()
	_build_generator()
	_build_touch_hud()

func _process(delta: float) -> void:
	if run_active:
		distance_score += delta * 10.0
		if is_instance_valid(hud_score):
			hud_score.text = "ДИСТАНЦИЯ  %05d м" % int(distance_score)

func _build_world() -> void:
	var environment := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.12, 0.2, 0.34)
	sky_material.sky_horizon_color = Color(0.72, 0.53, 0.38)
	sky.sky_material = sky_material
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.69, 0.82)
	env.ambient_light_energy = 0.7
	environment.environment = env
	add_child(environment)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35.0, -25.0, 0.0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)

	var camera := Camera3D.new()
	camera.name = "SideCamera"
	camera.position = Vector3(0.0, 4.1, 13.5)
	camera.rotation_degrees = Vector3(-9.0, 0.0, 0.0)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 10.5
	camera.current = true
	add_child(camera)

	# Greybox floor only; final street/factory/railway kits come from Blender.
	var floor_body := StaticBody3D.new()
	floor_body.name = "Ground_Blockout"
	var floor_mesh := MeshInstance3D.new()
	var floor_box := BoxMesh.new()
	floor_box.size = Vector3(100.0, 0.5, 12.0)
	floor_mesh.mesh = floor_box
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.12, 0.15, 0.19)
	floor_mat.roughness = 0.95
	floor_mesh.material_override = floor_mat
	floor_body.add_child(floor_mesh)
	var floor_collision := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = floor_box.size
	floor_collision.shape = floor_shape
	floor_body.add_child(floor_collision)
	floor_body.position.y = -0.25
	add_child(floor_body)

func _build_player() -> void:
	player = GrishaPlayerController.new()
	player.name = "Grisha_Player"
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.42
	capsule.height = 1.85
	collision.shape = capsule
	collision.position.y = 0.93
	player.add_child(collision)

	# Explicitly temporary silhouette for physics validation, not the hero model.
	var visual_root := Node3D.new()
	visual_root.name = "VisualRoot"
	var placeholder := MeshInstance3D.new()
	var capsule_mesh := CapsuleMesh.new()
	capsule_mesh.radius = 0.4
	capsule_mesh.height = 1.8
	placeholder.mesh = capsule_mesh
	var placeholder_mat := StandardMaterial3D.new()
	placeholder_mat.albedo_color = Color(0.12, 0.55, 0.9)
	placeholder_mat.roughness = 0.65
	placeholder.material_override = placeholder_mat
	placeholder.position.y = 0.9
	visual_root.add_child(placeholder)
	player.add_child(visual_root)
	add_child(player)

func _build_generator() -> void:
	obstacle_generator = GrishaObstacleGenerator.new()
	obstacle_generator.name = "ObstacleGenerator"
	add_child(obstacle_generator)

func _build_touch_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "TouchHUD"
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var panel := Control.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(panel)

	hud_score = Label.new()
	hud_score.position = Vector2(32.0, 24.0)
	hud_score.add_theme_font_size_override("font_size", 28)
	hud_score.text = "ДИСТАНЦИЯ  00000 м"
	panel.add_child(hud_score)

	jump_button = Button.new()
	jump_button.text = "ПРЫЖОК"
	jump_button.custom_minimum_size = Vector2(190.0, 88.0)
	jump_button.anchor_left = 1.0
	jump_button.anchor_top = 1.0
	jump_button.anchor_right = 1.0
	jump_button.anchor_bottom = 1.0
	jump_button.offset_left = -220.0
	jump_button.offset_top = -126.0
	jump_button.offset_right = -30.0
	jump_button.offset_bottom = -38.0
	jump_button.add_theme_font_size_override("font_size", 24)
	jump_button.pressed.connect(_on_jump_pressed)
	panel.add_child(jump_button)

	pause_button = Button.new()
	pause_button.text = "Ⅱ"
	pause_button.custom_minimum_size = Vector2(72.0, 64.0)
	pause_button.anchor_left = 1.0
	pause_button.anchor_right = 1.0
	pause_button.offset_left = -102.0
	pause_button.offset_top = 24.0
	pause_button.offset_right = -30.0
	pause_button.offset_bottom = 88.0
	pause_button.add_theme_font_size_override("font_size", 28)
	pause_button.pressed.connect(_on_pause_pressed)
	panel.add_child(pause_button)

func _on_jump_pressed() -> void:
	if run_active and is_instance_valid(player):
		player.request_jump()

func _on_pause_pressed() -> void:
	run_active = not run_active
	if is_instance_valid(obstacle_generator):
		obstacle_generator.set_run_active(run_active)
	if is_instance_valid(pause_button):
		pause_button.text = "Ⅱ" if run_active else "▶"
	if run_active:
		get_tree().paused = false
	else:
		get_tree().paused = true
