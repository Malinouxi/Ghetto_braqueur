extends TestSuite
## Rues vivantes : palmiers (espèces, chute), mobilier ajouté, casse
## généralisée (balles, coups, voitures, explosions), carcasses explosées.

const IslandTests := preload("res://tests/unit/test_island.gd")
const BreakTests := preload("res://tests/unit/test_breakables.gd")
const SEDAN := "res://data/vehicles/sedanita.tres"


func _map() -> IslandMap:
	return IslandTests._map()


# --- Placement ---------------------------------------------------------------------

func test_every_new_object_is_somewhere() -> void:
	var map := _map()
	var counts := {}
	for prop in map.props:
		counts[prop.kind] = counts.get(prop.kind, 0) + 1
	var line := ""
	var total := 0
	for kind: StringName in StreetDressing.DRESS_KINDS:
		assert_true(counts.get(kind, 0) >= 8, "%s : %d" % [kind, counts.get(kind, 0)])
		line += "%s %d, " % [kind, counts.get(kind, 0)]
		total += counts.get(kind, 0)
	print("      %d objets : %s" % [total, line])
	assert_between(total, 900.0, 4000.0, "assez pour habiller, pas trop pour le téléphone")


func test_new_objects_leave_the_way_clear() -> void:
	var map := _map()
	for prop in map.props:
		if not prop.kind in StreetDressing.DRESS_KINDS:
			continue
		var p := prop.position
		var c := map.road_clearance_at(p.x, p.z).x
		assert_true(c > 0.15, "%s sur la chaussée (%.1f, %.1f)" % [prop.kind, p.x, p.z])
		# Le milieu du trottoir reste aux passants.
		assert_false(c > 0.75 and c < 1.9, "%s en plein trottoir à %.2f m (%.1f, %.1f)" % [prop.kind, c, p.x, p.z])
		for mark: Dictionary in map.landmarks:
			assert_true((mark["position"] as Vector3).distance_to(p) > 9.0, "%s devant %s" % [prop.kind, mark["name"]])
		for tape: Dictionary in map.cassettes:
			assert_true((tape["position"] as Vector3).distance_to(p) > 1.0, "%s sur une cassette" % prop.kind)


func test_meshes_are_light_and_solid() -> void:
	for kind: StringName in StreetDressing.DRESS_KINDS:
		assert_false(PropMeshes.collision(kind).is_empty(), "%s solide" % kind)
		for v in PropMeshes.variants(kind):
			assert_between(_triangles(PropMeshes.mesh(kind, v)), 20.0, 1500.0, "%s/%d" % [kind, v])
			assert_between(PropMeshes.mesh(kind, v).get_aabb().position.y, -0.06, 0.05, "%s/%d posé au sol" % [kind, v])


func test_palm_species_follow_the_district() -> void:
	var map := _map()
	var seen := {}
	for xform in map.palms:
		var zone := map.zone_at(xform.origin.x, xform.origin.z)
		var s := Palms.species_at(map, xform)
		assert_eq(s, Palms.species_at(map, xform), "toujours la même au même endroit")
		if zone:
			seen["%s/%d" % [zone.id, s]] = true
	assert_true(seen.has("plage/0") and not seen.has("plage/3"), "des cocotiers à la plage, pas de dattiers")
	assert_true(seen.has("riche/1") and not seen.has("riche/0"), "des palmiers royaux dans Les Hauts")
	for s in 4:
		assert_between(_triangles(Palms.mesh(s)), 200.0, 1250.0, "de près, espèce %d" % s)
		assert_between(_triangles(Palms.mesh(s, true)), 30.0, 120.0, "de loin, espèce %d" % s)


static func _triangles(mesh: Mesh) -> float:
	return mesh.get_faces().size() / 3.0


# --- Casse ---------------------------------------------------------------------------

func test_all_street_furniture_breaks() -> void:
	var stays := [&"poteau", &"perron", &"rampe", &"linge", &"herbes", &"serviette"]
	var b := _breakables()
	var kinds := {}
	for prop in _map().props:
		kinds[prop.kind] = true
	for kind: StringName in kinds:
		assert_true(Breakables.breaks(kind) or kind in stays, "%s ne casse pas" % kind)
		if Breakables.breaks(kind) and kind != &"fut":
			var piece := _prop(b, kind, Vector3(100, 0, 100))
			b.break_piece(piece, Vector3(0, 0, -12))
			assert_true(piece.broken and piece.wreck != null, "%s laisse une épave" % kind)
			b.restore_piece(piece)
			assert_true(not piece.broken and piece.wreck == null, "%s remis en place" % kind)


func test_bullets_break_small_things_only() -> void:
	var b := _breakables()
	var bin := _prop(b, &"poubelle", Vector3(0, 0, -5))
	var post := _prop(b, &"lampadaire", Vector3(0, 0, -7))
	var from := Vector3(0, 0.6, 0)
	assert_true(b.bullet_line(from, Vector3(0, 0.6, -20), null), "la balle touche la poubelle")
	assert_false(bin.broken, "une balle ne suffit pas")
	assert_false(b.bullet_line(from, Vector3(0, 0.6, -3), null), "un tir arrêté avant ne touche rien")
	b.bullet_line(from, Vector3(0, 0.6, -20), null)
	assert_true(bin.broken, "la deuxième l'envoie valser")
	for i in 30:
		b.bullet_line(from, Vector3(0, 0.6, -20), null, 2)
	assert_false(post.broken, "un lampadaire est à l'épreuve des balles")
	assert_false(b.bullet_line(Vector3(0, 9, 0), Vector3(0, 9, -20), null), "au-dessus : rien")


func test_a_bat_breaks_what_is_in_front() -> void:
	var b := _breakables()
	var front := _prop(b, &"glaciere", Vector3(0, 0, -1.2))
	var behind := _prop(b, &"glaciere", Vector3(0, 0, 1.2))
	assert_true(b.strike(Vector3.ZERO, Vector3.FORWARD, 1.8, null, 2))
	assert_true(front.broken, "devant : cassée")
	assert_false(behind.broken, "derrière : intacte")
	assert_false(b.strike(Vector3.ZERO, Vector3.FORWARD, 1.8, null, 2), "plus rien à casser")


func test_thrown_things_fly_and_land() -> void:
	_ground()
	var b := _breakables()
	var bin := _prop(b, &"poubelle", Vector3(0, 0, -5))
	b.break_piece(bin, Vector3(0, 0, -15))
	var top := 0.0
	for i in 5 * 60:
		await tree.physics_frame
		top = maxf(top, bin.wreck.global_position.y)
	assert_true(top > 0.8, "elle décolle (%.1f m)" % top)
	assert_true(bin.wreck.global_position.z < -9.0, "elle file dans le sens du choc")
	assert_true(b._flying.is_empty(), "elle finit par s'arrêter")
	assert_between(bin.wreck.global_position.y, 0.0, 0.7, "posée au sol")


func test_fuel_drums_chain() -> void:
	_ground()
	var b := _breakables()
	var first := _prop(b, &"fut", Vector3(0, 0, 0))
	var second := _prop(b, &"fut", Vector3(2.0, 0, 0))
	b.break_piece(first, Vector3(0, 0, -5))
	assert_false(second.broken)
	await physics_frames(40)
	assert_true(second.broken, "le voisin saute aussi")


func test_car_ploughs_through_a_parking_meter() -> void:
	_ground()
	var b := _breakables()
	var meter := _prop(b, &"parcmetre", Vector3(0, 0, -15))
	var car := await _launch(Vector3.ZERO, 12.0)
	await physics_frames(3 * 60)
	assert_true(meter.broken, "arraché")
	assert_true(car.linear_velocity.length() > 5.0 and car.global_position.z < -16.0, "la voiture continue")


# --- Palmiers -------------------------------------------------------------------------

func test_palm_stops_a_slow_car_and_falls_to_a_fast_one() -> void:
	_ground()
	var b := _breakables()
	var palm := _palm(b, Vector3(0, 0, -14))
	var car := await _launch(Vector3.ZERO, 7.0)
	await physics_frames(4 * 60)
	assert_false(palm.broken, "à 25 km/h, il tient")
	assert_true(car.global_position.z > -14.0, "la voiture s'arrête dessus")
	cleanup()
	_ground()
	b = _breakables()
	palm = _palm(b, Vector3(0, 0, -20))
	var fast := await _launch(Vector3.ZERO, 20.0)
	for i in 6 * 60:
		await tree.physics_frame
		if palm.broken and (palm.wreck as FallingPalm).landed:
			break
	assert_true(palm.broken, "à 70 km/h, il casse")
	var fallen := palm.wreck as FallingPalm
	assert_true(fallen.landed, "il est par terre")
	assert_true(fallen.angle > 1.2, "couché (%.2f rad)" % fallen.angle)
	assert_true(fallen.direction.z < -0.9, "dans le sens du choc")
	assert_true(fast.health < 1.0, "la voiture n'en sort pas neuve")
	b.restore_piece(palm)
	assert_false(palm.broken, "replanté de loin")


func test_heavier_vehicles_fell_palms_more_easily() -> void:
	assert_true(Breakables.palm_speed(3500.0) < Breakables.palm_speed(1200.0))
	assert_true(Breakables.palm_speed(150.0) > Breakables.palm_speed(1200.0), "à moto, on perd")


func test_falling_palm_dents_the_car_under_it() -> void:
	_ground()
	var b := _breakables()
	var palm := _palm(b, Vector3.ZERO)
	var under := Vehicle.create(load(SEDAN))
	under.position = Vector3(0, 0.3, -4.5)
	add_node(under)
	var aside := Vehicle.create(load(SEDAN))
	aside.position = Vector3(6, 0.3, -4.5)
	add_node(aside)
	await physics_frames(20)
	b.break_piece(palm, Vector3(0, 0, -6))
	await physics_frames(5 * 60)
	assert_true((palm.wreck as FallingPalm).landed)
	assert_true(under.health < 0.95, "le toit a pris (%.2f)" % under.health)
	assert_true(not under.dents.is_empty(), "cabossée")
	assert_almost(aside.health, 1.0, 0.001, "celle d'à côté n'a rien")


func test_palm_crushes_only_what_is_under() -> void:
	var a := Vector3(0, 0.4, 0)
	var c := Vector3(0, 0.4, -7)
	assert_true(FallingPalm._under(Vector3(0.3, 0, -4), a, c) < FallingPalm.CRUSH)
	assert_true(FallingPalm._under(Vector3(2.0, 0, -4), a, c) > FallingPalm.CRUSH)
	assert_true(FallingPalm._under(Vector3(0, 6, -4), a, c) > FallingPalm.CRUSH, "sur un toit : à l'abri")


# --- Carcasses -------------------------------------------------------------------------

func test_no_getting_into_an_exploded_car() -> void:
	_ground()
	var player := (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	add_node(player)
	var car := Vehicle.create(load(SEDAN))
	car.position = Vector3(2.0, 0.3, 0)
	add_node(car)
	await physics_frames(5)
	assert_true(player._can_take(car), "avant : elle peut monter")
	player.enter_vehicle(car)
	assert_true(player.vehicle == car)
	car.explode()
	assert_true(player.vehicle == null, "l'explosion l'éjecte")
	assert_false(player._can_take(car), "plus de bouton « Monter »")
	player.enter_vehicle(car)
	assert_true(player.vehicle == null and car.driver == null, "on ne monte pas dans une carcasse")


# --- Outils ---------------------------------------------------------------------------

func _ground() -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	body.add_child(shape)
	add_node(body)


func _breakables() -> Breakables:
	var b := Breakables.new()
	b.tracked = func() -> Vector3: return Vector3.ZERO
	add_node(b)
	return b


func _slot(b: Breakables, mesh: Mesh, collision: Array, xform: Transform3D) -> Array:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = 1
	mm.set_instance_transform(0, xform)
	var body := StaticBody3D.new()
	b.add_child(body)
	var shape := -1
	if not collision.is_empty():
		PhysicsServer3D.body_add_shape(body.get_rid(), (collision[0] as Shape3D).get_rid(), xform * Transform3D(Basis.IDENTITY, collision[1]))
		body.set_meta(&"shape", collision[0])
		shape = 0
	return [mm, 0, body.get_rid(), shape]


func _prop(b: Breakables, kind: StringName, at: Vector3) -> Breakables.Piece:
	var prop := IslandMap.Prop.new()
	prop.kind = kind
	prop.position = at
	return b.add_prop(prop, _slot(b, PropMeshes.mesh(kind), PropMeshes.collision(kind), Transform3D(Basis.IDENTITY, at)))


func _palm(b: Breakables, at: Vector3) -> Breakables.Piece:
	var trunk := CylinderShape3D.new()
	trunk.radius = 0.3
	trunk.height = 5.0
	var xform := Transform3D(Basis.IDENTITY, at)
	var slot := _slot(b, Palms.mesh(0), [trunk, Vector3(0, 2.5, 0)], xform)
	return b.add_palm([xform, 0, slot[0], null, 0, slot[2], slot[3]])


func _launch(at: Vector3, speed: float) -> Vehicle:
	var car := Vehicle.create(load(SEDAN))
	car.position = at + Vector3(0, 0.3, 0)
	add_node(car)
	await physics_frames(30)
	car.input_handbrake = false
	car.input_throttle = 0.15
	car.linear_velocity = Vector3(0, 0, -speed)
	return car
