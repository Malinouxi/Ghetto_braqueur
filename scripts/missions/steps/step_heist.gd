class_name StepHeist
extends MissionStep
## Braquer un bâtiment (J8) : `building` est le nom d'un HeistSite (« Bijouterie
## Oro Puro »). Ses vitrines se cassent (coup ou balle) et remplissent le sac
## de butin marqué (`run.vars["butin"]`, à écouler chez le receleur :
## StepFence). La première vitrine cassée (ou une arme sortie sous une
## caméra) déclenche l'alarme : `alarm_stars` étoiles, une de
## plus si une caméra en état l'a filmée. Des vigiles (`guards`) gardent la
## boutique. Fini quand elle ressort avec au moins `need` vitrines.

@export var building := ""
@export var need := 6
@export var guards := true
@export var alarm_stars := 2
@export var alarm_toast := "L'alarme hurle ! La police arrive."
@export var filmed_toast := "Les caméras t'ont filmée : la police a ton portrait."
@export var out_text := "Sors avec le butin !"
@export var back_text := "Il te manque des bijoux : retourne casser des vitrines !"


func site(_run: MissionRun) -> HeistSite:
	return HeistSite.named(building)


func begin(run: MissionRun) -> void:
	var s := site(run)
	if s == null:
		push_warning("Braquage : bâtiment inconnu « %s »" % building)
		return
	s.repair()
	s.arm(true)
	run.vars["butin"] = 0
	run.vars["vitrines"] = 0
	run.vars["alarme"] = false
	if guards and run.world():
		var posts: Array = []
		var yaws: Array = []
		for g: Array in LandmarkModel.heist_guards(s.service.kind):
			posts.append(s.global_transform * (g[0] as Vector3))
			yaws.append(s.service.yaw + float(g[1]))
		var crew := SiteGuards.create_site(run.world(), "Vigiles_" + s.name, posts, yaws)
		crew.kill_text = "Abattue par le vigile de la Joyería. Il visait la vitrine, paraît-il."
		run.missions.add_child(crew)
		crew.spawn_posts()
		run.add_prop(crew)


## Vitrines cassées depuis la dernière image : butin, message, alarme.
func _count_smashed(run: MissionRun, s: HeistSite) -> void:
	var broken := s.broken_cases()
	var seen := int(run.vars.get("vitrines", 0))
	if broken <= seen:
		return
	run.vars["vitrines"] = broken
	run.vars["butin"] = int(run.vars.get("butin", 0)) + (broken - seen) * JewelCase.VALUE
	var left := need - broken
	if left > 0:
		EventBus.toast_requested.emit("Bijoux raflés ! Encore %d vitrine%s." % [left, "s" if left > 1 else ""])
	else:
		EventBus.toast_requested.emit("Le sac est plein : file !")
	ring_alarm(run, run.actor_position())


## L'alarme : étoiles, plus une si une caméra en état la filme.
func ring_alarm(run: MissionRun, at: Vector3) -> void:
	if bool(run.vars.get("alarme", false)):
		return
	run.vars["alarme"] = true
	var s := site(run)
	var stars := alarm_stars
	var filmed := s != null and s.filmed(run.actor_position())
	if filmed:
		stars += 1
	for i in stars - GameState.wanted.stars:
		GameState.wanted.add_star(at)
	EventBus.toast_requested.emit(filmed_toast if filmed else alarm_toast)
	EventBus.stimulus_emitted.emit(&"coup_de_feu", at, 40.0, run.player())


func objective(run: MissionRun) -> String:
	var s := site(run)
	var got := s.broken_cases() if s else 0
	var loot := int(run.vars.get("butin", 0))
	if got >= need:
		return "%s (butin : $%d)" % [out_text, loot]
	if s and not s.is_inside(run.actor_position()) and got > 0:
		return "%s (%d/%d)" % [back_text, got, need]
	return "%s (%d/%d)" % [text, got, need]


func target(run: MissionRun) -> Vector3:
	var s := site(run)
	if s == null:
		return Vector3.INF
	if s.broken_cases() >= need:
		return Vector3.INF
	var at := run.actor_position()
	var best := Vector3.INF
	for c in s.cases:
		if not c.broken and (best == Vector3.INF or c.global_position.distance_squared_to(at) < best.distance_squared_to(at)):
			best = c.global_position
	return best + Vector3.UP * 1.2 if best != Vector3.INF else best


func tick(run: MissionRun, _delta: float) -> Result:
	var s := site(run)
	if s == null:
		return Result.FAILED
	_count_smashed(run, s)
	var p := run.player()
	# Une arme sortie sous l'œil d'une caméra : le bijoutier appuie sur le bouton.
	if p and not bool(run.vars.get("alarme", false)) and p.vehicle == null and p.combat \
			and p.combat.weapon() and p.combat.weapon().is_gun() and s.is_inside(p.global_position) \
			and s.filmed(p.global_position):
		ring_alarm(run, p.global_position)
	if s.broken_cases() >= need and not s.is_inside(run.actor_position()):
		return Result.DONE
	return Result.RUNNING


func finish(run: MissionRun) -> void:
	var s := site(run)
	if s:
		s.arm(false)
