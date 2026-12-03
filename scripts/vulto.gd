class_name VultoEnemy
extends BaseEnemy

## Curupira / Vulto 3D Animado:
## - Humanoide sombrio encapuzado de galhos secos e sombras retorcidas sem rosto.
## - Desliza rapidamente entre as árvores fora da trilha com braços balançando ao vento.
## - A menos de 15m ativa a Aura de Confusão (inverte W/S e A/D por 8s).
## - Aceita "Cachaça" via [E], remove a confusão e aponta a próxima página do diário.

@export var aura_radius: float = 15.0
@export var confusion_duration: float = 8.0
@export var aura_cooldown: float = 15.0
@export var offer_range: float = 11.5
@export var glide_speed: float = 2.8

@onready var model_root: Node3D = $ModelRoot
@onready var torso_pivot: Node3D = $ModelRoot/TorsoPivot
@onready var head_pivot: Node3D = $ModelRoot/TorsoPivot/HeadPivot
@onready var left_arm_pivot: Node3D = $ModelRoot/TorsoPivot/LeftArmPivot
@onready var right_arm_pivot: Node3D = $ModelRoot/TorsoPivot/RightArmPivot
@onready var left_leg_pivot: Node3D = $ModelRoot/LeftLegPivot
@onready var right_leg_pivot: Node3D = $ModelRoot/RightLegPivot

var _origin_position: Vector3 = Vector3.ZERO
var _pacified: bool = false
var _cooldown_timer: float = 0.0
var _attack_cooldown: float = 0.0
var _attack_timer: float = 0.0
var _is_attacking: bool = false
var _stalk_time: float = 0.0
var _glide_target: Vector3 = Vector3.ZERO
var _glide_switch_timer: float = 0.0

var _audio_player: AudioStreamPlayer3D
var _rustle_stream: AudioStreamWAV


func _ready() -> void:
	enemy_name = "Vulto da Mata"
	visual_height_meters = 2.15
	super._ready()
	_origin_position = global_position
	_glide_target = _origin_position

	_rustle_stream = _create_forest_whirl_sound()
	_audio_player = AudioStreamPlayer3D.new()
	_audio_player.name = "AuraAudio"
	_audio_player.stream = _rustle_stream
	_audio_player.max_distance = 24.0
	_audio_player.volume_db = -4.0
	add_child(_audio_player)


func _process(delta: float) -> void:
	_stalk_time += delta
	_update_procedural_animation(delta)


func _physics_process(delta: float) -> void:
	if _cooldown_timer > 0.0:
		_cooldown_timer = maxf(0.0, _cooldown_timer - delta)
	if _attack_cooldown > 0.0:
		_attack_cooldown = maxf(0.0, _attack_cooldown - delta)

	var p: Player = get_player()

	if _is_attacking:
		velocity = Vector3.ZERO
		if p != null:
			_rotate_y_towards(p.global_position, 16.0, delta)
		_attack_timer -= delta
		if _attack_timer <= 0.0:
			_is_attacking = false
			global_position = _origin_position
		return

	# Movimento rápido deslizando entre as árvores ao redor do esconderijo.
	_glide_switch_timer -= delta
	if _glide_switch_timer <= 0.0:
		_glide_switch_timer = randf_range(2.2, 4.2)
		_glide_target = _origin_position + Vector3(
			randf_range(-3.6, 3.6),
			0.0,
			randf_range(-3.6, 3.6)
		)

	var current_speed: float = 1.0 if _pacified else glide_speed
	move_towards_xz(_glide_target, current_speed, delta)
	apply_gravity(delta)
	move_and_slide()

	if p != null and get_distance_to_player() < 26.0:
		_rotate_y_towards(p.global_position, 4.2, delta)

	if _pacified or p == null or p.is_dead() or is_player_in_safe_zone():
		return

	var dist: float = get_distance_to_player()
	if dist < 2.0 and _attack_cooldown <= 0.0:
		_is_attacking = true
		_attack_timer = 1.2
		_attack_cooldown = 10.0
		snap_in_front_of_player(p, 1.2)
		p.apply_enemy_hit(25.0, 15.0, 0.14)
		p.say_thought("O Vulto me arranhou! Preciso da cachaça!", 4.0)
		return

	if dist < aura_radius and _cooldown_timer <= 0.0:
		_cooldown_timer = aura_cooldown
		p.apply_confusion(confusion_duration)
		p.modify_sanity(-7.0)
		p.say_thought(
			"Minha cabeça tá rodando... os passos inverteram! O Curupira tá aqui na mata!",
			5.0
		)
		if _audio_player != null:
			_audio_player.pitch_scale = randf_range(0.9, 1.08)
			_audio_player.play()


func _rotate_y_towards(target_pos: Vector3, speed: float, delta: float) -> void:
	var dx: float = target_pos.x - global_position.x
	var dz: float = target_pos.z - global_position.z
	if (dx * dx + dz * dz) < 0.001:
		return
	var target_yaw: float = atan2(-dx, -dz)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * speed, 0.0, 1.0))


func _update_procedural_animation(delta: float) -> void:
	if model_root == null or torso_pivot == null:
		return

	var smooth: float = clampf(delta * 8.0, 0.0, 1.0)
	var move_speed: float = Vector2(velocity.x, velocity.z).length()

	# Postura curvada espreitando + braços balançando como galhos secos ao vento.
	var wind_a: float = sin(_stalk_time * 1.9)
	var wind_b: float = cos(_stalk_time * 2.5)
	var stride: float = sin(_stalk_time * 6.5) * clampf(move_speed / maxf(glide_speed, 0.1), 0.0, 1.0)

	torso_pivot.rotation.x = lerpf(
		torso_pivot.rotation.x,
		(-0.08 if _pacified else -0.22) + wind_a * 0.05,
		smooth
	)
	model_root.rotation.z = lerpf(model_root.rotation.z, wind_b * 0.06, smooth)

	if head_pivot != null:
		head_pivot.rotation.y = lerpf(head_pivot.rotation.y, sin(_stalk_time * 0.9) * 0.35, smooth)
		head_pivot.rotation.z = lerpf(head_pivot.rotation.z, cos(_stalk_time * 1.4) * 0.16, smooth)

	if _is_attacking:
		var claw_slash: float = sin(_stalk_time * 18.0)
		torso_pivot.rotation.x = lerpf(torso_pivot.rotation.x, -0.32, smooth)
		if left_arm_pivot != null:
			left_arm_pivot.rotation.x = lerpf(left_arm_pivot.rotation.x, -1.35 + claw_slash * 0.35, smooth)
			left_arm_pivot.rotation.z = lerpf(left_arm_pivot.rotation.z, -0.45, smooth)
		if right_arm_pivot != null:
			right_arm_pivot.rotation.x = lerpf(right_arm_pivot.rotation.x, -1.35 - claw_slash * 0.35, smooth)
			right_arm_pivot.rotation.z = lerpf(right_arm_pivot.rotation.z, 0.45, smooth)
		return

	if left_arm_pivot != null:
		left_arm_pivot.rotation.x = lerpf(left_arm_pivot.rotation.x, -0.25 + wind_a * 0.24 - stride * 0.28, smooth)
		left_arm_pivot.rotation.z = lerpf(left_arm_pivot.rotation.z, -0.14 + wind_b * 0.18, smooth)
	if right_arm_pivot != null:
		right_arm_pivot.rotation.x = lerpf(right_arm_pivot.rotation.x, -0.25 - wind_a * 0.24 + stride * 0.28, smooth)
		right_arm_pivot.rotation.z = lerpf(right_arm_pivot.rotation.z, 0.14 - wind_b * 0.18, smooth)

	if left_leg_pivot != null:
		left_leg_pivot.rotation.x = lerpf(left_leg_pivot.rotation.x, stride * 0.35, smooth)
	if right_leg_pivot != null:
		right_leg_pivot.rotation.x = lerpf(right_leg_pivot.rotation.x, -stride * 0.35, smooth)


func get_interaction_prompt() -> String:
	if _pacified:
		return "Vulto (pacificado)"
	var p: Player = get_player()
	if p != null and p.has_item("Cachaça"):
		return "Oferecer Garrafa de Cachaça ao Vulto"
	return "Vulto da Mata (precisa de Cachaça)"


func try_accept_offer(player_ref: Player) -> bool:
	if _pacified:
		return false
	if get_distance_to_player() > offer_range:
		return false
	if not player_ref.has_item("Cachaça"):
		return false

	player_ref.remove_item("Cachaça")
	player_ref.clear_confusion()
	player_ref.modify_sanity(10.0)
	_pacified = true

	var next_page: Node3D = _find_next_diary_page(player_ref)
	if next_page != null:
		var dir_text: String = _describe_direction(player_ref.global_position, next_page.global_position)
		var page_name: String = String(next_page.get("display_name"))
		_spawn_guidance_wisp(next_page.global_position)
		player_ref.say_thought(
			"O Vulto aceitou a cachaça! A confusão passou... Ele apontou para %s (%s)." % [
				dir_text,
				page_name,
			],
			6.5
		)
	else:
		player_ref.say_thought(
			"O Vulto aceitou a cachaça e baixou o capuz. Siga para a Capela Abandonada no fim da trilha.",
			5.8
		)

	return true


func _find_next_diary_page(player_ref: Player) -> Node3D:
	var pages: Array[Node] = get_tree().get_nodes_in_group("diary_page")
	var fallback: Node3D = null
	for page: Node in pages:
		if page is Node3D:
			var page_node := page as Node3D
			var page_id: String = String(page.get("item_id"))
			if fallback == null:
				fallback = page_node
			if not player_ref.has_item(page_id):
				return page_node
	return fallback


func _describe_direction(from_pos: Vector3, to_pos: Vector3) -> String:
	var diff := Vector2(to_pos.x - from_pos.x, to_pos.z - from_pos.z)
	if diff.length() < 2.0:
		return "bem perto de você"

	var vertical: String = ""
	var horizontal: String = ""
	if diff.y < -3.0:
		vertical = "o Norte"
	elif diff.y > 3.0:
		vertical = "o Sul"

	if diff.x > 3.0:
		horizontal = "o Leste"
	elif diff.x < -3.0:
		horizontal = "o Oeste"

	if not vertical.is_empty() and not horizontal.is_empty():
		return "%s-%s" % [vertical, horizontal.replace("o ", "")]
	return vertical if not vertical.is_empty() else horizontal


func _spawn_guidance_wisp(target_pos: Vector3) -> void:
	var wisp := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.16
	sphere.height = 0.32
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.55, 1.0, 0.78, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.42, 1.0, 0.72, 1.0)
	mat.emission_energy_multiplier = 3.2
	sphere.material = mat
	wisp.mesh = sphere

	var light := OmniLight3D.new()
	light.light_color = Color(0.45, 1.0, 0.75, 1.0)
	light.light_energy = 2.0
	light.omni_range = 7.0
	wisp.add_child(light)

	get_tree().current_scene.add_child(wisp)
	wisp.global_position = global_position + Vector3(0.0, 1.6, 0.0)

	var dir: Vector3 = (target_pos - wisp.global_position).normalized()
	var destination: Vector3 = wisp.global_position + dir * minf(16.0, wisp.global_position.distance_to(target_pos))
	destination.y = 1.6

	var tween: Tween = wisp.create_tween()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(wisp, "global_position", destination, 4.2)
	tween.tween_property(wisp, "scale", Vector3.ONE * 0.01, 0.8)
	tween.tween_callback(wisp.queue_free)


func _create_forest_whirl_sound() -> AudioStreamWAV:
	var mix_rate: int = 22050
	var duration_sec: float = 1.1
	var sample_count: int = int(mix_rate * duration_sec)
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	var rng := RandomNumberGenerator.new()
	rng.seed = 4407
	var lp: float = 0.0

	for i: int in range(sample_count):
		var t: float = float(i) / float(mix_rate)
		var env: float = sin((t / duration_sec) * PI)
		var white: float = rng.randf_range(-1.0, 1.0)
		lp = lp * 0.86 + white * 0.14
		var drone: float = sin(TAU * (85.0 + sin(t * 7.0) * 18.0) * t) * 0.42
		var sample: float = clampf((drone + lp * 0.55) * env * 0.58, -1.0, 1.0)
		data.encode_s16(i * 2, int(sample * 32767.0))

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.data = data
	return wav
