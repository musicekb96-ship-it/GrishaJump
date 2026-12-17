extends Node2D

const W := 720.0
const H := 1280.0
const GROUND := 1010.0
const PLAYER_X := 170.0
const GRAVITY := 2100.0
const SPEED := 500.0
const JUMP := -820.0

var py := GROUND
var vy := 0.0
var jumps := 2
var slide := 0.0
var landing_time := 0.0
var run_time := 0.0
var world_time := 0.0
var distance := 0.0
var coins_total := 0
var wallet_coins := 0
var best := 0
var started := false
var paused := false
var dead := false
var spawn_clock := 1.2
var coin_clock := 0.6
var bonus_clock := 7.0
var autosave_clock := 0.0
var bonuses: Array[Dictionary] = []
var magnet_time := 0.0
var shield_charges := 0
var jetpack_time := 0.0
var hoverboard_time := 0.0
var double_coin_time := 0.0
var extra_lives := 0
var particles: Array[Dictionary] = []
var obstacles: Array[Dictionary] = []
var coins: Array[Vector2] = []
var rng := RandomNumberGenerator.new()
var music_player: AudioStreamPlayer
var sfx_player: AudioStreamPlayer
var music_enabled := true
var sfx_enabled := true
var sfx_streams := {}
var menu_page := "home"
var upgrade_coin_level := 0
var upgrade_shield_level := 0
var upgrade_magnet_level := 0
var selected_world := 0
var lifetime_distance := 0.0
var lifetime_coins := 0
var obstacles_dodged := 0
var quest_rewards := [false, false, false]
var selected_skin := 0
var unlocked_skins := [true, false, false, false]
var _rounded_box_cache: Dictionary = {}
var _draw_scale := Vector2.ONE
var _draw_offset := Vector2.ZERO
var _active_draw_scale := Vector2.ONE
var _active_draw_offset := Vector2.ZERO
var coin_pop_time := 0.0
var record_flash_time := 0.0


func _set_world_transform() -> void:
	_active_draw_scale = _draw_scale
	_active_draw_offset = _draw_offset
	draw_set_transform(_draw_offset, 0.0, _draw_scale)

func _set_local_uniform_transform(center_x: float) -> void:
	_active_draw_scale = Vector2.ONE * _draw_scale.y
	_active_draw_offset = Vector2(_draw_offset.x + center_x * (_draw_scale.x - _draw_scale.y), _draw_offset.y)
	draw_set_transform(_active_draw_offset, 0.0, _active_draw_scale)

func _restore_world_transform() -> void:
	_set_world_transform()

func _responsive_scale(view: Vector2) -> Vector2:
	return Vector2(view.x / W, view.y / 1150.0)

func _hud_card_rects(view: Vector2) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	var margin := 16.0
	var gap := 8.0
	var pause_width := 58.0
	var card_width := (view.x - margin * 2.0 - pause_width - gap * 4.0) / 4.0
	for i in range(4):
		var x := margin + i * (card_width + gap)
		rects.append(Rect2(x, 12.0, card_width, 62.0))
	return rects

func _draw_text(font: Font, pos: Vector2, value: String, alignment: HorizontalAlignment, width: float, font_size: int, color: Color) -> void:
	var screen_pos := _active_draw_offset + pos * _active_draw_scale
	var screen_width := width * _active_draw_scale.x if width > 0.0 else -1.0
	draw_set_transform(Vector2.ZERO)
	draw_string(font, screen_pos, value, alignment, screen_width, font_size, color)
	draw_set_transform(_active_draw_offset, 0.0, _active_draw_scale)

func _draw_circle(pos: Vector2, radius: float, color: Color) -> void:
	var screen_pos := _active_draw_offset + pos * _active_draw_scale
	var screen_radius := radius * minf(_active_draw_scale.x, _active_draw_scale.y)
	draw_set_transform(Vector2.ZERO)
	draw_circle(screen_pos, screen_radius, color)
	draw_set_transform(_active_draw_offset, 0.0, _active_draw_scale)

func _draw_arc(center: Vector2, radius: float, start_angle: float, end_angle: float, point_count: int, color: Color, width: float = -1.0) -> void:
	var screen_center := _active_draw_offset + center * _active_draw_scale
	var screen_radius := radius * minf(_active_draw_scale.x, _active_draw_scale.y)
	var screen_width := width * minf(_active_draw_scale.x, _active_draw_scale.y)
	draw_set_transform(Vector2.ZERO)
	draw_arc(screen_center, screen_radius, start_angle, end_angle, point_count, color, screen_width)
	draw_set_transform(_active_draw_offset, 0.0, _active_draw_scale)

func _draw_rounded_rect(rect: Rect2, color: Color, radius: float) -> void:
	var key := "%s:%d" % [color.to_html(), roundi(radius)]
	var style := _rounded_box_cache.get(key) as StyleBoxFlat
	if style == null:
		style = StyleBoxFlat.new()
		style.bg_color = color
		var r := roundi(radius)
		style.corner_radius_top_left = r
		style.corner_radius_top_right = r
		style.corner_radius_bottom_left = r
		style.corner_radius_bottom_right = r
		_rounded_box_cache[key] = style
	draw_style_box(style, rect)


func _ready() -> void:
	rng.randomize()
	_load_best()
	_setup_audio()
	set_process(true)
	queue_redraw()

func _exit_tree() -> void:
	if is_instance_valid(music_player):
		music_player.stop()
		music_player.stream = null
	if is_instance_valid(sfx_player):
		sfx_player.stop()
		sfx_player.stream = null
	sfx_streams.clear()
	_rounded_box_cache.clear()

func _setup_audio() -> void:
	# Headless CI has no audio output; avoid creating playback resources there.
	if DisplayServer.get_name() == "headless":
		return
	music_player = AudioStreamPlayer.new()
	add_child(music_player)
	music_player.stream = _make_music()
	music_player.volume_db = -13.0
	music_player.finished.connect(_music_finished)
	music_player.play()
	sfx_player = AudioStreamPlayer.new()
	add_child(sfx_player)
	sfx_player.volume_db = -3.0
	sfx_streams["coin"] = _make_sfx(1)
	sfx_streams["jump"] = _make_sfx(2)
	sfx_streams["hit"] = _make_sfx(3)

func _music_finished() -> void:
	if is_instance_valid(music_player):
		music_player.play()

func _make_sfx(kind: int) -> AudioStreamWAV:
	var rate := 22050
	var count := 5000 if kind == 1 else 6500
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in range(count):
		var t := float(i) / rate
		var env := exp(- (9.0 if kind == 1 else 7.0) * t)
		var freq := (780.0 + 850.0 * t) if kind == 1 else ((180.0 + 600.0 * t) if kind == 2 else 65.0)
		var sample := sin(TAU * freq * t) * env * (0.34 if kind != 3 else 0.55)
		if kind == 3:
			sample += sin(TAU * 39.0 * t) * env * 0.25
		var value := int(clampf(sample, -1.0, 1.0) * 32767.0)
		bytes.encode_s16(i * 2, value)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = bytes
	return stream

func _make_music() -> AudioStreamWAV:
	var rate := 22050
	var count := rate * 12
	var notes := [261.63, 329.63, 392.0, 523.25, 392.0, 349.23, 293.66, 349.23]
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in range(count):
		var t := float(i) / rate
		var beat := int(t * 2.0) % notes.size()
		var local := fposmod(t * 2.0, 1.0)
		var env := minf(1.0, local * 16.0) * minf(1.0, (1.0 - local) * 7.0)
		var freq: float = notes[beat]
		var sample := (sin(TAU * freq * t) * 0.15 + sin(TAU * freq * 2.0 * t) * 0.045 + sin(TAU * 55.0 * t) * 0.035) * env
		bytes.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = bytes
	return stream

func _play_sfx(key: String) -> void:
	if sfx_enabled and sfx_streams.has(key):
		sfx_player.stream = sfx_streams[key]
		sfx_player.play()

func _process(delta: float) -> void:
	world_time += delta
	landing_time = maxf(0.0, landing_time - delta)
	coin_pop_time = maxf(0.0, coin_pop_time - delta)
	record_flash_time = maxf(0.0, record_flash_time - delta)
	if started and not paused and not dead:
		run_time += delta
		distance += SPEED * delta / 100.0
		lifetime_distance += SPEED * delta / 100.0
		autosave_clock -= delta
		if autosave_clock <= 0.0:
			_save_progress()
			autosave_clock = 8.0
		var current_speed := minf(760.0, SPEED + distance * 1.15)
		spawn_clock -= delta
		coin_clock -= delta
		bonus_clock -= delta
		magnet_time = maxf(0.0, magnet_time - delta)
		jetpack_time = maxf(0.0, jetpack_time - delta)
		hoverboard_time = maxf(0.0, hoverboard_time - delta)
		double_coin_time = maxf(0.0, double_coin_time - delta)
		if bonus_clock <= 0.0:
			_spawn_bonus()
			bonus_clock = rng.randf_range(8.0, 12.0)
		if spawn_clock <= 0.0:
			_spawn_obstacle()
			spawn_clock = rng.randf_range(1.15, 1.8)
		if coin_clock <= 0.0:
			_spawn_coins()
			coin_clock = rng.randf_range(1.25, 1.9)
		for i in range(obstacles.size() - 1, -1, -1):
			obstacles[i].x -= current_speed * delta
			if obstacles[i].x < -140.0:
				obstacles_dodged += 1
				obstacles.remove_at(i)
		for i in range(bonuses.size() - 1, -1, -1):
			bonuses[i].x -= current_speed * delta
			if bonuses[i].x < -60.0:
				bonuses.remove_at(i)
		for i in range(particles.size() - 1, -1, -1):
			particles[i].life -= delta
			particles[i].pos += particles[i].vel * delta
			particles[i].vel.y += 700.0 * delta
			if particles[i].life <= 0.0:
				particles.remove_at(i)
		for i in range(coins.size() - 1, -1, -1):
			coins[i].x -= current_speed * delta
			if coins[i].x < -50.0:
				coins.remove_at(i)
		var was_airborne := py < GROUND - 1.0
		if jetpack_time > 0.0:
			py = minf(py, GROUND - 250.0)
			vy = -120.0
		elif py < GROUND or vy < 0.0:
			vy += GRAVITY * delta
			py += vy * delta
			if py >= GROUND:
				py = GROUND
				vy = 0.0
				jumps = 2
		if was_airborne and py >= GROUND - 1.0:
			landing_time = 0.18
			_emit_landing_dust()
		slide = maxf(0.0, slide - delta)
		_check_hits()
	queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_SPACE, KEY_UP, KEY_W]:
			_jump()
		elif event.keycode in [KEY_DOWN, KEY_S]:
			_slide()
		elif event.keycode == KEY_ESCAPE and started and not dead:
			paused = not paused
		elif event.keycode == KEY_M:
			music_enabled = not music_enabled
			if is_instance_valid(music_player):
				music_player.stream_paused = not music_enabled
			_save_progress()
		elif event.keycode == KEY_N:
			sfx_enabled = not sfx_enabled
			_save_progress()
		elif event.keycode == KEY_ENTER and (not started or dead):
			_start()
	if event is InputEventScreenTouch and event.pressed:
		_touch_started_in_gameplay = started and not paused and not dead
		if _touch_started_in_gameplay:
			_touch_y = event.position.y
		var touch_pos := _screen_to_game(event.position)
		if started and not dead and _pause_button_rect().has_point(touch_pos):
			paused = not paused
			return
		if paused:
			_handle_pause_tap(touch_pos)
		elif not started or dead:
			if not dead and menu_page == "worlds" and Rect2(78.0, 490.0, 270.0, 96.0).has_point(touch_pos):
				_select_world(0)
			elif not dead and menu_page == "worlds" and Rect2(364.0, 490.0, 270.0, 96.0).has_point(touch_pos):
				_select_world(1)
			elif not dead and menu_page == "worlds" and Rect2(78.0, 602.0, 270.0, 96.0).has_point(touch_pos):
				_select_world(2)
			elif not dead and menu_page == "worlds" and Rect2(364.0, 602.0, 270.0, 96.0).has_point(touch_pos):
				_select_world(3)
			elif not dead and menu_page == "worlds" and Rect2(78.0, 714.0, 270.0, 96.0).has_point(touch_pos):
				_select_world(4)
			elif not dead and menu_page == "worlds" and Rect2(364.0, 714.0, 270.0, 96.0).has_point(touch_pos):
				_select_world(5)
			elif not dead and menu_page == "quests" and Rect2(110.0, 805.0, 500.0, 58.0).has_point(touch_pos):
				menu_page = "home"
			elif not dead and menu_page == "worlds" and _worlds_back_rect().has_point(touch_pos):
				menu_page = "home"
			elif not dead and menu_page == "skins" and Rect2(100.0, 515.0, 520.0, 75.0).has_point(touch_pos):
				_select_skin(0)
			elif not dead and menu_page == "skins" and Rect2(100.0, 605.0, 520.0, 75.0).has_point(touch_pos):
				_select_skin(1)
			elif not dead and menu_page == "skins" and Rect2(100.0, 695.0, 520.0, 75.0).has_point(touch_pos):
				_select_skin(2)
			elif not dead and menu_page == "skins" and Rect2(100.0, 785.0, 520.0, 75.0).has_point(touch_pos):
				_select_skin(3)
			elif not dead and menu_page in ["quests", "skins"] and Rect2(110.0, 875.0, 500.0, 55.0).has_point(touch_pos):
				menu_page = "home"
			elif not dead and menu_page == "quests" and Rect2(110.0, 520.0, 500.0, 65.0).has_point(touch_pos):
				_claim_quest(0)
			elif not dead and menu_page == "quests" and Rect2(110.0, 610.0, 500.0, 65.0).has_point(touch_pos):
				_claim_quest(1)
			elif not dead and menu_page == "quests" and Rect2(110.0, 700.0, 500.0, 65.0).has_point(touch_pos):
				_claim_quest(2)
			elif not dead and menu_page == "upgrades" and Rect2(110.0, 765.0, 500.0, 62.0).has_point(touch_pos):
				menu_page = "home"
			elif not dead and menu_page == "upgrades" and Rect2(90.0, 520.0, 540.0, 65.0).has_point(touch_pos):
				_buy_upgrade(0)
			elif not dead and menu_page == "upgrades" and Rect2(90.0, 600.0, 540.0, 65.0).has_point(touch_pos):
				_buy_upgrade(1)
			elif not dead and menu_page == "upgrades" and Rect2(90.0, 680.0, 540.0, 45.0).has_point(touch_pos):
				_buy_upgrade(2)
			elif not dead and menu_page == "home" and Rect2(110.0, 710.0, 500.0, 70.0).has_point(touch_pos):
				_start()
			elif not dead and menu_page == "home" and Rect2(110.0, 790.0, 240.0, 58.0).has_point(touch_pos):
				menu_page = "upgrades"
			elif not dead and menu_page == "home" and Rect2(370.0, 790.0, 240.0, 58.0).has_point(touch_pos):
				menu_page = "worlds"
			elif not dead and menu_page == "home" and Rect2(110.0, 855.0, 240.0, 48.0).has_point(touch_pos):
				menu_page = "skins"
			elif not dead and menu_page == "home" and Rect2(370.0, 855.0, 240.0, 48.0).has_point(touch_pos):
				menu_page = "quests"
			elif not started and Rect2(110.0, 630.0, 240.0, 48.0).has_point(touch_pos):
				music_enabled = not music_enabled
				if is_instance_valid(music_player):
					music_player.stream_paused = not music_enabled
				_save_progress()
			elif not started and Rect2(370.0, 630.0, 240.0, 48.0).has_point(touch_pos):
				sfx_enabled = not sfx_enabled
				_save_progress()
			else:
				_start()
		else:
			_touch_y = event.position.y
	if event is InputEventScreenTouch and not event.pressed:
		if _touch_started_in_gameplay and started and not paused and not dead:
			var dy: float = event.position.y - _touch_y
			if dy < -35.0:
				_jump()
			elif dy > 35.0:
				_slide()
			else:
				_jump()
		_touch_started_in_gameplay = false
	if event is InputEventMouseButton and event.pressed:
		var mouse_pos := _screen_to_game(event.position)
		if started and not dead and _pause_button_rect().has_point(mouse_pos):
			paused = not paused
		elif paused:
			_handle_pause_tap(mouse_pos)
		elif not started or dead:
			if not dead and menu_page == "worlds" and Rect2(78.0, 490.0, 270.0, 96.0).has_point(mouse_pos):
				_select_world(0)
			elif not dead and menu_page == "worlds" and Rect2(364.0, 490.0, 270.0, 96.0).has_point(mouse_pos):
				_select_world(1)
			elif not dead and menu_page == "worlds" and Rect2(78.0, 602.0, 270.0, 96.0).has_point(mouse_pos):
				_select_world(2)
			elif not dead and menu_page == "worlds" and Rect2(364.0, 602.0, 270.0, 96.0).has_point(mouse_pos):
				_select_world(3)
			elif not dead and menu_page == "worlds" and Rect2(78.0, 714.0, 270.0, 96.0).has_point(mouse_pos):
				_select_world(4)
			elif not dead and menu_page == "worlds" and Rect2(364.0, 714.0, 270.0, 96.0).has_point(mouse_pos):
				_select_world(5)
			elif not dead and menu_page == "quests" and Rect2(110.0, 805.0, 500.0, 58.0).has_point(mouse_pos):
				menu_page = "home"
			elif not dead and menu_page == "worlds" and _worlds_back_rect().has_point(mouse_pos):
				menu_page = "home"
			elif not dead and menu_page == "skins" and Rect2(100.0, 515.0, 520.0, 75.0).has_point(mouse_pos):
				_select_skin(0)
			elif not dead and menu_page == "skins" and Rect2(100.0, 605.0, 520.0, 75.0).has_point(mouse_pos):
				_select_skin(1)
			elif not dead and menu_page == "skins" and Rect2(100.0, 695.0, 520.0, 75.0).has_point(mouse_pos):
				_select_skin(2)
			elif not dead and menu_page == "skins" and Rect2(100.0, 785.0, 520.0, 75.0).has_point(mouse_pos):
				_select_skin(3)
			elif not dead and menu_page in ["quests", "skins"] and Rect2(110.0, 875.0, 500.0, 55.0).has_point(mouse_pos):
				menu_page = "home"
			elif not dead and menu_page == "quests" and Rect2(110.0, 520.0, 500.0, 65.0).has_point(mouse_pos):
				_claim_quest(0)
			elif not dead and menu_page == "quests" and Rect2(110.0, 610.0, 500.0, 65.0).has_point(mouse_pos):
				_claim_quest(1)
			elif not dead and menu_page == "quests" and Rect2(110.0, 700.0, 500.0, 65.0).has_point(mouse_pos):
				_claim_quest(2)
			elif not dead and menu_page == "upgrades" and Rect2(110.0, 765.0, 500.0, 62.0).has_point(mouse_pos):
				menu_page = "home"
			elif not dead and menu_page == "upgrades" and Rect2(90.0, 520.0, 540.0, 65.0).has_point(mouse_pos):
				_buy_upgrade(0)
			elif not dead and menu_page == "upgrades" and Rect2(90.0, 600.0, 540.0, 65.0).has_point(mouse_pos):
				_buy_upgrade(1)
			elif not dead and menu_page == "upgrades" and Rect2(90.0, 680.0, 540.0, 45.0).has_point(mouse_pos):
				_buy_upgrade(2)
			elif not dead and menu_page == "home" and Rect2(110.0, 710.0, 500.0, 70.0).has_point(mouse_pos):
				_start()
			elif not dead and menu_page == "home" and Rect2(110.0, 790.0, 240.0, 58.0).has_point(mouse_pos):
				menu_page = "upgrades"
			elif not dead and menu_page == "home" and Rect2(370.0, 790.0, 240.0, 58.0).has_point(mouse_pos):
				menu_page = "worlds"
			elif not dead and menu_page == "home" and Rect2(110.0, 855.0, 240.0, 48.0).has_point(mouse_pos):
				menu_page = "skins"
			elif not dead and menu_page == "home" and Rect2(370.0, 855.0, 240.0, 48.0).has_point(mouse_pos):
				menu_page = "quests"
			elif not started and Rect2(110.0, 625.0, 240.0, 58.0).has_point(mouse_pos):
				music_enabled = not music_enabled
				music_player.stream_paused = not music_enabled
				_save_progress()
			elif not started and Rect2(370.0, 625.0, 240.0, 58.0).has_point(mouse_pos):
				sfx_enabled = not sfx_enabled
				_save_progress()
			else:
				_start()
		else:
			_jump()

var _touch_y := 0.0
var _touch_started_in_gameplay := false

func _screen_to_game(pos: Vector2) -> Vector2:
	return _screen_to_game_for_view(pos, get_viewport_rect().size)

func _screen_to_game_for_view(pos: Vector2, view: Vector2) -> Vector2:
	return pos / _responsive_scale(view)

func _worlds_back_rect() -> Rect2:
	return Rect2(110.0, 850.0, 500.0, 55.0)

func _pause_button_rect() -> Rect2:
	var view := get_viewport_rect().size
	var responsive_scale := _responsive_scale(view)
	return Rect2((view.x - 74.0) / responsive_scale.x, 15.0 / responsive_scale.y, 58.0 / responsive_scale.x, 56.0 / responsive_scale.y)

func _handle_pause_tap(pos: Vector2) -> void:
	if Rect2(130.0, 575.0, 460.0, 68.0).has_point(pos):
		paused = false
	elif Rect2(130.0, 660.0, 460.0, 68.0).has_point(pos):
		_start()
	elif Rect2(130.0, 745.0, 460.0, 58.0).has_point(pos):
		paused = false
		started = false
		dead = false
		menu_page = "home"

func _jump() -> void:
	if not started or paused or dead:
		return
	if jumps > 0:
		vy = JUMP if jumps == 2 else JUMP * 0.88
		jumps -= 1
		landing_time = 0.0
		slide = 0.0
		_play_sfx("jump")

func _slide() -> void:
	if started and not paused and not dead and py >= GROUND - 1.0:
		slide = 0.72
		_emit_landing_dust()

func _start() -> void:
	started = true
	paused = false
	dead = false
	py = GROUND
	vy = 0.0
	landing_time = 0.0
	jumps = 2
	slide = 0.0
	distance = 0.0
	coins_total = 0
	spawn_clock = 0.9
	coin_clock = 0.5
	obstacles.clear()
	coins.clear()
	bonuses.clear()
	particles.clear()
	magnet_time = 0.0
	jetpack_time = 0.0
	shield_charges = 0
	double_coin_time = 0.0
	extra_lives = 0
	shield_charges = 1 if upgrade_shield_level > 0 else 0
	magnet_time = 2.0 * upgrade_magnet_level
	bonus_clock = 5.0
	autosave_clock = 8.0
	hoverboard_time = 0.0

func _spawn_obstacle() -> void:
	# Keep generated patterns readable and avoid back-to-back actions that
	# demand contradictory inputs (for example, slide immediately followed
	# by a tall jump obstacle).
	var kind := rng.randi_range(0, 4)
	if selected_world == 3 and rng.randf() < 0.42:
		kind = 5
	elif selected_world == 4 and rng.randf() < 0.42:
		kind = 6
	elif selected_world == 5 and rng.randf() < 0.42:
		kind = 7
	if not obstacles.is_empty():
		var previous_kind: int = obstacles[obstacles.size() - 1].kind
		if previous_kind in [4, 5, 6, 7] and kind in [1, 2]:
			kind = [0, 3][rng.randi_range(0, 1)]
		elif previous_kind in [1, 2] and kind in [4, 5, 6, 7]:
			kind = [0, 3][rng.randi_range(0, 1)]
	obstacles.append({"x": 820.0, "kind": kind, "hp": 1, "shake": 0.0})

func _spawn_bonus() -> void:
	var kind := rng.randi_range(0, 5)
	bonuses.append({"x": 820.0, "y": rng.randf_range(720.0, 850.0), "kind": kind, "phase": rng.randf_range(0.0, TAU)})

func _spawn_coins() -> void:
	var y := rng.randf_range(710.0, 850.0)
	for i in range(5):
		coins.append(Vector2(820.0 + i * 58.0, y - sin(i * 0.65) * 38.0))

func _check_hits() -> void:
	var p := Rect2(PLAYER_X - 35.0, py - (55.0 if slide > 0.0 else 130.0), 70.0, 60.0 if slide > 0.0 else 125.0)
	for i in range(bonuses.size() - 1, -1, -1):
		var b: Dictionary = bonuses[i]
		var bp := Vector2(b.x, b.y + sin(world_time * 4.0 + b.phase) * 12.0)
		if p.grow(34.0).has_point(bp):
			if b.kind == 0:
				magnet_time = 8.0
			elif b.kind == 1:
				shield_charges = 1
			elif b.kind == 2:
				jetpack_time = 5.0
			elif b.kind == 3:
				hoverboard_time = 7.0
			elif b.kind == 4:
				double_coin_time = 10.0
			else:
				extra_lives = mini(extra_lives + 1, 2)
			_play_sfx("coin")
			_emit_burst(bp, Color("#5ee6ff") if b.kind == 0 else (Color("#8dff9b") if b.kind == 1 else Color("#ff9b45")))
			bonuses.remove_at(i)
	if magnet_time > 0.0:
		for i in range(coins.size()):
			if coins[i].distance_to(Vector2(PLAYER_X, py - 100.0)) < 300.0:
				coins[i] = coins[i].move_toward(Vector2(PLAYER_X, py - 100.0), 520.0 * get_process_delta_time())
	for i in range(obstacles.size() - 1, -1, -1):
		var ob: Dictionary = obstacles[i]
		var height: float = [105.0, 72.0, 145.0, 92.0, 48.0, 78.0, 112.0, 82.0][ob.kind]
		var obstacle_rect := Rect2(ob.x - 39.0, GROUND - height, 78.0, height)
		if ob.kind == 4:
			obstacle_rect = Rect2(ob.x - 48.0, GROUND - 160.0, 96.0, 48.0)
		elif ob.kind == 5:
			obstacle_rect = Rect2(ob.x - 30.0, GROUND - 78.0, 60.0, 78.0)
		elif ob.kind == 6:
			obstacle_rect = Rect2(ob.x - 54.0, GROUND - 112.0, 108.0, 112.0)
		elif ob.kind == 7:
			obstacle_rect = Rect2(ob.x - 43.0, GROUND - 82.0, 86.0, 82.0)
		var r := obstacle_rect
		if p.intersects(r):
			if ob.kind == 0 or ob.kind == 3:
				_emit_crate_break(Vector2(ob.x, GROUND - height * 0.5))
				obstacles.remove_at(i)
				_play_sfx("hit")
				continue
			if hoverboard_time > 0.0:
				hoverboard_time = 0.0
				_emit_burst(Vector2(ob.x, GROUND - height * 0.5), Color("#5ee6ff"))
				obstacles.remove_at(i)
				continue
			if shield_charges > 0:
				shield_charges -= 1
				_emit_burst(Vector2(ob.x, GROUND - height * 0.5), Color("#8dffbd"))
				obstacles.remove_at(i)
				continue
			if extra_lives > 0:
				extra_lives -= 1
				_emit_burst(Vector2(PLAYER_X, py - 70.0), Color("#ffcf68"))
				obstacles.remove_at(i)
				continue
			_end_run()
			return
	for i in range(coins.size() - 1, -1, -1):
		if p.grow(20.0).has_point(coins[i]):
			var picked_position := coins[i]
			coins.remove_at(i)
			_emit_coin_pickup(picked_position)
			var gained := (2 if double_coin_time > 0.0 else 1) + upgrade_coin_level
			coins_total += gained
			coin_pop_time = 0.24
			lifetime_coins += gained
			wallet_coins += gained
			_check_quest_rewards()
			_save_progress()
			_play_sfx("coin")

func _end_run() -> void:
	dead = true
	_play_sfx("hit")
	var score := int(distance)
	if score > best:
		best = score
		record_flash_time = 2.2
	_save_progress()

func _save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "best", best)
	cfg.set_value("progress", "wallet_coins", wallet_coins)
	cfg.set_value("audio", "music_enabled", music_enabled)
	cfg.set_value("audio", "sfx_enabled", sfx_enabled)
	cfg.set_value("upgrades", "coin", upgrade_coin_level)
	cfg.set_value("upgrades", "shield", upgrade_shield_level)
	cfg.set_value("upgrades", "magnet", upgrade_magnet_level)
	cfg.set_value("world", "selected", selected_world)
	cfg.set_value("character", "selected_skin", selected_skin)
	for i in range(unlocked_skins.size()):
		cfg.set_value("character", "skin_%d" % i, unlocked_skins[i])
	cfg.set_value("stats", "lifetime_distance", lifetime_distance)
	cfg.set_value("stats", "lifetime_coins", lifetime_coins)
	cfg.set_value("stats", "obstacles_dodged", obstacles_dodged)
	for i in range(3):
		cfg.set_value("quests", "reward_%d" % i, quest_rewards[i])
	cfg.save("user://grisha_jump.cfg")

func _load_best() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://grisha_jump.cfg") == OK:
		best = int(cfg.get_value("progress", "best", 0))
		wallet_coins = int(cfg.get_value("progress", "wallet_coins", 0))
		music_enabled = bool(cfg.get_value("audio", "music_enabled", true))
		sfx_enabled = bool(cfg.get_value("audio", "sfx_enabled", true))
		if is_instance_valid(music_player):
			music_player.stream_paused = not music_enabled
		upgrade_coin_level = int(cfg.get_value("upgrades", "coin", 0))
		upgrade_shield_level = int(cfg.get_value("upgrades", "shield", 0))
		upgrade_magnet_level = int(cfg.get_value("upgrades", "magnet", 0))
		selected_world = clampi(int(cfg.get_value("world", "selected", 0)), 0, 5)
		selected_skin = clampi(int(cfg.get_value("character", "selected_skin", 0)), 0, 3)
		for i in range(unlocked_skins.size()):
			unlocked_skins[i] = bool(cfg.get_value("character", "skin_%d" % i, i == 0))
		lifetime_distance = int(cfg.get_value("stats", "lifetime_distance", 0))
		lifetime_coins = int(cfg.get_value("stats", "lifetime_coins", 0))
		obstacles_dodged = int(cfg.get_value("stats", "obstacles_dodged", 0))
		for i in range(3):
			quest_rewards[i] = bool(cfg.get_value("quests", "reward_%d" % i, false))

func _draw() -> void:
	var view := get_viewport_rect().size
	_draw_scale = _responsive_scale(view)
	_draw_offset = Vector2.ZERO
	_set_world_transform()
	_draw_background()
	_draw_ground()
	for c in coins:
		_draw_coin(c)
	for b in bonuses:
		_draw_bonus(b)
	for particle in particles:
		_draw_circle(particle.pos, maxf(1.5, 6.0 * particle.life), particle.color)
	for ob in obstacles:
		_draw_obstacle(ob)
	_set_local_uniform_transform(PLAYER_X)
	_draw_grisha()
	_restore_world_transform()
	_draw_hud()
	_set_world_transform()
	if not started:
		match menu_page:
			"upgrades": _draw_upgrades_menu()
			"worlds": _draw_worlds_menu()
			"quests": _draw_quests_menu()
			"skins": _draw_skins_menu()
			_: _draw_main_menu()
	elif paused:
		_draw_pause_panel()
	elif dead:
		_draw_result_panel()
	if shield_charges > 0:
		_draw_arc(Vector2(PLAYER_X, py - 80.0), 72.0, 0.0, TAU, 48, Color("#8dffbd"), 5.0)
	if jetpack_time > 0.0:
		draw_colored_polygon(PackedVector2Array([Vector2(PLAYER_X-18, py-30), Vector2(PLAYER_X+18, py-30), Vector2(PLAYER_X, py+35)]), Color("#ff9b45", 0.85))
	if hoverboard_time > 0.0:
		_draw_rounded_rect(Rect2(PLAYER_X - 48, py - 4, 96, 13), Color("#42d9ff"), 6.0)
		draw_line(Vector2(PLAYER_X - 38, py + 10), Vector2(PLAYER_X + 38, py + 10), Color("#c8f7ff"), 3.0)
	draw_set_transform(Vector2.ZERO)

func _draw_bonus(b: Dictionary) -> void:
	var pos := Vector2(b.x, b.y + sin(world_time * 4.0 + b.phase) * 12.0)
	var colors := [Color("#55dfff"), Color("#8dff9b"), Color("#ff9b45"), Color("#b78cff"), Color("#ffd15c"), Color("#ff7b9b")]
	_draw_circle(pos, 27.0, Color("#142b3c", 0.85))
	_draw_circle(pos, 22.0, colors[b.kind])
	var glyphs := ["M", "S", "J", "H", "2X", "+1"]
	_draw_text(ThemeDB.fallback_font, pos + Vector2(-9, 9), glyphs[b.kind], HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color("#142b3c"))

func _emit_crate_break(pos: Vector2) -> void:
	var wood := Color("#b97843")
	for i in range(18):
		var angle := rng.randf_range(0.0, TAU)
		var speed := rng.randf_range(120.0, 360.0)
		particles.append({"pos": pos, "vel": Vector2(cos(angle), sin(angle)) * speed, "life": rng.randf_range(0.35, 0.85), "color": wood if i % 3 else Color("#e8bd83")})

func _emit_burst(pos: Vector2, color: Color) -> void:
	for i in range(12):
		var angle := TAU * float(i) / 12.0
		particles.append({"pos": pos, "vel": Vector2(cos(angle), sin(angle)) * rng.randf_range(90.0, 240.0), "life": rng.randf_range(0.25, 0.55), "color": color})

func _emit_coin_pickup(pos: Vector2) -> void:
	for i in range(8):
		var angle := TAU * float(i) / 8.0
		var speed := rng.randf_range(110.0, 220.0)
		var sparkle := Color("#fff0a8") if i % 2 == 0 else Color("#ffd15c")
		particles.append({"pos": pos, "vel": Vector2(cos(angle), sin(angle)) * speed, "life": rng.randf_range(0.22, 0.4), "color": sparkle})

func _draw_background() -> void:
	var skies := [Color("#72b5df"), Color("#e99b72"), Color("#91c7a2"), Color("#c7a17b"), Color("#77b9c9"), Color("#9bb6d1")]
	var skyline_colors := [Color("#405d70"), Color("#735267"), Color("#557b65"), Color("#75604d"), Color("#315d70"), Color("#596c83")]
	var midline_colors := [Color("#526f7e"), Color("#9b6b68"), Color("#78a982"), Color("#ad8258"), Color("#4c8490"), Color("#8497ad")]
	var ground_colors := [Color("#52616a"), Color("#66565a"), Color("#526b55"), Color("#77634e"), Color("#3d626b"), Color("#66717c")]
	var world := clampi(selected_world, 0, 5)
	var sky: Color = skies[world]
	var skyline: Color = skyline_colors[world]
	var midline: Color = midline_colors[world]
	for band in range(16):
		var t := float(band) / 15.0
		var band_color := sky.lerp(Color("#e8d8c1"), t * 0.68)
		draw_rect(Rect2(0, float(band) * 80.0, W, 82.0), band_color)
	# Soft drifting cloud banks add a second parallax layer behind the scenery.
	for cloud_index in range(3):
		var cloud_x := fposmod(float(cloud_index) * 310.0 - world_time * 8.0, W + 260.0) - 130.0
		var cloud_y := 205.0 + float(cloud_index % 2) * 92.0
		var cloud_color := Color("#ffffff", 0.24)
		_draw_circle(Vector2(cloud_x, cloud_y), 25.0, cloud_color)
		_draw_circle(Vector2(cloud_x + 25.0, cloud_y - 10.0), 32.0, cloud_color)
		_draw_circle(Vector2(cloud_x + 55.0, cloud_y + 1.0), 23.0, cloud_color)
		_draw_circle(Vector2(cloud_x + 28.0, cloud_y + 10.0), 27.0, cloud_color)
	_draw_circle(Vector2(590, 150), 92, Color("#fff0bd", 0.12))
	_draw_circle(Vector2(590, 150), 62, Color("#ffe4a0"))
	_draw_circle(Vector2(590, 150), 48, Color("#fff0c4", 0.45))
	for i in range(8):
		var far_x := float(i) * 112.0 - fposmod(world_time * 7.0, 896.0)
		var far_h := 105.0 + float((i * 37) % 95)
		draw_rect(Rect2(far_x, 760.0 - far_h, 118.0, far_h), skyline.darkened(0.18))
	if world == 0:
		# Terminal: arched glass roof, station pillars and a moving train.
		for i in range(5):
			var x := float(i) * 190.0 - fposmod(world_time * 13.0, 950.0)
			draw_line(Vector2(x, 570), Vector2(x + 95, 190), Color("#344f63", 0.7), 12)
			draw_line(Vector2(x + 95, 190), Vector2(x + 190, 570), Color("#344f63", 0.7), 12)
			draw_line(Vector2(x + 95, 190), Vector2(x + 95, 570), Color("#8ab6c9", 0.35), 3)
		draw_rect(Rect2(0, 590, W, 172), Color("#d9e3e5", 0.22))
		var train_x := -fposmod(world_time * 34.0, 1050.0)
		for car in range(4):
			var tx := train_x + car * 270.0
			draw_rect(Rect2(tx, 625, 286, 128), Color("#d9e0e3"))
			draw_rect(Rect2(tx, 625, 286, 30), Color("#b83d3d"))
			draw_rect(Rect2(tx + 12, 671, 262, 7), Color("#a83a42"))
			for win in range(5):
				draw_rect(Rect2(tx + 18 + win * 51, 665, 39, 43), Color("#314c61"))
				draw_rect(Rect2(tx + 22 + win * 51, 669, 31, 34), Color("#9ec5d3", 0.72))
			_draw_circle(Vector2(tx + 35, 750), 10, Color("#263744"))
			_draw_circle(Vector2(tx + 248, 750), 10, Color("#263744"))
		for i in range(5):
			var px := float(i) * 175.0 - fposmod(world_time * 15.0, 875.0)
			draw_rect(Rect2(px, 480, 18, 290), Color("#435d6c"))
			draw_rect(Rect2(px - 25, 475, 68, 13), Color("#e3bd78"))
	elif world == 1:
		# City: layered shopfronts, apartment blocks and lit windows.
		for layer in range(3):
			var y := 500.0 + layer * 72.0
			for i in range(8):
				var x := float(i) * 138.0 - fposmod(world_time * (10.0 + layer * 12.0), 1104.0)
				var h := 250.0 + float((i * 29) % 150)
				draw_rect(Rect2(x, y, 122, h), skyline if layer != 1 else midline)
				draw_rect(Rect2(x + 8, y + 20, 106, 34), Color("#f0ad72", 0.75))
				for win in range(6):
					draw_rect(Rect2(x + 15 + (win % 3) * 32, y + 72 + int(win / 3) * 58, 18, 30), Color("#ffe0a0", 0.72))
				if layer == 0:
					draw_rect(Rect2(x + 12, y + 180, 96, 44), Color("#6a3940"))
					draw_rect(Rect2(x + 18, y + 188, 84, 9), Color("#f5d5a1"))
	elif world == 2:
		# Park: rolling tree line, trunks and benches.
		for i in range(9):
			var x := float(i) * 112.0 - fposmod(world_time * 20.0, 1008.0)
			var crown_y := 470.0 + float((i * 23) % 70)
			draw_rect(Rect2(x + 43, crown_y + 65, 17, 205), Color("#684f3a"))
			_draw_circle(Vector2(x + 52, crown_y + 38), 62, Color("#3f805d"))
			_draw_circle(Vector2(x + 22, crown_y + 68), 42, Color("#5b9b69"))
			_draw_circle(Vector2(x + 82, crown_y + 70), 43, Color("#347450"))
			_draw_circle(Vector2(x + 31, crown_y + 25), 7, Color("#a8d88d", 0.7))
		for i in range(3):
			var bx := float(i) * 310.0 - fposmod(world_time * 24.0, 930.0)
			draw_rect(Rect2(bx, 770, 112, 12), Color("#9c633c"))
			draw_rect(Rect2(bx + 8, 782, 9, 40), Color("#594735"))
			draw_rect(Rect2(bx + 95, 782, 9, 40), Color("#594735"))
	elif world == 3:
		# Construction: tower cranes, cables and stacked materials.
		for i in range(3):
			var cx := 130.0 + i * 260.0 - fposmod(world_time * 18.0, 780.0)
			draw_line(Vector2(cx, 690), Vector2(cx, 245), Color("#6a5140"), 10)
			draw_line(Vector2(cx - 65, 285), Vector2(cx + 105, 285), Color("#6a5140"), 9)
			draw_line(Vector2(cx + 70, 285), Vector2(cx + 70, 420), Color("#e7a34d"), 4)
			draw_line(Vector2(cx - 65, 285), Vector2(cx - 65, 390), Color("#e7a34d"), 4)
			draw_rect(Rect2(cx - 125, 690, 90, 75), Color("#b97843"))
			draw_rect(Rect2(cx - 115, 702, 70, 8), Color("#e6bc7c"))
	elif world == 4:
		# Port: container stacks, gantry cranes and a slow ship silhouette.
		for i in range(5):
			var cx := float(i) * 190.0 - fposmod(world_time * 24.0, 950.0)
			draw_rect(Rect2(cx, 625, 150, 125), Color("#2d7183"))
			draw_rect(Rect2(cx + 8, 638, 134, 12), Color("#8ac5c8"))
			for seam in range(1, 4):
				draw_line(Vector2(cx + seam * 36, 645), Vector2(cx + seam * 36, 745), Color("#174e63"), 3)
			draw_line(Vector2(cx + 75, 625), Vector2(cx + 75, 420), Color("#35596b"), 7)
			draw_line(Vector2(cx + 75, 420), Vector2(cx + 145, 420), Color("#35596b"), 7)
			draw_line(Vector2(cx + 145, 420), Vector2(cx + 145, 520), Color("#e4a64b"), 4)
		draw_colored_polygon(PackedVector2Array([Vector2(420, 600), Vector2(680, 600), Vector2(635, 650), Vector2(455, 650)]), Color("#294b62"))
	elif world == 5:
		# Mountains: layered peaks, snow caps and pine silhouettes.
		for i in range(5):
			var cx := float(i) * 210.0 - fposmod(world_time * 10.0, 1050.0)
			var peak_y := 390.0 + float((i % 2) * 65)
			draw_colored_polygon(PackedVector2Array([Vector2(cx - 130, 780), Vector2(cx, peak_y), Vector2(cx + 145, 780)]), Color("#7089a1"))
			draw_colored_polygon(PackedVector2Array([Vector2(cx - 35, peak_y + 125), Vector2(cx, peak_y), Vector2(cx + 42, peak_y + 132)]), Color("#edf4f5"))
			for pine in range(2):
				var px := cx + 120.0 + pine * 38.0
				draw_line(Vector2(px, 770), Vector2(px, 650), Color("#315b48"), 9)
				draw_colored_polygon(PackedVector2Array([Vector2(px - 28, 710), Vector2(px, 625), Vector2(px + 28, 710)]), Color("#356e56"))
	draw_rect(Rect2(0, 790, W, 85), Color("#f4e3c2", 0.12))
	draw_rect(Rect2(0, 865, W, 145), ground_colors[world])
	draw_rect(Rect2(0, 865, W, 8), Color("#d5dce0"))

func _draw_ground() -> void:
	# Ballast bed, sleeper shadows and weathered wooden ties.
	draw_rect(Rect2(0, GROUND, W, H - GROUND), Color("#303941"))
	draw_rect(Rect2(0, GROUND + 12.0, W, 118.0), Color("#4b5155"))
	draw_rect(Rect2(0, GROUND + 12.0, W, 5.0), Color("#687078", 0.65))
	for stone_index in range(28):
		var stone_x := fposmod(float(stone_index) * 47.0 - distance * 5.0, W + 70.0) - 35.0
		var stone_y := GROUND + 18.0 + float((stone_index * 17) % 76)
		var stone_radius := 2.5 + float(stone_index % 4) * 1.1
		_draw_circle(Vector2(stone_x, stone_y), stone_radius, Color("#899097", 0.58))
	for tie_index in range(-1, 11):
		var tie_x := float(tie_index) * 88.0 - fposmod(distance * 5.0, 88.0)
		draw_rect(Rect2(tie_x - 5.0, GROUND + 43.0, 78.0, 27.0), Color("#242d34", 0.72))
		draw_rect(Rect2(tie_x, GROUND + 38.0, 68.0, 22.0), Color("#81583e"))
		draw_rect(Rect2(tie_x + 3.0, GROUND + 40.0, 62.0, 4.0), Color("#bd8b5c", 0.8))
		draw_line(Vector2(tie_x + 8.0, GROUND + 55.0), Vector2(tie_x + 58.0, GROUND + 55.0), Color("#65442f"), 2.0)
	# Two steel rails with a dark web, polished crown and repeating fasteners.
	for rail_y in [GROUND + 25.0, GROUND + 88.0]:
		draw_line(Vector2(0.0, rail_y + 5.0), Vector2(W, rail_y + 5.0), Color("#202a32"), 18.0)
		draw_line(Vector2(0.0, rail_y), Vector2(W, rail_y), Color("#aebbc2"), 11.0)
		draw_line(Vector2(0.0, rail_y - 3.0), Vector2(W, rail_y - 3.0), Color("#eef4f5", 0.9), 2.5)
		for bolt_index in range(-1, 11):
			var bolt_x := float(bolt_index) * 88.0 - fposmod(distance * 5.0, 88.0) + 10.0
			_draw_circle(Vector2(bolt_x, rail_y + 9.0), 2.7, Color("#39454e"))
			draw_line(Vector2(bolt_x - 2.0, rail_y + 8.0), Vector2(bolt_x + 2.0, rail_y + 8.0), Color("#dce4e8"), 1.0)

func _draw_coin(p: Vector2) -> void:
	var pulse := 1.0 + sin(world_time * 7.0 + p.x) * 0.08
	var spin := maxf(0.18, absf(cos(world_time * 7.5 + p.x * 0.018)))
	var center := _active_draw_offset + p * _active_draw_scale
	var coin_scale := _active_draw_scale * Vector2(spin, 1.0)
	draw_set_transform(center, 0.0, coin_scale)
	draw_circle(Vector2.ZERO, 24.0 * pulse, Color("#ffcf55", 0.16))
	draw_circle(Vector2.ZERO, 20.0 * pulse, Color("#b96d16"))
	draw_circle(Vector2.ZERO, 17.0 * pulse, Color("#ffb928"))
	draw_circle(Vector2.ZERO, 13.0 * pulse, Color("#ffe77a"))
	draw_arc(Vector2.ZERO, 17.0 * pulse, 0.0, TAU, 32, Color("#fff3b1"), 2.0)
	draw_set_transform(_active_draw_offset, 0.0, _active_draw_scale)
	_draw_text(ThemeDB.fallback_font, p + Vector2(-7, 7), "★", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("#bd741b"))

func _draw_obstacle(ob: Dictionary) -> void:
	var x: float = ob.x
	_set_local_uniform_transform(x)
	if ob.kind == 0:
		draw_rect(Rect2(x - 42, GROUND - 105, 84, 105), Color("#70472f"))
		draw_rect(Rect2(x - 38, GROUND - 101, 76, 97), Color("#a96738"))
		draw_rect(Rect2(x - 34, GROUND - 96, 68, 8), Color("#e6bc7c"))
		draw_line(Vector2(x - 32, GROUND - 86), Vector2(x + 32, GROUND - 18), Color("#68452e"), 8)
		draw_line(Vector2(x - 27, GROUND - 77), Vector2(x + 25, GROUND - 22), Color("#d49a62", 0.75), 2)
		draw_line(Vector2(x - 35, GROUND - 49), Vector2(x + 35, GROUND - 49), Color("#7d4d31"), 2)
		_draw_circle(Vector2(x - 30, GROUND - 91), 3.0, Color("#e6c18d"))
		_draw_circle(Vector2(x + 30, GROUND - 91), 3.0, Color("#e6c18d"))
	elif ob.kind == 1:
		draw_rect(Rect2(x - 52, GROUND - 72, 104, 72), Color("#e5b332"))
		for i in range(4):
			draw_line(Vector2(x - 48 + i * 30, GROUND - 68), Vector2(x - 24 + i * 30, GROUND - 4), Color("#303b43"), 9)
	elif ob.kind == 2:
		draw_rect(Rect2(x - 8, GROUND - 145, 16, 145), Color("#64737c"))
		draw_rect(Rect2(x - 72, GROUND - 145, 144, 22), Color("#d74e38"))
	elif ob.kind == 3:
		draw_rect(Rect2(x - 48, GROUND - 92, 96, 92), Color("#8c684b"))
		draw_rect(Rect2(x - 43, GROUND - 86, 86, 12), Color("#d9b27b"))
		draw_rect(Rect2(x - 5, GROUND - 80, 10, 70), Color("#654832"))
	elif ob.kind == 4:
		draw_rect(Rect2(x - 58, GROUND - 160, 116, 22), Color("#e5b332"))
		draw_rect(Rect2(x - 50, GROUND - 138, 12, 138), Color("#657681"))
		draw_rect(Rect2(x + 38, GROUND - 138, 12, 138), Color("#657681"))
	elif ob.kind == 5:
		draw_colored_polygon(PackedVector2Array([Vector2(x, GROUND - 82), Vector2(x - 34, GROUND), Vector2(x + 34, GROUND)]), Color("#f07832"))
		draw_rect(Rect2(x - 27, GROUND - 31, 54, 10), Color("#f5e8ce"))
		draw_rect(Rect2(x - 35, GROUND - 5, 70, 5), Color("#293b4b"))
	elif ob.kind == 6:
		draw_rect(Rect2(x - 55, GROUND - 112, 110, 112), Color("#173e52"))
		draw_rect(Rect2(x - 51, GROUND - 108, 102, 104), Color("#24758b"))
		for rib in range(1, 7):
			var rib_x := x - 46.0 + rib * 13.0
			draw_line(Vector2(rib_x - 2.0, GROUND - 105), Vector2(rib_x - 2.0, GROUND - 8), Color("#174e63"), 2.0)
			draw_line(Vector2(rib_x + 1.0, GROUND - 105), Vector2(rib_x + 1.0, GROUND - 8), Color("#65b5c3", 0.72), 2.0)
		for yy in range(3):
			draw_line(Vector2(x - 50, GROUND - 82 + yy * 34), Vector2(x + 50, GROUND - 82 + yy * 34), Color("#8bd0d5"), 3)
		draw_rect(Rect2(x - 48, GROUND - 104, 7, 96), Color("#173e52"))
		draw_rect(Rect2(x + 41, GROUND - 104, 7, 96), Color("#173e52"))
		for corner_x in [x - 45.0, x + 45.0]:
			_draw_circle(Vector2(corner_x, GROUND - 99), 3.0, Color("#c2d7d9"))
	elif ob.kind == 7:
		draw_colored_polygon(PackedVector2Array([Vector2(x - 46, GROUND), Vector2(x - 30, GROUND - 55), Vector2(x + 4, GROUND - 82), Vector2(x + 44, GROUND - 40), Vector2(x + 52, GROUND)]), Color("#7d8992"))
		draw_line(Vector2(x - 8, GROUND - 65), Vector2(x + 18, GROUND - 45), Color("#dce8ee"), 6)
	_restore_world_transform()

func _run_animation_blend() -> float:
	if not started or dead:
		return 0.0
	return 1.0 - clampf((GROUND - py) / 210.0, 0.0, 1.0)

func _draw_grisha() -> void:
	var phase := run_time * (13.0 + minf(distance * 0.015, 5.0))
	var airborne := clampf((GROUND - py) / 210.0, 0.0, 1.0)
	var running := _run_animation_blend()
	var sliding := 1.0 if slide > 0.0 else 0.0
	var squash := sin((1.0 - landing_time / 0.18) * PI) * 0.16 if landing_time > 0.0 else 0.0
	var idle_breath := sin(world_time * 2.1) * 2.2 if not started and not dead else 0.0
	var bob := sin(phase * 2.0) * 3.0 * running + idle_breath
	var leg_swing := sin(phase) * 25.0 * running
	var knee_lift := maxf(0.0, sin(phase + PI * 0.5)) * 18.0 * running
	var death_pose := 1.0 if dead else 0.0
	var arm_lift := airborne * 34.0 + death_pose * 42.0
	var lean := -airborne * 7.0 - sliding * 18.0 + death_pose * 10.0
	var head_y := py - lerpf(139.0, 72.0, sliding) + bob + squash * 12.0 + death_pose * 7.0
	var outfit: Color = [Color("#293b4b"), Color("#164b62"), Color("#27563b"), Color("#8a5a16")][selected_skin]
	var cap: Color = [Color("#263542"), Color("#123d59"), Color("#1e4a32"), Color("#5c3c12")][selected_skin]
	var accent: Color = [Color("#e97832"), Color("#49d9f5"), Color("#69d18c"), Color("#ffd15c")][selected_skin]
	var torso_y := py - lerpf(108.0, 53.0, sliding) + bob + squash * 16.0
	var torso_h := 65.0 * (1.0 - squash)
	var torso_x := PLAYER_X + lean
	# Backpack, straps and hoodie with a small landing compression.
	# Backpack gets a raised edge, flap, side pocket and two small buckles.
	draw_rect(Rect2(torso_x - 51, torso_y - 7, 30, 52 * (1.0 - squash)), Color("#743f2e"))
	draw_rect(Rect2(torso_x - 49, torso_y - 10, 25, 48 * (1.0 - squash)), Color("#c95d2e"))
	draw_rect(Rect2(torso_x - 47, torso_y - 4, 21, 17), Color("#e88b4d"))
	draw_line(Vector2(torso_x - 46, torso_y + 18), Vector2(torso_x - 28, torso_y + 18), Color("#6f3b2b"), 2.0)
	draw_rect(Rect2(torso_x - 33, torso_y - 18, 68, torso_h), Color("#eeeae0"))
	draw_rect(Rect2(torso_x - 26, torso_y - 4, 54, torso_h - 25.0), outfit)
	# Hoodie pocket, zipper, seams and bright stitching.
	draw_line(Vector2(torso_x, torso_y - 1), Vector2(torso_x, torso_y + 47), Color("#d8e1e2", 0.78), 2.0)
	draw_line(Vector2(torso_x - 17, torso_y + 29), Vector2(torso_x + 17, torso_y + 29), outfit.lightened(0.22), 3.0)
	draw_line(Vector2(torso_x - 17, torso_y + 29), Vector2(torso_x - 13, torso_y + 42), outfit.lightened(0.22), 2.0)
	draw_line(Vector2(torso_x + 17, torso_y + 29), Vector2(torso_x + 13, torso_y + 42), outfit.lightened(0.22), 2.0)
	draw_circle(Vector2(torso_x + 3, torso_y + 8), 2.2, Color("#f6d58a"))
	draw_line(Vector2(torso_x - 22, torso_y - 5), Vector2(torso_x - 8, torso_y + 28), Color("#d5d9d5"), 4.0)
	draw_line(Vector2(torso_x + 22, torso_y - 5), Vector2(torso_x + 8, torso_y + 28), Color("#d5d9d5"), 4.0)
	# Arms swing in opposite phase while running, open in the air and tuck in a slide.
	var arm_swing := cos(phase) * 19.0 * running
	var left_hand := Vector2(torso_x - 48.0 - arm_swing * 0.45, torso_y + 25.0 - arm_lift + sliding * 5.0)
	var right_hand := Vector2(torso_x + 45.0 + arm_swing * 0.45, torso_y + 25.0 - arm_lift + sliding * 5.0)
	draw_line(Vector2(torso_x - 25, torso_y + 3), left_hand, Color("#edbd96"), 12.0)
	draw_line(Vector2(torso_x + 25, torso_y + 3), right_hand, Color("#edbd96"), 12.0)
	_draw_circle(left_hand, 7.0, Color("#edbd96"))
	_draw_circle(right_hand, 7.0, Color("#edbd96"))
	# Knees and trainers have a distinct airborne tuck.
	var left_knee := Vector2(PLAYER_X - 19.0 + leg_swing, py - 48.0 - knee_lift - airborne * 10.0)
	var right_knee := Vector2(PLAYER_X + 19.0 - leg_swing, py - 48.0 - maxf(0.0, sin(phase + PI * 1.5)) * 18.0 * running - airborne * 22.0)
	var left_foot := Vector2(left_knee.x + 12.0 + leg_swing * 0.22, py - 8.0 - airborne * 28.0)
	var right_foot := Vector2(right_knee.x - 8.0 - leg_swing * 0.22, py - 8.0 - airborne * 13.0)
	draw_line(Vector2(PLAYER_X - 15, py - 55 + bob), left_knee, Color("#263443"), 15.0)
	draw_line(left_knee, left_foot, Color("#263443"), 13.0)
	draw_line(Vector2(PLAYER_X + 15, py - 55 + bob), right_knee, Color("#263443"), 15.0)
	draw_line(right_knee, right_foot, Color("#263443"), 13.0)
	draw_line(left_foot, left_foot + Vector2(20, 2), Color("#f17a35"), 12.0)
	draw_line(right_foot, right_foot + Vector2(20, 2), Color("#f17a35"), 12.0)
	# Shoe tongues, soles and two bright lace marks keep the feet readable in motion.
	draw_line(left_foot + Vector2(1, -3), left_foot + Vector2(13, -3), Color("#f6c26c"), 2.0)
	draw_line(right_foot + Vector2(1, -3), right_foot + Vector2(13, -3), Color("#f6c26c"), 2.0)
	draw_line(left_foot + Vector2(4, 1), left_foot + Vector2(16, 1), Color("#fff0d6"), 2.0)
	draw_line(right_foot + Vector2(4, 1), right_foot + Vector2(16, 1), Color("#fff0d6"), 2.0)
	# Face, cap and headphones.
	_draw_circle(Vector2(PLAYER_X + lean * 0.4, head_y), 34.0, Color("#edbd96"))
	# Small side locks sit below the cap and frame the face.
	_draw_circle(Vector2(PLAYER_X - 27 + lean * 0.4, head_y - 22), 8.0, Color("#4a3028"))
	_draw_circle(Vector2(PLAYER_X + 27 + lean * 0.4, head_y - 22), 8.0, Color("#4a3028"))
	draw_rect(Rect2(PLAYER_X - 34 + lean * 0.4, head_y - 33, 68, 17), cap)
	draw_rect(Rect2(PLAYER_X - 39 + lean * 0.4, head_y - 20, 78, 8), accent)
	draw_line(Vector2(PLAYER_X - 27 + lean * 0.4, head_y - 30), Vector2(PLAYER_X + 18 + lean * 0.4, head_y - 30), cap.lightened(0.28), 2.0)
	_draw_circle(Vector2(PLAYER_X + lean * 0.4, head_y - 24), 4.0, Color("#f4d18a"))
	_draw_circle(Vector2(PLAYER_X - 35 + lean * 0.4, head_y + 2), 11.0, Color("#f28a36"))
	_draw_circle(Vector2(PLAYER_X + 35 + lean * 0.4, head_y + 2), 11.0, Color("#f28a36"))
	_draw_circle(Vector2(PLAYER_X - 35 + lean * 0.4, head_y + 2), 6.0, Color("#243541"))
	_draw_circle(Vector2(PLAYER_X + 35 + lean * 0.4, head_y + 2), 6.0, Color("#243541"))
	# Eyes now have whites, pupils and catchlights instead of flat dots.
	_draw_circle(Vector2(PLAYER_X - 11 + lean * 0.4, head_y + 2), 4.5, Color("#fff1d9"))
	_draw_circle(Vector2(PLAYER_X + 11 + lean * 0.4, head_y + 2), 4.5, Color("#fff1d9"))
	_draw_circle(Vector2(PLAYER_X - 10 + lean * 0.4, head_y + 2), 2.3, Color("#29313b"))
	_draw_circle(Vector2(PLAYER_X + 12 + lean * 0.4, head_y + 2), 2.3, Color("#29313b"))
	_draw_circle(Vector2(PLAYER_X - 11.5 + lean * 0.4, head_y + 0.5), 0.9, Color.WHITE)
	_draw_circle(Vector2(PLAYER_X + 10.5 + lean * 0.4, head_y + 0.5), 0.9, Color.WHITE)
	draw_line(Vector2(PLAYER_X - 17 + lean * 0.4, head_y - 8), Vector2(PLAYER_X - 5 + lean * 0.4, head_y - 9), Color("#754d3b"), 2.0)
	draw_line(Vector2(PLAYER_X + 5 + lean * 0.4, head_y - 9), Vector2(PLAYER_X + 17 + lean * 0.4, head_y - 8), Color("#754d3b"), 2.0)
	_draw_arc(Vector2(PLAYER_X + lean * 0.4, head_y + 11), 10.0, 0.15, PI - 0.15, 16, Color("#9b4e38"), 2.0)
	if airborne > 0.05:
		_draw_arc(Vector2(PLAYER_X, head_y - 2.0), 47.0, PI + 0.15, TAU - 0.15, 24, Color("#d9f4ff", 0.75), 3.0)
	if slide > 0.0:
		_draw_circle(Vector2(PLAYER_X - 45, GROUND - 8), 13.0, Color("#d6e0e5", 0.28))
		_draw_circle(Vector2(PLAYER_X - 65, GROUND - 4), 8.0, Color("#d6e0e5", 0.18))

func _emit_landing_dust() -> void:
	for i in range(10):
		var side := -1.0 if i % 2 == 0 else 1.0
		var pos := Vector2(PLAYER_X + side * rng.randf_range(12.0, 48.0), GROUND - rng.randf_range(2.0, 12.0))
		particles.append({"pos": pos, "vel": Vector2(side * rng.randf_range(35.0, 150.0), -rng.randf_range(25.0, 100.0)), "life": rng.randf_range(0.16, 0.32), "color": Color("#d8e3e8", 0.5)})

func _draw_hud() -> void:
	var view := get_viewport_rect().size
	draw_set_transform(Vector2.ZERO)
	var rects := _hud_card_rects(view)
	var labels := ["ДИСТАНЦИЯ", "ЗА ЗАБЕГ", "БАНК МОНЕТ", "РЕКОРД"]
	var values := ["%d м" % int(distance), str(coins_total), str(wallet_coins), "%d м" % best]
	for i in range(rects.size()):
		var rect := rects[i]
		var card_color := Color("#6a5122", 0.94) if i == 1 and coin_pop_time > 0.0 else Color("#142b3c", 0.9)
		_draw_rounded_rect(rect, card_color, 10.0)
		draw_string(ThemeDB.fallback_font, Vector2(rect.position.x + 12.0, 34.0), labels[i], HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 20.0, 13, Color("#b9d1df"))
		var value_size := 23
		if i == 1 and coin_pop_time > 0.0:
			value_size += int(sin((1.0 - coin_pop_time / 0.24) * PI) * 6.0)
		draw_string(ThemeDB.fallback_font, Vector2(rect.position.x + 12.0, 62.0), values[i], HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 20.0, value_size, Color("#ffd15c") if i == 1 else Color.WHITE)
	if started and not dead:
		var pause_rect := Rect2(view.x - 58.0 - 16.0, 15.0, 58.0, 56.0)
		_draw_rounded_rect(pause_rect, Color("#e87932"), 10.0)
		draw_rect(Rect2(pause_rect.position + Vector2(17, 15), Vector2(7, 26)), Color.WHITE)
		draw_rect(Rect2(pause_rect.position + Vector2(33, 15), Vector2(7, 26)), Color.WHITE)
	var status := "МАГНИТ %.0fс" % magnet_time if magnet_time > 0.0 else ("РАНЕЦ %.0fс" % jetpack_time if jetpack_time > 0.0 else ("ХОВЕРБОРД %.0fс" % hoverboard_time if hoverboard_time > 0.0 else ("ЩИТ АКТИВЕН" if shield_charges > 0 else ("МОНЕТЫ x2 %.0fс" % double_coin_time if double_coin_time > 0.0 else ("ЖИЗНИ +%d" % extra_lives if extra_lives > 0 else "")))))
	if status != "":
		draw_string(ThemeDB.fallback_font, Vector2(view.x * 0.5, 98.0), status, HORIZONTAL_ALIGNMENT_CENTER, minf(view.x - 32.0, 360.0), 18, Color("#8df3ff"))
	_set_world_transform()

func _draw_main_menu() -> void:
	draw_rect(Rect2(38, 390, 644, 500), Color("#101e2b", 0.94))
	draw_rect(Rect2(50, 402, 620, 476), Color("#263f52"))
	_draw_text(ThemeDB.fallback_font, Vector2(360, 500), "GRISHA JUMP", HORIZONTAL_ALIGNMENT_CENTER, 590, 46, Color("#ffbd4a"))
	_draw_text(ThemeDB.fallback_font, Vector2(360, 560), "БЕСКОНЕЧНЫЙ ЗАБЕГ", HORIZONTAL_ALIGNMENT_CENTER, 590, 23, Color.WHITE)
	_draw_text(ThemeDB.fallback_font, Vector2(360, 605), "РЕКОРД %d м   •   МОНЕТЫ %d" % [best, wallet_coins], HORIZONTAL_ALIGNMENT_CENTER, 590, 20, Color("#8df3ff"))
	_draw_rounded_rect(Rect2(110, 630, 240, 48), Color("#38566b"), 9.0)
	_draw_text(ThemeDB.fallback_font, Vector2(230, 661), "МУЗЫКА: %s" % ("ВКЛ" if music_enabled else "ВЫКЛ"), HORIZONTAL_ALIGNMENT_CENTER, 220, 16, Color.WHITE)
	_draw_rounded_rect(Rect2(370, 630, 240, 48), Color("#38566b"), 9.0)
	_draw_text(ThemeDB.fallback_font, Vector2(490, 661), "ЭФФЕКТЫ: %s" % ("ВКЛ" if sfx_enabled else "ВЫКЛ"), HORIZONTAL_ALIGNMENT_CENTER, 220, 16, Color.WHITE)
	_draw_rounded_rect(Rect2(110, 710, 500, 70), Color("#e87932"), 12.0)
	_draw_text(ThemeDB.fallback_font, Vector2(360, 754), "ИГРАТЬ", HORIZONTAL_ALIGNMENT_CENTER, 470, 24, Color.WHITE)
	_draw_rounded_rect(Rect2(110, 790, 240, 58), Color("#38566b"), 12.0)
	_draw_text(ThemeDB.fallback_font, Vector2(230, 827), "УЛУЧШЕНИЯ", HORIZONTAL_ALIGNMENT_CENTER, 220, 18, Color.WHITE)
	_draw_rounded_rect(Rect2(370, 790, 240, 58), Color("#38566b"), 12.0)
	_draw_text(ThemeDB.fallback_font, Vector2(490, 827), "МИРЫ", HORIZONTAL_ALIGNMENT_CENTER, 220, 18, Color.WHITE)
	_draw_rounded_rect(Rect2(110, 855, 240, 48), Color("#38566b"), 9.0)
	_draw_text(ThemeDB.fallback_font, Vector2(230, 886), "ГЕРОЙ", HORIZONTAL_ALIGNMENT_CENTER, 220, 17, Color.WHITE)
	_draw_rounded_rect(Rect2(370, 855, 240, 48), Color("#38566b"), 9.0)
	_draw_text(ThemeDB.fallback_font, Vector2(490, 886), "ЗАДАНИЯ", HORIZONTAL_ALIGNMENT_CENTER, 220, 17, Color.WHITE)

func _draw_worlds_menu() -> void:
	draw_rect(Rect2(38, 365, 644, 540), Color("#101e2b", 0.96))
	draw_rect(Rect2(50, 377, 620, 516), Color("#263f52"))
	_draw_text(ThemeDB.fallback_font, Vector2(360, 455), "ВЫБОР МИРА", HORIZONTAL_ALIGNMENT_CENTER, 590, 38, Color("#ffbd4a"))
	var names := ["ТЕРМИНАЛ", "ГОРОД", "ПАРК", "СТРОЙКА", "ПОРТ", "ГОРЫ"]
	var unlocks := [0, 1500, 3000, 4500, 6000, 8000]
	for i in range(6):
		var col := i % 2
		var row := int(i / 2)
		var rect := Rect2(78.0 + col * 286.0, 490.0 + row * 112.0, 270.0, 96.0)
		var open: bool = best >= unlocks[i]
		var label: String = names[i] + "\\n" + ("ВЫБРАН" if selected_world == i else ("ОТКРЫТ" if open else "РЕКОРД %d м" % unlocks[i]))
		_draw_rounded_rect(rect, Color("#e87932") if selected_world == i else Color("#38566b"), 10.0)
		_draw_text(ThemeDB.fallback_font, rect.position + Vector2(135, 39), label, HORIZONTAL_ALIGNMENT_CENTER, 250, 17, Color.WHITE if open else Color("#aab7c0"))
	_draw_rounded_rect(Rect2(110, 850, 500, 55), Color("#38566b"), 10.0)
	_draw_text(ThemeDB.fallback_font, Vector2(360, 885), "НАЗАД", HORIZONTAL_ALIGNMENT_CENTER, 470, 19, Color.WHITE)

func _select_world(index: int) -> void:
	var thresholds := [0, 1500, 3000, 4500, 6000, 8000]
	if index < 0 or index >= thresholds.size() or best < thresholds[index]:
		return
	selected_world = index
	_save_progress()

func _draw_skins_menu() -> void:
	draw_rect(Rect2(38, 365, 644, 570), Color("#101e2b", 0.96))
	draw_rect(Rect2(50, 377, 620, 546), Color("#263f52"))
	_draw_text(ThemeDB.fallback_font, Vector2(360, 455), "ГЕРОЙ И ОБРАЗЫ", HORIZONTAL_ALIGNMENT_CENTER, 590, 36, Color("#ffbd4a"))
	var names := ["ОРИГИНАЛ", "НЕОНОВЫЙ БЕГУН", "ПАРКОВЫЙ СТИЛЬ", "ЗОЛОТОЙ ЧЕМПИОН"]
	var prices := [0, 150, 300, 500]
	var swatches := [Color("#e97832"), Color("#49d9f5"), Color("#69d18c"), Color("#ffd15c")]
	for i in range(4):
		var y := 515.0 + i * 90.0
		_draw_rounded_rect(Rect2(100, y, 520, 75), swatches[i].darkened(0.55), 10.0)
		_draw_circle(Vector2(140, y + 37), 19.0, swatches[i])
		var state := "ВЫБРАН" if selected_skin == i else ("ИСПОЛЬЗОВАТЬ" if unlocked_skins[i] else "КУПИТЬ %d" % prices[i])
		_draw_text(ThemeDB.fallback_font, Vector2(180, y + 44), names[i] + "  •  " + state, HORIZONTAL_ALIGNMENT_LEFT, 420, 17, Color.WHITE)
	_draw_rounded_rect(Rect2(110, 875, 500, 55), Color("#38566b"), 10.0)
	_draw_text(ThemeDB.fallback_font, Vector2(360, 910), "НАЗАД", HORIZONTAL_ALIGNMENT_CENTER, 470, 19, Color.WHITE)

func _select_skin(index: int) -> void:
	var prices := [0, 150, 300, 500]
	if not unlocked_skins[index]:
		if wallet_coins < prices[index]:
			return
		wallet_coins -= prices[index]
		unlocked_skins[index] = true
	selected_skin = index
	_save_progress()

func _draw_quests_menu() -> void:
	draw_rect(Rect2(38, 365, 644, 540), Color("#101e2b", 0.96))
	draw_rect(Rect2(50, 377, 620, 516), Color("#263f52"))
	_draw_text(ThemeDB.fallback_font, Vector2(360, 455), "ЗАДАНИЯ", HORIZONTAL_ALIGNMENT_CENTER, 590, 38, Color("#ffbd4a"))
	var labels := ["ПРОБЕЖАТЬ 5000 м", "СОБРАТЬ 100 МОНЕТ", "ПРЕОДОЛЕТЬ 50 ПРЕПЯТСТВИЙ"]
	var progress := [mini(int(lifetime_distance), 5000), mini(lifetime_coins, 100), mini(obstacles_dodged, 50)]
	var targets := [5000, 100, 50]
	for i in range(3):
		var y := 520.0 + i * 90.0
		var done: bool = progress[i] >= targets[i]
		_draw_rounded_rect(Rect2(110, y, 500, 65), Color("#38566b"), 10.0)
		_draw_text(ThemeDB.fallback_font, Vector2(130, y + 25), labels[i], HORIZONTAL_ALIGNMENT_LEFT, 460, 17, Color.WHITE)
		_draw_text(ThemeDB.fallback_font, Vector2(130, y + 49), "%d/%d   •   %s" % [progress[i], targets[i], ("НАГРАДА ПОЛУЧЕНА" if quest_rewards[i] else ("ЗАБРАТЬ 100 МОНЕТ" if done else "В ПРОЦЕССЕ"))], HORIZONTAL_ALIGNMENT_LEFT, 460, 15, Color("#ffd15c"))
	_draw_rounded_rect(Rect2(110, 805, 500, 58), Color("#38566b"), 12.0)
	_draw_text(ThemeDB.fallback_font, Vector2(360, 842), "НАЗАД", HORIZONTAL_ALIGNMENT_CENTER, 470, 21, Color.WHITE)

func _claim_quest(index: int) -> void:
	var progress := [int(lifetime_distance), lifetime_coins, obstacles_dodged]
	var targets := [5000, 100, 50]
	if progress[index] < targets[index] or quest_rewards[index]:
		return
	quest_rewards[index] = true
	wallet_coins += 100
	_save_progress()

func _check_quest_rewards() -> void:
	for i in range(3):
		var progress := [int(lifetime_distance), lifetime_coins, obstacles_dodged]
		var targets := [5000, 100, 50]
		if progress[i] >= targets[i] and not quest_rewards[i]:
			continue

func _draw_upgrades_menu() -> void:
	draw_rect(Rect2(38, 365, 644, 540), Color("#101e2b", 0.96))
	draw_rect(Rect2(50, 377, 620, 516), Color("#263f52"))
	_draw_text(ThemeDB.fallback_font, Vector2(360, 455), "УЛУЧШЕНИЯ", HORIZONTAL_ALIGNMENT_CENTER, 590, 38, Color("#ffbd4a"))
	_draw_text(ThemeDB.fallback_font, Vector2(360, 495), "КОШЕЛЁК: %d МОНЕТ" % wallet_coins, HORIZONTAL_ALIGNMENT_CENTER, 570, 20, Color("#ffe39a"))
	var names := ["БОНУС МОНЕТ  +1 ЗА ПОДБОР", "СТАРТОВЫЙ ЩИТ  +1 ЗАРЯД", "МАГНИТ  +2 СЕКУНДЫ"]
	var levels := [upgrade_coin_level, upgrade_shield_level, upgrade_magnet_level]
	for i in range(3):
		var y := 520.0 + i * 80.0
		var price: int = 50 * (levels[i] + 1)
		_draw_rounded_rect(Rect2(90, y, 540, 62), Color("#38566b"), 10.0)
		_draw_text(ThemeDB.fallback_font, Vector2(112, y + 25), names[i], HORIZONTAL_ALIGNMENT_LEFT, 490, 17, Color.WHITE)
		_draw_text(ThemeDB.fallback_font, Vector2(112, y + 48), "УРОВЕНЬ %d/3   •   ЦЕНА %d" % [levels[i], price], HORIZONTAL_ALIGNMENT_LEFT, 490, 15, Color("#ffd15c"))
	_draw_rounded_rect(Rect2(110, 765, 500, 62), Color("#e87932"), 12.0)
	_draw_text(ThemeDB.fallback_font, Vector2(360, 804), "НАЗАД", HORIZONTAL_ALIGNMENT_CENTER, 470, 21, Color.WHITE)

func _buy_upgrade(kind: int) -> void:
	var levels := [upgrade_coin_level, upgrade_shield_level, upgrade_magnet_level]
	if levels[kind] >= 3:
		return
	var price: int = 50 * (levels[kind] + 1)
	if wallet_coins < price:
		return
	wallet_coins -= price
	if kind == 0:
		upgrade_coin_level += 1
	elif kind == 1:
		upgrade_shield_level += 1
	else:
		upgrade_magnet_level += 1
	_save_progress()

func _draw_pause_panel() -> void:
	draw_rect(Rect2(38, 350, 644, 520), Color("#101e2b", 0.96))
	draw_rect(Rect2(50, 362, 620, 496), Color("#263f52"))
	_draw_text(ThemeDB.fallback_font, Vector2(360, 475), "ПАУЗА", HORIZONTAL_ALIGNMENT_CENTER, 590, 46, Color("#ffbd4a"))
	_draw_text(ThemeDB.fallback_font, Vector2(360, 525), "ЗАБЕГ ПРИОСТАНОВЛЕН", HORIZONTAL_ALIGNMENT_CENTER, 590, 22, Color.WHITE)
	var labels := ["ПРОДОЛЖИТЬ", "НАЧАТЬ ЗАНОВО", "В ГЛАВНОЕ МЕНЮ"]
	var ys := [575.0, 660.0, 745.0]
	for i in range(labels.size()):
		_draw_rounded_rect(Rect2(130, ys[i], 460, 68 if i < 2 else 58), Color("#e87932") if i == 0 else Color("#38566b"), 12.0)
		_draw_text(ThemeDB.fallback_font, Vector2(360, ys[i] + 43), labels[i], HORIZONTAL_ALIGNMENT_CENTER, 430, 22, Color.WHITE)

func _draw_result_panel() -> void:
	draw_rect(Rect2(38, 365, 644, 510), Color("#101e2b", 0.96))
	draw_rect(Rect2(50, 377, 620, 486), Color("#263f52"))
	var result_title := "НОВЫЙ РЕКОРД!" if record_flash_time > 0.0 else "ЗАБЕГ ОКОНЧЕН"
	var result_color := Color("#ffe36b") if record_flash_time > 0.0 else Color("#ffbd4a")
	_draw_text(ThemeDB.fallback_font, Vector2(360, 470), result_title, HORIZONTAL_ALIGNMENT_CENTER, 590, 40, result_color)
	_draw_text(ThemeDB.fallback_font, Vector2(360, 535), "ДИСТАНЦИЯ   %d м" % int(distance), HORIZONTAL_ALIGNMENT_CENTER, 570, 27, Color.WHITE)
	_draw_text(ThemeDB.fallback_font, Vector2(360, 580), "СОБРАНО МОНЕТ   %d" % coins_total, HORIZONTAL_ALIGNMENT_CENTER, 570, 24, Color("#ffd15c"))
	_draw_text(ThemeDB.fallback_font, Vector2(360, 620), "ЛУЧШИЙ РЕЗУЛЬТАТ   %d м" % best, HORIZONTAL_ALIGNMENT_CENTER, 570, 22, Color("#8df3ff"))
	_draw_text(ThemeDB.fallback_font, Vector2(360, 660), "МОНЕТ В КОШЕЛЬКЕ   %d" % wallet_coins, HORIZONTAL_ALIGNMENT_CENTER, 570, 20, Color.WHITE)
	_draw_rounded_rect(Rect2(110, 735, 500, 70), Color("#e87932"), 12.0)
	_draw_text(ThemeDB.fallback_font, Vector2(360, 779), "КОСНИСЬ, ЧТОБЫ ПОВТОРИТЬ", HORIZONTAL_ALIGNMENT_CENTER, 470, 21, Color.WHITE)

func _panel(title: String, subtitle: String, action: String) -> void:
	draw_rect(Rect2(38, 390, 644, 440), Color("#101e2b", 0.93))
	draw_rect(Rect2(50, 402, 620, 416), Color("#263f52"))
	_draw_text(ThemeDB.fallback_font, Vector2(360, 500), title, HORIZONTAL_ALIGNMENT_CENTER, 590, 42, Color("#ffbd4a"))
	var lines := subtitle.split("\n")
	for i in range(lines.size()):
		_draw_text(ThemeDB.fallback_font, Vector2(360, 575 + i * 42), lines[i], HORIZONTAL_ALIGNMENT_CENTER, 590, 23, Color.WHITE)
	_draw_rounded_rect(Rect2(110, 625, 240, 58), Color("#38566b"), 10.0)
	_draw_text(ThemeDB.fallback_font, Vector2(230, 661), "МУЗЫКА: %s" % ("ВКЛ" if music_enabled else "ВЫКЛ"), HORIZONTAL_ALIGNMENT_CENTER, 220, 17, Color.WHITE)
	_draw_rounded_rect(Rect2(370, 625, 240, 58), Color("#38566b"), 10.0)
	_draw_text(ThemeDB.fallback_font, Vector2(490, 661), "ЭФФЕКТЫ: %s" % ("ВКЛ" if sfx_enabled else "ВЫКЛ"), HORIZONTAL_ALIGNMENT_CENTER, 220, 17, Color.WHITE)
	_draw_rounded_rect(Rect2(110, 710, 500, 70), Color("#e87932"), 12.0)
	_draw_text(ThemeDB.fallback_font, Vector2(360, 754), action, HORIZONTAL_ALIGNMENT_CENTER, 470, 21, Color.WHITE)
