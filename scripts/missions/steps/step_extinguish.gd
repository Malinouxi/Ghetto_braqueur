class_name StepExtinguish
extends MissionStep
## Petit boulot de pompier (jalon « Vie », étape 5) : une poubelle flambe en
## `point` ; arrêtée au volant du camion `vehicle` à moins de `RADIUS` m, la
## lance du toit arrose et le feu baisse en `duration` secondes. Le feu reprend
## doucement si elle s'en va. Trop tard (`time_limit`) : tout a brûlé.

const RADIUS := 16.0
const STOP_KMH := 6.0
## Le feu reprend à ce rythme quand on n'arrose pas (part par seconde).
const REKINDLE := 0.05

@export var point := Vector3.ZERO
@export var vehicle: StringName = &"camion"
@export var duration := 6.0
@export var time_limit := 0.0
@export var late_text := "Trop tard : il ne reste que des cendres et une odeur de pneu."


func begin(run: MissionRun) -> void:
	var old: Variant = run.vars.get("feu_%s" % run.step)
	if old != null and is_instance_valid(old):
		return
	var root := Node3D.new()
	root.name = "FeuDeService"
	run.missions.add_child(root)
	root.global_position = point
	var bin := MeshInstance3D.new()
	bin.mesh = FireIncident.bin_mesh()
	bin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(bin)
	var flames := Incident.flames(30)
	flames.position = Vector3(0, 0.95, 0)
	root.add_child(flames)
	flames.emitting = true
	var smoke := Incident.smoke()
	smoke.position = Vector3(0, 1.6, 0)
	root.add_child(smoke)
	smoke.emitting = true
	var jet := FireIncident.jet_particles()
	jet.name = "Lance"
	jet.top_level = true
	root.add_child(jet)
	jet.emitting = false
	run.add_prop(root)
	run.vars["feu_%s" % run.step] = root
	run.vars["feu_force"] = 1.0
	run.vars["feu_temps"] = 0.0


func target(_run: MissionRun) -> Vector3:
	return point


func target_radius(_run: MissionRun) -> float:
	return 4.0


func objective(run: MissionRun) -> String:
	if not run.in_vehicle(vehicle):
		return "Remonte dans ton %s !" % run.vehicle_name(vehicle)
	if _close(run):
		return "Arrose ! (%d %%)" % roundi((1.0 - strength(run)) * 100.0)
	return text if not text.is_empty() else "Éteins le feu ! Arrête-toi juste à côté."


func strength(run: MissionRun) -> float:
	return float(run.vars.get("feu_force", 1.0))


func _close(run: MissionRun) -> bool:
	var v := run.vehicle(vehicle)
	if v == null:
		return false
	var at := v.global_position
	return Vector2(at.x - point.x, at.z - point.z).length() < RADIUS and v.get_speed_kmh() < STOP_KMH


func tick(run: MissionRun, delta: float) -> Result:
	if run.vehicle_lost(vehicle):
		return Result.FAILED
	var elapsed := float(run.vars.get("feu_temps", 0.0)) + delta
	run.vars["feu_temps"] = elapsed
	if time_limit > 0.0 and elapsed > time_limit and strength(run) > 0.0:
		run.fail_reason = late_text
		return Result.FAILED
	var spraying := run.in_vehicle(vehicle) and _close(run)
	var force := strength(run)
	force = force - delta / maxf(duration, 0.1) if spraying else minf(force + REKINDLE * delta, 1.0)
	force = maxf(force, 0.0)
	run.vars["feu_force"] = force
	_show(run, force, spraying)
	return Result.DONE if force <= 0.0 else Result.RUNNING


## Flammes à la mesure du feu, jet d'eau du toit du camion vers la poubelle.
func _show(run: MissionRun, force: float, spraying: bool) -> void:
	var obj: Variant = run.vars.get("feu_%s" % run.step)
	if obj == null or not is_instance_valid(obj):
		return
	var root := obj as Node3D
	var flames := root.get_node_or_null("Flammes") as CPUParticles3D
	if flames:
		flames.emitting = force > 0.02
		flames.scale_amount_min = 0.4 + force
		flames.scale_amount_max = 0.8 + 1.4 * force
	var smoke := root.get_node_or_null("Fumee") as CPUParticles3D
	if smoke and spraying:
		smoke.color_ramp.set_color(0, Color(0.9, 0.9, 0.92, 0.7))
		smoke.color_ramp.set_color(1, Color(0.9, 0.9, 0.92, 0.0))
	var jet := root.get_node_or_null("Lance") as CPUParticles3D
	var v := run.vehicle(vehicle)
	if jet == null or v == null:
		return
	jet.emitting = spraying and force > 0.0
	if spraying:
		var from := v.global_transform * Vector3(0.0, v.data.body_size.y + 0.6, v.data.cabin_offset_z - 0.6)
		jet.global_position = from
		FireIncident.aim_jet(jet, point + Vector3(0, 0.9, 0) - from)


## Le feu éteint : plus de flammes ni de lance, un peu de vapeur.
func finish(run: MissionRun) -> void:
	_show(run, 0.0, false)
	EventBus.toast_requested.emit("Feu éteint. La poubelle est sauvée. Enfin, ce qu'il en reste.")
