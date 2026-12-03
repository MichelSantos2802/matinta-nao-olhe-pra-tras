extends Node3D
class_name VillageDetailBuilder

## Constrói o detalhamento realista de São Miguel do Baixo:
## - Rua de piçarra com trilhos de roda, valas, cascalho e poças refletivas (roughness 0.08).
## - Postes de madeira com fios caídos em catenária, luminárias mortas e um fio partido faiscando.
## - Placa de madeira "SÃO MIGUEL DO BAIXO", cercas de estacas, lenha, canoas, tambores,
##   potes de barro, bancos, mato de beira de estrada (MultiMesh) e interiores detalhados.

var _wood_dark: StandardMaterial3D
var _wood_aged: StandardMaterial3D
var _wood_floor: StandardMaterial3D
var _rust_mat: StandardMaterial3D
var _pot_mat: StandardMaterial3D
var _puddle_mat: StandardMaterial3D
var _picarra_mat: StandardMaterial3D
var _ditch_mat: StandardMaterial3D
var _cable_mat: StandardMaterial3D
var _glass_dead_mat: StandardMaterial3D
var _glass_bottle_mat: StandardMaterial3D
var _plant_mat: StandardMaterial3D
var _fabric_cream: StandardMaterial3D
var _fabric_red: StandardMaterial3D
var _sack_mat: StandardMaterial3D
var _scratch_mat: StandardMaterial3D

var _spark_light: OmniLight3D = null
var _spark_particles: GPUParticles3D = null
var _dangling_wire: Node3D = null
var _spark_audio: AudioStreamPlayer3D = null
var _spark_time: float = 0.0
var _next_spark_burst: float = 2.5

# Recursos compartilhados (Mesh e Shape3D) para evitar alocações duplicadas na inicialização.
var _log_mesh: CylinderMesh
var _bench_seat_mesh: BoxMesh
var _bench_leg_mesh: BoxMesh
var _bench_shape: BoxShape3D
var _drum_mesh: CylinderMesh
var _drum_shape: CylinderShape3D
var _pot_belly_mesh: SphereMesh
var _pot_neck_mesh: CylinderMesh
var _rafter_mesh: BoxMesh
var _hanging_cord_mesh: CylinderMesh
var _hanging_basket_mesh: CylinderMesh
var _hanging_leaves_mesh: SphereMesh
var _chair_seat_mesh: BoxMesh
var _chair_back_mesh: BoxMesh
var _chair_leg_mesh: BoxMesh
var _bottle_mesh: CylinderMesh
var _scratch_mark_mesh: BoxMesh
var _sack_mesh: CapsuleMesh
var _oar_mesh: BoxMesh
var _fence_rail_unit_mesh: BoxMesh
var _fence_shape_cache: Dictionary = {}


func build_all(village_root: Node3D) -> void:
	_init_materials()
	_init_shared_geometry()
	_build_picarra_road_and_drainage()
	_build_blackout_utility_poles()
	_build_village_entrance_sign()
	_build_wooden_yard_fences()

	# Mobília da Casa da Avó no frame 0 (onde Caio desperta); restante no frame seguinte para zero stall.
	if village_root != null:
		var grandma: Node = village_root.get_node_or_null("House_Grandma")
		if grandma is Node3D:
			_furnish_grandma_house(grandma as Node3D)

	call_deferred("_build_deferred_village_details", village_root)


func _build_deferred_village_details(village_root: Node3D) -> void:
	if not is_inside_tree():
		return
	_build_rural_street_props()
	_build_roadside_weeds_multimesh()
	if village_root != null:
		_build_houses_exterior_and_interior_details(village_root)


func _process(delta: float) -> void:
	_spark_time += delta

	if _dangling_wire != null:
		_dangling_wire.rotation.z = sin(_spark_time * 2.1) * 0.14
		_dangling_wire.rotation.x = cos(_spark_time * 1.6) * 0.08

	if _spark_light != null:
		_next_spark_burst -= delta
		if _next_spark_burst <= 0.0:
			_next_spark_burst = randf_range(2.8, 6.2)
			if _spark_particles != null:
				_spark_particles.restart()
				_spark_particles.emitting = true
			if _spark_audio != null:
				_spark_audio.pitch_scale = randf_range(0.88, 1.15)
				_spark_audio.play()
			_spark_light.light_energy = 2.6
		else:
			var hum_flicker: float = 0.22 + 0.14 * sin(_spark_time * 23.0) * sin(_spark_time * 7.5)
			_spark_light.light_energy = lerpf(_spark_light.light_energy, maxf(0.08, hum_flicker), clampf(delta * 10.0, 0.0, 1.0))


func _init_materials() -> void:
	_wood_aged = MaterialFactory.get_aged_wood_material(0)
	_wood_dark = MaterialFactory.get_aged_wood_material(1)
	_wood_floor = MaterialFactory.get_aged_wood_material(2)
	_rust_mat = MaterialFactory.get_rusted_metal_material()
	_pot_mat = MaterialFactory.get_terracotta_pot_material()
	_puddle_mat = MaterialFactory.get_puddle_material()
	_picarra_mat = MaterialFactory.get_picarra_road_material()
	_ditch_mat = MaterialFactory.get_trail_edge_material()
	_fabric_cream = MaterialFactory.get_fabric_material(Color(0.58, 0.53, 0.44, 1.0))
	_fabric_red = MaterialFactory.get_fabric_material(Color(0.36, 0.12, 0.10, 1.0))
	_sack_mat = MaterialFactory.get_fabric_material(Color(0.46, 0.39, 0.28, 1.0))

	_cable_mat = StandardMaterial3D.new()
	_cable_mat.albedo_color = Color(0.03, 0.032, 0.036, 1.0)
	_cable_mat.roughness = 0.72

	_glass_dead_mat = StandardMaterial3D.new()
	_glass_dead_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass_dead_mat.albedo_color = Color(0.42, 0.48, 0.52, 0.38)
	_glass_dead_mat.roughness = 0.18

	_glass_bottle_mat = StandardMaterial3D.new()
	_glass_bottle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass_bottle_mat.albedo_color = Color(0.14, 0.32, 0.18, 0.82)
	_glass_bottle_mat.roughness = 0.16

	_plant_mat = StandardMaterial3D.new()
	_plant_mat.albedo_color = Color(0.06, 0.15, 0.085, 1.0)
	_plant_mat.roughness = 0.86
	_plant_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_scratch_mat = StandardMaterial3D.new()
	_scratch_mat.albedo_color = Color(0.05, 0.012, 0.01, 1.0)
	_scratch_mat.roughness = 0.98


func _init_shared_geometry() -> void:
	_log_mesh = CylinderMesh.new()
	_log_mesh.top_radius = 0.075
	_log_mesh.bottom_radius = 0.085
	_log_mesh.height = 0.85
	_log_mesh.radial_segments = 6
	_log_mesh.material = _wood_dark

	_bench_seat_mesh = BoxMesh.new()
	_bench_seat_mesh.size = Vector3(1.45, 0.07, 0.38)
	_bench_seat_mesh.material = _wood_aged

	_bench_leg_mesh = BoxMesh.new()
	_bench_leg_mesh.size = Vector3(0.1, 0.42, 0.34)
	_bench_leg_mesh.material = _wood_dark

	_bench_shape = BoxShape3D.new()
	_bench_shape.size = Vector3(1.45, 0.48, 0.42)

	_drum_mesh = CylinderMesh.new()
	_drum_mesh.top_radius = 0.29
	_drum_mesh.bottom_radius = 0.29
	_drum_mesh.height = 0.88
	_drum_mesh.radial_segments = 10
	_drum_mesh.material = _rust_mat

	_drum_shape = CylinderShape3D.new()
	_drum_shape.radius = 0.3
	_drum_shape.height = 0.88

	_pot_belly_mesh = SphereMesh.new()
	_pot_belly_mesh.radius = 0.21
	_pot_belly_mesh.height = 0.42
	_pot_belly_mesh.radial_segments = 8
	_pot_belly_mesh.rings = 5
	_pot_belly_mesh.material = _pot_mat

	_pot_neck_mesh = CylinderMesh.new()
	_pot_neck_mesh.top_radius = 0.13
	_pot_neck_mesh.bottom_radius = 0.11
	_pot_neck_mesh.height = 0.14
	_pot_neck_mesh.radial_segments = 8
	_pot_neck_mesh.material = _pot_mat

	_rafter_mesh = BoxMesh.new()
	_rafter_mesh.size = Vector3(0.09, 0.12, 0.55)
	_rafter_mesh.material = _wood_dark

	_hanging_cord_mesh = CylinderMesh.new()
	_hanging_cord_mesh.top_radius = 0.01
	_hanging_cord_mesh.bottom_radius = 0.01
	_hanging_cord_mesh.height = 0.45
	_hanging_cord_mesh.radial_segments = 4
	_hanging_cord_mesh.material = _cable_mat

	_hanging_basket_mesh = CylinderMesh.new()
	_hanging_basket_mesh.top_radius = 0.18
	_hanging_basket_mesh.bottom_radius = 0.12
	_hanging_basket_mesh.height = 0.18
	_hanging_basket_mesh.radial_segments = 8
	_hanging_basket_mesh.material = _pot_mat

	_hanging_leaves_mesh = SphereMesh.new()
	_hanging_leaves_mesh.radius = 0.22
	_hanging_leaves_mesh.height = 0.28
	_hanging_leaves_mesh.radial_segments = 6
	_hanging_leaves_mesh.rings = 4
	_hanging_leaves_mesh.material = _plant_mat

	_chair_seat_mesh = BoxMesh.new()
	_chair_seat_mesh.size = Vector3(0.46, 0.06, 0.46)
	_chair_seat_mesh.material = _wood_aged

	_chair_back_mesh = BoxMesh.new()
	_chair_back_mesh.size = Vector3(0.46, 0.48, 0.05)
	_chair_back_mesh.material = _wood_dark

	_chair_leg_mesh = BoxMesh.new()
	_chair_leg_mesh.size = Vector3(0.05, 0.46, 0.05)
	_chair_leg_mesh.material = _wood_dark

	_bottle_mesh = CylinderMesh.new()
	_bottle_mesh.top_radius = 0.025
	_bottle_mesh.bottom_radius = 0.045
	_bottle_mesh.height = 0.26
	_bottle_mesh.radial_segments = 8
	_bottle_mesh.material = _glass_bottle_mat

	_scratch_mark_mesh = BoxMesh.new()
	_scratch_mark_mesh.size = Vector3(0.02, 0.65, 0.03)
	_scratch_mark_mesh.material = _scratch_mat

	_sack_mesh = CapsuleMesh.new()
	_sack_mesh.radius = 0.24
	_sack_mesh.height = 0.72
	_sack_mesh.radial_segments = 8
	_sack_mesh.rings = 4
	_sack_mesh.material = _sack_mat

	_oar_mesh = BoxMesh.new()
	_oar_mesh.size = Vector3(0.14, 1.85, 0.04)
	_oar_mesh.material = _wood_aged

	_fence_rail_unit_mesh = BoxMesh.new()
	_fence_rail_unit_mesh.size = Vector3(0.05, 0.08, 1.0)
	_fence_rail_unit_mesh.material = _wood_dark


func _get_shared_fence_shape(span: float) -> BoxShape3D:
	var key: int = int(round(span * 10.0))
	if _fence_shape_cache.has(key):
		return _fence_shape_cache[key] as BoxShape3D
	var box_col := BoxShape3D.new()
	box_col.size = Vector3(0.22, 1.15, span)
	_fence_shape_cache[key] = box_col
	return box_col


# ==============================================================================
# 1. RUA DE PIÇARRA, TRILHOS DE RODA, VALAS, CASCALHO E POÇAS REFLETIVAS
# ==============================================================================
func _build_picarra_road_and_drainage() -> void:
	var road_root := Node3D.new()
	road_root.name = "VillagePicarraRoad"
	add_child(road_root)

	var step_z: float = 2.0
	var z: float = 9.0

	var road_seg := BoxMesh.new()
	road_seg.size = Vector3(5.6, 0.028, step_z * 1.22)
	road_seg.material = _picarra_mat

	var rut_mat := StandardMaterial3D.new()
	rut_mat.albedo_color = Color(0.095, 0.060, 0.038, 1.0)
	rut_mat.roughness = 0.52
	var rut_mesh := BoxMesh.new()
	rut_mesh.size = Vector3(0.42, 0.014, step_z * 1.24)
	rut_mesh.material = rut_mat

	var ditch_mesh := BoxMesh.new()
	ditch_mesh.size = Vector3(0.68, 0.018, step_z * 1.25)
	ditch_mesh.material = _ditch_mat

	var berm_mesh := BoxMesh.new()
	berm_mesh.size = Vector3(0.55, 0.13, step_z * 1.25)
	berm_mesh.material = _ditch_mat

	while z > -35.0:
		var next_z: float = z - step_z
		var x0: float = ForestGenerator.get_trail_center_x(z)
		var x1: float = ForestGenerator.get_trail_center_x(next_z)
		var mid := Vector3((x0 + x1) * 0.5, 0.014, (z + next_z) * 0.5)
		var angle: float = atan2(x1 - x0, next_z - z)
		var right := Vector3(cos(angle), 0.0, -sin(angle))

		var seg := MeshInstance3D.new()
		seg.mesh = road_seg
		seg.position = mid
		seg.rotation.y = angle
		seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		road_root.add_child(seg)

		# Marcas sutis de trilhos de roda (wheel ruts).
		for side: float in [-1.05, 1.05]:
			var rut := MeshInstance3D.new()
			rut.mesh = rut_mesh
			rut.position = mid + right * side + Vector3(0.0, 0.012, 0.0)
			rut.rotation.y = angle
			rut.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			road_root.add_child(rut)

		# Valas rasas de chuva e barrancos baixos nas duas margens da rua.
		for side: float in [-1.0, 1.0]:
			var ditch := MeshInstance3D.new()
			ditch.mesh = ditch_mesh
			ditch.position = mid + right * (side * 3.15) + Vector3(0.0, 0.005, 0.0)
			ditch.rotation.y = angle
			ditch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			road_root.add_child(ditch)

			var berm := MeshInstance3D.new()
			berm.mesh = berm_mesh
			berm.position = mid + right * (side * 3.68) + Vector3(0.0, 0.045, 0.0)
			berm.rotation.y = angle
			berm.rotation.z = -side * 0.16
			berm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			road_root.add_child(berm)

		z = next_z

	# Poças de água lamacenta refletivas (roughness = 0.08) ao longo da rua e valas.
	var rng := RandomNumberGenerator.new()
	rng.seed = 40702
	var puddle_mesh := CylinderMesh.new()
	puddle_mesh.top_radius = 1.0
	puddle_mesh.bottom_radius = 1.0
	puddle_mesh.height = 0.012
	puddle_mesh.radial_segments = 12
	puddle_mesh.material = _puddle_mat

	var puddle_positions: Array[Vector3] = [
		Vector3(-1.1, 0.032, 6.2),
		Vector3(2.9, 0.028, 3.5),
		Vector3(-3.0, 0.028, 1.0),
		Vector3(1.05, 0.032, -1.2),
		Vector3(-1.2, 0.032, -4.6),
		Vector3(3.1, 0.028, -7.8),
		Vector3(-0.95, 0.032, -10.5),
		Vector3(-3.15, 0.028, -13.2),
		Vector3(1.1, 0.032, -16.8),
		Vector3(-1.15, 0.032, -20.0),
		Vector3(3.0, 0.028, -22.8),
		Vector3(-1.0, 0.032, -26.4),
		Vector3(1.2, 0.032, -30.5),
		Vector3(-2.8, 0.028, -33.2),
	]
	for p_pos: Vector3 in puddle_positions:
		var puddle := MeshInstance3D.new()
		puddle.mesh = puddle_mesh
		puddle.position = p_pos
		puddle.rotation.y = rng.randf_range(0.0, TAU)
		puddle.scale = Vector3(rng.randf_range(0.55, 1.15), 1.0, rng.randf_range(0.9, 2.0))
		puddle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		road_root.add_child(puddle)

	# Manchas de cascalho solto nas margens e acessos das casas.
	var gravel_mat := StandardMaterial3D.new()
	gravel_mat.albedo_color = Color(0.24, 0.22, 0.19, 1.0)
	gravel_mat.roughness = 0.92
	var pebble_mesh := SphereMesh.new()
	pebble_mesh.radius = 0.07
	pebble_mesh.height = 0.07
	pebble_mesh.radial_segments = 5
	pebble_mesh.rings = 3
	pebble_mesh.material = gravel_mat

	var gravel_mm := MultiMesh.new()
	gravel_mm.transform_format = MultiMesh.TRANSFORM_3D
	gravel_mm.mesh = pebble_mesh
	gravel_mm.instance_count = 160
	for i: int in range(160):
		var gz: float = rng.randf_range(-34.0, 8.5)
		var side: float = -1.0 if (i % 2 == 0) else 1.0
		var gx: float = ForestGenerator.get_trail_center_x(gz) + side * rng.randf_range(1.6, 3.4)
		var s: float = rng.randf_range(0.55, 1.55)
		var b := Basis.IDENTITY.rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s * 0.45, s))
		gravel_mm.set_instance_transform(i, Transform3D(b, Vector3(gx, 0.025, gz)))

	var gravel_node := MultiMeshInstance3D.new()
	gravel_node.name = "RoadGravel"
	gravel_node.multimesh = gravel_mm
	gravel_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	road_root.add_child(gravel_node)


# ==============================================================================
# 2. INFRAESTRUTURA DE APAGÃO: POSTES DE MADEIRA, FIOS CAÍDOS E LUMINÁRIA FAISCANDO
# ==============================================================================
func _build_blackout_utility_poles() -> void:
	var infra_root := Node3D.new()
	infra_root.name = "BlackoutUtilityPoles"
	add_child(infra_root)

	var pole_positions: Array[Vector3] = [
		Vector3(-4.3, 0.0, 5.8),   # Poste da entrada com fio partido faiscando!
		Vector3(4.3, 0.0, -3.5),
		Vector3(-4.4, 0.0, -11.5),
		Vector3(4.4, 0.0, -20.5),
		Vector3(-4.3, 0.0, -29.5),
	]

	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.11
	pole_mesh.bottom_radius = 0.16
	pole_mesh.height = 6.2
	pole_mesh.radial_segments = 8
	pole_mesh.material = _wood_dark

	var pole_shape := CylinderShape3D.new()
	pole_shape.radius = 0.16
	pole_shape.height = 6.2

	var crossarm_mesh := BoxMesh.new()
	crossarm_mesh.size = Vector3(1.5, 0.11, 0.11)
	crossarm_mesh.material = _wood_aged

	var insulator_mesh := CylinderMesh.new()
	insulator_mesh.top_radius = 0.035
	insulator_mesh.bottom_radius = 0.045
	insulator_mesh.height = 0.12
	insulator_mesh.radial_segments = 6

	var lamp_arm_mesh := CylinderMesh.new()
	lamp_arm_mesh.top_radius = 0.022
	lamp_arm_mesh.bottom_radius = 0.028
	lamp_arm_mesh.height = 1.15
	lamp_arm_mesh.radial_segments = 6
	lamp_arm_mesh.material = _rust_mat

	var lamp_hood_mesh := CylinderMesh.new()
	lamp_hood_mesh.top_radius = 0.06
	lamp_hood_mesh.bottom_radius = 0.22
	lamp_hood_mesh.height = 0.16
	lamp_hood_mesh.radial_segments = 8
	lamp_hood_mesh.material = _rust_mat

	var broken_bulb_mesh := SphereMesh.new()
	broken_bulb_mesh.radius = 0.07
	broken_bulb_mesh.height = 0.14
	broken_bulb_mesh.radial_segments = 6
	broken_bulb_mesh.rings = 4
	broken_bulb_mesh.material = _glass_dead_mat

	var wire_anchors_left: Array[Vector3] = []
	var wire_anchors_right: Array[Vector3] = []

	for idx: int in range(pole_positions.size()):
		var pos: Vector3 = pole_positions[idx]
		var pole := StaticBody3D.new()
		pole.name = "UtilityPole_%d" % (idx + 1)
		pole.position = pos
		# Leve inclinação rústica nos postes de madeira.
		pole.rotation = Vector3(0.02 if (idx % 2 == 0) else -0.025, 0.0, 0.03 if pos.x < 0.0 else -0.03)
		infra_root.add_child(pole)

		var col := CollisionShape3D.new()
		col.shape = pole_shape
		col.position = Vector3(0.0, 3.1, 0.0)
		pole.add_child(col)

		var trunk := MeshInstance3D.new()
		trunk.mesh = pole_mesh
		trunk.position = Vector3(0.0, 3.1, 0.0)
		pole.add_child(trunk)

		var arm := MeshInstance3D.new()
		arm.mesh = crossarm_mesh
		arm.position = Vector3(0.0, 5.7, 0.0)
		pole.add_child(arm)

		for ins_x: float in [-0.58, 0.58]:
			var ins := MeshInstance3D.new()
			ins.mesh = insulator_mesh
			ins.position = Vector3(ins_x, 5.8, 0.0)
			pole.add_child(ins)

		# Braço metálico enferrujado e luminária de rua quebrada apontando para o centro da rua.
		var toward_street: float = 1.0 if pos.x < 0.0 else -1.0
		var lamp_arm := MeshInstance3D.new()
		lamp_arm.mesh = lamp_arm_mesh
		lamp_arm.position = Vector3(toward_street * 0.48, 5.25, 0.0)
		lamp_arm.rotation.z = -toward_street * 1.18
		pole.add_child(lamp_arm)

		var hood := MeshInstance3D.new()
		hood.mesh = lamp_hood_mesh
		hood.position = Vector3(toward_street * 0.98, 5.38, 0.0)
		pole.add_child(hood)

		var bulb := MeshInstance3D.new()
		bulb.mesh = broken_bulb_mesh
		bulb.position = Vector3(toward_street * 0.98, 5.25, 0.0)
		pole.add_child(bulb)

		wire_anchors_left.append(pos + Vector3(-0.58, 5.82, 0.0))
		wire_anchors_right.append(pos + Vector3(0.58, 5.82, 0.0))

		# Poste da entrada (idx == 0): fio partido pendurado com faíscas e luz fraca piscando!
		if idx == 0:
			_add_sparking_broken_wire(pole, Vector3(0.55, 5.65, 0.0))

	# Fios elétricos pretos em curva catenária entre os postes.
	for i: int in range(pole_positions.size() - 1):
		_create_catenary_wire(infra_root, wire_anchors_left[i], wire_anchors_left[i + 1], 0.72)
		_create_catenary_wire(infra_root, wire_anchors_right[i], wire_anchors_right[i + 1], 0.88)


func _create_catenary_wire(parent: Node3D, start_pt: Vector3, end_pt: Vector3, sag: float) -> void:
	var segments: int = 8
	var seg_mesh := CylinderMesh.new()
	seg_mesh.top_radius = 0.015
	seg_mesh.bottom_radius = 0.015
	seg_mesh.height = 1.0
	seg_mesh.radial_segments = 4
	seg_mesh.material = _cable_mat

	for s: int in range(segments):
		var t0: float = float(s) / float(segments)
		var t1: float = float(s + 1) / float(segments)
		var p0: Vector3 = start_pt.lerp(end_pt, t0) - Vector3(0.0, sag * 4.0 * t0 * (1.0 - t0), 0.0)
		var p1: Vector3 = start_pt.lerp(end_pt, t1) - Vector3(0.0, sag * 4.0 * t1 * (1.0 - t1), 0.0)
		var diff: Vector3 = p1 - p0
		var seg_len: float = diff.length()
		if seg_len < 0.001:
			continue

		var wire := MeshInstance3D.new()
		wire.mesh = seg_mesh
		wire.position = (p0 + p1) * 0.5
		wire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		var up_dir: Vector3 = diff / seg_len
		var ref_vec: Vector3 = Vector3.FORWARD if absf(up_dir.dot(Vector3.UP)) > 0.95 else Vector3.UP
		var x_axis: Vector3 = ref_vec.cross(up_dir).normalized()
		var z_axis: Vector3 = up_dir.cross(x_axis).normalized()
		wire.basis = Basis(x_axis, up_dir * seg_len, z_axis)
		parent.add_child(wire)


func _add_sparking_broken_wire(pole: Node3D, attach_local: Vector3) -> void:
	_dangling_wire = Node3D.new()
	_dangling_wire.name = "DanglingSparkWire"
	_dangling_wire.position = attach_local
	pole.add_child(_dangling_wire)

	var wire_mesh := CylinderMesh.new()
	wire_mesh.top_radius = 0.016
	wire_mesh.bottom_radius = 0.014
	wire_mesh.height = 2.65
	wire_mesh.radial_segments = 5
	wire_mesh.material = _cable_mat

	var wire_vis := MeshInstance3D.new()
	wire_vis.mesh = wire_mesh
	wire_vis.position = Vector3(0.0, -1.32, 0.0)
	_dangling_wire.add_child(wire_vis)

	_spark_light = OmniLight3D.new()
	_spark_light.name = "SparkLight"
	_spark_light.position = Vector3(0.0, -2.62, 0.0)
	_spark_light.light_color = Color(0.75, 0.88, 1.0, 1.0)
	_spark_light.light_energy = 0.25
	_spark_light.omni_range = 7.5
	_spark_light.omni_attenuation = 1.4
	_dangling_wire.add_child(_spark_light)

	_spark_particles = GPUParticles3D.new()
	_spark_particles.name = "ElectricSparks"
	_spark_particles.position = Vector3(0.0, -2.62, 0.0)
	_spark_particles.emitting = false
	_spark_particles.one_shot = true
	_spark_particles.explosiveness = 0.92
	_spark_particles.amount = 14
	_spark_particles.lifetime = 0.45
	_spark_particles.visibility_aabb = AABB(Vector3(-2.5, -2.5, -2.5), Vector3(5.0, 5.0, 5.0))

	var pmat := ParticleProcessMaterial.new()
	pmat.direction = Vector3(0.0, -0.5, 0.0)
	pmat.spread = 110.0
	pmat.initial_velocity_min = 1.4
	pmat.initial_velocity_max = 3.2
	pmat.gravity = Vector3(0.0, -9.8, 0.0)

	var spark_mat := StandardMaterial3D.new()
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.albedo_color = Color(0.85, 0.95, 1.0, 1.0)
	spark_mat.emission_enabled = true
	spark_mat.emission = Color(0.55, 0.85, 1.0, 1.0)
	spark_mat.emission_energy_multiplier = 4.5

	var spark_mesh := SphereMesh.new()
	spark_mesh.radius = 0.022
	spark_mesh.height = 0.044
	spark_mesh.radial_segments = 4
	spark_mesh.rings = 3
	spark_mesh.material = spark_mat

	_spark_particles.process_material = pmat
	_spark_particles.draw_pass_1 = spark_mesh
	_dangling_wire.add_child(_spark_particles)

	_spark_audio = AudioStreamPlayer3D.new()
	_spark_audio.name = "SparkAudio"
	_spark_audio.position = Vector3(0.0, -2.62, 0.0)
	_spark_audio.max_distance = 18.0
	_spark_audio.volume_db = -9.0
	_spark_audio.stream = _create_spark_zap_sound()
	_dangling_wire.add_child(_spark_audio)


# ==============================================================================
# 3. PLACA DA VILA, CERCAS DE ESTACAS, PROPS RURAIS E MATO DE BEIRA DE RUA
# ==============================================================================
func _build_village_entrance_sign() -> void:
	var sign_root := StaticBody3D.new()
	sign_root.name = "VillageEntranceSign"
	sign_root.position = Vector3(4.1, 0.0, 6.8)
	# Voltada para quem sai da Casa da Avó / entra na rua principal.
	sign_root.rotation.y = -0.35
	add_child(sign_root)

	var post_shape := CylinderShape3D.new()
	post_shape.radius = 0.12
	post_shape.height = 2.0
	var col := CollisionShape3D.new()
	col.shape = post_shape
	col.position = Vector3(0.0, 1.0, 0.0)
	sign_root.add_child(col)

	var post := MeshInstance3D.new()
	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(0.14, 2.05, 0.14)
	post_mesh.material = _wood_dark
	post.mesh = post_mesh
	post.position = Vector3(0.0, 1.0, 0.0)
	post.rotation.z = 0.06
	sign_root.add_child(post)

	var board := MeshInstance3D.new()
	var board_mesh := BoxMesh.new()
	board_mesh.size = Vector3(1.95, 0.5, 0.07)
	board_mesh.material = _wood_aged
	board.mesh = board_mesh
	board.position = Vector3(0.04, 1.68, 0.08)
	board.rotation.z = -0.055
	sign_root.add_child(board)

	var label := Label3D.new()
	label.position = Vector3(0.04, 1.68, 0.125)
	label.rotation.z = -0.055
	label.pixel_size = 0.0042
	label.shaded = true
	label.modulate = Color(0.90, 0.84, 0.72, 1.0)
	label.outline_modulate = Color(0.05, 0.035, 0.025, 1.0)
	label.font_size = 34
	label.outline_size = 8
	label.text = "SÃO MIGUEL DO BAIXO"
	sign_root.add_child(label)


func _build_wooden_yard_fences() -> void:
	var fences_root := Node3D.new()
	fences_root.name = "WoodenYardFences"
	add_child(fences_root)

	# Pares (início, fim) de cerca de estacas nos quintais sem obstruir as entradas das portas.
	var fence_points: PackedVector3Array = PackedVector3Array([
		Vector3(-4.6, 0.0, 8.8), Vector3(-4.6, 0.0, 1.8),
		Vector3(-4.8, 0.0, -6.2), Vector3(-4.8, 0.0, -11.2),
		Vector3(-4.8, 0.0, -18.8), Vector3(-4.8, 0.0, -22.8),
		Vector3(4.8, 0.0, 5.2), Vector3(4.8, 0.0, 2.2),
		Vector3(4.8, 0.0, -5.6), Vector3(4.8, 0.0, -14.2),
		Vector3(5.2, 0.0, -22.6), Vector3(5.2, 0.0, -26.2),
	])

	var picket_mesh := BoxMesh.new()
	picket_mesh.size = Vector3(0.09, 1.08, 0.05)
	picket_mesh.material = _wood_aged

	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.065
	post_mesh.bottom_radius = 0.075
	post_mesh.height = 1.25
	post_mesh.radial_segments = 6
	post_mesh.material = _wood_dark

	var rng := RandomNumberGenerator.new()
	rng.seed = 55091

	var run_count: int = int(fence_points.size() / 2.0)
	for run_idx: int in range(run_count):
		var p_start: Vector3 = fence_points[run_idx * 2]
		var p_end: Vector3 = fence_points[run_idx * 2 + 1]
		var span: float = p_start.distance_to(p_end)
		var dir: Vector3 = (p_end - p_start).normalized()
		var angle_y: float = atan2(dir.x, dir.z)

		var fence_body := StaticBody3D.new()
		fence_body.name = "YardFence_%d" % (run_idx + 1)
		fence_body.position = (p_start + p_end) * 0.5
		fence_body.rotation.y = angle_y
		fences_root.add_child(fence_body)

		var col := CollisionShape3D.new()
		col.shape = _get_shared_fence_shape(span)
		col.position = Vector3(0.0, 0.58, 0.0)
		fence_body.add_child(col)

		# Travessas horizontais compartilhando o mesmo BoxMesh unitário escalado em Z.
		for rail_y: float in [0.35, 0.85]:
			var rail := MeshInstance3D.new()
			rail.mesh = _fence_rail_unit_mesh
			rail.position = Vector3(0.0, rail_y, 0.0)
			rail.scale = Vector3(1.0, 1.0, span)
			fence_body.add_child(rail)

		# Estacas irregulares e mourões musgosos.
		var picket_count: int = int(span / 0.34)
		for k: int in range(picket_count + 1):
			var z_local: float = -span * 0.5 + float(k) * (span / maxf(1.0, float(picket_count)))
			var is_post: bool = (k == 0 or k == picket_count or k % 6 == 0)
			var piece := MeshInstance3D.new()
			piece.mesh = post_mesh if is_post else picket_mesh
			var h_jitter: float = rng.randf_range(-0.08, 0.10)
			piece.position = Vector3(0.04 if not is_post else 0.0, (0.62 if is_post else 0.54) + h_jitter, z_local)
			piece.rotation = Vector3(rng.randf_range(-0.07, 0.07), 0.0, rng.randf_range(-0.08, 0.08))
			fence_body.add_child(piece)


func _build_rural_street_props() -> void:
	var props := Node3D.new()
	props.name = "RuralStreetProps"
	add_child(props)

	# Pilhas de lenha empilhada nos quintais.
	_add_firewood_pile(props, Vector3(-3.8, 0.0, 10.6), 0.15)
	_add_firewood_pile(props, Vector3(-6.2, 0.0, 2.2), -0.4)
	_add_firewood_pile(props, Vector3(6.6, 0.0, -5.8), 0.25)

	# Bancos de madeira velhos em frente às casas.
	_add_wooden_bench(props, Vector3(3.6, 0.0, 8.6), 0.0)
	_add_wooden_bench(props, Vector3(5.8, 0.0, 1.8), -PI * 0.5)
	_add_wooden_bench(props, Vector3(7.4, 0.0, -15.4), -PI * 0.5)
	_add_wooden_bench(props, Vector3(-6.4, 0.0, -11.8), PI * 0.5)

	# Tambores de óleo enferrujados.
	_add_rusted_drum(props, Vector3(6.2, 0.0, -4.8), false)
	_add_rusted_drum(props, Vector3(6.8, 0.0, -5.2), true)
	_add_rusted_drum(props, Vector3(-6.8, 0.0, -18.2), false)

	# Potes de barro rurais espalhados nos cantos das varandas/quintais.
	_add_clay_pot(props, Vector3(-2.3, 0.02, 8.7), 1.1)
	_add_clay_pot(props, Vector3(-2.65, 0.02, 8.95), 0.78)
	_add_clay_pot(props, Vector3(6.8, 0.02, 1.2), 1.0)
	_add_clay_pot(props, Vector3(8.5, 0.02, -21.2), 1.15)
	_add_clay_pot(props, Vector3(-6.8, 0.02, -5.4), 0.9)

	# Canoa velha de madeira virada de cabeça para baixo perto do igarapé / Casa do Pescador.
	_add_upside_down_canoe(props, Vector3(16.8, 0.0, -14.2), 0.35)
	# Bacia/gamela virada no quintal da Casa da Venda.
	_add_upside_down_basin(props, Vector3(6.5, 0.0, -6.2))


func _add_firewood_pile(parent: Node3D, pos: Vector3, rot_y: float) -> void:
	var pile := Node3D.new()
	pile.position = pos
	pile.rotation.y = rot_y
	parent.add_child(pile)

	var rows: Array[int] = [4, 3, 2]
	for row_idx: int in range(rows.size()):
		var count: int = rows[row_idx]
		for c: int in range(count):
			var piece := MeshInstance3D.new()
			piece.mesh = _log_mesh
			var x_off: float = (float(c) - float(count - 1) * 0.5) * 0.17
			piece.position = Vector3(x_off, 0.08 + float(row_idx) * 0.14, 0.0)
			piece.rotation.x = PI * 0.5
			pile.add_child(piece)


func _add_wooden_bench(parent: Node3D, pos: Vector3, rot_y: float) -> void:
	var bench := StaticBody3D.new()
	bench.position = pos
	bench.rotation.y = rot_y
	parent.add_child(bench)

	var col := CollisionShape3D.new()
	col.shape = _bench_shape
	col.position = Vector3(0.0, 0.24, 0.0)
	bench.add_child(col)

	var seat := MeshInstance3D.new()
	seat.mesh = _bench_seat_mesh
	seat.position = Vector3(0.0, 0.44, 0.0)
	bench.add_child(seat)

	for lx: float in [-0.55, 0.55]:
		var leg := MeshInstance3D.new()
		leg.mesh = _bench_leg_mesh
		leg.position = Vector3(lx, 0.21, 0.0)
		bench.add_child(leg)


func _add_rusted_drum(parent: Node3D, pos: Vector3, tipped: bool) -> void:
	var drum := StaticBody3D.new()
	drum.position = pos
	parent.add_child(drum)

	var vis := MeshInstance3D.new()
	vis.mesh = _drum_mesh
	var col := CollisionShape3D.new()
	col.shape = _drum_shape

	if tipped:
		vis.position = Vector3(0.0, 0.29, 0.0)
		vis.rotation = Vector3(PI * 0.5, 0.65, 0.0)
		col.position = vis.position
		col.rotation = vis.rotation
	else:
		vis.position = Vector3(0.0, 0.44, 0.0)
		col.position = vis.position

	drum.add_child(vis)
	drum.add_child(col)


func _add_clay_pot(parent: Node3D, pos: Vector3, scale_factor: float) -> void:
	var pot := Node3D.new()
	pot.position = pos
	pot.scale = Vector3.ONE * scale_factor
	parent.add_child(pot)

	var belly := MeshInstance3D.new()
	belly.mesh = _pot_belly_mesh
	belly.position = Vector3(0.0, 0.2, 0.0)
	pot.add_child(belly)

	var neck := MeshInstance3D.new()
	neck.mesh = _pot_neck_mesh
	neck.position = Vector3(0.0, 0.42, 0.0)
	pot.add_child(neck)


func _add_upside_down_canoe(parent: Node3D, pos: Vector3, rot_y: float) -> void:
	var canoe := StaticBody3D.new()
	canoe.position = pos
	canoe.rotation.y = rot_y
	parent.add_child(canoe)

	var hull := MeshInstance3D.new()
	var hull_mesh := CapsuleMesh.new()
	hull_mesh.radius = 0.48
	hull_mesh.height = 4.2
	hull_mesh.radial_segments = 10
	hull_mesh.rings = 5
	hull_mesh.material = _wood_dark
	hull.mesh = hull_mesh
	hull.position = Vector3(0.0, 0.24, 0.0)
	hull.rotation.x = PI * 0.5
	hull.scale = Vector3(1.1, 1.0, 0.62)
	canoe.add_child(hull)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 0.55, 4.0)
	col.shape = box
	col.position = Vector3(0.0, 0.28, 0.0)
	canoe.add_child(col)


func _add_upside_down_basin(parent: Node3D, pos: Vector3) -> void:
	var basin := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.26
	mesh.bottom_radius = 0.38
	mesh.height = 0.22
	mesh.radial_segments = 12
	mesh.material = _rust_mat
	basin.mesh = mesh
	basin.position = pos + Vector3(0.0, 0.11, 0.0)
	parent.add_child(basin)


func _build_roadside_weeds_multimesh() -> void:
	var weed_mesh := PrismMesh.new()
	weed_mesh.size = Vector3(0.38, 0.52, 0.06)
	weed_mesh.material = _plant_mat

	var count: int = 240
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = weed_mesh
	mm.instance_count = count

	var rng := RandomNumberGenerator.new()
	rng.seed = 60902

	for i: int in range(count):
		var wz: float = rng.randf_range(-34.0, 14.0)
		var side: float = -1.0 if (i % 2 == 0) else 1.0
		var wx: float = ForestGenerator.get_trail_center_x(wz) + side * rng.randf_range(3.2, 5.4)
		var s: float = rng.randf_range(0.55, 1.35)
		var b := Basis.IDENTITY.rotated(Vector3.UP, rng.randf_range(0.0, TAU)).rotated(Vector3.RIGHT, rng.randf_range(-0.25, 0.25)).scaled(Vector3(s, s * rng.randf_range(0.75, 1.3), s))
		mm.set_instance_transform(i, Transform3D(b, Vector3(wx, 0.18 * s, wz)))

	var weeds := MultiMeshInstance3D.new()
	weeds.name = "RoadsideWeeds"
	weeds.multimesh = mm
	weeds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(weeds)


# ==============================================================================
# 4. DETALHES EXTERIORES (CAIBROS, GUARDA-CORPOS, VASOS) E INTERIORES DAS CASAS
# ==============================================================================
func _build_houses_exterior_and_interior_details(village_root: Node3D) -> void:
	for child: Node in village_root.get_children():
		if not (child is Node3D):
			continue
		var house := child as Node3D
		var hname: String = house.name

		# Caibros expostos sob os beirais e detalhes de varanda para todas as 7 casas.
		var half_w: float = 2.8 if (hname.contains("Grandma") or hname.contains("Venda")) else 2.5
		var front_z: float = -3.65 if (hname.contains("Grandma") or hname.contains("Venda")) else -3.45
		var roof_y: float = 3.05 if not hname.contains("Venda") else 3.15
		_add_exposed_rafters(house, half_w, roof_y, front_z)

		# Vasos / cestos pendurados nas varandas de casas selecionadas.
		if hname.contains("Grandma") or hname.contains("Fisherman") or hname.contains("Locked_02"):
			_add_hanging_flower_pot(house, Vector3(-2.1, roof_y - 0.12, front_z + 0.15))
		if hname.contains("Grandma") or hname.contains("Venda"):
			_add_hanging_flower_pot(house, Vector3(2.1, roof_y - 0.12, front_z + 0.15))

		# Guarda-corpos extras nas varandas das casas que ainda não tinham.
		if not hname.contains("Grandma"):
			_add_porch_railings(house, half_w, front_z)

		# Veneziana ligeiramente torta/caída em casas abandonadas.
		if hname.contains("Scratched"):
			var sh: Node = house.get_node_or_null("ShutterR2")
			if sh is Node3D:
				(sh as Node3D).rotation.z = 0.22
		elif hname.contains("Locked_01"):
			var sh2: Node = house.get_node_or_null("ShutterL1")
			if sh2 is Node3D:
				(sh2 as Node3D).rotation.z = -0.18

		# Interiores ricos das demais casas exploráveis + placa da Venda (House_Grandma já mobiliada no frame 0).
		if hname == "House_Scratched":
			_furnish_scratched_house(house)
		elif hname == "House_Venda":
			_furnish_venda_house(house)
		elif hname == "House_Fisherman":
			_furnish_fisherman_house(house)


func _add_exposed_rafters(house: Node3D, half_w: float, roof_y: float, front_z: float) -> void:
	var count: int = 7
	for i: int in range(count):
		var x_pos: float = lerpf(-half_w, half_w, float(i) / float(count - 1))
		var r_front := MeshInstance3D.new()
		r_front.mesh = _rafter_mesh
		r_front.position = Vector3(x_pos, roof_y - 0.05, front_z - 0.18)
		house.add_child(r_front)


func _add_porch_railings(house: Node3D, half_w: float, front_z: float) -> void:
	var rail_len: float = half_w - 0.95
	if rail_len < 0.5:
		return

	for side: float in [-1.0, 1.0]:
		var rail := MeshInstance3D.new()
		rail.mesh = _fence_rail_unit_mesh
		rail.position = Vector3(side * (0.95 + rail_len * 0.5), 0.9, front_z + 0.08)
		rail.rotation.y = PI * 0.5
		rail.scale = Vector3(1.4, 1.1, rail_len)
		house.add_child(rail)


func _add_hanging_flower_pot(house: Node3D, attach_pos: Vector3) -> void:
	var pot_root := Node3D.new()
	pot_root.position = attach_pos
	house.add_child(pot_root)

	var cord := MeshInstance3D.new()
	cord.mesh = _hanging_cord_mesh
	cord.position = Vector3(0.0, -0.22, 0.0)
	pot_root.add_child(cord)

	var basket := MeshInstance3D.new()
	basket.mesh = _hanging_basket_mesh
	basket.position = Vector3(0.0, -0.5, 0.0)
	pot_root.add_child(basket)

	var leaves := MeshInstance3D.new()
	leaves.mesh = _hanging_leaves_mesh
	leaves.position = Vector3(0.0, -0.38, 0.0)
	pot_root.add_child(leaves)


func _furnish_grandma_house(house: Node3D) -> void:
	# Tapete rústico central no piso da sala.
	var rug := MeshInstance3D.new()
	var rug_mesh := BoxMesh.new()
	rug_mesh.size = Vector3(1.9, 0.014, 1.35)
	rug_mesh.material = _fabric_red
	rug.mesh = rug_mesh
	rug.position = Vector3(0.0, 0.03, -0.15)
	house.add_child(rug)

	# Cadeira de madeira puxada perto da mesa da lamparina.
	_add_wooden_chair(house, Vector3(0.82, 0.02, 0.25), -1.35, false)

	# Armário/prateleira na parede dos fundos com potes de barro.
	var cupboard := MeshInstance3D.new()
	var cup_mesh := BoxMesh.new()
	cup_mesh.size = Vector3(1.25, 0.1, 0.36)
	cup_mesh.material = _wood_dark
	cupboard.mesh = cup_mesh
	cupboard.position = Vector3(0.35, 1.55, 2.2)
	house.add_child(cupboard)
	_add_clay_pot(house, Vector3(0.15, 1.6, 2.18), 0.55)
	_add_clay_pot(house, Vector3(0.62, 1.6, 2.18), 0.48)

	# Rede de dormir paraense pendurada no canto direito-fundo.
	var hammock := MeshInstance3D.new()
	var ham_mesh := CapsuleMesh.new()
	ham_mesh.radius = 0.24
	ham_mesh.height = 1.95
	ham_mesh.radial_segments = 8
	ham_mesh.rings = 4
	ham_mesh.material = _fabric_cream
	hammock.mesh = ham_mesh
	hammock.position = Vector3(2.05, 1.18, 1.68)
	hammock.rotation = Vector3(0.18, 0.72, PI * 0.5)
	hammock.scale = Vector3(0.65, 1.0, 1.2)
	house.add_child(hammock)

	# Pequeno crucifixo e quadro antigo na parede dos fundos.
	var cross_v := MeshInstance3D.new()
	var cv_mesh := BoxMesh.new()
	cv_mesh.size = Vector3(0.04, 0.36, 0.03)
	cv_mesh.material = _wood_dark
	cross_v.mesh = cv_mesh
	cross_v.position = Vector3(-0.65, 1.95, 2.36)
	house.add_child(cross_v)

	var cross_h := MeshInstance3D.new()
	var ch_mesh := BoxMesh.new()
	ch_mesh.size = Vector3(0.22, 0.04, 0.03)
	ch_mesh.material = _wood_dark
	cross_h.mesh = ch_mesh
	cross_h.position = Vector3(-0.65, 2.02, 2.36)
	house.add_child(cross_h)


func _furnish_scratched_house(house: Node3D) -> void:
	# Cadeira tombada no chão indicando luta/fuga.
	_add_wooden_chair(house, Vector3(-1.15, 0.22, -0.35), 0.85, true)

	# Estante rústica na parede esquerda.
	var shelf := MeshInstance3D.new()
	var shelf_mesh := BoxMesh.new()
	shelf_mesh.size = Vector3(0.42, 1.85, 1.35)
	shelf_mesh.material = _wood_dark
	shelf.mesh = shelf_mesh
	shelf.position = Vector3(-2.35, 0.94, 0.65)
	house.add_child(shelf)

	# Pote de barro e garrafas no canto.
	_add_clay_pot(house, Vector3(2.15, 0.02, 1.65), 0.95)
	_add_bottle_cluster(house, Vector3(-2.22, 1.88, 0.45), 3)

	# Marcas extras de arranhões na parede interna direita.
	for s: int in range(3):
		var mark := MeshInstance3D.new()
		mark.mesh = _scratch_mark_mesh
		mark.position = Vector3(2.57, 1.35 - float(s) * 0.06, 0.4 + float(s) * 0.14)
		mark.rotation.x = 0.35
		house.add_child(mark)


func _furnish_venda_house(house: Node3D) -> void:
	# Placa desbotada "VENDA DO ZÉ" acima da porta.
	var sign_lbl := Label3D.new()
	sign_lbl.position = Vector3(0.0, 2.75, -2.64)
	sign_lbl.rotation.y = PI
	sign_lbl.pixel_size = 0.0042
	sign_lbl.shaded = true
	sign_lbl.modulate = Color(0.92, 0.85, 0.68, 1.0)
	sign_lbl.outline_modulate = Color(0.06, 0.04, 0.03, 1.0)
	sign_lbl.font_size = 38
	sign_lbl.outline_size = 8
	sign_lbl.text = "VENDA DO ZÉ"
	house.add_child(sign_lbl)

	# Garrafas e latas nas prateleiras atrás do balcão.
	_add_bottle_cluster(house, Vector3(-1.1, 2.26, 2.1), 5)
	_add_bottle_cluster(house, Vector3(0.85, 2.26, 2.1), 4)
	_add_clay_pot(house, Vector3(0.0, 2.26, 2.1), 0.55)

	# Sacos de farinha/estopa encostados no chão.
	for idx: int in range(2):
		var sack := MeshInstance3D.new()
		sack.mesh = _sack_mesh
		sack.position = Vector3(-2.15 + float(idx) * 0.44, 0.34, 1.45 - float(idx) * 0.22)
		sack.rotation.z = -0.14 if idx == 0 else 0.12
		house.add_child(sack)

	# Tambor metálico no canto direito da venda.
	_add_rusted_drum(house, Vector3(2.2, 0.02, 1.45), false)


func _furnish_fisherman_house(house: Node3D) -> void:
	# Dois remos de madeira encostados na parede direita.
	for r: int in range(2):
		var oar := MeshInstance3D.new()
		oar.mesh = _oar_mesh
		oar.position = Vector3(2.46, 0.92, 0.25 + float(r) * 0.24)
		oar.rotation = Vector3(0.08, 0.12 * float(r), 0.14)
		house.add_child(oar)

	# Cesto de pesca (matapi) cilíndrico no canto esquerdo.
	var matapi := MeshInstance3D.new()
	var matapi_mesh := CylinderMesh.new()
	matapi_mesh.top_radius = 0.22
	matapi_mesh.bottom_radius = 0.28
	matapi_mesh.height = 0.95
	matapi_mesh.radial_segments = 8
	matapi_mesh.material = _sack_mat
	matapi.mesh = matapi_mesh
	matapi.position = Vector3(-2.1, 0.48, -0.1)
	matapi.rotation.z = 0.12
	house.add_child(matapi)

	# Banquinho de madeira junto à mesa e pote de barro no chão.
	_add_wooden_chair(house, Vector3(0.35, 0.02, 0.42), 0.15, false)
	_add_clay_pot(house, Vector3(-2.15, 0.02, 0.72), 0.85)
	_add_bottle_cluster(house, Vector3(1.9, 0.03, 1.85), 3)


func _add_wooden_chair(parent: Node3D, pos: Vector3, rot_y: float, tipped: bool) -> void:
	var chair := Node3D.new()
	chair.position = pos
	chair.rotation.y = rot_y
	if tipped:
		chair.rotation.x = 1.42
	parent.add_child(chair)

	var seat := MeshInstance3D.new()
	seat.mesh = _chair_seat_mesh
	seat.position = Vector3(0.0, 0.46, 0.0)
	chair.add_child(seat)

	var back := MeshInstance3D.new()
	back.mesh = _chair_back_mesh
	back.position = Vector3(0.0, 0.72, 0.2)
	chair.add_child(back)

	for lx: float in [-0.19, 0.19]:
		for lz: float in [-0.19, 0.19]:
			var leg := MeshInstance3D.new()
			leg.mesh = _chair_leg_mesh
			leg.position = Vector3(lx, 0.23, lz)
			chair.add_child(leg)


func _add_bottle_cluster(parent: Node3D, pos: Vector3, count: int) -> void:
	for i: int in range(count):
		var b := MeshInstance3D.new()
		b.mesh = _bottle_mesh
		b.position = pos + Vector3((float(i) - float(count) * 0.5) * 0.12, 0.13, 0.04 * sin(float(i) * 1.9))
		parent.add_child(b)


func _create_spark_zap_sound() -> AudioStreamWAV:
	var mix_rate: int = 22050
	var duration_sec: float = 0.24
	var sample_count: int = int(mix_rate * duration_sec)
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	var rng := RandomNumberGenerator.new()
	rng.seed = 4079

	for i: int in range(sample_count):
		var t: float = float(i) / float(mix_rate)
		var env: float = exp(-t * 18.0) * (0.5 + 0.5 * sin(TAU * 42.0 * t))
		var buzz: float = sin(TAU * 120.0 * t) * 0.35 + rng.randf_range(-1.0, 1.0) * 0.65
		var sample: float = clampf(buzz * env * 0.55, -1.0, 1.0)
		data.encode_s16(i * 2, int(sample * 32767.0))

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.data = data
	return wav
