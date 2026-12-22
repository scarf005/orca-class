class_name Tank
extends Entity
## The player's Orca-class. Moves within the rail frame (or freely in the arena), aims the turret
## at the reticle, fires the coax and 100 mm gun, runs the laser CIWS (once an RWS is mounted) and drives the tail.

signal pickup_collected(id: String)
signal round_changed
signal life_lost
signal charge_locked(target: Entity)
signal sensor_lost(name: String) ## A roof sensor ("laser" or "fcs") was knocked off.

const MAX_ARMOR := 100.0
const FORWARD_LIMIT := Vector2(-3.0, 16.0)
## Arwing-like handling: it crosses the corridor in about a second and stops on a dime.
const MOVE_SPEED := Vector2(34.0, 20.0) ## Lateral, forward (m/s) in the rail frame.
const ARENA_SPEED := 32.0
const ARENA_MARGIN := 6.0 ## How far inside the arena's edge the drive circle ends.
const ACCEL := 220.0
const HULL_RADIUS := 2.3
const CIWS_RANGE := 16.0
const CIWS_DRONE_RANGE := 9.0
const CIWS_HEAT_RATE := 0.6 ## Heat per second of laser fire; the pool is shared, so it fills slower than the CIWS alone once did.
const CIWS_LASER_DPS := 3.5
const CIWS_ENTITY_DPS := 10.0
const ANCHOR_COOLDOWN := 0.6
const REFLECT := false ## Dash reflection is switched off for now.
const REFLECT_RANGE := 5.0 ## A dash turns back every hostile shot this close to the hull.
const REFLECT_SPEED := 1.2
const REFLECT_DAMAGE := 120.0
const DASH_DISTANCE := 13.0 ## Twice the hull's length.
const DASH_TIME := 0.35
const FALL_TIME := 1.4 ## Seconds a hull that dashed off the arena's land falls before it is set back.
const FALL_GRAVITY := 9.8
const LEDGE := 0.6 ## A falling hull this far below the land it reaches lands on it; any lower, it hits the side.
const FUNNEL := 2.5 ## A hull driving into an edge slides sideways onto land this close beside it: into a bridge's mouth.
const DASH_SPEED := 2.0 * DASH_DISTANCE / DASH_TIME ## Starts this fast and eases to a stop, covering DASH_DISTANCE.
const QUICKSAND_WADE := 0.15 ## How deep in quicksand (0..1) the rail wades.
const SINK_GRIP := 0.55 ## Share of its steering the hull keeps at a funnel's centre.
const RAMP_KICK := 9.0 ## Metres per second a drift's tail kick on a ramp adds to the rail.
const CREST_RISE := 0.5 ## Metres per second a hull must still be climbing for a crest to throw it.
const AIR_GRAVITY := 20.0 ## Pulls a hull that left a ramp's lip back down; heavy enough that a high leap lands short of the next ramp.
const COAX_RANGE := 140.0
const SOFT_LOCK_RADIUS := 40.0 ## Screen pixels (3D view) around the reticle; the FCS scales it.
const LOCK_EDGE := Vector2(60.0, 180.0) ## 3D-view pixels from the screen edge: a locked target this close stops sideways driving, this far lets it run free.
const LOCK_HOLD := 1.4
const QUICK_SHELL_SCALE := 2.2 ## A quick shell's drawn size, so it reads in flight.
## Tuned live in the duel mode, hence static vars.
static var LASH_DAMAGE := 90.0 ## The drift's tail lash: enough to kill a UGV or a walker.
static var STAB_DAMAGE := 20.0 ## The tail's own stab: kills drones and crawlers, staggers the rest.
const TAIL_FOLD_TIME := 0.06 ## Seconds the tail coils before it kicks off in a drift.
const TAIL_HIT_RADIUS := 0.8 ## The claw end of the tail as a target, in metres.
const TAIL_SMALL_ARMS := 2.0 ## Small-arms damage on the tail, which no armor guards.
static var DRIFT_ANGLE := deg_to_rad(60.0) ## How far a sideways dash swings the nose against its slide (tuned live in the duel mode).
const DRIFT_TURN := Vector2(14.0, 5.0) ## Per second the drift swings in, and back out.
const AREA_ROUNDS := [Armament.Round.CANISTER, Armament.Round.AIRBURST, Armament.Round.DRAGON] ## Rounds with no lock.
## APHE and APFSDS charge through all three lock boxes; other special rounds are snap shots.
static func round_step(round: Armament.Round) -> float:
	return 1.0 if round in [Armament.Round.APHE, Armament.Round.APFSDS] else Armament.STAGE_1
const LOCK_SWITCH := 0.6 ## Another enemy takes a held lock only when this much nearer the reticle.
const TOY_UNLOCK := 40.0 ## Screen pixels between the sight on a toy and a locked enemy at which the toy takes the gun.
const SIGHT_RATE := 10.0 ## Per second the chevron's range eases toward the range it rests on.
const PART_LOCK_RADIUS := 90.0 ## Screen pixels: on a target made of modules, the nearest one within this is locked.
## Tuned live in the duel mode, hence static vars.
static var TURRET_RATE := 12.0 ## Radians per second the turret traverses.
static var PITCH_RATE := 9.0 ## Radians per second the gun elevates.
static var HIT_WEIGHT := 1.0 ## Scales the freeze, shake and flash a cannon hit lands with.
const RESPAWN_DELAY := 1.8
const RESPAWN_INVULN := 2.6
const WADE_SPEED := 0.85 ## Strafe speed and acceleration in shallow water.
const DEEP_SPEED := 0.65 ## In deep water.
const DEEP_REFILL := 0.5 ## How fast heat bleeds off in deep water.
## One heat pool powers the drift, the CIWS laser and the throttle; at 1.0 the tank vents until VENT_REARM.
const HEAT_COOL := 0.1 ## Heat shed per second while working.
const HEAT_COOL_IDLE := 0.25 ## ...and once HEAT_IDLE seconds have passed without a heat action.
const HEAT_IDLE := 0.5
const VENT_REARM := 0.4 ## Venting ends when heat falls to this.
const VENT_RELOAD := 2.0 ## Main-gun recovery multiplier while venting.
const DASH_HEAT := 0.3
const THROTTLE_HEAT := 0.3 ## Per second of overdrive or brake.
const COOL_FLOOR := 0.25 ## A wrecked engine still sheds this share of the cooling, so venting always ends.
const CRUSH_SPEED := 5.0 ## Ground speed above which the tank runs down ground enemies.
const STOMP_RADIUS := 7.0 ## Around where a leaping hull comes down...
const STOMP_FALL := 5.0 ## ...falling at least this fast...
const STOMP_DAMAGE := 300.0 ## ...what it does to everything on the ground there.
const RAM_DAMAGE := 150.0
const RAM_COOLDOWN := 0.6 ## Seconds between crushing hits on the same enemy, matching dash recovery.
const CANISTER_RANGE := 70.0
const SMALL_ARMS_CALIBER := 40 ## Bullets below this glance off the armor; only the exposed sensors feel them.
const TOP_ATTACK_ANGLE := deg_to_rad(7.0) ## Descent that makes a bullet hit the roof. Helicopters (8-15 deg at station) and UAVs (10+) fire down at this; ground gunners stay under 5 (95th percentile).
const ROOF_CALIBER := 20 ## Bullets from this caliber up, coming down on the roof, punch through it.
## How close (angle from the hull's center) a small-arms hit must land to a roof sensor to break it.
## Enemy fire arrives low, the sensors sit high on the roof: this wide cone is what makes about one
## in seven of the rounds that reach the hull count (see small_arms_test).
const SENSOR_STRIKE_ANGLE := deg_to_rad(82.0)

var model := TankModel.new()
var tail := Tail.new()
var tracks := TrackMarks.new()
var modules := TankModules.new()

var course_u := 0.0
var course_offset := 4.0 ## Distance ahead of the rail position.
var water_depth := 0.0 ## Water over the ground under the hull; 0 on dry ground or where the stage does not slow the tank.
var local_velocity := Vector2.ZERO ## (lateral, forward) in the rail frame, or world XZ in the arena.
var lateral_velocity := 0.0
var velocity := Vector3.ZERO
var hull_yaw := 0.0

var aim_screen := Vector2(DitherView.RESOLUTION) * Vector2(0.5, 0.45)
var aim_point := Vector3.ZERO
var aim_target: Entity
var sight_range := 0.0 ## Smoothed range of the chevron along the barrel.
var aim_toy: Prop ## The piece of scenery meant to be hit that the sight rests on: the guns go there, whatever stands behind it.
var _sight_lock: Entity
var _lay_offset := Vector3.ZERO ## Eased offset of the aimed spot from the locked target's center.
var using_gamepad := false

var coax_tier := 0
var current_round := Armament.Round.APHE
var round_count := 0
var charge := 0.0 ## Main-gun charge (0..1): zero until the hold passes TAP_TIME, one at FULL_TIME.
var charge_lock: Entity
var charge_part := ""
var charge_candidate: Entity ## What a hold would lock right now, shown while charging.
var micro_locks: Array[Array] = [] ## Micro-missile locks as [Entity, part], one per missile the release will fire.
var lock_charge := 0.0 ## Fired boxes stay while their projectiles still need the lock.
var micro_marked: Array[Array] = [] ## Pending salvo entries: removed when their target disappears or their missile resolves.
var _lock_shots: Dictionary = {} ## Projectile IDs mapped to whether their delayed release is pending.
var lock_visual: Array = [] ## Last fired [world position, half-size], safe even after the target is freed.
const LOCK_RELEASE_DELAY := 0.1 ## Let the completed charge boxes register before removing them.
var _hold := 0.0 ## Seconds the fire button has been held since the gun recovered.
var _fire_held := false
var _micro_since := INF ## Seconds since the held button painted its last micro-missile lock.
var _salvo: Array[Array] = [] ## Micro-missiles still to leave, as [lock target, part, delay in s, index in the salvo, salvo size].
var _fire_released := false
var _auto_fire := false ## The hold reached the auto-fire time: the gun fires this frame.
var _spent := false ## The gun fired by itself: the button has to come up before a new hold counts.
var _recover := 0.0 ## Seconds until a hold can charge again after a shot.
var _burst := 0.0 ## Seconds of coax fire left in the current burst.
var _burst_gap := 0.0 ## Seconds until the coax may start its next burst.
var _coax_timers: Array[float] = []

var heat := 0.0 ## 0..1, shared by drift, CIWS and throttle.
var overheated := false ## Venting: heat actions are off and the gun reloads slowly until heat drops to VENT_REARM.
var _heat_idle := 0.0
var ciws_target: Object
var _ciws_sound_cooldown := 0.0

var invuln := 0.0
var _blink := 0.0 ## Blinks while the fresh hull's respawn cover lasts; dashes and hits never blink.
var _ghost_timer := 0.0
var _ghost_hue := 0.0
var anchor_cooldown := 0.0
var _ram_cooldowns: Dictionary[int, float] = {}
var _drift := 0.0
var _drift_dir := 0.0
var _drift_yaw := 0.0
var _dust_wait := 0.0
var _spray_wait := 0.0
var _dry := Vector2.INF ## Last (d, u) the hull stood wholly on the arena's land.
var _dashing := false ## A dash was carrying the hull over the arena's land last frame.
var _fall := 0.0 ## Seconds left of a fall off the arena's land, from the moment a dash carries the hull's centre off it.
var _fall_velocity := Vector3.ZERO
var _fall_axis := Vector3.RIGHT ## The hull tips about this, toward where it was going.
var airborne := false ## Flying off a ramp's lip: the rail carries it on while it rises and falls.
var _air_y := 0.0
var _air_vy := 0.0
var flow := 0.0 ## Sideways speed (m/s) a tidal surge sweeps the hull along its course.
var ramp_lift := 1.0 ## How hard a ramp's lip throws the hull up; the stage 3 boss's bare belly raises it.
var _ramp := -1.0 ## How far up a ramp's track the hull was last frame (see StageDef.ramp_at).
var _ramp_slope := 0.0 ## The track's gradient under the hull last frame.
var _stage_rung := 0 ## The last lock box whose note has rung.
var _stabilized_yaw := 0.0 ## Hull yaw the turret was last laid against. ## The nose's swing against a sideways dash, eased in and out.
var _respawn := 0.0
var _barrel_recoil := 0.0
var _last_position := Vector3.ZERO
var _grab_target: Node3D
var coax_target: Entity ## What the coax is tracking on its own.
var coax_part := "" ## Which module of the locked target the guns are on, if it has several.
var _last_lateral := 1.0 ## The way the tank last steered sideways: where a dash with nothing held goes.
var _engine_sound: AudioStreamPlayer3D
var input_enabled := true:
	set(value):
		input_enabled = value
		if not value:
			_cancel_charge()


func _init() -> void:
	team = Team.PLAYER
	max_hp = MAX_ARMOR
	hp = MAX_ARMOR
	radius = HULL_RADIUS
	center_height = 1.2


func _ready() -> void:
	add_child(model)
	tail.mount = model.tail_mount
	add_child(tail)
	add_child(tracks)
	tail.arrived.connect(_on_tail_arrived)
	tail.missed.connect(_drop_grab)
	track_meshes(model)
	set_coax_tier(0)
	ActorLayer.mark(self, ActorLayer.FRIENDLY)
	_place(World.current.rail.d)
	_last_position = global_position
	_engine_sound = Sfx.loop("engine", self, -10.0)


func hit_test(from: Vector3, to: Vector3, extra_radius := 0.0) -> float:
	if _respawn > 0.0:
		return -1.0
	var t := super.hit_test(from, to, extra_radius)
	if not tail.destroyed:
		# The tail sticks out behind the hull: rounds can find it there too.
		var t_tail := segment_sphere(from, to, tail.claw_position(), TAIL_HIT_RADIUS + extra_radius)
		if t_tail >= 0.0 and (t < 0.0 or t_tail < t):
			t = t_tail
	return t


## The roof sensors show only while mounted.
func _sync_sensors() -> void:
	model.rws.visible = modules.laser_online()
	model.fcs.visible = modules.state("fcs") != TankModules.State.DESTROYED


## Lets go of what the claw reaches for or carries: a pickup stays in the world to be collected.
func _drop_grab() -> void:
	for thing: Variant in [_grab_target, tail.held]:
		if is_instance_valid(thing) and thing is Pickup:
			(thing as Pickup).release()
	_grab_target = null
	tail.held = null


func mount_rws() -> void:
	modules.mount_rws()
	_sync_sensors()


func set_coax_tier(tier: int) -> void:
	coax_tier = clampi(tier, 0, Armament.COAX_TIERS.size() - 1)
	var calibers := Armament.tier_calibers(coax_tier)
	model.set_coax_guns(calibers)
	ActorLayer.mark(model.coax_root, ActorLayer.FRIENDLY)
	_coax_timers.resize(calibers.size())
	_coax_timers.fill(0.0)


func load_round(value: Armament.Round) -> void:
	current_round = value
	round_count = Armament.MAGAZINE.get(value, 0)
	round_changed.emit()


func tick(delta: float) -> void:
	var world := World.current
	if _respawn > 0.0:
		_respawn -= delta
		model.visible = false
		tail.visible = false
		if _respawn <= 0.0:
			_finish_respawn()
		_place(world.rail.d)
		return
	invuln = maxf(0.0, invuln - delta)
	show_damage(delta, HULL_RADIUS)
	anchor_cooldown = maxf(0.0, anchor_cooldown - delta)
	for id: int in _ram_cooldowns.keys():
		_ram_cooldowns[id] -= delta
		if _ram_cooldowns[id] <= 0.0:
			_ram_cooldowns.erase(id)
	_update_charge(delta)
	modules.update(delta)
	_sync_sensors()
	_blink = maxf(0.0, _blink - delta)
	model.visible = _blink <= 0.0 or fmod(_blink, 0.16) < 0.1
	tail.visible = model.visible and not tail.destroyed
	if _drift > 0.0:
		_dash_trail(delta)
	_update_movement(delta)
	_update_aim(delta)
	_update_weapons(delta)
	_update_ciws(delta)
	_update_heat(delta)
	if REFLECT:
		_reflect_shots()
	tail.update(delta, global_basis, lateral_velocity)
	auto_tail() # The tail and the coax work on their own; only driving and the main gun take input.
	_update_pickups()
	tracks.press(global_transform, delta, _off_land())
	model.rotation.x = move_toward(model.rotation.x, 0.0, delta * 0.8)
	velocity = (global_position - _last_position) / maxf(delta, 0.0001)
	_last_position = global_position
	wade(delta, velocity, HULL_RADIUS)
	if _engine_sound:
		_engine_sound.pitch_scale = 0.8 + clampf(velocity.length() / 25.0, 0.0, 0.6)


## How far from the road the tank may range at d, as defined by the active stage.
static func lateral_limit(d: float) -> float:
	return Course.stage.lateral_limit(d)


func _input_vector() -> Vector2:
	if not input_enabled:
		return Vector2.ZERO
	return Input.get_vector("move_left", "move_right", "move_back", "move_forward")


## Samples the water under the hull for this frame's driving.
func _update_terrain() -> void:
	water_depth = 0.0
	if not Course.stage.water_slows:
		return
	var c := Course.to_course(global_position)
	var surface := Course.stage.water_surface(c)
	if surface > -INF:
		water_depth = maxf(surface - Course.height(c.x, c.y), 0.0)


## Strafe speed and acceleration scale: 1 on dry ground, less wading.
func water_factor() -> float:
	if water_depth > Water.DEEP:
		return DEEP_SPEED
	return WADE_SPEED if water_depth > 0.0 else 1.0


func _update_movement(delta: float) -> void:
	var world := World.current
	var rail := world.rail
	_update_terrain()
	var input := _input_vector()
	_read_dash(input)
	# W and S double as the throttle: pushing forward boosts the rail, pulling back brakes it.
	var command := 0
	if input.y > 0.5 and modules.overdrive_online():
		command = 1
	elif input.y < -0.5:
		command = -1
	if overheated:
		command = 0 # Venting: cruise only.
	if rail.mode == Rail.Mode.ARENA:
		_move_arena(delta, input)
		rail.advance(delta, 0)
		return
	var sand := Course.stage.quicksand_at(rail.d + course_offset, course_u) if not airborne else Vector3.ZERO
	rail.wading = _wet or TrackMarks.over_fungus(global_position) or sand.z > QUICKSAND_WADE
	_wade_spray(delta)
	rail.advance(delta, command)
	if rail.throttle != 0: # A sprint holds the rail and costs no heat.
		add_heat(THROTTLE_HEAT * delta)
	var hold := _lock_move_factor() * water_factor() * lerpf(1.0, SINK_GRIP, sand.z)
	var target := Vector2(input.x * MOVE_SPEED.x * hold, input.y * MOVE_SPEED.y) * modules.move_factor()
	local_velocity = local_velocity.move_toward(target, ACCEL * water_factor() * delta)
	local_velocity.x = clampf(local_velocity.x, -MOVE_SPEED.x * hold, MOVE_SPEED.x * hold)
	if _drift > 0.0:
		_drift -= delta
		if _drift_dir != 0.0:
			local_velocity.x = _drift_dir * DASH_SPEED * (_drift / DASH_TIME)
	_drift_dust(delta)
	var next_u := course_u + (local_velocity.x + flow) * delta
	if _drift <= 0.0:
		next_u += sand.x * delta # Quicksand drags the hull toward its centre until a drift breaks it free.
		course_offset += sand.y * delta
	var d := rail.d + course_offset
	if not airborne and Course.stage.ramp_at(d, course_u) >= 0.0 and Course.stage.ramp_at(d, next_u) < 0.0:
		next_u = course_u # The ramp's rail holds the hull on its track, drifts and all, up to the lip.
	course_u = next_u
	course_offset += local_velocity.y * delta
	var limit := lateral_limit(rail.d + course_offset)
	course_u = clampf(course_u, -limit, limit)
	course_offset = clampf(course_offset, FORWARD_LIMIT.x, FORWARD_LIMIT.y)
	lateral_velocity = local_velocity.x
	_leap(delta, rail.d + course_offset)
	if not airborne:
		_collide_props()
		_ram_enemies(delta)
	_place(rail.d)
	model.animate_tracks(delta, rail.speed + local_velocity.y, rail.speed + local_velocity.y)


## Driving off a ramp's lip (StageDef.ramp_at) the hull flies on, climbing as steeply as the track did at the rail's
## speed, so a faster run up leaps higher; it lands wherever it comes down.
func _leap(delta: float, d: float) -> void:
	var ground := Course.height(d, course_u)
	if airborne:
		_air_vy -= AIR_GRAVITY * delta
		_air_y += _air_vy * delta
		if _air_y <= ground and _air_vy < 0.0:
			_land()
		return
	var ramp := Course.stage.ramp_at(d, course_u)
	var speed := World.current.rail.speed + local_velocity.y
	if ramp < 0.0 and _ramp > 0.9 and _ramp_slope > 0.0:
		airborne = true
		_air_y = global_position.y
		_air_vy = _ramp_slope * speed * ramp_lift
		World.current.fx.dust(global_position, 12, 3.0, Palette.STRAW)
		Sfx.play("skid", global_position, 0.0, 0.7)
	elif Course.stage.hops_at(d) and _crest_throws(d, speed):
		# A crest whose curve is tighter than a fall at AIR_GRAVITY leaves the hull behind: it flies on as it was rising.
		airborne = true
		_air_y = global_position.y
		_air_vy = (Course.height(d + 1.0, course_u) - Course.height(d - 1.0, course_u)) * 0.5 * speed
		World.current.fx.dust(global_position, 6, 2.0, Palette.STRAW)
	_ramp = ramp
	_ramp_slope = (ground - Course.height(d - 2.0, course_u)) / 2.0


## Whether the ground at rail distance `d` under the hull, driving at `speed`, curves away faster than free fall while
## it is still climbing: the hull cannot follow and leaves it.
func _crest_throws(d: float, speed: float) -> bool:
	var ahead := Course.height(d + 1.0, course_u)
	var behind := Course.height(d - 1.0, course_u)
	var bend := ahead + behind - 2.0 * Course.height(d, course_u)
	return (ahead - behind) * 0.5 * speed > CREST_RISE and bend * speed * speed < -AIR_GRAVITY


## Seconds until a leaping hull is back on the ground; 0 on the ground.
func landing_in() -> float:
	if not airborne:
		return 0.0
	var drop := maxf(_air_y - Course.height_at(global_position), 0.0)
	return (_air_vy + sqrt(_air_vy * _air_vy + 2.0 * AIR_GRAVITY * drop)) / AIR_GRAVITY


## Where the hit centre will be in `t` seconds if the hull keeps its heading: carried along the ground, or along
## its leap until it lands.
func predicted(t: float) -> Vector3:
	var rail := World.current.rail
	var ebb := minf(t, rail.surge / Rail.SURGE_EBB) # A drift's surge ebbs away meanwhile.
	var p := global_position + Vector3(velocity.x, 0.0, velocity.z) * t - rail.forward() * Rail.SURGE_EBB * ebb * (t - ebb * 0.5)
	var ground := Course.height_at(p)
	p.y = ground
	if airborne and t < landing_in():
		p.y = maxf(_air_y + _air_vy * t - 0.5 * AIR_GRAVITY * t * t, ground)
	return p + Vector3.UP * center_height


func _land() -> void:
	var world := World.current
	airborne = false
	_ramp = -1.0
	world.fx.dust(global_position, 24, 4.0, Palette.STRAW)
	world.fx.debris(global_position, 8, [Fx.Debris.DIRT], 6.0, 0.3)
	var blow := clampf(-_air_vy / 12.0, 0.2, 1.0) # A dune's hop lands softer than a ramp's leap.
	world.shake(0.45 * blow)
	world.camera.kick(0.05 * blow)
	model.rotation.x = -0.18 * blow
	Sfx.play("impact", global_position, 2.0 * blow, 0.7)
	if -_air_vy >= STOMP_FALL:
		_stomp()


## Sixty tons coming down: every ground enemy under and around the hull is squashed.
func _stomp() -> void:
	var feat := Feat.of("stomp")
	var under := World.current.enemies.filter(func(enemy: Enemy) -> bool:
		var offset := enemy.global_position - global_position
		return not (enemy.dead or enemy.flying or enemy.hidden or enemy.boss) and Vector2(offset.x, offset.z).length() < STOMP_RADIUS + enemy.radius and absf(offset.y) < STOMP_RADIUS)
	for enemy: Enemy in under:
		var offset := enemy.global_position - global_position
		_ram_cooldowns[enemy.get_instance_id()] = RAM_COOLDOWN
		feat.strike(enemy, STOMP_DAMAGE, (Vector3(offset.x, 0.0, offset.z).normalized() + travel_direction()).normalized())
	World.current.fx.shockwave(global_position, STOMP_RADIUS, Palette.CREAM, 0.35)


## Water and mud throw spray up behind the tracks while they hold the tank back.
func _wade_spray(delta: float) -> void:
	_spray_wait -= delta
	if not World.current.rail.wading or _spray_wait > 0.0 or _ground_speed() < 4.0:
		return
	_spray_wait = 0.1
	var fx := World.current.fx
	for side: float in [-1.0, 1.0]:
		var at: Vector3 = global_position + global_basis.x * side * TrackMarks.TRACK_OFFSET + global_basis.z * 1.5
		if _wet:
			fx.splash(at, 0.8, Water.surface_at(global_position), false) # Spray only: the wake draws the rings.
		else:
			fx.juice(at, global_basis.z)


## Holds the hull, at course (d, u) `at`, on the ground the (u, d) rectangles of `land` make up: its rim stays
## inside their union, sliding along an edge it drives into and sideways into a gap in it, like a bridge's mouth, up
## to FUNNEL away. A dash carries it over gaps: the moment its centre is over none of the land it falls (see _tumble),
## and one that ends with only the rim off is nudged on.
func _keep_on(at: Vector2, land: Array[Rect2]) -> Vector2:
	if land.is_empty():
		return at
	if _drift > 0.0 or _dashing:
		_dashing = _drift > 0.0
		if not _over(at, land):
			_take_off(at)
			return at
		if _dashing:
			return at
		if not _on_land(at, land):
			for step in range(1, 11):
				for k in 8:
					var nudged := at + Vector2.RIGHT.rotated(TAU * k / 8.0) * HULL_RADIUS * step / 10.0
					if _on_land(nudged, land):
						_dry = nudged
						return nudged
	if _on_land(at, land):
		_dry = at
		return at
	if _dry == Vector2.INF:
		return at
	var move := at - _dry
	for candidate: Vector2 in [Vector2(at.x, _dry.y), Vector2(_dry.x, at.y)]:
		if candidate != _dry and _on_land(candidate, land):
			_dry = candidate
			return candidate
	var side := move.orthogonal().normalized()
	for i in range(1, roundi(FUNNEL / 0.25) + 1):
		for sign: float in [1.0, -1.0]:
			if _on_land(at + side * sign * i * 0.25, land):
				var slid := _dry + side * sign * minf(i * 0.25, move.length())
				if _on_land(slid, land):
					_dry = slid
					return slid
	return _dry


## Whether course (d, u) `at` is over any of `land`.
static func _over(at: Vector2, land: Array[Rect2]) -> bool:
	return land.any(func(rect: Rect2) -> bool: return rect.has_point(Vector2(at.y, at.x)))


## The hull, its centre at course (d, u) `at` over no land, leaves the ground keeping its speed.
func _take_off(at: Vector2) -> void:
	_fall = FALL_TIME
	_drift = 0.0
	_dashing = false
	_fall_velocity = Vector3(local_velocity.x, 0, local_velocity.y)
	_fall_axis = Vector3.UP.cross(_fall_velocity).normalized() if _fall_velocity.length() > 0.1 else global_basis.x
	if _dry == Vector2.INF:
		_dry = Course.to_course(global_position)
	global_position = Course.ground_at(at.x, at.y)


## Whether the hull's centre and rim at course (d, u) `at` all stand on `land`.
static func _on_land(at: Vector2, land: Array[Rect2]) -> bool:
	for k in 9:
		var p := Vector2(at.y, at.x) + (Vector2.RIGHT.rotated(TAU * k / 8.0) * HULL_RADIUS if k < 8 else Vector2.ZERO)
		if not land.any(func(rect: Rect2) -> bool: return rect.has_point(p)):
			return false
	return true


## While a charge lock is held, sideways driving slows as the locked target nears the edge of the
## lock's hold on screen, down to a stop, so weaving left and right never shakes the lock off.
func _lock_move_factor() -> float:
	if not is_instance_valid(charge_lock) or not is_charging():
		return 1.0
	# The lock itself never lets go while charging, so what matters is the target staying in view:
	# full speed while it is well inside the screen, a stop as it nears the edge (the camera keeps
	# swinging a moment after the hull stops, hence the margin).
	var cam := World.current.camera
	var at := _aimed_spot(charge_lock)
	at = charge_lock.hit_center() if at == Vector3.INF else at
	if cam.is_position_behind(at):
		return 0.0
	var screen := cam.unproject_position(at)
	var view := Vector2(DitherView.RESOLUTION)
	var margin := minf(minf(screen.x, view.x - screen.x), minf(screen.y, view.y - screen.y))
	return clampf((margin - LOCK_EDGE.x) / (LOCK_EDGE.y - LOCK_EDGE.x), 0.0, 1.0)


func _move_arena(delta: float, input: Vector2) -> void:
	if _fall > 0.0:
		_tumble(delta)
		return
	var cam := World.current.camera
	var forward := -cam.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right := forward.cross(Vector3.UP)
	var wish := (right * input.x + forward * input.y) * ARENA_SPEED * modules.move_factor() * _lock_move_factor() * water_factor()
	var current := Vector3(local_velocity.x, 0, local_velocity.y)
	current = current.move_toward(wish, ACCEL * water_factor() * delta)
	if _drift > 0.0:
		_drift -= delta
		current = right * _drift_dir * DASH_SPEED * (_drift / DASH_TIME) if absf(_drift_dir) > 0.0 else current
	local_velocity = Vector2(current.x, current.z)
	var p := global_position + current * delta
	var rail := World.current.rail
	var center := Course.to_world(rail.arena_d, 0.0)
	var flat := Vector2(p.x - center.x, p.z - center.z)
	if flat.length() > rail.arena_radius - ARENA_MARGIN:
		flat = flat.normalized() * (rail.arena_radius - ARENA_MARGIN)
		p.x = center.x + flat.x
		p.z = center.z + flat.y
	var c := Course.to_course(p)
	c.y = clampf(c.y, -rail.arena_u, rail.arena_u)
	c = _keep_on(c, rail.arena_land)
	course_u = c.y
	lateral_velocity = current.dot(right)
	if current.length() > 1.0:
		var target_yaw := atan2(-current.x, -current.z)
		var drifting := _drift > 0.0 and _drift_dir != 0.0
		_drift_yaw = move_toward(_drift_yaw, _drift_dir * DRIFT_ANGLE if drifting else 0.0, (DRIFT_TURN.x if drifting else DRIFT_TURN.y) * delta)
		hull_yaw = rotate_toward(hull_yaw, target_yaw + _drift_yaw, (3.2 + absf(_drift_yaw) * 12.0) * delta)
	_set_pose(Course.ground_at(c.x, c.y), hull_yaw)
	_collide_props()
	_ram_enemies(delta)
	model.animate_tracks(delta, current.length(), current.length())


## Over a gap in the arena's land, or falling through one: no ground for the tracks to print on.
func _off_land() -> bool:
	var land := World.current.rail.arena_land
	if _fall > 0.0 or airborne:
		return true
	if land.is_empty():
		return false
	var c := Course.to_course(global_position)
	return not land.any(func(rect: Rect2) -> bool: return rect.has_point(Vector2(c.y, c.x)))


## The hull flies on from where it left the land under gravity, tipping toward where it was going. Over land again
## no more than LEDGE below it, it lands and rolls on; lower, it strikes the side and drops. Then it is set back
## where it last stood wholly on the land.
func _tumble(delta: float) -> void:
	_fall -= delta
	if _fall <= 0.0:
		_fall = 0.0
		local_velocity = Vector2.ZERO
		course_u = _dry.y
		_set_pose(Course.ground_at(_dry.x, _dry.y), hull_yaw)
		World.current.fx.dust(global_position, 10, 2.5, Palette.MIST)
		return
	_fall_velocity.y -= FALL_GRAVITY * delta
	var p := global_position + _fall_velocity * delta
	var c := Course.to_course(p)
	var ground := Course.ground_at(c.x, c.y)
	if _over(c, World.current.rail.arena_land):
		if p.y > ground.y - LEDGE:
			_fall = 0.0
			_dashing = true # Nudged wholly on next frame if only the centre made it.
			local_velocity = Vector2(_fall_velocity.x, _fall_velocity.z)
			course_u = c.y
			_set_pose(ground, hull_yaw)
			World.current.fx.dust(global_position, 6, 1.5, Palette.MIST)
			return
		_fall_velocity.x = 0.0
		_fall_velocity.z = 0.0
		p = global_position + _fall_velocity * delta
	local_velocity = Vector2.ZERO
	var tip := (FALL_TIME - _fall) * 1.2
	_set_pose(p, hull_yaw)
	global_position.y = p.y
	global_basis = Basis(_fall_axis, tip) * global_basis


## Space or the right button dashes the way the tank is steered: sideways if A or D is held, else forward on W alone or a
## hard stop on S alone, and with nothing held the way it last steered sideways. Gamepad shoulders
## dash sideways.
func _read_dash(input: Vector2) -> void:
	if absf(input.x) > 0.3:
		_last_lateral = signf(input.x)
	if not input_enabled:
		return
	if Input.is_action_just_pressed("roll_left"):
		dash(Vector2(-1, 0))
	elif Input.is_action_just_pressed("roll_right"):
		dash(Vector2(1, 0))
	elif Input.is_action_just_pressed("dash"):
		dash(Vector2(signf(input.x), 0) if absf(input.x) > 0.3 else Vector2(0, signf(input.y)) if absf(input.y) > 0.3 else Vector2(_last_lateral, 0))


## A burst of speed the way it was asked for, kicked off by the tail slamming the ground: sideways it
## is a dodge that lashes whatever is beside the hull, forward it surges the rail, back it digs in.
func dash(direction: Vector2) -> void:
	if _respawn > 0.0 or tail.destroyed or airborne or overheated:
		return # The tail kicks the hull off the ground: no tail or no ground, no dash; and no heat to spare.
	if absf(direction.x) > 0.3:
		_last_lateral = signf(direction.x)
	_anchor(direction)


## Sandevistan-style: while dashing, the hull leaves a string of afterimages behind it, each a
## different hue, fading as the next one appears.
func _dash_trail(delta: float) -> void:
	_ghost_timer -= delta
	if _ghost_timer > 0.0:
		return
	_ghost_timer = 0.03
	_ghost_hue = fmod(_ghost_hue + 0.09, 1.0)
	World.current.fx.afterimage(_meshes, Color.from_hsv(_ghost_hue, 0.65, 1.0))


func is_dashing() -> bool:
	return _drift > 0.0


func is_falling() -> bool:
	return _fall > 0.0


## While dashing, every hostile shot within REFLECT_RANGE of the hull is turned back on its shooter.
func _reflect_shots() -> void:
	if not is_dashing():
		return
	for projectile in World.current.projectiles.duplicate():
		if projectile.team != Team.PLAYER and not projectile.is_queued_for_deletion() and projectile.global_position.distance_to(hit_center()) < REFLECT_RANGE:
			_reflect(projectile)


## The shot becomes the player's and flies straight back at where its shooter is now (or the way it came
## if the shooter is gone), faster, as a heavy hit that staggers.
func _reflect(projectile: Projectile) -> void:
	var world := World.current
	var shooter: Variant = projectile.hit.source
	var back := -projectile.velocity
	if is_instance_valid(shooter) and shooter is Entity and not shooter.dead:
		back = shooter.hit_center() - projectile.global_position
	var speed := projectile.velocity.length() * REFLECT_SPEED
	projectile.velocity = back.normalized() * speed
	projectile.team = Team.PLAYER
	projectile.gravity = 0.0
	projectile.homing_target = null
	projectile.interceptable = false
	projectile.life = maxf(projectile.life, back.length() / speed + 1.0)
	projectile.hit.kind = Hit.Kind.SHELL
	projectile.hit.damage = maxf(projectile.hit.damage, REFLECT_DAMAGE)
	projectile.hit.stagger = 1.0
	projectile.hit.warhead = false
	projectile.hit.source = self
	projectile.hit.weapon = "reflect"
	world.reskin_projectile(projectile)
	world.style_event("REFLECT", 70.0)
	world.fx.sparks(projectile.global_position, back.normalized(), 10, Palette.CYAN, 14.0)
	world.fx.shockwave(projectile.global_position, 3.0, Palette.CYAN, 0.15)
	Sfx.play("impact", projectile.global_position, -4.0, 1.5)


func _anchor(input: Vector2) -> void:
	var world := World.current
	if anchor_cooldown > 0.0:
		return
	anchor_cooldown = ANCHOR_COOLDOWN
	var c := Course.to_course(global_position)
	var on_rails := world.rail.mode == Rail.Mode.RAIL and Course.stage.ramp_at(c.x, c.y) >= 0.0
	if not on_rails:
		add_heat(DASH_HEAT) # On a ramp the rails kick the drift and the engine spends nothing.
	invuln = maxf(invuln, DASH_TIME)
	_ghost_timer = 0.0
	world.screen_flash(Palette.CYAN, 0.1)
	var ground := global_position - global_basis.z * -3.0
	if absf(input.x) > 0.3:
		# Tail drift: the tail coils, then kicks off the ground on the far side and the hull is
		# flung sideways, nose swinging against the slide.
		_drift = DASH_TIME
		_drift_dir = signf(input.x)
		swat(false)
		Sfx.play("skid", global_position)
		if on_rails:
			# The tracks bite the ramp's rails: a launch-catapult jolt in a burst of sparks.
			world.rail.kick(RAMP_KICK)
			world.camera.kick(0.06)
			world.screen_flash(Palette.AMBER, 0.12)
			Sfx.play("hit_metal", global_position, 2.0, 0.6)
			for side: float in [-1.0, 1.0]:
				_rail_sparks(global_position + global_basis.x * side * TrackMarks.TRACK_OFFSET, 14)
		if not is_instance_valid(tail.held) and not tail.destroyed:
			_tail_kick(global_position + global_basis.x * -_drift_dir * 4.5 + global_basis.z * 3.5)
		return
	elif input.y > 0.3:
		# Forward surge: the tail kicks off behind and the hull lunges ahead of the rail.
		_drift = DASH_TIME
		_drift_dir = 0.0
		if world.rail.mode != Rail.Mode.ARENA:
			local_velocity.y = DASH_SPEED
			world.rail.speed = maxf(world.rail.speed, Rail.OVERDRIVE)
		else:
			var ahead := -world.camera.global_basis.z
			local_velocity = Vector2(ahead.x, ahead.z).normalized() * DASH_SPEED
		ground = global_position + global_basis.z * 3.0
		world.camera.kick(0.03)
		Sfx.play("skid", global_position, 0.0, 1.2)
	else:
		# Hard stop: the rail halts and the tank digs in.
		if world.rail.mode != Rail.Mode.ARENA:
			world.rail.anchor_stop(0.55)
			local_velocity.y = -6.0
		else:
			local_velocity = Vector2.ZERO
		Sfx.play("skid", global_position, 0.0, 0.8)
	ground.y = Course.height_at(ground)
	if is_instance_valid(tail.held):
		return # Never drop what the claw carries just to dig in.
	tail.set_state(Tail.State.ANCHOR, ground, null, 400.0)
	world.fx.dust(ground, 10, 1.5, Palette.OCHRE)
	world.fx.debris(ground, 6, [Fx.Debris.DIRT], 5.0, 0.25)
	world.shake(0.2)
	get_tree().create_timer(0.35).timeout.connect(func() -> void:
		if tail.state == Tail.State.ANCHOR:
			tail.set_state(Tail.State.IDLE)
			world.fx.scorch(ground, 1.2))


## Sliding sideways, both tracks plough up a spray of dust that trails off behind the slide.
func _drift_dust(delta: float) -> void:
	_dust_wait -= delta
	if _drift <= 0.0 or _drift_dir == 0.0 or _dust_wait > 0.0:
		return
	_dust_wait = 0.03
	var fx := World.current.fx
	var c := Course.to_course(global_position)
	var on_rails := Course.stage.ramp_at(c.x, c.y) >= 0.0
	for side: float in [-1.0, 1.0]:
		var at: Vector3 = global_position + global_basis.x * side * TrackMarks.TRACK_OFFSET + global_basis.z * randf_range(-1.5, 1.5)
		at.y = Course.height_at(at) + 0.3
		if on_rails:
			_rail_sparks(at, 5)
			continue
		fx.dust(at, 6, 2.0, Palette.STRAW)
		fx.spawn(Fx.Kind.GLOW, at, Vector3(-_drift_dir * randf_range(2, 5), randf_range(1, 3), 0).rotated(Vector3.UP, hull_yaw), randf_range(0.5, 0.9), randf_range(1.0, 1.8), [Palette.STRAW, Palette.OCHRE, Palette.MIST][randi() % 3], {"end_size": 2.6, "drag": 2.0, "fade": 0.3})


## Track steel grinding a ramp's rail: hot sparks sprayed back and up off the slide.
func _rail_sparks(at: Vector3, count: int) -> void:
	var back := World.current.rail.forward() * -1.0
	for i in count:
		var dir := (back + Vector3.UP * randf_range(0.2, 0.9) + global_basis.x * randf_range(-0.6, 0.6)).normalized()
		World.current.fx.spawn(Fx.Kind.FLAME, at, dir * randf_range(12.0, 26.0), randf_range(0.15, 0.4), randf_range(0.2, 0.4), [Palette.WHITE, Palette.BUTTER, Palette.AMBER][randi() % 3], {"gravity": 18.0})


## The drift's tail work: a quick coil over the hull, then the claw slams out onto `ground` on the far
## side, stretched to its full reach, throwing dirt as the hull goes.
func _tail_kick(ground: Vector3) -> void:
	var world := World.current
	ground.y = Course.height_at(ground)
	tail.set_state(Tail.State.FOLD, tail.mount.global_position + Vector3.UP * 0.9 + global_basis.z * 0.4, null, 900.0)
	get_tree().create_timer(TAIL_FOLD_TIME).timeout.connect(func() -> void:
		if tail.state != Tail.State.FOLD:
			return
		tail.set_state(Tail.State.ANCHOR, ground, null, 700.0)
		world.fx.dust(ground, 14, 2.0, Palette.OCHRE)
		world.fx.debris(ground, 10, [Fx.Debris.DIRT], 7.0, 0.3)
		world.fx.shockwave(ground, 4.0, Palette.MIST, 0.25)
		world.shake(0.25)
		get_tree().create_timer(DASH_TIME).timeout.connect(func() -> void:
			if tail.state == Tail.State.ANCHOR:
				tail.set_state(Tail.State.IDLE)
				world.fx.scorch(ground, 1.2)))


## Which way the hull is actually going (in a drift the nose points elsewhere): rams throw what
## they hit this way.
func travel_direction() -> Vector3:
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	return flat.normalized() if flat.length() > 2.0 else -global_basis.z


## Sixty tons flatten anything they touch the moment they touch it, landmarks included.
func _collide_props() -> void:
	for prop: Prop in World.current.props.in_radius(global_position, HULL_RADIUS):
		if prop.is_falling():
			continue
		if prop.global_position.y > global_position.y + 2.5:
			continue # Resting up high (a tree crown, a spire): the hull passes under it.
		if prop.min_charge > 0:
			_stop_against(prop)
			continue
		var ram := Hit.make(Hit.Kind.RAM, 99999.0, prop.global_position, travel_direction())
		ram.source = self
		prop.take_hit(ram)
		_ram_jolt(prop.footprint)
		if prop.hard and World.current.rail.mode == Rail.Mode.RAIL:
			_hard_jolt()


## A prop that only a charged shot breaks holds the hull outside its footprint and takes the speed driving into it. Only
## free driving can be held; on the rail the road carries the tank on.
func _stop_against(prop: Prop) -> void:
	if World.current.rail.mode != Rail.Mode.ARENA:
		return
	var away := Vector2(global_position.x - prop.global_position.x, global_position.z - prop.global_position.z)
	var gap := HULL_RADIUS + prop.footprint
	var normal := away.normalized() if away.length() > 0.001 else Vector2.DOWN
	var out := global_position + Vector3(normal.x, 0.0, normal.y) * (gap - away.length())
	local_velocity -= normal * minf(local_velocity.dot(normal), 0.0)
	_set_pose(out, hull_yaw)
	course_u = Course.to_course(out).y


## The camera bucks and the hull rocks, more for bigger things; no frozen frame. Only hard
## buildings cost speed (`_hard_jolt`).
func _ram_jolt(size: float) -> void:
	var world := World.current
	var heavy := clampf(size / 4.0, 0.15, 1.0) * clampf(_ground_speed() / Rail.CRUISE, 0.5, 1.5)
	world.shake(0.1 + heavy * 0.3)
	world.camera.kick(0.01 + heavy * 0.03)
	model.rotation.x = -0.05 - heavy * 0.12
	Sfx.play("impact", global_position, -6.0 + heavy * 6.0, 0.8)


## A solid building drops the rail speed; the hull pitches and the camera lurches.
func _hard_jolt() -> void:
	var world := World.current
	world.rail.jolt()
	world.shake(0.55)
	world.camera.kick(0.06)
	model.rotation.x = -0.2


func _ground_speed() -> float:
	if World.current.rail.mode == Rail.Mode.ARENA:
		return local_velocity.length()
	return World.current.rail.speed + local_velocity.y


## Ramming ground enemies: crawlers pop, UGVs and spitters take a crushing hit.
func _ram_enemies(delta: float) -> void:
	var world := World.current
	if _ground_speed() < CRUSH_SPEED:
		return
	for entity: Entity in world.enemies.duplicate():
		if entity.flying or not entity is Enemy or entity is Colossus or entity is Borer or (entity as Enemy).hidden or _ram_cooldowns.has(entity.get_instance_id()):
			continue
		var offset := entity.global_position - global_position
		offset.y = 0.0
		if offset.length() < HULL_RADIUS + entity.radius:
			_ram_cooldowns[entity.get_instance_id()] = RAM_COOLDOWN
			var ram := Hit.make(Hit.Kind.RAM, RAM_DAMAGE, entity.hit_center(), travel_direction())
			ram.source = self
			ram.salvage = true
			ram.stagger = 1.5
			entity.take_hit(ram)
			world.shake(0.3)
			world.hitstop(0.04)
			world.fx.sparks(entity.hit_center(), travel_direction(), 14, Palette.BUTTER, 12.0)
			Sfx.play("impact", entity.global_position)


func _place(d: float) -> void:
	var rail := World.current.rail
	if rail.mode == Rail.Mode.ARENA:
		return
	var p := Course.ground_at(d + course_offset, course_u)
	var f := Course.forward(d + course_offset)
	var drifting := _drift > 0.0 and _drift_dir != 0.0
	_drift_yaw = move_toward(_drift_yaw, _drift_dir * DRIFT_ANGLE if drifting else 0.0, (DRIFT_TURN.x if drifting else DRIFT_TURN.y) * get_process_delta_time())
	# Normally the nose leans into a sideways move; in a drift it swings the other way instead.
	var lean := atan2(local_velocity.x, rail.speed + local_velocity.y + 4.0) * 0.6 * (1.0 - absf(_drift_yaw) / maxf(DRIFT_ANGLE, 0.001))
	var yaw := atan2(-f.x, -f.z) - lean + _drift_yaw
	hull_yaw = yaw
	if airborne:
		global_position = Vector3(p.x, _air_y, p.z)
		global_basis = Basis.from_euler(Vector3(atan2(_air_vy, rail.speed), yaw, 0.0), EULER_ORDER_YXZ)
		return
	_set_pose(p, yaw)


func _set_pose(p: Vector3, yaw: float) -> void:
	# Tilt the hull to the terrain under the tracks.
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var right := fwd.cross(Vector3.UP)
	var front := Course.height_at(p + fwd * 3.0)
	var back := Course.height_at(p - fwd * 3.0)
	var left := Course.height_at(p - right * 1.6)
	var right_h := Course.height_at(p + right * 1.6)
	var pitch := atan2(front - back, 6.0)
	var roll := atan2(right_h - left, 3.2)
	global_position = Vector3(p.x, (front + back + left + right_h) * 0.25, p.z)
	global_basis = Basis.from_euler(Vector3(pitch, yaw, -roll), EULER_ORDER_YXZ)


## Moves the tank to `p` because something solid shoved it there, without the jump counting as driving speed.
func displace(p: Vector3) -> void:
	var before := global_position
	_set_pose(p, hull_yaw)
	_last_position += global_position - before


func _update_aim(delta: float) -> void:
	var world := World.current
	var view_size := Vector2(DitherView.RESOLUTION)
	var stick := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
	if stick.length() > 0.15:
		using_gamepad = true
		aim_screen += stick * 600.0 * delta * Game.settings.mouse_sensitivity
		_aim_assist(delta)
	elif not using_gamepad and world.view:
		var mouse := world.view.get_local_mouse_position()
		aim_screen = mouse * view_size / world.view.size
	elif using_gamepad:
		_aim_assist(delta)
	aim_screen = aim_screen.clamp(Vector2(16, 16), view_size - Vector2(16, 16))
	var cam := world.camera
	var origin := cam.project_ray_origin(aim_screen)
	var dir := cam.project_ray_normal(aim_screen)
	var best := 320.0
	aim_target = null
	# Against each enemy's real hit shape, so the sight rests on the exact part under the cursor
	# (a boss's rotor or rocket rack, not just its middle).
	for enemy in world.enemies:
		var t := enemy.hit_test(origin, origin + dir * best, 0.6)
		if t >= 0.0 and t < best:
			best = t
			aim_target = enemy
	aim_toy = world.director.scenery.toy_on(origin, origin + dir * best) if world.director else null
	if aim_toy != null:
		best = aim_toy.hit_test(origin, origin + dir * best, Scenery.TOY_PAD)
		aim_target = null
	var ground := _ray_ground(origin, dir, best)
	if ground >= 0.0 and ground < best:
		best = ground
		aim_target = null
		aim_toy = null
	aim_point = origin + dir * best
	# Turret traverse and gun elevation follow the soft-locked target's lead point, else the aim
	# point. Seen from the low muzzle, a drone and the ground past it on the sight line are far
	# apart, and rounds may only leave a few degrees off the barrel.
	var lay := aim_point
	var lock := _pick_coax_target()
	_update_charge_lock()
	if is_instance_valid(charge_lock):
		lock = charge_lock
	var ease_in := 1.0 if lock != _sight_lock else 1.0 - exp(-SIGHT_RATE * delta) # Snaps when the lock changes hands.
	if is_instance_valid(lock):
		var speed: float = shell_speed() if lock == charge_lock else Armament.GUNS[Armament.tier_calibers(coax_tier)[0]].speed
		# The aimed spot eases, so the sight sliding on and off the target's shape does not jerk the barrel.
		var spot := _aimed_spot(lock)
		_lay_offset = _lay_offset.lerp(Vector3.ZERO if spot == Vector3.INF else spot - lock.hit_center(), ease_in)
		lay = lead_point(model.muzzle.global_position, speed, lock, lock.hit_center() + _lay_offset)
	# The sight's range follows the locked target's lay point, else the aim point, and eases too.
	sight_range = lerpf(sight_range, model.muzzle.global_position.distance_to(lay), ease_in)
	_sight_lock = lock
	# Stabilizer: the turret holds its bearing in the world while the hull swings under it (a drift,
	# a hard turn), so only the traverse toward a new aim is rate-limited.
	model.turret.rotation.y -= wrapf(hull_yaw - _stabilized_yaw, -PI, PI)
	_stabilized_yaw = hull_yaw
	var local := model.turret.global_transform.affine_inverse() * lay
	var yaw := atan2(-local.x, -local.z)
	model.turret.rotation.y = rotate_toward(model.turret.rotation.y, model.turret.rotation.y + yaw, TURRET_RATE * modules.traverse_factor() * delta)
	var to_aim := local - model.gun_pivot.position
	var pitch := clampf(atan2(to_aim.y, Vector2(to_aim.x, to_aim.z).length()), deg_to_rad(-8.0), deg_to_rad(55.0))
	model.gun_pivot.rotation.x = move_toward(model.gun_pivot.rotation.x, pitch, PITCH_RATE * delta)
	_barrel_recoil = move_toward(_barrel_recoil, 0.0, delta * 2.5)
	model.barrel.position.z = _barrel_recoil


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		using_gamepad = false


func _aim_assist(delta: float) -> void:
	var cam := World.current.camera
	var best_distance := 68.0
	var best := Vector2.INF
	for enemy in World.current.enemies:
		# A ground boss whose armour only sparks pulls the sight onto its modules instead of its middle.
		var parts: Dictionary = enemy.aim_parts() if enemy.has_method("aim_parts") and not enemy.flying else {}
		var points: Array = [enemy.hit_center()] if parts.is_empty() else parts.values().map(func(part: Array) -> Vector3: return part[0])
		for point: Vector3 in points:
			if cam.is_position_behind(point):
				continue
			var screen := cam.unproject_position(point)
			var distance := screen.distance_to(aim_screen)
			if distance < best_distance:
				best_distance = distance
				best = screen
	for spec: Scenery.Spec in World.current.director.scenery.toys if World.current.director else []:
		var toy := spec.node as Prop if is_instance_valid(spec.node) else null
		if toy == null or toy.dead or toy.is_falling() or cam.is_position_behind(toy.hit_center()) or toy.hit_center().distance_to(global_position) > Scenery.TOY_RANGE:
			continue
		var screen := cam.unproject_position(toy.hit_center())
		if screen.distance_to(aim_screen) < best_distance:
			best_distance = screen.distance_to(aim_screen)
			best = screen
	if best != Vector2.INF:
		aim_screen = aim_screen.lerp(best, clampf(6.0 * delta, 0.0, 1.0))


func _ray_ground(origin: Vector3, dir: Vector3, max_distance: float) -> float:
	var t := 0.0
	var step := 2.0
	var previous := 0.0
	while t < max_distance:
		var p := origin + dir * t
		if p.y < Course.height_at(p):
			var a := previous
			var b := t
			for _i in 8:
				var m := (a + b) * 0.5
				var q := origin + dir * m
				if q.y < Course.height_at(q):
					b = m
				else:
					a = m
			return b
		previous = t
		t += step
		step = minf(step * 1.08, 8.0)
	return -1.0


## Direction from a muzzle to the aim point, lead-corrected for the locked target, but never more
## than a few degrees off where the barrel points.
func _fire_direction(from: Vector3, speed: float) -> Vector3:
	var target := aim_point
	var lock := charge_lock if is_instance_valid(charge_lock) else coax_target
	if is_instance_valid(lock) and lock is Enemy:
		target = lead_point(from, speed, lock, _aimed_spot(lock))
	return along_barrel(-model.barrel.global_basis.z, (target - from).normalized())


## Where to aim so a round at `speed` meets `target`: a few passes settle the flight time.
## Where to shoot to hit `target` (at `spot` on it, or its middle) as it moves.
func lead_point(from: Vector3, speed: float, target: Entity, spot := Vector3.INF) -> Vector3:
	var enemy_velocity := (target as Enemy).track_velocity if target is Enemy and modules.lead_online() else Vector3.ZERO
	var p := target.hit_center() if spot == Vector3.INF else spot
	var aim := p
	for i in 3:
		aim = p + enemy_velocity * (from.distance_to(aim) / speed)
	return aim


func _cancel_charge() -> void:
	_reset_charge()
	_fire_held = false
	_fire_released = false
	_spent = false
	_recover = 0.0
	_burst = 0.0
	_salvo.clear()
	micro_marked.clear()
	_lock_shots.clear()
	charge_lock = null
	charge_part = ""
	lock_charge = 0.0


func _reset_charge() -> void:
	micro_locks.clear()
	charge = 0.0
	_hold = 0.0
	_auto_fire = false
	charge_candidate = null # The lock outlives the shot: only its target dying or leaving the view drops it.


func is_charging() -> bool:
	return input_enabled and _fire_held and not _spent and _hold >= Armament.TAP_TIME


## Seconds from the first charge to full: a damaged breech loads slower.
func charge_time() -> float:
	# Special rounds are snap shots: their first (and only) step charges twice as fast.
	var quick := 1.0 if current_round in [Armament.Round.APHE, Armament.Round.APFSDS] else 0.5
	return (Armament.FULL_TIME - Armament.TAP_TIME) * modules.breech_factor() * quick


## Seconds of hold at which the gun fires by itself: the moment the third lock box lands, so holding
## on never costs time.
func auto_fire_hold() -> float:
	return Armament.TAP_TIME + charge_time()



## How fast a round of this charge flies, for leading the lock: a quick shell flies, a full charge lands at once.
func shell_speed(power := charge) -> float:
	return Armament.SHELL_SPEED if power >= 1.0 else Armament.quick_speed(power)


func _update_charge(delta: float) -> void:
	if not input_enabled or dead or _respawn > 0.0:
		_cancel_charge()
		return
	for mark in micro_marked:
		if not is_instance_valid(mark[0]) or _charge_distance(mark[0], mark[1]) == INF:
			_release_micro_mark(mark)
	var held := Input.is_action_pressed("fire")
	_fire_released = _fire_held and not held
	var waited := minf(_recover, delta)
	_recover -= waited
	# Held through a shot, the gun starts charging again by itself as soon as it has recovered and
	# the sight finds an enemy to lock: no need to let go and press again.
	if not held or (_spent and _recover <= 0.0 and _nearest_lockable()[0] != null):
		_spent = false
	if current_round == Armament.Round.MICRO:
		_update_micro_locks(delta - waited, held and not _spent and _recover <= 0.0)
		_fire_held = held
		return
	if held and not _spent and _recover <= 0.0:
		var before := _hold
		_hold += delta - waited # Only the time after recovery counts.
		if before < Armament.TAP_TIME and _hold >= Armament.TAP_TIME:
			Sfx.play("charge", global_position)
		var step := round_step(current_round)
		_auto_fire = _hold >= auto_fire_hold() or (step < 1.0 and _hold >= Armament.TAP_TIME + step * charge_time())
	elif not _fire_released: # The release frame keeps the charge it let go with.
		_hold = 0.0
	# Snap rounds stop at the first box; APHE and APFSDS keep charging to the third.
	charge = clampf((_hold - Armament.TAP_TIME) / charge_time(), 0.0, round_step(current_round))
	# Each lock box rings the next note up (G, A, B), so the charge reads by ear as well as by eye.
	var stage := Armament.stage(charge)
	if stage > _stage_rung:
		Sfx.ui("charge_%d" % stage)
	_stage_rung = stage
	_fire_held = held


## Canister shows the actual cone footprint at the sight's range, in 3D-view pixels.
func charge_ring_radius() -> float:
	if current_round != Armament.Round.CANISTER:
		return Armament.LOCK_RADIUS
	var cam := World.current.camera
	var distance := model.muzzle.global_position.distance_to(aim_point)
	var radius := distance * Armament.CANISTER_SPREAD
	var center := cam.unproject_position(aim_point)
	var pixels := maxf(center.distance_to(cam.unproject_position(aim_point + cam.global_basis.x * radius)), center.distance_to(cam.unproject_position(aim_point + cam.global_basis.y * radius)))
	return clampf(pixels, 8.0, 220.0)


func _charge_distance(target: Entity, part: String) -> float:
	if _lock_distance(target) == INF:
		return INF
	var parts := target.aim_parts()
	var at: Vector3 = parts[part][0] if parts.has(part) else target.hit_center()
	var cam := World.current.camera
	return INF if cam.is_position_behind(at) else cam.unproject_position(at).distance_to(aim_screen)


## Micro-missiles lock instantly: while the button is held, every MICRO_LOCK_INTERVAL the enemy
## nearest the sight within the lock ring gains one more lock, up to MICRO_LOCKS, and the salvo
## goes the moment the last one lands. Locks on an enemy that died or left the view drop.
func _update_micro_locks(delta: float, holding: bool) -> void:
	micro_locks = micro_locks.filter(func(lock: Array) -> bool: return is_instance_valid(lock[0]) and _charge_distance(lock[0], lock[1]) < INF)
	charge = 0.0
	if not holding:
		_micro_since = INF
		return
	_micro_since += delta
	if micro_locks.size() >= Armament.MICRO_LOCKS:
		return
	var nearest := _nearest_lockable()
	if nearest[0] == null:
		return
	var stacked := micro_locks.any(func(lock: Array) -> bool: return lock[0] == nearest[0])
	if _micro_since < (Armament.MICRO_STACK_INTERVAL if stacked else Armament.MICRO_LOCK_INTERVAL):
		return
	micro_locks.append([nearest[0], nearest[1]])
	_micro_since = 0.0
	Sfx.ui("charge_%d" % mini(micro_locks.size(), 3))
	_auto_fire = micro_locks.size() >= Armament.MICRO_LOCKS


## The enemy (and its part) nearest the sight within the lock ring, or [null, ""].
## ATGM and MICRO prefer flying enemies within that same ring; MICRO retains a narrow seeker lock without the FCS.
func _nearest_lockable() -> Array:
	var candidate: Entity = null
	var part := ""
	var radius := charge_ring_radius() * (maxf(modules.lock_factor(), 0.2) if current_round == Armament.Round.MICRO else modules.lock_factor())
	var best := radius
	var prefer_air := current_round in [Armament.Round.ATGM, Armament.Round.MICRO]
	for enemy in World.current.enemies:
		var nearest_part := _pick_part(enemy)
		var distance := _charge_distance(enemy, nearest_part)
		if distance >= radius:
			continue
		if prefer_air and candidate != null and candidate.flying != enemy.flying:
			if not enemy.flying:
				continue
		elif distance >= best:
			continue
		best = distance
		candidate = enemy
		part = nearest_part
	return [candidate, part]


func _update_charge_lock() -> void:
	if modules.lock_factor() <= 0.0 or current_round in AREA_ROUNDS or current_round == Armament.Round.MICRO:
		charge_lock = null
		charge_part = ""
		charge_candidate = null
		lock_charge = 0.0
		_lock_shots.clear()
		return
	# Hold the lock through charging and flight, until the target disappears or its shots resolve.
	# Driving is slowed instead (`_lock_move_factor`) to keep it on screen.
	# Only putting the sight on scenery worth hitting, well off the locked enemy, takes it away.
	var held := _charge_distance(charge_lock, charge_part) if is_instance_valid(charge_lock) else INF
	if held < INF and (aim_toy == null or held < TOY_UNLOCK):
		return
	charge_lock = null
	charge_part = ""
	for id in _lock_shots:
		_release_lock_shot(id)
	if _lock_shots.is_empty():
		lock_charge = 0.0
	if not is_charging():
		return
	if aim_toy != null:
		charge_candidate = null
		return
	var nearest := _nearest_lockable()
	var candidate: Entity = nearest[0]
	var part: String = nearest[1]
	charge_candidate = candidate
	if candidate:
		_lock_shots.clear()
		lock_charge = 0.0
		charge_lock = candidate
		charge_part = part
		charge_locked.emit(candidate)
		Sfx.play("lock", global_position, 2.0, 1.2)


func _update_weapons(delta: float) -> void:
	coax_part = _pick_part(coax_target)
	_update_salvo(delta)
	# The coax fires bursts on its own at whatever the sight soft-locks, a short pause between them;
	# the coax button fires them at will, target or not. With the sight gone it still opens up on an
	# enemy under the reticle, only unguided.
	_burst_gap -= delta
	if input_enabled and _burst <= 0.0 and _burst_gap <= 0.0 and (Input.is_action_pressed("coax") or is_instance_valid(coax_target) or World.current.enemies.any(func(enemy: Entity) -> bool: return _lock_distance(enemy) < SOFT_LOCK_RADIUS)):
		# Half an interval short, so the last round lands inside it.
		_burst = (Armament.COAX_BURST_ROUNDS - 0.5) * Armament.GUNS[Armament.tier_calibers(coax_tier)[0]].interval
		_burst_gap = _burst + Armament.COAX_BURST_GAP
	if input_enabled and _burst > 0.0:
		_burst -= delta
		var calibers := Armament.tier_calibers(coax_tier)
		for i in calibers.size():
			_coax_timers[i] -= delta
			if _coax_timers[i] <= 0.0:
				var spec: Dictionary = Armament.GUNS[calibers[i]]
				_coax_timers[i] += spec.interval
				_fire_coax(model.coax_muzzles[i], calibers[i], spec, coax_target)
	else:
		for i in _coax_timers.size():
			_coax_timers[i] = maxf(_coax_timers[i] - delta, 0.0)
	if _fire_released or _auto_fire:
		if input_enabled and (Armament.stage(charge) >= 1 or not micro_locks.is_empty()):
			fire_cannon(Vector3.INF, Vector3.ZERO, charge)
			_recover = Armament.CANNON_RECOVER * (VENT_RELOAD if overheated else 1.0)
			_spent = _auto_fire
		_reset_charge()


## The fire-control system's soft lock: the enemy under the reticle, else the one nearest it on
## screen within a small radius. The coax leads it automatically.
## The point to lead on a locked target: the locked module's middle, else exactly where the sight
## rests when it is on the target, otherwise its middle (a soft lock pulls toward the center).
func _aimed_spot(target: Entity) -> Vector3:
	if target == charge_lock and not charge_part.is_empty():
		var parts := target.aim_parts()
		if parts.has(charge_part):
			return parts[charge_part][0]
	if target == coax_target and not coax_part.is_empty():
		var parts := target.aim_parts()
		if parts.has(coax_part):
			return parts[coax_part][0]
	return aim_point if target == aim_target else Vector3.INF


## On a target made of modules, the one nearest the sight on screen.
func _pick_part(target: Entity) -> String:
	if not is_instance_valid(target):
		return ""
	var cam := World.current.camera
	var best := ""
	var best_distance := PART_LOCK_RADIUS
	var parts := target.aim_parts()
	for name: String in parts:
		var at: Vector3 = parts[name][0]
		if cam.is_position_behind(at):
			continue
		var distance := cam.unproject_position(at).distance_to(aim_screen)
		if distance < best_distance:
			best = name
			best_distance = distance
	return best


## Picks once a frame (in _update_aim) into `coax_target`, which the guns and the sight then share.
## A held lock stays while it is in range, on screen and within LOCK_HOLD radii of the reticle;
## another enemy takes it only by being clearly nearer the reticle (LOCK_SWITCH).
func _pick_coax_target() -> Entity:
	var held: Entity = coax_target if is_instance_valid(coax_target) else null
	coax_target = null
	if modules.lock_factor() <= 0.0 or aim_toy != null:
		return null # The sight is gone, or on scenery worth hitting: the guns go where the reticle points.
	if is_instance_valid(aim_target) and not aim_target.dead:
		coax_target = aim_target
		return coax_target
	var radius := SOFT_LOCK_RADIUS * modules.lock_factor()
	var limit := radius
	var held_distance := _lock_distance(held)
	if held_distance <= radius * LOCK_HOLD:
		coax_target = held
		limit = minf(radius, held_distance * LOCK_SWITCH)
	for enemy in World.current.enemies:
		if enemy == held:
			continue
		var distance := _lock_distance(enemy)
		if distance < limit:
			limit = distance
			coax_target = enemy
	return coax_target


## Screen distance from the reticle to an enemy the FCS could lock, else INF.
func _lock_distance(enemy: Entity) -> float:
	if not is_instance_valid(enemy) or enemy.dead or enemy is Flare or (enemy is Enemy and ((enemy as Enemy).hidden or (enemy as Enemy).arriving)):
		return INF
	var cam := World.current.camera
	if cam.is_position_behind(enemy.hit_center()) or enemy.hit_center().distance_to(global_position) > COAX_RANGE:
		return INF
	return cam.unproject_position(enemy.hit_center()).distance_to(aim_screen)


## Where the chevron sits: along the barrel at the smoothed sight range.
func sight_point() -> Vector3:
	return model.muzzle.global_position - model.barrel.global_basis.z * maxf(sight_range, 8.0)


## Rounds leave along the barrel: the ballistic computer may correct only a few degrees off it,
## so a gun still traversing never fires somewhere it is not pointing.
static func along_barrel(barrel: Vector3, wanted: Vector3, max_degrees := 6.0) -> Vector3:
	var angle := barrel.angle_to(wanted)
	if angle <= deg_to_rad(max_degrees):
		return wanted
	return barrel.slerp(wanted, deg_to_rad(max_degrees) / angle).normalized()


func _fire_coax(muzzle: Node3D, caliber: int, spec: Dictionary, target: Entity) -> void:
	var world := World.current
	var from := muzzle.global_position
	var aim := lead_point(from, spec.speed, target, _aimed_spot(target)) if is_instance_valid(target) else aim_point
	var dir := along_barrel(-model.barrel.global_basis.z, (aim - from).normalized())
	dir = (dir + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * spec.spread).normalized()
	var bullet := world.spawn_projectile(Team.PLAYER, from, dir * spec.speed, "bullet", spec.color)
	bullet.hit = Hit.make(Hit.Kind.BULLET, spec.damage, from)
	bullet.hit.caliber = caliber
	bullet.hit.source = self
	bullet.life = 0.9
	bullet.ricochet = caliber < 20
	if spec.blast > 0.0:
		bullet.blast_radius = spec.blast
		bullet.blast_damage = spec.damage * 0.5
		bullet.blast_colors = [Palette.WHITE, Palette.PEACH, Palette.CORAL]
	world.fx.muzzle_flash(from + dir * 0.2, dir, 0.55 + caliber * 0.04, spec.color)
	_barrel_recoil = maxf(_barrel_recoil, 0.08 + caliber * 0.006)
	world.shake(0.01 + caliber * 0.001)
	# Brass spills out of the mantlet and bounces off the deck.
	var eject := global_basis.x * randf_range(2.0, 4.0) + Vector3.UP * randf_range(3.0, 5.0)
	world.fx.spawn(Fx.Kind.SOLID, from - dir * 0.6, eject, 0.9, 0.15 + caliber * 0.01, Color.WHITE, {"gravity": 22.0, "bounce": true, "spin": 1.0, "material": Fx.Debris.BRASS})
	Sfx.gun(spec.sound, randf_range(0.93, 1.07))


## Fires the loaded round from the barrel, or from `from` along `toward` when given (the debug
## room shoots from its camera).
func fire_cannon(from := Vector3.INF, toward := Vector3.ZERO, power := 0.0) -> void:
	var muzzle := model.muzzle.global_position if from == Vector3.INF else from
	var barrel_dir := -model.barrel.global_basis.z if toward == Vector3.ZERO else toward.normalized()
	var shot_dir := func(speed: float) -> Vector3: return barrel_dir if toward != Vector3.ZERO else _fire_direction(muzzle, speed)
	var round := current_round
	if round == Armament.Round.MICRO and micro_locks.is_empty():
		return
	power = clampf(power, 0.0, 1.0)
	if is_instance_valid(charge_lock):
		lock_charge = power
		lock_visual = _lock_visual(charge_lock, charge_part)
	World.current.stats.shots += 1
	if power >= 1.0:
		World.current.stats.charged_shots += 1
	match round:
		Armament.Round.CANISTER:
			_fire_canister(muzzle, shot_dir.call(200.0))
		Armament.Round.DRAGON:
			DragonBreath.fire(self, shot_dir.call(DragonBreath.MEAN_SPEED), from, float(power >= 1.0))
		Armament.Round.ATGM:
			_fire_atgm(muzzle, shot_dir.call(Armament.ATGM_LAUNCH_SPEED))
		Armament.Round.MICRO:
			for i in micro_locks.size():
				var shot := [micro_locks[i][0], micro_locks[i][1], i * Armament.MICRO_RIPPLE, i, micro_locks.size(), false, _lock_visual(micro_locks[i][0], micro_locks[i][1])]
				_salvo.append(shot)
				micro_marked.append(shot)
		_:
			_fire_shell(round, muzzle, shot_dir.call(INF if round == Armament.Round.APFSDS else shell_speed(power)), power)
	if round != Armament.Round.APHE:
		round_count -= 1
		if round_count <= 0:
			current_round = Armament.Round.APHE
		round_changed.emit()
	if round not in [Armament.Round.ATGM, Armament.Round.MICRO]:
		_cannon_feedback(muzzle, barrel_dir, power) # Missiles pop out on their own (_missile_launch).


## A wall of tungsten balls, and a muzzle blast that flattens everything just ahead.
func _fire_canister(muzzle: Vector3, aim_dir: Vector3) -> void:
	var world := World.current
	world.blast(muzzle + aim_dir * 7.0, 6.0, 260.0, Team.PLAYER, _cannon_hit(), null, [Palette.WHITE, Palette.BUTTER, Palette.AMBER], aim_dir)
	# Fifty hitscan balls land at once, each drawn as a yellow streak.
	var side := aim_dir.cross(Vector3.UP if absf(aim_dir.y) < 0.99 else Vector3.RIGHT).normalized()
	var up := side.cross(aim_dir)
	for i in 50:
		var spread := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * Armament.CANISTER_SPREAD
		var dir := (aim_dir + side * spread.x + up * spread.y).normalized()
		var pellet := world.spawn_projectile(Team.PLAYER, muzzle, dir * 200.0, "pellet", Palette.BUTTER)
		pellet.hit = Hit.make(Hit.Kind.BULLET, 90.0, muzzle)
		pellet.hit.caliber = 20
		pellet.hit.source = self
		pellet.hit.weapon = "canister" # Shreds: what it kills is torn apart and flung back.
		pellet.hit.stagger = 0.4
		pellet.impacted.connect(_count_pellet, CONNECT_ONE_SHOT)
		var end := pellet.resolve_now(Armament.CANISTER_RANGE)
		world.fx.beam(muzzle, end, Palette.WHITE, 0.06, 0.08, true)
		world.fx.beam(muzzle, end, Palette.BUTTER, 0.18, 0.14, true)
		world.fx.spawn(Fx.Kind.FLAME, end, Vector3.UP * 2.0, 0.12, 0.5, Palette.BUTTER)


## A 100 mm shell: quick shots fly and full shots are hitscan, except APFSDS, always a beam.
## HEAT and airburst use quick/full tables; APFSDS damage and reach grow with charge.
func _fire_shell(round: Armament.Round, muzzle: Vector3, dir: Vector3, power := 0.0) -> void:
	var world := World.current
	var full := power >= 1.0
	var dart := round == Armament.Round.APFSDS
	var table := float(full)
	var color: Color = Armament.ROUND_COLORS[round]
	var shell := world.spawn_projectile(Team.PLAYER, muzzle, dir * (Armament.SHELL_SPEED if dart else shell_speed(power)), "dart" if dart else "shell", color)
	shell.hit = Hit.make(Hit.Kind.SHELL, Armament.SHELL_DAMAGE, muzzle)
	shell.hit.caliber = 100
	shell.hit.source = self
	shell.hit.weapon = "cannon"
	shell.hit.power = power
	shell.hit.stagger = 0.4
	shell.gravity = 0.0
	shell.life = 2.0 if full else Armament.SHELL_RANGE / Armament.quick_speed(power)
	shell.impact_sound = "blast"
	shell.impacted.connect(_count_hit, CONNECT_ONE_SHOT)
	_track_lock_shot(shell)
	match round:
		Armament.Round.APHE:
			# A small filler: it wrecks what it hits and, charged, the pack around it.
			shell.hit.damage = Armament.SHELL_DAMAGE * Armament.APHE_DAMAGE.y if full else lerpf(Armament.QUICK_DAMAGE.x, Armament.QUICK_DAMAGE.y, power)
			shell.blast_radius = (Armament.APHE_RADIUS.y if full else lerpf(Armament.QUICK_RADIUS.x, Armament.QUICK_RADIUS.y, power)) * Armament.HE_RADIUS_SCALE
			shell.blast_damage = Armament.APHE_BLAST.y if full else lerpf(Armament.QUICK_BLAST.x, Armament.QUICK_BLAST.y, power)
			shell.pierce_entities = full
		Armament.Round.HEAT:
			shell.hit.damage = Armament.SHELL_DAMAGE * 1.5
			shell.hit.pierce = true
			shell.hit.stagger = lerpf(Armament.HEAT_STAGGER.x, Armament.HEAT_STAGGER.y, table)
			shell.blast_radius = lerpf(Armament.HEAT_RADIUS.x, Armament.HEAT_RADIUS.y, table)
			shell.blast_damage = 500.0
			shell.blast_colors = [Palette.WHITE, Palette.CORAL, Palette.RED, Palette.PEACH]
		Armament.Round.APFSDS:
			shell.hit.weapon = "apfsds"
			shell.hit.damage = Armament.SHELL_DAMAGE * 2.0 * lerpf(Armament.APFSDS_DAMAGE.x, Armament.APFSDS_DAMAGE.y, power)
			shell.hit.pierce = true
			shell.pierce_entities = true
			shell.pierce_props = true
			shell.impact_sound = "hit_confirm"
		Armament.Round.AIRBURST:
			# A slow, visible round with a proximity fuse: it bursts into a ring of shot as it passes
			# near any enemy, or at the end of its range.
			shell.hit.damage = Armament.AIRBURST_FRAGMENT_DAMAGE / Armament.SHELL_DAMAGE_SCALE # Scaled back up below.
			shell.hit.weapon = "airburst" # An area round even when it strikes something itself.
			shell.velocity = dir * Armament.AIRBURST_SPEED
			shell.life = Armament.SHELL_RANGE / Armament.AIRBURST_SPEED
			shell.fuse_distance = Armament.SHELL_RANGE
			shell.airburst_fragments = roundi(lerpf(Armament.AIRBURST_FRAGMENTS.x, Armament.AIRBURST_FRAGMENTS.y, table))
			shell.proximity = lerpf(Armament.AIRBURST_PROXIMITY.x, Armament.AIRBURST_PROXIMITY.y, table)
	shell.hit.damage *= Armament.SHELL_DAMAGE_SCALE
	shell.blast_damage *= Armament.SHELL_DAMAGE_SCALE
	if not full and not dart:
		# A quick shell is a visible round: drawn big, with a glowing tracer streaming behind it.
		shell.scale = Vector3.ONE * QUICK_SHELL_SCALE
		shell.glow_trail = color
		return
	var reach := Armament.SHELL_RANGE * (lerpf(Armament.APFSDS_RANGE.x, Armament.APFSDS_RANGE.y, power) if dart else 1.0)
	# Beams aim at the lock. Only other full-charge rounds skip obstacles before reaching it.
	if is_instance_valid(charge_lock) and round != Armament.Round.AIRBURST:
		var at := _aimed_spot(charge_lock)
		at = charge_lock.hit_center() if at == Vector3.INF else at
		# The sight's selection tolerance must not aim a zero-width dart outside the real body.
		if dart and charge_lock.hit_test(muzzle, muzzle + (at - muzzle).normalized() * reach) < 0.0:
			at = charge_lock.hit_center()
		shell.velocity = (at - muzzle).normalized() * shell.velocity.length()
		if not dart:
			shell.sure_target = charge_lock
			shell.homing_part = charge_part
	if dart:
		_discard_sabot(muzzle, shell.velocity.normalized())
	var end := shell.resolve_now(reach)
	if dart:
		world.fx.rail_beam(muzzle, end, color, Armament.stage(power))
		return
	world.fx.beam(muzzle, end, Palette.WHITE, 0.5, 0.1, true)
	world.fx.beam(muzzle, end, color, 1.4, 0.18, true)
	world.fx.beam(muzzle, end, color, 2.6, 0.08, true)
	world.fx.light_flash(end, 20.0, color, 30.0)
	var length := muzzle.distance_to(end)
	for k in int(length / 6.0):
		var at := muzzle.lerp(end, (k + 0.5) * 6.0 / length)
		world.fx.spawn(Fx.Kind.GLOW, at, Vector3(randf_range(-0.4, 0.4), 0.8, randf_range(-0.4, 0.4)), randf_range(0.5, 0.9), 0.5, Palette.MIST, {"end_size": 1.4, "drag": 2.0, "fade": 0.2})


## Four carrier petals peel away ahead of the muzzle: short-lived, physical, damaging debris.
func _discard_sabot(muzzle: Vector3, dir: Vector3) -> void:
	var side := dir.cross(Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT).normalized()
	var up := side.cross(dir)
	for i in 4:
		var radial := side * cos(i * TAU / 4.0) + up * sin(i * TAU / 4.0)
		var petal := Projectile.new()
		petal.velocity = dir * Armament.SABOT_SPEED + radial * Armament.SABOT_SPREAD_SPEED
		petal.gravity = 9.0
		petal.life = Armament.SABOT_LIFE
		petal.radius = 0.12
		petal.hit = Hit.make(Hit.Kind.FRAGMENT, Armament.SABOT_DAMAGE, muzzle)
		petal.hit.caliber = 20
		petal.hit.source = self
		petal.hit.weapon = "sabot"
		var builder := LowPoly.new()
		builder.box(Transform3D(), Vector3(0.3, 0.12, 0.8), Palette.STONE)
		var mesh := MeshInstance3D.new()
		mesh.mesh = builder.mesh()
		petal.add_child(mesh)
		World.current.add_child(petal)
		petal.global_position = muzzle + radial * 0.18
		petal.look_at(petal.global_position + petal.velocity, up)


## A guided missile of the loaded round, homing on `target` (its `part`) and re-locking the nearest
## enemy ahead if that is gone. The caller sets its damage.
func _spawn_missile(round: Armament.Round, muzzle: Vector3, dir: Vector3, target: Entity, part: String) -> Projectile:
	var color: Color = Armament.ROUND_COLORS[round]
	var missile := World.current.spawn_projectile(Team.PLAYER, muzzle, dir * Armament.ATGM_LAUNCH_SPEED, Armament.ROUND_IDS[round], color)
	missile.hit = Hit.make(Hit.Kind.SHELL, 0.0, muzzle)
	missile.hit.source = self
	missile.hit.weapon = "cannon"
	missile.hit.stagger = 0.4
	missile.impact_sound = "blast"
	missile.impacted.connect(_count_hit, CONNECT_ONE_SHOT)
	missile.glow_trail = color
	missile.trail = Projectile.ROCKET_SMOKE # A rocket motor's flame and a thick smoke line, like the enemies' missiles.
	missile.life = Armament.ATGM_LIFE
	missile.thrust = Armament.ATGM_THRUST
	missile.max_speed = Armament.ATGM_SPEED
	missile.turn_rate = Armament.MICRO_TURN if round == Armament.Round.MICRO else Armament.ATGM_TURN
	missile.turn_rate_increment = Armament.MICRO_TURN_INCREMENT if round == Armament.Round.MICRO else Armament.ATGM_TURN_INCREMENT
	missile.homing_lead = true
	missile.retarget_range = Armament.ATGM_RETARGET_RANGE
	missile.prefer_air = true
	missile.homing_target = target
	missile.homing_part = part
	missile.sure_target = target # Like a locked full charge, nothing in between stops it short of its lock.
	return missile


## The ATGM hits like the full-charge APHE shell. It homes on the charge lock (and its module), else
## whatever the lock ring holds at launch (its snap charge can fire before the lock has settled),
## else the coax's soft lock; with none it locks the nearest enemy ahead as it flies.
func _fire_atgm(muzzle: Vector3, dir: Vector3) -> void:
	var target: Entity = charge_lock
	var part := charge_part
	if not is_instance_valid(target):
		var nearest := _nearest_lockable()
		target = nearest[0] if nearest[0] != null else (coax_target if is_instance_valid(coax_target) else null)
		part = nearest[1] if nearest[0] != null else coax_part
	var missile := _spawn_missile(Armament.Round.ATGM, muzzle, dir, target, part)
	_track_lock_shot(missile)
	missile.hit.damage = Armament.SHELL_DAMAGE * Armament.APHE_DAMAGE.y * Armament.SHELL_DAMAGE_SCALE
	missile.hit.caliber = 100
	missile.hit.power = 1.0
	missile.blast_radius = Armament.APHE_RADIUS.y * Armament.HE_RADIUS_SCALE
	missile.blast_damage = Armament.APHE_BLAST.y * Armament.SHELL_DAMAGE_SCALE
	missile.glow_size = 1.6
	missile.trail_size = 3.0
	missile.scale = Vector3.ONE * QUICK_SHELL_SCALE
	_missile_launch(Armament.Round.ATGM, muzzle, dir)


## A soft pop of smoke and the hiss of a motor, not a gun's flash and boom: the missile itself is
## what to watch.
func _missile_launch(round: Armament.Round, muzzle: Vector3, dir: Vector3) -> void:
	var micro := round == Armament.Round.MICRO
	World.current.fx.smoke_puff(muzzle + dir * 0.5, 0.5 if micro else 0.8, dir * 2.0)
	World.current.fx.muzzle_flash(muzzle, dir, 0.35 if micro else 0.5, Armament.ROUND_COLORS[round])
	Sfx.play("launch", muzzle, -2.0 if micro else 2.0, randf_range(1.3, 1.5) if micro else 1.0)


## Lets the micro-missiles of a salvo go, one MICRO_RIPPLE after another, off the barrel's current
## line, evenly spaced around a cone of MICRO_INITIAL_SPLIT radians.
func _update_salvo(delta: float) -> void:
	for shot in _salvo:
		shot[2] -= delta
	var due := _salvo.filter(func(shot: Array) -> bool: return shot[2] <= 0.0)
	_salvo = _salvo.filter(func(shot: Array) -> bool: return shot[2] > 0.0)
	for shot in due:
		var muzzle := model.muzzle.global_position
		var basis := model.barrel.global_basis.orthonormalized()
		var forward := -basis.z
		var phase := TAU * float(shot[3]) / float(shot[4])
		var radial := basis.x * cos(phase) + basis.y * sin(phase)
		var dir := forward * cos(Armament.MICRO_INITIAL_SPLIT) + radial * sin(Armament.MICRO_INITIAL_SPLIT)
		var missile := _spawn_missile(Armament.Round.MICRO, muzzle, dir, shot[0] if is_instance_valid(shot[0]) else null, shot[1])
		missile.resolved.connect(_release_micro_mark.bind(shot), CONNECT_ONE_SHOT)
		var full := Armament.SHELL_DAMAGE * Armament.APHE_DAMAGE.y * Armament.SHELL_DAMAGE_SCALE
		missile.hit.damage = full * Armament.MICRO_DAMAGE
		missile.hit.caliber = Armament.MICRO_CALIBER
		missile.hit.stagger = 0.2
		missile.blast_radius = Armament.MICRO_BLAST_RADIUS * Armament.HE_RADIUS_SCALE
		missile.blast_damage = Armament.APHE_BLAST.y * Armament.SHELL_DAMAGE_SCALE * Armament.MICRO_DAMAGE
		missile.glow_size = 0.7
		missile.trail_size = 2.0
		_missile_launch(Armament.Round.MICRO, muzzle, dir)


func _lock_visual(target: Entity, part: String) -> Array:
	if not is_instance_valid(target):
		return []
	var parts := target.aim_parts()
	return [parts[part][0], parts[part][1] * 0.5] if parts.has(part) else [target.hit_center(), target.radius]


func _track_lock_shot(projectile: Projectile) -> void:
	if not is_instance_valid(charge_lock):
		return
	var id := projectile.get_instance_id()
	_lock_shots[id] = false
	projectile.resolved.connect(_release_lock_shot.bind(id), CONNECT_ONE_SHOT)


func _release_lock_shot(id: int) -> void:
	if not _lock_shots.has(id) or _lock_shots[id]:
		return
	_lock_shots[id] = true
	if is_inside_tree():
		get_tree().create_timer(LOCK_RELEASE_DELAY, false, false, true).timeout.connect(_finish_lock_shot.bind(id))


func _finish_lock_shot(id: int) -> void:
	if not _lock_shots.has(id):
		return # An old target's shot must not release a newly acquired lock.
	_lock_shots.erase(id)
	if not _lock_shots.is_empty():
		return
	lock_charge = 0.0
	if not is_charging():
		charge_lock = null
		charge_part = ""
		charge_candidate = null


func _release_micro_mark(shot: Array) -> void:
	if shot[5]:
		return
	shot[5] = true
	if is_inside_tree():
		get_tree().create_timer(LOCK_RELEASE_DELAY, false, false, true).timeout.connect(_finish_micro_mark.bind(shot))


func _finish_micro_mark(shot: Array) -> void:
	micro_marked = micro_marked.filter(func(mark: Array) -> bool: return not is_same(mark, shot))


## A player cannon hit template for blasts fired straight from the muzzle.
func _cannon_hit() -> Hit:
	var hit := Hit.make(Hit.Kind.BLAST, 0.0, global_position)
	hit.source = self
	hit.stagger = 1.0
	hit.weapon = "cannon"
	return hit


func _cannon_feedback(muzzle: Vector3, dir: Vector3, power := 0.0) -> void:
	var world := World.current
	_barrel_recoil = 0.7
	if world.rail.mode != Rail.Mode.ARENA:
		local_velocity.y -= lerpf(Armament.RECOIL.x, Armament.RECOIL.y, power) * dir.dot(world.rail.forward())
	world.camera.kick(lerpf(0.05, 0.08, power))
	world.shake(lerpf(0.4, 0.6, power))
	world.screen_flash(Palette.BUTTER, lerpf(0.18, 0.3, power))
	world.hitstop(lerpf(Armament.HITSTOP.x, Armament.HITSTOP.y, power))
	world.fx.light_flash(muzzle, 24.0, Palette.BUTTER, 40.0)
	world.fx.muzzle_flash(muzzle, dir, lerpf(Armament.MUZZLE_SIZE.x, Armament.MUZZLE_SIZE.y, power))
	world.fx.muzzle_flash(muzzle + dir * 1.5, dir, 2.6, Palette.WHITE)
	world.fx.fireball(muzzle + dir * 2.0, 0.6, 2.4, 0.22)
	if power >= 0.5:
		world.fx.shockwave(muzzle, 9.0, Palette.WHITE, 0.2)
	# Muzzle-brake jets blast out sideways.
	var side_dir := dir.cross(Vector3.UP).normalized()
	for side in [-1.0, 1.0]:
		world.fx.muzzle_flash(muzzle - dir * 0.3, (side_dir * side + dir * 0.3).normalized(), 1.1, Palette.PEACH)
	for i in 40:
		var spread := (dir + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.35).normalized()
		world.fx.spawn(Fx.Kind.FLAME, muzzle, spread * randf_range(10, 30), randf_range(0.08, 0.2), randf_range(0.6, 1.2), [Palette.WHITE, Palette.BUTTER, Palette.PEACH][i % 3], {"drag": 8.0})
	for i in 22:
		var side := dir.cross(Vector3.UP).normalized() * (1.0 if i % 2 == 0 else -1.0)
		world.fx.spawn(Fx.Kind.GLOW, muzzle, (side * randf_range(3, 7) + dir * randf_range(2, 8) + Vector3.UP), randf_range(0.8, 1.5), 0.6, [Palette.MIST, Palette.CREAM][i % 2], {"end_size": 2.2, "drag": 2.5, "gravity": -0.5, "fade": 0.15})
	# The blast flattens the ground below the muzzle.
	var ground := muzzle
	ground.y = Course.height_at(muzzle)
	if muzzle.y - ground.y < 4.0:
		world.fx.dust(ground, 8, 2.5, Palette.STRAW)
	Sfx.gun("cannon", randf_range(0.95, 1.05))
	Sfx.gun("cannon_boom", randf_range(0.9, 1.0))


## Main-gun impacts. A shell landing on an enemy freezes the frame for a beat and bucks the camera.
## A canister ball landing: counted, with no shell-sized freeze, flash or ring of its own (fifty of
## those at once read as the whole cone exploding).
func _count_pellet(_projectile: Projectile, _point: Vector3, target: Entity) -> void:
	if target and target.team == Team.ENEMY:
		World.current.stats.shot_hits += 1


func _count_hit(projectile: Projectile, point: Vector3, target: Entity) -> void:
	var world := World.current
	var power := projectile.hit.power if projectile.hit else 0.0
	world.shake(lerpf(0.3, 0.55, power) * HIT_WEIGHT, point)
	if target and target.team == Team.ENEMY:
		world.stats.shot_hits += 1
		# The hit lands with its own weight: a freeze, a white flash and a ring on the target.
		world.hitstop(lerpf(0.045, 0.08, power) * HIT_WEIGHT)
		world.fx.light_flash(point, lerpf(16.0, 26.0, power) * HIT_WEIGHT, Palette.WHITE, 22.0)
		world.fx.impact_star(point, lerpf(2.6, 4.5, power) * HIT_WEIGHT, Palette.WHITE)
		world.fx.shockwave(point, lerpf(5.0, 11.0, power) * HIT_WEIGHT, Palette.WHITE, 0.18)
		world.fx.sparks(point, projectile.splash_direction(), 18 + int(power * 14), Palette.WHITE, 18.0)
		world.camera.kick(0.04 * power * HIT_WEIGHT)


## What the laser burns next: the incoming projectile that arrives soonest, or a drone close enough
## to zap, whichever is sooner.
func _ciws_pick_target() -> Object:
	var world := World.current
	var target: Object = null
	var best := INF
	for projectile in world.projectiles:
		if not projectile.interceptable or projectile.team == Team.PLAYER or projectile.is_queued_for_deletion():
			continue
		var offset := global_position - projectile.global_position
		var distance := offset.length()
		if distance > CIWS_RANGE or projectile.velocity.dot(offset) <= 0.0:
			continue
		var eta := distance / maxf(projectile.velocity.length(), 1.0)
		if eta < best:
			best = eta
			target = projectile
	for enemy in world.enemies:
		if not enemy.interceptable:
			continue
		var distance := enemy.hit_center().distance_to(global_position)
		if distance > CIWS_DRONE_RANGE:
			continue
		var eta := distance / 20.0
		if eta < best:
			best = eta
			target = enemy
	return target


## A heat action: fills the pool and restarts the idle wait; filling it vents the tank.
func add_heat(amount: float) -> void:
	_heat_idle = 0.0
	heat = minf(heat + amount, 1.0)
	if heat >= 1.0 and not overheated:
		overheated = true
		ciws_target = null
		World.current.screen_flash(Palette.RED, 0.3)
		Sfx.play("overheat", global_position)


## Heat from an enemy flame or beam: it soaks through armor, but not through a dash.
func scorch(amount: float) -> void:
	if invuln <= 0.0 and amount > 0.0:
		add_heat(amount)


func _update_heat(delta: float) -> void:
	_heat_idle += delta
	var cool := HEAT_COOL_IDLE if _heat_idle >= HEAT_IDLE else HEAT_COOL
	var factor := maxf(modules.meter_refill_factor(), COOL_FLOOR) * (DEEP_REFILL if water_depth > Water.DEEP else 1.0)
	heat = maxf(0.0, heat - cool * factor * delta)
	if overheated and heat <= VENT_REARM:
		overheated = false


func _update_ciws(delta: float) -> void:
	var world := World.current
	_ciws_sound_cooldown = maxf(0.0, _ciws_sound_cooldown - delta)
	if not modules.laser_online() or overheated:
		ciws_target = null
		return
	var origin := model.rws_lens.global_position
	var target := _ciws_pick_target()
	if target == null:
		ciws_target = null
		model.rws.rotation.y = rotate_toward(model.rws.rotation.y, 0.0, 3.0 * delta)
		return
	if target != ciws_target and _ciws_sound_cooldown <= 0.0:
		Sfx.play("zap", origin, -6.0, randf_range(0.9, 1.2))
		_ciws_sound_cooldown = 0.12
	ciws_target = target
	var point: Vector3 = (target as Node3D).global_position
	if target is Entity:
		point = (target as Entity).hit_center()
	var local := model.turret.global_transform.affine_inverse() * point
	model.rws.rotation.y = atan2(-local.x, -local.z)
	var flicker := randf_range(0.7, 1.0)
	world.fx.beam(origin, point, Palette.WHITE, 0.07 * flicker, 0.04, true)
	world.fx.beam(origin, point, Palette.MINT, 0.2 * flicker, 0.04, true)
	world.fx.spawn(Fx.Kind.FLAME, point, Vector3(randf_range(-2, 2), randf_range(0, 3), randf_range(-2, 2)), 0.1, 0.3, Palette.WHITE)
	if target is Projectile:
		if (target as Projectile).laser(CIWS_LASER_DPS * delta):
			add_heat(0.06)
			world.award(10, point, false)
			world.intercepted.emit(point)
	else:
		var zap := Hit.make(Hit.Kind.LASER, CIWS_ENTITY_DPS * delta, point)
		zap.source = self
		(target as Entity).take_hit(zap)
		if (target as Entity).dead:
			world.intercepted.emit(point)
	add_heat(CIWS_HEAT_RATE * delta)


## The tail acts on its own so the driver only drives and shoots. Priorities: swat anything about
## to hit the hull, snatch pickups in reach, stab enemies in reach.
func auto_tail() -> void:
	if tail.destroyed:
		return
	var world := World.current
	var mount := tail.mount.global_position
	if is_instance_valid(tail.held):
		# A carried pickup is delivered at once if a dash interrupted the return.
		if tail.state != Tail.State.RETURN:
			collect(tail.held as Pickup)
			tail.held = null
			tail.set_state(Tail.State.IDLE)
		return
	if not tail.is_ready():
		return
	for entity in world.enemies:
		if _is_imminent(entity):
			swat()
			return
	var best_pickup: Pickup = null
	var best_distance := Tail.REACH
	for pickup in world.pickups:
		var distance := pickup.global_position.distance_to(mount)
		if not pickup.collected and distance < best_distance:
			best_distance = distance
			best_pickup = pickup
	if best_pickup:
		best_pickup.carry()
		_grab_target = best_pickup
		tail.set_state(Tail.State.REACH, best_pickup.global_position, best_pickup, 220.0)
		Sfx.play("whip", mount, 0.0, 1.2)
		return
	var best_enemy: Enemy = null
	best_distance = Tail.REACH
	for entity in world.enemies:
		if entity is Enemy and (entity as Enemy).stabbable and not (entity as Enemy).hidden:
			var distance := entity.hit_center().distance_to(mount) - entity.radius
			if distance < best_distance:
				best_distance = distance
				best_enemy = entity
	if best_enemy:
		_grab_target = best_enemy
		tail.set_state(Tail.State.STAB, best_enemy.hit_center(), best_enemy, 260.0)
		Sfx.play("whip", mount)


## Diving drones and bursting crawlers close to the hull.
func _is_imminent(entity: Entity) -> bool:
	if entity is Enemy and (entity as Enemy).hidden:
		return false
	var distance := entity.hit_center().distance_to(hit_center())
	if entity is FpvDrone:
		return (entity as FpvDrone).state != FpvDrone.State.APPROACH and distance < 9.0
	if entity is DroneBoat:
		return (entity as DroneBoat).state != DroneBoat.State.APPROACH and distance < 9.0
	if entity is Crawler:
		return (entity as Crawler).state != Crawler.State.RUN and distance < 7.0
	return false


## A full-circle lash that bats away drones and crawlers and flattens small props. On its own it only
## staggers; the driver's dash lash (`start_state` false) hurts and heals.
func swat(start_state := true) -> void:
	var world := World.current
	var mount := tail.mount.global_position
	if start_state:
		tail.set_state(Tail.State.SWAT, mount, null, 300.0)
		tail.start_cooldown(1.2)
		get_tree().create_timer(0.3).timeout.connect(func() -> void:
			if tail.state == Tail.State.SWAT:
				tail.set_state(Tail.State.IDLE))
	Sfx.play("whip", mount, 0.0, 0.8)
	for entity in world.enemies.duplicate():
		if entity is Enemy and (entity as Enemy).hidden:
			continue
		if entity.hit_center().distance_to(global_position) < 7.5 + entity.radius:
			if _is_imminent(entity):
				world.style_event("DEFLECT", 80.0)
			var direction: Vector3 = (entity.hit_center() - global_position).normalized()
			if start_state and entity is DroneBoat:
				var hit := Hit.make(Hit.Kind.TAIL, LASH_DAMAGE, entity.hit_center(), direction)
				hit.source = self
				entity.take_hit(hit)
			elif start_state:
				_tail_stagger(entity, 0.6)
				if entity is FpvDrone:
					(entity as FpvDrone).bat(direction)
			else:
				var hit := Hit.make(Hit.Kind.TAIL, LASH_DAMAGE, entity.hit_center(), direction)
				hit.stagger = 0.6
				hit.source = self
				hit.weapon = "dash"
				hit.salvage = true
				entity.take_hit(hit)
			world.fx.sparks(entity.hit_center(), direction, 8, Palette.FUNGUS)
	for prop: Prop in world.props.in_radius(global_position, 7.0):
		if prop.crushable:
			prop.take_hit(Hit.make(Hit.Kind.TAIL, 999.0, prop.global_position))


func _on_tail_arrived() -> void:
	var world := World.current
	match tail.state:
		Tail.State.REACH:
			if not is_instance_valid(_grab_target):
				tail.set_state(Tail.State.IDLE)
			elif _grab_target is Pickup:
				var pickup := _grab_target as Pickup
				tail.held = pickup
				tail.set_state(Tail.State.RETURN, Vector3.ZERO, null, 200.0)
			else:
				tail.set_state(Tail.State.IDLE)
			_grab_target = null
		Tail.State.RETURN:
			if is_instance_valid(tail.held) and tail.held is Pickup:
				collect(tail.held as Pickup)
			tail.held = null
			tail.set_state(Tail.State.IDLE)
			tail.start_cooldown(0.6)
		Tail.State.STAB:
			if is_instance_valid(_grab_target) and _grab_target is Entity:
				var enemy := _grab_target as Entity
				var direction := (enemy.hit_center() - global_position).normalized()
				_tail_stagger(enemy, 1.4)
				if enemy is Enemy:
					(enemy as Enemy).interrupt()
				# The claw kills what is small; anything bigger it only rocks back.
				var stab := Hit.make(Hit.Kind.TAIL, STAB_DAMAGE, tail.claw_position(), direction)
				stab.source = self
				stab.weapon = "tail"
				enemy.take_hit(stab)
				world.fx.sparks(tail.claw_position(), -direction, 14, Palette.FUNGUS, 12.0)
				world.fx.spores(tail.claw_position(), 6, 0.6)
				world.hitstop(0.06)
				world.shake(0.25)
				Sfx.play("stab", tail.claw_position())
			_grab_target = null
			tail.set_state(Tail.State.IDLE)
			tail.start_cooldown()


## The tail on its own never hurts: it only staggers whatever it strikes.
func _tail_stagger(entity: Entity, seconds: float) -> void:
	if entity is Enemy and (entity as Enemy).can_stagger:
		(entity as Enemy).stagger = maxf((entity as Enemy).stagger, seconds)


func _update_pickups() -> void:
	for pickup in World.current.pickups.duplicate():
		if not pickup.collected and pickup != tail.held and pickup.global_position.distance_to(global_position + Vector3.UP) < Pickup.COLLECT_RADIUS:
			collect(pickup)


## Whether a pickup would do anything right now. Rounds and lives are never wasted.
func needs(id: String) -> bool:
	match id:
		"repair":
			return hp < max_hp or TankModules.MAX.keys().any(modules.repairable)
		"era":
			return modules.era != TankModules.ERA
		"tail":
			return tail.destroyed or tail.hp < Tail.MAX_HP
		"rws":
			return not modules.laser_online()
		"coax":
			return coax_tier < Armament.COAX_TIERS.size() - 1
	return true


## What a pickup should turn into so it is never wasted: what the tank needs most, else a special
## round other than the one loaded.
func useful_pickup(id: String) -> String:
	if needs(id):
		return id
	for want in ["repair", "era", "tail", "coax"]: # No RWS for now: the CIWS is kept off the tank.
		if needs(want):
			return want
	var rounds: Array = Armament.OFFERED.filter(func(r: Armament.Round) -> bool: return r != current_round)
	return Armament.ROUND_IDS[rounds.pick_random()]


func collect(pickup: Pickup) -> void:
	if pickup.collected:
		return
	pickup.collected = true
	var world := World.current
	match pickup.id:
		"coax":
			if coax_tier < Armament.COAX_TIERS.size() - 1:
				set_coax_tier(coax_tier + 1)
			else:
				world.award(2000, global_position, false)
		"repair":
			var before := hp
			hp = minf(hp + 10.0, max_hp)
			world.stats.repair_healing += hp - before
			modules.repair_all()
			if not tail.destroyed:
				tail.repair(60.0)
		"era":
			modules.restore_era()
		"tail":
			if tail.destroyed:
				tail.regrow()
			else:
				tail.repair(Tail.MAX_HP)
		"rws":
			mount_rws()
		"life":
			world.stats.lives += 1
		_:
			load_round(Armament.round_from_id(pickup.id))
	world.award(100, pickup.global_position, false)
	world.fx.shockwave(pickup.global_position, 4.0, pickup.color())
	world.fx.sparks(pickup.global_position, Vector3.UP, 16, pickup.color(), 8.0)
	Sfx.play("pickup", pickup.global_position)
	pickup_collected.emit(pickup.id)
	pickup.queue_free()


## Whether a bullet comes down on the roof: it descends at least TOP_ATTACK_ANGLE.
static func is_top_attack(hit: Hit) -> bool:
	return hit.kind == Hit.Kind.BULLET and hit.direction.normalized().y < -sin(TOP_ATTACK_ANGLE)


## Which side of the hull a hit arrives from: "top" for a bullet from above, else "front", "left",
## "right" or "rear".
func facing_of(hit: Hit) -> String:
	if is_top_attack(hit):
		return "top"
	var incoming := -hit.direction
	incoming.y = 0.0
	if incoming.length() < 0.01:
		incoming = hit.position - global_position
		incoming.y = 0.0
	if incoming.length() < 0.01:
		return "front"
	incoming = incoming.normalized()
	var front := (-global_basis.z).dot(incoming)
	if front > 0.5:
		return "front"
	if front < -0.5:
		return "rear"
	return "right" if global_basis.x.dot(incoming) > 0.0 else "left"


func damage_multiplier(hit: Hit) -> float:
	if invuln > 0.0 or _respawn > 0.0:
		return 0.0
	var multiplier := 1.0
	# Frontal armor is thick, the rear and the roof are weak.
	match facing_of(hit):
		"front":
			multiplier *= 0.6
		"rear", "top":
			multiplier *= 1.4
	return multiplier


## Shaped charges are decided by ERA: a block on that facing eats it, otherwise it is fatal.
func take_hit(hit: Hit) -> void:
	if dead or invulnerable or _respawn > 0.0:
		return
	flash() # Every blow shows on the hull, even one the armor or ERA turns.
	scorch(hit.heat)
	if is_small_arms(hit):
		_glance_off(hit)
		return
	if hit.warhead and invuln <= 0.0:
		var world := World.current
		var facing := facing_of(hit)
		if modules.consume_era(facing):
			world.fx.explosion(hit.position, 1.8, [Palette.WHITE, Palette.SKY, Palette.BUTTER])
			world.fx.debris(hit.position, 8, [Fx.Debris.ARMOR], 8.0, 0.3)
			world.shake(0.35)
			world.screen_flash(Palette.SKY, 0.2)
			Sfx.play("blast_small", hit.position, 2.0, 0.8)
			world.style_event("CLOSE_CALL", 40.0)
			invuln = 0.15
			return
		world.stats.damage_taken += hp
		die(hit)
		return
	super(hit)


func glances(hit: Hit) -> bool:
	return is_small_arms(hit)


static func is_small_arms(hit: Hit) -> bool:
	return hit.kind == Hit.Kind.BULLET and hit.caliber < SMALL_ARMS_CALIBER and not (is_top_attack(hit) and hit.caliber >= ROOF_CALIBER)


## Small arms do no damage to the hull: they whine off the armor, unless
## they land on an exposed roof sensor, which takes the hit.
func _glance_off(hit: Hit) -> void:
	var world := World.current
	world.fx.sparks(hit.position, -hit.direction, 5, Palette.WHITE, 12.0) # The round itself tumbles off (Projectile._glance).
	if invuln > 0.0:
		return
	if not tail.destroyed and hit.position.distance_to(tail.claw_position()) <= TAIL_HIT_RADIUS + 0.3:
		# Armor turns small arms; the muscle of the tail does not.
		if tail.damage(hit.damage * TAIL_SMALL_ARMS):
			world.fx.explosion(tail.claw_position(), 1.2, [Palette.WHITE, Palette.FUNGUS, Palette.BLUSH])
		world.fx.sparks(hit.position, -hit.direction, 6, Palette.FUNGUS, 10.0)
		return
	var sensor := struck_sensor(hit)
	if not sensor.is_empty():
		damage_module(sensor, hit.damage)


## The mounted roof sensor ("laser" or "fcs") a hit lands on: the one whose direction from the
## hull's center is within SENSOR_STRIKE_ANGLE of the hit's, nearest first; "" for bare armor.
func struck_sensor(hit: Hit) -> String:
	var toward := hit.position - hit_center()
	if toward.length() < 0.01:
		return ""
	var best := ""
	var best_angle := SENSOR_STRIKE_ANGLE
	for name: String in TankModules.KNOCKED_OFF:
		if modules.state(name) == TankModules.State.DESTROYED:
			continue
		var angle := toward.angle_to(model.sensor_position(name) - hit_center())
		if angle < best_angle:
			best = name
			best_angle = angle
	return best


func on_damaged(hit: Hit, amount: float) -> void:
	var world := World.current
	world.stats.damage_taken += amount
	world.stats.section_damage += amount
	world.stats.lose_style(RunStats.STYLE_HIT_PENALTY * clampf(amount / 15.0, 0.3, 1.5))
	world.shake(clampf(amount / 25.0, 0.1, 0.6))
	world.screen_flash(Palette.CORAL, clampf(amount / 40.0, 0.12, 0.45))
	world.fx.sparks(hit.position, -hit.direction, 6, Palette.CORAL)
	Sfx.play("hurt", global_position, 0.0, randf_range(0.9, 1.1))
	_damage_modules(hit, amount)
	invuln = maxf(invuln, 0.12)


## Heavy hits knock out the modules exposed on the facing they come from.
func _damage_modules(hit: Hit, amount: float) -> void:
	var world := World.current
	var facing := facing_of(hit)
	if facing == "rear" and tail.damage(amount * 1.2):
		world.fx.explosion(tail.mount.global_position, 1.5, [Palette.WHITE, Palette.FUNGUS, Palette.BLUSH])
	# A sensor that is already gone cannot be hit again.
	var exposed: Array = TankModules.EXPOSED[facing].filter(func(name: String) -> bool: return modules.state(name) != TankModules.State.DESTROYED or name not in TankModules.KNOCKED_OFF)
	damage_module(exposed[randi() % exposed.size()], amount * 1.3)


## Hurts a module. A roof sensor destroyed is knocked clean off and
## cartwheels away in flames.
func damage_module(name: String, amount: float) -> bool:
	if not modules.damage(name, amount):
		return false
	var world := World.current
	var out := modules.state(name) == TankModules.State.DESTROYED
	if out and name in TankModules.KNOCKED_OFF:
		var piece := model.detach(model.rws if name == "laser" else model.fcs)
		Wreck.launch(piece, piece.global_position, 0.8, false, (piece.global_position - hit_center()).normalized() * 8.0, false)
		sensor_lost.emit(name)
	world.fx.sparks(hit_center(), Vector3.UP, 14, Palette.BUTTER, 10.0)
	return true


## Losing all armor costs a life instead of removing the tank.
func die(_hit: Hit) -> void:
	_cancel_charge()
	var world := World.current
	world.fx.explosion(global_position + Vector3.UP, 5.0)
	world.fx.debris(global_position + Vector3.UP, 20, [Fx.Debris.ARMOR, Fx.Debris.METAL], 12.0, 0.5)
	world.shake(1.0)
	world.hitstop(0.2)
	world.screen_flash(Palette.WHITE, 0.8)
	Sfx.play("blast", global_position)
	world.stats.lives -= 1
	world.stats.combo = 0
	set_coax_tier(coax_tier - 1)
	_drop_grab()
	tail.set_state(Tail.State.IDLE)
	life_lost.emit()
	hp = 0.0
	if world.stats.lives <= 0:
		dead = true
		model.visible = false
		tail.visible = false
		input_enabled = false
		world.game_over.emit()
		return
	_respawn = RESPAWN_DELAY
	airborne = false


## Whole again: full armor, every module and the tail.
func refit() -> void:
	hp = max_hp
	modules.restore()
	_sync_sensors()
	tail.regrow()


func _finish_respawn() -> void:
	_cancel_charge()
	heat = 0.0
	overheated = false
	refit()
	invuln = RESPAWN_INVULN
	_blink = RESPAWN_INVULN
	course_u = 0.0
	course_offset = 4.0
	local_velocity = Vector2.ZERO
	_ramp = -1.0
	model.visible = true
	tail.visible = true
	World.current.fx.shockwave(global_position, 6.0, Palette.MINT)
