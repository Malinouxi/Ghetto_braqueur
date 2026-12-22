class_name LandmarkModel
extends RefCounted
## Bâtiments publics et industriels de Puerto Ghetto : mairie et église
## (modélisées dans Blender), caserne des pompiers, poste, école, garage de
## Tío Fredo, casse du Ferrailleur, déchetterie, entrepôts du port, hangars
## de l'aérodrome et centre commercial des Palmiers (modélisés ici, boîtes
## low-poly).
##
## Même repère que ServiceModel : centre de l'emprise, plancher en y = 0
## (le terrain de la cour peut être plus bas, jusqu'à `foundation` − 0,3),
## x le long de la rue, la rue vers −Z.

const MAIRIE := &"mairie"
const EGLISE := &"eglise"
const CASERNE := &"caserne"
const POSTE := &"poste"
const ECOLE := &"ecole"
const GARAGE := &"garage"
const CASSE := &"casse"
const DECHETTERIE := &"dechetterie"
const ENTREPOT := &"entrepot"
const HANGAR := &"hangar"
## Planque (J5) : la laverie de Chucho, son studio à l'étage.
const PLANQUE := &"planque"
## Centre commercial des Palmiers (J6) : galerie marchande, parking devant
## (IslandMap.lots, ajouté en fin de génération, voir mall_lot()).
const CENTRE := &"centre_commercial"
## Braquages (J8) : la Banque Centrale (hall, guichets, bureau du directeur,
## chambre forte) et la bijouterie Oro Puro (vitrines, arrière-boutique et son
## coffre), où l'on entre.
const BANQUE := &"banque"
const BIJOUTERIE := &"bijouterie"
## Les Affaires (1/6) : les business à vendre (BusinessData.building) : salle
## d'arcade, vidéo-club, discothèque et le food truck de la Grande Plage.
const ARCADE := &"arcade"
const VIDEOCLUB := &"videoclub"
const DISCO := &"disco"
const FOODTRUCK := &"foodtruck"
## Intérieurs : le musée d'art et d'histoire (portique, verrière ; on entre,
## MuseePlan).
const MUSEE := &"musee"
## Base militaire de Punta Pólvora (jalon « Intérieurs ») : un enclos à ciel
## ouvert, et son bunker sous terre (monte-charge, rampe du hangar).
const BASE := &"base_militaire"
## Acte 4 : le casino-hôtel *Le Flamant Rose* (salle de jeu où l'on entre,
## voir CasinoModel).
const CASINO := &"casino"
## Hauteur sous plafond du hall de la banque, épaisseur des murs.
const BANK_CEILING := 6.0
const WALL := 0.4
## Boutiques de la galerie, de gauche à droite vu de la rue (enseigne, néon).
## Non typé exprès (voir PropMeshes.TOWELS).
const MALL_SHOPS := [
	["VIDEOCLUB BETAMAX", Color(0.3, 0.6, 1.0)], ["MODAS LOLA", Color(1.0, 0.3, 0.7)],
	["ARCADE 2000", Color(0.3, 1.0, 0.5)], ["HELADOS POLO", Color(1.0, 0.85, 0.3)],
	["FOTO 1 HORA", Color(1.0, 0.45, 0.2)], ["ZAPATOS TACÓN", Color(0.8, 0.4, 1.0)],
]
const MALL_BAY := 6.6
## Clients devant la galerie (points de scénario, voir mall_points()).
const POINT_KINDS: Array[StringName] = [&"galerie", &"guichetier", &"client_banque", &"bijoutier", &"client_bijou",
		&"croupier", &"joueur"]

## Emprise : largeur (le long de la rue), hauteur, profondeur (cour comprise).
const SIZES := {
	&"mairie": Vector3(32.0, 25.0, 30.0),
	&"eglise": Vector3(18.0, 22.5, 32.0),
	&"caserne": Vector3(22.0, 16.2, 20.0),
	&"poste": Vector3(16.0, 7.2, 15.0),
	&"ecole": Vector3(30.0, 7.4, 30.0),
	&"garage": Vector3(18.0, 7.0, 18.0),
	&"casse": Vector3(44.0, 10.0, 36.0),
	&"dechetterie": Vector3(36.0, 3.0, 30.0),
	&"entrepot": Vector3(30.0, 10.0, 26.0),
	&"hangar": Vector3(34.0, 12.0, 32.0),
	&"planque": Vector3(12.0, 9.0, 12.0),
	&"centre_commercial": Vector3(48.0, 11.0, 44.0),
	&"banque": Vector3(26.0, 9.0, 26.0),
	&"bijouterie": Vector3(14.0, 6.0, 16.0),
	&"arcade": Vector3(14.0, 6.6, 14.0),
	&"videoclub": Vector3(12.0, 7.0, 13.0),
	&"disco": Vector3(24.0, 8.5, 22.0),
	&"foodtruck": Vector3(13.0, 4.0, 10.0),
	&"musee": Vector3(40.0, 12.0, 36.0),
	&"base_militaire": Vector3(64.0, 9.0, 56.0),
	&"casino": CasinoModel.SIZE,
}
## Profondeur de la cour, du parvis ou de l'aire devant le bâtiment (m).
## Casse et déchetterie : tout est cour.
const COURTYARDS := {
	&"mairie": 11.0, &"eglise": 8.0, &"caserne": 6.0, &"poste": 5.0, &"ecole": 16.0,
	&"garage": 7.0, &"casse": 0.0, &"dechetterie": 0.0, &"entrepot": 6.0, &"hangar": 6.0,
	&"planque": 2.5, &"centre_commercial": 24.0, &"banque": 6.0, &"bijouterie": 3.0,
	&"arcade": 3.0, &"videoclub": 3.0, &"disco": 7.0, &"foodtruck": 10.0,
	&"musee": 10.0, &"base_militaire": 0.0, &"casino": CasinoModel.COURTYARD,
}
## Modèles faits dans Blender (glTF). Les couleurs viennent des matériaux ;
## un matériau dont le nom commence par « lumiere » brille la nuit, par
## « vitre » est vitré.
const BLENDER_MODELS := {
	&"mairie": "res://models/buildings/mairie.glb",
	&"eglise": "res://models/buildings/eglise.glb",
}
const CHAIN_LINK_SHADER := preload("res://shaders/chain_link.gdshader")

const WHITE := Color(0.92, 0.91, 0.86)
const CONCRETE := Color(0.55, 0.54, 0.52)
const DARK := Color(0.07, 0.07, 0.09)
const GLASS := Color(0.16, 0.22, 0.3)
const WINDOW_LIT := Color(1.0, 0.9, 0.62)
const RUST := Color(0.45, 0.24, 0.14)
const STEEL := Color(0.55, 0.57, 0.6)
const IRON := Color(0.16, 0.16, 0.18)
const WOOD := Color(0.5, 0.36, 0.22)
const FIRE_RED := Color(0.75, 0.1, 0.08)
const TIRE := Color(0.07, 0.07, 0.07)
const YELLOW := Color(0.95, 0.75, 0.1)
## Carrosseries délavées de la casse.
const WRECK_COLORS: Array[Color] = [
	Color(0.5, 0.22, 0.16), Color(0.3, 0.36, 0.48), Color(0.55, 0.52, 0.42), Color(0.32, 0.42, 0.3),
	Color(0.62, 0.58, 0.5), Color(0.45, 0.3, 0.2), Color(0.6, 0.45, 0.2), Color(0.35, 0.33, 0.34),
]
## Murs des entrepôts (un par numéro).
const WAREHOUSE_COLORS: Array[Color] = [
	Color(0.62, 0.66, 0.68), Color(0.52, 0.6, 0.5), Color(0.7, 0.47, 0.33),
]

static var _chain_link: ShaderMaterial


static func has_kind(kind: StringName) -> bool:
	return SIZES.has(kind)


static func size_of(kind: StringName) -> Vector3:
	return SIZES[kind]


## Façade du bâtiment (z local), derrière la cour.
static func facade_z(kind: StringName) -> float:
	return -size_of(kind).z * 0.5 + float(COURTYARDS[kind])


## Devant l'entrée, dans la cour : on y arrive en se téléportant.
static func exit_local(kind: StringName) -> Vector3:
	if kind == PLANQUE:
		return door_local(kind) + Vector3(0.0, 0.0, -1.3)
	return Vector3(5.5 if kind == MAIRIE else 0.0, 0.0, -size_of(kind).z * 0.5 + 2.5)


## Porte vitrée de la laverie de la planque (x local) : on y entre (PlanquePlan).
const PLANQUE_SHOP_DOOR := -3.6


## Porte de l'escalier du studio de Chucho (sur le trottoir, au pied de la
## façade) : on y dort et on y sauvegarde.
static func door_local(kind: StringName) -> Vector3:
	return Vector3(size_of(kind).x * 0.5 - 1.6, 0.0, facade_z(kind) - 0.1)


## Les Affaires (1/6) : là où elle achète le business et vide sa caisse
## (devant la porte, le bureau ou le passe-plat).
static func counter_local(kind: StringName) -> Vector3:
	var fz := facade_z(kind)
	match kind:
		GARAGE:
			return Vector3(7.2, 0.0, fz - 1.1)
		VIDEOCLUB:
			return Vector3(size_of(kind).x * 0.5 - 1.6, 0.0, fz - 1.4)
		DISCO:
			return Vector3(0.0, 0.0, fz - 2.2)
		FOODTRUCK:
			return Vector3(-1.1, 0.0, size_of(kind).z * 0.5 - 3.9)
	return Vector3(0.0, 0.0, fz - 1.6)


## Matériau du grillage des clôtures (partagé).
static func chain_link_material() -> ShaderMaterial:
	if _chain_link == null:
		_chain_link = ShaderMaterial.new()
		_chain_link.shader = CHAIN_LINK_SHADER
	return _chain_link


## Enseignes : [texte, position locale, hauteur des lettres (m), couleur].
## `variant` : numéro du bâtiment parmi ceux du même genre (entrepôt 1, 2...).
static func signs(kind: StringName, variant := 0) -> Array:
	var s := size_of(kind)
	var front := -s.z * 0.5
	var fz := facade_z(kind)
	match kind:
		MAIRIE:
			return [["AYUNTAMIENTO", Vector3(0.0, 9.35, fz - 3.05), 0.8, Color(0.25, 0.18, 0.1)]]
		CASERNE:
			return [
				["BOMBEROS", Vector3(0.0, 7.75, fz - 0.2), 0.75, Color(1.0, 0.95, 0.85)],
				["ESTACIÓN Nº 1 · SI ARDE, LLAME", Vector3(0.0, 7.1, fz - 0.2), 0.24, Color(1, 1, 1)],
			]
		POSTE:
			return [
				["CORREOS", Vector3(0.0, 6.05, fz - 0.25), 0.9, Color(1.0, 0.85, 0.15)],
				["LENTO PERO SEGURO", Vector3(0.0, 3.05, fz - 1.75), 0.26, Color(0.1, 0.15, 0.4)],
			]
		ECOLE:
			return [
				["ESCUELA PÚBLICA Nº 3", Vector3(0.0, 6.45, fz - 0.2), 0.75, Color(0.15, 0.4, 0.25)],
				["SILENCIO · SE APRENDE (A VECES)", Vector3(0.0, 3.25, fz - 2.25), 0.2, Color(1, 1, 1)],
			]
		GARAGE:
			return [
				["TALLER TÍO FREDO", Vector3(0.0, 6.0, fz - 0.65), 0.85, Color(1.0, 0.88, 0.2)],
				["SE REPARA TODO · NO SE PREGUNTA NADA", Vector3(-0.3, 4.35, fz - 0.12), 0.24, Color(1, 1, 1)],
			]
		CASSE:
			return [
				["CHATARRERÍA EL FERRAILLEUR", Vector3(0.0, 4.75, front - 0.12), 0.62, Color(1.0, 0.85, 0.3)],
				["COMPRAMOS SU COCHE (CON O SIN PAPELES)", Vector3(-12.5, 1.6, front - 0.12), 0.3, Color(1, 1, 1)],
			]
		DECHETTERIE:
			var out := [
				["PUNTO LIMPIO", Vector3(8.0, 2.6, front - 0.1), 0.6, Color(0.3, 0.95, 0.45)],
				["(O CASI)", Vector3(8.0, 1.85, front - 0.1), 0.3, Color(1, 1, 1)],
			]
			var labels := ["MADERA", "CHATARRA", "ESCOMBROS", "PAPEL", "VARIOS"]
			for i in labels.size():
				out.append([labels[i], Vector3(_bin_x(i), 2.45, 7.24), 0.26, Color(1, 1, 1)])
			return out
		ENTREPOT:
			return [
				["ALMACÉN %d" % (variant + 1), Vector3(-4.5, 7.05, fz - 0.2), 1.0, Color(1, 1, 1)],
				["IMPORT · EXPORT", Vector3(-11.7, 2.8, fz - 0.2), 0.32, Color(1, 1, 1)],
				["NO SE ACEPTAN PREGUNTAS", Vector3(-11.7, 2.25, fz - 0.2), 0.22, Color(1, 1, 1)],
			]
		PLANQUE:
			var door := door_local(kind)
			return [
				["LAVANDERÍA BURBUJAS", Vector3(-1.2, 3.55, fz - 0.42), 0.48, Color(0.55, 0.95, 1.0)],
				["SE LAVA TODO · HASTA EL DINERO", Vector3(-1.2, 0.35, fz - 0.08), 0.15, Color(1, 1, 1)],
				["CHUCHO · 1er PISO", Vector3(door.x, 2.55, fz - 0.08), 0.13, Color(1.0, 0.9, 0.5)],
				["NO MOLESTAR (DUERMO)", Vector3(door.x, 2.3, fz - 0.08), 0.09, Color(1.0, 0.9, 0.5)],
			]
		HANGAR:
			return [
				["HANGAR %d" % (variant + 1), Vector3(0.0, 9.7, fz - 0.1), 1.3, Color(0.15, 0.2, 0.35)],
				["AEROCLUB PUERTO GHETTO", Vector3(0.0, 8.55, fz - 0.1), 0.42, Color(0.75, 0.15, 0.12)],
			]
		BANQUE:
			return [
				["BANCO CENTRAL", Vector3(0.0, 7.7, fz - 2.62), 0.95, Color(0.95, 0.85, 0.5)],
				["DE PUERTO GHETTO", Vector3(0.0, 7.05, fz - 2.62), 0.42, Color(0.95, 0.85, 0.5)],
				["SU DINERO ESTÁ SEGURO (CASI)", Vector3(-8.25, 5.95, fz - 0.28), 0.2, Color(1, 1, 1)],
				["CAJA FUERTE · PROHIBIDO EL PASO", Vector3(7.0, 3.45, BANK_PARTITION - VAULT_WALL * 0.5 - 0.06), 0.16, Color(1.0, 0.85, 0.3)],
			]
		BIJOUTERIE:
			return [
				["JOYERÍA ORO PURO", Vector3(0.0, 4.35, fz - 0.42), 0.6, Color(1.0, 0.82, 0.3)],
				["QUILATES Y CONFIANZA DESDE 1979", Vector3(0.0, 3.75, fz - 0.42), 0.18, Color(1, 1, 1)],
			]
		ARCADE:
			return [
				["ARCADE GALAXIA", Vector3(0.0, 4.55, fz - 0.37), 0.75, Color(0.3, 1.0, 0.85)],
				["INSERT COIN · 25 CENTAVOS", Vector3(0.0, 3.4, fz - 0.06), 0.2, Color(1.0, 0.6, 0.95)],
			]
		VIDEOCLUB:
			return [
				["VHS PARADISO", Vector3(0.0, 4.05, fz - 0.09), 0.7, Color(1.0, 0.95, 0.7)],
				["ALQUILER · REBOBINE, POR FAVOR", Vector3(-1.2, 3.35, fz - 0.09), 0.18, Color(1, 1, 1)],
				["DEVOLUCIONES", Vector3(-s.x * 0.5 - 0.4, 1.2, fz - 0.87), 0.09, Color(1, 1, 1)],
			]
		DISCO:
			return [
				["SATURNO", Vector3(0.0, 3.4, fz - 3.02), 0.3, Color(1.0, 0.4, 0.85)],
				["DISCOTECA SATURNO", Vector3(0.0, 4.4, fz - 0.08), 0.6, Color(1.0, 0.85, 0.4)],
				["SOLO GENTE GUAPA (Y SUS AMIGOS)", Vector3(0.0, 1.25, fz - 3.62), 0.14, Color(1, 1, 1)],
			]
		FOODTRUCK:
			var truck := Vector3(-0.8, 0.0, s.z * 0.5 - 1.6)
			return [
				["EL CUBANO", truck + Vector3(-0.3, 3.5, -0.5), 0.3, Color(0.85, 0.15, 0.15)],
				["SÁNDWICH · CAFÉ · CHISMES", truck + Vector3(-0.3, 1.0, -1.7), 0.12, Color(0.1, 0.4, 0.4)],
			]
		MUSEE:
			return [
				["MUSEO DE ARTE E HISTORIA", Vector3(0.0, 8.5, fz - MUSEUM_PORTICO - 0.48), 0.7, Color(0.3, 0.22, 0.12)],
				["EL ORO DE LOS INCAS", Vector3(-7.5, 5.2, fz - 0.12), 0.32, Color(1.0, 0.85, 0.35)],
				["EL ORO DE LOS INCAS", Vector3(7.5, 5.2, fz - 0.12), 0.32, Color(1.0, 0.85, 0.35)],
				["ENTRADA GRATIS LOS DOMINGOS · CERRADO LOS DOMINGOS", Vector3(0.0, 3.6, fz - 0.12), 0.16, Color(1, 1, 1)],
			]
		BASE:
			var hz := s.z * 0.5 - 0.2
			return [
				["ZONA MILITAR", Vector3(0.0, 4.55, -hz - 0.32), 0.7, Color(1.0, 0.85, 0.2)],
				["BASE PUNTA PÓLVORA", Vector3(0.0, 3.75, -hz - 0.32), 0.36, Color(1, 1, 1)],
				["PROHIBIDO EL PASO · SE DISPARA SIN AVISO (Y CON AVISO)", Vector3(-12.0, 2.2, -hz - 0.08), 0.2, Color(1, 1, 1)],
				["ARMERÍA", Vector3(BASE_ARMORY.x, 3.2, BASE_ARMORY.z - BASE_ARMORY_SIZE.z * 0.5 - 0.06), 0.5, Color(1.0, 0.85, 0.2)],
				["ASCENSOR · NIVEL -1 · SOLO PERSONAL", Vector3(0.0, 3.05, BASE_LIFT_Z - 0.06), 0.2, Color(1.0, 0.85, 0.2)],
				["HANGAR 2 · RAMPA", Vector3(BASE_HANGAR.get_center().x, 5.9, BASE_HANGAR.position.y - 0.06), 0.5, Color(1, 1, 1)],
			]
		CASINO:
			return CasinoModel.signs()
		CENTRE:
			# Devant le fronton (face avant en fz − 1,1), le bandeau de l'auvent
			# (fz − 2,9) et le panneau du pylône (front + 1,55).
			var out := [
				["PLAZA LAS PALMERAS", Vector3(0.0, 9.1, fz - 1.16), 0.65, Color(1.0, 0.5, 0.8)],
				["TODO BAJO UN MISMO TECHO (CON GOTERAS)", Vector3(0.0, 3.25, fz - 1.16), 0.16, Color(1, 1, 1)],
				["PLAZA", Vector3(s.x * 0.5 - 2.5, 8.65, front + 1.5), 0.9, Color(1.0, 0.95, 0.9)],
				["PALMERAS", Vector3(s.x * 0.5 - 2.5, 7.65, front + 1.5), 0.62, Color(0.3, 1.0, 0.9)],
				["ABIERTO HASTA LAS 22 H", Vector3(s.x * 0.5 - 2.5, 6.95, front + 1.5), 0.24, Color(1, 1, 1)],
			]
			for i in MALL_SHOPS.size():
				out.append([MALL_SHOPS[i][0], Vector3(_mall_bay_x(i), 3.95, fz - 2.92), 0.36, MALL_SHOPS[i][1]])
			return out
	return []


## Maillage (murs, lumières, vitres, grillages) et formes de collision.
## Renvoie {"mesh": ArrayMesh, "shapes": [[Shape3D, Transform3D], ...]}.
static func build(kind: StringName, foundation: float, variant := 0) -> Dictionary:
	var parts := {
		"main": MeshKit.new(), "lights": MeshKit.new(), "glass": MeshKit.new(), "fence": MeshKit.new(),
		"shapes": [], "ground": -maxf(foundation - 0.3, 0.0) - 0.25, "foundation": foundation,
	}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind) + variant * 7919
	match kind:
		MAIRIE:
			_build_mairie(parts)
		EGLISE:
			_build_eglise(parts)
		CASERNE:
			_build_caserne(parts)
		POSTE:
			_build_poste(parts)
		ECOLE:
			_build_ecole(parts)
		GARAGE:
			_build_garage(parts, rng)
		CASSE:
			_build_casse(parts, rng)
		DECHETTERIE:
			_build_dechetterie(parts, rng)
		ENTREPOT:
			_build_entrepot(parts, variant, rng)
		HANGAR:
			_build_hangar(parts)
		PLANQUE:
			_build_planque(parts)
		CENTRE:
			_build_centre(parts, rng)
		BANQUE:
			_build_banque(parts)
		BIJOUTERIE:
			_build_bijouterie(parts)
		ARCADE:
			_build_arcade(parts)
		VIDEOCLUB:
			_build_videoclub(parts)
		DISCO:
			_build_disco(parts)
		FOODTRUCK:
			_build_foodtruck(parts)
		MUSEE:
			_build_musee(parts)
		BASE:
			_build_base(parts)
		CASINO:
			CasinoModel.build(parts)
	var mesh: ArrayMesh = (parts["main"] as MeshKit).commit(MeshKit.vertex_color_material(0.8))
	(parts["lights"] as MeshKit).commit(MeshKit.vertex_color_material(0.4, true), mesh)
	(parts["glass"] as MeshKit).commit(VehicleModel.glass_material(), mesh)
	(parts["fence"] as MeshKit).commit(chain_link_material(), mesh)
	return {"mesh": mesh, "shapes": parts["shapes"]}


# --- Mairie et église (Blender) -----------------------------------------------------

static func _build_mairie(parts: Dictionary) -> void:
	var s := size_of(MAIRIE)
	var fz := facade_z(MAIRIE)
	var back := s.z * 0.5
	_foundation(parts, s.x - 2.0, fz + 0.2, back - 0.5)
	_add_model(parts, BLENDER_MODELS[MAIRIE], Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, fz)))
	# Corps principal, ailes, perron et tour de l'horloge.
	_shape(parts, Vector3(28.0, 10.0, 15.0), Vector3(0.0, 5.0, fz + 9.0))
	_shape(parts, Vector3(11.0, 1.2, 3.6), Vector3(0.0, 0.6 - 0.6, fz - 1.8))
	_shape(parts, Vector3(5.0, 8.0, 5.0), Vector3(0.0, 14.0, fz + 7.5))
	# Fontaine au milieu de la place.
	var kit: MeshKit = parts["main"]
	var g: float = parts["ground"]
	var at := Vector3(0.0, 0.0, fz - 5.5)
	kit.add_cylinder(2.6, 2.6, 0.6 - g, 10, Transform3D(Basis.IDENTITY, at + Vector3(0, (0.6 + g) * 0.5, 0)), WHITE)
	kit.add_cylinder(2.2, 2.2, 0.1, 10, Transform3D(Basis.IDENTITY, at + Vector3(0, 0.56, 0)), Color(0.25, 0.5, 0.6))
	kit.add_cylinder(0.35, 0.25, 1.6, 6, Transform3D(Basis.IDENTITY, at + Vector3(0, 1.4, 0)), WHITE)
	kit.add_cylinder(1.0, 0.6, 0.3, 8, Transform3D(Basis.IDENTITY, at + Vector3(0, 2.2, 0)), WHITE)
	_shape(parts, Vector3(4.6, 1.2 - g, 4.6), at + Vector3(0, (0.6 + g) * 0.5, 0))
	# Deux palmiers en pot de part et d'autre du perron.
	for side: float in [-1.0, 1.0]:
		var pot := Vector3(side * 8.0, 0.0, fz - 2.0)
		_box(kit, Vector3(1.2, 0.9 - g, 1.2), pot + Vector3(0, (0.9 + g) * 0.5 - 0.0, 0), Color(0.72, 0.42, 0.3))


static func _build_eglise(parts: Dictionary) -> void:
	var s := size_of(EGLISE)
	var fz := facade_z(EGLISE)
	var back := s.z * 0.5
	_foundation(parts, s.x - 2.0, fz + 0.2, back - 0.5)
	_add_model(parts, BLENDER_MODELS[EGLISE], Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, fz)))
	_shape(parts, Vector3(13.0, 11.0, 23.0), Vector3(0.0, 5.5, fz + 11.5))
	_shape(parts, Vector3(5.0, 22.0, 5.0), Vector3(0.0, 11.0, fz + 2.5))
	_shape(parts, Vector3(7.0, 0.8, 2.5), Vector3(0.0, -0.4, fz - 1.25))


## Charge un modèle Blender et ajoute ses triangles aux bonnes surfaces.
static func _add_model(parts: Dictionary, path: String, xform: Transform3D) -> void:
	BlenderModel.add(path, xform, {BlenderModel.MAIN: parts["main"], BlenderModel.LIGHTS: parts["lights"],
			BlenderModel.GLASS: parts["glass"]})


# --- Caserne des pompiers -----------------------------------------------------------

static func _build_caserne(parts: Dictionary) -> void:
	var kind := CASERNE
	var s := size_of(kind)
	var kit: MeshKit = parts["main"]
	var lights: MeshKit = parts["lights"]
	var fz := facade_z(kind)
	var back := s.z * 0.5
	var depth := back - fz
	var cz := (fz + back) * 0.5
	var brick := Color(0.6, 0.24, 0.17)
	# Deux étages ; la tour de séchage dépasse (hauteur de l'emprise).
	var h := 8.4
	_block(parts, s.x, h, depth, cz, brick)
	for y: float in [4.45, h - 0.2]:
		_band(kit, s.x, depth, cz, y, 0.3, WHITE)
	# Trois grandes portes ; celle du milieu est ouverte (le camion est sorti).
	for i in 3:
		var x := (i - 1) * 6.6
		_box(kit, Vector3(5.2, 4.4, 0.2), Vector3(x, 2.2, fz - 0.06), WHITE)
		if i == 1:
			_box(kit, Vector3(4.6, 4.0, 0.1), Vector3(x, 2.0, fz - 0.12), DARK)
			_box(kit, Vector3(4.6, 0.45, 0.5), Vector3(x, 3.8, fz - 0.4), FIRE_RED)
		else:
			_box(kit, Vector3(4.6, 4.0, 0.1), Vector3(x, 2.0, fz - 0.12), FIRE_RED)
			for k in 5:
				_box(kit, Vector3(4.6, 0.06, 0.04), Vector3(x, 0.6 + k * 0.7, fz - 0.18), FIRE_RED.darkened(0.35))
			(parts["glass"] as MeshKit).add_box(Vector3(3.6, 0.45, 0.04), Transform3D(Basis.IDENTITY, Vector3(x, 2.95, fz - 0.19)), GLASS)
	# Étage : fenêtres, enseigne.
	_window_row(parts, -s.x * 0.5 + 1.6, s.x * 0.5 - 1.6, 5.1, 1.5, fz, 2.8, 1.6, 3)
	_box(kit, Vector3(8.4, 1.25, 0.12), Vector3(0.0, 7.55, fz - 0.1), FIRE_RED.darkened(0.2))
	# Tour de séchage des tuyaux, au fond à gauche, avec son gyrophare.
	var tower := Vector3(-s.x * 0.5 + 2.2, 0.0, back - 2.2)
	_solid(parts, Vector3(3.6, 15.0, 3.6), tower + Vector3(0, 7.5, 0), brick.darkened(0.05))
	_box(kit, Vector3(4.0, 0.4, 4.0), tower + Vector3(0, 15.2, 0), WHITE)
	for k in 3:
		(parts["glass"] as MeshKit).add_box(Vector3(0.5, 1.6, 0.04), Transform3D(Basis.IDENTITY, tower + Vector3(0, 9.0 + k * 1.9, -1.82)), GLASS)
	_box(lights, Vector3(0.5, 0.5, 0.5), tower + Vector3(0, 15.65, 0), Color(1.0, 0.15, 0.1))
	_apron(parts, -10.5, 10.5, -s.z * 0.5, fz)


# --- Poste --------------------------------------------------------------------------

static func _build_poste(parts: Dictionary) -> void:
	var kind := POSTE
	var s := size_of(kind)
	var kit: MeshKit = parts["main"]
	var fz := facade_z(kind)
	var back := s.z * 0.5
	var depth := back - fz
	var cz := (fz + back) * 0.5
	var blue := Color(0.1, 0.18, 0.5)
	_block(parts, s.x, s.y, depth, cz, Color(0.93, 0.88, 0.74))
	_band(kit, s.x, depth, cz, 3.4, 0.35, YELLOW)
	_band(kit, s.x, depth, cz, s.y - 0.2, 0.3, blue)
	_window_row(parts, -s.x * 0.5 + 1.5, s.x * 0.5 - 1.5, 0.9, 1.7, fz, 2.6, 1.5, 4, 2.2)
	_window_row(parts, -s.x * 0.5 + 1.5, s.x * 0.5 - 1.5, 4.3, 1.5, fz, 2.6, 1.5, 3, 3.6)
	# Entrée : porte vitrée, auvent jaune, marches.
	_box(kit, Vector3(2.8, 2.8, 0.2), Vector3(0, 1.4, fz - 0.06), DARK)
	(parts["glass"] as MeshKit).add_box(Vector3(2.2, 2.4, 0.05), Transform3D(Basis.IDENTITY, Vector3(0, 1.2, fz - 0.18)), GLASS)
	_box(kit, Vector3(4.2, 0.2, 1.8), Vector3(0, 2.95, fz - 0.9), YELLOW)
	_box(kit, Vector3(4.2, 0.36, 0.06), Vector3(0, 3.05, fz - 1.8), Color(0.98, 0.95, 0.85))
	_steps(parts, 3.6, fz)
	_box(kit, Vector3(6.6, 1.3, 0.15), Vector3(0, 6.05, fz - 0.1), blue)
	# Boîte aux lettres jaune au bord de la cour.
	var g: float = parts["ground"]
	var box_at := Vector3(-s.x * 0.5 + 2.0, 0.0, -s.z * 0.5 + 1.0)
	_box(kit, Vector3(0.12, 0.9 - g, 0.12), box_at + Vector3(0, (0.9 + g) * 0.5, 0), IRON)
	_box(kit, Vector3(0.6, 0.75, 0.45), box_at + Vector3(0, 1.25, 0), YELLOW)
	_box(kit, Vector3(0.4, 0.05, 0.02), box_at + Vector3(0, 1.4, -0.23), DARK)
	_shape(parts, Vector3(0.6, 1.6 - g, 0.45), box_at + Vector3(0, (1.6 + g) * 0.5, 0))


# --- École --------------------------------------------------------------------------

static func _build_ecole(parts: Dictionary) -> void:
	var kind := ECOLE
	var s := size_of(kind)
	var kit: MeshKit = parts["main"]
	var fz := facade_z(kind)
	var back := s.z * 0.5
	var front := -s.z * 0.5
	var depth := back - fz
	var cz := (fz + back) * 0.5
	var green := Color(0.2, 0.52, 0.34)
	var g: float = parts["ground"]
	_block(parts, s.x, s.y, depth, cz, Color(0.95, 0.84, 0.52))
	for y: float in [3.5, s.y - 0.2]:
		_band(kit, s.x, depth, cz, y, 0.3, green)
	_window_row(parts, -s.x * 0.5 + 1.4, s.x * 0.5 - 1.4, 1.0, 1.7, fz, 2.4, 1.7, 5, 2.4)
	_window_row(parts, -s.x * 0.5 + 1.4, s.x * 0.5 - 1.4, 4.2, 1.5, fz, 2.4, 1.7, 4)
	_box(kit, Vector3(3.0, 2.8, 0.2), Vector3(0, 1.4, fz - 0.06), DARK)
	(parts["glass"] as MeshKit).add_box(Vector3(2.4, 2.4, 0.05), Transform3D(Basis.IDENTITY, Vector3(0, 1.2, fz - 0.18)), GLASS)
	_box(kit, Vector3(5.0, 0.22, 2.2), Vector3(0, 3.0, fz - 1.1), green)
	_box(kit, Vector3(5.0, 0.38, 0.06), Vector3(0, 3.25, fz - 2.2), green.darkened(0.2))
	_steps(parts, 4.0, fz)
	_box(kit, Vector3(13.0, 1.1, 0.12), Vector3(0, 6.45, fz - 0.1), Color(0.98, 0.96, 0.88))
	# Cour de récréation grillagée, portail au milieu.
	var hx := s.x * 0.5 - 0.2
	_fence(parts, Vector3(-hx, 0, front + 0.2), Vector3(-2.2, 0, front + 0.2), 2.2)
	_fence(parts, Vector3(2.2, 0, front + 0.2), Vector3(hx, 0, front + 0.2), 2.2)
	for side: float in [-1.0, 1.0]:
		_fence(parts, Vector3(side * hx, 0, front + 0.2), Vector3(side * hx, 0, fz - 0.3), 2.2)
	# Panier de basket et mât du drapeau.
	var hoop := Vector3(s.x * 0.5 - 2.0, 0.0, (front + fz) * 0.5)
	_box(kit, Vector3(0.16, 3.4 - g, 0.16), hoop + Vector3(0.3, (3.4 + g) * 0.5, 0), IRON)
	_box(kit, Vector3(0.06, 1.05, 1.8), hoop + Vector3(0.0, 3.4, 0), Color(0.97, 0.97, 0.95))
	_box(kit, Vector3(0.62, 0.04, 0.62), hoop + Vector3(-0.35, 3.05, 0), Color(0.95, 0.4, 0.1))
	_shape(parts, Vector3(0.3, 4.0 - g, 0.3), hoop + Vector3(0.3, (4.0 + g) * 0.5, 0))
	var pole := Vector3(-s.x * 0.5 + 2.0, 0.0, front + 2.0)
	kit.add_cylinder(0.07, 0.05, 8.0 - g, 6, Transform3D(Basis.IDENTITY, pole + Vector3(0, (8.0 + g) * 0.5, 0)), Color(0.8, 0.8, 0.82))
	for i in 3:
		var c: Color = [Color(0.1, 0.5, 0.25), Color(0.97, 0.97, 0.95), Color(0.85, 0.15, 0.15)][i]
		_box(kit, Vector3(1.6, 0.33, 0.04), pole + Vector3(0.85, 7.6 - i * 0.33, 0.0), c)


# --- Musée d'art et d'histoire ---------------------------------------------------------

const MUSEUM_STONE := Color(0.78, 0.7, 0.56)
const MUSEUM_WHITE := Color(0.97, 0.96, 0.92)
const MUSEUM_BANNER := Color(0.6, 0.08, 0.12)
## Hauteur du corps du musée, du portique et de ses colonnes.
const MUSEUM_HEIGHT := 9.5
const MUSEUM_PORTICO := 4.2


static func _build_musee(parts: Dictionary) -> void:
	var kind := MUSEE
	var s := size_of(kind)
	var kit: MeshKit = parts["main"]
	var fz := facade_z(kind)
	var back := s.z * 0.5
	var depth := back - fz
	var cz := (fz + back) * 0.5
	var g: float = parts["ground"]
	_block(parts, s.x, MUSEUM_HEIGHT, depth, cz, MUSEUM_STONE, false)
	# Corniche, soubassement, pilastres.
	_band(kit, s.x, depth, cz, MUSEUM_HEIGHT - 0.4, 0.8, MUSEUM_WHITE)
	_band(kit, s.x, depth, cz, 0.5, 1.0, MUSEUM_STONE.darkened(0.25))
	for i in 9:
		var x := -s.x * 0.5 + 1.0 + i * (s.x - 2.0) / 8.0
		if absf(x) < 13.0:
			continue
		_box(kit, Vector3(0.8, MUSEUM_HEIGHT - 1.2, 0.3), Vector3(x, (MUSEUM_HEIGHT - 1.2) * 0.5 + 0.2, fz - 0.12), MUSEUM_WHITE)
	# Podium du portique et ses marches.
	var pz := fz - MUSEUM_PORTICO * 0.5
	_box(kit, Vector3(26.0, -g, MUSEUM_PORTICO), Vector3(0, g * 0.5, pz), MUSEUM_STONE.darkened(0.1))
	_steps(parts, 26.0, fz - MUSEUM_PORTICO)
	# Huit colonnes, entablement, fronton triangulaire.
	for i in 8:
		var x := -10.5 + i * 3.0
		var at := Vector3(x, 0.0, fz - MUSEUM_PORTICO + 0.9)
		kit.add_cylinder(0.42, 0.36, 7.6, 10, Transform3D(Basis.IDENTITY, at + Vector3(0, 3.8 + 0.2, 0)), MUSEUM_WHITE)
		_box(kit, Vector3(1.0, 0.25, 1.0), at + Vector3(0, 0.12, 0), MUSEUM_WHITE)
		_box(kit, Vector3(1.0, 0.3, 1.0), at + Vector3(0, 7.85, 0), MUSEUM_WHITE)
		_shape(parts, Vector3(0.8, 8.0, 0.8), at + Vector3(0, 4.0, 0))
	_box(kit, Vector3(25.0, 1.0, MUSEUM_PORTICO + 0.4), Vector3(0, 8.5, pz - 0.2), MUSEUM_WHITE)
	_box(kit, Vector3(24.6, 0.05, MUSEUM_PORTICO), Vector3(0, 7.98, pz - 0.2), MUSEUM_STONE.darkened(0.45))
	var z0 := fz - MUSEUM_PORTICO - 0.4
	var z1 := fz
	var p: Array[Vector3] = [
		Vector3(-12.5, 9.0, z0), Vector3(12.5, 9.0, z0), Vector3(0.0, 11.4, z0), Vector3(0.0, 11.4, z0),
		Vector3(-12.5, 9.0, z1), Vector3(12.5, 9.0, z1), Vector3(0.0, 11.4, z1), Vector3(0.0, 11.4, z1),
	]
	kit.add_hexahedron(p, MUSEUM_WHITE)
	# Tympan en retrait, plus sombre.
	_box(kit, Vector3(18.0, 1.6, 0.05), Vector3(0, 9.7, z0 - 0.02), MUSEUM_STONE.darkened(0.1))
	# Porte de bronze, bannières rouges entre les colonnes.
	_box(kit, Vector3(3.4, 4.6, 0.2), Vector3(0, 2.3, fz - 0.06), Color(0.32, 0.22, 0.1))
	(parts["glass"] as MeshKit).add_box(Vector3(2.6, 3.6, 0.05), Transform3D(Basis.IDENTITY, Vector3(0, 1.8, fz - 0.18)), GLASS)
	for side: float in [-1.0, 1.0]:
		_box(kit, Vector3(2.2, 5.0, 0.05), Vector3(side * 7.5, 4.4, fz - 0.08), MUSEUM_BANNER)
		_box(kit, Vector3(2.2, 0.12, 0.08), Vector3(side * 7.5, 6.95, fz - 0.08), BRASS)
	# Verrière de l'atrium sur le toit.
	(parts["glass"] as MeshKit).add_frustum(Vector2(14.0, 12.0), Vector2(2.0, 2.0), MUSEUM_HEIGHT, MUSEUM_HEIGHT + 3.0,
			Color(0.55, 0.7, 0.8), 0.0, fz + 7.0)
	_box(kit, Vector3(s.x + 0.3, 0.4, depth + 0.3), Vector3(0, MUSEUM_HEIGHT + 0.2, cz), Color(0.5, 0.5, 0.52))
	# Quai de chargement à l'arrière : rideau métallique.
	_box(kit, Vector3(5.0, 3.6, 0.15), Vector3(MUSEUM_DOCK_X, 1.8, back + 0.06), Color(0.55, 0.57, 0.6))
	for i in 9:
		_box(kit, Vector3(5.0, 0.05, 0.18), Vector3(MUSEUM_DOCK_X, 0.2 + i * 0.4, back + 0.08), Color(0.4, 0.42, 0.45))
	(parts["lights"] as MeshKit).add_box(Vector3(0.5, 0.2, 0.2), Transform3D(Basis.IDENTITY, Vector3(MUSEUM_DOCK_X, 4.0, back + 0.15)), Color(1.0, 0.6, 0.15) * 1.5)


## Abscisse du rideau du quai de chargement, à l'arrière du musée.
const MUSEUM_DOCK_X := 12.0


# --- Centre commercial des Palmiers --------------------------------------------------

## Abscisse locale de la vitrine n° `i` (trois de chaque côté de l'entrée ;
## vu de la rue, +X est à gauche).
static func _mall_bay_x(i: int) -> float:
	var k := i if i < 3 else i - 3
	var side := 1.0 if i < 3 else -1.0
	return side * (6.8 + (2 - k if i < 3 else k) * MALL_BAY)


## Galerie sur deux niveaux, crème, bandeaux rose et turquoise ; entrée
## vitrée au milieu sous un fronton, auvent sur colonnes le long de la façade,
## six vitrines avec leur néon, pylône de l'enseigne au bord de la rue,
## chariots abandonnés.
static func _build_centre(parts: Dictionary, rng: RandomNumberGenerator) -> void:
	var kind := CENTRE
	var s := size_of(kind)
	var kit: MeshKit = parts["main"]
	var lights: MeshKit = parts["lights"]
	var glass: MeshKit = parts["glass"]
	var fz := facade_z(kind)
	var back := s.z * 0.5
	var front := -s.z * 0.5
	var depth := back - fz
	var cz := (fz + back) * 0.5
	var g: float = parts["ground"]
	var cream := Color(0.98, 0.88, 0.74)
	var pink := Color(1.0, 0.36, 0.55)
	var teal := Color(0.1, 0.62, 0.62)
	var h := 8.0
	_block(parts, s.x, h, depth, cz, cream)
	_band(kit, s.x, depth, cz, 4.3, 0.45, pink)
	_band(kit, s.x, depth, cz, h - 0.3, 0.5, teal)
	# Fronton de l'entrée, plus haut : verrière (éclairée la nuit), portes,
	# l'enseigne au-dessus (Label3D, voir signs()).
	_solid(parts, Vector3(12.0, s.y, 1.4), Vector3(0, s.y * 0.5, fz - 0.4), teal)
	_box(kit, Vector3(12.6, 0.4, 1.8), Vector3(0, s.y + 0.2, fz - 0.4), pink)
	_box(lights, Vector3(7.0, 2.6, 0.05), Vector3(0, 5.9, fz - 1.12), Color(0.55, 0.9, 1.0))
	for x: float in [-2.4, 0.0, 2.4]:
		_box(kit, Vector3(0.12, 2.6, 0.08), Vector3(x, 5.9, fz - 1.15), WHITE)
	_box(lights, Vector3(4.4, 2.7, 0.06), Vector3(0, 1.35, fz - 1.12), WINDOW_LIT)
	for x: float in [-1.1, 0.0, 1.1]:
		_box(kit, Vector3(0.1, 2.7, 0.08), Vector3(x, 1.35, fz - 1.16), STEEL)
	_steps(parts, 6.0, fz - 1.1)
	# Auvent le long de la façade, sur colonnes ; bandeau des enseignes devant.
	var canopy_z := fz - 1.4
	for side: float in [-1.0, 1.0]:
		var x0 := side * 6.0
		var x1 := side * (s.x * 0.5)
		var mid := (x0 + x1) * 0.5
		_box(kit, Vector3(absf(x1 - x0), 0.3, 2.8), Vector3(mid, 3.5, canopy_z), WHITE)
		_box(kit, Vector3(absf(x1 - x0), 0.8, 0.12), Vector3(mid, 3.9, canopy_z - 1.44), cream)
		_box(lights, Vector3(absf(x1 - x0), 0.08, 0.08), Vector3(mid, 3.42, canopy_z - 1.46), pink)
		for k in 4:
			var x := side * (7.0 + k * 5.6)
			if absf(x) > s.x * 0.5 - 0.4:
				continue
			_box(kit, Vector3(0.3, 3.5 - g, 0.3), Vector3(x, (3.5 + g) * 0.5, canopy_z - 1.1), WHITE)
			_shape(parts, Vector3(0.3, 3.5 - g, 0.3), Vector3(x, (3.5 + g) * 0.5, canopy_z - 1.1))
	# Vitrines : verre (une sur deux éclairée la nuit), néon au-dessus.
	for i in MALL_SHOPS.size():
		var x := _mall_bay_x(i)
		var neon: Color = MALL_SHOPS[i][1]
		_box(kit, Vector3(MALL_BAY - 0.2, 3.0, 0.1), Vector3(x, 1.6, fz - 0.05), WHITE)
		var pane := Transform3D(Basis.IDENTITY, Vector3(x, 1.35, fz - 0.12))
		if i % 2 == 0:
			lights.add_box(Vector3(MALL_BAY - 1.2, 2.3, 0.05), pane, WINDOW_LIT.lerp(neon, 0.25))
		else:
			glass.add_box(Vector3(MALL_BAY - 1.2, 2.3, 0.05), pane, GLASS)
		_box(lights, Vector3(MALL_BAY - 1.6, 0.06, 0.06), Vector3(x, 2.75, fz - 0.16), neon)
	# Fenêtres de l'étage (bureaux, dentiste).
	_window_row(parts, -s.x * 0.5 + 1.5, -6.5, 5.3, 1.6, fz, 2.6, 1.8, 3)
	_window_row(parts, 6.5, s.x * 0.5 - 1.5, 5.3, 1.6, fz, 2.6, 1.8, 3)
	# Pylône de l'enseigne au bord de la rue, à droite.
	var pylon := Vector3(s.x * 0.5 - 2.5, 0.0, front + 2.0)
	_solid(parts, Vector3(0.8, 9.5 - g, 0.8), pylon + Vector3(0, (9.5 + g) * 0.5, 0), teal)
	_box(kit, Vector3(4.6, 2.8, 0.5), pylon + Vector3(0, 8.1, -0.2), pink)
	_box(lights, Vector3(4.2, 0.08, 0.08), pylon + Vector3(0, 6.75, -0.46), Color(0.3, 1.0, 0.9))
	# Lampadaires du parking, sur l'allée du milieu.
	var lot := mall_lot()
	for x: float in [-s.x * 0.3, 0.0, s.x * 0.3]:
		var foot := Vector3(x, 0.0, lot.get_center().y - 2.0)
		_box(kit, Vector3(0.18, 7.0 - g, 0.18), foot + Vector3(0, (7.0 + g) * 0.5, 0), STEEL)
		_shape(parts, Vector3(0.25, 7.0 - g, 0.25), foot + Vector3(0, (7.0 + g) * 0.5, 0))
		for side: float in [-1.0, 1.0]:
			_box(kit, Vector3(1.3, 0.1, 0.12), foot + Vector3(side * 0.6, 7.0, 0), STEEL)
			_box(lights, Vector3(0.5, 0.14, 0.32), foot + Vector3(side * 1.1, 6.9, 0), WINDOW_LIT)
	# Abri à chariots sur sa dalle, au bout de l'auvent (un chariot égaré).
	var corral := Vector3(-s.x * 0.5 + 3.0, 0.0, fz - 1.5)
	_box(kit, Vector3(4.4, 0.05 - g, 1.6), corral + Vector3(0, (0.05 + g) * 0.5, 0), CONCRETE)
	for side: float in [-1.0, 1.0]:
		_box(kit, Vector3(3.6, 0.06, 0.06), corral + Vector3(0, 1.0, side * 0.6), STEEL)
	var carts := 3 + rng.randi() % 2
	for k in carts:
		_cart(kit, corral + Vector3(-1.4 + k * 0.62, 0.05, 0), PI * 0.5)
	_cart(kit, corral + Vector3(1.65, 0.05, -0.1), rng.randf_range(0.6, 1.2))


## Chariot de supermarché (grillage plein, en boîtes) posé en `at`.
static func _cart(kit: MeshKit, at: Vector3, yaw: float) -> void:
	var basis := Basis(Vector3.UP, yaw)
	kit.add_box(Vector3(0.55, 0.45, 0.85), Transform3D(basis, at + basis * Vector3(0, 0.55, 0)), STEEL)
	kit.add_box(Vector3(0.5, 0.05, 0.05), Transform3D(basis, at + basis * Vector3(0, 0.85, 0.48)), Color(0.85, 0.15, 0.1))
	for x: float in [-0.22, 0.22]:
		for z: float in [-0.35, 0.35]:
			kit.add_box(Vector3(0.05, 0.3, 0.05), Transform3D(basis, at + basis * Vector3(x, 0.15, z)), DARK)


## Parking devant la galerie, dans le repère du centre commercial : centre et
## taille (les places au fond, côté galerie).
static func mall_lot() -> Rect2:
	var s := size_of(CENTRE)
	var z0 := -s.z * 0.5 + 0.6
	var z1 := facade_z(CENTRE) - 4.2
	return Rect2(Vector2(-s.x * 0.5 + 1.0, z0), Vector2(s.x - 2.0, z1 - z0))


## Clients devant la galerie, sous l'auvent : [position locale, cap, pose].
static func mall_points() -> Array:
	var fz := facade_z(CENTRE)
	var out := []
	var poses := [CharacterVisual.Pose.TALK, CharacterVisual.Pose.PHONE, CharacterVisual.Pose.EAT,
			CharacterVisual.Pose.TALK, CharacterVisual.Pose.EAT, CharacterVisual.Pose.TALK]
	for i in MALL_SHOPS.size():
		var x := _mall_bay_x(i) + (0.8 if i % 2 == 0 else -0.8)
		# Devant la vitrine, le dos à la rue (ils regardent la vitrine).
		out.append([Vector3(x, 0.0, fz - 1.6), PI, poses[i]])
	return out


# --- Banque Centrale (J8) ----------------------------------------------------------

## Cloison entre le hall des guichets et le fond (bureau, couloir, chambre forte).
const BANK_PARTITION := 6.2
## Comptoir des guichets (z) et le portillon du personnel (x).
const BANK_COUNTER := 2.0
const BANK_GATE := Vector2(8.6, 10.2)
## Ouverture de la chambre forte dans la cloison (x), porte ronde.
const VAULT_OPENING := Vector2(5.4, 8.6)
## Murs de la chambre forte (plus épais).
const VAULT_WALL := 0.8
const MARBLE := Color(0.86, 0.84, 0.78)
const MARBLE_DARK := Color(0.32, 0.3, 0.3)
const BANK_STONE := Color(0.88, 0.85, 0.76)
const BRASS := Color(0.85, 0.66, 0.25)
const GREEN_LEATHER := Color(0.12, 0.3, 0.2)


## Porte de la chambre forte (fermée) : centre de la porte ronde, la face vers
## −Z (le couloir des guichets). Le monde la pose (BankVault), elle s'ouvre.
static func vault_door_local() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3((VAULT_OPENING.x + VAULT_OPENING.y) * 0.5, 1.5, BANK_PARTITION))


## Intérieur de la chambre forte (rectangle local x, z) : le butin y est posé.
static func vault_rect() -> Rect2:
	var s := size_of(BANQUE)
	var x0 := 2.0 + VAULT_WALL
	var z0 := BANK_PARTITION + VAULT_WALL
	return Rect2(x0, z0, s.x * 0.5 - WALL - x0, s.z * 0.5 - WALL - z0)


## Porte de derrière (sortie de secours, au fond du couloir) : dehors, au pied.
static func bank_back_door() -> Vector3:
	return Vector3(0.0, 0.0, size_of(BANQUE).z * 0.5 + 1.2)


## Employés derrière les guichets et clients dans le hall : [position, cap, pose, genre].
static func bank_points() -> Array:
	var out := []
	for i in 4:
		var x := -8.0 + i * 4.4
		# Le guichetier regarde la rue (−Z) : cap = PI dans le repère du bâtiment.
		out.append([Vector3(x, 0.0, BANK_COUNTER + 1.2), PI, CharacterVisual.Pose.NONE, &"guichetier"])
		out.append([Vector3(x + 0.3, 0.0, BANK_COUNTER - 1.0), 0.0, CharacterVisual.Pose.NONE, &"client_banque"])
	out.append([Vector3(-4.0, 0.0, -4.5), 0.4, CharacterVisual.Pose.PHONE, &"client_banque"])
	out.append([Vector3(5.0, 0.0, -4.0), -0.6, CharacterVisual.Pose.TALK, &"client_banque"])
	return out


static func _build_banque(parts: Dictionary) -> void:
	var kind := BANQUE
	var s := size_of(kind)
	var kit: MeshKit = parts["main"]
	var lights: MeshKit = parts["lights"]
	var glass: MeshKit = parts["glass"]
	var g: float = parts["ground"]
	var fz := facade_z(kind)
	var back := s.z * 0.5
	var hx := s.x * 0.5
	var depth := back - fz
	var cz := (fz + back) * 0.5
	var h := s.y
	var c := BANK_CEILING
	# Soubassement, plancher (collision pleine sous le sol), dallage de marbre.
	_box(kit, Vector3(s.x + 0.2, -g, depth + 0.2), Vector3(0, g * 0.5, cz), CONCRETE)
	_shape(parts, Vector3(s.x, -g, depth), Vector3(0, g * 0.5, cz))
	for i in 7:
		for j in 7:
			var tile := Vector3(s.x / 7.0, 0.02, depth / 7.0)
			var at := Vector3(-hx + tile.x * (i + 0.5), 0.01, fz + tile.z * (j + 0.5))
			_box(kit, tile, at, MARBLE if (i + j) % 2 == 0 else MARBLE.darkened(0.12))
	# Murs extérieurs : la façade a sa porte (3,2 m), le fond sa sortie de secours.
	_wall_x(parts, -hx, hx, fz, h, BANK_STONE, Vector2(-1.6, 1.6), 3.4)
	_wall_x(parts, -hx, hx, back, h, BANK_STONE, Vector2(-0.8, 0.8), 2.3)
	for side: float in [-1.0, 1.0]:
		_solid(parts, Vector3(WALL, h, depth), Vector3(side * (hx - WALL * 0.5), h * 0.5, cz), BANK_STONE)
	# Plafond du hall, toit, acrotère.
	_solid(parts, Vector3(s.x, h - c, depth), Vector3(0, (h + c) * 0.5, cz), BANK_STONE.darkened(0.05))
	_box(kit, Vector3(s.x - 0.8, 0.05, depth - 0.8), Vector3(0, c - 0.03, cz), Color(0.95, 0.94, 0.9))
	_box(kit, Vector3(s.x + 0.4, 0.4, depth + 0.4), Vector3(0, h + 0.2, cz), Color(0.7, 0.68, 0.6))
	# Façade : soubassement sombre, hautes fenêtres, portique à colonnes et fronton.
	var ff := fz - WALL * 0.5
	_box(kit, Vector3(s.x + 0.1, 1.0, 0.1), Vector3(0, 0.5, ff - 0.05), MARBLE_DARK)
	for x: float in [-10.0, -6.5, 6.5, 10.0]:
		_box(kit, Vector3(2.0, 4.0, 0.1), Vector3(x, 3.3, ff - 0.05), WHITE)
		glass.add_box(Vector3(1.6, 3.6, 0.05), Transform3D(Basis.IDENTITY, Vector3(x, 3.3, ff - 0.12)), Color(0.25, 0.32, 0.4))
		lights.add_box(Vector3(1.6, 0.25, 0.04), Transform3D(Basis.IDENTITY, Vector3(x, 5.5, ff - 0.12)), WINDOW_LIT)
	var portico := 2.6
	_solid(parts, Vector3(12.0, 0.6, portico), Vector3(0, 6.4, fz - portico * 0.5), WHITE)
	_box(kit, Vector3(12.4, 1.6, 0.3), Vector3(0, 7.4, fz - portico + 0.2), WHITE)
	for x: float in [-5.2, -2.6, 2.6, 5.2]:
		kit.add_cylinder(0.32, 0.32, 6.1, 10, Transform3D(Basis.IDENTITY, Vector3(x, 3.05, fz - portico + 0.4)), WHITE)
		_shape(parts, Vector3(0.6, 6.1, 0.6), Vector3(x, 3.05, fz - portico + 0.4))
		_box(kit, Vector3(0.8, 0.25, 0.8), Vector3(x, 0.12, fz - portico + 0.4), WHITE.darkened(0.1))
		_box(kit, Vector3(0.8, 0.25, 0.8), Vector3(x, 6.0, fz - portico + 0.4), WHITE.darkened(0.1))
	# Perron au niveau du plancher sous le portique, marches devant.
	_solid(parts, Vector3(12.0, -g, portico - 1.0), Vector3(0, g * 0.5, fz - (portico - 1.0) * 0.5), WHITE.darkened(0.08))
	_steps(parts, 12.0, fz - portico + 1.0)
	# Porte : cadre de laiton, deux battants ouverts vers l'intérieur.
	_box(kit, Vector3(3.6, 0.3, 0.5), Vector3(0, 3.55, fz), BRASS)
	for side: float in [-1.0, 1.0]:
		_box(kit, Vector3(0.2, 3.4, 0.5), Vector3(side * 1.7, 1.7, fz), BRASS)
		glass.add_box(Vector3(0.05, 3.0, 1.5), Transform3D(Basis.IDENTITY, Vector3(side * 1.55, 1.5, fz + 0.95)), GLASS)
	# Hall : comptoir des guichets en marbre, vitres de sécurité, portillon.
	var counter_z := BANK_COUNTER
	var x0 := -hx + WALL
	var x1 := hx - WALL
	for seg: Vector2 in [Vector2(x0, BANK_GATE.x), Vector2(BANK_GATE.y, x1)]:
		var w := seg.y - seg.x
		var mid := (seg.x + seg.y) * 0.5
		_box(kit, Vector3(w, 1.1, 0.7), Vector3(mid, 0.55, counter_z), MARBLE_DARK)
		_box(kit, Vector3(w, 0.06, 0.8), Vector3(mid, 1.13, counter_z), MARBLE)
		glass.add_box(Vector3(w, 1.2, 0.04), Transform3D(Basis.IDENTITY, Vector3(mid, 1.76, counter_z)), GLASS)
		_box(kit, Vector3(w, 0.08, 0.1), Vector3(mid, 2.4, counter_z), BRASS)
		_shape(parts, Vector3(w, 2.45, 0.8), Vector3(mid, 1.22, counter_z))
	_box(kit, Vector3(BANK_GATE.y - BANK_GATE.x - 0.1, 0.9, 0.06), Vector3((BANK_GATE.x + BANK_GATE.y) * 0.5, 0.55, counter_z), WOOD)
	# Guichets numérotés : séparations, lampes vertes, tampons et piles de billets.
	for i in 4:
		var x := -8.0 + i * 4.4
		_box(kit, Vector3(0.08, 1.2, 0.7), Vector3(x + 2.2, 1.76, counter_z), BRASS)
		lights.add_box(Vector3(0.4, 0.14, 0.04), Transform3D(Basis.IDENTITY, Vector3(x, 2.55, counter_z - 0.06)), Color(0.4, 1.0, 0.5))
		_box(kit, Vector3(1.4, 0.75, 0.7), Vector3(x, 0.38, counter_z + 1.9), WOOD)
		_box(kit, Vector3(0.3, 0.12, 0.15), Vector3(x - 0.3, 0.81, counter_z + 1.9), Color(0.3, 0.6, 0.3))
		_box(kit, Vector3(0.25, 0.08, 0.12), Vector3(x + 0.3, 0.8, counter_z + 1.9), Color(0.55, 0.75, 0.5))
	# Hall : colonnes, bancs, plantes, cordons, horloge, lustres.
	for x: float in [-6.0, 6.0]:
		for z: float in [fz + 3.5, counter_z - 3.0]:
			kit.add_cylinder(0.35, 0.35, c, 10, Transform3D(Basis.IDENTITY, Vector3(x, c * 0.5, z)), MARBLE)
			_shape(parts, Vector3(0.7, c, 0.7), Vector3(x, c * 0.5, z))
	for x: float in [-10.5, 10.5]:
		_solid(parts, Vector3(2.4, 0.45, 0.6), Vector3(x, 0.23, fz + 2.0), GREEN_LEATHER)
		kit.add_cylinder(0.3, 0.25, 0.6, 8, Transform3D(Basis.IDENTITY, Vector3(x, 0.3, fz + 4.2)), Color(0.6, 0.35, 0.2))
		kit.add_cylinder(0.05, 0.55, 1.1, 6, Transform3D(Basis.IDENTITY, Vector3(x, 1.15, fz + 4.2)), Color(0.2, 0.5, 0.2))
	for x: float in [-1.6, 1.6]:
		for z: float in [fz + 2.5, counter_z - 1.8]:
			_box(kit, Vector3(0.08, 0.95, 0.08), Vector3(x, 0.48, z), BRASS)
		_box(kit, Vector3(0.04, 0.04, counter_z - 1.8 - fz - 2.5), Vector3(x, 0.85, (counter_z - 1.8 + fz + 2.5) * 0.5), Color(0.7, 0.1, 0.12))
	kit.add_cylinder(0.6, 0.6, 0.08, 16, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 4.6, BANK_PARTITION - 0.25)), Color(0.95, 0.95, 0.9))
	_box(kit, Vector3(0.05, 0.45, 0.02), Vector3(0, 4.75, BANK_PARTITION - 0.3), DARK)
	for x: float in [-7.0, 0.0, 7.0]:
		for z: float in [fz + 3.0, counter_z - 2.0]:
			lights.add_box(Vector3(1.6, 0.1, 1.6), Transform3D(Basis.IDENTITY, Vector3(x, c - 0.1, z)), WINDOW_LIT)
			_box(kit, Vector3(0.05, 0.6, 0.05), Vector3(x, c - 0.4, z), BRASS)
	# Cloison du fond : bureau du directeur, couloir, chambre forte.
	var pz := BANK_PARTITION
	var pd := back - WALL - pz
	_wall_x(parts, x0, -4.0, pz, c, BANK_STONE, Vector2.INF, 0.0)
	_wall_x(parts, -2.6, -2.0, pz, c, BANK_STONE, Vector2.INF, 0.0)
	_wall_x(parts, 2.0, VAULT_OPENING.x, pz, c, MARBLE_DARK, Vector2.INF, 0.0, VAULT_WALL)
	_wall_x(parts, VAULT_OPENING.y, x1, pz, c, MARBLE_DARK, Vector2.INF, 0.0, VAULT_WALL)
	_solid(parts, Vector3(VAULT_OPENING.y - VAULT_OPENING.x, c - 3.2, VAULT_WALL), Vector3((VAULT_OPENING.x + VAULT_OPENING.y) * 0.5, (c + 3.2) * 0.5, pz), MARBLE_DARK)
	# Linteau de la porte du bureau et du couloir.
	_solid(parts, Vector3(1.4, c - 2.4, WALL), Vector3(-3.3, (c + 2.4) * 0.5, pz), BANK_STONE)
	_solid(parts, Vector3(WALL, c, pd), Vector3(-2.0, c * 0.5, pz + pd * 0.5), BANK_STONE)
	_solid(parts, Vector3(VAULT_WALL, c, pd), Vector3(2.0 + VAULT_WALL * 0.5, c * 0.5, pz + pd * 0.5), MARBLE_DARK)
	# Cadre d'acier de la chambre forte, côté couloir.
	var vx := (VAULT_OPENING.x + VAULT_OPENING.y) * 0.5
	kit.add_cylinder(1.75, 1.75, 0.12, 20, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(vx, 1.5, pz - VAULT_WALL * 0.5 - 0.05)), STEEL.darkened(0.2))
	# Dans la chambre forte : rayonnages de lingots et de liasses, sacs de billets.
	var vr := vault_rect()
	for i in 3:
		var sz := vr.position.y + 1.0 + i * 1.8
		_solid(parts, Vector3(0.5, 2.2, 1.2), Vector3(vr.end.x - 0.3, 1.1, sz), STEEL)
		for shelf in 3:
			var y := 0.5 + shelf * 0.65
			for k in 3:
				_box(kit, Vector3(0.25, 0.1, 0.12), Vector3(vr.end.x - 0.35, y + 0.08, sz - 0.35 + k * 0.35), BRASS if shelf != 1 else Color(0.4, 0.62, 0.38))
	lights.add_box(Vector3(2.0, 0.08, 0.6), Transform3D(Basis.IDENTITY, Vector3(vr.get_center().x, c - 0.1, vr.get_center().y)), Color(1.0, 0.95, 0.8))
	# Bureau du directeur : tapis, bureau, fauteuil, portrait, petit coffre.
	var ox := (x0 - 2.0) * 0.5
	var oz := pz + pd * 0.5
	_box(kit, Vector3(4.0, 0.02, 3.0), Vector3(ox, 0.02, oz), Color(0.5, 0.1, 0.12))
	_solid(parts, Vector3(2.4, 0.8, 1.1), Vector3(ox, 0.4, oz + 0.8), WOOD.darkened(0.25))
	_box(kit, Vector3(2.2, 0.03, 0.9), Vector3(ox, 0.81, oz + 0.8), GREEN_LEATHER)
	_box(kit, Vector3(0.7, 1.2, 0.7), Vector3(ox, 0.6, oz + 2.0), Color(0.25, 0.12, 0.08))
	_box(kit, Vector3(1.6, 1.1, 0.06), Vector3(ox, 3.0, back - WALL - 0.04), Color(0.55, 0.42, 0.2))
	_box(kit, Vector3(1.3, 0.8, 0.02), Vector3(ox, 3.0, back - WALL - 0.08), Color(0.35, 0.45, 0.5))
	_solid(parts, Vector3(0.8, 0.9, 0.7), Vector3(x0 + 0.6, 0.45, back - WALL - 0.5), Color(0.2, 0.22, 0.25))
	lights.add_box(Vector3(1.0, 0.08, 1.0), Transform3D(Basis.IDENTITY, Vector3(ox, c - 0.1, oz)), WINDOW_LIT)
	# Couloir : panneau « SALIDA », lampe.
	lights.add_box(Vector3(0.7, 0.25, 0.04), Transform3D(Basis.IDENTITY, Vector3(0, 2.7, back - WALL - 0.04)), Color(0.3, 1.0, 0.4))
	lights.add_box(Vector3(0.6, 0.08, 0.6), Transform3D(Basis.IDENTITY, Vector3(0, c - 0.1, pz + pd * 0.5)), WINDOW_LIT)


# --- Bijouterie Oro Puro (J8) -------------------------------------------------------

## Cloison entre la boutique et l'arrière-boutique (z), et sa porte (x).
const JEWEL_PARTITION := 4.6
const JEWEL_DOOR := Vector2(3.2, 4.4)
const JEWEL_CEILING := 3.6
const VELVET := Color(0.35, 0.08, 0.15)
const GOLD := Color(1.0, 0.8, 0.3)


## Vitrines intérieures où sont les bijoux (centre local, au sol) : on les
## casse pour se servir (J8).
static func jewel_cases() -> Array[Vector3]:
	var fz := facade_z(BIJOUTERIE)
	var out: Array[Vector3] = []
	for side: float in [-1.0, 1.0]:
		for i in 3:
			out.append(Vector3(side * 5.4, 0.0, fz + 2.0 + i * 2.6))
	out.append(Vector3(-1.2, 0.0, fz + 4.6))
	out.append(Vector3(1.2, 0.0, fz + 4.6))
	return out


## Coffre de l'arrière-boutique (devant sa porte, au sol).
static func jewel_safe() -> Vector3:
	var s := size_of(BIJOUTERIE)
	return Vector3(-s.x * 0.5 + 1.6, 0.0, s.z * 0.5 - 1.2)


## Plancher où l'on marche (x, z locaux), perron compris ; vide : on n'entre
## pas (IslandMap.Service.floor_rect).
static func floor_rect(kind: StringName) -> Rect2:
	var porches := {BANQUE: 1.6, BIJOUTERIE: 0.0, CASINO: CasinoModel.PORCH}
	if not porches.has(kind):
		return Rect2()
	var s := size_of(kind)
	var front := facade_z(kind) - float(porches[kind])
	return Rect2(-s.x * 0.5, front, s.x, s.z * 0.5 - front)


## Caméras de surveillance au plafond : [position locale, cap (objectif vers
## −Z tourné de ce cap)].
static func heist_cameras(kind: StringName) -> Array:
	var s := size_of(kind)
	var fz := facade_z(kind)
	var hx := s.x * 0.5 - WALL - 0.3
	if kind == BIJOUTERIE:
		var y := JEWEL_CEILING - 0.35
		# Coins de la façade, tournées vers le fond ; une au-dessus du comptoir vers la porte.
		return [[Vector3(-hx, y, fz + 0.6), PI - 0.6], [Vector3(hx, y, fz + 0.6), PI + 0.6],
				[Vector3(0.0, y, JEWEL_PARTITION - 0.5), 0.0]]
	if kind == BANQUE:
		var y := BANK_CEILING - 0.4
		return [[Vector3(-hx, y, fz + 0.8), PI - 0.7], [Vector3(hx, y, fz + 0.8), PI + 0.7],
				[Vector3(0.0, y, BANK_PARTITION - 0.6), 0.0],
				[Vector3((VAULT_OPENING.x + VAULT_OPENING.y) * 0.5, 2.8, size_of(BANQUE).z * 0.5 - WALL - 0.4), 0.0]]
	return []


## Postes des vigiles à l'intérieur : [position locale, cap].
static func heist_guards(kind: StringName) -> Array:
	var fz := facade_z(kind)
	if kind == BIJOUTERIE:
		return [[Vector3(2.2, 0.0, fz + 1.2), 0.0]]
	if kind == BANQUE:
		return [[Vector3(-3.2, 0.0, fz + 1.8), 0.0], [Vector3(3.2, 0.0, fz + 1.8), 0.0],
				[Vector3(9.4, 0.0, BANK_PARTITION - 1.2), 0.0]]
	return []


static func jewel_points() -> Array:
	var fz := facade_z(BIJOUTERIE)
	return [
		[Vector3(0.0, 0.0, JEWEL_PARTITION - 1.3), PI, CharacterVisual.Pose.NONE, &"bijoutier"],
		[Vector3(-3.6, 0.0, fz + 4.0), -PI * 0.5, CharacterVisual.Pose.NONE, &"client_bijou"],
		[Vector3(0.0, 0.0, fz + 6.1), 0.0, CharacterVisual.Pose.TALK, &"client_bijou"],
	]


static func _build_bijouterie(parts: Dictionary) -> void:
	var kind := BIJOUTERIE
	var s := size_of(kind)
	var kit: MeshKit = parts["main"]
	var lights: MeshKit = parts["lights"]
	var glass: MeshKit = parts["glass"]
	var g: float = parts["ground"]
	var fz := facade_z(kind)
	var back := s.z * 0.5
	var hx := s.x * 0.5
	var depth := back - fz
	var cz := (fz + back) * 0.5
	var h := s.y
	var c := JEWEL_CEILING
	var cream := Color(0.95, 0.9, 0.8)
	var black := Color(0.08, 0.08, 0.1)
	_box(kit, Vector3(s.x + 0.2, -g, depth + 0.2), Vector3(0, g * 0.5, cz), CONCRETE)
	_shape(parts, Vector3(s.x, -g, depth), Vector3(0, g * 0.5, cz))
	_box(kit, Vector3(s.x - 0.8, 0.02, depth - 0.8), Vector3(0, 0.01, cz), Color(0.2, 0.06, 0.1))
	# Façade noire et dorée : porte au milieu, deux grandes vitrines blindées
	# (on voit la boutique depuis la rue ; le verre arrête le passage).
	var win := Vector2(0.7, 2.9)
	for side: float in [-1.0, 1.0]:
		_solid(parts, Vector3(1.0, h, WALL), Vector3(side * (hx - 0.5), h * 0.5, fz), black)
		_solid(parts, Vector3(1.0, h, WALL), Vector3(side * 1.5, h * 0.5, fz), black)
		var wx := side * 4.0
		_solid(parts, Vector3(4.0, win.x, WALL), Vector3(wx, win.x * 0.5, fz), black)
		_solid(parts, Vector3(4.0, h - win.y, WALL), Vector3(wx, (h + win.y) * 0.5, fz), black)
		_box(kit, Vector3(4.0, 0.08, 0.5), Vector3(wx, win.y - 0.04, fz), GOLD)
		_box(kit, Vector3(4.0, 0.08, 0.5), Vector3(wx, win.x + 0.04, fz), GOLD)
		glass.add_box(Vector3(4.0, win.y - win.x, 0.05), Transform3D(Basis.IDENTITY, Vector3(wx, (win.x + win.y) * 0.5, fz)), GLASS)
		_shape(parts, Vector3(4.0, win.y - win.x, 0.1), Vector3(wx, (win.x + win.y) * 0.5, fz))
		# Vitrine de façade : présentoirs de velours et colliers dorés.
		_box(kit, Vector3(3.8, 0.35, 0.6), Vector3(wx, win.x + 0.17, fz + 0.55), VELVET)
		for k in 5:
			lights.add_box(Vector3(0.16, 0.16, 0.04), Transform3D(Basis.IDENTITY, Vector3(wx - 1.4 + k * 0.7, win.x + 0.6, fz + 0.5)), GOLD)
		_solid(parts, Vector3(WALL, h, depth), Vector3(side * (hx - WALL * 0.5), h * 0.5, cz), cream)
	_solid(parts, Vector3(2.0, h - 2.8, WALL), Vector3(0, (h + 2.8) * 0.5, fz), black)
	_wall_x(parts, -hx, hx, back, h, cream, Vector2.INF, 0.0)
	_solid(parts, Vector3(s.x, h - c, depth), Vector3(0, (h + c) * 0.5, cz), cream)
	_box(kit, Vector3(s.x + 0.3, 0.3, depth + 0.3), Vector3(0, h + 0.15, cz), black)
	_box(kit, Vector3(10.0, 1.1, 0.3), Vector3(0, 4.3, fz - 0.25), black)
	_box(kit, Vector3(10.2, 0.08, 0.32), Vector3(0, 3.72, fz - 0.25), GOLD)
	_box(kit, Vector3(10.2, 0.08, 0.32), Vector3(0, 4.88, fz - 0.25), GOLD)
	_box(kit, Vector3(2.4, 0.2, 1.4), Vector3(0, 2.95, fz - 0.7), black)
	_box(kit, Vector3(2.2, 0.25, 0.08), Vector3(0, 2.8, fz - 0.15), GOLD)
	_steps(parts, 2.4, fz)
	# Vitrines intérieures : le meuble et son velours (le verre et les bijoux
	# sont des JewelCase, qu'on casse).
	for at: Vector3 in jewel_cases():
		_solid(parts, Vector3(1.6, 0.9, 0.8), at + Vector3(0, 0.45, 0), black)
		_box(kit, Vector3(1.5, 0.04, 0.7), at + Vector3(0, 0.92, 0), VELVET)
	# Comptoir du bijoutier, miroir, horloge de parquet.
	_solid(parts, Vector3(5.0, 1.0, 0.7), Vector3(-0.8, 0.5, JEWEL_PARTITION - 2.2), black)
	_box(kit, Vector3(5.0, 0.04, 0.75), Vector3(-0.8, 1.02, JEWEL_PARTITION - 2.2), GOLD)
	_box(kit, Vector3(1.2, 2.0, 0.05), Vector3(-hx + WALL + 0.03, 1.6, fz + 6.0), Color(0.7, 0.8, 0.85))
	_solid(parts, Vector3(0.6, 2.2, 0.4), Vector3(hx - WALL - 0.4, 1.1, JEWEL_PARTITION - 0.4), WOOD.darkened(0.3))
	# Cloison et arrière-boutique : établi, coffre-fort.
	_wall_x(parts, -hx + WALL, JEWEL_DOOR.x, JEWEL_PARTITION, c, cream, Vector2.INF, 0.0)
	_wall_x(parts, JEWEL_DOOR.y, hx - WALL, JEWEL_PARTITION, c, cream, Vector2.INF, 0.0)
	_solid(parts, Vector3(JEWEL_DOOR.y - JEWEL_DOOR.x, c - 2.3, WALL), Vector3((JEWEL_DOOR.x + JEWEL_DOOR.y) * 0.5, (c + 2.3) * 0.5, JEWEL_PARTITION), cream)
	_solid(parts, Vector3(2.4, 0.9, 0.8), Vector3(2.0, 0.45, back - WALL - 0.5), WOOD)
	lights.add_box(Vector3(0.3, 0.2, 0.3), Transform3D(Basis.IDENTITY, Vector3(1.4, 1.3, back - WALL - 0.5)), WINDOW_LIT)
	var safe := jewel_safe()
	_solid(parts, Vector3(1.1, 1.4, 0.9), safe + Vector3(0, 0.7, 0), Color(0.22, 0.24, 0.28))
	kit.add_cylinder(0.18, 0.18, 0.06, 10, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), safe + Vector3(0, 0.8, -0.47)), BRASS)
	# Spots au plafond.
	for x: float in [-4.0, 0.0, 4.0]:
		for z: float in [fz + 2.5, fz + 6.0]:
			lights.add_box(Vector3(0.5, 0.06, 0.5), Transform3D(Basis.IDENTITY, Vector3(x, c - 0.05, z)), WINDOW_LIT)
	lights.add_box(Vector3(0.6, 0.06, 0.6), Transform3D(Basis.IDENTITY, Vector3(0, c - 0.05, (JEWEL_PARTITION + back) * 0.5)), WINDOW_LIT)


## Mur le long de x, de `x0` à `x1`, en z = `z`, haut de `height`, avec une
## porte (x de `door.x` à `door.y`, haute de `door_h` ; Vector2.INF : sans).
static func _wall_x(parts: Dictionary, x0: float, x1: float, z: float, height: float, color: Color,
		door: Vector2, door_h: float, thickness := WALL) -> void:
	var spans: Array[Vector2] = [Vector2(x0, x1)]
	if door != Vector2.INF:
		spans = [Vector2(x0, door.x), Vector2(door.y, x1)]
		_solid(parts, Vector3(door.y - door.x, height - door_h, thickness), Vector3((door.x + door.y) * 0.5, (height + door_h) * 0.5, z), color)
	for sp in spans:
		if sp.y - sp.x > 0.01:
			_solid(parts, Vector3(sp.y - sp.x, height, thickness), Vector3((sp.x + sp.y) * 0.5, height * 0.5, z), color)


# --- Garage de Tío Fredo ------------------------------------------------------------

static func _build_garage(parts: Dictionary, rng: RandomNumberGenerator) -> void:
	var kind := GARAGE
	var s := size_of(kind)
	var kit: MeshKit = parts["main"]
	var fz := facade_z(kind)
	var back := s.z * 0.5
	var front := -s.z * 0.5
	var depth := back - fz
	var cz := (fz + back) * 0.5
	var g: float = parts["ground"]
	var wall := Color(0.36, 0.6, 0.56)
	_block(parts, s.x, 5.0, depth, cz, wall, false)
	# Bas des murs crasseux, toit de tôle rouillée qui déborde devant.
	_band(kit, s.x, depth, cz, 0.5, 1.0, Color(0.3, 0.32, 0.3))
	_box(kit, Vector3(s.x + 0.6, 0.15, depth + 1.2), Vector3(0, 5.1, cz - 0.3), RUST)
	_box(kit, Vector3(s.x + 0.6, 0.5, 0.08), Vector3(0, 4.9, fz - 0.9), RUST.darkened(0.2))
	# Rideau fermé à gauche, ouvert à droite (pont élévateur au fond).
	_box(kit, Vector3(4.6, 4.0, 0.16), Vector3(-4.2, 2.0, fz - 0.06), Color(0.85, 0.85, 0.8))
	_box(kit, Vector3(4.4, 3.8, 0.1), Vector3(-4.2, 1.9, fz - 0.12), STEEL)
	for k in 9:
		_box(kit, Vector3(4.4, 0.04, 0.04), Vector3(-4.2, 0.3 + k * 0.4, fz - 0.18), STEEL.darkened(0.3))
	_box(kit, Vector3(4.6, 4.0, 0.16), Vector3(3.6, 2.0, fz - 0.06), Color(0.85, 0.85, 0.8))
	_box(kit, Vector3(4.4, 3.8, 0.1), Vector3(3.6, 1.9, fz - 0.12), DARK)
	_box(kit, Vector3(4.4, 0.4, 0.45), Vector3(3.6, 3.65, fz - 0.4), STEEL)
	# Petite fenêtre de bureau entre les rideaux, porte à droite.
	(parts["glass"] as MeshKit).add_box(Vector3(1.8, 1.2, 0.05), Transform3D(Basis.IDENTITY, Vector3(-0.3, 1.7, fz - 0.05)), GLASS)
	_box(kit, Vector3(1.0, 2.2, 0.1), Vector3(7.5, 1.1, fz - 0.06), Color(0.55, 0.2, 0.12))
	# Enseigne sur le toit, sur deux pieds.
	_box(kit, Vector3(10.0, 1.5, 0.15), Vector3(0, 6.0, fz - 0.55), Color(0.72, 0.12, 0.1))
	for side: float in [-1.0, 1.0]:
		_box(kit, Vector3(0.12, 1.2, 0.12), Vector3(side * 4.0, 5.3, fz - 0.5), IRON)
	_box((parts["lights"] as MeshKit), Vector3(10.0, 0.06, 0.08), Vector3(0, 5.2, fz - 0.65), Color(1.0, 0.85, 0.4))
	# Cour : piles de pneus, fûts d'huile, épave sur cales, murets.
	for i in 3:
		var at := Vector3(s.x * 0.5 - 1.2 - i * 0.85, 0.0, front + 1.2 + (i % 2) * 0.6)
		var top := rng.randi_range(3, 6) * 0.24
		kit.add_cylinder(0.36, 0.36, top - g, 8, Transform3D(Basis.IDENTITY, at + Vector3(0, (top + g) * 0.5, 0)), TIRE)
		kit.add_cylinder(0.2, 0.2, 0.02, 8, Transform3D(Basis.IDENTITY, at + Vector3(0, top, 0)), DARK)
	for i in 3:
		var drum := Vector3(s.x * 0.5 - 0.6, 0.0, fz - 1.2 - i * 0.7)
		var c: Color = [Color(0.7, 0.15, 0.1), Color(0.15, 0.3, 0.6), RUST][i]
		kit.add_cylinder(0.3, 0.3, 0.9 - g, 8, Transform3D(Basis.IDENTITY, drum + Vector3(0, (0.9 + g) * 0.5, 0)), c)
	_wreck(parts, Vector3(-5.4, 0.0, front + 1.3), 0.12, WRECK_COLORS[rng.randi() % WRECK_COLORS.size()], true)
	for side: float in [-1.0, 1.0]:
		_solid(parts, Vector3(0.3, 1.2 - g, fz - front - 0.3), Vector3(side * (s.x * 0.5 - 0.15), (1.2 + g) * 0.5, (front + fz) * 0.5 - 0.15), CONCRETE)
	_apron(parts, -6.6, 6.0, fz - 4.5, fz)


# --- Planque : la laverie de Chucho --------------------------------------------------

## Deux étages étroits : la laverie en bas (grande vitrine, rangée de machines
## à laver éclairées la nuit), le studio de Chucho au-dessus (balcon, linge
## qui sèche, climatiseur), une porte d'escalier à droite.
static func _build_planque(parts: Dictionary) -> void:
	var kind := PLANQUE
	var s := size_of(kind)
	var kit: MeshKit = parts["main"]
	var lights: MeshKit = parts["lights"]
	var fz := facade_z(kind)
	var back := s.z * 0.5
	var depth := back - fz
	var cz := (fz + back) * 0.5
	var pink := Color(0.96, 0.48, 0.62)
	var mint := Color(0.55, 0.85, 0.75)
	_block(parts, s.x, 7.6, depth, cz, pink)
	_band(kit, s.x, depth, cz, 0.35, 0.7, Color(0.45, 0.3, 0.35))
	_band(kit, s.x, depth, cz, 3.85, 0.25, mint)
	# Vitrine de la laverie : machines à laver alignées derrière la vitre.
	var x0 := -s.x * 0.5 + 0.6
	var x1 := s.x * 0.5 - 3.0
	var glass_w := x1 - x0
	var mid := (x0 + x1) * 0.5
	# (Les machines sont plaquées contre la façade, derrière la vitre, devant un
	# fond éclairé : le bâtiment est plein.)
	_box(kit, Vector3(glass_w + 0.3, 2.6, 0.06), Vector3(mid, 1.75, fz - 0.03), Color(0.2, 0.2, 0.24))
	lights.add_box(Vector3(glass_w, 2.2, 0.04), Transform3D(Basis.IDENTITY, Vector3(mid, 1.75, fz - 0.07)), Color(0.3, 0.42, 0.44))
	(parts["glass"] as MeshKit).add_box(Vector3(glass_w, 2.2, 0.03), Transform3D(Basis.IDENTITY, Vector3(mid, 1.75, fz - 0.3)), GLASS)
	for side: float in [-1.0, 1.0]:
		_box(kit, Vector3(0.14, 2.5, 0.32), Vector3(mid + side * (glass_w * 0.5 + 0.07), 1.75, fz - 0.16), Color(0.2, 0.2, 0.24))
		_box(kit, Vector3(glass_w + 0.28, 0.14, 0.32), Vector3(mid, 1.75 + side * 1.17, fz - 0.16), Color(0.2, 0.2, 0.24))
	var n := floori(glass_w / 0.85)
	for i in n:
		var x := x0 + 0.45 + i * 0.85
		for row in 2:
			var y := 1.12 + row * 0.92
			_box(kit, Vector3(0.75, 0.82, 0.1), Vector3(x, y, fz - 0.12), Color(0.94, 0.95, 0.97) if row == 0 else Color(0.86, 0.87, 0.9))
			kit.add_cylinder(0.24, 0.24, 0.04, 10, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x, y - 0.03, fz - 0.18)), Color(0.25, 0.45, 0.6))
			kit.add_cylinder(0.17, 0.17, 0.02, 10, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x, y - 0.03, fz - 0.2)), Color(0.55, 0.8, 0.95) if (i + row) % 3 else Color(0.95, 0.5, 0.7))
	# Enseigne lumineuse en caisson, au-dessus de la vitrine.
	_box(kit, Vector3(glass_w + 0.6, 0.8, 0.3), Vector3(mid, 3.55, fz - 0.22), Color(0.12, 0.22, 0.45))
	lights.add_box(Vector3(glass_w + 0.4, 0.05, 0.06), Transform3D(Basis.IDENTITY, Vector3(mid, 3.12, fz - 0.37)), Color(0.5, 0.9, 1.0))
	# Bulles de savon peintes sur la façade.
	for b: Array in [[x0 + 0.3, 3.9, 0.22], [x0 + 0.75, 4.3, 0.14], [x1 - 0.2, 4.15, 0.18]]:
		kit.add_cylinder(b[2], b[2], 0.03, 10, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(b[0], b[1], fz - 0.02)), Color(0.75, 0.95, 1.0))
	# Porte vitrée de la laverie, devant la vitrine.
	_box(kit, Vector3(1.5, 2.6, 0.1), Vector3(PLANQUE_SHOP_DOOR, 1.3, fz - 0.33), mint)
	_box(kit, Vector3(1.2, 2.25, 0.04), Vector3(PLANQUE_SHOP_DOOR, 1.2, fz - 0.39), Color(0.24, 0.36, 0.42))
	_box(kit, Vector3(0.06, 0.6, 0.06), Vector3(PLANQUE_SHOP_DOOR + 0.42, 1.15, fz - 0.44), YELLOW)
	_box(kit, Vector3(0.5, 0.2, 0.03), Vector3(PLANQUE_SHOP_DOOR, 1.75, fz - 0.42), Color(0.95, 0.35, 0.55))
	# Porte de l'escalier du studio, encadrée, avec une lampe au-dessus.
	var door := door_local(kind)
	_box(kit, Vector3(1.4, 2.45, 0.12), Vector3(door.x, 1.22, fz - 0.03), Color(0.95, 0.92, 0.85))
	_box(kit, Vector3(1.1, 2.2, 0.08), Vector3(door.x, 1.1, fz - 0.08), Color(0.2, 0.42, 0.3))
	_box(kit, Vector3(0.08, 0.08, 0.06), Vector3(door.x + 0.4, 1.05, fz - 0.14), YELLOW)
	_box(kit, Vector3(0.9, 0.08, 0.5), Vector3(door.x, 2.6, fz - 0.25), Color(0.3, 0.3, 0.32))
	lights.add_box(Vector3(0.22, 0.14, 0.14), Transform3D(Basis.IDENTITY, Vector3(door.x, 2.82, fz - 0.12)), Color(1.0, 0.85, 0.5))
	# Paillasson « BIENVENIDO (O NO) », couleur seulement.
	_box(kit, Vector3(1.0, 0.03, 0.6), Vector3(door.x, 0.015, fz - 0.4), Color(0.55, 0.35, 0.2))
	# Étage : deux fenêtres, une porte-fenêtre sur un petit balcon.
	_window_row(parts, -s.x * 0.5 + 1.6, s.x * 0.5 - 1.6, 4.7, 1.6, fz, 2.9, 1.3, 2, 1.0)
	_box(kit, Vector3(1.3, 2.3, 0.06), Vector3(0, 5.35, fz - 0.03), Color(0.3, 0.2, 0.15))
	lights.add_box(Vector3(1.0, 2.0, 0.04), Transform3D(Basis.IDENTITY, Vector3(0, 5.3, fz - 0.06)), WINDOW_LIT.darkened(0.2))
	_solid(parts, Vector3(3.2, 0.15, 1.1), Vector3(0, 4.22, fz - 0.55), CONCRETE)
	for i in 9:
		_box(kit, Vector3(0.04, 0.9, 0.04), Vector3(-1.5 + i * 0.375, 4.75, fz - 1.07), IRON)
	_box(kit, Vector3(3.2, 0.05, 0.05), Vector3(0, 5.2, fz - 1.07), IRON)
	# Linge qui sèche sur un fil, entre le balcon et la fenêtre de gauche.
	var line_y := 6.3
	_box(kit, Vector3(4.6, 0.02, 0.02), Vector3(-2.2, line_y, fz - 0.9), DARK)
	var clothes: Array[Color] = [Color(1.0, 0.85, 0.2), Color(0.95, 0.3, 0.5), Color(0.95, 0.95, 0.95), Color(0.3, 0.6, 0.95)]
	for i in clothes.size():
		var w := 0.45 if i % 2 == 0 else 0.6
		_box(kit, Vector3(w, 0.55 + (i % 3) * 0.12, 0.03), Vector3(-4.1 + i * 0.95, line_y - 0.32, fz - 0.9), clothes[i])
	# Climatiseur qui goutte, antenne et citerne sur le toit.
	_box(kit, Vector3(0.75, 0.5, 0.55), Vector3(s.x * 0.5 - 1.6, 5.0, fz - 0.28), Color(0.85, 0.85, 0.8))
	_box(kit, Vector3(0.55, 0.32, 0.02), Vector3(s.x * 0.5 - 1.6, 5.0, fz - 0.56), Color(0.4, 0.4, 0.42))
	kit.add_cylinder(0.8, 0.8, 1.1, 10, Transform3D(Basis.IDENTITY, Vector3(-3.0, 8.15, cz + 1.5)), Color(0.15, 0.15, 0.17))
	_shape(parts, Vector3(1.6, 1.1, 1.6), Vector3(-3.0, 8.15, cz + 1.5))
	_box(kit, Vector3(0.06, 1.6, 0.06), Vector3(3.5, 8.4, cz), IRON)
	_box(kit, Vector3(1.4, 0.05, 0.05), Vector3(3.5, 9.1, cz), IRON)


# --- Affaires (Les Affaires 1/6) : arcade, vidéo-club, discothèque, food truck --------

## Vitrine éclairée de `x0` à `x1` (fond allumé, vitre devant, cadre).
static func _shop_window(parts: Dictionary, x0: float, x1: float, y0: float, y1: float, fz: float, inside: Color, frame: Color) -> void:
	var kit: MeshKit = parts["main"]
	var w := x1 - x0
	var mid := Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, fz)
	(parts["lights"] as MeshKit).add_box(Vector3(w, y1 - y0, 0.04), Transform3D(Basis.IDENTITY, mid + Vector3(0, 0, -0.04)), inside)
	(parts["glass"] as MeshKit).add_box(Vector3(w, y1 - y0, 0.03), Transform3D(Basis.IDENTITY, mid + Vector3(0, 0, -0.32)), GLASS)
	for side: float in [-1.0, 1.0]:
		_box(kit, Vector3(0.14, y1 - y0 + 0.28, 0.34), mid + Vector3(side * (w * 0.5 + 0.07), 0, -0.17), frame)
		_box(kit, Vector3(w + 0.28, 0.14, 0.34), mid + Vector3(0, side * ((y1 - y0) * 0.5 + 0.07), -0.17), frame)


## Porte vitrée (deux battants) au milieu de la façade.
static func _glass_door(parts: Dictionary, x: float, fz: float, width: float, frame: Color) -> void:
	_box(parts["main"], Vector3(width + 0.3, 2.65, 0.14), Vector3(x, 1.32, fz - 0.04), frame)
	(parts["glass"] as MeshKit).add_box(Vector3(width, 2.4, 0.04), Transform3D(Basis.IDENTITY, Vector3(x, 1.2, fz - 0.13)), GLASS)
	_box(parts["main"], Vector3(0.05, 2.4, 0.06), Vector3(x, 1.2, fz - 0.16), frame)


## La borne du trottoir de l'Arcade Galaxia (au sol, devant la vitrine).
static func arcade_cabinet_local() -> Vector3:
	return Vector3(-size_of(ARCADE).x * 0.5 + 1.2, 0.0, facade_z(ARCADE) - 0.75)


## Salle d'arcade : façade violette, bornes alignées derrière la vitrine.
static func _build_arcade(parts: Dictionary) -> void:
	var kind := ARCADE
	var s := size_of(kind)
	var kit: MeshKit = parts["main"]
	var lights: MeshKit = parts["lights"]
	var fz := facade_z(kind)
	var back := s.z * 0.5
	var depth := back - fz
	var cz := (fz + back) * 0.5
	var violet := Color(0.28, 0.14, 0.42)
	_block(parts, s.x, s.y, depth, cz, violet)
	_band(kit, s.x, depth, cz, 0.3, 0.6, Color(0.1, 0.08, 0.14))
	_band(kit, s.x, depth, cz, 3.7, 0.2, Color(0.3, 1.0, 0.85))
	var frame := Color(0.12, 0.1, 0.16)
	for side: float in [-1.0, 1.0]:
		var x0 := 1.3 if side > 0.0 else -s.x * 0.5 + 0.7
		var x1 := s.x * 0.5 - 0.7 if side > 0.0 else -1.3
		_shop_window(parts, x0, x1, 0.7, 3.1, fz, Color(0.18, 0.1, 0.3), frame)
		# Bornes vues de dos : caisse, écran allumé côté salle (on voit la lueur).
		var n := floori((x1 - x0) / 1.1)
		for i in n:
			var x := x0 + 0.55 + i * 1.1
			var c: Color = [Color(0.85, 0.2, 0.25), Color(0.2, 0.35, 0.9), Color(0.95, 0.75, 0.15)][i % 3]
			_box(kit, Vector3(0.8, 1.7, 0.1), Vector3(x, 1.55, fz - 0.1), c)
			lights.add_box(Vector3(0.55, 0.42, 0.04), Transform3D(Basis.IDENTITY, Vector3(x, 1.9, fz - 0.16)), Color(0.4, 1.0, 0.6) if i % 2 else Color(1.0, 0.45, 0.9))
	_glass_door(parts, 0.0, fz, 1.8, frame)
	_steps(parts, 3.0, fz)
	# Une borne dehors, contre la vitrine : on y joue pour 1 $ (Retours 3/5).
	var cab := arcade_cabinet_local()
	_solid(parts, Vector3(0.8, 1.8, 0.7), cab + Vector3(0, 0.9, 0), Color(0.2, 0.35, 0.9))
	lights.add_box(Vector3(0.55, 0.45, 0.04), Transform3D(Basis(Vector3.RIGHT, -0.2), cab + Vector3(0, 1.35, -0.37)), Color(0.4, 1.0, 0.6))
	_box(kit, Vector3(0.7, 0.08, 0.3), cab + Vector3(0, 1.0, -0.45), DARK)
	# Caisson de l'enseigne, étoiles et planètes peintes.
	_box(kit, Vector3(s.x - 1.0, 1.2, 0.3), Vector3(0, 4.55, fz - 0.2), Color(0.06, 0.04, 0.12))
	lights.add_box(Vector3(s.x - 1.4, 0.06, 0.06), Transform3D(Basis.IDENTITY, Vector3(0, 3.98, fz - 0.37)), Color(1.0, 0.4, 0.9))
	for st: Array in [[-5.6, 5.6, 0.22], [-4.6, 6.0, 0.14], [4.8, 5.7, 0.2], [5.7, 6.1, 0.12], [3.6, 6.0, 0.1]]:
		lights.add_box(Vector3(st[2], st[2], 0.04), Transform3D(Basis(Vector3.BACK, PI * 0.25), Vector3(st[0], st[1], fz - 0.04)), Color(1.0, 0.95, 0.5))
	kit.add_cylinder(0.45, 0.45, 0.04, 12, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-3.0, 5.75, fz - 0.03)), Color(0.95, 0.5, 0.2))


## Vidéo-club : façade jaune et rouge, affiches de films dans la vitrine,
## boîte de retour des cassettes.
static func _build_videoclub(parts: Dictionary) -> void:
	var kind := VIDEOCLUB
	var s := size_of(kind)
	var kit: MeshKit = parts["main"]
	var lights: MeshKit = parts["lights"]
	var fz := facade_z(kind)
	var back := s.z * 0.5
	var depth := back - fz
	var cz := (fz + back) * 0.5
	var yellow := Color(0.95, 0.82, 0.35)
	var red := Color(0.75, 0.12, 0.1)
	# (Le bâtiment est plus bas que son emprise : la cassette dépasse du toit.)
	var h := 5.0
	_block(parts, s.x, h, depth, cz, yellow)
	_band(kit, s.x, depth, cz, 0.3, 0.6, red.darkened(0.3))
	_band(kit, s.x, depth, cz, 3.6, 0.9, red)
	var frame := Color(0.15, 0.12, 0.12)
	var x0 := -s.x * 0.5 + 0.7
	var x1 := s.x * 0.5 - 3.0
	_shop_window(parts, x0, x1, 0.8, 3.0, fz, Color(0.95, 0.9, 0.8), frame)
	# Affiches : des rectangles de couleurs criardes collés derrière la vitre.
	var posters := [Color(0.9, 0.2, 0.15), Color(0.15, 0.2, 0.5), Color(0.1, 0.55, 0.3), Color(0.95, 0.5, 0.1), Color(0.5, 0.15, 0.55)]
	var n := floori((x1 - x0) / 1.25)
	for i in n:
		_box(kit, Vector3(0.9, 1.3, 0.03), Vector3(x0 + 0.65 + i * 1.25, 1.95, fz - 0.1), posters[i % posters.size()])
	_glass_door(parts, s.x * 0.5 - 1.6, fz, 1.2, frame)
	_steps(parts, s.x, fz)
	# Boîte de retour « DEVOLUCIONES » contre le mur, à gauche de la vitrine.
	_solid(parts, Vector3(0.7, 1.1, 0.5), Vector3(-s.x * 0.5 - 0.4, 0.55, fz - 0.6), red)
	_box(kit, Vector3(0.5, 0.06, 0.02), Vector3(-s.x * 0.5 - 0.4, 0.9, fz - 0.86), DARK)
	# Cassette géante sur le toit, enseigne lumineuse.
	var tape := Vector3(0, h + 1.4, fz + 0.6)
	_box(kit, Vector3(4.0, 2.2, 0.4), tape, Color(0.08, 0.08, 0.1))
	_box(kit, Vector3(3.0, 0.8, 0.05), tape + Vector3(0, 0.15, -0.22), Color(0.95, 0.95, 0.9))
	for side: float in [-1.0, 1.0]:
		kit.add_cylinder(0.34, 0.34, 0.06, 10, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), tape + Vector3(side * 0.9, 0.15, -0.25)), Color(0.2, 0.2, 0.22))
	_shape(parts, Vector3(4.0, 2.2, 0.4), tape)
	lights.add_box(Vector3(s.x - 1.0, 0.06, 0.06), Transform3D(Basis.IDENTITY, Vector3(0, 3.12, fz - 0.12)), Color(1.0, 0.9, 0.4))


## Discothèque Saturno : bloc noir, anneau de Saturne lumineux au-dessus de
## l'entrée, marquise à ampoules, cordon de velours.
static func _build_disco(parts: Dictionary) -> void:
	var kind := DISCO
	var s := size_of(kind)
	var kit: MeshKit = parts["main"]
	var lights: MeshKit = parts["lights"]
	var fz := facade_z(kind)
	var back := s.z * 0.5
	var front := -s.z * 0.5
	var depth := back - fz
	var cz := (fz + back) * 0.5
	var black := Color(0.08, 0.07, 0.1)
	_block(parts, s.x, s.y, depth, cz, black)
	# Bandes de néon sur toute la façade.
	for k in 3:
		var c: Color = [Color(1.0, 0.3, 0.75), Color(0.3, 0.85, 1.0), Color(1.0, 0.8, 0.3)][k]
		lights.add_box(Vector3(s.x + 0.1, 0.12, 0.06), Transform3D(Basis.IDENTITY, Vector3(0, s.y - 1.1 + k * 0.35, fz - 0.06)), c)
	# Entrée : double porte capitonnée, marquise à ampoules.
	_box(kit, Vector3(3.2, 2.9, 0.16), Vector3(0, 1.45, fz - 0.05), Color(0.45, 0.05, 0.12))
	_box(kit, Vector3(0.06, 2.7, 0.04), Vector3(0, 1.35, fz - 0.15), Color(0.9, 0.75, 0.3))
	_box(kit, Vector3(7.0, 0.35, 3.0), Vector3(0, 3.4, fz - 1.5), Color(0.15, 0.12, 0.18))
	for i in 12:
		var x := -3.3 + i * 0.6
		lights.add_box(Vector3(0.14, 0.14, 0.14), Transform3D(Basis.IDENTITY, Vector3(x, 3.18, fz - 2.95)), Color(1.0, 0.9, 0.55))
	_steps(parts, 4.0, fz)
	# Saturne : la planète (disque) et son anneau, debout au-dessus de la marquise.
	# L'anneau : une ellipse allumée derrière la planète, évidée en noir.
	var planet := Vector3(0, 5.75, fz)
	var flat := (Basis(Vector3.BACK, 0.22) * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(1.0, 1.0, 0.32)))
	lights.add_cylinder(2.6, 2.6, 0.06, 20, Transform3D(flat, planet + Vector3(0, 0, -0.08)), Color(1.0, 0.4, 0.85))
	kit.add_cylinder(2.1, 2.1, 0.06, 20, Transform3D(flat, planet + Vector3(0, 0, -0.12)), black)
	kit.add_cylinder(1.05, 1.05, 0.3, 16, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), planet + Vector3(0, 0, -0.3)), Color(0.95, 0.6, 0.25))
	_box(kit, Vector3(1.9, 0.14, 0.04), planet + Vector3(0, 0.25, -0.46), Color(0.85, 0.45, 0.2))
	# Cordon de velours et ses poteaux dorés devant l'entrée.
	var g: float = parts["ground"]
	var rope_z := fz - 3.6
	for i in 4:
		var x := -2.4 + i * 1.6
		if i == 1 or i == 2:
			continue
		kit.add_cylinder(0.06, 0.06, 1.0 - g, 6, Transform3D(Basis.IDENTITY, Vector3(x, (1.0 + g) * 0.5, rope_z)), Color(0.9, 0.75, 0.3))
		kit.add_cylinder(0.1, 0.1, 0.08, 8, Transform3D(Basis.IDENTITY, Vector3(x, 1.02, rope_z)), Color(0.9, 0.75, 0.3))
	for side: float in [-1.0, 1.0]:
		_box(kit, Vector3(4.6, 0.06, 0.06), Vector3(side * 4.7, 0.85, rope_z), Color(0.65, 0.05, 0.15))
	# Le sol de la cour, un tapis rouge jusqu'au trottoir.
	# (Une estrade : la cour peut être plus basse que le plancher.)
	var carpet := Vector3(2.2, -g + 0.03, fz - front - 0.6)
	_solid(parts, carpet, Vector3(0, (g + 0.03) * 0.5, (fz + front) * 0.5 + 0.3), Color(0.6, 0.05, 0.1))


## Food truck Cubano : camionnette garée au fond de sa terrasse, comptoir
## sous l'auvent, tables et parasols.
static func _build_foodtruck(parts: Dictionary) -> void:
	var kind := FOODTRUCK
	var s := size_of(kind)
	var kit: MeshKit = parts["main"]
	var lights: MeshKit = parts["lights"]
	var front := -s.z * 0.5
	var back := s.z * 0.5
	var g: float = parts["ground"]
	# Terrasse : une dalle en pente douce depuis le trottoir, puis à plat
	# jusqu'au camion (le comptoir est sur le plat).
	var flat_from := 0.4
	_apron(parts, -s.x * 0.5, s.x * 0.5, front, flat_from)
	_solid(parts, Vector3(s.x, -g + 0.02, back - flat_from), Vector3(0, (g + 0.02) * 0.5, (back + flat_from) * 0.5), Color(0.78, 0.7, 0.58))
	var low := g + 0.25
	# Le camion : caisse, cabine à droite, roues ; le passe-plat vers la rue.
	var cream := Color(0.96, 0.9, 0.72)
	var teal := Color(0.1, 0.55, 0.55)
	var truck := Vector3(-0.8, 0.0, back - 1.6)
	_solid(parts, Vector3(5.2, 2.5, 2.3), truck + Vector3(0, 1.75, 0), cream)
	_box(kit, Vector3(5.24, 0.5, 2.34), truck + Vector3(0, 0.75, 0), teal)
	_solid(parts, Vector3(1.8, 1.9, 2.2), truck + Vector3(3.5, 1.45, 0), teal)
	(parts["glass"] as MeshKit).add_box(Vector3(0.05, 0.8, 1.9), Transform3D(Basis.IDENTITY, truck + Vector3(4.42, 1.9, 0)), GLASS)
	for x: float in [-1.7, 1.4, 3.6]:
		for side: float in [-1.0, 1.0]:
			kit.add_cylinder(0.42, 0.42, 0.25, 10, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), truck + Vector3(x, 0.42, side * 1.1)), TIRE)
	# Passe-plat allumé, comptoir et auvent rayé.
	var hatch := truck + Vector3(-0.3, 1.85, -1.16)
	lights.add_box(Vector3(3.4, 0.95, 0.04), Transform3D(Basis.IDENTITY, hatch), Color(1.0, 0.85, 0.55))
	_box(kit, Vector3(3.8, 0.1, 0.55), hatch + Vector3(0, -0.6, -0.2), Color(0.55, 0.35, 0.2))
	for i in 6:
		var c := Color(0.85, 0.15, 0.15) if i % 2 == 0 else Color(0.97, 0.97, 0.93)
		_box(kit, Vector3(0.65, 0.05, 1.3), hatch + Vector3(-1.62 + i * 0.65, 0.9, -0.6), c)
	# Enseigne sur le toit : un sandwich géant.
	var top := truck + Vector3(-0.3, 3.3, 0)
	_box(kit, Vector3(2.4, 0.3, 0.9), top, Color(0.85, 0.6, 0.3))
	_box(kit, Vector3(2.3, 0.12, 0.92), top + Vector3(0, 0.2, 0), Color(0.3, 0.7, 0.2))
	_box(kit, Vector3(2.4, 0.3, 0.9), top + Vector3(0, 0.4, 0), Color(0.88, 0.65, 0.32))
	# Tables, tabourets, parasols.
	# (De côté : l'allée du trottoir au passe-plat reste libre.)
	for t: Array in [[-5.0, front + 2.4], [2.2, front + 2.0], [4.9, front + 3.0]]:
		# Posées sur la pente.
		var on_ramp := low + (float(t[1]) - front) / (flat_from - front) * (0.02 - low)
		var at := Vector3(t[0], on_ramp, t[1])
		kit.add_cylinder(0.5, 0.5, 0.05, 10, Transform3D(Basis.IDENTITY, at + Vector3(0, 0.75, 0)), Color(0.95, 0.95, 0.92))
		kit.add_cylinder(0.05, 0.05, 2.3, 6, Transform3D(Basis.IDENTITY, at + Vector3(0, 1.15, 0)), Color(0.8, 0.8, 0.8))
		kit.add_cylinder(0.05, 1.3, 0.35, 8, Transform3D(Basis.IDENTITY, at + Vector3(0, 2.3, 0)), Color(0.95, 0.4, 0.15) if t[0] != 2.2 else teal)
		_shape(parts, Vector3(0.9, 0.8, 0.9), at + Vector3(0, 0.4, 0))
		for k in 3:
			var a := k * TAU / 3.0
			kit.add_cylinder(0.18, 0.18, 0.55, 8, Transform3D(Basis.IDENTITY, at + Vector3(cos(a) * 0.85, 0.18, sin(a) * 0.85)), Color(0.55, 0.35, 0.2))


# --- Casse du Ferrailleur -----------------------------------------------------------

static func _build_casse(parts: Dictionary, rng: RandomNumberGenerator) -> void:
	var kind := CASSE
	var s := size_of(kind)
	var kit: MeshKit = parts["main"]
	var g: float = parts["ground"]
	var hx := s.x * 0.5 - 0.15
	var hz := s.z * 0.5 - 0.15
	var gate := 3.6
	# Palissade de tôle tout autour, portail au milieu de la façade.
	var panels: Array[Color] = [RUST, Color(0.5, 0.52, 0.54), Color(0.3, 0.42, 0.55), Color(0.55, 0.5, 0.42)]
	_sheet_fence(parts, Vector3(-hx, 0, -hz), Vector3(-gate, 0, -hz), 2.6, panels, rng)
	_sheet_fence(parts, Vector3(gate, 0, -hz), Vector3(hx, 0, -hz), 2.6, panels, rng)
	_sheet_fence(parts, Vector3(-hx, 0, hz), Vector3(hx, 0, hz), 2.6, panels, rng)
	for side: float in [-1.0, 1.0]:
		_sheet_fence(parts, Vector3(side * hx, 0, -hz), Vector3(side * hx, 0, hz), 2.6, panels, rng)
	# Portique et enseigne.
	for side: float in [-1.0, 1.0]:
		_solid(parts, Vector3(0.35, 5.4 - g, 0.35), Vector3(side * (gate + 0.2), (5.4 + g) * 0.5, -hz), IRON)
	_box(kit, Vector3(gate * 2.0 + 3.0, 1.1, 0.14), Vector3(0, 4.75, -hz), Color(0.2, 0.18, 0.16))
	_box(kit, Vector3(10.0, 0.6, 0.06), Vector3(-12.5, 1.6, -hz - 0.06), Color(0.55, 0.12, 0.1))
	# Bureau du Ferrailleur : un préfabriqué près de l'entrée.
	var office := Vector3(9.0, 0.0, -hz + 3.2)
	_solid(parts, Vector3(6.0, 2.7 - g, 2.5), office + Vector3(0, (2.7 + g) * 0.5, 0), Color(0.86, 0.8, 0.62))
	_box(kit, Vector3(6.3, 0.15, 2.8), office + Vector3(0, 2.75, 0), STEEL)
	(parts["glass"] as MeshKit).add_box(Vector3(1.8, 0.9, 0.05), Transform3D(Basis.IDENTITY, office + Vector3(-1.2, 1.6, -1.27)), GLASS)
	_box(kit, Vector3(0.9, 2.0, 0.06), office + Vector3(1.6, 1.0, -1.27), Color(0.45, 0.3, 0.2))
	_box((parts["lights"] as MeshKit), Vector3(0.3, 0.2, 0.2), office + Vector3(1.6, 2.3, -1.35), WINDOW_LIT)
	# Piles de voitures écrasées, en rangées, une allée au milieu.
	var crane := Vector3(10.0, 0.0, 6.0)
	for gz in 5:
		for gx in 7:
			var x := -18.0 + gx * 6.0
			var z := -4.5 + gz * 4.6
			if absf(x) < 4.0 or Vector2(x - crane.x, z - crane.z).length() < 5.0:
				continue
			if rng.randf() < 0.15:
				continue
			_car_stack(parts, Vector3(x + rng.randf_range(-0.6, 0.6), 0.0, z), rng.randi_range(2, 5), rng)
	# Épaves entières près de l'entrée.
	for i in 3:
		_wreck(parts, Vector3(-16.0 + i * 4.6, 0.0, -hz + 3.5 + rng.randf_range(-0.5, 0.5)),
				rng.randf_range(-0.3, 0.3), WRECK_COLORS[rng.randi() % WRECK_COLORS.size()], false)
	# Grue à grappin : chenilles, cabine, flèche, électro-aimant au bout.
	_solid(parts, Vector3(3.2, 1.1 - g, 4.2), crane + Vector3(0, (1.1 + g) * 0.5, 0), IRON)
	_solid(parts, Vector3(2.6, 1.9, 3.0), crane + Vector3(0, 2.05, 0.3), YELLOW)
	(parts["glass"] as MeshKit).add_box(Vector3(1.2, 0.9, 1.0), Transform3D(Basis.IDENTITY, crane + Vector3(-0.8, 3.4, -0.6)), GLASS)
	_box(kit, Vector3(1.3, 1.2, 1.1), crane + Vector3(-0.8, 3.2, -0.6), YELLOW.darkened(0.15))
	var tip := crane + Vector3(-7.5, 9.5, -0.5)
	_bar(kit, crane + Vector3(0.0, 2.8, 0.0), tip, 0.5, YELLOW)
	_bar(kit, tip, tip + Vector3(0, -4.2, 0), 0.06, IRON)
	kit.add_cylinder(0.9, 0.9, 0.35, 10, Transform3D(Basis.IDENTITY, tip + Vector3(0, -4.4, 0)), DARK)


## Pile de `count` voitures écrasées, posée au sol en `at`.
static func _car_stack(parts: Dictionary, at: Vector3, count: int, rng: RandomNumberGenerator) -> void:
	var kit: MeshKit = parts["main"]
	var g: float = parts["ground"]
	var y := g
	for k in count:
		var h := rng.randf_range(0.45, 0.65)
		var bottom := y if k > 0 else g
		var top := y + h if k > 0 else 0.0 + h
		var color := WRECK_COLORS[rng.randi() % WRECK_COLORS.size()].darkened(rng.randf_range(0.0, 0.25))
		var turn := Basis(Vector3.UP, rng.randf_range(-0.2, 0.2) + (PI * 0.5 if rng.randf() < 0.15 else 0.0))
		kit.add_box(Vector3(3.7, top - bottom, 1.7), Transform3D(turn, at + Vector3(rng.randf_range(-0.2, 0.2), (top + bottom) * 0.5, rng.randf_range(-0.2, 0.2))), color)
		y = top
	_shape(parts, Vector3(3.8, y - g, 2.0), at + Vector3(0, (y + g) * 0.5, 0))


## Épave entière (caisse, habitacle, roues ou cales), orientée de `yaw`.
static func _wreck(parts: Dictionary, at: Vector3, yaw: float, color: Color, on_blocks: bool) -> void:
	var kit: MeshKit = parts["main"]
	var g: float = parts["ground"]
	var basis := Basis(Vector3.UP, yaw)
	var xf := Transform3D(basis, at)
	var lift := 0.45
	kit.add_box(Vector3(4.2, 0.7, 1.75), xf * Transform3D(Basis.IDENTITY, Vector3(0, lift + 0.35, 0)), color)
	kit.add_box(Vector3(2.2, 0.6, 1.6), xf * Transform3D(Basis.IDENTITY, Vector3(-0.2, lift + 1.0, 0)), color.darkened(0.15))
	(parts["glass"] as MeshKit).add_box(Vector3(2.0, 0.5, 1.62), xf * Transform3D(Basis.IDENTITY, Vector3(-0.2, lift + 1.0, 0)), GLASS)
	for corner: Vector2 in [Vector2(1.3, 0.7), Vector2(-1.3, 0.7), Vector2(1.3, -0.7), Vector2(-1.3, -0.7)]:
		if on_blocks:
			kit.add_box(Vector3(0.35, lift - g, 0.35), xf * Transform3D(Basis.IDENTITY, Vector3(corner.x, (lift + g) * 0.5, corner.y)), CONCRETE)
		else:
			kit.add_box(Vector3(0.6, lift - g + 0.1, 0.25), xf * Transform3D(Basis.IDENTITY, Vector3(corner.x, (lift + g) * 0.5, corner.y * 1.1)), TIRE)
	_shape(parts, Vector3(4.2, 1.8 - g, 1.8), at + Vector3(0, (1.8 + g) * 0.5, 0), basis)


# --- Déchetterie --------------------------------------------------------------------

static func _bin_x(i: int) -> float:
	return -8.6 + i * 5.2


static func _build_dechetterie(parts: Dictionary, rng: RandomNumberGenerator) -> void:
	var kind := DECHETTERIE
	var s := size_of(kind)
	var kit: MeshKit = parts["main"]
	var g: float = parts["ground"]
	var hx := s.x * 0.5 - 0.2
	var hz := s.z * 0.5 - 0.2
	var gate := 3.6
	_fence(parts, Vector3(-hx, 0, -hz), Vector3(-gate, 0, -hz), 2.4)
	_fence(parts, Vector3(gate, 0, -hz), Vector3(hx, 0, -hz), 2.4)
	_fence(parts, Vector3(-hx, 0, hz), Vector3(hx, 0, hz), 2.4)
	for side: float in [-1.0, 1.0]:
		_fence(parts, Vector3(side * hx, 0, -hz), Vector3(side * hx, 0, hz), 2.4)
	# Panneau à l'entrée.
	_box(kit, Vector3(6.0, 1.7, 0.08), Vector3(8.0, 2.25, -hz - 0.04), Color(0.12, 0.3, 0.2))
	# Quai surélevé au fond, rampe sur la gauche.
	var quay_z := 7.0
	var quay_h := 2.0
	_solid(parts, Vector3(s.x - 5.0, quay_h - g, hz - quay_z), Vector3(2.0, (quay_h + g) * 0.5, (quay_z + hz) * 0.5), CONCRETE)
	_box(kit, Vector3(s.x - 5.0, 0.12, 0.25), Vector3(2.0, quay_h + 0.06, quay_z + 0.12), Color(0.95, 0.8, 0.1))
	_ramp(parts, -hx + 0.4, -hx + 4.4, quay_z - 12.0, quay_z, quay_h)
	_solid(parts, Vector3(4.0, quay_h - g, hz - quay_z), Vector3(-hx + 2.4, (quay_h + g) * 0.5, (quay_z + hz) * 0.5), CONCRETE)
	# Garde-corps au bord du quai.
	for i in 13:
		var x := -11.0 + i * 2.25
		_box(kit, Vector3(0.08, 1.0, 0.08), Vector3(x, quay_h + 0.5, quay_z + 0.3), IRON)
	_box(kit, Vector3(27.0, 0.08, 0.08), Vector3(2.5, quay_h + 1.0, quay_z + 0.3), IRON)
	# Bennes au pied du quai, pleines de leur bazar.
	var bins: Array[Color] = [Color(0.2, 0.5, 0.25), Color(0.2, 0.35, 0.65), Color(0.85, 0.65, 0.1), Color(0.5, 0.52, 0.55), Color(0.85, 0.4, 0.12)]
	var stuff: Array[Color] = [WOOD, RUST, Color(0.6, 0.58, 0.55), Color(0.85, 0.82, 0.72), Color(0.3, 0.32, 0.28)]
	for i in 5:
		_skip(parts, Vector3(_bin_x(i), 0.0, quay_z - 3.0), bins[i], stuff[i], rng)
		_box(kit, Vector3(2.2, 0.42, 0.04), Vector3(_bin_x(i), 2.45, quay_z + 0.27), Color(0.12, 0.3, 0.2))
	# Tas de sacs-poubelle près de l'entrée et cabane du gardien.
	for k in 14:
		var bag := Vector3(-12.0 + rng.randf_range(-3.0, 3.0), 0.0, -8.0 + rng.randf_range(-2.5, 2.5))
		var size := Vector3(rng.randf_range(0.6, 0.9), rng.randf_range(0.5, 0.8), rng.randf_range(0.6, 0.9))
		var dark: Color = [Color(0.08, 0.08, 0.08), Color(0.15, 0.25, 0.12), Color(0.2, 0.2, 0.25)][k % 3]
		kit.add_box(size + Vector3(0, -g, 0), Transform3D(Basis(Vector3.UP, rng.randf() * TAU), bag + Vector3(0, (size.y + g) * 0.5, 0)), dark)
	var hut := Vector3(hx - 2.0, 0.0, -hz + 2.5)
	_solid(parts, Vector3(2.4, 2.5 - g, 2.4), hut + Vector3(0, (2.5 + g) * 0.5, 0), Color(0.9, 0.9, 0.86))
	_box(kit, Vector3(2.7, 0.15, 2.7), hut + Vector3(0, 2.55, 0), Color(0.25, 0.5, 0.3))
	(parts["glass"] as MeshKit).add_box(Vector3(1.6, 0.8, 0.05), Transform3D(Basis.IDENTITY, hut + Vector3(0, 1.6, -1.22)), GLASS)


## Benne ouverte (bouts inclinés), long côté le long de z.
static func _skip(parts: Dictionary, at: Vector3, color: Color, content: Color, rng: RandomNumberGenerator) -> void:
	var kit: MeshKit = parts["main"]
	var g: float = parts["ground"]
	var w := 2.3
	var l := 5.0
	var h := 1.7
	var tilt := 0.28
	kit.add_box(Vector3(w, 0.2 - g, l - 1.0), Transform3D(Basis.IDENTITY, at + Vector3(0, (0.2 + g) * 0.5, 0)), color.darkened(0.3))
	for side: float in [-1.0, 1.0]:
		_box(kit, Vector3(0.1, h - 0.2, l - 0.4), at + Vector3(side * (w * 0.5 - 0.05), 0.2 + (h - 0.2) * 0.5, 0), color)
		var end := Basis(Vector3.RIGHT, side * tilt)
		var center := Vector3(0, 0.2 + (h - 0.2) * 0.5, side * (l * 0.5 - 0.5 + (h - 0.2) * 0.5 * sin(tilt)))
		kit.add_box(Vector3(w, h - 0.2, 0.1), Transform3D(end, at + center), color.darkened(0.1))
	# Le contenu dépasse un peu.
	for k in 5:
		var lump := Vector3(rng.randf_range(0.5, 1.1), rng.randf_range(0.4, 0.8), rng.randf_range(0.7, 1.4))
		kit.add_box(lump, Transform3D(Basis(Vector3.UP, rng.randf_range(-0.6, 0.6)),
				at + Vector3(rng.randf_range(-0.5, 0.5), h - 0.2, -1.6 + k * 0.8)), content.darkened(rng.randf_range(0.0, 0.3)))
	_shape(parts, Vector3(w + 0.2, h - g, l), at + Vector3(0, (h + g) * 0.5, 0))


# --- Entrepôt -----------------------------------------------------------------------

static func _build_entrepot(parts: Dictionary, variant: int, rng: RandomNumberGenerator) -> void:
	var kind := ENTREPOT
	var s := size_of(kind)
	var kit: MeshKit = parts["main"]
	var fz := facade_z(kind)
	var back := s.z * 0.5
	var depth := back - fz
	var cz := (fz + back) * 0.5
	var g: float = parts["ground"]
	var wall := WAREHOUSE_COLORS[variant % WAREHOUSE_COLORS.size()]
	var eaves := 8.0
	_block(parts, s.x, eaves, depth, cz, wall, false)
	_gable_roof(kit, s.x, depth, cz, eaves, 2.0, wall, Color(0.42, 0.44, 0.46))
	# Nervures de la tôle en façade.
	for i in 20:
		var x := -s.x * 0.5 + 0.75 + i * 1.5
		_box(kit, Vector3(0.1, eaves, 0.1), Vector3(x, eaves * 0.5, fz - 0.05), wall.darkened(0.15))
	# Grand rideau au milieu-gauche, deux portes de quai à droite.
	_box(kit, Vector3(7.4, 6.3, 0.2), Vector3(-4.5, 3.15, fz - 0.12), Color(0.85, 0.82, 0.3))
	_box(kit, Vector3(7.0, 6.0, 0.12), Vector3(-4.5, 3.0, fz - 0.2), STEEL)
	for k in 14:
		_box(kit, Vector3(7.0, 0.05, 0.04), Vector3(-4.5, 0.4 + k * 0.4, fz - 0.27), STEEL.darkened(0.3))
	_solid(parts, Vector3(9.0, 1.2 - g, 3.0), Vector3(9.0, (1.2 + g) * 0.5, fz - 1.5), CONCRETE)
	for x: float in [7.0, 11.0]:
		_box(kit, Vector3(3.0, 3.0, 0.12), Vector3(x, 2.7, fz - 0.12), STEEL.darkened(0.1))
		for side: float in [-1.0, 1.0]:
			_box(kit, Vector3(0.25, 0.35, 0.18), Vector3(x + side * 1.2, 1.0, fz - 3.05), DARK)
	# Bande de jours en haut des côtés.
	for side: float in [-1.0, 1.0]:
		(parts["glass"] as MeshKit).add_box(Vector3(0.05, 0.9, depth - 2.0), Transform3D(Basis.IDENTITY, Vector3(side * (s.x * 0.5 + 0.03), 6.6, cz)), GLASS)
	_box((parts["lights"] as MeshKit), Vector3(0.5, 0.25, 0.3), Vector3(-4.5, 6.75, fz - 0.35), WINDOW_LIT)
	_apron(parts, -s.x * 0.5, s.x * 0.5, -s.z * 0.5, fz)
	# Palettes, caisses et un chariot élévateur sur l'aire.
	for i in 3:
		var at := Vector3(-13.0 + i * 1.6, 0.0, fz - 2.0 - (i % 2) * 1.5)
		var n := rng.randi_range(1, 3)
		for k in n:
			var c: Color = [WOOD, Color(0.7, 0.58, 0.4), Color(0.4, 0.45, 0.35)][rng.randi() % 3]
			_box(kit, Vector3(1.2, 0.14, 1.0), at + Vector3(0, 0.07 + k * 1.1, 0), WOOD.darkened(0.2))
			_box(kit, Vector3(1.1, 0.95, 0.95), at + Vector3(0, 0.62 + k * 1.1, 0), c)
		_shape(parts, Vector3(1.2, n * 1.1 - g, 1.0), at + Vector3(0, (n * 1.1 + g) * 0.5, 0))
	var lift := Vector3(2.2, 0.0, fz - 4.0)
	_solid(parts, Vector3(1.2, 1.3, 2.0), lift + Vector3(0, 0.75, 0.3), YELLOW)
	for side: float in [-1.0, 1.0]:
		_box(kit, Vector3(0.1, 2.6, 0.1), lift + Vector3(side * 0.45, 1.3, -0.75), IRON)
		_box(kit, Vector3(0.12, 0.06, 1.1), lift + Vector3(side * 0.35, 0.12, -1.35), IRON)
	_box(kit, Vector3(1.0, 0.08, 1.0), lift + Vector3(0, 2.3, 0.5), IRON)


# --- Hangar d'aérodrome -------------------------------------------------------------

## Hauteur de la voûte du hangar à l'abscisse `x`.
static func _vault(x: float, half: float, wall: float, rise: float) -> float:
	var r := clampf(x / half, -1.0, 1.0)
	return wall + rise * sqrt(1.0 - r * r)


static func _build_hangar(parts: Dictionary) -> void:
	var kind := HANGAR
	var s := size_of(kind)
	var kit: MeshKit = parts["main"]
	var fz := facade_z(kind)
	var back := s.z * 0.5
	var depth := back - fz
	var cz := (fz + back) * 0.5
	var half := s.x * 0.5
	var wall := 3.5
	var rise := s.y - wall
	var door := 12.0
	var door_h := 8.0
	var shell := Color(0.74, 0.76, 0.78)
	_foundation(parts, s.x, fz, back)
	# Abscisses de la voûte (les montants de la porte en font partie).
	var xs: Array[float] = []
	for i in 15:
		xs.append(-half + s.x * i / 14.0)
	for x: float in [-door, door]:
		if not xs.has(x):
			xs.append(x)
	xs.sort()
	# Voûte et flancs.
	for i in xs.size() - 1:
		var x0 := xs[i]
		var x1 := xs[i + 1]
		var y0 := _vault(x0, half, wall, rise)
		var y1 := _vault(x1, half, wall, rise)
		kit.add_quad(Vector3(x1, y1, fz), Vector3(x1, y1, back), Vector3(x0, y0, back), Vector3(x0, y0, fz), shell)
	for side: float in [-1.0, 1.0]:
		_box(kit, Vector3(0.2, wall, depth), Vector3(side * (half - 0.1), wall * 0.5, cz), shell.darkened(0.05))
	# Arceaux tous les 3,25 m.
	for k in 9:
		var z := fz + 0.5 + k * (depth - 1.0) / 8.0
		for i in xs.size() - 1:
			var x0 := xs[i]
			var x1 := xs[i + 1]
			var y0 := _vault(x0, half, wall, rise) + 0.04
			var y1 := _vault(x1, half, wall, rise) + 0.04
			kit.add_quad(Vector3(x1, y1, z - 0.12), Vector3(x1, y1, z + 0.12), Vector3(x0, y0, z + 0.12), Vector3(x0, y0, z - 0.12), shell.darkened(0.2))
	# Pignons : celui de devant laisse la porte ouverte, l'intérieur est sombre.
	for i in xs.size() - 1:
		var x0 := xs[i]
		var x1 := xs[i + 1]
		var y0 := _vault(x0, half, wall, rise)
		var y1 := _vault(x1, half, wall, rise)
		var opening := x0 >= -door - 0.01 and x1 <= door + 0.01
		var bottom := door_h if opening else 0.0
		var p: Array[Vector3] = [
			Vector3(x0, bottom, fz), Vector3(x1, bottom, fz), Vector3(x0, y0, fz), Vector3(x1, y1, fz),
			Vector3(x0, bottom, fz + 0.3), Vector3(x1, bottom, fz + 0.3), Vector3(x0, y0, fz + 0.3), Vector3(x1, y1, fz + 0.3),
		]
		kit.add_hexahedron(p, shell.lightened(0.05))
		kit.add_quad(Vector3(x1, 0.0, back), Vector3(x0, 0.0, back), Vector3(x0, y0, back), Vector3(x1, y1, back), shell.lightened(0.05))
	_box(kit, Vector3(door * 2.0, door_h, 0.2), Vector3(0, door_h * 0.5, fz + 0.45), DARK)
	# Portes coulissantes à moitié tirées, rail au-dessus.
	for side: float in [-1.0, 1.0]:
		_box(kit, Vector3(6.6, door_h - 0.1, 0.16), Vector3(side * (door - 3.3), door_h * 0.5, fz - 0.2), shell.darkened(0.12))
		for k in 6:
			_box(kit, Vector3(6.6, 0.05, 0.04), Vector3(side * (door - 3.3), 1.0 + k * 1.2, fz - 0.3), shell.darkened(0.3))
	_box(kit, Vector3(door * 2.0 + 2.0, 0.3, 0.3), Vector3(0, door_h + 0.15, fz - 0.2), IRON)
	_box((parts["lights"] as MeshKit), Vector3(1.2, 0.2, 0.3), Vector3(0, door_h + 0.45, fz - 0.3), WINDOW_LIT)
	_shape(parts, Vector3(s.x, wall + 0.5, depth), Vector3(0, (wall + 0.5) * 0.5, cz))
	_shape(parts, Vector3(s.x * 0.72, s.y - wall, depth), Vector3(0, wall + (s.y - wall) * 0.5, cz))
	_apron(parts, -half, half, -s.z * 0.5, fz)


# --- Base militaire ------------------------------------------------------------------

const ARMY_GREEN := Color(0.33, 0.38, 0.24)
const ARMY_DARK := Color(0.22, 0.26, 0.17)
const ARMY_SAND := Color(0.68, 0.62, 0.46)
const SANDBAG := Color(0.62, 0.55, 0.4)
## Demi-largeur du portail (m).
const BASE_GATE := 4.5
## Façade de la cabine du monte-charge (z local) : l'entrée du bunker.
const BASE_LIFT_Z := 10.0
## Casernement, armurerie (centre au sol, taille) et hangar (x, z).
const BASE_BARRACKS := Vector3(-19.0, 0.0, -2.0)
const BASE_BARRACKS_SIZE := Vector3(10.0, 3.6, 20.0)
const BASE_ARMORY := Vector3(19.0, 0.0, -11.0)
const BASE_ARMORY_SIZE := Vector3(12.0, 3.8, 10.0)
const BASE_HANGAR := Rect2(5.0, 5.0, 21.0, 19.0)
const BASE_HANGAR_HEIGHT := 5.2
## Miradors : aux quatre coins, en retrait du double grillage.
const BASE_TOWER_INSET := 5.0
const BASE_TOWER_FLOOR := 6.0


## Miradors (centre au sol, repère du bâtiment).
static func base_towers() -> Array[Vector3]:
	var s := size_of(BASE)
	var out: Array[Vector3] = []
	for sz: float in [-1.0, 1.0]:
		for sx: float in [-1.0, 1.0]:
			out.append(Vector3(sx * (s.x * 0.5 - BASE_TOWER_INSET), 0.0, sz * (s.z * 0.5 - BASE_TOWER_INSET)))
	return out


## Soldats de la cour : [position, cap] (repère du bâtiment ; ceux des
## miradors sur la plateforme).
static func base_guard_posts() -> Array:
	var s := size_of(BASE)
	var hz := s.z * 0.5 - 0.2
	var out := [
		[Vector3(BASE_GATE + 3.0, 0.0, -hz + 6.6), 0.0],
		[Vector3(-BASE_GATE - 2.0, 0.0, -hz + 5.0), 0.0],
		[Vector3(2.8, 0.0, BASE_LIFT_Z - 1.6), 0.0],
		[Vector3(BASE_HANGAR.get_center().x + 6.0, 0.0, BASE_HANGAR.position.y - 2.0), 0.0],
		[Vector3(BASE_ARMORY.x - 4.0, 0.0, BASE_ARMORY.z - BASE_ARMORY_SIZE.z * 0.5 - 1.5), 0.0],
	]
	for t in base_towers():
		out.append([t + Vector3(0.0, BASE_TOWER_FLOOR + 0.2, 0.0), atan2(-t.x, -t.z)])
	return out


## Porte du hangar (repère du bâtiment, au sol, dehors) : la rampe du bunker.
static func base_hangar_door() -> Vector3:
	return Vector3(BASE_HANGAR.get_center().x, 0.0, BASE_HANGAR.position.y - 1.4)


static func _build_base(parts: Dictionary) -> void:
	var s := size_of(BASE)
	var kit: MeshKit = parts["main"]
	var lights: MeshKit = parts["lights"]
	var g: float = parts["ground"]
	var hx := s.x * 0.5 - 0.2
	var hz := s.z * 0.5 - 0.2
	# Double grillage, barbelés en rouleaux au-dessus, portail dans les deux.
	for inset: float in [0.0, 2.0]:
		var x := hx - inset
		var z := hz - inset
		var corners: Array[Vector3] = [Vector3(-x, 0, -z), Vector3(-BASE_GATE, 0, -z), Vector3(BASE_GATE, 0, -z),
				Vector3(x, 0, -z), Vector3(x, 0, z), Vector3(-x, 0, z)]
		var runs := [[0, 1], [2, 3], [3, 4], [4, 5], [5, 0]]
		for r: Array in runs:
			_fence(parts, corners[r[0]], corners[r[1]], 2.8)
			_barbed(kit, corners[r[0]], corners[r[1]], 3.05)
	# Portique : piliers de béton, linteau, l'enseigne.
	for side: float in [-1.0, 1.0]:
		_solid(parts, Vector3(0.8, 5.0 - g, 0.8), Vector3(side * (BASE_GATE + 0.4), (5.0 + g) * 0.5, -hz), CONCRETE)
		for k in 4:
			_box(kit, Vector3(0.82, 0.3, 0.82), Vector3(side * (BASE_GATE + 0.4), 0.4 + k * 0.6, -hz), YELLOW if k % 2 == 0 else DARK)
	_box(kit, Vector3(BASE_GATE * 2.0 + 1.6, 1.6, 0.5), Vector3(0, 4.3, -hz), ARMY_GREEN)
	# Barrière levée (le planton est en pause) et son socle.
	var pivot := Vector3(BASE_GATE - 0.4, 1.0, -hz + 1.0)
	_solid(parts, Vector3(0.5, 1.0 - g, 0.5), Vector3(pivot.x, (1.0 + g) * 0.5, pivot.z), Color(0.9, 0.9, 0.88))
	var tip := pivot + Vector3(-2.2, 7.0, 0.0)
	for k in 6:
		_bar(kit, pivot.lerp(tip, k / 6.0), pivot.lerp(tip, (k + 1) / 6.0), 0.14, FIRE_RED if k % 2 == 0 else WHITE)
	# Guérite du planton, derrière le grillage intérieur.
	var booth := Vector3(BASE_GATE + 3.0, 0.0, -hz + 4.4)
	_solid(parts, Vector3(2.6, 2.6 - g, 2.6), booth + Vector3(0, (2.6 + g) * 0.5, 0), ARMY_SAND)
	_box(kit, Vector3(3.0, 0.2, 3.0), booth + Vector3(0, 2.7, 0), ARMY_DARK)
	for n: Vector3 in [Vector3.FORWARD, Vector3.LEFT]:
		(parts["glass"] as MeshKit).add_box(Vector3(1.8 if n == Vector3.FORWARD else 0.05, 0.9, 0.05 if n == Vector3.FORWARD else 1.8),
				Transform3D(Basis.IDENTITY, booth + Vector3(0, 1.6, 0) + n * 1.31), GLASS)
	_box(lights, Vector3(0.3, 0.2, 0.3), booth + Vector3(-1.0, 2.95, -1.0), Color(1.0, 0.3, 0.1))
	# Sacs de sable de part et d'autre du portail.
	for side: float in [-1.0, 1.0]:
		_sandbags(parts, Vector3(side * (BASE_GATE + 3.0), 0.0, -hz + 7.5), 4.0)
	# Miradors aux quatre coins.
	for t in base_towers():
		_tower(parts, t)
	# Casernement : long baraquement à toit de tôle, fenêtres sur la cour.
	var b := BASE_BARRACKS
	var bs := BASE_BARRACKS_SIZE
	_solid(parts, Vector3(bs.x, bs.y - g, bs.z), b + Vector3(0, (bs.y + g) * 0.5, 0), ARMY_SAND)
	_prism_roof(kit, b + Vector3(0, bs.y, 0), bs.x + 0.8, bs.z + 0.8, 1.6, ARMY_GREEN)
	for k in 6:
		var z := b.z - bs.z * 0.5 + 2.0 + k * 3.2
		(parts["glass"] as MeshKit).add_box(Vector3(0.06, 1.0, 1.4), Transform3D(Basis.IDENTITY, Vector3(b.x + bs.x * 0.5 + 0.03, 1.8, z)), GLASS)
		_box(lights, Vector3(0.04, 0.8, 1.2), Vector3(b.x + bs.x * 0.5 + 0.01, 1.8, z), WINDOW_LIT * 0.8)
	_box(kit, Vector3(0.08, 2.1, 1.2), Vector3(b.x + bs.x * 0.5 + 0.05, 1.05, b.z + bs.z * 0.5 - 1.5), ARMY_DARK)
	# Armurerie : bloc de béton bas, porte blindée, lampe rouge.
	var a := BASE_ARMORY
	var asz := BASE_ARMORY_SIZE
	_solid(parts, Vector3(asz.x, asz.y - g, asz.z), a + Vector3(0, (asz.y + g) * 0.5, 0), CONCRETE.darkened(0.1))
	_box(kit, Vector3(asz.x + 0.4, 0.4, asz.z + 0.4), a + Vector3(0, asz.y + 0.2, 0), CONCRETE.darkened(0.25))
	_box(kit, Vector3(2.4, 2.5, 0.12), a + Vector3(0, 1.25, -asz.z * 0.5 - 0.06), STEEL.darkened(0.3))
	for k in 5:
		_box(kit, Vector3(2.6 - k * 0.0, 0.12, 0.14), a + Vector3(0, 0.3 + k * 0.5, -asz.z * 0.5 - 0.1), YELLOW if k % 2 == 0 else DARK)
	_box(lights, Vector3(0.3, 0.3, 0.2), a + Vector3(0, 2.75, -asz.z * 0.5 - 0.12), Color(1.0, 0.15, 0.1))
	# Hangar 2 : tôle verte, grande porte entrouverte sur la rampe du bunker.
	var hr := BASE_HANGAR
	var hc := Vector3(hr.get_center().x, 0.0, hr.get_center().y)
	var hh := BASE_HANGAR_HEIGHT
	_solid(parts, Vector3(hr.size.x, hh - g, hr.size.y), hc + Vector3(0, (hh + g) * 0.5, 0), ARMY_GREEN)
	_prism_roof(kit, hc + Vector3(0, hh, 0), hr.size.x + 0.6, hr.size.y + 0.6, 2.4, ARMY_DARK)
	var front := hr.position.y
	_box(kit, Vector3(9.0, 4.4, 0.1), Vector3(hc.x, 2.2, front - 0.02), DARK)
	for side: float in [-1.0, 1.0]:
		_box(kit, Vector3(3.4, 4.5, 0.16), Vector3(hc.x + side * 3.9, 2.25, front - 0.14), ARMY_DARK)
	_box(kit, Vector3(10.0, 0.3, 0.3), Vector3(hc.x, 4.65, front - 0.2), IRON)
	_box(lights, Vector3(1.2, 0.2, 0.3), Vector3(hc.x, 5.0, front - 0.3), WINDOW_LIT)
	for k in 4:
		_box(kit, Vector3(1.0, 0.03, 0.5), Vector3(hc.x - 3.0 + k * 2.0, 0.03, front - 1.0), YELLOW)
	# Cabine du monte-charge : la porte du bunker, bande jaune et noire.
	var lift := Vector3(0.0, 0.0, BASE_LIFT_Z + 2.5)
	_solid(parts, Vector3(6.0, 3.4 - g, 5.0), lift + Vector3(0, (3.4 + g) * 0.5, 0), CONCRETE)
	_box(kit, Vector3(6.4, 0.35, 5.4), lift + Vector3(0, 3.55, 0), CONCRETE.darkened(0.2))
	for side: float in [-1.0, 1.0]:
		_box(kit, Vector3(1.05, 2.4, 0.1), Vector3(side * 0.55, 1.2, BASE_LIFT_Z - 0.04), STEEL)
		for k in 8:
			_box(kit, Vector3(0.28, 0.28, 0.12), Vector3(side * 1.35, 0.15 + k * 0.32, BASE_LIFT_Z - 0.05), YELLOW if k % 2 == 0 else DARK)
	_box(kit, Vector3(2.9, 0.28, 0.12), Vector3(0, 2.6, BASE_LIFT_Z - 0.05), YELLOW)
	_box(lights, Vector3(0.25, 0.25, 0.12), Vector3(1.6, 1.3, BASE_LIFT_Z - 0.07), Color(0.2, 1.0, 0.3))
	kit.add_cylinder(0.35, 0.35, 1.6, 8, Transform3D(Basis.IDENTITY, lift + Vector3(2.0, 4.5, 1.2)), STEEL)
	kit.add_cylinder(0.6, 0.35, 0.3, 8, Transform3D(Basis.IDENTITY, lift + Vector3(2.0, 5.4, 1.2)), STEEL)
	# Radar : parabole sur son mât derrière la cabine.
	var mast := Vector3(-8.0, 0.0, 19.0)
	_solid(parts, Vector3(0.5, 7.0 - g, 0.5), mast + Vector3(0, (7.0 + g) * 0.5, 0), STEEL)
	kit.add_cylinder(2.2, 0.4, 0.8, 12, Transform3D(Basis(Vector3.RIGHT, -1.1), mast + Vector3(0, 7.6, -0.4)), Color(0.85, 0.86, 0.84))
	_box(lights, Vector3(0.2, 0.2, 0.2), mast + Vector3(0, 8.9, 0), Color(1.0, 0.1, 0.1))
	# Place d'armes : mât et drapeau.
	var flag := Vector3(0.0, 0.0, -9.0)
	_solid(parts, Vector3(0.18, 9.0 - g, 0.18), flag + Vector3(0, (9.0 + g) * 0.5, 0), WHITE)
	_box(kit, Vector3(2.6, 1.6, 0.04), flag + Vector3(1.4, 8.0, 0), Color(0.15, 0.4, 0.2))
	_box(kit, Vector3(0.9, 1.6, 0.05), flag + Vector3(0.55, 8.0, 0), Color(0.85, 0.75, 0.1))
	for side: float in [-1.0, 1.0]:
		_sandbags(parts, flag + Vector3(side * 2.0, 0.0, 0.0), 1.2)
	# Camions bâchés garés devant le casernement, fûts de carburant.
	for k in 2:
		_army_truck(parts, Vector3(-9.0, 0.0, -14.0 + k * 5.0))
	for k in 6:
		var drum := Vector3(26.0 + (k % 3) * 0.9, 0.0, 2.0 + (k / 3) * 0.9)
		kit.add_cylinder(0.4, 0.4, 1.2, 8, Transform3D(Basis.IDENTITY, drum + Vector3(0, 0.6, 0)), Color(0.25, 0.32, 0.2) if k % 2 == 0 else FIRE_RED.darkened(0.3))
	_shape(parts, Vector3(2.8, 1.2, 1.8), Vector3(26.9, 0.6, 2.45))
	# Projecteurs sur poteaux.
	for at: Vector3 in [Vector3(-8.0, 0, -20.0), Vector3(8.0, 0, -20.0), Vector3(-10.0, 0, 12.0), Vector3(28.0, 0, 26.0 - 6.0)]:
		_solid(parts, Vector3(0.22, 7.0 - g, 0.22), at + Vector3(0, (7.0 + g) * 0.5, 0), IRON)
		_box(kit, Vector3(1.4, 0.4, 0.4), at + Vector3(0, 7.0, 0), IRON)
		_box(lights, Vector3(1.2, 0.3, 0.1), at + Vector3(0, 6.95, -0.22), WINDOW_LIT)


## Barbelés en rouleau de `a` à `b`, à la hauteur `y`.
static func _barbed(kit: MeshKit, a: Vector3, b: Vector3, y: float) -> void:
	var along := b - a
	var length := along.length()
	if length < 0.5:
		return
	var dir := along / length
	var basis := Basis(Vector3.UP, dir, Vector3.UP.cross(dir))
	kit.add_cylinder(0.28, 0.28, length, 6, Transform3D(basis, (a + b) * 0.5 + Vector3(0, y, 0)), Color(0.3, 0.3, 0.32))


## Muret de sacs de sable le long de x, centré en `at`.
static func _sandbags(parts: Dictionary, at: Vector3, length: float) -> void:
	var kit: MeshKit = parts["main"]
	var n := maxi(int(length / 0.7), 1)
	for row in 3:
		var shift := 0.35 if row % 2 == 1 else 0.0
		for i in n:
			var x := at.x - length * 0.5 + 0.35 + i * (length / n) + shift
			if x > at.x + length * 0.5:
				continue
			kit.add_box(Vector3(0.66, 0.26, 0.5), Transform3D(Basis.IDENTITY, Vector3(x, 0.13 + row * 0.26, at.z)),
					SANDBAG.darkened(0.06 * ((i + row) % 3)))
	_shape(parts, Vector3(length, 0.8, 0.5), at + Vector3(0, 0.4, 0))


## Mirador : quatre pieds, plateforme, garde-corps, toit, projecteur.
static func _tower(parts: Dictionary, at: Vector3) -> void:
	var kit: MeshKit = parts["main"]
	var g: float = parts["ground"]
	var top := BASE_TOWER_FLOOR
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var foot := at + Vector3(sx * 1.5, g, sz * 1.5)
			var head := at + Vector3(sx * 1.1, top, sz * 1.1)
			_bar(kit, foot, head, 0.22, WOOD)
			_shape(parts, Vector3(0.3, top - g, 0.3), (foot + head) * 0.5)
		_bar(kit, at + Vector3(sx * 1.4, 1.5, -1.4), at + Vector3(sx * 1.2, 4.5, 1.2), 0.1, WOOD.darkened(0.2))
	var floor_at := at + Vector3(0, top, 0)
	_solid(parts, Vector3(3.2, 0.2, 3.2), floor_at + Vector3(0, 0.1, 0), WOOD.darkened(0.1))
	for n: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		var size := Vector3(3.2, 1.0, 0.1) if n.z != 0.0 else Vector3(0.1, 1.0, 3.2)
		_box(kit, size, floor_at + Vector3(0, 0.7, 0) + n * 1.55, ARMY_DARK)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(kit, Vector3(0.12, 2.2, 0.12), floor_at + Vector3(sx * 1.5, 1.3, sz * 1.5), WOOD)
	_prism_roof(kit, floor_at + Vector3(0, 2.4, 0), 3.8, 3.8, 0.8, ARMY_GREEN)
	_box(kit, Vector3(0.5, 0.4, 0.6), floor_at + Vector3(0, 1.35, -1.6), IRON)
	_box(parts["lights"], Vector3(0.4, 0.3, 0.06), floor_at + Vector3(0, 1.35, -1.92), WINDOW_LIT * 1.2)


## Toit à deux pans (faîtage le long de z) posé à `at` (milieu, bas du toit).
static func _prism_roof(kit: MeshKit, at: Vector3, width: float, depth: float, rise: float, color: Color) -> void:
	var x0 := at.x - width * 0.5
	var x1 := at.x + width * 0.5
	var z0 := at.z - depth * 0.5
	var z1 := at.z + depth * 0.5
	var y := at.y
	var ridge := Vector3(at.x, y + rise, 0.0)
	var p: Array[Vector3] = [
		Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(ridge.x - 0.01, ridge.y, z0), Vector3(ridge.x + 0.01, ridge.y, z0),
		Vector3(x0, y, z1), Vector3(x1, y, z1), Vector3(ridge.x - 0.01, ridge.y, z1), Vector3(ridge.x + 0.01, ridge.y, z1),
	]
	kit.add_hexahedron(p, color)


## Camion militaire bâché, garé le nez vers -Z.
static func _army_truck(parts: Dictionary, at: Vector3) -> void:
	var kit: MeshKit = parts["main"]
	_box(kit, Vector3(2.3, 1.7, 1.9), at + Vector3(0, 1.45, -2.4), ARMY_GREEN)
	(parts["glass"] as MeshKit).add_box(Vector3(2.0, 0.7, 0.05), Transform3D(Basis.IDENTITY, at + Vector3(0, 1.85, -3.37)), GLASS)
	_box(kit, Vector3(2.4, 0.3, 5.4), at + Vector3(0, 0.75, 0.1), ARMY_DARK)
	_box(kit, Vector3(2.4, 1.9, 3.6), at + Vector3(0, 1.95, 1.0), ARMY_GREEN.lightened(0.08))
	for z: float in [-2.4, 0.2, 1.8]:
		for side: float in [-1.0, 1.0]:
			kit.add_cylinder(0.5, 0.5, 0.4, 10, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), at + Vector3(side * 1.05, 0.5, z)), TIRE)
	_shape(parts, Vector3(2.4, 2.6, 6.0), at + Vector3(0, 1.4, -0.2))


# --- Pièces communes ----------------------------------------------------------------

## Bâtiment plein sur son soubassement (avec acrotère si `parapet`).
static func _block(parts: Dictionary, width: float, height: float, depth: float, cz: float, color: Color, parapet := true) -> void:
	var kit: MeshKit = parts["main"]
	var g: float = parts["ground"]
	_box(kit, Vector3(width + 0.2, -g, depth + 0.2), Vector3(0, g * 0.5, cz), CONCRETE)
	_box(kit, Vector3(width, height, depth), Vector3(0, height * 0.5, cz), color)
	if parapet:
		_box(kit, Vector3(width + 0.3, 0.3, depth + 0.3), Vector3(0, height + 0.15, cz), Color(0.5, 0.5, 0.52))
	_shape(parts, Vector3(width, height - g, depth), Vector3(0, (height + g) * 0.5, cz))


## Soubassement seul (bâtiments venus de Blender).
static func _foundation(parts: Dictionary, width: float, z0: float, z1: float) -> void:
	var g: float = parts["ground"]
	_box(parts["main"], Vector3(width, -g + 0.02, z1 - z0), Vector3(0, (g + 0.02) * 0.5 - 0.01, (z0 + z1) * 0.5), CONCRETE)


## Bandeau de couleur à la hauteur `y` sur la façade et les côtés.
static func _band(kit: MeshKit, width: float, depth: float, cz: float, y: float, h: float, color: Color) -> void:
	var fz := cz - depth * 0.5
	_box(kit, Vector3(width + 0.1, h, 0.08), Vector3(0, y, fz - 0.03), color)
	for side: float in [-1.0, 1.0]:
		_box(kit, Vector3(0.08, h, depth + 0.1), Vector3(side * (width * 0.5 + 0.03), y, fz + depth * 0.5), color)


## Rangée de fenêtres sur la façade (z = `fz`), de `x0` à `x1`, une sur
## `lit_every` éclairée la nuit, en sautant la porte (|x| < `door`).
static func _window_row(parts: Dictionary, x0: float, x1: float, y: float, h: float, fz: float, spacing: float,
		width: float, lit_every: int, door := 0.0) -> void:
	var n := floori((x1 - x0) / spacing) + 1
	var start := (x0 + x1) * 0.5 - (n - 1) * spacing * 0.5
	for i in n:
		var x := start + i * spacing
		if absf(x) < door:
			continue
		var at := Transform3D(Basis.IDENTITY, Vector3(x, y + h * 0.5, fz - 0.03))
		_box(parts["main"], Vector3(width + 0.24, h + 0.24, 0.05), Vector3(x, y + h * 0.5, fz - 0.015), WHITE)
		if (i * 5 + int(y)) % lit_every == 0:
			(parts["lights"] as MeshKit).add_box(Vector3(width, h, 0.05), at, WINDOW_LIT)
		else:
			(parts["glass"] as MeshKit).add_box(Vector3(width, h, 0.05), at, GLASS)


## Marches de l'entrée, du plancher jusqu'au terrain (rampe invisible).
static func _steps(parts: Dictionary, width: float, fz: float) -> void:
	var drop := -float(parts["ground"]) - 0.25 + 0.08
	var count := clampi(ceili(drop / 0.17), 1, 6)
	var bottom := -drop - 0.4
	for i in count:
		var top := -drop * float(i) / count
		var along := 0.36 * (i + 1)
		_box(parts["main"], Vector3(width, top - bottom, along), Vector3(0, (top + bottom) * 0.5, fz - along * 0.5), CONCRETE)
	var depth := 0.36 * count
	var ramp := Vector3(width, 0.1, sqrt(drop * drop + depth * depth))
	_shape(parts, ramp, Vector3(0, -drop * 0.5 - 0.05, fz - depth * 0.5), Basis(Vector3.RIGHT, -atan2(drop, depth)))


## Dalle en pente douce devant des portes de garage : du plancher (y = 0)
## en `z1` jusqu'au terrain le plus bas en `z0`.
static func _apron(parts: Dictionary, x0: float, x1: float, z0: float, z1: float) -> void:
	var g: float = parts["ground"]
	var low := g + 0.25
	var p: Array[Vector3] = []
	for i in 8:
		var x := x1 if (i & 1) else x0
		var z := z1 if (i & 4) else z0
		var top := 0.02 if (i & 4) else low + 0.02
		p.append(Vector3(x, top if (i & 2) else g - 0.1, z))
	(parts["main"] as MeshKit).add_hexahedron(p, Color(0.5, 0.5, 0.49))
	var length := z1 - z0
	var drop := -low
	if drop > 0.05:
		var slab := Vector3(x1 - x0, 0.2, sqrt(length * length + drop * drop))
		_shape(parts, slab, Vector3((x0 + x1) * 0.5, -drop * 0.5 - 0.08, (z0 + z1) * 0.5), Basis(Vector3.RIGHT, -atan2(drop, length)))


## Rampe montant vers +Z de `z0` (sol) à `z1` (hauteur `top`).
static func _ramp(parts: Dictionary, x0: float, x1: float, z0: float, z1: float, top: float) -> void:
	var g: float = parts["ground"]
	var p: Array[Vector3] = []
	for i in 8:
		var x := x1 if (i & 1) else x0
		var z := z1 if (i & 4) else z0
		var y := (top if (i & 4) else g + 0.25) if (i & 2) else g
		p.append(Vector3(x, y, z))
	(parts["main"] as MeshKit).add_hexahedron(p, CONCRETE.lightened(0.05))
	var length := z1 - z0
	var rise := top - g - 0.25
	var slab := Vector3(x1 - x0, 0.2, sqrt(length * length + rise * rise))
	_shape(parts, slab, Vector3((x0 + x1) * 0.5, (top + g + 0.25) * 0.5 - 0.1, (z0 + z1) * 0.5), Basis(Vector3.RIGHT, -atan2(rise, length)))


## Toit à deux pans peu pentu, faîtage le long de z (pignon côté rue).
static func _gable_roof(kit: MeshKit, width: float, depth: float, cz: float, eaves: float, rise: float, wall: Color, roof: Color) -> void:
	var hz := depth * 0.5 + 0.3
	var hw := width * 0.5
	for z: float in [cz - depth * 0.5, cz + depth * 0.5]:
		var front := z < cz
		var a := Vector3(-hw, eaves, z)
		var b := Vector3(0.0, eaves + rise, z)
		var c := Vector3(hw, eaves, z)
		if front:
			kit.add_triangle(c, b, a, wall)
		else:
			kit.add_triangle(a, b, c, wall)
	for side: float in [-1.0, 1.0]:
		var p: Array[Vector3] = []
		for i in 8:
			var outer := (i & 1) != 0
			var x := side * (hw + 0.4) if outer else 0.0
			var y := (eaves - 0.4 * rise / hw if outer else eaves + rise) + (0.15 if (i & 2) else 0.0)
			var z := cz + (hz if (i & 4) else -hz)
			p.append(Vector3(x, y, z))
		if side < 0:
			p = [p[1], p[0], p[3], p[2], p[5], p[4], p[7], p[6]]
		kit.add_hexahedron(p, roof)


## Clôture grillagée de `a` à `b` (au sol) : poteaux, tube du haut, grillage.
static func _fence(parts: Dictionary, a: Vector3, b: Vector3, height: float) -> void:
	var kit: MeshKit = parts["main"]
	var g: float = parts["ground"]
	var along := b - a
	var length := along.length()
	if length < 0.5:
		return
	var dir := along / length
	var basis := Basis(dir, Vector3.UP, dir.cross(Vector3.UP))
	var posts := maxi(ceili(length / 3.0), 1)
	for i in posts + 1:
		var at := a + along * (float(i) / posts)
		_box(kit, Vector3(0.07, height - g, 0.07), at + Vector3(0, (height + g) * 0.5, 0), STEEL)
	var mid := (a + b) * 0.5
	kit.add_box(Vector3(length, 0.05, 0.05), Transform3D(basis, mid + Vector3(0, height, 0)), STEEL)
	(parts["fence"] as MeshKit).add_box(Vector3(length, height - g, 0.02), Transform3D(basis, mid + Vector3(0, (height + g) * 0.5, 0)), Color.WHITE)
	_shape(parts, Vector3(length, height - g, 0.1), mid + Vector3(0, (height + g) * 0.5, 0), basis)


## Palissade en tôle de `a` à `b` : panneaux de couleurs mêlées.
static func _sheet_fence(parts: Dictionary, a: Vector3, b: Vector3, height: float, colors: Array[Color], rng: RandomNumberGenerator) -> void:
	var kit: MeshKit = parts["main"]
	var g: float = parts["ground"]
	var along := b - a
	var length := along.length()
	var dir := along / length
	var basis := Basis(dir, Vector3.UP, dir.cross(Vector3.UP))
	var n := maxi(ceili(length / 2.4), 1)
	for i in n:
		var h := height + rng.randf_range(-0.2, 0.15)
		var at := a + along * ((i + 0.5) / n)
		kit.add_box(Vector3(length / n + 0.05, h - g, 0.08), Transform3D(basis, at + Vector3(0, (h + g) * 0.5, 0)), colors[rng.randi() % colors.size()])
	var mid := (a + b) * 0.5
	_shape(parts, Vector3(length, height - g, 0.3), mid + Vector3(0, (height + g) * 0.5, 0), basis)


## Barre de section carrée `width` de `from` à `to`.
static func _bar(kit: MeshKit, from: Vector3, to: Vector3, width: float, color: Color) -> void:
	var along := to - from
	var dir := along.normalized()
	var side := dir.cross(Vector3.UP)
	if side.length_squared() < 1e-4:
		side = Vector3.RIGHT
	side = side.normalized()
	var up := side.cross(dir).normalized()
	kit.add_box(Vector3.ONE, Transform3D(Basis(dir * along.length(), up * width, side * width), (from + to) * 0.5), color)


static func _box(kit: MeshKit, size: Vector3, center: Vector3, color: Color) -> void:
	kit.add_box(size, Transform3D(Basis.IDENTITY, center), color)


## Boîte visible et collision.
static func _solid(parts: Dictionary, size: Vector3, center: Vector3, color: Color) -> void:
	_box(parts["main"], size, center, color)
	_shape(parts, size, center)


static func _shape(parts: Dictionary, size: Vector3, center: Vector3, basis := Basis.IDENTITY) -> void:
	var box := BoxShape3D.new()
	box.size = size
	(parts["shapes"] as Array).append([box, Transform3D(basis, center)])
