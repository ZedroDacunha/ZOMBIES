## Gera materiais PBR com desgaste procedural reproduzível por seed.
## Texturas são criadas em CPU uma vez por construção; não há dependência de assets externos.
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
}

const TEXTURE_SIZE: int = 512

static var _material_cache: Dictionary = {}

static func create_surface(seed: int, kind: int) -> StandardMaterial3D:
	var cache_key: String = "%d:%d" % [seed, kind]
	if _material_cache.has(cache_key):
		return _material_cache[cache_key] as StandardMaterial3D
	var base_color: Color = _base_color(kind)
	var low_noise := FastNoiseLite.new()
	low_noise.seed = seed + int(kind) * 7919
	low_noise.frequency = 0.035
	low_noise.fractal_octaves = 3
	var detail_noise := FastNoiseLite.new()
	detail_noise.seed = seed + int(kind) * 104729 + 37
	detail_noise.frequency = 0.16
	detail_noise.fractal_octaves = 2

	var albedo_image := Image.create(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
	var roughness_image := Image.create(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
	var normal_image := Image.create(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
	var height_values := PackedFloat32Array()
	height_values.resize(TEXTURE_SIZE * TEXTURE_SIZE)

	for y in TEXTURE_SIZE:
		var vertical: float = 1.0 - float(y) / float(TEXTURE_SIZE - 1)
		for x in TEXTURE_SIZE:
			var low: float = (low_noise.get_noise_2d(float(x), float(y)) + 1.0) * 0.5
			var detail: float = (detail_noise.get_noise_2d(float(x), float(y)) + 1.0) * 0.5
			var grain: float = (detail_noise.get_noise_2d(float(x) * 2.3, float(y) * 0.65) + 1.0) * 0.5
			var variation: float = 0.88 + low * 0.13 + detail * 0.055
			var color: Color = base_color * variation
			var roughness_value: float = 0.78 + (1.0 - detail) * 0.16
			var height_value: float = 0.45 + detail * 0.16 + low * 0.08

			match kind:
				SurfaceKind.PLASTER:
					var damp_band: float = 1.0 - smoothstep(0.08, 0.34, vertical)
					var damp_patches: float = smoothstep(0.40, 0.82, low) * damp_band
					color = color.lerp(Color(0.25, 0.28, 0.23, 1.0), damp_band * 0.30 + damp_patches * 0.12)
					var chipped_area: float = smoothstep(0.76, 0.94, low * 0.72 + detail * 0.28)
					var chip_mask: float = smoothstep(0.56, 0.78, detail)
					color = color.lerp(Color(0.57, 0.25, 0.13, 1.0), chipped_area * chip_mask * 0.26)
					roughness_value = 0.86 + damp_band * 0.08
					height_value += chipped_area * 0.08
				SurfaceKind.CONCRETE:
					var stain: float = smoothstep(0.55, 0.88, low) * 0.26
					color = color.lerp(Color(0.23, 0.24, 0.22, 1.0), stain)
					color = color * (0.94 + grain * 0.08)
					roughness_value = 0.92
				SurfaceKind.TERRACOTTA:
					var soot: float = smoothstep(0.72, 0.94, low) * 0.14
					color = color.lerp(Color(0.25, 0.16, 0.12, 1.0), soot)
					color = color * (0.94 + detail * 0.12)
					roughness_value = 0.82 + low * 0.10
				SurfaceKind.WOOD:
					# Veios finos quase verticais: variação principal no eixo X da textura.
					var fiber: float = 0.94 + sin(float(x) * 0.34 + low * 2.0) * 0.055
					var wood_grain: float = 0.88 + grain * 0.16
					color = color * wood_grain * fiber
					var aged_edges: float = smoothstep(0.76, 0.96, low) * 0.12
					color = color.lerp(Color(0.17, 0.11, 0.07, 1.0), aged_edges)
					height_value += sin(float(x) * 0.34 + low * 2.0) * 0.012
					roughness_value = 0.78 + detail * 0.16
				SurfaceKind.METAL:
					var rust: float = smoothstep(0.61, 0.82, low * 0.68 + detail * 0.32)
					color = color.lerp(Color(0.40, 0.18, 0.08, 1.0), rust * 0.72)
					roughness_value = 0.50 + rust * 0.36
				SurfaceKind.SOIL:
					var grass_mask: float = smoothstep(0.42, 0.64, low)
					var soil_color := Color(0.25, 0.18, 0.11, 1.0)
					var grass_color := Color(0.20, 0.27, 0.14, 1.0)
					color = soil_color.lerp(grass_color, grass_mask)
					color = color * (0.88 + detail * 0.22)
					roughness_value = 0.98
				SurfaceKind.CERAMIC:
					# Rejunte em grade nos dois eixos, sem faixas unidimensionais.
					var tile_u: float = absf(fposmod(float(x) / 64.0, 1.0) - 0.5)
					var tile_v: float = absf(fposmod(float(y) / 64.0, 1.0) - 0.5)
					var grout_u: float = 1.0 - smoothstep(0.455, 0.485, tile_u)
					var grout_v: float = 1.0 - smoothstep(0.455, 0.485, tile_v)
					var grout: float = maxf(grout_u, grout_v)
					color = color * (0.91 + detail * 0.13)
					color = color.lerp(Color(0.31, 0.27, 0.23, 1.0), grout * 0.16)
					roughness_value = 0.67 + low * 0.12

			albedo_image.set_pixel(x, y, Color(color.r, color.g, color.b, 1.0))
			roughness_image.set_pixel(x, y, Color(roughness_value, roughness_value, roughness_value, 1.0))
			height_values[y * TEXTURE_SIZE + x] = height_value

	for y in TEXTURE_SIZE:
		for x in TEXTURE_SIZE:
			var left_index: int = y * TEXTURE_SIZE + maxi(x - 1, 0)
			var right_index: int = y * TEXTURE_SIZE + mini(x + 1, TEXTURE_SIZE - 1)
			var up_index: int = maxi(y - 1, 0) * TEXTURE_SIZE + x
			var down_index: int = mini(y + 1, TEXTURE_SIZE - 1) * TEXTURE_SIZE + x
			var dx: float = (height_values[right_index] - height_values[left_index]) * 2.4
			var dy: float = (height_values[down_index] - height_values[up_index]) * 2.4
			var normal := Vector3(-dx, -dy, 1.0).normalized()
			normal_image.set_pixel(
				x,
				y,
				Color(normal.x * 0.5 + 0.5, normal.y * 0.5 + 0.5, normal.z * 0.5 + 0.5, 1.0)
			)

	var material := StandardMaterial3D.new()
	material.albedo_color = Color.WHITE
	material.albedo_texture = _create_mipmapped_texture(albedo_image)
	material.roughness = 0.88
	material.roughness_texture = _create_mipmapped_texture(roughness_image)
	material.normal_enabled = true
	material.normal_texture = _create_mipmapped_texture(normal_image)
	material.normal_scale = 0.28
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if kind == SurfaceKind.METAL:
		material.metallic = 0.68
		material.roughness = 0.62
	elif kind == SurfaceKind.TERRACOTTA:
		material.roughness = 0.86
	elif kind == SurfaceKind.CERAMIC:
		material.roughness = 0.72
	_material_cache[cache_key] = material
	return material

static func _create_mipmapped_texture(image: Image) -> ImageTexture:
	var mip_error: Error = image.generate_mipmaps()
	if mip_error != OK:
		push_warning("HouseSurfaceFactory: falha ao gerar mipmaps (%s)" % error_string(mip_error))
	return ImageTexture.create_from_image(image)

static func _base_color(kind: int) -> Color:
	match kind:
		SurfaceKind.PLASTER:
			return Color(0.76, 0.70, 0.60, 1.0)
		SurfaceKind.CONCRETE:
			return Color(0.52, 0.51, 0.47, 1.0)
		SurfaceKind.TERRACOTTA:
			return Color(0.52, 0.22, 0.12, 1.0)
		SurfaceKind.WOOD:
			return Color(0.34, 0.20, 0.11, 1.0)
		SurfaceKind.METAL:
			return Color(0.19, 0.21, 0.20, 1.0)
		SurfaceKind.SOIL:
			return Color(0.30, 0.25, 0.17, 1.0)
		SurfaceKind.CERAMIC:
			return Color(0.64, 0.57, 0.47, 1.0)
		_:
			return Color(0.7, 0.7, 0.7, 1.0)
