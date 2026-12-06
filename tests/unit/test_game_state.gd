extends TestSuite

const GameStateScript := preload("res://scripts/core/game_state.gd")


func test_money_never_negative() -> void:
	var gs: Node = GameStateScript.new()
	gs.money = -50
	assert_eq(gs.money, 0)
	gs.free()


func test_spend_only_when_affordable() -> void:
	var gs: Node = GameStateScript.new()
	gs.add_money(100)
	assert_false(gs.spend(150), "pas assez d'argent")
	assert_eq(gs.money, 100)
	assert_true(gs.spend(60))
	assert_eq(gs.money, 40)
	gs.free()
