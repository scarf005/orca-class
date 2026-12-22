extends RefCounted
## Production representations and their mesh parts, in depth-first node order.
## Repeated names are shared parts; random_* entries are runtime-deformed bodies.

const VARIANTS := {
	"crawler": [""], "spitter": [""], "ugv": ["gun", "atgm", "supply"],
	"walker": ["gun", "missile"], "quad_mech": ["flak", "mortar"],
	"fpv_drone": [""], "uav": ["bomb", "strafe"], "helicopter": [""],
	"tiltrotor": ["", "drones", "crawlers"], "colossus": [""], "gunship": [""], "flare": [""], "wing": [""],
	"husk": [""], "sporefly": [""], "torpedo_boat": [""], "mortar": ["", "naval"], "glinter": [""], "burrower": [""], "skimmer": [""], "crocodile": [""], "fortress": [""], "hovercraft": [""], "borer": [""], "hi_mo": [""], "drone_boat": [""], "rooftop_battery": [""],
}


static func create(actor: String, variant: String) -> Entity:
	var entity: Entity = load("res://scripts/enemies/%s.gd" % actor).new()
	if actor in ["ugv", "walker", "quad_mech"]:
		entity.set("weapon", variant)
	elif actor == "uav":
		entity.set("attack", variant)
	elif actor == "tiltrotor":
		entity.set("squad", variant)
	elif actor == "mortar":
		entity.set("naval", variant == "naval")
	return entity


static func names(actor: String, variant: String) -> Array:
	match actor:
		"crawler": return ["body", "gaster", "leg_front_left", "leg_front_right", "leg_mid_left", "leg_mid_right", "leg_rear_left", "leg_rear_right"]
		"spitter": return ["base", "stalk", "sac"]
		"ugv":
			return ["body_supply", "eye"] if variant == "supply" else ["body", "turret", "barrel_" + variant, "eye"]
		"walker":
			return ["body", "eye", "arm", "pod", "lid", "thigh", "shin", "foot", "wheels", "thigh", "shin", "foot", "wheels"]
		"quad_mech":
			return ["body", "turret", variant, "thigh_left", "shin_left", "wheel", "thigh_right", "shin_right", "wheel", "thigh_left", "shin_left", "wheel", "thigh_right", "shin_right", "wheel"]
		"fpv_drone": return ["body", "warhead", "rotor", "rotor", "rotor", "rotor", "light"]
		"uav": return ["body", "prop", "gun"] if variant == "strafe" else ["body", "prop"]
		"helicopter": return ["body", "rotor", "tail_rotor", "chin", "pod", "pod"]
		"tiltrotor": return ["body", "ramp", "nacelle", "blades", "nacelle", "blades", "gun"]
		"colossus":
			var result := ["body", "node_left", "cap_left", "node_right", "cap_right", "node_top", "cap_top", "core"]
			for i in 9:
				result.append("tendril_%d" % i)
			return result
		"gunship":
			return ["body", "mast", "blades", "disc", "mast", "blades", "disc", "chin_mount", "chin", "panel_left", "panel_right", "nose", "pod", "gatling_ball", "gatling_mount", "gatling_barrels", "pod", "gatling_ball", "gatling_mount", "gatling_barrels", "nose_gun", "bay", "random_fungus_0", "random_fungus_1", "random_fungus_2", "random_fungus_3", "random_fungus_4", "random_fungus_5"]
		"flare": return ["body"]
		"drone_boat": return ["body", "light"]
		"rooftop_battery": return ["base", "launcher"]
		"husk", "skimmer": return ["body"]
		"sporefly": return ["body", "wing", "wing", "wing", "wing", "light"]
		"torpedo_boat": return ["hull", "lamp"]
		"mortar": return ["base_barge" if variant == "naval" else "base_dune", "tube", "bulb"]
		"glinter": return ["base", "dish"]
		"burrower": return ["body", "jaw_left", "jaw_right"]
		"wing":
			var result := ["hull"]
			for name: String in Wing.TURRETS:
				result.append_array([name, "hatch", "hatch"])
			return result + ["spine", "engine_l", "engine_r"]
		"crocodile": return ["hull", "turret", "trailer", "nozzle"]
		"fortress":
			var result := ["hull"]
			for tag in ["_l", "_r"]:
				result.append("track" + tag)
				for _wheel in Fortress.WHEEL_Z.size():
					result.append("wheel")
				result.append_array(["flame_base", "flame_gun", "fuel"])
			return result + ["turret", "barrel"]
		"hovercraft":
			var result := ["hull"]
			for _fan in Hovercraft.FANS:
				result.append_array(["duct", "rotor"])
			return result + ["plate_l", "gun", "plate_r", "gun", "emitter", "emitter", "bow", "rack"]
		"borer":
			var result := ["head", "cutter"]
			for i in Borer.SEGMENTS:
				result.append_array(["segment", "plate"] + (["growth"] if i % 3 == 1 else []) + ["leg_l", "leg_r"])
				if i == Borer.SEGMENTS - 1:
					result.append("tail")
				if i in Borer.POD_AT:
					result.append("pod")
			return result
		"hi_mo":
			var result := ["hull", "plate_l", "gun", "plate_r", "gun", "rail", "rack"]
			for tag in ["fl", "fr", "rl", "rr"]:
				result.append_array(["thigh_" + tag, "shin_" + tag, "wheel"])
			return result
	return []


static func meshes(root: Node) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	if root.is_queued_for_deletion():
		return result
	if root is MeshInstance3D and (root as MeshInstance3D).mesh != null:
		result.append(root) # Effects that only get geometry later (a tiltrotor's sweep line) are not model parts.
	for child in root.get_children():
		result.append_array(meshes(child))
	return result
