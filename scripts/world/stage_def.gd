class_name StageDef
extends RefCounted
## What differs from stage to stage: road plan, sections, geography, water, encounters, look and
## music. `Course` keeps the road machinery and asks the active stage for everything else.

var number := 1
var plan_start := -500.0 ## Where the road plan begins; the road runs straight before it.
var plan: Array = [] ## [length, turn in degrees] pieces from plan_start.
var section_starts: Array[float] = []
var par := 300000.0 ## What a steady run scores: untouched it ranks A; an S takes more style than that.
var checkpoints := {"": 0.0} ## Name -> rail distance to start from.
var coax_tiers := {} ## Checkpoint name -> the coax tier a run starts with there.
var start_rws := false ## Whether the tank starts with the RWS fitted.
var city := false ## A street fight: hunters take cover, hold firing spots and walk in from the haze.
var street_level := 0.0 ## Height of the street (or flood) low-flying aircraft keep above.
var standoff := 1.0 ## How far ahead of the tank hunters hold, relative to stage 1.
var wade_scale := 0.0 ## Share of cruise the rail may run at in water; 0 uses the tuned `Rail.WADE_SPEED`.
var water_slows := false ## Whether wading changes how the tank drives.
var midboss_d := 0.0
var arena_center_d := 0.0
var arena_radius := 0.0
var arenas: Array[Dictionary] = [] ## Bounded all-range spaces: {d, radius}.
var structures: Array[Dictionary] = [] ## Solid boxes in the road frame: {kind, d, u, size, y, yaw, variant}.
## Non-colliding skyline blocks behind the front towers: {"d", "u", "size", "variant"}; size.y includes the sunken base.
var backdrop: Array[Dictionary] = []

## The sky, fog and sun.
var sky_top := Color.WHITE
var sky_horizon := Color.WHITE
var sky_ground := Color.WHITE
var ambient := Color.WHITE
var ambient_energy := 0.5
var fog_color := Color.WHITE
var storm_color := Palette.BLUSH ## Fog the storm event thickens the haze to.
var storm_motes: Array[Color] = [Palette.FUNGUS, Palette.BLUSH, Palette.LILAC] ## What drifts across the view in the storm.
var storm_wind := 0.0 ## 0 lets storm motes drift; 1 drives them as fast streaks under a veil (a sand storm).
var fog_begin := 90.0
var fog_end := 420.0
var sun_rotation := Vector3(-32.0, 125.0, 0.0)
var sun_color := Color.WHITE
var sun_energy := 1.0


## The definition of stage `number` (1-based).
static func of(number: int) -> StageDef:
	return [Stage1, Stage2, Stage3, Stage4][number - 1].new()


func section_at(d: float) -> int:
	var result := 0
	for i in section_starts.size():
		if d >= section_starts[i]:
			result = i
	return result


## The all-range space nearest the current rail hold; stage 1 keeps its original single arena.
func arena_at(d: float) -> Dictionary:
	var result := {"d": arena_center_d, "radius": arena_radius}
	var nearest := INF
	for arena in arenas:
		if absf(arena.d - d) < nearest:
			nearest = absf(arena.d - d)
			result = arena
	return result


## Ground height at course distance d and lateral offset u.
func height(_d: float, _u: float) -> float:
	return 0.0


func ground_color(_d: float, _u: float, _h: float, _slope: float) -> Color:
	return Palette.SAGE


## How overgrown the ground is (0..1).
func fungus_at(_d: float, _u: float) -> float:
	return 0.0


## Half width of the flat valley floor around the road.
func valley_half_width(_d: float) -> float:
	return 34.0


## How far the road is raised onto a highway deck (0..1).
func deck_blend(_d: float) -> float:
	return 0.0


## How far up a launch ramp's track (d, u) lies, 0 at its foot to 1 at its lip, or -1 off every ramp. A drift on
## the track speeds the rail up, and a tank that drives off the lip flies.
func ramp_at(_d: float, _u: float) -> float:
	return -1.0


## Height that changes while the stage is played (mounds, holes): added to `height` for everything that stands or
## drives on the ground, but never baked into the streamed terrain.
func dynamic_height(_d: float, _u: float) -> float:
	return 0.0


## What quicksand at (d, u) does to a tank: x and y pull it toward a centre in u and d (m/s) and z, 0..1, slows it.
func quicksand_at(_d: float, _u: float) -> Vector3:
	return Vector3.ZERO


## Called once quicksand has pulled a ground enemy under.
func swallow(_enemy: Enemy) -> void:
	pass


## How far to the side something reaching `half` to each side may roll at `d` before it bounces back (see Roller).
func roll_limit(d: float, _half: float) -> float:
	return lateral_limit(d) + 4.0


## How the lie of the road at `d` scales the rail's speed: above 1 the tank runs away downhill, below 1 it labours up.
func pace_at(_d: float) -> float:
	return 1.0


## Whether a ground crest at d throws a fast tank into the air (see Tank._leap).
func hops_at(_d: float) -> bool:
	return false


## Light the sky gives the scene at rail distance d.
func ambient_energy_at(_d: float) -> float:
	return ambient_energy


## The colour of that light.
func ambient_color_at(_d: float) -> Color:
	return ambient


## How much of the sun reaches the scene at rail distance d (a roof shuts it out).
func sun_scale_at(_d: float) -> float:
	return 1.0


## Maximum tank offset from the road centerline outside an all-range arena.
func lateral_limit(d: float) -> float:
	if deck_blend(d) > 0.5:
		return 12.0
	return maxf(valley_half_width(d) - 4.0, 14.0)


## Where the chase camera rides across the road (its u) while the tank is at `u` at rail distance `d`.
func camera_u(_d: float, u: float) -> float:
	return u * 0.75


## How high the chase camera rides over the ground when the rail is at `d`.
func camera_height(_d: float) -> float:
	return ChaseCamera.RAIL_HEIGHT


## The height of standing water at course position `c` (d, u), or -INF when there is none.
func water_surface(_c: Vector2) -> float:
	return -INF


## The flat surface mesh of the stage's water, or null.
func water_mesh() -> ArrayMesh:
	return null


func events(_hard: bool) -> Array[Dictionary]:
	return []


## Whether a wave or escort keeps its slot by the tank: close by, or coming up behind or from the flanks.
static func beside_tank(event: Dictionary) -> bool:
	return event.get("close", false) or event.get("formation", "") in ["behind", "flank"]


## The events a run plays: the editor's playtest or the saved data file for that difficulty when there is one, else the coded list.
func run_events(hard: bool) -> Array[Dictionary]:
	var edited: Variant = StageEvents.edited(number, hard)
	return events(hard) if edited == null else edited


## Music track for a section; empty leaves the current music (the boss event starts its own).
func music(_section: int) -> String:
	return ""


## Boss theme by phase; stages without a phase change keep the same track.
func boss_music(_phase := 0) -> String:
	return "res://assets/music/boss.ogg"


func fog_tint(_d: float) -> Color:
	return fog_color


func fog_distance(_d: float) -> float:
	return fog_end


## Where the boss appears: above the far side of the arena.
func boss_position() -> Vector3:
	return Course.to_world(arena_center_d + 70.0, 0.0, 45.0)


func in_arena(d: float, margin := 0.0) -> bool:
	for arena in arenas:
		if absf(d - arena.d) < arena.radius + margin:
			return true
	return false


func _structure(kind: String, d: float, u: float, size: Vector3, y: float, variant := 0, yaw := 0.0, tilt := Vector3.ZERO) -> void:
	structures.append({"kind": kind, "d": d, "u": u, "size": size, "y": y, "yaw": yaw, "tilt": tilt, "variant": variant})


## Adds a backdrop block unless it would touch the street, an arena's rim, a front structure or an earlier block.
func _backdrop(d: float, u: float, size: Vector3, variant: int) -> void:
	var rect := Rect2(d - size.z * 0.5, u - size.x * 0.5, size.z, size.x)
	for arena in arenas:
		var near := Vector2(clampf(arena.d, rect.position.x, rect.end.x), clampf(0.0, rect.position.y, rect.end.y))
		if near.distance_to(Vector2(arena.d, 0.0)) < arena.radius + 20.0:
			return
	if _backdrop_clear(rect):
		backdrop.append({"d": d, "u": u, "size": size, "variant": variant})


## Whether a (d, u) footprint overlaps neither the street, a front structure, nor another backdrop block.
func _backdrop_clear(rect: Rect2) -> bool:
	if absf(rect.get_center().y) - rect.size.y * 0.5 < lateral_limit(rect.get_center().x) + 30.0:
		return false
	for structure in structures:
		var other := Rect2(structure.d - structure.size.z * 0.5, structure.u - structure.size.x * 0.5, structure.size.z, structure.size.x)
		if rect.grow(4.0).intersects(other):
			return false
	for block in backdrop:
		if rect.intersects(Rect2(block.d - block.size.z * 0.5, block.u - block.size.x * 0.5, block.size.z, block.size.x)):
			return false
	return true


## Height a straight launch ramp {d, length, rise, u, half} adds at (d, u): a climb to its lip, then nothing.
static func ramp_rise(ramp: Dictionary, d: float, u: float) -> float:
	var s: float = d - ramp.d
	if s < 0.0 or s > ramp.length + 1.5:
		return 0.0
	var across := 1.0 - smoothstep(ramp.half, ramp.half + 4.0, absf(u - ramp.u))
	return ramp.rise * smoothstep(0.0, 5.0, s) * minf(s / ramp.length, 1.0) * (1.0 - smoothstep(ramp.length + 0.2, ramp.length + 1.5, s)) * across


## How far up such a ramp (d, u) lies (see `ramp_at`), or -1.
static func ramp_share(ramp: Dictionary, d: float, u: float) -> float:
	var s: float = d - ramp.d
	return s / ramp.length if s >= 0.0 and s <= ramp.length and absf(u - ramp.u) < ramp.half else -1.0


## A smooth line through `points` (x, y), level past both ends.
static func profile(points: Array, x: float) -> float:
	if x <= points[0].x:
		return points[0].y
	for i in points.size() - 1:
		if x < points[i + 1].x:
			return lerpf(points[i].y, points[i + 1].y, smoothstep(points[i].x, points[i + 1].x, x))
	return points[-1].y


## 0 before a, ramps to 1 over [a, b], holds, then ramps back to 0 over [c, e].
static func band(x: float, a: float, b: float, c: float, e: float) -> float:
	if x <= a or x >= e:
		return 0.0
	return smoothstep(a, b, x) * (1.0 - smoothstep(c, e, x))


static func make_noise(seed_value: int, frequency: float) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = frequency
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	return noise
