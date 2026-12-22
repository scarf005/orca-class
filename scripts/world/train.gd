class_name Train
extends Node3D
## A driverless metro on the track beside the expressway. It catches the tank up from behind with guns on its flatcars,
## runs alongside, and goes off the end of the broken viaduct if nobody stops it. Break a car and it leaves the rails
## together with every car behind it; break the engine and the whole train goes.

const PITCH := 13.0 ## Metres from the middle of one car to the next.
const LEAD := 96.0 ## Its nose holds this far ahead of the tank, so all of it is in view...
const BEHIND := 46.0 ## ...after coming up from this far behind.
const CATCH_UP := 36.0 ## The most it gains on the tank, in m/s.
const GRIP := 30.0 ## How hard it speeds up and brakes.
const PILE_TIME := 0.12 ## Seconds from one car leaving the rails to the next.
## Car kind -> who rides on it: [enemy, seat above the rails].
const CREWS := {
	"engine": [],
	"cabin": [],
	"guns": [["ugv", Vector3(0.0, 1.3, -3.0)], ["ugv", Vector3(0.0, 1.3, 3.0)]],
	"battery": [["rooftop_battery", Vector3(0.0, 1.3, 0.0)]],
}

var d := 0.0 ## Where its nose is along the road.
var speed := 0.0
var cars: Array[TrainCar] = []
var feat := Feat.of("train")
var _track: Dictionary
var _due: Array[Dictionary] = [] ## Cars about to pile up behind a broken one: {car, left}.


## Sends a train of `kinds` (first the engine) along the stage's metro track after the tank.
static func send(kinds: Array) -> Train:
	var train := Train.new()
	train._track = Stage2.METRO
	var world := World.current
	world.add_child(train)
	train.d = world.rail.d - BEHIND
	train.speed = world.rail.speed + CATCH_UP
	for i in kinds.size():
		var car := TrainCar.new()
		car.kind = kinds[i]
		car.train = train
		car.position = train._rail_at(i)
		car.despawn_behind = 0.0 # It starts out far behind the tank.
		world.add_enemy(car)
		car.rotation.y = Course.yaw_at(train.d - i * PITCH)
		train.cars.append(car)
		for seat: Array in CREWS[car.kind]:
			var rider: Enemy = load(Director.ENEMY_SCRIPTS[seat[0]]).new()
			rider.ride = car
			rider.seat = seat[1]
			rider.despawn_behind = 0.0
			rider.position = car.to_global(seat[1])
			world.add_enemy(rider)
			car.riders.append(rider)
	world.director.incoming.emit(train._rail_at(0))
	Sfx.play("roar", train._rail_at(0), 4.0, 1.6)
	return train


func _rail_at(index: int) -> Vector3:
	return Course.to_world(d - index * PITCH, _track.u, _track.y)


func _process(delta: float) -> void:
	delta = World.current.unfrozen(delta)
	var rail := World.current.rail
	var goal := rail.d + World.current.player.course_offset + LEAD
	speed = move_toward(speed, rail.speed + clampf((goal - d) * 0.8, -10.0, CATCH_UP), GRIP * delta)
	d += speed * delta
	for i in cars.size():
		var car := cars[i]
		if not is_instance_valid(car) or car.dead:
			continue
		if d - i * PITCH > float(_track.to):
			car.run_off()
			continue
		car.global_position = _rail_at(i)
		car.rotation.y = Course.yaw_at(d - i * PITCH)
	for pile: Dictionary in _due.duplicate():
		pile.left -= delta
		if pile.left <= 0.0:
			_due.erase(pile)
			_wreck(pile.car.get_ref() as TrainCar)
	if not cars.any(func(car: Variant) -> bool: return is_instance_valid(car) and not car.dead):
		queue_free()


## A car has been broken: whoever rode on it goes with it, and everything behind piles into it.
func derail(broken: TrainCar) -> void:
	_take_riders(broken)
	var index := cars.find(broken)
	for i in range(index + 1, cars.size()):
		var car: Variant = cars[i]
		if is_instance_valid(car) and not car.dead and not _due.any(func(pile: Dictionary) -> bool: return pile.car.get_ref() == car):
			_due.append({"car": weakref(car), "left": PILE_TIME * (i - index)})


func _wreck(car: TrainCar) -> void:
	if car == null or car.dead:
		return
	feat.strike(car, Feat.BURST_DAMAGE, -car.global_basis.z)


func _take_riders(car: TrainCar) -> void:
	for rider: Variant in car.riders:
		if is_instance_valid(rider) and not rider.dead:
			feat.strike(rider, Feat.BURST_DAMAGE, (-car.global_basis.z + Vector3.UP).normalized())
