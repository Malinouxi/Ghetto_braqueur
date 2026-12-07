extends TestSuite

const GameStateScript := preload("res://scripts/core/game_state.gd")


func test_money_never_negative() -> void:
	var gs: Node = GameStateScript.new()
	gs.money = -50
	assert_eq(gs.money, 0)
	gs.free()


func test_spend_only_when_affordable() -> void:
	var gs: Node = GameStateScript.new()
	gs.money = 0
	gs.add_money(100)
	assert_false(gs.spend(150), "pas assez d'argent")
	assert_eq(gs.money, 100)
	assert_true(gs.spend(60))
	assert_eq(gs.money, 40)
	gs.free()


func test_a_new_game_starts_with_a_little_cash() -> void:
	var gs: Node = GameStateScript.new()
	gs.money = 999
	gs.health = 3.0
	gs.new_game()
	assert_eq(gs.money, GameStateScript.START_MONEY)
	assert_eq(gs.health, GameStateScript.MAX_HEALTH)
	assert_true(gs.money > 0 and gs.money < 100, "de quoi manger, pas plus")
	gs.free()


func test_health_stays_between_zero_and_max() -> void:
	var gs: Node = GameStateScript.new()
	gs.heal(50.0)
	assert_eq(gs.health, GameStateScript.MAX_HEALTH, "pas plus que le maximum")
	assert_false(gs.damage(30.0), "on survit")
	assert_eq(gs.health, 70.0)
	assert_true(gs.damage(500.0), "ce coup tue")
	assert_eq(gs.health, 0.0)
	assert_false(gs.damage(10.0), "on ne meurt qu'une fois")
	gs.heal(20.0)
	assert_eq(gs.health, 0.0, "on ne soigne pas un mort")
	gs.free()


func test_dying_costs_ten_percent() -> void:
	var gs: Node = GameStateScript.new()
	gs.money = 205
	gs.add_energy(30.0)
	gs.damage(1000.0)
	var lost: int = gs.revive()
	assert_eq(lost, 21, "10 % arrondis au-dessus")
	assert_eq(gs.money, 184)
	assert_eq(gs.health, GameStateScript.MAX_HEALTH)
	assert_eq(gs.energy, 0.0, "l'effet du café est passé")
	gs.free()


func test_buying_pays_and_applies_the_effects() -> void:
	var gs: Node = GameStateScript.new()
	gs.money = 5
	gs.health = 40.0
	var item := ShopItem.new()
	item.price = 4
	item.heal = 25.0
	item.energy_s = 60.0
	assert_true(gs.buy(item))
	assert_eq(gs.money, 1)
	assert_eq(gs.health, 65.0)
	assert_eq(gs.energy, 60.0)
	assert_eq(gs.sprint_bonus(), GameStateScript.ENERGY_SPRINT, "on court plus vite")
	assert_false(gs.buy(item), "plus assez d'argent")
	assert_eq(gs.health, 65.0, "rien de plus")
	gs.free()


func test_energy_wears_off() -> void:
	var gs: Node = GameStateScript.new()
	gs.add_energy(1.0)
	for i in 70:
		gs._process(1.0 / 60.0)
	assert_eq(gs.energy, 0.0)
	assert_eq(gs.sprint_bonus(), 1.0)
	gs.free()
