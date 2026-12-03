class_name BaseEnemy
extends CharacterBody3D

## Classe base para as entidades folclóricas de "MATINTA: Não Olhe Pra Trás".
## Usa Sprite3D com Y-Billboard (billboard = 2) e iluminação dinâmica (shaded = true).

@export var enemy_name: String = "Entidade"
@export var visual_height_meters: float = 2.15
@export var gravity: float = 18.0

@onready var sprite: Sprite3D = get_node_or_null("Sprite3D") as Sprite3D
@onready var detection_area: Area3D = get_node_or_null("DetectionArea") as Area3D

var player_in_detection_area: bool = false
var _player: Player = null


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("interactable")

	if sprite != null:
		sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sprite.shaded = true
		sprite.transparent = true
		sprite.double_sided = true
		_normalize_sprite_size()

	if detection_area != null:
		detection_area.body_entered.connect(_on_detection_body_entered)
		detection_area.body_exited.connect(_on_detection_body_exited)

	call_deferred("_cache_player")


func _cache_player() -> void:
	var found: Node = get_tree().get_first_node_in_group("player")
	if found is Player:
		_player = found as Player
		_on_player_ready(_player)


func _on_player_ready(_player_ref: Player) -> void:
	pass


func _normalize_sprite_size() -> void:
	if sprite == null or sprite.texture == null:
		return
	var tex_height: float = maxf(1.0, float(sprite.texture.get_height()))
	sprite.pixel_size = visual_height_meters / tex_height
	sprite.position.y = visual_height_meters * 0.5


func get_player() -> Player:
	if _player == null or not is_instance_valid(_player):
		var found: Node = get_tree().get_first_node_in_group("player")
		if found is Player:
			_player = found as Player
	return _player


func get_distance_to_player() -> float:
	var p: Player = get_player()
	if p == null:
		return INF
	return global_position.distance_to(p.global_position)


func is_player_in_safe_zone() -> bool:
	var p: Player = get_player()
	if p == null:
		return false
	return p.is_in_safe_zone()


func is_player_looking_at_me(
	max_angle_deg: float,
	max_distance: float,
	check_line_of_sight: bool = true
) -> bool:
	var p: Player = get_player()
	if p == null or p.camera == null:
		return false

	var cam_pos: Vector3 = p.camera.global_position
	var target_pos: Vector3 = global_position + Vector3(0.0, visual_height_meters * 0.55, 0.0)
	var to_enemy: Vector3 = target_pos - cam_pos
	var dist: float = to_enemy.length()
	if dist > max_distance or dist < 0.001:
		return false

	var forward: Vector3 = -p.camera.global_basis.z.normalized()
	var dir_to_enemy: Vector3 = to_enemy / dist
	var cos_limit: float = cos(deg_to_rad(max_angle_deg))
	if forward.dot(dir_to_enemy) < cos_limit:
		return false

	if not check_line_of_sight:
		return true

	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(cam_pos, target_pos)
	query.exclude = [p.get_rid(), get_rid()]
	var hit: Dictionary = space_state.intersect_ray(query)
	return hit.is_empty()


func is_illuminated_by_flashlight(max_distance: float = 20.0) -> bool:
	var p: Player = get_player()
	if p == null or not p.is_flashlight_on():
		return false
	return is_player_looking_at_me(26.0, max_distance, true)


func apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0


func move_towards_xz(target_pos: Vector3, speed: float, delta: float) -> void:
	var diff := Vector3(target_pos.x - global_position.x, 0.0, target_pos.z - global_position.z)
	if diff.length_squared() > 0.04:
		var dir: Vector3 = diff.normalized()
		velocity.x = lerpf(velocity.x, dir.x * speed, clampf(delta * 8.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, dir.z * speed, clampf(delta * 8.0, 0.0, 1.0))
	else:
		velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 10.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 10.0, 0.0, 1.0))


func snap_in_front_of_player(player_ref: Player, distance_meters: float = 1.2) -> void:
	if player_ref == null or player_ref.camera == null:
		return
	var cam_fwd: Vector3 = -player_ref.camera.global_basis.z
	var flat_fwd := Vector3(cam_fwd.x, 0.0, cam_fwd.z)
	if flat_fwd.length_squared() < 0.001:
		flat_fwd = Vector3(0.0, 0.0, -1.0)
	else:
		flat_fwd = flat_fwd.normalized()

	var target_pos: Vector3 = player_ref.global_position + flat_fwd * distance_meters
	target_pos.y = 0.0
	global_position = target_pos

	var to_player := Vector3(
		player_ref.global_position.x - global_position.x,
		0.0,
		player_ref.global_position.z - global_position.z
	)
	if to_player.length_squared() > 0.001:
		rotation.y = atan2(-to_player.x, -to_player.z)


func get_interaction_prompt() -> String:
	return enemy_name


func interact(player_node: Node) -> void:
	if player_node is Player:
		try_accept_offer(player_node as Player)


func try_accept_offer(_player_ref: Player) -> bool:
	return false


func _on_detection_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		player_in_detection_area = true


func _on_detection_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		player_in_detection_area = false
