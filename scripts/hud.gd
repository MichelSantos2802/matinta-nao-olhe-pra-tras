class_name HUD
extends CanvasLayer

## HUD limpo e cristalino de "MATINTA: Não Olhe Pra Trás":
## - Sem jumpscares 2D ou distorções/warping sobre a viewport 3D.
## - Barras de VIDA (HP), SANIDADE, STAMINA e BATERIA no canto inferior esquerdo.
## - Flash vermelho periférico breve (0.35s) + stinger de terror em ataques 3D.
## - Tela de Game Over ("VOCÊ NÃO SOBREVIVEU À NOITE") e Tela Final.

const MENU_SCENE_PATH: String = "res://scenes/main_menu.tscn"
const CROSSHAIR_NORMAL_SIZE: float = 4.0
const CROSSHAIR_INTERACT_SIZE: float = 10.0

const CROSSHAIR_NORMAL_COLOR: Color = Color(0.95, 0.95, 0.95, 0.55)
const CROSSHAIR_INTERACT_COLOR: Color = Color(1.0, 0.92, 0.72, 0.95)

const BATTERY_COLOR_ON: Color = Color(0.94, 0.80, 0.42, 0.82)
const BATTERY_COLOR_OFF: Color = Color(0.70, 0.65, 0.50, 0.45)
const BATTERY_COLOR_LOW: Color = Color(0.90, 0.32, 0.24, 0.88)

@onready var crosshair_dot: Panel = $RootControl/CrosshairCenter/CrosshairDot
@onready var interact_prompt: Label = $RootControl/InteractPrompt
@onready var objective_label: Label = $RootControl/ObjectivePanel/ObjectiveMargin/ObjectiveVBox/ObjectiveLabel
@onready var hp_bar: ProgressBar = $RootControl/StatusPanel/StatusMargin/VBox/HpBar
@onready var sanity_bar: ProgressBar = $RootControl/StatusPanel/StatusMargin/VBox/SanityBar
@onready var stamina_bar: ProgressBar = $RootControl/StatusPanel/StatusMargin/VBox/StaminaBar
@onready var battery_label: Label = $RootControl/StatusPanel/StatusMargin/VBox/BatteryLabel
@onready var battery_bar: ProgressBar = $RootControl/StatusPanel/StatusMargin/VBox/BatteryBar
@onready var inventory_label: Label = $RootControl/StatusPanel/StatusMargin/VBox/InventoryLabel
@onready var thought_label: Label = $RootControl/ThoughtLabel
@onready var blink_overlay: ColorRect = $RootControl/BlinkOverlay
@onready var damage_flash: TextureRect = $RootControl/DamageFlash
@onready var confusion_label: Label = $RootControl/ConfusionLabel
@onready var diary_center: CenterContainer = $RootControl/DiaryCenter
@onready var diary_title_label: Label = $RootControl/DiaryCenter/DiaryPanel/DiaryMargin/DiaryVBox/DiaryTitle
@onready var diary_body_label: Label = $RootControl/DiaryCenter/DiaryPanel/DiaryMargin/DiaryVBox/DiaryBody
@onready var game_over_overlay: ColorRect = $RootControl/GameOverOverlay
@onready var game_over_reason_label: Label = $RootControl/GameOverOverlay/GameOverCenter/GameOverVBox/GameOverReason
@onready var btn_retry: Button = $RootControl/GameOverOverlay/GameOverCenter/GameOverVBox/ButtonsHBox/BtnRetry
@onready var btn_game_over_menu: Button = $RootControl/GameOverOverlay/GameOverCenter/GameOverVBox/ButtonsHBox/BtnGameOverMenu
@onready var ending_blackout: ColorRect = $RootControl/EndingBlackout
@onready var ending_vbox: VBoxContainer = $RootControl/EndingBlackout/EndingCenter/EndingVBox
@onready var btn_back_menu: Button = $RootControl/EndingBlackout/EndingCenter/EndingVBox/BtnBackMenu
@onready var stinger_audio: AudioStreamPlayer = $StingerAudio

var _is_hovering_interactable: bool = false
var _current_crosshair_size: float = CROSSHAIR_NORMAL_SIZE
var _crosshair_style: StyleBoxFlat
var _battery_fill_style: StyleBoxFlat
var _thought_tween: Tween
var _blink_tween: Tween
var _damage_tween: Tween
var _confusion_active: bool = false


func _ready() -> void:
	_setup_dynamic_styles()
	_setup_damage_vignette()

	thought_label.modulate.a = 0.0
	interact_prompt.modulate.a = 0.0
	blink_overlay.modulate.a = 0.0
	damage_flash.modulate.a = 0.0
	confusion_label.modulate.a = 0.0
	diary_center.visible = false
	game_over_overlay.visible = false
	ending_blackout.visible = false
	ending_vbox.modulate.a = 0.0

	if btn_retry != null:
		btn_retry.pressed.connect(_on_retry_pressed)
	if btn_game_over_menu != null:
		btn_game_over_menu.pressed.connect(_on_back_to_menu_pressed)
	if btn_back_menu != null:
		btn_back_menu.pressed.connect(_on_back_to_menu_pressed)

	if stinger_audio != null:
		stinger_audio.stream = _create_horror_stinger_sound()


func _process(delta: float) -> void:
	var target_size: float = (
		CROSSHAIR_INTERACT_SIZE if _is_hovering_interactable else CROSSHAIR_NORMAL_SIZE
	)
	_current_crosshair_size = lerpf(
		_current_crosshair_size,
		target_size,
		clampf(delta * 14.0, 0.0, 1.0)
	)
	crosshair_dot.custom_minimum_size = Vector2(_current_crosshair_size, _current_crosshair_size)

	if _crosshair_style != null:
		var target_color: Color = (
			CROSSHAIR_INTERACT_COLOR if _is_hovering_interactable else CROSSHAIR_NORMAL_COLOR
		)
		_crosshair_style.bg_color = _crosshair_style.bg_color.lerp(
			target_color,
			clampf(delta * 14.0, 0.0, 1.0)
		)

	var hide_prompt: bool = diary_center.visible or ending_blackout.visible or game_over_overlay.visible
	var target_prompt_alpha: float = 0.9 if (_is_hovering_interactable and not hide_prompt) else 0.0
	interact_prompt.modulate.a = lerpf(
		interact_prompt.modulate.a,
		target_prompt_alpha,
		clampf(delta * 12.0, 0.0, 1.0)
	)

	var target_conf_alpha: float = 0.9 if (_confusion_active and not hide_prompt) else 0.0
	confusion_label.modulate.a = lerpf(
		confusion_label.modulate.a,
		target_conf_alpha,
		clampf(delta * 8.0, 0.0, 1.0)
	)


func _setup_dynamic_styles() -> void:
	_crosshair_style = StyleBoxFlat.new()
	_crosshair_style.bg_color = CROSSHAIR_NORMAL_COLOR
	_crosshair_style.set_corner_radius_all(12)
	crosshair_dot.add_theme_stylebox_override("panel", _crosshair_style)
	crosshair_dot.custom_minimum_size = Vector2(CROSSHAIR_NORMAL_SIZE, CROSSHAIR_NORMAL_SIZE)

	var existing_fill := battery_bar.get_theme_stylebox("fill")
	if existing_fill is StyleBoxFlat:
		_battery_fill_style = existing_fill.duplicate() as StyleBoxFlat
	else:
		_battery_fill_style = StyleBoxFlat.new()
		_battery_fill_style.set_corner_radius_all(2)
	_battery_fill_style.bg_color = BATTERY_COLOR_OFF
	battery_bar.add_theme_stylebox_override("fill", _battery_fill_style)


func _setup_damage_vignette() -> void:
	# Flash periférico vermelho limpo apenas nas bordas da tela (centro 100% transparente).
	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(0.72, 0.08, 0.08, 0.0),
		Color(0.72, 0.08, 0.08, 0.0),
		Color(0.72, 0.08, 0.08, 0.72),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.58, 1.0])

	var tex := GradientTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.gradient = grad
	damage_flash.texture = tex


func update_objective(text: String) -> void:
	if objective_label != null:
		objective_label.text = text


func update_hp(current: float, max_value: float) -> void:
	hp_bar.max_value = max_value
	hp_bar.value = current


func update_sanity(current: float, max_value: float) -> void:
	sanity_bar.max_value = max_value
	sanity_bar.value = current


func update_stamina(current: float, max_value: float) -> void:
	stamina_bar.max_value = max_value
	stamina_bar.value = current


func update_battery(current: float, max_value: float, is_on: bool) -> void:
	battery_bar.max_value = max_value
	battery_bar.value = current

	var status_tag: String = "ON" if is_on else "OFF"
	battery_label.text = "BATERIA [F] · %s" % status_tag

	if _battery_fill_style != null:
		var percent: float = (current / maxf(max_value, 0.001)) * 100.0
		if percent < 20.0:
			_battery_fill_style.bg_color = BATTERY_COLOR_LOW
		elif is_on:
			_battery_fill_style.bg_color = BATTERY_COLOR_ON
		else:
			_battery_fill_style.bg_color = BATTERY_COLOR_OFF


func update_inventory(items: Array[String]) -> void:
	if items.is_empty():
		inventory_label.text = "BOLSO: vazio"
		return
	inventory_label.text = "BOLSO: %s" % " · ".join(items)


func update_confusion(active: bool, remaining: float) -> void:
	_confusion_active = active
	if active:
		confusion_label.text = "DESORIENTADO · CONTROLES INVERTIDOS (%.0fs)" % ceilf(remaining)


func set_crosshair_interactive(is_hovering: bool, prompt_text: String) -> void:
	_is_hovering_interactable = is_hovering
	if is_hovering and not prompt_text.is_empty():
		interact_prompt.text = "[E] %s" % prompt_text
	elif is_hovering:
		interact_prompt.text = "[E] Interagir"


func show_thought(text: String, duration: float = 4.5) -> void:
	if _thought_tween != null and _thought_tween.is_running():
		_thought_tween.kill()

	thought_label.text = text
	_thought_tween = create_tween()
	_thought_tween.tween_property(thought_label, "modulate:a", 0.96, 0.42)
	_thought_tween.tween_interval(maxf(0.5, duration))
	_thought_tween.tween_property(thought_label, "modulate:a", 0.0, 0.85)


func show_diary(title: String, content: String) -> void:
	diary_title_label.text = title
	diary_body_label.text = content
	diary_center.visible = true


func hide_diary() -> void:
	diary_center.visible = false


func play_damage_flash() -> void:
	if _damage_tween != null and _damage_tween.is_running():
		_damage_tween.kill()

	damage_flash.modulate.a = 0.85
	_damage_tween = create_tween()
	_damage_tween.set_trans(Tween.TRANS_SINE)
	_damage_tween.set_ease(Tween.EASE_OUT)
	_damage_tween.tween_property(damage_flash, "modulate:a", 0.0, 0.35)

	if stinger_audio != null:
		stinger_audio.pitch_scale = randf_range(0.94, 1.06)
		stinger_audio.play()


func show_game_over(reason: String) -> void:
	diary_center.visible = false
	game_over_reason_label.text = reason
	game_over_overlay.visible = true
	game_over_overlay.modulate.a = 0.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	var tween: Tween = create_tween()
	tween.tween_property(game_over_overlay, "modulate:a", 1.0, 0.65)


func play_blink_effect() -> void:
	if _blink_tween != null and _blink_tween.is_running():
		_blink_tween.kill()

	_blink_tween = create_tween()
	_blink_tween.tween_property(blink_overlay, "modulate:a", 0.94, 0.08)
	_blink_tween.tween_interval(0.06)
	_blink_tween.tween_property(blink_overlay, "modulate:a", 0.0, 0.14)


func trigger_ending_blackout() -> void:
	diary_center.visible = false
	ending_blackout.visible = true
	ending_blackout.modulate.a = 1.0
	ending_vbox.modulate.a = 0.0


func reveal_ending_title() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var tween: Tween = create_tween()
	tween.tween_property(ending_vbox, "modulate:a", 1.0, 1.4)


func _on_retry_pressed() -> void:
	get_tree().reload_current_scene()


func _on_back_to_menu_pressed() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(MENU_SCENE_PATH)


func _create_horror_stinger_sound() -> AudioStreamWAV:
	var mix_rate: int = 22050
	var duration_sec: float = 0.65
	var sample_count: int = int(mix_rate * duration_sec)
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	var rng := RandomNumberGenerator.new()
	rng.seed = 6661

	for i: int in range(sample_count):
		var t: float = float(i) / float(mix_rate)
		var env: float = exp(-t * 4.8)
		var impact: float = (
			sin(TAU * lerpf(130.0, 44.0, t / duration_sec) * t) * 0.55
			+ sin(TAU * lerpf(780.0, 290.0, t / duration_sec) * t) * 0.34
			+ sin(TAU * lerpf(1160.0, 420.0, t / duration_sec) * t) * 0.22
			+ rng.randf_range(-1.0, 1.0) * 0.30 * exp(-t * 12.0)
		)
		var sample: float = clampf(impact * env * 0.85, -1.0, 1.0)
		data.encode_s16(i * 2, int(sample * 32767.0))

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.data = data
	return wav
