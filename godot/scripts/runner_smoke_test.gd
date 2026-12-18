extends SceneTree

func _initialize() -> void:
	call_deferred("_run_scene_smoke_test")

func _run_scene_smoke_test() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		push_error("RUNNER_SMOKE_TEST: main scene failed to load")
		quit(1)
		return
	var game := packed.instantiate()
	root.add_child(game)
	await process_frame
	# The 3D menu must show a calm idle pose, not the live running cycle.
	var menu_player_animator := game.get("player_animator") as AnimationPlayer
	var menu_chaser_animator := game.get("chaser_animator") as AnimationPlayer
	if menu_player_animator == null or menu_chaser_animator == null:
		push_error("RUNNER_SMOKE_TEST: menu character animation players are missing")
		game.queue_free()
		quit(1)
		return
	if menu_player_animator.current_animation != "Grisha_Idle" or menu_chaser_animator.current_animation != "Pursuer_Idle":
		push_error("RUNNER_SMOKE_TEST: main menu did not activate idle character animations")
		game.queue_free()
		quit(1)
		return
	if menu_player_animator.get_animation("Grisha_Idle").loop_mode != Animation.LOOP_LINEAR:
		push_error("RUNNER_SMOKE_TEST: Grisha idle animation is not looping")
		game.queue_free()
		quit(1)
		return
	# Menu button pivot must be centered so press scaling does not drift.
	var menu_buttons := game.find_children("*", "Button", true, false)
	if menu_buttons.is_empty():
		push_error("RUNNER_SMOKE_TEST: menu buttons were not created")
		game.queue_free()
		quit(1)
		return
	var first_menu_button := menu_buttons[0] as Button
	game.call("_update_3d_button_pivot", first_menu_button)
	if not first_menu_button.pivot_offset.is_equal_approx(first_menu_button.size * 0.5):
		push_error("RUNNER_SMOKE_TEST: menu button pivot is not centered")
		game.queue_free()
		quit(1)
		return
	# Shop rejects unknown IDs, insufficient funds, and capped upgrades.
	var original_coins := int(game.get("total_coins"))
	var original_magnet := int(game.get("magnet_upgrade"))
	var original_jet := int(game.get("jet_upgrade"))
	game.set("total_coins", 100)
	game.call("_purchase_upgrade", "not_a_real_upgrade")
	if int(game.get("total_coins")) != 100:
		push_error("RUNNER_SMOKE_TEST: unknown upgrade ID deducted coins")
		game.queue_free()
		quit(1)
		return
	game.call("_purchase_upgrade", "magnet")
	if int(game.get("total_coins")) != 50 or int(game.get("magnet_upgrade")) != original_magnet + 1:
		push_error("RUNNER_SMOKE_TEST: valid magnet purchase did not charge 50 coins and increment level")
		game.queue_free()
		quit(1)
		return
	game.set("total_coins", 0)
	game.call("_purchase_upgrade", "jet")
	if int(game.get("total_coins")) != 0 or int(game.get("jet_upgrade")) != original_jet:
		push_error("RUNNER_SMOKE_TEST: purchase with insufficient coins changed wallet or upgrade")
		game.queue_free()
		quit(1)
		return
	game.set("magnet_upgrade", 5)
	game.set("total_coins", 1000)
	game.call("_purchase_upgrade", "magnet")
	if int(game.get("magnet_upgrade")) != 5 or int(game.get("total_coins")) != 1000:
		push_error("RUNNER_SMOKE_TEST: max-level upgrade was purchased")
		game.queue_free()
		quit(1)
		return
	game.set("total_coins", original_coins)
	game.set("magnet_upgrade", original_magnet)
	game.set("jet_upgrade", original_jet)
	for property_name in ["player", "chaser", "camera", "game_hud", "menu_screen"]:
		if game.get(property_name) == null:
			push_error("RUNNER_SMOKE_TEST: missing runtime property " + property_name)
			game.queue_free()
			quit(1)
			return
	if not (game.get("camera") as Camera3D).is_inside_tree():
		push_error("RUNNER_SMOKE_TEST: gameplay camera was not added to the scene tree")
		game.queue_free()
		quit(1)
		return
	var dynamic_track_root := game.get("dynamic_track_root") as Node3D
	var static_environment_root := game.get("static_environment_root") as Node3D
	if dynamic_track_root == null or static_environment_root == null:
		push_error("RUNNER_SMOKE_TEST: DynamicTrack or StaticEnvironment root is missing")
		game.queue_free()
		quit(1)
		return
	var track_segments: Array = game.get("track_segments")
	var scenery_segments: Array = game.get("scenery_segments")
	if track_segments.size() != 3 or scenery_segments.size() != 6:
		push_error("RUNNER_SMOKE_TEST: dynamic track must contain three segments and fixed scenery must contain six authored segments")
		game.queue_free()
		quit(1)
		return
	for track_segment in track_segments:
		if track_segment.get_parent() != dynamic_track_root:
			push_error("RUNNER_SMOKE_TEST: a moving track segment escaped DynamicTrack")
			game.queue_free()
			quit(1)
			return
	for scenery_segment in scenery_segments:
		if scenery_segment.get_parent() != static_environment_root:
			push_error("RUNNER_SMOKE_TEST: fixed scenery was attached outside StaticEnvironment")
			game.queue_free()
			quit(1)
			return
	var track_start_positions: Array[float] = []
	for track_segment in track_segments:
		track_start_positions.append(float(track_segment.position.z))
	var fixed_scenery_start_z := float(scenery_segments[0].position.z)
	var fixed_root_transform := static_environment_root.global_transform
	var fixed_wagons := static_environment_root.find_children("StaticFreightWagon_*", "Node3D", true, false)
	if fixed_wagons.size() != 8:
		push_error("RUNNER_SMOKE_TEST: rail yard must contain exactly eight fixed freight wagons")
		game.queue_free()
		quit(1)
		return
	var distant_warehouses := static_environment_root.find_children("DistantWarehouse_*", "Node3D", true, false)
	if distant_warehouses.size() != 12:
		push_error("RUNNER_SMOKE_TEST: fixed industrial skyline must contain twelve distant warehouse structures")
		game.queue_free()
		quit(1)
		return
	var wagon_start_positions: Array[Vector3] = []
	for wagon in fixed_wagons:
		if wagon.get_parent() != static_environment_root:
			push_error("RUNNER_SMOKE_TEST: a freight wagon escaped StaticEnvironment")
			game.queue_free()
			quit(1)
			return
		wagon_start_positions.append(wagon.global_position)
	game.call("_advance_track", 2.5)
	var track_moved := false
	for track_index in range(track_segments.size()):
		if not is_equal_approx(float(track_segments[track_index].position.z), track_start_positions[track_index]):
			track_moved = true
			break
	if not track_moved:
		push_error("RUNNER_SMOKE_TEST: DynamicTrack did not advance or recycle any segment")
		game.queue_free()
		quit(1)
		return
	var recycled_track_positions: Array[float] = []
	for track_segment in track_segments:
		recycled_track_positions.append(float(track_segment.position.z))
	recycled_track_positions.sort()
	for segment_index in range(1, recycled_track_positions.size()):
		if not is_equal_approx(recycled_track_positions[segment_index] - recycled_track_positions[segment_index - 1], 40.0):
			push_error("RUNNER_SMOKE_TEST: recycled track segments overlapped or lost their 40-unit spacing")
			game.queue_free()
			quit(1)
			return
	if not is_equal_approx(float(scenery_segments[0].position.z), fixed_scenery_start_z) or not static_environment_root.global_transform.is_equal_approx(fixed_root_transform):
		push_error("RUNNER_SMOKE_TEST: StaticEnvironment moved with DynamicTrack")
		game.queue_free()
		quit(1)
		return
	for wagon_index in range(fixed_wagons.size()):
		if not fixed_wagons[wagon_index].global_position.is_equal_approx(wagon_start_positions[wagon_index]):
			push_error("RUNNER_SMOKE_TEST: a freight wagon moved with DynamicTrack")
			game.queue_free()
			quit(1)
			return
	if not game.has_method("_start_game"):
		push_error("RUNNER_SMOKE_TEST: game start method missing")
		game.queue_free()
		quit(1)
		return
	game.call("_start_game")
	await process_frame
	_audit_mesh_nodes(game)
	var board_pickup: Node3D = game.call("_make_pickup", "board")
	if board_pickup == null or str(board_pickup.get_meta("pickup", "")) != "board" or board_pickup.get_child_count() < 3:
		push_error("RUNNER_SMOKE_TEST: hoverboard pickup model is incomplete")
		game.queue_free()
		quit(1)
		return
	var board_visual: Node3D = game.call("_make_hoverboard_visual")
	if board_visual == null or board_visual.get_child_count() < 3:
		push_error("RUNNER_SMOKE_TEST: player hoverboard visual is incomplete")
		game.queue_free()
		quit(1)
		return
	board_pickup.free()
	board_visual.free()
	# Safe-lane selection should minimize lane changes for the runner.
	var safe_test_lanes: Array[int] = [0, 2]
	if int(game.call("_choose_safe_lane", safe_test_lanes, 2)) != 2:
		push_error("RUNNER_SMOKE_TEST: safe lane selection ignored the current lane")
		game.queue_free()
		quit(1)
		return
	if int(game.call("_choose_safe_lane", safe_test_lanes, 1)) != 0:
		push_error("RUNNER_SMOKE_TEST: safe lane tie-break is not deterministic")
		game.queue_free()
		quit(1)
		return
	# Every generated wave must leave at least one lane open, and never
	# duplicate a blocked lane. Exercise both one- and two-lane patterns.
	for pattern_index in range(100):
		var blocked_lanes: Array = game.call("_roll_blocked_lanes")
		if blocked_lanes.size() < 1 or blocked_lanes.size() > 2:
			push_error("RUNNER_SMOKE_TEST: obstacle pattern blocks an invalid number of lanes")
			game.queue_free()
			quit(1)
			return
		var unique_lanes: Dictionary = {}
		for blocked_lane in blocked_lanes:
			if int(blocked_lane) < 0 or int(blocked_lane) > 2 or unique_lanes.has(int(blocked_lane)):
				push_error("RUNNER_SMOKE_TEST: obstacle pattern contains an invalid or duplicate lane")
				game.queue_free()
				quit(1)
				return
			unique_lanes[int(blocked_lane)] = true
		if 3 - blocked_lanes.size() < 1:
			push_error("RUNNER_SMOKE_TEST: obstacle pattern has no safe route")
			game.queue_free()
			quit(1)
			return
	var breakable_obstacle: Node3D = game.call("_make_obstacle", 0)
	if breakable_obstacle == null or not bool(breakable_obstacle.get_meta("destructible", false)):
		push_error("RUNNER_SMOKE_TEST: jump obstacle is not marked destructible")
		game.queue_free()
		quit(1)
		return
	game.add_child(breakable_obstacle)
	game.call("_destroy_obstacle", breakable_obstacle)
	var debris_count := 0
	for child in game.get_children():
		if child is RigidBody3D and bool(child.get_meta("debris_fragment", false)):
			debris_count += 1
	if debris_count != 12:
		push_error("RUNNER_SMOKE_TEST: obstacle destruction did not spawn 12 physical fragments")
		game.queue_free()
		quit(1)
		return
	breakable_obstacle.queue_free()
	if not bool(game.get("game_started")):
		push_error("RUNNER_SMOKE_TEST: gameplay did not start")
		game.queue_free()
		quit(1)
		return
	# The three mobile quality presets must update real renderer/world settings.
	game.call("_apply_quality_profile", "low")
	if game.get_viewport().msaa_3d != Viewport.MSAA_DISABLED or bool(game.get("sun_light").shadow_enabled) or bool(game.get("world_environment").glow_enabled):
		push_error("RUNNER_SMOKE_TEST: low quality profile did not disable expensive effects")
		game.queue_free()
		quit(1)
		return
	game.call("_apply_quality_profile", "medium")
	if game.get_viewport().msaa_3d != Viewport.MSAA_2X or not bool(game.get("sun_light").shadow_enabled):
		push_error("RUNNER_SMOKE_TEST: medium quality profile was not applied")
		game.queue_free()
		quit(1)
		return
	game.call("_apply_quality_profile", "high")
	if game.get_viewport().msaa_3d != Viewport.MSAA_4X or not bool(game.get("world_environment").glow_enabled):
		push_error("RUNNER_SMOKE_TEST: high quality profile was not applied")
		game.queue_free()
		quit(1)
		return
	game.call("_apply_quality_profile", "medium")

	var player_animator := game.get("player_animator") as AnimationPlayer
	var chaser_animator := game.get("chaser_animator") as AnimationPlayer
	if player_animator == null or chaser_animator == null:
		push_error("RUNNER_SMOKE_TEST: character animation players are missing")
		game.queue_free()
		quit(1)
		return
	# Assert the startup state before simulated gameplay can legitimately trigger
	# a collision/game-over animation from the initial obstacle wave.
	if player_animator.current_animation != "Grisha_Run" or chaser_animator.current_animation != "Pursuer_Run":
		push_error("RUNNER_SMOKE_TEST: initial run animations are not active")
		game.queue_free()
		quit(1)
		return

	# Coin pickup must keep its authored reaction long enough to be visible.
	game.call("_play_coin_pickup_feedback", (game.get("player") as Node3D).global_position)
	if player_animator.current_animation != "Grisha_CoinPickup" or float(game.get("animation_lock_time")) <= 0.0:
		push_error("RUNNER_SMOKE_TEST: coin pickup animation was not protected from immediate Run/Airborne override")
		game.queue_free()
		quit(1)
		return
	game.set("animation_lock_time", 0.0)
	game.call("_play_character_clip", player_animator, "Run")
	# Hoverboard crash protection must consume one hit and play the Stumble clip.
	game.set("board_time", 12.0)
	var board_visual_test: Node3D = game.get("board_visual")
	board_visual_test.visible = true
	game.call("_trigger_hoverboard_hit", (game.get("player") as Node3D).global_position)
	if float(game.get("board_time")) != 0.0 or board_visual_test.visible:
		push_error("RUNNER_SMOKE_TEST: hoverboard did not consume its protection on impact")
		game.queue_free()
		quit(1)
		return
	if player_animator.current_animation != "Grisha_Stumble" or float(game.get("animation_lock_time")) <= 0.0:
		push_error("RUNNER_SMOKE_TEST: hoverboard impact did not play the Stumble reaction")
		game.queue_free()
		quit(1)
		return
	game.set("animation_lock_time", 0.0)
	game.call("_play_character_clip", player_animator, "Run")
	# Advance each imported locomotion clip beyond one full duration. It must
	# remain selected and wrap its playback position instead of stopping.
	for entry in [
		{"animator": player_animator, "clip": "Grisha_Run"},
		{"animator": chaser_animator, "clip": "Pursuer_Run"}
	]:
		var animator: AnimationPlayer = entry.animator
		var clip_name: String = entry.clip
		var run_clip := animator.get_animation(clip_name)
		if run_clip == null or run_clip.loop_mode != Animation.LOOP_LINEAR:
			push_error("RUNNER_SMOKE_TEST: %s is not configured for linear looping" % clip_name)
			game.queue_free()
			quit(1)
			return
		animator.advance(run_clip.length * 1.25)
		if animator.current_animation != clip_name:
			push_error("RUNNER_SMOKE_TEST: %s stopped after one animation cycle" % clip_name)
			game.queue_free()
			quit(1)
			return
	if game.call("_is_swipe_action_ready", Vector2(0.0, -50.0)):
		push_error("RUNNER_SMOKE_TEST: short vertical swipe was accepted prematurely")
		game.queue_free()
		quit(1)
		return
	if not game.call("_is_swipe_action_ready", Vector2(0.0, -65.0)):
		push_error("RUNNER_SMOKE_TEST: jump swipe threshold was rejected")
		game.queue_free()
		quit(1)
		return
	if not game.call("_is_swipe_action_ready", Vector2(48.0, 0.0)):
		push_error("RUNNER_SMOKE_TEST: lane-change swipe threshold was rejected")
		game.queue_free()
		quit(1)
		return
	if game.call("_is_swipe_action_ready", Vector2(49.0, 64.0)):
		push_error("RUNNER_SMOKE_TEST: diagonal swipe was classified by its shorter axis")
		game.queue_free()
		quit(1)
		return
	game.set("vertical", 0.02)
	game.set("jump_velocity", -3.0)
	game.set("landing_time", 0.0)
	game.call("_physics_process", 0.016)
	if float(game.get("landing_time")) <= 0.0:
		push_error("RUNNER_SMOKE_TEST: jump landing did not enter its blended recovery state")
		game.queue_free()
		quit(1)
		return
	var first_landing_time := float(game.get("landing_time"))
	game.call("_physics_process", 0.04)
	if float(game.get("landing_time")) >= first_landing_time or float(game.get("landing_time")) <= 0.0:
		push_error("RUNNER_SMOKE_TEST: landing recovery did not progress smoothly")
		game.queue_free()
		quit(1)
		return
	player_animator.play("Grisha_GameOverFall")
	chaser_animator.play("Pursuer_GameOverFall")
	game.call("_restart_run")
	await process_frame
	if player_animator.current_animation != "Grisha_Run" or chaser_animator.current_animation != "Pursuer_Run":
		push_error("RUNNER_SMOKE_TEST: restart did not restore running animations")
		game.queue_free()
		quit(1)
		return
	# Corrupt save values must be normalized before they reach shop or HUD.
	var saved_progress := {
		"best_score": int(game.get("best_score")),
		"total_coins": int(game.get("total_coins")),
		"magnet_upgrade": int(game.get("magnet_upgrade")),
		"jet_upgrade": int(game.get("jet_upgrade")),
		"board_upgrade": int(game.get("board_upgrade")),
		"quality_profile": str(game.get("quality_profile"))
	}
	game.set("best_score", -10)
	game.set("total_coins", -500)
	game.set("magnet_upgrade", 99)
	game.set("jet_upgrade", -2)
	game.set("board_upgrade", 8)
	game.set("quality_profile", "ultra_untrusted")
	game.call("_sanitize_progress")
	if int(game.get("best_score")) != 0 or int(game.get("total_coins")) != 0:
		push_error("RUNNER_SMOKE_TEST: negative score or wallet was not sanitized")
		game.queue_free()
		quit(1)
		return
	if int(game.get("magnet_upgrade")) != 5 or int(game.get("jet_upgrade")) != 0 or int(game.get("board_upgrade")) != 5:
		push_error("RUNNER_SMOKE_TEST: upgrade levels were not clamped to 0..5")
		game.queue_free()
		quit(1)
		return
	if str(game.get("quality_profile")) != "high":
		push_error("RUNNER_SMOKE_TEST: invalid quality profile did not fall back to high")
		game.queue_free()
		quit(1)
		return
	for key in saved_progress:
		game.set(key, saved_progress[key])
	print("RUNNER_SMOKE_TEST: PASS")
	game.queue_free()
	quit(0)

func _audit_mesh_nodes(root_node: Node) -> void:
	var pending: Array[Node] = [root_node]
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		if node is MeshInstance3D:
			var mesh_instance := node as MeshInstance3D
			if mesh_instance.mesh == null:
				push_error("MESH_AUDIT: MeshInstance3D has null mesh: " + str(mesh_instance.get_path()))
		elif node is MultiMeshInstance3D:
			var multi_instance := node as MultiMeshInstance3D
			if multi_instance.multimesh == null:
				push_error("MESH_AUDIT: MultiMeshInstance3D has null multimesh: " + str(multi_instance.get_path()))
			elif multi_instance.multimesh.mesh == null:
				push_error("MESH_AUDIT: MultiMeshInstance3D has null source mesh: " + str(multi_instance.get_path()))
		for child in node.get_children():
			pending.append(child)
