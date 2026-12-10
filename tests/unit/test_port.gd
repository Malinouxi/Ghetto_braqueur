extends TestSuite
## Port et aérodrome (J6) : terre-plein aplani, conteneurs empilés (et qu'on
## peut escalader), grues, cargo et passerelle, avions et tour de contrôle,
## dockers et mécanos, vigiles armés, liste d'export de Don Chatarra.

const IslandTests := preload("res://tests/unit/test_island.gd")
const L := preload("res://scripts/world/island/island_layout.gd")
## Ce qu'elle grimpe d'un saut (m) : saut de 6,2 m/s, un peu de marge.
const CLIMB := 1.9

var _root: Node
var _world: IslandWorld


func cleanup() -> void:
	if _world and is_instance_valid(_world):
		_world.free()
	_world = null
	if _root and is_instance_valid(_root):
		_root.free()
	_root = null
	SaveGame.erase()
	GameState.new_game()
	super()


static func _map() -> IslandMap:
	return IslandTests._map()


func _footprint(box: IslandMap.Box) -> Rect2:
	# Boîtes presque alignées sur les axes : l'emprise sans la rotation, plus
	# une marge pour les caisses de travers.
	var half := Vector2(box.size.x, box.size.z) * 0.5
	if absf(box.yaw) > 0.01:
		half += Vector2.ONE * box.size.x * absf(sin(box.yaw))
	return Rect2(Vector2(box.position.x, box.position.z) - half, half * 2.0)


func test_port_layout() -> void:
	var map := _map()
	var port := map.port
	for key: String in ["level", "quay", "cranes", "ship", "gangway", "export", "board", "bollards", "forklift", "masts", "guards", "booth", "climb"]:
		assert_true(port.has(key), "port : %s" % key)
	assert_eq(port["cranes"].size(), Docks.CRANES_Z.size(), "deux grues")
	assert_true(port["bollards"].size() >= 10, "des bittes d'amarrage (%d)" % port["bollards"].size())
	assert_eq(port["guards"].size(), 4, "quatre vigiles au port")
	var landmark := map.landmark("Quai du cargo")
	assert_false(landmark.is_empty(), "lieu « Quai du cargo »")
	# Le point d'export est sur le terre-plein, entre les rails des grues.
	var export_at: Vector3 = port["export"]["position"]
	assert_true(Docks.in_port_apron(Vector2(export_at.x, export_at.z)), "export sur le quai")
	assert_between(export_at.x, L.PORT_QUAY_X + Docks.CRANE_RAILS.x + 2.0, L.PORT_QUAY_X + Docks.CRANE_RAILS.y - 2.0, "export entre les rails")
	for z: float in Docks.CRANES_Z:
		assert_true(absf(export_at.z - z) > Docks.CRANE_GAUGE, "les grues ne gênent pas l'export")
	# Le cargo est dans l'eau, le long du quai ; la passerelle va du quai au pont.
	var ship: Dictionary = port["ship"]
	var ship_at: Vector3 = ship["position"]
	assert_true(ship_at.x + ship["beam"] * 0.5 < L.PORT_QUAY_X, "le cargo est à l'eau")
	assert_false(map.is_land(ship_at.x, ship_at.z), "pas de terre sous le cargo")
	for dx: float in [-0.25, 0.0, 0.25]:
		assert_true(map.height_at(ship_at.x + ship["beam"] * dx, ship_at.z) < -5.0, "assez de fond pour le cargo")
	var low: Vector3 = port["gangway"][0]
	var high: Vector3 = port["gangway"][1]
	assert_true(low.x > L.PORT_QUAY_X, "la passerelle part du quai")
	assert_almost(high.y, ship["deck"], 0.01, "la passerelle arrive au pont")
	assert_true(high.x < ship_at.x + ship["beam"] * 0.5 - 0.5, "et sur le pont")
	var slope := (high.y - low.y) / Vector2(high.x - low.x, high.z - low.z).length()
	assert_true(slope < 0.45, "passerelle praticable (pente %.2f)" % slope)
	# L'aérodrome.
	var field := map.airfield
	assert_eq(field["planes"].size(), Docks.PLANES.size(), "avions garés")
	for plane: Dictionary in field["planes"]:
		var p: Vector3 = plane["position"]
		assert_true(Docks.in_airfield_apron(Vector2(p.x, p.z)), "avion sur l'aire")
		assert_true(map.road_clearance_at(p.x, p.z).x > 8.0, "avion hors de la piste")
	assert_true(field["lights"].size() >= 10, "balises de piste (%d)" % field["lights"].size())
	assert_eq(field["guards"].size(), 2, "deux vigiles à l'aérodrome")
	assert_true(field.has("tower") and field.has("windsock"), "tour de contrôle et manche à air")


func test_apron_is_flat_and_free() -> void:
	var map := _map()
	var level: float = L.PORT_LEVEL
	var worst := 0.0
	var x: float = L.PORT_QUAY_X + 2.0
	while x < L.PORT_QUAY_X + L.PORT_APRON - 1.0:
		var z: float = L.PORT_QUAY_Z.x + 1.0
		while z < L.PORT_QUAY_Z.y - 1.0:
			worst = maxf(worst, absf(map.height_at(x, z) - level))
			assert_eq(map.surface_at(x, z), Surfaces.Type.CONCRETE, "béton sur le quai")
			z += 6.0
		x += 6.0
	assert_true(worst < 0.15, "terre-plein plat (écart %.2f m)" % worst)
	# Eau profonde au pied du quai.
	for z: float in [-180.0, -120.0, -40.0]:
		assert_true(map.height_at(L.PORT_QUAY_X - 8.0, z) < -6.0, "fond au pied du quai (z %d)" % z)
	# Ni immeubles, ni places de parking sur le terre-plein ou l'aire des avions.
	var apron := Rect2(L.PORT_QUAY_X, L.PORT_QUAY_Z.x, L.PORT_APRON, L.PORT_QUAY_Z.y - L.PORT_QUAY_Z.x).grow(-2.0)
	var field: Rect2 = L.AIRFIELD_APRON.grow(-2.0)
	for b in map.buildings:
		var c := Vector2(b.position.x, b.position.z)
		assert_false(apron.has_point(c), "pas d'immeuble sur le quai (%s)" % c)
		assert_false(field.has_point(c), "pas d'immeuble sur l'aire des avions (%s)" % c)
	for svc in map.services:
		var c := Vector2(svc.position.x, svc.position.z)
		assert_false(apron.has_point(c) or field.has_point(c), "pas de bâtiment public sur le quai ni l'aire (%s)" % c)
	for spot in map.parking:
		var c := Vector2(spot.position.x, spot.position.z)
		assert_false(apron.has_point(c) or field.has_point(c), "pas de parking sur le quai ni l'aire (%s)" % c)


## L'impasse du Cargo est nue : ni boutique, ni bâtiment public, ni voiture
## garée, ni mobilier qui lui appartienne (au-delà du carrefour).
func test_cargo_lane_is_bare() -> void:
	var map := _map()
	var lane: IslandMap.Road = null
	for road in map.roads:
		if road.name == "Impasse du Cargo":
			lane = road
	assert_true(lane != null and lane.bare, "impasse nue")
	if lane == null:
		return
	var along := PackedVector2Array()
	for i in lane.points.size():
		if lane.distances[i] > lane.trim_start + 14.0:
			along.append(Vector2(lane.points[i].x, lane.points[i].z))
	var reach := lane.half_width + IslandGenerator.SIDEWALK + 2.0
	var near_lane := func(p: Vector3) -> bool:
		for q in along:
			if q.distance_to(Vector2(p.x, p.z)) < reach:
				return true
		return false
	for shop in map.shops:
		assert_false(near_lane.call(shop.position), "pas de boutique sur l'impasse")
	for svc in map.services:
		assert_false(near_lane.call(svc.position), "pas de bâtiment public sur l'impasse")
	for spot in map.parking:
		assert_false(near_lane.call(spot.position), "pas de voiture garée sur l'impasse (%s)" % spot.position)
	for prop in map.props:
		if prop.kind in [&"lampadaire", &"banc", &"poubelle", &"cabine", &"poteau"]:
			assert_false(near_lane.call(prop.position), "pas de %s sur l'impasse (%s)" % [prop.kind, prop.position])


func test_containers_are_stacked() -> void:
	var map := _map()
	var level: float = map.port["level"]
	var containers := 0
	var crates := 0
	for i in map.boxes.size():
		var a := map.boxes[i]
		if a.kind == &"conteneur":
			containers += 1
		else:
			crates += 1
		var fa := _footprint(a)
		assert_true(Docks.in_port_apron(fa.get_center()), "boîte sur le quai")
		assert_true(map.road_clearance_at(fa.get_center().x, fa.get_center().y).x > 2.0, "boîte hors de la chaussée")
		# Posée par terre ou sur une autre boîte qui la porte.
		var supported := absf(a.position.y - level) < 0.01
		for j in map.boxes.size():
			if i == j:
				continue
			var b := map.boxes[j]
			var fb := _footprint(b)
			var overlap := fa.grow(-0.05).intersects(fb.grow(-0.05))
			if overlap and absf(a.position.y - b.top()) < 0.01 and fb.has_point(fa.get_center()):
				supported = true
			# Deux boîtes ne se traversent pas.
			if overlap and a.position.y < b.top() - 0.01 and b.position.y < a.top() - 0.01:
				assert_true(false, "boîtes %d et %d l'une dans l'autre" % [i, j])
		assert_true(supported, "boîte %d posée (%s)" % [i, a.position])
	print("      %d conteneurs, %d caisses" % [containers, crates])
	assert_true(containers > 80, "un parc à conteneurs (%d)" % containers)
	assert_true(crates >= 3, "des caisses (%d)" % crates)
	# Les grues et le point d'export restent libres.
	for box in map.boxes:
		var f := _footprint(box)
		for c: Vector3 in map.port["cranes"]:
			for leg: Vector2 in [Vector2(L.PORT_QUAY_X + Docks.CRANE_RAILS.x, c.z), Vector2(L.PORT_QUAY_X + Docks.CRANE_RAILS.y, c.z)]:
				for dz: float in [-Docks.CRANE_GAUGE * 0.5, Docks.CRANE_GAUGE * 0.5]:
					assert_false(f.grow(0.8).has_point(leg + Vector2(0, dz)), "pas de boîte dans un pied de grue")
		var ex: Vector3 = map.port["export"]["position"]
		var size: Vector2 = map.port["export"]["size"]
		assert_false(f.intersects(Rect2(ex.x - size.x * 0.5, ex.z - size.y * 0.5, size.x, size.y)), "export dégagé")


## Depuis le sol, de caisse en conteneur, on monte en haut d'une pile de trois.
func test_containers_can_be_climbed() -> void:
	var map := _map()
	var level: float = map.port["level"]
	var climb: Vector3 = map.port["climb"]
	var near: Array[IslandMap.Box] = []
	for box in map.boxes:
		if absf(box.position.z - climb.z) < Docks.CONTAINER.z and absf(box.position.x - climb.x) < 15.0:
			near.append(box)
	# Plates-formes atteintes : le sol, puis tout ce qui est à portée de saut
	# (dessus à moins de CLIMB de là où elle est, et juste à côté).
	var reached: Array[IslandMap.Box] = []
	var heights: Array[float] = []
	var changed := true
	while changed:
		changed = false
		for box in near:
			if reached.has(box):
				continue
			var ok := box.top() - level <= CLIMB
			for k in reached.size():
				var from := reached[k]
				var gap := _footprint(from).grow(0.7).intersects(_footprint(box))
				if gap and box.top() - from.top() <= CLIMB:
					ok = true
			if ok:
				reached.append(box)
				heights.append(box.top())
				changed = true
	var best := level
	for h in heights:
		best = maxf(best, h)
	assert_true(best >= level + Docks.CONTAINER.y * 3.0 - 0.01, "en haut d'une pile de trois (%.1f m)" % (best - level))


func test_scenario_points() -> void:
	var map := _map()
	var dockers := 0
	var mechanics := 0
	for point in map.scenario_points:
		var p := Vector2(point.position.x, point.position.z)
		if point.kind == &"docker":
			dockers += 1
			assert_true(Docks.in_port_apron(p), "docker sur le quai")
		elif point.kind == &"mecano":
			mechanics += 1
			assert_true(Docks.in_airfield_apron(p), "mécano sur l'aire")
		else:
			continue
		for box in map.boxes:
			assert_false(_footprint(box).grow(0.3).has_point(p), "personne dans une boîte")
	assert_true(dockers >= 5, "des dockers (%d)" % dockers)
	assert_true(mechanics >= 3, "des mécanos (%d)" % mechanics)
	assert_eq(Pedestrians.POINT_STYLES.get(&"docker"), &"docker", "tenue de docker")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 10:
		var look := CharacterLook.random(&"docker", rng)
		assert_eq(look.bottom, &"pantalon", "bleu de travail")
		assert_true(CharacterLook.WORK_TOPS.has(look.colors[CharacterLook.Slot.TOP]), "haut de travail")


func test_builder() -> void:
	var map := _map()
	var builder := IslandBuilder.new(map)
	_root = builder.root
	DocksBuilder.build(builder)
	var node := _root.get_node_or_null("PortAerodrome")
	assert_true(node != null, "nœud du port")
	var glow := 0
	for child in node.get_children():
		if child is MeshInstance3D:
			assert_true(child.visibility_range_end > 0.0, "distance d'affichage limitée (%s)" % child.name)
			if child.is_in_group(IslandBuilder.STREET_LIGHTS):
				glow += 1
	assert_true(glow > 0, "des lampes allumées la nuit")
	var shapes := 0
	for child in _root.get_children():
		if String(child.name).begins_with("Port_collisions"):
			shapes += PhysicsServer3D.body_get_shape_count((child as StaticBody3D).get_rid())
	assert_true(shapes > 60, "des collisions (%d)" % shapes)
	assert_true(shapes < 400, "pas trop de formes (%d)" % shapes)


func test_builder_collisions() -> void:
	# Le terre-plein, le haut d'un conteneur et le pont du cargo portent.
	var map := _map()
	var builder := IslandBuilder.new(map)
	_root = builder.root
	add_node(_root)
	DocksBuilder.build(builder)
	await physics_frames(2)
	var space := (_root as Node3D).get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.new()
	var top := 0.0
	var at := Vector3.ZERO
	for box in map.boxes:
		if box.kind == &"conteneur" and box.top() > top:
			top = box.top()
			at = box.position
	ray.from = at + Vector3(0, 30, 0)
	ray.to = at - Vector3(0, 1, 0)
	var hit := space.intersect_ray(ray)
	assert_false(hit.is_empty(), "le conteneur est solide")
	if not hit.is_empty():
		assert_almost(hit["position"].y, top, 0.05, "on marche sur le conteneur")
	var ship: Dictionary = map.port["ship"]
	var deck_at: Vector3 = ship["position"] + Vector3(ship["beam"] * 0.4, 0, -ship["length"] * 0.2)
	ray.from = deck_at + Vector3(0, 40, 0)
	ray.to = deck_at
	hit = space.intersect_ray(ray)
	assert_false(hit.is_empty(), "le cargo est solide")
	if not hit.is_empty():
		assert_true(hit["position"].y >= ship["deck"] - 0.05, "le pont porte (ou un conteneur dessus)")


# --- Liste d'export ------------------------------------------------------------------

func test_export_list_of_the_day() -> void:
	var pool := ExportList.pool()
	assert_false(pool.has("patrulla"), "jamais la police")
	assert_true(pool.size() >= ExportList.COUNT, "assez de modèles")
	var differ := false
	var first := ExportList.list_for(1)
	for day in range(1, 8):
		var list := ExportList.list_for(day)
		assert_eq(list.size(), ExportList.COUNT, "trois modèles le jour %d" % day)
		assert_eq(list, ExportList.list_for(day), "la même liste toute la journée")
		var unique := {}
		for id in list:
			unique[id] = true
			assert_true(pool.has(id), "modèle connu (%s)" % id)
		assert_eq(unique.size(), ExportList.COUNT, "trois modèles différents")
		if list != first:
			differ = true
	assert_true(differ, "la liste change d'un jour à l'autre")
	GameState.new_game()
	var text := ExportList.board_text()
	for id in ExportList.today():
		assert_true(text.contains(ExportList.display_name(id)), "le panneau affiche %s" % id)


func _export_world() -> ExportList:
	GameState.new_game()
	_world = IslandWorld.new()
	_world.map = _map()
	_world.player = (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	add_node(_world.player)
	var list := ExportList.new()
	list.setup(_map())
	add_node(list)
	return list


func _car(id: String) -> Vehicle:
	var v := Vehicle.create(load("res://data/vehicles/%s.tres" % id))
	add_node(v)
	v.freeze = true
	return v


func test_export_delivery() -> void:
	var list := _export_world()
	var spot: Vector3 = _map().port["export"]["position"]
	var wanted := ExportList.today()
	var player := _world.player
	# Un modèle qui n'est pas sur la liste : refusé.
	var other := ""
	for id in ExportList.pool():
		if not wanted.has(id):
			other = id
			break
	var v := _car(other)
	v.global_position = spot + Vector3(0, 0.6, 0)
	player.enter_vehicle(v)
	assert_true(list.in_zone(v), "sur l'emplacement")
	assert_true(ExportList.refusal(v).contains("panneau"), "pas sur la liste : refusé")
	var money := GameState.money
	await physics_frames(20)
	assert_eq(GameState.money, money, "pas payé")
	assert_true(is_instance_valid(v) and not v.is_queued_for_deletion(), "la voiture reste")
	player.exit_vehicle()
	v.global_position = spot + Vector3(30, 0.6, 0)
	# Les trois modèles du jour : payés, retirés, prime au dernier.
	var paid := 0
	for i in wanted.size():
		var car := _car(wanted[i])
		car.global_position = spot + Vector3(30, 0.6, 0)
		car.health = 0.5 if i == 0 else 1.0
		player.enter_vehicle(car)
		assert_true(ExportList.wanted(car.data), "sur la liste")
		assert_eq(ExportList.refusal(car), "", "il la prend")
		var expected := ExportList.price(car)
		car.global_position = spot + Vector3(0, 0.6, 0)
		await physics_frames(20)
		assert_true(not is_instance_valid(car) or car.is_queued_for_deletion(), "partie dans les cales")
		assert_eq(player.vehicle, null, "elle est descendue")
		paid += expected
		if i == wanted.size() - 1:
			paid += ExportList.BONUS
		assert_eq(GameState.money, money + paid, "payée (%d)" % (i + 1))
		assert_true(ExportList.delivered().has(wanted[i]), "notée livrée")
	assert_true(ExportList.price(_car(wanted[0])) > 0, "prix positif")
	assert_true(ExportList.board_text().contains("LIVRÉE"), "le panneau le montre")
	# Le lendemain, une nouvelle liste.
	GameState.day += 1
	assert_eq(ExportList.delivered(), [], "liste du lendemain vierge")
	# Refus : voiture de mission, épave, police aux trousses.
	var car := _car(ExportList.today()[0])
	car.set_meta(&"mission", true)
	assert_true(ExportList.refusal(car).contains("boulot"), "voiture de mission refusée")
	car.remove_meta(&"mission")
	GameState.wanted.stars = 2
	GameState.wanted.seen = true
	assert_true(ExportList.refusal(car).contains("flics"), "pas avec la police aux trousses")
	GameState.wanted.stars = 0
	GameState.wanted.seen = false
	assert_eq(ExportList.refusal(car), "", "sinon d'accord")
	var cop := _car("patrulla")
	assert_true(ExportList.refusal(cop).contains("police"), "jamais de voiture de police")


# --- Vigiles -------------------------------------------------------------------------

func _guards(points: Array) -> SiteGuards:
	GameState.new_game()
	_world = IslandWorld.new()
	_world.map = _map()
	_world.player = (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	add_node(_world.player)
	var guards := SiteGuards.create_site(_world, "Vigiles", points)
	add_node(guards)
	guards.spawn_posts()
	return guards


func test_site_guards() -> void:
	var post: Vector3 = _map().port["guards"][0]
	var guards := _guards([post])
	var player := _world.player
	assert_eq(guards.members.size(), 1, "un vigile par poste")
	var g := guards.members[0]
	assert_true(g.global_position.distance_to(post) < 0.5, "à son poste")
	# Elle passe à côté, les mains vides : il la toise, c'est tout.
	player.global_position = post + Vector3(6, 0.2, 0)
	await physics_frames(20)
	assert_false(guards.hostile, "les mains vides : rien")
	# Arme à la main, tout près : il sort le pistolet.
	GameState.arsenal.give(&"pistolet", 24)
	await physics_frames(20)
	assert_true(guards.hostile, "arme à la main : il réagit")
	assert_eq(g.state, Gangster.State.ATTACK, "il attaque")
	# Elle s'en va loin : il se calme et retourne à son poste.
	player.global_position = post + Vector3(SiteGuards.CALM_RANGE + 20.0, 0.2, 0)
	await physics_frames(3)
	assert_false(guards.hostile, "calmé quand elle est loin")
	assert_eq(g.state, Gangster.State.IDLE, "il rengaine")
	# Un délit sous son nez : il intervient.
	player.global_position = post + Vector3(20, 0.2, 0)
	EventBus.crime_committed.emit(&"agression", post + Vector3(10, 0, 0), 2, player)
	assert_true(guards.hostile, "délit sous son nez")
	guards.calm()
	# Le délit loin de lui ne le regarde pas.
	EventBus.crime_committed.emit(&"agression", post + Vector3(200, 0, 0), 2, player)
	assert_false(guards.hostile, "délit loin : rien")
	# Mort, il est remplacé quand elle est loin.
	var dead_id := g.get_instance_id()
	g.alive = false
	g.state = Gangster.State.DEAD
	player.global_position = post + Vector3(SiteGuards.REPLACE_RANGE - 20.0, 0.2, 0)
	await physics_frames(2)
	assert_eq(guards.members[0].get_instance_id(), dead_id, "pas remplacé sous ses yeux")
	player.global_position = post + Vector3(SiteGuards.REPLACE_RANGE + 30.0, 0.2, 0)
	await physics_frames(2)
	var fresh := guards.members[0]
	assert_true(fresh.get_instance_id() != dead_id and fresh.alive, "un collègue le remplace")
	assert_true(SiteGuards.guard_look(RandomNumberGenerator.new()).colors[CharacterLook.Slot.TOP] == SiteGuards.SHIRT, "uniforme")
