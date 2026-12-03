class_name DoorInteractable
extends StaticBody3D

## Porta interativa com rotação suave em torno da dobradiça (origem local do nó)
## e som procedural de rangido ou maçaneta trancada.

@export var is_locked: bool = false
@export var requires_chapel_unlock: bool = false
@export var starts_open: bool = false
@export var initial_angle_deg: float = 0.0
@export var open_angle_deg: float = 88.0
@export var open_duration: float = 0.65
@export var door_label: String = "Porta"
@export_multiline var locked_thought: String = "Trancada por dentro... Ninguém responde."
@export_multiline var first_open_thought: String = ""

var _closed_y: float = 0.0
var _is_open: bool = false
var _first_open_triggered: bool = false
var _tween: Tween
var _audio_player: AudioStreamPlayer3D
var _creak_stream: AudioStreamWAV
var _locked_stream: AudioStreamWAV
var _slam_stream: AudioStreamWAV


func _ready() -> void:
	add_to_group("interactable")
	_closed_y = rotation.y

	if starts_open:
		_is_open = true
		rotation.y = _closed_y + deg_to_rad(open_angle_deg)
	elif not is_zero_approx(initial_angle_deg):
		_is_open = false
		rotation.y = _closed_y + deg_to_rad(initial_angle_deg)

	_creak_stream = _create_creak_sound()
	_locked_stream = _create_locked_sound()
	_slam_stream = _create_slam_sound()

	_audio_player = AudioStreamPlayer3D.new()
	_audio_player.name = "DoorAudio"
	_audio_player.max_distance = 18.0
	_audio_player.volume_db = -3.0
	add_child(_audio_player)


func get_interaction_prompt() -> String:
	if is_locked:
		return "Abrir %s" % door_label
	return ("Fechar %s" if _is_open else "Abrir %s") % door_label


func interact(player: Node) -> void:
	if requires_chapel_unlock:
		var gm: Node = get_tree().get_first_node_in_group("game_manager")
		var unlocked: bool = gm != null and gm.has_method("can_open_chapel") and bool(gm.call("can_open_chapel", player))
		if not unlocked:
			_play_sound(_locked_stream, randf_range(0.92, 1.02))
			if player.has_method("say_thought"):
				player.call(
					"say_thought",
					"Trancada. Preciso descobrir o que aconteceu com a vó antes de entrar.",
					5.0
				)
			return
		requires_chapel_unlock = false
		is_locked = false
		if player.has_method("say_thought"):
			player.call("say_thought", "A chave enferrujada girou... A porta da Capela cedeu.", 4.5)

	if is_locked:
		_play_sound(_locked_stream, randf_range(0.95, 1.05))
		if player.has_method("say_thought"):
			player.call("say_thought", locked_thought, 4.2)
		return

	_is_open = not _is_open
	var target_y: float = _closed_y + (deg_to_rad(open_angle_deg) if _is_open else 0.0)

	if _tween != null and _tween.is_running():
		_tween.kill()

	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_SINE)
	_tween.set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(self, "rotation:y", target_y, open_duration)

	_play_sound(_creak_stream, randf_range(0.92, 1.08))

	if _is_open and not _first_open_triggered and not first_open_thought.is_empty():
		_first_open_triggered = true
		if player.has_method("say_thought"):
			player.call("say_thought", first_open_thought, 5.2)


func slam_shut() -> void:
	_is_open = false
	is_locked = true
	if _tween != null and _tween.is_running():
		_tween.kill()
	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_EXPO)
	_tween.set_ease(Tween.EASE_IN)
	_tween.tween_property(self, "rotation:y", _closed_y, 0.14)
	_tween.tween_callback(func() -> void:
		if _audio_player != null:
			_audio_player.volume_db = 3.0
			_play_sound(_slam_stream, 0.92)
	)


func _create_slam_sound() -> AudioStreamWAV:
	var mix_rate: int = 22050
	var duration_sec: float = 0.42
	var sample_count: int = int(mix_rate * duration_sec)
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	var rng := RandomNumberGenerator.new()
	rng.seed = 6129

	for i: int in range(sample_count):
		var t: float = float(i) / float(mix_rate)
		var env: float = exp(-t * 11.0)
		var boom: float = sin(TAU * lerpf(92.0, 36.0, t / duration_sec) * t) * 0.72
		var crack: float = rng.randf_range(-1.0, 1.0) * 0.42 * exp(-t * 28.0)
		var sample: float = clampf((boom + crack) * env * 0.95, -1.0, 1.0)
		data.encode_s16(i * 2, int(sample * 32767.0))

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.data = data
	return wav


func _play_sound(stream: AudioStreamWAV, pitch: float) -> void:
	if _audio_player == null or stream == null:
		return
	_audio_player.stream = stream
	_audio_player.pitch_scale = pitch
	_audio_player.play()


func _create_creak_sound() -> AudioStreamWAV:
	var mix_rate: int = 22050
	var duration_sec: float = 0.52
	var sample_count: int = int(mix_rate * duration_sec)
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	var rng := RandomNumberGenerator.new()
	rng.seed = 6121
	var phase: float = 0.0

	for i: int in range(sample_count):
		var t: float = float(i) / float(mix_rate)
		var progress: float = t / duration_sec
		var env: float = sin(progress * PI) * (0.65 + 0.35 * sin(t * 28.0))
		var freq: float = lerpf(290.0, 520.0, progress) + sin(t * 22.0) * 35.0
		phase += TAU * freq / float(mix_rate)

		var wood_tone: float = (
			sin(phase) * 0.45
			+ sin(phase * 2.03) * 0.25
			+ sin(phase * 3.11) * 0.14
			+ rng.randf_range(-1.0, 1.0) * 0.12
		)
		var sample: float = clampf(wood_tone * env * 0.48, -1.0, 1.0)
		data.encode_s16(i * 2, int(sample * 32767.0))

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.data = data
	return wav


func _create_locked_sound() -> AudioStreamWAV:
	var mix_rate: int = 22050
	var duration_sec: float = 0.16
	var sample_count: int = int(mix_rate * duration_sec)
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	var rng := RandomNumberGenerator.new()
	rng.seed = 6122

	for i: int in range(sample_count):
		var t: float = float(i) / float(mix_rate)
		var env1: float = exp(-t * 42.0)
		var sample: float = (sin(TAU * 155.0 * t) * 0.65 + rng.randf_range(-1.0, 1.0) * 0.35) * env1 * 0.65

		if t > 0.065:
			var t2: float = t - 0.065
			var env2: float = exp(-t2 * 52.0)
			sample += (sin(TAU * 130.0 * t2) * 0.6 + rng.randf_range(-1.0, 1.0) * 0.4) * env2 * 0.55

		data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.data = data
	return wav
