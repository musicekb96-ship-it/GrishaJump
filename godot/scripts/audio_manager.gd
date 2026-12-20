extends Node
class_name GrishaAudioManager

var music_enabled := true
var sfx_enabled := true
var music_volume := 0.75
var sfx_volume := 0.9
var _music_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_index := 0
var _event_streams: Dictionary = {}
var _music_streams: Dictionary = {}

func _ready() -> void:
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MusicPlayer"
	add_child(_music_player)
	# Small voice pool lets coin and pickup sounds overlap instead of cutting
	# each other off when the player collects a chain rapidly.
	for index in range(4):
		var player := AudioStreamPlayer.new()
		player.name = "SfxPlayer_%d" % index
		add_child(player)
		_sfx_players.append(player)
	_build_event_sounds()
	_music_streams["menu"] = _make_music_loop("menu")
	_music_streams["run"] = _make_music_loop("run")
	set_music_theme("menu")
	_apply_settings()

func configure(enabled_music: bool, enabled_sfx: bool, volume_music: float, volume_sfx: float) -> void:
	music_enabled = enabled_music
	sfx_enabled = enabled_sfx
	music_volume = clampf(volume_music, 0.0, 1.0)
	sfx_volume = clampf(volume_sfx, 0.0, 1.0)
	_apply_settings()
	# If music was disabled when a theme was selected, start it when the user
	# enables music again; changing stream_paused alone cannot start a stopped player.
	if music_enabled and _music_player.stream != null and not _music_player.playing:
		_music_player.play()

func play_sfx(stream: AudioStream) -> void:
	if not sfx_enabled or stream == null:
		return
	var player := _sfx_players[_sfx_index]
	_sfx_index = (_sfx_index + 1) % _sfx_players.size()
	player.stream = stream
	player.volume_db = linear_to_db(maxf(sfx_volume, 0.001))
	player.play()

func set_music(stream: AudioStream) -> void:
	_music_player.stop()
	_music_player.stream = stream
	_apply_settings()
	if music_enabled and stream != null:
		_music_player.play()

func set_music_theme(theme: String) -> void:
	if _music_streams.has(theme):
		set_music(_music_streams[theme])

func _apply_settings() -> void:
	if not is_instance_valid(_music_player):
		return
	_music_player.volume_db = linear_to_db(maxf(music_volume, 0.001))
	_music_player.stream_paused = not music_enabled
	for player in _sfx_players:
		if is_instance_valid(player):
			player.volume_db = linear_to_db(maxf(sfx_volume, 0.001))

func play_event(event_name: String) -> void:
	if _event_streams.has(event_name):
		play_sfx(_event_streams[event_name])


func _make_music_loop(theme: String) -> AudioStreamWAV:
	# Original lightweight synth score generated once; no external audio assets required.
	const SAMPLE_RATE := 22050
	const DURATION := 8.0
	var sample_count := int(SAMPLE_RATE * DURATION)
	var samples := PackedByteArray()
	samples.resize(sample_count * 2)
	var menu_roots := [196.0, 174.61, 146.83, 164.81]
	var run_roots := [220.0, 261.63, 196.0, 293.66]
	var roots: Array = menu_roots if theme == "menu" else run_roots
	var melody_steps := [1.0, 1.25, 1.5, 2.0, 1.5, 1.25, 1.0, 1.5]
	for index in range(sample_count):
		var time := float(index) / float(SAMPLE_RATE)
		var bar := int(floor(time / 2.0)) % roots.size()
		var beat := fposmod(time, 2.0)
		var root: float = roots[bar]
		var bass := sin(TAU * root * 0.5 * time) * 0.075
		bass += sin(TAU * root * time) * 0.035
		var step := int(floor(beat / 0.25)) % melody_steps.size()
		var note_frequency := root * float(melody_steps[step]) * 2.0
		var note_phase := fposmod(beat, 0.25) / 0.25
		var note_envelope := pow(maxf(0.0, 1.0 - note_phase), 1.8)
		var lead := sin(TAU * note_frequency * time) * note_envelope * (0.055 if theme == "menu" else 0.085)
		var shimmer := sin(TAU * note_frequency * 2.01 * time) * note_envelope * 0.012
		var fade := minf(1.0, time * 8.0) * minf(1.0, (DURATION - time) * 8.0)
		var pcm := clampi(roundi((bass + lead + shimmer) * fade * 32767.0), -32768, 32767)
		samples[index * 2] = pcm & 0xff
		samples[index * 2 + 1] = (pcm >> 8) & 0xff
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = samples
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = sample_count
	return stream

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
