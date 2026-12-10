extends TestSuite
## Modèles Blender (`models/**/*.glb`, recopiés dans les MeshKit par BlenderModel) :
## ils existent, ont les cotes du jeu (le pont et les collisions restent faits dans
## le code) et laissent libres les places dont le jeu a besoin.

const CARGO := DocksBuilder.CARGO_MODEL
const MAFIA := SeasideBuilder.MAFIA_MODEL


func test_part_of_material_names() -> void:
	assert_eq(BlenderModel.part_of("lumiere_hublot"), BlenderModel.LIGHTS, "lumière")
	assert_eq(BlenderModel.part_of("Vitre_fumee"), BlenderModel.GLASS, "vitre")
	assert_eq(BlenderModel.part_of("coque"), BlenderModel.MAIN, "le reste")


func test_cargo_matches_the_ship_of_the_port() -> void:
	var box := BlenderModel.bounds(CARGO)
	assert_true(BlenderModel.triangle_count(CARGO) > 5000, "un modèle détaillé")
	assert_between(box.size.z, Docks.SHIP_LENGTH - 0.5, Docks.SHIP_LENGTH + 4.0, "longueur (bulbe compris)")
	assert_between(box.size.x, Docks.SHIP_BEAM - 0.2, Docks.SHIP_BEAM + 6.0, "largeur (ailerons compris)")
	assert_true(box.position.y < -3.0, "la quille sous l'eau")
	assert_true(box.end.y > Docks.SHIP_DECK + 15.0, "château, cheminée et mât radar")
	assert_true(box.position.z < -Docks.SHIP_LENGTH * 0.5, "la proue vers −Z")
	var lit := false
	for s: Dictionary in BlenderModel.surfaces_of(CARGO):
		if s["part"] == BlenderModel.LIGHTS:
			lit = true
	assert_true(lit, "des hublots qui s'allument la nuit")


func test_cargo_leaves_the_bays_and_the_gangway_free() -> void:
	# Rien au-dessus du pont dans les baies de conteneurs (sauf les ponts de
	# saisissage entre elles) ni à l'arrivée de la passerelle.
	var deck := Docks.SHIP_DECK
	var gangway_z := Docks.SHIP_LENGTH * 0.5 - 30.0 - 13.0
	var in_bays := 0
	var on_gangway := 0
	for s: Dictionary in BlenderModel.surfaces_of(CARGO):
		var verts: PackedVector3Array = s["verts"]
		for i in range(0, verts.size(), 3):
			var c := (verts[i] + verts[i + 1] + verts[i + 2]) / 3.0
			if c.y < deck + 0.2:
				continue
			if absf(c.x) < 5.0 and _in_bay(c.z):
				in_bays += 1
			if c.x > 6.4 and c.x < 8.0 and absf(c.z - gangway_z) < 1.0 and c.y < deck + 2.0:
				on_gangway += 1
	assert_eq(in_bays, 0, "les conteneurs ont leur place")
	assert_eq(on_gangway, 0, "la passerelle arrive sur le pont")


func _in_bay(z: float) -> bool:
	for bay: Vector2 in [Vector2(-30.0, -17.81), Vector2(-17.21, -5.02), Vector2(-4.42, 7.77), Vector2(8.37, 20.56)]:
		if z > bay.x + 0.3 and z < bay.y - 0.3:
			return true
	return false


func test_mafia_matches_the_yacht_and_keeps_the_pad_free() -> void:
	var box := BlenderModel.bounds(MAFIA)
	assert_between(box.size.z, Seaside.MAFIA_LENGTH - 0.5, Seaside.MAFIA_LENGTH + 1.5, "longueur")
	assert_between(box.size.x, Seaside.MAFIA_BEAM - 0.3, Seaside.MAFIA_BEAM + 0.6, "largeur")
	var pad := Vector2(0.0, Seaside.MAFIA_LENGTH * 0.5 - Seaside.MAFIA_PAD)
	var ladder := Vector2(Seaside.MAFIA_BEAM * 0.25, Seaside.MAFIA_LENGTH * 0.5)
	var on_pad := 0
	var at_ladder := 0
	for s: Dictionary in BlenderModel.surfaces_of(MAFIA):
		var verts: PackedVector3Array = s["verts"]
		for i in range(0, verts.size(), 3):
			var c := (verts[i] + verts[i + 1] + verts[i + 2]) / 3.0
			var flat := Vector2(c.x, c.z)
			# Au-dessus du pont, à moins de 5 m de haut : l'hélicoptère s'y pose.
			if c.y > Seaside.MAFIA_DECK + 0.05 and c.y < Seaside.MAFIA_DECK + 5.0 \
					and flat.distance_to(pad) < Helipads.YACHT_PAD_RADIUS:
				on_pad += 1
			if c.y > Seaside.MAFIA_DECK + 0.05 and flat.distance_to(ladder) < 0.8:
				at_ladder += 1
	assert_eq(on_pad, 0, "rien sur l'hélistation")
	assert_eq(at_ladder, 0, "on monte par l'échelle de poupe")
