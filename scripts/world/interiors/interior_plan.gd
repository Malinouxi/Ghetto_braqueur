class_name InteriorPlan
extends RefCounted
## Plan d'un intérieur visitable (jalon « Intérieurs ») : ses pièces, sa
## porte, ses occupants, et la fonction qui le construit (InteriorKit).
## Une sous-classe par bâtiment (MairiePlan...).
##
## Repère de l'intérieur (voir InteriorKit) : on entre par le milieu du mur
## z = 0, vers +Z ; il est posé sous le bâtiment, à Interiors.DEPTH, sa porte
## sous celle du bâtiment.

## Genre du bâtiment (LandmarkModel) et nom affiché.
var kind: StringName
var title := ""
## Pièces : [nom, Rect2 (x, z), hauteur du plancher, hauteur sous plafond].
var rooms: Array = []
## Où elle apparaît en entrant, tournée vers +Z.
var entry := Vector3(0.0, 0.0, 4.2)
## Porte pour ressortir (au sol, au pied du mur z = 0).
var exit_door := Vector3(0.0, 0.0, 0.7)
## Occupants : [position, cap (rad, 0 : regarde vers −Z), pose (CharacterVisual.Pose), tenue].
var people: Array = []
## Points nommés (missions, gardes, coffre...) : nom → position.
var spots := {}
## Portes de plus (le quai du musée...) : {"name": nom, "inside": point du
## bouton dedans (repère de l'intérieur), "facing": vers où elle regarde en
## arrivant dedans, "outside": point du bouton dehors (repère du bâtiment),
## "out_facing": vers où elle regarde en ressortant (repère du bâtiment)}.
var portals: Array = []
## Gardes armés (SiteGuards) : [position, cap] dans le repère de l'intérieur.
var guards: Array = []
## Leur tenue : &"vigile", &"securite" ou &"soldat" (en alerte : on lui tire
## dessus dès qu'on la voit).
var guard_kind := &"vigile"
## Soubassement des murs (alpha 0 : aucun) et teinte des lampes.
var wainscot := Color(0.4, 0.28, 0.2, 0.0)
var lamp_tint := Color(1.0, 0.95, 0.86)
## Ce qu'on peut y faire (InteriorActions) : [identifiant, bouton, position].
var actions: Array = []
## Chanson jouée dedans (MusicSynth.SONGS, par MusicDirector), vide : aucune.
var music := &""


## Porte extérieure dans le repère du bâtiment (LandmarkModel : rue vers −Z) :
## là où l'on appuie sur « Entrer », et d'où l'on ressort.
func outside_door() -> Vector3:
	return Vector3(0.0, 0.0, ServiceModel.facade_z(kind) - 1.2)


## Où l'intérieur est accroché dans le repère du bâtiment (sa porte).
func origin_local() -> Vector3:
	return Vector3(0.0, 0.0, ServiceModel.facade_z(kind))


## Construit les murs, planchers et meubles.
func build(_kit: InteriorKit) -> void:
	pass


func add_room(room_name: String, rect: Rect2, y := 0.0, height := InteriorKit.CEILING) -> void:
	rooms.append([room_name, rect, y, height])


## Hauteurs des planchers, du bas vers le haut.
func floors() -> Array[float]:
	var out: Array[float] = []
	for r: Array in rooms:
		var y: float = r[2]
		if not out.has(y):
			out.append(y)
	out.sort()
	return out


## L'étage (index dans floors()) d'une hauteur locale.
func floor_index(y: float) -> int:
	var list := floors()
	var best := 0
	for i in list.size():
		if y >= list[i] - 0.6:
			best = i
	return best


## Nom d'un étage (index de floors()) : sous-sol, rez-de-chaussée, étage n.
func floor_name(level: int) -> String:
	var list := floors()
	if level < 0 or level >= list.size():
		return ""
	var y := list[level]
	if absf(y) < 0.5:
		return "rez-de-chaussée"
	if y < 0.0:
		return "sous-sol"
	var above := 0
	for f in list:
		if f > 0.5 and f <= y + 0.01:
			above += 1
	return "étage %d" % above


## Nom de la pièce où se trouve `p` (repère de l'intérieur), vide dehors.
func room_at(p: Vector3) -> String:
	var found := ""
	var best_y := -INF
	for r: Array in rooms:
		var rect: Rect2 = r[1]
		var y: float = r[2]
		if rect.has_point(Vector2(p.x, p.z)) and p.y >= y - 0.6 and p.y < y + float(r[3]) and y > best_y:
			found = r[0]
			best_y = y
	return found


## Emprise totale (x, z) des pièces.
func bounds() -> Rect2:
	var out := Rect2()
	var first := true
	for r: Array in rooms:
		out = (r[1] as Rect2) if first else out.merge(r[1])
		first = false
	return out
