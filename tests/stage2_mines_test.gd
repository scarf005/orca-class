extends StuntCase
## The boulevard of stage 2 through its own events: the leap onto the flotilla and the strings of mines.


func test_the_leap_off_the_flyover_lands_on_the_flotilla() -> void:
	var world := _run_from(15.0, 2)
	await wait_until(func() -> bool: return world.player.airborne, 400)
	check_near(world.rail.d, Stage2.FLYOVER_END, 4.0, "the tank leaves the flyover's broken end")
	var early: Array[String] = [] # The tail may spear a boat on the way down.
	world.killed.connect(func(_enemy: Entity, hit: Hit) -> void:
		if world.player.airborne:
			early.append(hit.weapon))
	await wait_until(func() -> bool: return not world.player.airborne, 200)
	check(world.rail.d > Stage2.LANDING - 16.0 and world.rail.d < Stage2.LANDING + 6.0, "it comes down among the boats (d=%.0f)" % world.rail.d)
	check(early.count("collateral") == 0, "no boat's blast sweeps the others away before the tracks touch down (%s)" % [early])
	check(_by.get("stomp", 0) >= Feat.GOAL, "and flattens those around it (%s)" % _by)
	check("SHOUT_BIG_STOMP" in _calls, "which is called out")


func test_hitting_a_string_of_mines_anywhere_burns_it_both_ways() -> void:
	var world := _run_from(400.0, 2)
	world.rail.mode = Rail.Mode.HOLD
	world.rail.hold_at = world.rail.d
	world.rail.speed = 0.0
	world.player.invulnerable = true
	var line: Array = Stage2.FUSES[1]
	var mines := _props(world, "mine", Vector2(line[0].x - 1.0, line[-1].x + 1.0))
	check(mines.size() >= 14, "a string of %d mines crosses the road" % mines.size())
	_shell(world, mines[mines.size() / 2])
	await frames(1)
	check(is_instance_valid(mines[0]) and not mines[0].dead and is_instance_valid(mines[-1]) and not mines[-1].dead, "the ends have not gone off yet")
	check(await wait_until(_all_down.bind(mines), 120), "within two seconds both ends have")


func test_each_string_takes_the_packs_along_it() -> void:
	for i in Stage2.FUSES.size():
		var line: Array = Stage2.FUSES[i]
		var world := _run_from(line[0].x - 170.0, 2)
		world.player.input_enabled = false
		await wait_until(func() -> bool: return world.rail.d > line[0].x - 60.0, 400)
		var first := _props(world, "mine", Vector2(line[0].x - 1.0, line[0].x + 1.0))
		check(not first.is_empty() and not first[0].dead, "string %d is whole when the tank comes to it" % i)
		_expose(world)
		_shell(world, first[0])
		await frames(150)
		check(_by.get("chain", 0) >= 7, "it takes the boats moored to it (%s)" % _by)
		check("SHOUT_CHAIN" in _calls, "and is called out")
		check("chain" not in _hurt, "the tank 60 m short of it is not touched")
		cleanup()
		await frames(1)


func test_the_barge_takes_the_mech_beside_it() -> void:
	var world := _run_from(Stage2.BARGE.x - 175.0, 2)
	await frames(120)
	var abel := world.enemies.filter(func(e: Enemy) -> bool: return e is Abel)
	check_eq(abel.size(), 1, "Abel stands by the barge")
	_shell(world, _props(world, "mine_barge", Vector2(Stage2.BARGE.x - 1.0, Stage2.BARGE.x + 1.0))[0])
	await frames(2)
	check(not is_instance_valid(abel[0]) or abel[0].dead, "and does not survive it")


func test_running_into_a_mine_hurts() -> void:
	var world := _run_from(400.0, 2)
	world.player.invulnerable = false
	var mine := _props(world, "mine", Vector2(430.0, 470.0))[0]
	var hp := world.player.hp
	mine.take_hit(Hit.make(Hit.Kind.RAM, 9999.0, mine.hit_center()))
	check_eq(world.player.hp, hp, "a mine set off by something else leaves the tank alone")
	var other := _props(world, "mine", Vector2(430.0, 470.0)).filter(func(m: Prop) -> bool: return not m.dead)[0] as Prop
	var ram := Hit.make(Hit.Kind.RAM, 9999.0, other.hit_center())
	ram.source = world.player
	other.take_hit(ram)
	check(world.player.hp < hp, "one it drives into does not")


func test_a_round_that_lands_on_dry_ground_raises_dust_instead_of_a_splash_at_no_height() -> void:
	var world := stage("", false, 2)
	var dry := Course.ground_at(60.0, 0.0)
	check_eq(Water.surface_at(dry), -INF, "the flyover is dry")
	world.fx.plunge(dry, 4.0)
	check_eq(world.fx._splash_rings.size(), 0, "so nothing splashes there")
	check(world.fx.find_children("*", "Node3D", true, false).all(func(n: Node3D) -> bool: return n.global_transform.is_finite()), "and nothing is drawn at minus infinity")
	var wet := Course.ground_at(Stage2.LANDING, 0.0)
	check(Water.surface_at(wet) > -INF, "the street beyond it is flooded")
	world.fx.plunge(wet, 4.0)
	check(not world.fx._splash_rings.is_empty(), "over water it does")
