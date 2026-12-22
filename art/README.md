# Actor models

Edit `actors/<actor>.blend`, then run:

```sh
export BLENDER=/path/to/blender
just export-actors # or: just export-actors tank gunship
just import
just test actor_
just test-actor-export
```

Blender is needed only for editing/exporting. `actors/.gdignore` excludes the sources
from Godot's importer and release builds. Commit both the edited `.blend` and its
`assets/actors/*.glb` export. The exporter never saves over a source file.

## Editing contract

- Hidden objects marked `orca_part` are runtime parts. Keep their names and material
  slots. `Assembly` collections show linked copies at the production bind poses;
  editing a linked copy's mesh edits the runtime part too. Toggle collections for
  weapon variants. Unused weapons, attack props and deformation templates remain
  available among the hidden parts.
- Edit mesh-local geometry in Edit Mode, including the `Color` vertex attribute.
  Object transforms are only the authoring layout; gameplay owns pivots, hit areas,
  muzzle offsets and attachment transforms. Do not use object scaling to resize a part.
- Materials name shader roles: `lit`, `glow`, `flesh`, `flesh_glow`, `vivid_lit`,
  `vivid_glow`. Godot maps these to the existing LowPoly materials. Per-instance
  eye flashes, rotor blur overrides and actor layers remain code-owned.
- Apply modifiers before export. Keep flat shading unless intentionally changing it.
  Import settings disable position compression, LODs, light baking and generated
  tangents. Normals pass through the native Blender/glTF/Godot normal encodings.
- Shared parts (tracks, wheels, rotor blades) have one mesh datablock; runtime
  instances reuse the same imported Mesh. Alternate weapons have separate objects
  in the same file. Gameplay poses the tank's tail.

## Coverage

| Source | Representations |
| --- | --- |
| tank | Hull, tracks, turret, barrel, RWS, FCS; 8/15/20 mm coax; five tail segments and knuckles, palm, left/right flukes |
| crawler | Stage 1 zombie ant after Camponotus and the honeypot ants, with an Ophiocordyceps stalk: head and thorax, balloon gaster swelling from the petiole, front/mid/rear legs per side |
| spitter | Earthstar (Geastrum) mortar: arched rays, collared neck, warted sac with its spout |
| ugv | Gun/ATGM and supply hulls, turret, both barrels, eye |
| walker | Gun/missile variants share body, eye, arm, pod/lid, thighs/shins/feet/wheels |
| quad_mech | Black-widow gun platform: flak/mortar, body/turret, left/right thighs/shins, wheel |
| fpv_drone | X-frame body, slung warhead, rotor and camera light |
| uav | Bomb/strafe body and propeller; strafe gun |
| helicopter | Body, main/tail rotors, chin gun, rocket pods |
| tiltrotor | Body, ramp, nacelles, blades, door gun; all squad choices share geometry |
| colossus | Stage 1 mid-boss after the fly agaric: body with cap, mouth and arms; eyes and crown bud with hoof-fungus lids; core in the throat; eight tongue links and a barbed tip; spike/geyser/strip/puff attack parts; all phases |
| gunship | Body, masts/blades/discs, gatling balls/mounts/barrels, chin mount and canisters, flank/nose armor, racks, cannon, bay, three fungus templates; all phases |
| flare | Decoy body: an enemy-team Entity that intercepts shells, not just a particle |
| wing | Stage 3 boss airframe, five belly turrets sharing one hatch, dorsal launch cells, left/right engines |
| husk | Stage 1 rhinoceros/Hercules beetle: shell, horns, legs |
| sporefly | Stage 1 botfly with a puffball abdomen: body, spun wing, eyes |
| torpedo_boat | Stage 2 motor torpedo boat: hull with bridge and bow tubes, mast lamp |
| mortar | 120 mm tube with bipod, muzzle charge, dune sandbag pit and flood barge bases |
| glinter | Stage 3 heliostat sniper: post base, faceted mirror dish with emitter |
| burrower | Stage 3 tunnelling worm: segmented body with spoked cutterhead, left/right mandibles |
| skimmer | Stage 3 hovercraft sled: skirt, canopy, ducted fans, ram bar |
| crocodile | Stage 4 flame tank: tracked hull, turret on its ring, towed fuel trailer on the hitch, bow nozzle tip |
| burner | Stage 4 flame walker add-ons on the walker chassis: arm projector, fuel backpack, and the napalm drone's canisters |
| fortress | Stage 4 boss: hull with dozer blade and casemate, track units with road wheels, turret ring, twin-gun barrel, hull-fixed flame sponsons with aiming guns, rear fuel tanks |
| hovercraft | Stage 2 mid-boss, a Zubr-class air-cushion craft: hull with skirt, side blocks, wheelhouse and radome tower; propeller duct and rotor (three each), left/right armour plates, gun mounts, roof gun, rocket rack, laser emitters |
| borer | Stage 3 pit mid-boss, a tunnel-boring machine grown into a giant centipede: shield head with capsule, forcipules and antennae; spoked cutterhead; machine-ring segment, tergite plate, left/right legs, spore pod, fungus growth, caudal legs |
| hi_mo | Stage 2 bay boss, a wheeled quadruped after the Project Landsword crawler and the HAL-X10: shark-mouthed hull with sensor dome and hip housings; left/right armour plates, chin gun, rail cannon turret, missile block; thigh and shin per corner (fl, fr, rl, rr), wheel |
| drone_boat | Stage 2 explosive skiff after the MAGURA V5: body, bow fuse lamp |
| rooftop_battery | Stage 2 roof launcher after the Pantsir: braced base with turntable, launcher with tube packs, sensor head and radar |

Only Gunship fungus needs per-spawn mesh deformation. `ActorDeform`
uses the authored unit surfaces and the original random displacement, radii and
placement; it does not regenerate primitive topology. Tail stretching, aiming,
rotors, blinking, swelling, phase visibility and destruction still transform nodes
or per-instance materials. Detached wrecks retain the same imported resources.
Particle debris, smoke, trails, projectiles, pickups and scenery are outside this
migration; their lifecycle limits are unchanged.

`tests/fixtures/actor_geometry.json` records oriented-triangle fingerprints from
production builders at `c451f98`, including seeded random bodies. Actors authored directly
in Blender (husk onward) have no code baseline, so their entries record the reviewed exports.
Update the relevant fingerprint only after reviewing an intentional art change; do not
refresh it to hide an export regression. `tools/actor_inventory.gd` enumerates runtime variants.
