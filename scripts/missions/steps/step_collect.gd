class_name StepCollect
extends MissionStep
## Ramasser des caisses de contrebande (acte 2) posées autour du lieu `place`
## (décalages `points`, hauteur prise au sol) ou flottant sur la mer
## (`at_sea` : elles suivent la houle). Une caisse est prise en passant tout
## près : à pied, au volant ou à la barre (rayon plus grand en véhicule).
## Au fond de l'eau (`on_floor`, Cabines 5/6 : « Le trésor ») : chaque caisse
## est posée sur le fond, là où il y a entre `DIVE_MIN` et `DIVE_MAX` m d'eau
## (le premier bon endroit autour du décalage), une bouée au-dessus ; on la
## prend en plongeant (bouton Saut) tout près. Avec
## `vehicle`, il faut être dans ce véhicule de mission (perdu : raté). Fini
## quand toutes sont prises.

## Rayon pour prendre une caisse (m) : à pied, en voiture, en bateau.
const FOOT_RADIUS := 1.8
const CAR_RADIUS := 4.0
const BOAT_RADIUS := 6.0
## Écart de hauteur toléré (une caisse sur un toit de conteneur ne se prend
## pas d'en bas).
const REACH_UP := 2.2
## Les caisses ne se dessinent plus au-delà (m).
const VISIBILITY := 220.0
## Profondeur d'eau des caisses posées au fond : elle plonge à 2,4 m (m).
const DIVE_MIN := 2.7
const DIVE_MAX := 4.2
## On cherche le fond qui va jusqu'à tant de mètres du décalage.
const FLOOR_SEARCH := 60.0
## Caisse : longueur, hauteur, largeur (m).
const SIZE := Vector3(0.9, 0.55, 0.6)

@export var place := ""
## Décalages depuis le lieu (x, z ; y : ajouté au sol ou à la mer).
@export var points := PackedVector3Array()
@export var at_sea := false
@export var on_floor := false
@export var vehicle: StringName
## Nom au pluriel dans la consigne (« caisses de rhum »).
@export var noun := "caisses"
## Étoiles quand la dernière caisse est prise (quelqu'un a parlé) ; 0 : rien.
@export var wanted_stars := 0
@export var wanted_toast := ""

static var _mesh: ArrayMesh
static var _buoy: ArrayMesh


func begin(run: MissionRun) -> void:
	var key := _key(run)
	var old: Variant = run.vars.get(key)
	if old is Array and not (old as Array).is_empty():
		return
	var origin := run.resolve(place)
	var crates: Array = []
	for i in points.size():
		var p := origin + Vector3(points[i].x, 0.0, points[i].z)
		if on_floor:
			p = floor_spot(p)
		var crate := MeshInstance3D.new()
		crate.name = "Caisse_%d" % i
		crate.mesh = crate_mesh()
		crate.visibility_range_end = VISIBILITY
		crate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		run.missions.add_child(crate)
		crate.global_position = Vector3(p.x, _height(run, p) + points[i].y, p.z)
		crate.rotation.y = float(i) * 1.7
		run.add_prop(crate)
		crates.append(crate)
		if on_floor:
			var buoy := MeshInstance3D.new()
			buoy.name = "Bouee_%d" % i
			buoy.mesh = buoy_mesh()
			buoy.visibility_range_end = VISIBILITY
			buoy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			run.missions.add_child(buoy)
			buoy.global_position = Vector3(p.x, Sea.height_at(p.x, p.z), p.z)
			run.add_prop(buoy)
			crate.set_meta(&"buoy", buoy)
	run.vars[key] = crates
	run.vars[key + "_total"] = crates.size()


func _key(run: MissionRun) -> String:
	return "collect_%s" % run.step


## Le premier endroit autour de `p` où il y a juste assez d'eau pour
## plonger jusqu'au fond (en tournant, de plus en plus loin) ; sinon `p`.
static func floor_spot(p: Vector3) -> Vector3:
	var ring := 0.0
	while ring <= FLOOR_SEARCH:
		var steps := maxi(1, roundi(ring * 0.8))
		for k in steps:
			var a := TAU * k / steps
			var q := p + Vector3(cos(a), 0.0, sin(a)) * ring
			var depth := Sea.depth_at(q.x, q.z)
			if depth >= DIVE_MIN and depth <= DIVE_MAX:
				return q
		ring += 4.0
	return p


func _height(run: MissionRun, p: Vector3) -> float:
	if on_floor:
		return Sea.floor_at(p.x, p.z)
	if at_sea:
		return Sea.height_at(p.x, p.z) - SIZE.y * 0.3
	var map := run.world().map if run.world() else null
	return map.ground_at(p.x, p.z) if map else p.y


## Caisses qui restent à prendre.
func remaining(run: MissionRun) -> Array:
	var out: Array = []
	for c: Variant in run.vars.get(_key(run), []):
		if c != null and is_instance_valid(c):
			out.append(c)
	return out


func objective(run: MissionRun) -> String:
	if vehicle != &"" and not run.in_vehicle(vehicle):
		return "Remonte dans ton %s !" % run.vehicle_name(vehicle)
	var total := int(run.vars.get(_key(run) + "_total", points.size()))
	return "%s (%d/%d)" % [text, total - remaining(run).size(), total]


func target(run: MissionRun) -> Vector3:
	var at := run.actor_position()
	var best := Vector3.INF
	for c: Node3D in remaining(run):
		if best == Vector3.INF or c.global_position.distance_squared_to(at) < best.distance_squared_to(at):
			best = c.global_position
	return best + Vector3.UP * 0.4 if best != Vector3.INF else best


func flies_there(_run: MissionRun) -> bool:
	return at_sea or on_floor


func tick(run: MissionRun, _delta: float) -> Result:
	if vehicle != &"" and run.vehicle_lost(vehicle):
		return Result.FAILED
	var left := remaining(run)
	if at_sea:
		for c: Node3D in left:
			var p := c.global_position
			c.global_position.y = _height(run, p)
			c.rotation.z = sin(Sea.time * 1.3 + p.x) * 0.12
	if on_floor:
		for c: Node3D in left:
			var buoy := _buoy_of(c)
			if buoy:
				buoy.global_position.y = Sea.height_at(buoy.global_position.x, buoy.global_position.z)
				buoy.rotation.z = sin(Sea.time * 1.5 + buoy.global_position.x) * 0.15
	if vehicle != &"" and not run.in_vehicle(vehicle):
		return Result.RUNNING
	var p := run.player()
	var radius := FOOT_RADIUS
	if p and p.vehicle:
		radius = BOAT_RADIUS if p.vehicle is Boat else CAR_RADIUS
	var at := run.actor_position()
	for c: Node3D in left.duplicate():
		var d := c.global_position - at
		if Vector2(d.x, d.z).length() < radius and absf(d.y) < REACH_UP + (2.0 if at_sea else 0.0):
			var buoy := _buoy_of(c)
			if buoy:
				buoy.queue_free()
			c.queue_free()
			left.erase(c)
			if not left.is_empty():
				EventBus.toast_requested.emit("Caisse récupérée ! Encore %d." % left.size())
	return Result.DONE if left.is_empty() else Result.RUNNING


func _buoy_of(c: Node3D) -> Node3D:
	if not c.has_meta(&"buoy"):
		return null
	var b: Variant = c.get_meta(&"buoy")
	return b as Node3D if is_instance_valid(b) else null


func finish(run: MissionRun) -> void:
	for c: Node3D in remaining(run):
		var buoy := _buoy_of(c)
		if buoy:
			buoy.queue_free()
		c.queue_free()
	run.vars.erase(_key(run))
	for i in wanted_stars:
		GameState.wanted.add_star(run.actor_position())
	if wanted_stars > 0 and wanted_toast != "":
		EventBus.toast_requested.emit(wanted_toast)


## Petite bouée rouge et blanche au-dessus d'une caisse coulée (une seule,
## partagée).
static func buoy_mesh() -> ArrayMesh:
	if _buoy:
		return _buoy
	var kit := MeshKit.new()
	var red := Color(0.9, 0.15, 0.1)
	kit.add_cylinder(0.3, 0.25, 0.45, 10, Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 0)), red)
	kit.add_cylinder(0.26, 0.26, 0.12, 10, Transform3D(Basis.IDENTITY, Vector3(0, 0.33, 0)), Color(0.97, 0.97, 0.95))
	kit.add_cylinder(0.25, 0.04, 0.3, 10, Transform3D(Basis.IDENTITY, Vector3(0, 0.54, 0)), red)
	kit.add_cylinder(0.025, 0.025, 0.9, 5, Transform3D(Basis.IDENTITY, Vector3(0, 1.1, 0)), Color(0.2, 0.2, 0.2))
	kit.add_box(Vector3(0.3, 0.2, 0.02), Transform3D(Basis.IDENTITY, Vector3(0.16, 1.45, 0)), Color(1.0, 0.85, 0.1))
	_buoy = kit.commit(MeshKit.vertex_color_material(0.6))
	return _buoy


## Caisse de bois cerclée de fer, marquée au pochoir (une seule, partagée).
static func crate_mesh() -> ArrayMesh:
	if _mesh:
		return _mesh
	var kit := MeshKit.new()
	var wood := Color(0.55, 0.38, 0.2)
	var dark := Color(0.3, 0.2, 0.1)
	var iron := Color(0.22, 0.22, 0.24)
	var paint := Color(0.75, 0.12, 0.08)
	var h := SIZE.y
	kit.add_box(SIZE, Transform3D(Basis.IDENTITY, Vector3(0, h * 0.5, 0)), wood)
	# Planches du couvercle et cornières.
	for i in 3:
		kit.add_box(Vector3(SIZE.x + 0.01, 0.02, 0.06), Transform3D(Basis.IDENTITY, Vector3(0, h + 0.005, -0.2 + i * 0.2)), dark)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			kit.add_box(Vector3(0.06, h + 0.01, 0.06), Transform3D(Basis.IDENTITY, Vector3(sx * (SIZE.x * 0.5 - 0.02), h * 0.5, sz * (SIZE.z * 0.5 - 0.02))), dark)
	# Deux cerclages de fer.
	for x: float in [-0.25, 0.25]:
		kit.add_box(Vector3(0.05, h + 0.02, SIZE.z + 0.02), Transform3D(Basis.IDENTITY, Vector3(x, h * 0.5, 0)), iron)
		kit.add_box(Vector3(0.05, 0.02, SIZE.z + 0.02), Transform3D(Basis.IDENTITY, Vector3(x, h + 0.01, 0)), iron)
	# Pochoir rouge sur les deux grands côtés.
	for sz: float in [-1.0, 1.0]:
		kit.add_box(Vector3(0.36, 0.16, 0.01), Transform3D(Basis.IDENTITY, Vector3(0, h * 0.55, sz * (SIZE.z * 0.5 + 0.006))), paint)
	_mesh = kit.commit(MeshKit.vertex_color_material())
	return _mesh
