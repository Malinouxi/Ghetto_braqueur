extends Node
## État de la partie en cours : argent, progression.
##
## Pour l'instant minimal ; la sauvegarde versionnée viendra au jalon J5.

signal money_changed(amount: int)

var money: int = 0:
	set(value):
		money = maxi(value, 0)
		money_changed.emit(money)


func add_money(amount: int) -> void:
	money += amount


func can_afford(price: int) -> bool:
	return money >= price


## Retire `price` si le joueur peut payer. Renvoie `true` si l'achat a eu lieu.
func spend(price: int) -> bool:
	if not can_afford(price):
		return false
	money -= price
	return true
