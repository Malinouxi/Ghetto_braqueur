class_name StepDonLast
extends MissionStep
## Le Don s'est posé à l'aérodrome (Acte 4, 5/6) : il attend son avion pour
## Palerme (`time_limit` s) au milieu de ses gardes. Le cueillir. Déjà réglé
## en l'air (`run.vars["fin"]`) : l'étape passe toute seule.

@export var time_limit := 240.0
@export var guards := 4
@export var health := 260.0
@export var down_lines := PackedStringArray()

const SPOT_RANGE := 55.0
const KEY := "don_a_terre"


func crew(run: MissionRun) -> SiteGuards:
	var v: Variant = run.vars.get(KEY)
	return v as SiteGuards if is_instance_valid(v) and not (v as Node).is_queued_for_deletion() else null


func don(run: MissionRun) -> Gangster:
	var c := crew(run)
	return c.boss() if c else null


func begin(run: MissionRun) -> void:
	if run.vars.has("fin"):
		return
	run.vars["avion"] = time_limit
	var map := run.world().map
	var center := StepFiesta.airfield_spot(map)
	var seeker := GangCrew.create(run.world())
	run.missions.add_child(seeker)
	seeker.open_ground = true
	var points := seeker.open_spots(center, guards + 1, 7.0)
	seeker.free()
	if points.is_empty():
		points.append(center + Vector3(6, 0, 0))
	var at: Vector3 = points.pop_front()
	var yaws := []
	for p: Vector3 in points:
		yaws.append(atan2(-(p.x - at.x), -(p.z - at.z)))
	var c := SiteGuards.create_site(run.world(), "GardesDuDon", points, yaws, &"smoking")
	c.dress_code = []
	c.kill_text = "Abattue sur la piste. Le Don a eu son avion."
	run.missions.add_child(c)
	c.spawn_posts()
	var boss := Gangster.new()
	boss.name = "DonFortuna"
	c.add_child(boss)
	boss.setup(c, MissionCatalog.look(&"fortuna"), at, 0.0, true)
	boss.health = health
	c.members.append(boss)
	run.add_prop(c)
	run.vars[KEY] = c


func objective(run: MissionRun) -> String:
	var left := ceili(float(run.vars.get("avion", time_limit)))
	return "%s · son avion dans %d:%02d" % [text, left / 60, left % 60]


func target(run: MissionRun) -> Vector3:
	var d := don(run)
	return d.global_position if d else StepFiesta.airfield_spot(run.world().map)


func shows_marker(_run: MissionRun) -> bool:
	return false


func tick(run: MissionRun, delta: float) -> Result:
	if run.vars.has("fin"):
		return Result.DONE
	run.vars["avion"] = float(run.vars["avion"]) - delta
	var c := crew(run)
	if c and not c.hostile and c.distance_to_posts(run.actor_position()) < SPOT_RANGE:
		# Ils l'attendent : pas besoin de la voir de près.
		c.provoke()
	if c == null:
		run.fail_reason = "Le Don a disparu."
		return Result.FAILED
	var d := don(run)
	if d == null or not d.alive:
		run.vars["fin"] = "aerodrome"
		GameState.flags[StepDonFlight.FLAG] = "aerodrome"
		run.missions.say(down_lines)
		c.release()
		return Result.DONE
	if float(run.vars["avion"]) <= 0.0:
		run.fail_reason = "Don Fortuna s'est envolé pour Palerme. Il a même salué."
		return Result.FAILED
	return Result.RUNNING


func stage(run: MissionRun) -> void:
	run.player().respawn_at(Transform3D(Basis(), target(run) + Vector3(0, 0.4, 24)))
