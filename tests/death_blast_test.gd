extends TestCase
## How far a dying enemy's blast reaches is a combat number: a model's antennae, stalks and pennants must not stretch it.

const REACH := { ## Metres: what chain reactions were balanced on.
	"crawler": 1.0, "fpv": 0.75, "drone_boat": 1.5, "sea_mine": 0.9,
	"spitter": 2.2, "ugv": 1.95, "walker": 2.3, "burner": 2.75, "quad": 3.5, "uav": 3.3, "helicopter": 7.95, "rooftop_battery": 1.75, "colossus": 12.8,
}
const LEEWAY := 0.12 ## Share by which a large hull's own length may differ.


func test_remodelled_enemies_keep_the_reach_of_their_death_blast() -> void:
	var world := stage("", false, 2)
	world.director.events.clear()
	for kind: String in REACH:
		var enemy: Enemy = load(Director.ENEMY_SCRIPTS.get(kind, "res://scripts/enemies/%s.gd" % kind)).new()
		enemy.position = Course.ground_at(360.0, 0.0)
		world.add_enemy(enemy)
		check_near(enemy.death_radius, REACH[kind], REACH[kind] * LEEWAY, "%s" % kind)
		enemy.despawn()
