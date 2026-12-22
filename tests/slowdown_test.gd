extends TestCase
## What slows the tank on the rail: solid buildings, water and mud.


const LEVEL_D := 5.0 ## The road runs level from here for longer than a recovery takes.
const FLOODED_D := 380.0 ## Stage 2, under a shallow sheet from kerb to kerb.


func _quiet_stage(d: float, u: float, number := 1) -> World:
	var world := stage("", false, number)
	world.director.events.clear()
	world.rail.d = d
	world.player.course_u = u
	return world


func _prop_in_front(world: World, kind: String, hard: bool) -> Prop:
	var prop := Prop.new().setup(kind, PropKit.mesh(kind), 3.0, 4.0, 50.0)
	prop.hard = hard
	prop.position = world.player.global_position
	world.props.add_child(prop)
	return prop


func test_a_hard_building_drops_the_speed_and_it_recovers() -> void:
	var world := _quiet_stage(LEVEL_D, 0.0)
	await frames(10)
	check_near(world.rail.speed, Rail.CRUISE, 0.1, "the tank starts at cruise")
	var house := _prop_in_front(world, "house", true)
	await frames(2)
	check(not is_instance_valid(house) or house.dead, "the building still breaks")
	check(world.rail.speed <= Rail.CRUISE * Rail.HARD_HIT_SPEED + 0.5, "the speed drops to a quarter of cruise (%.1f m/s)" % world.rail.speed)
	await frames(int(60 * Rail.HARD_RECOVER * 0.5))
	check(world.rail.speed < Rail.CRUISE * 0.9, "it is still slow halfway through the recovery (%.1f m/s)" % world.rail.speed)
	await frames(int(60 * (Rail.HARD_RECOVER + 1.5)))
	check_near(world.rail.speed, Rail.CRUISE, 0.1, "it is back at cruise afterwards")


func test_building_slowdown_scales_only_on_easy() -> void:
	var saved := Game.difficulty
	for mode in [Game.Difficulty.EASY, Game.Difficulty.NORMAL, Game.Difficulty.HARD]:
		Game.difficulty = mode
		var share := 0.25 if mode == Game.Difficulty.EASY else 1.0
		var expected := Rail.CRUISE * (1.0 - (1.0 - Rail.HARD_HIT_SPEED) * share)
		var rail := Rail.new()
		rail.jolt()
		check_near(rail.speed, expected, 0.001, "building slowdown matches difficulty")
		rail.advance(Rail.HARD_RECOVER * 0.5, 0)
		check_near(rail.speed_cap(), (expected + Rail.OVERDRIVE + 1.0) * 0.5, 0.001, "cap keeps the same recovery curve")
		rail.jolt()
		check_near(rail.speed, expected, 0.001, "repeated collisions reset the cap")
		rail.advance(Rail.HARD_RECOVER, 0)
		check_near(rail.speed_cap(), Rail.OVERDRIVE + 1.0, 0.001, "building cap lifts after the same duration")
		rail.advance(0.5, 0)
		check_near(rail.speed, Rail.CRUISE, 0.001, "cruise recovers")
		rail.wading = true
		rail.jolt()
		check_near(rail.speed_cap(), minf(expected, Rail.WADE_SPEED * Rail.CRUISE), 0.001, "water still enforces its own cap")
	Game.difficulty = saved


func test_easy_building_collision_still_breaks_the_building() -> void:
	var saved := Game.difficulty
	Game.difficulty = Game.Difficulty.EASY
	var world := _quiet_stage(LEVEL_D, 0.0)
	await frames(10)
	var house := _prop_in_front(world, "house", true)
	await frames(2)
	check(not is_instance_valid(house) or house.dead, "easy collision still destroys the building")
	var expected := Rail.CRUISE * (1.0 - (1.0 - Rail.HARD_HIT_SPEED) * 0.25)
	check_near(world.rail.speed, expected, 0.5, "easy applies a quarter of the normal speed loss")
	await frames(int(60 * (Rail.HARD_RECOVER + 1.5)))
	check_near(world.rail.speed, Rail.CRUISE, 0.1, "easy collision recovers to cruise")
	Game.difficulty = saved


func test_a_light_prop_costs_no_speed() -> void:
	var world := _quiet_stage(LEVEL_D, 0.0)
	await frames(10)
	var wall := _prop_in_front(world, "wall", false)
	wall.crushable = true
	await frames(2)
	check(not is_instance_valid(wall) or wall.dead, "the fence goes down")
	check_near(world.rail.speed, Rail.CRUISE, 0.1, "at no cost in speed")


func test_hard_kinds_are_the_landmarks_and_solid_structures() -> void:
	var expected := ["house", "infested_house", "hall", "church_nave", "church_tower", "church_spire", "school_wing", "school_center", "gas_station", "overpass_pier", "overpass_deck", "gate", "rock", "fungal_spire", "zelkova_trunk", "city_building", "city_ruin", "city_shop", "city_terminal", "city_department", "city_clock", "city_leaning", "city_toppled", "city_pier", "city_deck", "city_sag_span", "container", "ship", "tunnel_roof", "tunnel_wall", "jungle_building"]
	check_eq(Scenery.HARD, expected, "the hard-scenery inventory is exact")
	for kind in ["wall", "jars", "bale", "car", "truck", "crate", "greenhouse", "reeds", "mushroom"]:
		check(kind not in Scenery.HARD, "%s stays crushable at speed" % kind)


func test_water_caps_the_speed_even_in_overdrive() -> void:
	var world := _quiet_stage(FLOODED_D, 0.0, 2)
	await frames(60)
	check(world.player._wet, "the tank stands in the flooded street")
	check(Course.stage.wade_scale < 1.0, "where the stage slows a wading tank")
	check_near(world.rail.speed, Rail.CRUISE * Course.stage.wade_scale, 0.2, "the speed is capped to the wade share")
	world.rail.advance(0.5, 1)
	check(world.rail.speed <= Rail.CRUISE * Course.stage.wade_scale + 0.01, "overdrive cannot beat the cap")


func test_mud_caps_the_speed_and_dry_ground_does_not() -> void:
	var world := _quiet_stage(2225.0 - 4.0, 0.0)
	for _i in 60:
		world.rail.d = 2225.0 - 4.0 # Stay on the patch while the speed settles.
		await frames(1)
	check(TrackMarks.over_fungus(world.player.global_position), "the tank is on a fungus patch")
	check_near(world.rail.speed, Rail.CRUISE * Rail.WADE_SPEED, 0.2, "mud caps the speed")
	world.rail.d = 100.0
	await frames(120)
	check_near(world.rail.speed, Rail.CRUISE, 0.1, "dry ground lets it run again")
