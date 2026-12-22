class_name Fx
extends Node3D
## CPU particles drawn through MultiMeshes (flat debris shards, glowing puffs and flames), plus
## short-lived meshes for blasts, rings, beams and ground scorch marks. Everything fades by dithering.

const MAX_PARTICLES := 4000
const SOFT_CAP := 1200
const MAX_SCORCH := 60
const FLASH_LIGHTS := 12 ## Pooled lights for blasts, muzzles and fires; the dimmest one is reused.
static var BLAST_PACE := 0.55 ## Explosions play out in this fraction of their original time (tuned live in the duel mode).
const DEBRIS_SIZE := 1.8 ## Flat shards are drawn this much bigger than the size callers ask for.
const RICOCHET_SPEED := Vector2(0.4, 0.6) ## Share of its speed a glancing round keeps.
const RICOCHET_DEFAULT_SPEED := 100.0 ## For a hit that carries no speed.
const RICOCHET_LIFE := Vector2(0.25, 0.4)
const RICOCHET_SPREAD := 0.35
const TRAIL_MIN_SPEED := 4.0 ## Shards stop trailing once they slow down on the ground.
static var BLAST_POPS := 2 ## Most secondary pops a big blast sets off (tuned live in the duel mode).
static var PARTICLE_LIFE := 1.0 ## Maximum age of fragments and smoke, tuned live in duel mode.
static var PARTICLE_DISTANCE := 50.0 ## Maximum cumulative travel of fragments and smoke in metres.
static var RAIL_SMOKE_SHRINK := 0.9 ## Fraction of its size the railgun smoke loses before vanishing.
static var RAIL_SMOKE_FADE_SPEED := 1.0 ## Multiplies the railgun smoke's aging rate.
static var BEAM_SHRINK_SPEED := 0.4 ## Multiplies a hitscan beam's width-collapse rate.

## SOLID: flat pixel-art debris sprites that face the camera and tumble in the screen plane.
## GLOW: unlit puffs (smoke, dust, spores), dithered. FLAME: fire, sparks and flashes, drawn
## without dithering.
enum Kind { SOLID, GLOW, FLAME }

## What a shard is made of. Each has DEBRIS_VARIANTS sprites in assets/debris, drawn by
## tools/debris.py; keep the order in step with its MATERIALS list.
enum Debris { WOOD, CONCRETE, ROOF, GLASS, METAL, PAINT, ARMOR, VINYL, FLESH, SPORE, FOLIAGE, STRAW, CERAMIC, ROCK, BRASS, DIRT }
const DEBRIS_FILES: Array[String] = ["wood", "concrete", "roof", "glass", "metal", "paint", "armor", "vinyl", "flesh", "spore", "foliage", "straw", "ceramic", "rock", "brass", "dirt"]
## The thin line each flying shard trails, by Debris material: what it is made of, as dust or soot.
## Transparent for the ones that leave nothing (glass, brass).
static var DEBRIS_TRAILS: Array[Color] = [
	Palette.WOOD.lerp(Palette.ASH, 0.5), # WOOD
	Palette.MIST.lerp(Palette.CONCRETE, 0.5), # CONCRETE
	Palette.SLATE, # ROOF
	Color(0, 0, 0, 0), # GLASS
	Palette.INK.lerp(Palette.DUSK, 0.5), # METAL
	Palette.DUSK, # PAINT
	Palette.INK.lerp(Palette.DUSK, 0.5), # ARMOR
	Palette.ASH, # VINYL
	Palette.MAUVE.lerp(Palette.BLUSH, 0.5), # FLESH
	Palette.LILAC, # SPORE
	Palette.SAGE, # FOLIAGE
	Palette.STRAW.lerp(Palette.OCHRE, 0.5), # STRAW
	Palette.MIST.lerp(Palette.CONCRETE, 0.5), # CERAMIC
	Palette.MIST.lerp(Palette.CONCRETE, 0.5), # ROCK
	Color(0, 0, 0, 0), # BRASS
	Palette.OCHRE, # DIRT
]
const DEBRIS_VARIANTS := 6
const STRIDE := 20 ## Particle parameters in the basis, world translation, color and age.

class Particle:
	var _payload := PackedFloat32Array() ## Immutable parameters plus position and age.
	var position: Vector3
	var velocity: Vector3
	var life := 0.0
	var max_life := 1.0
	var travelled := 0.0
	var size := 0.3
	var end_size := 0.0
	var color := Color.WHITE
	var gravity := 0.0
	var drag := 0.0
	var spin := Vector3.ZERO
	var bounce := false
	var fade_start := 0.55 ## Fraction of life after which it dithers away.
	var trail := Color(0, 0, 0, 0) ## Leaves smoke puffs behind while alive (burning debris).
	var ground := -INF ## Ground height for bouncing, sampled once: debris lands near where it starts.
	var trail_timer := 0.0
	var layer := 0 ## Debris sprite in the texture array.
	var water := false ## Bouncing over water: it splashes in and sinks instead.


## One ball of an explosion. All of them draw in a single call: a chain of blasts keeps hundreds burning at once.
class Fireball:
	var position := Vector3.ZERO
	var turn := Basis.IDENTITY
	var radius := Vector2.ONE ## At birth and at the end.
	var age := 0.0
	var life := 1.0
	var seed := 0.0


static var _solid_material := _debris_material()
static var _glow_material := _fade_material(true)
static var _flame_material := _flame()


static func _flame() -> ShaderMaterial:
	var material := _fade_material(true)
	material.set_shader_parameter("hard_cut", true)
	return material

var _pools := {Kind.SOLID: [], Kind.GLOW: [], Kind.FLAME: []}
var _multimeshes := {}
var _buffers := {} ## Kind -> PackedFloat32Array uploaded to the MultiMesh in one call per frame.
static var _mesh_cache := {} ## Unit-sized transient meshes by name and color.
static var _shaders_warmed := false
var _transients: Array[Dictionary] = []
var _fireballs: Array[Fireball] = []
var _fireball_instance: MultiMeshInstance3D
var _fireball_buffer := PackedFloat32Array()
var _streak_instance: MultiMeshInstance3D
var _streak_buffer := PackedFloat32Array()
const SPLASH_RING_CAP := 12 ## Live splash rings at most: a collapsing block's shards would otherwise sheet the water white.
var _splash_rings := [] ## Untyped: freed rings must be filterable.
var _scorches: Array[MeshInstance3D] = []
var _flashes: Array[OmniLight3D] = []
var _delayed: Array[Dictionary] = [] ## Secondary blasts waiting to go off.
var _emitters: Array[Dictionary] = [] ## Burning wrecks: flames and a smoke column for a while.


## Every debris sprite stacked into one texture array, so all shards draw in a single call.
static func _debris_material() -> ShaderMaterial:
	var images: Array[Image] = []
	for file in DEBRIS_FILES:
		for i in DEBRIS_VARIANTS:
			var image: Image = load("res://assets/debris/%s_%d.png" % [file, i]).get_image()
			if image.is_compressed():
				image.decompress()
			image.convert(Image.FORMAT_RGBA8)
			images.append(image)
	var sprites := Texture2DArray.new()
	sprites.create_from_images(images)
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/debris_sprite.gdshader")
	material.set_shader_parameter("sprites", sprites)
	return material


static func _fade_material(glow: bool) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/dither_fade.gdshader")
	material.set_shader_parameter("unshaded", glow)
	if glow:
		material.set_shader_parameter("near_fade", Vector2(6.0, 14.0)) # The chase camera sits about 21 m from the hull.
	return material


func _ready() -> void:
	_fireball_mesh() # The first hit must not build the detailed blast sphere during combat.
	for color in [Palette.WHITE, Palette.BUTTER, Palette.FRIENDLY, Palette.HOSTILE]:
		for variant in 3:
			_flash_mesh(variant, color)
	for kind: Kind in [Kind.SOLID, Kind.GLOW, Kind.FLAME]:
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = true
		multimesh.use_custom_data = true
		multimesh.mesh = _particle_mesh(kind)
		multimesh.visible_instance_count = 0
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = multimesh
		instance.material_override = [_solid_material, _glow_material, _flame_material][kind].duplicate()
		instance.material_override.set_shader_parameter("particles", true)
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if kind == Kind.FLAME:
			instance.layers |= ActorLayer.LAYER
		instance.custom_aabb = AABB(Vector3(-5000, -500, -5000), Vector3(10000, 1000, 10000))
		add_child(instance)
		_multimeshes[kind] = multimesh
		_buffers[kind] = PackedFloat32Array()
	_fireball_instance = _batch(_fireball_mesh(), _fireball_material)
	add_child(_fireball_instance)
	_streak_instance = _batch(_beam_mesh(Palette.WHITE), _flame_material)
	add_child(_streak_instance)
	for i in FLASH_LIGHTS:
		var light := OmniLight3D.new()
		light.light_color = Palette.PEACH
		light.omni_range = 14.0
		light.light_energy = 0.0
		light.visible = false
		light.shadow_enabled = false
		add_child(light)
		_flashes.append(light)
	_warm_shaders()


## Compatibility compiles shader variants on first draw. Render the actual material/vertex
## formats once during loading, in a tiny world that is never composited onto the game screen.
func _warm_shaders() -> void:
	if _shaders_warmed or DisplayServer.get_name() == "headless":
		return
	_shaders_warmed = true
	var view := SubViewport.new()
	view.size = Vector2i(16, 16)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(view)
	var camera := Camera3D.new()
	camera.position.z = 3.0
	view.add_child(camera)
	view.add_child(DirectionalLight3D.new())
	for kind: Kind in [Kind.SOLID, Kind.GLOW, Kind.FLAME]:
		var source := get_child(kind) as MultiMeshInstance3D
		var instance := MultiMeshInstance3D.new()
		var mesh := MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.use_colors = true
		mesh.use_custom_data = true
		mesh.mesh = source.multimesh.mesh
		mesh.instance_count = 1
		mesh.buffer = PackedFloat32Array([1.0, 1.0, 1.0, 0.0, 0.55, 0.0, 0.0, 0.0,
			0.0, 0.0, 1.0, 0.0, 1.0, 1.0, 1.0, 1.0, 0.0, 0.0, 0.0, 0.0])
		instance.multimesh = mesh
		instance.material_override = source.material_override
		view.add_child(instance)
	for source: MultiMeshInstance3D in [_fireball_instance, _streak_instance]:
		var batch := _batch(source.multimesh.mesh, source.material_override)
		var whole := PackedFloat32Array()
		_append_instance(whole, Transform3D.IDENTITY, Color.WHITE, Vector2.ZERO)
		_upload(batch.multimesh, whole)
		view.add_child(batch)
	for mat in [_glow_material, _flame_material, LowPoly.flesh_material,
			LowPoly.flesh_glow_material, LowPoly.vivid_lit_material, LowPoly.vivid_glow_material]:
		var instance := MeshInstance3D.new()
		instance.mesh = _fireball_mesh()
		instance.material_override = mat
		view.add_child(instance)
	RenderingServer.frame_post_draw.connect(func() -> void:
		if is_instance_valid(view):
			view.queue_free(), CONNECT_ONE_SHOT)


static func _particle_mesh(kind: Kind) -> Mesh:
	if kind == Kind.SOLID:
		# A flat sprite card; the sprite fills about two thirds of it.
		var card := QuadMesh.new()
		card.size = Vector2(1.5, 1.5)
		return card
	var builder := LowPoly.new()
	builder.blob(Transform3D(), 0.5, Color.WHITE)
	return builder.mesh()


func particle_count() -> int:
	var total := 0
	for pool: Array in _pools.values():
		total += pool.size()
	return total


func spawn(kind: Kind, position: Vector3, velocity: Vector3, life: float, size: float, color: Color, options := {}) -> void:
	var pool: Array = _pools[kind]
	# Past the soft cap, big chain explosions thin out instead of stalling the frame.
	if pool.size() > SOFT_CAP and randf() < 0.5:
		return
	if pool.size() >= MAX_PARTICLES:
		pool.pop_front()
	var p := Particle.new()
	p.position = position
	p.velocity = velocity
	p.max_life = life
	p.size = size
	p.end_size = options.get("end_size", size * 0.2)
	p.color = color
	p.gravity = options.get("gravity", 0.0)
	p.drag = options.get("drag", 0.0)
	p.bounce = options.get("bounce", false)
	p.fade_start = options.get("fade", 0.55)
	p.trail = options.get("trail", Color(0, 0, 0, 0))
	if p.bounce:
		p.ground = Course.height_at(position)
		var surface := Water.surface_at(position)
		if surface > p.ground:
			p.ground = surface
			p.water = true
	p.spin = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8)) * options.get("spin", 0.0)
	if kind == Kind.SOLID:
		var material: Debris = options.get("material", Debris.DIRT)
		p.layer = material * DEBRIS_VARIANTS + randi() % DEBRIS_VARIANTS
		p.spin.x = randf() * TAU # Starting roll.
	pool.append(p)


## Ages, moves and uploads one pool; particles that shed a trail or land in water are handed back.
func _advance_pool(kind: Kind, delta: float, trails: Array[Particle], splashes: Array[Particle]) -> void:
	var pool: Array = _pools[kind]
	var multimesh: MultiMesh = _multimeshes[kind]
	if pool.is_empty():
		multimesh.visible_instance_count = 0
		return
	var buffer: PackedFloat32Array = _buffers[kind]
	if pool.size() > multimesh.instance_count:
		var capacity := mini(MAX_PARTICLES, maxi(128, nearest_po2(pool.size())))
		multimesh.instance_count = capacity
	buffer.resize(0)
	var index := 0
	for read: int in pool.size():
		var p: Particle = pool[read]
		var age := p.life + delta
		p.life = age
		if age >= p.max_life or (kind != Kind.FLAME and age >= PARTICLE_LIFE):
			continue
		var velocity := p.velocity
		velocity.y -= p.gravity * delta
		velocity *= maxf(0.0, 1.0 - p.drag * delta)
		var position := p.position + velocity * delta
		if p.bounce and position.y < p.ground:
			if p.water:
				p.position = position
				p.velocity = velocity
				splashes.append(p)
				continue
			position.y = p.ground
			velocity = Vector3(velocity.x * 0.5, absf(velocity.y) * 0.3, velocity.z * 0.5)
		p.travelled += p.position.distance_to(position)
		if kind != Kind.FLAME and p.travelled >= PARTICLE_DISTANCE:
			continue
		p.position = position
		p.velocity = velocity
		# The shaders unpack the otherwise unused basis and replace it with identity.
		# Only position and age change per frame; size, spin and fade run on the GPU.
		if p._payload.is_empty():
			p._payload = PackedFloat32Array([p.size, p.end_size, p.max_life, 0.0,
				p.fade_start, p.spin.x, p.spin.y, 0.0, p.spin.z, p.layer, 1.0, 0.0,
				p.color.r, p.color.g, p.color.b, 1.0, 0.0, 0.0, 0.0, 0.0])
		p._payload.set(3, position.x)
		p._payload.set(7, position.y)
		p._payload.set(11, position.z)
		p._payload.set(16, age)
		buffer.append_array(p._payload)
		if p.trail.a > 0.0:
			p.trail_timer -= delta
			if p.trail_timer <= 0.0 and (kind != Kind.SOLID or velocity.length_squared() > TRAIL_MIN_SPEED * TRAIL_MIN_SPEED):
				p.trail_timer = 0.05 if kind == Kind.FLAME else 0.08
				trails.append(p)
		if index != read:
			pool[index] = p
		index += 1
	if index < pool.size():
		pool.resize(index)
	buffer.resize(multimesh.instance_count * STRIDE)
	_buffers[kind] = buffer
	if index > 0:
		multimesh.buffer = buffer
	multimesh.visible_instance_count = index


func _process(delta: float) -> void:
	delta = World.current.unfrozen(delta) if World.current else delta
	var trails: Array[Particle] = []
	var splashes: Array[Particle] = []
	for kind: Kind in _pools:
		_advance_pool(kind, delta, trails, splashes)
	for p in splashes:
		splash(p.position, p.size, p.ground)
	for p in trails:
		if p.bounce:
			# A flying shard: a thin smoke line, no fire.
			spawn(Kind.GLOW, p.position, Vector3.UP * 0.4, PARTICLE_LIFE, p.size * 0.6, p.trail, {"end_size": p.size * 1.6, "drag": 2.0, "fade": 0.1})
			continue
		spawn(Kind.GLOW, p.position, Vector3.UP * 0.8, PARTICLE_LIFE, p.size * 0.9, p.trail, {"end_size": p.size * 2.5, "drag": 1.5, "fade": 0.1})
		if randf() < 0.5:
			spawn(Kind.FLAME, p.position, Vector3.ZERO, 0.12, p.size * 0.8, [Palette.BUTTER, Palette.PEACH][randi() % 2])
	_update_delayed(delta)
	_update_emitters(delta)
	_update_transients(delta)
	_update_fireballs(delta)
	for light in _flashes:
		if light.light_energy > 0.0:
			light.light_energy = move_toward(light.light_energy, 0.0, delta * 30.0)
			if light.light_energy == 0.0:
				light.visible = false


func _update_transients(delta: float) -> void:
	var keep: Array[Dictionary] = []
	for t in _transients:
		t.age += delta
		var node: MeshInstance3D = t.node
		var k: float = t.age / t.life
		if k >= 1.0:
			node.queue_free()
			continue
		if t.has("velocity"):
			node.position += t.velocity * delta
		if t.has("beam_basis"):
			var basis: Basis = t.beam_basis
			node.basis = basis * Basis.from_scale(Vector3(1.0 - k, 1.0 - k, 1.0))
		elif t.grow != Vector2.ONE:
			node.scale = Vector3.ONE * lerpf(t.grow.x, t.grow.y, 1.0 - pow(1.0 - k, 3.0))
		node.material_override.set_shader_parameter("instance_alpha", 1.0 - smoothstep(t.fade_from, 1.0, k))
		keep.append(t)
	_transients = keep


static var _fireball_material := _make_fireball()


static func _make_fireball() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/fireball.gdshader")
	return material


static func _fireball_mesh() -> Mesh:
	return _cached("fireball", Palette.WHITE, func(b: LowPoly, c: Color) -> void: b.blob(Transform3D(), 1.0, c, 2, 0.12, 4))


## One ball of an explosion: it swells from `start` to `end` radius while its bands cool and it
## breaks up. Drawn crisp (never dithered) on the actor layer.
func fireball(position: Vector3, start: float, end: float, life: float) -> void:
	var ball := Fireball.new()
	ball.position = position
	ball.turn = Basis.from_euler(Vector3(randf() * TAU, randf() * TAU, 0.0))
	ball.radius = Vector2(start, end)
	ball.life = life
	ball.seed = randf()
	_fireballs.append(ball)


## Draws any number of copies of `mesh` in one call, crisp on the actor layer.
static func _batch(mesh: Mesh, material: Material) -> MultiMeshInstance3D:
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = MultiMesh.new()
	instance.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	instance.multimesh.use_colors = true
	instance.multimesh.use_custom_data = true
	instance.multimesh.mesh = mesh
	instance.material_override = material
	instance.layers |= ActorLayer.LAYER
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.custom_aabb = AABB(Vector3(-5000, -500, -5000), Vector3(10000, 1000, 10000))
	return instance


static func _append_instance(buffer: PackedFloat32Array, place: Transform3D, color: Color, custom: Vector2) -> void:
	var b := place.basis
	var o := place.origin
	buffer.append_array(PackedFloat32Array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z,
		color.r, color.g, color.b, color.a, custom.x, custom.y, 0.0, 0.0]))


static func _upload(multimesh: MultiMesh, buffer: PackedFloat32Array) -> void:
	var count := buffer.size() / STRIDE
	if count > multimesh.instance_count:
		multimesh.instance_count = maxi(64, nearest_po2(count))
	if count > 0:
		buffer.resize(multimesh.instance_count * STRIDE)
		multimesh.buffer = buffer
	multimesh.visible_instance_count = count


## Swells, lifts and uploads every burning ball.
func _update_fireballs(delta: float) -> void:
	var burning: Array[Fireball] = []
	_fireball_buffer.resize(0)
	for ball in _fireballs:
		ball.age += delta
		var k := ball.age / ball.life
		if k >= 1.0:
			continue
		burning.append(ball)
		ball.position.y += delta * 1.5
		_append_instance(_fireball_buffer, Transform3D(ball.turn * lerpf(ball.radius.x, ball.radius.y, 1.0 - pow(1.0 - k, 3.0)), ball.position), Color.WHITE, Vector2(k, ball.seed))
	_fireballs = burning
	_upload(_fireball_instance.multimesh, _fireball_buffer)


## Shows exactly these strokes until the next call: for things that fly by the hundred, where `beam` would add a node
## each every frame.
func show_streaks(strokes: Array[Transform3D], color: Color) -> void:
	_streak_buffer.resize(0)
	for stroke in strokes:
		_append_instance(_streak_buffer, stroke, color, Vector2.ZERO)
	_upload(_streak_instance.multimesh, _streak_buffer)


func _transient(mesh: Mesh, xf: Transform3D, life: float, glow: bool, grow := Vector2.ONE, fade_from := 0.3, flame := false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.transform = xf
	# WebGL instance uniforms can fail under load; animate a material local to this effect.
	node.material_override = (_flame_material if flame else (_glow_material if glow else _solid_material)).duplicate()
	if flame:
		node.layers |= ActorLayer.LAYER
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	_transients.append({"node": node, "age": 0.0, "life": life, "grow": grow, "fade_from": fade_from})
	return node


## Builds a unit-sized effect mesh once per name and color; callers scale the node instead.
static func _cached(name: String, color: Color, build: Callable) -> Mesh:
	var key := "%s_%s" % [name, color.to_html()]
	if not _mesh_cache.has(key):
		var b := LowPoly.new()
		b.glow = true
		build.call(b, color)
		_mesh_cache[key] = b.mesh()
	return _mesh_cache[key]


func light_flash(position: Vector3, energy: float, color := Palette.PEACH, radius := 14.0) -> void:
	var light := _flashes[0]
	for candidate in _flashes:
		if candidate.light_energy < light.light_energy:
			light = candidate
	light.position = position + Vector3.UP
	light.light_color = color
	light.omni_range = radius
	light.light_energy = energy
	light.visible = energy > 0.0


## A layered blast: a cluster of cartoon fireballs that bloom, cool and break up, a crisp shock ring,
## a ground dust ring, a few embers, burning debris trailing smoke, a smoke column and, for big ones,
## secondary pops.
## `push` is the attack direction: the fireball, embers, dust and debris are thrown on along it and
## the secondary pops march down it, so a shell's blast carries through what it hit.
## `ring` is the shockwave's radius; by default it follows the fireball. `pops` is how many smaller
## secondary blasts follow it; by default BLAST_POPS for a big one, none for a small one.
func explosion(position: Vector3, damage_radius: float, palette := [Palette.BUTTER, Palette.AMBER, Palette.HOT, Palette.CORAL], push := Vector3.ZERO, ring := 0.0, pops := -1) -> void:
	# Visuals read bigger than the damage area: it has to register at 480x270 across the valley.
	# Capped so a heavy shell's blast reads huge without swallowing the screen.
	var radius := minf(damage_radius * 1.5, 8.0)
	var smoke_radius := minf(radius, 4.0)
	# Particle counts grow slower than the visual size: big blasts read big without flooding the frame.
	var n := radius * 0.75
	var pick := func(i: int) -> Color: return palette[mini(i, palette.size() - 1)]
	# The main ball, then smaller ones budding off around it (thrown on along the attack).
	var life := (0.45 + radius * 0.06) * BLAST_PACE
	fireball(position + Vector3.UP * radius * 0.15, radius * 0.25, radius * 0.75, life)
	# The first instant is a white-hot star, so the blast lands with a snap before it rolls.
	impact_star(position + Vector3.UP * radius * 0.2, radius * 0.9, Palette.WHITE)
	for i in 3 + int(n * 0.6):
		var out := (Vector3(randf_range(-1, 1), randf_range(-0.2, 1.0), randf_range(-1, 1)).normalized() + push * 0.8).normalized()
		fireball(position + out * radius * randf_range(0.35, 0.7) + Vector3.UP * radius * 0.2, radius * 0.12, radius * randf_range(0.3, 0.5), life * randf_range(0.7, 1.1))
	shockwave(position, ring if ring > 0.0 else radius * 2.2, Palette.WHITE, 0.3 * BLAST_PACE)
	light_flash(position, 8.0 + radius * 1.5, pick.call(2), radius * 5.0)
	for i in int(4 + n * 3):
		var dir := (Vector3(randf_range(-1, 1), randf_range(0.2, 1.4), randf_range(-1, 1)).normalized() + push * 1.3).normalized()
		spawn(Kind.FLAME, position, dir * randf_range(4, 14) * (0.6 + radius * 0.3), randf_range(0.25, 0.7) * BLAST_PACE, randf_range(0.25, 0.6) * (0.6 + radius * 0.15), palette[randi() % palette.size()], {"gravity": 8.0, "drag": 2.0})
	var ground := Course.height_at(position)
	var surface := Water.surface_at(position)
	if surface > -INF and position.y - surface < radius * 1.5:
		# Over water: a tall plume of it instead of dust and a scorch mark.
		splash(position, radius * 0.8, surface)
		for i in int(6 + n * 4):
			var up := Vector3(randf_range(-0.25, 0.25), 1.0, randf_range(-0.25, 0.25)).normalized()
			spawn(Kind.GLOW, Vector3(position.x, surface, position.z), up * randf_range(8.0, 16.0) * (0.5 + radius * 0.15), randf_range(0.8, 1.3), randf_range(0.5, 0.9) * (0.6 + radius * 0.15), [Palette.WHITE, Palette.SKY, Palette.MIST][i % 3], {"gravity": 14.0, "end_size": 1.4, "drag": 0.6, "fade": 0.4})
		ground = surface
	var low := position.y - ground < radius * 1.5 and surface == -INF
	if low:
		# Dust thrown out along the ground.
		for i in int(8 + n * 4):
			var angle := randf() * TAU
			var out := (Vector3(cos(angle), 0.0, sin(angle)) + Vector3(push.x, 0.0, push.z) * 1.2).normalized()
			spawn(Kind.GLOW, Vector3(position.x, ground + 0.4, position.z) + out * radius * 0.4, out * randf_range(6, 12) * (0.5 + radius * 0.2) + Vector3.UP, randf_range(0.6, 1.2), randf_range(0.6, 1.1), [Palette.STRAW, Palette.OCHRE, Palette.MIST][i % 3], {"end_size": 1.8 + radius * 0.3, "drag": 3.5, "fade": 0.1})
		scorch(Vector3(position.x, ground, position.z), radius * 0.9)
	smoke(position, int(4 + n * 2), smoke_radius)
	smoke_column(position, smoke_radius)
	debris(position, int(4 + n * 2), [Debris.DIRT, Debris.ROCK], radius * 2.5, 0.35, push)
	for i in int(1 + n * 0.8):
		var dir := Vector3(randf_range(-1, 1), randf_range(0.8, 1.6), randf_range(-1, 1)).normalized()
		spawn(Kind.FLAME, position, dir * randf_range(6, 12) * (0.7 + radius * 0.15), randf_range(1.0, 1.8), 0.35, Palette.PEACH, {"gravity": 18.0, "trail": Palette.ASH, "end_size": 0.2, "fade": 0.8})
	if pops < 0:
		pops = mini(int(damage_radius * 0.5), BLAST_POPS) if damage_radius >= 3.0 else 0
	for i in pops:
		var along := push * damage_radius * (0.8 + i * 0.7)
		_delayed.append({"time": (randf_range(0.12, 0.3) + i * 0.1) * BLAST_PACE, "position": position + along + Vector3(randf_range(-1, 1), randf_range(0, 1), randf_range(-1, 1)) * damage_radius * 0.6, "radius": damage_radius * 0.4, "palette": palette, "push": push})


## A see-through copy of `meshes` where they stand now, washed in `color`, that dithers away.
func afterimage(meshes: Array, color: Color, life := 0.45) -> void:
	for node in meshes:
		var source := node as MeshInstance3D if is_instance_valid(node) else null
		if source == null or not source.is_visible_in_tree() or source.mesh == null:
			continue
		var ghost := _transient(source.mesh, source.global_transform, life, true, Vector2.ONE, 0.0)
		ghost.layers |= ActorLayer.LAYER # In true colors, like the tank itself.
		ghost.material_override.set_shader_parameter("instance_tint", Color(color, 0.8))
		ghost.material_override.set_shader_parameter("instance_alpha", 0.8)


## Something hits the water: a crown of spray and rings spreading out over the surface.
func splash(position: Vector3, size: float, surface := Stage1.WATER_LEVEL, rings := true) -> void:
	var at := Vector3(position.x, surface + 0.05, position.z)
	var spread := minf(size, 2.5) # Big wrecks throw more water up, not a wider white sheet.
	var reach := minf(spread, 1.2) # Rings wider than about 8 m wall off the tank and the enemies around it.
	_splash_rings = _splash_rings.filter(func(node: Variant) -> bool: return is_instance_valid(node) and not node.is_queued_for_deletion())
	for ring in [[2.5, 0.8], [4.5, 1.3], [7.0, 1.9]] if rings and _splash_rings.size() < SPLASH_RING_CAP else []:
		_splash_rings.append(_transient(_cached("wake_ring", Palette.CREAM, _thin_ring_builder), Transform3D(Basis(), at), ring[1] * (0.6 + reach * 0.4), true, Vector2(reach * 0.5, reach * ring[0]), 0.2, false))
	for i in int(4 + size * 6):
		var dir := Vector3(randf_range(-0.4, 0.4), 1.0, randf_range(-0.4, 0.4)).normalized()
		spawn(Kind.GLOW, at, dir * randf_range(3.0, 7.0) * (0.6 + size * 0.5), randf_range(0.4, 0.8), randf_range(0.15, 0.3) * (1.0 + size), [Palette.WHITE, Palette.SKY, Palette.CREAM][i % 3], {"gravity": 18.0, "end_size": 0.05, "fade": 0.6})


## A round coming down at `point`: a splash where there is water, dust where there is none.
func plunge(point: Vector3, size: float) -> void:
	var surface := Water.surface_at(point)
	if surface > -INF:
		splash(point, size, surface)
	else:
		dust(point, 10, size * 0.8, Palette.STRAW)


## Something ploughing through the water: a bow wave thrown out to both sides and a ring spreading
## behind it. Standing still, it only leaves slow ripples.
func wake(position: Vector3, velocity: Vector3, size: float, surface := Stage1.WATER_LEVEL) -> void:
	var at := Vector3(position.x, surface + 0.05, position.z)
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var pace := clampf(flat.length() / 20.0, 0.0, 1.0)
	# Moving, rings are laid close together: small and brief, so they read as a trail, not a sheet.
	_transient(_cached("wake_ring", Palette.SKY, _thin_ring_builder), Transform3D(Basis(), at), lerpf(0.9, 0.4, pace), true, Vector2(size * 0.3, size * lerpf(1.3, 0.8, pace)), 0.2, false)
	if pace < 0.1:
		return
	var ahead := flat.normalized()
	var side := ahead.cross(Vector3.UP)
	for i in int(2 + size * 2.0 * pace):
		var out := 1.0 if i % 2 == 0 else -1.0
		var push := side * out * randf_range(2.0, 5.0) + Vector3.UP * randf_range(3.0, 7.0) + flat * 0.4
		spawn(Kind.GLOW, at + ahead * size * 0.7 + side * out * size * 0.5, push * (0.5 + pace * 0.5), randf_range(0.35, 0.6), randf_range(0.15, 0.3) * (1.0 + size * 0.5), [Palette.WHITE, Palette.SKY, Palette.CREAM][i % 3], {"gravity": 18.0, "end_size": 0.05, "fade": 0.6})


static func _ring_builder(b: LowPoly, c: Color, inner := 0.8) -> void:
	for i in 16:
		var o0 := Vector3(cos(TAU * i / 16.0), 0, sin(TAU * i / 16.0))
		var o1 := Vector3(cos(TAU * (i + 1) / 16.0), 0, sin(TAU * (i + 1) / 16.0))
		b.quad(o0 * inner, o1 * inner, o1, o0, c, Vector3.UP)


## Wakes lay many rings in a row; thin ones read as a trail instead of a white sheet.
static func _thin_ring_builder(b: LowPoly, c: Color) -> void:
	_ring_builder(b, c, 0.93)


## A slow column of smoke that lingers where something blew up.
func smoke_column(position: Vector3, radius: float, colors := [Palette.ASH, Palette.STONE, Palette.MIST]) -> void:
	for i in int(3 + radius * 1.5):
		var drift := Vector3(randf_range(-0.6, 0.6), randf_range(1.5, 3.0), randf_range(-0.6, 0.6))
		spawn(Kind.GLOW, position + Vector3.UP * randf() * radius, drift, randf_range(2.5, 4.0), randf_range(0.8, 1.4) * (0.5 + radius * 0.2), colors[i % colors.size()], {"end_size": 1.5 + radius * 0.8, "drag": 0.6, "fade": 0.35})


## Flames and a smoke column rising from a wreck for `duration` seconds.
func burn(position: Vector3, duration: float, size := 1.0) -> void:
	_emitters.append({"position": position, "time": duration, "size": size, "tick": 0.0})


const FIRE_COLORS: Array[Color] = [Palette.BUTTER, Palette.AMBER, Palette.HOSTILE_SHOT_RIM, Palette.CORAL]


## One tongue of fire: it climbs about `height` m and dies down. `drift` bends it, so a moving
## body licks its flames back. `hot` (0 to 1) picks its color, from coral edge to butter core.
func tongue(position: Vector3, height: float, hot: float, drift := Vector3.ZERO) -> void:
	var life := randf_range(0.4, 0.75)
	var color := FIRE_COLORS[clampi(int((1.0 - hot) * FIRE_COLORS.size() + randf()), 0, FIRE_COLORS.size() - 1)]
	spawn(Kind.FLAME, position, Vector3(0.0, height * 2.2, 0.0) + drift, life, height * randf_range(0.55, 0.8), color, {"drag": 1.0, "fade": 0.4})


## A dark puff of a smoke column: it climbs, swells and thins out.
func smoke_puff(position: Vector3, size: float, drift := Vector3.ZERO) -> void:
	var rise := Vector3(randf_range(-0.4, 0.4), randf_range(2.5, 4.0), randf_range(-0.4, 0.4))
	spawn(Kind.GLOW, position, rise + drift, randf_range(2.0, 3.0), size * randf_range(0.5, 0.8), [Palette.INK, Palette.DUSK, Palette.SLATE, Palette.ASH][randi() % 4], {"end_size": size * 2.6, "drag": 0.7, "fade": 0.3})


## Sparks that float up off a fire and go out.
func embers(position: Vector3, count: int, spread: float) -> void:
	for i in count:
		var at := position + Vector3(randf_range(-1, 1), randf_range(0, 1), randf_range(-1, 1)) * spread
		spawn(Kind.FLAME, at, Vector3(randf_range(-1.5, 1.5), randf_range(3.0, 6.0), randf_range(-1.5, 1.5)), randf_range(0.7, 1.3), randf_range(0.09, 0.16), [Palette.BUTTER, Palette.PEACH, Palette.AMBER][randi() % 3], {"drag": 0.6, "fade": 0.5})


## A blast that goes off `delay` seconds from now, e.g. one link of a chain.
func explosion_after(delay: float, position: Vector3, damage_radius: float, palette := [Palette.BUTTER, Palette.AMBER, Palette.HOT, Palette.CORAL]) -> void:
	_delayed.append({"time": delay, "position": position, "radius": damage_radius, "palette": palette})


func _update_delayed(delta: float) -> void:
	var ready: Array[Dictionary] = []
	for d in _delayed:
		d.time -= delta
		if d.time <= 0.0:
			ready.append(d)
	for d in ready:
		_delayed.erase(d)
		explosion(d.position, d.radius, d.palette, d.get("push", Vector3.ZERO), 0.0, 0) # A pop never pops again.
		Sfx.play("blast_small", d.position, -4.0, randf_range(1.0, 1.3))


func _update_emitters(delta: float) -> void:
	var keep: Array[Dictionary] = []
	for e in _emitters:
		e.time -= delta
		e.tick -= delta
		if e.tick <= 0.0:
			e.tick = 0.1
			var s: float = e.size
			var p: Vector3 = e.position + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * s * 0.6
			# Fires light up what is around them, flickering.
			light_flash(e.position + Vector3.UP * s, randf_range(2.0, 3.5) * s, Palette.AMBER, 7.0 * s + 4.0)
			spawn(Kind.FLAME, p, Vector3(0, randf_range(2, 4), 0), randf_range(0.3, 0.6), randf_range(0.4, 0.8) * s, [Palette.BUTTER, Palette.PEACH, Palette.CORAL, Palette.FUNGUS][randi() % 4], {"drag": 1.0})
			if randf() < 0.6:
				spawn(Kind.GLOW, p + Vector3.UP * s, Vector3(randf_range(-0.4, 0.4), randf_range(2, 3.5), randf_range(-0.4, 0.4)), randf_range(2.0, 3.0), 0.8 * s, [Palette.ASH, Palette.STONE, Palette.DUSK][randi() % 3], {"end_size": 2.6 * s, "drag": 0.5, "fade": 0.3})
		if e.time > 0.0:
			keep.append(e)
	_emitters = keep


## Flat, unlit puffs that rise, swell and dither away: reads as smoke, not rocks.
func smoke(position: Vector3, count: int, radius := 1.0, colors := [Palette.MIST, Palette.CREAM, Palette.ASH]) -> void:
	for i in count:
		var dir := Vector3(randf_range(-1, 1), randf_range(0.4, 1.0), randf_range(-1, 1)).normalized()
		spawn(Kind.GLOW, position + dir * radius * 0.4, dir * randf_range(1.0, 3.0) + Vector3.UP * 1.5, randf_range(0.8, 1.6), randf_range(0.5, 0.9) * (0.4 + radius * 0.15), colors[i % colors.size()], {"end_size": 0.8 + radius * 0.35, "drag": 2.2, "gravity": -1.0, "fade": 0.15})


## A per-break fountain: its axis leans up to `max_tilt` off vertical (toward `push` when there is one),
## with a random upward strength and speed scale, so no two breaks spray alike.
func _break_character(push: Vector3, max_tilt: float) -> Dictionary:
	var flat := Vector2(push.x, push.z)
	var azimuth := flat.angle() + randf_range(-1.2, 1.2) if flat.length() > 0.1 else randf() * TAU
	var tilt := randf_range(0.0, max_tilt)
	return {"axis": Vector3(sin(tilt) * cos(azimuth), cos(tilt), sin(tilt) * sin(azimuth)), "lift": randf_range(0.2, 1.3), "speed": randf_range(0.7, 1.35)}


## Chunk size relative to the base: a few big ones, the rest mostly small.
func _shard_scale(big: bool) -> float:
	return randf_range(1.6, 2.4) if big else 0.3 + 0.7 * pow(randf(), 1.6)


## `push` biases the spray along the attack: chunks fly on through, away from the shooter.
func debris(position: Vector3, count: int, materials: Array, force := 6.0, size := 0.35, push := Vector3.ZERO) -> void:
	var feel := _break_character(push, deg_to_rad(22.0))
	var axis: Vector3 = feel.axis
	var lean: float = feel.lift
	var speed_scale: float = feel.speed
	for i in count:
		var big := randf() < 0.12
		var scale := randf_range(1.5, 2.0) if big else 0.45 + 0.65 * pow(randf(), 1.5)
		var jitter := Vector3(randf_range(-1, 1), randf_range(0.5, 1.5), randf_range(-1, 1))
		var dir := (jitter.normalized() * 0.6 + axis * lean).normalized() + push * 1.6
		_shard(position, dir.normalized() * randf_range(0.4, 1.0) * force * speed_scale * (0.7 if big else 1.0), scale * size * DEBRIS_SIZE, materials[randi() % materials.size()], 1.0 if big else 0.0)


## Breaks something apart: shards spread through its box and flung out from its middle (and on
## along `push`), as many and as big as the thing was. `share` < 1 when part of it stays behind.
## The count varies about 30% per break; a few chunks are big and slow, the rest small, quick and
## some skid low along the ground.
## `burst` scales how fast the pieces fly out, whatever their direction.
func shatter(bounds: AABB, materials: Array, push := Vector3.ZERO, share := 1.0, burst := 1.0) -> void:
	var extent := bounds.size
	var volume := maxf(extent.x * extent.y * extent.z, 0.05)
	var count := int(clampf(1.5 * pow(volume, 2.0 / 3.0) * share * randf_range(0.7, 1.3), 3.0, 70.0))
	var size := clampf(maxf(extent.x, maxf(extent.y, extent.z)) * 0.14, 0.2, 1.8)
	var center := bounds.get_center()
	var feel := _break_character(push, deg_to_rad(35.0))
	var axis: Vector3 = feel.axis
	var speed_scale: float = feel.speed
	var bigs := mini(randi_range(1, 3), count)
	for i in count:
		var big := i < bigs
		var at := bounds.position + extent * Vector3(randf(), randf(), randf())
		var skid := not big and randf() < 0.25
		var lift: float = float(feel.lift) * (0.6 if big else 1.2) * (0.15 if skid else 1.0)
		var jitter := Vector3(randf_range(-0.7, 0.7), randf_range(-0.2, 0.3), randf_range(-0.7, 0.7))
		var out := ((at - center).normalized() + axis * lift + jitter).normalized()
		if skid:
			out.y = minf(out.y, 0.12)
		out += push * 1.4
		var speed := randf_range(5.0, 12.0) * speed_scale * (0.55 if big else 1.1) * burst
		_shard(at, out * speed, _shard_scale(big) * size, materials[randi() % materials.size()], 1.0 if big else 0.0)


## `heft` 1 for a big chunk: it lingers, tumbles slowly and drops harder.
func _shard(position: Vector3, velocity: Vector3, size: float, material: Debris, heft := 0.0) -> void:
	var life := minf(randf_range(2.2, 3.6) if heft > 0.0 else randf_range(0.9, 2.6), PARTICLE_LIFE)
	spawn(Kind.SOLID, position, velocity, life, size, Color.WHITE, {"gravity": 22.0 + 6.0 * heft, "bounce": true, "spin": randf_range(0.7, 1.7) * (0.4 if heft > 0.0 else 1.0), "end_size": size * 0.8, "trail": DEBRIS_TRAILS[material], "material": material})


func sparks(position: Vector3, normal: Vector3, count: int, color := Palette.BUTTER, speed := 10.0) -> void:
	for i in count:
		var dir := (normal + Vector3(randf_range(-1, 1), randf_range(-0.5, 1), randf_range(-1, 1)) * 0.8).normalized()
		spawn(Kind.FLAME, position, dir * randf_range(0.4, 1.0) * speed, randf_range(0.08, 0.25), randf_range(0.08, 0.16), color, {"gravity": 20.0})


func dust(position: Vector3, count: int, spread := 2.0, color := Palette.STRAW) -> void:
	for i in count:
		var dir := Vector3(randf_range(-1, 1), randf_range(0.1, 0.5), randf_range(-1, 1)).normalized()
		spawn(Kind.GLOW, position + dir * randf() * spread, dir * randf_range(1.0, 4.0) * spread * 0.5, randf_range(0.5, 1.2), randf_range(0.4, 0.8), color, {"end_size": 1.4, "drag": 3.0, "gravity": -0.4, "fade": 0.1})


func spores(position: Vector3, count: int, spread := 1.5) -> void:
	for i in count:
		var dir := Vector3(randf_range(-1, 1), randf_range(-0.2, 1.0), randf_range(-1, 1)).normalized()
		var color := [Palette.FUNGUS, Palette.BLUSH, Palette.LILAC][i % 3] as Color
		var kind := Kind.GLOW if i % 4 == 0 else Kind.SOLID
		spawn(kind, position + dir * randf() * spread, dir * randf_range(0.5, 3.0) * spread, randf_range(0.8, 1.8), randf_range(0.2, 0.5), color if kind == Kind.GLOW else Color.WHITE, {"end_size": 0.9, "drag": 2.0, "gravity": -0.3, "material": Debris.SPORE})


## Juice and spores thrown up and back where something soft is trampled.
func juice(position: Vector3, back: Vector3) -> void:
	spores(position + Vector3.UP * 0.3, 2, 0.5)
	for i in 3:
		var velocity := back * randf_range(1.0, 4.0) + Vector3(randf_range(-1.5, 1.5), randf_range(3.0, 6.0), randf_range(-1.5, 1.5))
		spawn(Kind.GLOW, position + Vector3.UP * 0.3, velocity, randf_range(0.4, 0.8), randf_range(0.3, 0.55), [Palette.FUNGUS, Palette.BLUSH, Palette.LILAC][i], {"gravity": 14.0, "end_size": 0.12, "fade": 0.5})


func shockwave(position: Vector3, radius: float, color: Color, life := 0.3) -> void:
	var mesh := _cached("ring", color, _ring_builder)
	_transient(mesh, Transform3D(Basis(), position + Vector3.UP * 0.2), life, true, Vector2(radius * 0.2, radius), 0.1, true)


static func _flash_mesh(variant: int, color: Color) -> Mesh:
	return _cached("flash%d" % variant, color, func(b: LowPoly, c: Color) -> void:
		b.prism(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO), 0.35, 2.2, 5, Palette.WHITE, 0.0)
		for i in 4:
			var petal := Basis(Vector3.BACK, i * PI * 0.5 + variant * 0.35) * Basis(Vector3.BACK, PI * 0.5)
			b.prism(Transform3D(petal, Vector3.ZERO), 0.22, 1.1, 4, c, 0.0)
		b.blob(Transform3D(), 0.5, c))


## A star-shaped muzzle flash: a forward spike and a cross of side petals, gone in a blink.
func muzzle_flash(position: Vector3, dir: Vector3, size: float, color := Palette.BUTTER) -> void:
	var variant := randi() % 3
	var mesh := _flash_mesh(variant, color)
	var up := Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT
	_transient(mesh, Transform3D(Basis.looking_at(dir, up).scaled(Vector3.ONE * size), position), 0.06, true, Vector2.ONE, 0.6, true)


## A round glancing off armor: a harmless tracer leaves the hit's point along its direction reflected
## off the surface (a sphere around `center`), scattered, at 40-60% of its speed, and fades within
## 0.4 s. It is only a picture: no projectile, so nothing can hit it and nothing counts it as fire.
func ricochet(hit: Hit, center: Vector3, color := Palette.WHITE) -> void:
	var normal := (hit.position - center).normalized()
	var out := hit.direction - 2.0 * hit.direction.dot(normal) * normal
	out += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * RICOCHET_SPREAD
	out += normal * maxf(0.2 - out.normalized().dot(normal), 0.0) # Always leaves the surface.
	var velocity := out.normalized() * (hit.speed if hit.speed > 0.0 else RICOCHET_DEFAULT_SPEED) * randf_range(RICOCHET_SPEED.x, RICOCHET_SPEED.y)
	var length := clampf(velocity.length() * 0.03, 0.4, 2.0)
	var mesh := _cached("tracer", color, func(b: LowPoly, c: Color) -> void:
		b.box(Transform3D(Basis(), Vector3(0, 0, -0.5)), Vector3.ONE, c))
	var up := Vector3.UP if absf(velocity.normalized().y) < 0.99 else Vector3.RIGHT
	var basis := Basis.looking_at(velocity, up) * Basis.from_scale(Vector3(0.08, 0.08, length))
	_transient(mesh, Transform3D(basis, hit.position), randf_range(RICOCHET_LIFE.x, RICOCHET_LIFE.y), true, Vector2.ONE, 0.3, true)
	_transients[-1].velocity = velocity


## A bright star where a round lands, turned toward the camera so it always reads full size.
func impact_star(position: Vector3, size: float, color := Palette.WHITE) -> void:
	var camera := get_viewport().get_camera_3d()
	var toward := (camera.global_position - position).normalized() if camera else Vector3.BACK
	muzzle_flash(position, toward, size, color)


static func _beam_mesh(color: Color) -> Mesh:
	return _cached("beam", color, func(b: LowPoly, c: Color) -> void:
		b.box(Transform3D(Basis(), Vector3(0, 0, -0.5)), Vector3.ONE, c))


## Scales in the beam's own frame: `Basis.scaled` would stretch it along world axes instead.
static func _beam_basis(along: Vector3, width: float) -> Basis:
	var up := Vector3.UP if absf(along.normalized().y) < 0.99 else Vector3.RIGHT
	return Basis.looking_at(along, up) * Basis.from_scale(Vector3(width, width, along.length()))


## Where a stroke from `from` along `along` lies, for `show_streaks`.
static func streak(from: Vector3, along: Vector3, width: float) -> Transform3D:
	return Transform3D(_beam_basis(along, width), from)


## A straight glowing line, used for laser zaps and designator lines.
func beam(from: Vector3, to: Vector3, color: Color, width := 0.12, life := 0.06, collapse := false) -> void:
	var length := from.distance_to(to)
	if length < 0.01:
		return
	var basis := _beam_basis(to - from, width)
	_transient(_beam_mesh(color), Transform3D(basis, from), life / maxf(BEAM_SHRINK_SPEED, 0.1) if collapse else life, true, Vector2.ONE, 0.9 if collapse else 0.5, true)
	if collapse:
		_transients[-1].beam_basis = basis


## A railgun flash leaving a helix of smoke that shrinks, drifts and thins away.
func rail_beam(from: Vector3, to: Vector3, color: Color, charge_stage := 3) -> void:
	var thickness := float(maxi(1, charge_stage))
	beam(from, to, Palette.WHITE, 0.32 * thickness, 0.07, true)
	beam(from, to, color, 0.8 * thickness, 0.12, true)
	var length := from.distance_to(to)
	if length < 0.01:
		return
	var dir := (to - from) / length
	var side := dir.cross(Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT).normalized()
	var up := side.cross(dir)
	for i in int(length / 0.5):
		var distance := (i + 0.5) * 0.5
		var angle := distance * TAU / 8.0
		var radial := side * cos(angle) + up * sin(angle)
		var tangent := -side * sin(angle) + up * cos(angle)
		spawn(Kind.GLOW, from + dir * distance + radial * 0.6 * thickness, tangent * 0.6 + Vector3.UP * 0.25, 1.3 / maxf(RAIL_SMOKE_FADE_SPEED, 0.1), 1.4, Palette.ASH, {"end_size": 1.4 * (1.0 - clampf(RAIL_SMOKE_SHRINK, 0.0, 1.0)), "drag": 1.1, "fade": 0.15})


## A pulsing ring on the ground that tightens until `time` runs out: where something will land.
func marker(position: Vector3, radius: float, time: float, color := Palette.RED) -> void:
	var mesh := _cached("marker", color, func(b: LowPoly, c: Color) -> void:
		for i in 20:
			var o0 := Vector3(cos(TAU * i / 20.0), 0, sin(TAU * i / 20.0))
			var o1 := Vector3(cos(TAU * (i + 0.6) / 20.0), 0, sin(TAU * (i + 0.6) / 20.0))
			b.quad(o0 * 0.86, o1 * 0.86, o1, o0, c, Vector3.UP)
		b.box(Transform3D(), Vector3(0.5, 0.02, 0.08), c)
		b.box(Transform3D(), Vector3(0.08, 0.02, 0.5), c))
	var ground := Vector3(position.x, maxf(Course.height_at(position), Water.surface_at(position)) + 0.15, position.z)
	var node := _transient(mesh, Transform3D(Basis(), ground), time, true, Vector2(radius * 1.6, radius), 0.97, true)
	node.scale = Vector3.ONE * radius * 1.6


func scorch(position: Vector3, radius: float) -> void:
	var builder := LowPoly.new()
	var sides := 7
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var r0 := radius * randf_range(0.7, 1.1)
		var r1 := radius * randf_range(0.7, 1.1)
		builder.tri(Vector3.ZERO, Vector3(cos(a0) * r0, 0, sin(a0) * r0), Vector3(cos(a1) * r1, 0, sin(a1) * r1), Palette.DUSK, Vector3.UP)
	var mark := MeshInstance3D.new()
	mark.mesh = builder.mesh()
	mark.position = position + Vector3.UP * 0.08
	mark.rotation.y = randf() * TAU
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mark)
	_scorches.append(mark)
	if _scorches.size() > MAX_SCORCH:
		_scorches.pop_front().queue_free()
