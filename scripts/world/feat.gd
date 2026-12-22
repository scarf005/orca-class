class_name Feat
extends RefCounted
## Counts what one stunt with the scenery kills (a ball let roll, a row pushed over, a flood let loose, a landing) and
## calls it out in huge letters once it has taken enough at a stroke.

const GOAL := 3 ## Kills before a stunt earns its call-out...
const AGAIN := 4 ## ...and how many more earn it again.
const SCORE := 2500
const STYLE := 140.0
const BURST_DAMAGE := 600.0
const HUGE := 5.0 ## What a barge full of mines or a falling tower block hits harder than one mine or a pylon: mechs do not get up again.
## Hit.weapon -> [trick per kill, its style, trick and call-out for the whole stunt].
const KINDS := {
	"roller": ["BOWLED", 80.0, "STRIKE"],
	"domino": ["FLATTENED", 80.0, "DOMINO"],
	"washout": ["WASHED", 70.0, "WASHOUT"],
	"stomp": ["STOMP", 110.0, "BIG_STOMP"],
	"sink": ["SWALLOWED", 70.0, "GULP"],
	"chain": ["BLOWN", 75.0, "CHAIN"],
	"train": ["WRECKED", 90.0, "DERAIL"],
	"swing": ["CLAPPED", 100.0, "CLAP"],
	"wildfire": ["ROASTED", 70.0, "WILDFIRE"],
}

var weapon := ""
var count := 0
var _due := GOAL


static func of(kind: String) -> Feat:
	var feat := Feat.new()
	feat.weapon = kind
	return feat


## The hit this stunt lands on something in its way: always the player's doing.
func hit(damage: float, at: Vector3, direction: Vector3) -> Hit:
	var result := Hit.make(Hit.Kind.FIRE if weapon == "wildfire" else Hit.Kind.THROWN, damage, at, direction)
	result.source = World.current.player
	result.weapon = weapon
	result.stagger = 1.5
	result.feat = self
	return result


func strike(enemy: Entity, damage: float, direction: Vector3) -> void:
	if not enemy.dead:
		enemy.take_hit(hit(damage, enemy.hit_center(), direction))


## Counts one that has died of this stunt, by its own hit or a neighbour's death blast (see Hit.feat).
func tally(enemy: Entity) -> void:
	count += 1
	var world := World.current
	Sfx.ui("combo", 2.0, 0.9 + minf(count, 10) * 0.1)
	if count < _due:
		return
	_due += AGAIN
	world.called_out.emit("SHOUT_" + String(KINDS[weapon][2]))
	world.award(SCORE, enemy.hit_center(), false)
	world.style_event(KINDS[weapon][2], STYLE)
	world.shake(0.4, enemy.hit_center())


## Something the stunt set off goes up at `center`: everything hostile within `radius` is struck and the scenery there
## breaks, except what belongs to a stunt of its own.
func burst(center: Vector3, radius: float) -> void:
	var world := World.current
	var damage := BURST_DAMAGE * (HUGE if radius > 15.0 else 1.0)
	world.fx.explosion(center, radius * 0.8, [Palette.WHITE, Palette.AMBER, Palette.HOT, Palette.INK], Vector3.ZERO, radius * World.SHOCKWAVE_SCALE)
	world.shake(clampf(radius * 0.05, 0.15, 1.0), center)
	Sfx.play("blast_small" if radius < 8.0 else "blast", center, 2.0, randf_range(0.8, 1.1))
	var victims := world.enemies.filter(func(enemy: Entity) -> bool: return not enemy.dead and enemy.hit_center().distance_to(center) - enemy.radius <= radius)
	for enemy: Entity in victims:
		strike(enemy, damage, ((enemy.hit_center() - center).normalized() + Vector3.UP * 0.6).normalized())
	for prop: Prop in world.props.in_radius(center, radius):
		if not prop.dead and prop.feat == null:
			prop.take_hit(hit(BURST_DAMAGE, prop.global_position, (prop.global_position - center).normalized()))
	Wreck.blast_push(center, radius, 80.0)
