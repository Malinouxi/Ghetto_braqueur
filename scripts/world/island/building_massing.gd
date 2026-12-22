class_name BuildingMassing
extends RefCounted
## Volumes des immeubles (jalon « Monde », étape 1) : la ville n'est plus une
## suite de boîtes.
## - gradins : un ou deux étages en retrait sur le toit des immeubles hauts
##   (`ZoneData.setback_chance`), en retrait côté rue (une terrasse le long de
##   la façade), poussés vers l'arrière ; chaque gradin est un `Building` de
##   plus (`base` = l'immeuble dessous), ajouté à la fin de `map.buildings`
##   (les index des boutiques, jardins et enseignes ne bougent pas) ;
## - couronnements du plus haut volume : pyramide, dôme, flèche
##   (`crown_chance`, `crown_styles`) ;
## - sheds en dents de scie sur les bâtiments bas et larges du port
##   (`sawtooth_chance`) ;
## - marquises au-dessus des portes (`marquee_chance`).
## Dernière passe du générateur, sel 163, graine par immeuble : rien ne bouge
## ailleurs sur l'île.

const SALT := 163
const FH := IslandMap.FLOOR_HEIGHT
## Un gradin garde au moins ce côté (m), et ce nombre d'étages.
const MIN_TIER_SIDE := 6.0
const MIN_TIER_FLOORS := 2
## Hauteur totale au plus (m) : les anneaux du circuit aérien et la caméra de
## l'hélicoptère restent au-dessus.
const MAX_TOTAL_HEIGHT := 125.0
## Second gradin : seulement sur les immeubles d'au moins ce nombre d'étages.
const SECOND_TIER_FLOORS := 9
const CROWNS := {"pyramide": IslandMap.ROOF_PYRAMID, "dome": IslandMap.ROOF_DOME, "fleche": IslandMap.ROOF_SPIRE}
## Sheds : bâtiments d'au plus ce nombre d'étages, d'au moins cette façade.
const SAWTOOTH_MAX_FLOORS := 3
const SAWTOOTH_MIN_WIDTH := 14.0
## Hélisurface : tours d'au moins ce nombre d'étages, toit d'au moins ce côté.
const HELIPAD_FLOORS := 12
const HELIPAD_MIN_SIDE := 14.0

var map: IslandMap


func place(gen: IslandGenerator) -> void:
	map = gen.map
	var count := map.buildings.size()
	for i in count:
		var b := map.buildings[i]
		if b.base >= 0 or b.kept_clear:
			continue
		var zone := map.zones[b.zone_index - 1]
		var rng := RandomNumberGenerator.new()
		rng.seed = IslandGenerator.spot_seed(SALT, b.position)
		_dress(i, b, zone, rng)
		rng.seed = IslandGenerator.spot_seed(SALT, b.position, 1)
		_kit(i, b, zone, rng)


func _dress(i: int, b: IslandMap.Building, zone: ZoneData, rng: RandomNumberGenerator) -> void:
	var floors := b.floors()
	# Marquise : immeubles sur rue avec une porte (pas un mur aveugle).
	if b.row == 0 and b.front != 0.0 and rng.randf() < zone.marquee_chance:
		b.details |= IslandMap.DETAIL_MARQUEE
	if b.roof == IslandMap.ROOF_PITCHED:
		return
	if floors <= SAWTOOTH_MAX_FLOORS and b.size.x >= SAWTOOTH_MIN_WIDTH and b.size.z >= 8.0:
		if rng.randf() < zone.sawtooth_chance:
			b.roof = IslandMap.ROOF_SAWTOOTH
			b.roof_color = Color(0.62, 0.64, 0.66)
			b.details &= ~ROOF_ONLY
		return
	if floors < zone.setback_floors:
		return
	var top := b
	var top_index := i
	if rng.randf() < zone.setback_chance:
		var tier := add_tier(top_index, rng)
		if tier != null:
			top = tier
			top_index = map.buildings.size() - 1
			if floors >= SECOND_TIER_FLOORS and rng.randf() < 0.5:
				var second := add_tier(top_index, rng)
				if second != null:
					top = second
	if rng.randf() < zone.crown_chance and not zone.crown_styles.is_empty():
		var style: String = zone.crown_styles[rng.randi() % zone.crown_styles.size()]
		top.roof = CROWNS.get(style, IslandMap.ROOF_PYRAMID)
		top.roof_color = _crown_color(style, b, rng)
		top.details &= ~ROOF_ONLY


## Kit architectural (étape 2) : ce qui se pose sur le toit va sur le plus
## haut volume (s'il est plat), le reste sur l'immeuble au sol.
func _kit(i: int, b: IslandMap.Building, zone: ZoneData, rng: RandomNumberGenerator) -> void:
	var tiers := tiers_of(map, i)
	var top: IslandMap.Building = map.buildings[tiers.back()] if not tiers.is_empty() else b
	var floors := int((top.position.y + top.size.y - top.window_floor()) / FH)
	var flat := top.roof == IslandMap.ROOF_FLAT or top.roof == IslandMap.ROOF_PARAPET
	if flat:
		if floors >= HELIPAD_FLOORS and minf(top.size.x, top.size.z) >= HELIPAD_MIN_SIDE \
				and rng.randf() < zone.helipad_chance:
			top.details |= IslandMap.DETAIL_HELIPAD
			top.details &= ~(IslandMap.DETAIL_WATER_TANK | IslandMap.DETAIL_STAIRWELL)
		elif floors >= zone.setback_floors and rng.randf() < zone.hvac_chance:
			top.details |= IslandMap.DETAIL_HVAC
		if floors >= 3 and rng.randf() < zone.mast_chance:
			top.details |= IslandMap.DETAIL_MAST
	if b.roof == IslandMap.ROOF_PITCHED:
		return
	var low := b.floors() <= SAWTOOTH_MAX_FLOORS
	if b.size.x >= 12.0 and rng.randf() < zone.pipes_chance:
		b.details |= IslandMap.DETAIL_PIPES
	if b.roof == IslandMap.ROOF_SAWTOOTH and rng.randf() < zone.chimney_chance:
		b.details |= IslandMap.DETAIL_CHIMNEY
	if low and b.size.x >= 16.0 and rng.randf() < zone.loading_dock_chance:
		b.details |= IslandMap.DETAIL_DOCK
	if low and tiers.is_empty() and b.size.z >= 12.0 and rng.randf() < zone.silo_chance:
		b.details |= IslandMap.DETAIL_SILOS


## Ce qui ne se pose que sur un toit plat (pas sous un couronnement ni des sheds).
const ROOF_ONLY := IslandMap.DETAIL_ROOF_AC | IslandMap.DETAIL_WATER_TANK | IslandMap.DETAIL_ANTENNA \
		| IslandMap.DETAIL_DISH | IslandMap.DETAIL_STAIRWELL


## Pose un gradin sur le toit de `map.buildings[index]` (en retrait de la
## façade sur rue, poussé vers l'arrière) et le renvoie, ou null s'il n'y a
## pas la place.
func add_tier(index: int, rng: RandomNumberGenerator) -> IslandMap.Building:
	var under := map.buildings[index]
	var w := under.size.x * rng.randf_range(0.6, 0.82)
	var d := under.size.z * rng.randf_range(0.55, 0.78)
	if w < MIN_TIER_SIDE or d < MIN_TIER_SIDE:
		return null
	var under_floors := int((under.position.y + under.size.y - under.window_floor()) / FH)
	var floors := maxi(roundi(under_floors * rng.randf_range(0.3, 0.55)), MIN_TIER_FLOORS)
	var floor_y := under.window_floor()
	var base_y := under.position.y + under.size.y
	# Le haut du gradin tombe juste au-dessus d'une rangée de fenêtres.
	var top_y := floor_y + ceilf((base_y - floor_y) / FH + floors) * FH + 1.0
	if top_y - floor_y > MAX_TOTAL_HEIGHT:
		return null
	var front := under.front if under.front != 0.0 else 1.0
	# Vers l'arrière (côté opposé à la rue), d'une part du jeu laissé.
	var shift_z := -front * (under.size.z - d) * 0.5 * rng.randf_range(0.3, 0.9)
	var shift_x := (under.size.x - w) * 0.5 * rng.randf_range(-0.6, 0.6)
	var basis := Basis(Vector3.UP, under.yaw)
	var tier := IslandMap.Building.new()
	tier.position = Vector3(under.position.x, base_y, under.position.z) + basis * Vector3(shift_x, 0.0, shift_z)
	# Au bord d'un quartier, le gradin reste du même côté que son socle.
	if map.zone_index_at(tier.position.x, tier.position.z) != under.zone_index:
		return null
	tier.size = Vector3(w, top_y - base_y, d)
	tier.yaw = under.yaw
	tier.color = under.color.lerp(Color.WHITE, 0.08)
	tier.window_size = under.window_size
	tier.zone_index = under.zone_index
	tier.front = under.front
	tier.row = under.row
	tier.roof = IslandMap.ROOF_PARAPET
	tier.roof_color = under.roof_color
	# Les toits-terrasses gardent leurs climatiseurs, le gradin prend le reste.
	tier.details = under.details & ~(IslandMap.DETAIL_FIRE_ESCAPE | IslandMap.DETAIL_MARQUEE)
	tier.detail_seed = rng.randi()
	if tier.floors() < 3:
		tier.details &= ~IslandMap.DETAIL_STAIRWELL
	if w < 8.0 or d < 8.0:
		tier.details &= ~IslandMap.DETAIL_WATER_TANK
	tier.base = index
	tier.floor_y = floor_y
	under.details &= ~(IslandMap.DETAIL_WATER_TANK | IslandMap.DETAIL_STAIRWELL | IslandMap.DETAIL_ANTENNA)
	if under.roof != IslandMap.ROOF_PARAPET:
		under.roof = IslandMap.ROOF_PARAPET
	under.upper = Rect2(Vector2(shift_x, shift_z) - Vector2(w, d) * 0.5, Vector2(w, d))
	map.buildings.append(tier)
	return tier


static func _crown_color(style: String, b: IslandMap.Building, rng: RandomNumberGenerator) -> Color:
	match style:
		"dome":
			# Cuivre vert-de-gris ou tuiles dorées.
			return Color(0.36, 0.62, 0.55) if rng.randf() < 0.6 else Color(0.86, 0.66, 0.3)
		"fleche":
			return Color(0.78, 0.8, 0.82)
	return b.color.lerp(Color(0.25, 0.27, 0.3), 0.55)


## Les gradins posés sur `index` (du bas vers le haut).
static func tiers_of(island: IslandMap, index: int) -> Array[int]:
	var out: Array[int] = []
	var current := index
	var found := true
	while found:
		found = false
		for k in range(island.buildings.size() - 1, current, -1):
			if island.buildings[k].base == current:
				out.append(k)
				current = k
				found = true
				break
	return out
