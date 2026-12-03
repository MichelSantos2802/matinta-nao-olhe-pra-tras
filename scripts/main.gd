extends Node3D

const VillageDetailBuilderScript = preload("res://scripts/village_detail_builder.gd")

## Controlador principal de São Miguel do Baixo.
## Conecta Player <-> HUD <-> GameManager, aplica materiais PBR distintos por casa
## (madeira bruta, azul desbotado, cal descascando, ocre, zinco corrugado e barro),
## aciona o VillageDetailBuilder e anima a lamparina da Casa da Avó.

@export_multiline var opening_thought: String = "22h... A luz acabou e o celular tá sem sinal. Cadê a vó?"
@export var opening_thought_delay: float = 0.65
@export var opening_thought_duration: float = 6.5

@onready var player: Player = $Player
@onready var hud: HUD = $HUD
@onready var game_manager: GameManager = $GameManager
@onready var ground_mesh: MeshInstance3D = $Ground/GroundMesh
@onready var lantern_light: OmniLight3D = $Village/House_Grandma/LanternLight
@onready var porch_warm_spill: OmniLight3D = get_node_or_null("Village/House_Grandma/PorchWarmSpill") as OmniLight3D
@onready var street_lamp_spot: SpotLight3D = get_node_or_null("StoryLighting/VillageStreetLamp") as SpotLight3D
@onready var street_lamp_bulb: MeshInstance3D = get_node_or_null("StoryLighting/StreetLampBulbGlow") as MeshInstance3D
@onready var street_lamp_buzz: AudioStreamPlayer3D = get_node_or_null("StoryLighting/StreetLampBuzzAudio") as AudioStreamPlayer3D
@onready var igarape_boto_glow: OmniLight3D = get_node_or_null("StoryLighting/IgarapeBotoGlow") as OmniLight3D
@onready var chapel_seep_glow: OmniLight3D = get_node_or_null("CapelaAbandonada/ChapelDoorSeepGlow") as OmniLight3D
@onready var village_root: Node3D = $Village
@onready var village_details: VillageDetailBuilderScript = $VillageDetails
@onready var chapel_root: Node3D = $CapelaAbandonada
@onready var chapel_door: DoorInteractable = $CapelaAbandonada/ChapelDoor
@onready var ending_matinta: Node3D = $CapelaAbandonada/EndingMatinta
@onready var ending_red_light: OmniLight3D = $CapelaAbandonada/EndingRedLight
@onready var enemies_root: Node3D = $Enemies

var _lantern_base_energy: float = 2.8
var _porch_spill_base_energy: float = 0.72
var _street_lamp_base_energy: float = 1.6
var _chapel_seep_base_energy: float = 0.9
var _light_time: float = 0.0
var _flame_noise: FastNoiseLite
var _street_lamp_sputter_timer: float = 3.2
var _street_lamp_sputter_remaining: float = 0.0
var _street_lamp_bulb_mat: StandardMaterial3D = null


func _ready() -> void:
	_apply_pbr_materials()
	if village_details != null:
		village_details.build_all(village_root)
	_connect_systems()
	_setup_story_lighting()
	_trigger_opening_thought()


func _setup_story_lighting() -> void:
	_flame_noise = FastNoiseLite.new()
	_flame_noise.seed = 6197
	_flame_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_flame_noise.frequency = 1.6

	if lantern_light != null:
		_lantern_base_energy = lantern_light.light_energy
	if porch_warm_spill != null:
		_porch_spill_base_energy = porch_warm_spill.light_energy
	if street_lamp_spot != null:
		_street_lamp_base_energy = street_lamp_spot.light_energy
	if chapel_seep_glow != null:
		_chapel_seep_base_energy = chapel_seep_glow.light_energy

	if street_lamp_bulb != null:
		var orig_mat: Material = street_lamp_bulb.get_surface_override_material(0)
		if orig_mat is StandardMaterial3D:
			_street_lamp_bulb_mat = orig_mat.duplicate() as StandardMaterial3D
			street_lamp_bulb.set_surface_override_material(0, _street_lamp_bulb_mat)

	if street_lamp_buzz != null:
		street_lamp_buzz.stream = _create_streetlamp_buzz_sound()
		street_lamp_buzz.play()


func _process(delta: float) -> void:
	_light_time += delta
	_update_grandma_lantern()
	_update_village_street_lamp(delta)
	_update_igarape_boto_glow()
	_update_chapel_seep_glow()


func _update_grandma_lantern() -> void:
	if lantern_light == null:
		return
	var organic_noise: float = _flame_noise.get_noise_1d(_light_time * 5.2) if _flame_noise != null else 0.0
	var flicker: float = (
		sin(_light_time * 6.8) * 0.11
		+ sin(_light_time * 16.4) * 0.06
		+ cos(_light_time * 2.9) * 0.07
		+ organic_noise * 0.24
	)
	var current_energy: float = maxf(1.55, _lantern_base_energy + flicker)
	lantern_light.light_energy = current_energy

	if porch_warm_spill != null:
		var ratio: float = current_energy / maxf(_lantern_base_energy, 0.001)
		porch_warm_spill.light_energy = _porch_spill_base_energy * ratio


func _update_village_street_lamp(delta: float) -> void:
	if street_lamp_spot == null:
		return

	var factor: float = 1.0
	if _street_lamp_sputter_remaining > 0.0:
		_street_lamp_sputter_remaining = maxf(0.0, _street_lamp_sputter_remaining - delta)
		var pulse: float = sin(_light_time * 58.0) * 0.5 + 0.5
		var jitter: float = _flame_noise.get_noise_1d(_light_time * 24.0) if _flame_noise != null else 0.0
		if jitter < -0.15:
			factor = 0.05
		else:
			factor = lerpf(0.12, 1.18, pulse)
	else:
		_street_lamp_sputter_timer -= delta
		if _street_lamp_sputter_timer <= 0.0:
			_street_lamp_sputter_remaining = randf_range(0.45, 1.65)
			_street_lamp_sputter_timer = randf_range(3.2, 7.8)
		else:
			# Leve tremor de reator envelhecido mesmo quando acesa.
			factor = 0.94 + sin(_light_time * 27.0) * 0.04 + sin(_light_time * 6.5) * 0.02

	street_lamp_spot.light_energy = _street_lamp_base_energy * factor
	if _street_lamp_bulb_mat != null:
		_street_lamp_bulb_mat.emission_energy_multiplier = 2.6 * factor
	if street_lamp_buzz != null:
		street_lamp_buzz.volume_db = lerpf(-34.0, -13.0, clampf(factor, 0.0, 1.0))
		street_lamp_buzz.pitch_scale = lerpf(0.84, 1.04, clampf(factor, 0.0, 1.0))


func _update_igarape_boto_glow() -> void:
	if igarape_boto_glow == null:
		return
	var wave: float = sin(_light_time * 0.72) * 0.5 + 0.5
	var shimmer: float = sin(_light_time * 2.35) * 0.08
	var magenta_tint := Color(0.88, 0.26, 0.68, 1.0)
	var cyan_tint := Color(0.22, 0.78, 0.88, 1.0)
	igarape_boto_glow.light_color = magenta_tint.lerp(cyan_tint, wave * 0.48)
	igarape_boto_glow.light_energy = clampf(0.75 + shimmer + (wave - 0.5) * 0.14, 0.45, 0.95)


func _update_chapel_seep_glow() -> void:
	if chapel_seep_glow == null:
		return
	var candle_noise: float = _flame_noise.get_noise_1d(_light_time * 4.4 + 41.0) if _flame_noise != null else 0.0
	var flicker: float = sin(_light_time * 8.1) * 0.07 + candle_noise * 0.16
	chapel_seep_glow.light_energy = maxf(0.45, _chapel_seep_base_energy + flicker)


func _create_streetlamp_buzz_sound() -> AudioStreamWAV:
	var mix_rate: int = 16000
	var duration_sec: float = 1.6
	var sample_count: int = int(mix_rate * duration_sec)
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	var rng := RandomNumberGenerator.new()
	rng.seed = 6199

	for i: int in range(sample_count):
		var t: float = float(i) / float(mix_rate)
		var hum: float = (
			sin(TAU * 60.0 * t) * 0.28
			+ sin(TAU * 120.0 * t) * 0.34
			+ sin(TAU * 240.0 * t) * 0.16
		)
		var arc: float = rng.randf_range(-1.0, 1.0) * (0.28 if rng.randf() > 0.92 else 0.03)
		var sample: float = clampf((hum + arc) * 0.48, -1.0, 1.0)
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


func _connect_systems() -> void:
	if player != null and hud != null:
		player.hp_changed.connect(hud.update_hp)
		player.stamina_changed.connect(hud.update_stamina)
		player.battery_changed.connect(hud.update_battery)
		player.sanity_changed.connect(hud.update_sanity)
		player.inventory_changed.connect(hud.update_inventory)
		player.confusion_changed.connect(hud.update_confusion)
		player.interactable_hover_changed.connect(hud.set_crosshair_interactive)
		player.thought_requested.connect(hud.show_thought)
		player.diary_opened.connect(hud.show_diary)
		player.diary_closed.connect(hud.hide_diary)
		player.damage_flash_requested.connect(hud.play_damage_flash)
		player.game_over_triggered.connect(hud.show_game_over)
		player.blinked.connect(hud.play_blink_effect)

	if game_manager != null and hud != null:
		game_manager.objective_changed.connect(hud.update_objective)
		game_manager.setup(
			player,
			hud,
			chapel_door,
			ending_matinta,
			ending_red_light,
			enemies_root
		)


func _trigger_opening_thought() -> void:
	if hud == null or opening_thought.is_empty():
		return

	var timer: SceneTreeTimer = get_tree().create_timer(opening_thought_delay)
	await timer.timeout
	if is_instance_valid(hud):
		hud.show_thought(opening_thought, opening_thought_duration)


func _apply_pbr_materials() -> void:
	if ground_mesh != null:
		ground_mesh.material_override = MaterialFactory.get_forest_ground_material()

	var mats: Dictionary = {
		"wood_raw": MaterialFactory.get_aged_wood_material(0),
		"wood_dark": MaterialFactory.get_aged_wood_material(1),
		"wood_floor": MaterialFactory.get_aged_wood_material(2),
		"wood_shutter": MaterialFactory.get_aged_wood_material(3),
		"wood_green": MaterialFactory.get_aged_wood_material(4),
		"faded_blue": MaterialFactory.get_painted_wall_material("faded_blue"),
		"peeling_white": MaterialFactory.get_painted_wall_material("peeling_white"),
		"ochre_clay": MaterialFactory.get_painted_wall_material("ochre_clay"),
		"clay_roof": MaterialFactory.get_clay_roof_material(),
		"zinc_roof": MaterialFactory.get_zinc_roof_material(),
	}

	if village_root != null:
		_upgrade_architecture_materials_recursive(village_root, mats)
	if chapel_root != null:
		_upgrade_architecture_materials_recursive(chapel_root, mats)


func _resolve_house_wall_material(house_name: String, mats: Dictionary) -> StandardMaterial3D:
	if house_name.contains("Venda"):
		return mats["faded_blue"] as StandardMaterial3D
	if house_name.contains("Fisherman"):
		return mats["ochre_clay"] as StandardMaterial3D
	if house_name.contains("Locked_01"):
		return mats["wood_green"] as StandardMaterial3D
	if house_name.contains("Locked_03") or house_name.contains("Capela"):
		return mats["peeling_white"] as StandardMaterial3D
	return mats["wood_raw"] as StandardMaterial3D


func _resolve_house_roof_material(house_name: String, mats: Dictionary) -> StandardMaterial3D:
	if house_name.contains("Scratched") or house_name.contains("Fisherman") or house_name.contains("Locked_02"):
		return mats["zinc_roof"] as StandardMaterial3D
	return mats["clay_roof"] as StandardMaterial3D


func _upgrade_architecture_materials_recursive(node: Node, mats: Dictionary) -> void:
	var parent_name: String = node.name
	var wall_mat: StandardMaterial3D = _resolve_house_wall_material(parent_name, mats)
	var roof_mat: StandardMaterial3D = _resolve_house_roof_material(parent_name, mats)
	var wood_dark: StandardMaterial3D = mats["wood_dark"] as StandardMaterial3D
	var wood_floor: StandardMaterial3D = mats["wood_floor"] as StandardMaterial3D
	var wood_shutter: StandardMaterial3D = mats["wood_shutter"] as StandardMaterial3D

	for child: Node in node.get_children():
		if child is CSGBox3D:
			var box := child as CSGBox3D
			var n: String = box.name
			if n.contains("Roof"):
				box.material = roof_mat
			elif n.contains("Shutter"):
				box.material = wood_shutter
			elif n.contains("Floor") or n.contains("Step") or n.contains("PorchDeck"):
				box.material = wood_floor
			elif (
				n.contains("DoorMesh")
				or n.contains("Frame")
				or n.contains("Rail")
				or n.contains("Beam")
				or n.contains("Table")
				or n.contains("Workbench")
				or n.contains("Pew")
				or n.contains("Altar")
				or n.contains("Cross")
				or n.contains("Post")
				or n.contains("Counter")
				or n.contains("Shelf")
				or n.contains("BedFrame")
				or n.contains("RadioStand")
			):
				box.material = wood_dark
			elif n.contains("Wall") or n == "Body" or n.contains("Pediment"):
				box.material = wall_mat
		elif child is MeshInstance3D:
			var mi := child as MeshInstance3D
			if mi.name.contains("Gable"):
				mi.material_override = wall_mat

		_upgrade_architecture_materials_recursive(child, mats)
