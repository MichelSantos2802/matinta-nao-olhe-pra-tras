class_name Player
extends CharacterBody3D

## Controlador em primeira pessoa de Caio para "MATINTA: Não Olhe Pra Trás".
## Inclui movimento FPS, HP (Vida), Sanidade, Stamina, lanterna com sombras e neblina volumétrica,
## câmera shake limpo (sem distorção de textura), inventário, confusão e Game Over.

signal hp_changed(current: float, max_value: float)
signal stamina_changed(current: float, max_value: float)
signal battery_changed(current: float, max_value: float, is_on: bool)
signal sanity_changed(current: float, max_value: float)
signal interactable_hover_changed(is_hovering: bool, prompt_text: String)
signal thought_requested(text: String, duration: float)
signal blinked()
signal inventory_changed(items: Array[String])
signal confusion_changed(active: bool, remaining: float)
signal diary_opened(title: String, content: String)
signal diary_closed()
signal damage_flash_requested()
signal game_over_triggered(reason: String)

@export_group("Movimento")
@export var walk_speed: float = 3.2
@export var sprint_speed: float = 5.6
@export var acceleration: float = 10.0
@export var deceleration: float = 12.0
@export var gravity: float = 18.0
@export var mouse_sensitivity: float = 0.0022
@export var min_pitch_deg: float = -82.0
@export var max_pitch_deg: float = 82.0

@export_group("Headbob")
@export var bob_frequency: float = 2.3
@export var bob_amplitude: float = 0.042
@export var sprint_bob_multiplier: float = 1.4

@export_group("Stamina")
@export var max_stamina: float = 100.0
@export var stamina: float = 100.0
@export var stamina_drain_rate: float = 24.0
@export var stamina_regen_rate: float = 16.0
@export var stamina_regen_delay: float = 1.5
@export var exhaustion_recovery_threshold: float = 15.0

@export_group("Lanterna")
@export var start_with_flashlight_on: bool = false
@export var max_battery: float = 100.0
@export var battery: float = 100.0
@export var battery_drain_rate: float = 1.25
@export var low_battery_threshold: float = 25.0
@export var horror_flicker_distance: float = 14.0
@export var flashlight_base_energy: float = 5.2
@export var flashlight_spill_energy: float = 0.85
@export var flashlight_follow_speed: float = 6.2
@export var flashlight_sway_amount: float = 0.16

@export_group("Vida, Sanidade e Inventário")
@export_range(0.0, 100.0, 0.5) var hp: float = 100.0
@export var max_hp: float = 100.0
@export_range(0.0, 100.0, 0.5) var sanity: float = 100.0
@export var max_sanity: float = 100.0
@export var low_sanity_threshold: float = 50.0
@export var safe_zone_sanity_regen: float = 1.6
@export var inventory: Array[String] = []
@export var blink_cooldown: float = 0.45

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var interaction_ray: RayCast3D = $Head/Camera3D/InteractionRay
@onready var flashlight_pivot: Node3D = $Head/FlashlightPivot
@onready var flashlight: SpotLight3D = $Head/FlashlightPivot/Flashlight
@onready var flashlight_spill: SpotLight3D = get_node_or_null("Head/FlashlightPivot/Flashlight/FlashlightSpill") as SpotLight3D
@onready var flashlight_audio: AudioStreamPlayer = $FlashlightClickPlayer
@onready var flashlight_buzz_audio: AudioStreamPlayer = get_node_or_null("FlashlightBuzzPlayer") as AudioStreamPlayer
@onready var whisper_audio: AudioStreamPlayer = $WhisperAudioPlayer

var _flashlight_on: bool = false
var _stamina_regen_timer: float = 0.0
var _stamina_exhausted: bool = false
var _bob_time: float = 0.0
var _bob_offset: Vector3 = Vector3.ZERO
var _flicker_time: float = 0.0
var _flicker_noise: FastNoiseLite
var _enemy_scan_timer: float = 0.0
var _nearest_threat_dist: float = 999.0
var _buzz_cooldown: float = 0.0
var _blink_timer: float = 0.0
var _confusion_timer: float = 0.0
var _was_confused: bool = false
var _diary_open: bool = false
var _controls_locked: bool = false
var _is_dead: bool = false
var _shake_timer: float = 0.0
var _shake_duration: float = 0.35
var _shake_strength: float = 0.0
var _sway_target: Vector2 = Vector2.ZERO
var _flashlight_idle_time: float = 0.0
var _flashlight_base_pos: Vector3 = Vector3.ZERO
var _current_interactable: Node = null
var _last_hover_state: bool = false
var _last_hover_prompt: String = ""

var _click_on_stream: AudioStreamWAV
var _click_off_stream: AudioStreamWAV
var _buzz_stream: AudioStreamWAV
var _whisper_stream: AudioStreamWAV


func _ready() -> void:
	add_to_group("player")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_sync_global_settings()

	if not Engine.is_editor_hint() and has_node("/root/GlobalSettings"):
		var settings_node: Node = get_node("/root/GlobalSettings")
		if settings_node.has_signal("settings_changed"):
			settings_node.connect("settings_changed", _sync_global_settings)

	_flashlight_base_pos = flashlight_pivot.position
	_ensure_flashlight_rig()
	_flicker_noise = FastNoiseLite.new()
	_flicker_noise.seed = 4729
	_flicker_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_flicker_noise.frequency = 1.8

	_click_on_stream = _create_click_sound(true)
	_click_off_stream = _create_click_sound(false)
	_buzz_stream = _create_electrical_buzz_sound()
	_whisper_stream = _create_whisper_loop_sound()

	if flashlight_buzz_audio != null:
		flashlight_buzz_audio.stream = _buzz_stream
	if whisper_audio != null:
		whisper_audio.stream = _whisper_stream

	hp = clampf(hp, 0.0, max_hp)
	stamina = clampf(stamina, 0.0, max_stamina)
	battery = clampf(battery, 0.0, max_battery)
	sanity = clampf(sanity, 0.0, max_sanity)

	_flashlight_on = start_with_flashlight_on and battery > 0.0
	_set_flashlight_visible(_flashlight_on)
	_update_flashlight_energy(0.0)

	call_deferred("_emit_initial_states")


func _sync_global_settings() -> void:
	if has_node("/root/GlobalSettings"):
		var settings_node: Node = get_node("/root/GlobalSettings")
		mouse_sensitivity = float(settings_node.get("mouse_sensitivity"))


func _emit_initial_states() -> void:
	hp_changed.emit(hp, max_hp)
	stamina_changed.emit(stamina, max_stamina)
	battery_changed.emit(battery, max_battery, _flashlight_on)
	sanity_changed.emit(sanity, max_sanity)
	inventory_changed.emit(inventory)
	confusion_changed.emit(false, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if _controls_locked or _is_dead:
		return

	if _diary_open:
		if event.is_action_pressed("interact") or event.is_action_pressed("ui_cancel"):
			close_diary()
			get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("ui_cancel"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return

	if event is InputEventMouseButton:
		var mouse_btn := event as InputEventMouseButton
		if mouse_btn.pressed and mouse_btn.button_index == MOUSE_BUTTON_LEFT:
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		rotate_y(-motion.relative.x * mouse_sensitivity)
		head.rotate_x(-motion.relative.y * mouse_sensitivity)
		head.rotation.x = clampf(
			head.rotation.x,
			deg_to_rad(min_pitch_deg),
			deg_to_rad(max_pitch_deg)
		)

		_sway_target.x = clampf(
			_sway_target.x - motion.relative.x * mouse_sensitivity * 1.15,
			-flashlight_sway_amount,
			flashlight_sway_amount
		)
		_sway_target.y = clampf(
			_sway_target.y - motion.relative.y * mouse_sensitivity * 1.05,
			-flashlight_sway_amount,
			flashlight_sway_amount
		)
		return

	if event.is_action_pressed("flashlight"):
		toggle_flashlight()
	elif event.is_action_pressed("interact"):
		_try_interact()
	elif event.is_action_pressed("blink") and _blink_timer <= 0.0:
		_blink_timer = blink_cooldown
		blinked.emit()


func _process(delta: float) -> void:
	if _blink_timer > 0.0:
		_blink_timer = maxf(0.0, _blink_timer - delta)

	_update_confusion(delta)
	_update_sanity_effects(delta)
	_update_flashlight_battery(delta)
	_update_flashlight_sway(delta)
	_update_camera_shake(delta)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta

	if _diary_open or _controls_locked or _is_dead:
		velocity.x = lerpf(velocity.x, 0.0, clampf(deceleration * delta, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(deceleration * delta, 0.0, 1.0))
		move_and_slide()
		return

	var input_vec: Vector2 = Input.get_vector(
		"move_left",
		"move_right",
		"move_forward",
		"move_backward"
	)

	# Aura de Confusão do Curupira: inverte W/S e A/D.
	if _confusion_timer > 0.0:
		input_vec = -input_vec

	var move_dir: Vector3 = (transform.basis * Vector3(input_vec.x, 0.0, input_vec.y)).normalized()
	var is_moving: bool = move_dir.length_squared() > 0.01

	var wants_sprint: bool = Input.is_action_pressed("sprint") and is_moving and is_on_floor()
	var can_sprint: bool = wants_sprint and not _stamina_exhausted and stamina > 0.0
	var target_speed: float = sprint_speed if can_sprint else walk_speed

	_update_stamina(delta, can_sprint)

	var accel: float = acceleration if is_moving else deceleration
	velocity.x = lerpf(velocity.x, move_dir.x * target_speed, clampf(accel * delta, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, move_dir.z * target_speed, clampf(accel * delta, 0.0, 1.0))

	move_and_slide()
	_update_headbob(delta, can_sprint)
	_update_interaction_ray()


func _update_stamina(delta: float, is_sprinting: bool) -> void:
	var previous_stamina: float = stamina

	if is_sprinting:
		stamina = maxf(0.0, stamina - stamina_drain_rate * delta)
		_stamina_regen_timer = 0.0
		if stamina <= 0.0:
			_stamina_exhausted = true
	else:
		_stamina_regen_timer += delta
		if _stamina_regen_timer >= stamina_regen_delay and stamina < max_stamina:
			var regen_factor: float = 1.0
			if sanity < low_sanity_threshold:
				var sanity_ratio: float = clampf(sanity / maxf(low_sanity_threshold, 0.001), 0.0, 1.0)
				regen_factor = lerpf(0.35, 0.72, sanity_ratio)
			stamina = minf(max_stamina, stamina + stamina_regen_rate * regen_factor * delta)
			if _stamina_exhausted and stamina >= exhaustion_recovery_threshold:
				_stamina_exhausted = false

	if not is_equal_approx(stamina, previous_stamina):
		stamina_changed.emit(stamina, max_stamina)


func _update_confusion(delta: float) -> void:
	if _confusion_timer > 0.0:
		_confusion_timer = maxf(0.0, _confusion_timer - delta)
		if _confusion_timer <= 0.0:
			_was_confused = false
			confusion_changed.emit(false, 0.0)
			say_thought("Uf... minha cabeça clareou um pouco.", 3.2)
		else:
			_was_confused = true
			confusion_changed.emit(true, _confusion_timer)
	elif _was_confused:
		_was_confused = false
		confusion_changed.emit(false, 0.0)


func _update_sanity_effects(delta: float) -> void:
	if _is_dead:
		return

	# Recuperação leve na Casa da Avó (ponto seguro iluminado pela lamparina).
	if is_in_safe_zone() and sanity < max_sanity:
		modify_sanity(safe_zone_sanity_regen * delta)

	if whisper_audio == null:
		return

	if sanity < low_sanity_threshold:
		var intensity: float = clampf(
			(low_sanity_threshold - sanity) / maxf(low_sanity_threshold, 0.001),
			0.0,
			1.0
		)
		whisper_audio.volume_db = lerpf(-26.0, -9.0, intensity)
		if not whisper_audio.playing:
			whisper_audio.play()
	else:
		if whisper_audio.playing:
			whisper_audio.stop()


func _update_headbob(delta: float, is_sprinting: bool) -> void:
	var horizontal_speed: float = Vector2(velocity.x, velocity.z).length()

	if is_on_floor() and horizontal_speed > 0.2:
		var mult: float = sprint_bob_multiplier if is_sprinting else 1.0
		_bob_time += delta * horizontal_speed * bob_frequency
		var target_pos := Vector3(
			cos(_bob_time * 0.5) * bob_amplitude * 0.45 * mult,
			sin(_bob_time) * bob_amplitude * mult,
			0.0
		)
		_bob_offset = _bob_offset.lerp(target_pos, clampf(delta * 12.0, 0.0, 1.0))
	else:
		_bob_offset = _bob_offset.lerp(Vector3.ZERO, clampf(delta * 8.0, 0.0, 1.0))


func _update_camera_shake(delta: float) -> void:
	var shake_offset := Vector3.ZERO
	var target_roll: float = 0.0

	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		var decay: float = _shake_timer / maxf(_shake_duration, 0.01)
		var amp: float = _shake_strength * decay
		shake_offset = Vector3(
			randf_range(-amp, amp),
			randf_range(-amp, amp) * 0.85,
			0.0
		)
		target_roll = randf_range(-amp, amp) * 0.45

	camera.position = _bob_offset + shake_offset
	camera.rotation.z = lerpf(camera.rotation.z, target_roll, clampf(delta * 18.0, 0.0, 1.0))


func _update_flashlight_sway(delta: float) -> void:
	_flashlight_idle_time += delta
	# Retorno amortecido mais pesado estilo Pacify: a lanterna atrasa suavemente atrás do giro da cabeça.
	_sway_target = _sway_target.lerp(Vector2.ZERO, clampf(delta * 4.4, 0.0, 1.0))

	var breath_x: float = sin(_flashlight_idle_time * 1.35) * 0.008
	var breath_y: float = cos(_flashlight_idle_time * 0.95) * 0.006

	var target_rot := Vector3(
		_sway_target.y + breath_x,
		_sway_target.x + 0.025 + breath_y,
		-_sway_target.x * 0.55
	)
	var smooth: float = clampf(delta * flashlight_follow_speed, 0.0, 1.0)
	flashlight_pivot.rotation = flashlight_pivot.rotation.lerp(target_rot, smooth)

	var bob_hand_offset := Vector3(
		_bob_offset.x * 0.55 - _sway_target.x * 0.08,
		_bob_offset.y * 0.72 + _sway_target.y * 0.06,
		0.0
	)
	flashlight_pivot.position = flashlight_pivot.position.lerp(
		_flashlight_base_pos + bob_hand_offset,
		smooth
	)


func _ensure_flashlight_rig() -> void:
	# Garante as propriedades exatas do feixe dual-layer mesmo em instâncias customizadas.
	flashlight.light_color = Color(1.0, 0.95, 0.85, 1.0)
	flashlight.light_energy = flashlight_base_energy
	flashlight.light_volumetric_fog_energy = 2.2
	flashlight.spot_range = 34.0
	flashlight.spot_angle = 30.0
	flashlight.spot_angle_attenuation = 1.6
	flashlight.shadow_enabled = true
	flashlight.shadow_bias = 0.025
	flashlight.shadow_blur = 1.5

	if flashlight_spill == null:
		flashlight_spill = SpotLight3D.new()
		flashlight_spill.name = "FlashlightSpill"
		flashlight.add_child(flashlight_spill)

	flashlight_spill.light_color = Color(1.0, 0.95, 0.85, 1.0)
	flashlight_spill.light_energy = flashlight_spill_energy
	flashlight_spill.light_volumetric_fog_energy = 0.4
	flashlight_spill.spot_range = 16.0
	flashlight_spill.spot_angle = 68.0
	flashlight_spill.spot_angle_attenuation = 2.4
	flashlight_spill.shadow_enabled = false


func _set_flashlight_visible(is_visible: bool) -> void:
	flashlight.visible = is_visible
	if flashlight_spill != null:
		flashlight_spill.visible = is_visible


func _update_flashlight_battery(delta: float) -> void:
	if not _flashlight_on:
		return

	var previous_battery: float = battery
	battery = maxf(0.0, battery - battery_drain_rate * delta)

	if battery <= 0.0:
		_flashlight_on = false
		_set_flashlight_visible(false)
		_play_flashlight_click(false)
		battery_changed.emit(battery, max_battery, _flashlight_on)
		say_thought("A pilha da lanterna acabou...", 4.0)
		return

	_update_flashlight_energy(delta)
	if not is_equal_approx(battery, previous_battery):
		battery_changed.emit(battery, max_battery, _flashlight_on)


func _sample_nearest_horror_threat_distance(delta: float) -> float:
	_enemy_scan_timer -= delta
	if _enemy_scan_timer > 0.0:
		return _nearest_threat_dist
	_enemy_scan_timer = 0.14

	var closest: float = 999.0
	var enemies: Array[Node] = get_tree().get_nodes_in_group("enemies")
	for node: Node in enemies:
		if not (node is Node3D):
			continue
		var enemy_3d := node as Node3D
		if not enemy_3d.visible:
			continue
		# Interferência sobrenatural mais intensa com Matinta e Assombração (e entidades próximas).
		var ename: String = enemy_3d.name.to_lower()
		if ename.contains("matinta") or ename.contains("assombracao") or ename.contains("vulto"):
			var d: float = global_position.distance_to(enemy_3d.global_position)
			if d < closest:
				closest = d
	_nearest_threat_dist = closest
	return _nearest_threat_dist


func _update_flashlight_energy(delta: float) -> void:
	if not _flashlight_on:
		flashlight.light_energy = 0.0
		if flashlight_spill != null:
			flashlight_spill.light_energy = 0.0
		return

	_buzz_cooldown = maxf(0.0, _buzz_cooldown - delta)
	var battery_pct: float = (battery / maxf(max_battery, 0.001)) * 100.0
	var is_low_battery: bool = battery_pct < low_battery_threshold
	var threat_dist: float = _sample_nearest_horror_threat_distance(delta)
	var is_threat_near: bool = threat_dist <= horror_flicker_distance

	if not is_low_battery and not is_threat_near:
		flashlight.light_energy = flashlight_base_energy
		if flashlight_spill != null:
			flashlight_spill.light_energy = flashlight_spill_energy
		return

	_flicker_time += delta
	var energy_mult: float = 1.0
	var flicker_severity: float = 0.0

	if is_low_battery:
		var ratio: float = clampf(battery_pct / maxf(low_battery_threshold, 0.001), 0.0, 1.0)
		energy_mult = lerpf(0.28, 0.82, ratio)
		flicker_severity = maxf(flicker_severity, lerpf(0.55, 0.14, ratio))

	if is_threat_near:
		var proximity: float = clampf(1.0 - (threat_dist / maxf(horror_flicker_distance, 0.001)), 0.0, 1.0)
		flicker_severity = maxf(flicker_severity, lerpf(0.16, 0.68, proximity))

	var n1: float = _flicker_noise.get_noise_1d(_flicker_time * 14.0) if _flicker_noise != null else sin(_flicker_time * 21.0)
	var n2: float = sin(_flicker_time * 31.0) * 0.4 + sin(_flicker_time * 53.0) * 0.25
	var combined: float = clampf(n1 * 0.7 + n2 * 0.3, -1.0, 1.0)

	# Queda abrupta sutil quando o sinal de interferência atinge o vale.
	var dip: float = 1.0
	if combined < -0.58 and flicker_severity > 0.22:
		dip = lerpf(0.72, 0.22, clampf(flicker_severity, 0.0, 1.0))
		if _buzz_cooldown <= 0.0:
			_play_electrical_buzz(flicker_severity)
			_buzz_cooldown = randf_range(0.32, 0.95)

	var final_energy: float = maxf(
		0.18,
		flashlight_base_energy * energy_mult * (1.0 + combined * flicker_severity * 0.55) * dip
	)
	flashlight.light_energy = final_energy
	if flashlight_spill != null:
		var scale_factor: float = final_energy / maxf(flashlight_base_energy, 0.001)
		flashlight_spill.light_energy = flashlight_spill_energy * scale_factor


func _play_electrical_buzz(severity: float) -> void:
	if flashlight_buzz_audio == null or _buzz_stream == null:
		return
	flashlight_buzz_audio.volume_db = lerpf(-22.0, -12.5, clampf(severity, 0.0, 1.0))
	flashlight_buzz_audio.pitch_scale = randf_range(0.90, 1.18)
	flashlight_buzz_audio.play()


func toggle_flashlight() -> void:
	if not _flashlight_on and battery <= 0.0:
		_play_flashlight_click(false)
		say_thought("Não acende... A lanterna tá sem pilha.", 3.5)
		return

	_flashlight_on = not _flashlight_on
	_set_flashlight_visible(_flashlight_on)
	_play_flashlight_click(_flashlight_on)
	_update_flashlight_energy(0.0)
	battery_changed.emit(battery, max_battery, _flashlight_on)


func is_flashlight_on() -> bool:
	return _flashlight_on


func is_dead() -> bool:
	return _is_dead


func is_in_safe_zone() -> bool:
	# Interior da Casa da Avó (ponto seguro em São Miguel do Baixo).
	return (
		absf(global_position.x) < 2.95
		and global_position.z > 9.45
		and global_position.z < 14.65
	)


func apply_enemy_hit(
	hp_damage: float,
	sanity_damage: float,
	shake_amount: float = 0.14
) -> void:
	if _is_dead or _controls_locked:
		return

	modify_hp(-absf(hp_damage))
	modify_sanity(-absf(sanity_damage))
	trigger_camera_shake(shake_amount, 0.38)
	damage_flash_requested.emit()


func trigger_camera_shake(strength: float = 0.14, duration: float = 0.35) -> void:
	_shake_strength = maxf(_shake_strength, strength)
	_shake_duration = maxf(0.1, duration)
	_shake_timer = maxf(_shake_timer, duration)


func modify_hp(delta_amount: float) -> void:
	if _is_dead:
		return
	var new_hp: float = clampf(hp + delta_amount, 0.0, max_hp)
	if not is_equal_approx(new_hp, hp):
		hp = new_hp
		hp_changed.emit(hp, max_hp)
	if hp <= 0.0:
		_trigger_game_over("Seus ferimentos foram graves demais.")


func modify_sanity(delta_amount: float) -> void:
	if _is_dead:
		return
	var new_sanity: float = clampf(sanity + delta_amount, 0.0, max_sanity)
	if not is_equal_approx(new_sanity, sanity):
		sanity = new_sanity
		sanity_changed.emit(sanity, max_sanity)
	if sanity <= 0.0:
		_trigger_game_over("Sua mente não suportou os horrores da floresta.")


func _trigger_game_over(reason: String) -> void:
	if _is_dead:
		return
	_is_dead = true
	set_controls_locked(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	game_over_triggered.emit(reason)


func apply_confusion(duration: float) -> void:
	if _is_dead:
		return
	_confusion_timer = maxf(_confusion_timer, duration)
	_was_confused = true
	confusion_changed.emit(true, _confusion_timer)


func clear_confusion() -> void:
	_confusion_timer = 0.0
	_was_confused = false
	confusion_changed.emit(false, 0.0)


func is_confused() -> bool:
	return _confusion_timer > 0.0


func open_diary(title: String, content: String) -> void:
	if _is_dead:
		return
	_diary_open = true
	diary_opened.emit(title, content)


func close_diary() -> void:
	if not _diary_open:
		return
	_diary_open = false
	diary_closed.emit()


func set_controls_locked(locked: bool) -> void:
	_controls_locked = locked
	if locked:
		_diary_open = false
		diary_closed.emit()
		interactable_hover_changed.emit(false, "")
		if whisper_audio != null and whisper_audio.playing:
			whisper_audio.stop()


func force_turn_off_flashlight() -> void:
	if _flashlight_on:
		_flashlight_on = false
		_set_flashlight_visible(false)
		flashlight.light_energy = 0.0
		if flashlight_spill != null:
			flashlight_spill.light_energy = 0.0
		_play_flashlight_click(false)
		battery_changed.emit(battery, max_battery, false)


func look_smoothly_at(world_target: Vector3, duration: float = 1.0) -> void:
	var to_target: Vector3 = world_target - head.global_position
	var flat_dist: float = Vector2(to_target.x, to_target.z).length()
	if flat_dist < 0.01:
		return
	var target_yaw: float = atan2(-to_target.x, -to_target.z)
	var target_pitch: float = clampf(
		atan2(to_target.y, flat_dist),
		deg_to_rad(min_pitch_deg),
		deg_to_rad(max_pitch_deg)
	)
	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(self, "rotation:y", target_yaw, duration)
	tween.tween_property(head, "rotation:x", target_pitch, duration)


func _update_interaction_ray() -> void:
	var found: Node = null
	if interaction_ray.is_colliding():
		var collider := interaction_ray.get_collider() as Node
		found = _resolve_interactable(collider)

	_current_interactable = found
	var hovering: bool = _current_interactable != null
	var prompt: String = ""
	if hovering and _current_interactable.has_method("get_interaction_prompt"):
		prompt = String(_current_interactable.call("get_interaction_prompt"))

	if hovering != _last_hover_state or prompt != _last_hover_prompt:
		_last_hover_state = hovering
		_last_hover_prompt = prompt
		interactable_hover_changed.emit(hovering, prompt)


func _resolve_interactable(node: Node) -> Node:
	var current: Node = node
	var depth: int = 0
	while current != null and depth < 3:
		if current.is_in_group("interactable") or current.has_method("interact"):
			return current
		current = current.get_parent()
		depth += 1
	return null


func _try_interact() -> void:
	if _current_interactable != null and _current_interactable.has_method("interact"):
		_current_interactable.call("interact", self)
		return

	var enemies: Array[Node] = get_tree().get_nodes_in_group("enemies")
	for enemy: Node in enemies:
		if enemy.has_method("try_accept_offer") and bool(enemy.call("try_accept_offer", self)):
			return


func say_thought(text: String, duration: float = 4.5) -> void:
	thought_requested.emit(text, duration)


func recharge_battery(amount: float) -> void:
	var new_battery: float = clampf(battery + amount, 0.0, max_battery)
	if not is_equal_approx(new_battery, battery):
		battery = new_battery
		_update_flashlight_energy(0.0)
		battery_changed.emit(battery, max_battery, _flashlight_on)


func add_item(item_id: String) -> void:
	if item_id.is_empty():
		return
	inventory.append(item_id)
	inventory_changed.emit(inventory)


func remove_item(item_id: String) -> bool:
	var idx: int = inventory.find(item_id)
	if idx == -1:
		return false
	inventory.remove_at(idx)
	inventory_changed.emit(inventory)
	return true


func has_item(item_id: String) -> bool:
	return inventory.has(item_id)


func _play_flashlight_click(turning_on: bool) -> void:
	flashlight_audio.stream = _click_on_stream if turning_on else _click_off_stream
	flashlight_audio.pitch_scale = randf_range(0.96, 1.04)
	flashlight_audio.play()


func _create_click_sound(turning_on: bool) -> AudioStreamWAV:
	var mix_rate: int = 22050
	var duration_sec: float = 0.055
	var sample_count: int = int(mix_rate * duration_sec)
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	var rng := RandomNumberGenerator.new()
	rng.seed = 4071 if turning_on else 4072

	var main_freq: float = 2150.0 if turning_on else 1680.0
	var second_click_time: float = 0.018 if turning_on else 0.015

	for i: int in range(sample_count):
		var t: float = float(i) / float(mix_rate)
		var env1: float = exp(-t * 210.0)
		var tone1: float = sin(TAU * main_freq * t) * 0.45 + rng.randf_range(-1.0, 1.0) * 0.55
		var sample: float = tone1 * env1 * 0.65

		if t >= second_click_time:
			var t2: float = t - second_click_time
			var env2: float = exp(-t2 * 260.0)
			var tone2: float = sin(TAU * (main_freq * 1.32) * t2) * 0.55 + rng.randf_range(-1.0, 1.0) * 0.45
			sample += tone2 * env2 * 0.50

		var clamped: float = clampf(sample, -1.0, 1.0)
		data.encode_s16(i * 2, int(clamped * 32767.0))

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.data = data
	return wav


func _create_electrical_buzz_sound() -> AudioStreamWAV:
	var mix_rate: int = 22050
	var duration_sec: float = 0.14
	var sample_count: int = int(mix_rate * duration_sec)
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	var rng := RandomNumberGenerator.new()
	rng.seed = 4079

	for i: int in range(sample_count):
		var t: float = float(i) / float(mix_rate)
		var env: float = sin(PI * clampf(t / duration_sec, 0.0, 1.0)) * exp(-t * 8.0)
		var hum60: float = sin(TAU * 120.0 * t) * 0.35 + sin(TAU * 240.0 * t) * 0.22
		var crackle: float = rng.randf_range(-1.0, 1.0) * (0.65 if rng.randf() > 0.72 else 0.18)
		var sample: float = clampf((hum60 + crackle) * env * 0.65, -1.0, 1.0)
		data.encode_s16(i * 2, int(sample * 32767.0))

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.data = data
	return wav


func _create_whisper_loop_sound() -> AudioStreamWAV:
	var mix_rate: int = 16000
	var duration_sec: float = 3.2
	var sample_count: int = int(mix_rate * duration_sec)
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	var rng := RandomNumberGenerator.new()
	rng.seed = 5055
	var lp1: float = 0.0
	var lp2: float = 0.0

	for i: int in range(sample_count):
		var t: float = float(i) / float(mix_rate)
		var white: float = rng.randf_range(-1.0, 1.0)
		lp1 = lp1 * 0.72 + white * 0.28
		lp2 = lp2 * 0.94 + lp1 * 0.06
		var band: float = lp1 - lp2

		var syllable: float = maxf(
			0.0,
			sin(TAU * 1.25 * t) * 0.55 + sin(TAU * 3.1 * t + 0.8) * 0.45
		)
		var breath_tone: float = sin(TAU * (310.0 + sin(t * 2.5) * 35.0) * t) * 0.14
		var sample: float = clampf((band * 0.85 + breath_tone) * syllable * 0.52, -1.0, 1.0)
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
