class_name TrainCar
extends Enemy
## One car of the metro (see Train, which moves it): an engine, a passenger car or a flatcar with guns on it.

const BOX := Vector3(3.2, 3.8, 12.4)
const FLAT_BOX := Vector3(3.2, 1.7, 12.4)

var kind := "engine"
var train: Train
var riders: Array[Enemy] = []


func _init() -> void:
	super()
	max_hp = 60.0
	hp = max_hp
	armor = 10.0
	radius = 2.4
	center_height = 1.9
	score = 500
	debris = [Fx.Debris.METAL, Fx.Debris.GLASS, Fx.Debris.PAINT]


func build() -> void:
	if kind in ["guns", "battery"]:
		center_height = 0.8
	var mesh := MeshInstance3D.new()
	mesh.mesh = CityKit.decor("metro_" + ("flat" if kind in ["guns", "battery"] else kind))
	model.add_child(mesh)


func hit_test(from: Vector3, to: Vector3, extra_radius := 0.0) -> float:
	return Prop.box_hit(global_transform, FLAT_BOX if kind in ["guns", "battery"] else BOX, from, to, extra_radius)


func on_death(hit: Hit) -> void:
	var world := World.current
	var center := hit_center()
	world.fx.explosion(center, 5.0)
	world.fx.shatter(visual_bounds(), debris, kill_push(hit), 0.3)
	world.shake(0.4, center)
	Sfx.play("blast", center, 0.0, randf_range(0.8, 1.0))
	_jump_the_track(hit != null and hit.by_player())
	world.award(score, center, true)
	world.kill_style(hit, self)
	train.derail(self)


## Off the broken end of the viaduct under its own steam, guns and all: nobody's kill.
func run_off() -> void:
	dead = true
	Sfx.play("rubble", global_position, 2.0, 0.8)
	_jump_the_track(false)
	for rider: Variant in riders:
		if is_instance_valid(rider) and not rider.dead:
			Wreck.launch(rider.model, rider.global_position, 1.0, false, -global_basis.z * train.speed * 0.8, false)
			rider.model = null
			rider.despawn()
	World.current.unregister(self)
	queue_free()


## The whole car goes on the way it was travelling, tumbling, and comes down in the water beside the viaduct.
func _jump_the_track(by_player: bool) -> void:
	var wreck := Wreck.launch(model, hit_center(), 3.0, by_player)
	var ahead := -global_basis.z
	wreck.velocity = ahead * train.speed * randf_range(0.75, 0.95) + global_basis.x * randf_range(-3.0, 9.0) + Vector3.UP * (randf_range(5.0, 11.0) if by_player else 2.0)
	wreck.spin = Vector3(randf_range(-2.6, -1.0), randf_range(-1.6, 1.6), randf_range(-2.4, 2.4))
	model = null
