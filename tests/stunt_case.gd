class_name StuntCase
extends TestCase
## Drives a stage's own events from a given distance and keeps count of what killed whom and what the HUD shouted.

var _by := {} ## Weapon -> kills.
var _calls: Array[String] = []
var _hurt: Array[String] = [] ## Weapons that have hurt the tank since `_expose`.


## Stage `number` with its own events from `d` on; events before `d` never come.
func _run_from(d: float, number := 1) -> World:
	var plan: StageDef = [Stage1, Stage2, Stage3, Stage4][number - 1].new()
	StageEvents.playtest = {"stage": number, "hard": false, "events": plan.events(false), "d": d}
	var world := stage("", false, number)
	StageEvents.playtest = {}
	world.player.invulnerable = true
	_by.clear()
	_calls.clear()
	world.killed.connect(func(_enemy: Entity, hit: Hit) -> void: _by[hit.weapon] = _by.get(hit.weapon, 0) + 1)
	world.called_out.connect(func(key: String) -> void: _calls.append(key))
	return world


## Lets the tank be hurt from here on, noting by what: an invulnerable one shows nothing about a stunt's safety.
func _expose(world: World) -> void:
	world.player.invulnerable = false
	_hurt.clear()
	world.player.damaged.connect(func(_tank: Entity, hit: Hit) -> void: _hurt.append(hit.weapon))


func _shell(world: World, target: Entity) -> void:
	var hit := Hit.make(Hit.Kind.SHELL, 400.0, target.hit_center(), Course.forward(world.rail.d))
	hit.source = world.player
	hit.weapon = "cannon"
	target.take_hit(hit)


## The standing props of `kind` between two rail distances.
func _props(world: World, kind: String, near: Vector2) -> Array[Prop]:
	var found: Array[Prop] = []
	for spec in world.director.scenery.specs:
		if spec.kind == kind and spec.d >= near.x and spec.d <= near.y and is_instance_valid(spec.node):
			found.append(spec.node as Prop)
	return found


## Whether every one of `things` is dead or freed.
func _all_down(things: Array) -> bool:
	return things.all(func(thing: Variant) -> bool: return not is_instance_valid(thing) or thing.dead)
