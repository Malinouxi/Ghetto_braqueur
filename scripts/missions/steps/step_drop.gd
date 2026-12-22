class_name StepDrop
extends MissionStep
## « Livraison par les airs » (Acte 4, 2/6) : aux commandes de l'avion
## `vehicle`, larguer un colis sur chaque cible, dans l'ordre qu'on veut.
## Bouton « Larguer » (HUD) ; un viseur au sol montre où la caisse tomberait
## maintenant, il vire au vert sur une cible. Dans le mille : prime. Plus de
## caisses et des cibles sans rien : raté.

## Entre deux colis (s) ; et assez haut pour larguer (m).
const COOLDOWN := 0.8
const MIN_GAP := 6.0
## Viseur recalculé toutes les (s).
const AIM_EVERY := 0.08
## Un colis peut tomber plus bas que la cible de ça (m) : pas au pied du toit.
const BELOW := 4.0
const AIM_COLOR := Color(1.0, 0.22, 0.0)
const GOOD_COLOR := Color(0.0, 0.8, 0.1)

@export var vehicle: StringName = &"avion"
## Cibles (x, hauteur, z) ; hauteur < 0 : posée au sol ou sur la mer.
@export var targets := PackedVector3Array()
@export var names := PackedStringArray()
## Un bateau attend sur cette cible (−1 : aucun).
@export var boat_target := -1
@export var boat_model: VehicleData
@export var crates := 9
@export var radius := 24.0
@export var bullseye := 9.0
@export var bullseye_bonus := 200
@export var empty_text := "Plus un seul colis à bord, et des clients qui attendent."
## Réplique au premier colis livré, puis au premier raté.
@export var hit_lines := PackedStringArray()
@export var miss_lines := PackedStringArray()

static var _rings := {}


func _key(run: MissionRun, what: String) -> String:
	return "largage_%s_%s" % [what, run.step]


func done(run: MissionRun) -> Dictionary:
	return run.vars.get(_key(run, "livres"), {})


func left(run: MissionRun) -> int:
	return int(run.vars.get(_key(run, "caisses"), crates))


func falling(run: MissionRun) -> Array:
	return run.vars.get(_key(run, "chute"), [])


func aim(run: MissionRun) -> Vector3:
	return run.vars.get(_key(run, "vise"), Vector3.INF)


func spot(run: MissionRun, i: int) -> Vector3:
	var p := targets[i]
	if p.y < 0.0:
		var world := run.world()
		p.y = world.map.ground_at(p.x, p.z) if world and world.map else 0.0
		p.y = maxf(p.y, Sea.height_at(p.x, p.z) if Sea.active() else 0.0)
	return p


func begin(run: MissionRun) -> void:
	run.vars[_key(run, "livres")] = {}
	run.vars[_key(run, "caisses")] = crates
	run.vars[_key(run, "chute")] = []
	run.vars[_key(run, "vise")] = Vector3.INF
	run.vars[_key(run, "attente")] = 0.0
	run.vars[_key(run, "prime")] = 0
	run.vars[_key(run, "rappel")] = 0.0
	if boat_target >= 0 and boat_model and run.vehicle(&"chalutier") == null:
		run.spawn_vehicle(&"chalutier", boat_model, Color(0, 0, 0, 0), Transform3D(Basis(Vector3.UP, 0.8), spot(run, boat_target)))
	var ring := MeshInstance3D.new()
	ring.name = "Viseur"
	ring.mesh = ring_mesh(AIM_COLOR)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.visible = false
	run.missions.add_child(ring)
	ring.set_instance_shader_parameter(&"lights_on", 0.2)
	run.add_prop(ring)
	run.vars[_key(run, "viseur")] = ring


## Anneau et croix à plat, lumineux (deux couleurs, partagés).
static func ring_mesh(color: Color) -> ArrayMesh:
	if _rings.has(color):
		return _rings[color]
	var kit := MeshKit.new()
	for k in 24:
		var a := TAU * k / 24.0
		kit.add_box(Vector3(1.4, 0.25, 0.7), Transform3D(Basis(Vector3.UP, a), Vector3(sin(a), 0.0, cos(a)) * 5.5), color)
	for k in 4:
		var a := TAU * k / 4.0
		kit.add_box(Vector3(0.6, 0.25, 3.0), Transform3D(Basis(Vector3.UP, a), Vector3(sin(a), 0.0, cos(a)) * 3.0), color)
	_rings[color] = kit.commit(MeshKit.vertex_color_material(0.5, true))
	return _rings[color]


static func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## La cible pas encore servie où tombe `at` (−1 : aucune).
func target_at(run: MissionRun, at: Vector3) -> int:
	var served := done(run)
	for i in targets.size():
		var p := spot(run, i)
		if not served.has(i) and flat(p, at) <= radius and at.y > p.y - BELOW:
			return i
	return -1


func nearest(run: MissionRun) -> int:
	var served := done(run)
	var her := run.actor_position()
	var best := -1
	for i in targets.size():
		if not served.has(i) and (best < 0 or flat(targets[i], her) < flat(targets[best], her)):
			best = i
	return best


func target(run: MissionRun) -> Vector3:
	if not run.in_vehicle(vehicle):
		var v := run.vehicle(vehicle)
		return v.global_position + Vector3.UP * 3.2 if v else Vector3.INF
	var i := nearest(run)
	return spot(run, i) if i >= 0 else Vector3.INF


func target_radius(run: MissionRun) -> float:
	return radius if run.in_vehicle(vehicle) else 0.0


func flies_there(run: MissionRun) -> bool:
	return run.in_vehicle(vehicle)


func objective(run: MissionRun) -> String:
	if not run.in_vehicle(vehicle):
		return "Remonte dans ton %s !" % run.vehicle_name(vehicle)
	var i := nearest(run)
	return "%s : %s (%d/%d) · %d colis à bord" % [text, names[i] if i >= 0 and i < names.size() else "le dernier colis tombe...",
			done(run).size(), targets.size(), left(run)]


func action_text(run: MissionRun) -> String:
	if not run.in_vehicle(vehicle) or left(run) <= 0 or nearest(run) < 0:
		return ""
	return "LARGUER (%d)" % left(run)


func can_drop(run: MissionRun) -> bool:
	var plane := run.vehicle(vehicle) as Aircraft
	return run.in_vehicle(vehicle) and left(run) > 0 and float(run.vars.get(_key(run, "attente"), 0.0)) <= 0.0 \
			and plane != null and not plane.landed and plane.ground_gap > MIN_GAP


func act(run: MissionRun) -> void:
	if not can_drop(run):
		return
	var plane := run.vehicle(vehicle)
	var world := run.world()
	var own: Array[RID] = [plane.get_rid()]
	var crate := Airdrop.create(plane.global_position + Vector3.DOWN * 1.2, plane.linear_velocity, world.map if world else null, own)
	run.missions.add_child(crate)
	run.add_prop(crate)
	falling(run).append(crate)
	run.vars[_key(run, "caisses")] = left(run) - 1
	run.vars[_key(run, "attente")] = COOLDOWN
	SoundKit.ui(&"portiere_ouvre", -6.0)


func tick(run: MissionRun, delta: float) -> Result:
	if run.vehicle_lost(vehicle):
		finish_aim(run)
		return Result.FAILED
	run.vars[_key(run, "attente")] = float(run.vars[_key(run, "attente")]) - delta
	_update_aim(run, delta)
	for crate: Variant in falling(run).duplicate():
		if not is_instance_valid(crate):
			falling(run).erase(crate)
		elif (crate as Airdrop).landed:
			falling(run).erase(crate)
			_judge(run, (crate as Airdrop).global_position)
	if done(run).size() >= targets.size():
		return Result.DONE
	if left(run) <= 0 and falling(run).is_empty():
		run.fail_reason = empty_text
		return Result.FAILED
	return Result.RUNNING


func _judge(run: MissionRun, at: Vector3) -> void:
	var i := target_at(run, at)
	if i < 0:
		var near := nearest(run)
		EventBus.toast_requested.emit("À côté, de %d m. Il reste %d colis." % [roundi(flat(targets[near], at)), left(run)] if near >= 0 else "À côté.")
		SoundKit.ui(&"crac", -8.0)
		_say_once(run, "rate", miss_lines)
		return
	done(run)[i] = true
	var d := flat(targets[i], at)
	if d <= bullseye:
		# Versé à la fin : pas de prime à répétition en ratant exprès.
		run.vars[_key(run, "prime")] = int(run.vars.get(_key(run, "prime"), 0)) + bullseye_bonus
		EventBus.toast_requested.emit("DANS LE MILLE ! %s : +%d $" % [names[i], bullseye_bonus])
		SoundKit.ui(&"caisse", -4.0)
	else:
		EventBus.toast_requested.emit("Livré : %s (à %d m)" % [names[i], roundi(d)])
		SoundKit.ui(&"cascade", -4.0)
	_say_once(run, "livre", hit_lines)


func _say_once(run: MissionRun, what: String, said: PackedStringArray) -> void:
	if said.is_empty() or run.vars.has(_key(run, "dit_" + what)):
		return
	run.vars[_key(run, "dit_" + what)] = true
	run.missions.say(said)


func _update_aim(run: MissionRun, delta: float) -> void:
	var held: Variant = run.vars.get(_key(run, "viseur"))
	if held == null or not is_instance_valid(held):
		return
	var ring := held as MeshInstance3D
	if not can_drop(run) and float(run.vars[_key(run, "attente")]) <= 0.0:
		ring.visible = false
		run.vars[_key(run, "vise")] = Vector3.INF
		return
	var wait := float(run.vars[_key(run, "rappel")]) - delta
	run.vars[_key(run, "rappel")] = wait
	if wait > 0.0:
		return
	run.vars[_key(run, "rappel")] = AIM_EVERY
	var plane := run.vehicle(vehicle)
	var world := run.world()
	var own: Array[RID] = [plane.get_rid()]
	var at := Airdrop.predict(plane.get_world_3d().direct_space_state, plane.global_position + Vector3.DOWN * 1.2,
			plane.linear_velocity, world.map if world else null, own)
	run.vars[_key(run, "vise")] = at
	ring.visible = at != Vector3.INF
	if ring.visible:
		ring.global_position = at + Vector3.UP * 0.5
		# Aussi gros à l'écran de haut que de près.
		ring.scale = Vector3.ONE * clampf((plane.global_position.y - at.y) / 50.0, 1.0, 2.5)
		ring.mesh = ring_mesh(GOOD_COLOR if target_at(run, at) >= 0 else AIM_COLOR)


func finish(run: MissionRun) -> void:
	GameState.add_money(int(run.vars.get(_key(run, "prime"), 0)))
	finish_aim(run)


func finish_aim(run: MissionRun) -> void:
	var ring: Variant = run.vars.get(_key(run, "viseur"))
	if ring != null and is_instance_valid(ring):
		(ring as Node).queue_free()


## Captures : l'avion en vol, à 350 m de la première cible, droit dessus.
func stage(run: MissionRun) -> void:
	var p := run.player()
	var to := spot(run, 0)
	var from := to + Vector3(-60.0, 0.0, -330.0)
	from.y = to.y + 70.0
	var ahead := Vector3(to.x - from.x, 0.0, to.z - from.z).normalized()
	var v := run.vehicle(vehicle)
	var xform := Transform3D(Basis.looking_at(ahead, Vector3.UP), from)
	if v == null:
		v = run.spawn_vehicle(vehicle, VehicleCatalog.aircraft("pelicano"), Color(0, 0, 0, 0), xform)
	v.global_transform = xform
	(v as Airplane).throttle = Airplane.CRUISE_POWER
	v.linear_velocity = ahead * v.data.top_speed_kmh / 3.6 * 0.7
	v.forget_impacts()
	p.enter_vehicle(v)
	p.camera_rig.yaw = atan2(-ahead.x, -ahead.z)
	p.camera_rig.snap()
