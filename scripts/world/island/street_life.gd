class_name StreetLife
extends StreetClutter
## La vie des trottoirs (jalon « Vie », étape 2) : des points de scénario où
## les passants s'arrêtent, et ce qui va avec.
## - groupes de deux à quatre qui discutent, tournés les uns vers les autres
##   (« groupe », pose TALK) ;
## - tables de dominos sur les terrains vagues, quatre tabourets
##   (« dominos », assis) ;
## - perrons de béton contre les façades, où l'on s'assoit (« perron ») ;
## - gens adossés aux murs, un pied contre la façade (« mur », pose LEAN_WALL) ;
## - boombox posée sur une caisse, deux danseurs (« boombox », pose DANCE),
##   et sa musique (`Boomboxes`).
## Passe après `StreetClutter` (sel 151, graine par immeuble ou par route) ;
## mêmes règles : rien sur le trottoir, rien sur ce qui est déjà là.

const LIFE_SALT := 151
const LIFE_KINDS: Array[StringName] = [&"dominos", &"perron", &"boombox"]
const POINT_KINDS: Array[StringName] = [&"groupe", &"dominos", &"perron", &"mur", &"boombox"]
## Rayon d'un groupe qui discute (m).
const GROUP_RADIUS := 0.65
## Tables de dominos : distance des joueurs au centre.
const DOMINO_SEAT := 0.78
## Perron : profondeur du bloc ; les pieds de ceux qui s'y assoient.
const STOOP_DEPTH := 0.55
const STOOP_FEET := 0.95


func place(gen: IslandGenerator) -> void:
	_gen = gen
	map = gen.map
	_index_blockers()
	_place_roadside()
	_place_facade_life()


# --- Au bord des routes : groupes, dominos, boombox ------------------------------

func _place_roadside() -> void:
	for road in map.roads:
		if road.bare or road.points.size() < 3:
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = IslandGenerator.local_seed(LIFE_SALT, road.key())
		var hw := road.half_width
		var s := road.trim_start + 8.0
		var end := road.length() - road.trim_end - 8.0
		var idx := 1
		while s < end:
			while idx < road.points.size() - 2 and road.distances[idx] < s:
				idx += 1
			var p := Vector2(road.points[idx].x, road.points[idx].z)
			var t := (Vector2(road.points[idx + 1].x, road.points[idx + 1].z)
					- Vector2(road.points[idx - 1].x, road.points[idx - 1].z)).normalized()
			s += rng.randf_range(12.0, 20.0)
			if _gen._near_junction(p, 8.0):
				continue
			for side: float in [1.0, -1.0]:
				var out := Vector2(-t.y, t.x) * side
				var probe := p + out * (hw + 6.0)
				var zid := map.zone_index_at(probe.x, probe.y)
				if zid == IslandMap.SEA:
					continue
				var zone := map.zones[zid - 1]
				var roll := rng.randf()
				var slide := rng.randf_range(-3.0, 3.0)
				if roll < zone.domino_tables * 0.12:
					_domino_table(p + out * (hw + IslandGenerator.SIDEWALK + 2.6) + t * slide, zid, rng)
				elif roll < zone.domino_tables * 0.12 + zone.boomboxes * 0.13:
					_boombox(p + out * (hw + IslandGenerator.SIDEWALK + 2.0) + t * slide, out, zid, rng)
				elif roll < zone.domino_tables * 0.12 + zone.boomboxes * 0.13 + zone.talk_groups * 0.15:
					_talk_group(p + out * (hw + IslandGenerator.SIDEWALK + 1.1) + t * slide, zid, rng)


func _talk_group(c: Vector2, zid: int, rng: RandomNumberGenerator) -> void:
	var center := Vector3(c.x, 0.0, c.y)
	if not _free(center, GROUP_RADIUS + 0.5) or not _off_walk(center, GROUP_RADIUS + 0.1):
		return
	var n := rng.randi_range(2, 4)
	var start := rng.randf() * TAU
	for k in n:
		var a := start + TAU * k / n + rng.randf_range(-0.25, 0.25)
		var at := center + Vector3(sin(a), 0.0, cos(a)) * GROUP_RADIUS
		# Tourné vers le centre (le devant est -Z).
		_gen._add_point(&"groupe", Vector2(at.x, at.z), a, CharacterVisual.Pose.TALK, zid)
	_block(center, GROUP_RADIUS + 0.4)


func _domino_table(c: Vector2, zid: int, rng: RandomNumberGenerator) -> void:
	var center := Vector3(c.x, 0.0, c.y)
	if not _free(center, 1.6):
		return
	var yaw := rng.randf() * TAU
	if not _gen._put_prop(&"dominos", c, yaw, zid, 1.5):
		return
	_block(center, 1.6)
	for k in 4:
		var a := yaw + PI * 0.5 * k
		var at := center + Vector3(sin(a), 0.0, cos(a)) * DOMINO_SEAT
		_gen._add_point(&"dominos", Vector2(at.x, at.z), a, CharacterVisual.Pose.SIT, zid)


func _boombox(c: Vector2, out: Vector2, zid: int, rng: RandomNumberGenerator) -> void:
	var center := Vector3(c.x, 0.0, c.y)
	if not _free(center, 1.4):
		return
	if not _gen._put_prop(&"boombox", c, atan2(out.x, out.y), zid, 0.6):
		return
	_block(center, 1.4)
	var along := Vector2(-out.y, out.x)
	for side: float in [-1.0, 1.0]:
		var at := c + along * side * 1.1 + out * rng.randf_range(-0.3, 0.3)
		var to := c - at
		_gen._add_point(&"boombox", at, atan2(-to.x, -to.y), CharacterVisual.Pose.DANCE, zid)


# --- Contre les façades : perrons, murs ------------------------------------------

func _place_facade_life() -> void:
	for bi in map.buildings.size():
		var b := map.buildings[bi]
		if b.front == 0.0 or b.row != 0:
			continue
		var zone := map.zones[b.zone_index - 1]
		if zone.stoops <= 0.0 and zone.wall_leaners <= 0.0:
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = IslandGenerator.spot_seed(LIFE_SALT, b.position)
		var basis := Basis(Vector3.UP, b.yaw)
		var out := basis.z * b.front
		var facade := b.position + out * (b.size.z * 0.5)
		facade.y = 0.0
		var half := b.size.x * 0.5
		# Le devant d'un objet (-Z) regarde la rue ; un passant aussi.
		var facing := atan2(out.x, out.z) + PI
		if rng.randf() < zone.stoops and half > 2.5:
			var at := facade + out * (STOOP_DEPTH * 0.5 + 0.02) + basis.x * rng.randf_range(-half + 1.6, half - 1.6)
			var feet := at + out * (STOOP_FEET - STOOP_DEPTH * 0.5)
			if not _in_front_of_shop(bi, at) and _free(at, 1.3) and _off_walk(feet, 0.2) and _faces_street(at, out):
				_add(&"perron", at, facing, b.zone_index, 1.3)
				var sitters := 1 if rng.randf() < 0.5 else 2
				for k in sitters:
					var seat := at + out * 0.08 + basis.x * (0.0 if sitters == 1 else (-0.5 + k))
					_gen._add_point(&"perron", Vector2(seat.x, seat.z), facing, CharacterVisual.Pose.SIT, b.zone_index)
		if rng.randf() < zone.wall_leaners:
			var at := facade + out * 0.32 + basis.x * rng.randf_range(-half + 0.8, half - 0.8)
			if not _in_front_of_shop(bi, at) and _free(at, 0.6) and _off_walk(at, 0.1) and _faces_street(at, out):
				_gen._add_point(&"mur", Vector2(at.x, at.z), facing, CharacterVisual.Pose.LEAN_WALL, b.zone_index)
				_block(at, 0.6)


## La rue est bien devant (pas une autre rue, au coin, sur le côté).
func _faces_street(at: Vector3, out: Vector3) -> bool:
	var ahead := at + out * 3.0
	return map.road_clearance_at(ahead.x, ahead.z).x < map.road_clearance_at(at.x, at.z).x - 2.0
