class_name Cheats
extends Node3D
## Cabines (3/6) : les codes de triche, composés sur le cadran d'une cabine
## (`PhoneDial`), nœud « Triche » de l'île (`Cheats.current`) :
## - 555-PLUIE : la pluie (encore une fois : le temps normal) ;
## - 555-TANK : le véhicule le plus solide de l'île, devant elle ;
## - 555-FLAMANT : il pleut des flamants roses ;
## - 555-PIOU : les passants ont des armes (encore une fois : plus) ; un coup
##   de feu près d'eux et les plus proches sortent un pistolet ;
## - 555-ZEN : plus aucune étoile.
## Un code composé marque la partie (`Stats.CHEATER_FLAG`) : le carnet dit
## « Tricheuse », rien n'est bloqué. Les numéros sur le clavier d'un
## téléphone : 2 ABC, 3 DEF... (`digits`).

const PREFIX := "555"
## Code → effet.
const CODES := {
	"PLUIE": &"pluie",
	"TANK": &"tank",
	"FLAMANT": &"flamant",
	"PIOU": &"piou",
	"ZEN": &"zen",
}
const KEYPAD := ["", "", "ABC", "DEF", "GHI", "JKL", "MNO", "PQRS", "TUV", "WXYZ"]
## Pluie de flamants : combien, d'où (m au-dessus d'elle, rayon), combien de temps.
const FLAMINGO_RAIN := 24
const RAIN_HEIGHT := Vector2(18.0, 34.0)
const RAIN_RADIUS := 14.0
const RAIN_LIFE := 25.0
## Passants armés : au plus tant à la fois, à cette distance d'un coup de feu.
const ARMED_MAX := 4
const ARMED_RANGE := 35.0
const ARMED_KILL_TEXT := "Abattue par des passants armés. Le quartier a voté."
## Les autres numéros : la voix de l'opératrice.
const WRONG_NUMBER := "« Le numéro que vous avez demandé n'est pas attribué. Bip. »"
const SHORT_NUMBER := "« Composez un numéro complet, chica. »"

static var current: Cheats
## 555-PIOU en marche.
static var armed_citizens := false

var world: IslandWorld
var _crew: GangCrew
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	current = self
	_rng.randomize()
	EventBus.stimulus_emitted.connect(_on_stimulus)


func _exit_tree() -> void:
	if current == self:
		current = null
	armed_citizens = false


## Le numéro d'un mot sur le clavier d'un téléphone (« PIOU » → « 7468 »).
static func digits(word: String) -> String:
	var out := ""
	for ch in word.to_upper():
		for d in KEYPAD.size():
			if (KEYPAD[d] as String).contains(ch):
				out += str(d)
				break
	return out


## Le code d'un numéro composé (chiffres seulement), ou &"".
static func code_for(number: String) -> StringName:
	var n := number.replace("-", "").replace(" ", "")
	if not n.begins_with(PREFIX):
		return &""
	for word: String in CODES:
		if n == PREFIX + digits(word):
			return CODES[word]
	return &""


## Compose `number` : applique le code (s'il y en a un) ; renvoie ce qu'on
## entend dans le combiné.
func dial(number: String) -> String:
	var n := number.replace("-", "").replace(" ", "")
	if n.length() < 3:
		return SHORT_NUMBER
	if n == "911" or n == "17":
		return "« Police ? D'une cabine ? Patientez... » (Une musique d'ascenseur, pour toujours.)"
	var code := code_for(n)
	if code == &"":
		return WRONG_NUMBER
	GameState.flags[Stats.CHEATER_FLAG] = true
	Stats.add(Stats.CHEATS)
	return apply(code)


## Applique un code ; renvoie le message.
func apply(code: StringName) -> String:
	match code:
		&"pluie":
			if world and world.weather:
				var raining := Weather.mode == Weather.Mode.RAIN
				world.weather.force(Weather.Mode.AUTO if raining else Weather.Mode.RAIN, true)
				return "Triche : le temps redevient normal." if raining else "Triche : la pluie ! Les flaques sont offertes."
			return "Triche : pas de nuages par ici."
		&"tank":
			var data := sturdiest()
			if world and data:
				world.spawn_vehicle(data)
			return "Triche : %s, livré devant la cabine." % (data.display_name if data else "rien")
		&"flamant":
			flamingo_rain()
			return "Triche : il pleut des flamants. Don Fortuna n'y est pour rien."
		&"piou":
			armed_citizens = not armed_citizens
			return "Triche : les passants sont armés. Bonne chance." if armed_citizens else "Triche : les passants rangent leurs armes."
		&"zen":
			GameState.wanted.clear(&"triche")
			return "Triche : plus aucune étoile. Respire."
	return WRONG_NUMBER


## Le véhicule le plus solide (blindage le plus fort) parmi ceux qu'on conduit.
static func sturdiest() -> VehicleData:
	var best: VehicleData = null
	for d in VehicleCatalog.load_all():
		if d.drivable and not d.is_police() and (best == null or d.armor > best.armor):
			best = d
	return best


# --- Pluie de flamants ---------------------------------------------------------------------------

func flamingo_rain() -> void:
	var her := world.actor_position() if world else global_position
	var mesh := Collection.flamingo_mesh()
	for i in FLAMINGO_RAIN:
		var body := RigidBody3D.new()
		body.name = "FlamantTombe"
		body.mass = 2.0
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.3, 1.0, 0.45)
		shape.shape = box
		shape.position = Vector3(0, 0.5, 0)
		body.add_child(shape)
		var view := MeshInstance3D.new()
		view.mesh = mesh
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		view.visibility_range_end = 150.0
		body.add_child(view)
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * RAIN_RADIUS
		body.position = her + Vector3(cos(a) * r, _rng.randf_range(RAIN_HEIGHT.x, RAIN_HEIGHT.y), sin(a) * r)
		body.rotation = Vector3(_rng.randf() * TAU, _rng.randf() * TAU, 0.0)
		body.angular_velocity = Vector3(_rng.randf_range(-3, 3), _rng.randf_range(-3, 3), _rng.randf_range(-3, 3))
		add_child(body)
		get_tree().create_timer(RAIN_LIFE + _rng.randf() * 5.0, false).timeout.connect(body.queue_free)


func falling_count() -> int:
	var n := 0
	for c in get_children():
		if c is RigidBody3D and not c.is_queued_for_deletion():
			n += 1
	return n


# --- Passants armés ------------------------------------------------------------------------------

func _on_stimulus(kind: StringName, origin: Vector3, _radius: float, _source: Node) -> void:
	if not armed_citizens or (kind != &"coup_de_feu" and kind != &"agression"):
		return
	arm_passers_by(origin)


## Les passants les plus proches de `origin` sortent un pistolet (au plus
## ARMED_MAX debout à la fois). Renvoie combien.
func arm_passers_by(origin: Vector3) -> int:
	if world == null or world.pedestrians == null:
		return 0
	if not is_instance_valid(_crew) or _crew.is_queued_for_deletion():
		_crew = GangCrew.create(world)
		_crew.name = "PassantsArmes"
		_crew.kill_text = ARMED_KILL_TEXT
		add_child(_crew)
	var room := ARMED_MAX - _crew.alive_count()
	var candidates: Array[Pedestrian] = []
	for ped in world.pedestrians.active():
		if ped.alive and not ped.her_crew and ped.visual and ped.global_position.distance_to(origin) < ARMED_RANGE:
			candidates.append(ped)
	candidates.sort_custom(func(a: Pedestrian, b: Pedestrian) -> bool:
		return a.global_position.distance_squared_to(origin) < b.global_position.distance_squared_to(origin))
	var armed := 0
	for ped in candidates:
		if armed >= room:
			break
		var look := ped.visual.look
		var at := ped.global_position
		var heading := ped.visual.global_rotation.y
		world.pedestrians.dismiss(ped)
		var g := Gangster.new()
		_crew.add_child(g)
		g.setup(_crew, look, at, heading)
		_crew.members.append(g)
		g.attack()
		armed += 1
	if armed > 0:
		_crew.hostile = true
	return armed
