extends TestSuite
## Enseignes qui tiennent dans leur façade (Retours 1/5).

const IslandTests := preload("res://tests/unit/test_island.gd")


func test_sign_fit_measures_the_real_text() -> void:
	var wide := SignFit.text_width("WWWWWW", 96, 10)
	var narrow := SignFit.text_width("IIIIII", 96, 10)
	assert_true(wide > narrow * 1.5, "les lettres larges comptent plus (%d / %d)" % [wide, narrow])
	assert_almost(SignFit.text_width("AB\nABCD", 64, 0), SignFit.text_width("ABCD", 64, 0), 0.01, "la ligne la plus longue")
	var px := SignFit.pixel_size("GAS FLAMINGO", 96, 10, 6.6, 0.0095)
	assert_true(SignFit.text_width("GAS FLAMINGO", 96, 10) * px <= 6.6 + 1e-4, "réduite pour tenir")
	assert_eq(SignFit.pixel_size("A", 96, 10, 6.6, 0.0095), 0.0095, "un texte court garde sa taille")


func test_storefront_and_shop_signs_fit() -> void:
	var map := IslandTests._map()
	for sf in map.storefronts:
		var board := minf(sf.width - 0.6, 5.5)
		var px := SignFit.pixel_size(sf.name, 64, 10, board - 0.3, 0.0065)
		assert_true(SignFit.text_width(sf.name, 64, 10) * px <= board, "vitrine « %s »" % sf.name)
	var dir := DirAccess.open("res://data/shops")
	for file in dir.get_files():
		if not file.ends_with(".tres"):
			continue
		var d: ShopData = load("res://data/shops/" + file)
		var px := SignFit.pixel_size(d.sign_text, 96, 10, ShopSite.SIGN_WIDTH, 0.0095)
		assert_true(SignFit.text_width(d.sign_text, 96, 10) * px <= ShopSite.SIGN_WIDTH + 1e-4, "magasin « %s »" % d.sign_text)
		px = SignFit.pixel_size(d.sign_text, 64, 10, ShopSite.STAND_SIGN_WIDTH, 0.0055)
		assert_true(SignFit.text_width(d.sign_text, 64, 10) * px <= ShopSite.STAND_SIGN_WIDTH + 1e-4, "stand « %s »" % d.sign_text)


func test_business_signs_stay_on_their_facade() -> void:
	GameState.new_game()
	var map := IslandTests._map()
	var node := Businesses.new()
	node.setup(map)
	add_node(node)
	node.set_physics_process(false)
	for b in node.list:
		var label := node.get_node("Panneau_%s" % b.id) as Label3D
		assert_eq(label.billboard, BaseMaterial3D.BILLBOARD_DISABLED, "%s : à plat, il ne tourne plus dans les murs" % b.id)
		assert_true(SignFit.width_of(label) <= Businesses.SIGN_WIDTH + 1e-3, "%s : « %s » tient" % [b.id, label.text])
		for svc in map.services:
			if svc.kind != b.building:
				continue
			var local := svc.transform().affine_inverse() * label.global_position
			var half := LandmarkModel.size_of(svc.kind).x * 0.5
			assert_true(absf(local.x) + SignFit.width_of(label) * 0.5 <= half, "%s : dans la largeur de la façade" % b.id)
			# Face à la rue : le Label3D se lit depuis +Z, tourné vers le −Z du bâtiment.
			var facing := label.global_transform.basis.z
			assert_true(facing.dot(-svc.transform().basis.z) > 0.99, "%s : face à la rue" % b.id)
			break
	# Acheté : le texte change, il tient toujours.
	GameState.money = 100000
	for b in node.list:
		Businesses.buy(b)
		var label := node.get_node("Panneau_%s" % b.id) as Label3D
		assert_true(SignFit.width_of(label) <= Businesses.SIGN_WIDTH + 1e-3, "%s acheté : tient" % b.id)
