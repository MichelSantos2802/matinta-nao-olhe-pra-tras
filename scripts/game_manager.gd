class_name GameManager
extends Node

## Gerencia a progressão narrativa de "MATINTA: Não Olhe Pra Trás":
## - Fase 1: Encontrar as 3 páginas do diário da vó (0/3)
## - Fase 2: Ir até a Capela Abandonada no fim da trilha com a Chave Enferrujada
## - Cena Final (Plot Twist) no Altar da Capela.

signal objective_changed(text: String)

const CHAPEL_KEY_ID: String = "Chave_Capela"

var _diary_ids: PackedStringArray = PackedStringArray(["Diario_1", "Diario_2", "Diario_3"])

var _player: Player = null
var _hud: HUD = null
var _chapel_door: DoorInteractable = null
var _ending_matinta: Node3D = null
var _ending_red_light: OmniLight3D = null
var _enemies_root: Node3D = null

var _ending_started: bool = false
var _phase2_announced: bool = false

var _ending_audio: AudioStreamPlayer
var _grandma_echo_stream: AudioStreamWAV
var _close_whistle_stream: AudioStreamWAV


func _ready() -> void:
	add_to_group("game_manager")
	_grandma_echo_stream = _create_grandma_echo_sound()
	_close_whistle_stream = _create_close_ear_whistle_sound()

	_ending_audio = AudioStreamPlayer.new()
	_ending_audio.name = "EndingAudio"
	add_child(_ending_audio)


func setup(
	player_ref: Player,
	hud_ref: HUD,
	chapel_door_ref: DoorInteractable,
	ending_matinta_ref: Node3D,
	ending_light_ref: OmniLight3D,
	enemies_root_ref: Node3D
) -> void:
	_player = player_ref
	_hud = hud_ref
	_chapel_door = chapel_door_ref
	_ending_matinta = ending_matinta_ref
	_ending_red_light = ending_light_ref
	_enemies_root = enemies_root_ref

	if _ending_matinta != null:
		_ending_matinta.visible = false
		_ending_matinta.process_mode = Node.PROCESS_MODE_DISABLED

	if _ending_red_light != null:
		_ending_red_light.light_energy = 0.0

	if _player != null and not _player.inventory_changed.is_connected(_on_inventory_changed):
		_player.inventory_changed.connect(_on_inventory_changed)

	_refresh_objective()


func count_diary_pages(player_ref: Node) -> int:
	if player_ref == null or not player_ref.has_method("has_item"):
		return 0
	var count: int = 0
	for page_id: String in _diary_ids:
		if bool(player_ref.call("has_item", page_id)):
			count += 1
	return count


func can_open_chapel(player_ref: Node) -> bool:
	if player_ref == null or not player_ref.has_method("has_item"):
		return false
	return count_diary_pages(player_ref) >= 3 and bool(player_ref.call("has_item", CHAPEL_KEY_ID))


func _on_inventory_changed(_items: Array[String]) -> void:
	_refresh_objective()


func _refresh_objective() -> void:
	if _player == null:
		return

	var pages: int = count_diary_pages(_player)
	var has_key: bool = _player.has_item(CHAPEL_KEY_ID)

	if pages < 3:
		objective_changed.emit(
			"Explore a vila e encontre as 3 páginas do diário da vó (%d/3)" % pages
		)
	else:
		var text: String = "A vó fez um pacto... Vá até a Capela Abandonada no fim da trilha."
		if not has_key:
			text += " (Pegue a Chave Enferrujada na Casa com Marcas de Unha)"
		objective_changed.emit(text)

		if not _phase2_announced:
			_phase2_announced = true
			if _hud != null:
				_hud.show_thought(
					"Agora entendi tudo... A vó fez um pacto. Preciso ir até a Capela Abandonada no fim da trilha!",
					6.0
				)


func start_ending_sequence() -> void:
	if _ending_started or _player == null or _hud == null:
		return
	_ending_started = true

	# 1. Trava o controle do jogador e desativa outros inimigos durante o clímax.
	_player.set_controls_locked(true)
	if _enemies_root != null:
		_enemies_root.process_mode = Node.PROCESS_MODE_DISABLED

	# 2. Bate a porta da Capela com força atrás do Caio.
	if _chapel_door != null:
		_chapel_door.slam_shut()

	# 3. Aponta o olhar suavemente para o altar e apaga a lanterna.
	var altar_focus: Vector3 = (
		_ending_matinta.global_position + Vector3(0.0, 1.5, 0.0)
		if _ending_matinta != null
		else _player.global_position + Vector3(0.0, 0.0, -3.5)
	)
	_player.look_smoothly_at(altar_focus, 0.85)

	await get_tree().create_timer(0.55).timeout
	_player.force_turn_off_flashlight()

	# 4. Surge a silhueta 3D da Matinta diante do altar sob brilho vermelho fantasmagórico.
	if _ending_matinta != null:
		_ending_matinta.visible = true
		_ending_matinta.scale = Vector3(0.85, 0.85, 0.85)
		var emerge_tween: Tween = create_tween()
		emerge_tween.set_trans(Tween.TRANS_SINE)
		emerge_tween.set_ease(Tween.EASE_OUT)
		emerge_tween.tween_property(_ending_matinta, "scale", Vector3(1.12, 1.12, 1.12), 1.8)

	if _ending_red_light != null:
		var light_tween: Tween = create_tween()
		light_tween.tween_property(_ending_red_light, "light_energy", 2.8, 1.6)

	# 5. Ecoa a voz da avó revelando o Plot Twist.
	_ending_audio.stream = _grandma_echo_stream
	_ending_audio.volume_db = -3.0
	_ending_audio.play()

	_hud.show_thought(
		"\"Meu neto... você veio quebrar o pacto, mas a Matinta nunca morre, ela só troca de corpo...\"",
		4.6
	)

	await get_tree().create_timer(4.2).timeout

	# 6. Avanço súbito da Matinta seguido de corte instantâneo para preto absoluto.
	if _ending_matinta != null:
		var lunge_target: Vector3 = _player.global_position - (_player.global_basis.z * 0.9)
		lunge_target.y = _ending_matinta.global_position.y
		var lunge_tween: Tween = create_tween()
		lunge_tween.set_trans(Tween.TRANS_EXPO)
		lunge_tween.set_ease(Tween.EASE_IN)
		lunge_tween.tween_property(_ending_matinta, "global_position", lunge_target, 0.34)
		await lunge_tween.finished

	# 7. Tela corta subitamente para preto + assobio agudo bem próximo ao ouvido.
	_hud.trigger_ending_blackout()
	_ending_audio.stop()
	_ending_audio.stream = _close_whistle_stream
	_ending_audio.volume_db = 2.5
	_ending_audio.play()

	await get_tree().create_timer(1.85).timeout
	_hud.reveal_ending_title()


func _create_grandma_echo_sound() -> AudioStreamWAV:
	var mix_rate: int = 22050
	var duration_sec: float = 3.8
	var sample_count: int = int(mix_rate * duration_sec)
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	var rng := RandomNumberGenerator.new()
	rng.seed = 9401
	var lp: float = 0.0

	for i: int in range(sample_count):
		var t: float = float(i) / float(mix_rate)
		var env: float = sin((t / duration_sec) * PI)
		var white: float = rng.randf_range(-1.0, 1.0)
		lp = lp * 0.90 + white * 0.10
		var drone: float = (
			sin(TAU * 72.0 * t) * 0.38
			+ sin(TAU * 108.0 * t) * 0.22
			+ sin(TAU * (245.0 + sin(t * 4.5) * 18.0) * t) * 0.14 * maxf(0.0, sin(TAU * 1.4 * t))
		)
		var sample: float = clampf((drone + lp * 0.45) * env * 0.65, -1.0, 1.0)
		data.encode_s16(i * 2, int(sample * 32767.0))

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.data = data
	return wav


func _create_close_ear_whistle_sound() -> AudioStreamWAV:
	var mix_rate: int = 22050
	var duration_sec: float = 1.65
	var sample_count: int = int(mix_rate * duration_sec)
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	var phase: float = 0.0
	for i: int in range(sample_count):
		var t: float = float(i) / float(mix_rate)
		var u: float = t / duration_sec
		var freq: float = (
			lerpf(1950.0, 2950.0, u / 0.16) if u < 0.16
			else lerpf(2950.0, 1780.0, (u - 0.16) / 0.84)
		)
		freq += sin(TAU * 8.5 * t) * 55.0
		phase += TAU * freq / float(mix_rate)

		var attack: float = clampf(u / 0.04, 0.0, 1.0)
		var release: float = clampf((1.0 - u) / 0.2, 0.0, 1.0)
		var env: float = attack * release
		var tone: float = sin(phase) * 0.78 + sin(phase * 2.02) * 0.18
		var sample: float = clampf(tone * env * 0.85, -1.0, 1.0)
		data.encode_s16(i * 2, int(sample * 32767.0))

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.data = data
	return wav
