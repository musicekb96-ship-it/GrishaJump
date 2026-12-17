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
			for clip in REQUIRED_CLIPS:
				var full_name: String = character.prefix + clip
				if not animator.has_animation(full_name):
					failures.append("%s missing animation %s" % [character.name, full_name])
		instance.free()
	if failures.is_empty():
		print("CHARACTER_ASSET_SMOKE_TEST: PASS")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)
