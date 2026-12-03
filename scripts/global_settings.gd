extends Node

## Autoload GlobalSettings: gerencia e persiste Volume Geral e Sensibilidade do Mouse
## entre o Menu Principal e o jogo em primeira pessoa.

signal settings_changed()

const SETTINGS_PATH: String = "user://settings.cfg"
const DEFAULT_MASTER_VOLUME: float = 0.85
const DEFAULT_MOUSE_SENSITIVITY: float = 0.0022
const MIN_MOUSE_SENSITIVITY: float = 0.0008
const MAX_MOUSE_SENSITIVITY: float = 0.0055

var master_volume: float = DEFAULT_MASTER_VOLUME
var mouse_sensitivity: float = DEFAULT_MOUSE_SENSITIVITY


func _ready() -> void:
	load_settings()
	_apply_audio_volume()


func set_master_volume(linear_value: float) -> void:
	master_volume = clampf(linear_value, 0.0, 1.0)
	_apply_audio_volume()
	save_settings()
	settings_changed.emit()


func set_mouse_sensitivity(value: float) -> void:
	mouse_sensitivity = clampf(value, MIN_MOUSE_SENSITIVITY, MAX_MOUSE_SENSITIVITY)
	save_settings()
	settings_changed.emit()


func _apply_audio_volume() -> void:
	var bus_idx: int = AudioServer.get_bus_index("Master")
	if bus_idx == -1:
		return
	if master_volume <= 0.001:
		AudioServer.set_bus_mute(bus_idx, true)
		AudioServer.set_bus_volume_db(bus_idx, -80.0)
	else:
		AudioServer.set_bus_mute(bus_idx, false)
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(master_volume))


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.save(SETTINGS_PATH)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	var err: Error = cfg.load(SETTINGS_PATH)
	if err != OK:
		master_volume = DEFAULT_MASTER_VOLUME
		mouse_sensitivity = DEFAULT_MOUSE_SENSITIVITY
		return
	master_volume = clampf(
		float(cfg.get_value("audio", "master_volume", DEFAULT_MASTER_VOLUME)),
		0.0,
		1.0
	)
	mouse_sensitivity = clampf(
		float(cfg.get_value("controls", "mouse_sensitivity", DEFAULT_MOUSE_SENSITIVITY)),
		MIN_MOUSE_SENSITIVITY,
		MAX_MOUSE_SENSITIVITY
	)
