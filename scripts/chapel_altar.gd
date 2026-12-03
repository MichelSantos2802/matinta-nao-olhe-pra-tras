class_name ChapelAltar
extends StaticBody3D

## Altar de madeira da Capela Abandonada que dispara a cena final (Plot Twist).

var _activated: bool = false


func _ready() -> void:
	add_to_group("interactable")


func get_interaction_prompt() -> String:
	return "Quebrar o pacto no Altar da Capela"


func interact(_player: Node) -> void:
	if _activated:
		return
	_activated = true
	remove_from_group("interactable")

	var gm: Node = get_tree().get_first_node_in_group("game_manager")
	if gm != null and gm.has_method("start_ending_sequence"):
		gm.call("start_ending_sequence")
