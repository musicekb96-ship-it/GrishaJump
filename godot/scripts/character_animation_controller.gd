extends Node
class_name GrishaAnimationController

const CLIP_NAMES := {
	"idle": ["idle", "Idle", "mixamo.com"],
	"run": ["run", "Run", "running"],
	"jump": ["jump", "Jump"],
	"fall": ["fall", "Fall"],
	"landing": ["landing", "Landing", "land"],
	"jetpack_start": ["jetpack_start", "JetpackStart"],
	"jetpack_fly": ["jetpack_fly", "JetpackFly", "flying"],
	"jetpack_end": ["jetpack_end", "JetpackEnd"],
	"super_jump": ["super_jump", "SuperJump"],
	"dance": ["dance", "Dance", "intro_dance"],
	"death": ["death", "Death"]
}

var animation_player: AnimationPlayer
var current_state := "idle"

func bind_to(root: Node) -> void:
	animation_player = null
	var players := root.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		animation_player = players[0] as AnimationPlayer
	play_state("idle")

func play_state(state: String, blend: float = 0.12) -> void:
	current_state = state
	if not is_instance_valid(animation_player):
		return
	var clip := _find_clip(state)
	if clip.is_empty():
		return
	var animation := animation_player.get_animation(clip)
	if animation != null:
		animation.loop_mode = Animation.LOOP_LINEAR if state in ["idle", "run", "dance", "jetpack_fly"] else Animation.LOOP_NONE
	animation_player.play(clip, blend)

func _find_clip(state: String) -> String:
	if not CLIP_NAMES.has(state):
		return ""
	for candidate in CLIP_NAMES[state]:
		if animation_player.has_animation(candidate):
			return candidate
		for available_name in animation_player.get_animation_list():
			if candidate.to_lower() in available_name.to_lower():
				return available_name
	return ""
