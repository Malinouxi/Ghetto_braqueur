class_name StepVilla
extends MissionStep
## Le cambriolage de la villa du juge (J8), dans Les Hauts, de nuit : des
## vigiles de la sécurité privée (SiteGuards) gardent le jardin ; le coffre
## (HeistSafe) est sur la terrasse. Un vigile qui la voit (devant lui, à moins
## de SIGHT_NIGHT m la nuit, SIGHT_DAY le jour, rien entre eux) ou un délit
## près d'eux : l'alarme (`alarm_stars`), ils tirent. Le butin (`loot`) va
## dans le sac au coffre ouvert ; fini à LEAVE m du coffre.

const SIGHT_NIGHT := 9.0
const SIGHT_DAY := 18.0
## Champ de vision (cosinus du demi-angle, 66°).
const CONE := 0.4
const LEAVE := 30.0
## Rayon des cent pas des vigiles autour de leur poste (m).
const PACE := 1.5

@export var drill_time := 8.0
@export var loot := 6000
@export var alarm_stars := 2
@export var safe_text := "Perce le coffre de la terrasse sans te faire voir"
@export var alarm_text := "Perce le coffre, vite : les vigiles t'ont vue !"
@export var out_text := "File avec le butin !"
@export var seen_toast := "Un vigile t'a vue : l'alarme de la villa hurle !"
## Quelle villa (« villa:<owner> », Villas.rank_of), et ses textes.
@export var owner := "juge"
@export var kill_text := "Abattue par la sécurité de la villa. Le juge dormait : il n'a rien entendu, comme toujours."
@export var open_toast := "Le coffre s'ouvre : bijoux, liasses et un dossier « Corruption ». $%d de butin !"
@export var lost_text := "La villa a disparu. Le juge a de bons avocats."
## Caméras qui balaient la façade et le portail (Acte 4, 4/6) ; Luz, si elle
## est de l'équipe, les coupe. Filmée CAMERA_TIME s : l'alarme.
@export var cameras := false
@export var camera_toast := "La caméra t'a filmée : l'alarme de la villa hurle !"
const CAMERA_TIME := 1.1
const SWEEP := 0.45
const SWEEP_SPEED := 0.7


func _key(run: MissionRun) -> String:
	return "villa_%s" % run.step


func safe(run: MissionRun) -> HeistSafe:
	var v: Variant = run.vars.get(_key(run) + "_coffre")
	return v as HeistSafe if v != null and is_instance_valid(v) else null


func crew(run: MissionRun) -> SiteGuards:
	var v: Variant = run.vars.get(_key(run) + "_vigiles")
	return v as SiteGuards if v != null and is_instance_valid(v) else null


func begin(run: MissionRun) -> void:
	var world := run.world()
	if world == null or safe(run):
		return
	var vi := Villas.heist_villa(world.map, Villas.rank_of(owner))
	if vi < 0:
		push_warning("Cambriolage : pas de villa à piscine")
		return
	var spots := Villas.heist_spots(world.map, vi)
	var guards := SiteGuards.create_site(world, "VigilesVilla", spots["posts"], spots["yaws"], &"securite")
	guards.kill_text = kill_text
	# La nuit, ils font les cent pas (et regardent où ils vont).
	guards.pace = PACE
	run.missions.add_child(guards)
	guards.spawn_posts()
	run.add_prop(guards)
	var box := HeistSafe.new()
	box.name = "CoffreVilla"
	box.drill_time = drill_time
	run.missions.add_child(box)
	box.global_transform = spots["safe"]
	run.add_prop(box)
	run.vars[_key(run) + "_coffre"] = box
	run.vars[_key(run) + "_vigiles"] = guards
	run.vars["alarme"] = false
	run.vars[_key(run) + "_film"] = 0.0
	if cameras:
		_hang_cameras(run, spots["cameras"])
	if not run.vars.has("butin"):
		run.vars["butin"] = 0


func objective(run: MissionRun) -> String:
	var box := safe(run)
	if box and box.opened:
		return "%s (butin : $%d)" % [out_text, int(run.vars.get("butin", 0))] if loot > 0 else out_text
	var pct := roundi(box.progress * 100.0) if box else 0
	if filmed(run) > 0.0 and not bool(run.vars.get("alarme", false)):
		return "La caméra te filme : sors du champ !"
	return "%s (%d %%)" % [alarm_text if bool(run.vars.get("alarme", false)) else safe_text, pct]


## Les caméras de la villa (en état ou pas).
func eyes(run: MissionRun) -> Array:
	return run.vars.get(_key(run) + "_cameras", [])


## Depuis combien de temps une caméra la filme (s).
func filmed(run: MissionRun) -> float:
	return float(run.vars.get(_key(run) + "_film", 0.0))


func _hang_cameras(run: MissionRun, places: Array) -> void:
	var hung := []
	var cut := Specialists.has(Specialists.PIRATE)
	for xf: Transform3D in places:
		var c := SecurityCamera.new()
		c.name = "CameraVilla"
		run.missions.add_child(c)
		c.global_transform = xf
		c.armed = true
		c.jammed = cut
		c.set_meta(&"cap", xf.basis.get_euler().y)
		run.add_prop(c)
		hung.append(c)
	run.vars[_key(run) + "_cameras"] = hung
	if cut:
		EventBus.toast_requested.emit("Luz : « Caméras coupées. À la place, le gardien regarde un match de 1978. »")


## Elles balaient de gauche à droite ; vrai si elle vient d'être filmée trop
## longtemps.
func _film(run: MissionRun, at: Vector3, delta: float) -> bool:
	var seen := false
	for i in eyes(run).size():
		var c: Variant = eyes(run)[i]
		if not is_instance_valid(c):
			continue
		var cam := c as SecurityCamera
		if not cam.broken and not cam.jammed:
			cam.rotation.y = float(cam.get_meta(&"cap")) + sin(run.elapsed * SWEEP_SPEED + i * PI) * SWEEP
			seen = seen or cam.sees(at)
	var now := filmed(run) + delta if seen else maxf(filmed(run) - delta * 0.7, 0.0)
	run.vars[_key(run) + "_film"] = now
	return now >= CAMERA_TIME

func target(run: MissionRun) -> Vector3:
	var box := safe(run)
	return box.front() if box and not box.opened else Vector3.INF


func target_radius(_run: MissionRun) -> float:
	return 1.0


## Un vigile en vie la voit-il ? (devant lui, assez près, rien entre eux)
func spotted(run: MissionRun, at: Vector3) -> bool:
	var guards := crew(run)
	if guards == null:
		return false
	var reach := SIGHT_NIGHT if DayNight.night > 0.3 else SIGHT_DAY
	var chest := at + Vector3.UP * 1.2
	for g in guards.members:
		if not is_instance_valid(g) or not g.alive:
			continue
		var eye := g.global_position + Vector3.UP * 1.6
		var to := chest - eye
		if to.length() > reach:
			continue
		var flat := Vector3(to.x, 0.0, to.z)
		var forward := -g.global_basis.z
		forward.y = 0.0
		if flat.length() > 1.2 and forward.normalized().dot(flat.normalized()) < CONE:
			continue
		if guards._sees(eye, chest):
			return true
	return false


func tick(run: MissionRun, delta: float) -> Result:
	var box := safe(run)
	if box == null:
		run.fail_reason = lost_text
		return Result.FAILED
	var at := run.actor_position()
	var p := run.player()
	var guards := crew(run)
	if not bool(run.vars.get("alarme", false)) and (spotted(run, at) or (guards and guards.hostile)):
		ring_alarm(run, at)
	if cameras and not bool(run.vars.get("alarme", false)) and _film(run, at, delta):
		ring_alarm(run, at, camera_toast)
	if box.step(delta, at, p != null and p.vehicle == null):
		run.vars["butin"] = int(run.vars.get("butin", 0)) + loot
		EventBus.toast_requested.emit(open_toast % loot if open_toast.contains("%d") else open_toast)
	if box.opened and box.global_position.distance_to(at) > LEAVE:
		return Result.DONE
	return Result.RUNNING


func ring_alarm(run: MissionRun, at: Vector3, why := "") -> void:
	if bool(run.vars.get("alarme", false)):
		return
	run.vars["alarme"] = true
	var guards := crew(run)
	if guards:
		guards.provoke()
	for i in alarm_stars - GameState.wanted.stars:
		GameState.wanted.add_star(at)
	EventBus.toast_requested.emit(why if not why.is_empty() else seen_toast)
