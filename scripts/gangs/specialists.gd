class_name Specialists
extends Node3D
## L'équipe de braquage (Acte 4, 4/6) : trois recrues spéciales, gagnées
## chacune par une mission. Ensuite, elles attendent près de la planque :
## « Recruter » les fait la suivre dans son équipe (`Squad`, deux places en
## tout), avec leur talent :
## - Concha (`CHAUFFEUSE`) prend le volant pendant qu'elle tire (`Chauffeur`) ;
## - Luz (`PIRATE`) coupe les caméras et les cabines autour d'elles
##   (`Squad.jams`) ;
## - El Mudo (`TIREUR`) : fusil à lunette, il touche de loin, surtout quand on
##   lui dit « Reste ici ».
## Une recrue abattue n'est que blessée : de retour le lendemain
## (`flags["blesse_<rôle>"]` = le jour).

const CHAUFFEUSE := &"chauffeuse"
const PIRATE := &"pirate"
const TIREUR := &"tireur"

## Par rôle : nom, mission qui la recrute, phrase d'embauche, phrase blessée,
## et sa place près de la planque (repère du lieu, −Z vers la rue).
const ROLES := {
	&"chauffeuse": {"name": "Concha", "mission": &"fredo_5", "offset": Vector3(2.6, 0.0, 0.5),
		"hire": "Concha : « Je conduis, tu tires. Et on ne mange pas dans la voiture. »",
		"hurt": "Concha est sonnée. Elle réclame un constat. Elle revient demain."},
	&"pirate": {"name": "Luz", "mission": &"chatarra_5", "offset": Vector3(4.2, 0.0, 0.5),
		"hire": "Luz : « Les caméras, c'est moi. Les cabines aussi. Les factures, c'est toi. »",
		"hurt": "Luz est hors ligne. Reconnexion prévue demain."},
	&"tireur": {"name": "El Mudo", "mission": &"leboeuf_4", "offset": Vector3(5.8, 0.0, 0.5),
		"hire": "El Mudo : « ... »",
		"hurt": "El Mudo est à terre. Il n'a rien dit. Il revient demain."},
}
const NEAR := 2.4
const SHOWN := 90.0

static var current: Specialists

var map: IslandMap
var spots := {}
var figures := {}
var _timer := 0.0


func setup(on: IslandMap) -> void:
	map = on
	var l := map.landmark("Planque (Ghetto)")
	if l.is_empty():
		return
	var base := Transform3D(Basis(Vector3.UP, float(l["yaw"])), l["position"])
	for role: StringName in ROLES:
		var p: Vector3 = base * (ROLES[role]["offset"] as Vector3)
		p.y = map.ground_at(p.x, p.z)
		spots[role] = Transform3D(base.basis, p)


func _ready() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


static func title(role: StringName) -> String:
	return ROLES[role]["name"] if ROLES.has(role) else ""


## Sa mission est faite : elle fait partie de l'équipe.
static func has(role: StringName) -> bool:
	return ROLES.has(role) and bool(GameState.flags.get("mission_%s" % ROLES[role]["mission"], false))


static func is_hurt(role: StringName) -> bool:
	return int(GameState.flags.get("blesse_%s" % role, 0)) == GameState.day


static func hurt(role: StringName) -> void:
	GameState.flags["blesse_%s" % role] = GameState.day


## Prête à venir : recrutée, en forme, et pas déjà avec elle.
static func available(role: StringName) -> bool:
	return has(role) and not is_hurt(role) and not (Squad.current and Squad.current.specialist(role))


static func look(role: StringName) -> CharacterLook:
	var l := CharacterLook.new()
	var S := CharacterLook.Slot
	match role:
		CHAUFFEUSE:
			# Chemise de la compagnie des autobus, casquette, lunettes.
			l.body = &"femme"
			l.top = &"chemise"
			l.bottom = &"pantalon"
			l.hair = &"chignon"
			l.hat = &"casquette"
			l.glasses = true
			l.height = 0.96
			l.colors[S.SKIN] = Color(0.62, 0.42, 0.3)
			l.colors[S.HAIR] = Color(0.12, 0.07, 0.05)
			l.colors[S.TOP] = Color(0.95, 0.75, 0.2)
			l.colors[S.BOTTOM] = Color(0.14, 0.18, 0.35)
			l.colors[S.SHOES] = Color(0.08, 0.07, 0.07)
			l.colors[S.HAT] = Color(0.14, 0.18, 0.35)
		PIRATE:
			# Veste violette trop grande, cheveux verts, lunettes épaisses.
			l.body = &"femme"
			l.top = &"veste"
			l.bottom = &"pantalon"
			l.hair = &"court"
			l.glasses = true
			l.earrings = true
			l.height = 0.93
			l.colors[S.SKIN] = Color(0.85, 0.66, 0.54)
			l.colors[S.HAIR] = Color(0.15, 0.75, 0.5)
			l.colors[S.TOP] = Color(0.45, 0.2, 0.65)
			l.colors[S.BOTTOM] = Color(0.12, 0.12, 0.16)
			l.colors[S.SHOES] = Color(0.95, 0.95, 0.95)
			l.colors[S.EXTRA] = Color(0.2, 0.95, 0.75)
		TIREUR:
			# Long, maigre, veste kaki, panama, moustache : il ne dit rien.
			l.top = &"veste"
			l.bottom = &"pantalon"
			l.hair = &"court"
			l.hat = &"panama"
			l.mustache = true
			l.height = 1.06
			l.colors[S.SKIN] = Color(0.66, 0.46, 0.33)
			l.colors[S.HAIR] = Color(0.2, 0.18, 0.17)
			l.colors[S.TOP] = Color(0.4, 0.4, 0.26)
			l.colors[S.BOTTOM] = Color(0.24, 0.22, 0.18)
			l.colors[S.SHOES] = Color(0.2, 0.13, 0.08)
			l.colors[S.HAT] = Color(0.3, 0.27, 0.2)
			l.colors[S.EXTRA] = Color(0.85, 0.8, 0.65)
	return l


## La recrue qui attend à portée de `at` (vide : personne).
func near(at: Vector3) -> StringName:
	for role: StringName in spots:
		var p: Vector3 = (spots[role] as Transform3D).origin
		if available(role) and Vector2(at.x - p.x, at.z - p.z).length() < NEAR and absf(at.y - p.y) < 2.0:
			return role
	return &""


## Elle rejoint l'équipe.
func hire(role: StringName) -> void:
	var squad := Squad.current
	if squad == null or not available(role):
		return
	if squad.is_full():
		EventBus.toast_requested.emit("Ton équipe est complète (%d)." % Squad.MAX)
		return
	var xf: Transform3D = spots[role]
	squad.add_specialist(role, xf.origin, xf.basis.get_euler().y)
	EventBus.toast_requested.emit(ROLES[role]["hire"])
	refresh()


func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = 0.5
		refresh()
	for role: StringName in figures:
		(figures[role] as CharacterVisual).animate(delta, 0.0)


## Dessine celles qui attendent, quand elle est dans les parages.
func refresh() -> void:
	var world := IslandWorld.current
	for role: StringName in spots:
		var xf: Transform3D = spots[role]
		var wanted_here := available(role) and is_instance_valid(world) and world.is_ready \
				and world.actor_position().distance_to(xf.origin) < SHOWN
		if wanted_here == figures.has(role):
			continue
		if not wanted_here:
			(figures[role] as Node).queue_free()
			figures.erase(role)
			continue
		var visual := CharacterVisual.new()
		visual.name = String(role)
		add_child(visual)
		visual.setup(look(role))
		visual.global_transform = xf.scaled_local(Vector3.ONE * visual.look.height)
		visual.set_pose(CharacterVisual.Pose.LEAN_WALL if role == TIREUR else CharacterVisual.Pose.NONE, true)
		visual.visibility_range_end = SHOWN
		figures[role] = visual
