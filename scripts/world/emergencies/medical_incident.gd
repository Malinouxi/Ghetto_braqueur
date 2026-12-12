class_name MedicalIncident
extends Incident
## Quelqu'un à terre : un malaise (coup de chaleur, trop de mojitos), ou un
## passant que l'héroïne a laissé sur le trottoir (`body`, le vrai passant).
## Un témoin appelle au téléphone ; l'ambulance arrive, deux ambulanciers
## sortent la civière, s'agenouillent, chargent, et repartent sirène hurlante.

enum Phase { WAITING, WALK, KNEEL, CARRY, LOAD, BACK, GONE }

const KNEEL_TIME := 3.5
## Sans ambulance, au bout de ce temps, il se relève (malaise) (s).
const GIVE_UP := 180.0

static var _stretcher_mesh: ArrayMesh

## Le passant à terre (s'il vient de la rue), ou null.
var body: Pedestrian
var _body_id := 0
## La victime dessinée ici (malaise, ou copie du passant une fois chargé).
var victim: CharacterVisual
var victim_look: CharacterLook
var witness: CharacterVisual
var stretcher: MeshInstance3D
var phase := Phase.WAITING
var _timer := 0.0


func responder_file() -> String:
	return "ambulancia_milagro"


func crew_style() -> StringName:
	return &"ambulancier"


func label() -> String:
	return "blessé" if body else "malaise"


## Une victime de la rue (passant mort ou à terre).
func set_body(ped: Pedestrian) -> void:
	body = ped
	_body_id = ped.get_instance_id()
	victim_look = ped.visual.look


func _ready() -> void:
	name = "Malaise"
	rng.randomize()
	if body == null:
		if victim_look == null:
			victim_look = CharacterLook.random(&"moyen", rng)
		victim = new_visual(victim_look, global_position, rng.randf() * TAU)
		victim.set_pose(CharacterVisual.Pose.LIE, true)
	# Un témoin, au téléphone à côté.
	var a := rng.randf() * TAU
	var spot := global_position + Vector3(cos(a), 0, sin(a)) * 1.6
	witness = new_visual(CharacterLook.random(&"moyen", rng), spot)
	Incident.face(witness, global_position - spot)
	witness.set_pose(CharacterVisual.Pose.PHONE, true)


func _body_valid() -> bool:
	return body != null and is_instance_id_valid(_body_id) and body.visible and not body.alive


func tick(delta: float) -> void:
	super(delta)
	if body and not _body_valid() and phase < Phase.LOAD:
		# Le passant a disparu (trop loin d'elle) : plus rien à faire.
		_end_without_patient()
		return
	if witness and is_instance_valid(witness):
		witness.animate(delta, 0.0)
	if victim and is_instance_valid(victim) and victim.get_parent() == self:
		victim.animate(delta, 0.0)
	match phase:
		Phase.WAITING:
			if crew.is_empty() and has_responder() and responder.arrived():
				unload_crew()
				stretcher = MeshInstance3D.new()
				stretcher.name = "Civiere"
				stretcher.mesh = stretcher_mesh()
				var carrier: CharacterVisual = crew[0]["visual"]
				carrier.add_child(stretcher)
				stretcher.position = Vector3(0, 0.75, -0.3)
				phase = Phase.WALK
			elif age > GIVE_UP and body == null:
				# Il se relève tout seul, un peu gêné.
				victim.set_pose(CharacterVisual.Pose.NONE)
				phase = Phase.GONE
				finished = true
		Phase.WALK:
			var ready := true
			for i in crew.size():
				var side := 1.0 if i == 0 else -1.0
				var spot := global_position + _away() * 1.0 + Vector3(_away().z, 0, -_away().x) * side * 0.6
				if not walk(crew[i]["visual"], spot, Incident.WALK * 1.6, delta):
					ready = false
			if ready:
				for w: Dictionary in crew:
					var v: CharacterVisual = w["visual"]
					Incident.face(v, global_position - v.global_position)
					v.set_pose(CharacterVisual.Pose.COWER)
				phase = Phase.KNEEL
				_timer = KNEEL_TIME
		Phase.KNEEL:
			_timer -= delta
			for w: Dictionary in crew:
				(w["visual"] as CharacterVisual).animate(delta, 0.0)
			if _timer <= 0.0:
				_lift_patient()
				for w: Dictionary in crew:
					(w["visual"] as CharacterVisual).set_pose(CharacterVisual.Pose.NONE)
				phase = Phase.CARRY
		Phase.CARRY:
			if not has_responder():
				phase = Phase.BACK
				return
			var xf := responder.vehicle.global_transform
			var rear := xf * Vector3(0, 0, responder.vehicle.data.body_size.z * 0.5 + 1.6)
			var ready := walk(crew[0]["visual"], rear, Incident.WALK, delta)
			if crew.size() > 1:
				var lead: CharacterVisual = crew[0]["visual"]
				walk(crew[1]["visual"], lead.global_position + lead.global_basis.z * -1.9, Incident.WALK, delta)
			if ready:
				phase = Phase.LOAD
				_timer = 1.2
		Phase.LOAD:
			_timer -= delta
			for w: Dictionary in crew:
				(w["visual"] as CharacterVisual).animate(delta, 0.0)
			if _timer <= 0.0:
				if stretcher:
					stretcher.queue_free()
					stretcher = null
				victim = null
				phase = Phase.BACK
		Phase.BACK:
			if board_crew(delta):
				send_back(true)
				if witness and is_instance_valid(witness):
					witness.set_pose(CharacterVisual.Pose.NONE)
				phase = Phase.GONE
				finished = true


## Du côté du véhicule (là où on s'agenouille).
func _away() -> Vector3:
	var from := responder.vehicle.global_position if has_responder() else global_position + Vector3(4, 0, 0)
	var d := from - global_position
	d.y = 0.0
	return d.normalized()


## La victime passe sur la civière (le vrai passant disparaît de la rue).
func _lift_patient() -> void:
	if body:
		if _body_valid() and pedestrians:
			pedestrians._despawn(body)
		body = null
	if victim and is_instance_valid(victim):
		victim.queue_free()
	victim = CharacterVisual.new()
	victim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if stretcher:
		stretcher.add_child(victim)
		victim.setup(victim_look)
		# Allongé : la tête vers +Z (vers l'ambulancier de tête).
		victim.position = Vector3(0, 0.05, -1.05)
		victim.set_pose(CharacterVisual.Pose.LIE, true)


func _end_without_patient() -> void:
	body = null
	if phase == Phase.WAITING and crew.is_empty():
		finished = true
		phase = Phase.GONE
		if witness and is_instance_valid(witness):
			witness.set_pose(CharacterVisual.Pose.NONE)
		return
	phase = Phase.BACK


func scatter(danger: Vector3) -> void:
	if witness and is_instance_valid(witness):
		_flee(witness, witness.look, danger)
		witness = null
	super(danger)


## Civière : cadre de tubes, matelas blanc, oreiller ; portée devant soi (-Z).
static func stretcher_mesh() -> ArrayMesh:
	if _stretcher_mesh == null:
		var kit := MeshKit.new()
		var tube := Color(0.75, 0.76, 0.78)
		kit.add_box(Vector3(0.55, 0.08, 1.9), Transform3D(Basis.IDENTITY, Vector3(0, 0.0, -0.95)), Color(0.95, 0.95, 0.93))
		for x: float in [-0.3, 0.3]:
			kit.add_box(Vector3(0.04, 0.04, 2.5), Transform3D(Basis.IDENTITY, Vector3(x, -0.05, -0.95)), tube)
		kit.add_box(Vector3(0.45, 0.06, 0.3), Transform3D(Basis(Vector3.RIGHT, 0.3), Vector3(0, 0.08, -0.15)), Color(0.85, 0.85, 0.82))
		_stretcher_mesh = kit.commit(MeshKit.vertex_color_material(0.6))
	return _stretcher_mesh
