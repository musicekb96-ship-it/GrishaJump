extends Node
class_name GrishaAudioManager

var music_enabled := true
var sfx_enabled := true
var music_volume := 0.75
var sfx_volume := 0.9
var _music_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer

func _ready() -> void:
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MusicPlayer"
	add_child(_music_player)
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "SfxPlayer"
	add_child(_sfx_player)
	_apply_settings()

func configure(enabled_music: bool, enabled_sfx: bool, volume_music: float, volume_sfx: float) -> void:
	music_enabled = enabled_music
	sfx_enabled = enabled_sfx
	music_volume = clampf(volume_music, 0.0, 1.0)
	sfx_volume = clampf(volume_sfx, 0.0, 1.0)
	_apply_settings()

func play_sfx(stream: AudioStream) -> void:
	if not sfx_enabled or stream == null:
		return
	_sfx_player.stream = stream
	_sfx_player.volume_db = linear_to_db(maxf(sfx_volume, 0.001))
	_sfx_player.play()

func set_music(stream: AudioStream) -> void:
	_music_player.stop()
	_music_player.stream = stream
	_apply_settings()
	if music_enabled and stream != null:
		_music_player.play()

func _apply_settings() -> void:
	if not is_instance_valid(_music_player) or not is_instance_valid(_sfx_player):
		return
	_music_player.volume_db = linear_to_db(maxf(music_volume, 0.001))
	_music_player.stream_paused = not music_enabled
	_sfx_player.volume_db = linear_to_db(maxf(sfx_volume, 0.001))
