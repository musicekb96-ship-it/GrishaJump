extends Node3D

const PLAYER_SCRIPT := preload("res://scripts/player_controller.gd")
const GENERATOR_SCRIPT := preload("res://scripts/obstacle_generator.gd")
const SAVE_SCRIPT := preload("res://scripts/save_manager.gd")
const SHOP_SCRIPT := preload("res://scripts/shop_manager.gd")
const AUDIO_SCRIPT := preload("res://scripts/audio_manager.gd")
const MAP_SCRIPT := preload("res://scripts/map_manager.gd")
const ANIMATION_SCRIPT := preload("res://scripts/character_animation_controller.gd")

enum GameState { INTRO, MENU, RUNNING, PAUSED, GAME_OVER }

var game_state: GameState = GameState.INTRO
var save_manager: GrishaSaveManager
var shop_manager: GrishaShopManager
var audio_manager: GrishaAudioManager
var shop_panel: VBoxContainer
var settings_panel: VBoxContainer
var character_panel: VBoxContainer
var achievements_panel: VBoxContainer
var achievements_button: Button
var settings_open := false
var character_open := false
var shop_open := false
var achievements_open := false
var wallet_coins := 0
var rewards_settled := false
var player: GrishaPlayerController
var visual_root: Node3D
var animation_controller: GrishaAnimationController
var obstacle_generator: GrishaObstacleGenerator
var map_manager: GrishaMapManager
var distance_score := 0.0
var coins := 0
var best_distance := 0
var selected_map := 0
var jetpack_available := false
var jetpack_button: Button
var jump_button: Button
var slide_button: Button
var pause_button: Button
var _gameplay_touch_start := Vector2.ZERO
var _gameplay_touch_active := false

var hud_layer: CanvasLayer
var menu_backdrop: Panel
var menu_ambience: ColorRect
var menu_stage_root: Node3D
var world_environment_node: WorldEnvironment
var world_sun: DirectionalLight3D
var world_ground_material: StandardMaterial3D
var hud_score: Label
var hud_coins: Label
var powerup_label: Label
var status_label: Label
var primary_button: Button
var secondary_button: Button
var map_button: Button
var shop_button: Button
var settings_button: Button
var character_button: Button
var exit_button: Button
var _hero_rotation_velocity := 0.0

const MAP_NAMES := ["УЛИЦА", "ЗАВОД", "ЖЕЛЕЗНАЯ ДОРОГА"]

func _notification(what: int) -> void:
	# Android may suspend the app when the user switches apps, opens the
	# notification shade, or locks the screen. Never leave an active run moving
	# invisibly in the background: pause it and require an explicit resume.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if game_state == GameState.RUNNING:
			_show_pause()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_handle_android_back()

func _handle_android_back() -> void:
	match game_state:
		GameState.RUNNING:
			_show_pause()
		GameState.PAUSED, GameState.GAME_OVER:
			_show_menu()
		GameState.MENU:
			if shop_open or settings_open or character_open or achievements_open:
				_show_menu()
			else:
				get_tree().quit()
		GameState.INTRO:
			# Do not interrupt the character intro animation with an accidental back press.
			return

func _ready() -> void:
	save_manager = GrishaSaveManager.new()
	add_child(save_manager)
	shop_manager = GrishaShopManager.new()
	add_child(shop_manager)
	audio_manager = GrishaAudioManager.new()
	add_child(audio_manager)
	wallet_coins = int(save_manager.get_value("wallet", 0))
	best_distance = int(save_manager.get_value("best_distance", 0))
	selected_map = int(save_manager.get_value("selected_map", 0))
	_record_map_visit(selected_map)
	audio_manager.configure(
		bool(save_manager.get_value("music_enabled", true)),
		bool(save_manager.get_value("sfx_enabled", true)),
		float(save_manager.get_value("music_volume", 0.75)),
		float(save_manager.get_value("sfx_volume", 0.9))
	)
	_build_world()
	_build_player()
	_build_generator()
	_build_touch_hud()
	_show_intro()

func _process(delta: float) -> void:
	if game_state != GameState.RUNNING:
		return
	distance_score += delta * obstacle_generator.base_speed
	var difficulty := 10.0 + minf(distance_score / 180.0, 9.0)
	obstacle_generator.set_difficulty_speed(difficulty)
	map_manager.scroll_speed = obstacle_generator.base_speed * 0.72
	if is_instance_valid(hud_score):
		hud_score.text = "ДИСТАНЦИЯ  %05d м" % int(distance_score)
	if is_instance_valid(hud_coins):
		hud_coins.text = "◆  %d" % coins
	if is_instance_valid(powerup_label):
		if player.is_jetpack_active():
			powerup_label.text = "РАНЕЦ  %.1f c" % player.get_jetpack_time_left()
		elif jetpack_available:
			powerup_label.text = "РАНЕЦ ГОТОВ"
		else:
			powerup_label.text = ""

func _fit_ui_to_viewport(ui_root: Control) -> void:
	if not is_instance_valid(ui_root):
		return
	var viewport_size := get_viewport().get_visible_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	var fit_scale := minf(viewport_size.x / 1280.0, viewport_size.y / 720.0)
	ui_root.scale = Vector2.ONE * fit_scale
	ui_root.position = (viewport_size - Vector2(1280.0, 720.0) * fit_scale) * 0.5

func _build_world() -> void:
	world_environment_node = WorldEnvironment.new()
	world_environment_node.name = "Biome_WorldEnvironment"
	add_child(world_environment_node)

	world_sun = DirectionalLight3D.new()
	world_sun.name = "Biome_Sun"
	world_sun.rotation_degrees = Vector3(-35.0, -25.0, 0.0)
	world_sun.shadow_enabled = true
	world_sun.directional_shadow_max_distance = 42.0
	add_child(world_sun)

	var camera := Camera3D.new()
	camera.name = "SideCamera"
	camera.position = Vector3(0.0, 4.0, 13.5)
	camera.rotation_degrees = Vector3(-8.0, 0.0, 0.0)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 10.5
	camera.current = true
	add_child(camera)

	# Temporary greybox ground; biome-specific color is updated on every map change.
	var ground := StaticBody3D.new()
	ground.name = "Ground_Blockout"
	var ground_mesh := MeshInstance3D.new()
	var ground_box := BoxMesh.new()
	ground_box.size = Vector3(100.0, 0.5, 14.0)
	ground_mesh.mesh = ground_box
	world_ground_material = StandardMaterial3D.new()
	world_ground_material.roughness = 0.92
	ground_mesh.material_override = world_ground_material
	ground.add_child(ground_mesh)
	var ground_collision := CollisionShape3D.new()
	var ground_shape := BoxShape3D.new()
	ground_shape.size = ground_box.size
	ground_collision.shape = ground_shape
	ground.add_child(ground_collision)
	ground.position.y = -0.25
	add_child(ground)

	_apply_biome_atmosphere()

	map_manager = GrishaMapManager.new()
	map_manager.name = "MapManager"
	map_manager.configure(selected_map)
	add_child(map_manager)

	_build_menu_hero_stage()

func _apply_biome_atmosphere() -> void:
	if not is_instance_valid(world_environment_node):
		return
	var sky_top := [
		Color(0.075, 0.105, 0.19), # Street: cool evening blue
		Color(0.105, 0.105, 0.115), # Factory: soot-grey industrial haze
		Color(0.055, 0.105, 0.17) # Railway: deep cold blue
	]
	var sky_horizon := [
		Color(0.82, 0.39, 0.16),
		Color(0.72, 0.31, 0.12),
		Color(0.88, 0.57, 0.22)
	]
	var ambient_tints := [
		Color(0.54, 0.64, 0.82),
		Color(0.66, 0.58, 0.48),
		Color(0.48, 0.61, 0.78)
	]
	var ground_tints := [
		Color(0.105, 0.12, 0.15),
		Color(0.12, 0.115, 0.105),
		Color(0.09, 0.115, 0.15)
	]
	var sun_tints := [
		Color(1.0, 0.82, 0.66),
		Color(1.0, 0.68, 0.46),
		Color(0.72, 0.82, 1.0)
	]
	var biome := clampi(selected_map, 0, 2)

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = sky_top[biome]
	sky_material.sky_horizon_color = sky_horizon[biome]
	sky_material.ground_bottom_color = ground_tints[biome].darkened(0.35)
	sky_material.ground_horizon_color = sky_horizon[biome].darkened(0.38)
	sky_material.energy_multiplier = 0.82
	sky.sky_material = sky_material
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = ambient_tints[biome]
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.fog_enabled = true
	env.fog_light_color = sky_horizon[biome].lerp(ambient_tints[biome], 0.38)
	env.fog_density = 0.006
	env.fog_sky_affect = 0.22
	world_environment_node.environment = env

	if is_instance_valid(world_sun):
		world_sun.light_color = sun_tints[biome]
		world_sun.light_energy = 1.25
	if is_instance_valid(world_ground_material):
		world_ground_material.albedo_color = ground_tints[biome]

func _build_menu_hero_stage() -> void:
	# A dedicated hero plinth gives the menu character a deliberate showcase stage.
	menu_stage_root = Node3D.new()
	menu_stage_root.name = "Menu_Hero_Stage"
	add_child(menu_stage_root)
	var plinth := MeshInstance3D.new()
	plinth.name = "Hero_Showcase_Plinth"
	var plinth_mesh := CylinderMesh.new()
	plinth_mesh.top_radius = 1.42
	plinth_mesh.bottom_radius = 1.52
	plinth_mesh.height = 0.16
	plinth_mesh.radial_segments = 64
	plinth.mesh = plinth_mesh
	var plinth_material := StandardMaterial3D.new()
	plinth_material.albedo_color = Color(0.025, 0.065, 0.095)
	plinth_material.metallic = 0.72
	plinth_material.roughness = 0.28
	plinth.material_override = plinth_material
	plinth.position = Vector3(-3.2, -0.105, 0.12)
	menu_stage_root.add_child(plinth)

	var rim := MeshInstance3D.new()
	rim.name = "Hero_Showcase_Neon_Rim"
	var rim_mesh := TorusMesh.new()
	rim_mesh.inner_radius = 1.39
	rim_mesh.outer_radius = 1.46
	rim_mesh.rings = 12
	rim_mesh.ring_segments = 64
	rim.mesh = rim_mesh
	var rim_material := StandardMaterial3D.new()
	rim_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rim_material.albedo_color = Color(1.0, 0.58, 0.12)
	rim_material.emission_enabled = true
	rim_material.emission = Color(1.0, 0.42, 0.055)
	rim_material.emission_energy_multiplier = 1.8
	rim.material_override = rim_material
	rim.position = Vector3(-3.2, -0.012, 0.12)
	menu_stage_root.add_child(rim)

	var key_light := SpotLight3D.new()
	key_light.name = "Hero_Showcase_Key_Light"
	key_light.position = Vector3(-4.2, 6.0, 3.8)
	key_light.rotation_degrees = Vector3(-48.0, -12.0, 0.0)
	key_light.light_color = Color(1.0, 0.68, 0.32)
	key_light.light_energy = 3.0
	key_light.spot_range = 10.0
	key_light.spot_angle = 52.0
	key_light.shadow_enabled = true
	menu_stage_root.add_child(key_light)

	var fill_light := OmniLight3D.new()
	fill_light.name = "Hero_Showcase_Fill_Light"
	fill_light.position = Vector3(-1.0, 2.8, 2.5)
	fill_light.light_color = Color(1.0, 0.42, 0.12)
	fill_light.light_energy = 0.8
	fill_light.omni_range = 5.5
	menu_stage_root.add_child(fill_light)

func _build_background_silhouette() -> void:
	var palette := [Color(0.18, 0.22, 0.29), Color(0.24, 0.25, 0.3), Color(0.3, 0.25, 0.23)]
	for index in range(13):
		var building := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		var width := 2.2 + float((index * 7) % 4) * 0.45
		var height := 3.0 + float((index * 5) % 5) * 0.72
		mesh.size = Vector3(width, height, 1.1)
		building.mesh = mesh
		var material := StandardMaterial3D.new()
		material.albedo_color = palette[index % palette.size()]
		material.roughness = 0.88
		building.material_override = material
		building.position = Vector3(-13.0 + float(index) * 2.25, height * 0.5 - 0.1, -4.5)
		add_child(building)

func _build_player() -> void:
	player = GrishaPlayerController.new()
	player.name = "Grisha_Player"
	var collision := CollisionShape3D.new()
	collision.name = "PlayerCollisionShape"
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.42
	capsule.height = 2.12
	collision.shape = capsule
	collision.position.y = 1.06
	player.add_child(collision)

	visual_root = Node3D.new()
	visual_root.name = "VisualRoot"
	var hero_scene := load("res://assets/characters/grisha.glb") as PackedScene
	if hero_scene != null:
		var hero_instance := hero_scene.instantiate() as Node3D
		hero_instance.name = "Grisha_Hero"
		# Keep the imported GLB at native scale. VisualRoot alone controls the menu/gameplay size;
		# scaling both nodes compounded to 0.518x during runs and made Grisha visibly undersized.
		hero_instance.scale = Vector3.ONE
		visual_root.add_child(hero_instance)
	else:
		# Development fallback only; Blender CI generates the real hero GLB.
		var silhouette := MeshInstance3D.new()
		var capsule_mesh := CapsuleMesh.new()
		capsule_mesh.radius = 0.4
		capsule_mesh.height = 1.8
		silhouette.mesh = capsule_mesh
		var silhouette_mat := StandardMaterial3D.new()
		silhouette_mat.albedo_color = Color(0.12, 0.55, 0.9)
		silhouette_mat.roughness = 0.65
		silhouette.material_override = silhouette_mat
		silhouette.position.y = 0.9
		visual_root.add_child(silhouette)
	player.add_child(visual_root)
	animation_controller = GrishaAnimationController.new()
	animation_controller.name = "AnimationController"
	player.add_child(animation_controller)
	animation_controller.bind_to(visual_root)
	add_child(player)
	player.jumped.connect(_on_player_jumped)
	player.super_jumped.connect(_on_super_jump)
	player.falling.connect(_on_player_falling)
	player.landed.connect(_on_player_landed)
	player.jetpack_started.connect(_on_jetpack_started)
	player.jetpack_ended.connect(_on_jetpack_ended)
	player.slid.connect(_on_player_slid)
	player.slide_ended.connect(_on_player_slide_ended)
	player.set_jump_upgrade(int(save_manager.get_value("jump_level", 0)))

func _build_generator() -> void:
	obstacle_generator = GrishaObstacleGenerator.new()
	obstacle_generator.name = "ObstacleGenerator"
	obstacle_generator.obstacle_hit.connect(_on_obstacle_hit)
	obstacle_generator.coin_collected.connect(_on_coin_collected)
	obstacle_generator.powerup_collected.connect(_on_powerup_collected)
	obstacle_generator.set_map(selected_map)
	add_child(obstacle_generator)

func _build_touch_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.name = "TouchHUD"
	hud_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(hud_layer)
	var panel := Control.new()
	# Keep the authored 1280x720 landscape UI stable and uniformly fit it to Android viewports.
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	panel.size = Vector2(1280.0, 720.0)
	hud_layer.add_child(panel)
	get_viewport().size_changed.connect(_fit_ui_to_viewport.bind(panel))
	_fit_ui_to_viewport(panel)
	menu_ambience = ColorRect.new()
	menu_ambience.name = "CinematicAmberBackdrop"
	menu_ambience.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_ambience.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ambience_shader := Shader.new()
	ambience_shader.code = """
shader_type canvas_item;
render_mode unshaded;
void fragment() {
	vec2 uv = UV;
	float glow = exp(-distance(uv, vec2(0.52, 0.46)) * 2.1);
	float low_glow = exp(-distance(uv, vec2(0.70, 0.78)) * 3.2);
	float diagonal = uv.x * 0.78 + uv.y * 0.34;
	float ray_a = pow(max(0.0, sin(diagonal * 18.0 + 0.4 + TIME * 0.035)), 22.0);
	float ray_b = pow(max(0.0, sin(diagonal * 10.0 - 0.7 + TIME * 0.022)), 30.0);
	float vignette = 1.0 - smoothstep(0.20, 0.96, distance(uv, vec2(0.50, 0.48)));
	float grain = fract(sin(dot(floor(uv * vec2(1280.0, 720.0)), vec2(12.9898,78.233))) * 43758.5453);
	vec3 color = vec3(0.035, 0.025, 0.012);
	color += vec3(0.55, 0.29, 0.055) * (0.32 + glow * 0.62 + low_glow * 0.30);
	color += vec3(0.52, 0.29, 0.075) * (ray_a * 0.42 + ray_b * 0.18);
	color *= 0.48 + vignette * 0.64;
	color += (grain - 0.5) * 0.018;
	COLOR = vec4(color, 0.62);
}
"""
	var ambience_material := ShaderMaterial.new()
	ambience_material.shader = ambience_shader
	menu_ambience.material = ambience_material
	panel.add_child(menu_ambience)
	var brand_title := Label.new()
	brand_title.name = "GrishaJumpBrand"
	brand_title.position = Vector2(54.0, 28.0)
	brand_title.size = Vector2(330.0, 48.0)
	brand_title.text = "GRISHA JUMP"
	brand_title.add_theme_font_size_override("font_size", 32)
	brand_title.add_theme_color_override("font_color", Color(0.96, 0.78, 0.39))
	panel.add_child(brand_title)
	set_meta("menu_brand_title", brand_title)
	var brand_subtitle := Label.new()
	brand_subtitle.position = Vector2(57.0, 70.0)
	brand_subtitle.size = Vector2(320.0, 24.0)
	brand_subtitle.text = "ПТТ  •  БЕСКОНЕЧНЫЙ ЗАБЕГ"
	brand_subtitle.add_theme_font_size_override("font_size", 13)
	brand_subtitle.add_theme_color_override("font_color", Color(0.82, 0.70, 0.48, 0.88))
	panel.add_child(brand_subtitle)
	set_meta("menu_brand_subtitle", brand_subtitle)
	var footer := Label.new()
	footer.anchor_left = 0.0
	footer.anchor_top = 1.0
	footer.anchor_right = 0.55
	footer.anchor_bottom = 1.0
	footer.offset_left = 54.0
	footer.offset_top = -34.0
	footer.offset_bottom = -8.0
	footer.text = "GRISHAJUMP  •  ANDROID EDITION"
	footer.add_theme_font_size_override("font_size", 12)
	footer.add_theme_color_override("font_color", Color(0.72, 0.62, 0.44, 0.72))
	panel.add_child(footer)
	set_meta("menu_footer", footer)
	var build_label := Label.new()
	build_label.anchor_left = 1.0
	build_label.anchor_top = 1.0
	build_label.anchor_right = 1.0
	build_label.anchor_bottom = 1.0
	build_label.offset_left = -220.0
	build_label.offset_top = -34.0
	build_label.offset_right = -48.0
	build_label.offset_bottom = -8.0
	build_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	build_label.text = "BUILD  •  MOBILE"
	build_label.add_theme_font_size_override("font_size", 12)
	build_label.add_theme_color_override("font_color", Color(0.72, 0.62, 0.44, 0.72))
	panel.add_child(build_label)
	set_meta("menu_build_label", build_label)
	menu_backdrop = Panel.new()
	menu_backdrop.name = "MainMenuGlassPanel"
	menu_backdrop.anchor_left = 0.515
	menu_backdrop.anchor_top = 0.075
	menu_backdrop.anchor_right = 0.975
	menu_backdrop.anchor_bottom = 0.925
	menu_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glass := StyleBoxFlat.new()
	glass.bg_color = Color(0.025, 0.018, 0.008, 0.0)
	glass.border_color = Color(0.0, 0.0, 0.0, 0.0)
	glass.set_border_width_all(0)
	glass.corner_radius_top_left = 0
	glass.corner_radius_top_right = 0
	glass.corner_radius_bottom_left = 0
	glass.corner_radius_bottom_right = 0
	glass.shadow_size = 0
	menu_backdrop.add_theme_stylebox_override("panel", glass)
	panel.add_child(menu_backdrop)

	hud_score = Label.new()
	hud_score.position = Vector2(30.0, 22.0)
	hud_score.add_theme_font_size_override("font_size", 27)
	hud_score.text = "ДИСТАНЦИЯ  00000 м"
	panel.add_child(hud_score)

	hud_coins = Label.new()
	hud_coins.position = Vector2(32.0, 60.0)
	hud_coins.add_theme_font_size_override("font_size", 24)
	hud_coins.text = "◆  0"
	panel.add_child(hud_coins)

	powerup_label = Label.new()
	powerup_label.anchor_left = 1.0
	powerup_label.anchor_right = 1.0
	powerup_label.offset_left = -300.0
	powerup_label.offset_right = -118.0
	powerup_label.offset_top = 30.0
	powerup_label.offset_bottom = 68.0
	powerup_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	powerup_label.add_theme_font_size_override("font_size", 22)
	panel.add_child(powerup_label)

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

	slide_button = Button.new()
	slide_button.text = "ПОДКАТ"
	slide_button.custom_minimum_size = Vector2(170.0, 76.0)
	slide_button.anchor_left = 1.0
	slide_button.anchor_top = 1.0
	slide_button.anchor_right = 1.0
	slide_button.anchor_bottom = 1.0
	slide_button.offset_left = -410.0
	slide_button.offset_top = -126.0
	slide_button.offset_right = -240.0
	slide_button.offset_bottom = -38.0
	slide_button.add_theme_font_size_override("font_size", 22)
	slide_button.pressed.connect(_on_slide_pressed)
	panel.add_child(slide_button)

	jetpack_button = Button.new()
	jetpack_button.text = "РАНЕЦ"
	jetpack_button.custom_minimum_size = Vector2(150.0, 68.0)
	jetpack_button.anchor_top = 1.0
	jetpack_button.anchor_bottom = 1.0
	jetpack_button.offset_left = 30.0
	jetpack_button.offset_top = -106.0
	jetpack_button.offset_right = 180.0
	jetpack_button.offset_bottom = -38.0
	jetpack_button.add_theme_font_size_override("font_size", 21)
	jetpack_button.visible = false
	jetpack_button.pressed.connect(_on_jetpack_pressed)
	panel.add_child(jetpack_button)

	pause_button = Button.new()
	pause_button.text = "Ⅱ"
	pause_button.custom_minimum_size = Vector2(72.0, 64.0)
	pause_button.anchor_left = 1.0
	pause_button.anchor_right = 1.0
	pause_button.offset_left = -102.0
	pause_button.offset_top = 22.0
	pause_button.offset_right = -30.0
	pause_button.offset_bottom = 86.0
	pause_button.add_theme_font_size_override("font_size", 28)
	pause_button.pressed.connect(_on_pause_pressed)
	panel.add_child(pause_button)

	status_label = Label.new()
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	status_label.position = Vector2(-280.0, -130.0)
	status_label.size = Vector2(560.0, 100.0)
	status_label.add_theme_font_size_override("font_size", 42)
	panel.add_child(status_label)

	primary_button = Button.new()
	primary_button.custom_minimum_size = Vector2(260.0, 76.0)
	primary_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	primary_button.position = Vector2(-130.0, 12.0)
	primary_button.size = Vector2(260.0, 76.0)
	primary_button.add_theme_font_size_override("font_size", 26)
	primary_button.pressed.connect(_on_primary_pressed)
	panel.add_child(primary_button)
	_style_menu_button(primary_button)

	secondary_button = Button.new()
	secondary_button.custom_minimum_size = Vector2(220.0, 60.0)
	secondary_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	secondary_button.position = Vector2(-110.0, 102.0)
	secondary_button.size = Vector2(220.0, 60.0)
	secondary_button.add_theme_font_size_override("font_size", 20)
	secondary_button.text = "СМЕНИТЬ КАРТУ"
	secondary_button.pressed.connect(_on_secondary_pressed)
	panel.add_child(secondary_button)
	_style_menu_button(secondary_button)

	map_button = Button.new()
	map_button.text = MAP_NAMES[selected_map]
	map_button.position = Vector2(30.0, 108.0)
	map_button.custom_minimum_size = Vector2(190.0, 54.0)
	map_button.add_theme_font_size_override("font_size", 18)
	map_button.pressed.connect(_on_map_pressed)
	panel.add_child(map_button)
	_style_menu_button(map_button)

	shop_button = Button.new()
	shop_button.text = "УЛУЧШЕНИЯ"
	shop_button.position = Vector2(30.0, 174.0)
	shop_button.custom_minimum_size = Vector2(190.0, 54.0)
	shop_button.add_theme_font_size_override("font_size", 18)
	shop_button.pressed.connect(_toggle_shop)
	panel.add_child(shop_button)
	_style_menu_button(shop_button)

	shop_panel = VBoxContainer.new()
	shop_panel.visible = false
	shop_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	shop_panel.position = Vector2(400.0, 170.0)
	shop_panel.size = Vector2(420.0, 430.0)
	shop_panel.add_theme_constant_override("separation", 12)
	panel.add_child(shop_panel)

	settings_button = Button.new()
	settings_button.text = "НАСТРОЙКИ"
	settings_button.position = Vector2(30.0, 240.0)
	settings_button.custom_minimum_size = Vector2(190.0, 54.0)
	settings_button.add_theme_font_size_override("font_size", 18)
	settings_button.pressed.connect(_toggle_settings)
	panel.add_child(settings_button)
	_style_menu_button(settings_button)

	settings_panel = VBoxContainer.new()
	settings_panel.visible = false
	settings_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	settings_panel.position = Vector2(400.0, 170.0)
	settings_panel.size = Vector2(420.0, 430.0)
	settings_panel.add_theme_constant_override("separation", 14)
	panel.add_child(settings_panel)

	character_button = Button.new()
	character_button.text = "ПЕРСОНАЖ"
	character_button.position = Vector2(30.0, 306.0)
	character_button.custom_minimum_size = Vector2(190.0, 54.0)
	character_button.add_theme_font_size_override("font_size", 18)
	character_button.pressed.connect(_toggle_character)
	panel.add_child(character_button)
	_style_menu_button(character_button)

	exit_button = Button.new()
	exit_button.text = "ВЫЙТИ ИЗ ИГРЫ"
	exit_button.position = Vector2(30.0, 372.0)
	exit_button.custom_minimum_size = Vector2(190.0, 54.0)
	exit_button.add_theme_font_size_override("font_size", 18)
	exit_button.pressed.connect(_on_exit_pressed)
	panel.add_child(exit_button)
	_style_menu_button(exit_button)

	character_panel = VBoxContainer.new()
	character_panel.visible = false
	character_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	character_panel.position = Vector2(400.0, 170.0)
	character_panel.size = Vector2(420.0, 430.0)
	character_panel.add_theme_constant_override("separation", 14)
	panel.add_child(character_panel)

	achievements_button = Button.new()
	achievements_button.text = "ДОСТИЖЕНИЯ"
	achievements_button.position = Vector2(445.0, 490.0)
	achievements_button.size = Vector2(310.0, 44.0)
	achievements_button.add_theme_font_size_override("font_size", 18)
	achievements_button.pressed.connect(_toggle_achievements)
	panel.add_child(achievements_button)
	_style_menu_button(achievements_button)

	achievements_panel = VBoxContainer.new()
	achievements_panel.name = "AchievementsPanel"
	achievements_panel.visible = false
	achievements_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	achievements_panel.position = Vector2(400.0, 132.0)
	achievements_panel.size = Vector2(420.0, 500.0)
	achievements_panel.add_theme_constant_override("separation", 9)
	panel.add_child(achievements_panel)

	# Landscape menu: live 3D hero remains on the left, all navigation on the right.
	status_label.anchor_left = 0.285
	status_label.anchor_top = 0.145
	status_label.anchor_right = 0.72
	status_label.anchor_bottom = 0.235
	status_label.offset_left = 0.0
	status_label.offset_top = 0.0
	status_label.offset_right = 0.0
	status_label.offset_bottom = 0.0
	status_label.position = Vector2.ZERO
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	status_label.add_theme_font_size_override("font_size", 36)
	status_label.add_theme_color_override("font_color", Color(1.0, 0.66, 0.20))

	# Wallet and best-run data sit in a compact header instead of being buried in title copy.
	var wallet_header := Label.new()
	wallet_header.name = "Menu_Wallet_Header"
	wallet_header.anchor_left = 0.70
	wallet_header.anchor_top = 0.045
	wallet_header.anchor_right = 0.96
	wallet_header.anchor_bottom = 0.105
	wallet_header.offset_left = 0.0
	wallet_header.offset_right = -36.0
	wallet_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	wallet_header.text = "◆  %d     РЕКОРД  %d м" % [wallet_coins, best_distance]
	wallet_header.add_theme_font_size_override("font_size", 20)
	wallet_header.add_theme_color_override("font_color", Color(1.0, 0.79, 0.42))
	panel.add_child(wallet_header)
	set_meta("menu_wallet_header", wallet_header)
	primary_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	primary_button.position = Vector2(445.0, 190.0)
	primary_button.size = Vector2(310.0, 48.0)
	primary_button.add_theme_font_size_override("font_size", 22)
	secondary_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	secondary_button.position = Vector2(445.0, 250.0)
	secondary_button.size = Vector2(310.0, 48.0)
	secondary_button.add_theme_font_size_override("font_size", 18)
	shop_button.position = Vector2(445.0, 310.0)
	shop_button.size = Vector2(310.0, 48.0)
	settings_button.position = Vector2(445.0, 370.0)
	settings_button.size = Vector2(310.0, 48.0)
	character_button.position = Vector2(445.0, 430.0)
	character_button.size = Vector2(310.0, 48.0)
	exit_button.position = Vector2(445.0, 548.0)
	exit_button.size = Vector2(310.0, 44.0)
	menu_backdrop.visible = false



# Premium UI feedback: mouse hover for desktop testing and press feedback for touch.
# The Android game remains fully touch-first; hover is an optional enhancement.
func _style_menu_button(button: Button, accent: Color = Color(0.94, 0.62, 0.18)) -> void:
	button.pivot_offset = button.size * 0.5
	button.resized.connect(func(): button.pivot_offset = button.size * 0.5)
	var is_primary := button == primary_button
	var is_secondary := button == secondary_button
	button.add_theme_color_override("font_color", Color(0.92, 0.84, 0.67) if not is_primary else Color(0.20, 0.12, 0.035))
	button.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.82))
	button.add_theme_color_override("font_pressed_color", Color(1.0, 1.0, 1.0))
	button.add_theme_color_override("font_focus_color", Color(1.0, 0.90, 0.62))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.34, 0.075, 0.025, 0.96) if is_secondary else (Color(0.82, 0.52, 0.12, 0.98) if is_primary else Color(0.055, 0.043, 0.025, 0.94))
	normal.border_color = Color(1.0, 0.77, 0.36, 0.94) if is_primary else Color(accent.r, accent.g, accent.b, 0.30)
	normal.set_border_width_all(1 if is_primary else 0)
	normal.corner_radius_top_left = 3
	normal.corner_radius_top_right = 3
	normal.corner_radius_bottom_left = 3
	normal.corner_radius_bottom_right = 3
	normal.content_margin_left = 20.0
	normal.content_margin_right = 16.0
	button.add_theme_stylebox_override("normal", normal)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.96, 0.69, 0.24, 1.0) if is_primary else Color(0.22, 0.14, 0.055, 0.98)
	hover.border_color = Color(1.0, 0.82, 0.48, 0.98)
	hover.set_border_width_all(2)
	hover.shadow_color = Color(accent.r, accent.g, accent.b, 0.48)
	hover.shadow_size = 12
	hover.shadow_offset = Vector2.ZERO
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("focus", hover)

	var pressed := hover.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.62, 0.37, 0.08, 1.0) if is_primary else Color(0.13, 0.09, 0.035, 1.0)
	pressed.shadow_size = 6
	button.add_theme_stylebox_override("pressed", pressed)

	var indicator := ColorRect.new()
	indicator.name = "NeonHoverIndicator"
	indicator.color = Color(1.0, 0.73, 0.28)
	indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	indicator.anchor_left = 0.0
	indicator.anchor_top = 0.5
	indicator.anchor_bottom = 0.5
	indicator.offset_left = 5.0
	indicator.offset_top = -0.0
	indicator.offset_right = 8.0
	indicator.offset_bottom = 0.0
	indicator.modulate.a = 0.0
	button.add_child(indicator)

	button.mouse_entered.connect(func():
		if not is_instance_valid(button) or not button.is_visible_in_tree() or button.disabled:
			return
		var tween := create_tween().set_parallel(true)
		tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(button, "scale", Vector2(1.045, 1.045), 0.18)
		tween.tween_property(indicator, "modulate:a", 1.0, 0.18)
		tween.tween_property(indicator, "offset_top", -button.size.y * 0.30, 0.18)
		tween.tween_property(indicator, "offset_bottom", button.size.y * 0.30, 0.18)
	)
	button.mouse_exited.connect(func():
		if not is_instance_valid(button):
			return
		var tween := create_tween().set_parallel(true)
		tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		tween.tween_property(button, "scale", Vector2.ONE, 0.24)
		tween.tween_property(indicator, "modulate:a", 0.0, 0.24)
		tween.tween_property(indicator, "offset_top", 0.0, 0.24)
		tween.tween_property(indicator, "offset_bottom", 0.0, 0.24)
	)
	button.button_down.connect(func():
		if not is_instance_valid(button):
			return
		var tween := create_tween()
		tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(button, "scale", Vector2(0.975, 0.975), 0.07)
	)
	button.button_up.connect(func():
		if not is_instance_valid(button):
			return
		var target := Vector2(1.045, 1.045) if button.is_hovered() else Vector2.ONE
		var tween := create_tween()
		tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(button, "scale", target, 0.12)
	)

func _set_menu_chrome_visible(visible: bool) -> void:
	for key in ["menu_brand_title", "menu_brand_subtitle", "menu_footer", "menu_build_label", "menu_wallet_header"]:
		var control := get_meta(key, null) as Control
		if is_instance_valid(control):
			control.visible = visible

func _show_intro() -> void:
	_set_menu_chrome_visible(true)
	game_state = GameState.INTRO
	menu_backdrop.visible = false
	menu_ambience.visible = true
	map_manager.set_scrolling(false)
	status_label.visible = true
	status_label.text = "GRISHAJUMP"
	status_label.modulate.a = 0.0
	status_label.scale = Vector2(0.92, 0.92)
	primary_button.visible = false
	secondary_button.visible = false
	map_button.visible = false
	shop_button.visible = false
	settings_button.visible = false
	character_button.visible = false
	exit_button.visible = false
	character_panel.visible = false
	shop_panel.visible = false
	settings_panel.visible = false
	hud_score.visible = false
	hud_coins.visible = false
	jetpack_button.visible = false
	jump_button.visible = false
	slide_button.visible = false
	pause_button.visible = false
	powerup_label.text = ""
	visual_root.scale = Vector3.ONE * 1.0
	animation_controller.play_state("dance")
	var intro_tween := create_tween()
	intro_tween.set_parallel(true)
	intro_tween.tween_property(status_label, "modulate:a", 1.0, 0.65)
	intro_tween.tween_property(status_label, "scale", Vector2.ONE, 0.65).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(3.6).timeout
	if game_state == GameState.INTRO:
		_show_menu()

func _show_menu() -> void:
	_set_menu_chrome_visible(true)
	game_state = GameState.MENU
	audio_manager.set_music_theme("menu")
	menu_ambience.visible = true
	menu_backdrop.visible = true
	map_manager.set_scrolling(false)
	get_tree().paused = false
	if is_instance_valid(player):
		player.reset_to_menu_pose()
	jetpack_available = false
	jetpack_button.visible = false
	jump_button.visible = false
	slide_button.visible = false
	pause_button.visible = false
	powerup_label.text = ""
	shop_open = false
	settings_open = false
	achievements_open = false
	shop_panel.visible = false
	settings_panel.visible = false
	achievements_panel.visible = false
	shop_button.visible = true
	settings_button.visible = true
	status_label.visible = true
	shop_button.text = "УЛУЧШЕНИЯ"
	settings_button.text = "НАСТРОЙКИ"
	character_button.text = "ПЕРСОНАЖ"
	character_button.visible = true
	achievements_button.visible = true
	exit_button.visible = true
	character_open = false
	character_panel.visible = false
	achievements_button.text = "ДОСТИЖЕНИЯ"
	visual_root.scale = Vector3.ONE * 1.0
	animation_controller.play_state("dance")
	status_label.text = "ГЛАВНОЕ МЕНЮ"
	var wallet_header := get_meta("menu_wallet_header") as Label
	if is_instance_valid(wallet_header):
		wallet_header.text = "◆  %d     РЕКОРД  %d м" % [wallet_coins, best_distance]
	if is_instance_valid(menu_stage_root):
		menu_stage_root.visible = true
	primary_button.text = "НОВАЯ ИГРА"
	primary_button.visible = true
	secondary_button.text = "КАРТА: " + MAP_NAMES[selected_map]
	secondary_button.visible = true
	map_button.visible = false
	hud_score.visible = false
	hud_coins.visible = false
	_animate_menu_entry()

func _animate_menu_entry() -> void:
	var menu_items: Array[Control] = [
		status_label,
		primary_button,
		secondary_button,
		shop_button,
		settings_button,
		character_button,
		achievements_button,
		exit_button
	]
	var index := 0
	for item in menu_items:
		if not is_instance_valid(item) or not item.visible:
			continue
		item.modulate.a = 0.0
		item.scale = Vector2(0.94, 0.94)
		var tween := create_tween()
		tween.set_parallel(true)
		tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(item, "modulate:a", 1.0, 0.24).set_delay(float(index) * 0.055)
		tween.tween_property(item, "scale", Vector2.ONE, 0.28).set_delay(float(index) * 0.055)
		index += 1


func _start_run() -> void:
	_set_menu_chrome_visible(false)
	get_tree().paused = false
	audio_manager.set_music_theme("run")
	player.set_physics_process(true)
	distance_score = 0.0
	coins = 0
	rewards_settled = false
	jetpack_available = false
	_gameplay_touch_active = false
	jetpack_button.visible = false
	jump_button.visible = true
	slide_button.visible = true
	pause_button.visible = true
	visual_root.scale = Vector3.ONE * 0.72
	player.reset_for_run()
	animation_controller.play_state("run")
	obstacle_generator.reset()
	map_manager.set_scrolling(true)
	game_state = GameState.RUNNING
	menu_backdrop.visible = false
	menu_ambience.visible = false
	menu_stage_root.visible = false
	status_label.visible = false
	primary_button.visible = false
	secondary_button.visible = false
	map_button.visible = false
	shop_button.visible = false
	shop_panel.visible = false
	settings_panel.visible = false
	settings_button.visible = false
	character_button.visible = false
	exit_button.visible = false
	character_panel.visible = false
	hud_score.visible = true
	hud_coins.visible = true
	hud_score.text = "ДИСТАНЦИЯ  00000 м"
	hud_coins.text = "◆  0"
	powerup_label.text = ""

func _show_pause() -> void:
	if game_state != GameState.RUNNING:
		return
	_set_menu_chrome_visible(true)
	audio_manager.set_music_theme("menu")
	game_state = GameState.PAUSED
	menu_stage_root.visible = false
	jump_button.visible = false
	slide_button.visible = false
	pause_button.visible = false
	jetpack_button.visible = false
	# Freeze the current pose and clip in place; do not replace an airborne/run pose with idle.
	map_manager.set_scrolling(false)
	obstacle_generator.set_run_active(false)
	get_tree().paused = true
	menu_ambience.visible = true
	menu_backdrop.visible = true
	status_label.visible = true
	status_label.text = "ПАУЗА"
	primary_button.text = "ПРОДОЛЖИТЬ"
	primary_button.visible = true
	secondary_button.text = "В МЕНЮ"
	secondary_button.visible = true

func _show_game_over() -> void:
	if game_state != GameState.RUNNING:
		return
	_set_menu_chrome_visible(true)
	game_state = GameState.GAME_OVER
	menu_stage_root.visible = false
	jump_button.visible = false
	slide_button.visible = false
	pause_button.visible = false
	jetpack_button.visible = false
	player.set_physics_process(false)
	animation_controller.play_state("death")
	map_manager.set_scrolling(false)
	jetpack_button.visible = false
	obstacle_generator.set_run_active(false)
	if not rewards_settled:
		var payout := coins
		# SaveManager is the source of truth: shop purchases or other wallet
		# mutations may happen without updating this presentation cache.
		save_manager.add_wallet(payout)
		wallet_coins = int(save_manager.get_value("wallet", 0))
		best_distance = maxi(best_distance, int(distance_score))
		save_manager.set_value("best_distance", best_distance)
		save_manager.set_value("total_runs", int(save_manager.get_value("total_runs", 0)) + 1)
		save_manager.set_value("total_distance", int(save_manager.get_value("total_distance", 0)) + int(distance_score))
		save_manager.set_value("total_coins", int(save_manager.get_value("total_coins", 0)) + payout)
		_evaluate_achievements()
		save_manager.save_progress()
		rewards_settled = true
	menu_ambience.visible = true
	menu_backdrop.visible = true
	status_label.visible = true
	status_label.text = "ЗАБЕГ ОКОНЧЕН\n%d м   ◆ %d\nБАНК: %d" % [int(distance_score), coins, wallet_coins]
	primary_button.text = "ЕЩЁ РАЗ"
	primary_button.visible = true
	secondary_button.text = "В МЕНЮ"
	secondary_button.visible = true


func _record_map_visit(map_id: int) -> void:
	var visited: Array = save_manager.get_value("maps_visited", [0])
	if map_id >= 0 and map_id < MAP_NAMES.size() and not visited.has(map_id):
		visited.append(map_id)
		save_manager.set_value("maps_visited", visited)

func _evaluate_achievements() -> void:
	var unlocked: Array = save_manager.get_value("unlocked_achievements", [])
	var total_runs := int(save_manager.get_value("total_runs", 0))
	var checks := {
		"first_run": total_runs >= 1,
		"distance_1000": distance_score >= 1000.0,
		"distance_5000": distance_score >= 5000.0,
		"coins_100": coins >= 100,
		"runs_10": total_runs >= 10,
		"all_maps": (save_manager.get_value("maps_visited", [0]) as Array).size() >= MAP_NAMES.size()
	}
	var changed := false
	for achievement_id in checks:
		if bool(checks[achievement_id]) and not unlocked.has(achievement_id):
			unlocked.append(achievement_id)
			changed = true
	if changed:
		save_manager.set_value("unlocked_achievements", unlocked)

func _toggle_achievements() -> void:
	if game_state != GameState.MENU:
		return
	if achievements_open:
		_show_menu()
		return
	shop_open = false
	settings_open = false
	character_open = false
	achievements_open = true
	shop_panel.visible = false
	settings_panel.visible = false
	character_panel.visible = false
	achievements_panel.visible = true
	status_label.visible = false
	primary_button.visible = false
	secondary_button.visible = false
	map_button.visible = false
	shop_button.visible = false
	settings_button.visible = false
	character_button.visible = false
	achievements_button.visible = false
	exit_button.visible = false
	_refresh_achievements_panel()

func _refresh_achievements_panel() -> void:
	for child in achievements_panel.get_children():
		child.queue_free()
	var definitions := [
		["first_run", "ПЕРВЫЙ ЗАБЕГ", "Заверши первый забег"],
		["distance_1000", "ТЫСЯЧА МЕТРОВ", "Преодолей 1 000 м за один забег"],
		["distance_5000", "ПЯТЬ КИЛОМЕТРОВ", "Преодолей 5 000 м за один забег"],
		["coins_100", "ЗОЛОТАЯ СОТНЯ", "Собери 100 монет за один забег"],
		["runs_10", "ДЕСЯТЬ ЗАБЕГОВ", "Заверши 10 забегов"],
		["all_maps", "ИССЛЕДОВАТЕЛЬ", "Посети все три карты"]
	]
	var unlocked: Array = save_manager.get_value("unlocked_achievements", [])
	var heading := Label.new()
	heading.text = "ДОСТИЖЕНИЯ  %d/%d" % [unlocked.size(), definitions.size()]
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 26)
	heading.add_theme_color_override("font_color", Color(1.0, 0.78, 0.38))
	achievements_panel.add_child(heading)

	var progress := Label.new()
	progress.text = "ОТКРЫТО %d ИЗ %d  •  ПРОДОЛЖАЙ ЗАБЕГИ" % [unlocked.size(), definitions.size()]
	progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	progress.add_theme_font_size_override("font_size", 14)
	progress.add_theme_color_override("font_color", Color(0.82, 0.76, 0.64))
	achievements_panel.add_child(progress)

	for definition in definitions:
		var achievement_id: String = definition[0]
		var completed := unlocked.has(achievement_id)
		var row := HBoxContainer.new()
		row.name = "AchievementRow_" + achievement_id
		row.custom_minimum_size = Vector2(410.0, 43.0)
		row.add_theme_constant_override("separation", 10)
		var marker := Label.new()
		marker.text = "✓" if completed else "○"
		marker.custom_minimum_size = Vector2(28.0, 32.0)
		marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		marker.add_theme_font_size_override("font_size", 22)
		marker.add_theme_color_override("font_color", Color(0.42, 0.92, 0.60) if completed else Color(0.58, 0.56, 0.52))
		row.add_child(marker)
		var copy := VBoxContainer.new()
		copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		copy.add_theme_constant_override("separation", 0)
		var title := Label.new()
		title.text = str(definition[1])
		title.add_theme_font_size_override("font_size", 16)
		title.add_theme_color_override("font_color", Color(0.96, 0.88, 0.72) if completed else Color(0.70, 0.68, 0.63))
		copy.add_child(title)
		var description := Label.new()
		description.text = str(definition[2])
		description.add_theme_font_size_override("font_size", 12)
		description.add_theme_color_override("font_color", Color(0.68, 0.66, 0.61))
		copy.add_child(description)
		row.add_child(copy)
		achievements_panel.add_child(row)

	var back_button := Button.new()
	back_button.text = "НАЗАД"
	back_button.custom_minimum_size = Vector2(410.0, 46.0)
	back_button.pressed.connect(_show_menu)
	achievements_panel.add_child(back_button)
	_style_menu_button(back_button)

func _build_achievements_summary() -> String:
	var definitions := [
		["first_run", "Первый забег"],
		["distance_1000", "Тысяча метров"],
		["distance_5000", "Пять километров"],
		["coins_100", "Золотая сотня"],
		["runs_10", "Десять забегов"],
		["all_maps", "Исследователь"]
	]
	var unlocked: Array = save_manager.get_value("unlocked_achievements", [])
	var lines := ["ДОСТИЖЕНИЯ  %d/%d" % [unlocked.size(), definitions.size()]]
	for definition in definitions:
		var completed: bool = unlocked.has(definition[0])
		lines.append("%s %s" % ["✓" if completed else "○", definition[1]])
	return "\n".join(lines)

func _on_slide_pressed() -> void:
	if game_state == GameState.RUNNING:
		player.request_slide()

func _on_jump_pressed() -> void:
	if game_state == GameState.RUNNING and is_instance_valid(player):
		player.request_jump()

func _on_pause_pressed() -> void:
	_show_pause()

func _on_primary_pressed() -> void:
	match game_state:
		GameState.MENU, GameState.GAME_OVER:
			_start_run()
		GameState.PAUSED:
			audio_manager.set_music_theme("run")
			game_state = GameState.RUNNING
			jump_button.visible = true
			pause_button.visible = true
			jetpack_button.visible = jetpack_available
			# SceneTree pause preserves the exact AnimationPlayer position; resume without restarting the run clip.
			map_manager.set_scrolling(true)
			get_tree().paused = false
			obstacle_generator.set_run_active(true)
			status_label.visible = false
			primary_button.visible = false
			secondary_button.visible = false

func _on_secondary_pressed() -> void:
	if game_state == GameState.MENU:
		_on_map_pressed()
	elif game_state == GameState.PAUSED or game_state == GameState.GAME_OVER:
		_show_menu()

func _on_map_pressed() -> void:
	selected_map = (selected_map + 1) % MAP_NAMES.size()
	map_manager.configure(selected_map)
	obstacle_generator.set_map(selected_map)
	_apply_biome_atmosphere()
	save_manager.set_value("selected_map", selected_map)
	_record_map_visit(selected_map)
	_evaluate_achievements()
	save_manager.save_progress()
	map_button.text = MAP_NAMES[selected_map]
	if game_state == GameState.MENU:
		secondary_button.text = "КАРТА: " + MAP_NAMES[selected_map]

func _on_obstacle_hit() -> void:
	audio_manager.play_event("death")
	_show_game_over()

func _on_coin_collected() -> void:
	audio_manager.play_event("coin")
	coins += shop_manager.get_coin_multiplier(save_manager)
	hud_coins.text = "◆  %d" % coins
	# Fast gold pulse confirms each pickup without obscuring the playfield.
	var coin_pulse := create_tween()
	coin_pulse.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	coin_pulse.tween_property(hud_coins, "scale", Vector2(1.22, 1.22), 0.075)
	coin_pulse.tween_property(hud_coins, "scale", Vector2.ONE, 0.16)

func _on_powerup_collected(kind: String) -> void:
	audio_manager.play_event("powerup")
	if kind == "jetpack":
		jetpack_available = true
		jetpack_button.visible = true
		jetpack_button.text = "РАНЕЦ ГОТОВ"
	elif kind == "boots":
		player.activate_super_jump(1.75)
		powerup_label.text = "СУПЕРПРЫЖОК!"
	var pickup_pulse := create_tween()
	pickup_pulse.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pickup_pulse.tween_property(powerup_label, "scale", Vector2(1.16, 1.16), 0.09)
	pickup_pulse.tween_property(powerup_label, "scale", Vector2.ONE, 0.2)

func _on_jetpack_pressed() -> void:
	if game_state == GameState.RUNNING and jetpack_available:
		jetpack_available = false
		jetpack_button.visible = false
		player.activate_jetpack(shop_manager.get_jetpack_duration(save_manager))

func _on_player_landed() -> void:
	audio_manager.play_event("land")
	animation_controller.play_state("landing")
	await get_tree().create_timer(0.32).timeout
	# A buffered jump or a power-up may have started a newer clip during the
	# landing blend. Never let this delayed callback overwrite that animation.
	if game_state == GameState.RUNNING and player.is_on_floor() and animation_controller.current_state == "landing":
		animation_controller.play_state("run")

func _on_player_slid() -> void:
	if game_state == GameState.RUNNING:
		animation_controller.play_state("slide")

func _on_player_slide_ended() -> void:
	if game_state == GameState.RUNNING and player.is_on_floor():
		animation_controller.play_state("run")

func _on_player_jumped() -> void:
	audio_manager.play_event("jump")
	animation_controller.play_state("jump")

func _on_super_jump() -> void:
	audio_manager.play_event("jump")
	animation_controller.play_state("super_jump")

func _on_player_falling() -> void:
	if game_state == GameState.RUNNING:
		animation_controller.play_state("fall")

func _on_jetpack_started() -> void:
	audio_manager.play_event("jetpack")
	animation_controller.play_state("jetpack_start")
	await get_tree().create_timer(0.35).timeout
	if game_state == GameState.RUNNING and player.is_jetpack_active():
		animation_controller.play_state("jetpack_fly")

func _on_jetpack_ended() -> void:
	animation_controller.play_state("jetpack_end")
	await get_tree().create_timer(0.28).timeout
	# Do not replace a jump/death/landing clip if another state began while
	# the jetpack shutdown animation was blending out.
	if game_state == GameState.RUNNING and animation_controller.current_state == "jetpack_end":
		animation_controller.play_state("fall" if not player.is_on_floor() else "run")


func _toggle_shop() -> void:
	if game_state != GameState.MENU:
		return
	shop_open = not shop_open
	shop_panel.visible = shop_open
	status_label.visible = not shop_open
	primary_button.visible = not shop_open
	secondary_button.visible = not shop_open
	map_button.visible = not shop_open
	shop_button.text = "ЗАКРЫТЬ" if shop_open else "УЛУЧШЕНИЯ"
	settings_button.visible = not shop_open
	character_button.visible = not shop_open
	achievements_button.visible = not shop_open
	exit_button.visible = not shop_open
	if shop_open:
		_refresh_shop()

func _refresh_shop() -> void:
	for child in shop_panel.get_children():
		child.queue_free()
	var heading := Label.new()
	heading.text = "МАГАЗИН  •  БАНК: %d" % wallet_coins
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 24)
	shop_panel.add_child(heading)
	for upgrade_id in ["jump_level", "jetpack_level", "coin_level"]:
		var level := shop_manager.get_level(save_manager, upgrade_id)
		var cost := shop_manager.get_cost(upgrade_id, level)
		var title := str(shop_manager.UPGRADES[upgrade_id].title)
		var button := Button.new()
		button.custom_minimum_size = Vector2(420.0, 62.0)
		button.add_theme_font_size_override("font_size", 18)
		if cost < 0:
			button.text = "%s  •  УРОВЕНЬ %d  •  MAX" % [title, level]
			button.disabled = true
		else:
			button.text = "%s  •  УР. %d/%d  •  %d ◆" % [title, level, GrishaShopManager.MAX_LEVEL, cost]
			button.pressed.connect(_buy_upgrade.bind(upgrade_id))
		shop_panel.add_child(button)
		_style_menu_button(button)

func _buy_upgrade(upgrade_id: String) -> void:
	if shop_manager.purchase(upgrade_id, save_manager):
		wallet_coins = int(save_manager.get_value("wallet", 0))
		player.set_jump_upgrade(int(save_manager.get_value("jump_level", 0)))
		_refresh_shop()
		audio_manager.play_event("purchase")
		status_label.text = "ПОКУПКА УСПЕШНА"
		shop_button.text = "УЛУЧШЕНИЯ"
	else:
		status_label.text = "НЕ ХВАТАЕТ МОНЕТ"


func _toggle_settings() -> void:
	if game_state != GameState.MENU:
		return
	settings_open = not settings_open
	settings_panel.visible = settings_open
	status_label.visible = not settings_open
	primary_button.visible = not settings_open
	secondary_button.visible = not settings_open
	map_button.visible = not settings_open
	shop_button.visible = not settings_open
	character_button.visible = not settings_open
	achievements_button.visible = not settings_open
	exit_button.visible = not settings_open
	settings_button.text = "ЗАКРЫТЬ" if settings_open else "НАСТРОЙКИ"
	if settings_open:
		_refresh_settings()

func _refresh_settings() -> void:
	for child in settings_panel.get_children():
		child.queue_free()
	var heading := Label.new()
	heading.text = "НАСТРОЙКИ ЗВУКА"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 24)
	settings_panel.add_child(heading)

	var music_toggle := CheckBox.new()
	music_toggle.text = "МУЗЫКА"
	music_toggle.button_pressed = bool(save_manager.get_value("music_enabled", true))
	music_toggle.add_theme_font_size_override("font_size", 20)
	music_toggle.toggled.connect(_on_music_toggled)
	settings_panel.add_child(music_toggle)

	var sfx_toggle := CheckBox.new()
	sfx_toggle.text = "ЗВУКОВЫЕ ЭФФЕКТЫ"
	sfx_toggle.button_pressed = bool(save_manager.get_value("sfx_enabled", true))
	sfx_toggle.add_theme_font_size_override("font_size", 20)
	sfx_toggle.toggled.connect(_on_sfx_toggled)
	settings_panel.add_child(sfx_toggle)

	var music_label := Label.new()
	music_label.text = "ГРОМКОСТЬ МУЗЫКИ"
	settings_panel.add_child(music_label)
	var music_slider := HSlider.new()
	music_slider.min_value = 0.0
	music_slider.max_value = 1.0
	music_slider.step = 0.05
	music_slider.value = float(save_manager.get_value("music_volume", 0.75))
	music_slider.value_changed.connect(_on_music_volume_changed)
	settings_panel.add_child(music_slider)

	var sfx_label := Label.new()
	sfx_label.text = "ГРОМКОСТЬ ЭФФЕКТОВ"
	settings_panel.add_child(sfx_label)
	var sfx_slider := HSlider.new()
	sfx_slider.min_value = 0.0
	sfx_slider.max_value = 1.0
	sfx_slider.step = 0.05
	sfx_slider.value = float(save_manager.get_value("sfx_volume", 0.9))
	sfx_slider.value_changed.connect(_on_sfx_volume_changed)
	settings_panel.add_child(sfx_slider)

func _apply_audio_settings() -> void:
	audio_manager.configure(
		bool(save_manager.get_value("music_enabled", true)),
		bool(save_manager.get_value("sfx_enabled", true)),
		float(save_manager.get_value("music_volume", 0.75)),
		float(save_manager.get_value("sfx_volume", 0.9))
	)
	save_manager.save_progress()

func _on_music_toggled(enabled: bool) -> void:
	save_manager.set_value("music_enabled", enabled)
	_apply_audio_settings()

func _on_sfx_toggled(enabled: bool) -> void:
	save_manager.set_value("sfx_enabled", enabled)
	_apply_audio_settings()

func _on_music_volume_changed(value: float) -> void:
	save_manager.set_value("music_volume", value)
	_apply_audio_settings()

func _on_sfx_volume_changed(value: float) -> void:
	save_manager.set_value("sfx_volume", value)
	_apply_audio_settings()

func _toggle_character() -> void:
	if game_state != GameState.MENU:
		return
	character_open = true
	character_panel.visible = true
	status_label.visible = false
	primary_button.visible = false
	secondary_button.visible = false
	map_button.visible = false
	shop_button.visible = false
	settings_button.visible = false
	character_button.visible = false
	achievements_button.visible = false
	exit_button.visible = false
	_refresh_character_panel()
	animation_controller.play_state("dance")

func _refresh_character_panel() -> void:
	for child in character_panel.get_children():
		child.queue_free()
	var heading := Label.new()
	heading.text = "ГРИША  •  ПТТ"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 30)
	character_panel.add_child(heading)

	var description := Label.new()
	description.text = "ОСНОВНОЙ ПЕРСОНАЖ\nПроведи пальцем по модели, чтобы повернуть её."
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	description.add_theme_font_size_override("font_size", 19)
	character_panel.add_child(description)

	var stats := Label.new()
	stats.text = "РЕКОРД: %d м   •   ЗАБЕГОВ: %d\nВСЕГО МОНЕТ: %d" % [
		int(save_manager.get_value("best_distance", 0)),
		int(save_manager.get_value("total_runs", 0)),
		int(save_manager.get_value("total_coins", 0))
	]
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats.add_theme_font_size_override("font_size", 18)
	character_panel.add_child(stats)

	var dance_button := Button.new()
	dance_button.text = "ТАНЦЕВАТЬ"
	dance_button.custom_minimum_size = Vector2(420.0, 58.0)
	dance_button.add_theme_font_size_override("font_size", 20)
	dance_button.pressed.connect(func(): animation_controller.play_state("dance"))
	character_panel.add_child(dance_button)

	var choose_button := Button.new()
	choose_button.text = "ВЫБРАТЬ ГРИШУ"
	choose_button.custom_minimum_size = Vector2(420.0, 58.0)
	choose_button.add_theme_font_size_override("font_size", 20)
	choose_button.pressed.connect(_on_character_chosen)
	character_panel.add_child(choose_button)

	var back_button := Button.new()
	back_button.text = "НАЗАД"
	back_button.custom_minimum_size = Vector2(420.0, 52.0)
	back_button.pressed.connect(_show_menu)
	character_panel.add_child(back_button)
	_style_menu_button(dance_button)
	_style_menu_button(choose_button)
	_style_menu_button(back_button)

func _on_character_chosen() -> void:
	save_manager.set_value("selected_character", "grisha")
	save_manager.save_progress()
	_show_menu()

func _on_exit_pressed() -> void:
	get_tree().quit()

func _input(event: InputEvent) -> void:
	if character_open:
		if event is InputEventScreenDrag:
			visual_root.rotate_y(event.relative.x * 0.008)
		return
	if game_state != GameState.RUNNING or not event is InputEventScreenTouch:
		return
	var touch := event as InputEventScreenTouch
	if touch.pressed:
		var viewport_size: Vector2 = get_viewport().get_visible_rect().size
		var touches_control_strip := touch.position.y >= viewport_size.y * 0.78
		var touches_pause := touch.position.x >= viewport_size.x - 130.0 and touch.position.y <= 110.0
		_gameplay_touch_active = not touches_control_strip and not touches_pause
		_gameplay_touch_start = touch.position
	elif _gameplay_touch_active:
		_gameplay_touch_active = false
		_handle_gameplay_swipe(_gameplay_touch_start, touch.position)

func _handle_gameplay_swipe(start: Vector2, finish: Vector2) -> bool:
	if game_state != GameState.RUNNING or not is_instance_valid(player):
		return false
	var movement := finish - start
	if absf(movement.y) < 58.0 or absf(movement.y) < absf(movement.x) * 1.15:
		return false
	if movement.y < 0.0:
		_on_jump_pressed()
	else:
		_on_slide_pressed()
	return true
