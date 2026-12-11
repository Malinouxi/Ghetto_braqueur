extends TestSuite
## Bulles d'astuces (J9).


func _tutorial() -> Tutorial:
	GameState.new_game()
	Settings.tips = true
	var t := Tutorial.new()
	add_node(t)
	return t


func test_tip_once_per_game() -> void:
	var t := _tutorial()
	t.offer(&"voler")
	assert_eq(t.current, &"voler", "montrée")
	assert_true(GameState.flags.get(Tutorial.flag(&"voler"), false), "retenue dans la partie")
	assert_false(t._text.text.is_empty())
	t._process(Tutorial.SHOW_TIME + 0.1)
	assert_eq(t.current, &"", "puis elle s'en va")
	t.offer(&"voler")
	assert_eq(t.current, &"", "une seule fois")
	GameState.new_game()
	t.offer(&"voler")
	assert_eq(t.current, &"voler", "nouvelle partie : de nouveau")


func test_tips_wait_their_turn() -> void:
	var t := _tutorial()
	t.offer(&"conduire")
	t.offer(&"etoiles")
	t.offer(&"etoiles")
	assert_eq(t.current, &"conduire")
	t.dismiss()
	t._process(Tutorial.FADE + 0.01)
	assert_eq(t.current, &"etoiles", "la suivante après")
	t._process(Tutorial.SHOW_TIME + 0.1)
	assert_eq(t.current, &"", "pas deux fois la même")


func test_triggers() -> void:
	var t := _tutorial()
	EventBus.interaction_hint_changed.emit("Voler : Sedanita")
	assert_eq(t.current, &"voler", "près d'une voiture")
	t._next()
	GameState.wanted.add_star(Vector3.ZERO)
	assert_eq(t.current, &"etoiles", "première étoile")
	GameState.wanted.clear(&"test")
	t._next()
	GameState.arsenal.give(&"pistolet", 12)
	assert_eq(t.current, &"arme", "première arme")
	t._next()
	GameState.add_money(500) if GameState.has_method(&"add_money") else GameState.money_changed.emit(500)
	assert_eq(t.current, &"argent", "de l'argent")


func test_tips_can_be_turned_off() -> void:
	var t := _tutorial()
	Settings.tips = false
	t.offer(&"carte")
	assert_eq(t.current, &"")
	assert_false(GameState.flags.get(Tutorial.flag(&"carte"), false), "pas marquée vue")
	Settings.tips = true


func test_every_tip_has_two_texts() -> void:
	for id: StringName in Tutorial.TIPS:
		var tip: Array = Tutorial.TIPS[id]
		assert_eq(tip.size(), 3, String(id))
		for text: String in tip:
			assert_false(text.is_empty(), String(id))
