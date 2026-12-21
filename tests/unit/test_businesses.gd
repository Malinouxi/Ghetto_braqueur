extends TestSuite
## Les Affaires (1/6) : business à vendre sur l'île, achat, caisse qui se
## remplit par jour jusqu'au plafond et qu'on vide sur place, avantages
## (Fredo, receleur, cubano, alibi), sauvegarde, carte.

const IslandTests := preload("res://tests/unit/test_island.gd")
const SPORTS := "res://data/vehicles/vendetta_turbo.tres"


func cleanup() -> void:
	SaveGame.erase()
	GameState.new_game()
	super()


func _owned(id: StringName, cash := 0) -> BusinessData:
	var b := Businesses.find(id)
	Businesses._records()[String(id)] = {"jour": GameState.day, "caisse": cash}
	return b


func test_every_business_has_its_building() -> void:
	var map := IslandTests._map()
	var list := Businesses.data_list()
	assert_eq(list.size(), Businesses.PATHS.size(), "toutes les fiches se chargent")
	var ids := {}
	for b in list:
		assert_false(ids.has(b.id), "identifiant unique : %s" % b.id)
		ids[b.id] = true
		assert_true(b.price > 0 and b.income > 0 and b.cap_days >= 1, "%s : prix et rapport" % b.id)
		assert_true(b.income * 10 < b.price, "%s : remboursé en plus de dix jours" % b.id)
		var found: IslandMap.Service = null
		for svc in map.services:
			if svc.kind == b.building:
				found = svc
				break
		assert_true(found != null, "%s : son bâtiment est sur l'île" % b.id)
		if found == null:
			continue
		# Le comptoir est dans la cour, devant la façade, sur la terre ferme.
		var local := LandmarkModel.counter_local(found.kind)
		assert_true(local.z < LandmarkModel.facade_z(found.kind), "%s : devant la façade" % b.id)
		assert_true(absf(local.x) < LandmarkModel.size_of(found.kind).x * 0.5, "%s : dans l'emprise" % b.id)
		var at := found.transform() * local
		assert_true(map.is_land(at.x, at.z), "%s : sur la terre ferme" % b.id)
		if b.building != LandmarkModel.GARAGE:
			assert_false(found.name.is_empty(), "%s : un lieu du GPS" % b.id)
			assert_true(not map.landmark(found.name).is_empty(), "%s : on peut s'y rendre" % b.id)


## L'arcade et le vidéo-club sont dans leur rue.
func test_arcade_and_videoclub_on_their_street() -> void:
	var map := IslandTests._map()
	for pair: Array in [[LandmarkModel.ARCADE, "Rue de l'Arcade"], [LandmarkModel.VIDEOCLUB, "Rue du Vidéo-Club"]]:
		var svc: IslandMap.Service = null
		for s in map.services:
			if s.kind == pair[0]:
				svc = s
		assert_true(svc != null, "%s placé" % pair[0])
		if svc == null:
			continue
		var best := INF
		var best_name := ""
		for road in map.roads:
			for p in road.points:
				var d := Vector2(p.x - svc.exit.x, p.z - svc.exit.z).length()
				if d < best:
					best = d
					best_name = road.name
		assert_eq(best_name, pair[1], "%s devant sa rue" % pair[0])


func test_buying() -> void:
	GameState.new_game()
	var b := Businesses.find(&"arcade")
	GameState.money = b.price - 1
	assert_false(Businesses.buy(b)[0], "trop pauvre")
	assert_true(Businesses.buy_refusal(b).contains("%d $" % b.price), "le prix dans le refus")
	assert_false(Businesses.owns(b.id))
	assert_eq(GameState.money, b.price - 1, "rien payé")
	GameState.money = b.price + 50
	GameState.wanted.add_star(Vector3.ZERO)
	assert_false(Businesses.buy(b)[0], "pas recherchée")
	GameState.wanted.clear(&"debug")
	assert_true(Businesses.hint_for(b).begins_with("Acheter"), "le bouton propose l'achat")
	var done := Businesses.buy(b)
	assert_true(done[0], "acheté")
	assert_eq(done[1], b.sold_line, "la réplique de l'ancien patron")
	assert_eq(GameState.money, 50, "payé")
	assert_true(Businesses.owns(b.id))
	assert_eq(Businesses.cash_in(b.id), 0, "caisse vide le jour de l'achat")
	assert_false(Businesses.buy(b)[0], "pas deux fois")
	# (L'arcade a ses bornes, même caisse vide : Cabines 6/6.)
	var idle := Businesses.ARCADE_HINT if b.id == Businesses.ARCADE else ""
	assert_eq(Businesses.hint_for(b), idle, "rien à faire tant que la caisse est vide")


## La caisse se remplit chaque nouveau jour (jours sautés compris), jusqu'au
## plafond, et ne se vide que si elle vient.
func test_cash_fills_up_to_the_cap() -> void:
	GameState.new_game()
	GameState.day = 4
	var b := _owned(&"videoclub")
	assert_eq(Businesses.accrue(), 0, "rien le jour même")
	GameState.day = 5
	assert_eq(Businesses.accrue(), b.income, "le lendemain, un jour de rapport")
	assert_eq(Businesses.accrue(), 0, "une fois par jour")
	assert_eq(Businesses.cash_in(b.id), b.income)
	GameState.day = 6
	Businesses.accrue()
	assert_eq(Businesses.cash_in(b.id), 2 * b.income, "elle ne vient pas : ça s'accumule")
	GameState.day = 15
	Businesses.accrue()
	assert_eq(Businesses.cash_in(b.id), b.cap_days * b.income, "plafond")
	assert_eq(Businesses.hint_for(b), "Vider la caisse : %d $" % (b.cap_days * b.income))
	var money := GameState.money
	assert_eq(Businesses.collect(b), b.cap_days * b.income, "vidée")
	assert_eq(GameState.money, money + b.cap_days * b.income, "dans sa poche")
	assert_eq(Businesses.collect(b), 0, "plus rien")
	assert_eq(Businesses.collect(Businesses.find(&"arcade")), 0, "pas à elle : rien")
	GameState.day = 16
	Businesses.accrue()
	assert_eq(Businesses.cash_in(b.id), b.income, "ça repart")


## Le port garde son versement automatique : ses drapeaux ne bougent pas.
func test_port_is_left_alone() -> void:
	GameState.new_game()
	GameState.day = 3
	GameState.flags[PortBusiness.OWNER_FLAG] = true
	GameState.flags[PortBusiness.PAID_FLAG] = 2
	_owned(&"arcade")
	GameState.day = 4
	Businesses.accrue()
	assert_eq(int(GameState.flags[PortBusiness.PAID_FLAG]), 2, "le port n'est pas compté ici")
	assert_false(Businesses.owns(&"port"))


func test_fredo_discount() -> void:
	GameState.new_game()
	assert_eq(Businesses.tuning_price(1000), 1000, "plein tarif")
	_owned(&"fredo")
	assert_eq(Businesses.tuning_price(1000), 800, "associée : −20 %")
	# À l'atelier, sur une vraie voiture.
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 2, 100)
	shape.shape = box
	shape.position.y = -1.0
	ground.add_child(shape)
	add_node(ground)
	var v := Vehicle.create(load(SPORTS))
	v.position = Vector3(0, 0.3, 0)
	add_node(v)
	var shop := Workshop.new()
	GameState.money = 10000
	assert_true(shop.tune(v, VehicleTuning.ENGINE)[0], "moteur monté")
	assert_eq(GameState.money, 10000 - roundi(VehicleTuning.ENGINE_PRICES[1] * 0.8), "payé avec la remise")
	assert_true(WorkshopMenu.part_text(v, VehicleTuning.ENGINE).contains("%d $" % roundi(VehicleTuning.ENGINE_PRICES[2] * 0.8)), "le menu affiche le prix remisé")
	shop.free()


func test_videoclub_launders() -> void:
	GameState.new_game()
	var step := StepFence.new()
	assert_almost(step.rate(), 0.3, 0.001, "30 % sans le vidéo-club")
	_owned(&"videoclub")
	assert_almost(step.rate(), 0.2, 0.001, "20 % avec")


func test_free_cubano() -> void:
	GameState.new_game()
	var b := Businesses.find(&"foodtruck")
	GameState.health = 30.0
	assert_false(Businesses.perk_ready(b), "pas à elle : pas de cubano gratuit")
	_owned(&"foodtruck", 250)
	assert_eq(Businesses.hint_for(b), "Manger un cubano (gratuit)", "blessée : le cubano d'abord")
	assert_false(Businesses.act(b).is_empty())
	assert_almost(GameState.health, GameState.MAX_HEALTH, 0.01, "soin complet")
	assert_eq(Businesses.cash_in(b.id), 250, "la caisse n'a pas bougé")
	assert_eq(Businesses.hint_for(b), "Vider la caisse : 250 $", "en forme : la caisse")


func test_saturno_alibi() -> void:
	GameState.new_game()
	GameState.day = 2
	var b := _owned(&"saturno")
	var w := GameState.wanted
	assert_false(Businesses.perk_ready(b), "pas recherchée : pas d'alibi")
	for i in 3:
		w.add_star(Vector3.ZERO)
	w.report(&"coups_de_feu", Vector3.ZERO)
	var stars := w.stars
	assert_true(stars >= 3)
	w.seen = true
	assert_false(Businesses.perk_ready(b), "pas sous les yeux de la police")
	w.seen = false
	assert_true(Businesses.hint_for(b).begins_with("Alibi"))
	Businesses.act(b)
	assert_eq(w.stars, stars - 1, "une étoile de moins")
	await physics_frames(2)
	w.step(0.1, Vector3(5000, 0, 5000))
	assert_eq(w.stars, stars - 1, "elle ne remonte pas toute seule")
	assert_false(Businesses.perk_ready(b), "une fois par jour")
	GameState.day = 3
	assert_true(Businesses.perk_ready(b), "le lendemain, encore")
	# À une étoile, l'alibi efface tout.
	w.clear(&"debug")
	w.add_star(Vector3.ZERO)
	Businesses.use_perk(b)
	assert_false(w.is_wanted(), "plus recherchée")


func test_saved_and_loaded() -> void:
	GameState.new_game()
	GameState.day = 7
	_owned(&"arcade", 400)
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.capture(12.0)))
	GameState.new_game()
	assert_false(Businesses.owns(&"arcade"))
	SaveGame.apply(data)
	assert_true(Businesses.owns(&"arcade"), "relu")
	assert_eq(Businesses.cash_in(&"arcade"), 400, "la caisse aussi")
	GameState.day = 8
	Businesses.accrue()
	assert_eq(Businesses.cash_in(&"arcade"), 800, "et elle se remplit encore (nombres du JSON)")


## Le nœud de l'île : un comptoir par business, son panneau, le bon devant elle.
func test_counters_and_signs() -> void:
	GameState.new_game()
	var map := IslandTests._map()
	var node := Businesses.new()
	node.setup(map)
	add_node(node)
	node.set_physics_process(false)
	assert_eq(Businesses.current, node)
	for b in node.list:
		var at: Vector3 = node.counters[b.id]
		assert_true(at != Vector3.INF, "%s : un comptoir" % b.id)
		assert_eq(node.near(at + Vector3(1.0, 0.5, 0.0)), b, "%s : devant son comptoir" % b.id)
		assert_eq(node.near(at + Vector3(6.0, 0.0, 0.0)), null, "%s : pas à 6 m" % b.id)
	var arcade := Businesses.find(&"arcade")
	var label := node.get_node("Panneau_arcade") as Label3D
	assert_true(label.text.begins_with("SE VENDE"), "à vendre")
	GameState.money = arcade.price
	Businesses.buy(arcade)
	assert_eq(label.text, "¡ DE LA CHISPA !", "le néon passe au rose")
	assert_eq(label.modulate, Businesses.PINK)
	GameState.day += 1
	node._physics_process(2.0)
	assert_eq(Businesses.cash_in(arcade.id), arcade.income, "le nœud remplit les caisses")


## Retours (3/5) : la borne du trottoir de l'arcade, 1 $ la partie, gratuite
## quand la salle est à elle.
func test_sidewalk_cabinet() -> void:
	GameState.new_game()
	var map := IslandTests._map()
	var node := Businesses.new()
	node.setup(map)
	add_node(node)
	node.set_physics_process(false)
	var panel := ArcadePanel.new()
	add_node(panel)
	assert_true(node.cabinet_at != Vector3.INF, "la borne est placée")
	assert_true(node.near_cabinet(node.cabinet_at + Vector3(0.5, 0.5, 0.0)), "devant la borne")
	assert_false(node.near_cabinet(node.counters[Businesses.ARCADE]), "le comptoir est ailleurs")
	assert_eq(node.near(node.cabinet_at), null, "pas le comptoir (achat) depuis la borne")
	# Sans le sou.
	GameState.money = 0
	assert_eq(Businesses.cabinet_hint(), Businesses.CABINET_HINT % 1)
	assert_false(Businesses.play_cabinet().is_empty(), "refusée sans un dollar")
	assert_false(panel.visible, "pas de panneau")
	# Un dollar : une partie.
	GameState.money = 3
	assert_eq(Businesses.play_cabinet(), "")
	assert_true(panel.visible, "les jeux s'ouvrent")
	assert_eq(panel.price, 1)
	panel.start(&"mouettes")
	assert_eq(GameState.money, 2, "la pièce est payée au lancement")
	assert_eq(panel.game_id, &"mouettes")
	panel.close()
	GameState.money = 0
	panel.open(1)
	panel.start(&"racer")
	assert_eq(panel.game_id, &"", "pas de partie sans pièce")
	panel.close()
	# La salle est à elle : gratuit.
	GameState.money = Businesses.find(Businesses.ARCADE).price
	Businesses.buy(Businesses.find(Businesses.ARCADE))
	assert_eq(Businesses.cabinet_hint(), Businesses.CABINET_FREE_HINT)
	assert_eq(Businesses.play_cabinet(), "")
	assert_eq(panel.price, 0)
	panel.start(&"racer")
	assert_eq(GameState.money, 0, "gratuit")
	assert_eq(panel.game_id, &"racer")
	panel.close()
