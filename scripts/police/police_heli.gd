class_name PoliceHeli
extends Node3D
## Hélicoptère de la police (J7) : à partir de quatre étoiles, PoliceUnits en
## envoie un. Il arrive de loin, puis tourne au-dessus d'elle (HOVER m plus
## haut que le sol ou qu'elle, en cercle de ORBIT m) en montant devant ce qui
## dépasse. Il la voit de haut et de loin (pas sous un toit, ni sous l'eau) :
## tant qu'il la voit, la zone de recherche la suit. La nuit, son projecteur la
## suit (une vraie lumière et un pinceau). Son tireur, à la porte, lâche des
## rafales. Abattu (à pied, elle peut lui tirer dessus : c'est une cible du
## combat, en l'air), il tombe en épave ; sous quatre étoiles ou recherche
## finie, il s'en va (PoliceUnits le retire loin d'elle).
##
## Ce nœud (le pilote, la cible) est un enfant de l'hélicoptère, au milieu de
## la cabine : il le suit. PoliceUnits garde l'hélicoptère (`heli`).

const DATA := preload("res://data/aircraft/halcon_policia.tres")
const BEAM_SHADER := preload("res://shaders/lighthouse_beam.gdshader")
## Hauteur au-dessus d'elle (ou du sol sous elle), rayon et vitesse du cercle.
const HOVER := 32.0
const ORBIT := 28.0
const ORBIT_SPEED := 0.2
## Elle vole (plus de 15 m au-dessus du sol) : il se tient à cette hauteur
## au-dessus d'elle (m).
const HOVER_FLYING := 10.0
## Jamais moins que ça sous lui (m) ; on regarde à LOOK_AHEAD m devant.
const MIN_GAP := 20.0
const LOOK_AHEAD := 40.0
## Retour vers son point du cercle (1/s) ; il freine à temps pour s'y
## arrêter (BRAKE × son accélération).
const FOLLOW_GAIN := 0.9
const BRAKE := 0.6
## Vue (m) ; tir : portée (m), coups par rafale, entre deux coups et entre
## deux rafales (s), précision relative (d'un hélicoptère qui bouge).
const SIGHT := 170.0
const SHOOT_RANGE := 110.0
const BURST := 5
const BURST_GAP := 0.14
const BURST_EVERY := Vector2(1.8, 3.2)
const ACCURACY := 0.5
## Projecteur : allumé à partir de cette nuit (DayNight.night), portée (m),
## largeur du pinceau au bout (m).
const LIGHT_FROM := 0.35
const LIGHT_RANGE := 160.0
const BEAM_END_WIDTH := 7.0
## Une balle de ses armes à elle : dégâts × ça (un pistolet : une vingtaine
## de balles pour l'abattre).
const HIT_DAMAGE := 1.0 / 600.0

static var _beam_mesh: ArrayMesh
static var _beam_material: ShaderMaterial

var units: PoliceUnits
## L'appareil (un autre pour HitHeli).
var data: VehicleData = DATA
var heli: Helicopter
## Il la voit (PoliceUnits._update_sight).
var sees := false
## Recherche finie ou moins de quatre étoiles : il s'en va.
var leaving := false
## Abattu (PoliceUnits l'a compté).
var downed := false
var pilot: CharacterVisual
var gunner: CharacterVisual
var light: SpotLight3D
var beam: MeshInstance3D
var noise: AudioStreamPlayer3D

var _rng := RandomNumberGenerator.new()
var _orbit := 0.0
var _burst_left := 0
var _shoot_cd := 2.0
var _climb_time := 0.0
var _ray := PhysicsRayQueryParameters3D.new()


## Le pinceau du projecteur : deux plans croisés le long de −Z, de 0 à 1 (la
## longueur est donnée par l'échelle du nœud) ; matériau du faisceau du phare,
## immobile (rien de nouveau à compiler). Préparé au chargement (PoliceUnits).
static func beam_mesh() -> ArrayMesh:
	if _beam_mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for upright: bool in [false, true]:
			var corners: Array[Vector3] = []
			for c: Vector2 in [Vector2(0, -1), Vector2(1, -1), Vector2(1, 1), Vector2(0, 1)]:
				var half := lerpf(0.4, BEAM_END_WIDTH, c.x) * 0.5 * c.y
				corners.append(Vector3(0.0, half, -c.x) if upright else Vector3(half, 0.0, -c.x))
			var uvs: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
			for i: int in [0, 1, 2, 0, 2, 3]:
				st.set_uv(uvs[i])
				st.add_vertex(corners[i])
		_beam_mesh = st.commit()
		_beam_material = ShaderMaterial.new()
		_beam_material.shader = BEAM_SHADER
		_beam_material.set_shader_parameter(&"speed", 0.0)
		_beam_material.set_shader_parameter(&"energy", 0.45)
	return _beam_mesh


## Crée l'hélicoptère en `xform` (enfant de `new_units`), rotor lancé, filant
## droit devant à `speed` m/s, et s'y installe.
func setup(new_units: PoliceUnits, xform: Transform3D, speed := 0.0) -> void:
	units = new_units
	name = "HelicoPolice"
	_install(units, xform, speed)


## La cellule, l'équipage, le projecteur et le bruit, sous `parent`.
func _install(parent: Node, xform: Transform3D, speed := 0.0) -> void:
	_rng.randomize()
	_orbit = _rng.randf() * TAU
	_ray.collision_mask = 1
	heli = Helicopter.create_heli(data)
	heli.name = "HelicoDePolice"
	heli.transform = xform
	if speed > 0.0:
		heli.linear_velocity = -xform.basis.z * speed
	parent.add_child(heli)
	heli.forget_impacts()
	_ray.exclude = [heli.get_rid()]
	position = Vector3(0.0, data.ground_clearance + data.body_size.y * 0.45, 0.0)
	heli.add_child(self)
	heli.set_driver(self)
	heli.rotor = 1.0
	add_to_group(Combat.TARGET_GROUP)
	var look := _crew_look()
	var seat := TrafficCar.seat_position(data, look.height)
	pilot = _crew(look, seat)
	var look2 := _crew_look()
	gunner = _crew(look2, Vector3(-seat.x, seat.y, seat.z))
	light = SpotLight3D.new()
	light.name = "Projecteur"
	light.light_color = Color(1.0, 0.95, 0.82)
	light.light_energy = 14.0
	light.spot_range = LIGHT_RANGE
	light.spot_angle = 7.0
	light.spot_attenuation = 0.5
	light.shadow_enabled = false
	light.position = Vector3(0.0, 0.1, -1.4)
	light.visible = false
	heli.add_child(light)
	beam = MeshInstance3D.new()
	beam.name = "Pinceau"
	beam.mesh = beam_mesh()
	beam.material_override = _beam_material
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.top_level = true
	beam.visible = false
	heli.add_child(beam)
	beam.set_instance_shader_parameter(&"lights_on", 1.0)
	# Le « tchop-tchop » s'entend de loin (une boucle préparée, pas de synthèse).
	noise = AudioStreamPlayer3D.new()
	noise.name = "Rotor"
	noise.stream = PoliceSounds.get_sound(&"rotor")
	noise.unit_size = 22.0
	noise.max_distance = 300.0
	noise.volume_db = -2.0
	noise.position = HeliModel.hub(data)
	heli.add_child(noise)
	noise.play(_rng.randf())


func _crew(look: CharacterLook, at: Vector3) -> CharacterVisual:
	var visual := CharacterVisual.new()
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.visibility_range_end = 120.0
	heli.seat_parent().add_child(visual)
	visual.setup(look)
	visual.set_pose(CharacterVisual.Pose.DRIVE, true)
	visual.position = at
	return visual


# --- Ce qui change d'un équipage à l'autre (HitHeli) -----------------------------------

func _her_position() -> Vector3:
	return units.heroine_position()


func _her_velocity() -> Vector3:
	return units.heroine_velocity()


func _ground_height(p: Vector3) -> float:
	return units.ground_height(p)


func _crew_look() -> CharacterLook:
	return units.cop_look()


## Une balle depuis la porte, partie de `at`.
func _fire(at: Vector3) -> void:
	units.fire_at(at, units.heroine_chest(), self, SHOOT_RANGE, ACCURACY, heli)


## En état de voler et de la poursuivre.
func is_active() -> bool:
	return is_instance_valid(heli) and not heli.is_wrecked() and not leaving


func _physics_process(delta: float) -> void:
	if not is_instance_valid(heli):
		return
	if heli.is_wrecked():
		sees = false
		light.visible = false
		beam.visible = false
		if noise.playing and heli.rotor < 0.2:
			noise.stop()
		noise.pitch_scale = maxf(heli.rotor, 0.3)
		return
	var her := _her_position()
	_fly(her, delta)
	_searchlight(her)
	_shoot(her, delta)


## Vers son point du cercle au-dessus d'elle, à la bonne hauteur (en suivant
## sa vitesse à elle) ; monte d'abord devant un obstacle.
func _fly(her: Vector3, delta: float) -> void:
	var pos := heli.global_position
	var top := data.top_speed_kmh / 3.6
	var want := Vector3.ZERO
	var target_alt: float
	if leaving:
		var away := Vector3(pos.x - her.x, 0.0, pos.z - her.z)
		if away.length_squared() < 1.0:
			away = -heli.global_basis.z
		want = away.normalized() * top * 0.7
		target_alt = maxf(pos.y, _ground_height(pos) + HOVER * 2.0)
	else:
		_orbit = wrapf(_orbit + ORBIT_SPEED * delta, 0.0, TAU)
		var goal := her + Vector3(sin(_orbit), 0.0, cos(_orbit)) * ORBIT
		var tangent := Vector3(cos(_orbit), 0.0, -sin(_orbit)) * ORBIT * ORBIT_SPEED
		var her_v := _her_velocity()
		var to := Vector3(goal.x - pos.x, 0.0, goal.z - pos.z)
		var dist := to.length()
		var approach := minf(sqrt(2.0 * data.max_accel * BRAKE * dist), dist * FOLLOW_GAIN)
		want = to / maxf(dist, 0.01) * approach + Vector3(her_v.x, 0.0, her_v.z) + tangent
		var ground := _ground_height(her)
		target_alt = (her.y + HOVER_FLYING) if her.y - ground > 15.0 else maxf(her.y, ground) + HOVER
	# Devant lui (là où il va), quelque chose dépasse : il monte d'abord.
	var vel := heli.linear_velocity
	var ahead := Vector3(vel.x, 0.0, vel.z)
	if ahead.length() > 2.0 and heli.is_inside_tree():
		_ray.from = pos + Vector3.DOWN * 2.0
		_ray.to = _ray.from + ahead.normalized() * LOOK_AHEAD + Vector3.DOWN * 6.0
		if not heli.get_world_3d().direct_space_state.intersect_ray(_ray).is_empty():
			_climb_time = 1.5
	_climb_time -= delta
	var move := (want / top).limit_length(1.0)
	var climb := clampf((target_alt - pos.y) * 0.15, -0.7, 1.0)
	if _climb_time > 0.0 or heli.ground_gap < MIN_GAP:
		climb = 1.0
		move *= 0.25
	heli.auto_yaw = true
	heli.input_move = move
	heli.input_climb = climb


## La nuit, le projecteur et son pinceau la suivent (s'il la voit).
func _searchlight(her: Vector3) -> void:
	var on := DayNight.night >= LIGHT_FROM and sees and not leaving
	light.visible = on
	beam.visible = on
	if not on:
		return
	var from := light.global_position
	var to := her - from
	var d := to.length()
	if d < 1.0:
		return
	var up := Vector3.FORWARD if absf(to.y / d) > 0.99 else Vector3.UP
	light.look_at(her, up)
	var b := Basis.looking_at(to / d, up)
	b.z *= minf(d, LIGHT_RANGE)
	beam.global_transform = Transform3D(b, from)


## Rafales depuis la porte quand il la voit, à portée.
func _shoot(her: Vector3, delta: float) -> void:
	_shoot_cd -= delta
	if leaving or not sees or _shoot_cd > 0.0:
		return
	var at := muzzle()
	if at.distance_to(her) > SHOOT_RANGE:
		return
	if _burst_left <= 0:
		_burst_left = BURST
	_burst_left -= 1
	_shoot_cd = BURST_GAP if _burst_left > 0 else _rng.randf_range(BURST_EVERY.x, BURST_EVERY.y)
	_fire(at)


## Le canon, à la porte du tireur (dehors).
func muzzle() -> Vector3:
	var side := signf(gunner.position.x) if gunner.position.x != 0.0 else -1.0
	return heli.global_transform * (gunner.position + Vector3(side * 0.9, 0.9, -0.3))


## D'où il regarde : sous la cabine.
func eye() -> Vector3:
	return heli.global_position + Vector3.DOWN * 0.2


# --- Cible (Combat.TARGET_GROUP) ----------------------------------------------------

func is_target_valid() -> bool:
	return is_instance_valid(heli) and not heli.is_wrecked()


func can_take_hit() -> bool:
	return is_target_valid()


func aim_point() -> Vector3:
	return global_position


## La cabine, du nez à la poutre de queue.
func hit_capsule() -> Array:
	var xf := heli.global_transform
	var y := position.y
	return [xf * Vector3(0.0, y, -1.5), xf * Vector3(0.0, y, 1.6), 1.1]


## Ses balles l'abîment (PoliceUnits compte l'épave) ; jamais « tué » ici.
func take_hit(amount: float, _from: Vector3, _direction: Vector3, _weapon: WeaponData) -> bool:
	heli.damage(amount * HIT_DAMAGE)
	return false


## Il lui tire dessus : la visée le préfère.
func is_threat() -> bool:
	return not leaving


## En l'air : Combat vise plus haut et plus loin.
func is_airborne() -> bool:
	return true
