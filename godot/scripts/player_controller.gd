extends CharacterBody3D
class_name GrishaPlayerController

signal landed
signal jumped
signal super_jumped
signal falling
signal jetpack_started
signal jetpack_ended
signal slid
signal slide_ended

@export var jump_velocity: float = 10.5
@export var gravity: float = 24.0
@export var forward_lane_x: float = -3.2
@export var jetpack_lift_speed: float = 6.8

var _was_airborne := false
var _falling_animation_sent := false
var _visual_root: Node3D
var _body_collision: CollisionShape3D
var _slide_time_left := 0.0
var _standing_capsule_height := 2.12
var _slide_capsule_height := 1.02
var _slide_visual_active := false
var _slide_restore_visual_scale := Vector3.ONE
var _jetpack_particles: GPUParticles3D
var _boots_light: OmniLight3D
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
	_body_collision = get_node_or_null("PlayerCollisionShape") as CollisionShape3D
	_build_powerup_visuals()

func _physics_process(delta: float) -> void:
	_jump_buffer_left = maxf(0.0, _jump_buffer_left - delta)
	if _slide_time_left > 0.0:
		_slide_time_left = maxf(0.0, _slide_time_left - delta)
		if _slide_time_left <= 0.0:
			_set_sliding(false)
	if _jetpack_active:
		_jetpack_time_left -= delta
		position.y = move_toward(position.y, 3.0, delta * 3.5)
		velocity.y = 0.0
		if _jetpack_time_left <= 0.0:
			_jetpack_active = false
			if is_instance_valid(_jetpack_particles):
				_jetpack_particles.emitting = false
			jetpack_ended.emit()
	elif not is_on_floor():
		_coyote_time_left = maxf(0.0, _coyote_time_left - delta)
		velocity.y -= gravity * delta
		_was_airborne = true
		if velocity.y < -0.5 and not _falling_animation_sent and not _jetpack_active:
			_falling_animation_sent = true
			falling.emit()
	else:
		_coyote_time_left = coyote_time
		if _was_airborne:
			landed.emit()
			_falling_animation_sent = false
			if is_instance_valid(_boots_light):
				_boots_light.visible = false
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

func request_slide() -> void:
	# Sliding is a deliberate ground action; it cannot cancel a jump or jetpack.
	if _jetpack_active or (not is_on_floor() and _coyote_time_left <= 0.0):
		return
	_slide_time_left = maxf(_slide_time_left, 0.82)
	_set_sliding(true)
	slid.emit()

func is_sliding() -> bool:
	return _slide_time_left > 0.0

func _set_sliding(value: bool) -> void:
	var was_sliding := _slide_visual_active
	if value and not _slide_visual_active and is_instance_valid(_visual_root):
		# Preserve the gameplay scale (including character-size upgrades) exactly.
		_slide_restore_visual_scale = _visual_root.scale
		_slide_visual_active = true
	if is_instance_valid(_body_collision) and _body_collision.shape is CapsuleShape3D:
		var capsule := _body_collision.shape as CapsuleShape3D
		capsule.height = _slide_capsule_height if value else _standing_capsule_height
		_body_collision.position.y = capsule.height * 0.5
	if is_instance_valid(_visual_root):
		if value:
			_visual_root.scale = Vector3(_slide_restore_visual_scale.x, _slide_restore_visual_scale.y * 0.58, _slide_restore_visual_scale.z)
		elif _slide_visual_active:
			_visual_root.scale = _slide_restore_visual_scale
	if not value:
		_slide_visual_active = false
		if was_sliding:
			slide_ended.emit()

func _perform_jump() -> void:
	if is_sliding():
		_slide_time_left = 0.0
		_set_sliding(false)
	var is_super_jump := _super_jump_multiplier > 1.0
	velocity.y = jump_velocity * _super_jump_multiplier
	_super_jump_multiplier = 1.0
	_jump_buffer_left = 0.0
	_coyote_time_left = 0.0
	_falling_animation_sent = false
	if is_super_jump:
		super_jumped.emit()
	else:
		jumped.emit()

func activate_jetpack(duration: float = 4.0) -> void:
	if is_sliding():
		_slide_time_left = 0.0
		_set_sliding(false)
	if _jetpack_active:
		_jetpack_time_left = maxf(_jetpack_time_left, duration)
		return
	_jetpack_active = true
	if is_instance_valid(_jetpack_particles):
		_jetpack_particles.emitting = true
	_jump_buffer_left = 0.0
	_jetpack_time_left = maxf(duration, 0.5)
	velocity.y = 0.0
	jetpack_started.emit()

func activate_super_jump(multiplier: float = 1.65) -> void:
	_super_jump_multiplier = clampf(multiplier, 1.1, 2.5)
	if is_instance_valid(_boots_light):
		_boots_light.visible = true
	if is_on_floor():
		request_jump()

func is_jetpack_active() -> bool:
	return _jetpack_active

func get_jetpack_time_left() -> float:
	return maxf(0.0, _jetpack_time_left)

func set_jump_upgrade(level: int) -> void:
	jump_velocity = 10.5 + clampi(level, 0, 10) * 0.65

func reset_for_run() -> void:
	position = Vector3(forward_lane_x, 0.0, 0.0)
	velocity = Vector3.ZERO
	_jetpack_active = false
	_jetpack_time_left = 0.0
	_slide_time_left = 0.0
	_set_sliding(false)
	_super_jump_multiplier = 1.0
	_coyote_time_left = coyote_time
	_jump_buffer_left = 0.0
	_was_airborne = false
	_falling_animation_sent = false
	if is_instance_valid(_jetpack_particles):
		_jetpack_particles.emitting = false
	if is_instance_valid(_boots_light):
		_boots_light.visible = false

func reset_to_menu_pose() -> void:
	set_physics_process(false)
	position = Vector3(forward_lane_x, 0.0, 0.0)
	velocity = Vector3.ZERO
	_jetpack_active = false
	_jetpack_time_left = 0.0
	_slide_time_left = 0.0
	_set_sliding(false)
	_super_jump_multiplier = 1.0
	_coyote_time_left = 0.0
	_jump_buffer_left = 0.0
	_was_airborne = false
	_falling_animation_sent = false
	if is_instance_valid(_jetpack_particles):
		_jetpack_particles.emitting = false
	if is_instance_valid(_boots_light):
		_boots_light.visible = false

func _build_powerup_visuals() -> void:
	if not is_instance_valid(_visual_root):
		return
	_jetpack_particles = GPUParticles3D.new()
	_jetpack_particles.name = "Jetpack_Exhaust"
	_jetpack_particles.position = Vector3(-0.38, 0.72, 0.28)
	_jetpack_particles.amount = 28
	_jetpack_particles.lifetime = 0.34
	_jetpack_particles.emitting = false
	_jetpack_particles.visibility_aabb = AABB(Vector3(-2.0, -2.0, -2.0), Vector3(4.0, 4.0, 4.0))
	var particle_material := ParticleProcessMaterial.new()
	particle_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT
	particle_material.direction = Vector3(-0.12, -1.0, 0.0)
	particle_material.spread = 22.0
	particle_material.initial_velocity_min = 1.4
	particle_material.initial_velocity_max = 3.2
	particle_material.gravity = Vector3(-0.08, -0.85, 0.0)
	particle_material.scale_min = 0.055
	particle_material.scale_max = 0.13
	_jetpack_particles.process_material = particle_material
	var flame_mesh := SphereMesh.new()
	flame_mesh.radius = 0.09
	flame_mesh.height = 0.18
	flame_mesh.radial_segments = 8
	flame_mesh.rings = 4
	var flame_material := StandardMaterial3D.new()
	flame_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_material.albedo_color = Color(1.0, 0.46, 0.12, 0.88)
	flame_material.emission_enabled = true
	flame_material.emission = Color(1.0, 0.18, 0.035)
	flame_material.emission_energy_multiplier = 2.0
	flame_mesh.material = flame_material
	_jetpack_particles.draw_pass_1 = flame_mesh
	_visual_root.add_child(_jetpack_particles)

	_boots_light = OmniLight3D.new()
	_boots_light.name = "SuperBoots_Glow"
	_boots_light.position = Vector3(0.0, 0.12, 0.35)
	_boots_light.light_color = Color(0.45, 1.0, 0.22)
	_boots_light.light_energy = 1.15
	_boots_light.omni_range = 2.8
	_boots_light.visible = false
	_visual_root.add_child(_boots_light)
