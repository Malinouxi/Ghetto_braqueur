class_name Squad
extends GangCrew
## Son équipe (Les Affaires 4/6) : « Squad » de l'île, `Squad.current`. Dans
## un de ses secteurs, « Recruter » sur un de ses gars en rose (perron, mur)
## le fait la suivre, `MAX` au plus. Ils la suivent, montent dans sa voiture
## (`seats`), tirent sur ce qui l'attaque (`_pick_targets` : bandes hostiles,
## policiers quand elle est recherchée ; jamais un passant), et prennent des
## balles à sa place (`decoy_for`, lu par `GangCrew.fire`). « Reste ici /
## Suis-moi » près de l'un d'eux. Un équipier tué est perdu ; morte ou
## arrêtée, l'équipe rentre au quartier. Elle ne se sauvegarde pas.

const MAX := 2
const NAMES: Array[String] = ["Ramón", "Yoyo", "Flaco", "Tito", "Chuy", "Pepe", "Nando", "Gordo", "Beto", "Lalo"]
const DEATH_LINES: Array[String] = [
	"Pobre %s... Il disait toujours qu'il mourrait jeune. Il avait raison, l'idiot.",
	"%s est tombé. Sa mère va encore accuser les jeux vidéo.",
	"Adiós, %s. Tu nous devais 20 $.",
]
const RECRUIT_LINES: Array[String] = [
	"%s : « ¡ Por fin ! Je savais que tu me choisirais, Chispa. »",
	"%s : « J'arrive. Je prends mon flingue et mon peigne. »",
	"%s : « Pour toi, je tire sur n'importe qui. Enfin, presque. »",
]
const RECRUIT_RANGE := 2.6
const TALK_RANGE := 2.6
const TARGET_EVERY := 0.25
## Dégâts d'une balle d'équipier (un Requin en a 70).
const MATE_DAMAGE := 16.0
const MATE_ACCURACY := Vector2(0.6, 0.2)
## Une balle de Requin sur deux vise un équipier plus proche qu'elle.
const DECOY_CHANCE := 0.5
const DECOY_DAMAGE := 9.0
## Luz brouille caméras et cabines à moins de ça (m).
const JAM_RANGE := 60.0
## Un corps d'équipier reste tant de secondes.
const BODY_TIME := 30.0

static var current: Squad

var _target_timer := 0.0
var _name_index := 0
var _down: Array[Follower] = []
var _down_time: Array[float] = []


func _ready() -> void:
	super()
	name = "Equipe"
	current = self
	EventBus.player_died.connect(_on_player_lost)
	EventBus.player_arrested.connect(_on_player_lost_arrested)


func _exit_tree() -> void:
	if current == self:
		current = null


# --- Places en voiture --------------------------------------------------------------

## Places passager d'un véhicule : deux dans une voiture fermée, une dans une
## voiture ouverte, aucune sur une moto, un quad, un bateau ou ce qui vole.
static func seats(data: VehicleData) -> int:
	if data.straddled() or data.is_boat() or data.is_aircraft():
		return 0
	if data.is_open():
		return 1
	return 2 if data.cabin_size.z > 1.6 else 1


## Où il s'assied (repère du siège du véhicule) : à côté d'elle, puis derrière.
static func seat_position(data: VehicleData, place: int, height := 1.0) -> Vector3:
	var p := TrafficCar.seat_position(data, height)
	if place == 0:
		p.x = -p.x
	else:
		p.z += 0.95
	return p


## La portière de sa place, au sol.
static func door_position(v: Vehicle, place: int) -> Vector3:
	var data := v.data
	var side := 1.0 if place == 0 else -1.0
	var local := Vector3(side * (data.track_width * 0.5 + 0.9), 0.0, seat_position(data, place).z)
	return v.global_transform * local


## Sa place à lui dans cette voiture, ou −1 (pleine).
func free_seat(v: Vehicle, mate: Follower) -> int:
	var total := seats(v.data)
	if mate.role == Specialists.CHAUFFEUSE and total > 0:
		return 0
	if specialist(Specialists.CHAUFFEUSE) and not specialist(Specialists.CHAUFFEUSE).waiting:
		return 1 if total > 1 else -1
	if mate.slot < total:
		return mate.slot
	var used := {}
	for f in followers():
		if f != mate and f.seated():
			used[f.seat] = true
	for place in total:
		if not used.has(place):
			return place
	return -1


# --- Elle ------------------------------------------------------------------------------

func heroine_position() -> Vector3:
	return _player.global_position if _player else _heroine


func heroine_vehicle() -> Vehicle:
	return _player.vehicle if _player else null


func heroine_facing() -> Vector3:
	return _player.facing() if _player else Vector3.FORWARD


## Ce point est-il hors de l'écran (pour le faire revenir sans qu'elle le voie) ?
func out_of_view(p: Vector3) -> bool:
	if not is_inside_tree():
		return true
	var camera := get_viewport().get_camera_3d()
	return camera == null or not camera.is_position_in_frustum(p + Vector3.UP)


# --- L'équipe --------------------------------------------------------------------------

func followers() -> Array[Follower]:
	var out: Array[Follower] = []
	for g in members:
		if is_instance_valid(g) and g.alive:
			out.append(g as Follower)
	return out


## La recrue spéciale de ce rôle, si elle est de la partie (ou null).
func specialist(role: StringName) -> Follower:
	for f in followers():
		if f.role == role:
			return f
	return null


func add_specialist(role: StringName, at: Vector3, heading := 0.0) -> Follower:
	var f := add_mate(Specialists.look(role), at, heading)
	f.set_role(role)
	return f


## Concha, assise à côté d'elle dans `v` (elle peut prendre le volant), ou null.
func driver_aboard(v: Vehicle) -> Follower:
	var f := specialist(Specialists.CHAUFFEUSE)
	return f if f and f.car == v and f.seat == 0 and not v is Aircraft and not v.data.straddled() else null


func is_chauffeur(f: Follower) -> bool:
	return _player != null and _player.chauffeur != null and _player.chauffeur.visual == f.visual


## Luz est assez près de `at` : caméras aveugles, cabines muettes.
static func jams(at: Vector3) -> bool:
	if current == null or not is_instance_valid(current):
		return false
	var luz := current.specialist(Specialists.PIRATE)
	return luz != null and luz.global_position.distance_to(at) < JAM_RANGE


func size() -> int:
	return followers().size()


func is_full() -> bool:
	return size() >= MAX


## Un de ses gars en rose, à portée, qu'elle peut recruter.
func recruit_candidate(at: Vector3) -> Pedestrian:
	if is_full() or pedestrians == null:
		return null
	for ped in pedestrians.active():
		if ped.her_crew and ped.alive and ped.global_position.distance_to(at) < RECRUIT_RANGE:
			return ped
	return null


## Il la suit : le passant laisse la place à un équipier (même tête).
func recruit(ped: Pedestrian) -> Follower:
	var look := ped.visual.look
	var at := ped.global_position
	var heading := ped.visual.global_rotation.y
	if pedestrians:
		pedestrians.dismiss(ped)
	var f := add_mate(look, at, heading)
	EventBus.toast_requested.emit(RECRUIT_LINES[_name_index % RECRUIT_LINES.size()] % f.mate_name)
	return f


func add_mate(look: CharacterLook, at: Vector3, heading := 0.0) -> Follower:
	var f := Follower.new()
	add_child(f)
	var taken := {}
	for other in followers():
		taken[other.slot] = true
	var free_slot := 0 if not taken.has(0) else 1
	f.setup_mate(self, look, at, heading, NAMES[_name_index % NAMES.size()], free_slot)
	_name_index += 1
	members.append(f)
	return f


## Un de ses gars tout près (pour « Reste ici / Suis-moi »).
func mate_near(at: Vector3) -> Follower:
	for f in followers():
		if not f.seated() and f.global_position.distance_to(at) < TALK_RANGE:
			return f
	return null


func all_waiting() -> bool:
	for f in followers():
		if not f.waiting:
			return false
	return true


func toggle_hint() -> String:
	return "Suis-moi" if all_waiting() else "Reste ici"


## « Reste ici » (ils gardent ce coin) ou « Suis-moi ».
func toggle() -> String:
	var wait := not all_waiting()
	for f in followers():
		f.waiting = wait
		f.post = f.global_position
	return "« Ici on bouge pas, patronne. »" if wait else "« On te suit, Chispa. »"


## Ils rentrent au quartier (elle est morte ou arrêtée).
func dismiss_all() -> void:
	for g in members:
		if is_instance_valid(g):
			g.queue_free()
	members.clear()


func _on_player_lost(_cause: String) -> void:
	if size() > 0:
		EventBus.toast_requested.emit("Ton équipe rentre au quartier.")
	dismiss_all()


func _on_player_lost_arrested() -> void:
	_on_player_lost("")


# --- Simulation ------------------------------------------------------------------------

func provoke() -> void:
	pass


func on_member_hit(g: Gangster, killed: bool) -> void:
	if killed:
		_lose(g as Follower)


func _lose(f: Follower) -> void:
	if f == null or not members.has(f):
		return
	members.erase(f)
	_down.append(f)
	_down_time.append(BODY_TIME)
	if f.role != &"":
		Specialists.hurt(f.role)
		EventBus.toast_requested.emit(Specialists.ROLES[f.role]["hurt"])
		return
	EventBus.toast_requested.emit(DEATH_LINES[_rng.randi() % DEATH_LINES.size()] % f.mate_name)


func _physics_process(delta: float) -> void:
	_time += delta
	_update_heroine(delta)
	_target_timer -= delta
	if _target_timer <= 0.0:
		_target_timer = TARGET_EVERY
		_pick_targets()
	var may_shoot := _player != null and not _player.is_down()
	for g in members.duplicate():
		if is_instance_valid(g):
			g.step(delta, _heroine, may_shoot)
	# Les corps tombés finissent leur chute, puis s'en vont.
	for i in range(_down.size() - 1, -1, -1):
		var f := _down[i]
		_down_time[i] -= delta
		if not is_instance_valid(f) or _down_time[i] <= 0.0:
			if is_instance_valid(f):
				f.queue_free()
			_down.remove_at(i)
			_down_time.remove_at(i)
		else:
			f.step(delta, _heroine, false)
	_check_vehicle_hits()


## Pour chacun, l'ennemi le plus proche qu'il voit : un gangster d'une bande
## hostile, ou un policier quand elle est recherchée.
func _pick_targets() -> void:
	var mates := followers()
	if mates.is_empty():
		return
	var enemies: Array[Node3D] = []
	var wanted := GameState.wanted.stars > 0
	for node in get_tree().get_nodes_in_group(Combat.TARGET_GROUP):
		if node is Follower:
			continue
		if node is Gangster:
			var g := node as Gangster
			if g.is_target_valid() and g.crew and g.crew.hostile and not g.crew.released:
				enemies.append(g)
		elif wanted and node is Cop and (node as Cop).is_target_valid():
			enemies.append(node as Node3D)
	for f in mates:
		f.target = null
		var best := f.fire_range()
		var eye := f.global_position + Vector3.UP * 1.5
		for e in enemies:
			var d := e.global_position.distance_to(f.global_position)
			if d < best and _sees(eye, e.global_position + Vector3.UP * 1.2):
				best = d
				f.target = e


## Une balle d'équipier : la même balistique que les Requins, vers sa cible.
func shoot(f: Follower, target: Node3D) -> void:
	var muzzle := f.muzzle()
	var aim: Vector3 = target.call(&"aim_point") if target.has_method(&"aim_point") else target.global_position + Vector3.UP * 1.2
	var d := muzzle.distance_to(aim)
	if f.role == Specialists.TIREUR:
		Marksman.snipe(_fx, self, muzzle, target, Marksman.AIM, _rng)
		return
	var chance := lerpf(MATE_ACCURACY.x, MATE_ACCURACY.y, clampf(d / Follower.FIRE_RANGE, 0.0, 1.0))
	var weapon := WeaponCatalog.find(Gangster.GUN)
	var dir := (aim - muzzle).normalized()
	var stop := aim
	if _rng.randf() < chance:
		target.call(&"take_hit", MATE_DAMAGE, muzzle, dir, weapon)
		_fx.impact(aim, -dir, true)
	else:
		dir = Combat.spread(dir, 5.0, _rng)
		stop = muzzle + dir * (d + 20.0)
		if is_inside_tree():
			_shot_ray.from = muzzle
			_shot_ray.to = stop
			_shot_ray.exclude = []
			_shot_ray.collision_mask = 1
			var wall := get_world_3d().direct_space_state.intersect_ray(_shot_ray)
			_shot_ray.collision_mask = Combat.SHOT_MASK
			if not wall.is_empty():
				stop = wall["position"]
				_fx.impact(stop, wall["normal"], false)
	_fx.muzzle_flash(muzzle, dir, 0.8)
	_fx.tracer(muzzle, stop)
	_fx.play(weapon.sound if weapon else &"pistolet", muzzle, -3.0)


## Un équipier à pied entre ce tireur et elle (plus près de lui qu'elle) :
## parfois, c'est lui qui prend.
func decoy_for(from: Vector3, heroine_distance: float, rng: RandomNumberGenerator) -> Follower:
	if rng.randf() >= DECOY_CHANCE:
		return null
	var best: Follower = null
	var best_d := minf(heroine_distance, Gangster.SHOOT_RANGE)
	for f in followers():
		if not f.is_target_valid():
			continue
		var d := f.global_position.distance_to(from)
		if d < best_d:
			best_d = d
			best = f
	return best

