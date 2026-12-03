extends Control

## Tela de Carregamento / Splash Screen de "MATINTA: Não Olhe Pra Trás".
## Exibe a logo da MS Games com fade-in suave e carrega o Menu Principal 3D
## de forma assíncrona via ResourceLoader.load_threaded_request.

const TARGET_SCENE_PATH: String = "res://scenes/main_menu.tscn"

@export var min_display_seconds: float = 3.5
@export var logo_fade_in_seconds: float = 1.2
@export var fade_out_seconds: float = 0.85

@onready var logo_glow: TextureRect = $LogoCenter/LogoBox/LogoGlow
@onready var logo_texture: TextureRect = $LogoCenter/LogoBox/LogoTexture
@onready var progress_bar: ProgressBar = $BottomMargin/BottomVBox/ProgressBar
@onready var status_label: Label = $BottomMargin/BottomVBox/StatusLabel
@onready var fade_overlay: ColorRect = $FadeOverlay

var _elapsed: float = 0.0
var _display_progress: float = 0.0
var _real_progress: float = 0.0
var _transition_started: bool = false
var _request_ok: bool = false
var _loaded_scene: PackedScene = null


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	logo_texture.modulate.a = 0.0
	logo_glow.modulate.a = 0.0
	fade_overlay.modulate.a = 0.0
	progress_bar.value = 0.0
	status_label.text = "CARREGANDO RECURSOS... 0%"

	_setup_logo_glow()
	_play_logo_fade_in()

	var err: Error = ResourceLoader.load_threaded_request(TARGET_SCENE_PATH)
	_request_ok = (err == OK)


func _setup_logo_glow() -> void:
	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(0.0, 0.6588, 1.0, 0.34),
		Color(0.0, 0.52, 0.85, 0.12),
		Color(0.0, 0.0, 0.0, 0.0),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])

	var tex := GradientTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.gradient = grad
	logo_glow.texture = tex


func _play_logo_fade_in() -> void:
	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(logo_texture, "modulate:a", 1.0, logo_fade_in_seconds)
	tween.tween_property(logo_glow, "modulate:a", 0.55, logo_fade_in_seconds + 0.35)


func _process(delta: float) -> void:
	_elapsed += delta

	# Pulso suave de brilho azul-ciano atrás da logo após o fade-in.
	if not _transition_started and _elapsed >= logo_fade_in_seconds:
		var pulse: float = 0.48 + 0.18 * sin((_elapsed - logo_fade_in_seconds) * 2.4)
		logo_glow.modulate.a = pulse

	if _transition_started:
		return

	if _request_ok:
		var progress_arr: Array = []
		var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(
			TARGET_SCENE_PATH,
			progress_arr
		)

		match status:
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				if not progress_arr.is_empty():
					_real_progress = maxf(_real_progress, float(progress_arr[0]))
			ResourceLoader.THREAD_LOAD_LOADED:
				_real_progress = 1.0
				if _loaded_scene == null:
					var res: Resource = ResourceLoader.load_threaded_get(TARGET_SCENE_PATH)
					if res is PackedScene:
						_loaded_scene = res as PackedScene
			ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				_real_progress = 1.0
	else:
		_real_progress = 1.0

	var min_time_progress: float = clampf(_elapsed / maxf(min_display_seconds, 0.1), 0.0, 1.0)
	var target_progress: float = minf(_real_progress, min_time_progress)
	_display_progress = move_toward(_display_progress, target_progress, delta * 0.85)

	var percent_int: int = clampi(int(round(_display_progress * 100.0)), 0, 100)
	progress_bar.value = _display_progress * 100.0
	status_label.text = "CARREGANDO RECURSOS... %d%%" % percent_int

	if _real_progress >= 1.0 and min_time_progress >= 1.0 and _display_progress >= 0.995:
		progress_bar.value = 100.0
		status_label.text = "CARREGANDO RECURSOS... 100%"
		_begin_transition()


func _begin_transition() -> void:
	_transition_started = true
	var tween: Tween = create_tween()
	tween.tween_interval(0.2)
	tween.tween_property(fade_overlay, "modulate:a", 1.0, fade_out_seconds)
	tween.tween_callback(_switch_to_main_menu)


func _switch_to_main_menu() -> void:
	if _loaded_scene != null:
		get_tree().change_scene_to_packed(_loaded_scene)
	else:
		get_tree().change_scene_to_file(TARGET_SCENE_PATH)
