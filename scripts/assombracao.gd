class_name AssombracaoEnemy
extends BaseEnemy

## A Visagem / Assombração 3D Espectral:
## - Fica 100% imóvel enquanto observada na câmera do Player com a lanterna acesa.
## - Se o Caio desviar o olhar >1.5s, apagar a lanterna ou piscar, teleporta
##   instantaneamente para metade da distância em direção ao jogador.
## - Ao alcançar (<2.0m), executa ataque 3D presencial a 1.2m da câmera (sem imagem 2D),
##   aplica -35 HP e -20 Sanidade com flash vermelho e shake, e reposiciona após 1.2s.

@export var activation_distance: float = 42.0
@export var look_cone_angle_deg: float = 36.0
@export var look_away_teleport_delay: float = 1.5
@export var attack_distance: float = 2.0
@export var attack_hp_damage: float = 35.0
@export var attack_sanity_damage: float = 20.0
@export var post_attack_cooldown: float = 12.0
@export var min_teleport_interval: float = 0.65

@onready var model_root: Node3D = $ModelRoot
@onready var head_shadow: Node3D = $ModelRoot/SpectralBody/HeadShadow
@onready var eye_red_light: OmniLight3D = $ModelRoot/SpectralBody/HeadShadow/EyeRedLight

var _look_away_timer: float = 0.0
var _teleport_cooldown: float = 0.0
var _attack_cooldown: float = 0.0
var _attack_timer: float = 0.0
var _is_attacking: bool = false
var _was_flashlight_on: bool = false
var _had_been_seen: bool = false
var _is_frozen: bool = false
var _float_time: float = 0.0
var _base_root_y: float = 0.28

var _teleport_audio: AudioStreamPlayer3D
var _teleport_stream: AudioStreamWAV


func _ready() -> void:
	enemy_name = "A Visagem"
	visual_height_meters = 2.15
	super._ready()
	remove_from_group("interactable")

	if model_root != null:
		_base_root_y = model_root.position.y

	_teleport_stream = _create_teleport_thud_sound()
	_teleport_audio = AudioStreamPlayer3D.new()
	_teleport_audio.name = "TeleportAudio"
	_teleport_audio.stream = _teleport_stream
	_teleport_audio.max_distance = 36.0
	_teleport_audio.volume_db = -1.0
	add_child(_teleport_audio)


func _on_player_ready(player_ref: Player) -> void:
	_was_flashlight_on = player_ref.is_flashlight_on()
	if not player_ref.blinked.is_connected(_on_player_blinked):
		player_ref.blinked.connect(_on_player_blinked)


func _process(delta: float) -> void:
	if _is_attacking:
		_float_time += delta
		if model_root != null:
			model_root.position.y = _base_root_y + 0.14 + sin(_float_time * 28.0) * 0.06
		if head_shadow != null:
			head_shadow.rotation.z = sin(_float_time * 24.0) * 0.14
		if eye_red_light != null:
			eye_red_light.light_energy = 2.8 + sin(_float_time * 30.0) * 0.6
		return

	if eye_red_light != null:
		eye_red_light.light_energy = lerpf(eye_red_light.light_energy, 0.65, clampf(delta * 6.0, 0.0, 1.0))

	if _is_frozen:
		return

	_float_time += delta
	if model_root != null:
		model_root.position.y = _base_root_y + sin(_float_time * 2.1) * 0.11
	if head_shadow != null:
		head_shadow.rotation.z = sin(_float_time * 1.4) * 0.05


func _physics_process(delta: float) -> void:
	velocity = Vector3.ZERO
	apply_gravity(delta)
	move_and_slide()

	if _teleport_cooldown > 0.0:
		_teleport_cooldown = maxf(0.0, _teleport_cooldown - delta)

	var p: Player = get_player()

	if _is_attacking:
		if p != null:
			_face_player_y(p)
		_attack_timer -= delta
		if _attack_timer <= 0.0:
			_finish_3d_attack(p)
		return

	if _attack_cooldown > 0.0:
		_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
		_is_frozen = false
		return

	if p == null or p.is_dead() or is_player_in_safe_zone():
		_look_away_timer = 0.0
		_is_frozen = false
		return

	var dist: float = get_distance_to_player()
	if dist > activation_distance:
		_look_away_timer = 0.0
		_is_frozen = false
		_was_flashlight_on = p.is_flashlight_on()
		return

	if dist < attack_distance:
		_start_3d_attack(p)
		return

	var flashlight_now: bool = p.is_flashlight_on()
	var in_camera_view: bool = is_player_looking_at_me(look_cone_angle_deg, activation_distance, true)
	var frozen_by_player: bool = in_camera_view and flashlight_now
	_is_frozen = frozen_by_player

	if in_camera_view:
		_had_been_seen = true

	var turned_flashlight_off: bool = _was_flashlight_on and not flashlight_now
	_was_flashlight_on = flashlight_now

	if frozen_by_player:
		_look_away_timer = 0.0
		return

	_face_player_y(p)

	if turned_flashlight_off and (_had_been_seen or dist < 24.0):
		_teleport_halfway_to_player(p)
		return

	if _had_been_seen or dist < 26.0:
		_look_away_timer += delta
		if _look_away_timer >= look_away_teleport_delay:
			_teleport_halfway_to_player(p)


func _face_player_y(p: Player) -> void:
	var dx: float = p.global_position.x - global_position.x
	var dz: float = p.global_position.z - global_position.z
	if (dx * dx + dz * dz) > 0.001:
		rotation.y = atan2(-dx, -dz)


func _on_player_blinked() -> void:
	if _attack_cooldown > 0.0 or _is_attacking:
		return
	var p: Player = get_player()
	if p == null or p.is_dead() or is_player_in_safe_zone():
		return
	var dist: float = get_distance_to_player()
	if dist <= activation_distance and dist >= attack_distance:
		_teleport_halfway_to_player(p)


func _teleport_halfway_to_player(p: Player) -> void:
	if _teleport_cooldown > 0.0 or _is_attacking:
		return

	_look_away_timer = 0.0
	_teleport_cooldown = min_teleport_interval

	var player_flat := Vector3(p.global_position.x, 0.0, p.global_position.z)
	var my_flat := Vector3(global_position.x, 0.0, global_position.z)
	var from_player: Vector3 = my_flat - player_flat
	var current_dist: float = from_player.length()
	if current_dist < 0.01:
		return

	var half_dist: float = current_dist * 0.5
	var dir: Vector3 = from_player / current_dist
	var new_pos: Vector3 = player_flat + dir * half_dist
	new_pos.y = 0.0

	global_position = new_pos
	_face_player_y(p)

	if _teleport_audio != null:
		_teleport_audio.pitch_scale = randf_range(0.85, 1.1)
		_teleport_audio.play()

	if half_dist < attack_distance:
		_start_3d_attack(p)


func _start_3d_attack(p: Player) -> void:
	_is_attacking = true
	_is_frozen = false
	_attack_timer = 1.2
	_attack_cooldown = post_attack_cooldown
	_look_away_timer = 0.0
	_had_been_seen = false

	# Mantém o modelo 3D real da Visagem a 1.2m diante da câmera com olhos vermelhos intensos.
	snap_in_front_of_player(p, 1.2)
	p.apply_enemy_hit(attack_hp_damage, attack_sanity_damage, 0.18)
	p.say_thought("NÃO DESVIA OS OLHOS DELA!", 4.0)


func _finish_3d_attack(p: Player) -> void:
	_is_attacking = false
	if p != null:
		var retreat_dir := Vector3(randf_range(-1.0, 1.0), 0.0, -1.0).normalized()
		global_position = Vector3(
			clampf(p.global_position.x + retreat_dir.x * 26.0, -52.0, 52.0),
			0.0,
			clampf(p.global_position.z - 26.0, -68.0, -12.0)
		)


func _create_teleport_thud_sound() -> AudioStreamWAV:
	var mix_rate: int = 22050
	var duration_sec: float = 0.28
	var sample_count: int = int(mix_rate * duration_sec)
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	var rng := RandomNumberGenerator.new()
	rng.seed = 9191

	for i: int in range(sample_count):
		var t: float = float(i) / float(mix_rate)
		var env: float = exp(-t * 16.0)
		var sub: float = sin(TAU * lerpf(110.0, 42.0, t / duration_sec) * t) * 0.72
		var hiss: float = rng.randf_range(-1.0, 1.0) * 0.28 * exp(-t * 24.0)
		var sample: float = clampf((sub + hiss) * env * 0.75, -1.0, 1.0)
		data.encode_s16(i * 2, int(sample * 32767.0))

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.data = data
	return wav
