extends Node3D

## Menu Principal 3D em Tempo Real de "MATINTA: Não Olhe Pra Trás".
## Cenário caboclo paraense à noite com câmera viva, lamparina oscilante,
## vagalumes, floresta densa, som ambiente procedural e carregamento assíncrono da fase.

const GAME_SCENE_PATH: String = "res://scenes/main.tscn"
const WHISTLE_INTERVAL_SEC: float = 12.0
const SCENE_READY_DELAY_SECONDS: float = 0.2

@onready var menu_camera: Camera3D = $MenuCamera
@onready var ground_mesh: MeshInstance3D = $GroundMesh
@onready var lantern_pivot: Node3D = $CabocloHouseMain/LanternPivot
@onready var lantern_light: OmniLight3D = $CabocloHouseMain/LanternPivot/LanternLight
@onready var matinta_sprite: Sprite3D = $MatintaPerchTree/MatintaSilhouette

@onready var left_shadow: TextureRect = $MenuUI/RootControl/LeftShadow
@onready var btn_start: Button = $MenuUI/RootControl/LeftMargin/MenuVBox/ButtonsVBox/BtnStart
@onready var btn_controls: Button = $MenuUI/RootControl/LeftMargin/MenuVBox/ButtonsVBox/BtnControls
@onready var btn_settings: Button = $MenuUI/RootControl/LeftMargin/MenuVBox/ButtonsVBox/BtnSettings
@onready var btn_quit: Button = $MenuUI/RootControl/LeftMargin/MenuVBox/ButtonsVBox/BtnQuit

@onready var controls_panel: PanelContainer = $MenuUI/RootControl/RightMargin/ControlsPanel
@onready var btn_close_controls: Button = $MenuUI/RootControl/RightMargin/ControlsPanel/ControlsMargin/ControlsVBox/BtnCloseControls

@onready var settings_panel: PanelContainer = $MenuUI/RootControl/RightMargin/SettingsPanel
@onready var volume_slider: HSlider = $MenuUI/RootControl/RightMargin/SettingsPanel/SettingsMargin/SettingsVBox/VolumeSlider
@onready var volume_value_label: Label = $MenuUI/RootControl/RightMargin/SettingsPanel/SettingsMargin/SettingsVBox/VolumeHeader/VolumeValue
@onready var sens_slider: HSlider = $MenuUI/RootControl/RightMargin/SettingsPanel/SettingsMargin/SettingsVBox/SensSlider
@onready var sens_value_label: Label = $MenuUI/RootControl/RightMargin/SettingsPanel/SettingsMargin/SettingsVBox/SensHeader/SensValue
@onready var btn_close_settings: Button = $MenuUI/RootControl/RightMargin/SettingsPanel/SettingsMargin/SettingsVBox/BtnCloseSettings

@onready var transition_overlay: ColorRect = $MenuUI/RootControl/TransitionOverlay
@onready var quote_label: Label = $MenuUI/RootControl/TransitionOverlay/TransitionCenter/TransitionVBox/QuoteLabel
@onready var load_bar: ProgressBar = $MenuUI/RootControl/TransitionOverlay/TransitionCenter/TransitionVBox/LoadBar
@onready var load_status: Label = $MenuUI/RootControl/TransitionOverlay/TransitionCenter/TransitionVBox/LoadStatus
@onready var intro_fade: ColorRect = $MenuUI/RootControl/IntroFade

@onready var ambience_audio: AudioStreamPlayer = $AmbienceAudio
@onready var whistle_audio: AudioStreamPlayer = $DistantWhistleAudio
@onready var ui_audio: AudioStreamPlayer = $UiAudio

var _time: float = 0.0
var _whistle_timer: float = 5.5
var _camera_base_pos: Vector3 = Vector3.ZERO
var _camera_look_target: Vector3 = Vector3(2.2, 2.3, -6.5)
var _lantern_base_energy: float = 2.25
var _matinta_base_y: float = 9.35

var _wood_hover_stream: AudioStreamWAV
var _wood_click_stream: AudioStreamWAV

var _is_starting_game: bool = false
var _transition_elapsed: float = 0.0
var _load_real_progress: float = 0.0
var _load_display_progress: float = 0.0
var _load_request_ok: bool = false
var _loaded_game_scene: PackedScene = null
var _scene_switch_started: bool = false


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	_camera_base_pos = menu_camera.position
	menu_camera.look_at(_camera_look_target, Vector3.UP)

	if lantern_light != null:
		_lantern_base_energy = lantern_light.light_energy
	if matinta_sprite != null:
		_matinta_base_y = matinta_sprite.position.y

	_setup_left_gradient()
	_apply_procedural_ground_texture()
	_build_backdrop_forest()
	_build_fireflies()
	_setup_audio()
	_setup_ui_connections()
	_load_settings_into_ui()

	controls_panel.visible = false
	settings_panel.visible = false
	transition_overlay.visible = false
	transition_overlay.modulate.a = 0.0

	# Fade-in suave vindo da tela de carregamento.
	intro_fade.visible = true
	intro_fade.modulate.a = 1.0
	var fade_tween: Tween = create_tween()
	fade_tween.tween_property(intro_fade, "modulate:a", 0.0, 1.1)
	fade_tween.tween_callback(func() -> void: intro_fade.visible = false)


func _process(delta: float) -> void:
	_time += delta

	# Movimento contínuo lento e orgânico de respiração/balanço da câmera.
	if menu_camera != null:
		var breath_offset := Vector3(
			sin(_time * 0.28) * 0.16,
			sin(_time * 0.46) * 0.075,
			cos(_time * 0.22) * 0.10
		)
		menu_camera.position = _camera_base_pos + breath_offset
		var look_drift := Vector3(
			cos(_time * 0.24) * 0.20,
			sin(_time * 0.35) * 0.09,
			0.0
		)
		menu_camera.look_at(_camera_look_target + look_drift, Vector3.UP)

	# Oscilação da lamparina pendurada na varanda e flicker quente da chama.
	if lantern_pivot != null:
		lantern_pivot.rotation.z = sin(_time * 1.15) * 0.065
		lantern_pivot.rotation.x = cos(_time * 0.85) * 0.035

	if lantern_light != null:
		var flicker: float = (
			sin(_time * 7.8) * 0.11
			+ sin(_time * 18.4) * 0.06
			+ cos(_time * 3.4) * 0.07
		)
		lantern_light.light_energy = maxf(1.25, _lantern_base_energy + flicker)

	# Leve movimento ameaçador da Matinta observando do galho alto.
	if matinta_sprite != null:
		matinta_sprite.position.y = _matinta_base_y + sin(_time * 1.6) * 0.045

	# Assobio distante da Matinta ecoando a cada 12 segundos.
	if not _is_starting_game:
		_whistle_timer -= delta
		if _whistle_timer <= 0.0:
			_whistle_timer = WHISTLE_INTERVAL_SEC
			if whistle_audio != null:
				whistle_audio.pitch_scale = randf_range(0.95, 1.04)
				whistle_audio.play()

	if _is_starting_game:
		_process_game_loading(delta)


func _setup_left_gradient() -> void:
	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(0.015, 0.03, 0.04, 0.82),
		Color(0.015, 0.03, 0.04, 0.42),
		Color(0.015, 0.03, 0.04, 0.0),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.42, 1.0])

	var tex := GradientTexture2D.new()
	tex.width = 256
	tex.height = 64
	tex.fill = GradientTexture2D.FILL_LINEAR
	tex.fill_from = Vector2(0.0, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.gradient = grad
	left_shadow.texture = tex


func _setup_ui_connections() -> void:
	var all_buttons: Array[Button] = [
		btn_start,
		btn_controls,
		btn_settings,
		btn_quit,
		btn_close_controls,
		btn_close_settings,
	]
	for btn: Button in all_buttons:
		btn.mouse_entered.connect(_on_button_hover)

	btn_start.pressed.connect(_on_start_pressed)
	btn_controls.pressed.connect(_on_controls_pressed)
	btn_settings.pressed.connect(_on_settings_pressed)
	btn_quit.pressed.connect(_on_quit_pressed)
	btn_close_controls.pressed.connect(_on_close_panels)
	btn_close_settings.pressed.connect(_on_close_panels)

	volume_slider.value_changed.connect(_on_volume_slider_changed)
	sens_slider.value_changed.connect(_on_sens_slider_changed)


func _load_settings_into_ui() -> void:
	var vol: float = 0.85
	var sens: float = 0.0022
	if has_node("/root/GlobalSettings"):
		var gs: Node = get_node("/root/GlobalSettings")
		vol = float(gs.get("master_volume"))
		sens = float(gs.get("mouse_sensitivity"))

	volume_slider.set_value_no_signal(vol * 100.0)
	volume_value_label.text = "%d%%" % int(round(vol * 100.0))

	sens_slider.set_value_no_signal(sens)
	var mult: float = sens / 0.0022
	sens_value_label.text = "%.2fx" % mult


func _on_button_hover() -> void:
	if _is_starting_game:
		return
	_play_ui_sound(_wood_hover_stream, randf_range(0.95, 1.07), -8.0)


func _on_start_pressed() -> void:
	if _is_starting_game:
		return
	_play_ui_sound(_wood_click_stream, 0.92, -4.0)
	_is_starting_game = true
	controls_panel.visible = false
	settings_panel.visible = false

	btn_start.disabled = true
	btn_controls.disabled = true
	btn_settings.disabled = true
	btn_quit.disabled = true

	transition_overlay.visible = true
	transition_overlay.modulate.a = 0.0
	quote_label.modulate.a = 0.0
	load_bar.value = 0.0
	load_status.text = "ENTRANDO EM SÃO MIGUEL DO BAIXO... 0%"

	var tween: Tween = create_tween()
	tween.tween_property(transition_overlay, "modulate:a", 1.0, 0.25)
	tween.tween_property(quote_label, "modulate:a", 1.0, 0.22)

	if ambience_audio != null and ambience_audio.playing:
		var audio_tween: Tween = create_tween()
		audio_tween.tween_property(ambience_audio, "volume_db", -36.0, 0.45)

	var err: Error = ResourceLoader.load_threaded_request(GAME_SCENE_PATH)
	_load_request_ok = (err == OK)
	_transition_elapsed = 0.0
	_load_real_progress = 0.0
	_load_display_progress = 0.0


func _process_game_loading(delta: float) -> void:
	if _scene_switch_started:
		return

	_transition_elapsed += delta
	var loaded_now: bool = false

	if _load_request_ok:
		var progress_arr: Array = []
		var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(
			GAME_SCENE_PATH,
			progress_arr
		)
		match status:
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				if not progress_arr.is_empty():
					_load_real_progress = maxf(_load_real_progress, float(progress_arr[0]))
			ResourceLoader.THREAD_LOAD_LOADED:
				_load_real_progress = 1.0
				loaded_now = true
				if _loaded_game_scene == null:
					var res: Resource = ResourceLoader.load_threaded_get(GAME_SCENE_PATH)
					if res is PackedScene:
						_loaded_game_scene = res as PackedScene
			ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				_load_real_progress = 1.0
				loaded_now = true
	else:
		_load_real_progress = 1.0
		loaded_now = true

	_load_display_progress = move_toward(_load_display_progress, _load_real_progress, delta * 3.5)
	var pct: int = clampi(int(round(_load_display_progress * 100.0)), 0, 100)
	load_bar.value = _load_display_progress * 100.0
	load_status.text = "ENTRANDO EM SÃO MIGUEL DO BAIXO... %d%%" % pct

	if loaded_now:
		_scene_switch_started = true
		load_bar.value = 100.0
		load_status.text = "ENTRANDO EM SÃO MIGUEL DO BAIXO... 100%"
		_enter_game_scene_after_short_delay()


func _enter_game_scene_after_short_delay() -> void:
	await get_tree().create_timer(SCENE_READY_DELAY_SECONDS).timeout
	if not is_inside_tree():
		return
	if _loaded_game_scene != null:
		get_tree().change_scene_to_packed(_loaded_game_scene)
	else:
		get_tree().change_scene_to_file(GAME_SCENE_PATH)


func _on_controls_pressed() -> void:
	_play_ui_sound(_wood_click_stream, 1.0, -5.0)
	settings_panel.visible = false
	controls_panel.visible = not controls_panel.visible


func _on_settings_pressed() -> void:
	_play_ui_sound(_wood_click_stream, 1.0, -5.0)
	controls_panel.visible = false
	settings_panel.visible = not settings_panel.visible


func _on_close_panels() -> void:
	_play_ui_sound(_wood_click_stream, 0.94, -6.0)
	controls_panel.visible = false
	settings_panel.visible = false


func _on_quit_pressed() -> void:
	_play_ui_sound(_wood_click_stream, 0.85, -4.0)
	get_tree().quit()


func _on_volume_slider_changed(value: float) -> void:
	var linear: float = clampf(value / 100.0, 0.0, 1.0)
	volume_value_label.text = "%d%%" % int(round(value))
	if has_node("/root/GlobalSettings"):
		get_node("/root/GlobalSettings").call("set_master_volume", linear)


func _on_sens_slider_changed(value: float) -> void:
	var mult: float = value / 0.0022
	sens_value_label.text = "%.2fx" % mult
	if has_node("/root/GlobalSettings"):
		get_node("/root/GlobalSettings").call("set_mouse_sensitivity", value)


func _play_ui_sound(stream: AudioStreamWAV, pitch: float, volume_db_val: float) -> void:
	if ui_audio == null or stream == null:
		return
	ui_audio.stream = stream
	ui_audio.pitch_scale = pitch
	ui_audio.volume_db = volume_db_val
	ui_audio.play()


func _apply_procedural_ground_texture() -> void:
	if ground_mesh == null:
		return

	var noise := FastNoiseLite.new()
	noise.seed = 4088
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.04
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 4

	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(0.042, 0.038, 0.030, 1.0),
		Color(0.056, 0.050, 0.038, 1.0),
		Color(0.032, 0.058, 0.044, 1.0),
		Color(0.024, 0.044, 0.036, 1.0),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.35, 0.72, 1.0])

	var albedo_tex := NoiseTexture2D.new()
	albedo_tex.width = 512
	albedo_tex.height = 512
	albedo_tex.seamless = true
	albedo_tex.noise = noise
	albedo_tex.color_ramp = grad

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = albedo_tex
	mat.roughness = 0.94
	mat.uv1_scale = Vector3(22.0, 22.0, 22.0)
	ground_mesh.material_override = mat


func _build_backdrop_forest() -> void:
	var container := Node3D.new()
	container.name = "BackdropAmazonForest"
	add_child(container)

	var bark_mat := StandardMaterial3D.new()
	bark_mat.albedo_color = Color(0.075, 0.062, 0.052, 1.0)
	bark_mat.roughness = 0.96

	var foliage_a := StandardMaterial3D.new()
	foliage_a.albedo_color = Color(0.026, 0.064, 0.050, 1.0)
	foliage_a.roughness = 0.94

	var foliage_b := StandardMaterial3D.new()
	foliage_b.albedo_color = Color(0.018, 0.048, 0.040, 1.0)
	foliage_b.roughness = 0.95

	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.32
	trunk_mesh.bottom_radius = 0.54
	trunk_mesh.height = 1.0
	trunk_mesh.radial_segments = 8
	trunk_mesh.rings = 1

	var canopy_sphere := SphereMesh.new()
	canopy_sphere.radius = 1.0
	canopy_sphere.height = 1.35
	canopy_sphere.radial_segments = 8
	canopy_sphere.rings = 5

	var rng := RandomNumberGenerator.new()
	rng.seed = 99120

	# Parede densa de árvores gigantes amazônicas em arco ao fundo da vila.
	for i: int in range(92):
		var z_pos: float = rng.randf_range(-42.0, -14.5)
		var x_pos: float = rng.randf_range(-34.0, 34.0)

		# Mantém silhueta livre perto da árvore principal da Matinta e da casa central.
		if absf(x_pos - 7.8) < 3.6 and absf(z_pos + 12.5) < 3.6:
			continue
		if absf(x_pos - 3.8) < 5.5 and z_pos > -16.5:
			continue

		var tree := Node3D.new()
		tree.position = Vector3(x_pos, 0.0, z_pos)
		tree.rotation.y = rng.randf_range(0.0, TAU)

		var h: float = rng.randf_range(10.0, 18.5)
		var w: float = rng.randf_range(1.0, 1.85)

		var trunk := MeshInstance3D.new()
		trunk.mesh = trunk_mesh
		trunk.material_override = bark_mat
		trunk.position = Vector3(0.0, h * 0.5, 0.0)
		trunk.scale = Vector3(w, h, w)
		tree.add_child(trunk)

		var crown_r: float = rng.randf_range(3.2, 5.2)
		var crown := MeshInstance3D.new()
		crown.mesh = canopy_sphere
		crown.material_override = foliage_a if (i % 2 == 0) else foliage_b
		crown.position = Vector3(0.0, h + 0.4, 0.0)
		crown.scale = Vector3(crown_r, crown_r * 0.68, crown_r)
		tree.add_child(crown)

		container.add_child(tree)

	# Arbustos escuros próximos à margem do igarapé e da cerca.
	for b: int in range(28):
		var bush := MeshInstance3D.new()
		bush.mesh = canopy_sphere
		bush.material_override = foliage_b
		var r: float = rng.randf_range(0.55, 1.25)
		bush.position = Vector3(
			rng.randf_range(-12.0, 16.0),
			r * 0.35,
			rng.randf_range(-14.0, 6.5)
		)
		# Não bloqueia a câmera nem a placa.
		if bush.position.distance_to(Vector3(0.4, 0.0, 4.2)) < 2.8:
			continue
		if bush.position.distance_to(Vector3(-4.2, 0.0, 11.5)) < 4.5:
			continue
		bush.scale = Vector3(r * 1.2, r * 0.6, r * 1.2)
		container.add_child(bush)


func _build_fireflies() -> void:
	var fireflies := GPUParticles3D.new()
	fireflies.name = "MenuFireflies"
	fireflies.position = Vector3(2.5, 2.2, -2.5)
	fireflies.amount = 70
	fireflies.lifetime = 6.0
	fireflies.preprocess = 6.0
	fireflies.randomness = 0.65
	fireflies.visibility_aabb = AABB(Vector3(-26.0, -3.0, -26.0), Vector3(52.0, 10.0, 52.0))

	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(16.0, 1.9, 14.0)
	pmat.gravity = Vector3.ZERO
	pmat.direction = Vector3(0.0, 0.2, 0.0)
	pmat.spread = 180.0
	pmat.initial_velocity_min = 0.1
	pmat.initial_velocity_max = 0.35
	pmat.turbulence_enabled = true
	pmat.turbulence_noise_strength = 0.4
	pmat.turbulence_noise_scale = 2.2
	pmat.scale_min = 0.65
	pmat.scale_max = 1.25

	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.0))
	curve.add_point(Vector2(0.25, 1.0))
	curve.add_point(Vector2(0.60, 0.4))
	curve.add_point(Vector2(0.82, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	var curve_tex := CurveTexture.new()
	curve_tex.curve = curve
	pmat.scale_curve = curve_tex

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.82, 1.0, 0.42, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.72, 1.0, 0.30, 1.0)
	mat.emission_energy_multiplier = 2.8

	var sphere := SphereMesh.new()
	sphere.radius = 0.032
	sphere.height = 0.064
	sphere.radial_segments = 6
	sphere.rings = 4
	sphere.material = mat

	fireflies.process_material = pmat
	fireflies.draw_pass_1 = sphere
	add_child(fireflies)


func _setup_audio() -> void:
	_wood_hover_stream = _create_wood_click_sound(true)
	_wood_click_stream = _create_wood_click_sound(false)

	if ambience_audio != null:
		ambience_audio.stream = _create_night_ambience_loop()
		ambience_audio.volume_db = -10.0
		ambience_audio.play()

	if whistle_audio != null:
		whistle_audio.stream = _create_distant_whistle_sound()
		whistle_audio.volume_db = -14.5


func _create_night_ambience_loop() -> AudioStreamWAV:
	var mix_rate: int = 22050
	var duration_sec: float = 4.0
	var sample_count: int = int(mix_rate * duration_sec)
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	var rng := RandomNumberGenerator.new()
	rng.seed = 202601
	var wind_lp: float = 0.0

	for i: int in range(sample_count):
		var t: float = float(i) / float(mix_rate)
		var white: float = rng.randf_range(-1.0, 1.0)

		# Vento suave passando pelas copas amazônicas.
		wind_lp = wind_lp * 0.965 + white * 0.035
		var wind_swell: float = 0.55 + 0.45 * sin(TAU * 0.25 * t)
		var wind: float = wind_lp * wind_swell * 1.4

		# Grilos noturnos pulsantes em dois tons agudos intercalados.
		var pulse_a: float = 1.0 if sin(TAU * 1.5 * t) > 0.35 else 0.0
		var chirp_a: float = maxf(0.0, sin(TAU * 26.0 * t)) * pulse_a
		var cricket_a: float = sin(TAU * 4150.0 * t) * chirp_a * 0.07

		var pulse_b: float = 1.0 if sin(TAU * 1.0 * t + 2.1) > 0.45 else 0.0
		var chirp_b: float = maxf(0.0, sin(TAU * 22.0 * t)) * pulse_b
		var cricket_b: float = sin(TAU * 4620.0 * t) * chirp_b * 0.05

		var sample: float = clampf(wind + cricket_a + cricket_b, -1.0, 1.0)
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


func _create_distant_whistle_sound() -> AudioStreamWAV:
	var mix_rate: int = 22050
	var duration_sec: float = 2.4
	var sample_count: int = int(mix_rate * duration_sec)
	var buffer := PackedFloat32Array()
	buffer.resize(sample_count)

	var phase: float = 0.0
	var whistle_len: float = 1.35

	for i: int in range(sample_count):
		var t: float = float(i) / float(mix_rate)
		var dry: float = 0.0
		if t <= whistle_len:
			var u: float = t / whistle_len
			var freq: float = (
				lerpf(1620.0, 2340.0, u / 0.2) if u < 0.2
				else lerpf(2340.0, 1540.0, (u - 0.2) / 0.8)
			)
			freq += sin(TAU * 5.6 * t) * 34.0
			phase += TAU * freq / float(mix_rate)
			var env: float = clampf(u / 0.1, 0.0, 1.0) * clampf((1.0 - u) / 0.25, 0.0, 1.0)
			dry = sin(phase) * env * 0.42

		# Eco distante pela floresta (atrasos de 0.35s e 0.72s).
		var echo1: float = buffer[i - int(0.35 * mix_rate)] * 0.42 if i >= int(0.35 * mix_rate) else 0.0
		var echo2: float = buffer[i - int(0.72 * mix_rate)] * 0.22 if i >= int(0.72 * mix_rate) else 0.0
		buffer[i] = clampf(dry + echo1 + echo2, -1.0, 1.0)

	var data := PackedByteArray()
	data.resize(sample_count * 2)
	for i: int in range(sample_count):
		data.encode_s16(i * 2, int(buffer[i] * 32767.0))

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.data = data
	return wav


func _create_wood_click_sound(is_hover: bool) -> AudioStreamWAV:
	var mix_rate: int = 22050
	var duration_sec: float = 0.065 if is_hover else 0.095
	var sample_count: int = int(mix_rate * duration_sec)
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	var rng := RandomNumberGenerator.new()
	rng.seed = 7701 if is_hover else 7702
	var base_freq: float = 520.0 if is_hover else 340.0
	var decay: float = 75.0 if is_hover else 48.0

	for i: int in range(sample_count):
		var t: float = float(i) / float(mix_rate)
		var env: float = exp(-t * decay)
		var wood: float = (
			sin(TAU * base_freq * t) * 0.55
			+ sin(TAU * base_freq * 2.18 * t) * 0.25
			+ rng.randf_range(-1.0, 1.0) * 0.20 * exp(-t * 140.0)
		)
		var sample: float = clampf(wood * env * 0.65, -1.0, 1.0)
		data.encode_s16(i * 2, int(sample * 32767.0))

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.data = data
	return wav
