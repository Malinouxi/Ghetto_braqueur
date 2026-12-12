extends TestSuite
## Jalon « Vie » (2/6) : la vie des trottoirs (groupes qui discutent, tables
## de dominos, perrons, adossés aux murs, boombox).

const IslandTests := preload("res://tests/unit/test_island.gd")


static func _points(map: IslandMap, kind: StringName) -> Array:
	return map.scenario_points.filter(func(p: IslandMap.ScenarioPoint) -> bool: return p.kind == kind)


static func _props(map: IslandMap, kind: StringName) -> Array:
	return map.props.filter(func(p: IslandMap.Prop) -> bool: return p.kind == kind)


## Il y a de tout, et chaque sorte de point est connue des passants.
func test_every_kind_is_placed() -> void:
	var map := IslandTests._map()
	var counts := {}
	for kind: StringName in StreetLife.POINT_KINDS:
		counts[kind] = _points(map, kind).size()
		assert_true(counts[kind] > 0, "aucun point « %s »" % kind)
		assert_true(Pedestrians.CHANCE.has(kind), "%s sans probabilité" % kind)
		assert_true(Pedestrians.DURATION.has(kind), "%s sans durée" % kind)
	for kind: StringName in StreetLife.LIFE_KINDS:
		counts["objet " + kind] = _props(map, kind).size()
		assert_true(_props(map, kind).size() > 0, "aucun objet « %s »" % kind)
	print("  vie des trottoirs : ", counts)
	assert_true(counts[&"groupe"] < 3000)


## Un groupe : deux à quatre personnes tournées vers le centre.
func test_groups_face_each_other() -> void:
	var map := IslandTests._map()
	var pts := _points(map, &"groupe")
	var checked := 0
	for p: IslandMap.ScenarioPoint in pts:
		var mates := pts.filter(func(q: IslandMap.ScenarioPoint) -> bool:
				return q != p and q.position.distance_to(p.position) < StreetLife.GROUP_RADIUS * 2.2)
		assert_between(mates.size(), 1, 3)
		var center := p.position
		for q: IslandMap.ScenarioPoint in mates:
			center += q.position
		center /= mates.size() + 1
		var forward := Vector3(-sin(p.yaw), 0, -cos(p.yaw))
		var to := center - p.position
		to.y = 0
		assert_true(forward.dot(to.normalized()) > 0.8, "il ne regarde pas le groupe")
		checked += 1
		if checked > 60:
			break
	assert_true(checked > 0)


## Personne ne s'installe sur le trottoir (on y marche), ni sur la chaussée.
func test_life_keeps_off_the_sidewalk() -> void:
	var map := IslandTests._map()
	for p in map.scenario_points:
		if not p.kind in StreetLife.POINT_KINDS:
			continue
		var clear := map.road_clearance_at(p.position.x, p.position.z).x
		assert_true(clear >= IslandGenerator.SIDEWALK, "%s sur le trottoir (%.2f m)" % [p.kind, clear])
		assert_true(map.is_land(p.position.x, p.position.z), "%s dans l'eau" % p.kind)


## Quatre joueurs assis autour de chaque table de dominos, qui la regardent.
func test_domino_players_sit_around_the_table() -> void:
	var map := IslandTests._map()
	var seats := _points(map, &"dominos")
	for table: IslandMap.Prop in _props(map, &"dominos"):
		var around := seats.filter(func(q: IslandMap.ScenarioPoint) -> bool:
				return Vector2(q.position.x - table.position.x, q.position.z - table.position.z).length() < 1.0)
		assert_eq(around.size(), 4)
		for q: IslandMap.ScenarioPoint in around:
			assert_eq(q.pose, CharacterVisual.Pose.SIT)
			var forward := Vector3(-sin(q.yaw), 0, -cos(q.yaw))
			var to := (table.position - q.position) * Vector3(1, 0, 1)
			assert_true(forward.dot(to.normalized()) > 0.9)


## Assis sur un perron, adossé à un mur : face à la rue, près de la façade,
## pas devant une boutique.
func test_stoops_and_walls_face_the_street() -> void:
	var map := IslandTests._map()
	for kind: StringName in [&"perron", &"mur"]:
		for p: IslandMap.ScenarioPoint in _points(map, kind):
			var forward := Vector3(-sin(p.yaw), 0, -cos(p.yaw))
			var probe := p.position + forward * 3.0
			assert_true(map.road_clearance_at(probe.x, probe.z).x < map.road_clearance_at(p.position.x, p.position.z).x,
					"%s tourne le dos à la rue" % kind)
	for p: IslandMap.ScenarioPoint in _points(map, &"mur"):
		assert_eq(p.pose, CharacterVisual.Pose.LEAN_WALL)


## Même graine, même trottoir.
func test_life_is_deterministic() -> void:
	var a := IslandTests._map()
	var b := IslandTests._map()
	var pa := _points(a, &"groupe")
	var pb := _points(b, &"groupe")
	assert_eq(pa.size(), pb.size())
	for i in mini(pa.size(), 20):
		assert_true((pa[i] as IslandMap.ScenarioPoint).position.is_equal_approx((pb[i] as IslandMap.ScenarioPoint).position))


## La pluie les fait rentrer ; la boombox se tait la nuit et sous la pluie.
func test_rain_and_night_quiet_the_street() -> void:
	for kind: StringName in [&"groupe", &"dominos", &"perron", &"boombox"]:
		assert_true(Pedestrians.RAIN_SHY_POINTS.has(kind))
	assert_false(Pedestrians.RAIN_SHY_POINTS.has(&"mur"))
	assert_true(Boomboxes.playing_at(15.0, 0.0))
	assert_false(Boomboxes.playing_at(3.0, 0.0))
	assert_false(Boomboxes.playing_at(15.0, 0.8))


## La boombox la plus proche, et rien au-delà de la portée.
func test_boombox_picks_the_nearest() -> void:
	var b := Boomboxes.new()
	b.spots = PackedVector3Array([Vector3(0, 0, 0), Vector3(20, 0, 0), Vector3(200, 0, 0)])
	assert_eq(b.nearest(Vector3(15, 0, 0)), 1)
	assert_eq(b.nearest(Vector3(2, 0, 0)), 0)
	assert_eq(b.nearest(Vector3(120, 0, 0)), -1)
	b.free()


## La salsa : une boucle propre, de la bonne longueur.
func test_salsa_loop() -> void:
	var wav := MusicSynth.render(&"salsa", 1)
	assert_eq(wav.loop_mode, AudioStreamWAV.LOOP_FORWARD)
	assert_true(wav.get_length() > 2.0 and wav.get_length() < 2.6)
