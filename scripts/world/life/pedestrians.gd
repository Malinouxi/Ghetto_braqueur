class_name Pedestrians
extends Node3D
## Les passants autour de l'héroïne.
##
## Ils apparaissent hors du champ de la caméra, dans un anneau autour d'elle,
## et disparaissent quand elle s'éloigne. Leur nombre dépend du quartier
## (ZoneData.pedestrian_density) et de l'heure (ZoneData.night_life).
## Certains sont déjà installés quelque part en arrivant : assis sur un banc,
## à l'arrêt de bus, dans une cabine, sur une serviette ; d'autres se baladent
## sur la plage ou nagent.
##
## C'est aussi ici qu'on regarde les voitures qui roulent : un passant sur la
## trajectoire saute de côté (s'il la voit à temps), sinon il est renversé.

## Un témoin qui allait appeler la police disparaît (trop loin de l'héroïne) :
## son appel aboutira quand même, dans `eta` secondes (voir Police).
signal caller_despawned(call_id: int, eta: float)

const MAX_ACTIVE := 44
const MAX_WALKERS := 26
## Gens installés sur des points au plus (Vie 2 : avec les groupes, perrons et
## dominos, ils prenaient toute la place des promeneurs en centre-ville).
const MAX_SEATED := 22
const MAX_BEACH := 10
const MAX_SWIMMERS := 3
const SPAWN_NEAR := 45.0
const SPAWN_FAR := 115.0
const DESPAWN := 150.0
## En dessous de cette distance, on n'apparaît pas dans le champ de la caméra.
const HIDDEN_SPAWN := 85.0
const TICK := 0.25
const SPAWNS_PER_TICK := 2
const SAMPLE_STEP := 10.0
const GRID := 40.0
const VISIBILITY := 140.0
const MAX_BLOOD := 16
## Au-delà de cette pluie, on se met à l'abri (Pedestrians._shelter) ; ceux
## qui bronzaient se lèvent au bout de quelques secondes (min, max).
const RAIN_LEAVE := 0.3
const RAIN_STAND_UP := Vector2(1.0, 6.0)
## Vitesse (m/s) à partir de laquelle une voiture renverse au lieu de bousculer.
const HIT_SPEED := 2.5
const CHANCE := {&"banc": 0.3, &"arret_bus": 0.35, &"cabine": 0.15, &"serviette": 0.55, &"stand": 0.45, &"rayon": 0.35,
		&"docker": 0.85, &"mecano": 0.75, &"sauveteur": 0.9, &"barman": 0.9, &"paillote": 0.4, &"marin": 0.8, &"plaisancier": 0.7,
		&"golfeur": 0.6, &"transat": 0.6, &"piscine": 0.5, &"galerie": 0.55, &"loueur": 0.9,
		&"guichetier": 0.95, &"client_banque": 0.6, &"bijoutier": 1.0, &"client_bijou": 0.5,
		&"croupier": 1.0, &"joueur": 0.7,
		&"groupe": 0.75, &"dominos": 0.7, &"perron": 0.45, &"mur": 0.4, &"boombox": 0.6}
const DURATION := {&"banc": Vector2(15, 45), &"arret_bus": Vector2(20, 60), &"cabine": Vector2(10, 25), &"serviette": Vector2(60, 240),
		&"stand": Vector2(10, 30), &"rayon": Vector2(8, 25), &"docker": Vector2(90, 300), &"mecano": Vector2(90, 300),
		&"sauveteur": Vector2(120, 400), &"barman": Vector2(120, 400), &"paillote": Vector2(30, 120), &"marin": Vector2(90, 300),
		&"plaisancier": Vector2(40, 150), &"golfeur": Vector2(40, 140), &"transat": Vector2(60, 240),
		&"piscine": Vector2(40, 120), &"galerie": Vector2(20, 70), &"loueur": Vector2(120, 400),
		&"guichetier": Vector2(120, 400), &"client_banque": Vector2(25, 80), &"bijoutier": Vector2(120, 400),
		&"client_bijou": Vector2(25, 80), &"croupier": Vector2(120, 400), &"joueur": Vector2(40, 160), &"groupe": Vector2(30, 90), &"dominos": Vector2(60, 240),
		&"perron": Vector2(30, 120), &"mur": Vector2(20, 80), &"boombox": Vector2(30, 120)}
## Points qui ont leurs gens à eux (tenue imposée) : les passants qui marchent
## ne s'y arrêtent pas.
const POINT_STYLES := {&"serviette": &"plage", &"docker": &"docker", &"mecano": &"docker", &"sauveteur": &"sauveteur",
		&"barman": &"plage", &"paillote": &"plage", &"marin": &"marin", &"plaisancier": &"riche", &"golfeur": &"golfeur",
		&"transat": &"plage", &"piscine": &"riche", &"loueur": &"sauveteur", &"guichetier": &"riche",
		&"bijoutier": &"riche", &"croupier": &"affaires", &"joueur": &"riche"}
## Points où l'on ne vient que s'il fait beau (bronzer).
const SUN_POINTS: Array[StringName] = [&"serviette", &"transat"]
## Points en plein air que la pluie vide (Weather) : bancs, golf, bord de la
## piscine, stands, la vie des trottoirs (StreetLife). Le reste (abri de bus, cabine, quais, comptoirs) tient bon.
const RAIN_SHY_POINTS: Array[StringName] = [&"banc", &"golfeur", &"piscine", &"stand", &"paillote", &"plaisancier",
		&"groupe", &"dominos", &"perron", &"boombox"]
## Part des promeneurs gardée sous une averse (Weather.rain = 1).
const RAIN_WALKERS := 0.35
const BLOOD_SHADER := preload("res://shaders/blood.gdshader")
## Ce que dit un passant racketté (affiché à l'écran).
const RACKET_LINES: Array[String] = [
	"« Prends tout, mais laisse-moi la photo de ma mère ! »",
	"« C'est tout ce que j'ai, je le jure sur Julio Iglesias ! »",
	"« Tiens, tiens ! De toute façon c'était l'argent du loyer... »",
	"« Pas le visage ! Prends le portefeuille, pas le visage ! »",
]

## Points où ses gars s'installent dans ses secteurs.
const HER_CREW_POINTS: Array[StringName] = [&"perron", &"mur"]

var map: IslandMap
## Pour savoir si une boutique est ouverte (facultatif : tout est ouvert sans).
var shops: Shops

var _rng := RandomNumberGenerator.new()
var _pool: Array[Pedestrian] = []
var _active: Array[Pedestrian] = []
var _kind := {}
var _frame := 0
var _aircraft := AircraftWatch.new(self)
var _timer := 0.0
var _player: Node3D
var _player_pos := Vector3.ZERO

var _road_ok := PackedByteArray()
var _node_roads := {}
var _sample_road := PackedInt32Array()
var _sample_s := PackedFloat32Array()
var _sample_side := PackedFloat32Array()
var _sample_pos := PackedVector3Array()
var _sample_weight := PackedFloat32Array()
var _sample_grid := {}
var _beach_pos := PackedVector3Array()
var _beach_grid := {}
var _swim_pos := PackedVector3Array()
var _point_grid := {}
var _point_user := {}
var _point_rolled := {}

var _blood: Array[MeshInstance3D] = []
var _blood_next := 0
var _blood_material: ShaderMaterial
var _ray := PhysicsRayQueryParameters3D.new()
## Distance minimale d'apparition sans caméra (plus courte juste après une
## téléportation : l'écran vient de changer, personne ne voit le monde se remplir).
var _near_limit := SPAWN_NEAR * 0.5
## Temps de calcul moyen par image (ms), pour le menu de debug.
var cost_ms := 0.0


func _ready() -> void:
	_rng.randomize()
	_ray.collision_mask = 1
	_index_roads()
	_index_sidewalks()
	_index_beach()
	for i in map.scenario_points.size():
		_grid_add(_point_grid, map.scenario_points[i].position, i)
	EventBus.stimulus_emitted.connect(_on_stimulus)
	_blood_material = ShaderMaterial.new()
	_blood_material.shader = BLOOD_SHADER


func active_count() -> int:
	return _active.size()


func active() -> Array[Pedestrian]:
	return _active


## Après une téléportation : on vide et on remplit tout de suite.
func refresh_now() -> void:
	_update_player()
	for ped in _active.duplicate():
		_despawn(ped)
	_point_rolled.clear()
	_near_limit = 6.0
	for i in 40:
		_tick(MAX_ACTIVE, false)
	_near_limit = SPAWN_NEAR * 0.5


func _physics_process(delta: float) -> void:
	var started := Time.get_ticks_usec()
	_update_player()
	_frame += 1
	_timer -= delta
	if _timer <= 0.0:
		_timer = TICK
		_tick(SPAWNS_PER_TICK, true)
	# Les passants lointains sont calculés moins souvent (ça ne se voit pas).
	for ped in _active:
		var d2 := ped.global_position.distance_squared_to(_player_pos)
		var every := 1 if d2 < 50.0 * 50.0 else (2 if d2 < 90.0 * 90.0 else 4)
		var acc: float = ped.get_meta(&"dt", 0.0) + delta
		if (_frame + ped.get_instance_id()) % every == 0:
			ped.set_meta(&"dt", 0.0)
			ped.step(acc)
		else:
			ped.set_meta(&"dt", acc)
	_check_vehicles()
	if _frame % AircraftWatch.EVERY == 0:
		_aircraft.update()
	cost_ms = lerpf(cost_ms, (Time.get_ticks_usec() - started) / 1000.0, 0.05)


func _update_player() -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Node3D
	if _player:
		# Dans un intérieur : la rue reste vivante devant la porte.
		_player_pos = Interiors.surface(_player.global_position)


# --- Apparition et disparition ---------------------------------------------------

func _tick(budget: int, hide_from_camera: bool) -> void:
	for ped in _active.duplicate():
		if ped.global_position.distance_to(_player_pos) > DESPAWN:
			_despawn(ped)
	for idx: int in _point_rolled.keys():
		if map.scenario_points[idx].position.distance_to(_player_pos) > DESPAWN:
			_point_rolled.erase(idx)
	var camera := get_viewport().get_camera_3d() if hide_from_camera else null
	if Weather.rain > RAIN_LEAVE:
		_shelter(get_viewport().get_camera_3d())
	var counts := {&"trottoir": 0, &"plage": 0, &"nage": 0, &"point": 0, &"fuite": 0}
	for ped in _active:
		counts[_kind[ped]] += 1
	# Gens déjà installés (bancs, serviettes...).
	budget = _roll_points(budget, camera, MAX_SEATED - counts[&"point"])
	if budget <= 0 or _active.size() >= MAX_ACTIVE:
		return
	var wanted := _wanted_walkers()
	if counts[&"trottoir"] < mini(wanted.x, MAX_WALKERS):
		for attempt in 6:
			if _spawn_walker(camera):
				budget -= 1
				break
	if budget > 0 and counts[&"plage"] < mini(wanted.y, MAX_BEACH):
		_spawn_beach(camera)
	if budget > 0 and counts[&"nage"] < mini(int(wanted.y / 3.0), MAX_SWIMMERS):
		_spawn_swimmer(camera)


## Nombre de passants voulus (trottoirs, plage) autour de l'héroïne.
func _wanted_walkers() -> Vector2i:
	var walkers := 0.0
	for idx in _grid_near(_sample_grid, _player_pos, SPAWN_FAR):
		if _sample_pos[idx].distance_to(_player_pos) <= SPAWN_FAR:
			walkers += _sample_weight[idx] * _time_factor(_zone_of(_sample_pos[idx]))
	var beach := 0.0
	var plage_zone := _zone_of(_player_pos)
	for idx in _grid_near(_beach_grid, _player_pos, SPAWN_FAR):
		if _beach_pos[idx].distance_to(_player_pos) <= SPAWN_FAR:
			beach += 0.12
	beach *= _sun_factor()
	if plage_zone == null:
		beach *= 0.5
	walkers *= lerpf(1.0, RAIN_WALKERS, Weather.rain)
	return Vector2i(roundi(walkers), roundi(beach))


func _time_factor(zone: ZoneData) -> float:
	if zone == null:
		return 0.0
	return lerpf(1.0, zone.night_life, DayNight.night)


## Monde à la plage : de 9 h à 18 h surtout, et pas sous la pluie.
func _sun_factor() -> float:
	return clampf(1.0 - DayNight.night * 1.5, 0.0, 1.0) * clampf(1.0 - Weather.rain * 1.5, 0.0, 1.0)


## Chance de s'installer à un point : la pluie vide ceux en plein air.
static func rain_factor(kind: StringName) -> float:
	return clampf(1.0 - Weather.rain * 1.2, 0.0, 1.0) if RAIN_SHY_POINTS.has(kind) else 1.0


func _zone_of(p: Vector3) -> ZoneData:
	return map.zone_at(p.x, p.z)


func _spawn_allowed(p: Vector3, camera: Camera3D) -> bool:
	var d := p.distance_to(_player_pos)
	if d < (_near_limit if camera == null else SPAWN_NEAR) or d > SPAWN_FAR:
		return false
	if camera and d < HIDDEN_SPAWN and camera.is_position_in_frustum(p + Vector3.UP):
		return false
	return true


func _spawn_walker(camera: Camera3D) -> bool:
	var near := _grid_near(_sample_grid, _player_pos, SPAWN_FAR)
	if near.is_empty():
		return false
	var idx := near[_rng.randi() % near.size()]
	var p := _sample_pos[idx]
	if not _spawn_allowed(p, camera):
		return false
	var zone := _zone_of(p)
	if zone == null or _rng.randf() > _time_factor(zone):
		return false
	# Près d'une frontière, il vient peut-être du quartier d'à côté.
	var origin := map.mixed_zone_at(p.x, p.z, _rng)
	var ped := _take(origin, &"trottoir")
	ped.reset(_look_for(origin), p, 0.0)
	ped.start_walking(_sample_road[idx], _sample_side[idx], _sample_s[idx], 1.0 if _rng.randf() < 0.5 else -1.0)
	return true


func _spawn_beach(camera: Camera3D) -> void:
	var near := _grid_near(_beach_grid, _player_pos, SPAWN_FAR)
	if near.is_empty():
		return
	var p := _beach_pos[near[_rng.randi() % near.size()]]
	if not _spawn_allowed(p, camera):
		return
	var zone := _zone_of(p)
	if zone == null:
		return
	var ped := _take(zone, &"plage")
	ped.reset(CharacterLook.random(&"plage", _rng), p, _rng.randf() * TAU)
	ped.start_wandering(p)


func _spawn_swimmer(camera: Camera3D) -> void:
	if _swim_pos.is_empty():
		return
	var p := _swim_pos[_rng.randi() % _swim_pos.size()]
	if not _spawn_allowed(p, camera) or _sun_factor() < 0.5:
		return
	var ped := _take(map.zones[0], &"nage")
	ped.reset(CharacterLook.random(&"plage", _rng), p, _rng.randf() * TAU)
	ped.start_swimming(p)


## Il pleut : on plie la serviette, on quitte le banc, et ceux qui étaient à
## la plage (ou des promeneurs en trop) rentrent dès qu'on ne les voit plus.
func _shelter(camera: Camera3D) -> void:
	var walkers := 0
	for ped in _active:
		if _kind[ped] == &"trottoir":
			walkers += 1
	var keep := _wanted_walkers().x
	for ped in _active.duplicate():
		if not ped.alive or ped.is_calling():
			continue
		var kind: StringName = _kind[ped]
		if ped.state == Pedestrian.State.USE and ped.point >= 0:
			var pk := map.scenario_points[ped.point].kind
			if (SUN_POINTS.has(pk) or RAIN_SHY_POINTS.has(pk)) and ped.timer > RAIN_STAND_UP.y:
				ped.timer = _rng.randf_range(RAIN_STAND_UP.x, RAIN_STAND_UP.y)
			continue
		var gone := kind == &"plage" or kind == &"nage"
		if kind == &"trottoir" and walkers > keep + 2 and ped.state == Pedestrian.State.WALK:
			gone = true
		if not gone:
			continue
		var seen := camera != null and camera.is_position_in_frustum(ped.global_position + Vector3.UP)
		if seen and ped.global_position.distance_to(_player_pos) < HIDDEN_SPAWN:
			continue
		if kind == &"trottoir":
			walkers -= 1
		_despawn(ped)


## Tire au sort une fois chaque banc / serviette / cabine proche : occupé ou non.
func _roll_points(budget: int, camera: Camera3D, room := MAX_SEATED) -> int:
	for idx in _grid_near(_point_grid, _player_pos, SPAWN_FAR):
		if budget <= 0 or room <= 0 or _active.size() >= MAX_ACTIVE:
			break
		if _point_rolled.has(idx) or _point_user.has(idx):
			continue
		var point := map.scenario_points[idx]
		if not _point_open(idx) or not _spawn_allowed(point.position, camera):
			continue
		_point_rolled[idx] = true
		var zone := map.zones[point.zone_index - 1]
		var chance: float = CHANCE.get(point.kind, 0.0)
		chance *= (_sun_factor() if SUN_POINTS.has(point.kind) else _time_factor(zone)) * rain_factor(point.kind)
		if _rng.randf() >= chance:
			continue
		var style: StringName = POINT_STYLES.get(point.kind, &"")
		if style == &"":
			style = StringName(zone.pedestrian_styles[_rng.randi() % zone.pedestrian_styles.size()])
		var ped := _take(zone, &"point")
		var look := CharacterLook.random(style, _rng)
		# Ses gars (Les Affaires 3/6) sur les perrons et contre les murs de ses
		# secteurs.
		var hers := HER_CREW_POINTS.has(point.kind) and Turf.owns_at(point.position.x, point.position.z)
		if hers:
			look = Turf.crew_look(look)
		ped.reset(look, point.position, point.yaw)
		ped.her_crew = hers
		_point_user[idx] = ped
		ped.start_using(idx, use_duration(idx) * _rng.randf_range(0.3, 1.0))
		budget -= 1
		room -= 1
	return budget


## Il s'en va pour de bon (recruté dans son équipe : un `Follower` prend sa place).
func dismiss(ped: Pedestrian) -> void:
	if _active.has(ped):
		_despawn(ped)


## Quelqu'un qui sort d'une voiture (braqué, accidenté) : il s'enfuit.
## `thrown` : jeté dehors par l'héroïne (il tombe d'abord).
func spawn_fleeing(look: CharacterLook, at: Vector3, heading: float, danger: Vector3, thrown: bool) -> Pedestrian:
	var zone := _zone_of(at)
	if zone == null:
		zone = map.zones[0]
	var ped := _take(zone, &"fuite")
	ped.reset(look, at, heading)
	ped.road = -1
	if thrown:
		var away := at - danger
		away.y = 0.0
		ped.hit(away.normalized() * 3.0 + Vector3.UP, danger)
	else:
		ped.alarm(danger)
	return ped


func _look_for(zone: ZoneData) -> CharacterLook:
	var styles := zone.pedestrian_styles
	var style := StringName(styles[_rng.randi() % styles.size()]) if not styles.is_empty() else &"moyen"
	return CharacterLook.random(style, _rng)


func _take(zone: ZoneData, kind: StringName) -> Pedestrian:
	var ped: Pedestrian
	if _pool.is_empty():
		ped = Pedestrian.new()
		ped.manager = self
		ped.visual.visibility_range_end = VISIBILITY
		add_child(ped)
	else:
		ped = _pool.pop_back()
		ped.visible = true
	ped.zone_index = map.zones.find(zone) + 1
	ped.add_to_group(Combat.TARGET_GROUP)
	_active.append(ped)
	_kind[ped] = kind
	return ped


func _despawn(ped: Pedestrian) -> void:
	if ped.is_calling():
		caller_despawned.emit(ped.call_id, ped.call_eta())
	if ped.point >= 0:
		release_point(ped.point)
		ped.point = -1
	ped.visual.release()
	ped.remove_from_group(Combat.TARGET_GROUP)
	ped.visible = false
	ped.body.collision_layer = 0
	ped.state = Pedestrian.State.DEAD
	_active.erase(ped)
	_kind.erase(ped)
	_pool.append(ped)


# --- Ce que les passants demandent ------------------------------------------------

## Position sur le trottoir : tronçon, côté (+1 / -1), abscisse, décalage.
func sidewalk_position(road: int, side: float, s: float, lateral: float) -> Vector3:
	var r := map.roads[road]
	var at: Array = IslandBuilder.road_point(r, s)
	var p: Vector3 = at[0]
	var d: Vector3 = at[1]
	var q := p + Vector3(-d.z, 0.0, d.x) * side * (r.half_width + IslandGenerator.WALK_OFFSET + lateral)
	q.y = map.height_at(q.x, q.z)
	return q


## Vecteur horizontal vers l'extérieur du côté +1 de la route, en `s`.
func sidewalk_outward(road: int, s: float) -> Vector3:
	var d: Vector3 = IslandBuilder.road_point(map.roads[road], s)[1]
	return Vector3(-d.z, 0.0, d.x)


## Portion de la route bordée de trottoir (hors carrefours).
func sidewalk_range(road: int) -> Vector2:
	var r := map.roads[road]
	return Vector2(r.trim_start + 1.0, r.length() - r.trim_end - 1.0)


## Trottoir suivant au carrefour du bout de la route : {"road", "side", "s", "dir"}.
func next_sidewalk(road: int, at_end: bool, from: Vector3) -> Dictionary:
	var r := map.roads[road]
	var node := r.to_node if at_end else r.from_node
	var options: Array = []
	for entry: Array in _node_roads.get(node, []):
		if entry[0] != road and _road_ok[entry[0]] == 1:
			options.append(entry)
	if options.is_empty():
		return {}
	var pick: Array = options[_rng.randi() % options.size()]
	var other: int = pick[0]
	var starts: bool = pick[1]
	var range_s := sidewalk_range(other)
	var s0 := range_s.x if starts else range_s.y
	var a := sidewalk_position(other, 1.0, s0, 0.0)
	var b := sidewalk_position(other, -1.0, s0, 0.0)
	var near_side := 1.0 if a.distance_squared_to(from) < b.distance_squared_to(from) else -1.0
	# Le plus souvent on reste au même coin de rue ; parfois on traverse.
	var chosen := near_side if _rng.randf() < 0.75 else -near_side
	return {"road": other, "side": chosen, "s": s0, "dir": 1.0 if starts else -1.0}


## Trottoir le plus proche d'un point : {"road", "side", "s"} ou vide.
func nearest_sidewalk(p: Vector3) -> Dictionary:
	var best := -1
	var best_d := INF
	for idx in _grid_near(_sample_grid, p, 60.0):
		var d := _sample_pos[idx].distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = idx
	if best < 0:
		return {}
	return {"road": _sample_road[best], "side": _sample_side[best], "s": _sample_s[best]}


## L'héroïne est juste devant : renvoie +1 / -1 (côté où s'écarter) ou 0.
func avoid_player(ped: Pedestrian) -> float:
	if ped.road < 0:
		return 0.0
	var d := ped.global_position - _player_pos
	d.y = 0.0
	if d.length_squared() > 1.6 * 1.6:
		return 0.0
	var along: Vector3 = IslandBuilder.road_point(map.roads[ped.road], ped.s)[1] * ped.dir
	if along.dot(-d) <= 0.0:
		return 0.0
	var out := sidewalk_outward(ped.road, ped.s) * ped.side
	return 1.0 if out.dot(d) >= 0.0 else -1.0


## Un passant qui marche décide peut-être de s'arrêter à un banc tout proche.
func try_scenario(ped: Pedestrian) -> bool:
	for idx in _grid_near(_point_grid, ped.global_position, 10.0):
		if _point_user.has(idx):
			continue
		var point := map.scenario_points[idx]
		if POINT_STYLES.has(point.kind) or point.indoor or point.position.distance_to(ped.global_position) > 7.0:
			continue
		if not _point_open(idx):
			continue
		if _rng.randf() < float(CHANCE.get(point.kind, 0.0)) * 0.6 * rain_factor(point.kind):
			_point_user[idx] = ped
			ped.point = idx
			ped.target = point.position
			ped.state = Pedestrian.State.GO_TO
			return true
	return false


## Les points d'une boutique ne servent qu'aux heures d'ouverture, et une
## cabine démolie ne sert plus à rien.
func _point_open(idx: int) -> bool:
	if Breakables.point_broken(idx):
		return false
	var point := map.scenario_points[idx]
	return point.shop < 0 or shops == null or shops.is_open(point.shop)


func use_duration(idx: int) -> float:
	var range_s: Vector2 = DURATION.get(map.scenario_points[idx].kind, Vector2(10, 30))
	return _rng.randf_range(range_s.x, range_s.y)


func release_point(idx: int) -> void:
	_point_user.erase(idx)


## `ped` prend la place (cabine) : celui qui l'occupait s'en va.
func claim_point(idx: int, ped: Pedestrian) -> void:
	var other := _point_user.get(idx) as Pedestrian
	if other and other != ped:
		other.alarm(ped.global_position)
		if other.point == idx:
			other.point = -1
	_point_user[idx] = ped


func ground_height(p: Vector3) -> float:
	return map.walk_height_at(p.x, p.z)


## Comme ground_height, mais sur la chaussée si on y est.
func surface_height(p: Vector3) -> float:
	return map.ground_at(p.x, p.z)


func is_beach(p: Vector3) -> bool:
	return map.surface_at(p.x, p.z) == Surfaces.Type.SAND and map.coast_distance_at(p.x, p.z) > 3.0


func beach_target_near(p: Vector3) -> Vector3:
	var near := _grid_near(_beach_grid, p, 40.0)
	for attempt in 6:
		if near.is_empty():
			break
		var q := _beach_pos[near[_rng.randi() % near.size()]] + Vector3(_rng.randf_range(-3, 3), 0, _rng.randf_range(-3, 3))
		if q.distance_to(p) < 40.0 and is_beach(q):
			return q
	return p + Vector3(_rng.randf_range(-4, 4), 0, _rng.randf_range(-4, 4))


func swim_target_near(p: Vector3) -> Vector3:
	for attempt in 6:
		var q := p + Vector3(_rng.randf_range(-12, 12), 0, _rng.randf_range(-12, 12))
		var c := map.coast_distance_at(q.x, q.z)
		if c < -6.0 and c > -35.0:
			return q
	return p


func ray(from: Vector3, to: Vector3) -> Dictionary:
	_ray.from = from
	_ray.to = to
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	# Le sol est géré à part : on ne garde que les murs.
	if hit.is_empty() or (hit["normal"] as Vector3).y > 0.6:
		return {}
	return hit


func on_death(ped: Pedestrian) -> void:
	EventBus.stimulus_emitted.emit(&"mort", ped.global_position, 25.0, ped)


## Braqué assez longtemps, il lâche son portefeuille (les billets tombent par
## terre, voir Pickups) ; les gens autour, eux, prennent peur.
func on_racket(ped: Pedestrian, by: Node) -> void:
	EventBus.stimulus_emitted.emit(&"racket", ped.global_position, 10.0, ped)
	EventBus.crime_committed.emit(&"racket", ped.global_position, 1, by)
	EventBus.toast_requested.emit(RACKET_LINES[_rng.randi() % RACKET_LINES.size()])


## Flaque de sang qui s'étale au sol.
func spawn_blood(at: Vector3, size: float) -> void:
	var pool: MeshInstance3D
	if _blood.size() < MAX_BLOOD:
		pool = MeshInstance3D.new()
		var quad := PlaneMesh.new()
		quad.size = Vector2(2, 2)
		quad.material = _blood_material
		pool.mesh = quad
		pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(pool)
		_blood.append(pool)
	else:
		pool = _blood[_blood_next]
		_blood_next = (_blood_next + 1) % MAX_BLOOD
	pool.global_position = at + Vector3.UP * 0.04
	pool.rotation.y = _rng.randf() * TAU
	pool.scale = Vector3.ONE * size
	pool.set_instance_shader_parameter(&"seed", _rng.randf())
	var tween := pool.create_tween()
	tween.tween_method(func(v: float) -> void: pool.set_instance_shader_parameter(&"spread", v), 0.15, 1.0, 3.5 * size)


func blood_count() -> int:
	return _blood.size()


# --- Véhicules : esquive ou choc -------------------------------------------------

func _check_vehicles() -> void:
	var moving: Array[Vehicle] = []
	for node in get_tree().get_nodes_in_group(Vehicle.GROUP):
		var v := node as Vehicle
		if v == null or v.sleeping or v.freeze:
			continue
		if v.linear_velocity.length_squared() < 0.5 or v.global_position.distance_squared_to(_player_pos) > DESPAWN * DESPAWN:
			continue
		moving.append(v)
	if moving.is_empty():
		return
	for ped in _active:
		if not ped.is_hittable() or ped.state == Pedestrian.State.SWIM:
			continue
		for v in moving:
			var rel := ped.global_position - v.global_position
			if rel.length_squared() > 20.0 * 20.0:
				continue
			if _test_vehicle(ped, v, rel):
				break


## Renvoie vrai si ce véhicule a fait quelque chose au passant.
func _test_vehicle(ped: Pedestrian, v: Vehicle, rel: Vector3) -> bool:
	var vel := v.linear_velocity
	var speed := vel.length()
	var local := v.global_transform.affine_inverse() * (ped.global_position + Vector3.UP * 0.9)
	var half := v.data.body_size * 0.5
	var top := v.data.ground_clearance + v.data.body_size.y + v.data.cabin_size.y + 0.6
	if absf(local.x) < half.x + 0.3 and absf(local.z) < half.z + 0.3 and local.y > -0.7 and local.y < top:
		if speed > HIT_SPEED:
			_run_over(ped, v)
		else:
			var push := rel
			push.y = 0.0
			ped.nudge(push.normalized() * 0.05)
		return true
	if ped.state == Pedestrian.State.DODGE or ped.state == Pedestrian.State.DOWN or speed < 6.0:
		return false
	# Trajectoire de la seconde qui vient.
	var ahead := vel * 1.1
	ahead.y = 0.0
	if rel.dot(ahead) <= 0.0:
		return false
	var flat := ped.global_position
	flat.y = v.global_position.y
	var closest := Geometry3D.get_closest_point_to_segment(flat, v.global_position, v.global_position + ahead)
	var off := flat - closest
	off.y = 0.0
	if off.length() > half.x + 1.1:
		return false
	# On ne tire au sort qu'une fois par voiture : l'a-t-il vue à temps ?
	var id := v.get_instance_id()
	if ped.get_meta(&"seen", 0) != id:
		ped.set_meta(&"seen", id)
		ped.set_meta(&"will_dodge", _rng.randf() < 0.7)
	if ped.get_meta(&"will_dodge", false):
		if off.length_squared() < 0.01:
			off = Vector3(-ahead.z, 0.0, ahead.x)
		ped.dodge(off.normalized())
		return true
	return false


func _run_over(ped: Pedestrian, v: Vehicle) -> void:
	var speed := v.linear_velocity.length()
	ped.hit(v.linear_velocity, v.global_position)
	# Le choc freine un peu la voiture.
	v.apply_central_impulse(-v.linear_velocity.normalized() * minf(speed, 20.0) * 60.0)
	EventBus.stimulus_emitted.emit(&"accident", ped.global_position, 30.0, v)
	if v.driver and v.driver.is_in_group(&"player"):
		EventBus.crime_committed.emit(&"pieton_renverse", ped.global_position, 2 if ped.alive else 3, v.driver)


func _on_stimulus(kind: StringName, origin: Vector3, radius: float, source: Node) -> void:
	for ped in _active:
		if ped == source or not ped.alive:
			continue
		if ped.global_position.distance_to(origin) <= radius and _rng.randf() < 0.85:
			ped.alarm(origin)


# --- Index ---------------------------------------------------------------------

func _index_roads() -> void:
	_road_ok.resize(map.roads.size())
	for i in map.roads.size():
		var r := map.roads[i]
		var ok: bool = IslandLayout.ROAD_TYPES[r.type]["buildings"] and r.length() - r.trim_start - r.trim_end > 6.0
		_road_ok[i] = 1 if ok else 0
		for end in 2:
			var node := r.from_node if end == 0 else r.to_node
			var list: Array = _node_roads.get(node, [])
			list.append([i, end == 0])
			_node_roads[node] = list


func _index_sidewalks() -> void:
	for i in map.roads.size():
		if _road_ok[i] == 0:
			continue
		var range_s := sidewalk_range(i)
		var s := range_s.x + SAMPLE_STEP * 0.5
		while s < range_s.y:
			for side: float in [1.0, -1.0]:
				var p := sidewalk_position(i, side, s, 0.0)
				var zone := map.zone_at(p.x, p.z)
				if zone == null or zone.pedestrian_density <= 0.0 or not map.is_land(p.x, p.z):
					continue
				_grid_add(_sample_grid, p, _sample_pos.size())
				_sample_road.append(i)
				_sample_side.append(side)
				_sample_s.append(s)
				_sample_pos.append(p)
				_sample_weight.append(zone.pedestrian_density * SAMPLE_STEP / 100.0)
			s += SAMPLE_STEP


func _index_beach() -> void:
	for j in range(0, map.depth, 2):
		for i in range(0, map.width, 2):
			var k := map.index(i, j)
			var zid := map.zone_ids[k]
			if zid == IslandMap.SEA or map.surfaces[k] != Surfaces.Type.SAND:
				continue
			var zone := map.zones[zid - 1]
			if not zone.pedestrian_styles.has("plage") or zone.pedestrian_density <= 0.0:
				continue
			var c := map.coast[k]
			if c < 5.0 or c > 50.0:
				continue
			var xz := map.vertex_position(i, j)
			var p := Vector3(xz.x, map.heights[k], xz.y)
			_grid_add(_beach_grid, p, _beach_pos.size())
			_beach_pos.append(p)
			if c < 20.0 and (i + j) % 6 == 0:
				var gx := map.coast_distance_at(xz.x + 4.0, xz.y) - map.coast_distance_at(xz.x - 4.0, xz.y)
				var gz := map.coast_distance_at(xz.x, xz.y + 4.0) - map.coast_distance_at(xz.x, xz.y - 4.0)
				var g := Vector2(gx, gz)
				if g.length_squared() > 0.01:
					var sea := xz - g.normalized() * (c + 15.0)
					if map.coast_distance_at(sea.x, sea.y) < -6.0:
						_swim_pos.append(Vector3(sea.x, 0.0, sea.y))


func _grid_add(grid: Dictionary, p: Vector3, idx: int) -> void:
	var cell := Vector2i(floori(p.x / GRID), floori(p.z / GRID))
	# Un tableau « Packed » sorti du dictionnaire est une copie : on le remet.
	var list: PackedInt32Array = grid.get(cell, PackedInt32Array())
	list.append(idx)
	grid[cell] = list


func _grid_near(grid: Dictionary, p: Vector3, radius: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var r := ceili(radius / GRID)
	var c := Vector2i(floori(p.x / GRID), floori(p.z / GRID))
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var list: PackedInt32Array = grid.get(c + Vector2i(dx, dz), PackedInt32Array())
			out.append_array(list)
	return out
