class_name Workshop
extends Node3D
## L'atelier du garage de Tío Fredo : on s'arrête en voiture sur l'anneau
## bleu devant le rideau ouvert, le bouton Action ouvre le menu (WorkshopMenu) :
## réparer (selon les dégâts), repeindre (les flics qui ne la voient pas
## perdent sa trace), revendre la voiture volée à Fredo (quelques-unes par
## jour).

const HINT := "Atelier de Tío Fredo"
const BAY_RADIUS := 3.2
## Il faut s'arrêter (km/h).
const MAX_SPEED_KMH := 8.0
const REPAINT_PRICE := 120
const SALES_PER_DAY := 3
## Valeur d'une voiture selon sa gamme (VehicleData.wealth_tier).
const VALUES: Array[int] = [500, 1400, 3600, 5500]
## Couleurs de l'atelier (années 80 : du flashy et du pastel).
const COLORS: Array[Color] = [
	Color(0.85, 0.08, 0.12), Color(0.05, 0.35, 0.75), Color(0.95, 0.85, 0.15), Color(0.1, 0.55, 0.3),
	Color(0.95, 0.45, 0.65), Color(0.15, 0.75, 0.75), Color(0.12, 0.12, 0.14), Color(0.93, 0.93, 0.9),
	Color(0.55, 0.25, 0.7), Color(0.95, 0.5, 0.1),
]
const BAY_COLOR := Color(0.25, 0.65, 1.0)

static var current: Workshop

## Centre de l'emplacement (repère monde).
var bay := Vector3.ZERO
var _rng := RandomNumberGenerator.new()


## `svc` : le garage placé par le générateur.
func setup(svc: IslandMap.Service, map: IslandMap) -> void:
	var fz := LandmarkModel.facade_z(svc.kind)
	bay = svc.transform() * Vector3(3.6, 0.0, fz - 3.2)
	if map:
		bay.y = map.ground_at(bay.x, bay.z)
	rotation.y = svc.yaw


func _ready() -> void:
	current = self
	_rng.randomize()
	global_position = bay
	var ring := MeshInstance3D.new()
	ring.mesh = _bay_ring()
	ring.scale = Vector3(BAY_RADIUS * 0.8, 1.0, BAY_RADIUS * 0.8)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.visibility_range_end = 120.0
	add_child(ring)
	var label := Label3D.new()
	label.text = "ATELIER"
	label.font_size = 96
	label.pixel_size = 0.006
	label.modulate = BAY_COLOR.lightened(0.3)
	label.outline_size = 14
	label.outline_modulate = Color(0.05, 0.05, 0.1)
	label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	label.shaded = false
	label.position = Vector3(0, 2.2, 0)
	label.visibility_range_end = 120.0
	add_child(label)


func _exit_tree() -> void:
	if current == self:
		current = null


## La voiture est arrêtée sur l'emplacement.
func in_bay(v: Vehicle) -> bool:
	if v == null:
		return false
	var at := v.global_position
	return Vector2(at.x - bay.x, at.z - bay.z).length() < BAY_RADIUS and absf(at.y - bay.y) < 3.0 \
			and v.get_speed_kmh() < MAX_SPEED_KMH


static func value_of(data: VehicleData) -> int:
	return VALUES[clampi(data.wealth_tier, 0, VALUES.size() - 1)]


## Prix de la réparation : selon les dégâts et la valeur de la voiture.
static func repair_price(v: Vehicle) -> int:
	if v.health >= 0.999 and v.glass_shatter.w <= 0.0:
		return 0
	var damage := maxf(1.0 - v.health, 0.05)
	return maxi(snappedi(roundi(damage * (150.0 + value_of(v.data) * 0.08)), 5), 20)


## Ce que Fredo en donne : un quart de sa valeur (pièces montées comprises),
## selon son état.
static func sale_price(v: Vehicle) -> int:
	var worth := value_of(v.data) + (v.tuning.value() if v.tuning else 0)
	return maxi(snappedi(roundi(worth * 0.25 * (0.3 + 0.7 * v.health)), 10), 50)


## Voitures déjà vendues aujourd'hui.
static func sales_today() -> int:
	if int(GameState.flags.get("ventes_jour", 0)) != GameState.day:
		return 0
	return int(GameState.flags.get("ventes", 0))


## Pourquoi Fredo ne l'achète pas (vide : il l'achète).
static func sale_refusal(v: Vehicle) -> String:
	if v.data.is_police():
		return "Une voiture de police ? Tu veux qu'on finisse tous les deux à l'ombre ?"
	if v.has_meta(&"mission"):
		return "Celle-là, c'est la commande d'un client. On ne la vend pas deux fois."
	if sales_today() >= SALES_PER_DAY:
		return "L'atelier est plein, petite. Reviens demain."
	return ""


static func repaint_refusal(v: Vehicle) -> String:
	if v.data.is_police():
		return "Une voiture de police repeinte reste une voiture de police. Non."
	if v.data.livery:
		return "Repeindre une %s ? Tout le monde la reconnaîtrait quand même." % v.data.display_name
	if GameState.wanted.stars > 0 and GameState.wanted.seen:
		return "Les flics te voient ! Sème-les d'abord, je ne repeins pas sous les yeux de la police."
	return ""


## Prix de la peinture (offerte pour une voiture de mission : c'est pour Fredo).
static func repaint_price(v: Vehicle) -> int:
	return 0 if v.has_meta(&"mission") else REPAINT_PRICE


## Répare (vrai si payé).
func repair(v: Vehicle) -> bool:
	var price := repair_price(v)
	if price <= 0 or not GameState.spend(price):
		return false
	v.repair()
	return true


## Repeint d'une autre couleur ; les flics qui ne la voient pas perdent sa
## trace. Renvoie le message de Fredo (vide : rien n'a été fait).
func repaint(v: Vehicle) -> String:
	var price := repaint_price(v)
	if not repaint_refusal(v).is_empty() or (price > 0 and not GameState.spend(price)):
		return ""
	var color := v.paint
	for attempt in 8:
		color = COLORS[_rng.randi() % COLORS.size()]
		if not color.is_equal_approx(v.paint):
			break
	v.repaint(color)
	if GameState.wanted.stars > 0:
		GameState.wanted.clear(&"repeinte")
		return "Nouvelle couleur ! Les flics cherchent une autre voiture maintenant."
	return "Comme neuve. Enfin, comme une autre."


## Ce que dit Fredo en montant une pièce (Bitume 3/6).
const TUNE_QUIPS := {
	VehicleTuning.ENGINE: "Écoute-moi ce moteur ! On dirait Fidel qui fait un discours.",
	VehicleTuning.TIRES: "Des pneus neufs. Enfin, neufs pour quelqu'un.",
	VehicleTuning.BRAKES: "Maintenant tu peux t'arrêter. C'est une option, pas une obligation.",
	VehicleTuning.SUSPENSION: "Elle colle à la route comme une facture au pare-brise.",
	VehicleTuning.ARMOR: "Des plaques de blindage. Les balles rebondissent, les amendes aussi.",
	VehicleTuning.HYDRAULICS: "¡ Hop ! ¡ Hop ! Tout le quartier va danser derrière toi.",
	VehicleTuning.NITRO: "Du protoxyde d'azote. Le dentiste du coin m'en vendait, avant son procès.",
}


## Monte le choix suivant de la pièce `part` (Bitume 3/6). Renvoie
## [vrai si c'est monté, réplique de Fredo].
func tune(v: Vehicle, part: StringName) -> Array:
	var refused := VehicleTuning.refusal(v.model_data())
	if refused.is_empty():
		refused = VehicleTuning.part_refusal(v.model_data(), part)
	if not refused.is_empty():
		return [false, refused]
	var t := v.tuning.duplicate_tuning() if v.tuning else VehicleTuning.new()
	var option := t.next_option(part, v.model_data())
	if option.is_empty():
		return [false, "Plus fort que ça, petite, ça s'appelle une fusée."]
	var price := Businesses.tuning_price(int(option[2]))
	if not GameState.spend(price):
		return [false, "%d $ ? Tu as vu ton porte-monnaie ? Reviens avec du liquide." % price]
	t.set_level(part, int(option[0]))
	v.retune(t)
	return [true, TUNE_QUIPS.get(part, "Voilà.")]


## Fredo rachète la voiture : elle descend, la voiture disparaît. Renvoie la
## somme payée (0 : refusé).
func sell(v: Vehicle, player: Player) -> int:
	if not sale_refusal(v).is_empty():
		return 0
	var price := sale_price(v)
	if player and player.vehicle == v:
		player.exit_vehicle()
	GameState.flags["ventes"] = sales_today() + 1
	GameState.flags["ventes_jour"] = GameState.day
	GameState.flags["voitures_vendues"] = int(GameState.flags.get("voitures_vendues", 0)) + 1
	GameState.add_money(price)
	v.queue_free()
	return price


## Anneau bleu de l'emplacement (même maillage que les repères, autre couleur).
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
