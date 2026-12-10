class_name Holdup
extends RefCounted
## Le braquage express d'une boutique : la logique seule, sans scène (ShopSite
## s'en sert et applique ce qui arrive : argent, alarme, police).
##
## - Ça commence quand l'héroïne braque le caissier (arme à feu, « Viser ») :
##   il lève les mains.
## - L'intimidation (0 à 1) tient tant qu'on le vise (jusqu'à AIM_LEVEL), monte
##   d'un coup quand elle crie ou tire en l'air, et retombe vite dès qu'on
##   relâche la pression.
## - Le sac se remplit d'autant plus vite que l'intimidation est haute.
## - Sac plein : le butin est à elle (le caissier appellera la police : une
##   étoile).
## - Intimidation à zéro, ou elle s'éloigne du comptoir : il appuie sur
##   l'alarme (deux étoiles tout de suite) ; elle garde ce qu'il y a déjà dans
##   le sac.

enum State { IDLE, ACTIVE, DONE, ALARM }

## Intimidation au début du braquage.
const START := 0.45
## En le visant, l'intimidation monte (par seconde) jusqu'à AIM_LEVEL ; au-delà
## (cris, coups de feu), elle redescend doucement vers ce niveau.
const AIM_LEVEL := 0.6
const AIM_GAIN := 0.25
const AIM_SETTLE := 0.05
## Sans le viser : perdue par seconde.
const DECAY := 0.3
## Un cri (pas plus d'un par SHOUT_COOLDOWN s), un coup de feu en l'air.
const SHOUT_GAIN := 0.3
const SHOUT_COOLDOWN := 1.0
const SHOT_GAIN := 0.45
## Temps pour remplir le sac à fond d'intimidation (s) : 10 s en le visant
## seulement, 6 s en criant sans arrêt.
const FILL_TIME := 6.0
## En dessous, il lorgne le bouton d'alarme.
const NERVOUS := 0.3
## Plus loin que ça du comptoir (m) : il se croit sauvé et sonne l'alarme.
const LEAVE_RANGE := 9.0
## La visée compte encore ce temps-là (s) : Combat l'appelle à chaque image.
const AIM_MEMORY := 0.3

var state := State.IDLE
var intimidation := 0.0
## Remplissage du sac (0 à 1), et ce qu'il contient plein ($).
var bag := 0.0
var cash := 0

var _aimed := 0.0
var _shout_cd := 0.0


func start(total_cash: int) -> void:
	state = State.ACTIVE
	cash = total_cash
	intimidation = START
	bag = 0.0
	_aimed = AIM_MEMORY
	_shout_cd = 0.0


func is_active() -> bool:
	return state == State.ACTIVE


## Ce qu'il y a dans le sac en ce moment ($).
func loot() -> int:
	return floori(cash * bag)


## Elle le vise (à chaque image).
func aimed() -> void:
	_aimed = AIM_MEMORY


func is_aimed() -> bool:
	return _aimed > 0.0


## Elle crie. Faux si c'est trop tôt après le dernier cri (ça ne compte pas).
func shout() -> bool:
	if state != State.ACTIVE or _shout_cd > 0.0:
		return false
	_shout_cd = SHOUT_COOLDOWN
	intimidation = minf(intimidation + SHOUT_GAIN, 1.0)
	return true


## Un coup de feu en l'air (au-dessus de sa tête).
func warning_shot() -> void:
	if state == State.ACTIVE:
		intimidation = minf(intimidation + SHOT_GAIN, 1.0)


## Il lorgne le bouton d'alarme.
func is_nervous() -> bool:
	return state == State.ACTIVE and intimidation < NERVOUS


## Une image ; `distance` : de l'héroïne au comptoir (m). Renvoie l'état
## (DONE ou ALARM quand ça vient de se terminer).
func step(delta: float, distance: float) -> State:
	if state != State.ACTIVE:
		return state
	_shout_cd = maxf(_shout_cd - delta, 0.0)
	if _aimed > 0.0:
		_aimed -= delta
		if intimidation < AIM_LEVEL:
			intimidation = minf(intimidation + AIM_GAIN * delta, AIM_LEVEL)
		else:
			intimidation = maxf(intimidation - AIM_SETTLE * delta, AIM_LEVEL)
	else:
		intimidation = maxf(intimidation - DECAY * delta, 0.0)
	bag = minf(bag + delta * intimidation / FILL_TIME, 1.0)
	if bag >= 1.0:
		state = State.DONE
	elif intimidation <= 0.0 or distance > LEAVE_RANGE:
		state = State.ALARM
	return state


## Fin (la caisse est vide, ou on recommence plus tard).
func reset() -> void:
	state = State.IDLE
	intimidation = 0.0
	bag = 0.0
	_aimed = 0.0
