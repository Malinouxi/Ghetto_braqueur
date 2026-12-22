class_name StepGolf
extends MissionStep
## « Partie de golf avec le Don » (Acte 4, 3/6) : suivre Don Fortuna en
## voiturette (`vehicle`) sur `count` trous (GolfRound), putter à chaque trou
## sauf le dernier : une balle rentrée rapporte `bonus` (versé à la fin). Un
## fer lui est prêté. Toucher le Don : raté. Au dernier trou il téléphone
## (`call_lines`), puis s'en va : fini.

@export var vehicle: StringName = &"voiturette"
@export var count := 5
@export var bonus := 250
## Répliques en route vers chaque trou (un PackedStringArray par trou).
@export var ride_lines: Array = []
## Au premier putt : comment faire.
@export var turn_lines := PackedStringArray()
@export var good_lines: Array = []
@export var bad_lines: Array = []
@export var call_lines := PackedStringArray()
@export var offended_text := "On ne touche pas au Don. Pas encore."


func round_of(run: MissionRun) -> GolfRound:
	var r: Variant = run.vars.get("partie")
	# (« Réessayer » : l'ancienne partie vit encore jusqu'à la fin de l'image.)
	return r as GolfRound if r != null and is_instance_valid(r) and not (r as Node).is_queued_for_deletion() else null


func begin(run: MissionRun) -> void:
	if round_of(run):
		return
	var from := run.resolve("golf:club") + Vector3(-9.0, 0.0, 2.0)
	var r := GolfRound.create(run.world().map, run.player(), count, from)
	run.missions.add_child(r)
	run.add_prop(r)
	r.ball_done.connect(_on_ball.bind(run))
	run.vars["partie"] = r
	run.vars["partie_dit"] = -1
	run.vars["partie_tour"] = false
	run.vars["partie_appel"] = false
	run.vars["partie_club"] = WeaponLoan.lend(&"fer_7", 0)
	run.missions.add_child(run.vars["partie_club"])
	run.add_prop(run.vars["partie_club"])


func _on_ball(holed: bool, run: MissionRun) -> void:
	var r := round_of(run)
	var said: Array = good_lines if holed else bad_lines
	if holed:
		EventBus.toast_requested.emit("DANS LE TROU ! +%d $" % bonus)
		SoundKit.ui(&"cascade", -4.0)
	if r and r.hole < said.size():
		run.missions.say(said[r.hole])


func tick(run: MissionRun, delta: float) -> Result:
	var r := round_of(run)
	if r == null:
		run.fail_reason = "Le Don est parti sans toi."
		return Result.FAILED
	r.paused = GameState.wanted.stars > 0
	r.advance(delta, run.is_talking())
	if r.offended:
		run.fail_reason = offended_text
		return Result.FAILED
	if r.state == GolfRound.State.RIDE and int(run.vars["partie_dit"]) < r.hole:
		run.vars["partie_dit"] = r.hole
		if r.hole < ride_lines.size():
			run.missions.say(ride_lines[r.hole])
	if r.state == GolfRound.State.HER_TURN and not run.vars["partie_tour"]:
		run.vars["partie_tour"] = true
		run.missions.say(turn_lines)
	if r.state == GolfRound.State.CALL:
		if not run.vars["partie_appel"]:
			# Elle est là pour l'entendre.
			if GolfRound.flat(run.actor_position()).distance_to(GolfRound.flat(r.don.global_position)) < GolfRound.LEASH:
				run.vars["partie_appel"] = true
				run.missions.say(call_lines)
		elif not run.is_talking():
			return Result.DONE
	return Result.RUNNING


func objective(run: MissionRun) -> String:
	var r := round_of(run)
	if r == null:
		return text
	if r.paused:
		return "Sème les flics : le Don ne joue pas avec des sirènes."
	var mark := "Trou %d/%d · %d dans le trou · " % [r.hole + 1, count, r.score]
	match r.state:
		GolfRound.State.RIDE:
			return mark + "Suis le Don"
		GolfRound.State.WALK, GolfRound.State.HIS_SHOT, GolfRound.State.HIS_BALL:
			return mark + "Le Don joue. On se tait."
		GolfRound.State.HER_TURN:
			if r.can_putt():
				return mark + "Frappe quand la jauge est dans le vert"
			return mark + ("Descends et va à ta balle, la rose" if run.player().vehicle else "Va à ta balle, la rose")
		GolfRound.State.CALL:
			return mark + "Le Don téléphone"
	return mark + "Remonte et suis le Don"


func target(run: MissionRun) -> Vector3:
	var r := round_of(run)
	if r == null:
		return Vector3.INF
	if r.state == GolfRound.State.HER_TURN:
		return r.her_ball_at()
	return (r.don.global_position if r.don.standing else r.cart.global_position) + Vector3.UP * 2.2


func target_radius(run: MissionRun) -> float:
	var r := round_of(run)
	return 1.6 if r and r.state == GolfRound.State.HER_TURN else 0.0


func flies_there(_run: MissionRun) -> bool:
	return true


func action_text(run: MissionRun) -> String:
	var r := round_of(run)
	return "Frapper la balle" if r and r.can_putt() else ""


func act(run: MissionRun) -> void:
	var r := round_of(run)
	if r == null:
		return
	if GameState.arsenal.current != &"fer_7":
		GameState.arsenal.select(&"fer_7")
	r.putt()


func finish(run: MissionRun) -> void:
	var r := round_of(run)
	if r:
		GameState.add_money(r.score * bonus)
		r.leave()
	var club: Variant = run.vars.get("partie_club")
	if club != null and is_instance_valid(club):
		(club as Node).queue_free()


## Captures : sur le green du 1, le Don a joué, à elle.
func stage(run: MissionRun) -> void:
	var r := round_of(run)
	var stop := GolfRound.parking(r.holes[0])
	r._path = PackedVector2Array([stop + Vector2(1, 0), stop])
	r._index = 1
	r._place_cart(r._path[0], Vector2(-1, 0), 0.0)
	var ball := r.her_ball_at()
	var aim := GolfRound.flat(r.holes[0]["flag"]) - GolfRound.flat(ball)
	var at := GolfRound.flat(ball) - aim.normalized() * 0.9
	run.player().respawn_at(Transform3D(Basis(Vector3.UP, atan2(-aim.x, -aim.y)), r.on_ground(at) + Vector3.UP * 0.2))
