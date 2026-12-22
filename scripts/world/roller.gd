class_name Roller
extends Node3D
## Something round and heavy the tank has set rolling: a wrapped silage bale, a gas sphere, a felled log. It runs along
## the road ahead of the tank, faster downhill, hops off crests, bounces off the verge, leans toward whatever stands in
## its way and bowls it over. It moves in the road's frame, so it takes the bends.

## kind -> its size and how it ends: `half` is how far it reaches to each side.
const KINDS := {
	"silage": {"radius": 1.9, "half": 1.9, "explodes": 0.0},
	"gas_sphere": {"radius": 3.4, "half": 3.4, "explodes": 13.0},
	"log": {"radius": SwingLogs.RADIUS, "half": SwingLogs.LENGTH * 0.5, "explodes": 0.0},
}
const DAMAGE := 400.0
const RAM_SPEED := 1.6 ## A ram sends it off at this many times the tank's own speed.
const SHOT_SPEED := 52.0 ## A main-gun round or a blast.
const NUDGE_SPEED := 34.0 ## Anything lighter.
const TOP_SPEED := 68.0
const STOP_SPEED := 9.0
const DRAG := 3.0
const DOWNHILL := 24.0 ## Acceleration down a slope, per unit of gradient.
const GRAVITY := 26.0
const BOUNCE := 0.4
const SEEK_RANGE := 80.0 ## It leans toward a target this far ahead...
const SEEK_WIDTH := 13.0 ## ...and this far to the side...
const SEEK := 26.0 ## ...by this much sideways acceleration.
const SMASH_LOSS := 0.75 ## Speed left after going through a solid building.
const LIFE := 9.0 ## Seconds it rolls at most; a prop's "life" meta says otherwise.
const PIN_REACH := 4.6 ## A small body sent flying knocks over the small ones this near it...
const PIN_DELAY := 0.07 ## ...a moment later, and they the ones near them.
const PIN_HP := 90.0
const KICK_COOLDOWN := 0.4

var kind := "silage"
var at := Vector2.ZERO ## Road distance and lateral offset.
var speed := Vector2.ZERO ## Along the road and across it.
var feat := Feat.of("roller")
var life := LIFE
var _shape: Dictionary
var _y := 0.0
var _vy := 0.0
var _ground := 0.0
var _age := 0.0
var _kicked := 0.0
var _dust := 0.0
var _spin := Node3D.new()
var _struck := {} ## Enemies it has already hit, by instance id.
var _pins: Array[Dictionary] = [] ## Bodies about to be knocked over by a flying neighbour: {enemy, left, push}.


## Sets the resting prop's own ball rolling the way `hit` pushed it.
static func launch(prop: Prop, hit: Hit) -> Roller:
	var roller := loose(prop.kind, prop.get_node("Mesh") as MeshInstance3D, Vector2.ZERO)
	roller.life = prop.get_meta("life", LIFE)
	roller._push(hit)
	return roller


## Lets `mesh`, a body of this `kind` resting on its own origin, go at `pace` along and across the road.
static func loose(kind: String, mesh: MeshInstance3D, pace: Vector2) -> Roller:
	var roller := Roller.new()
	roller.kind = kind
	roller._shape = KINDS[kind]
	roller.speed = pace
	World.current.add_child(roller)
	var pose := mesh.global_transform
	roller.at = Course.to_course(pose.origin)
	roller._ground = Course.height(roller.at.x, roller.at.y)
	roller._y = maxf(pose.origin.y, roller._ground)
	roller.global_position = Course.to_world(roller.at.x, roller.at.y, roller._y + roller._shape.radius)
	roller.add_child(roller._spin)
	mesh.reparent(roller._spin, false)
	mesh.transform = Transform3D(Basis(), Vector3.DOWN * float(roller._shape.radius))
	mesh.visibility_range_end = 0.0
	roller._spin.basis = Basis(Vector3.UP, roller._yaw()).inverse() * pose.basis
	return roller


func _yaw() -> float:
	return Course.yaw_at(at.x)


## How fast and which way a blow sends it off. A ram strikes it like a cue ball: off-centre contact sends it aside.
func _push(hit: Hit) -> void:
	var pace := NUDGE_SPEED
	var along := Vector2(1.0, 0.0)
	if hit != null:
		var direction := Vector3(hit.direction.x, 0.0, hit.direction.z)
		if direction.length_squared() > 0.001:
			direction = direction.normalized()
			along = Vector2(direction.dot(Course.forward(at.x)), direction.dot(Course.right(at.x)))
		if hit.source is Tank and hit.kind == Hit.Kind.RAM:
			var tank := hit.source as Tank
			pace = maxf((World.current.rail.speed + tank.local_velocity.y) * RAM_SPEED, NUDGE_SPEED)
			along.y += clampf((at.y - tank.course_u) / (Tank.HULL_RADIUS + float(_shape.half)), -1.0, 1.0) * 0.18
		elif hit.weapon == "roller":
			pace = maxf(hit.speed, NUDGE_SPEED)
		elif hit.kind in [Hit.Kind.SHELL, Hit.Kind.BLAST]:
			pace = SHOT_SPEED
	along.x = maxf(along.x, 0.4) # Whatever hits it, it goes on up the road.
	speed = along.normalized() * minf(pace, TOP_SPEED)
	_vy = 3.0
	_kicked = KICK_COOLDOWN
	var world := World.current
	world.fx.dust(global_position, 10, 2.5, Palette.STRAW)
	world.fx.impact_star(global_position, 3.0, Palette.WHITE)
	world.shake(0.3, global_position)
	Sfx.play("impact", global_position, 2.0, 0.6)


func _process(delta: float) -> void:
	delta = World.current.unfrozen(delta)
	_age += delta
	_kicked -= delta
	var radius: float = _shape.radius
	_steer(delta)
	var next := at + speed * delta
	var limit := Course.stage.roll_limit(next.x, _shape.half)
	if absf(next.y) > limit and signf(speed.y) == signf(next.y):
		speed.y *= -0.55
		next.y = clampf(next.y, -limit, limit)
	var ground := Course.height(next.x, next.y)
	_fall(delta, ground)
	var slope := (Course.height(next.x + 1.5, next.y) - Course.height(next.x - 1.5, next.y)) / 3.0
	if _y <= ground + 0.05:
		speed.x = clampf(speed.x - (DOWNHILL * slope + DRAG) * delta, 0.0, TOP_SPEED)
	at = next
	_ground = ground
	global_position = Course.to_world(at.x, at.y, _y + radius)
	rotation.y = _yaw()
	_spin.basis = (Basis(Vector3.RIGHT, -speed.x * delta / radius) * Basis(Vector3.BACK, -speed.y * delta / radius) * _spin.basis).orthonormalized()
	_dust -= delta
	if _dust <= 0.0 and _y <= ground + 0.3:
		_dust = 0.05
		World.current.fx.dust(Vector3(global_position.x, _y + 0.2, global_position.z), 2, 1.4, Palette.STRAW)
	_topple_pins(delta)
	_bowl()
	_smash()
	_kick()
	if not _pins.is_empty():
		return
	if speed.x < STOP_SPEED or _age > life or at.x < World.current.rail.d - 40.0:
		burst()


## Carried over the ground: it leaves a crest that drops away and bounces where it comes down.
func _fall(delta: float, ground: float) -> void:
	_vy -= GRAVITY * delta
	_y += _vy * delta
	if _y > ground:
		return
	var climb := clampf((ground - _ground) / maxf(delta, 0.0001), -30.0, 12.0)
	if _vy < climb - 6.0:
		_vy = climb + (climb - _vy) * BOUNCE
		var foot := Course.to_world(at.x, at.y, ground)
		World.current.fx.dust(foot, 12, 3.0, Palette.STRAW)
		World.current.shake(0.2, foot)
		Sfx.play("impact", foot, 0.0, 0.7)
	else:
		_vy = climb
	_y = ground


## Leans toward the nearest thing worth hitting ahead of it.
func _steer(delta: float) -> void:
	var best := INF
	var aside := 0.0
	for enemy in World.current.enemies:
		if enemy.flying or enemy.dead or _struck.has(enemy.get_instance_id()):
			continue
		var c := Course.to_course(enemy.global_position)
		var ahead := c.x - at.x
		if ahead > 2.0 and ahead < SEEK_RANGE and absf(c.y - at.y) < SEEK_WIDTH and ahead < best:
			best = ahead
			aside = c.y - at.y
	if best == INF:
		return
	var wanted := clampf(aside / maxf(best / maxf(speed.x, 1.0), 0.15), -16.0, 16.0)
	speed.y = move_toward(speed.y, wanted, SEEK * delta)


func _direction() -> Vector3:
	return (Course.forward(at.x) * speed.x + Course.right(at.x) * speed.y).normalized()


func _bowl() -> void:
	for enemy: Entity in World.current.enemies.duplicate():
		if enemy.dead or _struck.has(enemy.get_instance_id()):
			continue
		var to := enemy.hit_center() - global_position
		if absf(to.y) > float(_shape.radius) + enemy.radius:
			continue
		var right := Course.right(at.x)
		var side := maxf(absf(to.dot(right)) - (float(_shape.half) - float(_shape.radius)), 0.0)
		if Vector2(side, to.dot(Course.forward(at.x))).length() > float(_shape.radius) + enemy.radius:
			continue
		_struck[enemy.get_instance_id()] = true
		_knock(enemy, _direction())
		World.current.fx.impact_star(enemy.hit_center(), 3.0, Palette.WHITE)
		Sfx.play("impact", global_position, 0.0, 1.1)
		if not enemy.dead:
			burst() # Too big to bowl over.
			return


func _knock(enemy: Entity, push: Vector3) -> void:
	var from := enemy.global_position
	feat.strike(enemy, DAMAGE, push)
	if not enemy.dead or enemy.max_hp > PIN_HP:
		return
	for other: Entity in World.current.enemies:
		if other.dead or other.flying or other.max_hp > PIN_HP or _struck.has(other.get_instance_id()) or other.global_position.distance_to(from) > PIN_REACH + other.radius:
			continue
		_struck[other.get_instance_id()] = true
		_pins.append({"enemy": weakref(other), "left": PIN_DELAY, "push": (other.global_position - from).normalized() + push})


func _topple_pins(delta: float) -> void:
	for pin: Dictionary in _pins.duplicate():
		pin.left -= delta
		if pin.left > 0.0:
			continue
		_pins.erase(pin)
		var enemy := (pin.enemy as WeakRef).get_ref() as Entity
		if enemy != null and not enemy.dead:
			_knock(enemy, (pin.push as Vector3).normalized())


func _smash() -> void:
	for prop: Prop in World.current.props.in_radius(global_position, float(_shape.half)):
		if prop.is_falling() or prop.global_position.y > _y + 3.0:
			continue
		if prop.box_size != Vector3.ZERO or prop.min_charge > 0:
			burst()
			return
		# Another ball goes off the way the contact points, like the next one on a billiard table.
		var push := (_direction() + (prop.global_position - global_position).normalized()).normalized() if prop.rolls else _direction()
		var blow := feat.hit(99999.0, prop.global_position, push)
		blow.kind = Hit.Kind.RAM
		blow.speed = speed.x
		prop.take_hit(blow)
		if prop.hard:
			speed.x *= SMASH_LOSS


## The tank catching up with it knocks it on again.
func _kick() -> void:
	var tank := World.current.player
	if _kicked > 0.0 or tank == null or tank.airborne:
		return
	var c := Course.to_course(tank.global_position)
	if absf(c.x - at.x) > Tank.HULL_RADIUS + float(_shape.radius) or absf(c.y - at.y) > Tank.HULL_RADIUS + float(_shape.half):
		return
	var ram := Hit.make(Hit.Kind.RAM, 0.0, global_position, tank.travel_direction())
	ram.source = tank
	_push(ram)


func burst() -> void:
	if is_queued_for_deletion():
		return
	queue_free()
	var world := World.current
	var box := AABB(global_position - Vector3.ONE * float(_shape.radius), Vector3.ONE * float(_shape.radius) * 2.0)
	if float(_shape.explodes) > 0.0:
		for enemy: Entity in world.enemies.duplicate():
			if not enemy.dead and enemy.hit_center().distance_to(global_position) < float(_shape.explodes) + enemy.radius:
				feat.strike(enemy, DAMAGE, (enemy.hit_center() - global_position).normalized())
		world.blast(global_position, _shape.explodes, 260.0, Entity.Team.PLAYER, feat.hit(0.0, global_position, _direction()))
		world.fx.smoke_column(global_position, float(_shape.explodes) * 0.5, [Palette.DUSK, Palette.INK, Palette.SLATE])
		return
	world.fx.shatter(box, [Fx.Debris.WOOD] if kind == "log" else [Fx.Debris.STRAW, Fx.Debris.VINYL], _direction())
	world.fx.dust(global_position, 14, 3.0, Palette.STRAW)
	Sfx.play("rubble", global_position, 0.0, 1.2)
