class_name Garage
extends Node3D
## Garage de la planque (Bitume 5/6) : les places de stationnement devant la
## laverie de Chucho sont à elle. On s'arrête en voiture sur l'anneau orange
## (la place la plus proche de la porte), le bouton Action range la voiture :
## elle va sur une place libre et n'en bouge plus. Deux places, quatre pour
## AGRANDIR_PRICE. Fiches dans `GameState.flags["garage"]` (modèle, couleur,
## pièces, état, jour) : une voiture rangée ne disparaît jamais. Elle la
## reprend en roulant avec (à plus de TAKEN_FROM m de sa place : la fiche
## s'efface). Une voiture abîmée revient réparée le lendemain, contre la
## moitié du prix de Fredo (le cousin de Chucho est carrossier).

const HINT_STORE := "Ranger au garage (%d/%d)"
const HINT_FULL := "Garage plein : agrandir (%d $)"
const FLAG := "garage"
const PLACES_FLAG := "garage_places"
const PLACES := 2
const MAX_PLACES := 4
const AGRANDIR_PRICE := 5000
const BAY_RADIUS := 3.0
const MAX_SPEED_KMH := 8.0
## Places cherchées autour de la porte (m), assez longues pour une berline.
const SEARCH_RADIUS := 45.0
const MIN_LENGTH := 5.0
## Places du garage : tous les tant de mètres le long de la voie, jusqu'à
## SLOT_TRIES pas de chaque côté, à SLOT_TOLERANCE m près de la distance au
## bord de la chaussée de l'anneau.
const SLOT_STEP := 7.0
const SLOT_TRIES := 4
const SLOT_TOLERANCE := 0.35
## Les voitures rangées apparaissent quand elle est à moins de tant (m) et
## s'effacent au-delà de DESPAWN_RADIUS (leur fiche reste).
const SPAWN_RADIUS := 110.0
const DESPAWN_RADIUS := 150.0
## Reprise : à plus de tant de sa place, la voiture n'est plus rangée.
const TAKEN_FROM := 6.0
const TICK := 0.4
## Le carrossier prend la moitié du prix de Fredo.
const REPAIR_SHARE := 0.5
const BAY_COLOR := Color(1.0, 0.55, 0.15)
## Retours (2/5) : astuce quand elle passe à moins de TIP_RADIUS de l'anneau,
## places peintes au sol (largeur, longueur).
const TIP_RADIUS := 18.0
const SLOT_SIZE := Vector2(2.4, 5.6)
const LINE := 0.14
const LOCKED_COLOR := Color(0.55, 0.5, 0.45)
const REFUSE_POLICE := "Une voiture de police devant la laverie ? Chucho va faire une attaque."
const REFUSE_CRAFT := "Le garage, c'est pour les voitures. Ton bateau, tu le gares à la marina."
const REFUSE_MISSION := "Celle-là, on t'attend avec. Range-la après."
const REFUSE_WRECK := "Une épave ? Fais-la remorquer chez Fredo d'abord."

static var current: Garage

var map: IslandMap
var parked: ParkedCars
## Place de l'anneau (où l'on range) : transformation monde.
var bay := Transform3D.IDENTITY
## Places des voitures rangées (MAX_PLACES au plus, les plus proches d'abord).
var slots: Array[Transform3D] = []
## Index des places de `map.parking` réservées (sous l'anneau et les places).
var spot_indices: Array[int] = []

## Voitures rangées présentes : place → Vehicle.
var _cars := {}
## Voitures reprises (plus rangées), effacées quand elle est loin.
var _released: Array[Vehicle] = []
var _timer := 0.0
## Panneau au-dessus de l'anneau (« GARAGE 1/2 ») et numéros des places.
var _sign: Label3D
var _slot_labels: Array[Label3D] = []


## L'anneau : la place de stationnement la plus proche de la porte de la
## planque (`door`) ; les places du garage : le long du même trottoir, de part
## et d'autre. Les places de la ville qui tombent dessus sont réservées.
func setup(door: Vector3, island_map: IslandMap, parked_cars: ParkedCars) -> void:
	map = island_map
	parked = parked_cars
	var found := nearest_spots(map, door, SEARCH_RADIUS, MIN_LENGTH)
	if found.is_empty():
		return
	var spot := map.parking[found[0]]
	bay = Transform3D(Basis(Vector3.UP, spot.yaw), spot.position)
	slots = curb_slots(map, bay, MAX_PLACES)
	var taken: Array[Vector3] = [bay.origin]
	for s in slots:
		taken.append(s.origin)
	for i in map.parking.size():
		for at in taken:
			if map.parking[i].position.distance_to(at) < SLOT_STEP * 0.8:
				spot_indices.append(i)
				if parked:
					parked.reserve(i)
				break


## Jusqu'à `count` places le long de la voie de l'anneau `from` (tous les
## SLOT_STEP m, les plus proches d'abord) : même distance au bord de la
## chaussée que l'anneau (pas dans un carrefour ni sur une autre rue).
static func curb_slots(island_map: IslandMap, from: Transform3D, count: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var along := -from.basis.z
	var edge := island_map.road_clearance_at(from.origin.x, from.origin.z)
	for k in range(1, SLOT_TRIES + 1):
		for side: float in [1.0, -1.0]:
			if out.size() >= count:
				return out
			var at := from.origin + along * SLOT_STEP * k * side
			var here := island_map.road_clearance_at(at.x, at.z)
			if is_finite(edge.x):
				if not is_finite(here.x) or absf(here.x - edge.x) > SLOT_TOLERANCE:
					continue
				at.y = here.y if not is_nan(here.y) else at.y
			out.append(Transform3D(from.basis, at))
	return out


## Places de `map.parking` à moins de `radius` de `at`, assez longues, de la
## plus proche à la plus lointaine.
static func nearest_spots(island_map: IslandMap, at: Vector3, radius: float, min_length: float) -> Array[int]:
	var found: Array[int] = []
	for i in island_map.parking.size():
		var spot := island_map.parking[i]
		if spot.model == &"" and spot.length >= min_length and spot.position.distance_to(at) <= radius:
			found.append(i)
	found.sort_custom(func(a: int, b: int) -> bool:
		return island_map.parking[a].position.distance_squared_to(at) < island_map.parking[b].position.distance_squared_to(at))
	return found


func _ready() -> void:
	current = self
	if slots.is_empty():
		return
	var ring := MeshInstance3D.new()
	ring.mesh = _bay_ring()
	ring.transform = Transform3D(Basis.IDENTITY.scaled(Vector3(BAY_RADIUS * 0.8, 1.0, BAY_RADIUS * 0.8)), bay.origin)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.visibility_range_end = 120.0
	add_child(ring)
	_sign = Label3D.new()
	_sign.font_size = 96
	_sign.pixel_size = 0.006
	_sign.modulate = BAY_COLOR.lightened(0.3)
	_sign.outline_size = 14
	_sign.outline_modulate = Color(0.05, 0.05, 0.1)
	_sign.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_sign.shaded = false
	_sign.position = bay.origin + Vector3.UP * 2.4
	_sign.visibility_range_end = 120.0
	add_child(_sign)
	# Les places, peintes au sol, numérotées (Retours 2/5).
	var lines := MeshInstance3D.new()
	lines.mesh = _slot_lines(slots)
	lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lines.visibility_range_end = 120.0
	add_child(lines)
	for i in slots.size():
		var number := Label3D.new()
		number.font_size = 64
		number.pixel_size = 0.008
		number.outline_size = 10
		number.outline_modulate = Color(0.05, 0.05, 0.1)
		number.shaded = false
		number.visibility_range_end = 60.0
		# À plat sur la place, lisible depuis le trottoir.
		number.transform = Transform3D(slots[i].basis * Basis(Vector3.RIGHT, -PI * 0.5), slots[i].origin + Vector3.UP * 0.08)
		add_child(number)
		_slot_labels.append(number)
	refresh_signs()


## Contours des places (en orange ; MAX_PLACES au plus, même matériau
## lumineux que l'anneau).
static func _slot_lines(places: Array[Transform3D]) -> ArrayMesh:
	var kit := MeshKit.new()
	for xf in places:
		var hw := SLOT_SIZE.x * 0.5
		var hl := SLOT_SIZE.y * 0.5
		for side: float in [-1.0, 1.0]:
			kit.add_box(Vector3(LINE, 0.02, SLOT_SIZE.y), Transform3D(xf.basis, xf * Vector3(side * hw, 0.07, 0.0)), BAY_COLOR)
			kit.add_box(Vector3(SLOT_SIZE.x, 0.02, LINE), Transform3D(xf.basis, xf * Vector3(0.0, 0.07, side * hl)), BAY_COLOR)
	return kit.commit(CombatFx._glow_material())


## « GARAGE 1/2 » au-dessus de l'anneau ; sur chaque place, son numéro, ou le
## prix pour l'agrandir si elle n'est pas encore à elle.
func refresh_signs() -> void:
	if _sign == null:
		return
	var open := mini(capacity(), slots.size())
	var text := "GARAGE\n%d/%d" % [records().size(), open]
	if _sign.text != text:
		_sign.text = text
	for i in _slot_labels.size():
		var label := _slot_labels[i]
		var locked := i >= open
		var t := ("%d $" % AGRANDIR_PRICE) if locked else str(i + 1)
		if label.text != t:
			label.text = t
			label.modulate = LOCKED_COLOR if locked else BAY_COLOR.lightened(0.2)


func _exit_tree() -> void:
	if current == self:
		current = null


## Anneau au sol (même matériau lumineux que celui de l'atelier : rien à
## compiler).
static func _bay_ring() -> ArrayMesh:
	var kit := MeshKit.new()
	var n := 32
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var o0 := Vector3(cos(a0), 0.06, sin(a0))
		var o1 := Vector3(cos(a1), 0.06, sin(a1))
		kit.add_quad(o0 * Vector3(0.9, 1, 0.9), o1 * Vector3(0.9, 1, 0.9), o1, o0, BAY_COLOR)
	return kit.commit(CombatFx._glow_material())


# --- Fiches ------------------------------------------------------------------------

## Les fiches des voitures rangées (dans les drapeaux : sauvegardées).
static func records() -> Array:
	var list: Variant = GameState.flags.get(FLAG, [])
	if not list is Array:
		list = []
	GameState.flags[FLAG] = list
	return list


static func capacity() -> int:
	return clampi(int(GameState.flags.get(PLACES_FLAG, PLACES)), PLACES, MAX_PLACES)


## Fiche d'une voiture (rangée sur la place `place`).
static func record_of(v: Vehicle, place: int) -> Dictionary:
	var model := v.model_data()
	return {
		"modele": model.resource_path.get_file().get_basename(),
		"couleur": "" if v.paint.r < 0.0 else v.paint.to_html(false),
		"pieces": v.tuning.to_dict() if v.tuning else {},
		"etat": snappedf(clampf(v.health, 0.05, 1.0), 0.01),
		"jour": GameState.day,
		"place": place,
	}


## Les données d'une fiche (null si le modèle n'existe plus).
static func data_of(record: Dictionary) -> VehicleData:
	var path := "res://data/vehicles/%s.tres" % String(record.get("modele", ""))
	if not ResourceLoader.exists(path):
		return null
	return load(path) as VehicleData


## Une voiture faite d'après sa fiche (pas encore dans l'arbre : `finish`
## après `add_child`).
static func build(record: Dictionary) -> Vehicle:
	var data := data_of(record)
	if data == null:
		return null
	var v := Vehicle.create(data)
	var color := String(record.get("couleur", ""))
	if not color.is_empty() and Color.html_is_valid(color):
		v.paint = Color.html(color)
	return v


## Pièces et état de la fiche, une fois la voiture dans l'arbre.
static func finish(v: Vehicle, record: Dictionary) -> void:
	var parts: Variant = record.get("pieces", {})
	if parts is Dictionary and not (parts as Dictionary).is_empty():
		v.retune(VehicleTuning.from_dict(parts))
	var state := clampf(float(record.get("etat", 1.0)), 0.05, 1.0)
	if state < 1.0:
		v.damage((1.0 - state) / maxf(1.0 - v.data.armor, 0.05))
	v.input_handbrake = true


## Pourquoi on ne peut pas la ranger (vide : on peut ; plein n'est pas un refus).
static func refusal(v: Vehicle) -> String:
	if v.data.is_police():
		return REFUSE_POLICE
	if v.data.is_boat() or v.data.is_aircraft() or v.data.is_service():
		return REFUSE_CRAFT
	if v.has_meta(&"mission"):
		return REFUSE_MISSION
	if v.is_wrecked():
		return REFUSE_WRECK
	return ""


## Première place libre (-1 : plein).
func free_place() -> int:
	var taken := {}
	for r: Dictionary in records():
		taken[int(r.get("place", -1))] = true
	for i in mini(capacity(), slots.size()):
		if not taken.has(i):
			return i
	return -1


## La voiture est arrêtée sur l'anneau.
func in_bay(v: Vehicle) -> bool:
	if v == null or slots.is_empty():
		return false
	var at := v.global_position
	return Vector2(at.x - bay.origin.x, at.z - bay.origin.z).length() < BAY_RADIUS \
			and absf(at.y - bay.origin.y) < 3.0 and v.get_speed_kmh() < MAX_SPEED_KMH


## Texte de l'invite sur l'anneau.
func hint_for(_v: Vehicle) -> String:
	if free_place() < 0 and capacity() < mini(MAX_PLACES, slots.size()):
		return HINT_FULL % AGRANDIR_PRICE
	return HINT_STORE % [records().size(), mini(capacity(), slots.size())]


## Bouton Action sur l'anneau : agrandit s'il faut (et si elle peut payer),
## puis range la voiture. Renvoie [rangée, message].
func store(v: Vehicle, player: Player = null) -> Array:
	var refused := refusal(v)
	if not refused.is_empty():
		return [false, refused]
	if free_place() < 0 and capacity() < mini(MAX_PLACES, slots.size()):
		if not GameState.spend(AGRANDIR_PRICE):
			return [false, "Agrandir le garage coûte %d $. Chucho ne fait pas crédit." % AGRANDIR_PRICE]
		GameState.flags[PLACES_FLAG] = MAX_PLACES
	var place := free_place()
	if place < 0:
		return [false, "Le garage est plein. Ressors une voiture d'abord."]
	records().append(record_of(v, place))
	if player and player.vehicle == v:
		player.exit_vehicle()
	v.queue_free()
	_spawn(records().back())
	_save()
	return [true, "%s rangée au garage." % v.data.display_name]


func _save() -> void:
	var world := IslandWorld.current
	if is_instance_valid(world) and world.day_night:
		SaveGame.save(world.day_night.hour)


# --- Voitures présentes --------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = TICK
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player:
		refresh(player.global_position)
		if not slots.is_empty() and player.global_position.distance_to(bay.origin) < TIP_RADIUS:
			EventBus.tip_requested.emit(&"garage")
	refresh_signs()


## Fait apparaître ou efface les voitures rangées selon la distance au point
## `center` (elle), efface les fiches des voitures reprises.
func refresh(center: Vector3) -> void:
	if slots.is_empty():
		return
	for place: int in _cars.keys():
		var v := _cars[place] as Vehicle
		if not is_instance_valid(v):
			_cars.erase(place)
			continue
		var slot := slots[place]
		if v.driver != null and v.global_position.distance_to(slot.origin) > TAKEN_FROM:
			_take_out(place, v)
		elif v.driver == null and center.distance_to(slot.origin) > DESPAWN_RADIUS:
			v.queue_free()
			_cars.erase(place)
	for v in _released.duplicate():
		if not is_instance_valid(v):
			_released.erase(v)
		elif v.driver == null and v.global_position.distance_to(center) > DESPAWN_RADIUS:
			_released.erase(v)
			v.queue_free()
	if bay.origin.distance_to(center) > SPAWN_RADIUS:
		return
	for r: Dictionary in records():
		var place := int(r.get("place", -1))
		if place >= 0 and place < slots.size() and not _cars.has(place):
			_spawn(r)


## La voiture rangée sur `place`, ou null.
func car_at(place: int) -> Vehicle:
	var v: Variant = _cars.get(place)
	return v as Vehicle if v != null and is_instance_valid(v) else null


func _spawn(record: Dictionary) -> void:
	var place := int(record.get("place", -1))
	if place < 0 or place >= slots.size():
		return
	var v := build(record)
	if v == null:
		records().erase(record)
		return
	v.transform = Transform3D(slots[place].basis, slots[place].origin + Vector3.UP * 0.35)
	v.set_meta(&"garage_place", place)
	add_child(v)
	finish(v, record)
	_cars[place] = v
	_repair_overnight(v, record)


## Le carrossier : une voiture abîmée, rangée avant aujourd'hui, est réparée
## (la moitié du prix de Fredo), si elle a de quoi payer.
func _repair_overnight(v: Vehicle, record: Dictionary) -> void:
	if float(record.get("etat", 1.0)) >= 1.0 or int(record.get("jour", GameState.day)) >= GameState.day:
		return
	var price := overnight_price(v)
	if not GameState.spend(price):
		return
	v.repair()
	record["etat"] = 1.0
	record["jour"] = GameState.day
	EventBus.toast_requested.emit("Le cousin de Chucho a réparé ta %s : -%d $." % [v.data.display_name, price])


static func overnight_price(v: Vehicle) -> int:
	return maxi(roundi(Workshop.repair_price(v) * REPAIR_SHARE), 10)


func _take_out(place: int, v: Vehicle) -> void:
	_cars.erase(place)
	v.remove_meta(&"garage_place")
	_released.append(v)
	var list := records()
	for r: Dictionary in list.duplicate():
		if int(r.get("place", -1)) == place:
			list.erase(r)
