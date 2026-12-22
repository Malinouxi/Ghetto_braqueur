class_name Missions
extends Node3D
## Les missions : donneurs plantés dans l'île, mission en cours (MissionRun),
## répliques, repère d'objectif et GPS, réussite (argent, progression,
## sauvegarde automatique) et échec (« Réessayer » au dernier point de reprise,
## ou « Abandonner »).
##
## Le HUD (MissionHud) écoute les signaux d'EventBus : mission_offered,
## mission_objective, dialogue_line, mission_passed, mission_failed,
## mission_ended ; il rappelle accept(), decline(), retry(), abandon().

## Un donneur vu à cette distance reste sur la carte.
const DISCOVER_RANGE := 80.0
## Les voitures livrées disparaissent au-delà de cette distance (m).
const LEFTOVER_RANGE := 90.0

static var current: Missions

var world: IslandWorld
var catalog: Array[MissionData] = []
var givers := {}
var run: MissionRun
var marker: MissionMarker
## Voitures livrées (verrouillées) qui attendent qu'on s'éloigne.
var leftovers: Array[Vehicle] = []
## Le donneur qui parle (pose de discussion).
var talking_giver: MissionGiver

var _lines: Array = []
var _line_time := 0.0
var _objective := ""
var _fail_pending := false
var _giver_timer := 0.0


func _ready() -> void:
	current = self
	catalog = MissionCatalog.load_all()
	marker = MissionMarker.new()
	marker.name = "Repere"
	add_child(marker)
	if world and world.map:
		for id: StringName in MissionCatalog.GIVERS:
			var info: Dictionary = MissionCatalog.GIVERS[id]
			var l := world.map.landmark(info["place"])
			if l.is_empty():
				push_warning("Donneur %s : lieu inconnu « %s »" % [id, info["place"]])
				continue
			var xform := Transform3D(Basis(Vector3.UP, l["yaw"]), l["position"])
			var at: Vector3 = xform * (info["offset"] as Vector3)
			at.y = world.map.ground_at(at.x, at.z)
			add_giver(id, Transform3D(xform.basis, at))
	EventBus.player_died.connect(_on_player_died)
	EventBus.player_arrested.connect(_on_player_arrested)
	_update_givers()


func _exit_tree() -> void:
	if current == self:
		current = null


func add_giver(id: StringName, xform: Transform3D) -> MissionGiver:
	var giver := MissionGiver.new()
	giver.setup(id, xform)
	giver.discovered = bool(GameState.flags.get("giver_%s" % id, false))
	add_child(giver)
	givers[id] = giver
	return giver


func giver(id: StringName) -> MissionGiver:
	return givers.get(id)


func _hour() -> float:
	return world.day_night.hour if world and world.day_night else DayNight.clock


## La prochaine mission que ce donneur propose maintenant (ou null).
func available_for(giver_id: StringName) -> MissionData:
	for data in catalog:
		if data.giver == giver_id and not data.is_done() and data.is_unlocked() and data.open_at(_hour()):
			return data
	return null


## Un donneur à qui parler (il a une mission, aucune n'est en cours).
func giver_near(at: Vector3) -> MissionGiver:
	if run:
		return null
	for g: MissionGiver in givers.values():
		if g.available and g.is_near(at):
			return g
	return null


## Le donneur propose sa mission : le HUD affiche le panneau (jeu en pause).
func offer(g: MissionGiver) -> void:
	var data := available_for(g.id)
	if data == null or run:
		return
	EventBus.mission_offered.emit(data, g)


func accept(data: MissionData) -> void:
	start(data)


func decline(data: MissionData = null) -> void:
	if data and data.job == PayphoneCalls.JOB and PayphoneCalls.current:
		PayphoneCalls.current.declined()
		return
	EventBus.toast_requested.emit("« Reviens quand tu veux, petite. »")


## `borrowed` : ses véhicules prêtés à la mission, par nom (le taxi des jobs).
func start(data: MissionData, borrowed := {}) -> void:
	if run:
		return
	run = MissionRun.new(self, data)
	for tag: StringName in borrowed:
		run.adopt(tag, borrowed[tag])
	_fail_pending = false
	for g: MissionGiver in givers.values():
		g.set_available(false)
	talking_giver = givers.get(data.giver)
	say(data.intro)
	EventBus.mission_started.emit(data)
	run.save_checkpoint()
	_begin_step(true)


func _begin_step(with_lines: bool) -> void:
	var s := run.current()
	if s == null:
		return
	if s.checkpoint and run.step > 0:
		run.save_checkpoint()
	s.begin(run)
	if with_lines:
		say(s.lines)
	_set_objective(s.objective(run))


func _physics_process(delta: float) -> void:
	_giver_timer -= delta
	if _giver_timer <= 0.0:
		_giver_timer = 0.5
		_update_givers()
		_clear_leftovers()
	if run == null:
		return
	if run.failed:
		var p := run.player()
		if _fail_pending and (p == null or not p.is_down()):
			_fail_pending = false
			if not run.data.retry:
				var reason := run.fail_reason
				abandon()
				EventBus.toast_requested.emit(reason)
				return
			EventBus.mission_failed.emit(run.fail_reason)
		return
	run.elapsed += delta
	var s := run.current()
	match s.tick(run, delta):
		MissionStep.Result.DONE:
			s.finish(run)
			run.step += 1
			if run.step >= run.data.steps.size():
				_complete()
				return
			_begin_step(true)
		MissionStep.Result.FAILED:
			fail(run.fail_reason)
			return
	if run:
		_set_objective(run.current().objective(run))
		_update_target()


func _set_objective(text: String) -> void:
	if text != _objective:
		_objective = text
		EventBus.mission_objective.emit(text)


func _update_target() -> void:
	var s := run.current()
	var at := s.target(run)
	if at == Vector3.INF:
		marker.visible = false
		if world and world.gps and world.gps.has_target():
			world.gps.clear()
		return
	marker.show_at(at, s.target_radius(run))
	marker.visible = s.shows_marker(run)
	if world and world.gps:
		var flat := Vector2(at.x, at.z)
		if world.gps.target.distance_to(flat) > 8.0:
			world.gps.set_target(flat, true, s.flies_there(run))


## Mission réussie : répliques de fin, argent, progression, sauvegarde.
func _complete() -> void:
	var data := run.data
	run.clear_vehicles(true)
	run = null
	marker.visible = false
	if world and world.gps:
		world.gps.clear()
	_set_objective("")
	say(data.outro)
	GameState.add_money(data.reward)
	if data.job == &"":
		GameState.flags[data.flag()] = true
	if data.promotes > MissionCatalog.rank():
		GameState.flags[MissionCatalog.RANK_FLAG] = data.promotes
		EventBus.toast_requested.emit("Promotion : %s !" % MissionCatalog.rank_name())
	SaveGame.save(_hour())
	EventBus.mission_passed.emit(data, data.reward)
	_update_givers()


## Mission ratée : le HUD propose « Réessayer » une fois l'héroïne debout
## (réveillée à l'hôpital, sortie du commissariat...).
func fail(reason: String) -> void:
	if run == null or run.failed:
		return
	run.failed = true
	run.fail_reason = reason
	_fail_pending = true
	_lines.clear()
	_line_time = 0.0
	marker.visible = false
	if world and world.gps:
		world.gps.clear()
	_set_objective("")


## Repart du dernier point de reprise, sans étoiles, vie pleine.
func retry() -> void:
	if run == null:
		return
	GameState.wanted.clear(&"mission")
	GameState.heal(GameState.MAX_HEALTH)
	run.restore_checkpoint()
	_begin_step(false)
	EventBus.mission_started.emit(run.data)


func abandon() -> void:
	if run == null:
		return
	run.clear_vehicles()
	run = null
	marker.visible = false
	if world and world.gps:
		world.gps.clear()
	_set_objective("")
	EventBus.mission_ended.emit()
	_update_givers()


## Bouton de l'étape en cours (HUD, à bord) ; vide : aucun.
func action_text() -> String:
	return run.current().action_text(run) if is_running() and run.current() else ""


func act() -> void:
	if not action_text().is_empty():
		run.current().act(run)


func is_running() -> bool:
	return run != null and not run.failed


func _on_player_died(_cause: String) -> void:
	if is_running():
		fail("Marisol a fini à l'hôpital.")


func _on_player_arrested() -> void:
	if is_running():
		fail("Marisol a fini au poste.")


# --- Répliques -----------------------------------------------------------------------

## Ajoute des répliques « qui|texte » à la file.
func say(lines: PackedStringArray) -> void:
	for line in lines:
		var parts := line.split("|", true, 1)
		if parts.size() == 2:
			_lines.append([StringName(parts[0]), parts[1]])
		else:
			_lines.append([&"", line])
	if _line_time <= 0.0:
		_next_line()


func is_talking() -> bool:
	return _line_time > 0.0 or not _lines.is_empty()


## On touche l'écran : réplique suivante.
func skip_line() -> void:
	if _line_time > 0.0:
		_next_line()


static func line_duration(text: String) -> float:
	return clampf(1.4 + text.length() * 0.05, 2.4, 7.0)


func _next_line() -> void:
	if _lines.is_empty():
		_line_time = 0.0
		if talking_giver and is_instance_valid(talking_giver):
			talking_giver.set_talking(false)
		EventBus.dialogue_line.emit("", Color.WHITE, "")
		return
	var line: Array = _lines.pop_front()
	var who: StringName = line[0]
	var text: String = line[1]
	_line_time = line_duration(text)
	if talking_giver and is_instance_valid(talking_giver):
		talking_giver.set_talking(who == talking_giver.id)
	EventBus.dialogue_line.emit(MissionCatalog.speaker_name(who) if who != &"" else "", MissionCatalog.speaker_color(who), text)


func _process(delta: float) -> void:
	if _line_time > 0.0:
		_line_time -= delta
		if _line_time <= 0.0:
			_next_line()


# --- Donneurs et voitures livrées ----------------------------------------------------

func _update_givers() -> void:
	var at := world.actor_position() if world and world.is_ready else Vector3.INF
	for g: MissionGiver in givers.values():
		var has_mission := available_for(g.id) != null
		g.set_available(run == null and has_mission)
		# Repéré en passant près de lui, ou dès qu'il a une mission pour elle
		# (son icône apparaît alors sur le radar et la carte).
		if not g.discovered and (has_mission or (at != Vector3.INF and at.distance_to(g.global_position) < DISCOVER_RANGE)):
			g.discovered = true
			GameState.flags["giver_%s" % g.id] = true


func _clear_leftovers() -> void:
	if leftovers.is_empty() or world == null:
		return
	var at := world.actor_position()
	for v in leftovers.duplicate():
		if not is_instance_valid(v):
			leftovers.erase(v)
		elif v.driver == null and v.global_position.distance_to(at) > LEFTOVER_RANGE:
			leftovers.erase(v)
			v.queue_free()
