extends Node3D
class_name GrishaObstacleGenerator

@export var spawn_distance: float = 24.0
@export var despawn_distance: float = -12.0
@export var base_speed: float = 10.0
@export var spawn_interval_min: float = 1.35
@export var spawn_interval_max: float = 2.15

var _timer := 0.8
var _rng := RandomNumberGenerator.new()
var _active := true

func _ready() -> void:
	_rng.randomize()

func _process(delta: float) -> void:
	if not _active:
		return
	_timer -= delta
	if _timer <= 0.0:
		_spawn_obstacle()
		_timer = _rng.randf_range(spawn_interval_min, spawn_interval_max)
	for obstacle in get_children():
		obstacle.position.z -= base_speed * delta
		if obstacle.position.z < despawn_distance:
			obstacle.queue_free()

func set_run_active(value: bool) -> void:
	_active = value

func set_difficulty_speed(value: float) -> void:
	base_speed = clampf(value, 7.0, 22.0)

func _spawn_obstacle() -> void:
	# Temporary collision blockout. Replace with authored Blender scene assets.
	var body := StaticBody3D.new()
	body.name = "Obstacle_Blockout"
	body.position = Vector3(0.0, 0.65, spawn_distance)
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(_rng.randf_range(0.9, 1.35), 1.3, 0.8)
	mesh_instance.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.82, 0.28, 0.12)
	material.roughness = 0.82
	mesh_instance.material_override = material
	body.add_child(mesh_instance)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = mesh.size
	collision.shape = shape
	body.add_child(collision)
	add_child(body)
