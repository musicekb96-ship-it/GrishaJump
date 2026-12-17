extends SceneTree

const REQUIRED_CLIPS := [
	"Run",
	"LaneChange",
	"JumpTakeoff",
	"Airborne",
	"Landing",
	"Slide",
	"Stumble",
	"JetpackFlight",
	"CoinPickup",
	"GameOverFall"
]

func _initialize() -> void:
	call_deferred("_run_asset_checks")

func _clip_has_motion(animation: Animation) -> bool:
	if animation == null or animation.length <= 0.0 or animation.get_track_count() == 0:
		return false
	for track_index in range(animation.get_track_count()):
		var key_count := animation.track_get_key_count(track_index)
		if key_count < 2:
			continue
		var first_value: Variant = animation.track_get_key_value(track_index, 0)
		for key_index in range(1, key_count):
			var next_value: Variant = animation.track_get_key_value(track_index, key_index)
			if next_value != first_value:
				return true
	return false

func _run_asset_checks() -> void:
	var failures: Array[String] = []
	for character in [
		{"name": "Grisha", "path": "res://assets/characters/grisha.glb", "prefix": "Grisha_"},
		{"name": "Pursuer", "path": "res://assets/characters/pursuer.glb", "prefix": "Pursuer_"}
	]:
		var packed := load(character.path) as PackedScene
		if packed == null:
			failures.append("%s GLB failed to load" % character.name)
			continue
		var instance := packed.instantiate()
		var animator := instance.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if animator == null:
			failures.append("%s has no AnimationPlayer" % character.name)
		else:
			var available := animator.get_animation_list()
			print("%s animation clips: %s" % [character.name, str(available)])
			var clips_to_check: Array[String] = REQUIRED_CLIPS.duplicate()
			if character.name == "Pursuer":
				clips_to_check.append("Chase")
			for clip in clips_to_check:
				var full_name: String = character.prefix + clip
				if not animator.has_animation(full_name):
					failures.append("%s missing animation %s" % [character.name, full_name])
					continue
				var animation := animator.get_animation(full_name)
				if not _clip_has_motion(animation):
					failures.append("%s animation %s has no changing keyed values" % [character.name, full_name])
		instance.free()
	if failures.is_empty():
		print("CHARACTER_ASSET_SMOKE_TEST: PASS")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)
