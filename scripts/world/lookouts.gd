class_name Lookouts
extends Node
## Miradors (jalon « Relief », WildCoast.LOOKOUTS) : la première fois qu'elle y
## arrive, un mot, une petite prime (la monnaie oubliée dans la longue-vue) ; les
## cinq trouvés, une vraie. `GameState.flags["mirador_<id>"]`.

const RADIUS := 10.0
const REWARD := 100
const ALL_REWARD := 1500
## Écart entre deux vérifications (s).
const CHECK_EVERY := 0.4

const LINES := {
	&"cerro": "Toutes les villas de la ville à tes pieds. Et pas une alarme digne de ce nom.",
	&"loco": "Le Cap Loco. Le dernier touriste a reculé pour la photo.",
	&"puente": "La Calanque. Quarante mètres de vide et une odeur de sardine.",
	&"brava": "Punta Brava. Ici, même les mouettes ont le vertige.",
	&"este": "Le Cap Este. D'ici, on voit arriver les garde-côtes.",
}

var map: IslandMap
## Position de l'héroïne (Callable → Vector3).
var tracked := Callable()

var _left := 0.0


static func flag(id: StringName) -> String:
	return "mirador_%s" % id


static func found_count() -> int:
	var n := 0
	for spec: Dictionary in WildCoast.LOOKOUTS:
		if GameState.flags.get(flag(spec["id"]), false):
			n += 1
	return n


func _physics_process(delta: float) -> void:
	_left -= delta
	if _left > 0.0 or map == null or not tracked.is_valid():
		return
	_left = CHECK_EVERY
	visit(tracked.call())


## Découvre le mirador où se trouve `at`, s'il est nouveau (public : tests).
func visit(at: Vector3) -> StringName:
	for spot: Dictionary in map.wild_coast.get("lookouts", []):
		var id: StringName = spot["id"]
		var p: Vector3 = spot["position"]
		if absf(p.y - at.y) > 6.0 or Vector2(p.x - at.x, p.z - at.z).length() > RADIUS or GameState.flags.get(flag(id), false):
			continue
		GameState.flags[flag(id)] = true
		var total := WildCoast.LOOKOUTS.size()
		var found := found_count()
		GameState.add_money(REWARD)
		EventBus.toast_requested.emit("MIRADOR %d/%d · +%d $\n%s" % [found, total, REWARD, LINES.get(id, "")])
		if found == total:
			GameState.add_money(ALL_REWARD)
			EventBus.toast_requested.emit("Tous les miradors ! L'office du tourisme verse %d $ (il ne sait pas encore à qui)." % ALL_REWARD)
		return id
	return &""
