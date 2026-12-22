class_name Hit
extends RefCounted
## One instance of damage. Receivers scale `damage` by their own armor and weaknesses.

enum Kind { BULLET, SHELL, BLAST, FIRE, RAM, TAIL, LASER, SPORE, THROWN, FRAGMENT }

var damage := 0.0
var kind := Kind.BULLET
var caliber := 0 ## Millimeters; small calibers are stopped by armor.
var position := Vector3.ZERO
var direction := Vector3.FORWARD
var speed := 0.0 ## How fast the round was flying, when a projectile delivered it.
var source: Node3D
var weapon := "" ## Delivery source retained by splash and burning (cannon, dash, collateral).
var salvage := false ## Driver-controlled melee yields nanites, never its collateral damage.
var pierce := false ## Ignores armor (HEAT, APFSDS).
var incendiary := false
var stagger := 0.0 ## Seconds of stagger inflicted on enemies that can be staggered.
var warhead := false ## Shaped charge (FPV, ATGM): stopped by ERA, lethal where there is none.
var power := 0.0 ## Main-gun charge (0..1) the round was fired with.
var feat: Feat ## The stunt with the scenery that dealt it, if any: whoever dies of it, or of the death blast of one who did, counts for that.
var heat := 0.0 ## Heat the tank takes from this hit, even when armor turns it; flame and beam hits default to their damage.

const HEAT_PER_DAMAGE := 0.01


static func make(kind_value: Kind, damage_value: float, position_value: Vector3, direction_value := Vector3.FORWARD) -> Hit:
	var hit := Hit.new()
	hit.kind = kind_value
	hit.damage = damage_value
	hit.position = position_value
	hit.direction = direction_value
	if kind_value in [Kind.FIRE, Kind.LASER]:
		hit.heat = damage_value * HEAT_PER_DAMAGE
	return hit


## True when the tank caused this, directly or through something it set off.
func by_player() -> bool:
	if kind in [Kind.RAM, Kind.TAIL, Kind.THROWN, Kind.FIRE]:
		return true
	return is_instance_valid(source) and (source is Tank or source is Prop)


## True for blasts from wrecks the tank set off.
func is_collateral() -> bool:
	return is_instance_valid(source) and source is Prop


func copy() -> Hit:
	var hit := Hit.new()
	hit.damage = damage
	hit.kind = kind
	hit.caliber = caliber
	hit.position = position
	hit.direction = direction
	hit.speed = speed
	hit.source = source if is_instance_valid(source) else null
	hit.weapon = weapon
	hit.salvage = salvage
	hit.pierce = pierce
	hit.incendiary = incendiary
	hit.stagger = stagger
	hit.warhead = warhead
	hit.power = power
	hit.heat = heat
	hit.feat = feat
	return hit
