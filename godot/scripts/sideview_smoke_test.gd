extends SceneTree

func _initialize() -> void:
	call_deferred("_run_sideview_tests")

func _run_sideview_tests() -> void:
	var packed := load("res://scenes/sideview_main.tscn") as PackedScene
	if packed == null:
		push_error("SIDEVIEW_TEST: active Android main scene failed to load")
		quit(1)
		return

	var game := packed.instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game.set_physics_process(false)

	var failures: Array[String] = []
	if int(ProjectSettings.get_setting("display/window/size/viewport_width", 0)) != 1280 or int(ProjectSettings.get_setting("display/window/size/viewport_height", 0)) != 720:
		failures.append("project viewport is not landscape 1280x720")
	if int(ProjectSettings.get_setting("display/window/handheld/orientation", -1)) != 0:
		failures.append("Android handheld orientation is not landscape")
	for test_view in [Vector2(1280.0, 720.0), Vector2(1440.0, 720.0), Vector2(1560.0, 720.0), Vector2(1600.0, 720.0)]:
		var test_scale: Vector2 = game.call("_responsive_scale", test_view)
		var logical_touch := Vector2(360.0, 745.0)
		var mapped_touch: Vector2 = game.call("_screen_to_game_for_view", logical_touch * test_scale, test_view)
		if mapped_touch.distance_to(logical_touch) > 0.01:
			failures.append("touch mapping did not round-trip on viewport %s" % test_view)
		var cards: Array = game.call("_hud_card_rects", test_view)
		if cards.size() != 4:
			failures.append("HUD did not create four metric cards on viewport %s" % test_view)
		else:
			var pause_left: float = test_view.x - 74.0
			for card in cards:
				if card.position.x < 0.0 or card.end.x > pause_left - 0.1:
					failures.append("HUD card is outside the safe width on viewport %s" % test_view)

	if bool(game.get("started")):
		failures.append("game must open in the main menu")

	if float(game.call("_run_animation_blend")) != 0.0:
		failures.append("main menu character should use the idle pose, not the running cycle")

	var game_view: Vector2 = game.get_viewport_rect().size
	var game_scale: Vector2 = game.call("_responsive_scale", game_view)
	# The world selector's visible Back button must match its touch hitbox.
	game.set("started", false)
	game.set("dead", false)
	game.set("menu_page", "worlds")
	var world_back_rect: Rect2 = game.call("_worlds_back_rect")
	var world_back_point := (world_back_rect.position + world_back_rect.size * 0.5) * game_scale
	var world_back_touch := InputEventScreenTouch.new()
	world_back_touch.pressed = true
	world_back_touch.position = world_back_point
	game.call("_input", world_back_touch)
	if str(game.get("menu_page")) != "home":
		failures.append("world selector Back button touch hitbox does not match its visible position")
	game.set("menu_page", "worlds")
	var old_world_back_point := Vector2(360.0, 805.0) * game_scale
	var old_world_back_touch := InputEventScreenTouch.new()
	old_world_back_touch.pressed = true
	old_world_back_touch.position = old_world_back_point
	game.call("_input", old_world_back_touch)
	if str(game.get("menu_page")) != "worlds":
		failures.append("world selector unexpectedly navigated from the old incorrect Back hitbox")
	game.set("menu_page", "home")
	game.set("started", false)
	var pause_rect: Rect2 = game.call("_pause_button_rect")
	var pause_screen_position := pause_rect.position * game_scale
	if pause_screen_position.distance_to(Vector2(game_view.x - 74.0, 15.0)) > 0.1:
		failures.append("pause button hitbox is misaligned with the responsive screen transform")

	var play_screen_position := Vector2(360.0, 745.0) * game_scale
	var play_touch_down := InputEventScreenTouch.new()
	play_touch_down.pressed = true
	play_touch_down.position = play_screen_position
	game.call("_input", play_touch_down)
	var play_touch_up := InputEventScreenTouch.new()
	play_touch_up.pressed = false
	play_touch_up.position = play_screen_position
	game.call("_input", play_touch_up)
	if not bool(game.get("started")) or float(game.get("slide")) > 0.0 or int(game.get("jumps")) != 2:
		failures.append("releasing the Play button was incorrectly interpreted as a gameplay swipe")

	game.set("upgrade_shield_level", 1)
	game.call("_start")
	if not bool(game.get("started")) or bool(game.get("paused")) or bool(game.get("dead")):
		failures.append("start action did not enter active gameplay")

	if float(game.call("_run_animation_blend")) < 0.99:
		failures.append("running animation blend did not activate during gameplay")
	game.set("dead", true)
	if float(game.call("_run_animation_blend")) != 0.0:
		failures.append("running animation did not stop after Game Over")
	game.set("dead", false)

	game.call("_jump")
	if int(game.get("jumps")) != 1 or float(game.get("vy")) >= 0.0:
		failures.append("first jump did not consume one jump and apply upward velocity")
	game.call("_jump")
	if int(game.get("jumps")) != 0:
		failures.append("double jump did not consume the second jump")
	var velocity_after_double_jump := float(game.get("vy"))
	game.call("_jump")
	if int(game.get("jumps")) != 0 or float(game.get("vy")) != velocity_after_double_jump:
		failures.append("third jump was incorrectly accepted")

	game.set("py", 1010.0)
	game.set("vy", 0.0)
	game.call("_slide")
	if float(game.get("slide")) <= 0.0:
		failures.append("ground slide did not activate")

	game.set("paused", true)
	var jumps_before_pause := int(game.get("jumps"))
	game.call("_jump")
	if int(game.get("jumps")) != jumps_before_pause:
		failures.append("jump input changed gameplay while paused")
	game.set("paused", false)

	game.set("shield_charges", 1)
	game.get("obstacles").append({"x": 170.0, "kind": 1, "hp": 1, "shake": 0.0})
	game.call("_check_hits")
	if bool(game.get("dead")) or int(game.get("shield_charges")) != 0 or not game.get("obstacles").is_empty():
		failures.append("shield did not absorb an obstacle collision")

	game.get("obstacles").append({"x": 170.0, "kind": 0, "hp": 1, "shake": 0.0})
	game.call("_check_hits")
	if bool(game.get("dead")) or not game.get("obstacles").is_empty():
		failures.append("breakable crate collision did not resolve")

	game.get("coins").append(Vector2(170.0, 990.0))
	var wallet_before_coin := int(game.get("wallet_coins"))
	var particles_before_coin: int = game.get("particles").size()
	game.call("_check_hits")
	if int(game.get("wallet_coins")) != wallet_before_coin + 1:
		failures.append("coin pickup did not increase the persistent wallet")
	if float(game.get("coin_pop_time")) <= 0.0:
		failures.append("coin pickup did not trigger the HUD counter animation")
	if game.get("particles").size() < particles_before_coin + 8:
		failures.append("coin pickup did not emit the golden sparkle burst")
	game.call("_check_hits")
	if int(game.get("wallet_coins")) != wallet_before_coin + 1:
		failures.append("a collected coin was awarded more than once")

	game.set("best", 8000)
	game.call("_select_world", 5)
	if int(game.get("selected_world")) != 5:
		failures.append("highest world did not unlock at the required best distance")
	game.set("distance", 9000.0)
	game.call("_end_run")
	if int(game.get("best")) != 9000 or float(game.get("record_flash_time")) <= 0.0:
		failures.append("new distance record did not trigger the record celebration")

	game.set("lifetime_distance", 5000.0)
	game.set("lifetime_coins", 100)
	game.set("obstacles_dodged", 50)
	game.set("quest_rewards", [false, false, false])
	var wallet_before_quests := int(game.get("wallet_coins"))
	for quest_index in range(3):
		game.call("_claim_quest", quest_index)
	if int(game.get("wallet_coins")) != wallet_before_quests + 300:
		failures.append("completed quests did not award all three rewards")
	if not game.get("quest_rewards").all(func(value): return value):
		failures.append("quest reward flags were not persisted in runtime state")

	game.set("wallet_coins", 500)
	game.set("unlocked_skins", [true, false, false, false])
	game.call("_select_skin", 3)
	if int(game.get("selected_skin")) != 3 or int(game.get("wallet_coins")) != 0:
		failures.append("skin purchase did not charge the wallet and select the skin")

	game.set("wallet_coins", 150)
	game.set("upgrade_coin_level", 0)
	game.set("upgrade_shield_level", 0)
	game.set("upgrade_magnet_level", 0)
	for upgrade_index in range(3):
		game.call("_buy_upgrade", upgrade_index)
	if int(game.get("upgrade_coin_level")) != 1 or int(game.get("upgrade_shield_level")) != 1 or int(game.get("upgrade_magnet_level")) != 1:
		failures.append("upgrade shop did not apply all three purchases")
	if int(game.get("wallet_coins")) != 0:
		failures.append("upgrade shop charged an incorrect total")

	game.call("_save_progress")
	var saved := ConfigFile.new()
	if saved.load("user://grisha_jump.cfg") != OK:
		failures.append("progress save file could not be reopened")
	else:
		if int(saved.get_value("progress", "best", -1)) != 9000:
			failures.append("best distance was not saved")
		if int(saved.get_value("progress", "wallet_coins", -1)) != 0:
			failures.append("wallet balance was not saved")
		if int(saved.get_value("world", "selected", -1)) != 5:
			failures.append("selected world was not saved")
		if int(saved.get_value("character", "selected_skin", -1)) != 3:
			failures.append("selected skin was not saved")

	game.free()
	await process_frame
	if failures.is_empty():
		print("SIDEVIEW_GAMEPLAY_TEST: PASS")
		quit(0)
		return

	for failure in failures:
		push_error("SIDEVIEW_GAMEPLAY_TEST: " + failure)
	quit(1)
