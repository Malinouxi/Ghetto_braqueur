class_name ExportList
extends Node3D
## Liste d'export de Don Chatarra (J6) : chaque jour, trois modèles précis à
## livrer au quai du cargo, sur l'emplacement peint « EXPORT » (IslandMap.port).
## On s'y arrête au volant de l'un d'eux : Don Chatarra paie la moitié de sa
## valeur (selon son état) et la voiture part dans les cales. Les trois livrés
## le même jour : prime. Le panneau du quai affiche la liste du jour.
## GameState.flags : "export_jour" (jour des livraisons), "export_faits"
## (modèles livrés ce jour-là), "export_total" (livraisons en tout).

const COUNT := 3
const BONUS := 500
const MAX_SPEED_KMH := 8.0
const DAY_KEY := "export_jour"
const DONE_KEY := "export_faits"
const TOTAL_KEY := "export_total"
const CHECK_EVERY := 0.25
const BOARD_COLOR := Color(0.95, 0.85, 0.3)

static var current: ExportList
static var _pool: Array[String] = []

var map: IslandMap
## Emplacement (x, z) et son altitude.
var zone := Rect2()
var zone_y := 0.0
var board: Label3D
var _check := 0.0
var _board_text := ""
## Voitures (instance_id) déjà refusées, ou déjà signalées en montant dedans.
var _refused := {}
var _hinted := {}


func setup(island_map: IslandMap) -> void:
	map = island_map
	var spot: Dictionary = map.port.get("export", {})
	if spot.is_empty():
		return
	var at: Vector3 = spot["position"]
	var size: Vector2 = spot["size"]
	zone = Rect2(at.x - size.x * 0.5, at.z - size.y * 0.5, size.x, size.y)
	zone_y = at.y
	var b: Dictionary = map.port.get("board", {})
	if not b.is_empty():
		board = Label3D.new()
		board.name = "Panneau"
		board.font_size = 64
		board.pixel_size = 0.0034
		board.modulate = BOARD_COLOR
		board.outline_size = 8
		board.outline_modulate = Color(0.05, 0.05, 0.06)
		board.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		board.shaded = false
		board.double_sided = false
		board.visibility_range_end = 90.0
		var basis := Basis(Vector3.UP, b["yaw"])
		board.transform = Transform3D(basis, (b["position"] as Vector3) + basis * Vector3(0, 3.0, 0.02))
		add_child(board)


func _ready() -> void:
	current = self
	EventBus.vehicle_entered.connect(_on_vehicle_entered)
	refresh_board()


func _exit_tree() -> void:
	if current == self:
		current = null


# --- La liste ------------------------------------------------------------------------

## Modèles qu'on peut demander : tout ce qui se conduit, sauf la police.
static func pool() -> Array[String]:
	if _pool.is_empty():
		for path in VehicleCatalog.PATHS:
			var data := load(path) as VehicleData
			if data and data.drivable and data.body_style != &"police":
				_pool.append(path.get_file().get_basename())
	return _pool


static func model_id(data: VehicleData) -> String:
	return data.resource_path.get_file().get_basename() if data else ""


## Les modèles du jour `day` (toujours les mêmes pour un jour donné).
static func list_for(day: int) -> Array[String]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("export_%d" % day)
	var left := pool().duplicate()
	var out: Array[String] = []
	while out.size() < COUNT and not left.is_empty():
		out.append(left.pop_at(rng.randi() % left.size()))
	return out


static func today() -> Array[String]:
	return list_for(GameState.day)


## Modèles déjà livrés aujourd'hui.
static func delivered() -> Array:
	if int(GameState.flags.get(DAY_KEY, -1)) != GameState.day:
		return []
	var done: Variant = GameState.flags.get(DONE_KEY, [])
	return done if done is Array else []


static func wanted(data: VehicleData) -> bool:
	var id := model_id(data)
	return today().has(id) and not delivered().has(id)


## Ce qu'en donne Don Chatarra : la moitié de sa valeur, selon son état.
static func price(v: Vehicle) -> int:
	return maxi(snappedi(roundi(Workshop.value_of(v.data) * 0.5 * (0.3 + 0.7 * v.health)), 10), 100)


static func display_name(id: String) -> String:
	for path in VehicleCatalog.PATHS:
		if path.get_file().get_basename() == id:
			var data := load(path) as VehicleData
			return data.display_name if data else id
	return id


## Pourquoi Don Chatarra n'en veut pas (vide : il la prend).
static func refusal(v: Vehicle) -> String:
	if v.data.body_style == &"police":
		return "Don Chatarra : « Une voiture de police ? Même à Caracas, personne n'en veut. »"
	if v.has_meta(&"mission"):
		return "Don Chatarra : « Celle-là, c'est pour ton boulot. Pas pour mes cales. »"
	if v.is_wrecked():
		return "Don Chatarra : « Une épave ? Je fais de l'export, chica, pas de la ferraille. »"
	var id := model_id(v.data)
	if delivered().has(id):
		return "Don Chatarra : « Une %s, j'en ai déjà chargé une aujourd'hui. »" % v.data.display_name
	if not today().has(id):
		return "Don Chatarra : « Une %s ? J'en ai plein les cales. Lis le panneau ! »" % v.data.display_name
	if GameState.wanted.stars > 0 and GameState.wanted.seen:
		return "Don Chatarra : « Avec les flics aux fesses ? Sème-les d'abord. »"
	return ""


# --- Livraison -----------------------------------------------------------------------

## La voiture est arrêtée sur l'emplacement.
func in_zone(v: Vehicle) -> bool:
	if v == null or zone.size == Vector2.ZERO:
		return false
	var p := v.global_position
	return zone.grow(0.5).has_point(Vector2(p.x, p.z)) and absf(p.y - zone_y) < 3.0 \
			and v.get_speed_kmh() < MAX_SPEED_KMH


## Livre `v` (déjà vérifiée) : paie, retire la voiture. Renvoie la somme.
func deliver(v: Vehicle, player: Player) -> int:
	var pay := price(v)
	var done := delivered().duplicate()
	done.append(model_id(v.data))
	GameState.flags[DAY_KEY] = GameState.day
	GameState.flags[DONE_KEY] = done
	GameState.flags[TOTAL_KEY] = int(GameState.flags.get(TOTAL_KEY, 0)) + 1
	var text := "Don Chatarra : « ¡Una %s! Directo a las bodegas. »  +%d $" % [v.data.display_name, pay]
	if done.size() >= COUNT:
		pay += BONUS
		text += "  Liste complète : prime de %d $ !" % BONUS
	if player and player.vehicle == v:
		player.exit_vehicle()
	v.queue_free()
	GameState.add_money(pay)
	EventBus.toast_requested.emit(text)
	refresh_board()
	return pay


func _physics_process(delta: float) -> void:
	_check -= delta
	if _check > 0.0:
		return
	_check = CHECK_EVERY
	refresh_board()
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var v: Vehicle = player.vehicle if player else null
	if v == null or not in_zone(v):
		return
	var why := refusal(v)
	if why.is_empty():
		deliver(v, player)
	elif not _refused.has(v.get_instance_id()):
		_refused[v.get_instance_id()] = true
		EventBus.toast_requested.emit(why)


## Elle monte dans un modèle de la liste : on le lui dit.
func _on_vehicle_entered(vehicle: Node3D) -> void:
	var v := vehicle as Vehicle
	if v == null or _hinted.has(v.get_instance_id()) or not wanted(v.data) or v.has_meta(&"mission"):
		return
	_hinted[v.get_instance_id()] = true
	EventBus.toast_requested.emit("Don Chatarra en veut une comme ça ! Livre-la au Quai du cargo (environ %d $)." % price(v))


## Le texte du panneau (refait quand la liste ou les livraisons changent).
static func board_text() -> String:
	var done := delivered()
	var lines := PackedStringArray(["DON CHATARRA · EXPORT", "Jour %d : le cargo attend" % GameState.day])
	for id in today():
		var data := _data_of(id)
		var value := Workshop.value_of(data) / 2 if data else 0
		lines.append("%s  %s  (%d $)" % ["LIVRÉE" if done.has(id) else " ---  ", display_name(id), value])
	lines.append("Les trois : prime de %d $" % BONUS)
	return "\n".join(lines)


static func _data_of(id: String) -> VehicleData:
	for path in VehicleCatalog.PATHS:
		if path.get_file().get_basename() == id:
			return load(path) as VehicleData
	return null


func refresh_board() -> void:
	if board == null:
		return
	var text := board_text()
	if text != _board_text:
		_board_text = text
		board.text = text
