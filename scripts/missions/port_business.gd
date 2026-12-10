class_name PortBusiness
extends Node
## Le port est à elle (fin de l'acte 2, « Le cargo ») : chaque nouveau jour,
## il lui verse sa part (INCOME), et son hors-bord de course l'attend à flot
## au pied du quai (remis en place quand elle est loin et qu'il a coulé,
## dérivé ou qu'elle l'a laissé ailleurs).

## Mission après laquelle le port est à elle.
const OWNER_FLAG := "mission_chucho_4"
const INCOME := 1000
## Dernier jour payé (GameState.flags, sauvegardé).
const PAID_FLAG := "port_jour"
const BOAT := preload("res://data/boats/cigarro_veloz.tres")
## Rose Chispa.
const PAINT := Color(1.0, 0.35, 0.65)
## Où l'attend son hors-bord : de l'eau près de ce lieu.
const BERTH_NEAR := "Port"
## On ne le remet en place que si elle est au moins à tant (m) du quai et du
## bateau.
const RESET_RANGE := 150.0
const CHECK_EVERY := 1.0
const PAY_TOAST := "Le port te verse ta part : %d $."

var world: IslandWorld
var boat: Boat
var _berth := Vector3.INF
var _timer := 0.0


static func owned() -> bool:
	return bool(GameState.flags.get(OWNER_FLAG, false))


func _physics_process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = CHECK_EVERY
	if not owned():
		return
	collect()
	_keep_boat()


## La part du jour, une fois par jour (rien le jour même de la reprise).
func collect() -> int:
	if not GameState.flags.has(PAID_FLAG):
		GameState.flags[PAID_FLAG] = GameState.day
		return 0
	var last := int(GameState.flags[PAID_FLAG])
	if GameState.day <= last:
		return 0
	var amount := INCOME * (GameState.day - last)
	GameState.flags[PAID_FLAG] = GameState.day
	GameState.add_money(amount)
	EventBus.toast_requested.emit(PAY_TOAST % amount)
	return amount


func berth() -> Vector3:
	if _berth == Vector3.INF and world and world.map:
		var l := world.map.landmark(BERTH_NEAR)
		if not l.is_empty():
			_berth = world.water_near(l["position"])
	return _berth


func _keep_boat() -> void:
	var at := berth()
	if at == Vector3.INF or world.player == null:
		return
	var her := world.player.global_position
	if is_instance_valid(boat):
		if world.player.vehicle == boat:
			return
		var lost := boat.is_wrecked() or boat.global_position.y < -3.0
		var away := boat.global_position.distance_to(at) > 20.0
		if not (lost or away) or her.distance_to(boat.global_position) < RESET_RANGE:
			return
		boat.queue_free()
		boat = null
	if her.distance_to(at) < RESET_RANGE:
		return
	boat = VehicleCatalog.instantiate(BOAT) as Boat
	boat.name = "HorsBordDeMarisol"
	boat.paint = PAINT
	boat.transform = Transform3D(Basis(), at)
	add_child(boat)
