extends StuntCase
## Stage 3's gas spheres through its own events: they roll, set each other rolling and make a bowling alley of the subway.


func _sphere(world: World, index: int) -> Prop:
	return _props(world, "gas_sphere", Vector2(Stage3.SPHERES[index].x - 0.1, Stage3.SPHERES[index].x + 0.1)).filter(func(p: Prop) -> bool: return absf(Course.to_course(p.global_position).y - Stage3.SPHERES[index].y) < 1.0)[0]


func _rollers(world: World) -> int:
	return world.get_children().filter(func(node: Node) -> bool: return node is Roller).size()


func test_the_first_sphere_bowls_over_the_sleds_beyond_it_and_ends_on_the_great_dune() -> void:
	var world := _run_from(1.0, 3)
	world.player.input_enabled = false
	await wait_until(func() -> bool: return world.rail.d > 70.0, 400)
	_shell(world, _sphere(world, 0))
	check(await wait_until(func() -> bool: return world.stats.kills >= 10, 240), "all ten sleds go (%s)" % _by)
	check("SHOUT_STRIKE" in _calls, "and it is called out, though most die of their neighbours' blasts")
	await wait_until(func() -> bool: return _rollers(world) == 0, 400)
	check_eq(_props(world, "gas_sphere", Vector2(470.0, 490.0)).size(), 6, "the rack beyond is left for the tank")


func test_one_shot_breaks_the_rack_into_the_crowd_down_the_road() -> void:
	var world := _run_from(380.0, 3)
	world.player.input_enabled = false
	await wait_until(func() -> bool: return world.rail.d > 420.0, 200)
	_shell(world, _sphere(world, 1))
	var most := 0
	for _i in 60:
		await frames(1)
		most = maxi(most, _rollers(world))
	check_eq(most, 6, "the first sphere sends the other five off")
	await wait_until(func() -> bool: return _rollers(world) == 0, 400)
	check(world.stats.kills >= 14, "they take %d of those parked beyond (%s)" % [world.stats.kills, _by])


func test_a_sphere_down_the_subway_takes_the_pins_in_the_dark() -> void:
	var world := _run_from(2110.0, 3)
	world.player.input_enabled = false
	await wait_until(func() -> bool: return world.rail.d > 2165.0, 300)
	_shell(world, _sphere(world, 7))
	await wait_until(func() -> bool: return _rollers(world) == 0, 700)
	check(world.stats.kills >= 20, "%d of the pins are down (%s)" % [world.stats.kills, _by])
	check(_calls.count("SHOUT_STRIKE") >= 3, "with a strike for every frame")


func test_enemy_fire_does_not_set_the_tanks_toys_off() -> void:
	var world := _run_from(395.0, 3)
	await frames(3)
	var sphere := _sphere(world, 1)
	var mortar := Mortar.new()
	mortar.position = Course.ground_at(470.0, 20.0)
	world.add_enemy(mortar)
	var shell := Hit.make(Hit.Kind.BLAST, 200.0, sphere.hit_center())
	shell.source = mortar
	sphere.take_hit(shell)
	await frames(2)
	check(is_instance_valid(sphere) and _rollers(world) == 0, "a mortar bomb leaves the rack alone")
