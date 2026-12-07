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
const TRIM := Color(0.25, 0.25, 0.27)
const GLASS := Color(0.12, 0.16, 0.22)
const CHROME := Color(0.8, 0.8, 0.82)
const WOOD := Color(0.45, 0.27, 0.12)
const HEADLIGHT := Color(1.0, 0.95, 0.75)
const TAILLIGHT := Color(0.9, 0.08, 0.05)
const TIRE := Color(0.07, 0.07, 0.08)
const RIM := Color(0.7, 0.7, 0.72)


## Carrosserie complète en un seul maillage (trois surfaces : peinture, feux
## lumineux, vitres teintées), soit trois appels de dessin par voiture.
## `paint` remplace la couleur des données (voitures garées variées).
static func build(data: VehicleData, paint := Color(-1, 0, 0)) -> Node3D:
	var color := data.body_color if paint.r < 0.0 else paint
	var key := "%s/%s" % [data.resource_path if data.resource_path else str(data.get_instance_id()), color.to_html()]
	if not _meshes.has(key):
		_meshes[key] = _build_body_mesh(data, color)
	var instance := MeshInstance3D.new()
	instance.name = "Modele"
	instance.mesh = _meshes[key]
	if data.body_style == &"police":
		instance.add_child(_light_bar(data))
	return instance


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
	return bar


static func _build_body_mesh(data: VehicleData, paint: Color) -> ArrayMesh:
	var kit := MeshKit.new()
	var lights := MeshKit.new()
	var glass := MeshKit.new()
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
				kit.add_box(Vector3(0.03, 0.12, doors), _at(side * (s.x * 0.5 + 0.012), body_y + 0.08, 0.0), Color(0.15, 0.3, 0.75))
			kit.add_box(Vector3(s.x * 0.7, 0.3, 0.12), _at(0, bottom + 0.2, -s.z * 0.5 - 0.16), DARK)
			kit.add_box(Vector3(cabin.x * 0.8, 0.05, 0.3), _at(0, bottom + s.y + cabin.y + 0.025, cz - 0.1), DARK)
		&"offroad":
			# Arceau et roue de secours.
			kit.add_box(Vector3(cabin.x * 0.95, 0.06, cabin.z * 0.9), _at(0, bottom + s.y + cabin.y + 0.08, cz), DARK)
			var spare := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, body_y + 0.1, s.z * 0.5 + data.wheel_width * 0.5 + 0.02))
			kit.add_cylinder(data.wheel_radius, data.wheel_radius, data.wheel_width, 12, spare, TIRE)
	var mesh := kit.commit(MeshKit.vertex_color_material(0.55))
	mesh = lights.commit(MeshKit.vertex_color_material(0.4, true), mesh)
	return glass.commit(glass_material(), mesh)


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


## Roue (pneu + jante à rayons, pour qu'on la voie tourner), axe le long de X.
static func build_wheel(data: VehicleData, left: bool) -> Node3D:
	var key := "roue/%s/%.2f/%.2f/%s" % [data.wealth_tier, data.wheel_radius, data.wheel_width, left]
	if not _meshes.has(key):
		var kit := MeshKit.new()
		var r := data.wheel_radius
		var w := data.wheel_width
		var axis := Basis(Vector3.BACK, PI * 0.5)
		kit.add_cylinder(r, r, w, 14, Transform3D(axis, Vector3.ZERO), TIRE)
		var outside := (-1.0 if left else 1.0) * (w * 0.5 + 0.01)
		kit.add_cylinder(r * 0.55, r * 0.55, 0.02, 8, Transform3D(axis, Vector3(outside, 0, 0)), RIM)
		var spoke := CHROME if data.wealth_tier >= 2 else TRIM
		for i in 3:
			var b := Basis(Vector3.RIGHT, PI * i / 3.0)
			kit.add_box(Vector3(0.03, r * 1.0, 0.06), Transform3D(b, Vector3(outside * 1.05, 0, 0)), spoke)
		_meshes[key] = kit.commit(MeshKit.vertex_color_material(0.8))
	var holder := MeshInstance3D.new()
	holder.mesh = _meshes[key]
	return holder


static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


static func build_wheel_particles() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = 20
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
