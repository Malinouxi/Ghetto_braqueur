class_name StepDonFlight
extends MissionStep
## Le Don s'enfuit en hélicoptère vers l'aérodrome (Acte 4, 5/6). Trois
## façons d'en finir, notées dans `flags["fin_fortuna"]` :
## - `abattu` : l'hélicoptère descendu (lance-roquettes prêté, ou autre) ;
## - `patins` : le rattraper en hélicoptère (*Il Padrino* est resté à la
##   poupe), s'en approcher et sauter sur ses patins ;
## - rien : il se pose, la suite est à terre (StepDonLast).

@export var rockets := 3
@export var bonus := 4000
@export var down_lines := PackedStringArray()
@export var skid_lines := PackedStringArray()
@export var landed_lines := PackedStringArray()

const FLAG := "fin_fortuna"
const JUMP_RANGE := 13.0
const JUMP_TEXT := "SAUTER SUR SES PATINS"
const PADRINO := &"padrino"


func begin(run: MissionRun) -> void:
	run.vars.erase("fin")
	var h := StepFiesta.heli(run)
	if h == null:
		# Reprise : il vient de décoller.
		h = StepFiesta.call_heli(run)
		h.position = h.hover
	h.aboard = true
	if h.leg < DonHeli.Leg.GO:
		h.leg = DonHeli.Leg.GO
	YachtParty.ensure(run).panic()
	YachtParty.of(run).board_now()
	var loan := WeaponLoan.lend(&"roquettes", rockets)
	run.missions.add_child(loan)
	run.add_prop(loan)
	ensure_padrino(run)


## Un appareil en état sur l'aire du yacht (le sien a pu s'envoler).
static func ensure_padrino(run: MissionRun) -> void:
	var world := run.world()
	var spots := world.aircraft_spots
	if spots == null:
		return
	for i in spots.spots.size():
		if spots.spots[i]["file"] != "padrino":
			continue
		var at: Vector3 = spots.spots[i]["position"]
		for node in world.get_tree().get_nodes_in_group(Vehicle.GROUP):
			var v := node as Aircraft
			if v and not v.is_queued_for_deletion() and not v.is_wrecked() and v.global_position.distance_to(at) < 6.0:
				return
		if world.actor_position().distance_to(at) < 4.0:
			return
		run.spawn_vehicle(PADRINO, VehicleCatalog.aircraft("padrino"), Color(0, 0, 0, 0), spots.spots[i]["transform"])
		return


func can_jump(run: MissionRun) -> bool:
	var h := StepFiesta.heli(run)
	var p := run.player()
	return h != null and p != null and h.leg == DonHeli.Leg.GO and not h.is_down() and p.vehicle is Helicopter \
			and p.vehicle.global_position.distance_to(h.global_position) < JUMP_RANGE


func action_text(run: MissionRun) -> String:
	return JUMP_TEXT if can_jump(run) else ""


## Elle lâche ses commandes, attrape les patins, sort le Don et prend sa place.
func act(run: MissionRun) -> void:
	if not can_jump(run):
		return
	var h := StepFiesta.heli(run)
	var p := run.player()
	var old := p.vehicle
	SlowMotion.request(&"patins", 0.3, 1.6, 5)
	p.exit_vehicle()
	old.health = 0.0
	var xf := Transform3D(Basis(Vector3.UP, h.rotation.y), h.global_position)
	var v := h.velocity
	FallingDon.drop(run.missions, run.world().map, xf * Vector3(2.2, 0.0, 0.0), v * 0.6 + xf.basis.x * 3.0)
	h.queue_free()
	run.vars.erase("don_helico")
	var mine := run.spawn_vehicle(&"don_pris", h.data, DonHeli.BLACK, xf) as Helicopter
	mine.rotor = 1.0
	p.place(xf)
	p.enter_vehicle(mine)
	mine.linear_velocity = v
	mine.forget_impacts()
	_end(run, "patins", skid_lines)


func _end(run: MissionRun, how: String, said: PackedStringArray) -> void:
	run.vars["fin"] = how
	GameState.flags[FLAG] = how
	if how != "aerodrome":
		GameState.add_money(bonus)
	run.missions.say(said)


func objective(run: MissionRun) -> String:
	var h := StepFiesta.heli(run)
	if h == null:
		return text
	var left := Vector2(h.goal.x - h.position.x, h.goal.z - h.position.z).length()
	return "%s (%d %%) · aérodrome dans %d m" % [text, ceili(h.hull() * 100.0), roundi(left)]


func target(run: MissionRun) -> Vector3:
	var h := StepFiesta.heli(run)
	return h.global_position if h else Vector3.INF


func shows_marker(_run: MissionRun) -> bool:
	return false


func flies_there(_run: MissionRun) -> bool:
	return true


func tick(run: MissionRun, delta: float) -> Result:
	if run.vars.has("fin"):
		return Result.DONE
	var h := StepFiesta.heli(run)
	if h == null:
		run.fail_reason = "Le Don a disparu dans les nuages."
		return Result.FAILED
	h.advance(delta, run.actor_position())
	StepFiesta.dim(run, delta)
	if h.state == PromoterHeli.State.WRECK:
		_end(run, "abattu", down_lines)
		return Result.DONE
	if h.leg == DonHeli.Leg.DOWN:
		run.missions.say(landed_lines)
		return Result.DONE
	return Result.RUNNING


func finish(run: MissionRun) -> void:
	StepFiesta.relight(run)


## Capture : à la poupe, l'hélicoptère à 60 m.
func stage(run: MissionRun) -> void:
	var y := StepServe.yacht(run.world().map)
	run.player().respawn_at(Transform3D(y.basis, y * Vector3(-3.0, Seaside.MAFIA_DECK + 0.3, 14.0)))
