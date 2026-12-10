extends TestSuite
## Braquages (J8) : la Banque Centrale et la bijouterie Oro Puro, placées au
## centre-ville, où l'on entre par la porte ; employés et clients à
## l'intérieur ; la porte de la chambre forte qui bloque puis s'ouvre.

const IslandTests := preload("res://tests/unit/test_island.gd")
const L := preload("res://scripts/world/island/island_layout.gd")
const BANK_KINDS: Array[StringName] = [&"banque", &"bijouterie"]


static func _map() -> IslandMap:
	return IslandTests._map()


static func _service(map: IslandMap, kind: StringName) -> IslandMap.Service:
	for svc in map.services:
		if svc.kind == kind:
			return svc
	return null


func test_bank_and_jeweller_are_downtown() -> void:
	var map := _map()
	var downtown := Vector2.INF
	for l: Dictionary in L.LANDMARKS:
		if l["name"] == "Centre-ville":
			downtown = l["at"]
	for kind in BANK_KINDS:
		var svc := _service(map, kind)
		assert_true(svc != null, "%s placée" % kind)
		if svc == null:
			continue
		var d := Vector2(svc.position.x, svc.position.z).distance_to(downtown)
		assert_true(d < 320.0, "%s au centre-ville (%.0f m)" % [svc.name, d])
	assert_eq(_service(map, &"banque").name, "Banque Centrale", "nom de la banque")
	assert_eq(_service(map, &"bijouterie").name, "Bijouterie Oro Puro", "nom de la bijouterie")


## Les bâtiments d'avant le J8 n'ont pas bougé (ajoutés en fin de liste).
func test_earlier_services_did_not_move() -> void:
	var map := _map()
	var kinds: Array[StringName] = []
	for svc in map.services:
		kinds.append(svc.kind)
	assert_true(kinds.find(&"banque") > kinds.find(&"centre_commercial"), "la banque vient après le centre commercial")


func test_inside_is_walkable_from_the_door() -> void:
	var map := _map()
	var space := await _bodies(map)
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.7
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = 1
	for kind in BANK_KINDS:
		var svc := _service(map, kind)
		var xf := svc.transform()
		var fz := LandmarkModel.facade_z(kind)
		# Dans l'axe de la porte, de la rue jusqu'au fond du hall : rien ne bloque.
		var outside := xf * Vector3(0, 1.0, fz - 4.0)
		var hall := xf * Vector3(0, 1.0, fz + 3.0)
		var ray := PhysicsRayQueryParameters3D.create(outside, hall, 1)
		assert_true(space.intersect_ray(ray).is_empty(), "%s : on entre par la porte" % svc.name)
		# Le sol du hall porte (rayon vers le bas).
		ray = PhysicsRayQueryParameters3D.create(hall, hall + Vector3.DOWN * 3.0, 1)
		var hit := space.intersect_ray(ray)
		assert_true(not hit.is_empty() and absf(hit["position"].y - svc.position.y) < 0.15, "%s : plancher du hall" % svc.name)
		# Les murs à côté de la porte arrêtent.
		ray = PhysicsRayQueryParameters3D.create(xf * Vector3(5.0, 1.0, fz - 3.0), xf * Vector3(5.0, 1.0, fz + 3.0), 1)
		assert_false(space.intersect_ray(ray).is_empty(), "%s : la façade est pleine à côté de la porte" % svc.name)
		var pts := LandmarkModel.bank_points() if kind == &"banque" else LandmarkModel.jewel_points()
		for p: Array in pts:
			query.transform = Transform3D(Basis.IDENTITY, xf * (p[0] as Vector3) + Vector3.UP * 0.95)
			assert_true(space.intersect_shape(query, 1).is_empty(), "%s : place libre pour %s en %s" % [svc.name, p[3], p[0]])
	var jewel := _service(map, &"bijouterie")
	for at in LandmarkModel.jewel_cases():
		var p := jewel.transform() * at
		var down := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 2.5, p, 1)
		var top := space.intersect_ray(down)
		assert_true(not top.is_empty() and top["position"].y > p.y + 0.7, "vitrine pleine en %s" % at)


func test_vault_door_blocks_then_opens() -> void:
	var map := _map()
	var svc := _service(map, &"banque")
	var vault := BankVault.create(svc.transform())
	add_node(vault)
	var space := await _bodies(map)
	assert_eq(BankVault.current, vault, "porte connue du jeu")
	var xf := svc.transform()
	var r := LandmarkModel.vault_rect()
	var before := xf * Vector3(r.get_center().x, 1.2, LandmarkModel.BANK_PARTITION - 2.0)
	var inside := xf * Vector3(r.get_center().x, 1.2, r.get_center().y)
	var ray := PhysicsRayQueryParameters3D.create(before, inside, 1)
	assert_false(space.intersect_ray(ray).is_empty(), "porte fermée : la chambre forte est close")
	vault.open()
	await physics_frames(int(BankVault.OPEN_TIME * 60.0) + 10)
	assert_true(vault.is_open, "ouverte")
	assert_true(space.intersect_ray(ray).is_empty(), "porte ouverte : on entre dans la chambre forte")
	vault.close()
	await physics_frames(3)
	assert_false(space.intersect_ray(ray).is_empty(), "refermée")


func test_staff_and_customers_wait_inside() -> void:
	var map := _map()
	var counts := {}
	for point in map.scenario_points:
		if point.kind in [&"guichetier", &"client_banque", &"bijoutier", &"client_bijou"]:
			counts[point.kind] = counts.get(point.kind, 0) + 1
			assert_true(point.indoor, "%s : à l'intérieur" % point.kind)
			assert_true(point.exit != Vector3.ZERO, "%s : ressort par la porte" % point.kind)
	assert_eq(counts.get(&"guichetier", 0), 4, "quatre guichetiers")
	assert_true(counts.get(&"client_banque", 0) >= 4, "des clients à la banque")
	assert_eq(counts.get(&"bijoutier", 0), 1, "le bijoutier")
	assert_true(Pedestrians.POINT_STYLES.has(&"guichetier"), "guichetiers en costume")


## Les deux bâtiments (collisions) posés dans un monde de test.
func _bodies(map: IslandMap) -> PhysicsDirectSpaceState3D:
	for kind in BANK_KINDS:
		var svc := _service(map, kind)
		var built := LandmarkModel.build(kind, svc.foundation, 0)
		var body := StaticBody3D.new()
		body.transform = svc.transform()
		for pair: Array in built["shapes"]:
			var cs := CollisionShape3D.new()
			cs.shape = pair[0]
			cs.transform = pair[1]
			body.add_child(cs)
		add_node(body)
	await physics_frames(2)
	return tree.root.world_3d.direct_space_state
