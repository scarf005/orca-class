class_name Washout
extends Node3D
## What a breached gate, a loosened slope or burning fuel lets go: a wall of water, sand or flame that pours along one
## strip of the ground beside or across the road, takes every ground enemy on it and drains or burns away. The tank stands clear of it or rides
## it out: it only ever harms the other side.

const SPEED := 46.0
const SLICE := 5.0 ## Length of one piece of the surface.
const BODY := 26.0 ## How far behind the front something still gets swept up.
const FAN := 22.0 ## Metres over which it spreads from the breach to its full width.
const DAMAGE := 500.0
const STAY := 2.2 ## Seconds it lies there after the front has run out...
const DRAIN := 1.6 ## ...and takes to sink away.
const LOOKS := {
	"water": {"body": Palette.CYAN, "crest": Palette.WHITE, "spray": Palette.CREAM, "tall": 1.7},
	"sand": {"body": Color(0.62, 0.38, 0.27), "crest": Color(0.86, 0.6, 0.36), "spray": Palette.OCHRE, "tall": 3.6},
	"fire": {"body": Palette.INK, "crest": Palette.AMBER, "spray": Palette.HOT, "tall": 2.6},
}

var from := Vector2.ZERO ## Where it breaks out (road distance, lateral offset).
var flow := Vector2(1.0, 0.0) ## Which way it runs, in the same frame.
var half := 24.0 ## Half its width once it has spread.
var length := 130.0
var depth := 1.6
var look := "water"
var front := 0.0
var feat: Feat
var _slices: Array[MeshInstance3D] = []
var _crest: MeshInstance3D
var _spray := 0.0
var _done := 0.0


## `plan` holds the fields above; they are in the road's frame.
static func release(plan: Dictionary) -> Washout:
	var washout := Washout.new()
	for key: String in plan:
		washout.set(key, plan[key])
	World.current.add_child(washout)
	return washout


func _ready() -> void:
	feat = Feat.of("wildfire" if look == "fire" else "washout")
	var s := 0.0
	while s < length:
		var slice := MeshInstance3D.new()
		slice.mesh = _slice_mesh(s)
		slice.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		slice.visible = false
		add_child(slice)
		_slices.append(slice)
		s += SLICE
	_crest = MeshInstance3D.new()
	_crest.mesh = _crest_mesh()
	_crest.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_crest)
	var mouth := _world(0.0, 0.0)
	World.current.shake(0.6, mouth)
	Sfx.play("roar", mouth, 4.0, 1.2 if look == "fire" else 0.6)
	Sfx.play("blast", mouth, 0.0, 0.6)
	_place_crest()


func _process(delta: float) -> void:
	if front < length:
		front = minf(front + SPEED * delta, length)
		for i in _slices.size():
			_slices[i].visible = i * SLICE < front
		_place_crest()
		_throw_spray(delta)
		_sweep()
		return
	_crest.visible = false
	_done += delta
	if look == "fire":
		_smoulder(delta)
	if _done > STAY:
		var k := (_done - STAY) / DRAIN
		position.y = -depth * 1.4 * k
		if k >= 1.0:
			queue_free()


## Half its width `s` metres from the breach.
func _spread(s: float) -> float:
	return lerpf(3.5, half, smoothstep(0.0, FAN, s))


func _course(s: float, across: float) -> Vector2:
	return from + flow * s + Vector2(-flow.y, flow.x) * across


func _world(s: float, across: float) -> Vector3:
	var c := _course(s, across)
	return Course.ground_at(c.x, c.y)


## The level it lies at `s` metres out: the lowest ground across it, filled up.
func _level(s: float) -> float:
	var low := INF
	for k in 5:
		low = minf(low, _world(s, _spread(s) * (k - 2) * 0.45).y)
	return low + depth


func _slice_mesh(s: float) -> Mesh:
	var b := LowPoly.new()
	var colors: Dictionary = LOOKS[look]
	var columns := 8
	for i in columns:
		var corners: Array[Vector3] = []
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			var along := s + corner.y * SLICE
			var across := _spread(along) * ((i + corner.x) / columns * 2.0 - 1.0)
			var p := _world(along, across)
			p.y = maxf(_level(along), p.y - 0.3) + sin(along * 0.7 + across * 0.5) * 0.12
			corners.append(p)
		var foam := fposmod(sin(s * 12.99 + i * 78.2) * 43758.5, 1.0)
		var tint := (colors.body as Color).lerp(colors.crest, 0.55 if foam < 0.3 else 0.12)
		if look == "fire": # Charred ground.
			tint = Palette.INK.lerp(Palette.DUSK, foam * 0.6)
		b.quad(corners[0], corners[1], corners[2], corners[3], tint, Vector3.UP)
	return b.mesh()


## The breaking front in its own frame: it travels toward -Z.
func _crest_mesh() -> Mesh:
	var b := LowPoly.new()
	var colors: Dictionary = LOOKS[look]
	if look == "fire":
		return _flame_mesh(b)
	var pieces := 14
	for i in pieces:
		var x0 := (float(i) / pieces * 2.0 - 1.0)
		var x1 := (float(i + 1) / pieces * 2.0 - 1.0)
		var bow := func(x: float) -> float: return x * x * 0.35
		var tall := func(k: int) -> float: return depth * float(colors.tall) * (1.0 + 0.3 * sin(k * 2.4))
		var toe := 0.12
		var a := Vector3(x0, 0.0, bow.call(x0) - toe)
		var c := Vector3(x1, 0.0, bow.call(x1) - toe)
		var top_a := Vector3(x0, tall.call(i), bow.call(x0))
		var top_c := Vector3(x1, tall.call(i + 1), bow.call(x1))
		b.quad(a, c, top_c, top_a, colors.crest, Vector3(0, 0.3, -1))
		b.quad(top_a, top_c, Vector3(x1, depth * 0.6, bow.call(x1) + 0.4), Vector3(x0, depth * 0.6, bow.call(x0) + 0.4), colors.body, Vector3(0, 1, 0.4))
	return b.mesh()


## A wall of fire: ragged tongues in three depths, the hottest and lowest nearest the tank behind it.
func _flame_mesh(b: LowPoly) -> Mesh:
	b.glow = true
	for layer: Array in [[Palette.HOT.lerp(Palette.AMBER, 0.3), 13.0, 0.0, 15], [Palette.AMBER, 9.0, 0.12, 18], [Palette.BUTTER, 5.0, 0.24, 22]]:
		var count: int = layer[3]
		for i in count:
			var x := (i + 0.5) / count * 2.0 - 1.0
			var tall := float(layer[1]) * (0.7 + 0.45 * absf(sin(i * 2.7 + float(layer[1]))))
			var wide := 1.5 / count
			var back := x * x * 0.35 + float(layer[2])
			var foot_a := Vector3(x - wide, -0.4, back)
			var foot_b := Vector3(x + wide, -0.4, back)
			var waist := 0.35 * tall
			b.quad(foot_a, foot_b, Vector3(x + wide * 0.85, waist, back), Vector3(x - wide * 0.85, waist, back), layer[0], Vector3.BACK)
			b.tri(Vector3(x - wide * 0.85, waist, back), Vector3(x + wide * 0.85, waist, back), Vector3(x + wide * 0.5 * sin(i * 1.9), tall, back + 0.05), layer[0], Vector3.BACK)
	return b.mesh()


func _place_crest() -> void:
	var here := _world(front, 0.0)
	var ahead := _world(front + 1.0, 0.0)
	var direction := Vector3(ahead.x - here.x, 0.0, ahead.z - here.z)
	var width := _spread(front)
	_crest.global_transform = Transform3D(Basis.looking_at(direction, Vector3.UP).scaled_local(Vector3(width, 1.0 + 0.18 * sin(front * 1.3) if look == "fire" else 1.0, width)), Vector3(here.x, _level(front) - depth, here.z))


func _throw_spray(delta: float) -> void:
	_spray -= delta
	if _spray > 0.0:
		return
	_spray = 0.05
	var fx := World.current.fx
	for i in 3:
		var p := _world(front, _spread(front) * randf_range(-1.0, 1.0))
		p.y = _level(front) + randf_range(0.0, depth)
		if look == "water":
			fx.splash(p, 1.6, p.y, false)
		elif look == "fire":
			for k in 2:
				fx.tongue(p + Vector3(randf_range(-3.0, 3.0), 0.0, randf_range(-3.0, 3.0)), randf_range(4.0, 8.0), randf(), Vector3.ZERO)
			fx.smoke_puff(p + Vector3.UP * depth * 4.0, 2.6)
			fx.embers(p, 2, 4.0)
		else:
			fx.dust(p, 5, 7.0, LOOKS[look].spray)
			fx.dust(p + Vector3.UP * depth * 2.0, 3, 5.0, Palette.STRAW)


## Flames go on licking over what it has burnt.
func _smoulder(delta: float) -> void:
	_spray -= delta
	if _spray > 0.0 or _done > STAY:
		return
	_spray = 0.05
	for i in 5:
		var s := randf() * length
		World.current.fx.tongue(_world(s, _spread(s) * randf_range(-1.0, 1.0)), randf_range(2.5, 6.0) * (1.0 - _done / STAY), randf(), Vector3.ZERO)


## Cars, signs and barricades in its way go along; fire takes whatever burns.
func _sweep_props() -> void:
	var push := (_world(front + 6.0, 0.0) - _world(front, 0.0)).normalized()
	var width := _spread(front)
	for across: float in [-0.6, 0.0, 0.6]:
		for prop: Prop in World.current.props.in_radius(_world(front, width * across), width * 0.4):
			if (prop.burnable if look == "fire" else prop.crushable or prop.vehicle) and not prop.hard and not prop.dead and prop.feat == null:
				var blow := feat.hit(DAMAGE, prop.global_position, push)
				if look != "fire":
					blow.kind = Hit.Kind.RAM
				blow.speed = SPEED
				prop.take_hit(blow)


func _sweep() -> void:
	_sweep_props()
	for enemy: Entity in World.current.enemies.duplicate():
		if enemy.dead or enemy.flying:
			continue
		var c := Course.to_course(enemy.global_position) - from
		var along := c.dot(flow)
		if along > front + enemy.radius or along < front - BODY or absf(c.dot(Vector2(-flow.y, flow.x))) > _spread(along) + enemy.radius:
			continue
		if enemy.global_position.y > _level(clampf(along, 0.0, length)) + 1.0:
			continue
		var there := _world(front + 6.0, 0.0) - _world(front, 0.0)
		feat.strike(enemy, DAMAGE, Vector3(there.x, 0.0, there.z).normalized())
