## Superfícies PBR periódicas em escala métrica. Os mapas são gerados sob demanda.
class_name HouseSurfaceFactory
extends RefCounted

enum SurfaceKind {
	PLASTER,
	CONCRETE,
	TERRACOTTA,
	WOOD,
	METAL,
	SOIL,
	CERAMIC,
	PLASTER_INTERIOR,
	WALL_TILE,
	CEILING,
	CERAMIC_WET,
	CERAMIC_TERRACOTTA,
	CERAMIC_GRAY,
}

const TEXTURE_SIZE: int = 512
const MASK: int = TEXTURE_SIZE - 1
# Dois conjuntos por perfil limitam o uso de memória mesmo com muitos seeds.
const SEED_VARIANTS: int = 2
const MATERIAL_CACHE_LIMIT: int = 256
static var _material_cache: Dictionary = {}
static var _map_templates: Dictionary = {}

static func create_surface(seed: int, kind: int) -> StandardMaterial3D:
	var profile: int = kind if kind >= 0 and kind <= SurfaceKind.CERAMIC_GRAY else SurfaceKind.PLASTER
	var variant: int = posmod(seed, SEED_VARIANTS)
	var key: String = "%d:%d" % [profile, seed]
	if _material_cache.has(key):
		return _material_cache[key] as StandardMaterial3D
	var template_key: String = "%d:%d" % [profile, variant]
	if not _map_templates.has(template_key):
		_map_templates[template_key] = _generate_surface(variant + 7919 * profile + 17, profile)
	# Compartilha as texturas sem compartilhar alterações de parâmetros entre seeds.
	var material := (_map_templates[template_key] as StandardMaterial3D).duplicate() as StandardMaterial3D
	if _material_cache.size() >= MATERIAL_CACHE_LIMIT:
		_material_cache.erase(_material_cache.keys()[0])
	_material_cache[key] = material
	return material

## Nomes arquitetônicos para consumidores que selecionam materiais por região.
static func create_named_surface(seed: int, surface_name: String) -> StandardMaterial3D:
	var kind: int = SurfaceKind.PLASTER
	match surface_name.to_lower():
		"wall_interior":
			kind = SurfaceKind.PLASTER_INTERIOR
		"wall_tile", "azulejo":
			kind = SurfaceKind.WALL_TILE
		"ceiling", "teto":
			kind = SurfaceKind.CEILING
		"floor_ceramic_cozinha", "floor_ceramic_banheiro":
			kind = SurfaceKind.CERAMIC_WET
		"floor_ceramic_terracota":
			kind = SurfaceKind.CERAMIC_TERRACOTTA
		"floor_ceramic_cinza":
			kind = SurfaceKind.CERAMIC_GRAY
		_:
			if surface_name.begins_with("floor_ceramic"):
				kind = SurfaceKind.CERAMIC
			elif surface_name in ["concrete", "calcada", "muro"]:
				kind = SurfaceKind.CONCRETE
			elif surface_name in ["wood", "madeira"]:
				kind = SurfaceKind.WOOD
			elif surface_name in ["metal", "ferro"]:
				kind = SurfaceKind.METAL
			elif surface_name in ["roof", "telha"]:
				kind = SurfaceKind.TERRACOTTA
	return create_surface(seed, kind)

static func _generate_surface(seed: int, kind: int) -> StandardMaterial3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	# Grades periódicas, com interpolação suave e grão independente.
	var broad := _noise_grid(8, rng)
	var medium := _noise_grid(32, rng)
	var fine := _noise_grid(128, rng)
	var albedo := PackedByteArray()
	var rough := PackedByteArray()
	var normals := PackedByteArray()
	var heights := PackedFloat32Array()
	var pixels: int = TEXTURE_SIZE * TEXTURE_SIZE
	albedo.resize(pixels * 4)
	rough.resize(pixels * 4)
	normals.resize(pixels * 4)
	heights.resize(pixels)
	var base: Color = _base_color(kind)
	var span: float = _metric_span(kind)
	for y: int in TEXTURE_SIZE:
		for x: int in TEXTURE_SIZE:
			var index: int = y * TEXTURE_SIZE + x
			var offset: int = index * 4
			var low: float = _sample_grid(broad, 8, x, y) - 0.5
			var mid: float = _sample_grid(medium, 32, x, y) - 0.5
			var grain: float = _sample_grid(fine, 128, x, y) - 0.5
			var grit: float = rng.randf() - 0.5
			var tone: float = 1.0 + low * 0.025 + mid * 0.025 + grain * 0.10 + grit * 0.08
			var height: float = mid * 0.08 + grain * 0.32 + grit * 0.22
			var r: float = 0.91 + grain * 0.06
			var color: Color = base
			match kind:
				SurfaceKind.PLASTER:
					tone += mid * 0.025
					height += mid * 0.10
					r = 0.91 + grit * 0.07
				SurfaceKind.PLASTER_INTERIOR, SurfaceKind.CEILING:
					tone = 1.0 + mid * 0.012 + grain * 0.035 + grit * 0.025
					height = grain * 0.10 + grit * 0.10
					r = (0.89 if kind == SurfaceKind.PLASTER_INTERIOR else 0.95) + grit * 0.04
				SurfaceKind.CERAMIC, SurfaceKind.CERAMIC_WET, SurfaceKind.CERAMIC_TERRACOTTA, SurfaceKind.CERAMIC_GRAY, SurfaceKind.WALL_TILE:
					var tile_count: int = 2
					var tile_x: int = x * tile_count
					var tile_y: int = y * tile_count
					var cell_x: int = tile_x / TEXTURE_SIZE
					var cell_y: int = tile_y / TEXTURE_SIZE
					var fx: float = float(tile_x % TEXTURE_SIZE) / TEXTURE_SIZE
					var fy: float = float(tile_y % TEXTURE_SIZE) / TEXTURE_SIZE
					var edge: float = minf(minf(fx, 1.0 - fx), minf(fy, 1.0 - fy))
					# 5 mm de junta total, medidos na largura física da placa.
					var grout: float = 1.0 - smoothstep(0.0020 / (span / 2.0), 0.0030 / (span / 2.0), edge)
					var tile_tone: float = sin(float(cell_x * 19 + cell_y * 37 + seed) * 1.73) * 0.035
					tone = 1.0 + tile_tone + mid * 0.014 + grit * 0.008
					color = base.lerp(Color(0.38, 0.36, 0.32), grout * 0.80)
					height = grain * 0.025 + grit * 0.015 - grout * 0.65
					r = lerpf((0.25 if kind == SurfaceKind.WALL_TILE else 0.45) + grain * 0.025, 0.92, grout)
				SurfaceKind.CONCRETE:
					var u: float = float(x) / TEXTURE_SIZE
					var v: float = float(y) / TEXTURE_SIZE
					var joint: float = 1.0 - smoothstep(0.0008, 0.0025, minf(minf(u, 1.0-u), minf(v, 1.0-v)))
					tone -= joint * 0.19
					height -= joint * 0.45
					r = 0.88 + grit * 0.07
				SurfaceKind.WOOD:
					# Frequências inteiras e deslocamento periódico mantêm as bordas contínuas.
					var u: float = float(x) / TEXTURE_SIZE
					var phase: float = TAU * (u * 43.0 + low * 2.0 + mid * 0.35)
					var fiber: float = sin(phase) * 0.6 + sin(phase * 2.0) * 0.4
					tone = 1.0 + fiber * 0.14 + low * 0.12 + grit * 0.025
					height = fiber * 0.13 + grain * 0.035
					r = 0.68 + fiber * 0.065
				SurfaceKind.METAL:
					tone = 1.0 + grain * 0.045 + grit * 0.03
					height = grain * 0.035 + grit * 0.035
					r = 0.54 + grain * 0.08
				SurfaceKind.TERRACOTTA:
					var valley: float = pow(0.5 + 0.5 * cos(TAU * float(x) / TEXTURE_SIZE * 4.0), 4.0)
					tone -= valley * 0.10
					height += grain * 0.10
					r = 0.84 + grain * 0.08
				SurfaceKind.SOIL:
					color = Color(0.28, 0.25, 0.16).lerp(Color(0.23, 0.30, 0.15), smoothstep(-0.15, 0.15, low))
					r = 0.97
			albedo[offset] = _byte(color.r * tone)
			albedo[offset + 1] = _byte(color.g * tone)
			albedo[offset + 2] = _byte(color.b * tone)
			albedo[offset + 3] = 255
			var rb: int = _byte(r)
			rough[offset] = rb
			rough[offset + 1] = rb
			rough[offset + 2] = rb
			rough[offset + 3] = 255
			heights[index] = height
	# Sobel com vizinhança circular. Normal e roughness permanecem lineares.
	for y: int in TEXTURE_SIZE:
		var up: int = ((y - 1) & MASK) * TEXTURE_SIZE
		var row: int = y * TEXTURE_SIZE
		var down: int = ((y + 1) & MASK) * TEXTURE_SIZE
		for x: int in TEXTURE_SIZE:
			var l: int = (x - 1) & MASK
			var rr: int = (x + 1) & MASK
			var dx: float = (heights[up + rr] + 2.0 * heights[row + rr] + heights[down + rr]) - (heights[up + l] + 2.0 * heights[row + l] + heights[down + l])
			var dy: float = (heights[down + l] + 2.0 * heights[down + x] + heights[down + rr]) - (heights[up + l] + 2.0 * heights[up + x] + heights[up + rr])
			var n := Vector3(-dx * 0.55, dy * 0.55, 1.0).normalized()
			var offset: int = (row + x) * 4
			normals[offset] = _byte(n.x * 0.5 + 0.5)
			normals[offset + 1] = _byte(n.y * 0.5 + 0.5)
			normals[offset + 2] = _byte(n.z * 0.5 + 0.5)
			normals[offset + 3] = 255
	var material := StandardMaterial3D.new()
	material.albedo_texture = _texture(albedo)
	material.normal_texture = _texture(normals)
	material.roughness_texture = _texture(rough)
	material.normal_enabled = true
	material.normal_scale = 0.70 if kind == SurfaceKind.PLASTER else 0.60
	material.roughness = 1.0
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.uv1_scale = Vector3(1.0 / span, 1.0 / span, 1.0)
	if kind == SurfaceKind.METAL:
		material.metallic = 0.68
	return material

static func _noise_grid(size: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var grid := PackedFloat32Array()
	grid.resize(size * size)
	for i: int in grid.size():
		grid[i] = rng.randf()
	return grid

static func _sample_grid(grid: PackedFloat32Array, size: int, x: int, y: int) -> float:
	var gx: int = x * size
	var gy: int = y * size
	var ix: int = gx / TEXTURE_SIZE
	var iy: int = gy / TEXTURE_SIZE
	var fx: float = float(gx % TEXTURE_SIZE) / TEXTURE_SIZE
	var fy: float = float(gy % TEXTURE_SIZE) / TEXTURE_SIZE
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var nx: int = (ix + 1) % size
	var ny: int = (iy + 1) % size
	return lerpf(lerpf(grid[iy * size + ix], grid[iy * size + nx], fx),
		lerpf(grid[ny * size + ix], grid[ny * size + nx], fx), fy)

static func _byte(value: float) -> int:
	return clampi(roundi(value * 255.0), 0, 255)

static func _texture(data: PackedByteArray) -> ImageTexture:
	var image := Image.create_from_data(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGBA8, data)
	var result: Error = image.generate_mipmaps()
	if result != OK:
		push_warning("HouseSurfaceFactory: mipmaps: %s" % error_string(result))
	return ImageTexture.create_from_image(image)

static func _metric_span(kind: int) -> float:
	match kind:
		SurfaceKind.CERAMIC, SurfaceKind.CERAMIC_TERRACOTTA, SurfaceKind.CERAMIC_GRAY:
			return 0.90
		SurfaceKind.CERAMIC_WET:
			return 0.80
		SurfaceKind.WALL_TILE:
			return 0.40
		_:
			return 1.0

static func _base_color(kind: int) -> Color:
	# Valores sRGB gravados diretamente no mapa de albedo.
	match kind:
		SurfaceKind.PLASTER: return Color(0.79, 0.72, 0.60)
		SurfaceKind.PLASTER_INTERIOR: return Color(0.89, 0.87, 0.82)
		SurfaceKind.CEILING: return Color(0.91, 0.91, 0.88)
		SurfaceKind.CONCRETE: return Color(0.55, 0.54, 0.50)
		SurfaceKind.TERRACOTTA: return Color(0.64, 0.29, 0.16)
		SurfaceKind.WOOD: return Color(0.57, 0.34, 0.18)
		SurfaceKind.METAL: return Color(0.22, 0.24, 0.24)
		SurfaceKind.CERAMIC: return Color(0.70, 0.63, 0.53)
		SurfaceKind.CERAMIC_WET: return Color(0.79, 0.81, 0.79)
		SurfaceKind.CERAMIC_TERRACOTTA: return Color(0.66, 0.44, 0.32)
		SurfaceKind.CERAMIC_GRAY: return Color(0.62, 0.60, 0.56)
		SurfaceKind.WALL_TILE: return Color(0.83, 0.86, 0.83)
		_: return Color(0.40, 0.32, 0.22)
