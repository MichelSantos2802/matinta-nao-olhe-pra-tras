class_name CollectibleItem
extends StaticBody3D

## Sistema de coleta e inspeção de itens, pilhas e páginas legíveis do Diário da Avó.

@export var item_id: String = ""
@export var display_name: String = "Item"
@export var action_verb: String = "Pegar"
@export_multiline var thought_on_collect: String = ""
@export var thought_duration: float = 5.0
@export var battery_restore_amount: float = 0.0
@export var sanity_restore_amount: float = 0.0
@export var remove_after_collect: bool = true

@export_group("Página de Diário (Opcional)")
@export var diary_title: String = ""
@export_multiline var diary_content: String = ""

var _collected: bool = false
var _pickup_audio: AudioStreamPlayer3D


func _ready() -> void:
	add_to_group("interactable")
	if not diary_content.is_empty():
		add_to_group("diary_page")

	_pickup_audio = AudioStreamPlayer3D.new()
	_pickup_audio.name = "PickupAudio"
	_pickup_audio.max_distance = 10.0
	_pickup_audio.volume_db = -5.0
	_pickup_audio.stream = _create_pickup_sound(not diary_content.is_empty())
	add_child(_pickup_audio)


func get_interaction_prompt() -> String:
	return "%s %s" % [action_verb, display_name]


func interact(player: Node) -> void:
	if _collected and remove_after_collect:
		return

	var first_time: bool = not _collected
	_collected = true

	if _pickup_audio != null:
		_pickup_audio.pitch_scale = randf_range(0.95, 1.06)
		_pickup_audio.play()

	if first_time and battery_restore_amount > 0.0 and player.has_method("recharge_battery"):
		player.call("recharge_battery", battery_restore_amount)

	if first_time and not is_zero_approx(sanity_restore_amount) and player.has_method("modify_sanity"):
		player.call("modify_sanity", sanity_restore_amount)

	if not item_id.is_empty() and player.has_method("add_item"):
		var already_has: bool = player.has_method("has_item") and bool(player.call("has_item", item_id))
		if not already_has:
			player.call("add_item", item_id)

	if not diary_content.is_empty() and player.has_method("open_diary"):
		player.call("open_diary", diary_title, diary_content)

	if not thought_on_collect.is_empty() and player.has_method("say_thought"):
		player.call("say_thought", thought_on_collect, thought_duration)

	if remove_after_collect:
		visible = false
		collision_layer = 0
		collision_mask = 0
		remove_from_group("interactable")
		var timer: SceneTreeTimer = get_tree().create_timer(0.28)
		await timer.timeout
		if is_instance_valid(self):
			queue_free()


func _create_pickup_sound(is_paper: bool) -> AudioStreamWAV:
	var mix_rate: int = 22050
	var duration_sec: float = 0.22 if is_paper else 0.14
	var sample_count: int = int(mix_rate * duration_sec)
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	var rng := RandomNumberGenerator.new()
	rng.seed = 8841 if is_paper else 8842
	var prev: float = 0.0

	for i: int in range(sample_count):
		var t: float = float(i) / float(mix_rate)
		var sample: float = 0.0
		if is_paper:
			var env: float = sin((t / duration_sec) * PI)
			var white: float = rng.randf_range(-1.0, 1.0)
			var hp: float = white - prev * 0.72
			prev = white
			sample = hp * env * 0.35
		else:
			var env: float = exp(-t * 28.0)
			sample = (sin(TAU * 620.0 * t) * 0.35 + sin(TAU * 940.0 * t) * 0.25 + rng.randf_range(-1.0, 1.0) * 0.2) * env * 0.45

		data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.data = data
	return wav
