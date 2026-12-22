extends StuntCase
## Stage 2's stunts, driven through its own events: the metro, the tower blocks that fall across the street and the boats the surge throws.

func _train(world: World) -> Train:
	for node in world.get_children():
		if node is Train:
			return node
	return null


func test_breaking_the_engine_derails_the_whole_metro() -> void:
	var world := _run_from(795.0, 2)
	await wait_until(func() -> bool: return _train(world) != null and _train(world).d > world.rail.d + 60.0, 600)
	var train := _train(world)
	check_eq(train.cars.size(), 6, "six cars run beside the tank")
	var riders := world.enemies.filter(func(e: Enemy) -> bool: return e.ride != null).size()
	check(riders >= 6, "with %d guns riding on them" % riders)
	_shell(world, train.cars[0])
	await frames(90)
	check(not is_instance_valid(train) or not train.cars.any(func(c: Variant) -> bool: return is_instance_valid(c) and not c.dead), "every car has left the rails")
	check_eq(_by.get("train", 0), 5 + riders, "the five behind it and everyone on board (%s)" % _by)
	check("SHOUT_DERAIL" in _calls, "which is called out")


func test_a_broken_car_spares_those_ahead_which_run_off_the_viaduct_before_the_tank_jumps() -> void:
	var world := _run_from(795.0, 2)
	await wait_until(func() -> bool: return _train(world) != null and _train(world).d > world.rail.d + 60.0, 600)
	var train := _train(world)
	_shell(world, train.cars[3])
	await frames(60)
	check_eq(train.cars.filter(func(c: Variant) -> bool: return is_instance_valid(c) and not c.dead).size(), 3, "the engine and two cars go on")
	var kills := world.stats.kills
	check(await wait_until(gone(train), 900), "until the track ends")
	check(world.rail.d < Stage2.GAP.x, "ahead of the tank's own leap (d=%.0f)" % world.rail.d)
	check(world.stats.kills - kills <= 3, "nobody scores for what falls off by itself")


func test_the_first_block_brings_five_down_across_the_street() -> void:
	var world := _run_from(Stage2.DOOMED[0].x - 170.0, 2)
	await wait_until(func() -> bool: return world.rail.d > Stage2.DOOMED[0].x - 70.0, 500)
	var blocks := _props(world, "doomed_tower", Vector2(Stage2.DOOMED[0].x - 1.0, Stage2.DOOMED[-1].x + 1.0))
	check_eq(blocks.size(), Stage2.DOOMED.size(), "all five stand")
	_by.clear()
	_shell(world, blocks[0])
	check(await wait_until(_all_down.bind(blocks), 700), "one after the other they are down")
	check(_by.get("domino", 0) >= 12, "on the packs between them (%s)" % _by)
	check("SHOUT_DOMINO" in _calls, "which is called out")


func test_the_tower_that_falls_for_the_ramp_flattens_the_pack_under_it() -> void:
	var world := _run_from(2275.0, 2)
	await wait_until(func() -> bool: return world.rail.d > 2285.0, 120)
	var pack := world.enemies.filter(func(e: Enemy) -> bool: return e is Ugv)
	check(pack.size() >= 6, "a pack waits where the tower will come down")
	await wait_until(func() -> bool: return "SHOUT_DOMINO" in _calls, 400)
	check(_by.get("domino", 0) >= 6, "it lands on them (%s)" % _by)
	check(world.rail.d < float(Stage2.RAMPS[Stage2.SLAB].d), "before the tank gets there")


func test_the_surge_throws_its_boats_across_the_street() -> void:
	var world := _run_from(Stage2.SURGE_D - 100.0, 2)
	world.player.input_enabled = false
	await wait_until(func() -> bool: return world.get_children().any(func(n: Node) -> bool: return n is TidalSurge), 120)
	var surge: TidalSurge = world.get_children().filter(func(n: Node) -> bool: return n is TidalSurge)[0]
	var boats := world.enemies.filter(func(e: Enemy) -> bool: return e.ride == surge)
	check(boats.size() >= 8, "%d boats come in on the crest" % boats.size())
	var highest := {}
	var furthest := {}
	for _i in 420:
		await frames(1)
		for boat: Variant in boats:
			if is_instance_valid(boat) and not boat.dead:
				var c := Course.to_course(boat.global_position)
				highest[boat.get_instance_id()] = maxf(highest.get(boat.get_instance_id(), 0.0), boat.global_position.y)
				furthest[boat.get_instance_id()] = maxf(furthest.get(boat.get_instance_id(), -INF), c.y)
	check(highest.values().filter(func(y: float) -> bool: return y > 4.0).size() >= 6, "the wave throws them up where it breaks (%s)" % [highest.values()])
	check(furthest.values().filter(func(u: float) -> bool: return u > 0.0).size() >= 6, "and over to the far side (%s)" % [furthest.values()])
	check(_all_down(boats), "where they break up")
