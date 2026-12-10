class_name AirRace
extends Race
## Circuit des Anneaux (J7) : en avion (ou en hélicoptère), départ au bout
## ouest de la piste de l'aérodrome, puis seize anneaux dorés dans le ciel de
## l'île (IslandLayout.AIR_RACE), à passer dans l'ordre. Un anneau est à sa
## hauteur au-dessus du plus haut du sol et des toits sous lui ; il fait face à
## la course (de l'anneau d'avant vers celui d'après). Les anneaux sont là tout
## le temps (un MultiMesh, allumés la nuit) ; pendant la course, celui qu'on
## vise brille et ceux qu'on a passés disparaissent. Le GPS montre l'anneau à
## vol d'oiseau.

const JOB := &"anneaux"
const RECORD_KEY := "record_anneaux"
## Rayon de l'anneau (au milieu du tube) et demi-épaisseur du tube (m) ; on le
## passe à moins de PASS_RADIUS m de son centre.
const RING_RADIUS := 12.0
const RING_TUBE := 0.7
const PASS_RADIUS := 13.0
## Limite de temps : vitesse moyenne minimale (m/s) et marge (s).
const MIN_PACE := 30.0
const SPARE_TIME := 60.0
## Sous un anneau, on regarde le sol et les toits dans ce rayon (m) ; un
## bâtiment public compte pour PUBLIC_HEIGHT m.
const CLEAR_RADIUS := 60.0
const PUBLIC_HEIGHT := 40.0
## Anneaux dessinés jusqu'à cette distance (m).
const RING_RANGE := 3500.0
const RING_COLOR := Color(1.0, 0.72, 0.12)
const NEXT_COLOR := Color(1.0, 0.95, 0.35)

## Repères des anneaux (dans l'ordre) : origine au centre, Z local dans le
## sens de la course.
var rings: Array[Transform3D] = []
## Anneaux passés (cachés) pendant la course.
var hidden_rings := PackedInt32Array()
var _multi: MultiMeshInstance3D
var _next: MeshInstance3D
var _label: Label3D
var _shown_step := -2


static func record() -> float:
	return record_of(RECORD_KEY)


func job() -> StringName:
	return JOB


func title() -> String:
	return "Circuit des Anneaux"


func record_key() -> String:
	return RECORD_KEY


func start_point() -> Vector3:
	return AirRace.start_of(map)


func start_radius() -> float:
	return 35.0


func accepts(v: Vehicle) -> bool:
	return v is Aircraft


func gate_word(plural: bool) -> String:
	return "anneaux" if plural else "Anneau"


func build() -> MissionData:
	return AirRace.build_course(map)


func abandon_text() -> String:
	return "Circuit abandonné. La tour de contrôle soupire."


static func start_of(m: IslandMap) -> Vector3:
	if m == null:
		return Vector3.INF
	var s := IslandLayout.AIR_RACE_START
	return Vector3(s.x, m.height_at(s.x, s.y), s.y)


## Le plus haut du sol (ou de la mer), des toits et des bâtiments publics
## dans un rayon `radius` autour de (x, z).
static func floor_under(m: IslandMap, x: float, z: float, radius: float) -> float:
	var top := 0.0
	var step := 15.0
	var n := ceili(radius / step)
	for i in range(-n, n + 1):
		for j in range(-n, n + 1):
			var dx := i * step
			var dz := j * step
			if dx * dx + dz * dz <= radius * radius:
				top = maxf(top, m.height_at(x + dx, z + dz))
	var reach := radius + 30.0
	for b in m.buildings:
		if absf(b.position.x - x) < reach and absf(b.position.z - z) < reach:
			var half := maxf(b.size.x, b.size.z) * 0.5
			if Vector2(b.position.x - x, b.position.z - z).length() < radius + half:
				top = maxf(top, b.position.y + b.size.y)
	for svc in m.services:
		if Vector2(svc.position.x - x, svc.position.z - z).length() < radius + 30.0:
			top = maxf(top, svc.position.y + PUBLIC_HEIGHT)
	return top


## Repères des anneaux de la carte `m`.
static func rings_of(m: IslandMap) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	if m == null:
		return out
	var centers: Array[Vector3] = []
	for r in IslandLayout.AIR_RACE:
		centers.append(Vector3(r.x, floor_under(m, r.x, r.z, CLEAR_RADIUS) + r.y, r.z))
	var start := start_of(m)
	for i in centers.size():
		var before := centers[i - 1] if i > 0 else start
		var after := centers[i + 1] if i < centers.size() - 1 else centers[i] * 2.0 - before
		var along := after - before
		along.y = 0.0
		var basis := Basis.looking_at(-along.normalized(), Vector3.UP)
		out.append(Transform3D(basis, centers[i]))
	return out


static func build_course(m: IslandMap) -> MissionData:
	var xforms := rings_of(m)
	if xforms.is_empty():
		return null
	var points: Array[Vector3] = []
	for x in xforms:
		points.append(x.origin)
	var radii := PackedFloat32Array()
	radii.resize(points.size())
	radii.fill(PASS_RADIUS)
	var data := compose(&"job_anneaux", JOB, "Circuit des Anneaux", start_of(m), points, radii, MIN_PACE, SPARE_TIME,
			"Anneau", "Trop lent : les mouettes t'ont doublée.", record() <= 0.0)
	for go: StepGoTo in data.steps:
		go.ring = true
		go.text = go.text.replace("Arrivée !", "Dernier anneau : l'arrivée !")
	data.outro = PackedStringArray(["marisol|Seize anneaux. Même pas un pour se marier."])
	return data


func _ready() -> void:
	super()
	rings = rings_of(map)
	var mesh := ring_mesh(RING_COLOR)
	_multi = MultiMeshInstance3D.new()
	_multi.name = "Anneaux"
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = rings.size()
	var box := AABB()
	for i in rings.size():
		mm.set_instance_transform(i, rings[i])
		var here := AABB(rings[i].origin - Vector3.ONE * RING_RADIUS * 1.2, Vector3.ONE * RING_RADIUS * 2.4)
		box = here if i == 0 else box.merge(here)
	mm.custom_aabb = box
	_multi.multimesh = mm
	_multi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_multi.visibility_range_end = RING_RANGE
	_multi.add_to_group(IslandBuilder.STREET_LIGHTS)
	add_child(_multi)
	_next = MeshInstance3D.new()
	_next.name = "AnneauVise"
	var glow := ring_mesh(NEXT_COLOR, CombatFx._glow_material())
	_next.mesh = glow
	_next.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_next.visible = false
	add_child(_next)
	_label = Label3D.new()
	_label.name = "Panneau"
	_label.text = "CIRCUIT DES ANNEAUX\nDÉPART"
	_label.font_size = 48
	_label.outline_size = 12
	_label.pixel_size = 0.025
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.modulate = RING_COLOR
	_label.visibility_range_end = 400.0
	var start := start_point()
	if start != Vector3.INF:
		_label.position = start + Vector3(0.0, 9.0, 0.0)
	add_child(_label)


func _physics_process(_delta: float) -> void:
	var step := missions.run.step if is_racing() else -1
	if step == _shown_step:
		return
	_shown_step = step
	_label.visible = step < 0
	var mm := _multi.multimesh
	for i in rings.size():
		var gone := step >= 0 and i <= step
		var was := hidden_rings.has(i)
		if gone != was:
			mm.set_instance_transform(i, rings[i].scaled_local(Vector3.ZERO) if gone else rings[i])
			if gone:
				hidden_rings.append(i)
			else:
				hidden_rings.remove_at(hidden_rings.find(i))
	_next.visible = step >= 0 and step < rings.size()
	if _next.visible:
		_next.transform = rings[step].scaled_local(Vector3.ONE * 1.04)
		_next.reset_physics_interpolation()


## Anneau de rayon RING_RADIUS dans le plan XY (il fait face à Z).
static func ring_mesh(color: Color, material: Material = null) -> ArrayMesh:
	var kit := MeshKit.new()
	var segments := 36
	var sides := 8
	for i in segments:
		var a0 := TAU * i / segments
		var a1 := TAU * (i + 1) / segments
		for j in sides:
			var b0 := TAU * j / sides
			var b1 := TAU * (j + 1) / sides
			# Les deux sens (le matériau qui s'allume la nuit n'a qu'une face).
			kit.add_quad(_torus(a0, b0), _torus(a1, b0), _torus(a1, b1), _torus(a0, b1), color)
			kit.add_quad(_torus(a0, b1), _torus(a1, b1), _torus(a1, b0), _torus(a0, b0), color)
	return kit.commit(material if material else MeshKit.vertex_color_material(0.4, true))


static func _torus(a: float, b: float) -> Vector3:
	var out := Vector3(cos(a), sin(a), 0.0)
	return out * (RING_RADIUS + RING_TUBE * cos(b)) + Vector3(0.0, 0.0, RING_TUBE * sin(b))
