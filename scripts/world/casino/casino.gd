class_name Casino
extends Node3D
## Acte 4 (1/6) : ce qui vit au casino-hôtel *Le Flamant Rose* (bâtiment :
## CasinoModel) : la table de roulette (bouton « Jouer à la roulette » →
## RoulettePanel), la table où dîne Enzo (`table_xf`, pour StepDinner) et sa
## décapotable rose garée dans la cour (volable : il en a une autre quand
## elle est loin).

const HINT := "Jouer à la roulette"
const RANGE := 2.2
const CAR := "res://data/vehicles/fantasia_rosa.tres"
## La décapotable revient quand elle est à plus de tant (m).
const RESTOCK := 250.0
const CHECK_EVERY := 2.0
const WANTED_LINE := "Le videur : « Le Flamant Rose adore les criminels. Mais pas ceux que la police suit. »"

static var current: Casino

var service: IslandMap.Service
var map: IslandMap
var enzo_car: Vehicle
var _timer := CHECK_EVERY


func setup(m: IslandMap) -> void:
	map = m
	for svc in m.services:
		if svc.kind == LandmarkModel.CASINO:
			service = svc
			break


func _ready() -> void:
	current = self
	_light_hall()
	_park_car()


## Quelques lumières sans ombres : la salle n'a pas de soleil (exprès : on y
## perd l'heure).
func _light_hall() -> void:
	if service == null:
		return
	for lamp in CasinoModel.LAMPS:
		var light := OmniLight3D.new()
		light.position = at(lamp)
		light.light_color = Color(1.0, 0.8, 0.62)
		light.light_energy = 1.6
		light.omni_range = 11.0
		light.shadow_enabled = false
		light.distance_fade_enabled = true
		light.distance_fade_begin = 60.0
		light.distance_fade_length = 20.0
		add_child(light)


func _exit_tree() -> void:
	if current == self:
		current = null


## Un point du bâtiment, dans le monde (INF : pas de casino).
func at(local: Vector3) -> Vector3:
	return service.transform() * local if service else Vector3.INF


## Lieux de mission « casino:table », « casino:roulette », « casino:entree ».
func spot(what: String) -> Vector3:
	match what:
		"table":
			return at(CasinoModel.dinner_spot())
		"roulette":
			return at(CasinoModel.ROULETTE_SPOT)
	return at(Vector3(0.0, 0.0, LandmarkModel.facade_z(LandmarkModel.CASINO) - 1.5))


## La chaise d'Enzo : tourné vers la rue (−Z), donc vers elle.
func table_xf() -> Transform3D:
	return service.transform() * Transform3D(Basis.IDENTITY, CasinoModel.enzo_seat())


func near_roulette(p: Vector3) -> bool:
	if service == null:
		return false
	var s := spot("roulette")
	return Vector2(p.x - s.x, p.z - s.z).length() < RANGE and absf(p.y - s.y) < 2.5


## Action devant la table ; renvoie ce qu'on lui répond (vide : elle joue).
static func play() -> String:
	if GameState.wanted.is_wanted():
		return WANTED_LINE
	if RoulettePanel.current:
		RoulettePanel.current.open()
	return ""


func _physics_process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0 or service == null:
		return
	_timer = CHECK_EVERY
	var world := IslandWorld.current
	if not is_instance_valid(world) or not world.is_ready:
		return
	if car_missing() and world.actor_position().distance_to(service.position) > RESTOCK:
		_park_car()


## Volée, cassée ou déplacée : la place est vide.
func car_missing() -> bool:
	if not is_instance_valid(enzo_car) or enzo_car.is_wrecked():
		return true
	return enzo_car.global_position.distance_to(car_xf().origin) > 6.0


func car_xf() -> Transform3D:
	var spot_info := CasinoModel.car_spot()
	var xf := service.transform() * Transform3D(Basis(Vector3.UP, spot_info[1]), spot_info[0])
	xf.origin.y = map.ground_at(xf.origin.x, xf.origin.z) + 0.5
	return xf


func _park_car() -> void:
	if service == null:
		return
	# L'ancienne, abandonnée loin d'elle : retirée si personne n'est dedans.
	if is_instance_valid(enzo_car) and enzo_car.driver == null:
		var world := IslandWorld.current
		if not is_instance_valid(world) or not world.is_ready \
				or world.actor_position().distance_to(enzo_car.global_position) > RESTOCK * 0.5:
			enzo_car.queue_free()
	enzo_car = Vehicle.create(load(CAR) as VehicleData)
	enzo_car.name = "DecapotableEnzo"
	enzo_car.transform = car_xf()
	add_child(enzo_car)


## Il part avec (le duel) : la place reste vide jusqu'à ce qu'elle s'éloigne.
func take_car() -> void:
	if is_instance_valid(enzo_car) and enzo_car.driver == null and not car_missing():
		enzo_car.queue_free()
		enzo_car = null
