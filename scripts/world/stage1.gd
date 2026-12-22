class_name Stage1
extends StageDef
## Stage 1 "Hypha": over the pass and down the rice terraces into the village valley, along the reservoir's causeway,
## over the broken highway and up to the dam. Each section is one toy: it is met alone, then with enemies standing where
## it can reach them, then in the largest form the section has room for.
##   Terraces: wrapped silage bales roll down the hill and bowl over whatever dozes on it.
##   Village: greenhouses to plough through, and pylons that take each other down.
##   School: the colossus.
##   Causeway: sluice gates that flood the paddies below the road.
##   Highway: a leap over the missing span, a jam of fuel tankers, and the last bales down the off-ramp.
## Enemies stand at fixed places (`site`), in sight long before the tank reaches them.

enum Section { FARM, VILLAGE, SCHOOL, RESERVOIR, OVERPASS, ARENA }

const SECTION_STARTS := [0.0, 560.0, 1450.0, 1760.0, 2660.0, 3420.0]
const WATER_LEVEL := -2.2
const DECK_HEIGHT := 11.0
const RAMP_UP := Vector2(2860.0, 2980.0) ## Highway embankment rises over this span of d.
const RAMP_DOWN := Vector2(3300.0, 3400.0)
const DECK_GAP := Vector3(3100.0, 3128.0, 3148.0) ## The missing span: its near edge, its far edge and the top of the slab that hangs down into it.
const UNDERPASS_D := 2750.0 ## An elevated highway crosses overhead here.
const SCHOOL_YARD := Vector2(1560.0, 1700.0)
const MIDBOSS_D := 1655.0
const ARENA_CENTER_D := 3530.0
const ARENA_RADIUS := 85.0
const DAM_D := 3640.0
const RESERVOIR_D := Vector2(1740.0, 2700.0) ## Along the road, as far as the reservoir's surface reaches.
const RESERVOIR_U := Vector2(-135.0, -8.0) ## Across it.
const CAUSEWAY := Vector4(1820.0, 1890.0, 2540.0, 2620.0) ## Where the road runs on a dike between the lake and the sunken paddies.
const CAUSEWAY_LIMIT := 10.0
const NARROWS := Vector4(1730.0, 1775.0, 2650.0, 2700.0) ## Where the tank is kept to the dike: from before the lake begins until after it ends.
const PADDY_FLOOR := -7.5 ## Of the paddies below the causeway.
const BREACH := Vector2(2262.0, 2284.0) ## Where the causeway has given way.

## The road's height along the stage: the pass, a shelf half-way down the terraces, the valley floor.
const RELIEF: Array[Vector2] = [Vector2(156.0, 46.0), Vector2(292.0, 18.0), Vector2(390.0, 18.0), Vector2(486.0, 0.0)]
const PASS := Vector4(30.0, 110.0, 158.0, 260.0) ## The hills close in on the road over the pass and fall back once it is over.
const TERRACE := 3.0 ## Height of one paddy step down the hillside.
## Launch ramps across the whole road: the pass, the village levee, the breach in the causeway, the broken deck.
const RAMPS: Array[Dictionary] = [
	{"d": 144.0, "length": 18.0, "rise": 3.0, "u": 0.0, "half": 34.0},
	{"d": 980.0, "length": 26.0, "rise": 5.0, "u": 0.0, "half": 34.0},
	{"d": 2242.0, "length": 20.0, "rise": 3.4, "u": 0.0, "half": 13.0},
	{"d": 3076.0, "length": 24.0, "rise": 4.4, "u": 0.0, "half": 14.0},
]
const SIGHT := 165.0 ## A placed pack is there from this far off, small in the haze.
const DOWNHILL := 1.5 ## How strongly a slope speeds the tank up or slows it down.

## Where the toys stand, shared by the scenery that builds them and the events that put enemies in their way.
const BALES: Array[Vector2] = [Vector2(84.0, 0.0), Vector2(322.0, -8.0), Vector2(330.0, 8.0), Vector2(388.0, -7.0), Vector2(390.0, 0.0), Vector2(388.0, 7.0),
	Vector2(3306.0, -6.0), Vector2(3308.0, 0.0), Vector2(3306.0, 6.0)]
const GREENHOUSES := [[590.0, 11, -11.0], [596.0, 12, 0.0], [604.0, 10, 11.0]] ## Tunnels of vinyl: [first d, segments, u].
const GREENHOUSE_STEP := 8.0
const PYLONS: Array[Vector2] = [Vector2(760.0, 15.0), Vector2(784.0, 15.5), Vector2(808.0, 15.0), Vector2(832.0, 15.5), Vector2(856.0, 15.0), Vector2(880.0, 15.5), Vector2(904.0, 15.0)]
## The second row crosses the road from side to side.
const CROSSING: Array[Vector2] = [Vector2(1236.0, 13.0), Vector2(1254.0, -12.0), Vector2(1272.0, 12.0), Vector2(1290.0, -12.0), Vector2(1308.0, 12.0), Vector2(1326.0, -13.0)]
const STATION := Vector2(1140.0, -13.0)
## Sluice gates on the causeway's right shoulder: [d, how far the flood runs, half its width].
const SLUICES := [[1940.0, 130.0, 24.0], [2110.0, 130.0, 26.0], [2350.0, 170.0, 30.0]]
const SLUICE_U := 13.5
const FLOOD_U := 42.0 ## The middle of the paddies the floods run down.
const TANKERS: Array[Vector2] = [Vector2(3190.0, -5.0), Vector2(3203.0, 3.0), Vector2(3216.0, -4.0), Vector2(3229.0, 4.0), Vector2(3242.0, -3.0), Vector2(3255.0, 5.0)]
const AMBUSH_HOUSES := [745.0, 930.0, 1070.0, 1210.0, 2700.0, 2800.0, 2840.0] ## Hard mode hides an enemy in each.

## The road plan: straight before the start (where the debug room sits), through the schoolyard,
## under the crossing highway and into the arena. Every bend keeps its radius above the terrain's
## half width, so the valley never folds over itself.
const PLAN := [
	[650.0, 0.0], [260.0, 60.0], [90.0, 0.0], [360.0, -90.0], [150.0, 0.0], [320.0, 75.0], [430.0, 0.0],
	[400.0, -90.0], [90.0, 0.0], [370.0, 90.0], [180.0, 0.0], [250.0, -45.0], [900.0, 0.0],
]

var _noise := make_noise(7, 0.004)
var _detail := make_noise(11, 0.05)
var _fungus := make_noise(23, 0.018)


func _init() -> void:
	number = 1
	par = 1000000.0
	plan = PLAN
	section_starts.assign(SECTION_STARTS)
	checkpoints = {"": 0.0, "midboss": MIDBOSS_D - 110.0, "boss": SECTION_STARTS[Section.ARENA] - 40.0, "duel": Director.DUEL_D}
	coax_tiers = {"midboss": 2, "boss": 3}
	midboss_d = MIDBOSS_D
	arena_center_d = ARENA_CENTER_D
	arena_radius = ARENA_RADIUS
	sky_top = Color("8f9fe0")
	sky_horizon = Color("f7d6c4")
	sky_ground = Color("c3a6e8")
	ambient = Color("b8a8d8")
	fog_color = Color("f3d9d0")
	sun_color = Color("fff0dc")
	sun_energy = 1.05


func music(section: int) -> String:
	match section:
		Section.ARENA:
			return ""
		Section.SCHOOL, Section.RESERVOIR, Section.OVERPASS:
			return "res://assets/music/stage_b.ogg"
	return "res://assets/music/stage_a.ogg"


func water_surface(c: Vector2) -> float:
	if c.x >= RESERVOIR_D.x and c.x <= RESERVOIR_D.y and c.y >= RESERVOIR_U.x and c.y <= RESERVOIR_U.y and is_water(c.x, c.y):
		return WATER_LEVEL
	return -INF


func is_water(d: float, u: float) -> bool:
	return height(d, u) < WATER_LEVEL


## The reservoir surface: a strip following the bend over the basin, reaching under its banks.
func water_mesh() -> ArrayMesh:
	var vertices := PackedVector3Array()
	var d := RESERVOIR_D.x
	while d < RESERVOIR_D.y:
		for step in [0.0, 20.0]:
			var a := Course.to_world(d + step, RESERVOIR_U.y, WATER_LEVEL)
			var b := Course.to_world(d + step, RESERVOIR_U.x, WATER_LEVEL)
			vertices.append(a)
			vertices.append(b)
		d += 20.0
	var triangles := PackedVector3Array()
	for i in range(0, vertices.size(), 4):
		triangles.append_array([vertices[i], vertices[i + 1], vertices[i + 3], vertices[i], vertices[i + 3], vertices[i + 2]])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = triangles
	var normals := PackedVector3Array()
	normals.resize(triangles.size())
	normals.fill(Vector3.UP)
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Half width of the flat valley floor around the road.
func valley_half_width(d: float) -> float:
	var width := 34.0
	width = lerpf(width, 17.0, band(d, PASS.x, PASS.y, PASS.z, PASS.w))
	width = lerpf(width, 46.0, band(d, PASS.z, PASS.w, 480.0, 560.0))
	width = lerpf(width, 70.0, band(d, 1500.0, 1580.0, 1690.0, 1760.0))
	width = lerpf(width, ARENA_RADIUS + 25.0, band(d, 3390.0, 3450.0, 3700.0, 3800.0))
	return width


func deck_blend(d: float) -> float:
	return band(d, RAMP_UP.x, RAMP_UP.y, RAMP_DOWN.x, RAMP_DOWN.y)


## How far the road at `d` runs on the causeway (0..1).
func causeway(d: float) -> float:
	return band(d, CAUSEWAY.x, CAUSEWAY.y, CAUSEWAY.z, CAUSEWAY.w)


func lateral_limit(d: float) -> float:
	if deck_blend(d) > 0.5:
		return 12.0
	return lerpf(super(d), CAUSEWAY_LIMIT, band(d, NARROWS.x, NARROWS.y, NARROWS.z, NARROWS.w))


## The road's own height on the way down from the pass.
func relief(d: float) -> float:
	return profile(RELIEF, d)


## The hillside beside the road, cut into level paddies with banks between them that a tank can still climb.
func _terraces(d: float) -> float:
	var step := relief(d) / TERRACE
	return (floorf(step) + smoothstep(0.35, 1.0, step - floorf(step))) * TERRACE


func pace_at(d: float) -> float:
	return 1.0 + clampf((relief(d - 2.0) - relief(d + 2.0)) / 4.0 * DOWNHILL, -0.4, 0.4)


func ramp_at(d: float, u: float) -> float:
	for ramp in RAMPS:
		var share := ramp_share(ramp, d, u)
		if share >= 0.0:
			return share
	return -1.0


## How deep the missing span lets the deck's road fall, 0..1.
func deck_gap(d: float) -> float:
	return smoothstep(DECK_GAP.x, DECK_GAP.x + 2.0, d) * (1.0 - smoothstep(DECK_GAP.y, DECK_GAP.z, d))


func height(d: float, u: float) -> float:
	var au := absf(u)
	var half := valley_half_width(d)
	var h := _noise.get_noise_2d(d, u) * 1.2
	# Hills and mountains rise beyond the valley floor.
	var rise := smoothstep(half, half + 70.0, au)
	h += rise * (22.0 + 26.0 * (_noise.get_noise_2d(d * 0.6 + 500.0, u * 0.6) + 0.5)) + rise * rise * 18.0
	h += _detail.get_noise_2d(d, u) * 0.35 * (0.3 + rise)
	var section := section_at(d)
	# Rice paddies: flat terraces stepping down toward the road, with raised dikes between plots.
	var paddy := band(d, -100.0, 20.0, 1500.0, 1560.0) * smoothstep(7.0, 9.0, au) * (1.0 - rise)
	if paddy > 0.0:
		var plot := _paddy_plot(d, u)
		var terrace := floorf(au / 18.0) * 0.45 - 0.5
		h = lerpf(h, terrace + plot.y * 0.25, paddy)
	# The road is a slightly raised, flat strip.
	var road := 1.0 - smoothstep(4.0, 6.0, au)
	h = lerpf(h, 0.15 + _noise.get_noise_2d(d, 0.0) * 0.8, road * (1.0 - rise))
	# Reservoir: water on the left of the road, behind a low embankment.
	if section == Section.RESERVOIR or d > section_starts[Section.RESERVOIR] - 60.0:
		var lake := band(d, 1760.0, 1840.0, 2560.0, 2680.0)
		var basin := smoothstep(-16.0, -34.0, u) * (1.0 - smoothstep(-95.0, -125.0, u))
		h = lerpf(h, -6.0, lake * basin)
	# Highway embankment.
	var deck := deck_blend(d)
	if deck > 0.0:
		var on_deck := 1.0 - smoothstep(15.0, 22.0, au)
		h = lerpf(h, lerpf(DECK_HEIGHT * deck, 1.0, deck_gap(d)), on_deck)
	# Below the causeway's right shoulder lie paddies deeper than the lake: whatever the gates let out runs down them.
	var dike := causeway(d)
	if dike > 0.0:
		var plot := _paddy_plot(d, u)
		var sunken := smoothstep(15.0, 26.0, u) * (1.0 - smoothstep(78.0, 104.0, u))
		h = lerpf(h, PADDY_FLOOR + plot.y * 0.5, dike * sunken)
		# It has given way in one place, down to a bed of rubble the lake trickles over.
		h = lerpf(h, -1.4, dike * band(d, BREACH.x, BREACH.x + 1.5, BREACH.y - 6.0, BREACH.y + 4.0) * (1.0 - smoothstep(16.0, 22.0, au)))
	for ramp in RAMPS:
		h += ramp_rise(ramp, d, u)
	h += lerpf(relief(d), _terraces(d), smoothstep(10.0, 17.0, au) * (1.0 - smoothstep(0.0, 0.2, rise)))
	# The schoolyard and boss arena are flat.
	var yard := band(d, SCHOOL_YARD.x - 30.0, SCHOOL_YARD.x, SCHOOL_YARD.y, SCHOOL_YARD.y + 30.0) * (1.0 - smoothstep(50.0, 62.0, au))
	h = lerpf(h, 0.3, yard)
	var arena := band(d, 3400.0, 3440.0, DAM_D + 2.0, DAM_D + 6.0) * (1.0 - smoothstep(ARENA_RADIUS, ARENA_RADIUS + 15.0, au))
	h = lerpf(h, 0.2 + _noise.get_noise_2d(d, u) * 0.6, arena)
	# Behind the dam the reservoir bed is a bank as high as the wall's back face (see Dam), which
	# stands on the flat arena floor in front of it.
	h = lerpf(h, maxf(h, 27.0), smoothstep(DAM_D + 4.0, DAM_D + 7.0, d))
	return h


## Returns (plot id hash, dike amount 0..1) for paddy plots of about 18 × 24 m.
func _paddy_plot(d: float, u: float) -> Vector2:
	var cell := Vector2(floorf(d / 24.0), floorf(u / 18.0))
	var local := Vector2(fposmod(d, 24.0), fposmod(u, 18.0))
	var edge := minf(minf(local.x, 24.0 - local.x), minf(local.y, 18.0 - local.y))
	return Vector2(fposmod(sin(cell.dot(Vector2(12.9898, 78.233))) * 43758.5453, 1.0), 1.0 - smoothstep(0.4, 1.0, edge))


## How overgrown the ground is (0..1). Fungus thickens as the stage goes on.
func fungus_at(d: float, u: float) -> float:
	var progress := clampf(d / 3400.0, 0.0, 1.0)
	var n := _fungus.get_noise_2d(d, u) * 0.5 + 0.5
	return smoothstep(0.8 - progress * 0.14, 0.88 - progress * 0.14, n)


func ground_color(d: float, u: float, h: float, slope: float) -> Color:
	var au := absf(u)
	var rise := smoothstep(valley_half_width(d), valley_half_width(d) + 70.0, au)
	var color := Palette.SAGE
	var ramp := ramp_at(d, u)
	if ramp >= 0.0 and au < lateral_limit(d) + 2.0:
		return Palette.CREAM if int(ramp * 6.0) % 2 == 0 else (Palette.AMBER if ramp > 0.6 else Palette.OCHRE)
	h -= relief(d)
	if d > DAM_D + 3.0 and d < DAM_D + 9.0:
		color = Palette.STONE # The bank the dam's back face leans on.
	elif causeway(d) > 0.5 and u > 14.0 and rise < 0.9:
		# The sunken paddies: flooded plots between dikes, with the causeway's stone facing above them.
		var wet := _paddy_plot(d, u)
		color = Palette.STONE if u < 26.0 and slope > 0.25 else (Palette.PINE if wet.y > 0.5 else (Palette.LEAF if wet.x > 0.45 else Palette.BUTTER))
	elif h < WATER_LEVEL + 0.4:
		color = Palette.OCHRE if h > WATER_LEVEL - 0.6 else Palette.TEAL
	elif au < 5.0 and deck_blend(d) < 0.5:
		color = Palette.CONCRETE if section_at(d) != Section.FARM else Palette.OCHRE
		if absf(au - 2.6) < 0.15 and section_at(d) >= Section.VILLAGE:
			color = Palette.CREAM
	elif deck_blend(d) > 0.9 and au < 15.0:
		color = Palette.STONE if au < 13.0 else Palette.CONCRETE
		if absf(u) < 0.25 and fposmod(d, 12.0) < 6.0:
			color = Palette.BUTTER
	elif band(d, SCHOOL_YARD.x - 20.0, SCHOOL_YARD.x, SCHOOL_YARD.y, SCHOOL_YARD.y + 20.0) > 0.5 and au < 55.0:
		color = Palette.OCHRE if au > 3.0 else Palette.PEACH
	elif slope > 0.32 and au > 12.0 and rise < 0.08 and d > 100.0 and d < RELIEF[-1].x + 10.0:
		color = Palette.PINE if slope < 0.7 else Palette.OCHRE # The banks between the terraces.
	elif band(d, -100.0, 20.0, 1500.0, 1560.0) > 0.5 and au > 8.0 and rise < 0.2:
		var plot := _paddy_plot(d, u)
		if plot.y > 0.5:
			color = Palette.PINE if section_at(d) == Section.VILLAGE else Palette.SAGE
		elif section_at(d) == Section.VILLAGE and plot.x > 0.55:
			color = Palette.SAGE
		else:
			color = Palette.BUTTER if plot.x > 0.35 else Palette.STRAW
	elif rise > 0.35:
		color = Palette.PINE if slope < 0.9 else Palette.MOSS
		if h > 36.0 and slope < 0.7:
			color = Palette.SAGE
	if fungus_at(d, u) > 0.5 and h > WATER_LEVEL:
		color = Palette.FUNGUS if fungus_at(d, u) > 0.8 else Palette.LILAC
	return color


func events(hard: bool) -> Array[Dictionary]:
	var e: Array[Dictionary] = []
	var wave := func(d: float, kind: String, extra: Dictionary) -> void:
		var event := {"d": d, "type": "wave", "kind": kind}
		event.merge(extra)
		e.append(event)
	# A pack standing at `site`, dozing until the tank comes within `wake` metres; it is in place from far off.
	var pack := func(site: float, kind: String, count: int, extra: Dictionary) -> void:
		var event := {"count": count, "site": site, "formation": "pins", "spacing": 3.6, "u": 0.0, "wake": 42.0}
		event.merge(extra, true)
		wave.call(maxf(site - SIGHT, 1.0), kind, event)

	# The terraces. The first bale lies in the tank's path: it runs over the pass ahead of the leap and into the pack on
	# the slope. The shelf offers two bales for two packs, with the first flyers over them, and from its edge three
	# bales go down at once on everything at the foot of the hill.
	pack.call(236.0, "crawler", 10, {})
	wave.call(236.0, "sporefly", {"count": 3, "formation": "v", "height": 8.0, "spacing": 6.0})
	pack.call(362.0, "crawler", 6, {"u": -9.0})
	pack.call(368.0, "husk", 2, {"u": 9.0, "formation": "column", "spacing": 7.0})
	pack.call(462.0, "crawler", 6, {"u": -10.0})
	pack.call(466.0, "husk", 3, {"spacing": 5.5})
	pack.call(462.0, "crawler", 6, {"u": 10.0})
	wave.call(500.0, "sporefly", {"count": 2, "formation": "behind", "spacing": 10.0})

	# The village. Greenhouses full of crawlers, one tunnel per lane. Then the pylons along the right shoulder with
	# mortars rooted under them. The levee throws the tank onto a pack in the dry stream; the filling station is a bomb
	# with a crowd round it; and the second row of pylons comes down across the road on a column of husks.
	for tunnel: Array in GREENHOUSES:
		pack.call(tunnel[0] + 22.0, "crawler", 4, {"u": tunnel[2], "formation": "column", "spacing": 13.0, "wake": 14.0, "hard_scale": 1.0})
	pack.call(796.0, "spitter", 4, {"u": 15.2, "formation": "column", "spacing": 24.0, "wake": 95.0})
	pack.call(820.0, "husk", 3, {"u": 15.2, "formation": "column", "spacing": 24.0, "wake": 30.0})
	wave.call(800.0, "sporefly", {"count": 3, "formation": "line", "height": 7.0, "u": -6.0, "spacing": 7.0})
	pack.call(1036.0, "crawler", 10, {"wake": 22.0, "spacing": 3.0})
	wave.call(960.0, "sporefly", {"count": 3, "formation": "v", "height": 10.0, "spacing": 6.0})
	pack.call(STATION.x - 6.0, "crawler", 6, {"u": STATION.y + 7.0, "formation": "ring", "spacing": 5.0, "wake": 34.0})
	pack.call(STATION.x + 10.0, "husk", 2, {"u": STATION.y + 4.0, "formation": "line", "spacing": 5.0, "drop": "coax"})
	pack.call(1262.0, "husk", 4, {"formation": "column", "spacing": 17.0, "wake": 50.0})
	pack.call(1256.0, "crawler", 6, {"u": 3.0, "formation": "scatter", "spacing": 9.0, "wake": 36.0})
	wave.call(1330.0, "sporefly", {"count": 2, "formation": "behind", "spacing": 9.0})

	# Branch school: the mid-boss holds the rail.
	e.append({"d": 1470.0, "type": "checkpoint", "name": "midboss"})
	wave.call(1500.0, "crawler", {"count": 4, "formation": "scatter", "spacing": 20.0, "ahead": 60.0})
	e.append({"d": MIDBOSS_D - 110.0, "type": "midboss", "kind": "colossus", "hold": MIDBOSS_D - 56.0})

	# The causeway. Mortars and packs hold the paddies below the road, out of ramming reach: a gate on the shoulder takes
	# them all. First a sleeping pack, then a battery that is already firing, then the lot in the storm, with flyers off
	# the lake side all the way and a leap over the breach onto a husk pair in between.
	wave.call(1850.0, "sporefly", {"count": 3, "formation": "line", "height": 2.0, "u": -22.0, "spacing": 5.0, "ahead": 80.0})
	pack.call(1985.0, "crawler", 10, {"u": FLOOD_U, "spacing": 5.0, "wake": 26.0})
	pack.call(2030.0, "spitter", 2, {"u": FLOOD_U, "formation": "line", "spacing": 18.0, "wake": 70.0})
	wave.call(2030.0, "sporefly", {"count": 4, "formation": "ring", "height": 3.0, "u": -20.0, "spacing": 5.0, "stagger": 0.18})
	pack.call(2150.0, "spitter", 5, {"u": FLOOD_U - 4.0, "spacing": 11.0, "wake": 120.0})
	pack.call(2140.0, "husk", 3, {"u": FLOOD_U - 14.0, "formation": "column", "spacing": 14.0, "wake": 30.0})
	e.append({"d": 2170.0, "type": "storm", "duration": 24.0})
	pack.call(2298.0, "husk", 2, {"formation": "line", "spacing": 6.0, "wake": 24.0})
	pack.call(2302.0, "crawler", 5, {"formation": "scatter", "spacing": 5.0, "wake": 24.0})
	pack.call(2385.0, "crawler", 15, {"u": FLOOD_U - 6.0, "spacing": 4.6, "wake": 30.0, "hard_scale": 1.0})
	pack.call(2440.0, "spitter", 5, {"u": FLOOD_U - 2.0, "formation": "line", "spacing": 10.0, "wake": 130.0})
	pack.call(2460.0, "husk", 4, {"u": FLOOD_U - 8.0, "formation": "line", "spacing": 9.0, "wake": 60.0})
	wave.call(2330.0, "sporefly", {"count": 3, "formation": "behind", "spacing": 9.0})
	wave.call(2420.0, "sporefly", {"count": 4, "formation": "v", "height": 7.0, "u": -8.0, "spacing": 6.0})
	wave.call(2560.0, "husk", {"count": 1, "u": 0.0, "ahead": 90.0, "drop": "repair"})

	# The highway. A crowd shelters under the crossing: knock a pier out and its deck comes down on them. Then up onto
	# the deck, over the missing span onto the pack beyond it, through a jam of fuel tankers, and the last bales go
	# down the off-ramp into the mouth of the arena.
	pack.call(UNDERPASS_D - 3.0, "crawler", 6, {"u": -9.0, "formation": "scatter", "spacing": 6.0, "wake": 34.0})
	pack.call(UNDERPASS_D - 3.0, "husk", 3, {"u": 9.0, "formation": "line", "spacing": 5.0, "wake": 34.0})
	wave.call(2760.0, "sporefly", {"count": 3, "formation": "behind", "spacing": 9.0})
	pack.call(2930.0, "spitter", 2, {"formation": "line", "spacing": 14.0, "wake": 90.0})
	wave.call(2960.0, "sporefly", {"count": 4, "formation": "ring", "height": 9.0, "spacing": 8.0, "stagger": 0.15})
	pack.call(3150.0, "crawler", 8, {"formation": "scatter", "spacing": 8.0, "wake": 20.0})
	for i in TANKERS.size() - 1:
		pack.call(TANKERS[i].x + 6.5, "husk" if i % 2 == 0 else "crawler", 1 if i % 2 == 0 else 3, {"u": -TANKERS[i].y * 0.6, "formation": "line", "spacing": 3.0, "wake": 46.0, "hard_scale": 1.0})
	e.append({"d": 3262.0, "type": "pickup", "id": "atgm", "ahead": 24.0})
	pack.call(3366.0, "husk", 3, {"u": -4.0, "spacing": 6.0, "wake": 36.0})
	pack.call(3372.0, "crawler", 10, {"u": 3.0, "spacing": 3.4, "wake": 36.0})
	e.append({"d": 3395.0, "type": "checkpoint", "name": "boss"})
	e.append({"d": 3465.0, "type": "boss", "kind": "gunship"})

	if hard:
		for i in AMBUSH_HOUSES.size():
			e.append({"d": AMBUSH_HOUSES[i] - 320.0, "type": "ambush", "building_d": AMBUSH_HOUSES[i], "kind": "sporefly" if i % 2 == 0 else "husk"})
		# Hard adds flankers between the set pieces.
		wave.call(690.0, "sporefly", {"count": 3, "formation": "line", "height": 7.0, "spacing": 10.0})
		wave.call(1100.0, "crawler", {"count": 3, "formation": "flank", "u": 1.0, "spacing": 6.0, "ahead": 10.0})
		wave.call(1800.0, "husk", {"count": 2, "formation": "sides", "spacing": 9.0, "ahead": 100.0})
		wave.call(2820.0, "crawler", {"count": 3, "formation": "flank", "u": -1.0, "spacing": 6.0, "ahead": 15.0})
	return e
