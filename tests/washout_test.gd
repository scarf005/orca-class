extends StuntCase
## What a flood, a sand slide and a wildfire do to whatever they run over.


func _run_over(look: String, at: float, number: int) -> World:
	var world := stage("", false, number)
	world.director.events.clear()
	world.rail.d = at
	world.rail.mode = Rail.Mode.HOLD
	world.rail.hold_at = world.rail.d
	world.rail.speed = 0.0
	world.player.course_u = 0.0
	await frames(2)
	_expose(world)
	var foe := Ugv.new()
	foe.position = Course.ground_at(at + 14.0, 3.0)
	world.add_enemy(foe)
	foe.wakes_within = 1.0 # Asleep: it does not drive off.
	var flyer := FpvDrone.new()
	flyer.position = Course.ground_at(at + 14.0, -3.0) + Vector3.UP * 9.0
	world.add_enemy(flyer)
	Washout.release({"look": look, "from": Vector2(at - 20.0, 0.0), "length": 60.0, "half": 12.0})
	await frames(60)
	check(not is_instance_valid(foe) or foe.dead, "%s takes a vehicle in its way" % look)
	check(is_instance_valid(flyer) and not flyer.dead, "%s passes under a drone" % look)
	return world


func test_a_tank_in_the_middle_of_it_comes_to_no_harm() -> void:
	for run: Array in [["water", 700.0, 1], ["sand", 700.0, 3], ["fire", 1700.0, 4]]:
		var world := await _run_over(run[0], run[1], run[2])
		check(_hurt.is_empty(), "%s leaves the tank alone (%s)" % [run[0], _hurt])
		cleanup()
		await frames(1)


func test_fire_burns_brush_and_spares_what_does_not_burn() -> void:
	var world := stage("", false, 4)
	world.director.events.clear()
	world.rail.d = 1700.0
	world.rail.mode = Rail.Mode.HOLD
	world.rail.hold_at = world.rail.d
	world.rail.speed = 0.0
	await frames(2)
	var fern := Prop.new().setup("fern", PropKit.mesh("fern"), 1.3, 1.2, 4.0)
	fern.burnable = true
	var car := Prop.new().setup("car", PropKit.mesh("car"), 2.1, 1.8, 35.0)
	for prop: Prop in [fern, car]:
		prop.position = Course.ground_at(1716.0, 2.0 if prop == fern else -6.0)
		world.props.add_child(prop)
	Washout.release({"look": "fire", "from": Vector2(1690.0, 0.0), "length": 60.0, "half": 12.0})
	await frames(60)
	check(not is_instance_valid(fern) or fern.dead, "the brush burns")
	check(is_instance_valid(car) and not car.dead, "the car stands")
