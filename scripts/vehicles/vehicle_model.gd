class_name VehicleModel
extends RefCounted
## Modèles provisoires des véhicules, construits en boîtes low-poly « années 80 ».
##
## Ils seront remplacés par de vrais modèles 3D ; le reste du code n'en dépend pas.

const GLASS_SHADER := preload("res://shaders/glass.gdshader")
const SIREN_SHADER := preload("res://shaders/siren.gdshader")

static var _puff: GradientTexture2D
static var _glass_material: ShaderMaterial
## Maillages déjà construits (partagés entre les voitures identiques).
static var _meshes := {}

const DARK := Color(0.08, 0.08, 0.1)
## Bande bleue de la police.
const POLICE_BLUE := Color(0.15, 0.3, 0.75)
const TRIM := Color(0.25, 0.25, 0.27)
const GLASS := Color(0.12, 0.16, 0.22)
const CHROME := Color(0.8, 0.8, 0.82, BlenderModel.CHROME)
const WOOD := Color(0.45, 0.27, 0.12)
const HEADLIGHT := Color(1.0, 0.95, 0.75)
const TAILLIGHT := Color(0.9, 0.08, 0.05)
const TIRE := Color(0.07, 0.07, 0.08)
const RIM := Color(0.7, 0.7, 0.72, BlenderModel.CHROME)
const AMBER := Color(1.0, 0.55, 0.05)
## Potence de la dépanneuse.
const BOOM := Color(0.16, 0.16, 0.17)

## Dépanneuse : la traverse du bras de levage est à TOW_ARM m derrière la
## caisse, à TOW_LOW m du sol replié, et monte de TOW_RAISE m pour remorquer.
const TOW_ARM := 1.05
const TOW_LOW := 0.3
const TOW_RAISE := 0.36
## Les berceaux des roues remorquées, derrière la traverse.
const TOW_CRADLE := 0.85
## Camionnette : longueur de la cabine vitrée (le reste est la caisse).
const VAN_CAB := 1.2
## Moto : haut de la selle au-dessus du sol (le pilote est assis dessus).
const MOTO_SEAT := 0.86
## Hauts des selles et sièges des autres engins ouverts (au-dessus du sol).
const CROSS_SEAT := 0.95
const SCOOTER_SEAT := 0.8
const QUAD_SEAT := 0.88
## Haut du mât du gyrophare d'un quad de police (au-dessus du sol).
const QUAD_MAST := 1.3
const BUGGY_SEAT := 0.62
const CART_SEAT := 0.72
## Plastiques des engins de loisir.
const CREAM := Color(0.93, 0.9, 0.82)
const SEAT_RED := Color(0.55, 0.1, 0.08)


## Carrosserie complète en un seul maillage (trois surfaces : peinture, feux
## lumineux, vitres teintées), soit trois appels de dessin par voiture.
## `paint` remplace la couleur des données (voitures garées variées).
static func build(data: VehicleData, paint := Color(-1, 0, 0)) -> Node3D:
	var instance := MeshInstance3D.new()
	instance.name = "Modele"
	instance.mesh = body_mesh(data, paint)
	if (data.is_police() or data.is_emergency()) and not data.is_aircraft():
		instance.add_child(_light_bar(data))
		_service_lettering(instance, data)
		if data.body_style == &"police":
			_police_lettering(instance, data)
	elif data.body_style == &"tow":
		instance.add_child(_tow_lift(data))
		_tow_lettering(instance, data)
	elif data.body_style == &"garbage":
		instance.add_child(_garbage_hopper(data))
		_service_lettering(instance, data)
	elif data.body_style == &"mixer":
		instance.add_child(_mixer_drum(data))
		_service_lettering(instance, data)
	return instance


## Carrosserie peinte (maillage partagé entre les voitures identiques).
static func body_mesh(data: VehicleData, paint := Color(-1, 0, 0)) -> ArrayMesh:
	var color := data.body_color if paint.r < 0.0 else paint
	var key := "%s/%s" % [data.resource_path if data.resource_path else str(data.get_instance_id()), color.to_html()]
	if not _meshes.has(key):
		# L'alpha dit la matière : la peinture est laquée (BlenderModel.finish_of).
		_meshes[key] = _build_body_mesh(data, Color(color, BlenderModel.LACQUER))
	return _meshes[key]


## Lit d'avance les modèles Blender de tous les véhicules (sous l'écran de
## chargement). Relire un maillage importé attend le fil de rendu : la première
## voiture d'un modèle jamais vu figeait le jeu (430 ms sous lavapipe, quand la
## circulation en faisait apparaître une devant le musée). Renvoie le nombre de
## modèles lus.
static func preload_models() -> int:
	var paths: Array[String] = VehicleCatalog.debug_paths()
	var count := 0
	for path in paths:
		var data := load(path) as VehicleData
		if data == null:
			continue
		var model := model_path(data)
		if model.is_empty():
			continue
		BlenderModel.prepare(model)
		count += 1
	return count


## Modèle Blender du véhicule (`models/vehicles/<nom du .tres>.glb`), ou "" s'il
## n'en a pas (il est alors construit ici, en boîtes).
static func model_path(data: VehicleData) -> String:
	if data.resource_path.is_empty():
		return ""
	var folder := "boats" if data.is_boat() else ("aircraft" if data.is_aircraft() else "vehicles")
	var path := "res://models/%s/%s.glb" % [folder, data.resource_path.get_file().get_basename()]
	return path if BlenderModel.exists(path) else ""


## Rampe de gyrophares sur le toit (voir Vehicle.set_siren).
static func _light_bar(data: VehicleData) -> MeshInstance3D:
	var key := "gyrophare/%.2f" % data.cabin_size.x
	if not _meshes.has(key):
		var kit := MeshKit.new()
		var w := data.cabin_size.x * 0.78
		for side: float in [-1.0, 1.0]:
			kit.add_box(Vector3(w * 0.5 - 0.02, 0.13, 0.26), _at(side * w * 0.25, 0.0, 0.0), Color(1, 1, 1))
		var material := ShaderMaterial.new()
		material.shader = SIREN_SHADER
		_meshes[key] = kit.commit(material)
	var bar := MeshInstance3D.new()
	bar.name = "Gyrophare"
	bar.mesh = _meshes[key]
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var roof := data.ground_clearance + data.body_size.y + data.cabin_size.y
	bar.position = Vector3(0.0, roof + 0.11, data.cabin_offset_z - 0.1)
	if data.is_boat():
		bar.position = BoatModel.light_bar_position(data)
	elif data.body_style == &"quad":
		# Le quad de la plage : en haut du mât, au-dessus du porte-bagages.
		bar.position = Vector3(0.0, rest_ground(data) + QUAD_MAST + 0.06, data.wheelbase * 0.5 + 0.05)
	return bar


static func _build_body_mesh(data: VehicleData, paint: Color) -> ArrayMesh:
	var kit := MeshKit.new()
	var lights := MeshKit.new()
	var glass := MeshKit.new()
	# Modèle fait dans Blender (models/vehicles|boats|aircraft/<fichier>.glb), s'il existe.
	var model := model_path(data)
	if not model.is_empty() and BlenderModel.add(model, Transform3D.IDENTITY,
			{BlenderModel.MAIN: kit, BlenderModel.LIGHTS: lights, BlenderModel.GLASS: glass}, paint):
		var blender_mesh := kit.commit(MeshKit.vehicle_material(0.55))
		blender_mesh = lights.commit(MeshKit.vehicle_material(0.4, true), blender_mesh)
		return glass.commit(glass_material(), blender_mesh)
	if data.is_boat():
		return BoatModel.build_mesh(data, paint)
	if data.is_aircraft():
		# Pas de repli : leur cellule n'existe que dans Blender (aircraft.py).
		push_warning("Pas de modèle pour l'aéronef %s" % data.display_name)
		return ArrayMesh.new()
	match data.body_style:
		&"moto":
			return _build_moto_mesh(data, paint)
		&"cross":
			return _build_cross_mesh(data, paint)
		&"scooter":
			return _build_scooter_mesh(data, paint)
		&"quad":
			return _build_quad_mesh(data, paint)
		&"buggy":
			return _build_buggy_mesh(data, paint)
		&"golfcart":
			return _build_cart_mesh(data, paint)
	var s := data.body_size
	var bottom := data.ground_clearance
	var body_y := bottom + s.y * 0.5
	var cabin := data.cabin_size
	var cz := data.cabin_offset_z
	# Caisse découpée autour des roues (passages de roue) : on voit les roues.
	for part: Array in body_parts(data):
		var box: AABB = part[0]
		if part[1] == &"bossage":
			_add_bulge(kit, box, paint)
		else:
			kit.add_box(box.size, _at(box.get_center().x, box.get_center().y, box.get_center().z), DARK if part[1] == &"sombre" else paint)
	if data.body_style == &"van" or data.body_style == &"ambulance":
		_add_van_cabin(kit, glass, data, paint)
	else:
		_add_cabin(kit, glass, data, paint)
	# Pare-chocs.
	var bumper_y := bottom + 0.12
	var bumper := CHROME if data.wealth_tier >= 1 else TRIM
	kit.add_box(Vector3(s.x * 1.01, 0.16, 0.14), _at(0, bumper_y, -s.z * 0.5 - 0.04), bumper)
	kit.add_box(Vector3(s.x * 1.01, 0.16, 0.14), _at(0, bumper_y, s.z * 0.5 + 0.04), bumper)
	# Phares et feux (surface lumineuse à part).
	var light_y := bottom + s.y * 0.6
	for side: float in [-1.0, 1.0]:
		lights.add_box(Vector3(0.36, 0.12, 0.04), _at(side * (s.x * 0.5 - 0.28), light_y, -s.z * 0.5 - 0.01), HEADLIGHT)
		lights.add_box(Vector3(0.36, 0.12, 0.04), _at(side * (s.x * 0.5 - 0.28), light_y, s.z * 0.5 + 0.01), TAILLIGHT)

	match data.body_style:
		&"wagon":
			# Panneaux en faux bois sur les flancs (entre les roues), comme il se doit.
			var wood := data.wheelbase - 2.0 * arch_half_length(data) - 0.1
			for side: float in [-1.0, 1.0]:
				kit.add_box(Vector3(0.03, s.y * 0.45, wood), _at(side * (s.x * 0.5 + 0.01), body_y, 0.0), WOOD)
			kit.add_box(Vector3(cabin.x * 0.9, 0.05, cabin.z * 0.8), _at(0, bottom + s.y + cabin.y + 0.05, cz), CHROME)
		&"sport":
			# Aileron arrière et phares escamotables.
			kit.add_box(Vector3(s.x * 0.95, 0.05, 0.35), _at(0, bottom + s.y + 0.22, s.z * 0.5 - 0.2), paint)
			for side: float in [-1.0, 1.0]:
				kit.add_box(Vector3(0.06, 0.2, 0.06), _at(side * s.x * 0.35, bottom + s.y + 0.1, s.z * 0.5 - 0.2), DARK)
				kit.add_box(Vector3(0.4, 0.05, 0.3), _at(side * (s.x * 0.5 - 0.3), bottom + s.y + 0.02, -s.z * 0.5 + 0.35), DARK)
		&"police":
			# Noir et blanc : capot, coffre et bas de caisse noirs, bande bleue
			# sur les portières, pare-buffle et socle de la rampe de gyrophares.
			var hood_end := cz - cabin.z * 0.5
			var trunk_start := cz + cabin.z * 0.5
			var top := bottom + s.y
			kit.add_box(Vector3(s.x + 0.01, 0.03, hood_end + s.z * 0.5), _at(0, top + 0.005, (hood_end - s.z * 0.5) * 0.5), DARK)
			kit.add_box(Vector3(s.x + 0.01, 0.03, s.z * 0.5 - trunk_start), _at(0, top + 0.005, (trunk_start + s.z * 0.5) * 0.5), DARK)
			var doors := data.wheelbase - 2.0 * arch_half_length(data) - 0.1
			for side: float in [-1.0, 1.0]:
				kit.add_box(Vector3(0.03, s.y * 0.3, doors), _at(side * (s.x * 0.5 + 0.01), bottom + s.y * 0.15, 0.0), DARK)
				kit.add_box(Vector3(0.03, 0.12, doors), _at(side * (s.x * 0.5 + 0.012), body_y + 0.08, 0.0), POLICE_BLUE)
			kit.add_box(Vector3(s.x * 0.7, 0.3, 0.12), _at(0, bottom + 0.2, -s.z * 0.5 - 0.16), DARK)
			kit.add_box(Vector3(cabin.x * 0.8, 0.05, 0.3), _at(0, bottom + s.y + cabin.y + 0.025, cz - 0.1), DARK)
		&"taxi":
			# Jaune taxi : damier noir et blanc sur les portières, enseigne
			# « TAXI » allumée sur le toit (la nuit).
			var doors := data.wheelbase - 2.0 * arch_half_length(data) - 0.1
			var squares := 8
			for side: float in [-1.0, 1.0]:
				for k in squares:
					for row in 2:
						var white := (k + row) % 2 == 0
						kit.add_box(Vector3(0.03, 0.07, doors / squares), _at(side * (s.x * 0.5 + 0.012), body_y + 0.02 + row * 0.07, -doors * 0.5 + (k + 0.5) * doors / squares), Color(0.95, 0.95, 0.93) if white else DARK)
			var roof := bottom + s.y + cabin.y
			kit.add_box(Vector3(0.62, 0.04, 0.26), _at(0, roof + 0.02, cz), DARK)
			lights.add_box(Vector3(0.56, 0.17, 0.2), _at(0, roof + 0.125, cz), Color(1.0, 0.92, 0.55))
		&"offroad":
			# Arceau et roue de secours.
			kit.add_box(Vector3(cabin.x * 0.95, 0.06, cabin.z * 0.9), _at(0, bottom + s.y + cabin.y + 0.08, cz), DARK)
			var spare := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, body_y + 0.1, s.z * 0.5 + data.wheel_width * 0.5 + 0.02))
			kit.add_cylinder(data.wheel_radius, data.wheel_radius, data.wheel_width, 12, spare, TIRE)
		&"van":
			# Galerie sur le toit et marchepied arrière.
			var roof := bottom + s.y + cabin.y
			for side: float in [-1.0, 1.0]:
				kit.add_box(Vector3(0.05, 0.05, cabin.z * 0.7), _at(side * cabin.x * 0.42, roof + 0.1, cz + 0.2), TRIM)
				for k in 3:
					kit.add_box(Vector3(0.04, 0.1, 0.04), _at(side * cabin.x * 0.42, roof + 0.05, cz + 0.2 + (k - 1) * cabin.z * 0.32), TRIM)
			for k in 4:
				kit.add_box(Vector3(cabin.x * 0.84, 0.035, 0.04), _at(0, roof + 0.13, cz + 0.2 + (k - 1.5) * cabin.z * 0.22), TRIM)
			kit.add_box(Vector3(s.x * 0.5, 0.05, 0.22), _at(0, bottom + 0.06, s.z * 0.5 + 0.12), DARK)
		&"tow":
			_add_tow_body(kit, lights, data, paint)
		&"garbage":
			_add_garbage_body(kit, lights, data, paint)
		&"fire":
			_add_fire_body(kit, lights, data, paint)
		&"ambulance":
			_add_ambulance_body(kit, lights, data, paint)
		&"mixer":
			_add_mixer_body(kit, lights, data, paint)
	var mesh := kit.commit(MeshKit.vehicle_material(0.55))
	mesh = lights.commit(MeshKit.vehicle_material(0.4, true), mesh)
	return glass.commit(glass_material(), mesh)


## Dépanneuse : coffres à outils, potence (montants, flèche, câble, crochet),
## treuil, échappement vertical, pare-buffle et rampe de feux orange.
static func _add_tow_body(kit: MeshKit, lights: MeshKit, data: VehicleData, paint: Color) -> void:
	var s := data.body_size
	var cabin := data.cabin_size
	var cz := data.cabin_offset_z
	var top := data.ground_clearance + s.y
	var bed := cz + cabin.z * 0.5
	var rear := s.z * 0.5
	var length := rear - bed - 0.15
	for side: float in [-1.0, 1.0]:
		kit.add_box(Vector3(0.42, 0.5, length), _at(side * (s.x * 0.5 - 0.21), top + 0.25, bed + 0.15 + length * 0.5), paint)
		kit.add_box(Vector3(0.44, 0.03, length + 0.02), _at(side * (s.x * 0.5 - 0.21), top + 0.51, bed + 0.15 + length * 0.5), TRIM)
		# Poignées des coffres.
		for k in 2:
			kit.add_box(Vector3(0.02, 0.04, 0.2), _at(side * (s.x * 0.5 + 0.005), top + 0.38, bed + 0.15 + length * (0.28 + k * 0.45)), CHROME)
	# Potence : deux montants qui partent du plateau et se rejoignent en haut.
	var head := Vector3(0, top + 1.55, rear - 0.4)
	for side: float in [-1.0, 1.0]:
		_beam(kit, Vector3(side * 0.5, top, bed + 0.35), head + Vector3(side * 0.09, 0, 0), 0.13, BOOM)
		_beam(kit, Vector3(side * 0.55, top, rear - 0.2), head + Vector3(side * 0.09, -0.1, 0), 0.1, BOOM)
	var tip := Vector3(0, top + 1.25, rear + 0.6)
	_beam(kit, head + Vector3(0, 0.05, -0.1), tip, 0.15, paint)
	kit.add_cylinder(0.09, 0.09, 0.2, 8, Transform3D(Basis(Vector3.BACK, PI * 0.5), tip), DARK)
	# Câble et crochet.
	var hook := Vector3(0, top + 0.35, rear + 0.62)
	_beam(kit, tip, hook, 0.025, DARK)
	kit.add_box(Vector3(0.05, 0.18, 0.05), _at(hook.x, hook.y - 0.09, hook.z), CHROME)
	kit.add_box(Vector3(0.05, 0.05, 0.14), _at(hook.x, hook.y - 0.18, hook.z - 0.05), CHROME)
	# Treuil au pied de la potence.
	kit.add_cylinder(0.15, 0.15, 0.75, 10, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, top + 0.18, bed + 0.55)), DARK, true, TRIM)
	# Échappement vertical chromé derrière la cabine.
	kit.add_cylinder(0.06, 0.06, 1.35, 8, _at(s.x * 0.5 - 0.1, top + 0.7, bed + 0.1), CHROME)
	# Pare-buffle.
	kit.add_box(Vector3(s.x * 0.78, 0.34, 0.08), _at(0, data.ground_clearance + 0.24, -s.z * 0.5 - 0.16), CHROME)
	for side: float in [-1.0, 1.0]:
		kit.add_box(Vector3(0.06, 0.5, 0.06), _at(side * s.x * 0.3, data.ground_clearance + 0.3, -s.z * 0.5 - 0.16), CHROME)
	# Rampe de feux orange sur le toit (ils brillent la nuit).
	var roof := top + cabin.y
	kit.add_box(Vector3(cabin.x * 0.86, 0.06, 0.3), _at(0, roof + 0.03, cz - 0.15), DARK)
	for k in 3:
		lights.add_box(Vector3(0.38, 0.13, 0.22), _at((k - 1) * 0.52, roof + 0.125, cz - 0.15), AMBER)


## Camion poubelle : caisse de la benne derrière la cabine, nervures, bande
## orange fluo, marchepieds et poignées des éboueurs à l'arrière, gyrophare
## orange. La trémie arrière est un nœud à part (`_garbage_hopper`).
static func _add_garbage_body(kit: MeshKit, lights: MeshKit, data: VehicleData, paint: Color) -> void:
	var s := data.body_size
	var cabin := data.cabin_size
	var cz := data.cabin_offset_z
	var top := data.ground_clearance + s.y
	var front := cz + cabin.z * 0.5 + 0.12
	var rear := s.z * 0.5 - GARBAGE_HOPPER_DEPTH
	var length := rear - front
	var box_h := GARBAGE_BOX_HEIGHT
	kit.add_box(Vector3(s.x, box_h, length), _at(0, top + box_h * 0.5, front + length * 0.5), paint)
	kit.add_box(Vector3(s.x - 0.2, 0.12, length - 0.2), _at(0, top + box_h + 0.06, front + length * 0.5), paint.darkened(0.15))
	var ribs := 5
	for k in ribs:
		var z := front + 0.3 + (length - 0.6) * k / (ribs - 1)
		for side: float in [-1.0, 1.0]:
			kit.add_box(Vector3(0.05, box_h - 0.1, 0.1), _at(side * (s.x * 0.5 + 0.025), top + box_h * 0.5, z), paint.darkened(0.25))
	for side: float in [-1.0, 1.0]:
		kit.add_box(Vector3(0.03, 0.16, length), _at(side * (s.x * 0.5 + 0.04), top + 0.55, front + length * 0.5), Color(1.0, 0.5, 0.05))
	# Marchepieds et poignées des éboueurs, de part et d'autre de la trémie.
	for side: float in [-1.0, 1.0]:
		var step := garbage_step(data, side)
		kit.add_box(Vector3(0.42, 0.05, 0.34), _at(step.x, step.y - 0.025, step.z), METAL_GRATE)
		kit.add_box(Vector3(0.04, 0.4, 0.04), _at(step.x, step.y - 0.2, step.z - 0.15), TRIM)
		_beam(kit, Vector3(step.x, step.y + 1.0, s.z * 0.5 - 0.05), Vector3(step.x, step.y + 1.55, s.z * 0.5 - 0.05), 0.04, CHROME)
	# Échappement vertical et gyrophare orange.
	kit.add_cylinder(0.06, 0.06, 1.4, 8, _at(s.x * 0.5 - 0.12, top + 0.7, front - 0.06), CHROME)
	var roof := top + cabin.y
	kit.add_box(Vector3(0.4, 0.06, 0.3), _at(0, roof + 0.03, cz), DARK)
	lights.add_box(Vector3(0.26, 0.16, 0.22), _at(0, roof + 0.14, cz), AMBER)


## Bétonnière (Cabines 4/6) : longerons, berceaux de la toupie, réservoir
## d'eau derrière la cabine, goulotte et échelle à l'arrière, gyrophare
## orange. La toupie est un nœud à part qui tourne (`_mixer_drum`).
static func _add_mixer_body(kit: MeshKit, lights: MeshKit, data: VehicleData, paint: Color) -> void:
	var s := data.body_size
	var cabin := data.cabin_size
	var cz := data.cabin_offset_z
	var top := data.ground_clearance + s.y
	var front := cz + cabin.z * 0.5 + 0.1
	var rear := s.z * 0.5
	# Réservoir d'eau (cylindre couché en travers) derrière la cabine.
	kit.add_cylinder(0.32, 0.32, s.x * 0.8, 10, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, top + 0.38, front + 0.25)), CHROME)
	# Berceaux : un pylône à l'avant, deux montants à l'arrière.
	var pivot := mixer_drum_pivot(data)
	kit.add_box(Vector3(0.5, pivot.y - top - 0.6, 0.4), _at(0, (top + pivot.y - 0.6) * 0.5, front + 0.75), DARK)
	for side: float in [-1.0, 1.0]:
		# Sous la gueule de la toupie (qui monte vers l'arrière) : ils la portent.
		_beam(kit, Vector3(side * 0.75, top, rear - 0.55), Vector3(side * 0.35, pivot.y - 0.2, rear - 0.75), 0.12, DARK)
		# Longerons apparents sous la toupie.
		kit.add_box(Vector3(0.14, 0.18, rear - front), _at(side * 0.55, top + 0.09, (front + rear) * 0.5), DARK)
	# Goulotte de déversement, inclinée vers l'arrière.
	_beam(kit, Vector3(0, pivot.y + 0.1, rear - 0.2), Vector3(0, top + 0.35, rear + 0.75), 0.28, paint.darkened(0.2))
	kit.add_box(Vector3(0.55, 0.35, 0.3), _at(0, pivot.y + 0.35, rear - 0.25), paint.darkened(0.1))
	# Échelle sur le côté droit de l'arrière.
	for side: float in [-1.0, 1.0]:
		_beam(kit, Vector3(s.x * 0.5 - 0.05 + side * 0.15, top, rear - 0.05), Vector3(s.x * 0.5 - 0.05 + side * 0.15, pivot.y + 0.9, rear - 0.45), 0.04, CHROME)
	for k in 6:
		var t := (k + 0.5) / 6.0
		var y := lerpf(top, pivot.y + 0.9, t)
		var z := lerpf(rear - 0.05, rear - 0.45, t)
		kit.add_box(Vector3(0.3, 0.03, 0.03), _at(s.x * 0.5 - 0.05, y, z), CHROME)
	# Garde-boue arrière et gyrophare orange.
	for side: float in [-1.0, 1.0]:
		kit.add_box(Vector3(0.5, 0.04, 0.9), _at(side * (s.x * 0.5 - 0.25), top + 0.02, data.wheelbase * 0.5), DARK)
	var roof := top + cabin.y
	kit.add_box(Vector3(0.4, 0.06, 0.3), _at(0, roof + 0.03, cz), DARK)
	lights.add_box(Vector3(0.26, 0.16, 0.22), _at(0, roof + 0.14, cz), AMBER)


## Toupie : rayon, longueur, inclinaison (l'arrière plus haut) et couleurs.
const MIXER_RADIUS := 1.0
const MIXER_LENGTH := 3.6
const MIXER_TILT := 0.13
const MIXER_DRUM_COLOR := Color(0.93, 0.92, 0.88)
const MIXER_STRIPE := Color(0.9, 0.3, 0.08)


## Centre de la toupie, repère du véhicule.
static func mixer_drum_pivot(data: VehicleData) -> Vector3:
	var top := data.ground_clearance + data.body_size.y
	var front := data.cabin_offset_z + data.cabin_size.z * 0.5 + 0.1
	return Vector3(0.0, top + MIXER_RADIUS + 0.25, front + 0.35 + MIXER_LENGTH * 0.5)


## La toupie (nœud qui tourne sur son axe : MixerDrum), ogive vers l'avant,
## gueule vers l'arrière, rayures en spirale qu'on voit tourner.
static func _mixer_drum(data: VehicleData) -> MeshInstance3D:
	var key := "toupie"
	if not _meshes.has(key):
		var kit := MeshKit.new()
		var along := Basis(Vector3.RIGHT, PI * 0.5)
		var r := MIXER_RADIUS
		var half := MIXER_LENGTH * 0.5
		var cone_front := 0.9
		var cone_rear := 1.2
		var mid := MIXER_LENGTH - cone_front - cone_rear
		var mid_z := -half + cone_front + mid * 0.5
		kit.add_cylinder(r, r, mid, 14, Transform3D(along, Vector3(0, 0, mid_z)), MIXER_DRUM_COLOR)
		kit.add_cylinder(r * 0.45, r, cone_front, 14, Transform3D(along, Vector3(0, 0, -half + cone_front * 0.5)), MIXER_DRUM_COLOR)
		kit.add_cylinder(r, r * 0.42, cone_rear, 14, Transform3D(along, Vector3(0, 0, half - cone_rear * 0.5)), MIXER_DRUM_COLOR.darkened(0.05))
		kit.add_cylinder(r * 0.44, r * 0.44, 0.08, 12, Transform3D(along, Vector3(0, 0, half + 0.02)), DARK)
		# Rayures en spirale sur le cylindre.
		for k in 4:
			var a := TAU * k / 4.0
			# Le X de la bande vers l'extérieur, penchée autour de ce rayon.
			var stripe := Basis(Vector3.BACK, a) * Basis(Vector3.RIGHT, 0.45)
			kit.add_box(Vector3(0.05, 0.22, mid * 1.05), Transform3D(stripe, Vector3(cos(a), sin(a), 0.0) * (r + 0.01) + Vector3(0, 0, mid_z)), MIXER_STRIPE)
		# Couronne d'entraînement à l'avant.
		kit.add_cylinder(r * 0.5, r * 0.5, 0.1, 12, Transform3D(along, Vector3(0, 0, -half - 0.02)), DARK)
		_meshes[key] = kit.commit(MeshKit.vehicle_material(0.5))
	var drum := MixerDrum.new()
	drum.name = "Toupie"
	drum.mesh = _meshes[key]
	drum.position = mixer_drum_pivot(data)
	drum.rotation.x = MIXER_TILT
	return drum


## Benne : hauteur de la caisse, profondeur de la trémie arrière.
const GARBAGE_BOX_HEIGHT := 2.0
const GARBAGE_HOPPER_DEPTH := 0.95
const METAL_GRATE := Color(0.5, 0.5, 0.52)


## Où se tient un éboueur sur le marchepied (`side` -1 à gauche, 1 à droite).
static func garbage_step(data: VehicleData, side: float) -> Vector3:
	return Vector3(side * (data.body_size.x * 0.5 - 0.15), data.ground_clearance + 0.32, data.body_size.z * 0.5 + 0.2)


## La gueule de la benne, où l'on jette les sacs (repère du véhicule).
static func garbage_mouth(data: VehicleData) -> Vector3:
	return Vector3(0.0, data.ground_clearance + 1.0, data.body_size.z * 0.5 + 0.1)


## Trémie arrière (nœud « Benne ») : charnière en haut de la caisse ; elle se
## lève et redescend quand le camion compacte (`GarbageCar`).
static func _garbage_hopper(data: VehicleData) -> MeshInstance3D:
	var key := "benne/%s" % data.resource_path
	var s := data.body_size
	var top := data.ground_clearance + s.y
	var hinge := Vector3(0.0, top + GARBAGE_BOX_HEIGHT - 0.1, s.z * 0.5 - GARBAGE_HOPPER_DEPTH)
	if not _meshes.has(key):
		var kit := MeshKit.new()
		var paint := data.body_color
		var d := GARBAGE_HOPPER_DEPTH
		var h := GARBAGE_BOX_HEIGHT + s.y - 0.3
		# Coque de la trémie (en repère de la charnière : vers le bas et l'arrière).
		kit.add_box(Vector3(s.x * 0.96, h, 0.12), _at(0, -h * 0.5, d - 0.06), paint.darkened(0.1))
		for side: float in [-1.0, 1.0]:
			kit.add_box(Vector3(0.1, h, d), _at(side * (s.x * 0.48 - 0.05), -h * 0.5, d * 0.5), paint.darkened(0.1))
		kit.add_box(Vector3(s.x * 0.96, 0.12, d), _at(0, 0.0, d * 0.5), paint.darkened(0.2))
		# Gueule noire et sa lèvre.
		kit.add_box(Vector3(s.x * 0.8, 0.75, 0.02), _at(0, -h + 0.55, d + 0.005), DARK)
		kit.add_box(Vector3(s.x * 0.86, 0.08, 0.2), _at(0, -h + 0.16, d - 0.05), METAL_GRATE)
		# Bandes de danger rouge et blanc.
		for k in 6:
			kit.add_box(Vector3(s.x * 0.16, 0.12, 0.02), _at(-s.x * 0.4 + k * s.x * 0.16, -h + 1.02, d + 0.005),
					Color(0.9, 0.1, 0.08) if k % 2 == 0 else Color(0.95, 0.95, 0.92))
		for side: float in [-1.0, 1.0]:
			kit.add_box(Vector3(0.16, 0.1, 0.04), _at(side * s.x * 0.4, -h + 0.3, d + 0.01), TAILLIGHT)
		_meshes[key] = kit.commit(MeshKit.vehicle_material(0.55))
	var hopper := MeshInstance3D.new()
	hopper.name = "Benne"
	hopper.mesh = _meshes[key]
	hopper.position = hinge
	return hopper


## Camion de pompiers : coffres à rideaux sur les flancs, échelle sur le toit,
## dévidoir, bande blanche, pare-chocs chromé ; rampe de gyrophares (build).
static func _add_fire_body(kit: MeshKit, lights: MeshKit, data: VehicleData, paint: Color) -> void:
	var s := data.body_size
	var cabin := data.cabin_size
	var cz := data.cabin_offset_z
	var top := data.ground_clearance + s.y
	var front := cz + cabin.z * 0.5 + 0.1
	var rear := s.z * 0.5
	var length := rear - front
	var box_h := 1.25
	kit.add_box(Vector3(s.x, box_h, length), _at(0, top + box_h * 0.5, front + length * 0.5), paint)
	var doors := 3
	for side: float in [-1.0, 1.0]:
		for k in doors:
			var z := front + 0.15 + (length - 0.3) * (k + 0.5) / doors
			kit.add_box(Vector3(0.03, box_h - 0.25, (length - 0.3) / doors - 0.12), _at(side * (s.x * 0.5 + 0.015), top + box_h * 0.5, z), Color(0.72, 0.72, 0.74))
			for r in 4:
				kit.add_box(Vector3(0.035, 0.02, (length - 0.3) / doors - 0.16), _at(side * (s.x * 0.5 + 0.03), top + 0.3 + r * 0.22, z), Color(0.55, 0.55, 0.57))
		kit.add_box(Vector3(0.03, 0.1, s.z), _at(side * (s.x * 0.5 + 0.02), data.ground_clearance + 0.12, 0.0), Color(0.95, 0.95, 0.92))
	# Échelle sur le toit (deux montants, barreaux), posée sur deux chevalets.
	var ladder_y := top + box_h + 0.25
	for side: float in [-1.0, 1.0]:
		kit.add_box(Vector3(0.06, 0.08, length + 1.4), _at(side * 0.35, ladder_y, front + length * 0.5 - 0.7), Color(0.85, 0.85, 0.86))
	for k in 16:
		kit.add_box(Vector3(0.7, 0.04, 0.04), _at(0, ladder_y, front - 1.3 + k * (length + 1.2) / 15.0), Color(0.75, 0.75, 0.76))
	for z: float in [front + 0.4, rear - 0.4]:
		kit.add_box(Vector3(0.9, 0.22, 0.1), _at(0, top + box_h + 0.1, z), DARK)
	# Dévidoir à l'arrière, tuyau jaune enroulé.
	kit.add_cylinder(0.32, 0.32, 0.6, 12, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, top + 0.6, rear + 0.2)), Color(0.95, 0.8, 0.15), true, Color(0.6, 0.5, 0.1))
	kit.add_box(Vector3(s.x * 0.9, 0.06, 0.3), _at(0, data.ground_clearance + 0.25, rear + 0.2), METAL_GRATE)
	# Pare-chocs avant et cloche (pour la frime).
	kit.add_box(Vector3(s.x * 1.02, 0.28, 0.16), _at(0, data.ground_clearance + 0.18, -s.z * 0.5 - 0.1), CHROME)
	kit.add_cylinder(0.09, 0.13, 0.16, 8, _at(s.x * 0.3, top + 0.3, -s.z * 0.5 + 0.05), Color(0.85, 0.7, 0.25))


## Ambulance : bande rouge, croix sur les flancs et à l'arrière, feux à éclats
## (rampe de gyrophares posée par build).
static func _add_ambulance_body(kit: MeshKit, lights: MeshKit, data: VehicleData, paint: Color) -> void:
	var s := data.body_size
	var cabin := data.cabin_size
	var cz := data.cabin_offset_z
	var floor_y := data.ground_clearance + s.y
	var red := Color(0.85, 0.08, 0.08)
	for side: float in [-1.0, 1.0]:
		kit.add_box(Vector3(0.03, 0.16, s.z - 0.3), _at(side * (s.x * 0.5 + 0.015), floor_y - 0.05, 0.0), red)
		var c := Vector3(side * (cabin.x * 0.5 + 0.015), floor_y + cabin.y * 0.55, cz + cabin.z * 0.25)
		kit.add_box(Vector3(0.02, 0.5, 0.16), _at(c.x, c.y, c.z), red)
		kit.add_box(Vector3(0.02, 0.16, 0.5), _at(c.x, c.y, c.z), red)
	var back := Vector3(0, floor_y + cabin.y * 0.6, cz + cabin.z * 0.5 + 0.015)
	kit.add_box(Vector3(0.4, 0.13, 0.02), _at(back.x, back.y, back.z), red)
	kit.add_box(Vector3(0.13, 0.4, 0.02), _at(back.x, back.y, back.z), red)
	# Feux à éclats aux coins hauts de la caisse.
	for side: float in [-1.0, 1.0]:
		lights.add_box(Vector3(0.12, 0.1, 0.06), _at(side * (cabin.x * 0.5 - 0.1), floor_y + cabin.y - 0.08, cz + cabin.z * 0.5 + 0.02), TAILLIGHT)


## Lettrage des services : « POLICÍA » à part (voir _police_lettering).
static func _service_lettering(instance: Node3D, data: VehicleData) -> void:
	var text := ""
	var color := Color(0.95, 0.95, 0.92)
	var y := data.ground_clearance + data.body_size.y
	var z := 0.0
	match data.body_style:
		&"garbage":
			text = "LIMPIEZA MUNICIPAL\nPUERTO GHETTO · « TODO VA AL MAR »"
			y += 1.2
			z = 0.9
		&"fire":
			text = "BOMBEROS\nPUERTO GHETTO"
			color = Color(1.0, 0.85, 0.3)
			y += 0.95
			z = 0.95
		&"mixer":
			text = "HORMIGONES TREMENDOS\n« SÓLIDO COMO MI SUEGRA »"
			color = Color(0.12, 0.1, 0.08)
			y += 0.22
			z = data.cabin_offset_z + data.cabin_size.z * 0.5 + 1.5
		&"ambulance":
			text = "AMBULANCIA\nHOSPITAL SAN JUDAS"
			color = Color(0.85, 0.08, 0.08)
			y += 0.35
			z = data.cabin_offset_z + data.cabin_size.z * 0.05 - 0.2
		_:
			return
	for side: float in [-1.0, 1.0]:
		var label := Label3D.new()
		label.name = "Lettrage"
		label.text = text
		label.font_size = 64
		label.pixel_size = 0.0045 if data.body_style != &"ambulance" else 0.0034
		label.line_spacing = -8.0
		label.modulate = color
		label.outline_size = 0
		label.shaded = true
		label.double_sided = false
		label.visibility_range_end = 50.0
		label.position = Vector3(side * (data.body_size.x * 0.5 + 0.03), y, z)
		label.rotation.y = side * PI * 0.5
		instance.add_child(label)


## Bras de levage (traverse et berceaux) : un nœud à part que l'attelage monte
## quand il remorque (voir TowHitch). Origine = milieu de la traverse replié.
static func _tow_lift(data: VehicleData) -> MeshInstance3D:
	var key := "levage/%.2f" % data.body_size.x
	if not _meshes.has(key):
		var kit := MeshKit.new()
		# Le bras part sous le plateau (il y rentre en partie quand on le lève).
		kit.add_box(Vector3(0.2, 0.14, TOW_ARM + 0.6), _at(0, 0, -(TOW_ARM + 0.6) * 0.5 + 0.08), BOOM)
		kit.add_box(Vector3(1.7, 0.12, 0.16), _at(0, 0, 0), Color(0.95, 0.6, 0.08))
		for side: float in [-1.0, 1.0]:
			kit.add_box(Vector3(0.12, 0.1, TOW_CRADLE + 0.2), _at(side * 0.74, -0.01, (TOW_CRADLE + 0.2) * 0.5), BOOM)
			# Berceau : deux barreaux de part et d'autre de la roue.
			for dz: float in [-0.32, 0.32]:
				kit.add_box(Vector3(0.36, 0.08, 0.07), _at(side * 0.74, 0.02, TOW_CRADLE + dz), TRIM)
		# Feux arrière de la traverse.
		for side: float in [-1.0, 1.0]:
			kit.add_box(Vector3(0.16, 0.08, 0.05), _at(side * 0.7, 0.06, -0.06), TAILLIGHT)
		_meshes[key] = kit.commit(MeshKit.vertex_color_material(0.6))
	var lift := MeshInstance3D.new()
	lift.name = "Levage"
	lift.mesh = _meshes[key]
	lift.position = tow_lift_rest(data)
	return lift


## Milieu de la traverse du bras de levage replié, repère du véhicule.
static func tow_lift_rest(data: VehicleData) -> Vector3:
	return Vector3(0.0, rest_ground(data) + TOW_LOW, data.body_size.z * 0.5 + TOW_ARM)


## « POLICÍA » sur les portières arrière (au-dessus de la bande bleue).
static func _police_lettering(instance: Node3D, data: VehicleData) -> void:
	var y := data.ground_clearance + data.body_size.y * 0.82
	for side: float in [-1.0, 1.0]:
		var label := Label3D.new()
		label.name = "Lettrage"
		label.text = "POLICÍA"
		label.font_size = 64
		label.pixel_size = 0.0036
		label.modulate = Color(0.12, 0.2, 0.55)
		label.outline_size = 0
		label.shaded = true
		label.double_sided = false
		label.visibility_range_end = 45.0
		label.position = Vector3(side * (data.body_size.x * 0.5 + 0.012), y, data.cabin_offset_z + 0.35)
		label.rotation.y = side * PI * 0.5
		instance.add_child(label)


## « GRÚAS PACO » sur les portières.
static func _tow_lettering(instance: Node3D, data: VehicleData) -> void:
	var y := data.ground_clearance + data.body_size.y * 0.55
	for side: float in [-1.0, 1.0]:
		var label := Label3D.new()
		label.name = "Lettrage"
		label.text = "GRÚAS PACO\n24 H · TEL 555-GRUA"
		label.font_size = 64
		label.pixel_size = 0.0034
		label.line_spacing = -8.0
		label.modulate = Color(0.1, 0.08, 0.08)
		label.outline_size = 0
		label.shaded = true
		label.double_sided = false
		label.visibility_range_end = 45.0
		label.position = Vector3(side * (data.body_size.x * 0.5 + 0.012), y, data.cabin_offset_z + 0.05)
		label.rotation.y = side * PI * 0.5
		instance.add_child(label)


## Camionnette : cabine vitrée à l'avant, caisse de chargement pleine derrière
## (bande décorative, porte coulissante, portes arrière à petites vitres).
static func _add_van_cabin(kit: MeshKit, glass: MeshKit, data: VehicleData, paint: Color) -> void:
	var cabin := data.cabin_size
	var cz := data.cabin_offset_z
	var floor_y := data.ground_clearance + data.body_size.y
	var front := cz - cabin.z * 0.5
	var back := cz + cabin.z * 0.5
	var belt := cabin.y * 0.26
	var roof := 0.16
	var pillar := 0.08
	var window := cabin.y - belt - roof
	var window_y := floor_y + belt + window * 0.5
	var cab := VAN_CAB
	var cargo := cabin.z - cab
	var wall := cabin.y - roof
	kit.add_box(Vector3(cabin.x, belt, cab), _at(0, floor_y + belt * 0.5, front + cab * 0.5), paint)
	kit.add_box(Vector3(cabin.x, roof, cabin.z), _at(0, floor_y + cabin.y - roof * 0.5, cz), paint)
	for sx: float in [-1.0, 1.0]:
		for z: float in [front + pillar * 0.5, front + cab - pillar * 0.5]:
			kit.add_box(Vector3(pillar, window, pillar), _at(sx * (cabin.x * 0.5 - pillar * 0.5), window_y, z), paint)
	kit.add_box(Vector3(cabin.x, wall, cargo), _at(0, floor_y + wall * 0.5, front + cab + cargo * 0.5), paint)
	# Bande de couleur sur les flancs et l'arrière (claire sur fond sombre).
	var stripe := Color(0.8, 0.2, 0.1) if paint.get_luminance() > 0.5 else Color(0.92, 0.86, 0.7)
	var accent := Color(0.95, 0.6, 0.1) if paint.get_luminance() > 0.5 else Color(0.85, 0.3, 0.15)
	var mid := front + cab + cargo * 0.5
	kit.add_box(Vector3(cabin.x + 0.02, 0.16, cargo - 0.12), _at(0, floor_y + belt + 0.14, mid), stripe)
	kit.add_box(Vector3(cabin.x + 0.02, 0.06, cargo - 0.12), _at(0, floor_y + belt + 0.01, mid), accent)
	kit.add_box(Vector3(cabin.x - 0.1, 0.16, 0.02), _at(0, floor_y + belt + 0.14, back + 0.005), stripe)
	# Porte coulissante (côté trottoir, à droite) : joints et rail.
	var door_z := front + cab + 0.05
	for z: float in [door_z, door_z + 1.05]:
		kit.add_box(Vector3(0.02, wall - 0.12, 0.025), _at(cabin.x * 0.5 + 0.006, floor_y + wall * 0.5, z), DARK)
	kit.add_box(Vector3(0.025, 0.04, cargo - 0.3), _at(cabin.x * 0.5 + 0.01, floor_y + wall - 0.12, mid + 0.1), TRIM)
	kit.add_box(Vector3(0.03, 0.05, 0.14), _at(cabin.x * 0.5 + 0.015, floor_y + belt + 0.3, door_z + 0.15), CHROME)
	# Portes arrière : joint, deux petites vitres, poignée.
	kit.add_box(Vector3(0.025, wall - 0.08, 0.02), _at(0, floor_y + wall * 0.5, back + 0.006), DARK)
	for sx: float in [-1.0, 1.0]:
		glass.add_box(Vector3(0.62, window * 0.5, 0.03), _at(sx * 0.45, window_y + window * 0.15, back + 0.005), GLASS)
	kit.add_box(Vector3(0.14, 0.04, 0.03), _at(0.12, floor_y + belt + 0.3, back + 0.012), CHROME)
	# Intérieur de la cabine : plancher, tableau de bord, sièges, cloison.
	kit.add_box(Vector3(cabin.x - 0.1, 0.04, cab - 0.1), _at(0, floor_y + belt + 0.02, front + cab * 0.5), DARK)
	kit.add_box(Vector3(cabin.x - 0.12, 0.14, 0.32), _at(0, floor_y + belt + 0.07, front + 0.2), DARK)
	for sx: float in [-1.0, 1.0]:
		kit.add_box(Vector3(cabin.x * 0.36, window * 0.6, 0.1), _at(sx * data.track_width * 0.22, floor_y + belt + window * 0.3, front + cab - 0.18), TRIM)
	kit.add_box(Vector3(cabin.x - 0.1, window, 0.03), _at(0, window_y, front + cab - 0.05), DARK)
	glass.add_box(Vector3(cabin.x - 0.02, window, cab - 0.02), _at(0, window_y, front + cab * 0.5), GLASS)


## Moto (décor) : réservoir, selle, moteur, échappement, fourche, guidon et
## phare. Les roues sont celles du véhicule (au milieu, voir Vehicle).
static func _build_moto_mesh(data: VehicleData, paint: Color) -> ArrayMesh:
	var kit := MeshKit.new()
	var lights := MeshKit.new()
	var glass := MeshKit.new()
	var ground := rest_ground(data)
	var r := data.wheel_radius
	var axle_y := ground + r
	var fz := -data.wheelbase * 0.5
	var rz := data.wheelbase * 0.5
	var seat := ground + MOTO_SEAT
	# Moteur et cylindre à ailettes.
	kit.add_box(Vector3(0.3, 0.3, 0.42), _at(0, ground + 0.42, -0.02), TRIM)
	for k in 3:
		kit.add_box(Vector3(0.36, 0.035, 0.26), _at(0, ground + 0.6 + k * 0.06, -0.12), DARK)
	# Cadre : poutre du réservoir à la colonne de direction, berceau sous le moteur.
	var steer_head := Vector3(0, seat + 0.14, fz + 0.2)
	_beam(kit, Vector3(0, seat - 0.05, rz - 0.55), steer_head, 0.07, DARK)
	_beam(kit, Vector3(0, ground + 0.28, 0.2), Vector3(0, ground + 0.3, -0.3), 0.06, DARK)
	_beam(kit, Vector3(0, ground + 0.3, -0.3), steer_head + Vector3(0, -0.08, 0.02), 0.06, DARK)
	# Réservoir (bombé : deux boîtes), bouchon chromé, bande sur les flancs.
	kit.add_box(Vector3(0.3, 0.18, 0.5), _at(0, seat + 0.03, -0.16), paint)
	kit.add_box(Vector3(0.24, 0.06, 0.42), _at(0, seat + 0.14, -0.17), paint)
	kit.add_cylinder(0.035, 0.035, 0.03, 8, _at(0, seat + 0.18, -0.22), CHROME)
	for side: float in [-1.0, 1.0]:
		kit.add_box(Vector3(0.01, 0.05, 0.36), _at(side * 0.152, seat + 0.04, -0.16), Color(0.95, 0.9, 0.8))
	# Selle, cache latéral, coque arrière et feu.
	kit.add_box(Vector3(0.27, 0.09, 0.62), _at(0, seat - 0.02, 0.36), DARK)
	kit.add_box(Vector3(0.28, 0.2, 0.32), _at(0, seat - 0.16, 0.3), paint)
	kit.add_box(Vector3(0.2, 0.09, 0.32), _at(0, seat - 0.03, 0.78), paint)
	lights.add_box(Vector3(0.13, 0.06, 0.03), _at(0, seat - 0.03, 0.95), TAILLIGHT)
	kit.add_box(Vector3(0.17, 0.11, 0.02), _at(0, seat - 0.16, 0.95), Color(0.92, 0.9, 0.8))
	# Garde-boue.
	kit.add_box(Vector3(0.15, 0.035, 0.46), _at(0, axle_y + r + 0.06, rz + 0.06), paint)
	kit.add_box(Vector3(0.14, 0.035, 0.42), _at(0, axle_y + r + 0.05, fz - 0.02), paint)
	# Bras oscillant et amortisseurs.
	for side: float in [-1.0, 1.0]:
		_beam(kit, Vector3(side * 0.1, ground + 0.38, 0.18), Vector3(side * 0.1, axle_y, rz), 0.05, DARK)
		_beam(kit, Vector3(side * 0.11, axle_y + 0.04, rz - 0.06), Vector3(side * 0.11, seat - 0.08, 0.42), 0.04, CHROME)
	# Échappement : tube puis silencieux.
	_beam(kit, Vector3(0.12, ground + 0.5, -0.24), Vector3(0.17, ground + 0.24, 0.05), 0.06, CHROME)
	_beam(kit, Vector3(0.17, ground + 0.24, 0.05), Vector3(0.17, ground + 0.33, 0.45), 0.06, CHROME)
	_beam(kit, Vector3(0.17, ground + 0.33, 0.45), Vector3(0.17, ground + 0.4, 0.88), 0.1, CHROME)
	# Fourche, té, guidon, rétroviseurs.
	var crown := steer_head + Vector3(0, 0.06, -0.04)
	for side: float in [-1.0, 1.0]:
		_beam(kit, Vector3(side * 0.085, axle_y, fz), crown + Vector3(side * 0.085, 0, 0), 0.045, CHROME)
	kit.add_box(Vector3(0.24, 0.05, 0.08), _at(0, crown.y, crown.z), DARK)
	var bar_y := crown.y + 0.14
	_beam(kit, crown, Vector3(0, bar_y, crown.z + 0.08), 0.04, DARK)
	kit.add_box(Vector3(0.66, 0.035, 0.035), _at(0, bar_y, crown.z + 0.08), DARK)
	for side: float in [-1.0, 1.0]:
		kit.add_box(Vector3(0.05, 0.05, 0.11), _at(side * 0.3, bar_y, crown.z + 0.08), DARK)
		_beam(kit, Vector3(side * 0.24, bar_y, crown.z + 0.08), Vector3(side * 0.3, bar_y + 0.2, crown.z + 0.06), 0.015, CHROME)
		kit.add_box(Vector3(0.09, 0.06, 0.02), _at(side * 0.3, bar_y + 0.22, crown.z + 0.06), CHROME)
	# Phare rond et compteur.
	var lamp := Vector3(0, crown.y - 0.04, crown.z - 0.12)
	kit.add_cylinder(0.1, 0.085, 0.13, 10, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), lamp), CHROME)
	lights.add_cylinder(0.08, 0.08, 0.02, 10, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), lamp + Vector3(0, 0, -0.07)), HEADLIGHT)
	kit.add_cylinder(0.05, 0.05, 0.05, 8, Transform3D(Basis(Vector3.RIGHT, -0.9), Vector3(0, bar_y + 0.05, crown.z + 0.02)), DARK)
	glass.add_cylinder(0.04, 0.04, 0.01, 8, Transform3D(Basis(Vector3.RIGHT, -0.9), Vector3(0, bar_y + 0.075, crown.z + 0.035)), GLASS)
	# Repose-pieds.
	kit.add_box(Vector3(0.5, 0.03, 0.06), _at(0, ground + 0.3, 0.22), DARK)
	var mesh := kit.commit(MeshKit.vehicle_material(0.5))
	mesh = lights.commit(MeshKit.vehicle_material(0.4, true), mesh)
	return glass.commit(glass_material(), mesh)


## Selle d'un engin qu'on enfourche (deux-roues, quad), repère du véhicule :
## (0, haut de la selle, position du bassin le long de l'engin).
static func straddle_seat(data: VehicleData) -> Vector3:
	if data.is_boat():
		return BoatModel.seat(data)
	var ground := rest_ground(data)
	match data.body_style:
		&"cross":
			return Vector3(0.0, ground + CROSS_SEAT, 0.12)
		&"scooter":
			return Vector3(0.0, ground + SCOOTER_SEAT, 0.3)
		&"quad":
			return Vector3(0.0, ground + QUAD_SEAT, 0.2)
	return Vector3(0.0, ground + MOTO_SEAT, 0.2)


## Siège du conducteur d'un engin ouvert où l'on s'assoit (buggy, voiturette) :
## (côté gauche, haut du siège, position du bassin).
static func open_seat(data: VehicleData) -> Vector3:
	if data.is_boat():
		return BoatModel.seat(data)
	var ground := rest_ground(data)
	if data.body_style == &"golfcart":
		return Vector3(-0.25, ground + CART_SEAT, 0.3)
	return Vector3(-0.3, ground + BUGGY_SEAT, 0.25)


## Moto-cross : haute sur pattes, garde-boue en bec, plaques à numéro, selle
## longue et plate, échappement relevé. Les roues sont celles du véhicule.
static func _build_cross_mesh(data: VehicleData, paint: Color) -> ArrayMesh:
	var kit := MeshKit.new()
	var lights := MeshKit.new()
	var ground := rest_ground(data)
	var r := data.wheel_radius
	var axle_y := ground + r
	var fz := -data.wheelbase * 0.5
	var rz := data.wheelbase * 0.5
	var seat := ground + CROSS_SEAT
	var plate := Color(0.97, 0.95, 0.88)
	# Moteur, cylindre à ailettes et carter.
	kit.add_box(Vector3(0.26, 0.3, 0.38), _at(0, ground + 0.48, -0.04), TRIM)
	for k in 3:
		kit.add_box(Vector3(0.3, 0.03, 0.22), _at(0, ground + 0.66 + k * 0.05, -0.14), DARK)
	# Cadre : de la colonne de direction à la selle et sous le moteur.
	var steer_head := Vector3(0, seat + 0.1, fz + 0.36)
	_beam(kit, Vector3(0, seat - 0.1, 0.12), steer_head, 0.06, DARK)
	_beam(kit, Vector3(0, ground + 0.32, 0.12), Vector3(0, ground + 0.34, -0.26), 0.05, DARK)
	_beam(kit, Vector3(0, ground + 0.34, -0.26), steer_head + Vector3(0, -0.1, 0.02), 0.05, DARK)
	# Réservoir étroit et ouïes de radiateur (larges, aux couleurs de l'équipe).
	kit.add_box(Vector3(0.24, 0.15, 0.36), _at(0, seat + 0.01, -0.22), paint)
	for side: float in [-1.0, 1.0]:
		kit.add_box(Vector3(0.05, 0.24, 0.3), _at(side * 0.17, seat - 0.1, -0.28), paint)
		kit.add_box(Vector3(0.01, 0.06, 0.22), _at(side * 0.2, seat - 0.06, -0.28), plate)
	# Selle longue et plate, plaques latérales à numéro.
	kit.add_box(Vector3(0.22, 0.08, 0.78), _at(0, seat - 0.03, 0.24), DARK)
	for side: float in [-1.0, 1.0]:
		kit.add_box(Vector3(0.02, 0.18, 0.3), _at(side * 0.13, seat - 0.16, 0.46), plate)
		kit.add_box(Vector3(0.025, 0.1, 0.05), _at(side * 0.13, seat - 0.16, 0.42), DARK)
		kit.add_box(Vector3(0.025, 0.1, 0.05), _at(side * 0.13, seat - 0.16, 0.5), DARK)
	# Garde-boue arrière relevé (et son petit feu), garde-boue avant en bec.
	kit.add_box(Vector3(0.16, 0.03, 0.55), Transform3D(Basis(Vector3.RIGHT, 0.18), Vector3(0, seat - 0.02, 0.82)), paint)
	lights.add_box(Vector3(0.08, 0.04, 0.02), _at(0, seat + 0.03, 1.08), TAILLIGHT)
	var crown := steer_head + Vector3(0, 0.08, -0.04)
	kit.add_box(Vector3(0.15, 0.03, 0.58), Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0, crown.y - 0.12, crown.z - 0.2)), paint)
	# Bras oscillant et amortisseur central.
	for side: float in [-1.0, 1.0]:
		_beam(kit, Vector3(side * 0.09, ground + 0.4, 0.12), Vector3(side * 0.09, axle_y, rz), 0.045, DARK)
	_beam(kit, Vector3(0, axle_y + 0.16, rz - 0.4), Vector3(0, seat - 0.12, 0.2), 0.06, Color(0.9, 0.55, 0.1))
	# Échappement : coude sous le moteur, puis remonte le long de la selle.
	_beam(kit, Vector3(0.1, ground + 0.6, -0.22), Vector3(0.14, ground + 0.36, 0.0), 0.05, CHROME)
	_beam(kit, Vector3(0.14, ground + 0.36, 0.0), Vector3(0.15, seat - 0.16, 0.45), 0.05, CHROME)
	_beam(kit, Vector3(0.15, seat - 0.16, 0.45), Vector3(0.15, seat - 0.06, 0.85), 0.09, TRIM)
	# Longue fourche dorée, té, guidon large et sa mousse.
	for side: float in [-1.0, 1.0]:
		_beam(kit, Vector3(side * 0.08, axle_y, fz), crown + Vector3(side * 0.08, 0, 0), 0.045, Color(0.85, 0.65, 0.2))
	kit.add_box(Vector3(0.22, 0.05, 0.08), _at(0, crown.y, crown.z), DARK)
	var bar_y := crown.y + 0.12
	kit.add_box(Vector3(0.78, 0.03, 0.03), _at(0, bar_y, crown.z + 0.06), DARK)
	kit.add_box(Vector3(0.22, 0.06, 0.06), _at(0, bar_y + 0.03, crown.z + 0.06), paint)
	for side: float in [-1.0, 1.0]:
		kit.add_box(Vector3(0.12, 0.045, 0.045), _at(side * 0.36, bar_y, crown.z + 0.06), DARK)
	# Plaque à numéro devant le guidon (avec un petit phare).
	kit.add_box(Vector3(0.24, 0.22, 0.02), Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3(0, crown.y - 0.02, crown.z - 0.1)), plate)
	kit.add_box(Vector3(0.05, 0.12, 0.025), _at(-0.04, crown.y, crown.z - 0.115), DARK)
	kit.add_box(Vector3(0.05, 0.12, 0.025), _at(0.04, crown.y, crown.z - 0.115), DARK)
	lights.add_box(Vector3(0.1, 0.05, 0.02), _at(0, crown.y - 0.11, crown.z - 0.13), HEADLIGHT)
	# Repose-pieds.
	kit.add_box(Vector3(0.46, 0.03, 0.06), _at(0, ground + 0.4, 0.12), DARK)
	var mesh := kit.commit(MeshKit.vehicle_material(0.5))
	return lights.commit(MeshKit.vehicle_material(0.4, true), mesh)


## Scooter : plancher plat, tablier devant les jambes, carénage arrière
## arrondi, selle biplace, top-case. Les petites roues sont celles du véhicule.
static func _build_scooter_mesh(data: VehicleData, paint: Color) -> ArrayMesh:
	var kit := MeshKit.new()
	var lights := MeshKit.new()
	var glass := MeshKit.new()
	var ground := rest_ground(data)
	var r := data.wheel_radius
	var axle_y := ground + r
	var fz := -data.wheelbase * 0.5
	var rz := data.wheelbase * 0.5
	var seat := ground + SCOOTER_SEAT
	# Plancher (tapis noir) et tablier, plus étroit en haut.
	kit.add_box(Vector3(0.36, 0.08, 0.6), _at(0, ground + 0.29, -0.02), paint)
	kit.add_box(Vector3(0.32, 0.015, 0.52), _at(0, ground + 0.335, -0.02), DARK)
	kit.add_box(Vector3(0.46, 0.46, 0.06), _at(0, ground + 0.5, fz + 0.36), paint)
	kit.add_box(Vector3(0.36, 0.3, 0.06), _at(0, ground + 0.86, fz + 0.33), paint)
	kit.add_box(Vector3(0.12, 0.3, 0.1), _at(0, ground + 0.5, fz + 0.31), paint)
	# Garde-boue avant englobant et fourche courte.
	kit.add_box(Vector3(0.16, 0.1, 0.38), _at(0, axle_y + r + 0.05, fz), paint)
	_beam(kit, Vector3(0, axle_y, fz + 0.04), Vector3(0, ground + 1.0, fz + 0.28), 0.06, DARK)
	# Carénage arrière (le moteur est caché dessous), en deux étages.
	kit.add_box(Vector3(0.44, 0.3, 0.72), _at(0, ground + 0.47, rz - 0.22), paint)
	kit.add_box(Vector3(0.36, 0.08, 0.66), _at(0, ground + 0.65, rz - 0.22), paint)
	kit.add_box(Vector3(0.46, 0.03, 0.5), _at(0, ground + 0.4, rz - 0.2), CREAM)
	# Selle biplace, porte-bagages et top-case.
	kit.add_box(Vector3(0.3, 0.1, 0.66), _at(0, seat - 0.05, 0.3), DARK)
	kit.add_box(Vector3(0.28, 0.03, 0.26), _at(0, seat - 0.02, rz + 0.08), CHROME)
	kit.add_box(Vector3(0.34, 0.26, 0.3), _at(0, seat + 0.12, rz + 0.08), CREAM)
	lights.add_box(Vector3(0.16, 0.05, 0.02), _at(0, ground + 0.58, rz + 0.15), TAILLIGHT)
	# Guidon carené : phare rond devant, rétroviseurs ronds.
	var head := Vector3(0, ground + 1.02, fz + 0.3)
	kit.add_box(Vector3(0.3, 0.12, 0.18), _at(head.x, head.y, head.z), paint)
	kit.add_box(Vector3(0.62, 0.03, 0.03), _at(0, head.y + 0.03, head.z + 0.06), DARK)
	for side: float in [-1.0, 1.0]:
		kit.add_box(Vector3(0.1, 0.045, 0.045), _at(side * 0.28, head.y + 0.03, head.z + 0.06), DARK)
		_beam(kit, Vector3(side * 0.22, head.y + 0.04, head.z + 0.06), Vector3(side * 0.27, head.y + 0.26, head.z + 0.04), 0.015, CHROME)
		kit.add_cylinder(0.05, 0.05, 0.015, 8, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(side * 0.27, head.y + 0.29, head.z + 0.04)), CHROME)
	kit.add_cylinder(0.075, 0.075, 0.05, 10, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, head.y + 0.01, head.z - 0.1)), CHROME)
	lights.add_cylinder(0.06, 0.06, 0.02, 10, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, head.y + 0.01, head.z - 0.13)), HEADLIGHT)
	glass.add_box(Vector3(0.26, 0.18, 0.015), Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(0, head.y + 0.16, head.z - 0.02)), GLASS)
	var mesh := kit.commit(MeshKit.vehicle_material(0.45))
	mesh = lights.commit(MeshKit.vehicle_material(0.4, true), mesh)
	return glass.commit(glass_material(), mesh)


## Quad : châssis bas, ailes au-dessus des quatre roues, porte-bagages
## tubulaires, selle et guidon de moto.
static func _build_quad_mesh(data: VehicleData, paint: Color) -> ArrayMesh:
	var kit := MeshKit.new()
	var lights := MeshKit.new()
	var ground := rest_ground(data)
	var r := data.wheel_radius
	var axle_y := ground + r
	var fz := -data.wheelbase * 0.5
	var rz := data.wheelbase * 0.5
	var half := data.track_width * 0.5
	var seat := ground + QUAD_SEAT
	# Châssis et moteur.
	kit.add_box(Vector3(0.38, 0.3, 1.1), _at(0, ground + 0.48, 0.0), TRIM)
	for k in 3:
		kit.add_box(Vector3(0.42, 0.03, 0.24), _at(0, ground + 0.5 + k * 0.06, -0.05), DARK)
	# Ailes au-dessus des roues, reliées par les carénages avant et arrière.
	for z: float in [fz, rz]:
		for side: float in [-1.0, 1.0]:
			kit.add_box(Vector3(data.wheel_width + 0.12, 0.05, r * 2.0 + 0.16), _at(side * half, axle_y + r + 0.07, z), paint)
			kit.add_box(Vector3(0.05, 0.14, r * 2.0 + 0.1), _at(side * (half - data.wheel_width * 0.5 - 0.08), axle_y + r + 0.0, z), paint)
	kit.add_box(Vector3(half * 2.0 - data.wheel_width - 0.1, 0.2, 0.5), _at(0, ground + 0.66, fz + 0.02), paint)
	kit.add_box(Vector3(half * 2.0 - data.wheel_width - 0.1, 0.18, 0.5), _at(0, ground + 0.7, rz - 0.04), paint)
	# Porte-bagages tubulaires devant et derrière.
	for z: float in [fz - 0.02, rz + 0.02]:
		for k in 3:
			kit.add_box(Vector3(0.62, 0.025, 0.025), _at(0, ground + 0.83, z + (k - 1) * 0.16), DARK)
		for side: float in [-1.0, 1.0]:
			kit.add_box(Vector3(0.025, 0.025, 0.36), _at(side * 0.31, ground + 0.83, z), DARK)
	# Pare-buffle.
	kit.add_box(Vector3(0.6, 0.05, 0.05), _at(0, ground + 0.52, fz - 0.34), DARK)
	for side: float in [-1.0, 1.0]:
		_beam(kit, Vector3(side * 0.28, ground + 0.52, fz - 0.34), Vector3(side * 0.22, ground + 0.7, fz - 0.2), 0.04, DARK)
	# Réservoir, selle, repose-pieds.
	kit.add_box(Vector3(0.32, 0.16, 0.34), _at(0, seat - 0.06, -0.18), paint)
	kit.add_box(Vector3(0.3, 0.1, 0.62), _at(0, seat - 0.05, 0.22), DARK)
	for side: float in [-1.0, 1.0]:
		kit.add_box(Vector3(0.2, 0.03, 0.42), _at(side * 0.3, ground + 0.36, 0.04), DARK)
	# Guidon et phares.
	var col := Vector3(0, ground + 1.02, -0.4)
	_beam(kit, Vector3(0, ground + 0.72, -0.32), col, 0.05, DARK)
	kit.add_box(Vector3(0.72, 0.035, 0.035), _at(0, col.y, col.z), DARK)
	for side: float in [-1.0, 1.0]:
		kit.add_box(Vector3(0.12, 0.05, 0.05), _at(side * 0.32, col.y, col.z), DARK)
		lights.add_box(Vector3(0.14, 0.07, 0.03), _at(side * 0.14, ground + 0.7, fz - 0.24), HEADLIGHT)
		lights.add_box(Vector3(0.1, 0.05, 0.02), _at(side * 0.2, ground + 0.72, rz + 0.22), TAILLIGHT)
	# Échappement à droite, vers l'arrière.
	_beam(kit, Vector3(0.18, ground + 0.5, 0.1), Vector3(0.24, ground + 0.62, rz + 0.1), 0.07, CHROME)
	if data.police:
		# Quad de police : mât du gyrophare sur le porte-bagages, coffre noir
		# et bandes bleues sur les ailes.
		kit.add_box(Vector3(0.05, QUAD_MAST - 0.84, 0.05), _at(0, ground + (QUAD_MAST + 0.84) * 0.5, rz + 0.05), DARK)
		kit.add_box(Vector3(0.5, 0.24, 0.32), _at(0, ground + 0.96, rz + 0.08), DARK)
		for side: float in [-1.0, 1.0]:
			for z: float in [fz, rz]:
				kit.add_box(Vector3(data.wheel_width + 0.13, 0.02, 0.12), _at(side * half, axle_y + r + 0.1, z), POLICE_BLUE)
	var mesh := kit.commit(MeshKit.vehicle_material(0.55))
	return lights.commit(MeshKit.vehicle_material(0.4, true), mesh)


## Buggy de plage : coque en fibre étroite, ailes évasées sur les gros pneus,
## capot court, deux baquets, arceau, moteur à l'air à l'arrière.
static func _build_buggy_mesh(data: VehicleData, paint: Color) -> ArrayMesh:
	var kit := MeshKit.new()
	var lights := MeshKit.new()
	var ground := rest_ground(data)
	var r := data.wheel_radius
	var axle_y := ground + r
	var fz := -data.wheelbase * 0.5
	var rz := data.wheelbase * 0.5
	var half := data.track_width * 0.5
	var s := data.body_size
	var bottom := data.ground_clearance
	var seat := open_seat(data)
	# Coque étroite entre les roues, nez arrondi.
	var tub := Vector3(half * 2.0 - data.wheel_width - 0.14, 0.42, s.z - 0.9)
	kit.add_box(tub, _at(0, bottom + tub.y * 0.5, 0.05), paint)
	kit.add_box(Vector3(tub.x - 0.2, 0.3, 0.35), _at(0, bottom + 0.2, fz - 0.62), paint)
	# Capot avant et ailes évasées au-dessus des roues.
	kit.add_box(Vector3(tub.x, 0.1, 0.8), Transform3D(Basis(Vector3.RIGHT, 0.1), Vector3(0, bottom + 0.47, fz - 0.05)), paint)
	for z: float in [fz, rz]:
		for side: float in [-1.0, 1.0]:
			kit.add_box(Vector3(data.wheel_width + 0.16, 0.06, r * 2.0 + 0.2), _at(side * half, axle_y + r + 0.08, z), paint)
			kit.add_box(Vector3(0.06, 0.18, r * 2.0 + 0.1), _at(side * (tub.x * 0.5 + 0.02), axle_y + r - 0.04, z), paint)
	# Intérieur : plancher sombre, deux baquets, volant.
	kit.add_box(Vector3(tub.x - 0.1, 0.03, 1.4), _at(0, bottom + tub.y - 0.02, 0.1), DARK)
	for side: float in [-1.0, 1.0]:
		kit.add_box(Vector3(0.42, 0.1, 0.45), _at(side * absf(seat.x), seat.y - 0.05, seat.z), SEAT_RED)
		kit.add_box(Vector3(0.42, 0.55, 0.1), Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(side * absf(seat.x), seat.y + 0.24, seat.z + 0.27)), SEAT_RED)
	var wheel_at := Vector3(seat.x, seat.y + 0.36, seat.z - 0.5)
	_beam(kit, wheel_at + Vector3(0, -0.3, -0.25), wheel_at, 0.04, DARK)
	kit.add_cylinder(0.17, 0.17, 0.03, 12, Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.5), wheel_at), DARK)
	# Arceau derrière les sièges et cadre de pare-brise (sans vitre).
	var bar_z := seat.z + 0.42
	var bar_top := ground + 1.62
	for side: float in [-1.0, 1.0]:
		_beam(kit, Vector3(side * (tub.x * 0.5 - 0.06), bottom + tub.y, bar_z), Vector3(side * 0.48, bar_top, bar_z + 0.05), 0.06, CHROME)
		_beam(kit, Vector3(side * 0.46, bar_top - 0.02, bar_z + 0.05), Vector3(side * 0.4, bottom + tub.y, bar_z + 0.75), 0.05, CHROME)
		_beam(kit, Vector3(side * (tub.x * 0.5 - 0.05), bottom + tub.y + 0.05, fz + 0.45), Vector3(side * (tub.x * 0.5 - 0.08), bottom + tub.y + 0.42, fz + 0.52), 0.035, CHROME)
	kit.add_box(Vector3(1.0, 0.06, 0.06), _at(0, bar_top, bar_z + 0.05), CHROME)
	kit.add_box(Vector3(tub.x - 0.12, 0.035, 0.035), _at(0, bottom + tub.y + 0.42, fz + 0.52), CHROME)
	# Moteur à plat à l'arrière, ses pots chromés, roue de secours sur le capot.
	kit.add_box(Vector3(0.7, 0.3, 0.45), _at(0, bottom + 0.4, rz + 0.25), TRIM)
	for k in 4:
		kit.add_box(Vector3(0.76, 0.025, 0.4), _at(0, bottom + 0.3 + k * 0.06, rz + 0.25), DARK)
	for side: float in [-1.0, 1.0]:
		kit.add_cylinder(0.05, 0.05, 0.4, 8, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(side * 0.2, bottom + 0.22, rz + 0.55)), CHROME)
	var spare := Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.45), Vector3(0, bottom + 0.72, fz - 0.05))
	kit.add_cylinder(r * 0.8, r * 0.8, data.wheel_width * 0.8, 12, spare, TIRE)
	# Phares ronds sur le capot, feux arrière.
	for side: float in [-1.0, 1.0]:
		kit.add_cylinder(0.09, 0.08, 0.1, 10, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(side * 0.34, bottom + 0.6, fz - 0.45)), CHROME)
		lights.add_cylinder(0.07, 0.07, 0.02, 10, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(side * 0.34, bottom + 0.6, fz - 0.51)), HEADLIGHT)
		lights.add_box(Vector3(0.14, 0.08, 0.03), _at(side * (tub.x * 0.5 - 0.12), bottom + 0.32, s.z * 0.5 - 0.45), TAILLIGHT)
	var mesh := kit.commit(MeshKit.vehicle_material(0.4))
	return lights.commit(MeshKit.vehicle_material(0.4, true), mesh)


## Voiturette de golf : caisse basse, banquette, toit sur quatre montants,
## sac de golf à l'arrière.
static func _build_cart_mesh(data: VehicleData, paint: Color) -> ArrayMesh:
	var kit := MeshKit.new()
	var lights := MeshKit.new()
	var glass := MeshKit.new()
	var ground := rest_ground(data)
	var s := data.body_size
	var bottom := data.ground_clearance
	var top := bottom + s.y
	var fz := -data.wheelbase * 0.5
	var seat := open_seat(data)
	# Caisse découpée autour des roues (comme les voitures).
	for part: Array in body_parts(data):
		var box: AABB = part[0]
		kit.add_box(box.size, _at(box.get_center().x, box.get_center().y, box.get_center().z), DARK if part[1] == &"sombre" else paint)
	# Capot avant bombé, pare-chocs noirs.
	kit.add_box(Vector3(s.x - 0.1, 0.22, 0.6), _at(0, top + 0.1, -s.z * 0.5 + 0.32), paint)
	kit.add_box(Vector3(s.x - 0.3, 0.06, 0.5), _at(0, top + 0.24, -s.z * 0.5 + 0.34), paint)
	for z: float in [-s.z * 0.5 - 0.04, s.z * 0.5 + 0.04]:
		kit.add_box(Vector3(s.x * 0.96, 0.1, 0.1), _at(0, bottom + 0.1, z), DARK)
	# Plancher, banquette et dossier.
	kit.add_box(Vector3(s.x - 0.12, 0.02, 0.6), _at(0, top + 0.01, fz + 0.75), DARK)
	kit.add_box(Vector3(s.x - 0.1, seat.y - top - 0.1, 0.55), _at(0, (seat.y - 0.1 + top) * 0.5, seat.z + 0.05), paint)
	kit.add_box(Vector3(s.x - 0.12, 0.1, 0.55), _at(0, seat.y - 0.05, seat.z + 0.05), CREAM)
	kit.add_box(Vector3(s.x - 0.12, 0.42, 0.1), Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, seat.y + 0.24, seat.z + 0.32)), CREAM)
	# Colonne et volant.
	var wheel_at := Vector3(seat.x, seat.y + 0.38, seat.z - 0.55)
	_beam(kit, Vector3(seat.x * 0.6, top + 0.15, -s.z * 0.5 + 0.55), wheel_at, 0.04, DARK)
	kit.add_cylinder(0.16, 0.16, 0.03, 12, Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.6), wheel_at), DARK)
	# Toit sur quatre montants, pare-brise.
	var roof := ground + 1.85
	var post_front := -s.z * 0.5 + 0.55
	var post_back := seat.z + 0.38
	for side: float in [-1.0, 1.0]:
		for z: float in [post_front, post_back]:
			_beam(kit, Vector3(side * (s.x * 0.5 - 0.06), top, z), Vector3(side * (s.x * 0.5 - 0.06), roof, z + (0.05 if z == post_front else 0.0)), 0.04, CHROME)
	kit.add_box(Vector3(s.x + 0.06, 0.06, post_back - post_front + 0.4), _at(0, roof + 0.03, (post_front + post_back) * 0.5), CREAM)
	glass.add_box(Vector3(s.x - 0.14, 0.6, 0.02), Transform3D(Basis(Vector3.RIGHT, -0.1), Vector3(0, roof - 0.42, post_front + 0.02)), GLASS)
	# Sac de golf (et ses clubs) sanglé à l'arrière.
	var bag := Vector3(0.0, top + 0.42, s.z * 0.5 - 0.2)
	kit.add_cylinder(0.14, 0.14, 0.85, 8, Transform3D(Basis(Vector3.RIGHT, -0.35), bag), Color(0.12, 0.3, 0.18))
	for k in 4:
		var tip := bag + Vector3((k - 1.5) * 0.06, 0.62, 0.18)
		_beam(kit, bag + Vector3((k - 1.5) * 0.05, 0.3, 0.1), tip, 0.02, CHROME)
		kit.add_box(Vector3(0.07, 0.06, 0.09), _at(tip.x, tip.y, tip.z), DARK)
	# Phares et feux.
	for side: float in [-1.0, 1.0]:
		lights.add_box(Vector3(0.18, 0.08, 0.03), _at(side * (s.x * 0.5 - 0.2), top + 0.12, -s.z * 0.5 + 0.01), HEADLIGHT)
		lights.add_box(Vector3(0.12, 0.06, 0.03), _at(side * (s.x * 0.5 - 0.15), top - 0.06, s.z * 0.5 + 0.01), TAILLIGHT)
	var mesh := kit.commit(MeshKit.vehicle_material(0.5))
	mesh = lights.commit(MeshKit.vehicle_material(0.4, true), mesh)
	return glass.commit(glass_material(), mesh)


## Poutre de section carrée `thick` de `a` à `b`.
static func _beam(kit: MeshKit, a: Vector3, b: Vector3, thick: float, color: Color) -> void:
	var d := b - a
	var length := d.length()
	if length < 0.001:
		return
	var y := d / length
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	kit.add_box(Vector3(thick, length, thick), Transform3D(Basis(x, y, z), (a + b) * 0.5), color)


## Épaisseur minimale de l'aile au-dessus du passage de roue (m).
const FENDER := 0.06
## Jeu entre le haut du pneu (au repos) et le haut du passage de roue (m).
const ARCH_GAP := 0.05


## Hauteur du sol sous le véhicule au repos, dans son repère (suspensions
## enfoncées : l'origine est sous le sol, voir Vehicle.rest_compression).
static func rest_ground(data: VehicleData) -> float:
	return minf(9.8 / pow(TAU * data.suspension_frequency, 2.0), data.suspension_rest)


## Demi-longueur d'un passage de roue (place pour braquer).
static func arch_half_length(data: VehicleData) -> float:
	return data.wheel_radius + 0.07


## Haut du pneu au repos (m, repère du véhicule).
static func wheel_top(data: VehicleData) -> float:
	return rest_ground(data) + data.wheel_radius * 2.0


## Haut de l'ouverture du passage de roue. D'habitude au-dessus du pneu ; sur
## une caisse trop basse (sportive), au ras du capot : le haut du pneu est
## alors caché sous un bossage d'aile.
static func arch_top(data: VehicleData) -> float:
	var top := data.ground_clearance + data.body_size.y
	var opening := minf(wheel_top(data) + ARCH_GAP, top - FENDER)
	if opening < wheel_top(data) + 0.01:
		return minf(top, wheel_top(data) + ARCH_GAP)
	return opening


## Haut de l'aile : le capot, ou un bossage s'il faut couvrir le pneu.
static func fender_top(data: VehicleData) -> float:
	return maxf(data.ground_clearance + data.body_size.y, wheel_top(data) + 0.04)


## Centre d'une roue qui remonte (suspension écrasée) : jamais à travers l'aile.
static func max_wheel_center(data: VehicleData) -> float:
	return fender_top(data) - 0.03 - data.wheel_radius


## La caisse découpée de body_parts() sert-elle à ce modèle ? Oui pour les
## voitures et la voiturette ; les deux-roues, le quad et le buggy ont la leur.
static func uses_body_parts(data: VehicleData) -> bool:
	return not data.is_open() or data.body_style == &"golfcart"


## La caisse en boîtes [AABB, genre] : pleine entre les roues et aux deux
## bouts ; autour de chaque essieu, un bloc central étroit (entre les roues,
## habillé de noir sur ses flancs : &"sombre") et une aile au-dessus de la
## roue (&"aile" ; &"bossage" pour la partie qui dépasse du capot). Le reste
## est &"peinture". Les roues restent visibles de profil.
static func body_parts(data: VehicleData) -> Array:
	var s := data.body_size
	var bottom := data.ground_clearance
	var top := bottom + s.y
	var arch := arch_half_length(data)
	var a_top := arch_top(data)
	var f_top := fender_top(data)
	var half_x := s.x * 0.5
	var parts: Array = []
	var axles: Array[float] = [-data.wheelbase * 0.5, data.wheelbase * 0.5]
	# Morceaux pleins le long de la caisse, entre les passages de roue.
	var cuts: Array[float] = [-s.z * 0.5]
	for z in axles:
		cuts.append(clampf(z - arch, -s.z * 0.5, s.z * 0.5))
		cuts.append(clampf(z + arch, -s.z * 0.5, s.z * 0.5))
	cuts.append(s.z * 0.5)
	for i in range(0, cuts.size(), 2):
		if cuts[i + 1] - cuts[i] > 0.01:
			parts.append([AABB(Vector3(-half_x, bottom, cuts[i]), Vector3(s.x, s.y, cuts[i + 1] - cuts[i])), &"peinture"])
	for j in axles.size():
		var z0 := cuts[1 + j * 2]
		var z1 := cuts[2 + j * 2]
		# Les roues avant braquent : passage plus profond vers l'intérieur.
		var inner := data.track_width * 0.5 - data.wheel_width * 0.5 - (0.12 if j == 0 else 0.05)
		parts.append([AABB(Vector3(-inner, bottom, z0), Vector3(inner * 2.0, s.y, z1 - z0)), &"peinture"])
		for side: float in [-1.0, 1.0]:
			var liner_x := inner + 0.005 if side > 0.0 else -inner - 0.015
			parts.append([AABB(Vector3(liner_x, bottom, z0), Vector3(0.01, a_top - bottom, z1 - z0)), &"sombre"])
			var fender_x := inner if side > 0.0 else -half_x
			if top - a_top > 0.001:
				parts.append([AABB(Vector3(fender_x, a_top, z0), Vector3(half_x - inner, top - a_top, z1 - z0)), &"aile"])
			if f_top - top > 0.001:
				parts.append([AABB(Vector3(fender_x, top, z0), Vector3(half_x - inner, f_top - top, z1 - z0)), &"bossage"])
	return parts


## Bossage d'aile : une boîte aux extrémités en pente (plus longue en bas).
static func _add_bulge(kit: MeshKit, box: AABB, color: Color) -> void:
	var slope := minf(box.size.y * 1.2, box.size.z * 0.25)
	var p: Array[Vector3] = []
	for i in 8:
		var x := box.end.x if i & 1 else box.position.x
		var up := (i & 2) != 0
		var y := box.end.y if up else box.position.y
		var z := box.end.z if i & 4 else box.position.z
		if up:
			z += -slope if i & 4 else slope
		p.append(Vector3(x, y, z))
	kit.add_hexahedron(p, color)


## Habitacle creux : bas de caisse, toit, montants, sièges et tableau de bord
## sombres, vitres teintées transparentes (on voit qui conduit).
static func _add_cabin(kit: MeshKit, glass: MeshKit, data: VehicleData, paint: Color) -> void:
	var cabin := data.cabin_size
	var cz := data.cabin_offset_z
	var floor_y := data.ground_clearance + data.body_size.y
	var belt := cabin.y * 0.22
	var roof := cabin.y * 0.16
	var pillar := 0.08
	var window := cabin.y - belt - roof
	var window_y := floor_y + belt + window * 0.5
	kit.add_box(Vector3(cabin.x, belt, cabin.z), _at(0, floor_y + belt * 0.5, cz), paint)
	kit.add_box(Vector3(cabin.x, roof, cabin.z), _at(0, floor_y + cabin.y - roof * 0.5, cz), paint)
	var stations: Array[float] = [-1.0, 1.0]
	if cabin.z > 1.9:
		stations.append(0.0)
	for sx: float in [-1.0, 1.0]:
		for sz in stations:
			var z := cz + sz * (cabin.z * 0.5 - pillar * 0.5)
			kit.add_box(Vector3(pillar, window, pillar), _at(sx * (cabin.x * 0.5 - pillar * 0.5), window_y, z), paint)
	# Intérieur : plancher, tableau de bord, dossiers des sièges avant.
	var inside := Vector3(cabin.x - 0.1, 0.04, cabin.z - 0.1)
	kit.add_box(inside, _at(0, floor_y + belt + 0.02, cz), DARK)
	var front := cz - cabin.z * 0.5
	kit.add_box(Vector3(cabin.x - 0.12, 0.14, 0.32), _at(0, floor_y + belt + 0.07, front + 0.2), DARK)
	var seat_z := front + 0.75 + 0.32
	for sx: float in [-1.0, 1.0]:
		kit.add_box(Vector3(cabin.x * 0.36, window * 0.75, 0.1), _at(sx * data.track_width * 0.22, floor_y + belt + window * 0.37, seat_z), TRIM)
	glass.add_box(Vector3(cabin.x - 0.02, window, cabin.z - 0.02), _at(0, window_y, cz), GLASS)


static func glass_material() -> ShaderMaterial:
	if _glass_material == null:
		_glass_material = ShaderMaterial.new()
		_glass_material.shader = GLASS_SHADER
	return _glass_material


## Roue (pneu aux flancs arrondis, jante selon la richesse : tôle à trous,
## enjoliveur, jante chromée à cinq branches ; on la voit tourner), axe le long de X.
static func build_wheel(data: VehicleData, left: bool) -> Node3D:
	var key := "roue/%s/%.2f/%.2f/%s" % [data.wealth_tier, data.wheel_radius, data.wheel_width, left]
	if not _meshes.has(key):
		_meshes[key] = _wheel_kit(data, left).commit(MeshKit.vertex_color_material(0.8))
	var holder := MeshInstance3D.new()
	holder.mesh = _meshes[key]
	return holder


static func _wheel_kit(data: VehicleData, left: bool) -> MeshKit:
	var kit := MeshKit.new()
	var r := data.wheel_radius
	var w := data.wheel_width
	# Cylindres le long de X : leur axe Y local devient −X.
	var axis := Basis(Vector3.BACK, PI * 0.5)
	var bead := w * 0.14
	kit.add_cylinder(r, r, w - bead * 2.0, 16, Transform3D(axis, Vector3.ZERO), TIRE)
	kit.add_cylinder(r * 0.86, r, bead, 16, Transform3D(axis, Vector3((w - bead) * 0.5, 0, 0)), TIRE)
	kit.add_cylinder(r, r * 0.86, bead, 16, Transform3D(axis, Vector3(-(w - bead) * 0.5, 0, 0)), TIRE)
	var side := -1.0 if left else 1.0
	var face := side * (w * 0.5 - bead * 0.5)
	var hub := Transform3D(axis, Vector3(face, 0, 0))
	var spin := func(angle: float, offset: Vector3) -> Transform3D:
		return Transform3D(Basis(Vector3.RIGHT, angle), Vector3(face + side * offset.x, offset.y, offset.z))
	match data.wealth_tier:
		0:
			# Jante en tôle peinte, quatre trous, écrou central.
			kit.add_cylinder(r * 0.6, r * 0.6, bead + 0.012, 12, hub, Color(0.3, 0.3, 0.32))
			for i in 4:
				var a := TAU * i / 4.0 + PI * 0.25
				kit.add_box(Vector3(0.012, r * 0.13, r * 0.13), spin.call(a, Vector3(0.012, cos(a) * r * 0.36, sin(a) * r * 0.36)), DARK)
			kit.add_cylinder(r * 0.14, r * 0.14, bead + 0.03, 6, hub, TRIM)
		1:
			# Enjoliveur bombé à fentes.
			kit.add_cylinder(r * 0.66, r * 0.66, bead + 0.01, 14, hub, RIM)
			kit.add_cylinder(r * 0.5, r * 0.5, bead + 0.026, 14, hub, Color(0.86, 0.86, 0.88, BlenderModel.CHROME))
			for i in 8:
				var a := TAU * i / 8.0
				kit.add_box(Vector3(0.01, r * 0.08, r * 0.16), spin.call(a, Vector3(0.008, cos(a) * r * 0.58, sin(a) * r * 0.58)), DARK)
			kit.add_cylinder(r * 0.12, r * 0.12, bead + 0.04, 8, hub, CHROME)
		_:
			# Jante chromée (ou noire, tout-terrain) à cinq branches.
			var spoke := CHROME if data.wealth_tier == 2 else Color(0.2, 0.2, 0.22)
			kit.add_cylinder(r * 0.66, r * 0.66, bead + 0.004, 16, hub, DARK)
			kit.add_cylinder(r * 0.66, r * 0.6, bead + 0.016, 16, Transform3D(axis, Vector3(face + side * 0.002, 0, 0)), spoke)
			kit.add_cylinder(r * 0.56, r * 0.56, bead + 0.018, 16, hub, Color(0.06, 0.06, 0.07))
			for i in 5:
				var a := TAU * i / 5.0
				kit.add_box(Vector3(0.02, r * 0.14, r * 0.5), spin.call(a, Vector3(0.012, cos(a + PI * 0.5) * r * 0.28, sin(a + PI * 0.5) * r * 0.28)), spoke)
			kit.add_cylinder(r * 0.16, r * 0.16, bead + 0.04, 10, hub, spoke)
	return kit


static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


static func build_wheel_particles() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = 20
	ParticleBuffer.blank(p)
	p.lifetime = 0.9
	p.local_coords = false
	p.direction = Vector3(0, 1, 0)
	p.spread = 60.0
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 2.0
	p.gravity = Vector3(0, 0.5, 0)
	p.damping_min = 1.0
	p.damping_max = 2.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.4))
	curve.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = curve
	var quad := QuadMesh.new()
	quad.size = Vector2(1.1, 1.1)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	# Sans elle, une particule pas encore née (échelle zéro) est dessinée en
	# grand et en noir (premier dérapage de chaque voiture).
	mat.billboard_keep_scale = true
	mat.albedo_color = Color(1, 1, 1, 0.5)
	mat.albedo_texture = _puff_texture()
	quad.material = mat
	p.mesh = quad
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.8))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = fade
	return p


## Bouffée ronde et douce générée en code (aucune image à importer).
static func _puff_texture() -> GradientTexture2D:
	if _puff:
		return _puff
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.45, Color(1, 1, 1, 0.6))
	_puff = GradientTexture2D.new()
	_puff.gradient = g
	_puff.fill = GradientTexture2D.FILL_RADIAL
	_puff.fill_from = Vector2(0.5, 0.5)
	_puff.fill_to = Vector2(1.0, 0.5)
	_puff.width = 64
	_puff.height = 64
	return _puff


static func dust_color(surface: Surfaces.Type) -> Color:
	match surface:
		Surfaces.Type.DIRT:
			return Color(0.6, 0.45, 0.3)
		Surfaces.Type.SAND:
			return Color(0.92, 0.84, 0.62)
		Surfaces.Type.MUD:
			return Color(0.28, 0.2, 0.12)
		Surfaces.Type.GRASS:
			return Color(0.35, 0.55, 0.25)
		Surfaces.Type.GRAVEL:
			return Color(0.6, 0.58, 0.55)
	# Fumée de pneus sur les surfaces dures.
	return Color(0.9, 0.9, 0.9)
