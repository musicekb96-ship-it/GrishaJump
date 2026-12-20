extends CharacterBody3D
class_name GrishaPlayerController

signal landed
signal jumped

@export var jump_velocity: float = 10.5
@export var gravity: float = 24.0
@export var forward_lane_x: float = -3.2

var _was_airborne := false
var _visual_root: Node3D

func _ready() -> void:
	position.x = forward_lane_x
	_visual_root = get_node_or_null("VisualRoot")

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
		_was_airborne = true
	else:
		if _was_airborne:
			landed.emit()
		_was_airborne = false
		if velocity.y < 0.0:
			velocity.y = 0.0
	velocity.x = 0.0
	velocity.z = 0.0
	move_and_slide()

func request_jump() -> void:
	if is_on_floor():
		velocity.y = jump_velocity
		jumped.emit()

func set_jump_upgrade(level: int) -> void:
	jump_velocity = 10.5 + clampi(level, 0, 10) * 0.65
