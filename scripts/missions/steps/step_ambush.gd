class_name StepAmbush
extends MissionStep
## L'accident de golf (Acte 4, 3/6) : au lieu `place`, un hélicoptère de
## tueurs (HitHeli) et `carts` voiturettes (HitCart) lui tombent dessus. Fini
## quand elle a mis `escape` m entre elle et le green, par où elle veut, ou
## quand l'hélicoptère est abattu (`prize`). Une voiture l'attend près du
## club-house (`escape_model`). Le Caddie, si ses missions sont faites
## (`friend`), lui lance son sac : le Fer 7 et un lance-roquettes prêté.

@export var place := "golf:5"
@export var escape := 600.0
@export var prize := 3000
@export var carts := 2
@export var escape_model: VehicleData
@export var escape_paint := Color(0, 0, 0, 0)
@export var friend: StringName = &"mission_caddie_3"
@export var friend_lines := PackedStringArray()
@export var friend_after := 5.0
@export var rockets := 4
@export var down_lines := PackedStringArray()
@export var fled_lines := PackedStringArray()
const HELI_FROM := 260.0
const HELI_HEIGHT := 55.0
const CARTS_FROM := 60.0
const CAR: StringName = &"fuite"


func heli(run: MissionRun) -> HitHeli:
	var h: Variant = run.vars.get("tueurs_helico")
	return h as HitHeli if h != null and is_instance_valid(h) else null


func crews(run: MissionRun) -> Array[HitCart]:
	var out: Array[HitCart] = []
	for c: Variant in run.vars.get("tueurs", []):
		if is_instance_valid(c):
			out.append(c)
	return out


func begin(run: MissionRun) -> void:
	var map := run.world().map
	var p := run.player()
	var center := run.resolve(place)
	run.vars["embuscade_debut"] = run.elapsed
	run.vars["sac_du_caddie"] = false
	run.vars["embuscade_centre"] = center
	# De la mer, derrière les collines : on l'entend avant de le voir.
	var from := center + Vector3(0.75, 0.0, 0.66) * HELI_FROM
	from.y = maxf(map.height_at(from.x, from.z), 0.0) + HELI_HEIGHT
	var ahead := Vector3(center.x - from.x, 0.0, center.z - from.z).normalized()
	var h := HitHeli.spawn(run.missions, p, map, Transform3D(Basis.looking_at(ahead, Vector3.UP), from), 25.0)
	run.add_prop(h.heli)
	run.vars["tueurs_helico"] = h
	var list: Array = []
	for i in carts:
		var at := cart_spot(run, center, i)
		var to := center - at
		var c := HitCart.spawn(run.missions, p, map, Transform3D(Basis(Vector3.UP, atan2(-to.x, -to.z)), at + Vector3.UP * 0.3))
		run.add_prop(c)
		list.append(c)
	run.vars["tueurs"] = list
	if escape_model and run.vehicle(CAR) == null:
		run.spawn_parked(CAR, escape_model, run.resolve("golf:club"), 10.0, escape_paint)


## Une place libre à CARTS_FROM m, la première d'un côté, la suivante de l'autre.
func cart_spot(run: MissionRun, center: Vector3, i: int) -> Vector3:
	var map := run.world().map
	var space := run.missions.get_world_3d().direct_space_state
	var best := center + Vector3(CARTS_FROM, 0.0, 0.0)
	for k in 14:
		var a := PI * 0.35 + PI * i + k * 0.45
		var at := center + Vector3(cos(a), 0.0, sin(a)) * CARTS_FROM
		at.y = map.walk_height_at(at.x, at.z)
		var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.0, center + Vector3.UP * 1.0, 1)
		# (Un rayon parti de l'intérieur d'un bâtiment ne le voit pas.)
		var room := PhysicsShapeQueryParameters3D.new()
		room.shape = SphereShape3D.new()
		(room.shape as SphereShape3D).radius = 1.8
		room.transform.origin = at + Vector3.UP * 2.4
		room.collision_mask = 1
		if map.coast_distance_at(at.x, at.z) > 6.0 and map.road_clearance_at(at.x, at.z).x > 2.0 and space.intersect_ray(q).is_empty() \
				and space.intersect_shape(room, 1).is_empty():
			return at
		if k == 0:
			best = at
	return best


func away(run: MissionRun) -> float:
	var center: Vector3 = run.vars.get("embuscade_centre", Vector3.ZERO)
	var her := run.actor_position()
	return Vector2(her.x - center.x, her.z - center.z).length()


func tick(run: MissionRun, _delta: float) -> Result:
	_friend_helps(run)
	var h := heli(run)
	if h == null or not is_instance_valid(h.heli) or h.heli.is_wrecked():
		if not run.vars.get("tueurs_abattus", false):
			run.vars["tueurs_abattus"] = true
			GameState.add_money(prize)
			EventBus.toast_requested.emit("HÉLICOPTÈRE ABATTU : +%d $" % prize)
			run.missions.say(down_lines)
		return Result.DONE
	if away(run) >= escape:
		run.missions.say(fled_lines)
		return Result.DONE
	return Result.RUNNING


func _friend_helps(run: MissionRun) -> void:
	if run.vars["sac_du_caddie"] or not GameState.flags.get(friend, false) \
			or run.elapsed - float(run.vars["embuscade_debut"]) < friend_after:
		return
	run.vars["sac_du_caddie"] = true
	if not GameState.arsenal.has(&"fer_7"):
		GameState.arsenal.give(&"fer_7", 0)
	var loan := WeaponLoan.lend(&"roquettes", rockets)
	run.missions.add_child(loan)
	run.add_prop(loan)
	run.missions.say(friend_lines)
	EventBus.toast_requested.emit("Le sac du Caddie : lance-roquettes (%d) !" % rockets)


func objective(run: MissionRun) -> String:
	var h := heli(run)
	var hull := roundi(h.heli.health * 100.0) if h and is_instance_valid(h.heli) else 0
	return "%s · %d / %d m · ou abats l'hélicoptère (%d %%)" % [text, mini(roundi(away(run)), roundi(escape)), roundi(escape), hull]


## La voiture qui attend, tant qu'elle n'a rien de mieux que la voiturette.
func target(run: MissionRun) -> Vector3:
	var car := run.vehicle(CAR)
	var p := run.player()
	if car == null or car.is_wrecked() or (p.vehicle and p.vehicle.data.body_style != &"golfcart"):
		return Vector3.INF
	return car.global_position + Vector3.UP * 0.5


func finish(run: MissionRun) -> void:
	var h := heli(run)
	if h:
		h.leave()
	for c in crews(run):
		c.calm = true


## Captures : sur le green, l'hélicoptère déjà au-dessus d'elle.
func stage(run: MissionRun) -> void:
	var center := run.resolve(place)
	run.player().respawn_at(Transform3D(Basis(Vector3.UP, -2.2), center + Vector3(2.0, 0.3, 0.0)))
	var h := heli(run)
	h.heli.global_position = center + Vector3(24.0, 26.0, 24.0)
	h.heli.linear_velocity = Vector3.ZERO
	h.heli.forget_impacts()
