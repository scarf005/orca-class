extends StuntCase
## What stage 3's sand does to its enemies, through its own events: the great dune the tank leaps off, the desert let go
## across the street, the quicksand they drive into and the borer coming up under them.


func test_the_great_dune_throws_the_tank_onto_the_pack_in_its_lee() -> void:
	var world := _run_from(195.0, 3)
	await wait_until(func() -> bool: return world.rail.d > float(Stage3.LEAPS[0].d), 400)
	await wait_until(func() -> bool: return not world.player.airborne, 60)
	var hops := 0
	while world.rail.d < float(Stage3.LEAPS[0].d) + float(Stage3.LEAPS[0].length) - 8.0:
		await frames(1)
		hops += int(world.player.airborne)
	check_eq(hops, 0, "it climbs the dune without hopping")
	await wait_until(func() -> bool: return world.player.airborne, 200)
	await wait_until(func() -> bool: return not world.player.airborne, 200)
	check_near(Course.to_course(world.player.global_position).x, Stage3.DUNE_LANDING, 5.0, "it comes down where the pack sleeps")
	check(_by.get("stomp", 0) >= Feat.GOAL, "and flattens it (%s)" % _by)


func test_each_gate_lets_the_desert_go_over_the_pack_in_the_street() -> void:
	for index: int in [0, 1, 5, 6]:
		var gate: Vector3 = Stage3.GATES[index]
		var world := _run_from(gate.x - 160.0, 3)
		world.player.input_enabled = false
		await wait_until(func() -> bool: return world.rail.d > gate.x - 70.0, 400)
		var wall := _props(world, "sand_gate", Vector2(gate.x - 1.0, gate.x + 1.0))
		check_eq(wall.size(), 1, "gate %d stands" % index)
		var hp := world.player.hp
		_by.clear()
		_calls.clear()
		_shell(world, wall[0])
		await frames(110)
		check(_by.get("washout", 0) + _by.get("collateral", 0) >= 7, "the slide at %.0f takes the pack (%s)" % [gate.x, _by])
		check("SHOUT_WASHOUT" in _calls, "and is called out")
		check_eq(world.player.hp, hp, "the tank is not touched")
		cleanup()
		await frames(1)


func test_a_squad_coming_for_the_tank_drives_into_the_quicksand() -> void:
	var sink: Vector2 = Stage3.SINKS[1]
	var world := _run_from(sink.x - Stage3.SINK_RADIUS - 140.0, 3)
	world.player.input_enabled = false
	world.player.course_u = -20.0
	await wait_until(func() -> bool: return world.rail.d > sink.x - 110.0, 300)
	var squad := world.enemies.filter(func(e: Enemy) -> bool: return e is Ugv and e.wakes_within > 0.0 and absf(Course.to_course(e.global_position).y - sink.y) < 8.0)
	check_eq(squad.size(), 5, "a squad is parked past the funnel")
	await wait_until(func() -> bool: return world.rail.d > sink.x - 20.0, 900)
	check(_by.get("sink", 0) >= 1, "it is pulled under (%s)" % _by)
	check(_all_down(squad), "with everyone in it")
	check("SHOUT_GULP" in _calls, "which is called out")


func test_a_sled_rides_over_quicksand_and_a_vehicle_does_not() -> void:
	var world := stage("", false, 3)
	var at := Course.ground_at(Stage3.SINKS[0].x, Stage3.SINKS[0].y)
	world.rail.d = Stage3.SINKS[0].x - 60.0
	world.rail.mode = Rail.Mode.HOLD
	for kind: Enemy in [Skimmer.new(), Ugv.new()]:
		kind.position = at
		world.add_enemy(kind)
		if kind.can_mire():
			kind._mire(Enemy.MIRE_TIME * 0.5)
		check_eq(kind.global_position.y < at.y - 0.3, kind is Ugv, "%s goes down" % kind.get_script().resource_path.get_file())
		kind.despawn()


func test_the_borer_blows_up_the_squads_parked_over_it() -> void:
	var world := _run_from(1450.0, 3)
	world.player.input_enabled = false
	world.player.course_u = -24.0
	await wait_until(func() -> bool: return world.rail.d > Stage3.BULGES[2].x - 14.0, 500)
	check(_by.get("bulge", 0) >= 6, "its bursts toss them (%s)" % _by)
