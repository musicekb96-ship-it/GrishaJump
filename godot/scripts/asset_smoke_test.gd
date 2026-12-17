extends SceneTree

const REQUIRED_CLIPS := [
	"Run", "LaneChange", "JumpTakeoff", "Airborne", "Landing",
	"Slide", "Stumble", "JetpackFlight", "CoinPickup", "GameOverFall"
]

func _initialize() -> void:
	print("CHARACTER_ASSET_SMOKE_TEST: START")
	call_deferred("_run_asset_checks")

func _run_asset_checks() -> void:
	var failures: Array[String] = []
	var characters := [
		{"name": "Grisha", "path": "res://assets/characters/grisha.glb", "prefix": "Grisha_"},
		{"name": "Pursuer", "path": "res://assets/characters/pursuer.glb", "prefix": "Pursuer_"}
	]
	for character in characters:
		print("ASSET_CHECK: loading ", character.name)
		var packed := load(character.path) as PackedScene
		if packed == null:
			failures.append("%s GLB failed to load" % character.name)
			continue
		print("ASSET_CHECK: loaded ", character.name, "; instantiating")
		var instance := packed.instantiate()
		if instance == null:
			failures.append("%s scene failed to instantiate" % character.name)
			continue
		root.add_child(instance)
		print("ASSET_CHECK: instantiated ", character.name, "; finding animator")
		var animator := instance.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if animator == null:
			failures.append("%s has no AnimationPlayer" % character.name)
		else:
			var available := animator.get_animation_list()
			print("ASSET_CHECK: ", character.name, " clips=", available.size(), " ", str(available))
			var clips_to_check: Array[String] = REQUIRED_CLIPS.duplicate()
			if character.name == "Pursuer":
				clips_to_check.append("Chase")
			for clip in clips_to_check:
				var full_name: String = character.prefix + clip
				if not animator.has_animation(full_name):
					failures.append("%s missing animation %s" % [character.name, full_name])
					continue
				var animation := animator.get_animation(full_name)
				if animation == null or animation.length <= 0.0 or animation.get_track_count() == 0:
					failures.append("%s animation %s is empty" % [character.name, full_name])
				else:
					print("ASSET_CHECK: ", full_name, " tracks=", animation.get_track_count(), " length=", animation.length)
		print("ASSET_CHECK: releasing ", character.name)
		instance.queue_free()
		await process_frame
		print("ASSET_CHECK: finished ", character.name)
	if failures.is_empty():
		print("CHARACTER_ASSET_SMOKE_TEST: PASS")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		print("CHARACTER_ASSET_SMOKE_TEST: FAIL")
		quit(1)
