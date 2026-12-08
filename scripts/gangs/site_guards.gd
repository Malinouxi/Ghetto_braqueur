class_name SiteGuards
extends GangCrew
## Vigiles armés d'un site (port, aérodrome : postes posés par Docks). Chacun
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

const SHIRT := Color(0.55, 0.66, 0.8)
const NAVY := Color(0.1, 0.13, 0.25)

var posts: Array[Vector3] = []
var headings: Array[float] = []
## Temps depuis qu'un vigile l'a vue pour la dernière fois (s).
var unseen := 0.0
var _near := false


func _ready() -> void:
	super._ready()
	EventBus.crime_committed.connect(_on_crime)


## Les vigiles d'un site, un par poste.
static func create_site(world: IslandWorld, site_name: String, points: Array) -> SiteGuards:
	var guards := SiteGuards.new()
	guards.name = site_name
	guards.kill_text = "Abattue par les vigiles. Le salaire minimum, mais la gâchette facile."
	if world:
		guards.map = world.map
		guards.pedestrians = world.pedestrians
	for p: Vector3 in points:
		guards.posts.append(p)
		guards.headings.append(guards._rng.randf() * TAU)
	return guards


## Uniforme : chemisette bleu ciel, pantalon et casquette bleu marine.
static func guard_look(rng: RandomNumberGenerator) -> CharacterLook:
	var l := CharacterLook.random(&"default", rng)
	var S := CharacterLook.Slot
	l.body = &"costaud" if rng.randf() < 0.4 else &"homme"
	l.top = &"chemise"
	l.bottom = &"pantalon"
	l.hat = &"casquette"
	l.glasses = rng.randf() < 0.4
	l.chain = false
	l.colors[S.TOP] = SHIRT
	l.colors[S.BOTTOM] = NAVY
	l.colors[S.HAT] = NAVY
	l.colors[S.SHOES] = Color(0.06, 0.06, 0.07)
	return l


## Place un vigile à chaque poste (au chargement).
func spawn_posts() -> void:
	for i in posts.size():
		members.append(_new_guard(i))


func _new_guard(i: int) -> Gangster:
	var g := Gangster.new()
	g.name = "Vigile%d" % i
	add_child(g)
	g.setup(self, guard_look(_rng), posts[i], headings[i])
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
	super._update_sight()


func _armed() -> bool:
	if _player == null or _player.vehicle != null or _player.combat == null:
		return false
	var w := _player.combat.weapon()
	return w != null and w.is_gun()


func calm() -> void:
	hostile = false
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
