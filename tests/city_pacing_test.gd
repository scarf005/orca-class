extends TestCase
## The road's rhythm: camps stand in place long before the tank reaches them, something to hit is never far off, there
## is room to breathe between camps, and threats come from behind and the flanks as well as the haze ahead.

var _stages: Array[GDScript] = [Stage1, Stage2, Stage3, Stage4]
const IN_PLACE := 90.0 ## Metres ahead a camp is set down at the least: three seconds at cruise, and past the reach of the eye in the thick of a fight.
const QUIET := 260.0 ## Nine seconds at cruise: the longest stretch with nothing in it.
const BREATH := 110.0 ## Four seconds...
const BREATHS := 4 ## ...this many times a stage.


func _waves(number: int) -> Array[Dictionary]:
	var stage: StageDef = [Stage2, Stage3, Stage4][number - 2].new()
	return stage.events(false).filter(func(e: Dictionary) -> bool: return e.type == "wave")


## Where along the road stage `number` puts something to fight, in order. Arenas split it: the fights in them fill the
## road from the boss's event to where the rail runs on.
func _fights(number: int) -> Array[Array]:
	var stretches: Array[Array] = [[0.0]]
	for event in (_stages[number - 1].new() as StageDef).events(false):
		if event.type in ["midboss", "boss"]:
			stretches[-1].append(event.d)
			stretches.append([])
		elif event.type in ["wave", "train", "surge", "bulge"]:
			stretches[-1].append(float(event.get("site", event.d + event.get("ahead", 90.0))))
	stretches = stretches.filter(func(stretch: Array) -> bool: return stretch.size() > 2)
	for stretch in stretches:
		stretch.sort()
	return stretches


func test_something_to_hit_is_never_far_off_and_there_is_room_to_breathe() -> void:
	for number in [1, 2, 3, 4]:
		var breaths := 0
		for stretch in _fights(number):
			for i in range(1, stretch.size()):
				var gap: float = stretch[i] - stretch[i - 1]
				var before_the_boss: bool = i == stretch.size() - 1
				breaths += int(gap >= BREATH)
				check(gap <= QUIET or before_the_boss, "stage %d has nothing for %.0f m after %.0f" % [number, gap, stretch[i - 1]])
		check(breaths >= BREATHS, "stage %d lets the tank breathe %d times" % [number, breaths])


func test_camps_are_in_place_before_the_tank_is_near() -> void:
	for number in [1, 2, 3, 4]:
		for event in (_stages[number - 1].new() as StageDef).events(false):
			if event.has("site") and event.d > 1.0:
				check(event.site - event.d >= IN_PLACE, "stage %d sets the %s at %.0f down %.0f m ahead" % [number, event.get("kind", event.type), event.site, event.site - event.d])


func test_every_stage_sends_threats_from_behind_and_from_the_flanks_or_close_cover() -> void:
	for number in [3, 4]:
		var entries: Array[Dictionary] = []
		for event in _waves(number):
			entries.append(event)
			entries.append_array(event.get("squad", []))
		var behind := entries.filter(func(e: Dictionary) -> bool: return e.get("formation", "") == "behind").size()
		var flank := entries.filter(func(e: Dictionary) -> bool: return e.get("formation", "") == "flank" or e.get("close", false)).size()
		check(behind >= 2, "stage %d comes up behind the tank %d times" % [number, behind])
		check(flank >= 2, "stage %d breaks in from the flanks or close cover %d times" % [number, flank])


func test_the_hind_hunts_the_viaduct_and_the_canyon() -> void:
	var hinds := _waves(2).filter(func(e: Dictionary) -> bool: return e.kind == "hind" or e.get("squad", []).any(func(m: Dictionary) -> bool: return m.kind == "hind"))
	check(hinds.any(func(e: Dictionary) -> bool: return e.d >= Stage2.SECTION_STARTS[Stage2.Section.VIADUCT] and e.d < Stage2.SECTION_STARTS[Stage2.Section.PLAZA]), "the first Hind meets the tank on the viaduct")
	check(hinds.any(func(e: Dictionary) -> bool: return e.d >= Stage2.SECTION_STARTS[Stage2.Section.CANYON] and e.d < Stage2.SECTION_STARTS[Stage2.Section.BAY]), "and another hunts it through the canyon")


func test_street_hunters_close_to_fire_from_inside_80_m_of_a_driving_tank() -> void:
	for spec: Array in [[2, Kain], [2, Hind], [3, Hind]]:
		var world := stage("", false, spec[0])
		world.director.events.clear()
		world.rail.mode = Rail.Mode.HOLD
		var tank := world.player
		var d := Course.to_course(tank.global_position).x
		var hunter: Enemy = (spec[1] as GDScript).new()
		hunter.position = Course.ground_at(d + 95.0, 0.0) + (Vector3.UP * 5.0 if hunter is Hind else Vector3.ZERO)
		world.add_enemy(hunter)
		hunter.set("_attack_timer", 0.0)
		var farthest := 0.0
		var last := world.projectiles.size()
		for i in 400:
			d += 23.0 * 0.025
			tank.global_position = Course.to_world(d, 0.0, tank.global_position.y)
			hunter.behave(0.025)
			if world.projectiles.size() > last:
				farthest = maxf(farthest, Course.to_course(hunter.global_position).x - d)
			last = world.projectiles.size()
		var label := "stage %d %s" % [spec[0], (spec[1] as GDScript).get_global_name()]
		check(farthest > 0.0, "%s fires while the tank drives" % label)
		check(farthest <= 80.0, "%s fires from at most 80 m ahead (farthest %.0f m)" % [label, farthest])


## Where a structure box stands at the enemy's x and z: its top, or -INF.
func _deck_under(at: Vector3) -> float:
	var top := -INF
	for box: Dictionary in Course.structure_boxes:
		var local: Vector3 = box.pose.affine_inverse() * at
		if absf(local.x) < box.size.x * 0.5 and absf(local.z) < box.size.z * 0.5:
			top = maxf(top, box.pose.origin.y + box.size.y)
	return top


func _inside_structure(at: Vector3) -> bool:
	for box: Dictionary in Course.structure_boxes:
		var local: Vector3 = box.pose.affine_inverse() * at
		if absf(local.x) < box.size.x * 0.5 - 0.5 and absf(local.z) < box.size.z * 0.5 - 0.5 and local.y > 0.5 and local.y < box.size.y - 0.5:
			return true
	return false


func test_every_scripted_enemy_appears_where_it_can_stand_or_float() -> void:
	for number in [2, 3, 4]:
		var world := stage("", false, number)
		world.process_mode = Node.PROCESS_MODE_DISABLED
		var stage_def: StageDef = [Stage2, Stage3, Stage4][number - 2].new()
		for hard in [false, true]:
			for event in stage_def.events(hard).filter(func(e: Dictionary) -> bool: return e.type == "wave"):
				world.rail.d = event.d
				world.player._place(event.d)
				for enemy in world.director.spawn_wave(event):
					var at := enemy.global_position
					var course := Course.to_course(at)
					var where := "stage %d%s wave %s at d=%.0f: %s at d=%.0f u=%.1f" % [number, " hard" if hard else "", event.kind, event.d, enemy.get_script().get_global_name(), course.x, course.y]
					if not enemy.flying:
						check(not _inside_structure(at), where + " is not inside a structure")
					if enemy is DroneBoat or enemy is TorpedoBoat or enemy is SeaMine or (enemy is Mortar and enemy.naval):
						check(Water.surface_at(at) > Course.height_at(at), where + " floats on water")
					elif not enemy.flying:
						# A burrower swims through the sand, quicksand included.
						check(enemy is Burrower or Course.stage.quicksand_at(course.x, course.y).z <= 0.0, where + " is not in quicksand")
						if at.y > Course.height_at(at) + 1.5:
							check(absf(_deck_under(at) - at.y) < 1.5, where + " stands on a deck")
					enemy.despawn()


func test_hard_mode_keeps_close_and_flanking_escorts_where_normal_mode_puts_them() -> void:
	for number in [2, 3, 4]:
		var stage_def: StageDef = [Stage2, Stage3, Stage4][number - 2].new()
		var squads := func(hard: bool) -> Array: return stage_def.events(hard).filter(func(e: Dictionary) -> bool: return e.type == "wave" and e.has("squad"))
		var hard_squads: Array = squads.call(true)
		for event: Dictionary in squads.call(false):
			var twin: Dictionary = hard_squads.filter(func(h: Dictionary) -> bool: return h.d == event.d and h.kind == event.kind)[0]
			for i in event.squad.size():
				var member: Dictionary = event.squad[i]
				if member.get("close", false) or member.get("formation", "") in ["behind", "flank"]:
					check_eq(twin.squad[i].ahead, member.ahead, "stage %d %s at %.0f m: hard mode keeps its %s escort's slot" % [number, event.kind, event.d, member.kind])
