class_name StreetStory
extends Incident
## Les petites histoires de Puerto Ghetto (jalon « Vie », étape 5) : une scène
## posée sur un trottoir, hors de la vue de l'héroïne, qu'elle découvre en
## passant. Pas de véhicule de secours : `Emergencies` les lance (`start_story`)
## et les retire comme les urgences.
## - `voleur` : une dame se fait arracher son sac quand elle approche ; le
##   voleur détale (un vrai passant qui fuit) ; l'arrêter (pour de bon) fait
##   tomber le sac, qu'elle peut garder.
## - `montres` : un vendeur de « Rolux » en imperméable ; rester devant lui
##   coûte 20 $ (« tu l'as regardée ») et il file ; le rattraper rend l'argent.
## - `mariage` : les mariés et leurs invités qui dansent sur le trottoir.
## - `predicateur` : frère Ezequiel sur sa caisse annonce la fin du monde.
## - `tournage` : le tournage d'une télénovela, réalisateur et caméra.
## Un coup de feu ou une agression à côté : tout le monde s'enfuit.

const KINDS: Array[StringName] = [&"voleur", &"montres", &"mariage", &"predicateur", &"tournage"]
## Les répliques s'affichent quand elle est à moins de ça (m).
const HEAR := 24.0
## Entre deux répliques (s).
const LINE_EVERY := 7.5
## Le vol a lieu quand elle approche à moins de ça (m).
const SNATCH_FROM := 26.0
## Devant le vendeur de montres : distance et temps avant qu'il se paie.
const SCAM_REACH := 3.2
const SCAM_TIME := 2.5
const SCAM_PRICE := 20
## Le fuyard est perdu au-delà (m d'elle) ou après ce temps (s).
const LOSE_RUNNER := 130.0
const RUNNER_TIME := 60.0

const LINES := {
	&"mariage": [
		"Un invité : « Vive les mariés ! Le troisième mariage de Rodrigo, et toujours la même belle-mère ! »",
		"La mariée : « Il a dit oui ! Bon, il avait un pistolet dans le dos, mais il a dit oui ! »",
		"Le marié : « Quelqu'un a vu mon témoin ? Il est parti avec les alliances et la voiture. »",
		"Une tante : « Moi, à ton âge, je m'étais déjà mariée quatre fois ! Dansez ! »",
	],
	&"predicateur": [
		"Frère Ezequiel : « La fin du monde, c'est pour 1987 ! Payez vos dettes à frère Ezequiel avant ! »",
		"Frère Ezequiel : « Le Maire est l'Antéchrist ! Ou son comptable, je ne sais plus ! »",
		"Frère Ezequiel : « Repentez-vous ! Les cassettes de Julio sont l'œuvre du Malin ! »",
		"Frère Ezequiel : « Toi, la fille au blouson ! Le Seigneur t'a vue voler cette voiture ! »",
	],
	&"tournage": [
		"Le réalisateur : « Coupez ! Plus de larmes, Esmeralda ! C'est ton jumeau maléfique qui revient ! »",
		"Le réalisateur : « Et action ! « Tu n'es pas mon père, Rodrigo ! » « Non, je suis ton oncle ! » »",
		"Le réalisateur : « Coupez ! Quelqu'un a encore volé le camion de la régie ! »",
		"Le réalisateur : « Épisode 412 de « Las Lágrimas de Amor ». On garde la première prise. »",
	],
	&"montres": [
		"Le vendeur : « Psst, ma belle ! Une Rolux en or ? Garantie jusqu'au coin de la rue. »",
		"Le vendeur : « Des Cartiez, des Omegma... Que des vraies, tombées du cargo. »",
	],
}

var kind: StringName = &"mariage"
var heroine: Node3D
var pickups: Pickups
## Les personnages : [{visual, look, pose}].
var cast: Array = []
## Le fuyard (voleur ou vendeur), une fois parti en courant.
var runner: Pedestrian
var _runner_id := 0
var _runner_time := 0.0
var _loot := 0
var _line_timer := 0.0
var _lines: Array = []
var _scam_timer := 0.0
var _swapped := 0.0
var _prop: MeshInstance3D
static var _crate_mesh: ArrayMesh
static var _camera_mesh: ArrayMesh


func label() -> String:
	return "histoire : %s" % kind


func _ready() -> void:
	name = "Histoire"
	rng.randomize()
	_lines = LINES.get(kind, []).duplicate()
	_lines.shuffle()
	_line_timer = 0.0
	var p := global_position
	# Face à la rue (vers la chaussée la plus proche) : la scène se voit de la route.
	var out := _toward_road(p)
	var along := Vector3(-out.z, 0.0, out.x)
	match kind:
		&"voleur":
			_add(&"moyen", p, out, CharacterVisual.Pose.NONE, _lady)
			_add(&"ghetto", p + along * 1.0, -along, CharacterVisual.Pose.TALK)
		&"montres":
			_add(&"affaires", p, out, CharacterVisual.Pose.IDLE_HIPS, _trench)
		&"mariage":
			p -= out * 0.9
			_add(&"affaires", p - along * 0.45, along, CharacterVisual.Pose.TALK, _bride)
			_add(&"affaires", p + along * 0.45, -along, CharacterVisual.Pose.TALK, _groom)
			for k in 4:
				var a := TAU * (k + 0.5) / 4.0
				var at := p + along * cos(a) * 2.2 + out * sin(a) * 1.5
				_add(&"moyen", at, p - at, CharacterVisual.Pose.DANCE, _party)
		&"predicateur":
			_prop = _mesh(crate_mesh(), p, out)
			var preacher := _add(&"moyen", p, out, CharacterVisual.Pose.WAVE, _preacher)
			preacher.global_position.y += 0.5
			for k in 3:
				var at := p + out * 2.4 + along * (k - 1) * 1.2
				_add(&"moyen" if k != 1 else &"ghetto", at, p - at,
						CharacterVisual.Pose.TALK if k == 1 else CharacterVisual.Pose.IDLE_LOOK)
		&"tournage":
			_add(&"affaires", p - along * 0.5, along, CharacterVisual.Pose.TALK, _diva)
			_add(&"affaires", p + along * 0.5, -along, CharacterVisual.Pose.COWER)
			var cam := p + out * 2.6
			_prop = _mesh(camera_mesh(), cam + along * 0.6, p - cam)
			_add(&"moyen", cam, p - cam, CharacterVisual.Pose.IDLE_LOOK)
			_add(&"affaires", cam - along * 1.4, p - cam, CharacterVisual.Pose.PHONE, _director)


func tick(delta: float) -> void:
	super.tick(delta)
	for w: Dictionary in cast:
		var v: Variant = w.get("visual")
		if v != null and is_instance_valid(v):
			(v as CharacterVisual).animate(delta, 0.0)
	if finished:
		return
	var d := INF
	var on_foot := true
	if heroine:
		d = heroine.global_position.distance_to(global_position)
		if heroine is Player:
			on_foot = (heroine as Player).vehicle == null
	match kind:
		&"voleur":
			_tick_thief(delta, d)
		&"montres":
			_tick_seller(delta, d, on_foot)
		&"predicateur":
			_swapped += delta
			if _swapped > 2.2 and not cast.is_empty():
				_swapped = 0.0
				var v: Variant = cast[0].get("visual")
				if v != null and is_instance_valid(v):
					var cv := v as CharacterVisual
					cv.set_pose(CharacterVisual.Pose.TALK if cv.get_target_pose() == CharacterVisual.Pose.WAVE else CharacterVisual.Pose.WAVE)
		_:
			pass
	if kind == &"mariage" or kind == &"predicateur" or kind == &"tournage":
		_say(delta, d)


## Une réplique de temps en temps quand elle est assez près.
func _say(delta: float, d: float) -> void:
	if _lines.is_empty() or d > HEAR:
		return
	_line_timer -= delta
	if _line_timer > 0.0:
		return
	_line_timer = LINE_EVERY
	var line: String = _lines.pop_front()
	_lines.push_back(line)
	EventBus.toast_requested.emit(line)


func _tick_thief(delta: float, d: float) -> void:
	if runner == null:
		if d > SNATCH_FROM:
			return
		var lady: Variant = cast[0].get("visual")
		var thief: Dictionary = cast[1]
		var danger: Vector3 = (lady as Node3D).global_position if lady != null and is_instance_valid(lady) else global_position
		_loot = rng.randi_range(6, 15) * 10
		if _make_runner(thief, danger):
			if lady != null and is_instance_valid(lady):
				(lady as CharacterVisual).set_pose(CharacterVisual.Pose.WAVE)
			EventBus.toast_requested.emit("Une dame : « Au voleur ! Mon sac ! Il a mon sac ET mon dentier ! »")
			EventBus.stimulus_emitted.emit(&"agression", danger, 12.0, null)
		else:
			finished = true
		return
	_follow_runner(delta, "Une dame : « Merci, ma chérie ! Garde le sac, j'ai repris le dentier. »")


func _tick_seller(delta: float, d: float, on_foot: bool) -> void:
	if runner != null:
		_follow_runner(delta, "Tu récupères tes 20 $. Et une Rolux qui fait tic-tic au lieu de tic-tac.")
		return
	_say(delta, d)
	if not on_foot or d > SCAM_REACH:
		_scam_timer = 0.0
		return
	_scam_timer += delta
	if _scam_timer < SCAM_TIME:
		return
	var taken := mini(SCAM_PRICE, GameState.money)
	GameState.money -= taken
	_loot = taken + 30
	if _make_runner(cast[0], heroine.global_position if heroine else global_position):
		EventBus.toast_requested.emit("Le vendeur : « Tu l'as regardée, c'est %d $. Merci, au revoir ! »" % taken)
	else:
		finished = true


## Le personnage de `w` devient un passant qui s'enfuit loin de `danger`.
func _make_runner(w: Dictionary, danger: Vector3) -> bool:
	var v: Variant = w.get("visual")
	if pedestrians == null or v == null or not is_instance_valid(v):
		return false
	var visual := v as CharacterVisual
	var ped := pedestrians.spawn_fleeing(w["look"], visual.global_position, visual.global_rotation.y, danger, false)
	if ped == null:
		return false
	visual.queue_free()
	w["visual"] = null
	runner = ped
	_runner_id = ped.get_instance_id()
	return true


## Le fuyard : abattu, il laisse tomber le magot ; trop loin, il s'est envolé.
func _follow_runner(delta: float, thanks: String) -> void:
	_runner_time += delta
	if not is_instance_id_valid(_runner_id) or not runner.visible:
		finished = true
		return
	if not runner.alive:
		if pickups:
			pickups.drop_cash(runner.global_position + Vector3(0.6, 0.0, 0.0), _loot)
		if heroine and heroine.global_position.distance_to(runner.global_position) < 60.0:
			EventBus.toast_requested.emit(thanks)
		finished = true
		return
	var far := heroine != null and heroine.global_position.distance_to(runner.global_position) > LOSE_RUNNER
	if far or _runner_time > RUNNER_TIME:
		finished = true


## Un coup de feu ou une agression à côté : tout le monde file.
func disturb(danger: Vector3) -> void:
	if finished:
		return
	if kind == &"voleur" and runner != null:
		return
	for w: Dictionary in cast:
		_flee(w.get("visual"), w["look"], danger)
		w["visual"] = null
	if runner == null:
		finished = true


func _toward_road(p: Vector3) -> Vector3:
	var best := Vector3.FORWARD
	var best_c := INF
	for k in 12:
		var a := TAU * k / 12.0
		var dir := Vector3(cos(a), 0.0, sin(a))
		var c := map.road_clearance_at(p.x + dir.x * 3.0, p.z + dir.z * 3.0).x if map else 0.0
		if c < best_c:
			best_c = c
			best = dir
	return best


func _add(style: StringName, at: Vector3, look_dir: Vector3, pose: CharacterVisual.Pose, dress := Callable()) -> CharacterVisual:
	var look := CharacterLook.random(style, rng)
	if dress.is_valid():
		dress.call(look)
	var v := new_visual(look, at)
	Incident.face(v, look_dir)
	v.set_pose(pose, true)
	v.visibility_range_end = 110.0
	cast.append({"visual": v, "look": look, "pose": pose})
	return v


func _mesh(mesh: Mesh, at: Vector3, look_dir: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = 100.0
	add_child(m)
	m.top_level = true
	m.global_position = Vector3(at.x, map.walk_height_at(at.x, at.z) if map else at.y, at.z)
	Incident.face(m, look_dir)
	return m


# --- Tenues ------------------------------------------------------------------------

func _lady(l: CharacterLook) -> void:
	l.body = &"femme"
	l.hair = &"permanente"
	l.bottom = &"jupe"
	l.colors[CharacterLook.Slot.TOP] = Color(0.85, 0.35, 0.55)


func _trench(l: CharacterLook) -> void:
	l.top = &"veste"
	l.glasses = true
	l.colors[CharacterLook.Slot.TOP] = Color(0.62, 0.52, 0.36)
	l.colors[CharacterLook.Slot.BOTTOM] = Color(0.3, 0.26, 0.2)


func _bride(l: CharacterLook) -> void:
	l.body = &"femme"
	l.hair = &"chignon"
	l.hat = &""
	l.bottom = &"jupe"
	l.colors[CharacterLook.Slot.TOP] = Color(0.96, 0.95, 0.92)
	l.colors[CharacterLook.Slot.BOTTOM] = Color(0.96, 0.95, 0.92)
	l.colors[CharacterLook.Slot.SHOES] = Color(0.95, 0.95, 0.95)


func _groom(l: CharacterLook) -> void:
	l.body = &"homme"
	l.top = &"veste"
	l.hat = &""
	l.colors[CharacterLook.Slot.TOP] = Color(0.08, 0.08, 0.1)
	l.colors[CharacterLook.Slot.BOTTOM] = Color(0.08, 0.08, 0.1)


func _party(l: CharacterLook) -> void:
	l.colors[CharacterLook.Slot.TOP] = [Color(1.0, 0.4, 0.7), Color(0.3, 0.85, 0.9), Color(1.0, 0.85, 0.3), Color(0.6, 0.4, 0.95)][rng.randi() % 4]


func _preacher(l: CharacterLook) -> void:
	l.body = &"homme"
	l.top = &"chemise"
	l.hat = &""
	l.colors[CharacterLook.Slot.TOP] = Color(0.92, 0.9, 0.85)
	l.colors[CharacterLook.Slot.BOTTOM] = Color(0.12, 0.12, 0.14)


func _diva(l: CharacterLook) -> void:
	l.body = &"femme"
	l.hair = &"long"
	l.colors[CharacterLook.Slot.TOP] = Color(0.75, 0.08, 0.15)


func _director(l: CharacterLook) -> void:
	l.hat = &"casquette"
	l.glasses = true
	l.colors[CharacterLook.Slot.HAT] = Color(0.85, 0.75, 0.2)


# --- Accessoires -------------------------------------------------------------------

## La caisse du prédicateur (« REPENTEZ-VOUS » à la craie, si l'on veut).
static func crate_mesh() -> ArrayMesh:
	if _crate_mesh == null:
		var kit := MeshKit.new()
		var wood := Color(0.55, 0.4, 0.24)
		kit.add_box(Vector3(0.8, 0.5, 0.6), Transform3D(Basis.IDENTITY, Vector3(0, 0.25, 0)), wood)
		for k in 2:
			kit.add_box(Vector3(0.82, 0.05, 0.62), Transform3D(Basis.IDENTITY, Vector3(0, 0.12 + 0.26 * k, 0)), wood.darkened(0.3))
		kit.add_box(Vector3(0.5, 0.12, 0.02), Transform3D(Basis.IDENTITY, Vector3(0, 0.3, -0.31)), Color(0.92, 0.92, 0.88))
		_crate_mesh = kit.commit(MeshKit.vertex_color_material(0.8))
	return _crate_mesh


## La caméra de cinéma sur son trépied.
static func camera_mesh() -> ArrayMesh:
	if _camera_mesh == null:
		var kit := MeshKit.new()
		var metal := Color(0.12, 0.12, 0.13)
		for k in 3:
			var a := TAU * k / 3.0
			var foot := Vector3(cos(a) * 0.35, 0.0, sin(a) * 0.35)
			var top := Vector3(0, 1.3, 0)
			var mid := (foot + top) * 0.5
			var dir := (top - foot).normalized()
			var basis := Basis(Quaternion(Vector3.UP, dir))
			kit.add_box(Vector3(0.04, (top - foot).length(), 0.04), Transform3D(basis, mid), metal)
		kit.add_box(Vector3(0.28, 0.32, 0.55), Transform3D(Basis.IDENTITY, Vector3(0, 1.48, 0)), metal)
		kit.add_cylinder(0.11, 0.13, 0.3, 10, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 1.5, -0.4)), Color(0.05, 0.05, 0.06))
		for k in 2:
			kit.add_cylinder(0.17, 0.17, 0.06, 12, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0, 1.82, -0.12 + 0.3 * k)), metal.lightened(0.15))
		_camera_mesh = kit.commit(MeshKit.vertex_color_material(0.5))
	return _camera_mesh
