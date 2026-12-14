class_name AlleyClutter
extends StreetClutter
## Ruelles (jalon « Monde », étape 2) : le passage entre deux immeubles
## voisins sur la même rue (de `MIN_GAP` à `MAX_GAP` m) se remplit : une
## benne à ordures contre un mur, des palettes et des caisses au fond, et
## parfois une rampe de planches calée sur des caisses (on s'en sert pour
## sauter : elle est solide).
## Passe après `StreetLife` (sel 167, graine par ruelle) ; mêmes règles que
## `StreetClutter` : rien sur le trottoir, rien sur ce qui est déjà là.

const ALLEY_SALT := 167
const ALLEY_KINDS: Array[StringName] = [&"benne", &"palettes", &"rampe"]
## Largeur d'une ruelle (m) : assez pour une benne et le passage d'une voiture.
const MIN_GAP := 3.2
const MAX_GAP := 9.0
## Rampe : seulement dans les ruelles assez larges et profondes.
const RAMP_GAP := 4.4
const RAMP_DEPTH := 12.0

## Ruelles trouvées : [milieu à l'entrée (sur la façade), direction vers le
## fond, largeur, profondeur, zone]. Pour les tests et le debug.
var alleys: Array = []


func place(gen: IslandGenerator) -> void:
	_gen = gen
	map = gen.map
	_index_blockers()
	for alley: Array in find_alleys(map):
		_dress(alley)


## Les ruelles de l'île (voir `alleys`), dans l'ordre des immeubles.
static func find_alleys(island: IslandMap) -> Array:
	var buckets := {}
	for i in island.buildings.size():
		var b := island.buildings[i]
		if b.row != 0 or b.front == 0.0 or b.base >= 0:
			continue
		var c := Vector2i(floori(b.position.x / 48.0), floori(b.position.z / 48.0))
		if not buckets.has(c):
			buckets[c] = []
		buckets[c].append(i)
	var out := []
	for i in island.buildings.size():
		var b := island.buildings[i]
		if b.row != 0 or b.front == 0.0 or b.base >= 0:
			continue
		var basis := Basis(Vector3.UP, b.yaw)
		var out_dir := basis.z * b.front
		var inv := Transform3D(basis, b.position).affine_inverse()
		var c := Vector2i(floori(b.position.x / 48.0), floori(b.position.z / 48.0))
		var best := -1
		var best_gap := INF
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				for j: int in buckets.get(c + Vector2i(dx, dz), []):
					if j == i:
						continue
					var n := island.buildings[j]
					var n_out := Basis(Vector3.UP, n.yaw).z * n.front
					if n_out.dot(out_dir) < 0.995:
						continue
					var local := inv * n.position
					# Le voisin de droite (+X local), façade alignée.
					var gap := local.x - b.size.x * 0.5 - n.size.x * 0.5
					if local.x <= 0.0 or gap < MIN_GAP or gap > MAX_GAP:
						continue
					var front_b := b.size.z * 0.5
					var front_n := local.z * b.front + n.size.z * 0.5
					if absf(front_b - front_n) > 2.5:
						continue
					if gap < best_gap:
						best_gap = gap
						best = j
		if best < 0:
			continue
		var n := island.buildings[best]
		var local := inv * n.position
		var depth := minf(b.size.z, n.size.z)
		var mid_x := b.size.x * 0.5 + best_gap * 0.5
		var entry := Transform3D(basis, b.position) * Vector3(mid_x, 0.0, b.front * b.size.z * 0.5)
		entry.y = 0.0
		out.append([entry, -out_dir, best_gap, depth, b.zone_index])
	return out


func _dress(alley: Array) -> void:
	var entry: Vector3 = alley[0]
	var inward: Vector3 = alley[1]
	var gap: float = alley[2]
	var depth: float = alley[3]
	var zid: int = alley[4]
	var zone := map.zones[zid - 1]
	if zone.alley_clutter <= 0.0 and zone.alley_ramps <= 0.0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = IslandGenerator.spot_seed(ALLEY_SALT, entry)
	var side := inward.cross(Vector3.UP).normalized()
	# Le devant des objets (-Z) regarde l'entrée de la ruelle (la rue).
	var facing := atan2(inward.x, inward.z)
	var placed := false
	if gap >= RAMP_GAP and depth >= RAMP_DEPTH and rng.randf() < zone.alley_ramps:
		var at := entry + inward * (PropMeshes.RAMP_SIZE.z * 0.5 + 3.0)
		var low := at - inward * 3.0
		var high := at + inward * 3.0
		# (Ruelle qui ne débouche pas sur une autre rue juste derrière.)
		var deeper := map.road_clearance_at(high.x, high.z).x > map.road_clearance_at(low.x, low.z).x + 2.0
		if deeper and _free(at, 2.2) and _off_walk(at - inward * PropMeshes.RAMP_SIZE.z * 0.5, 0.2):
			_add(&"rampe", at, facing, zid, 2.2)
			alleys.append(alley + [&"rampe"])
			placed = true
	if rng.randf() < zone.alley_clutter:
		# Benne contre un mur (long côté le long du mur), au tiers de la profondeur.
		var wall := 1.0 if rng.randf() < 0.5 else -1.0
		var off := gap * 0.5 - PropMeshes.BIN_SIZE.z * 0.5 - 0.15
		var at := entry + inward * clampf(depth * rng.randf_range(0.3, 0.55), 3.0, depth - 2.0) + side * wall * off
		# La benne a son devant vers le milieu de la ruelle.
		if not placed and _free(at, 1.1) and _off_walk(at, 0.5):
			_add(&"benne", at, atan2(side.x * wall, side.z * wall), zid, 1.1)
		var back := entry + inward * maxf(depth - 1.4, 3.5) - side * wall * (gap * 0.5 - 0.9)
		if _free(back, 0.9) and _off_walk(back, 0.5):
			_add(&"palettes", back, facing + rng.randf_range(-0.4, 0.4), zid, 0.9)
		if not placed:
			alleys.append(alley + [&"benne"])
