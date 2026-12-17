extends Node2D

const GROUND_Y := 1010.0
const PLAYER_X := 190.0
const GRAVITY := 2100.0
const JUMP_VELOCITY := -820.0
const DOUBLE_JUMP_VELOCITY := -720.0
const WORLD_SPEED := 520.0

var player_y := GROUND_Y
var player_vy := 0.0
var jumps_left := 2
var slide_timer := 0.0
var obstacles: Array[Dictionary] = []
var coins: Array[Vector2] = []
var spawn_timer := 1.0
var coin_timer := 0.4
var distance := 0.0
var coin_count := 0
var best_distance := 0
var game_over := false
var started := false
var paused := false
var swipe_start := Vector2.ZERO
var touch_active := false
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.randomize()
	_load_best()
	queue_redraw()

func _process(delta: float) -> void:
	if not started or paused or game_over:
		queue_redraw()
		return
	distance += WORLD_SPEED * delta / 100.0
	spawn_timer -= delta
	coin_timer -= delta
	if spawn_timer <= 0.0:
		_spawn_obstacle()
		spawn_timer = rng.randf_range(1.05, 1.65)
	if coin_timer <= 0.0:
		_spawn_coin_line()
		coin_timer = rng.randf_range(1.1, 1.8)
	for i in range(obstacles.size() - 1, -1, -1):
		obstacles[i].x -= WORLD_SPEED * delta
		if obstacles[i].x < -180:
			obstacles.remove_at(i)
	for i in range(coins.size() - 1, -1, -1):
		coins[i].x -= WORLD_SPEED * delta
		if coins[i].x < -60:
			coins.remove_at(i)
	_check_collisions()
	if player_y < GROUND_Y or player_vy < 0.0:
		player_vy += GRAVITY * delta
		player_y += player_vy * delta
		if player_y >= GROUND_Y:
			player_y = GROUND_Y
			player_vy = 0.0
			jumps_left = 2
	slide_timer = maxf(0.0, slide_timer - delta)
	queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE or event.keycode == KEY_UP:
			_jump()
		elif event.keycode == KEY_DOWN:
			_slide()
		elif event.keycode == KEY_ESCAPE:
			paused = not paused
		elif event.keycode == KEY_ENTER and (not started or game_over):
			_start_run()
	if event is InputEventScreenTouch:
		if event.pressed:
			swipe_start = event.position
			touch_active = true
		elif touch_active:
			var delta := event.position - swipe_start
			touch_active = false
			if not started or game_over:
				_start_run()
			elif paused:
				paused = false
			elif absf(delta.y) > 35.0:
				if delta.y < 0.0:
					_jump()
				else:
					_slide()
			else:
				_jump()
	if event is InputEventMouseButton and event.pressed:
		if not started or game_over:
			_start_run()
		elif paused:
			paused = false
		else:
			_jump()

func _jump() -> void:
	if not started or paused or game_over:
		return
	if jumps_left > 0:
		player_vy = JUMP_VELOCITY if jumps_left == 2 else DOUBLE_JUMP_VELOCITY
		jumps_left -= 1
		slide_timer = 0.0

func _slide() -> void:
	if started and not paused and not game_over and player_y >= GROUND_Y - 2.0:
		slide_timer = 0.62

func _start_run() -> void:
	started = true
	paused = false
	game_over = false
	player_y = GROUND_Y
	player_vy = 0.0
	jumps_left = 2
	slide_timer = 0.0
	obstacles.clear()
	coins.clear()
	distance = 0.0
	coin_count = 0
	spawn_timer = 0.8
	coin_timer = 0.4

func _spawn_obstacle() -> void:
	var kind := rng.randi_range(0, 2)
	obstacles.append({"x": 1420.0, "kind": kind, "broken": false})

func _spawn_coin_line() -> void:
	var base_y := rng.randf_range(690.0, 850.0)
	for i in range(5):
		coins.append(Vector2(1420.0 + float(i) * 62.0, base_y - sin(float(i) * 0.65) * 45.0))

func _check_collisions() -> void:
	var player_box := Rect2(PLAYER_X - 38, player_y - (45 if slide_timer > 0.0 else 112), 76, 112 if slide_timer <= 0.0 else 55)
	for i in range(obstacles.size()):
		var ob: Dictionary = obstacles[i]
		var h := 105.0 if ob.kind == 0 else (72.0 if ob.kind == 1 else 150.0)
		var y := GROUND_Y - h
		var rect := Rect2(ob.x - 42, y, 84, h)
		if player_box.intersects(rect):
			if ob.kind == 0 and not ob.broken:
				obstacles[i].broken = true
				continue
			_end_run()
			return
	for i in range(coins.size() - 1, -1, -1):
		if player_box.grow(22.0).has_point(coins[i]):
			coins.remove_at(i)
			coin_count += 1

func _end_run() -> void:
	game_over = true
	var score := int(distance)
	if score > best_distance:
		best_distance = score
		_save_best()

func _load_best() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://grisha_jump.cfg") == OK:
		best_distance = int(cfg.get_value("progress", "best", 0))

func _save_best() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "best", best_distance)
	cfg.save("user://grisha_jump.cfg")

func _draw() -> void:
	var size := get_viewport_rect().size
	var sx := size.x / 720.0
	var sy := size.y / 1280.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(sx, sy))
	_draw_terminal()
	_draw_track()
	for coin in coins:
		draw_circle(coin, 19.0, Color("#ffcf35"))
		draw_circle(coin, 11.0, Color("#fff1a6"))
	for ob in obstacles:
		_draw_obstacle(ob)
	_draw_player()
	_draw_hud()
	if not started:
		_draw_panel("GRISHA JUMP", "СВАЙП ВВЕРХ  •  ПРЫЖОК\nСВАЙП ВНИЗ  •  ПОДКАТ\n\nКОСНИСЬ, ЧТОБЫ НАЧАТЬ")
	elif paused:
		_draw_panel("ПАУЗА", "КОСНИСЬ ЭКРАНА, ЧТОБЫ ПРОДОЛЖИТЬ")
	elif game_over:
		_draw_panel("ЗАБЕГ ОКОНЧЕН", "ДИСТАНЦИЯ  %d м\nМОНЕТЫ  %d\nРЕКОРД  %d м\n\nКОСНИСЬ, ЧТОБЫ ПОВТОРИТЬ" % [int(distance), coin_count, best_distance])
	draw_set_transform(Vector2.ZERO)

func _draw_terminal() -> void:
	draw_rect(Rect2(0, 0, 720, 1280), Color("#8bc5e8"))
	draw_circle(Vector2(590, 150), 68, Color("#ffe39a"))
	for i in range(6):
		var x := float(i) * 155.0 - 20.0
		draw_rect(Rect2(x, 500, 110, 510), Color("#526b7a"))
		draw_rect(Rect2(x + 12, 520, 86, 460), [Color("#e36b36"), Color("#277b91"), Color("#e6a83c")][i % 3])
		for rib in range(9):
			draw_line(Vector2(x + 16 + rib * 10, 530), Vector2(x + 16 + rib * 10, 970), Color("#ffffff", 0.18), 3.0)
	draw_rect(Rect2(0, 890, 720, 390), Color("#64717a"))
	draw_rect(Rect2(0, 920, 720, 14), Color("#e6c56b"))
	draw_rect(Rect2(0, 970, 720, 12), Color("#343d43"))

func _draw_track() -> void:
	draw_rect(Rect2(0, GROUND_Y, 720, 270), Color("#34383c"))
	for x in range(-40, 800, 95):
		draw_rect(Rect2(float(x) - fposmod(distance * 5.2, 95.0), GROUND_Y + 38, 58, 24), Color("#8b674b"))
	draw_rect(Rect2(0, GROUND_Y + 18, 720, 10), Color("#c1c8cc"))
	draw_rect(Rect2(0, GROUND_Y + 72, 720, 9), Color("#c1c8cc"))

func _draw_obstacle(ob: Dictionary) -> void:
	var x: float = ob.x
	if ob.broken:
		draw_colored_polygon(PackedVector2Array([Vector2(x-30, GROUND_Y-25), Vector2(x-8, GROUND_Y-65), Vector2(x+25, GROUND_Y-18)]), Color("#9b6337"))
	elif ob.kind == 0:
		draw_rect(Rect2(x-42, GROUND_Y-105, 84, 105), Color("#a96b3d"))
		draw_rect(Rect2(x-34, GROUND_Y-96, 68, 8), Color("#e1b77c"))
		draw_line(Vector2(x-35, GROUND_Y-85), Vector2(x+35, GROUND_Y-20), Color("#6f452c"), 7)
	elif ob.kind == 1:
		draw_rect(Rect2(x-52, GROUND_Y-72, 104, 72), Color("#e5b332"))
		for k in range(4):
			draw_line(Vector2(x-50+k*28, GROUND_Y-70), Vector2(x-25+k*28, GROUND_Y-3), Color("#252d32"), 9)
	else:
		draw_rect(Rect2(x-8, GROUND_Y-150, 16, 150), Color("#59666e"))
		draw_rect(Rect2(x-70, GROUND_Y-150, 140, 22), Color("#d34f35"))

func _draw_player() -> void:
	var y := player_y
	var sliding := slide_timer > 0.0
	var body_y := y - (48 if sliding else 78)
	draw_circle(Vector2(PLAYER_X, y - (40 if sliding else 112)), 34, Color("#e9b88c"))
	draw_rect(Rect2(PLAYER_X-35, body_y-10, 70, 72 if not sliding else 32), Color("#f0eee7"))
	draw_rect(Rect2(PLAYER_X-31, body_y+4, 62, 32), Color("#293743"))
	draw_rect(Rect2(PLAYER_X-36, body_y-18, 72, 14), Color("#e87932"))
	draw_rect(Rect2(PLAYER_X-39, body_y-27, 78, 13), Color("#27333b"))
	draw_line(Vector2(PLAYER_X-20, body_y+52), Vector2(PLAYER_X-33, y-5), Color("#25323d"), 13)
	draw_line(Vector2(PLAYER_X+20, body_y+52), Vector2(PLAYER_X+33, y-5), Color("#25323d"), 13)
	draw_line(Vector2(PLAYER_X-22, body_y+8), Vector2(PLAYER_X-48, body_y+40), Color("#e9b88c"), 11)
	draw_line(Vector2(PLAYER_X+22, body_y+8), Vector2(PLAYER_X+46, body_y+35), Color("#e9b88c"), 11)
	draw_rect(Rect2(PLAYER_X-48, y-7, 33, 12), Color("#f07832"))
	draw_rect(Rect2(PLAYER_X+15, y-7, 33, 12), Color("#f07832"))

func _draw_hud() -> void:
	draw_rect(Rect2(24, 24, 672, 92), Color("#152b3b", 0.86))
	draw_string(ThemeDB.fallback_font, Vector2(48, 62), "ДИСТАНЦИЯ  %d м" % int(distance), HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color.WHITE)
	draw_string(ThemeDB.fallback_font, Vector2(48, 96), "МОНЕТЫ  %d" % coin_count, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("#ffd45b"))
	draw_string(ThemeDB.fallback_font, Vector2(670, 62), "РЕКОРД %d" % best_distance, HORIZONTAL_ALIGNMENT_RIGHT, -1, 19, Color("#c9e6f4"))

func _draw_panel(title: String, subtitle: String) -> void:
	draw_rect(Rect2(42, 390, 636, 430), Color("#101e2b", 0.93))
	draw_rect(Rect2(54, 402, 612, 406), Color("#263e50", 0.96))
	draw_string(ThemeDB.fallback_font, Vector2(360, 500), title, HORIZONTAL_ALIGNMENT_CENTER, 580, 42, Color("#ffbd4a"))
	var lines := subtitle.split("\n")
	for i in range(lines.size()):
		draw_string(ThemeDB.fallback_font, Vector2(360, 575 + i * 48), lines[i], HORIZONTAL_ALIGNMENT_CENTER, 580, 24, Color.WHITE)
