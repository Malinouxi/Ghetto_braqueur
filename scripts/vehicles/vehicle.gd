class_name Vehicle
extends RigidBody3D
## Véhicule terrestre arcade « à rayons ».
##
## Chaque roue est un rayon lancé sous le châssis : il donne la compression de
## la suspension, la surface touchée et le point de contact. On y applique :
## 1. la force de suspension (ressort + amortisseur) ;
## 2. les forces du pneu (traction, freinage, adhérence latérale) bornées par
##    le cercle de friction : μ = surface × pneu × pluie × grip du véhicule ;
## 3. des assistances arcade (stabilité, contrôle en l'air, retournement auto).
##
## Un conducteur (joueur ou IA) écrit dans `input_*` à chaque image physique.

signal driver_changed(driver: Node)
## L'état de la voiture a changé (chocs, balles, réparation).
signal health_changed(health: float)
## Choc (variation brusque de vitesse au-delà de IMPACT_FROM) : `change` est la
## variation de vitesse (m/s, la part verticale divisée par deux). Le score
## de cascades s'en sert pour casser le combo.
signal impacted(change: Vector3)

const GROUP := &"vehicles"
const LAYER_VEHICLES := 1 << 2
## Voitures de la circulation « sur rails » : seuls l'héroïne, sa voiture et
## les véhicules conduits les touchent (pas les voitures garées).
const LAYER_TRAFFIC := 1 << 5
## Les roues touchent le monde et les autres véhicules.
const WHEEL_RAY_MASK := 1 | (1 << 2)
## Le châssis touche le monde, les véhicules et les objets dynamiques.
const BODY_MASK := 1 | (1 << 2) | (1 << 4)
## Glisse au-delà de laquelle on laisse des traces et de la fumée.
const SKID_THRESHOLD := 0.25
const FLIP_DELAY := 1.5
## Immobile sans conducteur pendant ce temps : le véhicule s'endort (plus aucun
## calcul tant que rien ne le touche). Indispensable pour les voitures garées.
const REST_DELAY := 1.0
## Les phares s'allument au-delà de ce niveau de nuit (0 à 1).
const HEADLIGHTS_NIGHT := 0.35
## Deux-roues : inclinaison maximale dans les virages (rad, environ 42°).
const MAX_LEAN := 0.73
## Deux-roues : variation brusque de vitesse (m/s) qui fait passer le pilote
## par-dessus le guidon (un mur à 30 km/h environ).
const THROW_IMPACT := 7.5
## Deux-roues : couché sur le flanc avec son pilote plus longtemps que ça (s) :
## il tombe.
const THROW_TILT_TIME := 0.35

@export var data: VehicleData
## Couleur de carrosserie à la place de celle des données (r < 0 : aucune).
@export var paint := Color(-1, 0, 0)

# --- Entrées du conducteur ---------------------------------------------------
## Accélérateur, 0 à 1.
var input_throttle := 0.0
## Frein, 0 à 1 (devient la marche arrière à l'arrêt).
var input_brake := 0.0
## Direction, -1 (gauche) à 1 (droite).
var input_steer := 0.0
var input_handbrake := false
## Conduite assistée (l'héroïne, `Settings.drive_assist`) : direction dosée sur
## ce que les pneus tiennent, dérapages entretenus, freinage qui laisse
## tourner, nez tenu en l'air. La police et la circulation ne l'ont pas.
var assisted := false

var driver: Node = null
## Pièces montées chez Fredo (Bitume 3/6), ou null : `data` est alors une copie
## préparée de `base_data` (le .tres d'origine, partagé) ; voir `retune`.
var tuning: VehicleTuning = null
var base_data: VehicleData = null
## Hydrauliques : temps avant le prochain saut (s), l'avant ou l'arrière.
var _hop_cooldown := 0.0
var _hop_front := false
## Hydrauliques : vitesse donnée vers le haut (m/s), bascule (rad/s), écart (s).
const HOP_SPEED := 2.6
const HOP_TILT := 1.6
const HOP_COOLDOWN := 0.45
## Mouillé : 0 = sec, 1 = trempé (sera piloté par la météo).
var wetness := 0.0
## Sur des rails : la circulation le place elle-même à chaque image, sans
## physique (voir Traffic). Il repasse en physique juste avant un choc.
var on_rails := false

# --- État lisible (HUD, son, effets, tests) ----------------------------------
## Vitesse le long de l'axe avant (m/s), négative en marche arrière.
var speed := 0.0
var rpm := 0.0
var gear := 1
var grounded_wheels := 0
## Glisse moyenne des roues au sol (0 à 1) : sert au son des pneus.
var skid_amount := 0.0
var wheels: Array[Wheel] = []

var _steer_angle := 0.0
# --- Conduite assistée ---
## Joystick → volant : plus doux autour du centre.
const STEER_CURVE := 1.2
## Volant par seconde (1 = de droit à fond) : à l'arrêt, à vive allure, et en
## revenant vers le centre.
const STEER_IN_SLOW := 9.0
const STEER_IN_FAST := 5.0
const STEER_BACK := 10.0
## Adhérence en plus pour l'héroïne.
const ASSIST_GRIP := 1.2
## Centre de gravité (m) au-dessus duquel on retient le roulis.
const TALL_FROM := 0.5
## Contre-braquage automatique : part de l'angle de glisse, au-delà de ce seuil.
const COUNTER_STEER := 0.8
const SLIDE_FROM := deg_to_rad(5.0)
## Dérapage entretenu : lancé au frein à main en tournant, au-dessus de
## DRIFT_START (m/s) ; il tient tant qu'on accélère en braquant. Le joystick
## règle son angle (contre-braquer le referme, braquer l'ouvre).
const DRIFT_START := 9.0
const DRIFT_STOP := 6.0
const DRIFT_MIN_ANGLE := deg_to_rad(14.0)
const DRIFT_MAX_ANGLE := deg_to_rad(42.0)
const DRIFT_MOTO_ANGLE := deg_to_rad(26.0)
## Une propulsion s'ouvre plus qu'une traction ; un camion, bien moins.
const DRIFT_RWD_ANGLE := deg_to_rad(6.0)
const DRIFT_LIGHT := 1300.0
const DRIFT_HEAVY := 7000.0
## Adhérence de l'arrière en dérapage, et part de la vitesse mangée par la
## glisse que les gaz rendent.
const DRIFT_REAR_GRIP := 0.65
const DRIFT_KEEP := 0.75
## Allure (m/s) en dessous de laquelle les gaz soutiennent le dérapage.
const DRIFT_CRUISE := 12.5
## La caméra regarde un peu dans le virage (rad, volant à fond).
const LOOK_INTO_TURN := deg_to_rad(8.0)
## Sens du dérapage en cours : 1 à droite, -1 à gauche, 0 aucun.
var drift_side := 0.0
## Volant lissé (-1 à 1) et braquage voulu sans le contre-braquage (rad).
var _steer_smooth := 0.0
var _steer_wanted := 0.0
## Vitesse à laquelle la trajectoire tourne (rad/s) et sa direction d'avant.
var _path_yaw := 0.0
var _last_flat := Vector3.ZERO
## Commandes tenues au décollage : ignorées en l'air jusqu'au relâchement.
var _hold_air_pitch := false
var _hold_air_yaw := false
## Volant à fond pour 0,45 rad de braquage des roues.
const DRIVER_STEER := 2.2
var _flip_timer := 0.0
var _rest_time := 0.0
var _headlights: SpotLight3D
var _lights_on := false
## Alarme (CarAlarm) : les feux s'allument par-dessus les phares.
var flashing := false
var _drag := 0.0
var _spring := 0.0
var _damper := 0.0
var _yaw_inertia := 1.0
var _pitch_inertia := 1.0
var _ray_query := PhysicsRayQueryParameters3D.new()
var _visual: Node3D
## Ombre en disque (rendu rétro) et halos des feux (CarLights), ou null.
var blob: BlobShadow
var _light_fx: CarLights
var _trail := 0.0
## Sirène et gyrophares (voitures de police).
var siren_on := false
## Dépanneuse : son attelage (null pour les autres véhicules).
var tow: TowHitch
## Remorquée par cette dépanneuse (null sinon) : roues libres, pas de frein à main.
var towed_by: Vehicle
var _siren: AudioStreamPlayer3D
var _skid_marks: SkidMarks
## Centre de roue le plus haut affiché (la roue ne traverse pas l'aile).
var _max_wheel_y := INF
## Moto sans pilote heurtée : elle se couche (et ne se relève pas toute seule).
var _knocked := false
## Vitres brisées : centre (repère du véhicule) et rayon, ou rayon < 0.
var glass_shatter := Vector4(0, 0, 0, -1)
## Deux-roues : inclinaison affichée (rad, négative = penché à droite). La
## physique reste droite (aide arcade) ; seuls le modèle et le pilote penchent.
var lean := 0.0
## Deux-roues : nœud qui penche (modèle, roues, pilote).
var _lean_pivot: Node3D
## Hauteur (m, au-dessus du contact) où s'appliquent les forces des pneus d'un
## deux-roues : au niveau du centre de gravité, elles ne le couchent pas.
var _force_lift := 0.0
var _tilt_time := 0.0

## État (J5) : 1 neuve, 0 épave. Les chocs (variation brusque de vitesse) et
## les balles l'abîment ; fumée blanche sous SMOKE_BELOW, noire et moteur
## affaibli sous WEAK_BELOW, plus de moteur du tout à 0.
var health := 1.0
## Variation de vitesse en une image (m/s) en dessous de laquelle rien ne s'abîme.
const IMPACT_FROM := 4.0
## Usure par m/s au-delà (choc frontal à 60 km/h contre un mur : environ 0,3).
const IMPACT_DAMAGE := 0.022
## Choc de l'héroïne au volant plus fort que ça (m/s) : arrêt sur image de
## HIT_STOP_MS (Bitume 2/6).
const HIT_STOP_IMPACT := 12.0
const HIT_STOP_MS := 70.0
const SMOKE_BELOW := 0.45
const WEAK_BELOW := 0.2
const BULLET_DAMAGE := 0.025
var _last_velocity := Vector3.ZERO
var _impact_cooldown := 0.0
var _smoke: CPUParticles3D

## Dégâts visibles (J9, voitures seulement : `shows_damage`) : creux dans la
## carrosserie (`dents`, MAX_DENTS : centre dans le repère du modèle et
## profondeur), pare-chocs arrachés (`cut` : avant, arrière, 0 = en place),
## épave qui brûle (`burn` : secondes avant l'explosion, < 0 : pas de feu)
## puis explose (`exploded`, carrosserie noircie).
const MAX_DENTS := 4
const DENT_MAX_DEPTH := 0.42
## Un choc plus fort que ça (m/s) arrache le pare-chocs touché.
const BUMPER_IMPACT := 9.0
const BURN_TIME := 7.0
## Choc à partir duquel ça fait des étincelles (m/s).
const SPARKS_IMPACT := 7.0
var dents: Array[Vector4] = []
var cut := Vector2.ZERO
var burn := -1.0
var exploded := false
var _fire: CPUParticles3D
## Mer (J7) : une voiture tombée à l'eau flotte (poussée FLOAT_START fois son
## poids, tout immergée : à moitié dans l'eau) puis prend l'eau en SINK_TIME s
## (FLOAT_END) et coule. L'eau freine (WATER_DRAG à plat, WATER_DRAG_UP en
## hauteur : elle ne plonge pas loin).
## Moteur sous l'eau FLOOD_TIME s : épave. L'habitacle sous l'eau : le
## conducteur sort à la nage (`bail_out`, s'il sait nager).
const FLOAT_START := 2.0
const FLOAT_END := 0.35
const SINK_TIME := 10.0
const WATER_DRAG := 1.2
const WATER_DRAG_UP := 3.0
const FLOOD_TIME := 1.5
const BAIL_TIME := 0.6
## Coulée au-delà du fond de l'île : on ne la calcule plus.
const SUNK_LIMIT := -35.0
## Part immergée (0 à 1), secondes à l'eau, moteur et habitacle sous l'eau.
var submerged := 0.0
## Véhicules qui ont sauté depuis le lancement (StepDestroy compte la
## différence).
static var explosions := 0
static var _gravity_value: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var _water_time := 0.0
var _flood_time := 0.0
var _cabin_time := 0.0


## État d'une roue.
class Wheel:
	extends RefCounted
	var mount := Vector3.ZERO
	var front := false
	var left := false
	var driven := false
	var grounded := false
	var compression := 0.0
	var contact := Vector3.ZERO
	var normal := Vector3.UP
	var surface: Surfaces.Type = Surfaces.Type.ASPHALT
	var load := 0.0
	var slip := 0.0
	var spin_speed := 0.0
	var pivot: Node3D
	var tire_mesh: Node3D
	var particles: CPUParticles3D
	var last_mark := Vector3.INF


## Crée un véhicule prêt à être ajouté à la scène.
static func create(vehicle_data: VehicleData) -> Vehicle:
	var v := Vehicle.new()
	v.data = vehicle_data
	v.name = vehicle_data.display_name.validate_node_name()
	return v


func _ready() -> void:
	add_to_group(GROUP)
	if data == null:
		data = VehicleData.new()
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	continuous_cd = true
	collision_layer = LAYER_VEHICLES
	collision_mask = BODY_MASK
	# Pas d'amortissement global du moteur physique : la traînée est calculée ici.
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp = 0.3
	var material := PhysicsMaterial.new()
	material.friction = 0.35
	material.bounce = 0.05
	physics_material_override = material
	_apply_data_physics()

	_ray_query.collision_mask = WHEEL_RAY_MASK
	_ray_query.exclude = [get_rid()]

	_build_collision()
	_visual = VehicleModel.build(data, Color(-1, 0, 0) if data.livery else paint)
	if data.two_wheels():
		_lean_pivot = Node3D.new()
		_lean_pivot.name = "Inclinaison"
		add_child(_lean_pivot)
		_force_lift = maxf(data.center_of_mass_height - rest_compression(), 0.0)
	seat_parent().add_child(_visual)
	_build_wheels()
	# Rétro (étape 4) : ombre en disque, halos des phares et traînées des
	# feux la nuit (voitures et deux-roues : pas les bateaux ni ce qui vole).
	if not data.is_boat() and not data.is_aircraft():
		var s2 := data.body_size
		blob = BlobShadow.attach(self, Vector2(s2.x + 0.5, s2.z + 0.6), _visual as GeometryInstance3D)
		_light_fx = CarLights.build(data)
		seat_parent().add_child(_light_fx)
	if data.body_style == &"tow":
		tow = TowHitch.new()
		tow.name = "Attelage"
		add_child(tow)
	add_child(VehicleAudio.new())
	set_driver(null)


## Masse, ressorts, traînée : tout ce qui se calcule une fois depuis `data`.
func _apply_data_physics() -> void:
	mass = data.mass
	center_of_mass = Vector3(0.0, data.center_of_mass_height, 0.0)
	var corner_mass := data.mass / 4.0
	_spring = VehicleMath.spring_rate(corner_mass, data.suspension_frequency)
	_damper = VehicleMath.damper_rate(_spring, corner_mass, data.suspension_damping)
	_drag = VehicleMath.drag_coefficient(data.power_kw * 1000.0, data.top_speed_kmh / 3.6)
	var s := data.body_size
	_yaw_inertia = data.mass * (s.x * s.x + s.z * s.z) / 12.0
	_pitch_inertia = data.mass * (s.y * s.y + s.z * s.z) / 12.0


## Monte les pièces `t` (Bitume 3/6) : `data` devient une copie préparée des
## données d'origine (null ou rien de monté : les données d'origine). Le
## modèle ne change pas. Appeler après l'entrée dans l'arbre.
func retune(t: VehicleTuning) -> void:
	if base_data == null:
		base_data = data
	tuning = t if t and not t.is_stock() else null
	data = tuning.apply(base_data) if tuning else base_data
	_apply_data_physics()
	if is_inside_tree():
		Nitro.fit(self)


## Les données du modèle (celles du .tres, même préparé) : pour reconnaître le
## modèle (liste d'export, garage).
func model_data() -> VehicleData:
	return base_data if base_data else data


## Hydrauliques (Bitume 3/6) : la caisse saute sur ses ressorts, un coup
## l'avant, un coup l'arrière. Vrai si elle a sauté.
func hop() -> bool:
	if tuning == null or not tuning.hydraulics or _hop_cooldown > 0.0 or grounded_wheels < 2:
		return false
	sleeping = false
	_hop_cooldown = HOP_COOLDOWN
	_hop_front = not _hop_front
	var up := global_basis.y
	apply_central_impulse(up * mass * HOP_SPEED)
	apply_torque_impulse(global_basis.x * _pitch_inertia * HOP_TILT * (1.0 if _hop_front else -1.0))
	return true


func set_driver(new_driver: Node) -> void:
	driver = new_driver
	assisted = false
	_steer_smooth = 0.0
	drift_side = 0.0
	_path_yaw = 0.0
	_last_flat = Vector3.ZERO
	input_throttle = 0.0
	input_brake = 0.0
	input_steer = 0.0
	# Sans conducteur, le frein à main est serré (sauf en remorque).
	input_handbrake = new_driver == null and towed_by == null
	if new_driver:
		sleeping = false
		# Une moto couchée : on la relève avant de monter dessus.
		if data.two_wheels() and (_knocked or global_basis.y.dot(Vector3.UP) < 0.8):
			flip_upright()
		_knocked = false
		_tilt_time = 0.0
	# Conduit, il heurte aussi la circulation sur rails.
	if not on_rails:
		collision_mask = BODY_MASK | LAYER_TRAFFIC if new_driver else BODY_MASK
	driver_changed.emit(new_driver)


## Gyrophares et sirène (seulement les voitures qui en ont : la police).
func set_siren(on: bool) -> void:
	siren_on = on
	var bar := _visual.get_node_or_null(^"Gyrophare") as GeometryInstance3D if _visual else null
	if bar == null:
		return
	bar.set_instance_shader_parameter(&"active", 1.0 if on else 0.0)
	bar.set_instance_shader_parameter(&"phase", float(get_instance_id() % 97) / 97.0)
	if on and _siren == null:
		_siren = AudioStreamPlayer3D.new()
		_siren.name = "Sirene"
		_siren.stream = PoliceSounds.get_sound(&"sirene")
		_siren.unit_size = 16.0
		_siren.max_distance = 260.0
		_siren.volume_db = -4.0
		_siren.attenuation_filter_cutoff_hz = 7000.0
		add_child(_siren)
	if _siren:
		if on and not _siren.playing:
			_siren.pitch_scale = randf_range(0.96, 1.04)
			_siren.play(randf() * 2.5)
		elif not on:
			_siren.stop()


## Gyrophares seuls, sans sirène (voiture de police garée d'une scène :
## Emergencies).
func set_beacons(on: bool) -> void:
	var bar := _visual.get_node_or_null(^"Gyrophare") as GeometryInstance3D if _visual else null
	if bar:
		bar.set_instance_shader_parameter(&"active", 1.0 if on else 0.0)
		bar.set_instance_shader_parameter(&"phase", float(get_instance_id() % 97) / 97.0)


## Nœud auquel accrocher le conducteur (il penche avec un deux-roues).
func seat_parent() -> Node3D:
	return _lean_pivot if _lean_pivot else self


## Conduit par l'héroïne ?
func is_player_driven() -> bool:
	return driver != null and driver.is_in_group(&"player")


## Passe sur rails (sans physique) ou en revient avec cette vitesse.
func set_on_rails(on: bool, velocity := Vector3.ZERO) -> void:
	on_rails = on
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = on
	if on:
		collision_layer = LAYER_TRAFFIC
		collision_mask = 0
		grounded_wheels = wheels.size()
		skid_amount = 0.0
		for w in wheels:
			w.grounded = false
			w.slip = 0.0
			w.compression = rest_compression()
			w.particles.emitting = false
	else:
		collision_layer = LAYER_VEHICLES
		collision_mask = BODY_MASK | LAYER_TRAFFIC if driver else BODY_MASK
		sleeping = false
		linear_velocity = velocity
		angular_velocity = Vector3.ZERO
		_last_velocity = velocity
	if tow:
		tow.rails_changed(on, velocity)


## Enfoncement des suspensions à l'arrêt (m) : l'origine du véhicule est
## d'autant sous le sol.
func rest_compression() -> float:
	return minf(9.8 / pow(TAU * data.suspension_frequency, 2.0), data.suspension_rest)


## Sur rails : pose imposée, vitesse et braquage pour l'animation des roues.
func rail_move(xform: Transform3D, rail_speed: float, steer_angle: float) -> void:
	global_transform = xform
	speed = rail_speed
	_steer_angle = steer_angle
	for w in wheels:
		w.spin_speed = rail_speed / data.wheel_radius
	if _lean_pivot:
		# Lacet d'un vélo qui braque de cet angle : ω = v·tan(δ)/empattement.
		var yaw_rate := rail_speed * tan(steer_angle) / data.wheelbase
		_set_lean(lerpf(lean, lean_for(rail_speed, yaw_rate), 0.15))
	if tow:
		tow.follow_rails()


func get_speed_kmh() -> float:
	return absf(speed) * 3.6


## Remet le véhicule sur ses roues, au même endroit, orienté dans le même sens.
func flip_upright() -> void:
	var forward := -global_basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.01:
		forward = Vector3.FORWARD
	var yaw := atan2(-forward.x, -forward.z)
	global_transform = Transform3D(Basis(Vector3.UP, yaw), global_position + Vector3.UP * 1.2)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	reset_physics_interpolation()
	_flip_timer = 0.0


func _physics_process(delta: float) -> void:
	# Voiture garée endormie : rien à calculer (le moteur physique la réveille
	# si on la percute).
	if burn >= 0.0:
		_tick_fire(delta)
	if sleeping and driver == null:
		return
	_hop_cooldown -= delta
	if on_rails:
		_update_engine()
		_update_wheel_visuals(delta)
		_update_headlights()
		return
	var xform := global_transform
	var up := xform.basis.y
	var forward := -xform.basis.z
	var com := xform * center_of_mass
	speed = linear_velocity.dot(forward)

	if data.two_wheels():
		_update_moto_fall(forward, up)
	_check_impact(delta)
	if data.two_wheels() and driver != null:
		_check_tilt(delta, up)
	if assisted:
		_update_drift(delta, up)
		_steer_assisted(delta)
	else:
		drift_side = 0.0
		_update_steering(delta)
	_update_suspension(delta, xform, up)
	_apply_anti_roll(up, xform)
	_apply_tire_forces(delta, xform, com)
	_apply_aero(up)
	_update_water(delta, xform)
	_apply_assists(delta, xform, up)
	if _lean_pivot:
		_update_lean(delta, forward, up)
	_update_engine()
	_update_wheel_visuals(delta)
	_update_effects()
	_update_headlights()
	_update_rest(delta)


## Phares allumés la nuit dès qu'il y a un conducteur (et quand l'alarme les
## fait clignoter). Une vraie lumière seulement pour l'héroïne (une par
## voiture coûterait trop cher sur téléphone).
func _update_headlights() -> void:
	var on := (driver != null and (DayNight.night > HEADLIGHTS_NIGHT or Weather.gloomy())) or flashing
	if on and _headlights == null and is_player_driven():
		_headlights = SpotLight3D.new()
		_headlights.name = "Phares"
		_headlights.light_color = Color(1.0, 0.92, 0.75)
		_headlights.light_energy = 5.0
		_headlights.spot_range = 45.0
		_headlights.spot_angle = 34.0
		_headlights.spot_attenuation = 0.7
		_headlights.shadow_enabled = false
		_headlights.position = Vector3(0.0, data.ground_clearance + data.body_size.y * 0.6, -data.body_size.z * 0.5 - 0.2)
		_headlights.rotation.x = deg_to_rad(-7.0)
		add_child(_headlights)
	if _headlights:
		_headlights.visible = on and is_player_driven()
	if on != _lights_on:
		_lights_on = on
		(_visual as GeometryInstance3D).set_instance_shader_parameter(&"lights_on", 1.0 if on else 0.0)
		if _light_fx:
			# Caché quand c'est éteint : pas d'appel de dessin de jour.
			_light_fx.visible = on
			_light_fx.set_instance_shader_parameter(&"lights_on", 1.0 if on else 0.0)
	# Traînées des feux arrière : par paliers (un envoi au rendu par palier).
	if _light_fx and _lights_on:
		var trail := CarLights.trail_for(speed)
		if trail != _trail:
			_trail = trail
			_light_fx.set_instance_shader_parameter(&"trail", trail)


## Les feux tout de suite (voiture endormie comprise).
func refresh_lights() -> void:
	_update_headlights()


func lights_lit() -> bool:
	return _lights_on


## Moto sans pilote : debout sur sa béquille tant qu'on n'y touche pas ; un
## choc (ou une bousculade) et elle se couche sur le flanc.
func _update_moto_fall(forward: Vector3, up: Vector3) -> void:
	if driver != null:
		return
	# Vitesse horizontale seulement : posée un peu en l'air, elle tombe sur ses roues.
	if not _knocked and Vector2(linear_velocity.x, linear_velocity.z).length_squared() > 1.0:
		_knocked = true
	if _knocked and up.dot(Vector3.UP) > 0.35:
		var side := 1.0 if get_instance_id() % 2 == 0 else -1.0
		apply_torque(forward * side * mass * 3.0)


## Une balle touche le véhicule en `at` : si c'est à hauteur des vitres, elles
## éclatent autour (vrai). Plusieurs balles agrandissent le trou.
func shatter_glass(at: Vector3) -> bool:
	if data.is_open():
		return false
	var local := to_local(at)
	var top := data.ground_clearance + data.body_size.y
	if local.y < top - 0.08 or local.y > top + data.cabin_size.y + 0.1:
		return false
	glass_shatter = merge_shatter(glass_shatter, local, 1.1)
	_visual.set_instance_shader_parameter(&"shatter", glass_shatter)
	return true


## Zone brisée (centre, rayon) agrandie pour couvrir aussi `point`.
static func merge_shatter(zone: Vector4, point: Vector3, radius: float) -> Vector4:
	if zone.w <= 0.0:
		return Vector4(point.x, point.y, point.z, radius)
	var center := Vector3(zone.x, zone.y, zone.z)
	var d := center.distance_to(point)
	if d + radius <= zone.w:
		return zone
	if d + zone.w <= radius:
		return Vector4(point.x, point.y, point.z, radius)
	var r := (d + zone.w + radius) * 0.5
	var c := center + (point - center) / d * (r - zone.w)
	return Vector4(c.x, c.y, c.z, r)


## Un choc : variation brusque de vitesse (le vertical compte moitié, pour
## les réceptions de saut). Sur un deux-roues, un gros choc éjecte le pilote.
func _check_impact(delta: float) -> void:
	var before := _last_velocity
	var change := linear_velocity - _last_velocity
	_last_velocity = linear_velocity
	_impact_cooldown -= delta
	change.y *= 0.5
	var dv := change.length()
	if dv > IMPACT_FROM and _impact_cooldown <= 0.0:
		_impact_cooldown = 0.15
		impacted.emit(change)
		damage((dv - IMPACT_FROM) * IMPACT_DAMAGE)
		dent_from(-change, dv)
		if dv > SPARKS_IMPACT and shows_damage():
			# Tôle contre mur ou carrosserie : des étincelles côté choc.
			var hit := global_position - change.normalized() * data.body_size.z * 0.4 + Vector3.UP * 0.5
			Sparks.burst(hit, change, int(clampf(dv * 1.5, 8.0, 28.0)))
		if is_player_driven() and dv > SPARKS_IMPACT:
			CameraRig.shake_near(get_tree(), global_position, clampf(dv / 30.0, 0.15, 0.6), 5.0)
		if is_player_driven() and dv > HIT_STOP_IMPACT:
			# Le choc « pèse » (Bitume) : un arrêt sur image.
			SlowMotion.hit_stop(HIT_STOP_MS)
	if dv > THROW_IMPACT and data.two_wheels() and driver != null:
		throw_rider(before, dv)


## Deux-roues couché avec son pilote (dans une pente, un saut raté) : il tombe.
func _check_tilt(delta: float, up: Vector3) -> void:
	_tilt_time = _tilt_time + delta if up.dot(Vector3.UP) < 0.35 else 0.0
	if _tilt_time > THROW_TILT_TIME:
		throw_rider(linear_velocity, THROW_IMPACT)


## Le pilote passe par-dessus le guidon avec la vitesse `velocity` (celle
## d'avant le choc) ; la moto se couche. Le pilote décide de sa chute
## (`thrown_off(vehicle, velocity, impact)`, s'il sait tomber).
func throw_rider(velocity: Vector3, impact: float) -> void:
	var rider := driver
	if rider == null:
		return
	if rider.has_method(&"thrown_off"):
		rider.call(&"thrown_off", self, velocity, impact)
	if driver == null:
		knock_over()


## Couche un deux-roues sans pilote sur le flanc (il ne se relève pas seul).
func knock_over() -> void:
	if driver == null and data.two_wheels():
		_knocked = true
		sleeping = false


## Après une téléportation (vitesse remise à zéro) : ce n'est pas un choc.
func forget_impacts() -> void:
	_last_velocity = linear_velocity


func damage(amount: float) -> void:
	if amount <= 0.0 or health <= 0.0:
		return
	health = maxf(health - amount * (1.0 - data.armor), 0.0)
	_update_smoke()
	if health <= 0.0 and shows_damage() and burn < 0.0 and not exploded and submerged <= 0.0:
		catch_fire()
	health_changed.emit(health)


## Comme neuve (moteur, fumée, vitres).
func repair() -> void:
	health = 1.0
	glass_shatter = Vector4(0, 0, 0, -1)
	if _visual:
		_visual.set_instance_shader_parameter(&"shatter", glass_shatter)
	dents.clear()
	cut = Vector2.ZERO
	burn = -1.0
	exploded = false
	if _fire:
		_fire.emitting = false
	_apply_damage_visuals()
	_update_smoke()
	health_changed.emit(health)


## Une épave : le moteur ne tourne plus.
func is_wrecked() -> bool:
	return health <= 0.0


## Puissance du moteur selon l'état.
func engine_factor() -> float:
	if health <= 0.0:
		return 0.0
	return 0.55 if health < WEAK_BELOW else 1.0


## Nouvelle couleur de carrosserie (sauf les livrées : police, dépanneuse).
func repaint(color: Color) -> bool:
	if data.livery or not (_visual is MeshInstance3D):
		return false
	paint = color
	(_visual as MeshInstance3D).mesh = VehicleModel.body_mesh(data, color)
	return true


## Fumée du capot : blanche puis noire. Créée au premier dégât sérieux (même
## matériau que la fumée des roues : rien à compiler).
func _update_smoke() -> void:
	if health >= SMOKE_BELOW:
		if _smoke:
			_smoke.emitting = false
		return
	if _smoke == null:
		_smoke = VehicleModel.build_wheel_particles()
		_smoke.name = "FumeeMoteur"
		_smoke.local_coords = false
		_smoke.amount = 14
		ParticleBuffer.blank(_smoke)
		_smoke.lifetime = 1.6
		_smoke.gravity = Vector3(0, 1.2, 0)
		_smoke.spread = 25.0
		_smoke.position = Vector3(0.0, data.ground_clearance + data.body_size.y + 0.1, -data.body_size.z * 0.36)
		add_child(_smoke)
	_smoke.emitting = true
	var dark := health < WEAK_BELOW
	_smoke.color = Color(0.12, 0.12, 0.12) if dark else Color(0.85, 0.85, 0.85)
	_smoke.amount = 22 if dark else 12
	ParticleBuffer.blank(_smoke)


## À l'eau (J7) : poussée et traînée à chaque coin du bas de caisse (l'avant,
## avec le moteur, flotte moins : elle pique du nez), puis elle coule.
func _update_water(delta: float, xform: Transform3D) -> void:
	var p := xform.origin
	if not Sea.active() or p.y > Sea.MAX_HEIGHT + 0.5 or Sea.floor_at(p.x, p.z) > Sea.MAX_HEIGHT:
		if submerged > 0.0:
			_leave_water()
		return
	if p.y < SUNK_LIMIT:
		freeze = true
		return
	var half := data.body_size * 0.5
	var tall := data.body_size.y + data.cabin_size.y * 0.6
	var buoy := lerpf(FLOAT_START, FLOAT_END, clampf(_water_time / SINK_TIME, 0.0, 1.0))
	var weight := mass * _gravity_value
	var com := xform * center_of_mass
	var wet := 0.0
	for c in 4:
		var local := Vector3(half.x * (0.8 if c & 1 else -0.8), data.ground_clearance, half.z * (0.8 if c & 2 else -0.8))
		var point := xform * local
		var depth := clampf((Sea.height_at(point.x, point.z) - point.y) / tall, 0.0, 1.0)
		if depth <= 0.0:
			continue
		wet += depth * 0.25
		var lift := weight * buoy * depth * 0.25 * (0.85 if local.z < 0.0 else 1.0)
		var flow := linear_velocity + angular_velocity.cross(point - com)
		var drag := Vector3(flow.x * WATER_DRAG, flow.y * WATER_DRAG_UP, flow.z * WATER_DRAG)
		apply_force(Vector3.UP * lift - drag * (mass * depth * 0.25), point - p)
	if wet > 0.0 and submerged <= 0.0:
		var fall := -linear_velocity.y + linear_velocity.length() * 0.3
		if fall > 3.0:
			Sea.splash(p, clampf(fall / 4.0, 1.0, 3.0))
	submerged = wet
	if wet <= 0.0:
		_leave_water()
		return
	angular_damp = 0.3 + 2.5 * wet
	if wet > 0.25:
		_water_time += delta
	# Moteur (à l'avant, à mi-hauteur) noyé : épave.
	var engine := xform * Vector3(0.0, data.ground_clearance + half.y, -half.z * 0.6)
	_flood_time = _flood_time + delta if engine.y < Sea.height_at(engine.x, engine.z) else 0.0
	if _flood_time > FLOOD_TIME and health > 0.0:
		damage(health)
	# Habitacle sous l'eau : le conducteur sort par la fenêtre.
	var cabin := xform * Vector3(0.0, data.ground_clearance + data.body_size.y + data.cabin_size.y * 0.4, 0.0)
	_cabin_time = _cabin_time + delta if cabin.y < Sea.height_at(cabin.x, cabin.z) else 0.0
	if _cabin_time > BAIL_TIME and driver != null and driver.has_method(&"bail_out"):
		driver.call(&"bail_out", self)


func _leave_water() -> void:
	submerged = 0.0
	_water_time = 0.0
	_flood_time = 0.0
	_cabin_time = 0.0
	angular_damp = 0.3


## Moto couchée (elle ne se relève pas toute seule).
func is_knocked_down() -> bool:
	return _knocked


func _update_rest(delta: float) -> void:
	var still := linear_velocity.length_squared() < 0.02 and angular_velocity.length_squared() < 0.02
	var settled := grounded_wheels == wheels.size() or (_knocked and grounded_wheels == 0)
	if driver == null and towed_by == null and still and settled:
		_rest_time += delta
		if _rest_time >= REST_DELAY:
			_rest_time = 0.0
			for w in wheels:
				w.particles.emitting = false
			sleeping = true
	else:
		_rest_time = 0.0


func _update_steering(delta: float) -> void:
	var max_angle := deg_to_rad(data.max_steer_deg) * VehicleMath.steer_factor(speed, data.high_speed_steer)
	# Deux-roues (empattement court, il braquerait trop fort) : guidon à fond
	# = le virage le plus serré que les pneus tiennent, sans glisser.
	if data.two_wheels():
		max_angle = minf(max_angle, VehicleMath.grip_steer_limit(speed, data.wheelbase, data.grip * 9.8 * 0.85))
	# Angle positif = roues tournées vers la gauche (rotation autour de +Y).
	var target := -clampf(input_steer, -1.0, 1.0) * max_angle
	_steer_angle = move_toward(_steer_angle, target, data.steer_rate * delta)


## Angle de glisse (rad) : de l'avant du véhicule à sa trajectoire, à plat.
## Positif : il file à gauche de son nez (il dérape vers la droite). Zéro
## presque à l'arrêt et en marche arrière.
func slip_angle() -> float:
	var up := global_basis.y
	var forward := -global_basis.z
	var flat := linear_velocity - up * linear_velocity.dot(up)
	if flat.length_squared() < 9.0 or flat.dot(forward) <= 0.0:
		return 0.0
	return forward.signed_angle_to(flat, up)


## Vraie glisse : sans l'angle qu'un virage serré à petite allure donne de
## toute façon (le milieu de la voiture ne suit pas son nez).
func _slide() -> float:
	return slip_angle() - atan(0.5 * tan(_steer_wanted))


## Où la caméra regarde, en plus du nez (rad, positif : à gauche) : vers la
## trajectoire en glisse, un peu dans le virage sinon. Zéro sans l'aide.
func look_lead() -> float:
	if not assisted:
		return 0.0
	var fast := clampf(absf(speed) / 20.0, 0.0, 1.0)
	return clampf(slip_angle() * 0.6, -0.5, 0.5) - _steer_smooth * LOOK_INTO_TURN * fast * (1.0 if speed > 0.0 else 0.0)


## Accélération latérale (m/s²) que les pneus tiennent sur ce sol.
func _lateral_grip() -> float:
	var mu := 0.0
	var count := 0
	for w in wheels:
		if w.grounded:
			mu += Surfaces.grip(w.surface, data.tire, maxf(wetness, Weather.wet))
			count += 1
	return (mu / count if count > 0 else 1.0) * data.grip * ASSIST_GRIP * 9.8


## Direction assistée : joystick à fond = le virage le plus serré que les
## pneus tiennent à cette vitesse, à mi-course la moitié. En glisse, les roues
## avant se tournent d'elles-mêmes vers la trajectoire.
func _steer_assisted(delta: float) -> void:
	var asked := clampf(input_steer, -1.0, 1.0)
	asked = signf(asked) * pow(absf(asked), STEER_CURVE)
	var rate := lerpf(STEER_IN_SLOW, STEER_IN_FAST, clampf(absf(speed) / 35.0, 0.0, 1.0))
	if asked * _steer_smooth < 0.0 or absf(asked) < absf(_steer_smooth):
		rate = STEER_BACK
	_steer_smooth = move_toward(_steer_smooth, asked, rate * delta)
	var full := deg_to_rad(data.max_steer_deg)
	var share := 0.85 if data.two_wheels() else 1.0
	var limit := minf(full, VehicleMath.grip_steer_limit(speed, data.wheelbase, _lateral_grip() * share))
	_steer_wanted = -_steer_smooth * limit
	var target := _steer_wanted
	var slip := _slide()
	if absf(slip) > SLIDE_FROM:
		target += (slip - signf(slip) * SLIDE_FROM) * COUNTER_STEER
	_steer_angle = move_toward(_steer_angle, clampf(target, -full, full), data.steer_rate * delta)


## Lance, tient ou finit le dérapage entretenu.
func _update_drift(delta: float, up: Vector3) -> void:
	var flat := linear_velocity - up * linear_velocity.dot(up)
	var turned := 0.0
	if flat.length_squared() > 9.0 and _last_flat.length_squared() > 9.0:
		turned = _last_flat.signed_angle_to(flat, up) / delta
	_last_flat = flat
	_path_yaw = lerpf(_path_yaw, clampf(turned, -3.0, 3.0), 0.25)
	if flat.length() < DRIFT_STOP or speed < 0.0 or grounded_wheels < 2:
		drift_side = 0.0
	elif drift_side == 0.0:
		if input_handbrake and speed > DRIFT_START and absf(input_steer) > 0.25:
			drift_side = signf(input_steer)
	elif not input_handbrake:
		# Gaz lâchés, freins, volant droit ou franchement de l'autre côté :
		# elle se redresse.
		if input_throttle < 0.2 or input_brake > 0.1 or absf(input_steer) < 0.12 \
				or input_steer * drift_side < -0.85:
			drift_side = 0.0


## Angle de dérapage le plus ouvert de ce véhicule (rad).
func widest_drift() -> float:
	if data.two_wheels():
		return DRIFT_MOTO_ANGLE
	var widest := DRIFT_MAX_ANGLE
	if data.drivetrain == VehicleData.Drivetrain.RWD:
		widest += DRIFT_RWD_ANGLE
	elif data.drivetrain == VehicleData.Drivetrain.FWD:
		widest -= DRIFT_RWD_ANGLE
	return widest * lerpf(1.0, 0.45, clampf(inverse_lerp(DRIFT_LIGHT, DRIFT_HEAVY, data.mass), 0.0, 1.0))


## Angle de glisse visé par le dérapage, selon le joystick.
func drift_angle() -> float:
	return drift_side * lerpf(DRIFT_MIN_ANGLE, widest_drift(), clampf((input_steer * drift_side + 0.4) / 1.4, 0.0, 1.0))


## Lacet au sol en conduite assistée : l'angle du dérapage, ou le virage
## demandé en ramenant le nez dans la trajectoire.
func _assist_yaw(up: Vector3) -> void:
	var slip := slip_angle()
	var desired := 0.0
	var gain := 0.0
	if drift_side != 0.0:
		desired = _path_yaw - clampf((drift_angle() - slip) * 4.0, -1.8, 1.8)
		gain = 12.0
		if input_throttle > 0.2 and not input_handbrake:
			# Les gaz rendent une part de la vitesse que la glisse mange.
			var lost := _lateral_grip() * 0.8 * sin(absf(slip)) * DRIFT_KEEP
			var flat := linear_velocity - up * linear_velocity.dot(up)
			var fade := clampf((data.top_speed_kmh / 3.6 * 0.7 - speed) / 5.0, 0.0, 1.0)
			# En ville : de quoi tenir DRIFT_CRUISE.
			lost += clampf((DRIFT_CRUISE - flat.length()) * 3.0, 0.0, 5.0)
			apply_central_force(flat.normalized() * mass * lost * input_throttle * fade * engine_factor())
	else:
		desired = VehicleMath.desired_yaw_rate(speed, _steer_wanted, data.wheelbase)
		slip = _slide()
		if absf(slip) > SLIDE_FROM:
			desired += clampf((slip - signf(slip) * SLIDE_FROM) * 4.0, -2.0, 2.0)
			gain = 8.0
		else:
			gain = maxf(data.stability, 0.5) * 6.0
	var yaw_rate := angular_velocity.dot(up)
	apply_torque(-up * (yaw_rate - desired) * gain * _yaw_inertia)


## En l'air, conduite assistée : ce qu'on tenait au décollage (les gaz !) ne
## fait rien jusqu'au relâchement, et le nez suit la trajectoire. Relâcher
## puis rappuyer : on pilote l'assiette comme avant.
func _assist_air(xform: Transform3D, up: Vector3) -> void:
	var pitch := input_throttle - input_brake
	_hold_air_pitch = _hold_air_pitch and absf(pitch) > 0.1
	_hold_air_yaw = _hold_air_yaw and absf(input_steer) > 0.1
	var torque := -angular_velocity * _yaw_inertia * 0.8
	if not _hold_air_yaw:
		torque += up * (-input_steer) * _yaw_inertia * data.air_control * 2.0
	if not _hold_air_pitch and absf(pitch) > 0.1:
		torque += xform.basis.x * (-pitch) * _pitch_inertia * data.air_control * 2.0
	elif up.y > 0.4 and absf(angular_velocity.dot(xform.basis.z)) < 2.5:
		# Pas pendant un tonneau : il est voulu.
		var forward := -xform.basis.z
		var flat := Vector2(linear_velocity.x, linear_velocity.z).length()
		var goal := clampf(atan2(linear_velocity.y, maxf(flat, 5.0)) * 0.5, -0.35, 0.25)
		var nose := asin(clampf(forward.y, -1.0, 1.0))
		var right := xform.basis.x
		torque += right * ((goal - nose) * 14.0 - angular_velocity.dot(right) * 5.0) * _pitch_inertia
		var s := data.body_size
		var roll_inertia := data.mass * (s.x * s.x + s.y * s.y) / 12.0
		torque += forward * (right.y * 8.0 - angular_velocity.dot(forward) * 3.0) * roll_inertia
	apply_torque(torque)


func _update_suspension(delta: float, xform: Transform3D, up: Vector3) -> void:
	var space := get_world_3d().direct_space_state
	var ray_length := data.suspension_rest + data.wheel_radius
	var max_force := data.mass * 9.8 * 3.0
	grounded_wheels = 0
	for w in wheels:
		var origin := xform * w.mount
		_ray_query.from = origin
		_ray_query.to = origin - up * ray_length
		var hit := space.intersect_ray(_ray_query)
		var previous := w.compression
		if hit.is_empty():
			w.grounded = false
			w.compression = 0.0
			w.load = 0.0
			continue
		w.grounded = true
		grounded_wheels += 1
		w.contact = hit["position"]
		w.normal = hit["normal"]
		w.surface = Surfaces.from_hit(hit["collider"], hit["position"])
		w.compression = clampf(ray_length - origin.distance_to(w.contact), 0.0, data.suspension_rest)
		var compression_speed := (w.compression - previous) / delta
		w.load = VehicleMath.suspension_force(w.compression, compression_speed, _spring, _damper, max_force)
		apply_force(up * w.load, w.contact - xform.origin)


func _apply_anti_roll(up: Vector3, xform: Transform3D) -> void:
	# Roues 0-1 : avant gauche/droite, 2-3 : arrière gauche/droite.
	for axle in [[0, 1], [2, 3]]:
		var l: Wheel = wheels[axle[0]]
		var r: Wheel = wheels[axle[1]]
		var force := (l.compression - r.compression) * data.anti_roll
		if l.grounded:
			apply_force(up * force, l.contact - xform.origin)
		if r.grounded:
			apply_force(-up * force, r.contact - xform.origin)


func _apply_tire_forces(delta: float, xform: Transform3D, com: Vector3) -> void:
	# Répartition conducteur → moteur / frein / marche arrière.
	var drive := 0.0
	var braking := 0.0
	if speed > -1.0:
		drive = input_throttle
		if input_brake > 0.0:
			if speed > 1.0:
				braking = input_brake
			else:
				drive = -input_brake
	else:
		drive = -input_brake
		braking = input_throttle
	if drive < 0.0 and -speed > data.reverse_speed_kmh / 3.6:
		drive = 0.0
	var reverse_factor := 0.6 if drive < 0.0 else 1.0
	var engine := VehicleMath.engine_force(data.power_kw * 1000.0, data.max_drive_force, speed) * drive * reverse_factor * engine_factor()
	var driven_count := 4 if data.drivetrain == VehicleData.Drivetrain.AWD else 2
	# Sans aucune commande et presque arrêté : on retient le véhicule (pas de
	# glissade), sauf en remorque (roues libres).
	var hold := input_throttle == 0.0 and input_brake == 0.0 and absf(speed) < 2.0 and towed_by == null

	# Assistée : un camion haut sur pattes penche comme une voiture au lieu de
	# se coucher (forces des pneus remontées vers son centre de gravité).
	var lift := maxf(_force_lift, data.center_of_mass_height - TALL_FROM) if assisted else _force_lift

	var mass_share := mass / 4.0
	var slip_total := 0.0
	var grounded := 0
	for w in wheels:
		w.slip = 0.0
		if not w.grounded:
			continue
		grounded += 1
		var basis := xform.basis
		if w.front:
			basis = basis * Basis(Vector3.UP, _steer_angle)
		var n := w.normal
		var fwd := -basis.z
		fwd = (fwd - n * fwd.dot(n)).normalized()
		var right := n.cross(fwd).normalized() * -1.0
		var velocity := linear_velocity + angular_velocity.cross(w.contact - com)
		var v_long := velocity.dot(fwd)
		var v_lat := velocity.dot(right)
		# Force qui annule la vitesse longitudinale de cette roue en une image.
		var stop_force := absf(v_long) * mass_share / delta

		var f_long := 0.0
		if w.driven:
			f_long += engine / driven_count
			if drive == 0.0:
				f_long -= signf(v_long) * minf(data.engine_brake / driven_count, stop_force)
		var brake := braking * data.brake_force * (0.3 if w.front else 0.2)
		if input_handbrake and not w.front:
			brake += data.handbrake_force * 0.5
		if hold:
			brake += data.brake_force * 0.1
		f_long -= signf(v_long) * minf(brake, stop_force)
		var rolling: float = Surfaces.ROLLING_RESISTANCE[w.surface] * w.load
		f_long -= signf(v_long) * minf(rolling, stop_force)

		var drifting := drift_side != 0.0 and not w.front
		var lateral := data.lateral_response
		if input_handbrake and not w.front:
			lateral *= data.handbrake_grip
		var f_lat := -v_lat * mass_share / delta * lateral

		var mu := Surfaces.grip(w.surface, data.tire, maxf(wetness, Weather.wet)) * data.grip
		var max_force := mu * w.load
		if input_handbrake and not w.front:
			max_force *= data.handbrake_grip + 0.4
		elif drifting:
			max_force *= DRIFT_REAR_GRIP
		if assisted:
			max_force *= ASSIST_GRIP
			if not drifting and not input_handbrake:
				# Freiner ou accélérer laisse aux pneus de quoi tourner.
				var side := minf(absf(f_lat), max_force * 0.85)
				var room := sqrt(maxf(max_force * max_force - side * side, 0.0))
				f_long = clampf(f_long, -room, room)
		var clamped := VehicleMath.friction_circle(f_long, f_lat, max_force)
		w.slip = clamped.z
		# Roue qui patine : elle « tourne » plus vite que le sol (fumée, son).
		if w.driven and absf(engine) / driven_count > max_force * 1.05 and absf(v_long) < 15.0:
			w.slip = maxf(w.slip, 0.6)
		w.spin_speed = v_long / data.wheel_radius
		slip_total += w.slip
		apply_force(fwd * clamped.x + right * clamped.y, w.contact + n * lift - xform.origin)
	skid_amount = slip_total / grounded if grounded > 0 else 0.0


func _apply_aero(up: Vector3) -> void:
	var v := linear_velocity
	apply_central_force(-v * v.length() * _drag)
	if grounded_wheels > 0:
		apply_central_force(-up * data.downforce * speed * speed)


func _apply_assists(delta: float, xform: Transform3D, up: Vector3) -> void:
	if assisted and grounded_wheels >= 2 and absf(speed) > 2.0 and (drift_side != 0.0 or not input_handbrake):
		_assist_yaw(up)
	elif grounded_wheels >= 3 and not input_handbrake and absf(speed) > 2.0:
		# Stabilité : on ramène la vitesse de lacet vers celle que demande le volant,
		# sans dépasser ce que l'adhérence permet (a = v·ω ≤ μ·g).
		var desired := VehicleMath.desired_yaw_rate(speed, _steer_angle, data.wheelbase)
		var max_yaw := data.grip * 9.8 / maxf(absf(speed), 1.0)
		desired = clampf(desired, -max_yaw, max_yaw)
		var yaw_rate := angular_velocity.dot(up)
		apply_torque(-up * (yaw_rate - desired) * data.stability * _yaw_inertia * 4.0)
	elif assisted and grounded_wheels == 0:
		_assist_air(xform, up)
	elif grounded_wheels == 0:
		# En l'air : accélérer pique du nez, freiner le relève, la direction fait pivoter.
		var pitch := input_throttle - input_brake
		var torque := xform.basis.x * (-pitch) * _pitch_inertia + up * (-input_steer) * _yaw_inertia
		apply_torque(torque * data.air_control * 2.0 - angular_velocity * _yaw_inertia * 0.8)

	if grounded_wheels > 0:
		_hold_air_pitch = true
		_hold_air_yaw = true

	# Deux-roues piloté : tenu debout (aide arcade, au sol comme en l'air).
	if data.two_wheels() and driver != null:
		_keep_upright(xform, up)

	# Sur le toit ou sur le côté et presque arrêté : on se remet sur ses roues
	# (pas une moto couchée sans pilote).
	if up.dot(Vector3.UP) < 0.3 and linear_velocity.length() < 2.0 and not _knocked:
		_flip_timer += delta
		if _flip_timer > FLIP_DELAY:
			flip_upright()
	else:
		_flip_timer = 0.0


## Ramène le roulis d'un deux-roues piloté vers zéro (ressort amorti autour
## de l'axe avant). La moto « penche » seulement à l'affichage (voir lean).
func _keep_upright(xform: Transform3D, up: Vector3) -> void:
	var forward := -xform.basis.z
	var roll := xform.basis.x.dot(Vector3.UP)
	var roll_rate := angular_velocity.dot(forward)
	var s := data.body_size
	var inertia := data.mass * (s.x * s.x + s.y * s.y) / 12.0
	var strength := 1.0 if grounded_wheels > 0 else 0.6
	apply_torque(forward * (roll * 900.0 - roll_rate * 55.0) * inertia * strength)


## Inclinaison d'un deux-roues qui roule à `v` m/s en tournant à `yaw_rate`
## rad/s : tan(angle) = v·ω/g, bornée. Négative = penché à droite.
static func lean_for(v: float, yaw_rate: float) -> float:
	return clampf(atan(v * yaw_rate / 9.8), -MAX_LEAN, MAX_LEAN)


func _update_lean(delta: float, forward: Vector3, up: Vector3) -> void:
	var target := 0.0
	if driver != null and not _knocked:
		target = lean_for(speed, angular_velocity.dot(up))
		if grounded_wheels == 0:
			target *= 0.3
	_set_lean(lerpf(lean, target, 1.0 - exp(-9.0 * delta)))


## Penche le modèle, les roues et le pilote autour de la ligne de contact au sol.
func _set_lean(angle: float) -> void:
	lean = angle
	var pivot := Vector3(0.0, rest_compression(), 0.0)
	var b := Basis(Vector3.BACK, angle)
	_lean_pivot.transform = Transform3D(b, pivot - b * pivot)


func _update_engine() -> void:
	var gear_rpm := VehicleMath.gear_and_rpm(speed, data.top_speed_kmh / 3.6, data.gear_count,
			data.idle_rpm, data.redline_rpm)
	gear = int(gear_rpm.x)
	var target := gear_rpm.y
	# Au point mort ou en patinage, le moteur monte dans les tours.
	var free_rev := lerpf(data.idle_rpm, data.redline_rpm * 0.7, input_throttle)
	if absf(speed) < 3.0 or skid_amount > 0.5:
		target = maxf(target, free_rev)
	rpm = lerpf(rpm if rpm > 0.0 else data.idle_rpm, target, 0.2)


# --- Construction ---------------------------------------------------------------

func _build_collision() -> void:
	var s := data.body_size
	var body := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = s
	body.shape = box
	body.position = Vector3(0.0, data.ground_clearance + s.y * 0.5, 0.0)
	add_child(body)
	var cabin := CollisionShape3D.new()
	var cabin_box := BoxShape3D.new()
	cabin_box.size = data.cabin_size
	cabin.shape = cabin_box
	cabin.position = Vector3(0.0, data.ground_clearance + s.y + data.cabin_size.y * 0.5, data.cabin_offset_z)
	add_child(cabin)


func _build_wheels() -> void:
	var half_track := data.track_width * 0.5
	var half_base := data.wheelbase * 0.5
	var mount_y := data.wheel_radius + data.suspension_rest
	_max_wheel_y = VehicleModel.max_wheel_center(data)
	# Deux-roues : quatre rayons (stable comme sur une béquille), deux roues au milieu.
	var moto := data.two_wheels()
	# Ordre : avant gauche, avant droite, arrière gauche, arrière droite.
	for i in 4:
		var w := Wheel.new()
		w.front = i < 2
		w.left = i % 2 == 0
		w.mount = Vector3(-half_track if w.left else half_track, mount_y, -half_base if w.front else half_base)
		match data.drivetrain:
			VehicleData.Drivetrain.FWD:
				w.driven = w.front
			VehicleData.Drivetrain.RWD:
				w.driven = not w.front
			_:
				w.driven = true
		w.pivot = Node3D.new()
		w.pivot.position = w.mount - Vector3(0.0, data.suspension_rest, 0.0)
		w.particles = VehicleModel.build_wheel_particles()
		seat_parent().add_child(w.pivot)
		add_child(w.particles)
		if moto:
			w.pivot.position.x = 0.0
			w.tire_mesh = VehicleModel.build_wheel(data, true) if w.left else Node3D.new()
		else:
			w.tire_mesh = VehicleModel.build_wheel(data, w.left)
		w.pivot.add_child(w.tire_mesh)
		wheels.append(w)


# --- Visuels et effets -----------------------------------------------------------

## Les mains du conducteur suivent le volant (ou le guidon).
func _steer_driver() -> void:
	if driver == null:
		return
	var visual := driver.get(&"visual") as CharacterVisual
	if visual:
		visual.set_axis(-_steer_angle * DRIVER_STEER)


func _update_wheel_visuals(delta: float) -> void:
	_steer_driver()
	for w in wheels:
		var target_y := minf(w.mount.y - (data.suspension_rest - w.compression), _max_wheel_y)
		w.pivot.position.y = lerpf(w.pivot.position.y, target_y, 0.5)
		if w.front:
			w.pivot.rotation.y = _steer_angle
		var spin := w.spin_speed
		if w.slip > 0.5 and w.driven and input_throttle > 0.5:
			spin = 40.0
		w.tire_mesh.rotate_x(-spin * delta)


func _update_effects() -> void:
	if _skid_marks == null:
		_skid_marks = SkidMarks.get_or_create(self)
	var moving := linear_velocity.length() > 2.0
	for w in wheels:
		var loose := Surfaces.is_loose(w.surface)
		var skidding := w.grounded and w.slip > SKID_THRESHOLD and moving
		var dusty := w.grounded and loose and absf(speed) > 6.0
		if w.grounded:
			# Un peu au-dessus du sol : les bouffées ne sont pas coupées par la route.
			w.particles.global_position = w.contact + w.normal * 0.35
		w.particles.emitting = skidding or dusty
		if w.particles.emitting:
			w.particles.color = VehicleModel.dust_color(w.surface)
		if skidding and not loose:
			if w.last_mark != Vector3.INF and w.last_mark.distance_to(w.contact) < 3.0:
				if w.last_mark.distance_to(w.contact) > 0.4:
					_skid_marks.add_segment(w.last_mark, w.contact, w.normal, data.wheel_width)
					w.last_mark = w.contact
			else:
				w.last_mark = w.contact
		else:
			w.last_mark = Vector3.INF


# --- Dégâts visibles, feu, explosion (J9) -------------------------------------------

## Les voitures (pas les deux-roues, bateaux ni aéronefs) montrent leurs dégâts.
func shows_damage() -> bool:
	return data != null and not data.is_open() and not data.is_aircraft() and _visual is GeometryInstance3D


## Un choc venu de `toward` (direction vers ce qui a été percuté, monde) à
## `dv` m/s : un creux sur la carrosserie de ce côté ; assez fort, le
## pare-chocs avant ou arrière tombe.
func dent_from(toward: Vector3, dv: float) -> void:
	if not shows_damage() or toward.length_squared() < 0.0001:
		return
	var dir := _visual.global_basis.inverse() * toward.normalized()
	var hx := data.body_size.x * 0.5
	var hz := data.body_size.z * 0.5
	var flat := Vector2(dir.x, dir.z)
	if flat.length_squared() < 0.0001:
		flat = Vector2(0.0, -1.0)
	var s := 1.0 / maxf(absf(flat.x) / hx, absf(flat.y) / hz)
	var point := Vector3(flat.x * s, data.ground_clearance + data.body_size.y * 0.6, flat.y * s)
	var depth := clampf((dv - IMPACT_FROM) * 0.02, 0.03, 0.25)
	add_dent(point, depth)
	if dv >= BUMPER_IMPACT:
		if point.z < -hz * 0.8 and cut.x <= 0.0:
			lose_bumper(true)
		elif point.z > hz * 0.8 and cut.y <= 0.0:
			lose_bumper(false)
	_apply_damage_visuals()


## Creux en `point` (repère du modèle) : s'ajoute à un creux voisin, prend une
## place libre, ou remplace le moins profond.
func add_dent(point: Vector3, depth: float) -> void:
	for i in dents.size():
		var d := dents[i]
		if Vector3(d.x, d.y, d.z).distance_to(point) < 0.7:
			dents[i] = Vector4(d.x, d.y, d.z, minf(d.w + depth, DENT_MAX_DEPTH))
			return
	if dents.size() < MAX_DENTS:
		dents.append(Vector4(point.x, point.y, point.z, depth))
		return
	var low := 0
	for i in dents.size():
		if dents[i].w < dents[low].w:
			low = i
	if dents[low].w < depth:
		dents[low] = Vector4(point.x, point.y, point.z, depth)


## Le pare-chocs avant (ou arrière) tombe par terre.
func lose_bumper(front: bool) -> void:
	var hz := data.body_size.z * 0.5
	var at := hz - 0.22
	if front:
		cut.x = at
	else:
		cut.y = at
	VehicleDebris.drop(self, Vector3(0.0, data.ground_clearance + 0.25, -hz if front else hz),
			Vector3(data.body_size.x * 0.92, 0.22, 0.2), _paint_color())
	_apply_damage_visuals()


func _paint_color() -> Color:
	return data.body_color if paint.r < 0.0 or data.livery else paint


func _apply_damage_visuals() -> void:
	if not shows_damage():
		return
	var g := _visual as GeometryInstance3D
	var names := [&"dent_a", &"dent_b", &"dent_c", &"dent_d"]
	for i in names.size():
		g.set_instance_shader_parameter(names[i], dents[i] if i < dents.size() else Vector4.ZERO)
	g.set_instance_shader_parameter(&"cut_z", cut)
	g.set_instance_shader_parameter(&"scorch", 1.0 if exploded else 0.0)


## L'épave prend feu : elle saute dans BURN_TIME s (sauf si elle tombe à l'eau).
func catch_fire() -> void:
	burn = BURN_TIME
	sleeping = false
	can_sleep = false
	if _fire == null:
		_fire = VehicleModel.build_wheel_particles()
		_fire.name = "Feu"
		_fire.amount = 18
		ParticleBuffer.blank(_fire)
		_fire.lifetime = 0.7
		_fire.gravity = Vector3(0, 4.0, 0)
		_fire.spread = 20.0
		_fire.initial_velocity_min = 0.5
		_fire.initial_velocity_max = 1.5
		var ramp := Gradient.new()
		ramp.colors = PackedColorArray([Color(1.0, 0.9, 0.4), Color(1.0, 0.45, 0.05), Color(0.2, 0.08, 0.03)])
		_fire.color_ramp = ramp
		_fire.position = Vector3(0.0, data.ground_clearance + data.body_size.y + 0.1, -data.body_size.z * 0.3)
		add_child(_fire)
	_fire.emitting = true
	if is_player_driven():
		EventBus.toast_requested.emit("Le moteur prend feu : sors de là !")


func _tick_fire(delta: float) -> void:
	if submerged > 0.0:
		burn = -1.0
		can_sleep = true
		if _fire:
			_fire.emitting = false
		return
	burn -= delta
	if burn <= 0.0:
		explode()


## Boum : la voiture saute, noircie, sans pare-chocs.
func explode() -> void:
	burn = -1.0
	exploded = true
	explosions += 1
	can_sleep = true
	if _fire:
		_fire.emitting = false
	health = 0.0
	EventBus.vehicle_exploded.emit(self)
	if is_player_driven() and driver.has_method(&"blown_out"):
		# Elle est soufflée dehors : on ne reste pas assise dans une carcasse.
		driver.call(&"blown_out", self)
	cut = Vector2(data.body_size.z * 0.5 - 0.22, data.body_size.z * 0.5 - 0.22)
	add_dent(Vector3(0.0, data.ground_clearance + data.body_size.y + 0.3, 0.0), 0.2)
	_apply_damage_visuals()
	var parent := get_parent()
	if parent:
		Explosion.spawn(parent, global_position + Vector3.UP * 0.8, self)
	if not on_rails:
		apply_central_impulse(Vector3.UP * mass * 5.0)
		apply_torque_impulse(Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * mass * 1.5)
