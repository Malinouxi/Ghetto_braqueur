class_name Businesses
extends Node3D
## Les Affaires (1/6) : les business à vendre de Puerto Ghetto (BusinessData).
##
## Devant chacun, un panneau « SE VENDE » et son prix ; le bouton Action
## l'achète. À elle, il met chaque jour son rapport dans sa **caisse** (à
## partir du lendemain de l'achat, jours sautés compris), jusqu'à `cap_days`
## jours de rapport : elle vient la vider sur place. Son panneau devient le
## néon rose « DE LA CHISPA ».
##
## Avantages (`perk`) : −20 % sur le tuning de Fredo, commission du receleur
## réduite (vidéo-club), un cubano gratuit (soin complet) au food truck, un
## alibi par jour à la discothèque (une étoile de moins).
##
## Sauvegarde : `GameState.flags["affaires"]` = {id: {"jour": dernier jour
## compté, "caisse": somme dans la caisse, "eteint": jour d'un raid perdu}} ;
## un business absent n'est pas à elle. Le port (PortBusiness) garde son
## versement automatique.
##
## Raids (Les Affaires 2/6) : certains jours (`raid_hour`), à une heure tirée,
## le bipeur sonne : les Requins rackettent un de ses business qui a de
## l'argent dans sa caisse. Une petite mission sans seconde chance
## (`build_raid`) : y aller à temps, chasser la bande. Gagné : une prime. Raté
## (trop tard, morte, arrêtée) : la caisse est vidée et le néon reste éteint
## jusqu'au lendemain. Jamais en mission ni à plus de `RAID_MAX_STARS`
## étoiles, au plus un par jour (`flags["raid_jour"]`).

const PATHS: Array[String] = [
	"res://data/business/fredo.tres",
	"res://data/business/arcade.tres",
	"res://data/business/videoclub.tres",
	"res://data/business/foodtruck.tres",
	"res://data/business/saturno.tres",
]
const FLAG := "affaires"
## Dernier jour où l'alibi de la discothèque a servi.
const ALIBI_FLAG := "alibi_jour"

const PERK_TUNING := &"tuning"
const PERK_FENCE := &"receleur"
const PERK_CUBANO := &"cubano"
const PERK_ALIBI := &"alibi"
const TUNING_FACTOR := 0.8
const FENCE_DISCOUNT := 0.1

## Distance (m) au comptoir pour acheter, vider la caisse ou profiter.
const RANGE := 2.4
const CHECK_EVERY := 1.0
## Rose Chispa (comme le hors-bord du port).
const PINK := Color(1.0, 0.35, 0.65)
const SALE_COLOR := Color(1.0, 0.85, 0.3)
const SIGN_HEIGHT := 2.9
const SIGN_RANGE := 140.0
## Largeur au plus du panneau « SE VENDE » / « DE LA CHISPA » (Retours 1/5) :
## collé à la façade, à plat, au lieu de tourner avec la caméra (il
## traversait les murs).
const SIGN_WIDTH := 4.4
const SIGN_PIXEL := 0.0045
## Cabines (6/6) : les bornes de l'Arcade Galaxia (`ArcadePanel`).
const ARCADE := &"arcade"
const ARCADE_HINT := "Jouer aux bornes"
## Retours (3/5) : la borne du trottoir, ouverte à tous.
const CABINET_PRICE := 1
const CABINET_RANGE := 1.6
const CABINET_HINT := "Jouer à la borne : %d $"
const CABINET_FREE_HINT := "Jouer à la borne (gratuit)"
## Tableau des records dans la salle, à côté du comptoir (repère du bâtiment).
const BOARD_LOCAL := Vector3(2.4, 2.0, 0.0)

const RAID_FLAG := "raid_jour"
const RAID_JOB := &"raid"
## Un jour sur deux, entre ces heures.
const RAID_CHANCE := 0.5
const RAID_HOURS := Vector2(9.0, 22.0)
const RAID_MAX_STARS := 2
## Temps pour y aller (s) : au moins tant, plus le trajet à cette allure.
const RAID_TIME := 180.0
const RAID_PACE := 11.0
const RAID_REWARD := 300
const RAID_CREW := Vector2i(4, 6)
const PAGER_NUMBER := "555-0199"
const RAID_PAGES: Array[String] = [
	"Les Requins rackettent %s ! Fonce !",
	"%s : les Requins sont devant la caisse. Viens vite. Signé : le gérant.",
	"SOS %s. Les Requins. Ils ont des battes. Et des moustaches.",
]
const OFF_COLOR := Color(0.32, 0.26, 0.3)

const FILLED_TOAST := "Tes affaires ont rempli leurs caisses : %d $ à récupérer."
const COLLECT_LINES: Array[String] = [
	"Caisse vidée : +%d $. Le gérant compte ses doigts après la poignée de main.",
	"+%d $. « Tout est là, patronne. Enfin, presque tout. Enfin, tout. »",
	"+%d $ en petites coupures qui sentent le café et la peur.",
]
const CUBANO_TOAST := "Un cubano de Doña Pilar : jambon, porc, fromage, cornichon. Tu revis."
const ALIBI_TOAST := "Tout le Saturno jure que tu danses ici depuis 20 h. Une étoile de moins."

static var current: Businesses

## Les business, dans l'ordre de PATHS.
var list: Array[BusinessData] = []
## id → comptoir (repère monde), Vector3.INF si son bâtiment manque.
var counters := {}
## Où se pose le panneau de chaque business (face à la rue).
var sign_xf := {}
var _signs := {}
## Tableau des records des bornes (Cabines 6/6).
var board: Label3D
var board_at := Vector3.INF
## Devant la borne du trottoir de l'arcade (INF : pas d'arcade).
var cabinet_at := Vector3.INF
var _timer := 0.0
var _last_day := -1
## Le raid en cours (vide : aucun) et le gérant mains en l'air.
var raid_target := &""
var _manager: CharacterVisual


static func data_list() -> Array[BusinessData]:
	var out: Array[BusinessData] = []
	for path in PATHS:
		out.append(load(path) as BusinessData)
	return out


static func find(id: StringName) -> BusinessData:
	for b in data_list():
		if b.id == id:
			return b
	return null


static func _records() -> Dictionary:
	var r: Variant = GameState.flags.get(FLAG)
	if not r is Dictionary:
		r = {}
		GameState.flags[FLAG] = r
	return r


## Néon éteint aujourd'hui (raid perdu).
static func is_off(id: StringName) -> bool:
	var rec: Variant = _records().get(String(id))
	return rec is Dictionary and int(rec.get("eteint", -1)) == GameState.day


static func owns(id: StringName) -> bool:
	return _records().has(String(id))


static func owns_perk(perk: StringName) -> bool:
	for b in data_list():
		if b.perk == perk and owns(b.id):
			return true
	return false


## Ce qu'il y a dans la caisse (0 si ce n'est pas à elle).
static func cash_in(id: StringName) -> int:
	var rec: Variant = _records().get(String(id))
	return int(rec["caisse"]) if rec is Dictionary else 0


## Prix du tuning chez Fredo, associée ou pas.
static func tuning_price(price: int) -> int:
	return roundi(price * TUNING_FACTOR) if owns_perk(PERK_TUNING) else price


## Commission du receleur, vidéo-club ou pas.
static func fence_commission(base: float) -> float:
	return maxf(base - FENCE_DISCOUNT, 0.0) if owns_perk(PERK_FENCE) else base


## Remplit les caisses des jours passés (jusqu'au plafond). Renvoie ce qui a
## été ajouté en tout.
static func accrue() -> int:
	var added := 0
	var records := _records()
	for b in data_list():
		var rec: Variant = records.get(String(b.id))
		if not rec is Dictionary:
			continue
		var last := int(rec["jour"])
		if GameState.day <= last:
			continue
		var cap := b.income * b.cap_days
		var before := int(rec["caisse"])
		var after := mini(before + b.income * (GameState.day - last), maxi(cap, before))
		rec["caisse"] = after
		rec["jour"] = GameState.day
		added += after - before
	return added


## Pourquoi elle ne peut pas l'acheter (vide : elle peut).
static func buy_refusal(b: BusinessData) -> String:
	if owns(b.id):
		return "C'est déjà à toi."
	if GameState.wanted.is_wanted():
		return "Personne ne signe un acte de vente avec la police aux trousses."
	if Missions.current and Missions.current.run:
		return "Finis d'abord ce que tu as commencé."
	if not GameState.can_afford(b.price):
		return "%s : %d $. Reviens avec du liquide." % [b.display_name, b.price]
	return ""


## L'achète : renvoie [vrai si c'est fait, message].
static func buy(b: BusinessData) -> Array:
	var refused := buy_refusal(b)
	if not refused.is_empty() or not GameState.spend(b.price):
		return [false, refused]
	_records()[String(b.id)] = {"jour": GameState.day, "caisse": 0}
	if current:
		current._refresh_sign(b)
	var world := IslandWorld.current
	if is_instance_valid(world) and world.day_night:
		SaveGame.save(world.day_night.hour)
	return [true, b.sold_line]


## Vide la caisse : renvoie la somme (0 si vide ou pas à elle).
static func collect(b: BusinessData) -> int:
	var rec: Variant = _records().get(String(b.id))
	if not rec is Dictionary or int(rec["caisse"]) <= 0:
		return 0
	var amount := int(rec["caisse"])
	rec["caisse"] = 0
	GameState.add_money(amount)
	return amount


## L'avantage du business se sert ici et maintenant (cubano, alibi).
static func perk_ready(b: BusinessData) -> bool:
	if not owns(b.id):
		return false
	match b.perk:
		PERK_CUBANO:
			return GameState.health < GameState.MAX_HEALTH and not GameState.is_dead()
		PERK_ALIBI:
			var w := GameState.wanted
			return w.is_wanted() and not w.seen and int(GameState.flags.get(ALIBI_FLAG, -1)) != GameState.day
	return false


static func use_perk(b: BusinessData) -> String:
	if not perk_ready(b):
		return ""
	match b.perk:
		PERK_CUBANO:
			GameState.heal(GameState.MAX_HEALTH)
			return CUBANO_TOAST
		PERK_ALIBI:
			GameState.flags[ALIBI_FLAG] = GameState.day
			GameState.wanted.drop_star(&"alibi")
			return ALIBI_TOAST
	return ""


## Elle est devant la borne du trottoir de l'arcade.
func near_cabinet(at: Vector3) -> bool:
	return cabinet_at != Vector3.INF and Vector2(at.x - cabinet_at.x, at.z - cabinet_at.z).length() < CABINET_RANGE \
			and absf(at.y - cabinet_at.y) < 2.5


## Prix d'une partie à la borne : gratuit si l'arcade est à elle.
static func cabinet_price() -> int:
	return 0 if owns(ARCADE) else CABINET_PRICE


static func cabinet_hint() -> String:
	var p := cabinet_price()
	return CABINET_FREE_HINT if p == 0 else CABINET_HINT % p


## Action devant la borne : le panneau des jeux, au prix d'une partie.
static func play_cabinet() -> String:
	var p := cabinet_price()
	if p > 0 and not GameState.can_afford(p):
		return "Une partie, c'est %d $. Même ça, tu ne l'as pas ?" % p
	if ArcadePanel.current:
		ArcadePanel.current.open(p)
	return ""


## Texte du bouton Action devant le comptoir de `b` (vide : rien à faire).
static func hint_for(b: BusinessData) -> String:
	if not owns(b.id):
		return "Acheter %s : %d $" % [b.display_name, b.price]
	if perk_ready(b):
		return "Manger un cubano (gratuit)" if b.perk == PERK_CUBANO else "Alibi au Saturno (une étoile de moins)"
	var cash := cash_in(b.id)
	if cash > 0:
		return "Vider la caisse : %d $" % cash
	return ARCADE_HINT if b.id == ARCADE else ""


## Action devant le comptoir : achat, avantage ou caisse. Renvoie le message.
static func act(b: BusinessData) -> String:
	if not owns(b.id):
		return buy(b)[1]
	if perk_ready(b):
		return use_perk(b)
	var amount := collect(b)
	if amount <= 0:
		# Cabines (6/6) : les bornes de l'arcade, quand la caisse est vide.
		if b.id == ARCADE and ArcadePanel.current:
			ArcadePanel.current.open()
		return ""
	return COLLECT_LINES[randi() % COLLECT_LINES.size()] % amount


func setup(map: IslandMap) -> void:
	list = data_list()
	for b in list:
		counters[b.id] = Vector3.INF
		for svc in map.services:
			if svc.kind == b.building:
				var at := svc.transform() * LandmarkModel.counter_local(svc.kind)
				# (Le comptoir du food truck est sur sa terrasse, au niveau du plancher.)
				at.y = svc.position.y if svc.kind == LandmarkModel.FOODTRUCK else map.ground_at(at.x, at.z)
				counters[b.id] = at
				# Le panneau, à plat devant la façade, au-dessus du comptoir,
				# sans dépasser les bords du bâtiment.
				var local := LandmarkModel.counter_local(svc.kind)
				var half := LandmarkModel.size_of(svc.kind).x * 0.5 - SIGN_WIDTH * 0.5 - 0.3
				local.x = clampf(local.x, -half, half)
				var p := svc.transform() * local
				p.y = at.y + SIGN_HEIGHT
				sign_xf[b.id] = Transform3D(svc.transform().basis * Basis(Vector3.UP, PI), p)
				if b.id == ARCADE:
					var cab := svc.transform() * (LandmarkModel.arcade_cabinet_local() + Vector3(0.0, 0.0, -0.8))
					cab.y = map.ground_at(cab.x, cab.z)
					cabinet_at = cab
					board_at = svc.transform() * (LandmarkModel.counter_local(svc.kind) + BOARD_LOCAL)
					board_at.y = at.y + BOARD_LOCAL.y
				break


func _ready() -> void:
	current = self
	EventBus.mission_passed.connect(_on_mission_passed)
	EventBus.mission_ended.connect(_on_mission_ended)
	for b in list:
		var at: Vector3 = counters[b.id]
		if at == Vector3.INF:
			continue
		var label := Label3D.new()
		label.name = "Panneau_%s" % b.id
		label.font_size = 96
		label.pixel_size = SIGN_PIXEL
		label.outline_size = 14
		label.outline_modulate = Color(0.05, 0.05, 0.1)
		label.shaded = false
		label.visibility_range_end = SIGN_RANGE
		label.transform = sign_xf.get(b.id, Transform3D(Basis.IDENTITY, at + Vector3.UP * SIGN_HEIGHT))
		add_child(label)
		_signs[b.id] = label
		_refresh_sign(b)
	if board_at != Vector3.INF:
		board = Label3D.new()
		board.name = "Records_arcade"
		board.font_size = 48
		board.pixel_size = 0.004
		board.outline_size = 10
		board.outline_modulate = Color(0.05, 0.05, 0.1)
		board.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		board.shaded = false
		board.modulate = Color(0.3, 1.0, 0.85)
		board.visibility_range_end = 40.0
		board.position = board_at
		add_child(board)
		refresh_board()


func _exit_tree() -> void:
	if current == self:
		current = null


func _physics_process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = CHECK_EVERY
	var added := accrue()
	if added > 0:
		var total := 0
		for b in list:
			total += cash_in(b.id)
		EventBus.toast_requested.emit(FILLED_TOAST % total)
	if GameState.day != _last_day:
		_last_day = GameState.day
		for b in list:
			_refresh_sign(b)
	var world := IslandWorld.current
	if is_instance_valid(world) and world.day_night:
		try_raid(world.day_night.hour)


## Records des bornes, affichés dans la salle (vide si l'arcade n'est pas à elle).
func refresh_board() -> void:
	if board == null:
		return
	board.visible = owns(ARCADE)
	board.text = "RECORDS\nMouettes Invaders  %d\nTío Racer  %d" % [
		ArcadePanel.record(&"mouettes"), ArcadePanel.record(&"racer")]


func _refresh_sign(b: BusinessData) -> void:
	var label: Label3D = _signs.get(b.id)
	if label == null:
		return
	if b.id == ARCADE:
		refresh_board()
	if owns(b.id):
		label.text = "¡ DE LA CHISPA !"
		label.modulate = OFF_COLOR if is_off(b.id) else PINK
	else:
		label.text = "%s\n%d $" % [b.sale_sign, b.price]
		label.modulate = SALE_COLOR
	label.pixel_size = SignFit.pixel_size(label.text, label.font_size, label.outline_size, SIGN_WIDTH, SIGN_PIXEL)


## Le business dont le comptoir est devant elle (en `at`), ou null.
func near(at: Vector3) -> BusinessData:
	for b in list:
		var c: Vector3 = counters[b.id]
		if c != Vector3.INF and Vector2(at.x - c.x, at.z - c.z).length() < RANGE and absf(at.y - c.y) < 2.5:
			return b
	return null


# --- Raids (Les Affaires 2/6) ----------------------------------------------------------

## L'heure du raid du jour `day`, ou −1 s'il n'y en a pas (tirage fixe par
## jour : recharger la partie ne change rien). Jamais le premier jour.
static func raid_hour(day: int) -> float:
	if day < 2:
		return -1.0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("raid_%d" % day)
	if rng.randf() >= RAID_CHANCE:
		return -1.0
	return rng.randf_range(RAID_HOURS.x, RAID_HOURS.y)


## Pourquoi pas de raid maintenant (vide : il peut avoir lieu).
func raid_refusal(hour: float) -> String:
	if raid_target != &"":
		return "raid en cours"
	if int(GameState.flags.get(RAID_FLAG, -1)) == GameState.day:
		return "déjà un raid aujourd'hui"
	var at := raid_hour(GameState.day)
	if at < 0.0 or hour < at:
		return "pas l'heure"
	var missions := Missions.current
	if missions == null or missions.run != null:
		return "en mission"
	if GameState.wanted.stars > RAID_MAX_STARS:
		return "trop recherchée"
	if GameState.is_dead():
		return "à terre"
	if _raid_candidates().is_empty():
		return "rien à prendre"
	return ""


## Ses business qui ont de l'argent dans la caisse (un business vide
## n'intéresse personne), hors de ses secteurs (ses gars veillent).
func _raid_candidates() -> Array[BusinessData]:
	var out: Array[BusinessData] = []
	for b in list:
		var at: Vector3 = counters.get(b.id, Vector3.INF)
		if owns(b.id) and cash_in(b.id) > 0 and at != Vector3.INF and not Turf.owns_at(at.x, at.z):
			out.append(b)
	return out


## Lance le raid du jour si c'est le moment. Renvoie le business visé (null :
## pas de raid).
func try_raid(hour: float, rng: RandomNumberGenerator = null) -> BusinessData:
	if not raid_refusal(hour).is_empty():
		return null
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	# Plus il y a dans la caisse, plus ça les attire.
	var targets := _raid_candidates()
	var total := 0
	for b in targets:
		total += cash_in(b.id)
	var pick := rng.randi_range(1, total)
	var target := targets[0]
	for b in targets:
		pick -= cash_in(b.id)
		if pick <= 0:
			target = b
			break
	start_raid(target, rng)
	return target


func start_raid(b: BusinessData, rng: RandomNumberGenerator) -> void:
	var missions := Missions.current
	var counter: Vector3 = counters[b.id]
	var from := counter
	var world := IslandWorld.current
	var map: IslandMap = null
	if is_instance_valid(world):
		map = world.map
		if world.player:
			from = world.player.global_position
	GameState.flags[RAID_FLAG] = GameState.day
	raid_target = b.id
	EventBus.pager_message.emit(PAGER_NUMBER, RAID_PAGES[rng.randi() % RAID_PAGES.size()] % b.display_name)
	_show_manager(b)
	var data := build_raid(b, Jobs.route_length(map, from, counter), rng)
	missions.start(data)
	# La bande est déjà là quand elle arrive (pas surgie sous ses yeux).
	var fight := data.steps[1] as StepEliminate
	if missions.run:
		missions.run.spawn_crew(fight.crew, counter, fight.count, false, 0.0, fight.style, fight.open_ground)


## La mission du raid : y aller à temps, puis chasser la bande.
static func build_raid(b: BusinessData, distance: float, rng: RandomNumberGenerator) -> MissionData:
	var data := MissionData.new()
	data.id = StringName("raid_%s" % b.id)
	data.job = RAID_JOB
	data.giver = &""
	data.act = 0
	data.retry = false
	data.start_banner = false
	data.title = "Racket : %s" % b.display_name
	data.reward = RAID_REWARD
	var go := StepGoTo.new()
	go.place = "affaire:%s" % b.id
	go.radius = 18.0
	go.time_limit = maxf(RAID_TIME, distance / RAID_PACE + 40.0)
	go.text = "Les Requins rackettent %s : vas-y !" % b.display_name
	go.late_text = "Trop tard : les Requins ont vidé la caisse de %s." % b.display_name
	var fight := StepEliminate.new()
	fight.place = "affaire:%s" % b.id
	fight.count = rng.randi_range(RAID_CREW.x, RAID_CREW.y)
	fight.crew = &"racket"
	fight.text = "Chasse les Requins"
	fight.provoke_lines = PackedStringArray(["requin|C'est notre rue, Chispa. Ta caisse aussi, maintenant."])
	data.steps = [go, fight]
	data.outro = PackedStringArray(["gerant|¡ Gracias, patrona ! La caisse est intacte. Moi, un peu moins."])
	return data


## Le gérant, mains en l'air devant son comptoir, le temps du raid.
func _show_manager(b: BusinessData) -> void:
	_hide_manager()
	var counter: Vector3 = counters[b.id]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(b.id)
	var v := CharacterVisual.new()
	v.name = "Gerant"
	v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	v.visibility_range_end = 90.0
	add_child(v)
	v.setup(CharacterLook.random(&"ghetto", rng))
	v.top_level = true
	v.global_position = counter
	v.set_pose(CharacterVisual.Pose.HANDS_UP, true)
	_manager = v


func _hide_manager() -> void:
	if is_instance_valid(_manager):
		_manager.queue_free()
	_manager = null


func _on_mission_passed(data: Resource, _reward: int) -> void:
	var mission := data as MissionData
	if mission == null or mission.job != RAID_JOB or raid_target == &"":
		return
	raid_target = &""
	_hide_manager()


## Raid perdu (trop tard, morte, arrêtée, abandonné) : caisse vidée, néon
## éteint jusqu'au lendemain.
func _on_mission_ended() -> void:
	if raid_target == &"":
		return
	var b := find(raid_target)
	raid_target = &""
	_hide_manager()
	var rec: Variant = _records().get(String(b.id))
	if rec is Dictionary:
		var lost := int(rec["caisse"])
		rec["caisse"] = 0
		rec["eteint"] = GameState.day
		_refresh_sign(b)
		EventBus.toast_requested.emit("Les Requins sont repartis avec la caisse de %s : −%d $." % [b.display_name, lost])
