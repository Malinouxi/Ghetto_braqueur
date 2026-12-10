extends TestSuite
## Modèles des véhicules : les roues se voient (passages de roue dans la
## carrosserie), et la caisse ne les traverse pas. Seulement les modèles à
## caisse découpée (pas les deux-roues, le quad ni le buggy).


func test_wheels_are_not_hidden_by_the_body() -> void:
	for data in _bodied():
		var parts := VehicleModel.body_parts(data)
		var r := data.wheel_radius
		var ground := VehicleModel.rest_ground(data)
		for wheel in _wheel_boxes(data):
			for part: Array in parts:
				var box: AABB = part[0]
				if not box.intersects(wheel.grow(-0.01)):
					continue
				# Seul un bossage d'aile peut coiffer le haut du pneu, et il le couvre
				# alors entièrement (vu de dessus, rien ne dépasse).
				assert_eq(part[1], &"bossage", "%s : la caisse ne traverse pas la roue %s" % [data.display_name, wheel])
				assert_true(box.position.x <= wheel.position.x + 0.001 and box.end.x >= wheel.end.x - 0.001, "%s : le bossage couvre la largeur du pneu" % data.display_name)
				assert_true(box.end.y > wheel.end.y, "%s : le bossage passe au-dessus du pneu" % data.display_name)
		# Vu de profil (de chaque côté), le flanc du pneu n'est caché par rien.
		for side: float in [-1.0, 1.0]:
			var outer := side * (data.track_width * 0.5 + data.wheel_width * 0.5)
			for z0: float in [-data.wheelbase * 0.5, data.wheelbase * 0.5]:
				var hidden := 0
				var samples := 0
				for dy: float in [-0.6, -0.3, 0.0, 0.3, 0.6]:
					for dz: float in [-0.6, -0.3, 0.0, 0.3, 0.6]:
						samples += 1
						var p := Vector3(outer, ground + r + dy * r, z0 + dz * r)
						for part: Array in parts:
							var box: AABB = part[0]
							if box.intersects_segment(p, p + Vector3(side * 3.0, 0.0, 0.0)):
								hidden += 1
								break
				assert_eq(hidden, 0, "%s : flanc de la roue (%+.0f, %.2f) visible de profil (%d/%d points cachés)" % [data.display_name, side, z0, hidden, samples])


func test_fenders_cover_the_wheels() -> void:
	for data in _bodied():
		var wheel_top := VehicleModel.wheel_top(data)
		# L'ouverture montre au moins 90 % de la hauteur du pneu.
		var shown := VehicleModel.arch_top(data) - VehicleModel.rest_ground(data)
		assert_true(shown >= data.wheel_radius * 2.0 * 0.9, "%s : on voit presque toute la roue (%.2f m)" % [data.display_name, shown])
		assert_true(VehicleModel.fender_top(data) > wheel_top, "%s : l'aile passe au-dessus du pneu" % data.display_name)
		assert_true(VehicleModel.fender_top(data) >= data.ground_clearance + data.body_size.y, "%s : aile au moins au niveau du capot" % data.display_name)
		# Suspension écrasée : la roue affichée reste sous l'aile.
		assert_true(VehicleModel.max_wheel_center(data) + data.wheel_radius < VehicleModel.fender_top(data), "%s : roue sous l'aile" % data.display_name)
		assert_true(VehicleModel.max_wheel_center(data) >= VehicleModel.rest_ground(data) + data.wheel_radius, "%s : la roue peut rester à sa place au repos" % data.display_name)


func test_body_keeps_its_outline() -> void:
	# Même découpée, la caisse garde sa longueur, sa largeur et sa hauteur.
	for data in _bodied():
		var bounds := AABB()
		var first := true
		for part: Array in VehicleModel.body_parts(data):
			bounds = part[0] if first else bounds.merge(part[0])
			first = false
		var s := data.body_size
		assert_almost(bounds.size.x, s.x, 0.02, "%s : largeur" % data.display_name)
		assert_almost(bounds.size.z, s.z, 0.02, "%s : longueur" % data.display_name)
		assert_almost(bounds.position.y, data.ground_clearance, 0.01, "%s : bas de caisse" % data.display_name)


func test_open_vehicles_skip_the_cut_body() -> void:
	var styles := {}
	for data in _bodied():
		styles[data.body_style] = true
	assert_true(styles.has(&"sedan") and styles.has(&"golfcart"), "voitures et voiturette")
	for style: StringName in [&"moto", &"cross", &"scooter", &"quad", &"buggy"]:
		assert_false(styles.has(style), "%s : son propre modèle" % style)


## Les véhicules dont le modèle utilise la caisse découpée.
static func _bodied() -> Array[VehicleData]:
	var out: Array[VehicleData] = []
	for data in VehicleCatalog.load_all():
		if VehicleModel.uses_body_parts(data):
			out.append(data)
	return out


## Boîtes des 4 roues au repos.
static func _wheel_boxes(data: VehicleData) -> Array[AABB]:
	var out: Array[AABB] = []
	var r := data.wheel_radius
	var w := data.wheel_width
	var y := VehicleModel.rest_ground(data) + r
	for x: float in [-data.track_width * 0.5, data.track_width * 0.5]:
		for z: float in [-data.wheelbase * 0.5, data.wheelbase * 0.5]:
			out.append(AABB(Vector3(x - w * 0.5, y - r, z - r), Vector3(w, r * 2.0, r * 2.0)))
	return out
