class_name Prop
extends Entity
## A destructible piece of scenery with a vertical-cylinder footprint.
## Anything the tank drives into breaks at once; crushable ones also give way to a tail swat. Tall
## thin ones (`falls`: poles, trees) snap at the base and topple the way they were shot instead of
## vanishing.

signal felled(prop: Prop) ## It started to topple.

var kind := ""
var footprint := 1.0
var height := 2.0
var spread := 0.0 ## Widest horizontal reach of the drawn mesh from its base: a tree's crown overhangs its trunk footprint.
var box_size := Vector3.ZERO ## Measured city structure; older props keep their cylinder footprint.
var crushable := false
var hard := false ## A solid building: the tank breaks it but loses most of its speed doing so.
var debris: Array = [Fx.Debris.WOOD, Fx.Debris.CONCRETE] ## Fx.Debris materials it breaks into.
var burnable := false
var springs := Callable() ## What goes off instead of this breaking: the trap it is part of.
var explosive := false
var blast_size := 4.5 ## Radius of the explosion when an explosive prop goes up.
var fungal := false ## Bursts into spores and splatter when destroyed.
var flattens := false ## Destroyed, it squelches and leaves a dark flattened stain of itself (ground veins).
var supports: Array[Prop] = [] ## Pieces resting on this one; they topple when it breaks.
var falls := false
var vehicle := false ## Run over, it is squashed, knocked flying or burst apart, but never blows up.
var _topple := -1.0
var _topple_axis := Vector3.RIGHT
var _topple_by_player := false
var _topple_start := Transform3D.IDENTITY
var rubble_mesh: Mesh
var score := 0
var toy := false ## Something the tank is meant to set off: enemy fire leaves it to the tank.
var rolls := false ## A ball at rest: whatever would break it sends it rolling instead (see Roller).
var fall_dir := Vector3.ZERO ## One of a row of giants: whatever would break it tips it this way onto what stands there, and it takes the next one along.
var feat: Feat ## What the row it belongs to has crushed so far.
var fuse := 0.0 ## Above 0 it is one of a string of charges: it goes off this many seconds after its neighbour did.
var _lit := -1.0
var min_charge := 0 ## Main-gun charge stage (Armament.stage) a hit needs to break this prop. Above 0, a free-driving tank stops against it instead of crushing it.


const DRAW_DISTANCE := 150.0 ## Fog hides small props well before this.

enum CollapseStyle { NONE, TORN, SINK, RAM, TOPPLE, BURN }
const BUILDINGS := ["house", "infested_house", "hall", "greenhouse", "church", "church_nave", "church_tower", "church_spire", "school", "school_wing", "school_center", "gas_station", "bus_stop", "pavilion", "city_shop", "jungle_building", "kiosk", "bus_shelter", "barricade", "overpass_pier", "overpass_deck", "pier", "gate"]
## Tuned live in the duel mode, hence static vars: at 105 km/h a slow fall lands behind the tank.
static var TOPPLE_TIME := 0.45 ## Seconds a tall thing takes to fall flat.
const GIANT_TOPPLE_TIME := 0.75 ## A row goes over a little faster than the tank drives past it.
const GIANT_REACH := 4.5 ## Metres to each side of a fallen giant that it flattens, or a little past its own walls if it is wider.
const TOWER_TOPPLE_TIME := 1.15 ## A tower block takes longer to come down than a pylon.
const RUBBLE_HEAPS := 9
const CONTACT_DAMAGE := 14.0 ## A charge the tank runs into goes off under it.
const GIANT_DAMAGE := 600.0
static var COLLAPSE_TIME := 0.45 ## Seconds a building takes to sink or fold.
static var KNOCK_SPEED := 10.0 ## m/s a tall thing is knocked flying at by a plain blow; harder ones throw it faster.
const TALL := ["church_tower", "church_spire", "overpass_pier", "fungal_spire", "spore_tower", "flagpole"]
const SMALL_DEBRIS := ["city_shop", "kiosk", "bus_shelter", "barricade"]


static func debris_piece_scale(kind_value: String, width: float) -> float:
	return minf(1.0, 2.0 / maxf(width, 0.001)) if kind_value in SMALL_DEBRIS else 1.0


## The killing blow chooses the motion, not a random roll. Fire wins over its shell delivery;
## tall structures stay rigid except when a main-gun round tears them apart.
func collapse_style(hit: Hit) -> CollapseStyle:
	if vehicle or flattens or not (kind in BUILDINGS or kind in TALL or falls):
		return CollapseStyle.NONE
	if hit != null:
		if hit.kind == Hit.Kind.FIRE or hit.incendiary:
			return CollapseStyle.BURN
		if hit.caliber >= 100 and hit.kind in [Hit.Kind.SHELL, Hit.Kind.BLAST]:
			return CollapseStyle.TORN
	if falls or kind in TALL:
		return CollapseStyle.TOPPLE
	# Everything else bursts into its roof and walls too: rammed, they fly on along the tank's
	# travel; shot by lighter guns, they fall apart outward, slower.
	return CollapseStyle.TORN


## Detached visuals outlive the dead prop: scoring, loot and collateral still happen once,
## immediately, while the collapse carries on in real time even through hitstop.
class Collapse extends Node3D:
	var style: CollapseStyle
	var age := 0.0
	var puff := 0.0
	var height := 1.0
	var width := 1.0
	var push := Vector3.FORWARD
	var axis := Vector3.RIGHT
	var start := Transform3D.IDENTITY
	var pieces: Array[MeshInstance3D] = []
	var rubble: Mesh
	var materials: Array
	var bounds: AABB

	func _process(delta: float) -> void:
		var world := World.current
		delta = world.unfrozen(delta)
		age += delta
		var burning := style == CollapseStyle.BURN and age < 2.8
		var time := maxf(age - (2.8 if style == CollapseStyle.BURN else 0.0), 0.0)
		var duration := Prop.COLLAPSE_TIME * (0.55 if style == CollapseStyle.RAM else 1.0)
		var k := clampf(time / duration, 0.0, 1.0)
		global_transform = start
		match style:
			CollapseStyle.RAM:
				global_basis = Basis(axis, k * PI * 0.42) * start.basis.scaled_local(Vector3(1.0, lerpf(1.0, 0.12, k), 1.0))
				global_position += push * width * k
			_:
				var sink := smoothstep(0.15, 1.0, k)
				global_position += Vector3(sin(time * 65.0) * 0.12 * (1.0 - k), -height * sink, cos(time * 53.0) * 0.09 * (1.0 - k))
				for piece in pieces:
					var roof := piece.mesh.get_aabb().get_center().y > height * 0.6
					piece.position.y = -height * 0.25 * smoothstep(0.0, 0.35, k) if roof else 0.0
		puff -= delta
		if puff <= 0.0:
			puff = 0.1
			for i in 4:
				# At the outside faces, not inside the solid walls where flames would be hidden.
				var local := bounds.get_center()
				local.y = 0.3
				local.x += bounds.size.x * (0.52 if i == 0 else -0.52 if i == 1 else 0.0)
				local.z += bounds.size.z * (0.52 if i == 2 else -0.52 if i == 3 else 0.0)
				var at := start * local
				world.fx.smoke_puff(at + Vector3.UP * (height * 0.35 if i % 2 else 0.0), clampf(width * 0.5, 0.8, 2.5))
				if burning:
					world.fx.tongue(at, height * 0.7, float(i) / 4.0)
			if burning:
				world.fx.light_flash(start.origin + Vector3.UP * height * 0.5, 5.0, Palette.AMBER, width * 3.0)
		if k < 1.0:
			return
		var ground := Vector3(global_position.x, Course.height_at(global_position), global_position.z)
		world.fx.shockwave(ground, width * 2.5, Palette.MIST, 0.45)
		world.fx.dust(ground, 12, width, Palette.MIST)
		var impact := global_transform * bounds if style == CollapseStyle.RAM else AABB(ground - Vector3(width, 0, width) * 0.5, Vector3(width, 1.0, width))
		world.fx.shatter(impact, materials, push if style == CollapseStyle.RAM else Vector3.ZERO, 0.35)
		world.fx.smoke_column(ground, width)
		world.shake(0.25, ground)
		Sfx.play("rubble", ground)
		if rubble != null:
			var heap := MeshInstance3D.new()
			heap.mesh = rubble
			heap.transform = Transform3D(start.basis, ground)
			world.props.add_child(heap)
		else:
			# Even structures without a bespoke rubble mesh leave their own flattened outline.
			for piece in pieces:
				piece.reparent(world.props, true)
				piece.transform = Transform3D(start.basis.scaled_local(Vector3(1.0, 0.08, 1.0)), ground)
		queue_free()


func _collapse(world: World, hit: Hit, style: CollapseStyle) -> void:
	var model := get_node("Mesh") as MeshInstance3D
	var push := Enemy.kill_push(hit)
	var direction := Vector3(push.x, 0, push.z).normalized()
	if direction == Vector3.ZERO:
		direction = Vector3.FORWARD
	var chunks := PropKit.collapse_pieces(model.mesh)
	var pieces: Array[MeshInstance3D] = []
	for chunk in chunks:
		var piece := MeshInstance3D.new()
		piece.mesh = chunk
		piece.transform = model.global_transform
		var width := maxf(chunk.get_aabb().size.x, chunk.get_aabb().size.z)
		var debris_scale := debris_piece_scale(kind, width)
		if debris_scale < 1.0:
			piece.scale = Vector3.ONE * debris_scale
		world.add_child(piece)
		pieces.append(piece)
	model.hide()
	if style == CollapseStyle.TOPPLE:
		# Snapped at the foot and knocked flying in pieces, tumbling on along the blow. A low, short
		# flight: it clears the tank and lands within a few lengths, not across the valley.
		var speed := KNOCK_SPEED * clampf(maxf(push.length(), hit.speed / 30.0 if _rammed(hit) else 0.0), 1.0, 2.0)
		for piece in pieces:
			var at := piece.global_transform * piece.mesh.get_aabb().get_center()
			var wreck := Wreck.launch(piece, at, 1.0, hit != null and hit.by_player(), Vector3.ZERO, false)
			wreck.smokes = false
			var spread := Vector3(randf_range(-2.0, 2.0), randf_range(0.0, 2.0), randf_range(-2.0, 2.0))
			wreck.velocity = direction * speed * randf_range(0.8, 1.2) + Vector3.UP * (3.0 + speed * 0.2) + spread
			wreck.spin = Vector3.UP.cross(direction) * (5.0 + speed * 0.2) + Vector3(randf_range(-3, 3), randf_range(-3, 3), randf_range(-3, 3))
		world.fx.shatter(AABB(global_position - Vector3(footprint, 0, footprint), Vector3(footprint * 2.0, 1.0, footprint * 2.0)), debris, push, 0.35)
		felled.emit(self)
		return
	if style == CollapseStyle.TORN:
		var biggest := 0
		for i in pieces.size():
			if pieces[i].mesh.get_aabb().get_volume() > pieces[biggest].mesh.get_aabb().get_volume():
				biggest = i
		var rammed := hit != null and hit.kind == Hit.Kind.RAM
		var shell := hit != null and hit.caliber >= 100
		var energy := clampf(pow(hit.speed / Enemy.KILL_SHELL_SPEED, 2.0), 0.5, Enemy.KILL_THROW_MAX) if shell and hit.speed > 0.0 else (1.4 if rammed else 0.6)
		for i in pieces.size():
			var piece := pieces[i]
			var at := piece.global_transform * piece.mesh.get_aabb().get_center()
			var out := at - hit_center()
			out.y = maxf(out.y, 0.0) + 2.0
			# A ram flings the walls on ahead of the hull; anything else bursts them outward.
			out = (out.normalized() + direction * (1.6 if rammed else 0.35) + Vector3.UP * 0.4).normalized()
			var size := maxf(piece.mesh.get_aabb().size.length() * 0.25, 0.3)
			var wreck := Wreck.launch(piece, at, size, hit.by_player(), out * (10.0 + energy * 7.0) * sqrt(maxf(size, 1.0)), i == biggest)
			wreck.smokes = i == biggest # A smoke column per chunk walls in the road behind a ram.
		world.fx.shatter(visual_bounds(), debris, push, 0.25)
		return
	var motion := Collapse.new()
	motion.style = style
	motion.height = height
	motion.width = footprint
	motion.push = direction
	motion.axis = Vector3.UP.cross(direction)
	motion.rubble = rubble_mesh
	motion.materials = debris
	motion.bounds = model.mesh.get_aabb()
	world.props.add_child(motion)
	motion.global_transform = global_transform
	motion.start = motion.global_transform
	motion.pieces = pieces
	for piece in pieces:
		piece.reparent(motion, true)
	if style == CollapseStyle.RAM:
		world.fx.debris(hit_center(), 12, debris, 12.0 + minf(hit.speed, 30.0), 0.5, direction * 2.0)


func _init() -> void:
	team = Team.NEUTRAL
	always_tick = false


func setup(kind_value: String, mesh: Mesh, footprint_value: float, height_value: float, hp_value: float) -> Prop:
	kind = kind_value
	footprint = footprint_value
	height = height_value
	max_hp = hp_value
	hp = hp_value
	radius = footprint_value
	center_height = height_value * 0.5
	var bounds := mesh.get_aabb() if mesh != null else AABB()
	spread = maxf(footprint_value, maxf(maxf(-bounds.position.x, bounds.end.x), maxf(-bounds.position.z, bounds.end.z)))
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.name = "Mesh"
	# Tall landmarks stay visible down the valley; small clutter is culled and casts no shadow.
	instance.visibility_range_end = DRAW_DISTANCE + height_value * 12.0
	if height_value < 2.5 or footprint_value < 1.0:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	track_meshes(self)
	return self


## A hit too weak for its armor or charge stage ricochets in sparks and does nothing.
func take_hit(hit: Hit) -> void:
	if toy and hit != null and hit.source is Enemy:
		return
	if Armament.stage(hit.power) < min_charge or glances(hit):
		if not dead and hit.kind != Hit.Kind.FIRE:
			World.current.fx.sparks(hit.position, -hit.direction, 6, Palette.WHITE, 14.0)
		return
	super.take_hit(hit)


static var see_through := _make_see_through() ## Shared by every faded prop and enemy.
static var _stain_material := _make_stain()


## The vertex-colored material darkened to a wine-mauve, for what has been trodden flat.
static func _make_stain() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.albedo_color = Palette.MAUVE.darkened(0.55)
	material.roughness = 1.0
	return material


## A screen-door version of the vertex-colored material, shared by every faded prop. It reuses the
## particle shader, so fading in the middle of a fight compiles nothing new.
static func _make_see_through() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/dither_fade.gdshader")
	material.set_shader_parameter("alpha_scale", 0.35)
	return material


## A ball rolls off and a giant in a row goes over, whatever the blow; everything else breaks.
func die(hit: Hit) -> void:
	if fall_dir != Vector3.ZERO and _topple < 0.0:
		hp = max_hp
		invulnerable = true # Nothing stops it on its way down.
		topple(hit != null and hit.by_player(), global_position - fall_dir)
		return
	super.die(hit)


## Tips over away from `from` and breaks apart when it hits the ground.
func topple(by_player: bool, from: Vector3) -> void:
	if _topple >= 0.0:
		return
	if fall_dir != Vector3.ZERO:
		from = global_position - fall_dir
		World.current.fx.dust(global_position, 14, footprint * 1.5, Palette.MIST)
		Sfx.play("rubble", global_position, 2.0, 0.6)
	_topple = 0.0
	_topple_by_player = by_player
	_topple_start = global_transform
	var away := global_position - from
	away.y = 0.0
	if away.length() < 0.1:
		away = Vector3.FORWARD
	_topple_axis = Vector3.UP.cross(away.normalized())
	always_tick = true
	set_process(true)
	felled.emit(self)


func is_falling() -> bool:
	return _topple >= 0.0


## Driven into by the tank itself, as opposed to crashing down or being shot.
static func _rammed(hit: Hit) -> bool:
	return hit != null and hit.kind == Hit.Kind.RAM and hit.source is Tank


## Its neighbour on the string went off.
func light() -> void:
	if dead or _lit >= 0.0:
		return
	_lit = fuse
	always_tick = true
	set_process(true)


func tick(delta: float) -> void:
	if _lit >= 0.0:
		_lit -= World.current.unfrozen(delta)
		if _lit < 0.0:
			die(feat.hit(max_hp, global_position, Vector3.UP))
		return
	if _topple < 0.0:
		return
	delta = World.current.unfrozen(delta)
	_topple += delta
	var time := TOPPLE_TIME * (0.6 if falls else 1.0)
	if fall_dir != Vector3.ZERO:
		time = TOWER_TOPPLE_TIME if footprint > GIANT_REACH else GIANT_TOPPLE_TIME
	var k := minf(_topple / time, 1.0)
	global_basis = Basis(_topple_axis, k * k * PI * 0.5) * _topple_start.basis
	global_position.y = lerpf(_topple_start.origin.y, Course.height_at(_topple_start.origin), k)
	if k >= 1.0:
		var crash := Hit.make(Hit.Kind.RAM, 99999.0, global_position)
		if _topple_by_player:
			crash.source = World.current.player
		if fall_dir != Vector3.ZERO:
			invulnerable = false
			crash.direction = fall_dir
			_crush_under()
		World.current.fx.shockwave(global_position, footprint * 2.5, Palette.MIST, 0.45)
		World.current.shake(0.5, global_position)
		take_hit(crash)


## A fallen giant flattens everything along the line it came down on.
func _crush_under() -> void:
	var world := World.current
	var foot := _topple_start.origin
	var tip := foot + fall_dir * height
	var reach := maxf(GIANT_REACH, footprint + 1.5)
	var near := func(point: Vector3) -> float: return Geometry2D.get_closest_point_to_segment(Vector2(point.x, point.z), Vector2(foot.x, foot.z), Vector2(tip.x, tip.z)).distance_to(Vector2(point.x, point.z))
	var victims := world.enemies.filter(func(enemy: Entity) -> bool: return not enemy.dead and not enemy.flying and near.call(enemy.global_position) < reach + enemy.radius)
	for enemy: Entity in victims:
		feat.strike(enemy, GIANT_DAMAGE * (Feat.HUGE if footprint > GIANT_REACH else 1.0), fall_dir)
	for prop: Prop in world.props.near(foot, tip, reach):
		if prop != self and not prop.dead and prop.fall_dir == Vector3.ZERO and prop.box_size == Vector3.ZERO and near.call(prop.global_position) < reach + prop.footprint:
			var blow := feat.hit(99999.0, prop.global_position, fall_dir)
			blow.kind = Hit.Kind.RAM
			prop.take_hit(blow)
	for i in 6:
		var at := foot.lerp(tip, (i + 0.5) / 6.0)
		at.y = Course.height_at(at)
		world.fx.dust(at, 10, 4.0, Palette.MIST)
		world.fx.debris(at, 4, debris, 8.0, 0.5, fall_dir)
	if footprint > GIANT_REACH or kind == "kapok":
		_leave_rubble(foot, tip)
	world.shake(0.6, tip)
	Sfx.play("blast", tip, 0.0, 0.7)


## A tower block or a giant tree comes to pieces where it lies: heaps of it along its length for the tank to plough through.
func _leave_rubble(foot: Vector3, tip: Vector3) -> void:
	for i in RUBBLE_HEAPS:
		var heap := Prop.new()
		var piece := "trunk_piece" if kind == "kapok" else "city_rubble"
		heap.setup(piece, PropKit.mesh(piece, i % 4), 2.5, 2.2, 10.0)
		heap.crushable = true
		heap.debris = debris
		var at := foot.lerp(tip, (i + 0.5) / RUBBLE_HEAPS) + Vector3(randf_range(-3.0, 3.0), 0.0, randf_range(-3.0, 3.0))
		at.y = maxf(Course.height_at(at), Water.surface_at(at) - 0.6)
		heap.position = at
		heap.rotation.y = randf() * TAU
		World.current.props.add_child(heap)


func hit_test(from: Vector3, to: Vector3, extra_radius := 0.0) -> float:
	if box_size != Vector3.ZERO:
		return box_hit(global_transform, box_size, from, to, extra_radius)
	# Intersect the horizontal cylinder interval with its height interval, including roof entry.
	var base := global_position
	var r := footprint + extra_radius
	var a := Vector2(from.x - base.x, from.z - base.z)
	var d := Vector2(to.x - from.x, to.z - from.z)
	var enter := 0.0
	var leave := 1.0
	var length_squared := d.length_squared()
	if length_squared > 0.00000001:
		var projection := a.dot(d)
		var discriminant := projection * projection - length_squared * (a.length_squared() - r * r)
		if discriminant < 0.0:
			return -1.0
		var root := sqrt(discriminant)
		enter = maxf(enter, (-projection - root) / length_squared)
		leave = minf(leave, (-projection + root) / length_squared)
	elif a.length_squared() > r * r:
		return -1.0
	var dy := to.y - from.y
	if absf(dy) > 0.0001:
		var bottom := (base.y - 0.5 - from.y) / dy
		var top := (base.y + height - from.y) / dy
		enter = maxf(enter, minf(bottom, top))
		leave = minf(leave, maxf(bottom, top))
	elif from.y < base.y - 0.5 or from.y > base.y + height:
		return -1.0
	return enter * from.distance_to(to) if enter <= leave else -1.0


## Segment against a rotated box, including rays entering through the roof or starting inside.
static func box_hit(pose: Transform3D, size: Vector3, from: Vector3, to: Vector3, pad := 0.0) -> float:
	var a := pose.affine_inverse() * from
	var delta := pose.basis.inverse() * (to - from)
	var low := Vector3(-size.x * 0.5, 0, -size.z * 0.5) - Vector3.ONE * pad
	var high := low + size + Vector3.ONE * pad * 2.0
	var enter := 0.0
	var leave := 1.0
	for axis in 3:
		if absf(delta[axis]) < 0.00001:
			if a[axis] < low[axis] or a[axis] > high[axis]:
				return -1.0
		else:
			var first := (low[axis] - a[axis]) / delta[axis]
			var last := (high[axis] - a[axis]) / delta[axis]
			enter = maxf(enter, minf(first, last))
			leave = minf(leave, maxf(first, last))
			if enter > leave:
				return -1.0
	return enter * from.distance_to(to)


## Driven over: one of a squashed hulk left behind, the whole car knocked flying in one wrecked
## piece, or a burst of parts; a crunch of glass and sparks either way, and no explosion.
func _run_over(world: World, push: Vector3) -> void:
	world.fx.sparks(global_position + Vector3.UP * 0.8, push + Vector3.UP, 18, Palette.BUTTER, 12.0)
	world.fx.debris(global_position + Vector3.UP, 6, [Fx.Debris.GLASS, Fx.Debris.PAINT], 9.0, 0.2, push)
	world.fx.dust(global_position, 6, footprint, Palette.OCHRE)
	world.shake(0.2, global_position)
	Sfx.play("rubble", global_position, 2.0, 1.3)
	Sfx.play("impact", global_position, 0.0, 0.7)
	var mesh := get_node("Mesh") as MeshInstance3D
	match randi() % 3:
		0:
			var hulk := MeshInstance3D.new()
			hulk.mesh = mesh.mesh
			hulk.transform = global_transform.scaled_local(Vector3(1.12, 0.28, 1.06))
			world.props.add_child(hulk)
		1:
			Wreck.launch(mesh, global_position + Vector3.UP, footprint, true, push * 16.0 + Vector3.UP * 4.0, false)
		2:
			world.fx.shatter(visual_bounds(), debris, push * 2.0)
	if score > 0:
		world.award(score, global_position, false)
	world.style_event("CRUSH", 6.0)


## A squelch, a puff of spores and flesh bits, and the same shape pressed flat and darkened where
## it grew, as scenery that can no longer be hit.
func _flatten(world: World) -> void:
	var center := global_position + Vector3.UP * height * 0.4
	Sfx.play("squelch", global_position, 0.0, randf_range(0.6, 1.25))
	world.fx.spores(center, 5, footprint)
	world.fx.debris(center, 4, [Fx.Debris.FLESH, Fx.Debris.SPORE], 5.0, 0.25)
	if score > 0:
		world.award(score, global_position, false)
	var stain := MeshInstance3D.new()
	stain.mesh = (get_node("Mesh") as MeshInstance3D).mesh
	stain.material_override = _stain_material
	stain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stain.visibility_range_end = DRAW_DISTANCE
	stain.transform = global_transform.scaled_local(Vector3(1.1, 0.22, 1.1))
	world.props.add_child(stain)


func damage_multiplier(hit: Hit) -> float:
	if glances(hit):
		return 0.0
	if hit.kind == Hit.Kind.FIRE:
		return 3.0 if burnable else 0.3
	return 1.0


func on_death(hit: Hit) -> void:
	var world := World.current
	if springs.is_valid():
		springs.call()
		return
	if rolls:
		Roller.launch(self, hit)
		if score > 0:
			world.award(score, global_position, false)
		return
	if burnable and hit != null and hit.kind == Hit.Kind.FIRE and hit.weapon in Wildfire.ENEMY_FIRE:
		Wildfire.spread(self)
	var center := global_position + Vector3.UP * height * 0.4
	var push := Enemy.kill_push(hit)
	# Rammed at speed, the pieces fly on ahead of the tank like it hit them at 80 km/h. What leaves
	# rubble sheds only some of itself; everything else goes entirely to pieces.
	var rammed := hit != null and hit.kind == Hit.Kind.RAM
	if vehicle and _rammed(hit):
		_run_over(world, push)
		return
	if flattens:
		_flatten(world)
		return
	var style := CollapseStyle.NONE if is_falling() else collapse_style(hit)
	var remains := rubble_mesh != null and not overkilled and style == CollapseStyle.NONE
	if style != CollapseStyle.NONE:
		_collapse(world, hit, style)
	else:
		world.fx.shatter(visual_bounds(), debris, push * (2.0 if rammed else 1.0), 0.35 if remains else 1.0)
	world.fx.dust(global_position, int(clampf(footprint * 3.0, 3, 14)), footprint, Palette.MIST)
	# Whatever breaks catches fire and smokes, a big building for longer and thicker.
	if style in [CollapseStyle.NONE, CollapseStyle.TORN]:
		world.fx.smoke_column(center, footprint * 0.8, [Palette.ASH, Palette.STONE, Palette.DUSK])
		world.fx.burn(global_position, 2.0 + footprint * 1.5, clampf(footprint * 0.45, 0.4, 2.0))
	Sfx.play("rubble" if footprint > 1.5 else "wood", global_position)
	if footprint > 2.5:
		world.shake(0.25, global_position)
	for piece in supports:
		if not is_instance_valid(piece) or piece.dead:
			continue
		if piece.fuse > 0.0:
			piece.light()
		elif _rammed(hit):
			# Rammed, the whole stack goes up at once instead of waiting to fall.
			piece.take_hit(hit)
		else:
			# Knocked out from one side, what it held falls away from the blow.
			piece.topple(hit != null and hit.by_player(), piece.global_position - push * 5.0 if push != Vector3.ZERO else global_position)
	if explosive and feat != null:
		feat.burst(center, blast_size)
		if _rammed(hit):
			world.player.take_hit(Hit.make(Hit.Kind.BLAST, CONTACT_DAMAGE, center, Vector3.UP))
	elif explosive:
		# Wrecks the player sets off only hurt enemies; stray enemy fire makes them dangerous to everyone.
		var by_player := hit != null and hit.by_player()
		# Chain blasts carry this prop as their source so kills count as collateral.
		var chain := Hit.new()
		chain.source = self if by_player else null
		world.blast(center, blast_size, 45.0 + blast_size * 4.0, Team.PLAYER if by_player else Team.NEUTRAL, chain, self, [Palette.WHITE, Palette.AMBER, Palette.HOT, Palette.INK], push * 0.5)
		world.fx.smoke_column(center, blast_size * 0.6, [Palette.DUSK, Palette.INK, Palette.SLATE])
		world.fx.burn(global_position, 4.0 + blast_size, 0.8)
	if score > 0:
		world.award(score, global_position, false)
	if hit != null and hit.by_player():
		world.style_event("DEMOLITION", 4.0 + footprint * 3.0)
		if rammed and footprint > 2.5:
			# Bulldozed buildings go up in a cloud of plaster.
			world.fx.dust(global_position + Vector3.UP, 16, footprint * 1.2, Palette.MIST)
	if fungal:
		world.fx.spores(center, int(5 + footprint * 3), footprint)
		world.fx.debris(center, int(3 + footprint * 2), [Fx.Debris.FLESH, Fx.Debris.SPORE], 7.0, 0.3)
		Sfx.play("squelch", global_position, 0.0, randf_range(0.7, 1.0))
	elif burnable and hit and hit.incendiary:
		world.fx.spores(center, 10, footprint)
	if remains:
		# Leave a rubble pile behind instead of vanishing.
		var rubble := MeshInstance3D.new()
		rubble.mesh = rubble_mesh
		rubble.transform = global_transform
		world.props.add_child(rubble)


## Scenery takes no white hit flash: only units flash when struck.
func flash() -> void:
	pass
