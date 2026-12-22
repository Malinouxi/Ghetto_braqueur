class_name RouletteGame
extends RefCounted
## Acte 4 (1/6) : la roulette du *Flamant Rose*, logique pure (dessinée par
## `RoulettePanel`). Roulette européenne : 0 à 36, un seul zéro ; une mise à la
## fois. La maison plafonne ses pertes : au plus DAILY_CAP $ de gain net par
## jour et par joueuse (`GameState.flags["casino"]`).

## Ordre des cases sur la roue.
const WHEEL: Array[int] = [0, 32, 15, 19, 4, 21, 2, 25, 17, 34, 6, 27, 13, 36, 11, 30, 8, 23, 10, 5, 24, 16, 33, 1, 20, 14, 31, 9, 22,
	18, 29, 7, 28, 12, 35, 3, 26]
const REDS: Array[int] = [1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36]
const STAKES: Array[int] = [10, 50, 100, 500, 1000]
const DAILY_CAP := 5000
const FLAG := "casino"

## Mises simples et douzaines : intitulé, gain pour 1 $ misé. Un numéro plein
## s'écrit &"n17" et rapporte 35 pour 1.
const BETS := {
	&"rouge": ["Rouge", 1], &"noir": ["Noir", 1],
	&"pair": ["Pair", 1], &"impair": ["Impair", 1],
	&"manque": ["1 à 18", 1], &"passe": ["19 à 36", 1],
	&"douzaine_1": ["1 à 12", 2], &"douzaine_2": ["13 à 24", 2], &"douzaine_3": ["25 à 36", 2],
}
const STRAIGHT := 35


static func is_red(n: int) -> bool:
	return REDS.has(n)


## Le numéro d'une mise pleine (−1 : une autre mise).
static func number_of(bet: StringName) -> int:
	var s := String(bet)
	if not s.begins_with("n") or not s.trim_prefix("n").is_valid_int():
		return -1
	var n := s.trim_prefix("n").to_int()
	return n if n >= 0 and n <= 36 else -1


static func is_bet(bet: StringName) -> bool:
	return BETS.has(bet) or number_of(bet) >= 0


static func label_of(bet: StringName) -> String:
	return String(BETS[bet][0]) if BETS.has(bet) else "Le %d plein" % number_of(bet)


static func payout_of(bet: StringName) -> int:
	return int(BETS[bet][1]) if BETS.has(bet) else STRAIGHT


## La bille sur `n` : la mise est-elle gagnante ? (Le zéro ne paie que lui.)
static func wins(bet: StringName, n: int) -> bool:
	var straight := number_of(bet)
	if straight >= 0:
		return straight == n
	if n == 0:
		return false
	match bet:
		&"rouge": return is_red(n)
		&"noir": return not is_red(n)
		&"pair": return n % 2 == 0
		&"impair": return n % 2 == 1
		&"manque": return n <= 18
		&"passe": return n >= 19
		&"douzaine_1": return n <= 12
		&"douzaine_2": return n > 12 and n <= 24
		&"douzaine_3": return n > 24
	return false


# --- Le plafond du jour ------------------------------------------------------------

## Gain net du jour (négatif : elle perd).
static func net_today() -> int:
	var rec: Variant = GameState.flags.get(FLAG)
	if not rec is Dictionary or int(rec.get("jour", -1)) != GameState.day:
		return 0
	return int(rec.get("net", 0))


static func _add_net(amount: int) -> void:
	GameState.flags[FLAG] = {"jour": GameState.day, "net": net_today() + amount}


## Ce qu'elle peut encore gagner aujourd'hui.
static func room_left() -> int:
	return maxi(DAILY_CAP - net_today(), 0)


## Pourquoi elle ne peut pas miser (vide : elle peut).
static func refusal(bet: StringName, stake: int) -> String:
	if not is_bet(bet):
		return "Choisis d'abord une case."
	if not STAKES.has(stake):
		return "Choisis ta mise."
	if room_left() <= 0:
		return "« La maison a assez ri pour aujourd'hui. Revenez demain. »"
	if not GameState.can_afford(stake):
		return "« %d $, mademoiselle. On ne mise pas avec un sourire. »" % stake
	return ""


## Paie la mise ; faux si elle est refusée.
static func place(bet: StringName, stake: int) -> bool:
	if not refusal(bet, stake).is_empty() or not GameState.spend(stake):
		return false
	_add_net(-stake)
	return true


## La bille s'est arrêtée sur `n` : ce qui est rendu (mise comprise), 0 si
## c'est perdu ; coupé au plafond du jour. Déjà versé.
static func settle(bet: StringName, stake: int, n: int) -> int:
	if not wins(bet, n):
		return 0
	var back := mini(stake * (payout_of(bet) + 1), room_left())
	_add_net(back)
	GameState.add_money(back)
	return back
