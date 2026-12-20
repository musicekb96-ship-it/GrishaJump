extends CharacterBody3D
class_name GrishaPlayerController

signal landed
signal jumped
signal super_jumped
signal jetpack_started
signal jetpack_ended

@export var jump_velocity: float = 10.5
@export var gravity: float = 24.0
@export var forward_lane_x: float = -3.2
@export var jetpack_lift_speed: float = 6.8

var _was_airborne := false
var _visual_root: Node3D
var _jetpack_time_left := 0.0
var _jetpack_active := false
var _super_jump_multiplier := 1.0
var _coyote_time_left := 0.0
var _jump_buffer_left := 0.0
@export var coyote_time := 0.10
@export var jump_buffer_time := 0.13

func _ready() -> void:
	position.x = forward_lane_x
	_visual_root = get_node_or_null("VisualRoot")

func _physics_process(delta: float) -> void:
	_jump_buffer_left = maxf(0.0, _jump_buffer_left - delta)
	if _jetpack_active:
		_jetpack_time_left -= delta
		position.y = move_toward(position.y, 3.0, delta * 3.5)
		velocity.y = 0.0
		if _jetpack_time_left <= 0.0:
			_jetpack_active = false
			jetpack_ended.emit()
	elif not is_on_floor():
		_coyote_time_left = maxf(0.0, _coyote_time_left - delta)
		velocity.y -= gravity * delta
		_was_airborne = true
	else:
		_coyote_time_left = coyote_time
		if _was_airborne:
			landed.emit()
		_was_airborne = false
		if velocity.y < 0.0:
			velocity.y = 0.0
		if _jump_buffer_left > 0.0 and not _jetpack_active:
			_perform_jump()
	velocity.x = 0.0
	velocity.z = 0.0
	move_and_slide()

func request_jump() -> void:
	if _jetpack_active:
		return
	if is_on_floor() or _coyote_time_left > 0.0:
		_perform_jump()
	else:
		_jump_buffer_left = jump_buffer_time

func _perform_jump() -> void:
	var is_super_jump := _super_jump_multiplier > 1.0
	velocity.y = jump_velocity * _super_jump_multiplier
	_super_jump_multiplier = 1.0
	_jump_buffer_left = 0.0
	_coyote_time_left = 0.0
	_was_airborne = true
	if is_super_jump:
		super_jumped.emit()
	else:
		jumped.emit()

func activate_jetpack(duration: float = 4.0) -> void:
	if _jetpack_active:
		_jetpack_time_left = maxf(_jetpack_time_left, duration)
		return
	_jetpack_active = true
	_jump_buffer_left = 0.0
	_jetpack_time_left = maxf(duration, 0.5)
	velocity.y = 0.0
	jetpack_started.emit()

func activate_super_jump(multiplier: float = 1.65) -> void:
	_super_jump_multiplier = clampf(multiplier, 1.1, 2.5)
	if is_on_floor():
		request_jump()

func is_jetpack_active() -> bool:
	return _jetpack_active

func set_jump_upgrade(level: int) -> void:
	jump_velocity = 10.5 + clampi(level, 0, 10) * 0.65
