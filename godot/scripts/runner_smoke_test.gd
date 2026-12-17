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
	for property_name in ["player", "chaser", "camera", "game_hud", "menu_screen"]:
		if game.get(property_name) == null:
			push_error("RUNNER_SMOKE_TEST: missing runtime property " + property_name)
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
	if not bool(game.get("game_started")):
		push_error("RUNNER_SMOKE_TEST: gameplay did not start")
		game.queue_free()
		quit(1)
		return
	for frame_index in range(90):
		await process_frame
	if game.get("player_animator") == null or game.get("chaser_animator") == null:
		push_error("RUNNER_SMOKE_TEST: character animation players are missing")
		game.queue_free()
		quit(1)
		return
	print("RUNNER_SMOKE_TEST: PASS")
	game.queue_free()
	quit(0)
