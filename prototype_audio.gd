extends AudioStreamPlayer

var generator: AudioStreamGenerator
var playback: AudioStreamGeneratorPlayback
var phase: float = 0.0
var wind_memory: float = 0.0
var effect_kind: String = ""
var effect_time_left: float = 0.0
var master_level: float = 0.72


func _ready() -> void:
	generator = AudioStreamGenerator.new()
	generator.mix_rate = 22050.0
	generator.buffer_length = 0.35
	stream = generator
	volume_db = -8.0
	play()
	playback = get_stream_playback() as AudioStreamGeneratorPlayback


func _process(_delta: float) -> void:
	if playback == null:
		return
	var frames: int = mini(playback.get_frames_available(), 2048)
	for _index: int in range(frames):
		var sample: float = _next_sample()
		playback.push_frame(Vector2(sample, sample))


func trigger(kind: String) -> void:
	effect_kind = kind
	match kind:
		"glitch":
			effect_time_left = 0.34
		"impact":
			effect_time_left = 0.72
		"lighter":
			effect_time_left = 0.24
		"door":
			effect_time_left = 0.45
		_:
			effect_time_left = 0.18


func set_master_level(value: float) -> void:
	master_level = clampf(value, 0.0, 1.0)


func _next_sample() -> float:
	var mix_rate: float = maxf(generator.mix_rate, 1.0)
	phase = fmod(phase + 1.0 / mix_rate, 1000.0)
	var noise: float = randf_range(-1.0, 1.0)
	wind_memory = lerpf(wind_memory, noise, 0.018)
	var city_hum: float = sin(phase * TAU * 47.0) * 0.007
	var sample: float = wind_memory * 0.075 + city_hum

	if effect_time_left > 0.0:
		match effect_kind:
			"glitch":
				sample += randf_range(-0.55, 0.55) * (0.35 + sin(phase * 1900.0) * 0.25)
			"impact":
				sample += randf_range(-0.6, 0.6) * clampf(effect_time_left * 1.8, 0.0, 1.0)
			"lighter":
				sample += randf_range(-0.22, 0.22) + sin(phase * TAU * 1250.0) * 0.12
			"door":
				sample += sin(phase * TAU * 92.0) * clampf(effect_time_left * 0.35, 0.0, 0.18)
		effect_time_left = maxf(0.0, effect_time_left - 1.0 / mix_rate)

	return clampf(sample * master_level, -0.92, 0.92)
