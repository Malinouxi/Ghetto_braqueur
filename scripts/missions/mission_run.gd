class_name MissionRun
extends RefCounted
## Une mission en cours : étape courante, véhicules de mission (par nom),
## variables des étapes, point de reprise (checkpoint) pour « Réessayer ».

## Au-delà de cette distance, une voiture de mission abandonnée est perdue (m).
const LOST_DISTANCE := 150.0

var missions: Missions
var data: MissionData
var step := 0
## Véhicules de mission, par nom (« voiture »...).
var vehicles := {}
## Bandes de Requins (GangCrew), par nom.
var crews := {}
## Véhicules empruntés (le taxi des jobs) : à elle, jamais retirés.
var adopted := {}
## Décor de mission (un client qui attend...), retiré à la fin.
var props: Array[Node] = []
## Variables des étapes (destinations calculées...).
var vars := {}
var fail_reason := ""
var failed := false
## Point de reprise : étape, où était l'héroïne, et la voiture qu'elle conduisait.
var checkpoint := {}
## Places de parking réservées aux voitures de mission.
var reserved: Array[int] = []
var elapsed := 0.0


func _init(manager: Missions, mission: MissionData) -> void:
	missions = manager
	data = mission


func current() -> MissionStep:
	return data.steps[step] if step < data.steps.size() else null


func world() -> IslandWorld:
	return missions.world


func player() -> Player:
	return missions.world.player if missions.world else null


func actor_position() -> Vector3:
	return missions.world.actor_position() if missions.world else Vector3.ZERO


## Un lieu nommé (landmark), un donneur (« giver:fredo ») ; vide : l'héroïne.
func resolve(place: String) -> Vector3:
	if place.is_empty():
		return actor_position()
	if place.begins_with("villa:") and missions.world:
		var vi := Villas.heist_villa(missions.world.map, Villas.rank_of(place.trim_prefix("villa:")))
		if vi >= 0:
			return Villas.heist_spots(missions.world.map, vi)["gate"]
	if place.begins_with("affaire:") and Businesses.current:
		var at: Vector3 = Businesses.current.counters.get(StringName(place.trim_prefix("affaire:")), Vector3.INF)
		if at != Vector3.INF:
			return at
	if place.begins_with("yacht:") and missions.world and missions.world.map.marina.has("mafia"):
		# « yacht:poupe » : sur l'eau, derrière l'échelle.
		return StepServe.stern(missions.world.map)
	if place.begins_with("casino:") and Casino.current and Casino.current.service:
		return Casino.current.spot(place.trim_prefix("casino:"))
	if place.begins_with("turf:") and Turf.current:
		return Turf.current.rally_point(int(place.trim_prefix("turf:")), actor_position())
	if place.begins_with("golf:") and missions.world and not missions.world.map.golf.is_empty():
		return golf_spot(missions.world.map, place.trim_prefix("golf:"))
	if place.begins_with("giver:"):
		var giver := missions.giver(StringName(place.trim_prefix("giver:")))
		return giver.talk_spot() if giver else actor_position()
	var l := missions.world.map.landmark(place) if missions.world else {}
	if l.is_empty():
		push_warning("Mission %s : lieu inconnu « %s »" % [data.id, place])
		return actor_position()
	return l["position"]


## Un endroit du golf (Cabines 5/6) : « club » devant le club-house, sinon
## le drapeau du trou n° `what` (1 à 6).
static func golf_spot(map: IslandMap, what: String) -> Vector3:
	if what == "club":
		var house: Dictionary = map.golf["clubhouse"]
		var hp: Vector3 = house["position"]
		var size: Vector3 = house["size"]
		var front := Vector3(hp.x, 0.0, hp.z - size.z * 0.5 - 6.0)
		front.y = map.ground_at(front.x, front.z)
		return front
	var holes: Array = map.golf["holes"]
	var n := clampi(int(what) - 1, 0, holes.size() - 1)
	return holes[n]["flag"]


func vehicle(tag: StringName) -> Vehicle:
	var v: Variant = vehicles.get(tag)
	if v == null or not is_instance_valid(v):
		return null
	return v as Vehicle


func vehicle_name(tag: StringName) -> String:
	var v := vehicle(tag)
	return v.data.display_name if v else "voiture"


func in_vehicle(tag: StringName) -> bool:
	var v := vehicle(tag)
	var p := player()
	return v != null and p != null and p.vehicle == v


## La voiture de mission est perdue : détruite, à l'eau, ou abandonnée loin.
## Remplit `fail_reason`.
func vehicle_lost(tag: StringName) -> bool:
	var v := vehicle(tag)
	if v == null:
		fail_reason = "La voiture a disparu."
		return true
	if v.is_wrecked():
		fail_reason = "La %s est une épave." % v.data.display_name
		return true
	var map := missions.world.map if missions.world else null
	var at := v.global_position
	if map and not v is Boat and at.y < -0.5 and map.coast_distance_at(at.x, at.z) < 0.0:
		fail_reason = "La %s est au fond de l'eau." % v.data.display_name
		return true
	if not in_vehicle(tag) and at.distance_to(actor_position()) > LOST_DISTANCE:
		fail_reason = "Tu as abandonné la %s." % v.data.display_name
		return true
	return false


## Gare une voiture de mission sur une place de parking à environ `distance`
## m de `near` (la place la plus proche de cette distance).
func spawn_parked(tag: StringName, model: VehicleData, near: Vector3, distance: float, paint: Color) -> Vehicle:
	var map := missions.world.map
	var parked := missions.world.parked_cars
	var best := -1
	var best_error := INF
	var spots: Array[int] = parked.spots_near(near, distance + 60.0) if parked else []
	for idx in spots:
		var spot := map.parking[idx]
		if ParkedCars.vehicle_length(model) > spot.length or parked.is_reserved(idx):
			continue
		var error := absf(spot.position.distance_to(near) - distance)
		if error < best_error:
			best_error = error
			best = idx
	var xform := Transform3D(Basis(), near + Vector3(distance, 0.5, 0.0))
	if best >= 0:
		parked.reserve(best)
		reserved.append(best)
		var spot := map.parking[best]
		xform = Transform3D(Basis(Vector3.UP, spot.yaw), spot.position + Vector3.UP * 0.35)
	return spawn_vehicle(tag, model, paint, xform)


## Un bateau de mission à flot dans l'eau profonde la plus proche de `near`,
## proue vers le large.
func spawn_afloat(tag: StringName, model: VehicleData, near: Vector3, paint: Color) -> Vehicle:
	var water := missions.world.water_near(near) if missions.world else Vector3.INF
	if water == Vector3.INF:
		water = Vector3(near.x, 0.0, near.z)
	var gx := Sea.depth_at(water.x + 6.0, water.z) - Sea.depth_at(water.x - 6.0, water.z)
	var gz := Sea.depth_at(water.x, water.z + 6.0) - Sea.depth_at(water.x, water.z - 6.0)
	var yaw := atan2(-gx, -gz) if Vector2(gx, gz).length() > 0.01 else 0.0
	return spawn_vehicle(tag, model, paint, Transform3D(Basis(Vector3.UP, yaw), water))


func spawn_vehicle(tag: StringName, model: VehicleData, paint: Color, xform: Transform3D) -> Vehicle:
	var v := VehicleCatalog.instantiate(model)
	if paint.a > 0.0:
		v.paint = paint
	v.transform = xform
	v.set_meta(&"mission", data.id)
	missions.add_child(v)
	vehicles[tag] = v
	return v


## L'héroïne laisse la voiture (livrée) : elle descend, la voiture n'est plus
## à elle (on ne peut plus la reprendre) et disparaît quand on s'éloigne.
func drop_vehicle(tag: StringName) -> void:
	var v := vehicle(tag)
	if v == null:
		return
	var p := player()
	if p and p.vehicle == v:
		p.exit_vehicle()
	v.set_meta(&"mission_locked", true)
	v.linear_velocity = Vector3.ZERO
	vehicles.erase(tag)
	missions.leftovers.append(v)


func is_talking() -> bool:
	return missions.is_talking()


## Retient le point de reprise : cette étape, et où (et dans quoi) elle est.
func save_checkpoint() -> void:
	var p := player()
	checkpoint = {"step": step, "xform": Transform3D.IDENTITY, "tag": &""}
	if p == null:
		return
	var body: Node3D = p.vehicle if p.vehicle else p
	var forward := -body.global_basis.z
	forward.y = 0.0
	var yaw := atan2(-forward.x, -forward.z) if forward.length() > 0.01 else 0.0
	checkpoint["xform"] = Transform3D(Basis(Vector3.UP, yaw), body.global_position + Vector3.UP * 0.2)
	for tag: StringName in vehicles:
		if in_vehicle(tag):
			var v := vehicle(tag)
			checkpoint["tag"] = tag
			checkpoint["model"] = v.data
			checkpoint["paint"] = v.paint


## Le véhicule qu'elle conduit devient le véhicule de mission `tag` (sans
## être à la mission : il reste à elle quand c'est fini).
func adopt(tag: StringName, v: Vehicle) -> void:
	vehicles[tag] = v
	adopted[tag] = true
	v.set_meta(&"mission", data.id)


func add_prop(node: Node) -> void:
	props.append(node)


## Repart du point de reprise : les voitures de mission sont refaites, elle
## revient où elle était (au volant si elle conduisait).
func restore_checkpoint() -> void:
	var kept := {}
	for tag: StringName in adopted:
		var v := vehicle(tag)
		if v:
			kept[tag] = v
	clear_vehicles()
	failed = false
	fail_reason = ""
	step = int(checkpoint.get("step", 0))
	var xform: Transform3D = checkpoint.get("xform", Transform3D.IDENTITY)
	var p := player()
	if p:
		p.respawn_at(xform)
	for tag: StringName in kept:
		adopt(tag, kept[tag])
	var tag: StringName = checkpoint.get("tag", &"")
	if tag != &"" and p:
		var v: Vehicle = kept.get(tag)
		if v:
			# Son taxi revient avec elle (abîmé ou pas).
			v.global_transform = xform.translated(Vector3.UP * 0.3)
			v.linear_velocity = Vector3.ZERO
			v.angular_velocity = Vector3.ZERO
			v.forget_impacts()
		else:
			v = spawn_vehicle(tag, checkpoint["model"], checkpoint["paint"], xform.translated(Vector3.UP * 0.3))
		p.enter_vehicle(v)


## Une bande de Requins autour de `center` (voir GangCrew.spawn).
## `style` : &"requins" ou &"barracudas" (acte 2) ; `open_ground` : sur un
## terre-plein (le quai), pas sur des trottoirs.
func spawn_crew(tag: StringName, center: Vector3, count: int, with_boss := false, clear := 0.0,
		style := &"requins", open_ground := false) -> GangCrew:
	var old := crew(tag)
	if old:
		old.queue_free()
	var c := GangCrew.create(world())
	c.set_style(style)
	c.open_ground = open_ground
	missions.add_child(c)
	c.spawn(center, count, with_boss, clear)
	crews[tag] = c
	return c


func crew(tag: StringName) -> GangCrew:
	var c: Variant = crews.get(tag)
	if c == null or not is_instance_valid(c) or (c as Node).is_queued_for_deletion():
		return null
	return c as GangCrew


## Retire les voitures de mission (sauf celle qu'elle conduit) et libère les
## places réservées. Les bandes partent aussi (`keep_crews` : elles restent
## jusqu'à ce qu'elle s'éloigne, mission réussie).
func clear_vehicles(keep_crews := false) -> void:
	for tag: StringName in crews:
		var c := crew(tag)
		if c == null:
			continue
		if keep_crews:
			c.release()
		else:
			c.queue_free()
	crews.clear()
	for node in props:
		if is_instance_valid(node):
			# Une arme prêtée est rendue tout de suite (avant le prêt d'un
			# « Réessayer » : sinon, rendue à la fin de l'image, elle l'effaçait).
			if node is WeaponLoan:
				(node as WeaponLoan).give_back()
			node.queue_free()
	props.clear()
	var p := player()
	# Les sacs de la banque ne survivent pas à la mission (réussie : écoulés).
	if p and p.loot_bags > 0:
		p.set_loot_bags(0)
	for tag: StringName in vehicles:
		var v := vehicle(tag)
		if v == null:
			continue
		if adopted.has(tag) or (p and p.vehicle == v):
			v.remove_meta(&"mission")
			continue
		v.queue_free()
	vehicles.clear()
	var parked := missions.world.parked_cars if missions.world else null
	for idx in reserved:
		if parked:
			parked.release(idx)
	reserved.clear()
