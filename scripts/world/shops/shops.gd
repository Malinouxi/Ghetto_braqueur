class_name Shops
extends Node3D
## Toutes les boutiques de l'île (supérettes et stands, voir IslandMap.shops) :
## construites au chargement, mises à jour selon la distance à l'héroïne
## (vendeur animé, lumière intérieure) et l'heure (ouvert / fermé).

var map: IslandMap
var sites: Array[ShopSite] = []


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in map.shops.size():
		var shop := map.shops[i]
		var zone := map.zones[shop.zone_index - 1]
		var styles := zone.pedestrian_styles
		var style := StringName(styles[rng.randi() % styles.size()]) if not styles.is_empty() else &"moyen"
		var site := ShopSite.new()
		add_child(site)
		site.setup(shop, i, CharacterLook.random(style, rng), zone.wealth)
		sites.append(site)
	EventBus.mission_passed.connect(_on_mission_passed)


## Une mission réussie met peut-être un article en vente (les armes lourdes
## de Paco, v1.1) : on le dit.
func _on_mission_passed(data: Resource, _reward: int) -> void:
	var mission := data as MissionData
	if mission == null:
		return
	for line in unlock_messages("mission_%s" % mission.id, sites):
		EventBus.toast_requested.emit(line)


## Les annonces des articles débloqués par le drapeau `flag`.
static func unlock_messages(flag: String, shop_sites: Array[ShopSite]) -> PackedStringArray:
	var out := PackedStringArray()
	var seen := {}
	for site in shop_sites:
		if site.data == null or seen.has(site.data):
			continue
		seen[site.data] = true
		for item in site.data.items:
			# Les armureries partagent leur stock : annoncé une fois.
			if item.unlock == flag and not seen.has(item):
				seen[item] = true
				out.append("Nouveau chez %s : %s." % [site.data.display_name, item.display_name])
	return out


func _process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	var at := player.global_position if player else Vector3.INF
	for site in sites:
		site.update(delta, site.global_position.distance_to(at) if player else INF, at)


## La boutique ouverte ? (Utilisé par les passants pour leurs points de scénario.)
func is_open(shop_index: int) -> bool:
	return sites[shop_index].is_open()


## Le comptoir le plus proche de `at` (à moins de ShopSite.BUY_RADIUS), ou null.
static func counter_near(tree: SceneTree, at: Vector3) -> ShopSite:
	var best: ShopSite = null
	var best_d := ShopSite.BUY_RADIUS
	for node in tree.get_nodes_in_group(ShopSite.COUNTER_GROUP):
		var marker := node as Node3D
		var d := Vector2(marker.global_position.x - at.x, marker.global_position.z - at.z).length()
		if d < best_d and absf(marker.global_position.y - at.y) < 1.3:
			best_d = d
			best = marker.get_meta(&"site") as ShopSite
	return best
