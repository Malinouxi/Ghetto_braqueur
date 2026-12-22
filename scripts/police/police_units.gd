class_name PoliceUnits
extends Node3D
## Les policiers dans les rues (enfant de Police).
##
## - Patrouilles : des voitures de police roulent dans la circulation, et des
##   policiers marchent sur les trottoirs du centre et de la plage (selon le
##   quartier, ZoneData.police_patrols et police_foot). Un délit commis sous
##   leurs yeux est signalé tout de suite (`witnessed`).
## - Recherchée : les patrouilles proches foncent, puis des renforts arrivent
##   après le délai du quartier (ZoneData.police_response_s). Plus d'étoiles,
##   plus de voitures. Elles la poursuivent par les routes, puis droit sur elle
##   de près, et la tamponnent ; à pied, l'équipage descend et court après
##   elle. Elles cherchent dans la zone de recherche quand elles l'ont perdue.
## - La vue : une voiture ou un policier qui la voit (pas de mur entre eux)
##   fait suivre la zone de recherche (Wanted.seen).
## - À partir de deux étoiles, les policiers tirent ; à partir de trois, des
##   barrages (deux voitures en travers) apparaissent sur sa route.
## - Collé à elle quand elle est à pied : il lui passe les menottes
##   (ARREST_TIME), elle ressort du commissariat (Player.arrest).
## - Coincée en voiture (presque arrêtée, une voiture de police tout près) :
##   l'équipage descend, un policier ouvre sa portière et la sort de là
##   (PULL_TIME), sauf si elle redémarre à temps.
## - En mer (J7) : recherchée à bord d'un bateau ou à la nage au large, des
##   garde-côtes (CoastGuard, SEA_UNITS selon les étoiles) arrivent du large.
## - Dans les airs (J7) : à partir de HELI_STARS, un hélicoptère (PoliceHeli)
##   tourne au-dessus d'elle, la voit de loin, tire ; abattu, c'est un policier
##   tué (et un répit de HELI_COOLDOWN s).
## - Cinq étoiles (J7) : le port et l'aérodrome sont bouclés (barrages sur
##   leurs routes, SEALS), loin d'elle et hors de vue.
## - Sous l'eau (plongée), personne ne la voit ni ne la touche.

## Voitures en poursuite selon les étoiles.
const UNITS := [0, 2, 3, 4, 5, 6]
## Entre deux renforts (s), selon les étoiles.
const REINFORCE_EVERY := [0.0, 7.0, 5.0, 4.0, 3.0, 2.5]
## Une patrouille à moins de ça se lance dans la poursuite (m).
const JOIN_RANGE := 220.0
const SPAWN_NEAR := 85.0
const SPAWN_FAR := 165.0
const DESPAWN_CAR := 240.0
const DESPAWN_COP := 150.0
## Portée de la vue : depuis une voiture, depuis un policier à pied (m).
const CAR_SIGHT := 70.0
const COP_SIGHT := 50.0
## Un délit vu par la police (m), sans mur entre les deux.
const WITNESS_RANGE := 40.0
## Encore « vue » ce temps-là après le dernier regard (s).
const SEEN_GRACE := 1.0
const SIGHT_EVERY := 0.2
const TICK := 1.0
const MAX_COPS := 8
## Menottes : un policier collé à elle (m) pendant ce temps (s).
const ARREST_REACH := 1.5
const ARREST_TIME := 1.6
## Coincée en voiture : presque arrêtée (m/s), une voiture de police à moins
## de PIN_RANGE m, depuis PIN_TIME s.
const PIN_SPEED := 1.8
const PIN_RANGE := 20.0
const PIN_TIME := 1.2
## Un policier à la portière (m de la carrosserie) la sort de la voiture en
## PULL_TIME s. Les policiers visent DOOR_GAP m à côté de la carrosserie.
const DOOR_GAP := 0.45
const DOOR_REACH := 0.9
const PULL_TIME := 2.4
## Dégâts d'une balle de policier, et précision (de près / de loin).
const SHOT_DAMAGE := 8.0
const ACCURACY := Vector2(0.62, 0.14)
## Barrages : à partir de 3 étoiles, au plus un à la fois (deux à 5 étoiles).
const ROADBLOCK_STARS := 3
const ROADBLOCK_EVERY := 18.0
const ROADBLOCK_AHEAD := Vector2(120.0, 190.0)
const DESPAWN_ROADBLOCK := 230.0
## Le policier tombé ne compte plus après ce temps (s) : on le retire.
const BODY_TIME := 40.0
## Le quad de la police de la plage (J6) : il patrouille quand elle est à
## moins de BEACH_RANGE m de sa boucle (le jour).
const BEACH_QUAD := preload("res://data/vehicles/toro_policia.tres")
const BEACH_RANGE := 230.0
## Garde-côtes (J7) : vedettes selon les étoiles quand elle est en mer ; mises
## à l'eau à cette distance d'elle (m), dans assez d'eau, hors de vue ; une de
## plus toutes les SEA_REINFORCE s ; retirées loin d'elle.
const SEA_UNITS := [0, 1, 1, 2, 2, 3]
const SEA_SPAWN := Vector2(150.0, 230.0)
const SEA_SPAWN_DEPTH := 3.6
const SEA_REINFORCE := 8.0
const DESPAWN_SEA := 420.0
## En mer à la nage : au moins cette profondeur sous elle (m).
const AT_SEA_DEPTH := 2.5
## Hélicoptère (J7) : à partir de HELI_STARS, il arrive de HELI_SPAWN m, à
## HELI_SPAWN_ALT m au-dessus du sol ; abattu, le suivant attend HELI_COOLDOWN s.
const HELI_STARS := 4
const HELI_SPAWN := 380.0
const HELI_SPAWN_ALT := 70.0
const HELI_SPAWN_SPEED := 30.0
const HELI_COOLDOWN := 45.0
const DESPAWN_HELI := 600.0
## Une vedette ou un hélicoptère témoin d'un délit (m).
const WITNESS_SEA := 70.0
const WITNESS_AIR := 110.0
## Cinq étoiles (J7) : barrages sur ces routes ([nom, nœud du plan d'où l'on
## compte, position le long du tronçon (fraction), voitures]) : l'entrée de
## l'impasse du port, le chemin de l'aérodrome et la piste, à l'est des
## avionnettes (pour décoller, il faut partir vers l'ouest ou se faufiler).
## Posés quand elle est entre SEAL_NEAR et SEAL_RANGE m (hors de vue), retirés
## sous cinq étoiles (hors de vue) ou au-delà de DESPAWN_SEAL m.
const SEAL_STARS := 5
const SEALS := [["Impasse du Cargo", &"port_m", 0.15, 2], ["Chemin de l'Aérodrome", &"aero_s", 0.5, 2],
		["Piste d'envol", &"rw_w", 0.47, 3]]
const SEAL_NEAR := 80.0
const SEAL_RANGE := 700.0
const DESPAWN_SEAL := 820.0

## Jalon « Intérieurs » : elle est entrée dans un bâtiment en étant recherchée.
## Les voitures et les agents du dehors attendent à la porte (ils suivent
## Interiors.surface) ; au bout de RAID_DELAY s, des policiers entrent à pied par
## la porte (RAID_COPS selon les étoiles, un toutes les RAID_EVERY s) et la
## cherchent dedans. Ceux du dehors ne la voient pas et ne l'arrêtent pas.
const RAID_DELAY := 8.0
const RAID_EVERY := 5.0
const RAID_COPS := [0, 2, 3, 4, 5, 6]

var map: IslandMap
var traffic: Traffic
var pedestrians: Pedestrians
## Position de l'héroïne (à pied ou en voiture).
var tracked: Callable

var cars: Array[PoliceCar] = []
var cops: Array[Cop] = []
## Barrages : {"cars": [PoliceCar], "at": Vector3, "site": nom de la route
## bouclée à cinq étoiles, ou ""}.
var roadblocks: Array[Dictionary] = []
## Garde-côtes en mer (J7).
var coast_guards: Array[CoastGuard] = []
## L'hélicoptère de la police (J7), ou null.
var heli: PoliceHeli
## Hélicoptères abattus (épaves), retirés loin d'elle.
var heli_wrecks: Array[Helicopter] = []

var _player: Player
var _heroine := Vector3.ZERO
var _heroine_vel := Vector3.ZERO
var _last_heroine := Vector3.INF
var _fx: CombatFx
var _ray := PhysicsRayQueryParameters3D.new()
var _shot_ray := PhysicsRayQueryParameters3D.new()
var _walk_ray := PhysicsRayQueryParameters3D.new()
var _floor_ray := PhysicsRayQueryParameters3D.new()
var _rng := RandomNumberGenerator.new()
var _raid := 0.0
var _tick := 0.0
var _sight_timer := 0.0
var _seen_time := 0.0
var _response := 0.0
var _reinforce := 0.0
var _roadblock_timer := 0.0
var _arrest := 0.0
var _pinned := 0.0
var _toast_cd := 0.0
var _dead_time := {}
var _was_wanted := false
var _sea_timer := 0.0
var _heli_cd := 0.0


func _ready() -> void:
	_rng.randomize()
	_ray.collision_mask = 1
	_shot_ray.collision_mask = Combat.SHOT_MASK
	_walk_ray.collision_mask = 1 | Vehicle.LAYER_VEHICLES | Vehicle.LAYER_TRAFFIC
	_floor_ray.collision_mask = 1
	_fx = CombatFx.new()
	_fx.name = "Tirs"
	add_child(_fx)
	EventBus.player_arrested.connect(_on_arrested)
	GameState.wanted.cleared.connect(_on_cleared)
	# Préparés au chargement : les sons synthétisés (sirène, rotor...) et le
	# pinceau du projecteur de l'hélicoptère.
	PoliceSounds.prepare()
	PoliceHeli.beam_mesh()


func _physics_process(delta: float) -> void:
	_update_heroine(delta)
	_update_pin(delta)
	var wanted := GameState.wanted
	_toast_cd -= delta
	_cleanup()
	if wanted.is_wanted() and not _was_wanted:
		_on_wanted()
	_was_wanted = wanted.is_wanted()
	_tick -= delta
	if _tick <= 0.0:
		_tick = TICK
		_maintain_patrols()
		_maintain_sea()
		_maintain_air()
		_update_seals()
		_despawn_far()
	if wanted.is_wanted():
		_dispatch(delta)
		_update_roadblocks(delta)
	_maintain_raid(delta)
	_sight_timer -= delta
	if _sight_timer <= 0.0:
		_sight_timer = SIGHT_EVERY
		_update_sight()
	_seen_time -= delta
	wanted.seen = wanted.is_wanted() and _seen_time > 0.0
	_step_cops(delta)
	_check_vehicle_hits()
	_check_arrest(delta)


# --- L'héroïne --------------------------------------------------------------------

func _update_heroine(delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Player
	var p: Vector3 = tracked.call() if tracked.is_valid() else (_player.global_position if _player else Vector3.ZERO)
	if _last_heroine != Vector3.INF and delta > 0.0:
		var v := (p - _last_heroine) / delta
		if v.length() > 60.0:
			v = Vector3.ZERO
		_heroine_vel = _heroine_vel.lerp(v, 1.0 - exp(-8.0 * delta))
	_last_heroine = p
	_heroine = p


func heroine_position() -> Vector3:
	return _heroine


func heroine_velocity() -> Vector3:
	return _heroine_vel


func heroine_in_vehicle() -> bool:
	return _player != null and _player.vehicle != null


## Peut-on l'arrêter (à pied, debout ou à terre, pas morte) ?
func _heroine_catchable() -> bool:
	return _player != null and _player.vehicle == null and not _player.is_dead() and not _player.is_arrested() \
			and not _player.is_swimming() and not _player.is_climbing()


## Coincée en voiture : presque arrêtée, une voiture de police collée à elle.
func _update_pin(delta: float) -> void:
	var v: Vehicle = _player.vehicle if _player else null
	var stuck := false
	# À flot, un bateau ne se coince pas contre une voiture de police.
	var afloat := v is Boat and (v as Boat).afloat()
	if v and not afloat and GameState.wanted.is_wanted() and v.linear_velocity.length() < PIN_SPEED:
		for car in cars:
			if car.mode != TrafficCar.Mode.GONE and car.task != PoliceCar.Task.PATROL \
					and car.vehicle != v and car.vehicle.global_position.distance_to(v.global_position) < PIN_RANGE:
				stuck = true
				break
	_pinned = _pinned + delta if stuck else 0.0


## Elle est coincée en voiture : l'équipage descend la sortir de là.
func heroine_pinned() -> bool:
	return heroine_in_vehicle() and _pinned >= PIN_TIME


## Où courent les policiers : sur elle, ou contre sa voiture (le côté le plus
## proche) quand elle est au volant.
func chase_point(from: Vector3) -> Vector3:
	if not heroine_in_vehicle():
		return _heroine
	var xf := _player.vehicle.global_transform
	var half := _player.vehicle.data.body_size * 0.5 + Vector3(DOOR_GAP, 0.0, DOOR_GAP)
	var local := xf.affine_inverse() * from
	var p := Vector3(clampf(local.x, -half.x, half.x), 0.0, clampf(local.z, -half.z, half.z))
	if absf(p.x) < half.x and absf(p.z) < half.z:
		# Déjà contre la carrosserie : on se colle au côté le plus proche.
		if half.x - absf(p.x) < half.z - absf(p.z):
			p.x = half.x if p.x >= 0.0 else -half.x
		else:
			p.z = half.z if p.z >= 0.0 else -half.z
	var at := xf * p
	at.y = from.y
	return at


## Distance à plat de `p` à la carrosserie de `v` (0 dedans).
static func distance_to_car(v: Vehicle, p: Vector3) -> float:
	var local := v.global_transform.affine_inverse() * p
	var half := v.data.body_size * 0.5
	return Vector2(maxf(absf(local.x) - half.x, 0.0), maxf(absf(local.z) - half.z, 0.0)).length()


## Où l'on vise : la poitrine, ou le haut de la voiture.
func heroine_chest() -> Vector3:
	return _heroine + Vector3.UP * (1.1 if heroine_in_vehicle() else 1.25)


## En mer (J7) : à bord d'un bateau à flot, ou à la nage en eau profonde.
func heroine_at_sea() -> bool:
	if _player == null or not Sea.active():
		return false
	var boat := _player.vehicle as Boat
	if boat:
		return boat.afloat()
	return _player.vehicle == null and _player.is_swimming() and Sea.depth_at(_heroine.x, _heroine.z) > AT_SEA_DEPTH


## Sous l'eau (J7) : personne ne la voit, aucune balle ne la touche.
func heroine_hidden() -> bool:
	return _player != null and _player.is_diving()


## Hauteur du sol ou de la mer sous `p` (l'hélicoptère se règle dessus).
func ground_height(p: Vector3) -> float:
	var h := map.height_at(p.x, p.z) if map else 0.0
	if Sea.active():
		h = maxf(h, Sea.height_at(p.x, p.z))
	return h


# --- Les patrouilles ----------------------------------------------------------------

func _zone() -> ZoneData:
	return map.zone_at(_heroine.x, _heroine.z) if map else null


func _maintain_patrols() -> void:
	if traffic == null:
		return
	var zone := _zone()
	var want_cars: int = zone.police_patrols if zone else 0
	var want_foot: int = zone.police_foot if zone else 0
	var have := 0
	for car in cars:
		if car.task == PoliceCar.Task.PATROL and car.mode != TrafficCar.Mode.GONE and not (car is BeachPatrol):
			have += 1
	if have < want_cars:
		spawn_car(false)
	_maintain_beach_patrol()
	if pedestrians == null:
		return
	var walking := 0
	for cop in cops:
		if cop.car == null and cop.state in [Cop.State.PATROL, Cop.State.CROSS]:
			walking += 1
	# La nuit, moins de policiers à pied.
	if walking < want_foot and DayNight.night < 0.6:
		_spawn_foot_patrol()


## Une voiture de police apparaît sur une route hors de vue (en patrouille,
## ou en renfort : elle part tout de suite en poursuite). Renvoie la voiture.
func spawn_car(pursuit: bool, near := SPAWN_NEAR, far := SPAWN_FAR) -> PoliceCar:
	if traffic == null:
		return null
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var spot := traffic.find_spawn(near, far, camera)
	if spot.is_empty():
		spot = traffic.find_spawn(near * 0.6, far, null)
	if spot.is_empty():
		return null
	var car := PoliceCar.new()
	car.units = self
	traffic.add_car(car, Services.PATROL_CAR, cop_look(), spot[0], spot[1], 1 if _rng.randf() < 0.5 else -1)
	_track(car)
	if pursuit:
		car.start_pursuit()
	return car


## Le policier à quad de la plage : un seul, le jour, quand elle est près de
## la plage ; il apparaît sur sa boucle, hors de vue.
func _maintain_beach_patrol() -> BeachPatrol:
	var loop: PackedVector2Array = map.beach.get("patrol", PackedVector2Array()) if map else PackedVector2Array()
	if loop.size() < 2 or DayNight.night >= 0.6:
		return null
	for car in cars:
		if car is BeachPatrol and car.mode != TrafficCar.Mode.GONE:
			return null
	var near := loop[BeachPatrol.nearest_index(loop, _heroine)]
	if near.distance_to(Vector2(_heroine.x, _heroine.z)) > BEACH_RANGE:
		return null
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	# Les points de la boucle à bonne distance, hors de vue : l'un d'eux au hasard.
	var spots := PackedInt32Array()
	for i in loop.size():
		var p := loop[i]
		var at := Vector3(p.x, map.height_at(p.x, p.y), p.y)
		var d := at.distance_to(_heroine)
		var next := loop[(i + 1) % loop.size()]
		if d >= SPAWN_NEAR and d <= SPAWN_FAR and next.distance_squared_to(p) > 0.01 and not _in_view(camera, at):
			spots.append(i)
	if not spots.is_empty():
		var i := spots[_rng.randi() % spots.size()]
		var p := loop[i]
		var at := Vector3(p.x, map.height_at(p.x, p.y), p.y)
		var next := loop[(i + 1) % loop.size()]
		var heading := Vector3(next.x - p.x, 0.0, next.y - p.y)
		var car := BeachPatrol.new()
		car.units = self
		car.loop = loop
		var xform := Transform3D(Basis.looking_at(heading.normalized(), Vector3.UP), at + Vector3.UP * 0.5)
		traffic.add_free_car(car, BEACH_QUAD, cop_look(), xform)
		car.join_loop(at)
		_track(car)
		return car
	return null


# --- En mer et dans les airs (J7) -----------------------------------------------------

## Recherchée en mer : des vedettes selon les étoiles (une de plus toutes les
## SEA_REINFORCE s). L'épave d'une vedette : un policier tué (si c'est elle).
func _maintain_sea() -> void:
	_sea_timer -= TICK
	var wanted := GameState.wanted
	var active := 0
	for guard: CoastGuard in coast_guards.duplicate():
		if not is_instance_valid(guard) or not is_instance_valid(guard.boat):
			coast_guards.erase(guard)
			continue
		if guard.boat.is_wrecked() and not guard.downed:
			guard.downed = true
			_downed(guard.boat.global_position, "La vedette des garde-côtes coule !")
		if guard.is_active():
			active += 1
	var want: int = SEA_UNITS[wanted.stars] if wanted.is_wanted() and heroine_at_sea() else 0
	if active < want and _sea_timer <= 0.0:
		_sea_timer = SEA_REINFORCE
		if spawn_coast_guard():
			_toast("Les garde-côtes arrivent !")


## Une vedette mise à l'eau hors de vue, entre SEA_SPAWN.x et .y m d'elle,
## dans assez d'eau, cap sur elle. Renvoie le garde-côtes (ou null).
func spawn_coast_guard() -> CoastGuard:
	if not Sea.active():
		return null
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var spot := Vector3.INF
	for attempt in 32:
		var angle := _rng.randf() * TAU
		var p := _heroine + Vector3(sin(angle), 0.0, cos(angle)) * _rng.randf_range(SEA_SPAWN.x, SEA_SPAWN.y)
		if Sea.depth_at(p.x, p.z) < SEA_SPAWN_DEPTH:
			continue
		p.y = Sea.height_at(p.x, p.z)
		# Hors de vue d'abord ; à défaut (tout est en vue), tant pis.
		if attempt < 24 and _in_view(camera, p):
			continue
		spot = p
		break
	if spot == Vector3.INF:
		return null
	var to := Vector3(_heroine.x - spot.x, 0.0, _heroine.z - spot.z)
	var facing := to.normalized() if to.length_squared() > 0.01 else Vector3.FORWARD
	var guard := CoastGuard.new()
	add_child(guard)
	guard.setup(self, Transform3D(Basis.looking_at(facing, Vector3.UP), spot))
	coast_guards.append(guard)
	return guard


## À partir de HELI_STARS : un hélicoptère (sauf juste après en avoir perdu
## un) ; il s'en va sous HELI_STARS. Abattu : un policier tué.
func _maintain_air() -> void:
	_heli_cd -= TICK
	var wanted := GameState.wanted
	if is_instance_valid(heli) and heli.heli.is_wrecked() and not heli.downed:
		heli.downed = true
		_heli_cd = HELI_COOLDOWN
		_downed(heli.heli.global_position, "L'hélicoptère de la police s'écrase !")
		heli_wrecks.append(heli.heli)
		heli = null
	if is_instance_valid(heli):
		heli.leaving = heli.leaving or wanted.stars < HELI_STARS
		return
	heli = null
	if wanted.stars >= HELI_STARS and _heli_cd <= 0.0 and spawn_heli():
		_toast("Un hélicoptère de la police ! Cache-toi sous un toit, ou plonge.", true)


## L'hélicoptère arrive de HELI_SPAWN m (d'où on ne regarde pas), à
## HELI_SPAWN_ALT m au-dessus du sol, lancé vers elle. Renvoie le PoliceHeli.
func spawn_heli() -> PoliceHeli:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var start := _rng.randf() * TAU
	var dir := Vector3(sin(start), 0.0, cos(start))
	for i in 8:
		var a := start + TAU * float(i) / 8.0
		var d := Vector3(sin(a), 0.0, cos(a))
		var view := camera.global_basis * Vector3.FORWARD if camera else Vector3.ZERO
		# Derrière la caméra de préférence.
		if Vector3(view.x, 0.0, view.z).normalized().dot(d) < 0.0:
			dir = d
			break
	var at := _heroine + dir * HELI_SPAWN
	at.y = ground_height(at) + HELI_SPAWN_ALT
	var police := PoliceHeli.new()
	police.setup(self, Transform3D(Basis.looking_at(-dir, Vector3.UP), at), HELI_SPAWN_SPEED)
	heli = police
	return police


## Une vedette ou l'hélicoptère abattu : un policier tué, si c'est elle (elle
## est recherchée, et pas trop loin).
func _downed(at: Vector3, message: String) -> void:
	if _player and GameState.wanted.is_wanted() and at.distance_to(_heroine) < 200.0:
		EventBus.crime_committed.emit(&"policier_tue", at, 3, _player)
	_toast(message, true)


## Un policier sous l'île (entré dans un bâtiment).
static func is_indoors(cop: Node3D) -> bool:
	return cop.global_position.y < Interiors.SURFACE_FROM


## Qui suit qui : dedans, les policiers entrés la suivent elle ; les autres
## suivent la porte (ce que la ville voit d'elle).
func _target_of(cop: Node3D) -> Vector3:
	if is_indoors(cop) and _player and Interiors.inside:
		return _player.global_position
	return _heroine


## Recherchée dans un bâtiment : des policiers entrent à pied par la porte.
func _maintain_raid(delta: float) -> void:
	var here := Interiors.here
	if not Interiors.inside or here == null or not is_instance_valid(here) or not GameState.wanted.is_wanted():
		_raid = RAID_DELAY
		return
	_raid -= delta
	if _raid > 0.0:
		return
	_raid = RAID_EVERY
	var inside := 0
	for cop in cops:
		if cop.alive and is_indoors(cop):
			inside += 1
	if inside >= int(RAID_COPS[GameState.wanted.stars]) or _active_cops() >= MAX_COPS:
		return
	# Par la porte où elle est entrée (la ville l'attend là), ou une autre au hasard.
	var door: Dictionary = here.doors[clampi(Interiors.door_index, 0, here.doors.size() - 1)]
	if here.doors.size() > 1 and _rng.randf() < 0.4:
		door = here.doors[_rng.randi() % here.doors.size()]
	var xf: Transform3D = door["in_xf"]
	var side := xf.basis.x * _rng.randf_range(-0.6, 0.6)
	var cop := _new_cop(xf.origin + side, xf.basis.get_euler().y)
	cop.state = Cop.State.CHASE
	cop.goal = cop.global_position
	if inside == 0:
		_toast("La police entre dans le bâtiment !", true)


func _spawn_foot_patrol() -> void:
	var camera := get_viewport().get_camera_3d()
	var spot := traffic.find_spawn(55.0, 110.0, camera) if traffic else []
	if spot.is_empty():
		return
	var walk := pedestrians.nearest_sidewalk(spot[2])
	if walk.is_empty():
		return
	var at := pedestrians.sidewalk_position(walk["road"], walk["side"], walk["s"], 0.0)
	var cop := _new_cop(at, _rng.randf() * TAU)
	cop.patrol(walk["road"], walk["side"], walk["s"], 1.0 if _rng.randf() < 0.5 else -1.0)


func _new_cop(at: Vector3, heading: float) -> Cop:
	var cop := Cop.new()
	cop.name = "Policier"
	add_child(cop)
	cop.setup(self, cop_look(), at, heading)
	cops.append(cop)
	return cop


## Uniforme : chemise bleu ciel, pantalon et casquette bleu marine.
func cop_look() -> CharacterLook:
	return CharacterLook.random(&"policier", _rng)


# --- La poursuite -------------------------------------------------------------------

func _on_wanted() -> void:
	var zone := _zone()
	_response = zone.police_response_s if zone else 12.0
	_reinforce = 0.0
	_roadblock_timer = ROADBLOCK_EVERY * 0.5


func _dispatch(delta: float) -> void:
	var wanted := GameState.wanted
	_response -= delta
	_reinforce -= delta
	var want: int = UNITS[wanted.stars]
	var active := pursuing_count()
	if active < want:
		# Les patrouilles proches d'abord, tout de suite.
		var best: PoliceCar = null
		var best_d := JOIN_RANGE
		for car in cars:
			if car.task != PoliceCar.Task.PATROL or car.mode == TrafficCar.Mode.GONE or car.crew <= 0:
				continue
			var d := car.vehicle.global_position.distance_to(_heroine)
			if d < best_d:
				best_d = d
				best = car
		if best:
			best.start_pursuit()
		elif _response <= 0.0 and _reinforce <= 0.0:
			_reinforce = REINFORCE_EVERY[wanted.stars]
			if spawn_car(true):
				_toast("Des renforts arrivent !")
	# Où chercher quand on ne la voit pas : autour de la dernière position connue.
	for car in cars:
		if not car.is_pursuing():
			continue
		if car.sees:
			car.search_goal = Vector3.INF
		elif car.search_goal == Vector3.INF or car.vehicle.global_position.distance_to(car.search_goal) < 14.0:
			var r := wanted.zone_radius * 0.8
			car.search_goal = wanted.zone_center + Vector3(_rng.randf_range(-r, r), 0.0, _rng.randf_range(-r, r))


func pursuing_count() -> int:
	var n := 0
	for car in cars:
		if car.mode != TrafficCar.Mode.GONE and car.task in [PoliceCar.Task.PURSUIT, PoliceCar.Task.PARKED]:
			n += 1
	return n


## L'équipage descend de la voiture (arrêtée près d'elle, volée, renversée).
func dismount(car: PoliceCar, _danger: Vector3) -> void:
	var n := mini(car.crew, MAX_COPS - _active_cops())
	for i in n:
		var at := car.door_position(i == 1)
		at.y = surface_height(at)
		var cop := _new_cop(at, car.vehicle.global_rotation.y)
		cop.car = car
		cop.state = Cop.State.CHASE if GameState.wanted.is_wanted() else Cop.State.GUARD
		cop.goal = at
	car.unload()


func _active_cops() -> int:
	var n := 0
	for cop in cops:
		if cop.alive:
			n += 1
	return n


## Un policier est remonté dans sa voiture.
func board(cop: Cop) -> void:
	var car := cop.car
	_remove_cop(cop)
	if car == null or car.mode == TrafficCar.Mode.GONE:
		return
	car.load_one()
	for other in cops:
		if other.car == car and other.alive and not other.is_busy():
			return
	# Tout le monde est à bord : on repart.
	if GameState.wanted.is_wanted():
		car.start_pursuit()
	else:
		car.end_pursuit()


# --- Les policiers à pied -------------------------------------------------------------

func _step_cops(delta: float) -> void:
	var wanted := GameState.wanted
	var may_shoot := wanted.stars >= 2 and _player != null and not _player.is_down()
	var in_vehicle := heroine_in_vehicle()
	for cop: Cop in cops.duplicate():
		if not is_instance_valid(cop):
			cops.erase(cop)
			continue
		if not cop.alive:
			_dead_time[cop] = float(_dead_time.get(cop, 0.0)) + delta
		var target := _target_of(cop)
		if wanted.is_wanted() and cop.alive:
			match cop.state:
				Cop.State.PATROL, Cop.State.CROSS:
					if cop.global_position.distance_to(target) < 90.0 or cop.sees:
						cop.chase()
				Cop.State.CHASE, Cop.State.SHOOT:
					# Elle repart en voiture : on remonte en voiture.
					if in_vehicle and cop.car and cop.car.mode != TrafficCar.Mode.GONE \
							and cop.car.dismounted_time <= 0.0 and cop.global_position.distance_to(_heroine) > 16.0 \
							and cop.global_position.distance_to(cop.car.vehicle.global_position) < 45.0:
						cop.return_to_car()
		elif cop.alive and cop.state in [Cop.State.CHASE, Cop.State.SHOOT]:
			# Plus personne ne la cherche.
			if cop.car and cop.car.mode != TrafficCar.Mode.GONE:
				cop.state = Cop.State.RETURN
			else:
				cop.guard(cop.global_position)
		# Elle est dedans : ceux du dehors gardent la porte sans tirer.
		cop.step(delta, target, may_shoot and is_indoors(cop) == Interiors.inside)


func _remove_cop(cop: Cop) -> void:
	cops.erase(cop)
	_dead_time.erase(cop)
	if is_instance_valid(cop):
		cop.queue_free()


## Une balle de policier vers l'héroïne : touchée ou non selon la distance,
## sa vitesse et si elle est en voiture.
func cop_fire(cop: Cop, target: Vector3) -> void:
	var chest := heroine_chest() if target.distance_to(_heroine) < 0.5 else target + Vector3.UP * 1.25
	fire_at(cop.muzzle(), chest, cop, Cop.SHOOT_RANGE)
	cop.visual.recoil()


## Une balle de la police tirée de `muzzle` vers elle (`chest`) par `source`
## (un policier, une vedette, l'hélicoptère : J7), de portée `reach` m, la
## précision × `accuracy` ; `own` (son véhicule) n'arrête pas la balle. Sous
## l'eau, elle n'est jamais touchée.
func fire_at(muzzle: Vector3, chest: Vector3, source: Node, reach: float, accuracy := 1.0, own: CollisionObject3D = null) -> void:
	var d := muzzle.distance_to(chest)
	var chance := lerpf(ACCURACY.x, ACCURACY.y, clampf(d / reach, 0.0, 1.0)) * accuracy
	chance *= 1.0 - clampf(_heroine_vel.length() / 16.0, 0.0, 0.5)
	if heroine_in_vehicle():
		chance *= 0.45
	chance += 0.04 * maxi(GameState.wanted.stars - 2, 0)
	var weapon := WeaponCatalog.find(Cop.GUN)
	var hit := _rng.randf() < chance and not heroine_hidden() and _clear_shot(muzzle, chest, own)
	var dir := (chest - muzzle).normalized()
	var stop := chest
	if hit and _player:
		_player.hurt(SHOT_DAMAGE, "Abattue par la police")
		_fx.impact(chest, -dir, true)
	else:
		# Raté : la balle part à côté et finit dans le décor (ou dans l'eau).
		dir = Combat.spread(dir, 4.0, _rng)
		_shot_ray.from = muzzle
		_shot_ray.to = muzzle + dir * (d + 25.0)
		_shot_ray.exclude = [own.get_rid()] if own else []
		var wall := get_world_3d().direct_space_state.intersect_ray(_shot_ray)
		stop = wall["position"] if not wall.is_empty() else _shot_ray.to
		if not wall.is_empty():
			_fx.impact(stop, wall["normal"], false)
		elif Sea.active() and stop.y < Sea.height_at(stop.x, stop.z):
			stop = _water_hit(muzzle, stop)
	_fx.muzzle_flash(muzzle, dir, 0.8)
	_fx.tracer(muzzle, stop)
	_fx.play(weapon.sound if weapon else &"pistolet", muzzle, -2.0)
	# Les passants et les conducteurs autour prennent peur.
	EventBus.stimulus_emitted.emit(&"coup_de_feu", muzzle, 40.0, source)


## Une balle ratée qui finit sous la surface : elle s'arrête sur l'eau (le
## point de passage, à 0,5 m près).
static func _water_hit(from: Vector3, to: Vector3) -> Vector3:
	var lo := 0.0
	var hi := 1.0
	for i in 8:
		var mid := (lo + hi) * 0.5
		var p := from.lerp(to, mid)
		if p.y < Sea.height_at(p.x, p.z):
			hi = mid
		else:
			lo = mid
	return from.lerp(to, hi)


## Pas de mur (ni de voiture, sauf la sienne et celle du tireur) entre le
## canon et elle ?
func _clear_shot(from: Vector3, to: Vector3, own: CollisionObject3D = null) -> bool:
	_shot_ray.from = from
	_shot_ray.to = to
	var exclude: Array[RID] = []
	if _player:
		exclude.append(_player.get_rid())
		if _player.vehicle:
			exclude.append(_player.vehicle.get_rid())
	if own:
		exclude.append(own.get_rid())
	_shot_ray.exclude = exclude
	var hit := get_world_3d().direct_space_state.intersect_ray(_shot_ray)
	return hit.is_empty()


## Un policier est touché (par elle) : c'est un délit vu par la police.
func on_cop_hit(cop: Cop, from: Vector3, killed: bool) -> void:
	var offender: Node = _player if _player and from.distance_to(_heroine) < 6.0 else null
	if offender == null:
		return
	if killed:
		EventBus.crime_committed.emit(&"policier_tue", cop.global_position, 3, offender)
		_toast("Un policier à terre ! Toute la ville te cherche.", true)
	else:
		EventBus.crime_committed.emit(&"policier_agresse", cop.global_position, 2, offender)
	# Ses collègues ripostent.
	for other in cops:
		if other.alive and other.global_position.distance_to(cop.global_position) < 40.0:
			other.chase()


## Les véhicules qui roulent renversent les policiers à pied.
func _check_vehicle_hits() -> void:
	if cops.is_empty():
		return
	for node in get_tree().get_nodes_in_group(Vehicle.GROUP):
		var v := node as Vehicle
		if v == null or v.sleeping or v.freeze:
			continue
		var vel := v.linear_velocity
		if vel.length_squared() < 9.0:
			continue
		var half := v.data.body_size * 0.5
		for cop in cops:
			if not cop.is_hittable() or cop.global_position.distance_squared_to(v.global_position) > 36.0:
				continue
			var local := v.global_transform.affine_inverse() * (cop.global_position + Vector3.UP * 0.9)
			if absf(local.x) < half.x + 0.3 and absf(local.z) < half.z + 0.3 and local.y > -0.7 and local.y < 2.5:
				var was_alive := cop.alive
				cop.hit_by_vehicle(vel, v.global_position)
				v.apply_central_impulse(-vel.normalized() * minf(vel.length(), 20.0) * 60.0)
				EventBus.stimulus_emitted.emit(&"accident", cop.global_position, 30.0, v)
				if v.is_player_driven():
					var kind := &"policier_tue" if was_alive and not cop.alive else &"policier_agresse"
					EventBus.crime_committed.emit(kind, cop.global_position, 3, v.driver)


# --- La vue et les témoins -------------------------------------------------------------

func _update_sight() -> void:
	var wanted := GameState.wanted
	var target := heroine_chest()
	var any := false
	# Sous l'eau, personne ne la voit.
	var hidden := heroine_hidden()
	# Dans un bâtiment : seuls les policiers entrés à pied peuvent la voir.
	var indoors := Interiors.inside
	var hidden_outside := hidden or indoors
	for guard in coast_guards:
		if is_instance_valid(guard):
			guard.sees = not hidden_outside and guard.is_active() and guard.eye().distance_to(target) < CoastGuard.SIGHT * Weather.sight() \
					and _sees(guard.eye(), target, guard.boat)
			any = any or guard.sees
	if is_instance_valid(heli):
		heli.sees = not hidden_outside and heli.is_active() and heli.eye().distance_to(target) < PoliceHeli.SIGHT * Weather.sight() \
				and _sees(heli.eye(), target, heli.heli)
		any = any or heli.sees
	for car in cars:
		car.sees = false
		if car.mode == TrafficCar.Mode.GONE or car.crew <= 0 or hidden_outside:
			continue
		var eye := car.vehicle.global_position + Vector3.UP * 1.4
		if eye.distance_to(target) < CAR_SIGHT * Weather.sight() and _sees(eye, target):
			car.sees = true
			any = true
			# Une patrouille qui la voit se lance (si on la recherche).
			if wanted.is_wanted() and car.task == PoliceCar.Task.PATROL and pursuing_count() < UNITS[wanted.stars] + 1:
				car.start_pursuit()
	for cop in cops:
		cop.sees = false
		if not cop.is_target_valid() or hidden or indoors != is_indoors(cop):
			continue
		var eye := cop.global_position + Vector3.UP * 1.6
		var target_cop := (_target_of(cop) + Vector3.UP * 1.25) if indoors else target
		if eye.distance_to(target_cop) < COP_SIGHT * Weather.sight() and _sees(eye, target_cop):
			cop.sees = true
			any = true
			continue
		if indoors:
			continue
		if eye.distance_to(target) < COP_SIGHT * Weather.sight() and _sees(eye, target):
			cop.sees = true
			any = true
	if any:
		_seen_time = SEEN_GRACE


## Rien entre `eye` et `target` (le décor ; `own`, le véhicule de celui qui
## regarde, ne cache rien).
func _sees(eye: Vector3, target: Vector3, own: CollisionObject3D = null) -> bool:
	_ray.from = eye
	_ray.to = target
	_ray.exclude = [own.get_rid()] if own else []
	return get_world_3d().direct_space_state.intersect_ray(_ray).is_empty()


## Hauteur du sol (trottoir, chaussée) sous `p`, pour poser un policier.
func surface_height(p: Vector3) -> float:
	if p.y < Interiors.SURFACE_FROM:
		var y := GangCrew.floor_below(self, _floor_ray, p)
		return p.y if is_nan(y) else y
	if pedestrians:
		return pedestrians.surface_height(p)
	return map.ground_at(p.x, p.z) if map else p.y


## Un mur ou une voiture entre `from` et `to` ? (Le sol ne compte pas : les
## policiers à pied contournent les voitures au lieu de les traverser.)
func blocked(from: Vector3, to: Vector3) -> bool:
	if not is_inside_tree():
		return false
	_walk_ray.from = from
	_walk_ray.to = to
	var hit := get_world_3d().direct_space_state.intersect_ray(_walk_ray)
	return not hit.is_empty() and (hit["normal"] as Vector3).y <= 0.6


## Un délit en `at` sous les yeux de la police ? (Police le signale alors
## tout de suite, sans passer par une cabine.)
func witnessed(at: Vector3) -> bool:
	if not is_inside_tree():
		return false
	var target := at + Vector3.UP * 1.0
	for car in cars:
		if car.mode == TrafficCar.Mode.GONE or car.crew <= 0:
			continue
		var eye := car.vehicle.global_position + Vector3.UP * 1.4
		if eye.distance_to(target) < WITNESS_RANGE and _sees(eye, target):
			return true
	for cop in cops:
		if not cop.is_target_valid():
			continue
		var eye := cop.global_position + Vector3.UP * 1.6
		if eye.distance_to(target) < WITNESS_RANGE and _sees(eye, target):
			return true
	for guard in coast_guards:
		if is_instance_valid(guard) and guard.is_active() and guard.eye().distance_to(target) < WITNESS_SEA \
				and _sees(guard.eye(), target, guard.boat):
			return true
	if is_instance_valid(heli) and heli.is_active() and heli.eye().distance_to(target) < WITNESS_AIR \
			and _sees(heli.eye(), target, heli.heli):
		return true
	return false


# --- L'arrestation ---------------------------------------------------------------------

func _check_arrest(delta: float) -> void:
	var near := false
	if GameState.wanted.is_wanted() and _heroine_catchable():
		for cop in cops:
			var at := _target_of(cop)
			if is_indoors(cop) != Interiors.inside:
				continue
			if cop.is_target_valid() and cop.state in [Cop.State.CHASE, Cop.State.SHOOT, Cop.State.GUARD] \
					and Vector2(cop.global_position.x - at.x, cop.global_position.z - at.z).length() < ARREST_REACH \
					and absf(cop.global_position.y - at.y) < 2.5:
				near = true
				break
	elif GameState.wanted.is_wanted() and heroine_pinned() and not _player.is_dead():
		# Coincée en voiture : un policier à sa portière la sort de là.
		for cop in cops:
			if cop.is_target_valid() and cop.state in [Cop.State.CHASE, Cop.State.SHOOT, Cop.State.GUARD] \
					and distance_to_car(_player.vehicle, cop.global_position) < DOOR_REACH:
				near = true
				break
	if near:
		# À terre, c'est plus rapide.
		_arrest += delta * (2.0 if _player.is_down() else 1.0)
		if _arrest >= _arrest_time():
			_arrest = 0.0
			_player.arrest()
	else:
		_arrest = maxf(_arrest - delta * 1.5, 0.0)


## Plus long en voiture : le temps de redémarrer.
func _arrest_time() -> float:
	return PULL_TIME if heroine_in_vehicle() else ARREST_TIME


## Progression des menottes (0 à 1), pour l'écran.
func arrest_progress() -> float:
	return clampf(_arrest / _arrest_time(), 0.0, 1.0)


func _on_arrested() -> void:
	_arrest = 0.0
	if is_inside_tree():
		var audio := AudioStreamPlayer.new()
		audio.stream = PoliceSounds.get_sound(&"menottes")
		audio.finished.connect(audio.queue_free)
		add_child(audio)
		audio.play()


## Plus d'avis de recherche : les voitures rentrent dans le rang, les
## vedettes et l'hélicoptère s'en vont.
func _on_cleared(_reason: StringName) -> void:
	_arrest = 0.0
	for car in cars:
		if car.mode != TrafficCar.Mode.GONE and car.task == PoliceCar.Task.PURSUIT:
			car.end_pursuit()
	for guard in coast_guards:
		if is_instance_valid(guard):
			guard.leaving = true
	if is_instance_valid(heli):
		heli.leaving = true


# --- Les barrages ------------------------------------------------------------------------

func _update_roadblocks(delta: float) -> void:
	var wanted := GameState.wanted
	_roadblock_timer -= delta
	var limit := 2 if wanted.stars >= 5 else 1
	var placed := 0
	for block in roadblocks:
		if String(block.get("site", "")).is_empty():
			placed += 1
	if wanted.stars < ROADBLOCK_STARS or _roadblock_timer > 0.0 or placed >= limit:
		return
	if not heroine_in_vehicle() or _heroine_vel.length() < 8.0:
		return
	_roadblock_timer = 4.0
	if place_roadblock(_heroine_vel):
		_roadblock_timer = ROADBLOCK_EVERY


## Pose un barrage sur une route devant elle (dans la direction `heading`).
## Renvoie vrai s'il a trouvé la place.
func place_roadblock(heading: Vector3) -> bool:
	heading.y = 0.0
	if heading.length_squared() < 0.01 or traffic == null:
		return false
	heading = heading.normalized()
	var spot: Array = []
	for attempt in 4:
		var candidate := traffic.find_spawn(ROADBLOCK_AHEAD.x, ROADBLOCK_AHEAD.y, null, heading)
		if candidate.is_empty():
			continue
		var to: Vector3 = (candidate[2] as Vector3) - _heroine
		to.y = 0.0
		if to.normalized().dot(heading) > 0.75:
			spot = candidate
			break
	if spot.is_empty():
		return false
	build_roadblock(spot[0], spot[1], _heroine)
	_toast("Barrage de police devant !", true)
	return true


## Un barrage sur le tronçon `road` en `at_s` : `count` voitures en travers
## (deux : au milieu ; plus : réparties sur toute la largeur), un policier en
## faction derrière chacune (du côté opposé à `facing`) ; `site` : la route
## bouclée à cinq étoiles. Renvoie le barrage (ajouté à `roadblocks`).
func build_roadblock(road: int, at_s: float, facing: Vector3, count := 2, site := "") -> Dictionary:
	var pose: Array = IslandBuilder.road_point(map.roads[road], at_s)
	var center: Vector3 = pose[0]
	var along: Vector3 = pose[1]
	along.y = 0.0
	along = along.normalized()
	var across := Vector3(-along.z, 0.0, along.x)
	# Côté d'où elle arrive : les policiers se postent de l'autre côté.
	var toward_her := (facing - center).dot(along)
	var behind := -along if toward_her > 0.0 else along
	var block := {"cars": [], "at": center, "site": site}
	var width := map.roads[road].half_width
	var spread := minf(width * 0.5, 2.6) if count <= 2 else width * 0.7
	for i in count:
		var side := lerpf(-1.0, 1.0, float(i) / float(count - 1)) if count > 1 else 0.0
		var car := PoliceCar.new()
		car.units = self
		traffic.add_car(car, Services.PATROL_CAR, cop_look(), road, at_s, 1)
		_track(car)
		car.park(true)
		var offset := across * side * spread
		var p := center + offset + Vector3.UP * 0.5
		p.y = map.height_at(p.x, p.z) + 0.5
		var yaw := atan2(-across.x, -across.z) + signf(side) * 0.35
		car.vehicle.global_transform = Transform3D(Basis(Vector3.UP, yaw), p)
		car.vehicle.linear_velocity = Vector3.ZERO
		car.vehicle.angular_velocity = Vector3.ZERO
		car.vehicle.forget_impacts()
		car.vehicle.reset_physics_interpolation()
		(block["cars"] as Array).append(car)
		# Un policier en faction derrière chaque voiture.
		var guard_at := center + offset + behind * 3.2
		guard_at.y = surface_height(guard_at)
		car.crew = 1
		var cop := _new_cop(guard_at, atan2(-(-behind).x, -(-behind).z))
		cop.car = car
		cop.guard(guard_at)
		car.unload()
	# Pas de voiture de la circulation coincée dans le barrage.
	for other: TrafficCar in traffic.cars().duplicate():
		if other is PoliceCar or other.mode == TrafficCar.Mode.GONE:
			continue
		if other.vehicle.global_position.distance_to(center) < 12.0 + spread and not other.vehicle.is_player_driven():
			traffic.remove_car(other)
	roadblocks.append(block)
	return block


## Cinq étoiles (J7) : les routes de SEALS sont barrées, chacune quand elle
## est entre SEAL_NEAR et SEAL_RANGE m du barrage et qu'on ne le voit pas.
func _update_seals() -> void:
	if map == null or traffic == null or GameState.wanted.stars < SEAL_STARS:
		return
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var placed := false
	for seal: Array in SEALS:
		var site: String = seal[0]
		if not sealed(site).is_empty():
			continue
		var spot := seal_spot(map, seal)
		if spot.is_empty():
			continue
		var at: Vector3 = IslandBuilder.road_point(map.roads[spot[0]], spot[1])[0]
		var d := at.distance_to(_heroine)
		if d < SEAL_NEAR or d > SEAL_RANGE or _in_view(camera, at):
			continue
		build_roadblock(spot[0], spot[1], _heroine, int(seal[3]), site)
		placed = true
	if placed:
		_toast("Cinq étoiles : le port et l'aérodrome sont bouclés !", true)


## [tronçon, position] d'un barrage de SEALS, ou [] (route absente).
static func seal_spot(island: IslandMap, seal: Array) -> Array:
	var node: StringName = seal[1]
	for i in island.roads.size():
		var road := island.roads[i]
		if road.name != seal[0] or (road.from_node != node and road.to_node != node):
			continue
		var f: float = seal[2]
		return [i, road.length() * (f if road.from_node == node else 1.0 - f)]
	return []


## Le barrage de la route bouclée `site`, ou {}.
func sealed(site: String) -> Dictionary:
	for block in roadblocks:
		if block.get("site", "") == site:
			return block
	return {}


# --- Ménage ------------------------------------------------------------------------------

## Suit une voiture de police : elle sort des listes quand son véhicule
## disparaît (retiré par la circulation, téléportation...).
func _track(car: PoliceCar) -> void:
	cars.append(car)
	car.tree_exiting.connect(_forget.bind(car))


func _forget(car: PoliceCar) -> void:
	cars.erase(car)
	for block in roadblocks:
		(block["cars"] as Array).erase(car)
	for cop in cops:
		if cop.car == car:
			cop.car = null


func _cleanup() -> void:
	for car in cars:
		# Volée par l'héroïne : ce n'est plus une voiture de police active.
		if car.vehicle.is_player_driven() and car.mode != TrafficCar.Mode.GONE:
			car.mode = TrafficCar.Mode.GONE
			car.task = PoliceCar.Task.PARKED
	for block: Dictionary in roadblocks.duplicate():
		if (block["cars"] as Array).is_empty():
			roadblocks.erase(block)


func _despawn_far() -> void:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	for block: Dictionary in roadblocks.duplicate():
		var at: Vector3 = block["at"]
		var d := at.distance_to(_heroine)
		var gone := d > DESPAWN_ROADBLOCK or (not GameState.wanted.is_wanted() and d > 90.0 and not _in_view(camera, at))
		if not String(block.get("site", "")).is_empty():
			# Route bouclée : tant qu'elle a cinq étoiles et n'est pas trop loin.
			gone = d > DESPAWN_SEAL or (GameState.wanted.stars < SEAL_STARS and d > 90.0 and not _in_view(camera, at))
		if gone:
			for car: PoliceCar in (block["cars"] as Array).duplicate():
				_remove_car(car)
			roadblocks.erase(block)
	# Les voitures et les policiers d'un barrage partent avec lui.
	var posted := {}
	for block in roadblocks:
		for car: PoliceCar in block["cars"]:
			posted[car] = true
	for car: PoliceCar in cars.duplicate():
		if car.vehicle.is_player_driven() or posted.has(car):
			continue
		var d := car.vehicle.global_position.distance_to(_heroine)
		var far := DESPAWN_CAR
		if car.task == PoliceCar.Task.PATROL or car.mode == TrafficCar.Mode.GONE:
			far = DESPAWN_CAR * 0.9
		if d > far and not _in_view(camera, car.vehicle.global_position):
			_remove_car(car)
	for cop: Cop in cops.duplicate():
		var d := cop.global_position.distance_to(_target_of(cop))
		var dead_long := not cop.alive and float(_dead_time.get(cop, 0.0)) > BODY_TIME
		if cop.alive and cop.car and posted.has(cop.car):
			continue
		if (d > DESPAWN_COP or dead_long) and not _in_view(camera, cop.global_position):
			_remove_cop(cop)
	for guard: CoastGuard in coast_guards.duplicate():
		if not is_instance_valid(guard):
			coast_guards.erase(guard)
			continue
		var at := guard.boat.global_position if is_instance_valid(guard.boat) else guard.global_position
		var d := at.distance_to(_heroine)
		var far := DESPAWN_SEA if guard.is_active() else DESPAWN_SEA * 0.5
		if d > far and not _in_view(camera, at):
			coast_guards.erase(guard)
			guard.queue_free()
	if is_instance_valid(heli):
		var at := heli.heli.global_position
		if at.distance_to(_heroine) > DESPAWN_HELI and not _in_view(camera, at):
			heli.heli.queue_free()
			heli = null
	for wreck: Helicopter in heli_wrecks.duplicate():
		if not is_instance_valid(wreck):
			heli_wrecks.erase(wreck)
		elif wreck.global_position.distance_to(_heroine) > DESPAWN_HELI * 0.4 and not _in_view(camera, wreck.global_position):
			heli_wrecks.erase(wreck)
			wreck.queue_free()


func _remove_car(car: PoliceCar) -> void:
	_forget(car)
	if traffic:
		traffic.remove_car(car)


static func _in_view(camera: Camera3D, p: Vector3) -> bool:
	return camera != null and camera.is_position_in_frustum(p + Vector3.UP) and camera.global_position.distance_to(p) < 160.0


## Pour l'écran de debug : voitures (en poursuite, en barrage), agents à pied.
func debug_text() -> String:
	var active := 0
	var blocks := 0
	var nearest: PoliceCar = null
	for car in cars:
		if car.mode == TrafficCar.Mode.GONE:
			continue
		active += 1
		if car.task == PoliceCar.Task.BLOCK:
			blocks += 1
		if nearest == null or car.vehicle.global_position.distance_to(_heroine) < nearest.vehicle.global_position.distance_to(_heroine):
			nearest = car
	var text := "Police %d voitures (%d en poursuite, %d en barrage) · %d agents" % [active, pursuing_count(), blocks, _active_cops()]
	if nearest:
		text += "\nLa plus proche : %.0f m, %s%s" % [nearest.vehicle.global_position.distance_to(_heroine),
				PoliceCar.Task.keys()[nearest.task].to_lower(), ", la voit" if nearest.sees else ""]
	if heroine_in_vehicle() and _pinned > 0.0:
		text += " · coincée %.1f s" % _pinned
	var boats := 0
	for guard in coast_guards:
		if is_instance_valid(guard) and guard.is_active():
			boats += 1
	if boats > 0 or is_instance_valid(heli):
		text += "\nGarde-côtes %d%s · hélico %s" % [boats, " (en mer)" if heroine_at_sea() else "",
				("abattu" if heli.heli.is_wrecked() else ("la voit" if heli.sees else "la cherche")) if is_instance_valid(heli) else "non"]
	var sites := 0
	for block in roadblocks:
		if not String(block.get("site", "")).is_empty():
			sites += 1
	if sites > 0:
		text += " · %d route(s) bouclée(s)" % sites
	return text


## Pour le radar : [position, est_une_voiture] des policiers proches.
func blips() -> Array:
	var out: Array = []
	for car in cars:
		if car.mode != TrafficCar.Mode.GONE:
			out.append([car.vehicle.global_position, true])
	for cop in cops:
		if cop.alive:
			out.append([cop.global_position, false])
	for guard in coast_guards:
		if is_instance_valid(guard) and guard.is_active():
			out.append([guard.boat.global_position, true])
	if is_instance_valid(heli) and heli.is_active():
		out.append([heli.heli.global_position, true])
	return out


func _toast(text: String, force := false) -> void:
	if _toast_cd > 0.0 and not force:
		return
	_toast_cd = 5.0
	EventBus.toast_requested.emit(text)
