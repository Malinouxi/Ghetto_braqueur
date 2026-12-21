class_name Turf
extends Node
## Territoires (Les Affaires 3/6) : le ghetto, le port et le centre-ville
## découpés en secteurs (`IslandLayout.TURFS`), aux Requins du Bitume, aux
## Barracudas ou à elle (rose). Propriétaire : `GameState.flags["turf_<n>"]`
## (absent : celui du plan).
##
## Prendre un secteur : dans un secteur ennemi, trois de ses gars traînent
## au coin de la rue (`post`). Arme à la main, ils ne la laissent pas
## approcher ; abattus tous les trois, c'est la **guerre** : une mission sans
## seconde chance (`build_war`), trois vagues de plus en plus nombreuses (la
## dernière en rafales), puis 45 s à tenir dans le secteur. Gagnée : le
## secteur passe au rose.
##
## Ce qu'il rapporte : `INCOME` par jour et par secteur pris, que Chucho met
## de côté à la planque (plafond de trois jours) : elle le touche en dormant.
## Ses gars en rose sur les perrons et contre les murs (`crew_look`), et pas
## de racket sur ses business dans ses rues.
##
## Contre-attaques : certains jours, à une heure tirée, si elle est à moins de
## `DEFEND_RANGE` d'un secteur qu'elle a pris, la bande d'avant revient
## (`build_defense`) : 5 minutes pour la chasser, sinon le secteur est perdu.
## Tout prendre : « Reine du ghetto » (`QUEEN_BONUS`).

const CHISPA := &"chispa"
const REQUINS := &"requins"
const BARRACUDAS := &"barracudas"
const NAMES := {&"requins": "les Requins", &"barracudas": "les Barracudas", &"chispa": "toi"}
const COLORS := {
	&"requins": Color(0.15, 0.4, 0.95), &"barracudas": Color(0.15, 0.85, 0.8), &"chispa": Color(1.0, 0.35, 0.65),
}
const WAR_JOB := &"turf"
const DEFENSE_JOB := &"turf_defense"

const INCOME := 100
const CAP_DAYS := 3
const CASH_FLAG := "turf_caisse"
const DAY_FLAG := "turf_jour"
const ATTACK_FLAG := "turf_attaque_jour"
const QUEEN_FLAG := "reine_du_ghetto"
const QUEEN_BONUS := 5000

## Les guetteurs : combien, à quelle distance ils apparaissent et partent,
## à quelle distance ils réagissent à une arme à la main.
const LOITER_COUNT := 3
const LOITER_SPAWN := 140.0
const LOITER_CLEAR := 35.0
const LOITER_DESPAWN := 220.0
const ARMED_RANGE := 14.0
## Vagues de la guerre : nombre de gars.
const WAVES := [4, 5, 6]
const HOLD_TIME := 45.0
const WAR_REWARD := 500
## Les vagues arrivent de tant de mètres (pas sous son nez).
const RALLY := Vector2(45.0, 100.0)
const DEFEND_RANGE := 300.0
const DEFEND_TIME := 300.0
const DEFEND_COUNT := 5
const DEFEND_REWARD := 200
const ATTACK_CHANCE := 0.4
const ATTACK_HOURS := Vector2(10.0, 23.0)
const CHECK_EVERY := 0.5
## Espacement des places le long des rues d'un secteur (m).
const SPOT_STEP := 18.0
const PINK_TOP := Color(1.0, 0.35, 0.65)

static var current: Turf

var map: IslandMap
## Par secteur : places sur les trottoirs (monde) et le coin où traînent ses
## gars (`posts`).
var spots: Array = []
var posts: Array[Vector3] = []
## Le secteur visé par la guerre ou la contre-attaque en cours (−1 : aucun).
var war_sector := -1
var defense_sector := -1
var loiter: GangCrew
var loiter_sector := -1
var _timer := 0.0


static func count() -> int:
	return IslandLayout.TURFS.size()


static func turf_name(n: int) -> String:
	return IslandLayout.TURFS[n]["name"]


static func rect(n: int) -> Rect2:
	return IslandLayout.TURFS[n]["rect"]


## La bande d'avant (celle du plan).
static func first_gang(n: int) -> StringName:
	return IslandLayout.TURFS[n]["gang"]


static func gang_of(n: int) -> StringName:
	return StringName(GameState.flags.get("turf_%d" % n, String(first_gang(n))))


static func give_to(n: int, gang: StringName) -> void:
	GameState.flags["turf_%d" % n] = String(gang)


## Le secteur sous (x, z), ou −1.
static func sector_at(x: float, z: float) -> int:
	for n in count():
		if rect(n).has_point(Vector2(x, z)):
			return n
	return -1


static func owns_at(x: float, z: float) -> bool:
	var n := sector_at(x, z)
	return n >= 0 and gang_of(n) == CHISPA


## Secteurs pris (sans compter ceux qui étaient à elle au début).
static func taken_count() -> int:
	var total := 0
	for n in count():
		if gang_of(n) == CHISPA and first_gang(n) != CHISPA:
			total += 1
	return total


static func all_hers() -> bool:
	for n in count():
		if gang_of(n) != CHISPA:
			return false
	return true


## Le look d'un passant installé sur un perron ou contre un mur d'un de ses
## secteurs : ses gars, en blouson rose (sans tirage : la graine du point ne
## bouge pas).
static func crew_look(base: CharacterLook) -> CharacterLook:
	base.top = &"veste"
	base.colors[CharacterLook.Slot.TOP] = PINK_TOP
	return base


# --- Revenus -----------------------------------------------------------------------------

## La part des jours passés, mise de côté à la planque (plafond).
static func accrue() -> int:
	if not GameState.flags.has(DAY_FLAG):
		GameState.flags[DAY_FLAG] = GameState.day
		return 0
	var last := int(GameState.flags[DAY_FLAG])
	if GameState.day <= last:
		return 0
	GameState.flags[DAY_FLAG] = GameState.day
	var per_day := taken_count() * INCOME
	var before := int(GameState.flags.get(CASH_FLAG, 0))
	var after := mini(before + per_day * (GameState.day - last), maxi(per_day * CAP_DAYS, before))
	GameState.flags[CASH_FLAG] = after
	return after - before


## Elle dort à la planque : Chucho lui donne ce qu'il a mis de côté.
static func collect() -> int:
	accrue()
	var amount := int(GameState.flags.get(CASH_FLAG, 0))
	GameState.flags[CASH_FLAG] = 0
	GameState.add_money(amount)
	return amount


# --- Places --------------------------------------------------------------------------

func setup(new_map: IslandMap) -> void:
	map = new_map
	spots.clear()
	posts.clear()
	for n in count():
		var r := rect(n).grow(-6.0)
		var list: Array[Vector3] = []
		for road in map.roads:
			if road.bare:
				continue
			var next := 0.0
			for i in range(1, road.points.size() - 1):
				var p := road.points[i]
				if road.distances[i] < next or not r.has_point(Vector2(p.x, p.z)):
					continue
				next = road.distances[i] + SPOT_STEP
				var t := (road.points[i + 1] - road.points[i - 1])
				t.y = 0.0
				var side := Vector3(-t.z, 0.0, t.x).normalized()
				for k: float in [1.0, -1.0]:
					var q := p + side * k * (road.half_width + 1.0)
					var c := map.road_clearance_at(q.x, q.z).x
					if c < 0.4 or c > IslandGenerator.SIDEWALK - 0.3 or not r.has_point(Vector2(q.x, q.z)):
						continue
					q.y = map.ground_at(q.x, q.z)
					list.append(q)
		spots.append(list)
		var center := rect(n).get_center()
		var best := Vector3.INF
		for q in list:
			if best == Vector3.INF or Vector2(q.x, q.z).distance_to(center) < Vector2(best.x, best.z).distance_to(center):
				best = q
		if best == Vector3.INF:
			best = Vector3(center.x, map.ground_at(center.x, center.y), center.y)
		posts.append(best)


## D'où arrive une vague : une place du secteur entre RALLY.x et RALLY.y de
## `from`, la plus proche de 70 m ; sinon la plus loin.
func rally_point(n: int, from: Vector3) -> Vector3:
	var list: Array = spots[n]
	if list.is_empty():
		return posts[n]
	var best: Vector3 = list[0]
	var best_score := INF
	for q: Vector3 in list:
		var d := Vector2(q.x - from.x, q.z - from.z).length()
		var score := absf(d - 70.0) if d >= RALLY.x and d <= RALLY.y else 1000.0 - d
		if score < best_score:
			best_score = score
			best = q
	return best


# --- Vie du nœud -------------------------------------------------------------------------

func _ready() -> void:
	current = self
	EventBus.mission_passed.connect(_on_mission_passed)
	EventBus.mission_ended.connect(_on_mission_ended)


func _exit_tree() -> void:
	if current == self:
		current = null


func _physics_process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = CHECK_EVERY
	var world := IslandWorld.current
	if not is_instance_valid(world) or world.player == null:
		return
	accrue()
	var her := world.player.global_position
	update_loiterers(her, _armed(world.player))
	if world.day_night:
		try_attack(her, world.day_night.hour)


func _armed(p: Player) -> bool:
	if p == null or p.vehicle != null or p.combat == null:
		return false
	var w := p.combat.weapon()
	return w != null and w.is_gun()


## Les trois gars au coin d'un secteur ennemi proche ; abattus : la guerre.
func update_loiterers(her: Vector3, armed: bool) -> void:
	var missions := Missions.current
	var busy := missions == null or missions.run != null
	if is_instance_valid(loiter):
		var post := posts[loiter_sector]
		if loiter.alive_count() == 0 and not busy:
			var n := loiter_sector
			_drop_loiter()
			start_war(n)
			return
		if busy or her.distance_to(post) > LOITER_DESPAWN or gang_of(loiter_sector) == CHISPA:
			_drop_loiter()
			return
		loiter.aggro_range = ARMED_RANGE if armed else 0.0
		return
	if busy:
		return
	for n in count():
		if gang_of(n) == CHISPA:
			continue
		var d := her.distance_to(posts[n])
		if d < LOITER_SPAWN and d > LOITER_CLEAR:
			_spawn_loiter(n)
			return


func _spawn_loiter(n: int) -> void:
	var world := IslandWorld.current
	loiter = GangCrew.create(world) if is_instance_valid(world) else GangCrew.new()
	loiter.name = "Guetteurs"
	if loiter.map == null:
		loiter.map = map
	loiter.set_style(gang_of(n))
	loiter.aggro_range = 0.0
	add_child(loiter)
	loiter.spawn(posts[n], LOITER_COUNT)
	loiter_sector = n


func _drop_loiter() -> void:
	if is_instance_valid(loiter):
		if loiter.alive_count() == 0 or not loiter.hostile:
			loiter.queue_free()
		else:
			loiter.release()
	loiter = null
	loiter_sector = -1


# --- Guerre -------------------------------------------------------------------------

func start_war(n: int) -> void:
	var missions := Missions.current
	if missions == null or missions.run != null:
		return
	war_sector = n
	missions.start(build_war(n))


## La guerre du secteur `n` : trois vagues, puis tenir.
static func build_war(n: int) -> MissionData:
	var gang := gang_of(n)
	var data := MissionData.new()
	data.id = StringName("guerre_%d" % n)
	data.job = WAR_JOB
	data.giver = &""
	data.act = 0
	data.retry = false
	data.title = "Guerre de territoire : %s" % turf_name(n)
	data.reward = WAR_REWARD
	var steps: Array = []
	for w in WAVES.size():
		var e := StepEliminate.new()
		e.place = "turf:%d" % n
		e.count = WAVES[w]
		e.crew = StringName("vague_%d" % (w + 1))
		e.hostile = true
		e.style = gang
		e.rapid = w == WAVES.size() - 1
		e.text = "Vague %d sur %d" % [w + 1, WAVES.size()]
		if w == 0:
			e.provoke_lines = PackedStringArray(["requin|Tu veux notre rue ? Viens la chercher !"])
		steps.append(e)
	var hold := StepHold.new()
	hold.area = rect(n)
	hold.duration = HOLD_TIME
	hold.place = "turf:%d" % n
	hold.style = gang
	hold.text = "Tiens le secteur"
	steps.append(hold)
	data.steps = steps
	data.outro = PackedStringArray(["marisol|%s, c'est chez moi, maintenant. Dites-le à vos mères." % turf_name(n)])
	return data


# --- Contre-attaques -----------------------------------------------------------------

## L'heure de la contre-attaque du jour, ou −1.
static func attack_hour(day: int) -> float:
	if day < 2:
		return -1.0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("turf_%d" % day)
	if rng.randf() >= ATTACK_CHANCE:
		return -1.0
	return rng.randf_range(ATTACK_HOURS.x, ATTACK_HOURS.y)


## Un secteur pris, à portée, qu'on peut attaquer maintenant (−1 : aucun).
func attack_target(her: Vector3, hour: float) -> int:
	if war_sector >= 0 or defense_sector >= 0:
		return -1
	if int(GameState.flags.get(ATTACK_FLAG, -1)) == GameState.day:
		return -1
	var at := attack_hour(GameState.day)
	if at < 0.0 or hour < at:
		return -1
	var missions := Missions.current
	if missions == null or missions.run != null or GameState.wanted.stars > 2:
		return -1
	var best := -1
	var best_d := DEFEND_RANGE
	for n in count():
		if gang_of(n) != CHISPA or first_gang(n) == CHISPA:
			continue
		var d := her.distance_to(posts[n])
		if d < best_d:
			best_d = d
			best = n
	return best


func try_attack(her: Vector3, hour: float) -> int:
	var n := attack_target(her, hour)
	if n < 0:
		return -1
	GameState.flags[ATTACK_FLAG] = GameState.day
	defense_sector = n
	var gang := first_gang(n)
	EventBus.pager_message.emit(Businesses.PAGER_NUMBER, "%s attaquent %s ! Tu as 5 minutes." % [String(NAMES[gang]).capitalize(), turf_name(n)])
	Missions.current.start(build_defense(n))
	return n


static func build_defense(n: int) -> MissionData:
	var gang := first_gang(n)
	var data := MissionData.new()
	data.id = StringName("contre_attaque_%d" % n)
	data.job = DEFENSE_JOB
	data.giver = &""
	data.act = 0
	data.retry = false
	data.start_banner = false
	data.title = "Contre-attaque : %s" % turf_name(n)
	data.reward = DEFEND_REWARD
	var e := StepEliminate.new()
	e.place = "turf:%d" % n
	e.count = DEFEND_COUNT
	e.crew = &"contre_attaque"
	e.style = gang
	e.time_limit = DEFEND_TIME
	e.late_text = "Trop tard : %s ont repris %s." % [NAMES[gang], turf_name(n)]
	e.text = "Défends %s" % turf_name(n)
	data.steps = [e]
	data.outro = PackedStringArray(["marisol|Revenez quand vous voulez. Avec des renforts, cette fois."])
	return data


# --- Fin des guerres -----------------------------------------------------------------

func _on_mission_passed(data: Resource, _reward: int) -> void:
	var mission := data as MissionData
	if mission == null:
		return
	if mission.job == WAR_JOB and war_sector >= 0:
		var n := war_sector
		war_sector = -1
		give_to(n, CHISPA)
		if not GameState.flags.has(DAY_FLAG):
			GameState.flags[DAY_FLAG] = GameState.day
		EventBus.toast_requested.emit("%s est à toi ! Tes gars s'installent sur les perrons." % turf_name(n))
		check_queen()
		_save()
	elif mission.job == DEFENSE_JOB and defense_sector >= 0:
		defense_sector = -1


func _on_mission_ended() -> void:
	if war_sector >= 0:
		EventBus.toast_requested.emit("%s gardent %s." % [String(NAMES[gang_of(war_sector)]).capitalize(), turf_name(war_sector)])
		war_sector = -1
	if defense_sector >= 0:
		var n := defense_sector
		defense_sector = -1
		give_to(n, first_gang(n))
		_save()


func _save() -> void:
	var world := IslandWorld.current
	if is_instance_valid(world) and world.day_night:
		SaveGame.save(world.day_night.hour)


## Tout est à elle : la Reine du ghetto, une fois.
static func check_queen() -> bool:
	if not all_hers() or GameState.flags.get(QUEEN_FLAG, false):
		return false
	GameState.flags[QUEEN_FLAG] = true
	GameState.add_money(QUEEN_BONUS)
	SoundKit.ui(&"reussite", -2.0)
	EventBus.toast_requested.emit("¡ REINE DU GHETTO ! Tout Puerto Ghetto porte du rose. +%d $." % QUEEN_BONUS)
	return true
