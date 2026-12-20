extends TestSuite
## Tuning chez Tío Fredo (Bitume 3/6) : effet de chaque pièce sur une copie
## des données, choix proposés, refus, achat à l'atelier, voiture préparée
## (physique, modèle reconnu), hydrauliques, effet en conduite.

const SEDAN := "res://data/vehicles/sedanita.tres"
const SPORTS := "res://data/vehicles/vendetta_turbo.tres"
const MOTO := "res://data/vehicles/rayo_250.tres"
const COP := "res://data/vehicles/patrulla.tres"


func cleanup() -> void:
	GameState.new_game()
	super()


func _ground() -> void:
	var body := StaticBody3D.new()
	body.set_meta(Surfaces.META_KEY, Surfaces.Type.ASPHALT)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(800, 2, 800)
	shape.shape = box
	shape.position.y = -1.0
	body.add_child(shape)
	add_node(body)


func _spawn(path: String, at := Vector3(0, 0.3, 0)) -> Vehicle:
	var v := Vehicle.create(load(path))
	v.position = at
	add_node(v)
	return v


func test_parts_change_a_copy() -> void:
	var base := load(SEDAN) as VehicleData
	var power := base.power_kw
	var t := VehicleTuning.new()
	assert_true(t.is_stock())
	t.engine = 3
	t.tires = Surfaces.Tire.OFFROAD
	t.brakes = 2
	t.suspension = VehicleTuning.SUSPENSION_SPORT
	t.armor = 2
	var d := t.apply(base)
	assert_true(d != base, "une copie")
	assert_eq(base.power_kw, power, "le .tres d'origine n'a pas bougé")
	assert_almost(d.power_kw, power * 1.4, 0.01, "moteur 3")
	assert_almost(d.top_speed_kmh, base.top_speed_kmh * 1.2, 0.01)
	assert_eq(d.tire, Surfaces.Tire.OFFROAD, "pneus")
	assert_almost(d.brake_force, base.brake_force * 1.45, 0.01, "freins")
	assert_true(d.anti_roll > base.anti_roll, "suspension sport : moins de roulis")
	assert_almost(d.armor, minf(base.armor + 0.6, VehicleTuning.MAX_ARMOR), 0.001, "blindage")
	assert_true(d.mass > base.mass, "le blindage pèse")
	t.suspension = VehicleTuning.SUSPENSION_RAISED
	assert_true(t.apply(base).suspension_rest > base.suspension_rest, "suspension rehaussée")
	assert_false(t.is_stock())


func test_next_option_and_levels() -> void:
	var base := load(SEDAN) as VehicleData
	var t := VehicleTuning.new()
	assert_eq(int(t.next_option(VehicleTuning.ENGINE, base)[0]), 1, "moteur : d'abord le niveau 1")
	t.set_level(VehicleTuning.ENGINE, 3)
	assert_true(t.next_option(VehicleTuning.ENGINE, base).is_empty(), "moteur au maximum")
	# Pneus : on fait le tour des types, en partant de ceux d'origine.
	var first := t.next_option(VehicleTuning.TIRES, base)
	assert_true(int(first[0]) != int(base.tire), "un autre type que celui d'origine")
	t.set_level(VehicleTuning.TIRES, int(first[0]))
	assert_true(int(t.next_option(VehicleTuning.TIRES, base)[0]) != int(first[0]), "puis le suivant")
	assert_eq(int(t.next_option(VehicleTuning.HYDRAULICS, base)[2]), VehicleTuning.HYDRAULICS_PRICE)
	t.set_level(VehicleTuning.HYDRAULICS, 1)
	assert_true(t.next_option(VehicleTuning.HYDRAULICS, base).is_empty(), "une seule fois")
	assert_eq(t.value(), VehicleTuning.ENGINE_PRICES[3] + VehicleTuning.TIRE_PRICE + VehicleTuning.HYDRAULICS_PRICE)
	var copy := VehicleTuning.from_dict(t.to_dict())
	assert_eq(copy.to_dict(), t.to_dict(), "aller-retour (garage)")


func test_refusals() -> void:
	assert_false(VehicleTuning.refusal(load(COP)).is_empty(), "pas la police")
	assert_false(VehicleTuning.refusal(load("res://data/vehicles/basurero.tres")).is_empty(), "pas le camion poubelle")
	assert_false(VehicleTuning.refusal(load(VehicleCatalog.BOAT_PATHS[0])).is_empty(), "pas les bateaux")
	assert_true(VehicleTuning.refusal(load(SEDAN)).is_empty(), "une berline, oui")
	var moto := load(MOTO) as VehicleData
	assert_false(VehicleTuning.part_refusal(moto, VehicleTuning.ARMOR).is_empty(), "pas de blindage sur une moto")
	assert_false(VehicleTuning.part_refusal(moto, VehicleTuning.HYDRAULICS).is_empty(), "ni d'hydrauliques")
	assert_true(VehicleTuning.part_refusal(moto, VehicleTuning.ENGINE).is_empty(), "un moteur, oui")


func test_buying_parts_at_fredo() -> void:
	GameState.new_game()
	var shop := Workshop.new()
	var v := _spawn(SPORTS)
	var base := v.data
	GameState.money = 500
	var poor := shop.tune(v, VehicleTuning.ENGINE)
	assert_false(poor[0], "trop cher")
	assert_eq(GameState.money, 500, "rien payé")
	assert_true(v.tuning == null)
	GameState.money = 10000
	var bought := shop.tune(v, VehicleTuning.ENGINE)
	assert_true(bought[0], "moteur monté")
	assert_eq(GameState.money, 10000 - VehicleTuning.ENGINE_PRICES[1], "payé")
	assert_eq(v.tuning.engine, 1)
	assert_true(v.data.power_kw > base.power_kw, "plus puissante")
	assert_true(v.model_data() == base, "on reconnaît toujours le modèle")
	assert_eq(ExportList.model_id(v.model_data()), "vendetta_turbo", "liste d'export")
	shop.tune(v, VehicleTuning.ENGINE)
	shop.tune(v, VehicleTuning.ENGINE)
	var maxed := shop.tune(v, VehicleTuning.ENGINE)
	assert_false(maxed[0], "au maximum")
	assert_eq(v.tuning.engine, 3)
	assert_true(Workshop.sale_price(v) > Workshop.sale_price(_spawn(SPORTS, Vector3(10, 0.3, 0))), "une voiture préparée se revend plus cher")
	var cop := _spawn(COP, Vector3(-10, 0.3, 0))
	assert_false(shop.tune(cop, VehicleTuning.ENGINE)[0], "pas la police")
	shop.free()


func test_retune_updates_physics() -> void:
	var v := _spawn(SEDAN)
	var mass := v.mass
	var t := VehicleTuning.new()
	t.armor = 2
	v.retune(t)
	assert_true(v.mass > mass, "masse du blindage")
	v.retune(null)
	assert_almost(v.mass, mass, 0.01, "pièces démontées")
	assert_true(v.data == v.base_data, "données d'origine")
	assert_true(v.tuning == null)


func test_tuned_engine_goes_faster() -> void:
	_ground()
	var stock := _spawn(SEDAN, Vector3(-6, 0.3, 0))
	var tuned := _spawn(SEDAN, Vector3(6, 0.3, 0))
	await physics_frames(20)
	var t := VehicleTuning.new()
	t.engine = 3
	tuned.retune(t)
	for v in [stock, tuned]:
		v.input_handbrake = false
		v.input_throttle = 1.0
	# Au démarrage, les deux patinent autant (l'adhérence limite) : la
	# différence se fait au-delà de 70 km/h, quand le moteur limite.
	await physics_frames(600)
	assert_true(tuned.speed > stock.speed + 3.0, "moteur 3 : plus vite au bout de 10 s (%.1f contre %.1f m/s)" % [tuned.speed, stock.speed])


func test_offroad_tires_grip_on_sand() -> void:
	assert_true(Surfaces.grip(Surfaces.Type.SAND, Surfaces.Tire.OFFROAD) > Surfaces.grip(Surfaces.Type.SAND, Surfaces.Tire.SPORT),
			"tout-terrain : mieux sur le sable")
	assert_true(Surfaces.grip(Surfaces.Type.ASPHALT, Surfaces.Tire.SPORT) > Surfaces.grip(Surfaces.Type.ASPHALT, Surfaces.Tire.OFFROAD),
			"sport : mieux sur l'asphalte")


func test_hydraulics_hop() -> void:
	_ground()
	var v := _spawn(SEDAN)
	await physics_frames(40)
	assert_false(v.hop(), "sans hydrauliques : rien")
	var t := VehicleTuning.new()
	t.hydraulics = true
	v.retune(t)
	assert_true(v.hop(), "¡ hop !")
	await physics_frames(2)
	assert_true(v.linear_velocity.y > 1.0, "la caisse monte (%.2f m/s)" % v.linear_velocity.y)
	assert_false(v.hop(), "pas deux de suite")
	await physics_frames(60)
	assert_true(v.hop(), "encore, une fois retombée")


func test_part_button_texts() -> void:
	var v := _spawn(SEDAN)
	assert_true(WorkshopMenu.part_text(v, VehicleTuning.ENGINE).begins_with("MOTEUR (0/3)"))
	assert_true(WorkshopMenu.part_text(v, VehicleTuning.ENGINE).contains("800 $"))
	var t := VehicleTuning.new()
	t.engine = 3
	v.retune(t)
	assert_true(WorkshopMenu.part_text(v, VehicleTuning.ENGINE).contains("au maximum"))
	var moto := _spawn(MOTO, Vector3(5, 0.3, 0))
	assert_true(WorkshopMenu.part_text(moto, VehicleTuning.ARMOR).contains("pas sur ce véhicule"))
