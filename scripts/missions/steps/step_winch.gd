class_name StepWinch
extends MissionStep
## « La vedette des douanes » (Acte 4, 2/6) : la cargaison saisie attend sur
## une barge des douanes, au large. Avec l'hélicoptère `vehicle`, tenir en vol
## stationnaire au-dessus d'une caisse HOLD s : le treuil la remonte. À
## l'approche, l'alerte est donnée : `stars` étoiles et une vedette de
## garde-côtes, remplacée quand elle coule.

const HOLD := 3.0
## Au-dessus de la caisse : écart à plat (m), hauteur (m), vitesse (m/s).
const REACH := 5.5
const HEIGHT := Vector2(3.0, 17.0)
const MAX_SPEED := 4.0
## Le treuil redescend moins vite qu'il ne monte si elle s'écarte.
const SLIP := 0.6
## L'alerte est donnée à cette distance de la barge (m).
const ALERT := 170.0
## La caméra plonge à cette distance d'une caisse (m).
const LOOK_DOWN := 26.0
const REINFORCE := 25.0
const DECK := 1.3
const BARGE := Vector3(9.0, 2.4, 20.0)

@export var vehicle: StringName = &"helico"
## La barge (x, z).
@export var at := Vector2.ZERO
@export var crates := 3
@export var stars := 2
@export var alert_lines := PackedStringArray()
@export var first_lines := PackedStringArray()

static var _barge: ArrayMesh
static var _rope: ArrayMesh


func _key(run: MissionRun, what: String) -> String:
	return "treuil_%s_%s" % [what, run.step]


func barge_at() -> Vector3:
	return Vector3(at.x, 0.0, at.y)


func cargo(run: MissionRun) -> Array:
	var out := []
	for c: Variant in run.vars.get(_key(run, "caisses"), []):
		if c != null and is_instance_valid(c) and not (c as Node).is_queued_for_deletion():
			out.append(c)
	return out


func hold(run: MissionRun) -> float:
	return float(run.vars.get(_key(run, "tenu"), 0.0))


func begin(run: MissionRun) -> void:
	run.vars[_key(run, "tenu")] = 0.0
	run.vars[_key(run, "renfort")] = 0.0
	run.vars[_key(run, "alerte")] = false
	var body := StaticBody3D.new()
	body.name = "BargeDesDouanes"
	body.position = barge_at()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = BARGE
	shape.shape = box
	shape.position.y = DECK - BARGE.y * 0.5
	body.add_child(shape)
	var visual := MeshInstance3D.new()
	visual.mesh = barge_mesh()
	visual.visibility_range_end = 900.0
	body.add_child(visual)
	var title := Label3D.new()
	title.text = "ADUANA · NO TOCAR"
	title.font_size = 96
	title.pixel_size = 0.012
	title.modulate = Color(0.95, 0.95, 0.9)
	title.position = Vector3(BARGE.x * 0.5 + 0.03, DECK - 0.75, 0.0)
	title.rotation.y = PI * 0.5
	title.visibility_range_end = 120.0
	body.add_child(title)
	run.missions.add_child(body)
	run.add_prop(body)
	var list := []
	for i in crates:
		var crate := MeshInstance3D.new()
		crate.name = "Saisie_%d" % i
		crate.mesh = StepCollect.crate_mesh()
		crate.scale = Vector3.ONE * 1.9
		crate.visibility_range_end = 500.0
		body.add_child(crate)
		crate.position = Vector3(0.0, DECK, (i - (crates - 1) * 0.5) * 6.0)
		crate.set_meta(&"home", crate.global_position)
		list.append(crate)
	run.vars[_key(run, "caisses")] = list
	var rope := MeshInstance3D.new()
	rope.name = "Cable"
	rope.mesh = rope_mesh()
	rope.visible = false
	rope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	run.missions.add_child(rope)
	run.add_prop(rope)
	run.vars[_key(run, "cable")] = rope


## Barge grise des douanes : pont, bourrelets de pneus, filets rouges.
static func barge_mesh() -> ArrayMesh:
	if _barge:
		return _barge
	var kit := MeshKit.new()
	var grey := Color(0.42, 0.46, 0.5)
	var red := Color(0.75, 0.12, 0.1)
	kit.add_box(BARGE, Transform3D(Basis.IDENTITY, Vector3(0, DECK - BARGE.y * 0.5, 0)), grey)
	kit.add_box(Vector3(BARGE.x - 0.8, 0.04, BARGE.z - 0.8), Transform3D(Basis.IDENTITY, Vector3(0, DECK + 0.02, 0)), Color(0.58, 0.5, 0.38))
	for side: float in [-1.0, 1.0]:
		kit.add_box(Vector3(0.06, 0.18, BARGE.z), Transform3D(Basis.IDENTITY, Vector3(side * (BARGE.x * 0.5 + 0.01), DECK - 0.2, 0)), red)
		for k in 5:
			kit.add_cylinder(0.42, 0.42, 0.25, 10, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(side * (BARGE.x * 0.5 + 0.12), 0.35, -8.0 + k * 4.0)), Color(0.08, 0.08, 0.09))
		for end: float in [-1.0, 1.0]:
			kit.add_cylinder(0.12, 0.12, 0.7, 8, Transform3D(Basis.IDENTITY, Vector3(side * 3.9, DECK + 0.35, end * 9.3)), Color(0.9, 0.75, 0.1))
	_barge = kit.commit(MeshKit.vertex_color_material(0.8))
	return _barge


## Câble d'un mètre, origine en haut (étiré à la longueur voulue).
static func rope_mesh() -> ArrayMesh:
	if _rope == null:
		var kit := MeshKit.new()
		kit.add_box(Vector3(0.07, 1.0, 0.07), Transform3D(Basis.IDENTITY, Vector3(0, -0.5, 0)), Color(0.12, 0.12, 0.13))
		_rope = kit.commit(MeshKit.vertex_color_material(0.8))
	return _rope


## La caisse sous l'hélicoptère, bien tenue (null : aucune).
func hooked(run: MissionRun) -> Node3D:
	var v := run.vehicle(vehicle)
	if v == null or not run.in_vehicle(vehicle):
		return null
	if v.linear_velocity.length() > MAX_SPEED:
		return null
	var best: Node3D = null
	var best_d := REACH
	for c: Node3D in cargo(run):
		var home: Vector3 = c.get_meta(&"home")
		var d := StepDrop.flat(home, v.global_position)
		var up := v.global_position.y - home.y
		if d < best_d and up >= HEIGHT.x and up <= HEIGHT.y:
			best = c
			best_d = d
	return best


func target(run: MissionRun) -> Vector3:
	var v := run.vehicle(vehicle)
	if v and not run.in_vehicle(vehicle):
		return v.global_position + Vector3.UP * 3.2
	var her := run.actor_position()
	var best := Vector3.INF
	for c: Node3D in cargo(run):
		var home: Vector3 = c.get_meta(&"home")
		if best == Vector3.INF or StepDrop.flat(home, her) < StepDrop.flat(best, her):
			best = home
	return best


func target_radius(run: MissionRun) -> float:
	return 2.6 if run.in_vehicle(vehicle) else 0.0


func flies_there(run: MissionRun) -> bool:
	return run.in_vehicle(vehicle)


func objective(run: MissionRun) -> String:
	if not run.in_vehicle(vehicle):
		return "Remonte dans ton %s !" % run.vehicle_name(vehicle)
	var count := "(%d/%d)" % [crates - cargo(run).size(), crates]
	if hold(run) > 0.0:
		return "Treuil : ne bouge plus ! %d %% %s" % [roundi(hold(run) / HOLD * 100.0), count]
	var v := run.vehicle(vehicle)
	var goal := target(run)
	if goal != Vector3.INF and StepDrop.flat(goal, v.global_position) < REACH * 2.5:
		var up := v.global_position.y - goal.y
		if up > HEIGHT.y:
			return "Descends encore de %d m %s" % [ceili(up - HEIGHT.y), count]
		if up < HEIGHT.x:
			return "Remonte un peu %s" % count
		if v.linear_velocity.length() > MAX_SPEED:
			return "Ralentis au-dessus de la caisse %s" % count
	return "%s %s" % [text, count]


func tick(run: MissionRun, delta: float) -> Result:
	if run.vehicle_lost(vehicle):
		return Result.FAILED
	_update_alert(run, delta)
	var near := target(run)
	run.player().camera_rig.look_down = near != Vector3.INF and run.in_vehicle(vehicle) \
			and StepDrop.flat(near, run.vehicle(vehicle).global_position) < LOOK_DOWN
	var held := hold(run)
	var c := hooked(run)
	var was: Variant = run.vars.get(_key(run, "accroche"))
	var last: Node3D = was as Node3D if was != null and is_instance_valid(was) else null
	if c and c != last:
		# Une autre caisse : on repart de zéro, la première redescend.
		if last:
			last.global_position = last.get_meta(&"home")
		held = 0.0
		last = c
		run.vars[_key(run, "accroche")] = c
	held = held + delta if c else maxf(held - delta * SLIP, 0.0)
	run.vars[_key(run, "tenu")] = held
	_draw_rope(run, last, held)
	if last and held >= HOLD:
		last.queue_free()
		run.vars.erase(_key(run, "accroche"))
		run.vars[_key(run, "tenu")] = 0.0
		var rest := cargo(run).size()
		SoundKit.ui(&"cascade", -4.0)
		if rest == 0:
			return Result.DONE
		EventBus.toast_requested.emit("Caisse à bord ! Encore %d." % rest)
		if not run.vars.has(_key(run, "dit")):
			run.vars[_key(run, "dit")] = true
			run.missions.say(first_lines)
	return Result.RUNNING


func _draw_rope(run: MissionRun, crate: Node3D, held: float) -> void:
	var r: Variant = run.vars.get(_key(run, "cable"))
	if r == null or not is_instance_valid(r):
		return
	var rope := r as MeshInstance3D
	var v := run.vehicle(vehicle)
	rope.visible = crate != null and held > 0.0 and v != null
	if crate == null or v == null:
		return
	var home: Vector3 = crate.get_meta(&"home")
	# Le câble descend le premier quart, puis la caisse monte.
	var hook := v.global_position + Vector3.UP * 0.3
	var share := held / HOLD
	var top := home + Vector3.UP * StepCollect.SIZE.y * 1.9
	var lift := smoothstep(0.25, 1.0, share)
	crate.global_position = home.lerp(hook + Vector3.DOWN * 1.8, lift)
	if not rope.visible:
		return
	var end := hook.lerp(top, clampf(share / 0.25, 0.05, 1.0)) if share < 0.25 else crate.global_position + Vector3.UP * StepCollect.SIZE.y * 1.9
	var down := end - hook
	var length := maxf(down.length(), 0.1)
	var axis := -down / length
	var side := axis.cross(Vector3.BACK if absf(axis.z) < 0.9 else Vector3.RIGHT).normalized()
	rope.global_transform = Transform3D(Basis(side, axis * length, side.cross(axis)), hook)


func _update_alert(run: MissionRun, delta: float) -> void:
	var near := StepDrop.flat(run.actor_position(), barge_at()) < ALERT
	if not run.vars[_key(run, "alerte")]:
		if not near:
			return
		run.vars[_key(run, "alerte")] = true
		while GameState.wanted.stars < stars:
			GameState.wanted.add_star(run.actor_position())
		run.missions.say(alert_lines)
	var wait := float(run.vars[_key(run, "renfort")]) - delta
	run.vars[_key(run, "renfort")] = wait
	var world := run.world()
	if wait > 0.0 or not near or not GameState.wanted.is_wanted() or world == null or world.police == null or world.police.units == null:
		return
	for guard in world.police.units.coast_guards:
		if is_instance_valid(guard) and guard.is_active():
			run.vars[_key(run, "renfort")] = 2.0
			return
	if world.police.units.spawn_coast_guard():
		run.vars[_key(run, "renfort")] = REINFORCE
	else:
		run.vars[_key(run, "renfort")] = 1.0


func finish(run: MissionRun) -> void:
	run.player().camera_rig.look_down = false
	var rope: Variant = run.vars.get(_key(run, "cable"))
	if rope != null and is_instance_valid(rope):
		(rope as Node).queue_free()


## Captures : l'hélicoptère déjà au-dessus d'une caisse.
func stage(run: MissionRun) -> void:
	var p := run.player()
	var home: Vector3 = (cargo(run)[0] as Node3D).get_meta(&"home")
	var v := run.vehicle(vehicle)
	var xform := Transform3D(Basis(Vector3.UP, 0.6), home + Vector3.UP * 10.0)
	if v == null:
		v = run.spawn_vehicle(vehicle, VehicleCatalog.aircraft("colibri"), Color(0, 0, 0, 0), xform)
	v.global_transform = xform
	v.forget_impacts()
	(v as Helicopter).rotor = 1.0
	p.enter_vehicle(v)
	p.camera_rig.yaw = 0.6
	p.camera_rig.snap()
