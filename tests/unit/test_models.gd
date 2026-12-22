extends TestSuite
## Modèles Blender (`models/**/*.glb`, recopiés dans les MeshKit par BlenderModel) :
## ils existent, ont les cotes du jeu (le pont et les collisions restent faits dans
## le code) et laissent libres les places dont le jeu a besoin.

const CARGO := DocksBuilder.CARGO_MODEL
const MAFIA := SeasideBuilder.MAFIA_MODEL


func test_part_of_material_names() -> void:
	assert_eq(BlenderModel.part_of("lumiere_hublot"), BlenderModel.LIGHTS, "lumière")
	assert_eq(BlenderModel.part_of("Vitre_fumee"), BlenderModel.GLASS, "vitre")
	assert_eq(BlenderModel.part_of("coque"), BlenderModel.MAIN, "le reste")


func test_cargo_matches_the_ship_of_the_port() -> void:
	var box := BlenderModel.bounds(CARGO)
	assert_true(BlenderModel.triangle_count(CARGO) > 5000, "un modèle détaillé")
	assert_between(box.size.z, Docks.SHIP_LENGTH - 0.5, Docks.SHIP_LENGTH + 4.0, "longueur (bulbe compris)")
	assert_between(box.size.x, Docks.SHIP_BEAM - 0.2, Docks.SHIP_BEAM + 6.0, "largeur (ailerons compris)")
	assert_true(box.position.y < -3.0, "la quille sous l'eau")
	assert_true(box.end.y > Docks.SHIP_DECK + 15.0, "château, cheminée et mât radar")
	assert_true(box.position.z < -Docks.SHIP_LENGTH * 0.5, "la proue vers −Z")
	var lit := false
	for s: Dictionary in BlenderModel.surfaces_of(CARGO):
		if s["part"] == BlenderModel.LIGHTS:
			lit = true
	assert_true(lit, "des hublots qui s'allument la nuit")


func test_cargo_leaves_the_bays_and_the_gangway_free() -> void:
	# Rien au-dessus du pont dans les baies de conteneurs (sauf les ponts de
	# saisissage entre elles) ni à l'arrivée de la passerelle.
	var deck := Docks.SHIP_DECK
	var gangway_z := Docks.SHIP_LENGTH * 0.5 - 30.0 - 13.0
	var in_bays := 0
	var on_gangway := 0
	for s: Dictionary in BlenderModel.surfaces_of(CARGO):
		var verts: PackedVector3Array = s["verts"]
		for i in range(0, verts.size(), 3):
			var c := (verts[i] + verts[i + 1] + verts[i + 2]) / 3.0
			if c.y < deck + 0.2:
				continue
			if absf(c.x) < 5.0 and _in_bay(c.z):
				in_bays += 1
			if c.x > 6.4 and c.x < 8.0 and absf(c.z - gangway_z) < 1.0 and c.y < deck + 2.0:
				on_gangway += 1
	assert_eq(in_bays, 0, "les conteneurs ont leur place")
	assert_eq(on_gangway, 0, "la passerelle arrive sur le pont")


func _in_bay(z: float) -> bool:
	for bay: Vector2 in [Vector2(-30.0, -17.81), Vector2(-17.21, -5.02), Vector2(-4.42, 7.77), Vector2(8.37, 20.56)]:
		if z > bay.x + 0.3 and z < bay.y - 0.3:
			return true
	return false


func test_mafia_matches_the_yacht_and_keeps_the_pad_free() -> void:
	var box := BlenderModel.bounds(MAFIA)
	assert_between(box.size.z, Seaside.MAFIA_LENGTH - 0.5, Seaside.MAFIA_LENGTH + 1.5, "longueur")
	assert_between(box.size.x, Seaside.MAFIA_BEAM - 0.3, Seaside.MAFIA_BEAM + 0.6, "largeur")
	var pad := Vector2(0.0, Seaside.MAFIA_LENGTH * 0.5 - Seaside.MAFIA_PAD)
	var ladder := Vector2(Seaside.MAFIA_BEAM * 0.25, Seaside.MAFIA_LENGTH * 0.5)
	var on_pad := 0
	var at_ladder := 0
	for s: Dictionary in BlenderModel.surfaces_of(MAFIA):
		var verts: PackedVector3Array = s["verts"]
		for i in range(0, verts.size(), 3):
			var c := (verts[i] + verts[i + 1] + verts[i + 2]) / 3.0
			var flat := Vector2(c.x, c.z)
			# Au-dessus du pont, à moins de 5 m de haut : l'hélicoptère s'y pose.
			if c.y > Seaside.MAFIA_DECK + 0.05 and c.y < Seaside.MAFIA_DECK + 5.0 \
					and flat.distance_to(pad) < Helipads.YACHT_PAD_RADIUS:
				on_pad += 1
			if c.y > Seaside.MAFIA_DECK + 0.05 and flat.distance_to(ladder) < 0.8:
				at_ladder += 1
	assert_eq(on_pad, 0, "rien sur l'hélistation")
	assert_eq(at_ladder, 0, "on monte par l'échelle de poupe")


# --- Voitures (models/vehicles) ---------------------------------------------------------

func _cars() -> Array[VehicleData]:
	var out: Array[VehicleData] = []
	for data in VehicleCatalog.load_all():
		if not VehicleModel.model_path(data).is_empty():
			out.append(data)
	return out


func test_every_car_has_its_blender_model() -> void:
	var styles := {}
	for data in _cars():
		styles[data.body_style] = true
	for style: StringName in [&"sedan", &"taxi", &"wagon", &"sport", &"police", &"offroad", &"van", &"tow",
			&"moto", &"cross", &"scooter", &"quad", &"buggy", &"golfcart"]:
		assert_true(styles.has(style), "un modèle Blender : %s" % style)


## La fournée des années 80 : chaque silhouette a son modèle, roule quelque part, et
## toutes les voitures citées par les quartiers existent.
func test_classic_cars_have_a_model_and_a_district() -> void:
	var used := {}
	var dir := DirAccess.open("res://data/zones")
	for f: String in dir.get_files():
		if not f.ends_with(".tres"):
			continue
		var zone := load("res://data/zones/" + f) as ZoneData
		for key: Variant in zone.vehicle_weights:
			used[str(key)] = true
			assert_true(ResourceLoader.exists("res://data/vehicles/%s.tres" % key), "%s : %s existe" % [f, key])
	var shapes := {}
	for data in VehicleCatalog.load_all():
		if data.shape == &"":
			continue
		shapes[data.shape] = true
		var file := data.resource_path.get_file().get_basename()
		assert_true(FileAccess.file_exists(VehicleModel.model_path(data)), "%s a son modèle" % data.display_name)
		assert_true(used.has(file), "%s roule dans un quartier" % data.display_name)
	for shape: StringName in [&"bug", &"deuche", &"cuatro", &"mini", &"ds", &"hatch", &"combi", &"mehari", &"cabrio"]:
		assert_true(shapes.has(shape), "une voiture %s" % shape)


## Tous les modèles sont lus au chargement : une voiture d'un modèle jamais vu ne
## fige plus le jeu en apparaissant (relire un maillage attend le fil de rendu).
func test_vehicle_models_are_read_while_loading() -> void:
	var count := VehicleModel.preload_models()
	assert_true(count >= _cars().size(), "toutes les voitures au moins (%d)" % count)
	for data in _cars():
		assert_true(BlenderModel._cache.has(VehicleModel.model_path(data)), "%s : déjà lu" % data.display_name)


func test_car_models_keep_their_size() -> void:
	for data in _cars():
		if data.is_open():
			continue
		var box := BlenderModel.bounds(VehicleModel.model_path(data))
		var s := data.body_size
		assert_between(box.size.x, s.x - 0.05, s.x + 0.45, "%s : largeur (rétroviseurs compris)" % data.display_name)
		assert_between(box.size.z, s.z - 0.05, s.z + 1.6, "%s : longueur (pare-chocs, potence)" % data.display_name)
		assert_between(box.position.y, data.ground_clearance - 0.15, data.ground_clearance + 0.06, "%s : bas de caisse (bavettes comprises)" % data.display_name)
		assert_true(box.end.y >= data.ground_clearance + s.y + data.cabin_size.y - 0.05, "%s : le toit" % data.display_name)


func test_car_models_show_their_wheels() -> void:
	# Vu de profil, le flanc de chaque pneu n'est caché par aucun triangle
	# (quatre roues : voitures, quads, buggy, voiturette).
	for data in _cars():
		if data.two_wheels():
			continue
		var tris := _triangles(VehicleModel.model_path(data))
		var r := data.wheel_radius
		var center_y := VehicleModel.rest_ground(data) + r
		for side: float in [-1.0, 1.0]:
			var outer := side * (data.track_width * 0.5 + data.wheel_width * 0.5 + 0.005)
			for z0: float in [-data.wheelbase * 0.5, data.wheelbase * 0.5]:
				var hidden := 0
				for dy: float in [-0.6, -0.3, 0.0, 0.3, 0.6]:
					for dz: float in [-0.6, -0.3, 0.0, 0.3, 0.6]:
						var p := Vector3(outer, center_y + dy * r, z0 + dz * r)
						if _blocked(tris, p, p + Vector3(side * 3.0, 0.0, 0.0)):
							hidden += 1
				assert_eq(hidden, 0, "%s : roue (%+.0f, %.2f) visible de profil" % [data.display_name, side, z0])


func test_car_paint_follows_the_car() -> void:
	var data := load("res://data/vehicles/sedanita.tres") as VehicleData
	var red := VehicleModel.body_mesh(data, Color(0.9, 0.1, 0.1))
	var blue := VehicleModel.body_mesh(data, Color(0.1, 0.2, 0.9))
	assert_true(red != blue, "une carrosserie par couleur")
	assert_eq(red.get_surface_count(), 3, "peinture, feux, vitres")
	# (Sans écran, on ne relit pas les couleurs d'un maillage : on regarde le MeshKit.)
	var kit := MeshKit.new()
	BlenderModel.add(VehicleModel.model_path(data), Transform3D.IDENTITY, {BlenderModel.MAIN: kit}, Color(0.9, 0.1, 0.1))
	assert_true(kit.colors.has(Color(0.9, 0.1, 0.1)), "la peinture prend la couleur demandée")
	var dark := false
	for c: Color in kit.colors:
		if c.r < 0.12 and c.g < 0.12 and c.b < 0.14:
			dark = true
			break
	assert_true(dark, "le reste garde ses couleurs (le noir des passages de roue)")


static func _triangles(path: String) -> PackedVector3Array:
	var out := PackedVector3Array()
	for s: Dictionary in BlenderModel.surfaces_of(path):
		out.append_array(s["verts"])
	return out


static func _blocked(tris: PackedVector3Array, from: Vector3, to: Vector3) -> bool:
	for i in range(0, tris.size(), 3):
		if Geometry3D.segment_intersects_triangle(from, to, tris[i], tris[i + 1], tris[i + 2]) != null:
			return true
	return false


func test_open_vehicles_keep_their_seats() -> void:
	# Le pilote est posé par le jeu : la selle (ou le siège) est sous lui, rien
	# au-dessus de lui, et le guidon reste à portée de main.
	for data in _cars():
		if not data.is_open():
			continue
		var tris := _triangles(VehicleModel.model_path(data))
		var seat := VehicleModel.straddle_seat(data) if data.body_style not in [&"buggy", &"golfcart"] else VehicleModel.open_seat(data)
		assert_true(_blocked(tris, seat + Vector3(0, 0.3, 0), seat - Vector3(0, 0.12, 0)), "%s : une selle sous le pilote" % data.display_name)
		var head := seat + Vector3(0, 0.25, 0)
		var roof := 1.3 if data.body_style == &"golfcart" else 3.0
		assert_false(_blocked(tris, head, seat + Vector3(0, minf(roof, 1.05), 0)), "%s : rien dans le dos ni sur la tête du pilote" % data.display_name)
		var box := BlenderModel.bounds(VehicleModel.model_path(data))
		assert_between(box.size.z, data.wheelbase, data.body_size.z + 0.8, "%s : longueur" % data.display_name)
		assert_true(box.size.x <= data.track_width + data.wheel_width + 0.5, "%s : largeur" % data.display_name)


func test_boats_have_their_blender_models() -> void:
	for path in VehicleCatalog.BOAT_PATHS:
		var data := load(path) as VehicleData
		var model := VehicleModel.model_path(data)
		assert_false(model.is_empty(), "%s : un modèle Blender" % data.display_name)
		if model.is_empty():
			continue
		var box := BlenderModel.bounds(model)
		var s := data.body_size
		assert_between(box.size.z, s.z - 0.1, s.z + 1.2, "%s : longueur (plateforme, embases)" % data.display_name)
		assert_between(box.size.x, s.x - 0.1, s.x + 0.5, "%s : largeur (défenses)" % data.display_name)
		assert_almost(box.position.y, data.ground_clearance, 0.35, "%s : la quille (embases comprises)" % data.display_name)
		# Le pilote est posé par le jeu : un siège sous lui.
		var seat := BoatModel.seat(data)
		var tris := _triangles(model)
		assert_true(_blocked(tris, seat + Vector3(0, 0.3, 0), seat - Vector3(0, 0.15, 0)), "%s : un siège sous le pilote" % data.display_name)
		assert_true(_blocked(tris, Vector3(0, 0.5, 0), Vector3(0, -2.0, 0)), "%s : une coque sous la flottaison" % data.display_name)


func test_aircraft_have_their_blender_models() -> void:
	for path in VehicleCatalog.AIR_PATHS:
		var data := load(path) as VehicleData
		var model := VehicleModel.model_path(data)
		assert_false(model.is_empty(), "%s : un modèle Blender" % data.display_name)
		if model.is_empty():
			continue
		var tris := _triangles(model)
		var box := BlenderModel.bounds(model)
		var parts := {}
		for surface: Dictionary in BlenderModel.surfaces_of(model):
			parts[surface["part"]] = true
		assert_true(parts.has(BlenderModel.GLASS), "%s : une verrière" % data.display_name)
		assert_true(parts.has(BlenderModel.LIGHTS), "%s : des feux" % data.display_name)
		assert_almost(box.position.y, 0.0, 0.05, "%s : posé au sol (patins ou roues)" % data.display_name)
		if data.is_heli():
			var seat := HeliModel.seat(data)
			assert_true(_blocked(tris, seat + Vector3(0, 0.3, 0), seat - Vector3(0, 0.15, 0)), "%s : un siège sous la pilote" % data.display_name)
			# Le rotor tourne au-dessus de tout (sauf son mât) et le rotor de queue à côté de la dérive.
			# Le birotor : chaque disque passe au-dessus de ce qu'il survole.
			for hub in HeliModel.hubs(data):
				for step in 24:
					var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * step / 24.0)
					assert_false(_blocked(tris, hub + out * 0.5 + Vector3.UP * 0.12, hub + out * data.rotor_radius + Vector3.UP * 0.05),
							"%s : le rotor ne touche rien" % data.display_name)
			var top := 0.0
			for hub in HeliModel.hubs(data):
				top = maxf(top, hub.y)
			assert_true(box.end.y < top + 0.05, "%s : rien au-dessus du moyeu" % data.display_name)
			if HeliModel.has_tail_rotor(data):
				var tail := HeliModel.tail_rotor(data)
				var r := float(HeliModel.spec(data)["tail_radius"])
				for step in 12:
					var out := Vector3.UP.rotated(Vector3.RIGHT, TAU * step / 12.0)
					assert_false(_blocked(tris, tail + out * 0.25, tail + out * r), "%s : place pour le rotor de queue" % data.display_name)
		else:
			var seat := PlaneModel.seat(data)
			assert_true(_blocked(tris, seat + Vector3(0, 0.3, 0), seat - Vector3(0, 0.15, 0)), "%s : un siège sous la pilote" % data.display_name)
			assert_almost(box.size.x, data.wingspan, 0.3, "%s : envergure" % data.display_name)
			var spec := PlaneModel.spec(data)
			for hub: Vector3 in spec["props"]:
				for step in 12:
					var out := Vector3.UP.rotated(Vector3.BACK, TAU * step / 12.0)
					assert_false(_blocked(tris, hub + out * 0.3, hub + out * float(spec["prop_radius"])), "%s : l'hélice tourne librement" % data.display_name)
				assert_true(hub.y - float(spec["prop_radius"]) > 0.1, "%s : l'hélice ne touche pas le sol" % data.display_name)
			# Le modèle a bien quelque chose qui touche le sol là où sont ses roues.
			for wheel: Array in spec["wheels"]:
				var foot := Vector3(wheel[0], wheel[2], wheel[1])
				assert_true(_blocked(tris, foot + Vector3(0.013, 0.7, 0.017), foot + Vector3(0.013, -0.12, 0.017)), "%s : une roue ou un flotteur en %s" % [data.display_name, foot])
