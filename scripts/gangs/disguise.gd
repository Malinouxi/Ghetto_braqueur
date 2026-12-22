class_name Disguise
extends RefCounted
## Le déguisement (Acte 4, 4/6) : des gardes à qui l'on donne un code
## vestimentaire (`SiteGuards.dress_code`) laissent passer celle qui porte la
## bonne tenue. `Disguise` tient leurs soupçons (0 à 1) : ils montent quand un
## garde la voit courir, sauter ou s'attarder sous son nez, éclatent si elle
## sort une arme, et retombent quand elle marche tranquillement.

## Un garde fait attention à elle à moins de ça (m), devant lui.
const NOTICE := 13.0
const CONE := 0.2
## Soupçons par seconde : en courant, en l'air, collée à lui ; et l'oubli.
const RUNNING := 0.42
const JUMPING := 0.7
const TOO_CLOSE := 0.16
const FORGET := 0.14
const RUN_SPEED := 6.2
const PERSONAL := 1.3
const WARNINGS: Array[String] = [
	"Un garde : « Hé, la serveuse ! On ne court pas avec un plateau ! »",
	"Un garde te regarde de travers. Marche. Souris. Marche.",
	"Un garde : « Je te connais, toi... non ? »",
]

var suspicion := 0.0
var blown := false
var _warned := false
var _line := 0


## Elle porte une des tenues de `code`, et la police ne la connaît pas.
static func fits(code: Array[StringName]) -> bool:
	var id := Outfits.current()
	return code.has(id) and not Outfits.is_burned(id)


## Une image : `seen` par combien de gardes, `close` : le plus proche (m).
## Vrai quand elle vient d'être démasquée.
func step(delta: float, seen: bool, close: float, speed: float, airborne: bool, armed: bool) -> bool:
	if blown:
		return false
	var rate := -FORGET
	if seen:
		if armed:
			suspicion = 1.0
			rate = 0.0
		elif airborne:
			rate = JUMPING
		elif speed > RUN_SPEED:
			rate = RUNNING
		elif close < PERSONAL:
			rate = TOO_CLOSE
	suspicion = clampf(suspicion + rate * delta, 0.0, 1.0)
	if suspicion > 0.45 and not _warned:
		_warned = true
		EventBus.toast_requested.emit(WARNINGS[_line % WARNINGS.size()])
		_line += 1
	elif suspicion < 0.1:
		_warned = false
	if suspicion >= 1.0:
		blown = true
		return true
	return false


func reset() -> void:
	suspicion = 0.0
	blown = false
	_warned = false
