class_name AmbientRadio
extends StaticBody3D

## Rádio antigo chiando suavemente em estática AM dentro da Casa da Avó.

@export var radio_volume_db: float = -14.0
@export var max_hearing_distance: float = 11.0

var _audio_player: AudioStreamPlayer3D
var _is_on: bool = true


func _ready() -> void:
	add_to_group("interactable")

	_audio_player = AudioStreamPlayer3D.new()
	_audio_player.name = "StaticAudio"
	_audio_player.stream = _create_radio_static_loop()
	_audio_player.volume_db = radio_volume_db
	_audio_player.max_distance = max_hearing_distance
	_audio_player.autoplay = true
	add_child(_audio_player)
	_audio_player.play()


func get_interaction_prompt() -> String:
	return "Desligar rádio antigo" if _is_on else "Ligar rádio antigo"


func interact(player: Node) -> void:
	_is_on = not _is_on
	if _is_on:
		_audio_player.play()
		if player.has_method("say_thought"):
			player.call("say_thought", "Só chiado... nenhuma estação de São Miguel tá pegando.", 4.2)
	else:
		_audio_player.stop()
		if player.has_method("say_thought"):
			player.call("say_thought", "Melhor assim... esse chiado dá arrepio.", 3.5)


func _create_radio_static_loop() -> AudioStreamWAV:
	var mix_rate: int = 16000
	var duration_sec: float = 2.0
	var sample_count: int = int(mix_rate * duration_sec)
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	var rng := RandomNumberGenerator.new()
	rng.seed = 1994
	var lp: float = 0.0

	for i: int in range(sample_count):
		var t: float = float(i) / float(mix_rate)
		var white: float = rng.randf_range(-1.0, 1.0)
		lp = lp * 0.78 + white * 0.22
		var hum: float = sin(TAU * 60.0 * t) * 0.08 + sin(TAU * 120.0 * t) * 0.04
		var crackle: float = 0.45 if rng.randf() < 0.004 else 0.0
		var swell: float = 0.7 + 0.3 * sin(TAU * 0.5 * t)
		var sample: float = clampf((lp * 0.42 + hum + crackle * white) * swell, -1.0, 1.0)
		data.encode_s16(i * 2, int(sample * 32767.0))

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = sample_count
	wav.data = data
	return wav
