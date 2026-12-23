extends StuntCase
## Stage 4's traps, driven through its own events: hung trunks that clap together and roll on, fuel that burns the
## meadow off, log jams that let the river go, kapoks that bring each other down and the leap into the gorge.


## The toy of `kind` standing at rail distance `d`, on the side of `u`.
func _toy(world: World, kind: String, at: Vector2) -> Prop:
	var found := _props(world, kind, Vector2(at.x - 1.0, at.x + 1.0)).filter(func(p: Prop) -> bool: return signf(Course.to_course(p.global_position).y) == signf(at.y))
	return found[0] if not found.is_empty() else null


func _approach(at: float, short: float) -> World:
	var world := _run_from(maxf(at - 175.0, 1.0), 4)
	world.player.input_enabled = false
	await wait_until(func() -> bool: return world.rail.d > at - short, 500)
	return world


func test_hit_from_either_side_both_trunks_clap_on_the_ranks_between_them_and_roll_on_into_the_pack() -> void:
	for side: float in [-1.0, 1.0]:
		var world := await _approach(Stage4.TRAPS[0][0], 90.0)
		_expose(world)
		_shell(world, _toy(world, "hung_log", Vector2(Stage4.TRAPS[0][0], side)))
		await frames(1)
		check(_props(world, "hung_log", Vector2(Stage4.TRAPS[0][0] - 1.0, Stage4.TRAPS[0][0] + 1.0)).all(func(p: Prop) -> bool: return p.is_queued_for_deletion()), "neither is left hanging")
		check(await wait_until(func() -> bool: return "SHOUT_CLAP" in _calls, 120), "they clap within two seconds")
		await frames(20)
		check(_by.get("swing", 0) + _by.get("collateral", 0) >= 7, "on both ranks (%s)" % _by)
		check(await wait_until(func() -> bool: return "SHOUT_STRIKE" in _calls, 150), "and roll on into the pack behind (%s)" % _by)
		check(_hurt.filter(func(weapon: String) -> bool: return weapon in ["swing", "roller"]).is_empty(), "the tank is not touched")
		cleanup()
		await frames(1)


func test_two_flame_tanks_do_not_survive_the_clap() -> void:
	var world := await _approach(Stage4.TRAPS[1][0], 90.0)
	var crews := world.enemies.filter(func(e: Enemy) -> bool: return e is Crocodile)
	check_eq(crews.size(), 2, "two of them sleep under the trunks")
	_shell(world, _toy(world, "hung_log", Vector2(Stage4.TRAPS[1][0], -1.0)))
	check(await wait_until(_all_down.bind(crews), 120), "both are crushed (%s)" % _by)


func test_a_line_of_traps_goes_off_one_after_the_other() -> void:
	for line: Array in [Stage4.TRAPS[2], Stage4.TRAPS[3]]:
		var world := await _approach(line[0], 80.0)
		_shell(world, _toy(world, "hung_log", Vector2(line[0], 1.0)))
		var order := []
		for _i in 120:
			await frames(1)
			for node in world.get_children():
				if node is SwingLogs and node.d not in order:
					order.append(node.d)
		check_eq(order, line, "the traps at %s" % [line])
		cleanup()
		await frames(1)


func test_each_fuel_dump_burns_off_the_camp_beyond_it() -> void:
	for burn: Dictionary in Stage4.BURNS:
		var world := await _approach(burn.d, 70.0)
		_expose(world)
		_by.clear()
		_calls.clear()
		var camp := world.enemies.filter(func(e: Enemy) -> bool:
			var c := Course.to_course(e.global_position)
			return (e.wakes_within > 0.0 or e.get("immobile")) and c.x > burn.d + 20.0 and c.x < burn.d + burn.length and absf(c.y - burn.u) < burn.half - 3.0)
		check(camp.size() >= 6, "%d camp beyond the dump at %.0f" % [camp.size(), burn.d])
		_shell(world, _toy(world, "fuel_dump", Vector2(burn.d, burn.u)))
		check(await wait_until(_all_down.bind(camp), 240), "none of them is left (%s)" % _by)
		check("SHOUT_WILDFIRE" in _calls, "which is called out")
		check("wildfire" not in _hurt, "the tank is not touched")
		cleanup()
		await frames(1)


func test_the_camps_sentries_open_fire_before_the_tank_reaches_them() -> void:
	for site: float in [Stage4.TRAPS[0][0] + 46.0, Stage4.BURNS[0].d + 70.0, Stage4.JAMS[1].x + 2.0]:
		var world := await _approach(site, 150.0)
		var sentries := world.enemies.filter(func(e: Enemy) -> bool: return e is Ugv and e.immobile)
		check_eq(sentries.size(), 3, "three stand guard at %.0f" % site)
		var fired := {}
		world.player.input_enabled = false
		while world.rail.d < site - 15.0:
			await frames(1)
			for shot: Projectile in world.projectiles:
				if is_instance_valid(shot) and shot.hit and is_instance_valid(shot.hit.source) and shot.hit.source in sentries:
					fired[shot.hit.source.weapon] = true
		check(fired.has("gun") and fired.has("atgm"), "guns and the missile are both off before it is on them (%s)" % [fired.keys()])
		cleanup()
		await frames(1)


func test_each_log_jam_lets_the_river_go_over_the_column_in_the_ford() -> void:
	for jam: Vector2 in Stage4.JAMS:
		var world := await _approach(jam.x, 60.0)
		_expose(world)
		_by.clear()
		_calls.clear()
		var column := world.enemies.filter(func(e: Enemy) -> bool: return e.wakes_within > 0.0 and absf(Course.to_course(e.global_position).x - jam.x) < Stage4.JAM_HALF - 3.0)
		check(column.size() >= 7, "%d wade below the jam at %.0f" % [column.size(), jam.x])
		_shell(world, _toy(world, "log_jam", jam))
		check(await wait_until(_all_down.bind(column), 180), "the flood takes them all (%s)" % _by)
		check("SHOUT_WASHOUT" in _calls, "which is called out")
		check("washout" not in _hurt, "the tank is not touched")
		cleanup()
		await frames(1)


func test_the_first_kapok_of_a_row_brings_down_the_rest_and_a_camp_under_each() -> void:
	for row: Array in [Stage4.GIANTS[1], Stage4.GIANTS[2]]:
		var world := await _approach(row[0].x, 60.0)
		_by.clear()
		_calls.clear()
		var giants := _props(world, "kapok", Vector2(row[0].x - 1.0, row[-1].x + 1.0))
		check_eq(giants.size(), row.size(), "the row stands")
		var camps := world.enemies.filter(func(e: Enemy) -> bool:
			var d := Course.to_course(e.global_position).x
			return e.wakes_within > 0.0 and d > row[0].x and d < row[-1].x)
		check(camps.size() >= 3 * (row.size() - 1), "%d camp under it" % camps.size())
		_shell(world, giants[0])
		check(await wait_until(_all_down.bind(giants), 60 * row.size() + 60), "one hit fells all %d" % row.size())
		check(camps.filter(func(e: Variant) -> bool: return is_instance_valid(e) and not e.dead).size() <= 1, "on those camped under them (%s)" % _by)
		check("SHOUT_DOMINO" in _calls, "which is called out")
		cleanup()
		await frames(1)


func test_the_leap_off_the_broken_bridge_lands_on_the_camp_below_the_far_bank() -> void:
	var world := _run_from(2805.0, 4)
	world.player.input_enabled = false
	world.player.course_u = Stage4.RAMP_U
	await wait_until(func() -> bool: return world.player.airborne and world.rail.d > Stage4.GORGE_LIP - 6.0, 700)
	await wait_until(func() -> bool: return not world.player.airborne, 240)
	check_near(Course.to_course(world.player.global_position).x, Stage4.LEAP_LANDING, 6.0, "it comes down among them")
	check(_by.get("stomp", 0) + _by.get("collateral", 0) >= Feat.GOAL, "and flattens those around it (%s)" % _by)


func test_every_camp_sleeps_where_one_of_the_toys_reaches_it() -> void:
	var stage := Stage4.new()
	for event in stage.events(false):
		if not event.has("site"):
			continue
		var at := Vector2(event.site, event.u)
		var trap := Stage4.TRAPS.any(func(line: Array) -> bool: return at.x > line[0] - 6.0 and at.x < line[-1] + 60.0)
		var burn := Stage4.BURNS.any(func(b: Dictionary) -> bool: return at.x > b.d and at.x < b.d + b.length and absf(at.y - b.u) < b.half)
		var jam := Stage4.JAMS.any(func(j: Vector2) -> bool: return absf(at.x - j.x) < Stage4.JAM_HALF)
		var giant := Stage4.GIANTS.any(func(row: Array) -> bool: return at.x > row[0].x and at.x < row[-1].x)
		var landing := absf(at.x - Stage4.LEAP_LANDING) < 16.0 or Stage4.LOGS.any(func(log: Array) -> bool: return absf(at.x - log[0] - Stage4.LOG_LANDING) < 8.0)
		check(trap or burn or jam or giant or landing, "nothing to hit the %s camped at %.0f with" % [event.kind, event.site])
