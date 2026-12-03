class_name MatintaEnemy
extends BaseEnemy

## Matinta Pereira 3D Animada:
## - Modelo procedural completo (manto de penas, capuz, bico, olhos brilhantes,
##   asas esfarrapadas, garras de ave e cajado com corvo e apanhador de sonhos).
## - Assobio Invertido: ALTO quando longe (>35m), BAIXO quando perto (<12m).
## - Perseguição veloz ao ser encarada/iluminada ou aproximada.
## - Pacificação ao receber "Fumo" (tecla E): recolhe asas, abaixa cabeça,
##   solta fumaça escura (GPUParticles3D) e desaparece na neblina.

enum State {
	IDLE,
	PATROL,
	CHASE,
	ATTACK_3D,
	FUMO_REACT,
	BANISHED,
}

@export_group("Movimento e Perseguição")
@export var patrol_speed: float = 2.15
@export var chase_speed: float = 6.0
@export var aggro_look_distance: float = 22.0
@export var aggro_flashlight_distance: float = 17.0
@export var aggro_proximity_distance: float = 8.5
@export var lose_aggro_distance: float = 30.0
@export var sanity_drain_rate: float = 15.0
@export var offer_range: float = 10.5
@export var banish_duration: float = 45.0
@export var turn_speed: float = 6.5

@export_group("Assobio Invertido")
@export var whistle_min_interval: float = 6.0
@export var whistle_max_interval: float = 12.0
@export var far_distance_m: float = 35.0
@export var near_distance_m: float = 12.0
@export var far_volume_db: float = 1.5
@export var near_volume_db: float = -22.0

@export var patrol_points: PackedVector3Array = PackedVector3Array([
	Vector3(-5.0, 0.0, -8.0),
	Vector3(5.5, 0.0, -14.0),
	Vector3(-4.0, 0.0, -26.0),
	Vector3(2.0, 0.0, -40.0),
	Vector3(-6.0, 0.0, -50.0),
	Vector3(6.0, 0.0, -28.0),
])

@onready var model_root: Node3D = $ModelRoot
@onready var torso_pivot: Node3D = $ModelRoot/TorsoPivot
@onready var head_pivot: Node3D = $ModelRoot/TorsoPivot/HeadPivot
@onready var left_wing_pivot: Node3D = $ModelRoot/TorsoPivot/LeftWingPivot
@onready var right_wing_pivot: Node3D = $ModelRoot/TorsoPivot/RightWingPivot
@onready var left_leg_pivot: Node3D = $ModelRoot/LeftLegPivot
@onready var right_leg_pivot: Node3D = $ModelRoot/RightLegPivot
@onready var staff_pivot: Node3D = $ModelRoot/TorsoPivot/RightWingPivot/StaffPivot
@onready var eye_left: MeshInstance3D = $ModelRoot/TorsoPivot/HeadPivot/EyeLeft
@onready var eye_right: MeshInstance3D = $ModelRoot/TorsoPivot/HeadPivot/EyeRight
@onready var eye_light: OmniLight3D = $ModelRoot/TorsoPivot/HeadPivot/EyeLight
@onready var smoke_particles: GPUParticles3D = $SmokeParticles

var _state: State = State.PATROL
var _patrol_index: int = 0
var _idle_pause_timer: float = 0.0
var _whistle_timer: float = 3.5
var _attack_cooldown: float = 0.0
var _attack_timer: float = 0.0
var _banish_timer: float = 0.0
var _anim_time: float = 0.0

var _torso_base_y: float = 0.82
var _eye_material: StandardMaterial3D
var _whistle_player: AudioStreamPlayer3D
var _whistle_stream: AudioStreamWAV
var _banish_tween: Tween


func _ready() -> void:
	enemy_name = "Matinta Pereira"
	visual_height_meters = 2.15
	super._ready()

	if torso_pivot != null:
		_torso_base_y = torso_pivot.position.y

	_setup_procedural_detail_textures()
	_setup_eye_material()

	_whistle_stream = _create_whistle_sound()
	_whistle_player = AudioStreamPlayer3D.new()
	_whistle_player.name = "WhistleAudio"
	_whistle_player.stream = _whistle_stream
	# Mantém espacialização 3D esquerda/direita, controlando o volume invertido manualmente.
	_whistle_player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	_whistle_player.max_distance = 0.0
	add_child(_whistle_player)

	_whistle_timer = randf_range(3.0, 6.0)


func _setup_eye_material() -> void:
	_eye_material = StandardMaterial3D.new()
	_eye_material.albedo_color = Color(1.0, 0.45, 0.14, 1.0)
	_eye_material.emission_enabled = true
	_eye_material.emission = Color(1.0, 0.28, 0.08, 1.0)
	_eye_material.emission_energy_multiplier = 3.5
	if eye_left != null:
		eye_left.material_override = _eye_material
	if eye_right != null:
		eye_right.material_override = _eye_material


func _setup_procedural_detail_textures() -> void:
	# Adiciona textura normal procedural sutil nas penas e no manto para relevo sob a lanterna.
	var noise := FastNoiseLite.new()
	noise.seed = 5531
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.09
	noise.fractal_octaves = 3

	var normal_tex := NoiseTexture2D.new()
	normal_tex.width = 128
	normal_tex.height = 128
	normal_tex.seamless = true
	normal_tex.as_normal_map = true
	normal_tex.bump_strength = 4.0
	normal_tex.noise = noise

	var cloak_nodes: Array[NodePath] = [
		NodePath("ModelRoot/TorsoPivot/LowerCloak"),
		NodePath("ModelRoot/TorsoPivot/SpineBody"),
		NodePath("ModelRoot/TorsoPivot/HunchBack"),
		NodePath("ModelRoot/TorsoPivot/HeadPivot/HoodCone"),
		NodePath("ModelRoot/TorsoPivot/HeadPivot/HoodBrim"),
		NodePath("ModelRoot/TorsoPivot/HeadPivot/FaceMesh"),
	]
	for np: NodePath in cloak_nodes:
		var mi := get_node_or_null(np) as MeshInstance3D
		if mi == null:
			continue
		var mat := mi.get_surface_override_material(0)
		if mat is StandardMaterial3D:
			var dup := mat.duplicate() as StandardMaterial3D
			dup.normal_enabled = true
			dup.normal_texture = normal_tex
			dup.normal_scale = 0.55
			mi.set_surface_override_material(0, dup)


func _process(delta: float) -> void:
	_anim_time += delta
	_update_procedural_animation(delta)


func _physics_process(delta: float) -> void:
	if _attack_cooldown > 0.0:
		_attack_cooldown = maxf(0.0, _attack_cooldown - delta)

	if _state == State.BANISHED:
		_banish_timer -= delta
		if _banish_timer <= 0.0:
			_respawn_in_fog()
		return

	if _state == State.ATTACK_3D:
		velocity = Vector3.ZERO
		var p_atk: Player = get_player()
		if p_atk != null:
			_rotate_y_towards(p_atk.global_position, 18.0, delta)
		_attack_timer -= delta
		if _attack_timer <= 0.0:
			_finish_3d_attack(p_atk)
		return

	if _state == State.FUMO_REACT:
		velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		apply_gravity(delta)
		move_and_slide()
		return

	_update_inverted_whistle(delta)

	var p: Player = get_player()
	if p == null or p.is_dead():
		return

	var dist: float = get_distance_to_player()
	var safe: bool = is_player_in_safe_zone()

	var looked_at: bool = not safe and is_player_looking_at_me(24.0, aggro_look_distance, true)
	var lit_close: bool = not safe and is_illuminated_by_flashlight(aggro_flashlight_distance)
	var too_close: bool = not safe and dist < aggro_proximity_distance

	if looked_at or lit_close:
		p.modify_sanity(-sanity_drain_rate * delta)

	if looked_at or lit_close or too_close:
		if _state != State.CHASE:
			_state = State.CHASE
			_play_whistle_now(dist)
			p.say_thought("A Matinta me viu! Corre... ou aperta [E] com o Fumo!", 4.5)

	match _state:
		State.IDLE:
			_process_idle(delta)
		State.PATROL:
			_process_patrol(delta)
		State.CHASE:
			if safe or dist > lose_aggro_distance:
				_state = State.PATROL
			else:
				_process_chase(delta, p, dist)

	apply_gravity(delta)
	move_and_slide()


func _process_idle(delta: float) -> void:
	velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 8.0, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 8.0, 0.0, 1.0))
	_idle_pause_timer -= delta
	if _idle_pause_timer <= 0.0:
		_state = State.PATROL


func _process_patrol(delta: float) -> void:
	if patrol_points.is_empty():
		_state = State.IDLE
		_idle_pause_timer = 3.0
		return

	var target: Vector3 = patrol_points[_patrol_index]
	var flat_dist: float = Vector2(target.x - global_position.x, target.z - global_position.z).length()
	if flat_dist < 1.8:
		_patrol_index = (_patrol_index + 1) % patrol_points.size()
		_state = State.IDLE
		_idle_pause_timer = randf_range(2.2, 4.2)
		return

	move_towards_xz(target, patrol_speed, delta)
	_rotate_y_towards(target, turn_speed * 0.65, delta)


func _process_chase(delta: float, p: Player, dist: float) -> void:
	move_towards_xz(p.global_position, chase_speed, delta)
	_rotate_y_towards(p.global_position, turn_speed * 1.45, delta)

	if dist < 2.0 and _attack_cooldown <= 0.0:
		_start_3d_attack(p)


func _start_3d_attack(p: Player) -> void:
	_state = State.ATTACK_3D
	_attack_timer = 1.2
	_attack_cooldown = 7.5
	velocity = Vector3.ZERO

	# Avança o modelo 3D real da Matinta para 1.2m à frente da câmera encarando o Caio.
	snap_in_front_of_player(p, 1.2)
	p.apply_enemy_hit(35.0, 20.0, 0.16)
	p.say_thought("Argh! A Matinta me atacou!", 3.5)
	_play_whistle_now(1.2)


func _finish_3d_attack(p: Player) -> void:
	# Reposiciona a Matinta para longe na neblina após 1.2s para não atravessar a câmera.
	if p != null:
		var retreat_dir := Vector3(randf_range(-1.0, 1.0), 0.0, -1.0).normalized()
		global_position = Vector3(
			clampf(p.global_position.x + retreat_dir.x * 24.0, -54.0, 54.0),
			0.0,
			clampf(p.global_position.z - 24.0, -68.0, -8.0)
		)
	_state = State.PATROL


func _rotate_y_towards(target_pos: Vector3, speed: float, delta: float) -> void:
	var dir_x: float = target_pos.x - global_position.x
	var dir_z: float = target_pos.z - global_position.z
	if (dir_x * dir_x + dir_z * dir_z) < 0.001:
		return
	# Como o modelo 3D aponta para -Z local, atan2(-dir_x, -dir_z) alinha -Z ao alvo sem tombar.
	var target_yaw: float = atan2(-dir_x, -dir_z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * speed, 0.0, 1.0))


func _update_procedural_animation(delta: float) -> void:
	if model_root == null or torso_pivot == null:
		return

	var smooth: float = clampf(delta * 9.0, 0.0, 1.0)

	var target_root_roll: float = 0.0
	var target_torso_y: float = _torso_base_y
	var target_torso_pitch: float = 0.0
	var target_head_yaw: float = 0.0
	var target_head_pitch: float = 0.0
	var target_left_wing_z: float = 0.0
	var target_right_wing_z: float = 0.0
	var target_left_wing_x: float = 0.0
	var target_right_wing_x: float = 0.0
	var target_left_leg_x: float = 0.0
	var target_right_leg_x: float = 0.0
	var target_staff_x: float = 0.0
	var target_staff_y_pos: float = -0.45
	var target_eye_energy: float = 3.5
	var target_eye_light_energy: float = 0.42
	var target_eye_color: Color = Color(1.0, 0.30, 0.08, 1.0)

	match _state:
		State.IDLE:
			# Respiração pesada lenta + cabeça espreitando de um lado para o outro.
			var breath: float = sin(_anim_time * 1.8)
			target_torso_y = _torso_base_y + breath * 0.045
			target_torso_pitch = -0.06 + breath * 0.045
			target_head_yaw = sin(_anim_time * 0.72) * 0.55
			target_head_pitch = -0.05 + sin(_anim_time * 1.4) * 0.06
			target_left_wing_z = -0.08 + breath * 0.06
			target_right_wing_z = 0.08 - breath * 0.06
			target_staff_x = sin(_anim_time * 1.2) * 0.04

		State.PATROL:
			# Passo manco e sinistro alternando pernas e batendo o cajado ritmadamente.
			var stride: float = _anim_time * 4.4
			var limp_wave: float = sin(stride)
			var limp_asym: float = sin(stride + 0.55)
			target_left_leg_x = limp_wave * 0.42
			target_right_leg_x = -limp_asym * 0.28
			target_root_roll = sin(stride) * 0.085 - 0.04
			target_torso_y = _torso_base_y + absf(sin(stride)) * 0.065 - 0.02
			target_torso_pitch = -0.14 + sin(stride * 2.0) * 0.05
			target_head_yaw = sin(_anim_time * 1.3) * 0.24
			target_head_pitch = -0.06
			target_left_wing_z = -0.12 + sin(stride) * 0.14
			target_right_wing_z = 0.10 - sin(stride) * 0.10
			target_left_wing_x = -limp_wave * 0.16
			target_right_wing_x = limp_wave * 0.22
			# Cajado levanta e bate no chão a cada passo da perna direita.
			var tap: float = maxf(0.0, sin(stride))
			target_staff_x = -0.12 + tap * 0.28
			target_staff_y_pos = -0.45 + tap * 0.14

		State.CHASE:
			# Corpo inclinado agressivamente para frente, asas batendo rápido como pássaro gigante.
			var flap: float = sin(_anim_time * 12.5)
			var run_cycle: float = sin(_anim_time * 10.5)
			target_torso_pitch = -0.34 + flap * 0.07
			target_torso_y = _torso_base_y + 0.08 + flap * 0.06
			target_root_roll = run_cycle * 0.06
			target_head_pitch = 0.22
			target_head_yaw = sin(_anim_time * 7.0) * 0.08
			# Asas abertas e batendo com força.
			target_left_wing_z = -0.92 + flap * 0.52
			target_right_wing_z = 0.92 - flap * 0.52
			target_left_wing_x = -0.25 + flap * 0.18
			target_right_wing_x = -0.25 + flap * 0.18
			target_left_leg_x = run_cycle * 0.62
			target_right_leg_x = -run_cycle * 0.62
			target_staff_x = -0.45 + flap * 0.22
			# Olhos queimando em vermelho intenso.
			target_eye_energy = 8.5 + sin(_anim_time * 18.0) * 1.5
			target_eye_light_energy = 1.45
			target_eye_color = Color(1.0, 0.06, 0.03, 1.0)

		State.ATTACK_3D:
			# Ataque 3D presencial a 1.2m da câmera: asas escancaradas e olhos em fúria.
			var lunge_flap: float = sin(_anim_time * 19.0)
			target_torso_pitch = -0.38 + lunge_flap * 0.08
			target_torso_y = _torso_base_y + 0.14 + lunge_flap * 0.07
			target_root_roll = sin(_anim_time * 22.0) * 0.09
			target_head_pitch = 0.24
			target_head_yaw = sin(_anim_time * 16.0) * 0.14
			target_left_wing_z = -1.25 + lunge_flap * 0.42
			target_right_wing_z = 1.25 - lunge_flap * 0.42
			target_left_wing_x = -0.45
			target_right_wing_x = -0.45
			target_staff_x = -0.78
			target_eye_energy = 11.5
			target_eye_light_energy = 2.6
			target_eye_color = Color(1.0, 0.04, 0.02, 1.0)

		State.FUMO_REACT:
			# Abaixa a cabeça e recolhe as asas fechadas junto ao corpo.
			target_torso_pitch = -0.28
			target_torso_y = _torso_base_y - 0.10
			target_head_pitch = -0.52
			target_head_yaw = 0.0
			target_left_wing_z = 0.34
			target_right_wing_z = -0.34
			target_left_wing_x = -0.18
			target_right_wing_x = -0.18
			target_eye_energy = 0.4
			target_eye_light_energy = 0.05
			target_eye_color = Color(0.45, 0.25, 0.15, 1.0)

		State.BANISHED:
			return

	model_root.rotation.z = lerpf(model_root.rotation.z, target_root_roll, smooth)
	torso_pivot.position.y = lerpf(torso_pivot.position.y, target_torso_y, smooth)
	torso_pivot.rotation.x = lerpf(torso_pivot.rotation.x, target_torso_pitch, smooth)

	if head_pivot != null:
		head_pivot.rotation.y = lerpf(head_pivot.rotation.y, target_head_yaw, smooth)
		head_pivot.rotation.x = lerpf(head_pivot.rotation.x, target_head_pitch, smooth)

	if left_wing_pivot != null:
		left_wing_pivot.rotation.z = lerpf(left_wing_pivot.rotation.z, target_left_wing_z, smooth)
		left_wing_pivot.rotation.x = lerpf(left_wing_pivot.rotation.x, target_left_wing_x, smooth)

	if right_wing_pivot != null:
		right_wing_pivot.rotation.z = lerpf(right_wing_pivot.rotation.z, target_right_wing_z, smooth)
		right_wing_pivot.rotation.x = lerpf(right_wing_pivot.rotation.x, target_right_wing_x, smooth)

	if left_leg_pivot != null:
		left_leg_pivot.rotation.x = lerpf(left_leg_pivot.rotation.x, target_left_leg_x, smooth)
	if right_leg_pivot != null:
		right_leg_pivot.rotation.x = lerpf(right_leg_pivot.rotation.x, target_right_leg_x, smooth)

	if staff_pivot != null:
		staff_pivot.rotation.x = lerpf(staff_pivot.rotation.x, target_staff_x, smooth)
		staff_pivot.position.y = lerpf(staff_pivot.position.y, target_staff_y_pos, smooth)

	if _eye_material != null:
		_eye_material.emission = _eye_material.emission.lerp(target_eye_color, smooth)
		_eye_material.emission_energy_multiplier = lerpf(
			_eye_material.emission_energy_multiplier,
			target_eye_energy,
			smooth
		)

	if eye_light != null:
		eye_light.light_color = eye_light.light_color.lerp(target_eye_color, smooth)
		eye_light.light_energy = lerpf(eye_light.light_energy, target_eye_light_energy, smooth)


func _update_inverted_whistle(delta: float) -> void:
	var dist: float = get_distance_to_player()
	var target_db: float = _compute_inverted_volume_db(dist)

	if _whistle_player.playing:
		_whistle_player.volume_db = target_db

	_whistle_timer -= delta
	if _whistle_timer <= 0.0:
		_play_whistle_now(dist)
		_whistle_timer = randf_range(whistle_min_interval, whistle_max_interval)


func _compute_inverted_volume_db(dist: float) -> float:
	if dist >= far_distance_m:
		return far_volume_db
	if dist <= near_distance_m:
		return near_volume_db
	var t: float = (dist - near_distance_m) / maxf(0.01, far_distance_m - near_distance_m)
	return lerpf(near_volume_db, far_volume_db, t)


func _play_whistle_now(dist: float) -> void:
	if _whistle_player == null or _whistle_stream == null:
		return
	_whistle_player.volume_db = _compute_inverted_volume_db(dist)
	_whistle_player.pitch_scale = randf_range(0.95, 1.06)
	_whistle_player.play()


func get_interaction_prompt() -> String:
	var p: Player = get_player()
	if p != null and p.has_item("Fumo"):
		return "Oferecer Maço de Fumo à Matinta"
	return "Matinta Pereira (precisa de Fumo)"


func try_accept_offer(player_ref: Player) -> bool:
	if _state == State.BANISHED or _state == State.FUMO_REACT:
		return false
	if get_distance_to_player() > offer_range:
		return false
	if not player_ref.has_item("Fumo"):
		return false

	player_ref.remove_item("Fumo")
	player_ref.modify_sanity(12.0)
	player_ref.say_thought("Toma o fumo, Matinta... me deixa seguir em paz!", 5.0)

	_banish_into_smoke()
	return true


func _banish_into_smoke() -> void:
	_state = State.FUMO_REACT
	velocity = Vector3.ZERO
	collision_layer = 0
	collision_mask = 0
	remove_from_group("interactable")

	if smoke_particles != null:
		smoke_particles.restart()
		smoke_particles.emitting = true

	if _banish_tween != null and _banish_tween.is_running():
		_banish_tween.kill()

	_banish_tween = create_tween()
	_banish_tween.tween_interval(0.55)
	_banish_tween.set_parallel(true)
	_banish_tween.set_trans(Tween.TRANS_SINE)
	_banish_tween.set_ease(Tween.EASE_IN)
	_banish_tween.tween_property(model_root, "scale", Vector3(0.01, 0.01, 0.01), 1.15)
	_banish_tween.tween_property(model_root, "position:y", -0.65, 1.15)
	_banish_tween.set_parallel(false)
	_banish_tween.tween_callback(_finish_banish)


func _finish_banish() -> void:
	_state = State.BANISHED
	_banish_timer = banish_duration
	visible = false


func _respawn_in_fog() -> void:
	global_position = Vector3(-16.0, 0.0, -54.0)
	model_root.scale = Vector3.ONE
	model_root.position = Vector3.ZERO
	visible = true
	collision_layer = 1
	collision_mask = 1
	add_to_group("interactable")
	_state = State.PATROL
	_whistle_timer = randf_range(4.0, 8.0)


func _create_whistle_sound() -> AudioStreamWAV:
	var mix_rate: int = 22050
	var duration_sec: float = 1.45
	var sample_count: int = int(mix_rate * duration_sec)
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	var rng := RandomNumberGenerator.new()
	rng.seed = 3301
	var phase: float = 0.0

	for i: int in range(sample_count):
		var t: float = float(i) / float(mix_rate)
		var u: float = t / duration_sec

		var freq: float = 1750.0
		if u < 0.18:
			freq = lerpf(1650.0, 2420.0, u / 0.18)
		elif u < 0.65:
			freq = lerpf(2420.0, 1880.0, (u - 0.18) / 0.47)
		else:
			freq = lerpf(1880.0, 1520.0, (u - 0.65) / 0.35)

		freq += sin(TAU * 6.2 * t) * 42.0
		phase += TAU * freq / float(mix_rate)

		var attack: float = clampf(u / 0.08, 0.0, 1.0)
		var release: float = clampf((1.0 - u) / 0.22, 0.0, 1.0)
		var env: float = attack * release

		var breath: float = rng.randf_range(-1.0, 1.0) * 0.06
		var tone: float = sin(phase) * 0.72 + sin(phase * 2.0) * 0.12 + breath
		var sample: float = clampf(tone * env * 0.52, -1.0, 1.0)
		data.encode_s16(i * 2, int(sample * 32767.0))

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.data = data
	return wav
