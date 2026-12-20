extends Node
class_name GrishaAudioManager

var music_enabled := true
var sfx_enabled := true
var music_volume := 0.75
var sfx_volume := 0.9
var _music_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer
var _event_streams: Dictionary = {}

func _ready() -> void:
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MusicPlayer"
	add_child(_music_player)
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "SfxPlayer"
	add_child(_sfx_player)
	_build_event_sounds()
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

func play_event(event_name: String) -> void:
	if _event_streams.has(event_name):
		play_sfx(_event_streams[event_name])

func _build_event_sounds() -> void:
	_event_streams["jump"] = _make_tone(420.0, 0.13, 610.0)
	_event_streams["land"] = _make_tone(115.0, 0.10, 72.0)
	_event_streams["coin"] = _make_tone(880.0, 0.11, 1320.0)
	_event_streams["powerup"] = _make_tone(520.0, 0.30, 1040.0)
	_event_streams["jetpack"] = _make_tone(180.0, 0.42, 320.0)
	_event_streams["death"] = _make_tone(240.0, 0.55, 55.0)
	_event_streams["purchase"] = _make_tone(660.0, 0.18, 990.0)

func _make_tone(start_frequency: float, duration: float, end_frequency: float) -> AudioStreamWAV:
	const SAMPLE_RATE := 22050
	var sample_count := int(SAMPLE_RATE * duration)
	var samples := PackedByteArray()
	samples.resize(sample_count * 2)
	for index in range(sample_count):
		var t := float(index) / float(maxi(sample_count - 1, 1))
		var frequency := lerpf(start_frequency, end_frequency, t)
		var envelope := minf(1.0, t * 18.0) * pow(1.0 - t, 1.5)
		var sample := sin(TAU * frequency * float(index) / float(SAMPLE_RATE)) * envelope * 0.34
		var pcm := clampi(roundi(sample * 32767.0), -32768, 32767)
		samples[index * 2] = pcm & 0xff
		samples[index * 2 + 1] = (pcm >> 8) & 0xff
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = samples
	return stream
