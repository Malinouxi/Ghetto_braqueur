class_name IslandWorld
extends Node3D
## Scène principale : génère Puerto Ghetto, la construit, place l'héroïne.
##
## La génération (données pures) tourne dans un fil d'exécution séparé pendant
## que l'écran de chargement s'affiche ; la construction des nœuds se fait
## ensuite par morceaux, en rendant la main à chaque étape.
##
## Ici aussi : téléportation (menu de debug) et quartier courant (bannière).
## La mer (houle, nage, courant du bord) : voir Sea et Player.
##
## Arguments de ligne de commande (après « -- ») pour les captures :
## --at=<lieu> (ex. --at=Centre-ville), --hour=<heure>, --yaw=<degrés>,
## --gps=<lieu> (destination du GPS), --map (ouvre la carte, géré par le HUD),
## --titre (écran titre), --pause (menu pause), --reglages (ses réglages),
## --carnet (le carnet du menu pause), --cadran (le cadran d'une cabine),
## --arcade[=mouettes|racer] (les bornes de l'Arcade Galaxia, une partie lancée),
## --overview=x,z,hauteur,cap,inclinaison[,délai] (vue aérienne fixe, tout
## affiché ; avec un délai en secondes, elle ne prend la main qu'ensuite),
## --near=<objet>[,distance] (se place devant l'objet de ce type le plus proche,
## ex. --near=banc, feu, poteau, vitrine, parking, pub, muret, grillage,
## barbele, saut (un tremplin), cabane, export (le panneau de Don Chatarra),
## conteneurs (les caisses pour y grimper), villa (portail d'une villa à
## piscine), pavillon (des flamants sur la pelouse), echelle (dans l'eau, au
## pied d'une échelle de quai), location (le stand des jet-skis), bateau (un
## bateau amarré), helistation (à côté de l'hélicoptère d'une aire), avion
## (à côté d'une avionnette de l'aérodrome), echelle_toit (au pied de l'échelle du toit de l'hôpital)), --rallye[=véhicule] (course lancée),
## --eboueurs (un camion poubelle part juste devant elle), --urgence=feu|malaise|bagarre (ou une histoire : voleur, montres, mariage...),
## --watch-traffic[=style] (fige la circulation au bout de 4 s et
## regarde la voiture la plus proche, du style donné : tow, moto, van...), --bench=<secondes> (mesure moyenne,
## puis quitte), --quit-after-ready=<images> (quitte
## après N images à 60 i/s), --new-game (ignore la sauvegarde),
## --mission=<id> (lance une mission) ou --mission=offre:<donneur>,
## --weather=pluie|brouillard|beau (météo forcée tout de suite),
## --endurance=<minutes> (tour de l'île, une ligne de mesures par minute),
## --walk=x,y (elle marche toute seule : joystick tenu, -1 à 1, y < 0 = devant),
## --boat=<fichier> (à bord d'un bateau de data/boats, dans l'eau la plus proche),
## --large (en jet-ski, à côté du bateau au large le plus proche, arrêté),
## --heli=<fichier>[,altitude] (aux commandes d'un hélicoptère de
## data/aircraft, devant elle, en vol stationnaire à tant de mètres du sol),
## --avion=<fichier>[,altitude] (aux commandes d'un avion de data/aircraft :
## au bout de la piste, prêt à décoller, ou en vol à tant de mètres du sol),
## --etoiles=N (recherchée à N étoiles, deux secondes après le chargement :
## garde-côtes, hélicoptère de police, routes bouclées).

const SPAWN := "Planque (Ghetto)"
## Véhicules demandés au menu de debug gardés en même temps.
const MAX_SPAWNED := 4
## Test d'endurance (--endurance=minutes) : secondes passées à chaque lieu.
const ENDURANCE_STOP := 40.0

static var current: IslandWorld

var map: IslandMap
var day_night: DayNight
var weather: Weather
var parked_cars: ParkedCars
var moorings: Moorings
var sea_traffic: SeaTraffic
var aircraft_spots: AircraftSpots
var pedestrians: Pedestrians
var traffic: Traffic
var shops: Shops
var services: Services
var pickups: Pickups
var police: Police
var breakables: Breakables
var hideout: Hideout
## Intérieurs visitables (mairie, musée, école, bunker).
var interiors: Interiors
var missions: Missions
var jobs: Jobs
var rally: Rally
## Courses en mer et dans les airs (J7).
var boat_race: BoatRace
var air_race: AirRace
## Courses de rue la nuit (Bitume 6/6), une par lieu de L.STREET_RACES.
var street_races: Array[StreetRace] = []
var stunt_jumps: StuntJumps
var lookouts: Lookouts
## Score de cascades (Bitume).
var stunt_score: StuntScore
## Tremplins flottants (J7).
var sea_jumps: SeaJumps
var export_list: ExportList
## Vigiles armés du port et de l'aérodrome (J6).
var site_guards: Array[SiteGuards] = []
var workshop: Workshop
## Garage de la planque (Bitume 5/6).
var garage: Garage
## Les business à vendre (Les Affaires 1/6).
var businesses: Businesses
## Le casino de Don Fortuna (Acte 4).
var casino: Casino
var turf: Turf
var squad: Squad
var payphones: PayphoneCalls
## Cassettes et flamants de Don Fortuna (Cabines 2/6).
var collection: Collection
## Le carnet et les codes de triche (Cabines 3/6).
var stats: Stats
var cheats: Cheats
var gps: Gps
## Carte dessinée (radar et carte plein écran).
var map_painter: IslandMapImage
var map_texture: ImageTexture
var is_ready := false
## Musique et ambiances (J9).
var music: MusicDirector
## Pompiers, ambulance, contrôles de police (jalon « Vie »).
var emergencies: Emergencies
## Tournée du camion poubelle (jalon « Vie »).
var garbage: GarbageRound
## Écran titre (J9), créé au premier affichage.
var title_screen: TitleScreen

var _loading: CanvasLayer
var _progress: ProgressBar
var _zone: ZoneData
var _zone_timer := 0.0
## --walk=x,y : joystick tenu (captures).
var _debug_walk := Vector2.ZERO
var _spawned: Array[Vehicle] = []

@onready var player: Player = $Player


func _ready() -> void:
	current = self
	player.process_mode = Node.PROCESS_MODE_DISABLED
	_show_loading()
	await get_tree().process_frame
	await get_tree().process_frame
	var generator := IslandGenerator.new()
	generator.load_zones()
	# Pas de lambda ici : une lambda créée dans une coroutine et appelée depuis
	# un autre fil fait planter Godot. On relit `generator.map` une fois fini.
	await _run_in_thread(generator.generate, 25.0)
	map = generator.map
	print("Île générée en %d ms : %s" % [roundi(_sum(generator.timings)), generator.timings])
	map_painter = IslandMapImage.new(map)
	await _run_in_thread(map_painter.paint, 30.0)
	map_texture = ImageTexture.create_from_image(map_painter.image)
	var started := Time.get_ticks_msec()
	var builder := IslandBuilder.new(map)
	add_child(builder.root)
	await builder.build(get_tree(), func(f: float) -> void: _progress.value = 30.0 + f * 65.0)
	print("Île construite en %d ms" % (Time.get_ticks_msec() - started))
	day_night = DayNight.new()
	day_night.name = "JourNuit"
	add_child(day_night)
	var resumed := _load_save()
	weather = Weather.new()
	weather.name = "Meteo"
	add_child(weather)
	# Traces des explosions (v1.1) : prêtes avant la partie.
	add_child(ScorchMarks.new())
	music = MusicDirector.new()
	music.name = "Musique"
	music.world = self
	add_child(music)
	var boomboxes := Boomboxes.create(map)
	boomboxes.music = music
	boomboxes.day_night = day_night
	boomboxes.target = player
	add_child(boomboxes)
	var street_sounds := StreetSounds.create(map)
	street_sounds.music = music
	street_sounds.day_night = day_night
	street_sounds.target = player
	add_child(street_sounds)
	parked_cars = ParkedCars.new()
	parked_cars.name = "VoituresGarees"
	parked_cars.map = map
	add_child(parked_cars)
	moorings = Moorings.new()
	moorings.name = "Amarres"
	moorings.map = map
	add_child(moorings)
	sea_traffic = SeaTraffic.new()
	sea_traffic.name = "BateauxAuLarge"
	add_child(sea_traffic)
	aircraft_spots = AircraftSpots.new()
	aircraft_spots.name = "Aeronefs"
	aircraft_spots.map = map
	add_child(aircraft_spots)
	pedestrians = Pedestrians.new()
	pedestrians.name = "Passants"
	pedestrians.map = map
	add_child(pedestrians)
	traffic = Traffic.new()
	traffic.name = "Circulation"
	traffic.map = map
	traffic.pedestrians = pedestrians
	add_child(traffic)
	emergencies = Emergencies.new()
	emergencies.map = map
	emergencies.traffic = traffic
	emergencies.pedestrians = pedestrians
	emergencies.target = player
	add_child(emergencies)
	garbage = GarbageRound.new()
	garbage.traffic = traffic
	garbage.day_night = day_night
	add_child(garbage)
	shops = Shops.new()
	shops.name = "Boutiques"
	shops.map = map
	add_child(shops)
	pedestrians.shops = shops
	services = Services.new()
	services.name = "Services"
	services.map = map
	services.far = builder.far
	add_child(services)
	interiors = Interiors.new()
	interiors.name = "Interieurs"
	interiors.world = self
	interiors.map = map
	add_child(interiors)
	pickups = Pickups.new()
	pickups.name = "Ramassage"
	pickups.map = map
	add_child(pickups)
	emergencies.pickups = pickups
	if not GameState.arsenal.has(&"batte"):
		pickups.place_weapon(&"batte", bat_spot())
	var cabin: Dictionary = map.wild_spots.get(Wilds.CABIN, {})
	if cabin.has("stash"):
		pickups.place_stash(Wilds.STASH_FLAG, cabin["stash"] + Vector3.UP * 0.95, Wilds.STASH_MONEY,
				"Le magot de l'ermite : %d $ en billets de 1979. Il n'en aura plus besoin." % Wilds.STASH_MONEY)
	if map.islet.has("stash"):
		pickups.place_stash(Islet.STASH_FLAG, map.islet["stash"] + Vector3.UP * 0.95, Islet.STASH_MONEY,
				"La caisse des contrebandiers : %d $ sous les bananes. Les bananes, on les laisse." % Islet.STASH_MONEY)
	if map.wild_coast.has("cave"):
		pickups.place_stash(WildCoast.STASH_FLAG, map.wild_coast["cave"]["stash"] + Vector3.UP * 0.95, WildCoast.STASH_MONEY,
				"Le trésor du Capitán Pata de Palo : %d $. Il t'en veut, mais il ne dit rien." % WildCoast.STASH_MONEY)
	police = Police.new()
	police.name = "Police"
	police.map = map
	police.pedestrians = pedestrians
	police.traffic = traffic
	police.tracked = actor_position
	add_child(police)
	breakables = Breakables.new()
	breakables.map = map
	breakables.prop_slots = builder.prop_slots
	breakables.pool_slots = builder.pool_slots
	breakables.palm_slots = builder.palm_slots
	breakables.pickups = pickups
	breakables.traffic = traffic
	breakables.shops = shops
	breakables.tracked = actor_position
	add_child(breakables)
	for svc in map.services:
		if svc.kind == LandmarkModel.GARAGE and workshop == null:
			workshop = Workshop.new()
			workshop.name = "Atelier"
			workshop.setup(svc, map)
			add_child(workshop)
		if svc.kind == LandmarkModel.PLANQUE:
			hideout = Hideout.new()
			hideout.name = "Planque"
			hideout.world = self
			hideout.setup(svc)
			add_child(hideout)
			garage = Garage.new()
			garage.name = "GarageDeLaPlanque"
			garage.setup(hideout.door, map, parked_cars)
			add_child(garage)
	gps = Gps.new()
	gps.name = "GPS"
	gps.map = map
	gps.tracked = actor_position
	add_child(gps)
	missions = Missions.new()
	missions.name = "Missions"
	missions.world = self
	add_child(missions)
	var port_business := PortBusiness.new()
	port_business.name = "AffairesDuPort"
	port_business.world = self
	add_child(port_business)
	businesses = Businesses.new()
	businesses.name = "Affaires"
	businesses.setup(map)
	add_child(businesses)
	casino = Casino.new()
	casino.name = "Casino"
	casino.setup(map)
	add_child(casino)
	turf = Turf.new()
	turf.name = "Territoires"
	turf.setup(map)
	add_child(turf)
	squad = Squad.new()
	squad.map = map
	squad.pedestrians = pedestrians
	add_child(squad)
	var recruits := Specialists.new()
	recruits.name = "Recrues"
	recruits.setup(map)
	add_child(recruits)
	payphones = PayphoneCalls.new()
	payphones.name = "Cabines"
	payphones.world = self
	payphones.setup(map)
	add_child(payphones)
	collection = Collection.new()
	collection.name = "Collection"
	collection.world = self
	add_child(collection)
	collection.setup(map)
	stats = Stats.new()
	stats.name = "Carnet"
	stats.world = self
	add_child(stats)
	cheats = Cheats.new()
	cheats.name = "Triche"
	cheats.world = self
	add_child(cheats)
	jobs = Jobs.new()
	jobs.name = "Jobs"
	jobs.missions = missions
	add_child(jobs)
	rally = Rally.new()
	rally.name = "Rallye"
	rally.missions = missions
	rally.map = map
	add_child(rally)
	boat_race = BoatRace.new()
	boat_race.name = "TourDeLIle"
	boat_race.missions = missions
	boat_race.map = map
	add_child(boat_race)
	air_race = AirRace.new()
	air_race.name = "CircuitDesAnneaux"
	air_race.missions = missions
	air_race.map = map
	add_child(air_race)
	for i in IslandLayout.STREET_RACES.size():
		var street := StreetRace.new()
		street.name = "CourseDeRue%d" % (i + 1)
		street.missions = missions
		street.traffic = traffic
		street.police = police
		street.setup(i, map)
		add_child(street)
		street_races.append(street)
	stunt_jumps = StuntJumps.new()
	stunt_jumps.name = "SautsUniques"
	stunt_jumps.map = map
	add_child(stunt_jumps)
	lookouts = Lookouts.new()
	lookouts.name = "Miradors"
	lookouts.map = map
	lookouts.tracked = actor_position
	add_child(lookouts)
	sea_jumps = SeaJumps.new()
	sea_jumps.name = "TremplinsFlottants"
	add_child(sea_jumps)
	# Ralenti et arrêts sur image (Bitume 2/6).
	var slow_motion := SlowMotion.Ticker.new()
	slow_motion.name = "Ralenti"
	add_child(slow_motion)
	stunt_score = StuntScore.new()
	stunt_score.name = "Cascades"
	stunt_score.traffic = traffic
	stunt_score.police = police
	stunt_score.missions = missions
	add_child(stunt_score)
	if map.port.has("export"):
		export_list = ExportList.new()
		export_list.name = "ListeExport"
		export_list.setup(map)
		add_child(export_list)
	# Vigiles du port et de l'aérodrome, sécurité privée des villas des Hauts,
	# contrebandiers de l'Îlot.
	var sites := [["VigilesPort", map.port.get("guards", []), [], &"vigile"],
			["VigilesAerodrome", map.airfield.get("guards", []), [], &"vigile"],
			["SecuritePrivee", Villas.guard_posts(map), Villas.guard_headings(map), &"securite"],
			["Contrebandiers", Islet.guard_posts(map), Islet.guard_headings(map), &"contrebandier"]]
	for site: Array in sites:
		if (site[1] as Array).is_empty():
			continue
		var guards := SiteGuards.create_site(self, site[0], site[1], site[2], site[3])
		add_child(guards)
		guards.spawn_posts()
		site_guards.append(guards)
	# Soldats de la base militaire : en alerte dès qu'elle passe le grillage.
	for svc in map.services:
		if svc.kind != LandmarkModel.BASE:
			continue
		var xf := svc.transform()
		var posts: Array = []
		var yaws: Array = []
		for post: Array in LandmarkModel.base_guard_posts():
			posts.append(xf * (post[0] as Vector3))
			yaws.append(svc.yaw + float(post[1]))
		var soldiers := SiteGuards.create_site(self, "Soldats", posts, yaws, &"soldat")
		soldiers.solid_floors = true
		soldiers.zone = xf
		var s := LandmarkModel.size_of(svc.kind)
		soldiers.zone_half = Vector2(s.x, s.z) * 0.5
		add_child(soldiers)
		soldiers.spawn_posts()
		site_guards.append(soldiers)
	EventBus.teleport_requested.connect(teleport)
	EventBus.vehicle_spawn_requested.connect(_spawn_vehicle)
	EventBus.player_spawned.connect(_on_player_spawned)
	_apply_command_line()
	# La pluie se prépare sous l'écran de chargement (shaders compilés).
	weather.warm_up()
	ShaderWarmup.start(self)
	VehicleModel.preload_models()
	for i in 3:
		await get_tree().process_frame
	_loading.queue_free()
	player.process_mode = Node.PROCESS_MODE_INHERIT
	is_ready = true
	EventBus.island_ready.emit(map)
	_zone = null
	_update_zone()
	# Les premières images allouent les paramètres d'instance : on renvoie
	# l'état des lumières un peu après (voir DayNight.refresh_lights).
	get_tree().create_timer(1.0).timeout.connect(day_night.refresh_lights)
	var args := OS.get_cmdline_user_args()
	if args.has("--pause") or args.has("--reglages") or args.has("--carnet"):
		# Captures : menu pause (et ses réglages, ou le carnet) ouvert.
		$HUD.pause_menu.open()
		if args.has("--reglages"):
			$HUD.pause_menu._on_settings()
		if args.has("--carnet"):
			$HUD.pause_menu._on_notebook()
	if args.has("--cadran") and PhoneDial.current:
		# Captures : le cadran d'une cabine, un code à moitié composé.
		PhoneDial.current.open()
		for d in "555-3526":
			if d != "-":
				PhoneDial.current.press(d)
	var arcade := ""
	var wants_arcade := false
	for arg in args:
		if arg == "--arcade" or arg.begins_with("--arcade="):
			wants_arcade = true
			arcade = arg.trim_prefix("--arcade").trim_prefix("=")
	if wants_arcade and ArcadePanel.current:
		# Captures : les bornes, et une partie déjà bien entamée.
		ArcadePanel.current.open()
		if not arcade.is_empty():
			ArcadePanel.current.start(StringName(arcade))
			var panel := ArcadePanel.current
			for i in 150:
				if panel.invaders:
					panel.invaders.step(1.0 / 30.0, sin(i * 0.05), i % 9 == 0)
				elif panel.racer:
					if i % 40 == 0:
						panel.racer.steer(1 if i % 80 == 0 else -1)
					panel.racer.step(1.0 / 30.0)
	if TitleScreen.wanted_at_launch():
		show_title()
	elif resumed:
		_toast_resumed()


func _toast_resumed() -> void:
	EventBus.toast_requested.emit("Partie reprise : jour %d, %d $ en poche. Chucho a fait du café (tiède)." % [GameState.day, GameState.money])


## Écran titre par-dessus l'île : l'héroïne et le HUD attendent.
func show_title() -> void:
	if title_screen == null:
		title_screen = TitleScreen.new()
		title_screen.name = "EcranTitre"
		add_child(title_screen)
		title_screen.play_pressed.connect(_leave_title.bind(false))
		title_screen.new_game_pressed.connect(_leave_title.bind(true))
	get_tree().paused = false
	player.process_mode = Node.PROCESS_MODE_DISABLED
	$HUD.visible = false
	title_screen.show_over(self, player.global_position, SaveGame.exists())


func _leave_title(fresh: bool) -> void:
	$HUD.visible = true
	player.process_mode = Node.PROCESS_MODE_INHERIT
	player.camera_rig.camera.make_current()
	if fresh:
		new_game()
	elif title_screen.has_save:
		_toast_resumed()


## Au lancement du jeu (une seule fois) : relit la sauvegarde s'il y en a une,
## sauf avec --new-game. Renvoie vrai si une partie a été reprise.
func _load_save() -> bool:
	if SaveGame.loaded_once:
		return false
	SaveGame.loaded_once = true
	if Array(OS.get_cmdline_user_args()).has("--new-game"):
		return false
	var data := SaveGame.read()
	if data.is_empty():
		return false
	day_night.set_hour(SaveGame.apply(data))
	return true


## Menu de debug : efface la sauvegarde et repart de zéro, devant la planque.
func new_game() -> void:
	if missions and missions.is_running():
		missions.abandon()
	SaveGame.erase()
	GameState.new_game()
	day_night.set_hour(17.0)
	if player.vehicle:
		player.exit_vehicle()
	player.respawn()
	if pickups.weapons().is_empty():
		pickups.place_weapon(&"batte", bat_spot())
	if missions:
		missions._update_givers()
	EventBus.toast_requested.emit("Nouvelle partie. Marisol débarque, avec une dette et 60 $.")


## Lance un calcul dans un autre fil et fait avancer la barre de chargement
## (jusqu'à `progress_to` %) en attendant qu'il se termine.
func _run_in_thread(job: Callable, progress_to: float) -> void:
	var task := WorkerThreadPool.add_task(job, true, "Chargement de l'île")
	var step := (progress_to - _progress.value) / 90.0
	while not WorkerThreadPool.is_task_completed(task):
		_progress.value = minf(_progress.value + step, progress_to)
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	_progress.value = progress_to


static func _sum(values: Dictionary) -> float:
	var total := 0.0
	for v: float in values.values():
		total += v
	return total


func _apply_command_line() -> void:
	var at := SPAWN
	var yaw_override := NAN
	var gps_target := Vector2.INF
	var near := PackedStringArray()
	var shop_view := PackedStringArray()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--at="):
			at = arg.trim_prefix("--at=")
		elif arg.begins_with("--hour="):
			day_night.set_hour(arg.trim_prefix("--hour=").to_float())
		elif arg.begins_with("--weather="):
			# Captures : pluie, brouillard ou beau temps tout de suite.
			var modes := {"pluie": Weather.Mode.RAIN, "brouillard": Weather.Mode.FOG, "beau": Weather.Mode.DRY}
			weather.force(modes.get(arg.trim_prefix("--weather="), Weather.Mode.AUTO), true)
		elif arg.begins_with("--yaw="):
			yaw_override = deg_to_rad(arg.trim_prefix("--yaw=").to_float())
		elif arg.begins_with("--walk="):
			# Captures : elle marche toute seule (joystick tenu en x,y).
			var stick := arg.trim_prefix("--walk=").split_floats(",")
			if stick.size() == 2:
				_debug_walk = Vector2(stick[0], stick[1])
		elif arg.begins_with("--overview="):
			_overview(arg.trim_prefix("--overview=").split_floats(","))
		elif arg.begins_with("--gps="):
			var l := map.landmark(arg.trim_prefix("--gps="))
			if not l.is_empty():
				gps_target = Vector2(l["position"].x, l["position"].z)
		elif arg.begins_with("--urgence="):
			get_tree().create_timer(1.0).timeout.connect(_watch_emergency.bind(StringName(arg.trim_prefix("--urgence="))))
		elif arg.begins_with("--rue="):
			# Captures : de nuit, en berline préparée sur la ligne d'une course de
			# rue (`--rue=N[,depart]` : course lancée).
			var spec := arg.trim_prefix("--rue=").split(",")
			get_tree().create_timer(1.0).timeout.connect(_debug_street_race.bind(spec[0].to_int(), spec.size() > 1))
		elif arg == "--garage":
			# Captures : deux voitures rangées au garage de la planque, elle en
			# berline sur l'anneau.
			get_tree().create_timer(1.0).timeout.connect(_debug_garage)
		elif arg.begins_with("--affaire="):
			# Captures : devant le comptoir d'un business (`--affaire=arcade` ;
			# `,achete` : à elle, la caisse pleine).
			get_tree().create_timer(1.0).timeout.connect(_debug_business.bind(arg.trim_prefix("--affaire=").split(",")))
		elif arg.begins_with("--casino"):
			# Captures : devant le casino (`--casino`), dans la salle (`=salle`),
			# à la table d'Enzo (`=table`), à la roulette (`=roulette`, une partie
			# en cours).
			get_tree().create_timer(1.0).timeout.connect(_debug_casino.bind(arg.trim_prefix("--casino").trim_prefix("=")))
		elif arg.begins_with("--raid="):
			# Captures : les Requins rackettent un de ses business (à elle,
			# caisse pleine), elle arrive à 30 m, le bipeur vient de sonner.
			get_tree().create_timer(1.0).timeout.connect(_debug_raid.bind(arg.trim_prefix("--raid=")))
		elif arg.begins_with("--turf="):
			# Captures : au bord d'un secteur ennemi, ses guetteurs au coin de
			# la rue (`--turf=2` ; `,guerre` : la guerre lancée ; `,carte` : la
			# carte des territoires).
			get_tree().create_timer(1.0).timeout.connect(_debug_turf.bind(arg.trim_prefix("--turf=").split(",")))
		elif arg.begins_with("--cassettes="):
			# Captures : les N premières cassettes trouvées (chansons à la radio).
			for i in mini(arg.trim_prefix("--cassettes=").to_int(), map.cassettes.size()):
				collection.collect(i)
		elif arg.begins_with("--cabine"):
			# Captures : devant une cabine qui sonne (`--cabine`) ; avec un défi
			# (`--cabine=carnage_batte`) : décroché, accepté, lancé.
			get_tree().create_timer(1.0).timeout.connect(_debug_payphone.bind(arg.trim_prefix("--cabine").trim_prefix("=")))
		elif arg.begins_with("--recrues"):
			# Captures : l'équipe de braquage devant la planque (`--recrues=tir` :
			# en voiture, Concha au volant, elle penchée à la fenêtre).
			get_tree().create_timer(1.0).timeout.connect(_debug_specialists.bind(arg.ends_with("=tir")))
		elif arg.begins_with("--equipe"):
			# Captures : N équipiers (1 ou 2) derrière elle (`--equipe=2,voiture` :
			# une berline à côté, ils montent avec elle).
			get_tree().create_timer(1.0).timeout.connect(_debug_squad.bind(arg.trim_prefix("--equipe").trim_prefix("=").split(",")))
		elif arg.begins_with("--combo"):
			# Captures : en berline lancée sur la route, un combo de cascades en
			# cours (`--combo=nitro` : nitro monté et lancé).
			get_tree().create_timer(1.0).timeout.connect(_debug_combo.bind(arg == "--combo=nitro"))
		elif arg == "--eboueurs":
			get_tree().create_timer(1.0).timeout.connect(_watch_garbage)
		elif arg.begins_with("--watch-traffic"):
			get_tree().create_timer(4.0).timeout.connect(_watch_traffic.bind(StringName(arg.trim_prefix("--watch-traffic").trim_prefix("="))))
		elif arg.begins_with("--near="):
			near = arg.trim_prefix("--near=").split(",")
		elif arg.begins_with("--shop="):
			shop_view = arg.trim_prefix("--shop=").split(",")
		elif arg.begins_with("--quit-after-ready="):
			# Minuteur qui tourne aussi pendant la pause (carte ouverte).
			var frames := arg.trim_prefix("--quit-after-ready=").to_int()
			get_tree().create_timer(frames / 60.0).timeout.connect(get_tree().quit)
		elif arg.begins_with("--bench="):
			_bench(arg.trim_prefix("--bench=").to_float())
		elif arg.begins_with("--endurance="):
			_endurance(arg.trim_prefix("--endurance=").to_float())
		elif arg.begins_with("--mission="):
			# Captures : lance une mission (« fredo_1 », « morue_2,2 » : à sa
			# troisième étape) ou montre sa proposition (« offre:fredo »).
			var what := arg.trim_prefix("--mission=")
			get_tree().create_timer(1.0).timeout.connect(_debug_mission.bind(what))
		elif arg.begins_with("--job="):
			# Captures : au volant d'un taxi (fourgon, ambulance, camion de pompiers), service lancé.
			get_tree().create_timer(1.0).timeout.connect(_debug_job.bind(arg.trim_prefix("--job=")))
		elif arg.begins_with("--rallye"):
			# Captures : au départ du rallye, dans un véhicule (cabra_125...), course lancée.
			var model := arg.trim_prefix("--rallye").trim_prefix("=")
			at = Wilds.LANDMARK_NAMES[Wilds.RALLY]
			get_tree().create_timer(1.0).timeout.connect(_debug_rally.bind(model if model != "" else "mulo_4x4"))
		elif arg.begins_with("--course="):
			# Captures : au départ du tour de l'île (« tour[,bateau] ») ou du
			# circuit des anneaux (« anneaux[,aéronef] »), course lancée.
			var spec := arg.trim_prefix("--course=")
			at = "Marina" if spec.begins_with("tour") else "Aérodrome"
			get_tree().create_timer(1.0).timeout.connect(_debug_course.bind(spec))
		elif arg.begins_with("--tremplin="):
			# Captures : en jet-ski lancé vers le tremplin flottant n° N
			# (« N[,vitesse en m/s] »), à 45 m de lui.
			var spec := arg.trim_prefix("--tremplin=").split(",")
			var index := clampi(spec[0].to_int(), 0, IslandLayout.SEA_JUMPS.size() - 1)
			at = "Grande Plage"
			get_tree().create_timer(1.0).timeout.connect(_debug_sea_jump.bind(index, spec[1].to_float() if spec.size() > 1 else 22.0))
		elif arg.begins_with("--boat="):
			# Captures : à bord d'un bateau, dans l'eau la plus proche.
			get_tree().create_timer(1.0).timeout.connect(_debug_boat.bind(arg.trim_prefix("--boat=")))
		elif arg == "--large":
			# Captures : en jet-ski, à côté du bateau au large le plus proche.
			get_tree().create_timer(1.0).timeout.connect(_debug_sea_boat)
		elif arg.begins_with("--heli="):
			# Captures et mesures : aux commandes d'un hélicoptère, en vol.
			get_tree().create_timer(1.0).timeout.connect(_debug_heli.bind(arg.trim_prefix("--heli=")))
		elif arg.begins_with("--avion="):
			# Captures et mesures : aux commandes d'un avion, sur la piste ou en vol.
			get_tree().create_timer(1.0).timeout.connect(_debug_plane.bind(arg.trim_prefix("--avion=")))
		elif arg.begins_with("--etoiles="):
			# Captures : recherchée tout de suite (après les --boat, --heli...).
			var stars := clampi(arg.trim_prefix("--etoiles=").to_int(), 0, 5)
			get_tree().create_timer(2.0).timeout.connect(func() -> void:
				while GameState.wanted.stars < stars:
					GameState.wanted.add_star(actor_position()))
		elif arg.begins_with("--interieur="):
			# Captures : dans un intérieur (« mairie », « mairie,coffre » : à un
			# point nommé du plan), sans fondu.
			get_tree().create_timer(1.0).timeout.connect(_debug_interior.bind(arg.trim_prefix("--interieur=")))
		elif arg.begins_with("--atelier"):
			# Captures : une voiture abîmée sur l'emplacement, menu de Fredo ouvert
			# (--atelier=preparer : la page des pièces, moteur et pneus déjà montés).
			get_tree().create_timer(1.0).timeout.connect(_debug_workshop.bind(arg.ends_with("=preparer")))
		elif arg.begins_with("--arme="):
			# Captures : une arme en main avec des munitions ; « ,tir » : elle
			# tire droit devant 2 s après le chargement (armes lourdes, v1.1) ;
			# « ,tir=3 » : gâchette tenue 3 s.
			var parts := arg.trim_prefix("--arme=").split(",")
			var data := WeaponCatalog.find(StringName(parts[0]))
			if data:
				GameState.arsenal.give(data.id, maxi(data.ammo_pack, 1) * 3)
				if parts.size() > 1 and parts[1].begins_with("tir"):
					var hold := parts[1].trim_prefix("tir").trim_prefix("=").to_float()
					get_tree().create_timer(2.0).timeout.connect(_debug_fire.bind(hold))
		elif arg.begins_with("--degats"):
			# Captures : deux berlines devant elle, l'une cabossée sans
			# pare-chocs, l'autre en feu qui saute (--degats=boum : tout de suite).
			var now := arg.ends_with("=boum")
			get_tree().create_timer(1.0).timeout.connect(_debug_damage.bind(now))
		elif arg.begins_with("--abattre"):
			# Captures : le palmier le plus proche tombe, de côté pour elle, N s
			# après le chargement (`--near=palmier,10 --abattre=2`).
			get_tree().create_timer(maxf(arg.trim_prefix("--abattre").trim_prefix("=").to_float(), 0.5)).timeout.connect(_debug_fell)
		elif arg.begins_with("--casse"):
			# Captures : tout casser autour d'elle une fois posée.
			var radius := arg.trim_prefix("--casse").trim_prefix("=").to_float()
			get_tree().create_timer(1.0).timeout.connect(func() -> void:
				breakables.smash_around(player.global_position, radius if radius > 0.0 else 40.0))
	var spawn := map.landmark(SPAWN)
	player.spawn_transform = Transform3D(Basis(Vector3.UP, spawn["yaw"]), spawn["position"])
	for svc in map.services:
		if svc.kind != ServiceModel.HOPITAL and svc.kind != ServiceModel.COMMISSARIAT:
			continue
		var l := map.landmark(svc.name)
		var xf := Transform3D(Basis(Vector3.UP, l["yaw"]), l["position"])
		if svc.kind == ServiceModel.HOPITAL:
			player.hospital_transform = xf
		elif svc.kind == ServiceModel.COMMISSARIAT:
			player.station_transform = xf
	teleport(at)
	if not near.is_empty():
		_go_near(StringName(near[0]), near[1].to_float() if near.size() > 1 else 5.0)
	if not shop_view.is_empty():
		go_to_shop(shop_view[0].to_int(), shop_view[1].to_float() if shop_view.size() > 1 else 0.0)
		if shop_view.size() > 2 and shop_view[2] == "menu":
			get_tree().create_timer(1.5).timeout.connect(func() -> void:
				var site := Shops.counter_near(get_tree(), player.global_position)
				if site:
					player.open_shop(site))
	if not is_nan(yaw_override):
		player.camera_rig.yaw = yaw_override
	if gps_target != Vector2.INF:
		gps.set_target(gps_target)


func _debug_mission(what: String) -> void:
	if what.begins_with("offre:"):
		# « offre:probite,vue » : devant lui, sans le panneau.
		var only_look := what.ends_with(",vue")
		var id := StringName(what.trim_prefix("offre:").trim_suffix(",vue"))
		var g := missions.giver(id)
		if g and missions.available_for(id) == null:
			# Pas encore de mission pour elle : comme si ce qu'il faut avant était fait.
			for data in missions.catalog:
				if data.giver == id and not data.is_done():
					for need in data.requires:
						GameState.flags["mission_%s" % need] = true
					break
			missions._update_givers()
		if g and (only_look or missions.available_for(id) != null):
			var spot := g.talk_spot()
			var away := (spot - g.global_position) * Vector3(1, 0, 1)
			spot += away.normalized() * (4.0 if only_look else 0.0)
			player.respawn_at(Transform3D(Basis.looking_at(g.global_position - spot, Vector3.UP), spot + Vector3.UP * 0.3))
			if only_look:
				player.camera_rig.yaw = atan2(away.x, away.z)
				player.camera_rig.snap()
				return
		if g:
			missions.offer(g)
		return
	# « morue_2,2 » : lancée directement à la troisième étape, à son lieu.
	var parts := what.split(",")
	for data in missions.catalog:
		if String(data.id) == parts[0]:
			missions.start(data)
			var skip := parts[1].to_int() if parts.size() > 1 else 0
			if skip > 0 and skip < data.steps.size() and missions.run:
				missions.run.step = skip
				missions._begin_step(false)
				# Une étape qui sait se mettre en scène (en vol...).
				if data.steps[skip].has_method(&"stage"):
					data.steps[skip].call(&"stage", missions.run)
					return
				var goal: Variant = data.steps[skip].get("place")
				if goal == null:
					goal = data.steps[skip].get("building")
				if goal is String and not (goal as String).is_empty():
					player.respawn_at(Transform3D(Basis(), missions.run.resolve(goal) + Vector3.UP * 0.3))
				else:
					# Sinon, là où l'étape envoie (le coffre de la villa...).
					var aim: Vector3 = data.steps[skip].target(missions.run)
					if aim != Vector3.INF:
						player.respawn_at(Transform3D(Basis(), aim + Vector3.UP * 0.3))
				# Le véhicule de l'étape (le bateau en mer...) : elle est à bord.
				var tag: Variant = data.steps[skip].get("vehicle")
				var v := missions.run.vehicle(tag) if tag is StringName and tag != &"" else null
				if v:
					player.enter_vehicle(v)


func _debug_job(what: String) -> void:
	var files := {"taxi": "taxi", "livraison": "furgon", "ambulance": "ambulancia_milagro", "pompier": "bomba_furiosa"}
	var v := Vehicle.create(load("res://data/vehicles/%s.tres" % files.get(what, "furgon")))
	var forward := player.facing()
	v.transform = Transform3D(player.model.global_basis, player.global_position + forward * 4.0 + Vector3.UP * 0.5)
	add_child(v)
	player.enter_vehicle(v)
	get_tree().create_timer(0.5).timeout.connect(func() -> void: jobs.press(v))


func _debug_rally(model: String) -> void:
	var v := Vehicle.create(load("res://data/vehicles/%s.tres" % model))
	var forward := player.facing()
	v.transform = Transform3D(player.model.global_basis, player.global_position + forward * 3.0 + Vector3.UP * 0.5)
	add_child(v)
	player.enter_vehicle(v)
	get_tree().create_timer(0.5).timeout.connect(func() -> void: rally.press(v))


## --combo : une berline lancée à 90 km/h sur sa voie, elle au volant, et un
## combo de cascades en cours (affichage du score).
func _debug_combo(nitro := false) -> void:
	var p := player.global_position
	var track := traffic.nearest_track(p, player.facing())
	var at := p + player.facing() * 3.0
	var heading := player.facing()
	if track.x >= 0:
		var pose := traffic.lane_pose(track.x, track.y, 0, traffic.project(track.x, p))
		at = pose[0]
		heading = pose[1]
	at.y = map.ground_at(at.x, at.z) + 0.5
	var v := Vehicle.create(load("res://data/vehicles/sedanita.tres"))
	v.transform = Transform3D(Basis.looking_at(heading, Vector3.UP), at)
	add_child(v)
	player.enter_vehicle(v)
	v.linear_velocity = heading * 25.0
	v.forget_impacts()
	player.camera_rig.yaw = Basis.looking_at(heading, Vector3.UP).get_euler().y
	stunt_score.debug_show()
	if nitro:
		var t := VehicleTuning.new()
		t.nitro = true
		v.retune(t)
		v.input_throttle = 1.0
		Nitro.of(v).fire()


func _debug_street_race(n: int, go: bool) -> void:
	if street_races.is_empty():
		return
	var race := street_races[clampi(n, 0, street_races.size() - 1)]
	if race.course.size() < 2:
		return
	var ahead := race.course[1] - race.course[0]
	ahead.y = 0.0
	ahead = ahead.normalized()
	var at := race.course[0] + Vector3(0.0, 0.5, 0.0)
	at.y = map.ground_at(at.x, at.z) + 0.5
	var v := Vehicle.create(load("res://data/vehicles/vendetta_turbo.tres"))
	v.transform = Transform3D(Basis.looking_at(ahead, Vector3.UP), at)
	add_child(v)
	player.enter_vehicle(v)
	player.camera_rig.yaw = Basis.looking_at(-ahead, Vector3.UP).get_euler().y
	player.camera_rig.snap()
	race._timer = 0.0
	race._physics_process(0.0)
	if go:
		GameState.add_money(int(race.info()["bet"]))
		race.start(v)


func _debug_garage() -> void:
	if garage == null or garage.slots.is_empty():
		return
	var tuned := VehicleTuning.new()
	tuned.hydraulics = true
	tuned.suspension = VehicleTuning.SUSPENSION_RAISED
	Garage.records().append({"modele": "vendetta_turbo", "couleur": "f272a6", "pieces": tuned.to_dict(),
		"etat": 1.0, "jour": GameState.day, "place": 0})
	Garage.records().append({"modele": "mulo_4x4", "couleur": "", "pieces": {}, "etat": 0.5,
		"jour": GameState.day, "place": 1})
	garage.refresh(player.global_position)
	var v := Vehicle.create(load("res://data/vehicles/sedanita.tres"))
	v.transform = Transform3D(garage.bay.basis, garage.bay.origin + Vector3.UP * 0.4)
	add_child(v)
	player.enter_vehicle(v)
	player.camera_rig.yaw = garage.bay.basis.get_euler().y + PI * 0.8
	player.camera_rig.snap()


func _debug_business(args: PackedStringArray) -> void:
	var b := Businesses.find(StringName(args[0]))
	if b == null or businesses == null or businesses.counters.get(b.id, Vector3.INF) == Vector3.INF:
		push_warning("--affaire : business inconnu « %s »" % args[0])
		return
	if args.size() > 1 and args[1] == "achete":
		Businesses._records()[String(b.id)] = {"jour": GameState.day, "caisse": b.income * b.cap_days}
		businesses._refresh_sign(b)
	var counter: Vector3 = businesses.counters[b.id]
	var svc_yaw := 0.0
	for svc in map.services:
		if svc.kind == b.building:
			svc_yaw = svc.yaw
			break
	# Devant le comptoir, dos à la rue, la caméra un peu de côté.
	var out := Basis(Vector3.UP, svc_yaw) * Vector3.BACK
	player.place(Transform3D(Basis(Vector3.UP, svc_yaw + PI), counter + Vector3.UP * 0.1 - out * 0.3))
	player.camera_rig.yaw = svc_yaw + PI + 0.5
	player.camera_rig.snap()


func _debug_casino(what: String) -> void:
	if casino == null or casino.service == null:
		return
	var local := Vector3(6.0, 0.0, -CasinoModel.SIZE.z * 0.5 - 14.0)
	var look := Vector3(0.0, 0.0, 0.0)
	match what:
		"salle":
			local = Vector3(0.0, 0.0, -4.5)
			look = Vector3(-2.0, 0.0, 8.0)
		"table":
			local = CasinoModel.dinner_spot() + Vector3(-1.5, 0.0, -2.0)
			look = CasinoModel.DINNERS[0]
		"roulette":
			local = CasinoModel.ROULETTE_SPOT
			look = CasinoModel.ROULETTE
	var from := casino.at(local)
	from.y = map.ground_at(from.x, from.z) + 0.1
	var to := casino.at(look) - from
	to.y = 0.0
	player.place(Transform3D(Basis.looking_at(to, Vector3.UP), from))
	if what == "roulette":
		GameState.add_money(2000)
		var panel := RoulettePanel.current
		panel.open()
		panel.choose_stake(100)
		for n: int in [17, 0, 32]:
			panel.spin()
			panel.drawn = n
			panel._stop()


func _debug_raid(id: String) -> void:
	_debug_business(PackedStringArray([id, "achete"]))
	var b := Businesses.find(StringName(id))
	if b == null or player == null:
		return
	# Recule de 30 m vers la rue, face au business.
	var counter: Vector3 = businesses.counters[b.id]
	var back := player.global_position + (player.global_position - counter).normalized() * 30.0
	back.y = map.ground_at(back.x, back.z) + 0.1
	player.place(Transform3D(Basis.looking_at(counter - back, Vector3.UP), back))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	businesses.start_raid(b, rng)


func _debug_turf(args: PackedStringArray) -> void:
	var n := int(args[0])
	if turf == null or n < 0 or n >= Turf.count():
		push_warning("--turf : secteur inconnu « %s »" % args[0])
		return
	# Deux secteurs déjà à elle, pour la carte.
	Turf.give_to(0 if n != 0 else 1, Turf.CHISPA)
	Turf.give_to(3 if n != 3 else 2, Turf.CHISPA)
	var post := turf.posts[n]
	turf._spawn_loiter(n)
	# À 10 m du coin, face aux guetteurs.
	var away := Vector3(1, 0, 0)
	for q: Vector3 in turf.spots[n]:
		var d := q.distance_to(post)
		if d > 8.0 and d < 14.0:
			away = (q - post).normalized()
			break
	var at := post + away * 10.0
	at.y = map.ground_at(at.x, at.z) + 0.1
	player.place(Transform3D(Basis.looking_at(post - at, Vector3.UP), at))
	player.camera_rig.yaw = atan2(at.x - post.x, at.z - post.z)
	player.camera_rig.snap()
	if args.has("guerre"):
		turf._drop_loiter()
		turf.start_war(n)
	if args.has("carte"):
		var screen := find_child("Carte", true, false) as MapScreen
		if screen:
			screen.open()


func _debug_payphone(id: String) -> void:
	if payphones == null or player == null:
		return
	GameState.flags[PayphoneCalls.UNLOCK_FLAG] = true
	var idx := payphones.booth_near(player.global_position, 400.0)
	if idx < 0:
		push_warning("--cabine : pas de cabine à moins de 400 m")
		return
	# Devant la cabine, à 5 m, face à elle.
	var point := payphones.booth_point(idx)
	var front := payphones.booth_front(idx)
	var out := (front - point.position).normalized()
	var at := front + out * 4.0
	at.y = map.ground_at(at.x, at.z) + 0.1
	player.place(Transform3D(Basis.looking_at(Vector3(front.x, at.y, front.z) - at, Vector3.UP), at))
	player.camera_rig.snap()
	if id.is_empty():
		payphones.ring(idx)
		return
	var c := PayphoneCalls.find(StringName(id))
	if c == null:
		push_warning("--cabine : défi inconnu « %s »" % id)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var data := PayphoneCalls.build(c, point.position, map, rng)
	if data == null:
		push_warning("--cabine : « %s » impossible ici" % id)
		return
	payphones.offered = c
	missions.start(data)


func _debug_specialists(riding: bool) -> void:
	for role: StringName in Specialists.ROLES:
		GameState.flags["mission_%s" % Specialists.ROLES[role]["mission"]] = true
	Specialists.current.refresh()
	var mid: Transform3D = Specialists.current.spots[Specialists.PIRATE]
	if not riding:
		player.respawn_at(Transform3D(mid.basis, mid * Vector3(-1.6, 0.4, -4.0)))
		player.camera_rig.yaw = mid.basis.get_euler().y + PI
		return
	var v := spawn_vehicle(load("res://data/vehicles/sedanita.tres"))
	player.enter_vehicle(v)
	var concha := Squad.current.add_specialist(Specialists.CHAUFFEUSE, player.global_position)
	concha.board(v, Squad.current.free_seat(v, concha))
	player.swap_seats()
	GameState.arsenal.lend(&"pm", 500)
	get_tree().create_timer(1.5).timeout.connect(Input.action_press.bind(&"attack"))


func _debug_squad(args: PackedStringArray) -> void:
	if squad == null or player == null:
		return
	var count := clampi(int(args[0]) if not args.is_empty() and args[0].is_valid_int() else 2, 1, Squad.MAX)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var back := -player.facing()
	for i in count:
		# Devant elle, de chaque côté (derrière, c'est souvent un mur).
		var side := Vector3(-back.z, 0.0, back.x) * (1.6 if i == 1 else -1.6)
		var at := player.global_position - back * 1.8 + side
		at.y = map.ground_at(at.x, at.z)
		squad.add_mate(Turf.crew_look(CharacterLook.random(&"ghetto", rng)), at, player.model.rotation.y)
	# La caméra devant elle : ses gars derrière, dans l'image.
	player.camera_rig.yaw += PI
	player.camera_rig.snap()
	if args.has("voiture"):
		var v := Vehicle.create(load("res://data/vehicles/sedanita.tres"))
		var side := Vector3(-back.z, 0.0, back.x)
		var at := player.global_position + side * 3.5
		v.transform = Transform3D(Basis(Vector3.UP, player.model.rotation.y), Vector3(at.x, map.ground_at(at.x, at.z) + 0.6, at.z))
		add_child(v)
		player.enter_vehicle(v)


func _debug_workshop(parts := false) -> void:
	if workshop == null:
		return
	var v := Vehicle.create(load("res://data/vehicles/vendetta_turbo.tres"))
	v.transform = Transform3D(workshop.global_basis, workshop.bay + Vector3.UP * 0.4)
	add_child(v)
	v.damage(0.55)
	player.enter_vehicle(v)
	player.camera_rig.yaw = workshop.rotation.y + PI * 0.75
	if parts:
		GameState.add_money(9000)
		var t := VehicleTuning.new()
		t.engine = 1
		t.tires = Surfaces.Tire.SPORT
		v.retune(t)
	get_tree().create_timer(1.5).timeout.connect(func() -> void:
		EventBus.workshop_opened.emit(workshop, v)
		if parts:
			var menu := get_tree().root.find_children("*", "WorkshopMenu", true, false)
			if not menu.is_empty():
				(menu[0] as WorkshopMenu).show_parts(true))


## La batte offerte : sur le trottoir, quelques mètres devant la planque.
func bat_spot() -> Vector3:
	var spawn := map.landmark(SPAWN)
	var at: Vector3 = spawn["position"]
	var basis := Basis(Vector3.UP, spawn["yaw"])
	var forward := basis * Vector3.FORWARD
	var right := basis * Vector3.RIGHT
	for ahead: float in [5.0, 3.5, 2.0, 6.5]:
		for side: float in [1.0, -1.0]:
			for i in 24:
				var p := at + forward * ahead + right * side * (2.0 + i * 0.5)
				var clearance := map.road_clearance_at(p.x, p.z).x
				if clearance > 0.6 and clearance < 1.6:
					return Vector3(p.x, map.ground_at(p.x, p.z), p.z)
	return at + forward * 4.0


## Place l'héroïne (et sa voiture si elle conduit) sur un lieu nommé.
func teleport(landmark_name: String) -> void:
	var l := map.landmark(landmark_name)
	if l.is_empty():
		push_warning("Lieu inconnu : %s" % landmark_name)
		return
	var xform := Transform3D(Basis(Vector3.UP, l["yaw"]), l["position"])
	_place(xform)


func _place(xform: Transform3D, refresh := true) -> void:
	if player.vehicle:
		var v := player.vehicle
		v.global_transform = xform.translated(Vector3.UP * 0.4)
		v.linear_velocity = Vector3.ZERO
		v.angular_velocity = Vector3.ZERO
		v.forget_impacts()
		v.reset_physics_interpolation()
		player.camera_rig.yaw = xform.basis.get_euler().y
		player.camera_rig.snap()
	else:
		player.place(xform)
	if refresh:
		_refresh_life()


## Réveil à l'hôpital, sortie du commissariat : la vie se recrée autour d'elle.
func _on_player_spawned(_who: Node3D) -> void:
	if not is_ready:
		return
	_refresh_life()


func _refresh_life() -> void:
	if parked_cars:
		parked_cars.refresh_now()
	if moorings:
		moorings.refresh()
	if pedestrians:
		pedestrians.refresh_now()
	if traffic:
		traffic.refresh_now()


## Captures : se poste devant l'objet de ce type le plus proche, en le regardant
## un peu de biais.
func _go_near(kind: StringName, distance: float) -> void:
	var from := player.global_position
	var best_pos := Vector3.INF
	var best_yaw := 0.0
	var spots: Array = []
	if kind == &"vitrine":
		for sf in map.storefronts:
			spots.append([sf.position, sf.yaw])
	elif kind == &"parking":
		for lot in map.lots:
			spots.append([lot.position, lot.yaw])
	elif kind == &"pub":
		for bb in map.billboards:
			spots.append([bb.position, bb.yaw])
	elif kind == &"saut":
		for j in map.jumps:
			spots.append([j.position - j.forward * j.length, atan2(j.forward.x, j.forward.z)])
	elif kind == &"saut_falaise":
		for j in map.jumps:
			if j.cliff:
				spots.append([j.position - j.forward * j.length, atan2(j.forward.x, j.forward.z)])
	elif kind == &"grotte":
		# Sur la plage au fond de la grotte, face à l'entrée.
		spots.append([map.wild_coast["cave"]["stash"], 0.0])
	elif kind == &"crique":
		for camp: Dictionary in map.wild_coast["camps"]:
			spots.append([camp["position"], camp["yaw"]])
	elif kind == &"palmier":
		for palm: Transform3D in map.palms:
			var zone := map.zone_at(palm.origin.x, palm.origin.z)
			if zone and zone.id == &"plage" and map.coast_distance_at(palm.origin.x, palm.origin.z) > 45.0 and map.road_clearance_at(palm.origin.x, palm.origin.z).x > 14.0:
				spots.append([palm.origin, 0.0])
	elif kind == &"mirador":
		for spot: Dictionary in map.wild_coast["lookouts"]:
			spots.append([spot["position"], float(spot["yaw"]) + PI])
	elif kind == &"cabane" and map.wild_spots.has(Wilds.CABIN):
		var cabin: Dictionary = map.wild_spots[Wilds.CABIN]
		spots.append([cabin["position"], cabin["yaw"]])
	elif kind == &"export" and map.port.has("board"):
		# Devant le panneau de Don Chatarra (côté impasse).
		spots.append([map.port["board"]["position"], -PI * 0.5])
	elif kind == &"conteneurs" and map.port.has("climb"):
		# Au pied des caisses qui montent sur les conteneurs.
		spots.append([map.port["climb"], PI * 0.5])
	elif kind == &"villa":
		# Dans la rue, devant le portail d'une villa à piscine.
		for villa: Dictionary in map.villas:
			if villa.has("pool"):
				var gate: Transform3D = villa["gate"]
				spots.append([gate.origin, atan2(-gate.basis.z.x, -gate.basis.z.z)])
	elif kind == &"pavillon":
		# Devant un pavillon des Palmiers qui a des flamants sur sa pelouse.
		for pavilion: Dictionary in map.pavilions:
			if not (pavilion["flamingos"] as Array).is_empty():
				var garden := map.gardens[pavilion["garden"]]
				var out := garden.frame(map.buildings[garden.building]).basis.z
				spots.append([garden.gate, atan2(-out.x, -out.z)])
	elif kind == &"echelle":
		# Dans l'eau, au pied d'une échelle (J7).
		for ladder: Dictionary in map.ladders:
			if ladder["site"] == &"toit":
				continue  # sur la terre ferme : --near=echelle_toit
			var out: Vector3 = ladder["out"]
			spots.append([(ladder["position"] as Vector3) + out * 0.45, atan2(-out.x, -out.z) - 0.5])
	elif kind == &"location":
		# Devant le stand de location de jet-skis (J7), côté promenade.
		if map.beach.has("rental"):
			var rental: Dictionary = map.beach["rental"]
			spots.append([rental["position"], float(rental["yaw"]) + PI])
	elif kind == &"helistation":
		# À côté de l'hélicoptère d'une aire (J7), face à lui, à la hauteur de l'aire.
		for pad: Dictionary in map.helipads:
			spots.append([pad["position"], float(pad["yaw"])])
	elif kind == &"avion" and map.airfield.has("planes"):
		# À côté d'une avionnette pilotable de l'aérodrome (J7).
		for plane: Dictionary in map.airfield["planes"]:
			if plane.has("plane"):
				spots.append([plane["position"], float(plane["yaw"])])
	elif map.aircraft_spots.any(func(s: Dictionary) -> bool: return s["file"] == String(kind)):
		# À côté d'un des autres appareils, par son nom de fichier (« abeja »).
		for spot: Dictionary in map.aircraft_spots:
			if spot["file"] == String(kind):
				spots.append([spot["position"], float(spot["yaw"])])
	elif kind == &"echelle_toit":
		# Au pied de l'échelle du toit de l'hôpital (J7), face à elle.
		for ladder: Dictionary in map.ladders:
			if ladder.get("site") == &"toit":
				var out: Vector3 = ladder["out"]
				var foot: Vector3 = (ladder["position"] as Vector3) + out * 1.2
				foot.y = ladder["ground"]
				spots.append([foot, atan2(out.x, out.z)])
	elif kind == &"bateau" and moorings:
		# Sur le ponton ou la plage, à côté d'un bateau amarré (J7).
		for spot: Dictionary in moorings.spots:
			spots.append([spot["position"], float(spot["yaw"])])
	elif kind == &"service":
		# Dans la rue devant un bâtiment public (commissariat, hôpital, mairie...),
		# face à lui : --near=service,25.
		for svc in map.services:
			spots.append([svc.position, svc.yaw - 0.5])
	elif kind == &"borne":
		# Devant la borne du trottoir de l'Arcade Galaxia (Retours 3/5).
		for svc in map.services:
			if svc.kind == LandmarkModel.ARCADE:
				spots.append([svc.transform() * (LandmarkModel.arcade_cabinet_local() + Vector3(0.0, 0.0, -1.0)), svc.yaw])
	elif kind == &"cassette":
		# À côté de la cassette la plus proche (Cabines 2/6).
		for c: Dictionary in map.cassettes:
			var p: Vector3 = c["position"]
			if absf(p.y - map.height_at(p.x, p.z) - 0.35) < 0.3:
				spots.append([p, 0.0])  # pas celles d'un toit ou du cargo
	elif kind == &"flamant":
		for xf: Transform3D in map.fortuna_flamingos:
			spots.append([xf.origin, 0.0])
	elif kind == &"muret" or kind == &"grillage" or kind == &"barbele":
		for fence in map.fences:
			if fence.kind == kind:
				var along := fence.b - fence.a
				spots.append([(fence.a + fence.b) * 0.5, atan2(-along.z, along.x) + PI * 0.5])
	for spot: Array in spots:
		if (spot[0] as Vector3).distance_to(from) < best_pos.distance_to(from):
			best_pos = spot[0]
			best_yaw = spot[1]
	if spots.is_empty():
		for prop in map.props:
			if prop.kind == kind and prop.position.distance_to(from) < best_pos.distance_to(from):
				best_pos = prop.position
				best_yaw = prop.yaw
	if best_pos == Vector3.INF:
		push_warning("Aucun objet : %s" % kind)
		return
	var front := Basis(Vector3.UP, best_yaw + 0.5) * Vector3.FORWARD
	var at := best_pos + front * distance
	at.y = map.height_at(at.x, at.z)
	if kind == &"echelle":
		at.y = Sea.height_at(at.x, at.z) + Player.SWIM_RISE
	elif kind == &"helistation":
		at.y = best_pos.y + 0.1
	var look := best_pos + Vector3.UP * (2.0 if kind == &"vitrine" else 0.0) - at
	look.y = 0.0
	_place(Transform3D(Basis(Vector3.UP, atan2(-look.x, -look.z)), at))
	if kind == &"cassette" or kind == &"flamant":
		# À pied, la caméra ne suit pas : derrière elle, vers l'objet (un peu de
		# côté : elle le cacherait).
		player.camera_rig.yaw = atan2(-look.x, -look.z) + 0.35
		player.camera_rig.snap()


## Captures : devant la boutique n° `index`, face au comptoir ; `back` : on
## recule d'autant (m) pour voir la façade.
## Devant le comptoir de la boutique `index` (ou `back` m devant la porte),
## face au vendeur (captures, menu de debug).
func go_to_shop(index: int, back := 0.0) -> void:
	if index < 0 or index >= map.shops.size():
		push_warning("Boutique inconnue : %d" % index)
		return
	var shop := map.shops[index]
	var xf := shop.transform()
	var spot := ShopModel.buy_spot(shop.kind)
	var at := xf * Vector3(spot.x, 0.0, spot.z - back) if back <= 0.0 else xf * (ShopModel.door_outside(shop.kind) + Vector3(0, 0, -back))
	at.y = map.ground_at(at.x, at.z) + 0.1
	var target := xf * (ShopModel.vendor_spot(shop.kind) if back <= 0.0 else Vector3(0, 2.0, 0))
	var look := target - at
	_place(Transform3D(Basis(Vector3.UP, atan2(-look.x, -look.z)), at))


## Captures : fige la circulation et se poste près de la voiture la plus proche.
## --eboueurs : un camion poubelle part juste devant elle (premier arrêt
## tout près) ; elle se place sur le trottoir, derrière, pour regarder.
func _watch_garbage() -> void:
	if not garbage.spawn(20.0, 60.0, null):
		return
	var truck := garbage.truck
	truck.to_stop = 16.0
	var stop := truck.point_ahead(truck.to_stop - truck.half_length())
	var xf := truck.vehicle.global_transform
	var at := stop + xf.basis.x * 7.0 + xf.basis.z * 7.0
	at.y = map.ground_at(at.x, at.z) + 0.1
	var look := stop - at
	_place(Transform3D(Basis(Vector3.UP, atan2(-look.x, -look.z)), at), false)


## --urgence=feu|malaise|bagarre : une urgence à 14 m devant elle, les
## secours partent de 60 à 110 m.
func _watch_emergency(kind: StringName) -> void:
	emergencies.auto = false
	var ahead := player.global_position + player.facing() * 14.0
	var spot := Vector3.INF
	if kind != &"bagarre":
		var best := INF
		for k in 24:
			var a := TAU * k / 24.0
			for r: float in [0.0, 3.0, 6.0, 9.0]:
				var q := ahead + Vector3(cos(a), 0, sin(a)) * r
				var c := map.road_clearance_at(q.x, q.z).x
				if c > 0.6 and c < 2.0 and map.is_land(q.x, q.z):
					var d := q.distance_to(ahead)
					if d < best:
						best = d
						spot = q
		if spot == Vector3.INF:
			return
		spot.y = map.walk_height_at(spot.x, spot.z)
	else:
		spot = ahead
	var inc := emergencies.start(kind, null, spot)
	if inc == null:
		return
	if inc.responder_file() != "":
		for attempt in 6:
			if emergencies.send_responder(inc, 60.0, 110.0, null):
				break
	# Elle regarde la scène, à 9 m, sur le trottoir.
	var c := inc.global_position
	var best := c + Vector3(9, 0, 0)
	for k in 16:
		var a := TAU * k / 16.0
		var q := c + Vector3(cos(a), 0, sin(a)) * 9.0
		if map.road_clearance_at(q.x, q.z).x > 0.5 and map.road_clearance_at(q.x, q.z).x < 3.0:
			best = q
			break
	best.y = map.ground_at(best.x, best.z) + 0.1
	var look := c - best
	_place(Transform3D(Basis(Vector3.UP, atan2(-look.x, -look.z)), best), false)


func _watch_traffic(style: StringName) -> void:
	traffic.process_mode = Node.PROCESS_MODE_DISABLED
	var best: TrafficCar = null
	for car in traffic.cars():
		if not style.is_empty() and car.vehicle.data.body_style != style:
			continue
		if car.mode == TrafficCar.Mode.RAIL and (best == null or car.vehicle.global_position.distance_to(player.global_position)
				< best.vehicle.global_position.distance_to(player.global_position)):
			best = car
	if best == null:
		return
	var xf := best.vehicle.global_transform
	var at := xf * Vector3(-3.2, 0.0, -2.2)
	at.y = map.ground_at(at.x, at.z) + 0.1
	var look := xf.origin - at
	_place(Transform3D(Basis(Vector3.UP, atan2(-look.x, -look.z)), at), false)


## Menu de debug : pose un véhicule du catalogue devant la caméra (un
## bateau : dans l'eau la plus proche devant elle).
func _spawn_vehicle(index: int) -> void:
	var paths := VehicleCatalog.debug_paths()
	var data := load(paths[index % paths.size()]) as VehicleData
	if data == null:
		return
	spawn_vehicle(data)


## Un véhicule devant la caméra (menu Debug, code de triche 555-TANK).
func spawn_vehicle(data: VehicleData) -> Vehicle:
	var yaw := player.camera_rig.yaw
	var forward := Basis(Vector3.UP, yaw) * Vector3.FORWARD
	var at := actor().global_position + forward * (12.0 if data.is_aircraft() else 7.0)
	at.y = maxf(at.y, map.height_at(at.x, at.z)) + 1.0
	var xf := Transform3D(Basis(Vector3.UP, yaw + PI * 0.5), at)
	if data.is_boat():
		var water := water_near(actor().global_position, forward)
		if water == Vector3.INF:
			EventBus.toast_requested.emit("Pas assez d'eau par ici pour un bateau.")
			return null
		xf = Transform3D(Basis(Vector3.UP, yaw), water + Vector3.UP * 0.3)
	var v := VehicleCatalog.instantiate(data)
	v.transform = xf
	add_child(v)
	_remember(v)
	return v


func _debug_damage(now: bool) -> void:
	var data := load("res://data/vehicles/sedanita.tres") as VehicleData
	var yaw := player.camera_rig.yaw
	var forward := Basis(Vector3.UP, yaw) * Vector3.FORWARD
	var side := Basis(Vector3.UP, yaw) * Vector3.RIGHT
	for k in 2:
		var at := player.global_position + forward * 6.0 + side * (k * 5.0 - 2.5)
		at.y = map.height_at(at.x, at.z) + 0.6
		var v := VehicleCatalog.instantiate(data)
		v.transform = Transform3D(Basis(Vector3.UP, yaw + PI * 0.5), at)
		add_child(v)
		_remember(v)
		if k == 0:
			v.dent_from(-v.global_basis.z, Vehicle.BUMPER_IMPACT + 4.0)
			v.dent_from(v.global_basis.x, 14.0)
			v.dent_from(v.global_basis.z, Vehicle.BUMPER_IMPACT + 2.0)
			v.damage(0.6)
		else:
			v.damage(2.0)
			if now:
				v.explode()


## Appuie sur « Tirer » le temps de deux images, ou `hold` s (--arme=...,tir).
func _debug_fire(hold: float) -> void:
	Input.action_press(&"attack")
	if hold > 0.0:
		await get_tree().create_timer(hold).timeout
	else:
		await get_tree().physics_frame
		await get_tree().physics_frame
	Input.action_release(&"attack")


## Un véhicule de debug de plus ; le plus ancien s'en va (s'il est vide).
func _remember(v: Vehicle) -> void:
	_spawned.append(v)
	while _spawned.size() > MAX_SPAWNED:
		var old: Vehicle = _spawned.pop_front()
		if is_instance_valid(old) and old.driver == null:
			old.queue_free()


func _physics_process(delta: float) -> void:
	if not is_ready:
		return
	if _debug_walk != Vector2.ZERO:
		InputRouter.touch_move = _debug_walk
	_zone_timer -= delta
	if _zone_timer <= 0.0:
		_zone_timer = 0.25
		_update_zone()


## Captures : dans l'intérieur `spec` (« genre[,point nommé] »).
func _debug_interior(spec: String) -> void:
	var parts := spec.split(",")
	var it := interiors.find(StringName(parts[0])) if interiors else null
	if it == null:
		push_warning("Pas d'intérieur « %s »" % parts[0])
		return
	var xform := it.entry_transform()
	if parts.size() > 1 and it.plan.spots.has(parts[1]):
		xform.origin = it.to_world(it.plan.spots[parts[1]]) + Vector3.UP * 0.1
	interiors.jump(it, xform)


## Ce que la ville suit d'elle (police, GPS, casse) : dans un intérieur, la
## porte du bâtiment.
func actor_position() -> Vector3:
	return Interiors.surface(actor().global_position)


## Mesure (après 3 s de mise en route) pendant `seconds` secondes : temps moyen
## et pire temps du jeu et de la physique, appels de dessin, triangles ;
## l'affiche dans la console (« Mesure : ... »), puis quitte.
func _bench(seconds: float) -> void:
	await get_tree().create_timer(3.0).timeout
	var frames := 0
	var sums := Vector2.ZERO
	var worst := Vector2.ZERO
	var draws := 0.0
	var triangles := 0.0
	var gpu := 0.0
	# Rendu rétro : la 3D est dessinée dans une autre image (RetroRenderer).
	var viewports := RetroRenderer.render_viewports()
	for vp: RID in viewports:
		RenderingServer.viewport_set_measure_render_time(vp, true)
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < seconds * 1000.0:
		await get_tree().process_frame
		for vp: RID in viewports:
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		var t := Vector2(Performance.get_monitor(Performance.TIME_PROCESS),
				Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0
		sums += t
		worst = worst.max(t)
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		triangles += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		frames += 1
	frames = maxi(frames, 1)
	print("Mesure : jeu %.2f ms (pire %.1f), physique %.2f ms (pire %.1f), GPU %.2f ms, %d appels de dessin, %dk triangles, %d images" % [
			sums.x / frames, worst.x, sums.y / frames, worst.y, gpu / frames, int(draws / frames), int(triangles / frames / 1000.0), frames])
	get_tree().quit()


## Test d'endurance (J6) : tour de l'île pendant `minutes` minutes réelles.
## Un lieu toutes les ENDURANCE_STOP secondes, la météo change tous les quatre
## lieux, le temps va dix fois plus vite, un véhicule une étape sur trois (on
## monte dedans, on en descend à l'étape suivante). Depuis le J7, deux étapes
## sur six en mer ou dans les airs : une course lancée gaz à fond (tour de
## l'île, puis circuit des anneaux), puis un hélicoptère ou un avion en vol à
## 150 m ; recherchée à quatre étoiles deux fois sur trois (vedettes,
## hélicoptère de police). Les Affaires : tous les business à elle, deux
## secteurs pris, deux équipiers (refaits s'ils tombent) ; un raid une étape
## sur sept, une guerre de territoire une sur huit. Une ligne par minute (images, physique, objets,
## nœuds, mémoire, monde), puis le bilan : ce qui grossit sans arrêt est une
## fuite.
func _endurance(minutes: float) -> void:
	await get_tree().create_timer(3.0).timeout
	day_night.time_scale = 10.0
	var affairs_rng := RandomNumberGenerator.new()
	affairs_rng.seed = 17
	if businesses:
		for b in businesses.list:
			Businesses._records()[String(b.id)] = {"jour": GameState.day, "caisse": b.income * b.cap_days}
	Turf.give_to(2, Turf.CHISPA)
	Turf.give_to(3, Turf.CHISPA)
	var names: Array[String] = []
	for l: Dictionary in map.landmarks:
		names.append(l["name"])
	var start := Time.get_ticks_msec()
	var next_stop := 0.0
	var next_report := 60.0
	var stop := 0
	var probe := INF
	var frames := 0
	var sums := Vector2.ZERO
	var worst := Vector2.ZERO
	var draws := 0.0
	var first := {}
	var last := {}
	var peak := {}
	while true:
		var t := (Time.get_ticks_msec() - start) / 1000.0
		if t >= minutes * 60.0:
			break
		if t >= next_stop:
			next_stop += ENDURANCE_STOP
			Input.action_release(&"accelerate")
			Input.action_release(&"fly_up")
			_debug_walk = Vector2.ZERO
			InputRouter.touch_move = Vector2.ZERO
			missions.abandon()
			GameState.wanted.clear(&"endurance")
			if player.vehicle:
				player.exit_vehicle()
			teleport(names[stop % names.size()])
			if stop % 4 == 3:
				weather.next_mode()
			if stop % 3 == 1:
				_spawn_vehicle(stop)
				var v: Vehicle = _spawned.back() if not _spawned.is_empty() else null
				if is_instance_valid(v) and v.data.drivable:
					player.enter_vehicle(v)
			elif stop % 6 == 2:
				# Une course : le tour de l'île en hors-bord, puis les anneaux en avion.
				var sea := (stop / 6) % 2 == 0
				_debug_course("tour" if sea else "anneaux")
				if player.vehicle:
					_remember(player.vehicle)
				if sea:
					Input.action_press(&"accelerate")
				else:
					_debug_walk = Vector2(0.0, -1.0)
					Input.action_press(&"fly_up")
			elif stop % 6 == 5:
				# En vol au-dessus du lieu, recherchée une fois sur deux.
				if (stop / 6) % 2 == 0:
					_debug_heli("colibri,150")
				else:
					_debug_plane("gaviota,150")
				if player.vehicle:
					_remember(player.vehicle)
			if stop % 3 == 2 and (stop / 3) % 3 != 2:
				# Deux fois sur trois : vedettes en course, hélicoptère de police en vol.
				get_tree().create_timer(1.0).timeout.connect(_endurance_wanted)
			if stop % 3 == 2:
				probe = t + 5.0
			if stop % 5 == 4:
				# J9 : une voiture saute près d'elle (feu, explosion, débris, étincelles).
				_debug_damage(true)
			# Les Affaires : son équipe, les raids et les guerres de territoire.
			if squad:
				while squad.size() < Squad.MAX:
					var side := Vector3(affairs_rng.randf_range(-2.0, 2.0), 0.0, 2.0)
					var at := player.global_position + side
					at.y = map.ground_at(at.x, at.z)
					squad.add_mate(Turf.crew_look(CharacterLook.random(&"ghetto", affairs_rng)), at)
			if stop % 7 == 6 and businesses and not missions.is_running():
				var b: BusinessData = businesses.list[(stop / 7) % businesses.list.size()]
				Businesses._records()[String(b.id)] = {"jour": GameState.day, "caisse": b.income}
				GameState.flags.erase(Businesses.RAID_FLAG)
				businesses.start_raid(b, affairs_rng)
			elif stop % 8 == 7 and turf and not missions.is_running():
				for n in Turf.count():
					if Turf.gang_of(n) != Turf.CHISPA:
						turf.start_war(n)
						break
			stop += 1
		if t >= probe:
			# Les étapes en mer et dans les airs ne tombent jamais sur la ligne de la minute.
			probe = INF
			var v := player.vehicle
			print("Endurance · étape %d · %s%s · %d étoile(s) · %.0f km/h à %.0f m · %d bateaux de police, %d hélicoptère(s)" % [
					stop - 1, v.data.display_name if v else "à pied",
					" (%s)" % missions.run.data.title if missions.is_running() else "", GameState.wanted.stars,
					v.linear_velocity.length() * 3.6 if v else 0.0, actor().global_position.y,
					police.units.coast_guards.size(), 1 if is_instance_valid(police.units.heli) else 0])
		await get_tree().process_frame
		var ms := Vector2(Performance.get_monitor(Performance.TIME_PROCESS),
				Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0
		sums += ms
		worst = worst.max(ms)
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		frames += 1
		if t < next_report:
			continue
		next_report += 60.0
		var snap := {
			"objets": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
			"nœuds": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
			"orphelins": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
			"ressources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
			"Mo": Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		}
		if first.is_empty():
			first = snap
		last = snap
		for k: String in snap:
			peak[k] = maxf(peak.get(k, 0.0), snap[k])
		var aboard := player.vehicle.data.display_name if player.vehicle else "à pied"
		if missions.is_running():
			aboard += " (%s)" % missions.run.data.title
		print("Endurance %2d min · %s · %s · %d étoile(s) · jour %d %s · %s · jeu %.1f ms (pire %.0f) · physique %.1f ms (pire %.0f) · %d appels · %d objets · %d nœuds (%d orphelins) · %d ressources · %.0f Mo · %d passants · %d voitures" % [
				roundi(t / 60.0), names[(stop - 1) % names.size()], aboard, GameState.wanted.stars, GameState.day,
				DayNight.format_hour(day_night.hour),
				Weather.MODE_NAMES[Weather.mode], sums.x / frames, worst.x, sums.y / frames, worst.y, int(draws / frames),
				snap["objets"], snap["nœuds"], snap["orphelins"], snap["ressources"], snap["Mo"],
				pedestrians.active().size(), traffic.car_count()])
		frames = 0
		sums = Vector2.ZERO
		worst = Vector2.ZERO
		draws = 0.0
	if not first.is_empty():
		var parts: PackedStringArray = []
		for k: String in first:
			parts.append("%s %s → %s (max %s)" % [k, _num(first[k]), _num(last[k]), _num(peak[k])])
		print("Endurance : bilan après %d lieux : %s" % [stop, ", ".join(parts)])
	get_tree().quit()


func _endurance_wanted() -> void:
	while GameState.wanted.stars < 4:
		GameState.wanted.add_star(actor_position())


static func _num(v: Variant) -> String:
	return "%.0f" % float(v)


## Vue aérienne pour vérifier l'île : caméra fixe, sans brouillard, et tout
## est affiché quelle que soit la distance (sauf les palmiers).
func _overview(v: PackedFloat64Array) -> void:
	if v.size() < 5:
		push_warning("--overview=x,z,hauteur,cap,inclinaison[,délai]")
		return
	if v.size() > 5 and v[5] > 0.0:
		# Plus tard : ce qui n'apparaît que hors de vue (barrages...) a eu le temps.
		var now := v.slice(0, 5)
		get_tree().create_timer(v[5]).timeout.connect(_overview.bind(now))
		return
	var cam := Camera3D.new()
	cam.name = "VueAerienne"
	cam.far = 8000.0
	add_child(cam)
	cam.global_position = Vector3(v[0], v[2], v[1])
	cam.rotation = Vector3(deg_to_rad(v[4]), deg_to_rad(v[3]), 0.0)
	cam.make_current()
	var env := get_world_3d().environment
	if env:
		env.fog_enabled = false
	for node in find_children("*", "GeometryInstance3D", true, false):
		if not String(node.name).begins_with("Palmiers"):
			(node as GeometryInstance3D).visibility_range_end = 0.0


func _debug_fell() -> void:
	var best: Breakables.Piece = null
	for piece in breakables.pieces:
		if piece.species >= 0 and not piece.broken and (best == null
				or piece.position.distance_to(player.global_position) < best.position.distance_to(player.global_position)):
			best = piece
	if best:
		breakables.break_piece(best, (best.position - player.global_position).cross(Vector3.UP).normalized() * 12.0)


## De l'eau assez profonde pour un bateau près de `from` (d'abord devant, vers
## `forward`), à la flottaison ; Vector3.INF s'il n'y en a pas à 300 m.
func water_near(from: Vector3, forward := Vector3.FORWARD) -> Vector3:
	var base := atan2(-forward.x, -forward.z)
	for distance in range(8, 301, 4):
		for k in 12:
			var angle := base + (k / 2) * (PI / 6.0) * (1.0 if k % 2 == 0 else -1.0)
			var p := from + Basis(Vector3.UP, angle) * Vector3.FORWARD * float(distance)
			if Sea.depth_at(p.x, p.z) > 2.5 and Sea.depth_at(p.x + 4.0, p.z) > 2.0 and Sea.depth_at(p.x - 4.0, p.z) > 2.0 \
					and Sea.depth_at(p.x, p.z + 4.0) > 2.0 and Sea.depth_at(p.x, p.z - 4.0) > 2.0:
				return Vector3(p.x, Sea.height_at(p.x, p.z), p.z)
	return Vector3.INF


## Captures : à bord d'un bateau (« cigarro_veloz »...) dans l'eau la plus
## proche, proue vers le large.
func _debug_boat(file: String) -> void:
	var data := VehicleCatalog.boat(file)
	var water := water_near(player.global_position, player.facing())
	if data == null or water == Vector3.INF:
		push_warning("--boat : %s, pas d'eau à côté" % file)
		return
	var gx := Sea.depth_at(water.x + 6.0, water.z) - Sea.depth_at(water.x - 6.0, water.z)
	var gz := Sea.depth_at(water.x, water.z + 6.0) - Sea.depth_at(water.x, water.z - 6.0)
	var yaw := atan2(-gx, -gz) if Vector2(gx, gz).length() > 0.01 else 0.0
	var boat := VehicleCatalog.instantiate(data)
	boat.transform = Transform3D(Basis(Vector3.UP, yaw), water)
	add_child(boat)
	player.enter_vehicle(boat)
	player.camera_rig.yaw = yaw
	player.camera_rig.snap()


## Captures : au départ d'une course en mer (« tour[,bateau] », un hors-bord par
## défaut) ou dans les airs (« anneaux[,aéronef] », la Gaviota par défaut),
## dans l'axe, course lancée.
func _debug_course(spec: String) -> void:
	var parts := spec.split(",")
	var sea := parts[0] == "tour"
	var race: Race = boat_race if sea else air_race
	var file := parts[1] if parts.size() > 1 else ("cigarro_veloz" if sea else "gaviota")
	var data := VehicleCatalog.boat(file) if sea else VehicleCatalog.aircraft(file)
	var start := race.start_point()
	if data == null or start == Vector3.INF:
		push_warning("--course : %s" % spec)
		return
	var along := BoatRace.gate_along(0) if sea else air_race.rings[0].origin - start
	along.y = 0.0
	var yaw := atan2(-along.x, -along.z)
	start.y = Sea.height_at(start.x, start.z) if sea else start.y + 0.05
	var v := VehicleCatalog.instantiate(data)
	v.transform = Transform3D(Basis(Vector3.UP, yaw), start)
	add_child(v)
	player.enter_vehicle(v)
	player.camera_rig.yaw = yaw
	player.camera_rig.snap()
	get_tree().create_timer(0.5).timeout.connect(func() -> void: race.press(v))


## Captures : en jet-ski à 45 m du tremplin flottant `index`, lancé vers lui
## à `speed` m/s, gaz à fond pendant 5 s (si `speed` > 0).
func _debug_sea_jump(index: int, speed: float) -> void:
	if index >= SeaJumps.ramps.size():
		return
	var ramp := SeaJumps.ramps[index]
	var at := ramp.position - ramp.forward * 45.0
	at.y = Sea.height_at(at.x, at.z)
	var yaw := atan2(-ramp.forward.x, -ramp.forward.z)
	var boat := VehicleCatalog.instantiate(VehicleCatalog.boat("delfin_900"))
	boat.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	add_child(boat)
	boat.linear_velocity = ramp.forward * speed
	boat.forget_impacts()
	player.enter_vehicle(boat)
	player.camera_rig.yaw = yaw
	player.camera_rig.snap()
	if speed > 0.0:
		Input.action_press(&"accelerate")
		get_tree().create_timer(5.0).timeout.connect(func() -> void: Input.action_release(&"accelerate"))


## Captures et mesures : aux commandes d'un hélicoptère (« colibri,80 » : à
## 80 m du sol, rotor lancé, en vol stationnaire), devant elle.
func _debug_heli(spec: String) -> void:
	var parts := spec.split(",")
	var data := VehicleCatalog.aircraft(parts[0])
	if data == null:
		push_warning("--heli : %s inconnu" % parts[0])
		return
	var altitude := float(parts[1]) if parts.size() > 1 else 0.0
	var yaw := player.camera_rig.yaw
	var at := player.global_position + Basis(Vector3.UP, yaw) * Vector3(0.0, 0.0, -12.0)
	at.y = maxf(map.height_at(at.x, at.z), 0.0) + altitude + 0.2
	var heli := Helicopter.create_heli(data)
	heli.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	add_child(heli)
	if altitude > 0.0:
		heli.rotor = 1.0
	player.enter_vehicle(heli)
	player.camera_rig.yaw = yaw
	player.camera_rig.snap()


## Captures et mesures : aux commandes d'un avion (« gaviota » : au bout de la
## piste d'envol, dans l'axe ; « gaviota,150 » : en vol à 150 m du sol, devant
## elle, à sa vitesse de croisière).
func _debug_plane(spec: String) -> void:
	var parts := spec.split(",")
	var data := VehicleCatalog.aircraft(parts[0])
	if data == null or not data.is_plane():
		push_warning("--avion : %s inconnu" % parts[0])
		return
	var altitude := float(parts[1]) if parts.size() > 1 else 0.0
	var yaw := player.camera_rig.yaw
	var at := player.global_position + Basis(Vector3.UP, yaw) * Vector3(0.0, 0.0, -14.0)
	at.y = maxf(map.height_at(at.x, at.z), 0.0) + altitude + 0.05
	if altitude <= 0.0:
		for road in map.roads:
			if road.type == &"piste_avion":
				var point: Array = IslandBuilder.road_point(road, 40.0)
				var along: Vector3 = point[1]
				at = point[0]
				at.y = map.height_at(at.x, at.z) + 0.05
				yaw = atan2(-along.x, -along.z)
				break
	var plane := Airplane.create_plane(data)
	plane.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	add_child(plane)
	if altitude > 0.0:
		plane.linear_velocity = -plane.global_basis.z * data.top_speed_kmh / 3.6 * 0.7
		plane.throttle = Airplane.CRUISE_POWER
		plane.forget_impacts()
	player.enter_vehicle(plane)
	player.camera_rig.yaw = yaw
	player.camera_rig.snap()


## Captures : en jet-ski à 9 m du bateau au large le plus proche (qui
## s'arrête pour elle), même cap que lui.
func _debug_sea_boat() -> void:
	var best: SeaSkipper = null
	for skipper in sea_traffic.skippers:
		if best == null or skipper.boat.global_position.distance_to(player.global_position) \
				< best.boat.global_position.distance_to(player.global_position):
			best = skipper
	if best == null:
		return
	var xform := best.boat.global_transform
	var yaw := best.boat.global_rotation.y
	var at := xform * Vector3(-best.boat.data.body_size.x * 0.5 - 9.0, 0.0, 4.0)
	at.y = Sea.height_at(at.x, at.z)
	var boat := VehicleCatalog.instantiate(VehicleCatalog.boat("delfin_900"))
	boat.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	add_child(boat)
	player.enter_vehicle(boat)
	player.camera_rig.yaw = yaw + 0.6
	player.camera_rig.snap()


## Ce que l'héroïne contrôle : elle-même ou sa voiture.
func actor() -> Node3D:
	return player.vehicle if player.vehicle else player


func _update_zone() -> void:
	var p := actor().global_position
	var zone := map.zone_at(p.x, p.z)
	if zone != _zone:
		_zone = zone
		EventBus.zone_changed.emit(zone)


## Retient la dernière position sûre sur la terre ferme ; ramène l'héroïne si
## elle tombe à l'eau (la nage et les bateaux viendront plus tard).
# --- Écran de chargement -----------------------------------------------------------

func _show_loading() -> void:
	_loading = CanvasLayer.new()
	_loading.layer = 90
	add_child(_loading)
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.04, 0.12)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading.add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	_loading.add_child(box)
	var title := Label.new()
	title.text = "PUERTO GHETTO"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 72)
	title.add_theme_color_override("font_color", Color(1.0, 0.4, 0.7))
	title.add_theme_color_override("font_outline_color", Color(0.2, 0.9, 0.95))
	title.add_theme_constant_override("outline_size", 6)
	box.add_child(title)
	var sub := Label.new()
	sub.text = "1980 · L'île est à vous (à crédit)"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 26)
	sub.add_theme_color_override("font_color", Color(1.0, 0.8, 0.5))
	box.add_child(sub)
	_progress = ProgressBar.new()
	_progress.custom_minimum_size = Vector2(520, 18)
	_progress.show_percentage = false
	box.add_child(_progress)
	box.position -= box.get_combined_minimum_size() * 0.5
