class_name Interior
extends Node3D
## Un intérieur visitable construit (jalon « Intérieurs ») : posé sous son
## bâtiment à Interiors.DEPTH, caché tant qu'elle n'y est pas. Plan, murs,
## collisions, écriteaux et occupants (personnages immobiles qui respirent).

## Distance à une porte pour pouvoir la passer (m).
const RANGE := 1.7
## Occupants dessinés jusqu'à cette distance (m).
const FOLK_RANGE := 60.0

var plan: InteriorPlan
var svc: IslandMap.Service
## Porte du bâtiment (repère monde, au sol) : là où l'on appuie sur « Entrer ».
var door := Vector3.ZERO
## Où elle ressort, tournée vers la rue.
var outside := Transform3D.IDENTITY
## Les portes (la principale d'abord, puis plan.portals) : {"name", "outside"
## (bouton dehors, monde), "out_xf" (où elle ressort), "inside" (bouton
## dedans, monde), "in_xf" (où elle arrive dedans)}.
var doors: Array[Dictionary] = []
var folk: Array[CharacterVisual] = []
var mesh: MeshInstance3D
## Les gardes armés de plan.guards (null s'il n'y en a pas).
var guards: SiteGuards

var _map: IslandMap

var _built := false


static func create(new_plan: InteriorPlan, building: IslandMap.Service, map: IslandMap) -> Interior:
	var it := Interior.new()
	it.plan = new_plan
	it.svc = building
	it._map = map
	it.name = String(new_plan.kind).capitalize().validate_node_name()
	var base := building.transform()
	var o := base * new_plan.origin_local()
	it.transform = Transform3D(base.basis, Vector3(o.x, Interiors.DEPTH, o.z))
	var d := base * new_plan.outside_door()
	d.y = maxf(map.walk_height_at(d.x, d.z), building.exit.y) if map else building.exit.y
	it.door = d
	var street := -(base.basis.z)
	it.outside = Transform3D(base.basis, d + street * 0.6 + Vector3.UP * 0.1)
	it.visible = false
	var inner := it.transform
	it.doors.append({"name": new_plan.title, "outside": d, "out_xf": it.outside,
			"inside": inner * new_plan.exit_door,
			"in_xf": Transform3D(inner.basis * Basis(Vector3.UP, PI), inner * new_plan.entry + Vector3.UP * 0.1)})
	for portal: Dictionary in new_plan.portals:
		var back: Vector3 = base * (portal["outside"] as Vector3)
		back.y = map.walk_height_at(back.x, back.z) if map else building.exit.y
		var out_dir: Vector3 = base.basis * (portal["out_facing"] as Vector3)
		var in_dir: Vector3 = inner.basis * (portal["facing"] as Vector3)
		var at: Vector3 = inner * (portal["inside"] as Vector3)
		it.doors.append({"name": portal["name"], "outside": back,
				"out_xf": Transform3D(_facing(out_dir), back + out_dir * 0.6 + Vector3.UP * 0.1),
				"inside": at,
				"in_xf": Transform3D(_facing(in_dir), at + in_dir * 1.2 + Vector3.UP * 0.1)})
	return it


## Repère tourné pour regarder vers `dir` (à plat).
static func _facing(dir: Vector3) -> Basis:
	var flat := Vector3(dir.x, 0.0, dir.z).normalized()
	return Basis.looking_at(flat, Vector3.UP)


func _ready() -> void:
	build()
	set_active(false)


## Construit le maillage, les collisions, les écriteaux et les occupants.
func build() -> void:
	if _built:
		return
	_built = true
	var kit := InteriorKit.new()
	plan.build(kit)
	mesh = MeshInstance3D.new()
	mesh.name = "Murs"
	mesh.mesh = kit.commit(plan)
	# Pas d'ombre portée : le « soleil » du dedans éclaire d'en haut, à travers
	# les plafonds (Interiors : éclairage intérieur).
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	var body := StaticBody3D.new()
	body.name = "Collisions"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	for pair: Array in kit.shapes:
		var cs := CollisionShape3D.new()
		cs.shape = pair[0]
		cs.transform = pair[1]
		body.add_child(cs)
	for s: Array in kit.signs:
		_add_sign(s)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(plan.kind) + 977
	for p: Array in plan.people:
		var v := CharacterVisual.new()
		v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		v.visibility_range_end = FOLK_RANGE
		add_child(v)
		var style: StringName = p[3]
		v.setup(SiteGuards.guard_look(rng, style) if style in SiteGuards.UNIFORMS else CharacterLook.random(style, rng))
		v.position = p[0]
		v.rotation.y = p[1]
		v.set_pose(p[2], true)
		folk.append(v)
	if not plan.guards.is_empty():
		var posts: Array = []
		var yaws: Array = []
		for g: Array in plan.guards:
			posts.append(to_world(g[0]))
			yaws.append(float(g[1]) + global_rotation.y)
		guards = SiteGuards.create_site(null, "Gardes", posts, yaws, plan.guard_kind)
		guards.map = _map
		guards.solid_floors = true
		add_child(guards)
		guards.spawn_posts()


func _add_sign(s: Array) -> void:
	var label := Label3D.new()
	label.text = s[0]
	label.font_size = 96
	label.pixel_size = float(s[2]) / (96.0 * 0.72)
	label.modulate = s[3]
	label.outline_size = 12
	label.outline_modulate = Color(0.05, 0.04, 0.06)
	label.shaded = false
	label.double_sided = false
	label.visibility_range_end = 40.0
	var n: Vector3 = s[4]
	label.basis = Basis(Vector3.UP.cross(n).normalized(), Vector3.UP, n)
	label.position = s[1]
	add_child(label)


## Montre (elle entre) ou cache (elle sort) l'intérieur.
func set_active(on: bool) -> void:
	visible = on
	process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	if on and guards:
		guards.refresh()
	if on and mesh:
		# Contournement (voir DayNight.refresh_lights) : passer par l'autre valeur.
		mesh.set_instance_shader_parameter(&"lights_on", 0.0)
		mesh.set_instance_shader_parameter(&"lights_on", 1.0)


func _process(delta: float) -> void:
	for v in folk:
		v.animate(delta, 0.0)


## La porte du bâtiment devant laquelle elle est (dehors) : son numéro, ou −1.
func door_near(p: Vector3) -> int:
	for i in doors.size():
		var d: Vector3 = doors[i]["outside"]
		if Vector2(p.x - d.x, p.z - d.z).length() < RANGE and absf(p.y - d.y) < 2.5:
			return i
	return -1


## La porte de sortie devant laquelle elle est (dedans) : son numéro, ou −1.
func exit_near(p: Vector3) -> int:
	for i in doors.size():
		var e: Vector3 = doors[i]["inside"]
		if Vector2(p.x - e.x, p.z - e.z).length() < RANGE and absf(p.y - e.y) < 1.5:
			return i
	return -1


## Où elle apparaît en entrant par la porte `i`.
func entry_transform(i := 0) -> Transform3D:
	return doors[i]["in_xf"]


## Où elle ressort par la porte `i`.
func outside_transform(i := 0) -> Transform3D:
	return doors[i]["out_xf"]


## Point du plan (repère de l'intérieur) en coordonnées du monde.
func to_world(local: Vector3) -> Vector3:
	return global_transform * local


## Position du monde dans le repère de l'intérieur.
func to_local_point(world: Vector3) -> Vector3:
	return global_transform.affine_inverse() * world


## Elle (en `p`, monde) est-elle dans cet intérieur ?
func contains(p: Vector3) -> bool:
	var l := to_local_point(p)
	return plan.bounds().grow(1.0).has_point(Vector2(l.x, l.z)) and l.y > -5.0 and l.y < 30.0


## Pièces de l'étage `level` (index de plan.floors()) : [nom, polygone (x, z
## du monde)] pour le radar et la carte.
func room_polygons(level: int) -> Array:
	var out: Array = []
	var list := plan.floors()
	if level < 0 or level >= list.size():
		return out
	var y := list[level]
	for r: Array in plan.rooms:
		if absf(float(r[2]) - y) > 0.01:
			continue
		var rect: Rect2 = r[1]
		var poly := PackedVector2Array()
		for c: Vector2 in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]:
			var w := global_transform * Vector3(c.x, y, c.y)
			poly.append(Vector2(w.x, w.z))
		out.append([r[0], poly])
	return out
