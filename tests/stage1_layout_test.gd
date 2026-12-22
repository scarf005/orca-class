extends TestCase
## Stage 1's road and script: a hill to come down, ramps that throw the tank, and packs standing where a toy can reach
## them, with room to breathe between the set pieces.

const CRUISE := 29.0


func _waves(hard: bool) -> Array[Dictionary]:
	var waves: Array[Dictionary] = []
	waves.assign(Stage1.new().events(hard).filter(func(e: Dictionary) -> bool: return e.type == "wave"))
	return waves


func test_the_road_comes_down_from_the_pass_and_stays_drivable() -> void:
	stage()
	check(Course.height(150.0, 0.0) - Course.height(520.0, 0.0) > 40.0, "the stage starts more than 40 m above the valley floor")
	for d in range(-40, int(Stage1.ARENA_CENTER_D), 2):
		for u: float in [-Course.stage.lateral_limit(d) * 0.9, 0.0, Course.stage.lateral_limit(d) * 0.9]:
			if Stage1.RAMPS.any(func(ramp: Dictionary) -> bool: return absf(d - ramp.d - ramp.length) < 5.0):
				continue
			var climb := absf(Course.height(d + 1.0, u) - Course.height(d - 1.0, u)) * 0.5
			check(climb < 0.75, "a slope of %.2f at d %d, u %.0f" % [climb, d, u])
			check(Course.height(d, u) > Stage1.WATER_LEVEL, "the drivable ground stays dry at d %d, u %.0f" % [d, u])


func test_every_launch_ramp_throws_a_cruising_tank() -> void:
	for ramp in Stage1.RAMPS:
		StageEvents.playtest = {"stage": 1, "hard": false, "events": [] as Array[Dictionary], "d": ramp.d - 12.0}
		var world := stage()
		StageEvents.playtest = {}
		world.player.invulnerable = true
		world.rail.speed = CRUISE
		await frames(2)
		check(not world.player.airborne, "on the ground before the ramp at %.0f" % ramp.d)
		var flew := await wait_until(func() -> bool: return world.player.airborne, 120)
		check(flew, "the ramp at %.0f throws the tank" % ramp.d)
		check(world.rail.d + world.player.course_offset > ramp.d + ramp.length * 0.8, "off its lip, not its foot")
		var from := world.rail.d
		check(await wait_until(func() -> bool: return not world.player.airborne, 240), "and it comes down again")
		check(world.rail.d - from > 15.0, "after a real leap (%.0f m)" % (world.rail.d - from))


func test_ground_packs_are_in_sight_long_before_the_tank_reaches_them() -> void:
	for hard: bool in [false, true]:
		var packs := _waves(hard).filter(func(w: Dictionary) -> bool: return w.has("site"))
		check(packs.size() >= 25, "most of the stage's enemies stand in place (%d packs)" % packs.size())
		for w: Dictionary in packs:
			check(w.site - w.d >= minf(100.0, w.site - 1.0), "the %s pack at %.0f is there from %.0f m off" % [w.kind, w.site, w.site - w.d])


func test_the_set_pieces_have_packs_in_their_way() -> void:
	var waves := _waves(false)
	var ground := func(from: Vector2, to: Vector2) -> int:
		return waves.filter(func(w: Dictionary) -> bool: return w.has("site") and w.site >= from.x and w.site <= to.x and w.u >= from.y and w.u <= to.y) \
			.reduce(func(sum: int, w: Dictionary) -> int: return sum + int(w.count), 0)
	check(ground.call(Vector2(200, -4), Vector2(280, 4)) >= 8, "a pack below the pass for the first bale")
	check(ground.call(Vector2(440, -14), Vector2(490, 14)) >= 12, "everything at the foot of the hill for three bales at once")
	check(ground.call(Vector2(Stage1.PYLONS[0].x, 12), Vector2(Stage1.PYLONS[-1].x, 20)) >= 5, "mortars and husks under the pylons")
	for gate: Array in Stage1.SLUICES:
		check(ground.call(Vector2(gate[0] + 10.0, Stage1.FLOOD_U - gate[2]), Vector2(gate[0] + gate[1], Stage1.FLOOD_U + gate[2])) >= 8, "a pack in the paddies below the gate at %.0f" % gate[0])


func test_every_section_breathes_and_none_is_flooded() -> void:
	var waves := _waves(false)
	for section: Stage1.Section in [Stage1.Section.FARM, Stage1.Section.VILLAGE, Stage1.Section.RESERVOIR, Stage1.Section.OVERPASS]:
		var here: Array[float] = []
		for w in waves:
			var at: float = w.get("site", w.d)
			if Course.section_at(at) == section:
				here.append(at)
		here.append(Stage1.SECTION_STARTS[section])
		here.append(Stage1.SECTION_STARTS[section + 1])
		here.sort()
		var longest := 0.0
		for i in here.size() - 1:
			longest = maxf(longest, here[i + 1] - here[i])
		check(longest >= 90.0, "section %d has a stretch with nobody on it (longest %.0f m)" % [section, longest])
	for w in waves:
		var crowd := 0
		for other in waves:
			var ahead: float = other.get("site", other.d) - w.get("site", w.d)
			if ahead >= 0.0 and ahead < 100.0:
				crowd += int(other.count)
		check(crowd <= 36, "%d enemies within 100 m of d %.0f" % [crowd, w.get("site", w.d)])


func test_the_stage_ends_with_one_gunship_on_every_difficulty() -> void:
	for hard: bool in [false, true]:
		var bosses := Stage1.new().events(hard).filter(func(e: Dictionary) -> bool: return e.type == "boss")
		check_eq(bosses.size(), 1, "one final boss")
		check_eq(bosses[0].kind, "gunship", "and it is the gunship")


func test_some_waves_come_from_behind() -> void:
	var behind := _waves(false).filter(func(w: Dictionary) -> bool: return w.get("formation", "") == "behind")
	check(behind.size() >= 4, "sporeflies overtake the tank between the set pieces (%d)" % behind.size())
