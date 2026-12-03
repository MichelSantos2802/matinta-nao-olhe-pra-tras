class_name MaterialFactory
extends RefCounted

## Fábrica otimizada de materiais PBR procedurais (256x256, 3 oitavas, cache estático).
## Gera texturas seamless 16x mais rápidas na CPU mantendo o visual noturno estilo Pacify
## com normal maps nítidos, roughness calibrado e uv1_triplanar / UV tiled.

const TEX_RES: int = 256

static var _material_cache: Dictionary = {}


# --- Aliases diretos dos 4 materiais PBR principais ---

static func get_terreno_lama_material() -> StandardMaterial3D:
	return get_wet_mud_trail_material()


static func get_madeira_casa_material(variant: int = 0) -> StandardMaterial3D:
	return get_aged_wood_material(variant)


static func get_casca_arvore_material(mossy: bool = false) -> StandardMaterial3D:
	return get_tree_bark_material(mossy)


static func get_zinco_enferrujado_material() -> StandardMaterial3D:
	return get_zinc_roof_material()


# --- Madeira das casas caboclas (madeira_casa) ---

static func get_aged_wood_material(variant: int = 0) -> StandardMaterial3D:
	var key: String = "aged_wood_%d" % variant
	if _material_cache.has(key):
		return _material_cache[key] as StandardMaterial3D

	var noise := _make_fast_noise(1201 + variant * 73, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.06, 3)

	var grad := Gradient.new()
	if variant == 0:
		grad.colors = PackedColorArray([
			Color(0.085, 0.060, 0.044, 1.0),
			Color(0.185, 0.135, 0.098, 1.0),
			Color(0.265, 0.200, 0.148, 1.0),
			Color(0.145, 0.112, 0.084, 1.0),
		])
	elif variant == 1:
		grad.colors = PackedColorArray([
			Color(0.055, 0.038, 0.028, 1.0),
			Color(0.118, 0.084, 0.058, 1.0),
			Color(0.172, 0.124, 0.086, 1.0),
			Color(0.078, 0.056, 0.038, 1.0),
		])
	elif variant == 2:
		grad.colors = PackedColorArray([
			Color(0.082, 0.058, 0.042, 1.0),
			Color(0.170, 0.122, 0.084, 1.0),
			Color(0.235, 0.172, 0.120, 1.0),
			Color(0.115, 0.082, 0.056, 1.0),
		])
	elif variant == 3:
		grad.colors = PackedColorArray([
			Color(0.068, 0.112, 0.122, 1.0),
			Color(0.125, 0.215, 0.218, 1.0),
			Color(0.182, 0.255, 0.232, 1.0),
			Color(0.095, 0.122, 0.105, 1.0),
		])
	else:
		grad.colors = PackedColorArray([
			Color(0.075, 0.105, 0.078, 1.0),
			Color(0.145, 0.198, 0.146, 1.0),
			Color(0.200, 0.228, 0.174, 1.0),
			Color(0.112, 0.096, 0.070, 1.0),
		])
	grad.offsets = PackedFloat32Array([0.0, 0.34, 0.70, 1.0])

	var rough_grad := Gradient.new()
	rough_grad.colors = PackedColorArray([
		Color(0.55, 0.55, 0.55, 1.0),
		Color(0.85, 0.85, 0.85, 1.0),
	])

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _make_noise_texture(noise, grad, TEX_RES, false)
	mat.normal_enabled = true
	mat.normal_texture = _make_noise_texture(noise, null, TEX_RES, true, 8.5)
	mat.normal_scale = 1.65
	mat.roughness = 1.0
	mat.roughness_texture = _make_noise_texture(noise, rough_grad, TEX_RES, false)
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.42, 1.95, 0.42)

	_material_cache[key] = mat
	return mat


# --- Alvenaria e pinturas caboclas descascando ---

static func get_painted_wall_material(style: String) -> StandardMaterial3D:
	var key: String = "painted_wall_%s" % style
	if _material_cache.has(key):
		return _material_cache[key] as StandardMaterial3D

	var noise := _make_fast_noise(4900 + style.hash() % 500, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.052, 3)

	var grad := Gradient.new()
	if style == "faded_blue":
		grad.colors = PackedColorArray([
			Color(0.12, 0.18, 0.21, 1.0),
			Color(0.19, 0.29, 0.35, 1.0),
			Color(0.26, 0.35, 0.40, 1.0),
			Color(0.20, 0.20, 0.18, 1.0),
		])
	elif style == "peeling_white":
		grad.colors = PackedColorArray([
			Color(0.21, 0.22, 0.19, 1.0),
			Color(0.42, 0.41, 0.37, 1.0),
			Color(0.54, 0.53, 0.48, 1.0),
			Color(0.29, 0.30, 0.25, 1.0),
		])
	else:
		grad.colors = PackedColorArray([
			Color(0.18, 0.12, 0.088, 1.0),
			Color(0.38, 0.27, 0.18, 1.0),
			Color(0.48, 0.36, 0.24, 1.0),
			Color(0.22, 0.19, 0.15, 1.0),
		])
	grad.offsets = PackedFloat32Array([0.0, 0.40, 0.78, 1.0])

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _make_noise_texture(noise, grad, TEX_RES, false)
	mat.normal_enabled = true
	mat.normal_texture = _make_noise_texture(noise, null, TEX_RES, true, 6.2)
	mat.normal_scale = 1.25
	mat.roughness = 0.88
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.45, 0.45, 0.45)

	_material_cache[key] = mat
	return mat


# --- Telha de barro antiga ---

static func get_clay_roof_material() -> StandardMaterial3D:
	const KEY: String = "clay_roof"
	if _material_cache.has(KEY):
		return _material_cache[KEY] as StandardMaterial3D

	var noise := _make_fast_noise(2811, FastNoiseLite.TYPE_CELLULAR, 0.085, 3)

	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(0.12, 0.065, 0.048, 1.0),
		Color(0.25, 0.13, 0.088, 1.0),
		Color(0.32, 0.17, 0.11, 1.0),
		Color(0.14, 0.11, 0.075, 1.0),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.4, 0.78, 1.0])

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _make_noise_texture(noise, grad, TEX_RES, false)
	mat.normal_enabled = true
	mat.normal_texture = _make_noise_texture(noise, null, TEX_RES, true, 7.2)
	mat.normal_scale = 1.3
	mat.roughness = 0.88
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(1.2, 0.6, 1.2)

	_material_cache[KEY] = mat
	return mat


# --- Telhado de zinco corrugado enferrujado (zinco_enferrujado) ---

static func get_zinc_roof_material() -> StandardMaterial3D:
	const KEY: String = "zinc_roof"
	if _material_cache.has(KEY):
		return _material_cache[KEY] as StandardMaterial3D

	var rust_noise := _make_fast_noise(2944, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.072, 3)
	rust_noise.fractal_type = FastNoiseLite.FRACTAL_PING_PONG
	rust_noise.fractal_ping_pong_strength = 2.0

	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(0.20, 0.10, 0.06, 1.0),
		Color(0.32, 0.36, 0.40, 1.0),
		Color(0.46, 0.50, 0.54, 1.0),
		Color(0.28, 0.15, 0.085, 1.0),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.34, 0.72, 1.0])

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _make_noise_texture(rust_noise, grad, TEX_RES, false)
	mat.normal_enabled = true
	mat.normal_texture = _make_noise_texture(rust_noise, null, TEX_RES, true, 9.0)
	mat.normal_scale = 1.75
	mat.metallic = 0.75
	mat.metallic_specular = 0.82
	mat.roughness = 0.48
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(3.4, 0.35, 0.45)

	_material_cache[KEY] = mat
	return mat


# --- Estrada de piçarra vermelha úmida ---

static func get_picarra_road_material() -> StandardMaterial3D:
	const KEY: String = "picarra_road"
	if _material_cache.has(KEY):
		return _material_cache[KEY] as StandardMaterial3D

	var noise := _make_fast_noise(3102, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.052, 3)

	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(0.085, 0.052, 0.034, 1.0),
		Color(0.165, 0.102, 0.064, 1.0),
		Color(0.225, 0.145, 0.092, 1.0),
		Color(0.115, 0.074, 0.048, 1.0),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.38, 0.76, 1.0])

	var rough_grad := Gradient.new()
	rough_grad.colors = PackedColorArray([
		Color(0.14, 0.14, 0.14, 1.0),
		Color(0.48, 0.48, 0.48, 1.0),
		Color(0.92, 0.92, 0.92, 1.0),
	])
	rough_grad.offsets = PackedFloat32Array([0.0, 0.32, 1.0])

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _make_noise_texture(noise, grad, TEX_RES, false)
	mat.normal_enabled = true
	mat.normal_texture = _make_noise_texture(noise, null, TEX_RES, true, 7.5)
	mat.normal_scale = 1.45
	mat.roughness = 1.0
	mat.roughness_texture = _make_noise_texture(noise, rough_grad, TEX_RES, false)
	mat.metallic_specular = 0.72
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.35, 0.35, 0.35)

	_material_cache[KEY] = mat
	return mat


# --- Poças refletivas na rua ---

static func get_puddle_material() -> StandardMaterial3D:
	const KEY: String = "mud_puddle"
	if _material_cache.has(KEY):
		return _material_cache[KEY] as StandardMaterial3D

	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.042, 0.075, 0.095, 0.88)
	mat.roughness = 0.08
	mat.metallic = 0.38
	mat.metallic_specular = 0.94
	_material_cache[KEY] = mat
	return mat


# --- Trilha de lama e terra úmida (terreno_lama) ---

static func get_wet_mud_trail_material() -> StandardMaterial3D:
	const KEY: String = "wet_mud_trail"
	if _material_cache.has(KEY):
		return _material_cache[KEY] as StandardMaterial3D

	var noise := _make_fast_noise(3309, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.048, 3)

	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(0.055, 0.042, 0.032, 1.0),
		Color(0.118, 0.092, 0.064, 1.0),
		Color(0.175, 0.136, 0.094, 1.0),
		Color(0.078, 0.062, 0.044, 1.0),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.34, 0.72, 1.0])

	var rough_grad := Gradient.new()
	rough_grad.colors = PackedColorArray([
		Color(0.12, 0.12, 0.12, 1.0),
		Color(0.36, 0.36, 0.36, 1.0),
		Color(0.92, 0.92, 0.92, 1.0),
	])
	rough_grad.offsets = PackedFloat32Array([0.0, 0.28, 1.0])

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _make_noise_texture(noise, grad, TEX_RES, false)
	mat.normal_enabled = true
	mat.normal_texture = _make_noise_texture(noise, null, TEX_RES, true, 7.8)
	mat.normal_scale = 1.5
	mat.roughness = 1.0
	mat.roughness_texture = _make_noise_texture(noise, rough_grad, TEX_RES, false)
	mat.metallic_specular = 0.75
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.42, 0.42, 0.42)

	_material_cache[KEY] = mat
	return mat


static func get_trail_edge_material() -> StandardMaterial3D:
	const KEY: String = "trail_edge"
	if _material_cache.has(KEY):
		return _material_cache[KEY] as StandardMaterial3D

	var noise := _make_fast_noise(3399, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.06, 3)

	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(0.072, 0.062, 0.045, 1.0),
		Color(0.050, 0.084, 0.056, 1.0),
		Color(0.105, 0.084, 0.058, 1.0),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _make_noise_texture(noise, grad, TEX_RES, false)
	mat.normal_enabled = true
	mat.normal_texture = _make_noise_texture(noise, null, TEX_RES, true, 6.2)
	mat.normal_scale = 1.25
	mat.roughness = 0.92
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.55, 0.55, 0.55)

	_material_cache[KEY] = mat
	return mat


# --- Solo da floresta amazônica ---

static func get_forest_ground_material() -> StandardMaterial3D:
	const KEY: String = "forest_ground"
	if _material_cache.has(KEY):
		return _material_cache[KEY] as StandardMaterial3D

	var noise := _make_fast_noise(9042, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.042, 3)

	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(0.068, 0.058, 0.042, 1.0),
		Color(0.102, 0.086, 0.062, 1.0),
		Color(0.052, 0.098, 0.068, 1.0),
		Color(0.040, 0.074, 0.055, 1.0),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.36, 0.72, 1.0])

	var rough_grad := Gradient.new()
	rough_grad.colors = PackedColorArray([
		Color(0.18, 0.18, 0.18, 1.0),
		Color(0.92, 0.92, 0.92, 1.0),
	])

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _make_noise_texture(noise, grad, TEX_RES, false)
	mat.normal_enabled = true
	mat.normal_texture = _make_noise_texture(noise, null, TEX_RES, true, 7.2)
	mat.normal_scale = 1.5
	mat.roughness = 1.0
	mat.roughness_texture = _make_noise_texture(noise, rough_grad, TEX_RES, false)
	mat.metallic_specular = 0.65
	mat.uv1_scale = Vector3(36.0, 36.0, 36.0)

	_material_cache[KEY] = mat
	return mat


# --- Casca de árvore centenária com fissuras verticais e musgo (casca_arvore) ---

static func get_tree_bark_material(mossy: bool = false) -> StandardMaterial3D:
	var key: String = "tree_bark_moss" if mossy else "tree_bark"
	if _material_cache.has(key):
		return _material_cache[key] as StandardMaterial3D

	var noise := _make_fast_noise(7011 if mossy else 7001, FastNoiseLite.TYPE_CELLULAR, 0.068, 3)
	noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED

	var grad := Gradient.new()
	if mossy:
		grad.colors = PackedColorArray([
			Color(0.055, 0.072, 0.048, 1.0),
			Color(0.095, 0.132, 0.086, 1.0),
			Color(0.138, 0.112, 0.082, 1.0),
			Color(0.068, 0.098, 0.062, 1.0),
		])
	else:
		grad.colors = PackedColorArray([
			Color(0.058, 0.062, 0.044, 1.0),
			Color(0.118, 0.092, 0.068, 1.0),
			Color(0.175, 0.136, 0.102, 1.0),
			Color(0.085, 0.092, 0.062, 1.0),
		])
	grad.offsets = PackedFloat32Array([0.0, 0.35, 0.74, 1.0])

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _make_noise_texture(noise, grad, TEX_RES, false)
	mat.normal_enabled = true
	mat.normal_texture = _make_noise_texture(noise, null, TEX_RES, true, 10.0)
	mat.normal_scale = 2.0
	mat.roughness = 0.95
	mat.uv1_scale = Vector3(2.4, 6.0, 2.4)

	_material_cache[key] = mat
	return mat


static func get_mossy_rock_material() -> StandardMaterial3D:
	const KEY: String = "mossy_rock"
	if _material_cache.has(KEY):
		return _material_cache[KEY] as StandardMaterial3D

	var noise := _make_fast_noise(8123, FastNoiseLite.TYPE_CELLULAR, 0.08, 3)

	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(0.085, 0.095, 0.095, 1.0),
		Color(0.165, 0.175, 0.165, 1.0),
		Color(0.068, 0.125, 0.078, 1.0),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.58, 1.0])

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _make_noise_texture(noise, grad, TEX_RES, false)
	mat.normal_enabled = true
	mat.normal_texture = _make_noise_texture(noise, null, TEX_RES, true, 7.2)
	mat.normal_scale = 1.5
	mat.roughness = 0.86
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.8, 0.8, 0.8)

	_material_cache[KEY] = mat
	return mat


static func get_rusted_metal_material() -> StandardMaterial3D:
	const KEY: String = "rusted_metal"
	if _material_cache.has(KEY):
		return _material_cache[KEY] as StandardMaterial3D

	var noise := _make_fast_noise(6611, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.09, 3)

	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(0.16, 0.075, 0.040, 1.0),
		Color(0.30, 0.14, 0.068, 1.0),
		Color(0.22, 0.24, 0.27, 1.0),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.56, 1.0])

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _make_noise_texture(noise, grad, TEX_RES, false)
	mat.normal_enabled = true
	mat.normal_texture = _make_noise_texture(noise, null, TEX_RES, true, 6.2)
	mat.normal_scale = 1.25
	mat.metallic = 0.72
	mat.roughness = 0.54
	mat.uv1_triplanar = true

	_material_cache[KEY] = mat
	return mat


static func get_terracotta_pot_material() -> StandardMaterial3D:
	const KEY: String = "terracotta_pot"
	if _material_cache.has(KEY):
		return _material_cache[KEY] as StandardMaterial3D

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.42, 0.22, 0.135, 1.0)
	mat.roughness = 0.84
	_material_cache[KEY] = mat
	return mat


static func get_fabric_material(tint: Color) -> StandardMaterial3D:
	var key: String = "fabric_%s" % tint.to_html(false)
	if _material_cache.has(key):
		return _material_cache[key] as StandardMaterial3D

	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.96
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material_cache[key] = mat
	return mat


static func get_weathered_masonry_material(ochre: bool = false) -> StandardMaterial3D:
	return get_painted_wall_material("ochre_clay" if ochre else "peeling_white")


static func _make_fast_noise(
	seed_val: int,
	noise_type: FastNoiseLite.NoiseType,
	frequency: float,
	octaves: int = 3
) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.noise_type = noise_type
	noise.frequency = frequency
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = octaves
	return noise


static func _make_noise_texture(
	noise: FastNoiseLite,
	color_ramp: Gradient,
	resolution: int,
	as_normal: bool,
	bump_strength: float = 4.0
) -> NoiseTexture2D:
	var tex := NoiseTexture2D.new()
	tex.width = resolution
	tex.height = resolution
	tex.seamless = true
	tex.seamless_blend_skirt = 0.1
	tex.noise = noise
	if as_normal:
		tex.as_normal_map = true
		tex.bump_strength = bump_strength
	elif color_ramp != null:
		tex.color_ramp = color_ramp
	return tex
