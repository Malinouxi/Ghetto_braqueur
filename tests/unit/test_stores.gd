extends TestSuite
## Armureries, modifications d'armes, gilets, vêtements et incognito.

const IslandTests := preload("res://tests/unit/test_island.gd")


func test_stores_are_spread_over_the_island() -> void:
	var map := IslandTests._map()
	var armories := map.shops.filter(func(s: IslandMap.Shop) -> bool: return s.kind == ShopModel.ARMORY)
	var clothes := map.shops.filter(func(s: IslandMap.Shop) -> bool: return s.kind == ShopModel.CLOTHES)
	assert_eq(armories.size(), 5, "cinq armureries")
	assert_eq(clothes.size(), 4, "quatre boutiques de vêtements")
	for list: Array in [armories, clothes]:
		for i in list.size():
			for j in i:
				assert_true((list[i].position as Vector3).distance_to(list[j].position) > 200.0, "%s loin de %s" % [list[i].id, list[j].id])
	for s: IslandMap.Shop in armories:
		var data := ShopData.find(s.id)
		assert_eq(data.items.size(), ShopData.find(&"paco").items.size(), "%s : le stock de Paco" % s.id)
		assert_false(data.can_be_robbed(), "on ne braque pas un armurier")


func test_store_counters_can_be_reached() -> void:
	for id: StringName in [&"paco", &"flamenca"]:
		var data := ShopData.find(id)
		var built := ShopModel.build(data, 0.3, 0.0, 7)
		var body := StaticBody3D.new()
		for pair: Array in built["shapes"]:
			var cs := CollisionShape3D.new()
			cs.shape = pair[0]
			cs.transform = pair[1]
			body.add_child(cs)
		add_node(body)
		await physics_frames(2)
		var space := tree.root.world_3d.direct_space_state
		var kind := StringName(data.kind)
		var probe := PhysicsShapeQueryParameters3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.32
		capsule.height = 1.5
		probe.shape = capsule
		# De la rue à la porte, puis au comptoir, en ligne droite.
		var path: Array[Vector3] = [ShopModel.door_outside(kind), Vector3(1.5, 0, -3.8), ShopModel.buy_spot(kind)]
		for i in path.size() - 1:
			for k in 21:
				probe.transform = Transform3D(Basis.IDENTITY, path[i].lerp(path[i + 1], k / 20.0) + Vector3.UP * 0.85)
				assert_true(space.intersect_shape(probe, 1).is_empty(), "%s : le passage est libre (%d, %d)" % [id, i, k])
		for c: Dictionary in ShopModel.customer_points(kind):
			probe.transform = Transform3D(Basis.IDENTITY, (c["at"] as Vector3) + Vector3.UP * 0.85)
			assert_true(space.intersect_shape(probe, 1).is_empty(), "%s : client hors des meubles %s" % [id, c["at"]])
		body.queue_free()


func test_weapon_mods_change_a_copy() -> void:
	GameState.new_game()
	var arsenal := GameState.arsenal
	arsenal.give(&"pistolet", 100)
	var base := WeaponCatalog.find(&"pistolet")
	var clip := base.clip_size
	GameState.money = 10000
	for part: StringName in WeaponMods.parts_for(&"pistolet"):
		assert_false(WeaponMods.buy(&"pistolet", part).is_empty(), "monté : %s" % part)
		assert_eq(WeaponMods.buy(&"pistolet", part), "", "pas deux fois")
	assert_true(GameState.money < 10000, "payé")
	var w := arsenal.weapon()
	assert_eq(base.clip_size, clip, "le catalogue ne change pas")
	assert_eq(w.clip_size, clip * 3 / 2, "chargeur long")
	assert_true(w.silenced and w.noise_radius < 12.0, "silencieux")
	assert_true(w.spread_deg < base.spread_deg and w.reach > base.reach and w.reload_time < base.reload_time, "viseur, canon, poignée")
	arsenal.reload()
	assert_eq(arsenal.clip_ammo(), clip * 3 / 2, "on le remplit")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(arsenal.to_dict()))
	var other := Arsenal.new()
	other.from_dict(saved)
	assert_eq(other.mods_of(&"pistolet").size(), 5, "sauvegardé")
	assert_eq(other.weapon().clip_size, w.clip_size)
	GameState.arrest()
	assert_false(arsenal.has(&"pistolet"), "confisqué")
	arsenal.give(&"pistolet", 10)
	assert_true(arsenal.weapon().silenced, "racheté : les pièces sont toujours là")
	assert_eq(WeaponMods.buy(&"batte", WeaponMods.SIGHT), "", "pas de viseur sur une batte")
	GameState.new_game()


func test_mods_show_on_the_weapon() -> void:
	for id: StringName in WeaponMods.FITS:
		var parts := WeaponMods.parts_for(id)
		var bare := WeaponModel.mesh(id)
		var full := WeaponModel.mesh(id, parts)
		assert_true(full.surface_get_array_len(0) > bare.surface_get_array_len(0), "%s : les pièces se voient" % id)
		if parts.has(WeaponMods.BARREL):
			assert_true(WeaponModel.muzzle(id, parts).z < WeaponModel.muzzle(id).z, "la bouche recule avec le canon")


func test_silencer_is_a_quiet_crime() -> void:
	assert_true(Wanted.CRIMES.has(&"tir_silencieux"), "un délit quand même")
	assert_false(Police.HEARD.has(&"tir_silencieux"), "mais il faut l'avoir vue")


func test_vest_takes_the_bullets() -> void:
	GameState.new_game()
	var item: ShopItem = null
	for it: ShopItem in ShopData.find(&"coronel").items:
		if it.armor == 50.0:
			item = it
	assert_true(item != null, "un gilet léger en vente")
	GameState.money = 1000
	assert_true(GameState.buy(item), "acheté")
	assert_eq(GameState.armor, 50.0)
	assert_false(GameState.buy(item), "déjà un neuf sur le dos : pas payé deux fois")
	assert_eq(GameState.absorb(20.0), 5.0, "les trois quarts pour le gilet")
	assert_eq(GameState.armor, 35.0)
	assert_eq(GameState.absorb(100.0), 65.0, "usé : le reste passe")
	assert_eq(GameState.absorb(10.0), 10.0, "plus de gilet")
	GameState.armor = 70.0
	var data := SaveGame.capture(12.0)
	GameState.new_game()
	assert_eq(GameState.armor, 0.0)
	SaveGame.apply(data)
	assert_eq(GameState.armor, 70.0, "sauvegardé")
	GameState.new_game()


func test_changing_clothes_loses_the_police() -> void:
	GameState.new_game()
	GameState.money = 1000
	var wanted := GameState.wanted
	Outfits.buy_and_wear(&"docker")
	assert_eq(Outfits.current(), &"docker")
	assert_eq(GameState.money, 910, "payé une fois")
	wanted.report(&"coups_de_feu", Vector3.ZERO)
	wanted.seen = true
	Outfits.buy_and_wear(&"abuela")
	assert_true(wanted.is_wanted(), "sous leurs yeux : raté")
	wanted.seen = false
	Outfits.wear(&"docker")
	assert_true(wanted.is_wanted(), "la tenue du délit est grillée")
	Outfits.wear(&"chispa")
	assert_false(wanted.is_wanted(), "autre tenue, hors de vue : incognito")
	assert_eq(GameState.money, 850, "les siennes sont gratuites")
	GameState.day += 1
	assert_false(Outfits.is_burned(&"docker"), "le lendemain, on oublie")
	GameState.new_game()
	assert_eq(Outfits.current(), Outfits.DEFAULT)


func test_every_outfit_is_sold_and_different() -> void:
	var sold := {}
	for id: StringName in [&"trapos", &"flamenca", &"sirena", &"fortuna_mode"]:
		for item in ShopData.find(id).items:
			assert_true(Outfits.CATALOG.has(item.outfit), "tenue connue : %s" % item.outfit)
			sold[item.outfit] = true
	var looks := {}
	for id: StringName in Outfits.CATALOG:
		var l := Outfits.look(id)
		looks["%s%s%s" % [l.mesh_key(), l.colors[CharacterLook.Slot.TOP], l.colors[CharacterLook.Slot.BOTTOM]]] = true
		if id != Outfits.DEFAULT and not Outfits.GIFTS.has(id):
			assert_true(sold.has(id), "en vente : %s" % id)
	assert_eq(looks.size(), Outfits.CATALOG.size(), "toutes différentes")


func test_armory_menu_pages() -> void:
	GameState.new_game()
	var site := ShopSite.new()
	site.data = ShopData.find(&"paco")
	site.shop = IslandMap.Shop.new()
	site.shop.kind = ShopModel.ARMORY
	var menu := ShopMenu.new()
	add_node(menu)
	menu.open(site)
	var guns := menu._buttons.size()
	menu._open_page(ShopMenu.Page.ARMOR)
	assert_eq(menu._buttons.size(), 2, "deux gilets")
	menu._open_page(ShopMenu.Page.MODS)
	assert_eq(menu._buttons.size(), 0, "rien à modifier")
	GameState.arsenal.give(&"pistolet", 12)
	GameState.arsenal.give(&"pompe", 12, false)
	GameState.money = 5000
	assert_eq(menu._buttons.size(), 6, "l'arme et ses cinq pièces")
	menu._entries[1]["act"].call()
	assert_true(GameState.arsenal.has_mod(menu._modded, WeaponMods.SILENCER), "silencieux monté")
	menu._next_gun()
	assert_eq(menu._buttons.size(), 5, "le fusil à pompe : pas de silencieux")
	menu._open_page(ShopMenu.Page.ITEMS)
	assert_eq(menu._buttons.size(), guns, "retour aux armes")
	menu.close()
	assert_false(tree.paused)
	site.free()
	GameState.new_game()
