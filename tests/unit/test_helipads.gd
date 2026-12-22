extends TestSuite
## Hélistations (J7) : une aire sur l'aérodrome (à plat, loin des avions),
## une sur le toit de l'hôpital (avec son échelle de façade), une à la poupe
## de La Dolce Mafia ; chacune a son hélicoptère, posé dessus au chargement et
## remis en place quand elle est loin.

const IslandTests := preload("res://tests/unit/test_island.gd")
const L := preload("res://scripts/world/island/island_layout.gd")


static func _map() -> IslandMap:
	return IslandTests._map()


static func _pad(map: IslandMap, site: StringName) -> Dictionary:
	for pad in map.helipads:
		if pad["site"] == site:
			return pad
	return {}


func test_three_pads_each_with_its_helicopter() -> void:
	var map := _map()
	assert_eq(map.helipads.size(), 3, "trois hélistations")
	for site: StringName in [&"aerodrome", &"hopital", &"yacht"]:
		var pad := _pad(map, site)
		assert_false(pad.is_empty(), "une aire : %s" % site)
		if pad.is_empty():
			continue
		var data := VehicleCatalog.aircraft(pad["heli"])
		assert_true(data != null and data.is_heli(), "%s : son hélicoptère (%s)" % [site, pad["heli"]])
		# Le rotor tient dans l'aire (à un mètre près : les pales dépassent un peu).
		assert_true(data.rotor_radius < float(pad["radius"]) + 1.0, "%s : le rotor tient sur l'aire" % site)


func test_airfield_pad_is_flat_and_clear_of_the_planes() -> void:
	var map := _map()
	var pad := _pad(map, &"aerodrome")
	var at: Vector3 = pad["position"]
	assert_true(L.AIRFIELD_APRON.has_point(Vector2(at.x, at.z)), "sur l'aire de l'aérodrome")
	for o: Vector2 in [Vector2(5, 0), Vector2(-5, 0), Vector2(0, 5), Vector2(0, -5)]:
		assert_true(absf(map.height_at(at.x + o.x, at.z + o.y) - at.y) < 0.3, "à plat")
	for plane: Dictionary in map.airfield["planes"]:
		var p: Vector3 = plane["position"]
		assert_true(Vector2(p.x - at.x, p.z - at.z).length() > 16.0, "loin des avions")
	var tower: Vector3 = map.airfield["tower"]["position"]
	assert_true(Vector2(tower.x - at.x, tower.z - at.z).length() > 20.0, "loin de la tour")


func test_hospital_pad_is_on_the_roof() -> void:
	var map := _map()
	var pad := _pad(map, &"hopital")
	var svc: IslandMap.Service = null
	for s in map.services:
		if s.kind == ServiceModel.HOPITAL:
			svc = s
	assert_true(svc != null, "un hôpital")
	var at: Vector3 = pad["position"]
	assert_almost(at.y, svc.position.y + ServiceModel.roof_height(svc.kind), 0.01, "à hauteur du toit")
	# Le rotor et la queue de l'hélicoptère posé restent au-dessus du toit.
	var size := ServiceModel.size_of(svc.kind)
	var fz := ServiceModel.facade_z(svc.kind)
	var to_local := svc.transform().affine_inverse()
	var heli := Helipads.heli_transform(pad)
	var data := VehicleCatalog.aircraft(pad["heli"])
	var hub := to_local * (heli * HeliModel.hub(data))
	assert_true(absf(hub.x) + data.rotor_radius < size.x * 0.5 + 0.2, "le rotor ne dépasse pas sur les côtés")
	assert_true(hub.z - data.rotor_radius > fz - 0.3 and hub.z + data.rotor_radius < size.z * 0.5 + 0.3,
			"ni devant ni derrière (%.1f, %.1f)" % [hub.z - data.rotor_radius, hub.z + data.rotor_radius])
	var tail := to_local * (heli * HeliModel.tail_rotor(data))
	assert_true(absf(tail.x) < size.x * 0.5 and tail.z > fz and tail.z < size.z * 0.5, "la queue est au-dessus du toit")


func test_hospital_roof_gear_leaves_the_pad_clear() -> void:
	# Climatiseurs et local technique (Modèles 5/6) : hors du disque du rotor de
	# l'hélicoptère posé, et loin de l'échelle.
	var map := _map()
	var pad := _pad(map, &"hopital")
	var svc: IslandMap.Service = null
	for s in map.services:
		if s.kind == ServiceModel.HOPITAL:
			svc = s
	var to_local := svc.transform().affine_inverse()
	var heli := Helipads.heli_transform(pad)
	var data := VehicleCatalog.aircraft(pad["heli"])
	var hub := to_local * (heli * HeliModel.hub(data))
	var roof := ServiceModel.roof_height(svc.kind)
	var built := ServiceModel.build(svc.kind, svc.foundation)
	var gear := 0
	for entry: Array in built["shapes"]:
		var xf: Transform3D = entry[1]
		var box := (entry[0] as BoxShape3D).size
		if xf.origin.y - box.y * 0.5 < roof - 0.05:
			continue  # le bâtiment, la dalle, la rampe
		gear += 1
		var near := Vector2(clampf(hub.x, xf.origin.x - box.x * 0.5, xf.origin.x + box.x * 0.5),
				clampf(hub.z, xf.origin.z - box.z * 0.5, xf.origin.z + box.z * 0.5))
		assert_true(near.distance_to(Vector2(hub.x, hub.z)) > data.rotor_radius + 0.3, "hors du disque du rotor")
		assert_true(xf.origin.x - box.x * 0.5 > Helipads.HOSPITAL_LADDER_X + 2.0, "loin de l'échelle")
	assert_true(gear >= 2, "un toit équipé")


func test_hospital_ladder_climbs_from_the_courtyard_to_the_roof() -> void:
	var map := _map()
	var ladders := map.ladders.filter(func(l: Dictionary) -> bool: return l.get("site") == &"toit")
	assert_eq(ladders.size(), 1 + Helipads.ROOF_SPOTS.size(), "une échelle de toit, puis celles des appareils de fuite")
	var ladder: Dictionary = ladders[0]
	var pad := _pad(map, &"hopital")
	var top: Vector3 = ladder["position"]
	var out: Vector3 = ladder["out"]
	assert_almost(top.y, (pad["position"] as Vector3).y, 0.01, "le haut est au niveau du toit")
	assert_true(float(ladder["ground"]) < top.y - 9.0, "le pied est en bas")
	assert_almost(out.length(), 1.0, 0.01, "vers l'extérieur, à plat")
	var foot := top + out * 0.45
	assert_true(absf(map.height_at(foot.x, foot.z) - float(ladder["ground"])) < 1.5, "au pied, le sol de la cour")
	# Elle grimpe depuis la cour (Sea.ladder_near la trouve) et redescend du toit.
	Sea.ladders = map.ladders
	var below := Sea.ladder_near(Vector3(foot.x, float(ladder["ground"]), foot.z) + out * 0.5, Player.LADDER_REACH)
	assert_true(below.has("ground"), "au pied : « Grimper »")
	var landing := top - out * 0.6
	assert_false(Player.roof_ladder_above(landing + Vector3.UP * 0.05).is_empty(), "en haut : « Descendre »")
	assert_true(Player.roof_ladder_above(landing + Vector3.UP * 0.05 - out * 3.0).is_empty(), "pas au milieu du toit")
	Sea.reset()


func test_yacht_pad_is_on_the_stern_deck() -> void:
	var map := _map()
	var pad := _pad(map, &"yacht")
	var yacht: Dictionary = map.marina["mafia"]
	var xf := Transform3D(Basis(Vector3.UP, yacht["yaw"]), yacht["position"])
	var local := xf.affine_inverse() * (pad["position"] as Vector3)
	assert_almost(local.y, Seaside.MAFIA_DECK, 0.01, "sur le pont")
	assert_true(float(pad["radius"]) <= float(yacht["beam"]) * 0.5, "l'aire tient dans la largeur")
	var half: float = float(yacht["length"]) * 0.5
	assert_true(local.z + float(pad["radius"]) < half, "avant la poupe")
	# Derrière la superstructure (le premier pont s'arrête à 13,4 m du milieu).
	assert_true(local.z - float(pad["radius"]) > half * 0.6 - 1.0 + 0.3, "derrière la superstructure")
	assert_false(bool(pad["painted"]), "déjà peinte par SeasideBuilder")
