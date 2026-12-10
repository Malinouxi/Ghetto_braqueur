class_name BoatRace
extends Race
## Tour de l'île (J7) : en bateau (n'importe lequel ; le hors-bord est le plus
## rapide), départ à la sortie de la marina entre deux bouées à damier, une
## porte de deux bouées orange tous les 260 m environ, à une centaine de mètres
## des côtes (IslandLayout.BOAT_RACE), retour au départ. Les bouées suivent la
## houle ; pendant la course, on voit la porte visée et la suivante. Le GPS
## montre la porte à vol d'oiseau.

const JOB := &"tour_ile"
const RECORD_KEY := "record_tour_ile"
## Demi-largeur d'une porte (entre ses bouées, m) ; on la passe à moins de
## GATE_RADIUS m de son milieu.
const GATE_HALF := 14.0
const GATE_RADIUS := 20.0
## Limite de temps : vitesse moyenne minimale (m/s) et marge (s).
const MIN_PACE := 15.0
const SPARE_TIME := 60.0
## Portes montrées pendant la course (la visée et les suivantes).
const AHEAD := 2
## Bouées dessinées jusqu'à cette distance (m).
const BUOY_RANGE := 900.0
const BUOY_COLOR := Color(1.0, 0.42, 0.08)
const FLAG_COLOR := Color(1.0, 0.85, 0.1)

## Bouées : les deux du départ, puis deux par porte montrée.
var buoys: Array[MeshInstance3D] = []
## Position (x, z) de chaque bouée (y : la houle).
var buoy_spots := PackedVector2Array()
var _shown_step := -2
var _label: Label3D


static func record() -> float:
	return record_of(RECORD_KEY)


## Milieux des portes ; la première est le départ et l'arrivée.
static func gates() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for p in IslandLayout.BOAT_RACE:
		out.append(Vector3(p.x, 0.0, p.y))
	return out


## Sens de la course à la porte `i` (de la précédente vers la suivante, à plat).
static func gate_along(i: int) -> Vector3:
	var g := IslandLayout.BOAT_RACE
	var n := g.size()
	var d := g[(i + 1) % n] - g[(i - 1 + n) % n]
	return Vector3(d.x, 0.0, d.y).normalized()


## Les deux bouées de la porte `i` (x, z).
static func buoys_of(i: int) -> PackedVector2Array:
	var c := IslandLayout.BOAT_RACE[i]
	var along := gate_along(i)
	var right := Vector2(-along.z, along.x) * GATE_HALF
	return PackedVector2Array([c - right, c + right])


func job() -> StringName:
	return JOB


func title() -> String:
	return "Tour de l'île"


func record_key() -> String:
	return RECORD_KEY


func start_point() -> Vector3:
	return gates()[0]


func start_radius() -> float:
	return 26.0


func accepts(v: Vehicle) -> bool:
	return v is Boat


func build() -> MissionData:
	return BoatRace.build_course()


func abandon_text() -> String:
	return "Tour de l'île abandonné. Les mouettes ricanent."


static func build_course() -> MissionData:
	var g := gates()
	var points: Array[Vector3] = []
	for i in range(1, g.size()):
		points.append(g[i])
	points.append(g[0])
	var radii := PackedFloat32Array()
	radii.resize(points.size())
	radii.fill(GATE_RADIUS)
	var data := compose(&"job_tour_ile", JOB, "Tour de l'île", g[0], points, radii, MIN_PACE, SPARE_TIME, "Porte",
			"Trop lent : même les pédalos sont arrivés avant toi.", record() <= 0.0)
	for go: StepGoTo in data.steps:
		go.direct = true
	data.outro = PackedStringArray(["marisol|Puerto Ghetto vue de la mer : presque jolie. Presque."])
	return data


func _ready() -> void:
	super()
	var start_mesh := _buoy_mesh(true)
	var gate_mesh := _buoy_mesh(false)
	for spot in buoys_of(0):
		_add_buoy(start_mesh, spot)
	for i in AHEAD * 2:
		_add_buoy(gate_mesh, Vector2.ZERO).visible = false
	_label = Label3D.new()
	_label.name = "Banderole"
	_label.text = "TOUR DE L'ÎLE\nDÉPART"
	_label.font_size = 48
	_label.outline_size = 12
	_label.pixel_size = 0.025
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.modulate = Color(1.0, 0.9, 0.3)
	_label.visibility_range_end = 400.0
	_label.position = start_point() + Vector3(0.0, 7.0, 0.0)
	add_child(_label)


func _add_buoy(mesh: ArrayMesh, spot: Vector2) -> MeshInstance3D:
	var b := MeshInstance3D.new()
	b.mesh = mesh
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.visibility_range_end = BUOY_RANGE
	b.position = Vector3(spot.x, 0.0, spot.y)
	add_child(b)
	buoys.append(b)
	buoy_spots.append(spot)
	return b


func _physics_process(_delta: float) -> void:
	_show_gates()
	for i in buoys.size():
		var b := buoys[i]
		if b.visible:
			var spot := buoy_spots[i]
			b.position.y = Sea.height_at(spot.x, spot.y) if Sea.active() else 0.0


## Pendant la course : les bouées de la porte visée et des suivantes.
func _show_gates() -> void:
	var step := missions.run.step if is_racing() else -1
	if step == _shown_step:
		return
	_shown_step = step
	_label.visible = step < 0
	var n := IslandLayout.BOAT_RACE.size()
	for k in AHEAD:
		# L'étape `s` vise la porte s + 1 (la dernière revient au départ).
		var s := step + k
		var show := step >= 0 and s < n - 1
		var pair := buoys_of(s + 1) if show else PackedVector2Array()
		for j in 2:
			var idx := 2 + k * 2 + j
			buoys[idx].visible = show
			if show:
				buoy_spots[idx] = pair[j]
				buoys[idx].position = Vector3(pair[j].x, 0.0, pair[j].y)
				buoys[idx].reset_physics_interpolation()


## Bouée : flotteur orange à bande blanche, mât, fanion (à damier au départ).
static func _buoy_mesh(start: bool) -> ArrayMesh:
	var kit := MeshKit.new()
	kit.add_cylinder(0.9, 0.75, 1.5, 12, Transform3D(Basis(), Vector3(0, 0.15, 0)), BUOY_COLOR)
	kit.add_cylinder(0.78, 0.78, 0.25, 12, Transform3D(Basis(), Vector3(0, 0.75, 0)), Color(0.95, 0.95, 0.92))
	kit.add_cylinder(0.75, 0.1, 0.6, 12, Transform3D(Basis(), Vector3(0, 1.15, 0)), BUOY_COLOR)
	kit.add_cylinder(0.05, 0.05, 2.6, 6, Transform3D(Basis(), Vector3(0, 2.4, 0)), Color(0.2, 0.2, 0.2))
	var cells := 4 if start else 1
	var size := 1.2 / cells
	for row in 3 if start else 1:
		for col in cells:
			var dark := start and (row + col) % 2 == 1
			var color := Color(0.08, 0.08, 0.08) if dark else (Color(0.97, 0.97, 0.95) if start else FLAG_COLOR)
			var h := 0.8 / (3 if start else 1)
			kit.add_box(Vector3(size, h, 0.04), Transform3D(Basis(), Vector3(0.08 + size * (col + 0.5), 3.3 - h * (row + 0.5), 0)), color)
	return kit.commit(MeshKit.vertex_color_material(0.6))
