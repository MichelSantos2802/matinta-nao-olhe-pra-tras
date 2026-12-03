class_name NightWorldEnvironment
extends WorldEnvironment

## Atmosfera noturna cinematográfica Forward+ (estilo Pacify / Paranoia Place):
## ACES Filmic, SDFGI, SSAO, SSIL, SSR, Volumetric Fog com god-rays da lanterna/luar
## e glow HDR limpo preservando contraste profundo das sombras noturnas.

@export_group("Céu e Luar")
@export var sky_top_color: Color = Color(0.012, 0.032, 0.048, 1.0)
@export var sky_horizon_color: Color = Color(0.028, 0.076, 0.098, 1.0)
@export var moon_color: Color = Color(0.76, 0.96, 0.93, 1.0)
@export var moon_direction: Vector3 = Vector3(0.0, 0.25, -0.968)
@export var star_count: int = 240

@export_group("Neblina Volumétrica e Distância")
@export var fog_color: Color = Color(0.022, 0.062, 0.084, 1.0)
@export var fog_energy: float = 0.45
@export var fog_density: float = 0.009
@export var volumetric_density: float = 0.032
@export var volumetric_albedo: Color = Color(0.06, 0.14, 0.18, 1.0)
@export var volumetric_emission: Color = Color(0.006, 0.016, 0.022, 1.0)
@export var volumetric_anisotropy: float = 0.72
@export var volumetric_length: float = 48.0
@export var volumetric_detail_spread: float = 3.0

@export_group("Iluminação Ambiente")
@export var ambient_color: Color = Color(0.10, 0.22, 0.28, 1.0)
@export_range(0.0, 1.0, 0.01) var ambient_sky_contribution: float = 0.22
@export_range(0.0, 1.5, 0.01) var ambient_energy: float = 0.25

var _celestial_anchor: Node3D


func _ready() -> void:
	_configure_night_environment()
	_build_celestial_sky()


func _process(_delta: float) -> void:
	if _celestial_anchor == null:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null:
		_celestial_anchor.global_position = Vector3(
			cam.global_position.x,
			0.0,
			cam.global_position.z
		)


func _configure_night_environment() -> void:
	if environment == null:
		environment = Environment.new()

	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = sky_top_color
	sky_material.sky_horizon_color = sky_horizon_color
	sky_material.sky_curve = 0.16
	sky_material.ground_bottom_color = Color(0.012, 0.026, 0.036, 1.0)
	sky_material.ground_horizon_color = Color(0.026, 0.068, 0.088, 1.0)
	sky_material.sun_angle_max = 18.0
	sky_material.sun_curve = 0.07
	sky_material.energy_multiplier = 0.50

	var night_sky := Sky.new()
	night_sky.sky_material = sky_material

	environment.background_mode = Environment.BG_SKY
	environment.sky = night_sky

	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_color = ambient_color
	environment.ambient_light_sky_contribution = ambient_sky_contribution
	environment.ambient_light_energy = ambient_energy
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	# ACES Filmic Tonemapping de alto contraste (estilo Pacify / RE7):
	# luzes vivas saltam sobre sombras noturnas profundas sem estourar áreas escuras.
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.12
	environment.tonemap_white = 5.5

	# SDFGI, SSIL e SSR desativados para evitar stalls de compilação D3D12 / voxelização.
	environment.sdfgi_enabled = false
	environment.ssil_enabled = false
	environment.ssr_enabled = false

	# SSAO rápido mantendo profundidade nos cantos, raízes, batentes e interiores.
	environment.ssao_enabled = true
	environment.ssao_radius = 1.0
	environment.ssao_intensity = 1.8
	environment.ssao_power = 1.5

	# Glow HDR natural com halos suaves (glow_levels/2 e glow_levels/3).
	environment.glow_enabled = true
	environment.glow_intensity = 0.55
	environment.glow_strength = 0.85
	environment.glow_bloom = 0.15
	environment.glow_hdr_threshold = 1.05
	environment.set_glow_level(0, 0.0)
	environment.set_glow_level(1, 1.0)
	environment.set_glow_level(2, 1.0)
	environment.set_glow_level(3, 0.25)

	# Neblina de distância discreta para não acinzentar interiores e sombras próximas.
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	environment.fog_light_color = fog_color
	environment.fog_light_energy = fog_energy
	environment.fog_sun_scatter = 0.22
	environment.fog_density = fog_density
	environment.fog_aerial_perspective = 0.0
	environment.fog_sky_affect = 0.45

	# Neblina volumétrica com alta anisotropia (0.72) para feixes nítidos de lanterna e luar.
	environment.volumetric_fog_enabled = true
	environment.volumetric_fog_density = volumetric_density
	environment.volumetric_fog_albedo = volumetric_albedo
	environment.volumetric_fog_emission = volumetric_emission
	environment.volumetric_fog_emission_energy = 0.18
	environment.volumetric_fog_anisotropy = volumetric_anisotropy
	environment.volumetric_fog_length = volumetric_length
	environment.volumetric_fog_detail_spread = volumetric_detail_spread
	environment.volumetric_fog_sky_affect = 0.40


func _build_celestial_sky() -> void:
	_celestial_anchor = Node3D.new()
	_celestial_anchor.name = "CelestialSky"
	add_child(_celestial_anchor)

	var moon_dir: Vector3 = moon_direction.normalized()
	var moon_distance: float = 115.0
	var moon_pos: Vector3 = moon_dir * moon_distance

	var moon_mat := StandardMaterial3D.new()
	moon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	moon_mat.disable_fog = true
	moon_mat.albedo_color = moon_color
	moon_mat.emission_enabled = true
	moon_mat.emission = moon_color
	moon_mat.emission_energy_multiplier = 2.1

	var moon_sphere := SphereMesh.new()
	moon_sphere.radius = 8.5
	moon_sphere.height = 17.0
	moon_sphere.radial_segments = 24
	moon_sphere.rings = 12

	var moon_mesh := MeshInstance3D.new()
	moon_mesh.name = "FullMoon"
	moon_mesh.mesh = moon_sphere
	moon_mesh.material_override = moon_mat
	moon_mesh.position = moon_pos
	moon_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_celestial_anchor.add_child(moon_mesh)

	var halo_mat := StandardMaterial3D.new()
	halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_mat.disable_fog = true
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_mat.albedo_color = Color(0.50, 0.84, 0.88, 0.16)
	halo_mat.emission_enabled = true
	halo_mat.emission = moon_color
	halo_mat.emission_energy_multiplier = 0.75

	var halo_sphere := SphereMesh.new()
	halo_sphere.radius = 15.0
	halo_sphere.height = 30.0
	halo_sphere.radial_segments = 20
	halo_sphere.rings = 10

	var halo_mesh := MeshInstance3D.new()
	halo_mesh.name = "MoonHalo"
	halo_mesh.mesh = halo_sphere
	halo_mesh.material_override = halo_mat
	halo_mesh.position = moon_pos + moon_dir * 3.0
	halo_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_celestial_anchor.add_child(halo_mesh)

	var star_mat := StandardMaterial3D.new()
	star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	star_mat.disable_fog = true
	star_mat.albedo_color = Color(0.78, 0.92, 0.96, 1.0)
	star_mat.emission_enabled = true
	star_mat.emission = Color(0.74, 0.90, 0.95, 1.0)
	star_mat.emission_energy_multiplier = 1.25

	var star_mesh := SphereMesh.new()
	star_mesh.radius = 0.22
	star_mesh.height = 0.44
	star_mesh.radial_segments = 4
	star_mesh.rings = 3
	star_mesh.material = star_mat

	var multi_mesh := MultiMesh.new()
	multi_mesh.transform_format = MultiMesh.TRANSFORM_3D
	multi_mesh.mesh = star_mesh
	multi_mesh.instance_count = star_count

	var rng := RandomNumberGenerator.new()
	rng.seed = 7719
	var star_radius: float = 128.0

	for i: int in range(star_count):
		var azimuth: float = rng.randf_range(0.0, TAU)
		var elevation: float = rng.randf_range(0.14, 1.38)
		var dir := Vector3(
			cos(elevation) * sin(azimuth),
			sin(elevation),
			cos(elevation) * cos(azimuth)
		)
		if dir.dot(moon_dir) > 0.975:
			dir.x = -dir.x

		var star_scale: float = rng.randf_range(0.45, 1.25)
		var star_xform := Transform3D(
			Basis.IDENTITY.scaled(Vector3.ONE * star_scale),
			dir * star_radius
		)
		multi_mesh.set_instance_transform(i, star_xform)

	var stars := MultiMeshInstance3D.new()
	stars.name = "StarField"
	stars.multimesh = multi_mesh
	stars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_celestial_anchor.add_child(stars)


func set_fog_density(density: float) -> void:
	fog_density = clampf(density, 0.005, 0.25)
	if environment != null:
		environment.fog_density = fog_density
