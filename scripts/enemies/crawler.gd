class_name Crawler
extends Enemy
## A zombie ant: a fungus has filled its abdomen into a balloon that it carries over its back. Scuttles at the tank,
## leaps the last stretch, then the balloon swells and bursts into a spore cloud. Burning or crushing it first stops
## the burst.

enum State { RUN, LEAP, SWELL }

const RUN_SPEED := 10.0
const SWELL_TIME := 0.75
const HIPS := {"front": Vector3(0.22, 0.80, -0.52), "mid": Vector3(0.22, 0.78, -0.24), "rear": Vector3(0.18, 0.78, 0.08)}
const WAIST := Vector3(0, 0.82, 0.60) ## Where the balloon hangs on the body and swells from.
const BELLY := 0.36 ## How far it sinks onto its belly to sleep.
const STRIDE := 0.42 ## How far a leg swings fore and aft, radians.

var state := State.RUN
var _state_time := 0.0
var _leap_velocity := Vector3.ZERO
var _legs: Array[Node3D] = [] ## Left then right of each pair, front to rear.
var _body: MeshInstance3D
var _balloon: MeshInstance3D
var _phase := randf() * TAU
var _fill := randf_range(0.85, 1.2) ## How full its balloon is: no two of a pack are quite alike.


func _init() -> void:
	super()
	max_hp = 8.0
	hp = 8.0
	radius = 1.0
	blast_size = 1.0
	center_height = 1.0
	stabbable = true
	score = 120
	debris = [Fx.Debris.FLESH, Fx.Debris.SPORE]
	weakness = {Hit.Kind.FIRE: 3.0, Hit.Kind.BLAST: 1.3, Hit.Kind.TAIL: 2.0}


func build() -> void:
	_body = _part("body", Vector3.ZERO)
	_balloon = _part("gaster", WAIST)
	for pair: String in HIPS:
		for side: float in [-1.0, 1.0]:
			_legs.append(_part("leg_%s_%s" % [pair, "left" if side < 0.0 else "right"], HIPS[pair] * Vector3(side, 1.0, 1.0)))
	_balloon.scale = Vector3.ONE * _fill
	_balloon.rotation.z = randf_range(-0.2, 0.2)
	global_position.y = Course.height_at(global_position)


func _part(part: String, at: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = ActorMeshes.mesh("crawler", part)
	node.position = at
	model.add_child(node)
	return node


## An ant's gait: the front and rear legs of one side step together with the middle leg of the other.
func _scuttle() -> void:
	for i in _legs.size():
		var side := -1.0 if i % 2 == 0 else 1.0
		var step := age * 22.0 + _phase + (PI if (i / 2 + i) % 2 == 0 else 0.0)
		_legs[i].rotation = Vector3(0.0, cos(step) * STRIDE * side, maxf(sin(step), 0.0) * 0.35 * side)
	_balloon.rotation.x = sin(age * 11.0 + _phase) * 0.09


## Asleep it lies on its belly with its legs drawn up and the balloon breathing.
func _doze() -> void:
	model.position.y = -BELLY
	for i in _legs.size():
		_legs[i].rotation.z = 0.32 * (-1.0 if i % 2 == 0 else 1.0)
	_balloon.scale = Vector3.ONE * (_fill + 0.09 * sin(age * 2.6 + _phase))
	super()


func _rouse() -> void:
	model.position.y = 0.0
	super()


func behave(delta: float) -> void:
	_state_time += delta
	var tank := player()
	if tank == null:
		return
	var to_tank := tank.global_position - global_position
	to_tank.y = 0.0
	var distance := to_tank.length()
	match state:
		State.RUN:
			if is_staggered():
				return
			var dir := to_tank.normalized()
			# Aim a little ahead of the tank; it keeps scrolling forward.
			var lead := tank.global_position + tank.velocity * 0.6 - global_position
			lead.y = 0.0
			dir = lead.normalized()
			dir = dir.rotated(Vector3.UP, sin(age * 5.0 + _phase) * 0.35)
			global_position += dir * RUN_SPEED * delta
			global_position.y = Course.height_at(global_position)
			model.rotation.y = atan2(-dir.x, -dir.z)
			_scuttle()
			if distance < 13.0 and distance > 6.0 and randf() < delta * 1.5:
				_leap(tank)
			elif distance < 5.5:
				_start_swell()
			if distance < tank.radius + 0.9 and tank.velocity.length() > 3.0:
				# Crushed under the tracks.
				die(Hit.make(Hit.Kind.RAM, 999.0, global_position))
		State.LEAP:
			_leap_velocity.y -= 24.0 * delta
			global_position += _leap_velocity * delta
			var ground := Course.height_at(global_position)
			if global_position.y <= ground:
				global_position.y = ground
				World.current.fx.dust(global_position, 4, 1.0, Palette.OCHRE)
				_start_swell()
		State.SWELL:
			var k := _state_time / (SWELL_TIME * Game.telegraph_scale())
			_balloon.scale = Vector3.ONE * (_fill + k * 1.1 + sin(_state_time * 40.0) * 0.08)
			_balloon.rotation.x = -0.3 * k # It rears the balloon up over its head.
			if fmod(_state_time, 0.14) < 0.07:
				flash()
			if is_staggered() and burning <= 0.0:
				_state_time = 0.0
				state = State.RUN
				_balloon.scale = Vector3.ONE * _fill
			elif _state_time >= SWELL_TIME * Game.telegraph_scale():
				_burst()


func _leap(tank: Tank) -> void:
	state = State.LEAP
	_state_time = 0.0
	var target := tank.global_position + tank.velocity * 0.7
	var time := 0.7
	_leap_velocity = (target - global_position) / time
	_leap_velocity.y = 0.5 * 24.0 * time
	Sfx.play("squelch", global_position, -4.0, 1.3)


func _start_swell() -> void:
	state = State.SWELL
	_state_time = 0.0
	if Game.difficulty == Game.Difficulty.HARD:
		World.current.fx.marker(hit_center(), 7.0, SWELL_TIME, Palette.FUNGUS)
	Sfx.play("squelch", global_position, 0.0, 0.8)


func _burst() -> void:
	var world := World.current
	var center := hit_center()
	world.fx.spores(center, 24, 2.5)
	world.fx.shockwave(center, 5.0, Palette.FUNGUS)
	Sfx.play("spore", center)
	var tank := player()
	if Game.difficulty == Game.Difficulty.HARD and tank:
		for side in [-1.0, 0.0, 1.0]:
			var shot := fire_at("orb", center, tank.hit_center() + tank.global_basis.x * side * 5.0, 24.0, 8.0, Palette.FUNGUS)
			shot.hit.kind = Hit.Kind.SPORE
			shot.interceptable = true
	if tank and tank.hit_center().distance_to(center) < 4.5:
		var hit := Hit.make(Hit.Kind.SPORE, 12.0, center, (tank.global_position - center).normalized())
		hit.source = self
		tank.take_hit(hit)
	Hazard.spawn(center, 3.2, 2.2, 6.0)
	despawn()


func on_death(hit: Hit) -> void:
	soft_death(hit) # Killed before bursting: a harmless puff, and it scores.
