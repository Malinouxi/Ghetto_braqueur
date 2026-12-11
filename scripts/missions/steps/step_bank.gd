class_name StepBank
extends MissionStep
## Le casse de la Banque Centrale (J8) : passer le portillon des guichets,
## percer la porte ronde de la chambre forte (collée devant, `drill_time` s,
## ça reprend où ça en était), prendre les sacs de billets (`bags`, chacun
## `bag_value` $ de butin marqué ; sur son dos, ils la ralentissent :
## Player.set_loot_bags) et ressortir. Les vigiles gardent le hall ; la
## perceuse (ou une arme sortie sous une caméra) déclenche l'alarme
## (`alarm_stars`, +1 si une caméra en état la filme) ; dehors avec les sacs,
## toute l'île la cherche (`exit_stars`).

const BANK := "Banque Centrale"
## Pour percer : à pied, à moins de ça du point devant la porte (m).
const DRILL_REACH := 1.4
## Pour prendre un sac (m).
const BAG_REACH := 1.5

@export var drill_time := 15.0
@export var bags := 3
@export var bag_value := 5000
## Alarme silencieuse : la police arrive, mais pas tout de suite en force.
@export var alarm_stars := 2
## La perceuse ne déclenche l'alarme silencieuse qu'au bout de ça (s de
## perçage) : le temps d'avancer avant que la police n'arrive (J9).
@export var alarm_delay := 8.0
@export var exit_stars := 4
@export var guards := true
@export var drill_text := "Perce la porte de la chambre forte (derrière les guichets)"
@export var bag_text := "Prends les sacs de billets"
@export var out_text := "Sors de la banque avec les sacs !"
@export var alarm_toast := "Alarme silencieuse : la police arrive. Perce plus vite !"
@export var filmed_toast := "Les caméras de la banque t'ont filmée : ta photo est déjà au commissariat."
@export var exit_toast := "Toute l'île te cherche : file à la voiture !"


func site(_run: MissionRun) -> HeistSite:
	return HeistSite.named(BANK)


## Où se tenir pour percer : devant la porte ronde, côté guichets.
func drill_point(run: MissionRun) -> Vector3:
	var s := site(run)
	if s == null:
		return Vector3.INF
	var door := LandmarkModel.vault_door_local()
	return s.global_transform * Vector3(door.origin.x, 0.0, door.origin.z - LandmarkModel.VAULT_WALL * 0.5 - 0.8)


func _bags(run: MissionRun) -> Array:
	var out: Array = []
	for b: Variant in run.vars.get("sacs", []):
		if b != null and is_instance_valid(b):
			out.append(b)
	return out


func begin(run: MissionRun) -> void:
	var s := site(run)
	if s == null:
		push_warning("Casse : pas de banque")
		return
	s.repair()
	s.arm(true)
	if BankVault.current:
		BankVault.current.close()
	run.vars["perceuse"] = 0.0
	run.vars["alarme"] = false
	run.vars["sacs"] = []
	run.vars["sacs_pris"] = 0
	if not run.vars.has("butin"):
		run.vars["butin"] = 0
	if guards and run.world():
		var posts: Array = []
		var yaws: Array = []
		for g: Array in LandmarkModel.heist_guards(s.service.kind):
			posts.append(s.global_transform * (g[0] as Vector3))
			yaws.append(s.service.yaw + float(g[1]))
		var crew := SiteGuards.create_site(run.world(), "VigilesBanque", posts, yaws)
		crew.kill_text = "Abattue par les vigiles de la Banque Centrale. Votre argent est en sécurité, le leur aussi."
		run.missions.add_child(crew)
		crew.spawn_posts()
		run.add_prop(crew)


func _drill_noise_alarm(run: MissionRun, at: Vector3) -> void:
	if bool(run.vars.get("alarme", false)):
		return
	run.vars["alarme"] = true
	var s := site(run)
	var stars := alarm_stars
	var filmed := s != null and s.filmed(at)
	if filmed:
		stars += 1
	for i in stars - GameState.wanted.stars:
		GameState.wanted.add_star(at)
	EventBus.toast_requested.emit(filmed_toast if filmed else alarm_toast)
	EventBus.stimulus_emitted.emit(&"coup_de_feu", at, 40.0, run.player())


## Les sacs de billets par terre dans la chambre forte (quand elle s'ouvre).
func _spawn_bags(run: MissionRun) -> void:
	var s := site(run)
	var r := LandmarkModel.vault_rect()
	var list: Array = []
	for i in bags:
		var bag := MeshInstance3D.new()
		bag.name = "SacBanque%d" % i
		bag.mesh = Player.bag_mesh()
		bag.visibility_range_end = 60.0
		run.missions.add_child(bag)
		var local := Vector3(r.position.x + 1.0 + (i % 3) * 1.1, 0.0, r.get_center().y - 0.6 + (i / 3) * 0.9)
		bag.global_transform = Transform3D(s.global_basis.rotated(Vector3.UP, i * 0.9), s.global_transform * local)
		run.add_prop(bag)
		list.append(bag)
	run.vars["sacs"] = list


func objective(run: MissionRun) -> String:
	var taken := int(run.vars.get("sacs_pris", 0))
	if taken >= bags:
		return "%s (butin : $%d)" % [out_text, int(run.vars.get("butin", 0))]
	if BankVault.current and BankVault.current.is_open:
		return "%s (%d/%d)" % [bag_text, taken, bags]
	return "%s (%d %%)" % [drill_text, roundi(float(run.vars.get("perceuse", 0.0)) * 100.0)]


func target(run: MissionRun) -> Vector3:
	if int(run.vars.get("sacs_pris", 0)) >= bags:
		return Vector3.INF
	var left := _bags(run)
	if not left.is_empty():
		return (left[0] as Node3D).global_position + Vector3.UP * 0.6
	return drill_point(run)


func target_radius(run: MissionRun) -> float:
	return 0.0 if not _bags(run).is_empty() else 1.0


func tick(run: MissionRun, delta: float) -> Result:
	var s := site(run)
	var vault := BankVault.current
	if s == null or vault == null:
		run.fail_reason = "La banque a fermé. Définitivement."
		return Result.FAILED
	var p := run.player()
	var at := run.actor_position()
	var on_foot := p != null and p.vehicle == null
	# Une arme sortie sous l'œil d'une caméra : le guichetier appuie sur le bouton.
	if on_foot and p.combat and p.combat.weapon() and p.combat.weapon().is_gun() \
			and s.is_inside(at) and s.filmed(at):
		_drill_noise_alarm(run, at)
	if not vault.is_open:
		var d := drill_point(run) - at
		if on_foot and Vector2(d.x, d.z).length() < DRILL_REACH and absf(d.y) < 1.5:
			var done := minf(float(run.vars.get("perceuse", 0.0)) + delta / drill_time, 1.0)
			if done * drill_time >= alarm_delay:
				_drill_noise_alarm(run, at)
			run.vars["perceuse"] = done
			if done >= 1.0:
				vault.open()
				_spawn_bags(run)
				EventBus.toast_requested.emit("La porte de la chambre forte tourne sur ses gonds. Ça brille.")
		return Result.RUNNING
	for bag: Node3D in _bags(run):
		var d := bag.global_position - at
		if on_foot and Vector2(d.x, d.z).length() < BAG_REACH and absf(d.y) < 1.5:
			bag.queue_free()
			var taken := int(run.vars.get("sacs_pris", 0)) + 1
			run.vars["sacs_pris"] = taken
			run.vars["butin"] = int(run.vars.get("butin", 0)) + bag_value
			p.set_loot_bags(taken)
			EventBus.toast_requested.emit("Sac de billets ! (%d/%d) Ça pèse..." % [taken, bags])
	if int(run.vars.get("sacs_pris", 0)) >= bags and not s.is_inside(at):
		return Result.DONE
	return Result.RUNNING


func finish(run: MissionRun) -> void:
	var s := site(run)
	if s:
		s.arm(false)
	for i in exit_stars - GameState.wanted.stars:
		GameState.wanted.add_star(run.actor_position())
	EventBus.toast_requested.emit(exit_toast)
