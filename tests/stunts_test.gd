extends TestCase
## The stunts the scenery offers: rolling bales, falling rows, floods and landings kill what stands in their way, count
## as the player's and are called out; and the sight takes to whatever sets them off.

var _by := {} ## Weapon -> kills.
var _calls: Array[String] = []


## Stage 1 with its own events from `d` on.
func _run_from(d: float) -> World:
	StageEvents.playtest = {"stage": 1, "hard": false, "events": Stage1.new().events(false), "d": d}
	var world := stage()
	StageEvents.playtest = {}
	world.player.invulnerable = true
	_by.clear()
	_calls.clear()
	world.killed.connect(func(_enemy: Entity, hit: Hit) -> void: _by[hit.weapon] = _by.get(hit.weapon, 0) + 1)
	world.called_out.connect(func(key: String) -> void: _calls.append(key))
	return world


func _toy(world: World, d: float) -> Prop:
	for spec in world.director.scenery.toys:
		if is_equal_approx(spec.d, d):
			return spec.node as Prop
	return null


func _shell(world: World, prop: Prop) -> void:
	var hit := Hit.make(Hit.Kind.SHELL, 200.0, prop.hit_center(), Course.forward(world.rail.d))
	hit.source = world.player
	hit.weapon = "cannon"
	prop.take_hit(hit)


func test_the_bale_on_the_pass_bowls_over_the_pack_below() -> void:
	var world := _run_from(1.0)
	check(await wait_until(func() -> bool: return world.rail.d > 215.0, 900), "the tank drives over the pass")
	check(_by.get("roller", 0) >= 8, "the bale it rammed takes the sleeping pack (%s)" % _by)
	check("SHOUT_STRIKE" in _calls, "and it is called out")
	check_eq(world.stats.kills, _by.get("roller", 0), "every one of them counts as the player's kill")


func test_a_rammed_bale_rolls_on_ahead_of_the_tank() -> void:
	var world := _run_from(40.0)
	var bale := _toy(world, Stage1.BALES[0].x)
	check(bale != null and bale.rolls, "a bale lies on the road")
	await wait_until(func() -> bool: return world.rail.d > Stage1.BALES[0].x + 20.0, 300)
	var rolling := world.get_children().filter(func(node: Node) -> bool: return node is Roller)
	check_eq(rolling.size(), 1, "it rolls instead of breaking")
	check(Course.to_course((rolling[0] as Roller).global_position).x > world.rail.d + 5.0, "faster than the tank that hit it")


func test_the_first_pylon_takes_the_row_and_its_mortars_down() -> void:
	var world := _run_from(Stage1.PYLONS[0].x - 165.0)
	await wait_until(func() -> bool: return world.rail.d > Stage1.PYLONS[0].x - 95.0, 300)
	var row: Array[Prop] = []
	for spec in world.director.scenery.specs:
		if spec.kind == "pylon" and spec.d <= Stage1.PYLONS[-1].x:
			row.append(spec.node as Prop)
	check_eq(row.size(), Stage1.PYLONS.size(), "the whole row stands")
	world.rail.mode = Rail.Mode.HOLD
	_shell(world, row[0])
	await frames(60)
	check(is_instance_valid(row[-1]) and not row[-1].dead, "the last one still stands while the first falls")
	check(await wait_until(func() -> bool: return row.all(func(p: Variant) -> bool: return not is_instance_valid(p) or p.dead), 900), "then every one is down")
	check(_by.get("domino", 0) >= 5, "and it lands on those under it (%s)" % _by)
	check("SHOUT_DOMINO" in _calls, "which is called out")


func test_each_sluice_gate_floods_the_pack_below_it() -> void:
	for gate: Array in Stage1.SLUICES:
		var world := _run_from(gate[0] - 170.0)
		world.player.input_enabled = false
		world.rail.speed = 0.0
		await wait_until(func() -> bool: return world.rail.d > gate[0] - 50.0, 400)
		var toy := _toy(world, gate[0])
		check(toy != null and not toy.dead, "the gate at %.0f stands" % gate[0])
		var hp := world.player.hp
		_shell(world, toy)
		await frames(260)
		check(_by.get("washout", 0) >= 8, "its flood takes the pack at %.0f (%s)" % [gate[0], _by])
		check("SHOUT_WASHOUT" in _calls, "and is called out")
		check_eq(world.player.hp, hp, "the tank on the causeway is not touched")
		cleanup()
		await frames(1)


func test_landing_on_a_pack_flattens_it() -> void:
	var world := stage()
	var tank := world.player
	tank.invulnerable = true
	world.killed.connect(func(_enemy: Entity, hit: Hit) -> void: _by[hit.weapon] = _by.get(hit.weapon, 0) + 1)
	_by.clear()
	for i in 4:
		var crawler := Crawler.new()
		crawler.position = tank.global_position + Vector3(cos(i * PI * 0.5), 0.0, sin(i * PI * 0.5)) * 5.0
		world.add_enemy(crawler)
		crawler.set_process(false)
	tank._air_vy = -Tank.STOMP_FALL * 0.5
	tank._land()
	check_eq(_by.get("stomp", 0), 0, "a hop does nothing")
	tank._air_vy = -Tank.STOMP_FALL - 1.0
	tank._land()
	check_eq(_by.get("stomp", 0), 4, "a real fall takes all four around it")


func test_a_pack_sleeps_until_the_tank_is_near_or_hurts_it() -> void:
	var world := stage()
	var pack := world.director.spawn_wave({"d": world.rail.d, "kind": "crawler", "count": 2, "formation": "line", "spacing": 30.0, "site": world.rail.d + 150.0, "wake": 40.0})
	var places := pack.map(func(e: Enemy) -> Vector3: return e.global_position)
	check_near(Course.to_course(places[0]).x, world.rail.d + 150.0, 1.0, "it stands at its site")
	await frames(60)
	check(pack[0].global_position.distance_to(places[0]) < 0.1, "asleep where it was put")
	pack[0].take_hit(Hit.make(Hit.Kind.BULLET, 1.0, pack[0].hit_center()))
	await frames(60)
	check(pack[0].global_position.distance_to(places[0]) > 2.0, "a scratch wakes it")
	check(pack[1].global_position.distance_to(places[1]) < 0.1, "but not its neighbour")
	await wait_until(func() -> bool: return pack[1].wakes_within <= 0.0, 600)
	check_near(Course.to_course(places[1]).x - world.rail.d, 40.0, 3.0, "which wakes when the tank is 40 m off")


func test_the_sight_takes_a_gate_over_the_enemy_behind_it() -> void:
	var gate: Array = Stage1.SLUICES[0]
	var world := _run_from(gate[0] - 60.0)
	await frames(3)
	var tank := world.player
	var toy := _toy(world, gate[0])
	tank.using_gamepad = false
	tank.input_enabled = true
	var ray := (toy.hit_center() - world.camera.global_position).normalized()
	var behind := Crawler.new()
	behind.position = toy.hit_center() + ray * 12.0
	world.add_enemy(behind)
	behind.set_process(false)
	tank.using_gamepad = true
	tank.aim_screen = world.camera.unproject_position(toy.hit_center())
	tank._update_aim(1.0 / 60.0)
	check(tank.aim_toy == toy, "the sight rests on the gate")
	check(tank.coax_target == null, "and not on the crawler behind it")
	check(tank.aim_point.distance_to(toy.hit_center()) < 6.0, "the guns point at the gate")
	_shell(world, toy)
	await frames(2)
	tank.aim_screen = world.camera.unproject_position(behind.hit_center())
	tank._update_aim(1.0 / 60.0)
	check(tank.aim_toy == null and tank.coax_target == behind, "once it is gone the sight goes back to enemies")
