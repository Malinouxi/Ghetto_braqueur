class_name SiteGuards
extends GangCrew
## Vigiles armés d'un site (port, aérodrome : postes posés par Docks ; villas
## des Hauts : sécurité privée, postes posés par Villas). Chacun
## reste à son poste et toise l'héroïne quand elle passe. Ils sortent le
## pistolet si elle s'approche arme à la main en vue, tire près de l'un d'eux,
## en touche un ou commet un délit sous leur nez. Ils se calment quand elle est
## loin, arrêtée ou morte, ou quand ils ne l'ont plus vue depuis un moment ;
## les morts sont remplacés quand elle n'est plus dans les parages.

## Arme à la main, elle ne doit pas s'approcher plus près (m).
const ARMED_RANGE := 12.0
## Un délit (ou un coup de feu) à moins de ça d'un vigile : il intervient (m).
const ALERT_RANGE := 35.0
## Calmes quand elle est à plus de ça du poste le plus proche (m), ou après
## tant de secondes sans la voir.
const CALM_RANGE := 120.0
const CALM_AFTER := 25.0
## Plus loin que ça de tous les postes, ils ne font rien (m).
const IDLE_RANGE := 260.0
## Un vigile mort est remplacé quand elle est à plus de ça de son poste (m).
const REPLACE_RANGE := 160.0
## Soldats (`strict`) : vue dans l'enceinte à moins de ça, ils tirent (m).
const STRICT_RANGE := 24.0

const SHIRT := Color(0.55, 0.66, 0.8)
const NAVY := Color(0.1, 0.13, 0.25)
## Sécurité privée des Hauts : chemise sable, pantalon noir, lunettes noires.
const SAND_SHIRT := Color(0.82, 0.72, 0.5)
const BLACK := Color(0.06, 0.06, 0.07)

## Tenue : &"vigile" (port, aérodrome), &"securite" (villas), &"contrebandier"
## (îlot) ou &"soldat" (base militaire).
var uniform := &"vigile"
## Rayon des cent pas autour du poste (m) : petit devant un portail.
var pace := 1.2
var posts: Array[Vector3] = []
var headings: Array[float] = []
## Temps depuis qu'un vigile l'a vue pour la dernière fois (s).
var unseen := 0.0
## Zone interdite (soldats de la base) : vue dedans à moins de STRICT_RANGE,
## elle se fait tirer dessus, armée ou non. `zone_half` nul : partout.
var strict := false
var zone := Transform3D.IDENTITY
var zone_half := Vector2.ZERO
## Code vestimentaire (Acte 4, 4/6) : dans une de ces tenues, elle passe,
## tant que `disguise` tient. Vide : ils ne regardent pas ses habits.
var dress_code: Array[StringName] = []
var disguise := Disguise.new()
var _near := false


func _ready() -> void:
	super._ready()
	EventBus.crime_committed.connect(_on_crime)


## Les vigiles d'un site, un par poste ; `yaws` : vers où chacun regarde
## (au hasard sinon).
static func create_site(world: IslandWorld, site_name: String, points: Array, yaws: Array = [],
		kind := &"vigile") -> SiteGuards:
	var guards := SiteGuards.new()
	guards.name = site_name
	guards.uniform = kind
	if kind == &"soldat":
		guards.kill_text = "Abattue par l'armée. Le rapport parlera d'un « exercice »."
		guards.strict = true
		guards.pace = 0.8
	elif kind == &"smoking":
		guards.kill_text = "Abattue par des hommes en smoking. Au moins, c'était habillé."
		guards.dress_code = [&"serveuse"]
		guards.pace = 0.5
	elif kind == &"securite":
		guards.kill_text = "Abattue par la sécurité privée des Hauts. Ici, même les balles ont un code d'accès."
		guards.pace = 0.4
	elif kind == &"contrebandier":
		guards.kill_text = "Abattue par les contrebandiers de l'îlot. Les mouettes, elles, n'ont rien vu."
	else:
		guards.kill_text = "Abattue par les vigiles. Le salaire minimum, mais la gâchette facile."
	if world:
		guards.map = world.map
		guards.pedestrians = world.pedestrians
	for i in points.size():
		guards.posts.append(points[i])
		guards.headings.append(float(yaws[i]) if i < yaws.size() else guards._rng.randf() * TAU)
	return guards


## Uniforme des vigiles : chemisette bleu ciel, pantalon et casquette bleu
## marine. Sécurité privée : chemise sable, pantalon noir, lunettes noires.
## Contrebandiers (Islet) : débardeur ou chemise à fleurs, short.
## Tenues de guard_look (les autres sont des styles de CharacterLook.random).
const UNIFORMS: Array[StringName] = [&"vigile", &"securite", &"contrebandier", &"soldat", &"smoking"]
## Treillis des soldats de la base militaire.
const OLIVE := Color(0.33, 0.38, 0.24)


static func guard_look(rng: RandomNumberGenerator, kind := &"vigile") -> CharacterLook:
	var l := CharacterLook.random(&"default", rng)
	var S := CharacterLook.Slot
	l.body = &"costaud" if rng.randf() < (0.4 if kind == &"vigile" else 0.7) else &"homme"
	l.top = &"chemise"
	l.bottom = &"pantalon"
	l.chain = false
	l.colors[S.SHOES] = BLACK
	if kind == &"contrebandier":
		# Contrebandiers : débardeur ou chemise à fleurs, short, casquette.
		l.top = &"debardeur" if rng.randf() < 0.5 else &"hawai"
		l.bottom = &"short" if rng.randf() < 0.6 else &"pantalon"
		l.hat = &"casquette" if rng.randf() < 0.5 else &""
		l.glasses = rng.randf() < 0.6
		l.chain = rng.randf() < 0.5
		l.colors[S.TOP] = Color(0.12, 0.12, 0.13) if l.top == &"debardeur" else Color(0.85, 0.3, 0.15)
		l.colors[S.BOTTOM] = Color(0.35, 0.3, 0.22)
		l.colors[S.HAT] = Color(0.2, 0.25, 0.15)
		return l
	if kind == &"smoking":
		# Les gorilles de Don Fortuna un soir de fête : smoking noir, plastron
		# blanc, lunettes noires.
		l.body = &"costaud"
		l.top = &"veste"
		l.glasses = true
		if l.hair in [&"long", &"permanente", &"afro", &"mulet"]:
			l.hair = &"court"
		l.colors[S.TOP] = Color(0.07, 0.07, 0.09)
		l.colors[S.BOTTOM] = BLACK
		l.colors[S.EXTRA] = Color(0.96, 0.96, 0.95)
		return l
	if kind == &"soldat":
		# Soldats de la base Punta Pólvora : treillis olive, casquette, moustache.
		l.hat = &"casquette"
		l.glasses = rng.randf() < 0.25
		l.mustache = rng.randf() < 0.5
		if l.hair in [&"long", &"permanente", &"afro", &"mulet"]:
			l.hair = &"court"
		l.colors[S.TOP] = OLIVE
		l.colors[S.BOTTOM] = OLIVE.darkened(0.2)
		l.colors[S.HAT] = OLIVE.darkened(0.1)
		return l
	if kind == &"securite":
		l.hat = &"" if rng.randf() < 0.6 else &"casquette"
		l.glasses = true
		l.colors[S.TOP] = SAND_SHIRT
		l.colors[S.BOTTOM] = BLACK
		l.colors[S.HAT] = BLACK
		return l
	l.hat = &"casquette"
	l.glasses = rng.randf() < 0.4
	l.colors[S.TOP] = SHIRT
	l.colors[S.BOTTOM] = NAVY
	l.colors[S.HAT] = NAVY
	return l


## Place un vigile à chaque poste (au chargement).
func spawn_posts() -> void:
	for i in posts.size():
		members.append(_new_guard(i))


func _new_guard(i: int) -> Gangster:
	var g := Gangster.new()
	g.name = "Vigile%d" % i
	add_child(g)
	g.setup(self, guard_look(_rng, uniform), posts[i], headings[i])
	g.pace_radius = pace
	return g


## Distance de `p` au poste le plus proche (m, à plat).
func distance_to_posts(p: Vector3) -> float:
	var best := INF
	for q in posts:
		best = minf(best, Vector2(p.x - q.x, p.z - q.z).length())
	return best


func _physics_process(delta: float) -> void:
	var p := _heroine_now()
	_near = distance_to_posts(p) < IDLE_RANGE
	if not _near and not hostile:
		_replace_dead(p)
		return
	super._physics_process(delta)
	if not dress_code.is_empty():
		_watch_disguise(delta)
	if hostile:
		unseen = 0.0 if _any_sees() else unseen + delta
		var gone := _player == null or _player.is_dead() or _player.is_arrested()
		if gone or unseen > CALM_AFTER or distance_to_posts(p) > CALM_RANGE:
			calm()
	else:
		_replace_dead(p)


## Où est l'héroïne (ou sa voiture) en ce moment.
func _heroine_now() -> Vector3:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Player
	if _player == null:
		return Vector3.INF
	return _player.vehicle.global_position if _player.vehicle else _player.global_position


func _any_sees() -> bool:
	for g in members:
		if is_instance_valid(g) and g.alive and g.sees:
			return true
	return false


## Arme à la main : ils ne la laissent pas approcher (plus de provocation sinon).
func _update_sight() -> void:
	aggro_range = ARMED_RANGE if _armed() else 0.0
	if strict and in_zone(_heroine):
		aggro_range = STRICT_RANGE
	if is_fooled():
		aggro_range = 0.0
	super._update_sight()


## Ils la prennent pour une employée.
func is_fooled() -> bool:
	return not dress_code.is_empty() and not disguise.blown and not hostile and Disguise.fits(dress_code)


## Leurs soupçons, tant qu'elle est déguisée à portée de vue.
func _watch_disguise(delta: float) -> void:
	if _player == null or not is_fooled():
		return
	var her := _player.global_position
	var seen := false
	var close := INF
	for g in members:
		if not is_instance_valid(g) or not g.alive or not g.sees:
			continue
		var to := her - g.global_position
		var d := Vector2(to.x, to.z).length()
		if d > Disguise.NOTICE:
			continue
		var forward := -g.global_basis.z
		if d > 1.5 and Vector3(forward.x, 0, forward.z).normalized().dot(Vector3(to.x, 0, to.z) / d) < Disguise.CONE:
			continue
		seen = true
		close = minf(close, d)
	var v := _player.velocity
	var in_air := _player.vehicle == null and not _player.is_swimming() and not _player.is_climbing() and not _player.is_on_floor()
	if disguise.step(delta, seen, close, Vector2(v.x, v.z).length(), in_air, _armed()):
		EventBus.toast_requested.emit("Démasquée ! « C'est la Chispa ! »")
		provoke()


## `p` est dans la zone interdite (partout si elle n'a pas de taille).
func in_zone(p: Vector3) -> bool:
	if zone_half == Vector2.ZERO:
		return true
	var local := zone.affine_inverse() * p
	return absf(local.x) < zone_half.x and absf(local.z) < zone_half.y


## Remplace tout de suite les morts et calme tout le monde (elle revient
## dans un intérieur : la relève a eu lieu).
func refresh() -> void:
	calm()
	for i in mini(members.size(), posts.size()):
		var g := members[i]
		if is_instance_valid(g) and g.alive:
			continue
		if is_instance_valid(g):
			g.queue_free()
		members[i] = _new_guard(i)


func _armed() -> bool:
	if _player == null or _player.vehicle != null or _player.combat == null:
		return false
	var w := _player.combat.weapon()
	return w != null and w.is_gun()


func calm() -> void:
	hostile = false
	disguise.reset()
	unseen = 0.0
	for g in members:
		if is_instance_valid(g):
			g.calm()


## Les morts (loin d'elle) sont remplacés par un collègue tout neuf.
func _replace_dead(heroine: Vector3) -> void:
	for i in mini(members.size(), posts.size()):
		var g := members[i]
		if is_instance_valid(g) and g.alive:
			continue
		if Vector2(heroine.x - posts[i].x, heroine.z - posts[i].z).length() < REPLACE_RANGE:
			continue
		if is_instance_valid(g):
			g.queue_free()
		members[i] = _new_guard(i)


## Un coup de feu de l'héroïne près d'un poste.
func _on_stimulus(kind: StringName, at: Vector3, _radius: float, source: Node) -> void:
	if kind == &"coup_de_feu" and source is Player and _near_guard(at):
		provoke()


## Un délit de l'héroïne près d'un vigile.
func _on_crime(_kind: StringName, at: Vector3, _severity: int, offender: Node) -> void:
	if offender is Player and _near_guard(at):
		provoke()


func _near_guard(at: Vector3) -> bool:
	for g in members:
		if is_instance_valid(g) and g.alive and g.global_position.distance_to(at) < ALERT_RANGE:
			return true
	return false
