class_name SwingLogs
extends Node3D
## A jungle man-trap: two felled trunks hung by vines from the canopy and hauled up to either side of the road. Hit
## either and both swing down, clap together on whatever stands between them, tear loose and go rolling up the road.

const PIVOT := 17.0 ## Height of the boughs the vines hang from.
const VINE := 14.9
const LENGTH := 9.0
const RADIUS := 1.6
const COCKED := deg_to_rad(66.0) ## How far out they are hauled.
const PULL := 34.0 ## They come down harder than they would by their own weight.
const DAMAGE := 700.0
const CRUSH := Vector2(5.5, 7.0) ## Along and across the road, how much the clap itself flattens.
const HANG := 0.12 ## Seconds they stay pressed together before the vines tear.
const ROLL := 34.0 ## Speed they go rolling off at...
const ROLL_LIFE := 3.0 ## ...and for how long.
const NEXT := 0.34 ## Seconds until the next trap on the same line goes.

var d := 0.0
var then := Callable() ## Springs the next trap on the line.
var feat := Feat.of("swing")
var _angle := COCKED
var _swing := 0.0
var _age := 0.0
var _clapped := -1.0
var _logs: Array[MeshInstance3D] = []
var _vines: Array[MeshInstance3D] = []


## Where the log on `side` hangs at `angle` out from the clap: (lateral offset, height above the road) of its middle.
static func hang(side: float, angle: float) -> Vector2:
	return Vector2(side * (LENGTH * 0.5 + sin(angle) * VINE), PIVOT - cos(angle) * VINE)


## Springs the trap across the road at `at`.
static func spring(at: float, next: Callable) -> SwingLogs:
	var trap := SwingLogs.new()
	trap.d = at
	trap.then = next
	World.current.add_child(trap)
	return trap


func _ready() -> void:
	global_transform = Transform3D(Basis(Vector3.UP, Course.yaw_at(d)), Course.ground_at(d, 0.0))
	for side: float in [-1.0, 1.0]:
		var log := MeshInstance3D.new()
		log.mesh = PropKit.mesh("trap_log", 0 if side < 0.0 else 1)
		add_child(log)
		_logs.append(log)
		var vine := MeshInstance3D.new()
		vine.mesh = PropKit.mesh("log_vines", 0)
		vine.position = Vector3(side * LENGTH * 0.5, PIVOT, 0.0)
		add_child(vine)
		_vines.append(vine)
	_pose()
	Sfx.play("wood", global_position + Vector3.UP * 8.0, 4.0, 0.5)


func _pose() -> void:
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var at := hang(side, _angle)
		_logs[i].position = Vector3(at.x, at.y - RADIUS, 0.0)
		_vines[i].rotation.z = side * _angle


func _process(delta: float) -> void:
	delta = World.current.unfrozen(delta)
	_age += delta
	if _age >= NEXT and then.is_valid():
		then.call()
		then = Callable()
	if _clapped >= 0.0:
		_clapped += delta
		if _clapped >= HANG and not _logs.is_empty():
			_tear_loose()
		if _clapped >= NEXT and not then.is_valid():
			queue_free()
		return
	_swing += PULL / VINE * sin(_angle) * delta
	_angle = maxf(_angle - _swing * delta, 0.0)
	_pose()
	_sweep()
	if _angle <= 0.0:
		_clap()


## Everything the noses meet on their way in goes along with them.
func _sweep() -> void:
	for enemy: Entity in World.current.enemies.duplicate():
		if enemy.dead:
			continue
		var at := to_local(enemy.hit_center())
		var log := hang(signf(at.x), _angle)
		if absf(at.z) < RADIUS + enemy.radius and absf(at.x - log.x) < LENGTH * 0.5 + enemy.radius and absf(at.y - log.y) < RADIUS + enemy.radius:
			feat.strike(enemy, DAMAGE, global_basis * Vector3(-signf(at.x), 0.3, 0.0))


func _clap() -> void:
	_clapped = 0.0
	var world := World.current
	var middle := global_position + Vector3.UP * (PIVOT - VINE)
	for enemy: Entity in world.enemies.duplicate():
		var at := to_local(enemy.hit_center())
		if not enemy.dead and absf(at.z) < CRUSH.x + enemy.radius and absf(at.x) < CRUSH.y + enemy.radius and at.y < PIVOT * 0.5:
			feat.strike(enemy, DAMAGE, (global_basis * Vector3(at.x, 2.5, at.z)).normalized())
	world.fx.impact_star(middle, 9.0, Palette.WHITE)
	world.fx.shockwave(global_position + Vector3.UP * 0.4, 12.0, Palette.CREAM, 0.4)
	world.fx.dust(global_position, 26, 6.0, Palette.STRAW)
	world.fx.debris(middle, 14, [Fx.Debris.WOOD, Fx.Debris.FOLIAGE], 9.0, 0.5)
	world.shake(0.8, middle)
	Sfx.play("blast", middle, 2.0, 1.3)
	Sfx.play("wood", middle, 6.0, 0.7)


## The vines snap and the logs drop and roll off up the road side by side.
func _tear_loose() -> void:
	for log in _logs:
		var roller := Roller.loose("log", log, Vector2(ROLL, 0.0))
		roller.life = ROLL_LIFE
	_logs.clear()
	for vine in _vines:
		vine.queue_free()
	_vines.clear()
	World.current.fx.debris(global_position + Vector3.UP * PIVOT * 0.7, 10, [Fx.Debris.FOLIAGE], 5.0, 0.4)
