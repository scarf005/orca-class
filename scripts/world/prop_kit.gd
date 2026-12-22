class_name PropKit
## Low-poly meshes for the stage's scenery, cached by kind and variant.

const ROOF_COLORS: Array[Color] = [Palette.PERIWINKLE, Palette.CORAL, Palette.TEAL, Palette.MINT, Palette.SKY, Palette.MAUVE]
const WALL_COLORS: Array[Color] = [Palette.CREAM, Palette.MIST, Palette.CONCRETE, Palette.PEACH, Palette.BUTTER]
const CAR_COLORS: Array[Color] = [Palette.SKY, Palette.BLUSH, Palette.BUTTER, Palette.MIST, Palette.MINT]

static var _cache := {}
static var _pieces := {}
const COLLAPSE_PIECES := 12


## Partition the actual vertex-colored scenery into at most twelve chunks. Materials (including
## fungal glow) survive; the upper third is separate so the roof can cave before the walls.
static func collapse_pieces(source: Mesh) -> Array[Mesh]:
	var key := source.get_instance_id()
	if _pieces.has(key):
		return _pieces[key]
	var bounds := source.get_aabb()
	var chunks: Array[ArrayMesh] = []
	for i in COLLAPSE_PIECES:
		chunks.append(ArrayMesh.new())
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var bins: Array[Array] = []
		for i in COLLAPSE_PIECES:
			bins.append([PackedVector3Array(), PackedVector3Array(), PackedColorArray()])
		var count := indices.size() if not indices.is_empty() else vertices.size()
		for triangle in range(0, count, 3):
			var ids: Array[int] = []
			var center := Vector3.ZERO
			for corner in 3:
				var id := indices[triangle + corner] if not indices.is_empty() else triangle + corner
				ids.append(id)
				center += vertices[id] / 3.0
			var relative := (center - bounds.position) / bounds.size.max(Vector3.ONE * 0.001)
			var bin := mini(int(relative.y * 3.0), 2) * 4 + int(relative.x >= 0.5) * 2 + int(relative.z >= 0.5)
			for id in ids:
				bins[bin][0].append(vertices[id])
				bins[bin][1].append(normals[id])
				bins[bin][2].append(colors[id])
		for i in COLLAPSE_PIECES:
			if bins[i][0].is_empty():
				continue
			var piece := []
			piece.resize(Mesh.ARRAY_MAX)
			piece[Mesh.ARRAY_VERTEX] = bins[i][0]
			piece[Mesh.ARRAY_NORMAL] = bins[i][1]
			piece[Mesh.ARRAY_COLOR] = bins[i][2]
			chunks[i].add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, piece)
			chunks[i].surface_set_material(chunks[i].get_surface_count() - 1, source.surface_get_material(surface))
	var result: Array[Mesh] = []
	for chunk in chunks:
		if chunk.get_surface_count() > 0:
			result.append(chunk)
	_pieces[key] = result
	return result


static func mesh(kind: String, variant := 0) -> Mesh:
	var key := "%s:%d" % [kind, variant]
	if not _cache.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(key)
		_cache[key] = CityKit.decor("rubble" if kind == "city_rubble" else kind, variant) if kind in ["streetlamp", "traffic_light", "road_sign", "raft", "city_rubble", "subway_entrance"] else Callable(PropKit, kind).call(variant, rng)
	return _cache[key]


## City structures share the same measured box for drawing, cover and walking surfaces.
static func structure_mesh(kind: String, size: Vector3, variant: int) -> Mesh:
	var key := "%s:%s:%d" % [kind, size, variant]
	if _cache.has(key):
		return _cache[key]
	if kind == "jungle_building":
		_cache[key] = CityKit.overgrown(size, variant)
		return _cache[key]
	if kind in ["city_building", "city_ruin", "city_leaning", "city_terminal", "city_department", "city_clock", "city_toppled", "city_sag_span", "container", "ship", "tunnel_roof", "tunnel_wall"]:
		var mesh_kind: String = {
			"city_building": "tower", "city_ruin": "ruin", "city_leaning": "tower", "city_terminal": "terminal",
			"city_department": "department", "city_clock": "clock", "city_toppled": "toppled",
			"city_sag_span": "sag_span", "container": "container", "ship": "ship",
			"tunnel_roof": "tunnel_roof", "tunnel_wall": "tunnel_wall"
		}[kind]
		_cache[key] = Callable(CityKit, mesh_kind).call(size, variant)
		return _cache[key]
	var b := LowPoly.new()
	b.box(_xf(Vector3(0, size.y * 0.5, 0)), size, Palette.STONE)
	if kind == "city_deck":
		var along_x := size.x >= size.z
		for side in [-1.0, 1.0]:
			var at := Vector3(0, size.y + 0.4, side * (size.z * 0.5 - 0.2)) if along_x else Vector3(side * (size.x * 0.5 - 0.2), size.y + 0.4, 0)
			b.box(_xf(at), Vector3(size.x, 0.8, 0.4) if along_x else Vector3(0.4, 0.8, size.z), Palette.MIST)
		var length := size.x if along_x else size.z
		for offset in range(-int(length * 0.5) + 3, int(length * 0.5), 12):
			var at := Vector3(float(offset), size.y + 0.02, 0) if along_x else Vector3(0, size.y + 0.02, float(offset))
			b.box(_xf(at), Vector3(5, 0.03, 0.22) if along_x else Vector3(0.22, 0.03, 5), Palette.CREAM)
	elif kind == "city_pier":
		b.box(_xf(Vector3(0, size.y - 0.4, 0)), Vector3(size.x + 1.0, 0.8, size.z + 1.0), Palette.CONCRETE)
	_cache[key] = b.mesh()
	return _cache[key]


static func _window(b: LowPoly, center: Vector3, half_width: Vector3, color: Color, facing: float) -> void:
	var up := Vector3.UP * 0.85
	var a := center - half_width - up
	var c := center + half_width - up
	var e := center + half_width + up
	var f := center - half_width + up
	if facing < 0.0:
		b.tri(a, e, c, color)
		b.tri(a, f, e, color)
	else:
		b.tri(a, c, e, color)
		b.tri(a, e, f, color)


static func _xf(pos: Vector3, yaw := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), pos)


static func house(variant: int, rng: RandomNumberGenerator) -> Mesh:
	return _house(LowPoly.new(), variant, Vector2(rng.randf_range(7.0, 9.0), rng.randf_range(5.0, 6.0))).mesh()


## A vine-wrapped tower at a typical size; the stage's ruins are measured and drawn through `structure_mesh`.
static func jungle_building(variant: int, _rng: RandomNumberGenerator) -> Mesh:
	return CityKit.overgrown(Vector3(14.0, 36.0, 14.0), variant)


static func kiosk(variant: int, _rng: RandomNumberGenerator) -> Mesh:
	return CityKit.decor("kiosk", variant)


static func bus_shelter(variant: int, _rng: RandomNumberGenerator) -> Mesh:
	return CityKit.decor("bus_shelter", variant)


static func barricade(variant: int, _rng: RandomNumberGenerator) -> Mesh:
	return CityKit.decor("barricade", variant)


static func bus_wreck(variant: int, _rng: RandomNumberGenerator) -> Mesh:
	return CityKit.decor("bus_wreck", variant)


static func city_shop(variant: int, rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	var width := rng.randf_range(6.0, 8.0)
	var depth := rng.randf_range(5.0, 7.0)
	var floors := 2 if variant % 3 else 3
	var height := float(floors) * 2.8
	var wall: Color = [Palette.CONCRETE, Palette.MIST, Palette.PEACH][variant % 3]
	b.box(_xf(Vector3(0, height * 0.5, 0)), Vector3(width, height, depth), wall)
	for floor_index in floors:
		var y := 1.1 + floor_index * 2.8
		b.box(_xf(Vector3(0, y, depth * 0.5 + 0.05)), Vector3(width * 0.72, 1.25, 0.08), Palette.SLATE)
		b.box(_xf(Vector3(0, y - 0.75, depth * 0.5 + 0.1)), Vector3(width * 0.78, 0.12, 0.1), Palette.MIST)
	b.box(_xf(Vector3(0, height + 0.25, 0)), Vector3(width + 0.5, 0.5, depth + 0.5), Palette.CORAL if variant % 2 else Palette.TEAL)
	# A Korean shop sign across the front above the ground floor, and a smaller one on the upper floor.
	for row in 2:
		var color: Color = CityKit.SIGNS[(variant + row * 3) % CityKit.SIGNS.size()]
		var y := 2.35 + row * 2.8
		var sign_width := width * (0.92 if row == 0 else 0.55)
		b.glow = row == 0 and variant % 2 == 0
		b.box(_xf(Vector3(0, y, depth * 0.5 + 0.18)), Vector3(sign_width, 0.95, 0.12), color)
		b.glow = false
		CityKit._glyphs(b, Vector3(0, y, depth * 0.5 + 0.26), Vector3.RIGHT, Vector3.BACK, sign_width - 0.5, 0.6, Palette.INK if color.get_luminance() > 0.6 else Palette.WHITE, rng)
	b.box(_xf(Vector3(0, 0.75, depth * 0.5 + 0.06)), Vector3(width * 0.8, 1.5, 0.06), Palette.ASH) # Shutter.
	return b.mesh()


static func _house(b: LowPoly, variant: int, size: Vector2) -> LowPoly:
	if variant % 4 in [1, 3]:
		return _flat_house(b, variant, size)
	var wall: Color = [Palette.CREAM, Palette.CONCRETE, Palette.MIST][variant % 3]
	var roof: Color = [Palette.SLATE, Palette.CORAL, Palette.TEAL, Palette.SKY, Palette.STONE, Palette.SAGE][variant % 6]
	var w := size.x
	var d := size.y
	var front := d * 0.5 + 0.65
	b.box(_xf(Vector3(0, 0.3, 0)), Vector3(w + 0.3, 0.6, d + 0.3), Palette.STONE)
	b.box(_xf(Vector3(0, 1.8, 0)), Vector3(w, 2.6, d), wall)
	# A renovated farmhouse: metal roof over the old body, glazed-in 툇마루 below the eaves.
	_farm_roof(b, Vector3(0, 3.1, 0), Vector3(w + 1.2, 1.1, d + 1.6), roof, variant % 3 == 2)
	b.box(_xf(Vector3(0, 0.65, d * 0.5 + 0.35)), Vector3(w * 0.84, 0.3, 0.9), Palette.CONCRETE)
	b.box(_xf(Vector3(0, 1.65, front - 0.35)), Vector3(w * 0.84, 1.9, 0.7), wall)
	b.box(_xf(Vector3(w * 0.12, 1.85, front + 0.01)), Vector3(w * 0.48, 1.25, 0.06), Palette.SLATE)
	for y in [1.2, 1.85, 2.5]:
		b.box(_xf(Vector3(w * 0.12, y, front + 0.06)), Vector3(w * 0.5, 0.07, 0.06), Palette.MIST)
	for x in [-0.12, 0.0, 0.12, 0.24, 0.36]:
		b.box(_xf(Vector3(w * x, 1.85, front + 0.07)), Vector3(0.07, 1.35, 0.07), Palette.ASH)
	var door := -w * 0.28
	b.box(_xf(Vector3(door, 1.65, front + 0.02)), Vector3(1.05, 1.9, 0.07), Palette.ASH)
	b.box(_xf(Vector3(door, 1.9, front + 0.07)), Vector3(0.85, 1.15, 0.06), Palette.SLATE)
	b.box(_xf(Vector3(door + 0.33, 1.45, front + 0.12)), Vector3(0.06, 0.25, 0.08), Palette.INK)
	for step in 2:
		b.box(_xf(Vector3(door, 0.15 + step * 0.15, front + 0.7 - step * 0.2)), Vector3(1.5, 0.3, 1.0 - step * 0.4), Palette.CONCRETE)
	b.box(_xf(Vector3(0, 2.68, front - 0.25)), Vector3(w * 0.9, 0.12, 1.0), roof)
	# Broad sliding windows on the sides, with a small sill and metal frames.
	for side in [-1.0, 1.0]:
		b.box(_xf(Vector3(side * (w * 0.5 + 0.02), 1.85, -0.4)), Vector3(0.06, 1.25, 2.1), Palette.ASH)
		b.box(_xf(Vector3(side * (w * 0.5 + 0.06), 1.85, -0.4)), Vector3(0.05, 1.08, 1.94), Palette.SLATE)
		b.box(_xf(Vector3(side * (w * 0.5 + 0.1), 1.85, -0.4)), Vector3(0.06, 1.16, 0.07), Palette.MIST)
		b.box(_xf(Vector3(side * (w * 0.5 + 0.08), 1.18, -0.4)), Vector3(0.22, 0.12, 2.25), Palette.CONCRETE)
		if variant % 3 == 1:
			# Exposed masonry along the lower wall; keep it broad enough to survive dithering.
			b.box(_xf(Vector3(side * (w * 0.5 + 0.01), 0.88, 0)), Vector3(0.04, 0.55, d), Palette.OCHRE)
			for y in [0.7, 0.9, 1.1]:
				b.box(_xf(Vector3(side * (w * 0.5 + 0.04), y, 0)), Vector3(0.03, 0.025, d), Palette.CONCRETE)
	# Gutter and downpipe replace the oversized chimney on the ridge.
	b.box(_xf(Vector3(0, 3.08, d * 0.5 + 0.81)), Vector3(w + 1.3, 0.12, 0.12), Palette.ASH)
	b.prism(_xf(Vector3(w * 0.46, 0.6, d * 0.5 + 0.81)), 0.07, 2.5, 6, Palette.ASH)
	if variant % 2 == 0:
		b.prism(Transform3D(Basis(Vector3.RIGHT, 1.2), Vector3(-w * 0.4, 3.2, -d * 0.4)), 0.35, 0.08, 6, Palette.WHITE)
	return b


## Masonry village houses with a usable, green waterproofed concrete rooftop.
static func _flat_house(b: LowPoly, variant: int, size: Vector2) -> LowPoly:
	b.vivid = true
	var w := size.x
	var d := size.y
	var brick := variant % 4 == 1
	var two_storeys := variant % 8 == 1
	var roof_y := 4.5 if two_storeys else 3.1
	var wall := Palette.OCHRE if brick else Palette.CONCRETE
	var front := d * 0.5
	b.box(_xf(Vector3(0, 0.3, 0)), Vector3(w + 0.25, 0.6, d + 0.25), Palette.STONE)
	b.box(_xf(Vector3(0, (roof_y + 0.6) * 0.5, 0)), Vector3(w, roof_y - 0.6, d), wall)
	if brick:
		# Staggered mortar joints on the actual facade, without a texture or extra material.
		for side in [-1.0, 1.0]:
			for axis in 2:
				var length := w if axis == 0 else d
				var face := Transform3D(Basis(Vector3.UP, PI * 0.5 * axis), Vector3(0, 0, side * (d * 0.5 + 0.01)) if axis == 0 else Vector3(side * (w * 0.5 + 0.01), 0, 0))
				for row in int((roof_y - 0.6) / 0.25):
					var y := 0.6 + row * 0.25
					b.quad(face * Vector3(-length * 0.5, y, 0), face * Vector3(length * 0.5, y, 0), face * Vector3(length * 0.5, y + 0.025, 0), face * Vector3(-length * 0.5, y + 0.025, 0), Palette.STONE, face.basis.z * side)
					for column in range(1, int(length / 0.7)):
						var x := -length * 0.5 + column * 0.7 + (row % 2) * 0.35
						b.quad(face * Vector3(x, y, 0), face * Vector3(x + 0.025, y, 0), face * Vector3(x + 0.025, y + 0.25, 0), face * Vector3(x, y + 0.25, 0), Palette.STONE, face.basis.z * side)
	# The roof is an inset green plane, not a green pitched roof.
	b.box(_xf(Vector3(0, roof_y + 0.05, 0)), Vector3(w + 0.35, 0.2, d + 0.35), Palette.CONCRETE)
	b.box(_xf(Vector3(0, roof_y + 0.16, 0)), Vector3(w - 0.25, 0.04, d - 0.25), Palette.PINE)
	for side in [-1.0, 1.0]:
		b.box(_xf(Vector3(0, roof_y + 0.32, side * d * 0.5)), Vector3(w + 0.2, 0.35, 0.2), wall, Palette.CONCRETE)
		b.box(_xf(Vector3(side * w * 0.5, roof_y + 0.32, 0)), Vector3(0.2, 0.35, d), wall, Palette.CONCRETE)
	if two_storeys:
		b.box(_xf(Vector3(0, 2.7, 0)), Vector3(w + 0.12, 0.16, d + 0.12), Palette.CREAM)
	else:
		# Rooftop access room on the lower houses; taller houses keep their roof unobstructed.
		b.box(_xf(Vector3(-w * 0.28, 4.05, -d * 0.25)), Vector3(1.45, 1.6, 1.35), wall)
		b.box(_xf(Vector3(-w * 0.28, 4.9, -d * 0.25)), Vector3(1.65, 0.1, 1.55), Palette.CONCRETE, Palette.PINE)
		b.box(_xf(Vector3(-w * 0.28, 4.0, -d * 0.25 + 0.69)), Vector3(0.65, 1.4, 0.05), Palette.DUSK)
	var door := -w * 0.28
	b.box(_xf(Vector3(door, 1.6, front + 0.03)), Vector3(1.1, 2.0, 0.08), Palette.CONCRETE)
	b.box(_xf(Vector3(door, 1.6, front + 0.08)), Vector3(0.9, 1.85, 0.06), Palette.DUSK)
	b.box(_xf(Vector3(door, 2.1, front + 0.12)), Vector3(0.65, 0.65, 0.05), Palette.SLATE)
	b.box(_xf(Vector3(door, 2.7, front + 0.35)), Vector3(1.5, 0.12, 0.8), Palette.CONCRETE)
	for step in 2:
		b.box(_xf(Vector3(door, 0.15 + step * 0.15, front + 0.65 - step * 0.2)), Vector3(1.4, 0.3, 0.95 - step * 0.4), Palette.CONCRETE)
	for y in ([1.85, 3.65] if two_storeys else [1.85]):
		for x in ([door, 0.0, w * 0.28] if y > 3.0 else [0.0, w * 0.28]):
			b.box(_xf(Vector3(x, y, front + 0.03)), Vector3(1.55, 1.25, 0.08), Palette.CONCRETE)
			b.box(_xf(Vector3(x, y, front + 0.08)), Vector3(1.35, 1.05, 0.06), Palette.SLATE)
			b.box(_xf(Vector3(x, y, front + 0.12)), Vector3(0.06, 1.1, 0.06), Palette.MIST)
		for side in [-1.0, 1.0]:
			b.box(_xf(Vector3(side * (w * 0.5 + 0.03), y, 0)), Vector3(0.08, 1.25, 2.0), Palette.CONCRETE)
			b.box(_xf(Vector3(side * (w * 0.5 + 0.08), y, 0)), Vector3(0.06, 1.05, 1.8), Palette.SLATE)
			b.box(_xf(Vector3(side * (w * 0.5 + 0.12), y, 0)), Vector3(0.06, 1.1, 0.06), Palette.MIST)
	return b


## Shallow corrugated roof, hipped on older bodies and gabled on simpler renovations.
static func _farm_roof(b: LowPoly, p: Vector3, size: Vector3, color: Color, gabled: bool) -> void:
	var x := size.x * 0.5
	var z := size.z * 0.5
	var ridge := x if gabled else x - z * 0.65
	var left := p + Vector3(-ridge, size.y, 0)
	var right := p + Vector3(ridge, size.y, 0)
	b.box(_xf(p), Vector3(size.x, 0.14, size.z), color)
	for side in [-1.0, 1.0]:
		var a := p + Vector3(-x, 0, side * z)
		var c := p + Vector3(x, 0, side * z)
		b.quad(a, c, right, left, color, Vector3(0, z, side * size.y))
		var end := p + Vector3(side * x, 0, 0)
		b.tri(end + Vector3(0, 0, -z), end + Vector3(0, 0, z), right if side > 0 else left, color, Vector3(side, 1, 0))
		# Raised seams, not a high-frequency texture that aliases through the dither pass.
		for i in range(-int(ridge / 0.65), int(ridge / 0.65) + 1):
			var seam := p + Vector3(i * 0.65, 0.025, side * z)
			var top := p + Vector3(i * 0.65, size.y + 0.025, 0)
			b.quad(seam, seam + Vector3.RIGHT * 0.035, top + Vector3.RIGHT * 0.035, top, Palette.ASH, Vector3.UP)
	b.box(_xf(p + Vector3(0, size.y, 0)), Vector3(ridge * 2.0 + 0.15, 0.12, 0.18), color)


static func rubble(variant: int, rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	var colors := [Palette.STONE, Palette.CONCRETE, Palette.WOOD, ROOF_COLORS[variant % ROOF_COLORS.size()]]
	for i in 9:
		var p := Vector3(rng.randf_range(-3, 3), rng.randf_range(0.0, 0.6), rng.randf_range(-2.5, 2.5))
		b.box(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5))), p), Vector3(rng.randf_range(0.8, 2.5), rng.randf_range(0.3, 1.0), rng.randf_range(0.8, 2.0)), colors[i % colors.size()])
	return b.mesh()


static func wall(variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.box(_xf(Vector3(0, 0.8, 0)), Vector3(6.0, 1.6, 0.25), WALL_COLORS[(variant + 2) % WALL_COLORS.size()])
	b.box(_xf(Vector3(0, 1.65, 0)), Vector3(6.2, 0.12, 0.4), Palette.STONE)
	return b.mesh()


static func jars(_variant: int, rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.box(_xf(Vector3(0, 0.2, 0)), Vector3(3.2, 0.4, 2.2), Palette.STONE)
	for i in 7:
		var p := Vector3(-1.1 + (i % 4) * 0.72, 0.4, -0.5 + (i / 4) * 0.9)
		var s := rng.randf_range(0.8, 1.15)
		b.prism(_xf(p), 0.22 * s, 0.25 * s, 7, Palette.WOOD, 0.36 * s)
		b.prism(_xf(p + Vector3(0, 0.25 * s, 0)), 0.36 * s, 0.35 * s, 7, Palette.WOOD, 0.24 * s)
		b.prism(_xf(p + Vector3(0, 0.6 * s, 0)), 0.26 * s, 0.07, 7, Palette.INK, 0.2 * s)
	return b.mesh()


static func greenhouse(variant: int, rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	var length := 16.0
	var r := 3.0
	var steps := 5
	for i in steps:
		var a0 := PI * i / steps
		var a1 := PI * (i + 1) / steps
		var p0 := Vector3(cos(a0) * r, sin(a0) * r * 0.9, 0)
		var p1 := Vector3(cos(a1) * r, sin(a1) * r * 0.9, 0)
		var z := Vector3(0, 0, length * 0.5)
		var color := Palette.MIST if (i + variant) % 2 == 0 else Palette.WHITE
		b.quad(p0 - z, p1 - z, p1 + z, p0 + z, color, (p0 + p1) * 0.5)
		b.tri(Vector3.ZERO - z, p0 - z, p1 - z, Palette.MIST, Vector3.BACK * -1)
		b.tri(Vector3.ZERO + z, p0 + z, p1 + z, Palette.MIST, Vector3.BACK)
	# Ribs and a torn flap.
	for k in 5:
		var zc := -length * 0.5 + k * length / 4.0
		b.box(_xf(Vector3(0, r * 0.9 + 0.02, zc)), Vector3(0.6, 0.06, 0.1), Palette.STONE)
	# Fungus bursting out of the side.
	for i in 3:
		b.blob(_xf(Vector3(rng.randf_range(-2.5, 2.5), rng.randf_range(0.5, 1.5), rng.randf_range(-6, 6))), rng.randf_range(0.8, 1.5), Palette.FUNGUS if i % 2 == 0 else Palette.LILAC, 0, 0.35, i)
	return b.mesh()


static func pole(_variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.prism(Transform3D(), 0.18, 10.0, 6, Palette.CONCRETE, 0.13)
	b.box(_xf(Vector3(0, 9.2, 0)), Vector3(2.4, 0.14, 0.14), Palette.STONE)
	b.prism(_xf(Vector3(0.4, 7.4, 0.3)), 0.3, 0.9, 6, Palette.ASH)
	for x in [-1.0, 0.0, 1.0]:
		b.prism(_xf(Vector3(x, 9.27, 0)), 0.06, 0.2, 4, Palette.WHITE)
	return b.mesh()


static func persimmon(variant: int, rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.prism(Transform3D(Basis(Vector3.BACK, rng.randf_range(-0.15, 0.15)), Vector3.ZERO), 0.25, 2.6, 5, Palette.WOOD, 0.16)
	for i in 4:
		var p := Vector3(rng.randf_range(-1.4, 1.4), rng.randf_range(2.6, 3.8), rng.randf_range(-1.4, 1.4))
		b.blob(_xf(p), rng.randf_range(1.1, 1.7), Palette.PINE if (i + variant) % 3 else Palette.SAGE, 0, 0.3, i + variant)
	b.glow = true
	for i in 9:
		var p := Vector3(rng.randf_range(-2.0, 2.0), rng.randf_range(2.2, 4.4), rng.randf_range(-2.0, 2.0))
		b.blob(_xf(p), 0.2, Palette.PEACH if i % 2 else Palette.CORAL, 0)
	return b.mesh()


static func zelkova(_variant: int, rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.prism(Transform3D(), 1.1, 5.0, 7, Palette.WOOD, 0.7)
	for i in 4:
		var angle := i * TAU / 4.0 + 0.4
		b.prism(Transform3D(Basis(Vector3(cos(angle), 0, sin(angle)).cross(Vector3.UP), 0.7), Vector3(0, 4.0, 0)), 0.45, 4.5, 5, Palette.WOOD, 0.2)
	for i in 9:
		var p := Vector3(rng.randf_range(-6, 6), rng.randf_range(7, 11), rng.randf_range(-6, 6))
		b.blob(_xf(p), rng.randf_range(2.6, 3.8), [Palette.PINE, Palette.SAGE, Palette.MOSS][i % 3], 1 if i < 2 else 0, 0.25, i)
	# A shrine rope (금줄) around the trunk.
	b.prism(_xf(Vector3(0, 1.6, 0)), 1.12, 0.15, 7, Palette.STRAW)
	return b.mesh()


static func pavilion(_variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.box(_xf(Vector3(0, 0.9, 0)), Vector3(4.6, 0.25, 4.6), Palette.WOOD)
	for x in [-2.0, 2.0]:
		for z in [-2.0, 2.0]:
			b.prism(_xf(Vector3(x, 0, z)), 0.16, 3.3, 6, Palette.CORAL)
	b.box(_xf(Vector3(0, 3.4, 0)), Vector3(5.2, 0.3, 5.2), Palette.CORAL)
	# Hip roof with upturned corners.
	b.prism(Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(0, 3.55, 0)), 4.6, 1.8, 4, Palette.SLATE, 0.6)
	b.prism(Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(0, 5.35, 0)), 0.6, 0.3, 4, Palette.DUSK, 0.2)
	return b.mesh()


static func bus_stop(_variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.box(_xf(Vector3(0, 1.3, -0.8)), Vector3(3.6, 2.6, 0.12), Palette.MIST)
	b.box(_xf(Vector3(0, 2.7, 0)), Vector3(4.0, 0.15, 1.9), Palette.SKY)
	for x in [-1.7, 1.7]:
		b.box(_xf(Vector3(x, 1.3, 0.8)), Vector3(0.12, 2.6, 0.12), Palette.STONE)
	b.box(_xf(Vector3(0, 0.5, -0.4)), Vector3(3.0, 0.1, 0.5), Palette.WOOD)
	b.prism(_xf(Vector3(2.3, 0, 0.6)), 0.06, 2.8, 4, Palette.STONE)
	b.box(_xf(Vector3(2.3, 2.9, 0.6)), Vector3(0.7, 0.7, 0.06), Palette.PERIWINKLE)
	return b.mesh()


static func cultivator(_variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	# Two-wheel tractor pulling a small trailer; long handlebars.
	b.box(_xf(Vector3(0, 1.0, -1.4)), Vector3(0.9, 0.8, 1.2), Palette.CORAL)
	b.prism(_xf(Vector3(0, 1.4, -1.9)), 0.3, 0.5, 6, Palette.SLATE)
	for x in [-0.7, 0.7]:
		b.prism(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(x, 0.6, -1.4)), 0.6, 0.3, 8, Palette.INK)
		b.box(Transform3D(Basis(Vector3.RIGHT, -0.4), Vector3(x * 0.6, 1.6, -0.3)), Vector3(0.08, 0.08, 2.2), Palette.STONE)
	b.box(_xf(Vector3(0, 0.9, 1.4)), Vector3(1.8, 0.5, 2.4), Palette.SKY)
	b.box(_xf(Vector3(0, 0.6, 1.4)), Vector3(1.6, 0.1, 2.2), Palette.STONE)
	b.prism(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(1.0, 0.4, 1.6)), 0.4, 0.2, 7, Palette.INK)
	b.prism(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(-1.2, 0.4, 1.6)), 0.4, 0.2, 7, Palette.INK)
	return b.mesh()


static func bale(_variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.prism(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(-0.75, 0.75, 0)), 0.78, 1.5, 9, Palette.WHITE, -1.0, Palette.CREAM)
	return b.mesh()


static func church(_variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.box(_xf(Vector3(0, 3.0, 0)), Vector3(9.0, 6.0, 15.0), Palette.WHITE)
	b.gable(_xf(Vector3(0, 6.0, 0), PI * 0.5), Vector3(16.0, 3.4, 10.0), Palette.CORAL, Palette.WHITE)
	b.box(_xf(Vector3(0, 6.5, 8.5)), Vector3(3.2, 13.0, 3.2), Palette.WHITE)
	b.prism(Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(0, 13.0, 8.5)), 2.4, 5.0, 4, Palette.CORAL, 0.0)
	for z in [-5.0, -1.5, 2.0]:
		b.box(_xf(Vector3(4.51, 3.5, z)), Vector3(0.05, 2.5, 1.0), Palette.SKY)
		b.box(_xf(Vector3(-4.51, 3.5, z)), Vector3(0.05, 2.5, 1.0), Palette.SKY)
	b.glow = true
	b.box(_xf(Vector3(0, 19.5, 8.5)), Vector3(0.3, 3.0, 0.3), Palette.RED)
	b.box(_xf(Vector3(0, 20.2, 8.5)), Vector3(1.8, 0.3, 0.3), Palette.RED)
	return b.mesh()


static func hall(_variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.box(_xf(Vector3(0, 2.2, 0)), Vector3(12.0, 4.4, 8.0), Palette.CONCRETE)
	b.box(_xf(Vector3(0, 4.5, 0)), Vector3(12.4, 0.3, 8.4), Palette.STONE)
	b.box(_xf(Vector3(0, 3.6, 4.02)), Vector3(5.0, 0.8, 0.05), Palette.SKY)
	for x in [-4.0, -2.0, 2.0, 4.0]:
		b.box(_xf(Vector3(x, 2.0, 4.02)), Vector3(1.3, 1.4, 0.05), Palette.DUSK)
	b.box(_xf(Vector3(0, 1.3, 4.02)), Vector3(1.6, 2.6, 0.05), Palette.SLATE)
	b.box(_xf(Vector3(3.5, 5.0, -2.0)), Vector3(1.2, 1.0, 1.2), Palette.PERIWINKLE)
	return b.mesh()


static func car(variant: int, rng: RandomNumberGenerator) -> Mesh:
	return _car(LowPoly.new(), variant, rng).mesh()


static func _car(b: LowPoly, variant: int, rng: RandomNumberGenerator) -> LowPoly:
	var color := CAR_COLORS[variant % CAR_COLORS.size()]
	b.box(_xf(Vector3(0, 0.75, 0)), Vector3(1.8, 0.7, 4.3), color)
	b.box(_xf(Vector3(0, 1.4, 0.3)), Vector3(1.6, 0.65, 2.2), color)
	b.box(_xf(Vector3(0, 1.4, -0.82)), Vector3(1.5, 0.55, 0.05), Palette.DUSK)
	b.box(_xf(Vector3(0, 1.4, 1.42)), Vector3(1.5, 0.55, 0.05), Palette.DUSK)
	for x in [-0.9, 0.9]:
		for z in [-1.3, 1.3]:
			b.prism(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(x + 0.1 * signf(x), 0.4, z)), 0.38, 0.25, 7, Palette.INK)
	# Rust and moss on the hood.
	b.box(_xf(Vector3(rng.randf_range(-0.4, 0.4), 1.11, -1.4)), Vector3(0.8, 0.02, 0.9), Palette.OCHRE)
	b.blob(_xf(Vector3(0.5, 1.8, 0.8)), 0.4, Palette.FUNGUS, 0, 0.3, variant)
	return b


static func truck(variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	var color := CAR_COLORS[(variant + 1) % CAR_COLORS.size()]
	b.box(_xf(Vector3(0, 1.6, -3.2)), Vector3(2.4, 2.4, 2.0), color)
	b.box(_xf(Vector3(0, 2.1, -4.21)), Vector3(2.1, 0.9, 0.05), Palette.DUSK)
	b.box(_xf(Vector3(0, 2.0, 1.2)), Vector3(2.5, 3.0, 6.8), Palette.MIST)
	b.box(_xf(Vector3(0, 2.0, 1.2)), Vector3(2.52, 0.4, 6.82), Palette.PERIWINKLE)
	for z in [-3.0, -0.2, 3.2]:
		for x in [-1.1, 1.1]:
			b.prism(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(x + 0.15 * signf(x), 0.5, z)), 0.5, 0.3, 7, Palette.INK)
	return b.mesh()


static func mushroom(variant: int, rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	var h := rng.randf_range(1.5, 3.5) * (1.0 + (variant % 3) * 0.4)
	var cap := [Palette.FUNGUS, Palette.LILAC, Palette.BLUSH, Palette.PEACH][variant % 4] as Color
	b.prism(Transform3D(Basis(Vector3.BACK, rng.randf_range(-0.2, 0.2)), Vector3.ZERO), 0.35 * (h / 2.5), h, 6, Palette.CREAM, 0.25 * (h / 2.5))
	b.prism(_xf(Vector3(0, h - 0.2, 0)), h * 0.55, h * 0.3, 8, cap, h * 0.12, Palette.MIST)
	b.glow = true
	for i in 4:
		var angle := i * TAU / 4.0 + variant
		b.blob(_xf(Vector3(cos(angle) * h * 0.3, h + 0.05, sin(angle) * h * 0.3)), 0.12 * h / 2.0, Palette.WHITE)
	return b.mesh()


static func spore_tower(variant: int, rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	var y := 0.0
	var r := 1.6
	for i in 5:
		var h := rng.randf_range(1.5, 2.5)
		b.prism(_xf(Vector3(rng.randf_range(-0.3, 0.3), y, rng.randf_range(-0.3, 0.3))), r, h, 6, [Palette.MAUVE, Palette.LILAC][i % 2], r * 0.8)
		y += h * 0.9
		r *= 0.8
	b.glow = true
	for i in 6:
		b.blob(_xf(Vector3(rng.randf_range(-1.2, 1.2), rng.randf_range(1, y), rng.randf_range(-1.2, 1.2))), rng.randf_range(0.3, 0.6), Palette.FUNGUS, 0, 0.2, i + variant)
	return b.mesh()


static func mycelium(variant: int, rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	# A flat web of veins with lumps, draped over the ground.
	for i in 10:
		var angle := rng.randf() * TAU
		var length := rng.randf_range(2.0, 5.0)
		b.box(Transform3D(Basis(Vector3.UP, angle), Vector3(cos(angle), 0, -sin(angle)) * length * 0.3 + Vector3.UP * 0.05), Vector3(length, 0.12, 0.18), Palette.BLUSH if i % 2 else Palette.FUNGUS)
	for i in 4:
		b.blob(_xf(Vector3(rng.randf_range(-2, 2), 0.2, rng.randf_range(-2, 2))), rng.randf_range(0.4, 0.8), Palette.LILAC, 0, 0.3, i + variant)
	return b.mesh()


static func reeds(variant: int, rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	for i in 14:
		var p := Vector3(rng.randf_range(-1.5, 1.5), 0, rng.randf_range(-1.5, 1.5))
		var h := rng.randf_range(1.6, 2.8)
		var lean := Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.0, 0.25))
		b.prism(Transform3D(lean, p), 0.04, h, 3, Palette.STRAW if (i + variant) % 3 else Palette.OCHRE)
		b.prism(Transform3D(lean, p + lean * Vector3(0, h, 0)), 0.1, 0.5, 4, Palette.CREAM, 0.02)
	return b.mesh()


static func crate(variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	var color := Palette.PINE if variant % 2 == 0 else Palette.OCHRE
	b.box(_xf(Vector3(0, 0.6, 0)), Vector3(1.8, 1.2, 1.2), color)
	b.box(_xf(Vector3(0, 0.6, 0.61)), Vector3(1.0, 0.3, 0.02), Palette.BUTTER)
	b.box(_xf(Vector3(0, 1.21, 0)), Vector3(1.9, 0.05, 0.3), Palette.INK)
	return b.mesh()


static func rock(variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.blob(Transform3D(Basis().scaled(Vector3(1.4, 0.8, 1.1)), Vector3(0, 0.6, 0)), 1.6, Palette.ASH if variant % 2 else Palette.STONE, 0, 0.3, variant)
	return b.mesh()


static func school(_variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	# Two-floor branch school with a central entrance and clock.
	b.box(_xf(Vector3(0, 4.0, 0)), Vector3(48.0, 8.0, 10.0), Palette.CREAM)
	b.box(_xf(Vector3(0, 8.2, 0)), Vector3(48.6, 0.4, 10.6), Palette.BLUSH)
	b.box(_xf(Vector3(0, 0.3, 0)), Vector3(48.4, 0.6, 10.4), Palette.STONE)
	b.box(_xf(Vector3(0, 5.0, 5.3)), Vector3(7.0, 10.0, 1.2), Palette.MIST)
	b.prism(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 8.5, 5.9)), 1.2, 0.1, 10, Palette.WHITE)
	b.box(_xf(Vector3(0, 8.8, 6.0)), Vector3(0.1, 0.8, 0.05), Palette.INK)
	for floor_y in [2.0, 5.6]:
		for i in 12:
			var x := -22.0 + i * 3.8
			if absf(x) < 4.0:
				continue
			b.box(_xf(Vector3(x, floor_y, 5.01)), Vector3(2.6, 1.8, 0.05), Palette.SKY if i % 4 else Palette.DUSK)
	# Fungus has taken the east wing.
	for i in 6:
		b.blob(_xf(Vector3(14.0 + i * 1.8, 2.0 + (i % 3) * 2.5, 5.0)), 1.8 + (i % 2), Palette.FUNGUS if i % 2 else Palette.LILAC, 0, 0.35, i)
	b.box(_xf(Vector3(-5.0, 1.6, 5.8)), Vector3(3.0, 3.2, 0.3), Palette.PEACH)
	return b.mesh()


## A highway pier: a stained concrete column from below the road bed up into the deck.
static func overpass_pier(_variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.box(_xf(Vector3(0, 7.5, 0)), Vector3(2.0, 15.0, 3.0), Palette.CONCRETE)
	b.box(_xf(Vector3(0, 14.6, 0)), Vector3(3.2, 0.8, 4.0), Palette.STONE)
	b.box(_xf(Vector3(1.01, 5.0, 0)), Vector3(0.05, 6.0, 1.2), Palette.ASH)
	return b.mesh()


## One span of the highway deck, `variant` meters long, with its crash barriers and fungus
## dripping from the underside.
static func overpass_deck(variant: int, rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	var length := float(variant)
	b.box(_xf(Vector3(0, 0.2, 0)), Vector3(length, 0.4, 10.0), Palette.STONE)
	b.box(_xf(Vector3(0, 1.1, 0)), Vector3(length, 1.4, 14.0), Palette.CONCRETE)
	for side in [-1.0, 1.0]:
		b.box(_xf(Vector3(0, 2.2, side * 6.8)), Vector3(length, 0.8, 0.4), Palette.MIST)
	for i in int(length / 8.0):
		var x := -length * 0.5 + 4.0 + i * 8.0
		b.blob(_xf(Vector3(x, -0.2, rng.randf_range(-3.0, 3.0))), rng.randf_range(0.8, 1.5), Palette.FUNGUS if i % 2 else Palette.LILAC, 0, 0.4, i)
	return b.mesh()


static func gate(_variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.box(_xf(Vector3(0, 1.6, 0)), Vector3(1.0, 3.2, 1.0), Palette.CONCRETE)
	b.box(_xf(Vector3(0, 3.3, 0)), Vector3(1.3, 0.3, 1.3), Palette.BLUSH)
	b.box(_xf(Vector3(0.51, 2.0, 0)), Vector3(0.05, 1.8, 0.5), Palette.WOOD)
	return b.mesh()


static func flagpole(_variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.prism(Transform3D(), 0.1, 12.0, 5, Palette.WHITE)
	b.box(_xf(Vector3(0.8, 10.8, 0)), Vector3(1.6, 1.1, 0.05), Palette.WHITE)
	b.glow = true
	b.blob(_xf(Vector3(0.8, 10.8, 0.06)), 0.3, Palette.RED)
	return b.mesh()


static func plane_tree(variant: int, rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.prism(Transform3D(), 0.4, 6.0, 6, Palette.MIST, 0.3)
	for i in 5:
		b.blob(_xf(Vector3(rng.randf_range(-2, 2), rng.randf_range(6, 9), rng.randf_range(-2, 2))), rng.randf_range(1.8, 2.6), [Palette.BUTTER, Palette.STRAW, Palette.PEACH][(i + variant) % 3], 0, 0.3, i)
	return b.mesh()


## A strangler fig: a buttressed trunk under tiers of dense canopy.
static func jungle_tree(variant: int, rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.prism(Transform3D(), 1.1, 11.0, 6, Palette.WOOD, 0.5)
	for i in 4:
		var angle := TAU * i / 4.0 + rng.randf()
		b.prism(Transform3D(Basis(Vector3.UP, angle) * Basis(Vector3.FORWARD, 0.5), Vector3(cos(angle), 0.0, sin(angle)) * 0.5), 0.35, 3.5, 4, Palette.WOOD, 0.1)
	for i in 7:
		var tier := float(i) / 6.0
		var angle := rng.randf() * TAU
		var reach := (1.0 - tier * 0.5) * 3.2
		b.blob(_xf(Vector3(cos(angle) * reach, 9.0 + tier * 5.0, sin(angle) * reach)), rng.randf_range(2.6, 3.8), [Palette.PINE, Palette.MOSS, Palette.LEAF][(i + variant) % 3], 0, 0.3, i)
	return b.mesh()


## A trunk felled for a man-trap, lying along x with its base on y = 0: bark and moss, pale sawn ends, the nose it
## strikes with cut to a point (variant 0 points to +x, 1 to -x) and two amber bands.
static func trap_log(variant: int, _rng: RandomNumberGenerator) -> Mesh:
	return _trap_log_into(LowPoly.new(), variant).mesh()


static func _trap_log_into(b: LowPoly, variant: int) -> LowPoly:
	b.vivid = true
	var r := SwingLogs.RADIUS
	var half := SwingLogs.LENGTH * 0.5
	var toward := 1.0 if variant == 0 else -1.0
	var lie := func(x: float) -> Transform3D: return Transform3D(Basis(Vector3.BACK, -toward * PI * 0.5), Vector3(x * toward, r, 0.0))
	b.prism(lie.call(-half + 0.3), r, SwingLogs.LENGTH - 2.4, 9, Palette.STRAW)
	b.prism(lie.call(-half), r * 0.93, 0.32, 9, Palette.BUTTER, r * 0.93, Palette.CREAM)
	b.prism(lie.call(half - 2.1), r, 2.1, 9, Palette.BUTTER, r * 0.42, Palette.CREAM)
	b.glow = true
	for x: float in [-2.6, 1.0]:
		b.prism(lie.call(x), r * 1.07, 0.9, 9, Palette.AMBER)
	b.glow = false
	for k in 5:
		var angle := TAU * k / 5.0 + 0.4
		b.box(Transform3D(Basis(Vector3.RIGHT, angle), Vector3(-1.0 + k * 0.45, r, 0.0) + Vector3(0.0, cos(angle), sin(angle)) * r * 0.98), Vector3(1.5, 0.22, 0.8), Palette.WOOD)
	return b


## The same trunk hauled up at the roadside (variant 0 on the left, 1 on the right): its vines slant in to the bough it
## will swing from and an amber rope holds it back from the trees.
static func hung_log(variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := _trap_log_into(LowPoly.new(), variant)
	var side := -1.0 if variant == 0 else 1.0
	var bough := Vector3(-side * sin(SwingLogs.COCKED), cos(SwingLogs.COCKED), 0.0) * SwingLogs.VINE + Vector3.UP * SwingLogs.RADIUS
	for x: float in [-2.4, 1.4]:
		_beam(b, Vector3(x, SwingLogs.RADIUS * 1.9, 0.0), bough + Vector3(x * 0.5, 0.0, 0.0), 0.26, Palette.LEAF)
	b.glow = true
	_beam(b, Vector3(side * SwingLogs.LENGTH * 0.42, SwingLogs.RADIUS * 1.6, 0.0), Vector3(side * 13.0, 7.0, 0.0), 0.34, Palette.AMBER)
	b.glow = false
	return b.mesh()


## The vines one log hangs by, from the bough at the origin down to its top.
static func log_vines(_variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	for x: float in [-2.4, 1.4]:
		_beam(b, Vector3(x * 0.5, 0.0, 0.0), Vector3(x, -SwingLogs.VINE + SwingLogs.RADIUS * 0.9, 0.0), 0.26, Palette.LEAF)
		for k in 4:
			var t := 0.2 + 0.2 * k
			b.blob(_xf(Vector3(lerpf(x * 0.5, x, t), -SwingLogs.VINE * t, 0.0)), 0.42, Palette.MOSS, 0, 0.3, k)
	return b.mesh()


## Drums of flame fuel stacked by the road under a tarpaulin pole: amber, hot rings and a flame board.
static func fuel_dump(variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.vivid = true
	b.box(_xf(Vector3(0.0, 0.2, 0.0)), Vector3(5.0, 0.4, 3.4), Palette.WOOD, Palette.OCHRE)
	for at: Vector3 in [Vector3(-1.6, 0.4, -0.7), Vector3(0.0, 0.4, -0.7), Vector3(1.6, 0.4, -0.7), Vector3(-0.8, 0.4, 0.8), Vector3(0.8, 0.4, 0.8), Vector3(-0.8, 2.2, -0.4), Vector3(0.8, 2.2, -0.4), Vector3(0.0, 4.0, -0.4)]:
		b.prism(_xf(at, variant * 0.3), 0.76, 1.76, 8, Palette.AMBER, 0.76, Palette.CREAM)
		for ring: float in [0.3, 1.2]:
			b.prism(_xf(at + Vector3.UP * ring), 0.82, 0.26, 8, Palette.HOT)
	b.box(_xf(Vector3(0.0, 1.5, 1.9)), Vector3(1.8, 1.8, 0.16), Palette.WHITE)
	b.prism(_xf(Vector3(0.0, 0.85, 2.02)), 0.55, 1.3, 4, Palette.HOT, 0.0)
	return b.mesh()


## Timber jammed between two boulders with the river standing behind it: a wall of crossed trunks, water spurting
## through, held by one amber-banded key log. Faces -z.
static func log_jam(variant: int, rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.vivid = true
	for side: float in [-1.0, 1.0]:
		b.blob(Transform3D(Basis().scaled(Vector3(1.0, 1.25, 1.0)), Vector3(side * 9.2, 2.6, 0.6)), 3.8, Palette.SLATE, 0, 0.3, variant + int(side) + 3)
		b.blob(Transform3D(Basis().scaled(Vector3(1.0, 0.4, 1.0)), Vector3(side * 9.2, 6.6, 0.6)), 2.9, Palette.MOSS, 0, 0.3, variant + 7)
	b.box(_xf(Vector3(0.0, 3.0, 2.0)), Vector3(17.0, 6.6, 2.4), Palette.TEAL, Palette.CYAN)
	for k in 9:
		var y := 0.6 + 0.78 * k
		var lean := rng.randf_range(-0.16, 0.16)
		var thick := rng.randf_range(0.5, 0.72)
		b.prism(Transform3D(Basis(Vector3.BACK, PI * 0.5 + lean), Vector3(8.6, y - lean * 8.0, -0.2 + 0.5 * (k % 2))), thick, 17.2, 7, [Palette.STRAW, Palette.OCHRE, Palette.WOOD][k % 3], thick * 0.85, Palette.BUTTER)
	for k in 5:
		b.box(Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(-6.0 + 3.0 * k, 1.4 + (k * 2) % 5, -1.3)), Vector3(0.45, 2.4, 0.3), Palette.CREAM if k % 2 else Palette.CYAN)
	# The key log stands upright in the middle and holds the rest.
	b.prism(Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0.0, -0.5, -1.7)), 0.95, 9.6, 8, Palette.STRAW, 0.8, Palette.BUTTER)
	b.glow = true
	for y: float in [1.6, 4.2, 6.8]:
		b.prism(Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0.0, y, -1.7 + y * 0.12)), 1.06, 0.9, 8, Palette.AMBER)
	b.glow = false
	return b.mesh()


## A kapok, the giant of the forest: finned buttress roots, a pale straight bole and a flat crown far above the rest. A
## notch is cut in the side it falls to (-z) under two amber bands.
static func kapok(variant: int, rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.vivid = true
	var bark := Palette.STONE.lerp(Palette.CREAM, 0.35)
	b.prism(_xf(Vector3.ZERO), 2.1, 38.0, 9, bark, 1.15)
	for k in 6:
		var angle := TAU * (k + 0.5) / 6.0
		var out := Vector3(sin(angle), 0.0, cos(angle))
		var side := Vector3(out.z, 0.0, -out.x) * 0.35
		var foot := out * 5.2 - Vector3.UP * 0.8
		var top := out * 1.5 + Vector3.UP * 8.5
		var heel := out * 1.2 - Vector3.UP * 0.8
		b.tri(foot, top, heel, bark.darkened(0.12), side)
		b.tri(foot + side, top, foot - side, bark.lightened(0.1), out + Vector3.UP)
		b.tri(foot + side, top, heel + side, bark, side)
		b.tri(foot - side, top, heel - side, bark.darkened(0.2), -side)
	b.box(Transform3D(Basis(Vector3.RIGHT, 0.3), Vector3(0.0, 3.6, -1.7)), Vector3(3.0, 1.5, 1.6), Palette.BUTTER, Palette.CREAM)
	b.glow = true
	for y: float in [9.4, 11.6]:
		b.prism(_xf(Vector3(0.0, y, 0.0)), 2.1, 1.2, 9, Palette.AMBER)
	b.glow = false
	for k in 5:
		var angle := TAU * k / 5.0 + variant
		var out := Vector3(cos(angle), 0.0, sin(angle))
		_beam(b, Vector3(0.0, 33.0 + k * 0.8, 0.0), out * 7.5 + Vector3.UP * 41.0, 0.9, bark)
		b.blob(Transform3D(Basis().scaled(Vector3(1.0, 0.42, 1.0)), out * 7.0 + Vector3.UP * (41.5 + (k % 2) * 2.0)), rng.randf_range(5.4, 6.6), [Palette.LEAF, Palette.MOSS, Palette.SAGE][(k + variant) % 3], 0, 0.3, k + variant)
	b.blob(Transform3D(Basis().scaled(Vector3(1.0, 0.4, 1.0)), Vector3(0.0, 45.0, 0.0)), 7.0, Palette.LEAF, 0, 0.3, variant)
	return b.mesh()


## A length of a fallen kapok's bole with its splintered pale heart showing.
static func trunk_piece(variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	var bark := Palette.STONE.lerp(Palette.CREAM, 0.35)
	var turn := Basis(Vector3.UP, variant * 0.8) * Basis(Vector3.BACK, PI * 0.5 + 0.1 * (variant - 1.5))
	b.prism(Transform3D(turn, Vector3.UP * 0.9 - turn.y * 2.2), 1.3, 4.4, 8, bark, 1.15, Palette.BUTTER)
	b.prism(Transform3D(turn, Vector3.UP * 0.9 + turn.y * 2.2), 0.8, 1.1, 5, Palette.BUTTER, 0.1)
	b.blob(_xf(Vector3(1.2, 0.5, 1.4)), 1.2, Palette.LEAF, 0, 0.4, variant)
	return b.mesh()


static func palm(variant: int, rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.prism(Transform3D(), 0.3, 7.0, 5, Palette.WOOD, 0.2)
	for i in 6:
		var angle := TAU * i / 6.0 + variant
		b.prism(Transform3D(Basis(Vector3.UP, -angle) * Basis(Vector3.FORWARD, -1.2), Vector3(0, 7.0, 0)), 0.18, 3.6 + rng.randf(), 4, Palette.LEAF, 0.02)
	return b.mesh()


static func fern(variant: int, rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	for i in 5:
		var angle := TAU * i / 5.0 + rng.randf()
		b.prism(Transform3D(Basis(Vector3.UP, -angle) * Basis(Vector3.FORWARD, -0.9), Vector3.ZERO), 0.12, 1.5 + rng.randf() * 0.5, 4, [Palette.LEAF, Palette.MOSS, Palette.SAGE][(i + variant) % 3], 0.02)
	return b.mesh()


static func pier(variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	# Floating fishing platform (좌대) with a tiny hut.
	b.box(_xf(Vector3(0, 0.3, 0)), Vector3(5.0, 0.4, 4.0), Palette.WOOD)
	b.box(_xf(Vector3(-0.8, 1.5, 0)), Vector3(2.4, 2.0, 2.4), Palette.CREAM)
	b.gable(_xf(Vector3(-0.8, 2.5, 0)), Vector3(3.0, 1.0, 3.0), ROOF_COLORS[variant % ROOF_COLORS.size()])
	for x in [-2.3, 2.3]:
		b.prism(_xf(Vector3(x, -0.4, 1.8)), 0.35, 0.6, 6, Palette.WHITE)
		b.prism(_xf(Vector3(x, -0.4, -1.8)), 0.35, 0.6, 6, Palette.WHITE)
	return b.mesh()


# --- Infestation -------------------------------------------------------------------------------

## A heaving mass of fleshy lobes with bracket shelves, weeping pustules, hanging strands and a
## ring-toothed maw.
static func flesh_mound(variant: int, rng: RandomNumberGenerator) -> Mesh:
	return _flesh_mass(LowPoly.new(), Vector3.ZERO, 1.3 + (variant % 3) * 0.45, rng).mesh()


## A towering heap of fused flesh, shelves and fruiting stalks, visible from across the valley.
static func fungal_spire(variant: int, rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	var y := 0.0
	for size in [2.6, 2.0, 1.5, 1.1]:
		_flesh_mass(b, Vector3(rng.randf_range(-0.8, 0.8), y, rng.randf_range(-0.8, 0.8)), size, rng)
		y += size * 2.2
	_cordyceps_into(b, Vector3(0, y, 0), 4 + variant % 3, 1.6, rng)
	return b.mesh()


static func _flesh_mass(b: LowPoly, at: Vector3, size: float, rng: RandomNumberGenerator) -> LowPoly:
	b.flesh = true
	var colors := [Palette.MAUVE, Palette.BLUSH, Palette.LILAC, Palette.FUNGUS]
	var lobes := 6
	for i in lobes:
		var angle := TAU * i / lobes + rng.randf() * 0.5
		var r := rng.randf_range(0.5, 1.4) * size
		var p := at + Vector3(cos(angle) * r, rng.randf_range(0.3, 1.8) * size, sin(angle) * r)
		b.blob(Transform3D(Basis().scaled(Vector3(1.0, rng.randf_range(0.7, 1.3), 1.0)), p), rng.randf_range(0.8, 1.4) * size, colors[i % colors.size()], 1, 0.35, rng.randi())
	# Bracket shelves with pale gills underneath.
	for i in 4:
		var angle := rng.randf() * TAU
		var p := at + Vector3(cos(angle) * 1.3, rng.randf_range(1.0, 2.6), sin(angle) * 1.3) * size
		var tilt := Basis(Vector3(-sin(angle), 0, cos(angle)), rng.randf_range(-0.3, 0.3))
		b.prism(Transform3D(tilt, p), 0.9 * size, 0.18 * size, 9, Palette.CREAM, 0.25 * size, Palette.PEACH)
		# Strands hanging from the shelf rim.
		for k in 3:
			var hang := p + Vector3(cos(angle + k), 0, sin(angle + k)) * 0.6 * size
			b.prism(Transform3D(Basis(Vector3.RIGHT, PI), hang), 0.06 * size, rng.randf_range(0.6, 1.4) * size, 4, Palette.BLUSH, 0.01)
	# A maw: dark pit ringed with pale teeth.
	var maw := at + Vector3(0, 1.4 * size, 1.1 * size)
	b.blob(Transform3D(Basis().scaled(Vector3(1, 1, 0.4)), maw), 0.55 * size, Palette.INK, 0)
	for i in 7:
		var angle := TAU * i / 7.0
		var tooth := maw + Vector3(cos(angle) * 0.55, sin(angle) * 0.55, 0.15) * size
		b.prism(Transform3D(Basis(Vector3(sin(angle), -cos(angle), 0), PI * 0.5), tooth), 0.08 * size, 0.3 * size, 3, Palette.CREAM, 0.0)
	# Weeping, glowing pustules.
	b.glow = true
	for i in 8:
		var angle := rng.randf() * TAU
		b.blob(Transform3D(Basis(), at + Vector3(cos(angle) * 1.2, rng.randf_range(0.5, 2.4), sin(angle) * 1.2) * size), rng.randf_range(0.12, 0.26) * size, Palette.FUNGUS if i % 3 else Palette.WHITE)
	b.glow = false
	b.flesh = false
	return b


## Stalks burst out of the ground, twisting as they climb, each ending in a swollen glowing club.
static func cordyceps(variant: int, rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	_cordyceps_into(b, Vector3.ZERO, 3 + variant % 3, 1.0, rng)
	b.blob(Transform3D(Basis().scaled(Vector3(1.4, 0.3, 1.4)), Vector3(0, 0.1, 0)), 0.9, Palette.DUSK, 0, 0.4, variant)
	for i in 6:
		var angle := TAU * i / 6.0
		b.box(Transform3D(Basis(Vector3.UP, angle), Vector3(cos(angle), 0.06, -sin(angle)) * 1.2), Vector3(1.8, 0.1, 0.14), Palette.MAUVE)
	return b.mesh()


static func _cordyceps_into(b: LowPoly, at: Vector3, stalks: int, scale: float, rng: RandomNumberGenerator) -> void:
	b.flesh = true
	for s in stalks:
		var p := at + Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6)) * scale
		var dir := Vector3(rng.randf_range(-0.4, 0.4), 1.0, rng.randf_range(-0.4, 0.4)).normalized()
		var radius := rng.randf_range(0.14, 0.22) * scale
		for k in 5:
			var length := rng.randf_range(0.5, 0.9) * scale
			var basis := Basis(Vector3.UP.cross(dir).normalized(), Vector3.UP.angle_to(dir)) if dir.cross(Vector3.UP).length() > 0.01 else Basis()
			b.prism(Transform3D(basis, p), radius, length, 5, Palette.CREAM if k % 2 else Palette.PEACH, radius * 0.85)
			p += dir * length
			dir = (dir + Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.1, 0.3), rng.randf_range(-0.5, 0.5))).normalized()
			radius *= 0.85
		b.glow = true
		b.blob(Transform3D(Basis().scaled(Vector3(1, 1.6, 1)), p), rng.randf_range(0.22, 0.35) * scale, Palette.FUNGUS, 0, 0.3, rng.randi())
		b.glow = false
	b.flesh = false


## A village house with the fungus bursting through its roof and windows.
static func infested_house(variant: int, rng: RandomNumberGenerator) -> Mesh:
	var size := Vector2(rng.randf_range(7.0, 9.0), rng.randf_range(5.0, 6.0))
	var b := _house(LowPoly.new(), variant, size)
	var roof_y := 4.5 if variant % 8 == 1 else 3.1
	_flesh_mass(b, Vector3(rng.randf_range(-1.5, 1.5), roof_y + 0.1, 0), 1.1, rng)
	b.flesh = true
	# Strands follow the renovated door and windows, outside the glazed porch.
	var front := size.y * 0.5 + (0.2 if variant % 4 in [1, 3] else 0.8)
	for x in [-0.28, 0.0, 0.24]:
		b.box(Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(x * size.x, 1.0, front)), Vector3(0.7, 1.9, 0.12), Palette.BLUSH)
		b.blob(Transform3D(Basis(), Vector3(x * size.x, 0.2, front + 0.3)), 0.45, Palette.MAUVE, 0, 0.3, rng.randi())
	b.flesh = false
	_cordyceps_into(b, Vector3(-3.0, roof_y + 0.3, -1.0), 2, 0.8, rng)
	return b.mesh()


## A wreck with stalks growing out of the cabin.
static func infested_car(variant: int, rng: RandomNumberGenerator) -> Mesh:
	var b := _car(LowPoly.new(), variant, rng)
	_cordyceps_into(b, Vector3(0, 1.6, 0.2), 3, 0.8, rng)
	b.flesh = true
	b.blob(Transform3D(Basis().scaled(Vector3(1.0, 0.5, 1.6)), Vector3(0, 1.3, -1.2)), 0.8, Palette.MAUVE, 0, 0.35, variant)
	b.flesh = false
	return b.mesh()


## A farm cow standing where it died, fruiting bodies splitting its back.
static func husk_cow(variant: int, rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	var hide := Palette.OCHRE if variant % 2 else Palette.WOOD
	b.box(_xf(Vector3(0, 1.2, 0)), Vector3(1.0, 0.9, 2.1), hide)
	b.box(Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0, 1.15, -1.3)), Vector3(0.55, 0.5, 0.7), hide)
	b.box(_xf(Vector3(0, 1.0, -1.65)), Vector3(0.45, 0.3, 0.2), Palette.PEACH)
	for x in [-0.3, 0.3]:
		b.prism(Transform3D(Basis(Vector3.BACK, -0.9 * signf(x)), Vector3(x, 1.45, -1.35)), 0.05, 0.3, 3, Palette.CREAM, 0.0)
		for z in [-0.75, 0.75]:
			b.box(_xf(Vector3(x, 0.4, z)), Vector3(0.2, 0.8, 0.2), hide)
	_cordyceps_into(b, Vector3(0, 1.6, 0.2), 3, 0.9, rng)
	b.flesh = true
	b.blob(Transform3D(Basis(), Vector3(0.5, 1.2, 0.3)), 0.45, Palette.BLUSH, 0, 0.4, variant)
	b.flesh = false
	return b.mesh()


## Swollen translucent egg sacs on short stalks, glowing from inside.
static func egg_sacs(variant: int, rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.flesh = true
	for i in 7 + variant % 4:
		var p := Vector3(rng.randf_range(-1.1, 1.1), 0, rng.randf_range(-1.1, 1.1))
		var h := rng.randf_range(0.3, 0.8)
		b.prism(Transform3D(Basis(), p), 0.08, h, 4, Palette.MAUVE, 0.05)
		b.glow = true
		b.blob(Transform3D(Basis().scaled(Vector3(1, 1.5, 1)), p + Vector3.UP * (h + 0.35)), rng.randf_range(0.28, 0.45), Palette.BLUSH, 0, 0.2, i)
		b.glow = false
		b.blob(Transform3D(Basis(), p + Vector3.UP * (h + 0.3)), 0.14, Palette.DUSK)
	b.flesh = false
	return b.mesh()


## Raised veins spreading over the ground from a central pod.
static func veins(variant: int, rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.flesh = true
	for i in 7:
		var angle := TAU * i / 7.0 + rng.randf() * 0.4
		var p := Vector3.ZERO
		var dir := Vector3(cos(angle), 0, sin(angle))
		var width := 0.28
		for k in 4:
			var length := rng.randf_range(1.2, 2.2)
			var next := p + dir * length
			b.box(Transform3D(Basis.looking_at(dir, Vector3.UP), (p + next) * 0.5 + Vector3.UP * 0.08), Vector3(width, 0.16, length), Palette.BLUSH if k % 2 else Palette.MAUVE)
			if rng.randf() < 0.4:
				b.glow = true
				b.blob(Transform3D(Basis(), next + Vector3.UP * 0.15), 0.18, Palette.FUNGUS)
				b.glow = false
			p = next
			dir = dir.rotated(Vector3.UP, rng.randf_range(-0.6, 0.6))
			width *= 0.75
	b.blob(Transform3D(Basis().scaled(Vector3(1, 0.6, 1)), Vector3(0, 0.3, 0)), 0.8 + (variant % 3) * 0.2, Palette.MAUVE, 1, 0.3, variant)
	b.flesh = false
	return b.mesh()


# --- Modular landmarks: each piece is its own destructible prop -------------------------------

## Half of the church nave: walls, windows and its half of the roof. Variant 1 is the rear half.
static func church_nave(variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.box(_xf(Vector3(0, 3.0, 0)), Vector3(9.0, 6.0, 7.4), Palette.WHITE)
	b.gable(_xf(Vector3(0, 6.0, 0), PI * 0.5), Vector3(7.6, 3.4, 10.0), Palette.CORAL, Palette.WHITE)
	for z in [-1.8, 1.8]:
		b.box(_xf(Vector3(4.51, 3.5, z)), Vector3(0.05, 2.5, 1.0), Palette.SKY)
		b.box(_xf(Vector3(-4.51, 3.5, z)), Vector3(0.05, 2.5, 1.0), Palette.SKY)
	if variant == 1:
		b.box(_xf(Vector3(0, 1.4, -3.72)), Vector3(1.8, 2.8, 0.05), Palette.WOOD)
	return b.mesh()


static func church_tower(_variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.box(_xf(Vector3(0, 6.5, 0)), Vector3(3.2, 13.0, 3.2), Palette.WHITE)
	b.box(_xf(Vector3(0, 11.0, 1.61)), Vector3(1.0, 1.6, 0.05), Palette.DUSK)
	b.box(_xf(Vector3(0, 13.1, 0)), Vector3(3.5, 0.3, 3.5), Palette.CONCRETE)
	return b.mesh()


static func church_spire(_variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.prism(Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3.ZERO), 2.4, 5.0, 4, Palette.CORAL, 0.0)
	b.glow = true
	b.box(_xf(Vector3(0, 6.5, 0)), Vector3(0.3, 3.0, 0.3), Palette.RED)
	b.box(_xf(Vector3(0, 7.2, 0)), Vector3(1.8, 0.3, 0.3), Palette.RED)
	return b.mesh()


static func zelkova_trunk(_variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.prism(Transform3D(), 1.1, 5.0, 7, Palette.WOOD, 0.7)
	for i in 4:
		var angle := i * TAU / 4.0 + 0.4
		b.prism(Transform3D(Basis(Vector3(cos(angle), 0, sin(angle)).cross(Vector3.UP), 0.7), Vector3(0, 4.0, 0)), 0.45, 3.0, 5, Palette.WOOD, 0.25)
	b.prism(_xf(Vector3(0, 1.6, 0)), 1.12, 0.15, 7, Palette.STRAW)
	return b.mesh()


## The crown of the old tree; it sits on the trunk and falls with it.
static func zelkova_canopy(_variant: int, rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	for i in 9:
		var p := Vector3(rng.randf_range(-6, 6), rng.randf_range(2, 6), rng.randf_range(-6, 6))
		b.blob(_xf(p), rng.randf_range(2.6, 3.8), [Palette.PINE, Palette.SAGE, Palette.MOSS][i % 3], 1 if i < 2 else 0, 0.25, i)
	return b.mesh()


## One classroom block of the branch school, two floors of windows.
static func school_wing(variant: int, rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.box(_xf(Vector3(0, 4.0, 0)), Vector3(10.0, 8.0, 10.0), Palette.CREAM)
	b.box(_xf(Vector3(0, 8.2, 0)), Vector3(10.4, 0.4, 10.6), Palette.BLUSH)
	b.box(_xf(Vector3(0, 0.3, 0)), Vector3(10.2, 0.6, 10.4), Palette.STONE)
	for floor_y in [2.0, 5.6]:
		for x in [-3.2, 0.0, 3.2]:
			b.box(_xf(Vector3(x, floor_y, 5.01)), Vector3(2.6, 1.8, 0.05), Palette.SKY if rng.randf() < 0.8 else Palette.DUSK)
	if variant >= 2:
		# The fungus has taken the east wing.
		for i in 3:
			b.flesh = true
			b.blob(_xf(Vector3(-3.0 + i * 3.0, 2.0 + (i % 2) * 3.0, 5.0)), 1.8, Palette.FUNGUS if i % 2 else Palette.LILAC, 0, 0.35, i + variant)
			b.flesh = false
	return b.mesh()


static func school_center(_variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.box(_xf(Vector3(0, 5.0, 0)), Vector3(7.0, 10.0, 11.2), Palette.MIST)
	b.box(_xf(Vector3(0, 10.2, 0)), Vector3(7.4, 0.4, 11.6), Palette.BLUSH)
	b.prism(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 8.5, 5.61)), 1.2, 0.1, 10, Palette.WHITE)
	b.box(_xf(Vector3(0, 8.8, 5.72)), Vector3(0.1, 0.8, 0.05), Palette.INK)
	b.box(_xf(Vector3(0, 1.6, 5.61)), Vector3(3.0, 3.2, 0.1), Palette.PEACH)
	return b.mesh()


# --- Things that go boom ------------------------------------------------------------------------

## A 200 L oil drum, hazard-striped.
static func barrel(variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	var body := [Palette.HOT, Palette.AMBER, Palette.CORAL][variant % 3] as Color
	b.prism(Transform3D(), 0.38, 1.0, 10, body, -1.0, Palette.INK)
	for y in [0.2, 0.75]:
		b.prism(_xf(Vector3(0, y, 0)), 0.395, 0.06, 10, Palette.INK)
	b.box(_xf(Vector3(0, 0.5, 0.38)), Vector3(0.3, 0.25, 0.02), Palette.BUTTER)
	return b.mesh()


static func gas_station(_variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	for x in [-3.5, 3.5]:
		b.box(_xf(Vector3(x, 2.5, 0)), Vector3(0.4, 5.0, 0.4), Palette.CONCRETE)
	b.box(_xf(Vector3(0, 5.2, 0)), Vector3(10.0, 0.6, 6.0), Palette.WHITE)
	b.box(_xf(Vector3(0, 5.2, 3.02)), Vector3(10.0, 0.4, 0.05), Palette.HOT)
	b.box(_xf(Vector3(0, 0.1, 0)), Vector3(9.0, 0.2, 4.0), Palette.STONE)
	b.box(_xf(Vector3(6.5, 3.5, 2.5)), Vector3(0.3, 7.0, 0.3), Palette.STONE)
	b.box(_xf(Vector3(6.5, 6.8, 2.5)), Vector3(2.2, 1.6, 0.2), Palette.HOT)
	b.glow = true
	b.box(_xf(Vector3(6.5, 6.8, 2.62)), Vector3(1.6, 0.4, 0.02), Palette.WHITE)
	return b.mesh()


static func gas_pump(variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.box(_xf(Vector3(0, 0.9, 0)), Vector3(0.8, 1.8, 0.5), Palette.WHITE)
	b.box(_xf(Vector3(0, 1.5, 0.26)), Vector3(0.5, 0.4, 0.02), Palette.DUSK)
	b.box(_xf(Vector3(0, 0.6, 0.26)), Vector3(0.8, 0.3, 0.02), [Palette.HOT, Palette.AMBER][variant % 2])
	b.box(_xf(Vector3(0.45, 1.0, 0)), Vector3(0.1, 0.5, 0.1), Palette.INK)
	return b.mesh()


static func _beam(b: LowPoly, from: Vector3, to: Vector3, width: float, color: Color) -> void:
	var dir := (to - from).normalized()
	b.box(Transform3D(Basis.looking_at(dir, Vector3.RIGHT if absf(dir.y) > 0.99 else Vector3.UP), (from + to) * 0.5), Vector3(width, width, from.distance_to(to)), color)


## A silage bale in its white wrap, lying across the road so it rolls along it. Somebody has drawn a face on some.
static func silage(variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.vivid = true
	var r := 1.9
	var length := 3.4
	var lying := Basis(Vector3.BACK, PI * 0.5)
	# The wrap shines whatever the light, shaded a little from stave to stave so its turning shows.
	b.glow = true
	for k in 14:
		var from := TAU * k / 14.0
		var to := TAU * (k + 1) / 14.0
		var a := Vector3(0.0, r + sin(from) * r, cos(from) * r)
		var c := Vector3(0.0, r + sin(to) * r, cos(to) * r)
		var out := Vector3(length * 0.5, 0.0, 0.0)
		b.quad(a - out, c - out, c + out, a + out, [Palette.WHITE, Palette.CREAM, Palette.MIST][k % 3], (a + c) * 0.5 - Vector3.UP * r)
	b.glow = false
	b.prism(Transform3D(lying, Vector3(length * 0.5, r, 0.0)), r - 0.02, length, 14, Palette.WHITE, -1.0, Palette.MIST)
	for x: float in [-1.15, 1.15]:
		b.prism(Transform3D(lying, Vector3(x + 0.12, r, 0.0)), r + 0.05, 0.24, 14, [Palette.MINT, Palette.CORAL, Palette.SKY][variant % 3])
	for side: float in [-1.0, 1.0]:
		b.prism(Transform3D(lying, Vector3(side * length * 0.5 + 0.03, r, 0.0)), 0.7, 0.06, 7, Palette.STRAW)
	if variant % 2 == 0:
		# Two eyes and a grin on the side that faces the tank, going round and round once it rolls.
		for spot: Array in [[-0.55, 0.35, 0.34, 0.5], [0.55, 0.35, 0.34, 0.5], [-0.62, -0.28, 0.3, 0.2], [-0.32, -0.42, 0.36, 0.2], [0.0, -0.47, 0.36, 0.2], [0.32, -0.42, 0.36, 0.2], [0.62, -0.28, 0.3, 0.2]]:
			var angle: float = spot[1]
			b.box(Transform3D(Basis(Vector3.RIGHT, -angle), Vector3(spot[0], r + sin(angle) * r, cos(angle) * r)), Vector3(spot[2], spot[3], 0.1), Palette.INK)
	return b.mesh()


## One hoop-to-hoop length of a vinyl greenhouse, open at both ends so a row of them makes a tunnel.
static func hothouse(variant: int, rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	var r := 3.6
	var half := 4.0
	var steps := 7
	for i in steps:
		var a0 := PI * i / steps
		var a1 := PI * (i + 1) / steps
		var p0 := Vector3(cos(a0) * r, sin(a0) * r * 0.95, 0.0)
		var p1 := Vector3(cos(a1) * r, sin(a1) * r * 0.95, 0.0)
		var z := Vector3(0.0, 0.0, half)
		if (i * 7 + variant * 3) % 11 != 0: # A torn panel here and there shows what is inside.
			b.quad(p0 - z, p1 - z, p1 + z, p0 + z, Palette.WHITE if (i + variant) % 2 else Palette.MIST, (p0 + p1) * 0.5)
		for end: float in [-half, 0.0]:
			_beam(b, p0 + Vector3.BACK * end, p1 + Vector3.BACK * end, 0.14, Palette.STONE)
	for x: float in [-1.9, 1.9]:
		b.box(_xf(Vector3(x, 0.2, 0.0)), Vector3(1.0, 0.4, 7.6), Palette.WOOD, Palette.PINE)
		for k in 4:
			b.blob(_xf(Vector3(x, 0.7, -3.0 + k * 2.0)), rng.randf_range(0.4, 0.65), Palette.FUNGUS if (k + variant) % 3 == 0 else Palette.LEAF, 0, 0.3, k)
	return b.mesh()


## A lattice pylon, red and white like the ones over the valley, narrow enough to fall in a line.
static func pylon(_variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.vivid = true
	var tall := 28.0
	var levels := 7
	var reach := func(y: float) -> float: return lerpf(1.9, 0.45, pow(y / tall, 0.7))
	for level in levels:
		var y0 := tall * level / levels
		var y1 := tall * (level + 1) / levels
		var r0: float = reach.call(y0)
		var r1: float = reach.call(y1)
		var color := Palette.HOT if level % 2 == 0 else Palette.WHITE
		for k in 4:
			var a := Vector2.from_angle(PI * 0.25 + PI * 0.5 * k) * sqrt(2.0)
			var c := Vector2.from_angle(PI * 0.75 + PI * 0.5 * k) * sqrt(2.0)
			var foot := Vector3(a.x * r0, y0, a.y * r0)
			_beam(b, foot, Vector3(a.x * r1, y1, a.y * r1), 0.36, color)
			_beam(b, foot, Vector3(c.x * r1, y1, c.y * r1), 0.18, Palette.ASH)
	for arm: Array in [[17.5, 5.6], [21.5, 4.6], [25.5, 3.6]]:
		for side: float in [-1.0, 1.0]:
			_beam(b, Vector3(0.0, arm[0] + 0.9, 0.0), Vector3(side * arm[1], arm[0], 0.0), 0.26, Palette.WHITE)
			_beam(b, Vector3(0.0, arm[0], 0.0), Vector3(side * arm[1], arm[0], 0.0), 0.26, Palette.HOT)
			b.prism(_xf(Vector3(side * arm[1], arm[0] - 1.5, 0.0)), 0.2, 1.5, 5, Palette.TEAL)
	b.box(_xf(Vector3(0.0, 0.3, 0.0)), Vector3(4.6, 0.6, 4.6), Palette.CONCRETE)
	return b.mesh()


## A gas sphere that has come off its legs and lies loose in the sand: white panels, a hot band round its middle and
## flame boards all round, so its turning shows from any side. Rests on y = 0.
static func gas_sphere(variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.vivid = true
	var r := 3.4
	var centre := Vector3(0.0, r, 0.0)
	var rings := 8
	var sectors := 12
	var point := func(ring: int, sector: int, reach: float) -> Vector3:
		var polar := PI * ring / rings
		var angle := TAU * sector / sectors
		return centre + Vector3(cos(polar), sin(polar) * cos(angle), sin(polar) * sin(angle)) * reach # The axis lies across the road.
	var paint: Color = [Palette.HOT, Palette.CORAL, Palette.TEAL][variant % 3]
	for ring in rings:
		for sector in sectors:
			var band := ring == 3 or ring == 4
			var color: Color = (paint if sector % 2 == 0 else Palette.AMBER) if band else [Palette.WHITE, Palette.CREAM, Palette.MIST][(ring + sector) % 3]
			var a: Vector3 = point.call(ring, sector, r)
			var c: Vector3 = point.call(ring, sector + 1, r)
			var d: Vector3 = point.call(ring + 1, sector + 1, r)
			var e: Vector3 = point.call(ring + 1, sector, r)
			var out := (a + d) * 0.5 - centre
			if ring > 0:
				b.tri(a, c, d, color, out)
			if ring < rings - 1:
				b.tri(a, d, e, color, out)
	for side: float in [-1.0, 1.0]:
		# A manhole at each pole and three sawn-off legs.
		b.prism(Transform3D(Basis(Vector3.BACK, -side * PI * 0.5), centre + Vector3(side * (r - 0.15), 0.0, 0.0)), 0.9, 0.4, 8, Palette.INK)
		for k in 3:
			var angle := TAU * k / 3.0 + variant
			var out := Vector3(side * 0.62, sin(angle) * 0.78, cos(angle) * 0.78).normalized()
			b.prism(Transform3D(Basis(Quaternion(Vector3.UP, out)), centre + out * (r - 0.1)), 0.34, 0.5, 6, Palette.SLATE)
	return b.mesh()


## Steel sheeting driven in to hold a dune back, braced and striped, with sand already running over the top. It faces
## +Z, the street.
static func sand_gate(variant: int, rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.vivid = true
	var width := 15.0
	var piles := 12
	var pitch := width / piles
	for k in piles:
		var x := (k + 0.5) * pitch - width * 0.5
		var out := 0.35 if k % 2 == 0 else -0.1
		var tall: float = 7.6 + [0.0, 0.5, -0.4, 0.2][(k * 3 + variant) % 4]
		b.box(_xf(Vector3(x, tall * 0.5 - 0.6, out)), Vector3(pitch * 1.02, tall + 1.2, 0.34), [Palette.TEAL, Palette.SLATE][k % 2], Palette.CORAL if (k + variant) % 5 == 0 else Palette.MIST)
	for y: float in [2.2, 5.4]:
		b.box(_xf(Vector3(0.0, y, 0.75)), Vector3(width + 0.6, 0.6, 0.5), Palette.INK)
		for k in 8:
			b.box(_xf(Vector3((k + 0.5) * width / 8.0 - width * 0.5, y, 1.03)), Vector3(width / 16.0, 0.6, 0.1), Palette.AMBER)
	for x: float in [-5.0, 0.0, 5.0]:
		_beam(b, Vector3(x, 5.4, 0.9), Vector3(x, 0.0, 4.4), 0.42, Palette.HOT)
		b.box(_xf(Vector3(x, 0.2, 4.4)), Vector3(1.3, 0.7, 1.0), Palette.CONCRETE)
	for k in 6:
		b.blob(_xf(Vector3(rng.randf_range(-6.4, 6.4), 7.4, -0.9)), rng.randf_range(1.1, 1.9), Palette.BUTTER if k % 2 else Palette.PEACH, 0, 0.3, k)
	for x: float in [-3.1, 4.0]:
		b.box(_xf(Vector3(x, 4.2, 0.62)), Vector3(0.7, 6.6, 0.2), Palette.BUTTER)
		b.prism(_xf(Vector3(x, -0.4, 1.2)), 1.7, 1.5, 7, Palette.BUTTER, 0.1)
	return b.mesh()


## A sluice gate's winding house on its two piers, the red wheel facing the road.
static func sluice(_variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.vivid = true
	for side: float in [-1.0, 1.0]:
		b.box(_xf(Vector3(side * 2.3, 1.6, 0.0)), Vector3(1.0, 8.0, 3.0), Palette.CONCRETE, Palette.MIST)
	b.box(_xf(Vector3(0.0, 0.0, 0.2)), Vector3(3.7, 5.0, 0.5), Palette.TEAL)
	for y: float in [-1.4, 0.0, 1.4]:
		b.box(_xf(Vector3(0.0, y, 0.55)), Vector3(3.7, 0.35, 0.25), Palette.SLATE)
	b.box(_xf(Vector3(0.0, 6.4, 0.0)), Vector3(6.4, 2.6, 3.6), Palette.CREAM, Palette.CORAL)
	b.gable(_xf(Vector3(0.0, 7.7, 0.0)), Vector3(7.2, 1.6, 4.6), Palette.HOT)
	for k in 8:
		var angle := TAU * k / 8.0
		var spoke := Vector3(cos(angle), sin(angle), 0.0) * 1.35
		_beam(b, Vector3(0.0, 4.0, 1.9), Vector3(0.0, 4.0, 1.9) + spoke, 0.16, Palette.HOT)
		_beam(b, Vector3(0.0, 4.0, 1.9) + spoke, Vector3(0.0, 4.0, 1.9) + Vector3(cos(angle + TAU / 8.0), sin(angle + TAU / 8.0), 0.0) * 1.35, 0.3, Palette.HOT)
	b.box(_xf(Vector3(0.0, 4.0, 1.2)), Vector3(0.5, 0.5, 1.4), Palette.INK)
	return b.mesh()


## A fuel tanker stranded on the highway: cab, a fat striped tank and a flame board nobody could miss.
static func tanker(variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.vivid = true
	var paint: Color = [Palette.HOT, Palette.AMBER, Palette.TEAL][variant % 3]
	b.box(_xf(Vector3(0.0, 0.95, 0.0)), Vector3(2.3, 0.4, 10.0), Palette.INK)
	b.tube(_xf(Vector3(0.0, 2.35, -2.2)), 1.45, 7.0, 10, Palette.WHITE)
	for z: float in [-1.6, 0.9, 3.4]:
		b.tube(_xf(Vector3(0.0, 2.35, z)), 1.5, 0.6, 10, paint)
	b.box(_xf(Vector3(0.0, 1.9, -3.9)), Vector3(2.5, 2.6, 2.0), paint, Palette.CREAM)
	b.box(_xf(Vector3(0.0, 2.5, -4.75)), Vector3(2.2, 0.9, 0.4), Palette.INK)
	b.box(_xf(Vector3(0.0, 2.3, 4.9)), Vector3(1.5, 1.5, 0.14), Palette.AMBER)
	b.prism(Transform3D(Basis(Vector3.RIGHT, 0.0), Vector3(0.0, 1.8, 5.0)), 0.42, 1.0, 5, Palette.HOT, 0.0)
	for z: float in [-3.7, 1.8, 3.2]:
		for side: float in [-1.0, 1.0]:
			b.prism(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(side * 1.1 + 0.2, 0.6, z)), 0.6, 0.4, 8, Palette.INK)
	return b.mesh()


## A moored contact mine, one of a string: a horned iron ball riding high in the water under an amber lamp, with the
## floating line to the next one (variant 0) running off ahead of it.
static func mine(variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.vivid = true
	mine_into(b, Vector3(0.0, 0.35, 0.0), 1.15)
	if variant == 0:
		for k in 7:
			var z := -1.5 - k * 0.72
			b.box(_xf(Vector3(sin(k * 1.9) * 0.12, 0.1, z)), Vector3(0.34, 0.3, 0.5), Palette.AMBER if k % 2 == 0 else Palette.CREAM)
	return b.mesh()


## A horned mine; `accent` colours its band and lamp: amber for one that waits to be shot.
static func mine_into(b: LowPoly, at: Vector3, r: float, accent := Palette.AMBER) -> void:
	b.prism(_xf(at - Vector3.UP * r), r * 0.5, r * 0.62, 8, Palette.INK, r * 0.97)
	b.prism(_xf(at - Vector3.UP * r * 0.38), r * 0.97, r * 0.76, 8, Palette.SLATE, r * 0.97)
	b.prism(_xf(at + Vector3.UP * r * 0.38), r * 0.97, r * 0.62, 8, Palette.INK.lightened(0.12), r * 0.42, Palette.HOT)
	b.prism(_xf(at - Vector3.UP * r * 0.1), r * 1.02, r * 0.2, 8, accent)
	for k in 6:
		var angle := TAU * (k + 0.5) / 6.0
		var out := Vector3(cos(angle) * 0.8, 0.6, sin(angle) * 0.8)
		_beam(b, at + out * r * 0.8, at + out * r * 1.42, r * 0.16, Palette.HOT)
	_beam(b, at + Vector3.UP * r * 0.9, at + Vector3.UP * r * 1.75, r * 0.14, Palette.ASH)
	b.glow = true
	b.box(_xf(at + Vector3.UP * r * 1.9), Vector3.ONE * r * 0.42, accent)
	b.glow = false


## A barge heaped with the same mines, striped like everything that wants to be shot.
static func mine_barge(_variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.vivid = true
	b.frustum(_xf(Vector3(0.0, -0.4, 0.0)), Vector2(5.6, 13.0), Vector2(6.8, 15.0), 1.7, Palette.SLATE, Palette.STONE)
	for k in 8:
		for side: float in [-1.0, 1.0]:
			b.box(_xf(Vector3(side * 3.3, 1.45, -6.4 + k * 1.83)), Vector3(0.4, 0.55, 1.83), Palette.AMBER if k % 2 == 0 else Palette.INK)
	for row: Array in [[1.9, [-1.7, 0.0, 1.7], [-4.2, -2.1, 0.0, 2.1]], [3.5, [-0.85, 0.85], [-3.1, -1.0, 1.1]], [5.0, [0.0], [-2.0, 0.1]]]:
		for x: float in row[1]:
			for z: float in row[2]:
				mine_into(b, Vector3(x, row[0], z), 0.95)
	b.box(_xf(Vector3(0.0, 2.5, 5.3)), Vector3(3.2, 2.4, 2.2), Palette.CREAM, Palette.CORAL)
	b.box(_xf(Vector3(0.0, 2.9, 4.15)), Vector3(2.6, 0.8, 0.1), Palette.INK)
	return b.mesh()


## A tower block waiting to come down: its ground floors are gutted to the columns and wrapped in hazard tape.
static func doomed_tower(variant: int, _rng: RandomNumberGenerator) -> Mesh:
	var b := LowPoly.new()
	b.vivid = true
	var foot := 11.0
	b.box(_xf(Vector3(0.0, foot * 0.5, 0.0)), Vector3(5.0, foot, 5.0), Palette.INK)
	for x: float in [-5.4, 0.0, 5.4]:
		for z: float in [-5.4, 0.0, 5.4]:
			if x != 0.0 or z != 0.0:
				b.box(_xf(Vector3(x, foot * 0.5, z)), Vector3(1.3, foot, 1.3), Palette.CONCRETE)
	for side: float in [-1.0, 1.0]:
		for k in 8:
			var paint: Color = Palette.AMBER if k % 2 == 0 else Palette.INK
			b.box(_xf(Vector3(-5.7 + k * 1.63, 7.0, side * 6.2)), Vector3(1.63, 1.5, 0.3), paint)
			b.box(_xf(Vector3(side * 6.2, 7.0, -5.7 + k * 1.63)), Vector3(0.3, 1.5, 1.63), paint)
	var tower := CityKit.tower(Vector3(13.0, 45.0, 13.0), [0, 3, 8, 7, 6][variant % 5])
	return _raised(b.mesh(), tower, foot)


## `base` with `top` set on it, `height` up.
static func _raised(base: Mesh, top: Mesh, height: float) -> Mesh:
	var tool := SurfaceTool.new()
	var merged := base.duplicate() as ArrayMesh
	for surface in top.get_surface_count():
		tool.clear()
		tool.append_from(top, surface, Transform3D(Basis(), Vector3.UP * height))
		tool.set_material(top.surface_get_material(surface))
		tool.commit(merged)
	return merged
