class_name Interactable
extends StaticBody3D

## Objeto interativo genérico do mundo para o RayCast do jogador.

@export var prompt_text: String = "Examinar"
@export_multiline var thought_on_interact: String = ""
@export var thought_duration: float = 4.5
@export var pickup_item_id: String = ""
@export var consume_on_pickup: bool = false


func _ready() -> void:
	add_to_group("interactable")


func get_interaction_prompt() -> String:
	return prompt_text


func interact(player: Node) -> void:
	if not pickup_item_id.is_empty() and player.has_method("add_item"):
		player.call("add_item", pickup_item_id)

	if not thought_on_interact.is_empty() and player.has_method("say_thought"):
		player.call("say_thought", thought_on_interact, thought_duration)

	if consume_on_pickup:
		queue_free()
