class_name Feat
extends RefCounted
## Counts what one stunt with the scenery kills (a ball let roll, a row pushed over, a flood let loose, a landing) and
## calls it out in huge letters once it has taken enough at a stroke.

const GOAL := 3 ## Kills before a stunt earns its call-out...
const AGAIN := 4 ## ...and how many more earn it again.
const SCORE := 2500
const STYLE := 140.0
## Hit.weapon -> [trick per kill, its style, trick and call-out for the whole stunt].
const KINDS := {
	"roller": ["BOWLED", 80.0, "STRIKE"],
	"domino": ["FLATTENED", 80.0, "DOMINO"],
	"washout": ["WASHED", 70.0, "WASHOUT"],
	"stomp": ["STOMP", 110.0, "BIG_STOMP"],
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
	var result := Hit.make(Hit.Kind.THROWN, damage, at, direction)
	result.source = World.current.player
	result.weapon = weapon
	result.stagger = 1.5
	return result


## Lands the hit on `enemy` and counts it if that was the end of it.
func strike(enemy: Entity, damage: float, direction: Vector3) -> void:
	enemy.take_hit(hit(damage, enemy.hit_center(), direction))
	if not enemy.dead:
		return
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
