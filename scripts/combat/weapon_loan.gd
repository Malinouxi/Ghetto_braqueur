class_name WeaponLoan
extends Node
## Une arme prêtée le temps d'une étape de mission (« Le signe » : le
## lance-flammes du Prophète, Cabines 4/6). Nœud posé avec la mission
## (`MissionRun.add_prop`) : quand il quitte l'arbre (mission finie, ratée,
## abandonnée ou reprise), l'arme est rendue (Arsenal.take_back).

var loan := {}
var returned := false


static func lend(weapon: StringName, ammo: int) -> WeaponLoan:
	var node := WeaponLoan.new()
	node.name = "Pret_%s" % weapon
	node.loan = GameState.arsenal.lend(weapon, ammo)
	return node


func give_back() -> void:
	if returned:
		return
	returned = true
	GameState.arsenal.take_back(loan)


func _exit_tree() -> void:
	give_back()
