class_name ForestGenerator
extends Node3D

## Gera a floresta amazônica orgânica e a trilha sinuosa de São Miguel do Baixo:
## - Árvores com variação de altura, grossura, leve inclinação, raízes alargadas
##   e copas multi-camadas irregulares.
## - Samambaias e vegetação rasteira via MultiMeshInstance3D (alta performance).
## - Pedras com musgo, troncos caídos, bordas elevadas na trilha, igarapé e vagalumes.

@export_group("Floresta e Trilha")
@export var generation_seed: int = 22082026
@export var tree_count: int = 210
@export var forest_outer_radius: float = 96.0
@export var min_tree_spacing: float = 3.6
@export var trail_start_z: float = -33.5
@export var trail_end_z: float = -72.0
@export var trail_half_width: float = 2.35

@export_group("Clareira da Vila")
@export var village_half_width: float = 21.5
@export var village_z_min: float = -34.5
@export var village_z_max: float = 20.5

@export_group("Detalhes do Solo e Vagalumes")
@export var fern_instance_count: int = 420
@export var rock_count: int = 48
@export var fallen_log_count: int = 18
@export var firefly_count: int = 135

var _bark_material: StandardMaterial3D
var _bark_moss_material: StandardMaterial3D
var _foliage_dark_material: StandardMaterial3D
var _foliage_deep_material: StandardMaterial3D
var _fern_material: StandardMaterial3D
var _bush_material: StandardMaterial3D
var _trail_material: StandardMaterial3D
var _trail_edge_material: StandardMaterial3D
var _rock_material: StandardMaterial3D
var _water_material: StandardMaterial3D

var _trunk_mesh: CylinderMesh
var _cone_mesh: CylinderMesh
var _sphere_mesh: SphereMesh
var _root_mesh: CylinderMesh
var _rock_mesh: SphereMesh
var _log_mesh: CylinderMesh
var _trunk_collision_shapes: Array[CylinderShape3D] = []


func _ready() -> void:
	_create_shared_resources()
	_generate_winding_trail_with_edges()
	_generate_igarape()
	_generate_trail_border_canopy_and_bushes()
	_generate_surrounding_forest()
	# Escalona detalhes cosméticos de solo e vagalumes para o frame seguinte (zero stall no load).
	call_deferred("_build_deferred_forest_details")


func _build_deferred_forest_details() -> void:
	_generate_ground_ferns_multimesh()
	_generate_mossy_rocks_and_fallen_logs()
	_create_fireflies()


static func get_trail_center_x(z: float) -> float:
	if z > -24.0:
		return sin((z - 8.0) * 0.08) * 0.85
	var t: float = -24.0 - z
	return sin(t * 0.13) * 5.2 + cos(t * 0.06) * 2.1 - 1.6


func _create_shared_resources() -> void:
	_bark_material = MaterialFactory.get_tree_bark_material(false)
	_bark_moss_material = MaterialFactory.get_tree_bark_material(true)
	_trail_material = MaterialFactory.get_wet_mud_trail_material()
	_trail_edge_material = MaterialFactory.get_trail_edge_material()
	_rock_material = MaterialFactory.get_mossy_rock_material()

	_foliage_dark_material = StandardMaterial3D.new()
	_foliage_dark_material.albedo_color = Color(0.056, 0.122, 0.094, 1.0)
	_foliage_dark_material.roughness = 0.90

	_foliage_deep_material = StandardMaterial3D.new()
	_foliage_deep_material.albedo_color = Color(0.038, 0.092, 0.074, 1.0)
	_foliage_deep_material.roughness = 0.92

	_bush_material = StandardMaterial3D.new()
	_bush_material.albedo_color = Color(0.048, 0.108, 0.078, 1.0)
	_bush_material.roughness = 0.93

	_fern_material = StandardMaterial3D.new()
	_fern_material.albedo_color = Color(0.065, 0.145, 0.092, 1.0)
	_fern_material.roughness = 0.85
	_fern_material.cull_mode = BaseMaterial3D.CULL_DISABLED

	_water_material = StandardMaterial3D.new()
	_water_material.albedo_color = Color(0.025, 0.082, 0.102, 0.90)
	_water_material.roughness = 0.14
	_water_material.metallic = 0.28
	_water_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	_trunk_mesh = CylinderMesh.new()
	_trunk_mesh.top_radius = 0.32
	_trunk_mesh.bottom_radius = 0.60
	_trunk_mesh.height = 1.0
	_trunk_mesh.radial_segments = 10
	_trunk_mesh.rings = 1

	_cone_mesh = CylinderMesh.new()
	_cone_mesh.top_radius = 0.04
	_cone_mesh.bottom_radius = 1.0
	_cone_mesh.height = 1.0
	_cone_mesh.radial_segments = 9
	_cone_mesh.rings = 1

	_sphere_mesh = SphereMesh.new()
	_sphere_mesh.radius = 1.0
	_sphere_mesh.height = 1.32
	_sphere_mesh.radial_segments = 9
	_sphere_mesh.rings = 6

	_root_mesh = CylinderMesh.new()
	_root_mesh.top_radius = 0.08
	_root_mesh.bottom_radius = 0.28
	_root_mesh.height = 1.0
	_root_mesh.radial_segments = 6
	_root_mesh.rings = 1

	_rock_mesh = SphereMesh.new()
	_rock_mesh.radius = 0.65
	_rock_mesh.height = 0.85
	_rock_mesh.radial_segments = 7
	_rock_mesh.rings = 4

	_log_mesh = CylinderMesh.new()
	_log_mesh.top_radius = 0.24
	_log_mesh.bottom_radius = 0.34
	_log_mesh.height = 3.8
	_log_mesh.radial_segments = 8
	_log_mesh.rings = 1

	# Pool de formas sem escala não-uniforme para zero warning no Jolt Physics.
	var radii: PackedFloat32Array = PackedFloat32Array([0.42, 0.56, 0.72])
	for r: float in radii:
		var shape := CylinderShape3D.new()
		shape.radius = r
		shape.height = 5.5
		_trunk_collision_shapes.append(shape)


func _generate_winding_trail_with_edges() -> void:
	var trail_container := Node3D.new()
	trail_container.name = "WindingTrail"
	add_child(trail_container)

	var step_z: float = 1.6
	var z: float = trail_start_z

	var center_mesh := BoxMesh.new()
	center_mesh.size = Vector3(trail_half_width * 1.9, 0.022, step_z * 1.38)
	center_mesh.material = _trail_material

	var edge_mesh := BoxMesh.new()
	edge_mesh.size = Vector3(0.72, 0.14, step_z * 1.42)
	edge_mesh.material = _trail_edge_material

	while z > trail_end_z:
		var next_z: float = z - step_z
		var x0: float = get_trail_center_x(z)
		var x1: float = get_trail_center_x(next_z)
		var mid := Vector3((x0 + x1) * 0.5, 0.011, (z + next_z) * 0.5)
		var angle: float = atan2(x1 - x0, next_z - z)
		var right_dir := Vector3(cos(angle), 0.0, -sin(angle))

		var seg := MeshInstance3D.new()
		seg.mesh = center_mesh
		seg.position = mid
		seg.rotation.y = angle
		seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		trail_container.add_child(seg)

		# Bordas elevadas de terra ladeando o trecho de mata da trilha.
		if z < -22.0:
			for side: int in [-1, 1]:
				var bank := MeshInstance3D.new()
				bank.mesh = edge_mesh
				bank.position = mid + right_dir * (float(side) * (trail_half_width + 0.25)) + Vector3(0.0, 0.04, 0.0)
				bank.rotation.y = angle
				bank.rotation.z = float(side) * -0.18
				bank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				trail_container.add_child(bank)

		z = next_z


func _generate_igarape() -> void:
	var creek := MeshInstance3D.new()
	creek.name = "Igarape"
	var creek_mesh := PlaneMesh.new()
	creek_mesh.size = Vector2(9.0, 44.0)
	creek_mesh.material = _water_material
	creek.mesh = creek_mesh
	creek.position = Vector3(24.5, 0.025, -24.0)
	creek.rotation.y = 0.14
	creek.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(creek)


func _generate_trail_border_canopy_and_bushes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = generation_seed + 101

	var border_container := Node3D.new()
	border_container.name = "TrailBorderVegetation"
	add_child(border_container)

	var idx: int = 0
	var z: float = -34.0
	while z > trail_end_z:
		var center_x: float = get_trail_center_x(z)

		for side: int in [-1, 1]:
			idx += 1
			var offset_x: float = float(side) * rng.randf_range(trail_half_width + 1.9, trail_half_width + 4.6)
			var pos := Vector2(center_x + offset_x, z + rng.randf_range(-1.2, 1.2))
			var giant_tree: StaticBody3D = _build_ancient_tree(rng, pos, idx, true)
			border_container.add_child(giant_tree)

			var bush_x: float = center_x + float(side) * rng.randf_range(trail_half_width + 0.65, trail_half_width + 2.1)
			var bush_pos := Vector3(bush_x, 0.0, z + rng.randf_range(-2.0, 2.0))
			border_container.add_child(_build_bush_cluster(rng, bush_pos))

		z -= 4.7


func _generate_surrounding_forest() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = generation_seed

	var trees_container := Node3D.new()
	trees_container.name = "ProceduralForest"
	add_child(trees_container)

	var placed_positions: Array[Vector2] = []
	var min_spacing_sq: float = min_tree_spacing * min_tree_spacing
	var max_attempts: int = tree_count * 14
	var attempts: int = 0

	while placed_positions.size() < tree_count and attempts < max_attempts:
		attempts += 1
		var candidate := Vector2(
			rng.randf_range(-forest_outer_radius, forest_outer_radius),
			rng.randf_range(-forest_outer_radius, forest_outer_radius)
		)

		if candidate.length() > forest_outer_radius:
			continue
		if _is_inside_village_trail_or_creek(candidate):
			continue

		var too_close: bool = false
		for existing: Vector2 in placed_positions:
			if existing.distance_squared_to(candidate) < min_spacing_sq:
				too_close = true
				break
		if too_close:
			continue

		placed_positions.append(candidate)
		var tree_node: StaticBody3D = _build_ancient_tree(rng, candidate, placed_positions.size(), false)
		trees_container.add_child(tree_node)

		if rng.randf() < 0.45:
			var bush_offset := Vector3(
				candidate.x + rng.randf_range(-1.9, 1.9),
				0.0,
				candidate.y + rng.randf_range(-1.9, 1.9)
			)
			trees_container.add_child(_build_bush_cluster(rng, bush_offset))


func _generate_ground_ferns_multimesh() -> void:
	# Samambaias e folhagem rasteira amazônica em MultiMeshInstance3D (1 único draw call).
	var fern_mesh := PrismMesh.new()
	fern_mesh.size = Vector3(0.55, 0.65, 0.08)
	fern_mesh.material = _fern_material

	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = fern_mesh
	multi.instance_count = fern_instance_count

	var rng := RandomNumberGenerator.new()
	rng.seed = generation_seed + 409

	var placed: int = 0
	var guard: int = 0
	while placed < fern_instance_count and guard < fern_instance_count * 6:
		guard += 1
		var x: float = rng.randf_range(-62.0, 62.0)
		var z: float = rng.randf_range(-88.0, 26.0)

		# Evita colocar samambaias no meio da estrada da vila ou dentro das casas.
		if absf(x) < 16.5 and z > -32.0 and z < 16.5:
			continue
		if z < -28.0 and z > -73.0 and absf(x - get_trail_center_x(z)) < trail_half_width - 0.1:
			continue
		if Vector2(x, z).distance_squared_to(Vector2(-3.8, -79.0)) < 48.0:
			continue

		var s: float = rng.randf_range(0.65, 1.45)
		var basis := Basis.IDENTITY
		basis = basis.rotated(Vector3.UP, rng.randf_range(0.0, TAU))
		basis = basis.rotated(Vector3.RIGHT, rng.randf_range(-0.35, 0.35))
		basis = basis.scaled(Vector3(s, s * rng.randf_range(0.8, 1.25), s))
		multi.set_instance_transform(placed, Transform3D(basis, Vector3(x, 0.22 * s, z)))
		placed += 1

	multi.visible_instance_count = placed
	var ferns_node := MultiMeshInstance3D.new()
	ferns_node.name = "GroundFerns"
	ferns_node.multimesh = multi
	ferns_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ferns_node)


func _generate_mossy_rocks_and_fallen_logs() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = generation_seed + 777

	var props_container := Node3D.new()
	props_container.name = "ForestFloorProps"
	add_child(props_container)

	# Pedras com musgo margeando a trilha, o igarapé e a clareira da vila.
	for i: int in range(rock_count):
		var z: float = rng.randf_range(-74.0, 10.0)
		var x: float = 0.0
		if i % 3 == 0:
			# Perto da margem do igarapé.
			x = rng.randf_range(16.5, 21.5)
			z = rng.randf_range(-40.0, -6.0)
		else:
			var side: float = -1.0 if (i % 2 == 0) else 1.0
			x = get_trail_center_x(z) + side * rng.randf_range(trail_half_width + 0.8, trail_half_width + 6.5)

		if absf(x) < 15.5 and z > -31.0 and z < 16.0:
			continue

		var rock := MeshInstance3D.new()
		rock.mesh = _rock_mesh
		rock.material_override = _rock_material
		var sx: float = rng.randf_range(0.7, 1.8)
		var sy: float = rng.randf_range(0.45, 1.1)
		var sz: float = rng.randf_range(0.7, 1.6)
		rock.position = Vector3(x, sy * 0.25, z)
		rock.rotation = Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(0.0, TAU), rng.randf_range(-0.2, 0.2))
		rock.scale = Vector3(sx, sy, sz)
		rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		props_container.add_child(rock)

	# Troncos caídos com musgo ladeando a trilha na floresta.
	for j: int in range(fallen_log_count):
		var z_log: float = rng.randf_range(-70.0, -32.0)
		var side: float = -1.0 if (j % 2 == 0) else 1.0
		var x_log: float = get_trail_center_x(z_log) + side * rng.randf_range(trail_half_width + 2.0, trail_half_width + 7.5)

		var log_mesh := MeshInstance3D.new()
		log_mesh.mesh = _log_mesh
		log_mesh.material_override = _bark_moss_material
		var len_scale: float = rng.randf_range(0.75, 1.35)
		log_mesh.position = Vector3(x_log, 0.22, z_log)
		log_mesh.rotation = Vector3(PI * 0.5, rng.randf_range(0.0, TAU), rng.randf_range(-0.08, 0.08))
		log_mesh.scale = Vector3(rng.randf_range(0.85, 1.25), len_scale, rng.randf_range(0.85, 1.25))
		props_container.add_child(log_mesh)


func _is_inside_village_trail_or_creek(pos: Vector2) -> bool:
	if absf(pos.x) < village_half_width and pos.y > village_z_min and pos.y < village_z_max:
		return true

	if pos.y <= village_z_min and pos.y >= trail_end_z - 4.0:
		var trail_x: float = get_trail_center_x(pos.y)
		if absf(pos.x - trail_x) < trail_half_width + 3.4:
			return true

	if pos.x > 19.0 and pos.x < 30.0 and pos.y > -46.0 and pos.y < -2.0:
		return true

	if pos.distance_squared_to(Vector2(-11.0, -44.0)) < 6.25:
		return true

	# Clareira da Capela Abandonada no fim da trilha (-3.8, -79.0).
	if pos.distance_squared_to(Vector2(-3.8, -79.0)) < 169.0:
		return true

	return false


func _build_ancient_tree(
	rng: RandomNumberGenerator,
	pos_2d: Vector2,
	index: int,
	is_tunnel_giant: bool
) -> StaticBody3D:
	var tree := StaticBody3D.new()
	tree.name = "AncientTree_%03d" % index
	tree.position = Vector3(pos_2d.x, 0.0, pos_2d.y)
	# Leve inclinação natural orgânica dos troncos amazônicos.
	tree.rotation = Vector3(
		rng.randf_range(-0.065, 0.065),
		rng.randf_range(0.0, TAU),
		rng.randf_range(-0.065, 0.065)
	)

	var trunk_height: float = (
		rng.randf_range(11.0, 17.5) if is_tunnel_giant else rng.randf_range(8.5, 15.5)
	)
	var trunk_width: float = (
		rng.randf_range(1.15, 1.85) if is_tunnel_giant else rng.randf_range(0.9, 1.6)
	)

	var collision := CollisionShape3D.new()
	var shape_idx: int = 0 if trunk_width < 1.15 else (1 if trunk_width < 1.45 else 2)
	collision.shape = _trunk_collision_shapes[shape_idx]
	collision.position = Vector3(0.0, 2.75, 0.0)
	tree.add_child(collision)

	var trunk := MeshInstance3D.new()
	trunk.mesh = _trunk_mesh
	trunk.material_override = _bark_material if (index % 3 != 0) else _bark_moss_material
	trunk.position = Vector3(0.0, trunk_height * 0.5, 0.0)
	trunk.scale = Vector3(trunk_width, trunk_height, trunk_width)
	tree.add_child(trunk)

	# Raízes sapopembas alargadas na base do tronco.
	var root_count: int = 5 if is_tunnel_giant else 4
	for r: int in range(root_count):
		var root_angle: float = (TAU / float(root_count)) * float(r) + rng.randf_range(-0.35, 0.35)
		var root_len: float = rng.randf_range(1.4, 2.7)
		var root_mesh := MeshInstance3D.new()
		root_mesh.mesh = _root_mesh
		root_mesh.material_override = _bark_moss_material
		root_mesh.position = Vector3(
			cos(root_angle) * (0.42 * trunk_width + root_len * 0.32),
			0.4,
			sin(root_angle) * (0.42 * trunk_width + root_len * 0.32)
		)
		root_mesh.rotation = Vector3(
			sin(root_angle) * 0.92,
			-root_angle,
			-cos(root_angle) * 0.92
		)
		root_mesh.scale = Vector3(trunk_width * 0.8, root_len, trunk_width * 0.8)
		root_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tree.add_child(root_mesh)

	var canopy_mat: StandardMaterial3D = (
		_foliage_dark_material if (index % 2 == 0) else _foliage_deep_material
	)
	var use_tropical_canopy: bool = is_tunnel_giant or rng.randf() < 0.65

	if use_tropical_canopy:
		var crown_radius: float = (
			rng.randf_range(3.9, 5.6) if is_tunnel_giant else rng.randf_range(2.8, 4.6)
		)
		var crown_main := MeshInstance3D.new()
		crown_main.mesh = _sphere_mesh
		crown_main.material_override = canopy_mat
		crown_main.position = Vector3(0.0, trunk_height + 0.35, 0.0)
		crown_main.scale = Vector3(crown_radius, crown_radius * 0.62, crown_radius)
		tree.add_child(crown_main)

		# 3 camadas irregulares de folhagem para silhueta amazônica orgânica.
		for c: int in range(3):
			var c_angle: float = (TAU / 3.0) * float(c) + rng.randf_range(-0.4, 0.4)
			var crown_sub := MeshInstance3D.new()
			crown_sub.mesh = _sphere_mesh
			crown_sub.material_override = _foliage_deep_material if (c % 2 == 0) else _foliage_dark_material
			crown_sub.position = Vector3(
				cos(c_angle) * crown_radius * rng.randf_range(0.35, 0.58),
				trunk_height - 0.85 + float(c) * 0.95,
				sin(c_angle) * crown_radius * rng.randf_range(0.35, 0.58)
			)
			var sub_r: float = crown_radius * rng.randf_range(0.58, 0.78)
			crown_sub.scale = Vector3(sub_r, sub_r * 0.55, sub_r)
			tree.add_child(crown_sub)
	else:
		var lower_radius: float = rng.randf_range(2.6, 4.1)
		var lower_height: float = rng.randf_range(4.4, 6.4)

		var cone_bottom := MeshInstance3D.new()
		cone_bottom.mesh = _cone_mesh
		cone_bottom.material_override = canopy_mat
		cone_bottom.position = Vector3(0.0, trunk_height - 1.1, 0.0)
		cone_bottom.scale = Vector3(lower_radius, lower_height, lower_radius)
		tree.add_child(cone_bottom)

		var cone_mid := MeshInstance3D.new()
		cone_mid.mesh = _cone_mesh
		cone_mid.material_override = _foliage_deep_material
		cone_mid.position = Vector3(0.0, trunk_height + lower_height * 0.28, 0.0)
		cone_mid.scale = Vector3(lower_radius * 0.80, lower_height * 0.82, lower_radius * 0.80)
		tree.add_child(cone_mid)

		var cone_top := MeshInstance3D.new()
		cone_top.mesh = _cone_mesh
		cone_top.material_override = canopy_mat
		cone_top.position = Vector3(0.0, trunk_height + lower_height * 0.62, 0.0)
		cone_top.scale = Vector3(lower_radius * 0.55, lower_height * 0.65, lower_radius * 0.55)
		tree.add_child(cone_top)

	return tree


func _build_bush_cluster(rng: RandomNumberGenerator, pos: Vector3) -> Node3D:
	var bush := Node3D.new()
	bush.position = pos

	var count: int = rng.randi_range(2, 3)
	for i: int in range(count):
		var part := MeshInstance3D.new()
		part.mesh = _sphere_mesh
		part.material_override = _bush_material
		var r: float = rng.randf_range(0.55, 1.05)
		part.position = Vector3(
			rng.randf_range(-0.45, 0.45),
			r * 0.42,
			rng.randf_range(-0.45, 0.45)
		)
		part.scale = Vector3(r * 1.15, r * 0.65, r * 1.15)
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bush.add_child(part)

	return bush


func _create_fireflies() -> void:
	var fireflies := GPUParticles3D.new()
	fireflies.name = "Fireflies"
	fireflies.position = Vector3(0.0, 2.5, -18.0)
	fireflies.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fireflies.amount = firefly_count
	fireflies.lifetime = 6.5
	fireflies.preprocess = 6.5
	fireflies.explosiveness = 0.0
	fireflies.randomness = 0.65
	fireflies.visibility_aabb = AABB(Vector3(-82.0, -5.0, -82.0), Vector3(164.0, 14.0, 164.0))

	var process_mat := ParticleProcessMaterial.new()
	process_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process_mat.emission_box_extents = Vector3(64.0, 2.2, 64.0)
	process_mat.gravity = Vector3.ZERO
	process_mat.direction = Vector3(0.0, 0.25, 0.0)
	process_mat.spread = 180.0
	process_mat.initial_velocity_min = 0.12
	process_mat.initial_velocity_max = 0.42
	process_mat.turbulence_enabled = true
	process_mat.turbulence_noise_strength = 0.45
	process_mat.turbulence_noise_scale = 2.4
	process_mat.scale_min = 0.65
	process_mat.scale_max = 1.25

	var life_curve := Curve.new()
	life_curve.add_point(Vector2(0.0, 0.0))
	life_curve.add_point(Vector2(0.22, 1.0))
	life_curve.add_point(Vector2(0.55, 0.45))
	life_curve.add_point(Vector2(0.78, 1.0))
	life_curve.add_point(Vector2(1.0, 0.0))

	var curve_tex := CurveTexture.new()
	curve_tex.curve = life_curve
	process_mat.scale_curve = curve_tex

	var firefly_mat := StandardMaterial3D.new()
	firefly_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	firefly_mat.albedo_color = Color(0.78, 1.0, 0.56, 1.0)
	firefly_mat.emission_enabled = true
	firefly_mat.emission = Color(0.68, 1.0, 0.42, 1.0)
	firefly_mat.emission_energy_multiplier = 2.6

	var firefly_mesh := SphereMesh.new()
	firefly_mesh.radius = 0.032
	firefly_mesh.height = 0.064
	firefly_mesh.radial_segments = 6
	firefly_mesh.rings = 4
	firefly_mesh.material = firefly_mat

	fireflies.process_material = process_mat
	fireflies.draw_pass_1 = firefly_mesh
	add_child(fireflies)
