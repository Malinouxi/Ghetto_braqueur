class_name Player
extends CharacterBody3D
## Personnage joueur à la troisième personne : course, sprint, saut, et
## conduite des véhicules (on monte dans n'importe lequel : c'est du vol).
## Elle achète au comptoir des boutiques, se fait renverser (elle vole, tombe,
## se relève), se blesse en tombant de haut, et se réveille à l'hôpital
## quand sa vie tombe à zéro (en laissant 10 % de son argent). Arrêtée par la
## police, elle lève les mains puis ressort du commissariat, sans ses armes.
## Elle se bat à pied (poings, batte, armes à feu) : voir Combat.
##
## Le saut pardonne : on peut sauter un court instant après avoir quitté le sol
## (« coyote time ») et un appui juste avant l'atterrissage est mémorisé.
##
## En mer (J7), elle nage à la surface (Sea.height_at), plonge un instant
## (bouton Saut), se hisse sur un bord bas (ponton, bateau) ou remonte par
## une échelle (bouton Action). Au bord de la carte, le courant la ramène.

## Distance maximale à la carrosserie pour monter dans un véhicule.
const ENTER_DISTANCE := 2.0
## En bateau, elle en aborde un autre en dessous de cette vitesse (m/s).
const BOARD_SPEED := 3.0
## Invite pendant un braquage (le bouton Action devient « Crier »).
const SHOUT_HINT := "Crier : « Le fric, vite ! »"

@export var run_speed := 5.5
@export var sprint_speed := 8.5
@export var ground_acceleration := 24.0
@export var ground_deceleration := 30.0
@export var air_acceleration := 8.0
@export var jump_velocity := 6.2
## Part de la vitesse verticale gardée si on lâche le saut tôt (petit saut).
@export var jump_cut := 0.5
@export var turn_sharpness := 10.0
@export var coyote_time := 0.12
@export var jump_buffer_time := 0.15
## Force avec laquelle on pousse les objets dynamiques (caisses...).
@export var push_force := 2.5
## En dessous de cette altitude, on réapparaît.
@export var fall_limit := -40.0

## Nage (J7) : au-delà de SWIM_DEPTH m d'eau, elle nage ; elle reprend pied
## sous STAND_DEPTH. Son origine (les pieds, debout) reste SWIM_RISE m
## au-dessus de la surface : à plat, son corps est alors à fleur d'eau.
const SWIM_DEPTH := 1.35
const STAND_DEPTH := 1.15
const SWIM_RISE := 0.05
const SWIM_SPEED := 2.6
const SWIM_SPRINT := 4.0
const SWIM_ACCEL := 5.0
## Plongée : profondeur, durée, pause avant la suivante.
const DIVE_DEPTH := 2.4
const DIVE_TIME := 2.2
const DIVE_COOLDOWN := 0.8
## Se hisser : un bord à moins de HOIST_HEIGHT m au-dessus de l'eau, juste
## devant elle (HOIST_REACH m).
const HOIST_HEIGHT := 1.7
const HOIST_REACH := 0.9
## Échelles : on s'y accroche à LADDER_REACH m ; on grimpe à CLIMB_SPEED m/s.
const LADDER_REACH := 1.8
## Échelle d'un toit (J7) : au pied et au sommet.
const CLIMB_HINT := "Grimper sur le toit"
const DIAL_HINT := "Composer un numéro"
const DESCEND_HINT := "Descendre l'échelle"
const CLIMB_SPEED := 1.8
const SINK_LINES: Array[String] = [
	"Glou glou… Marisol sort par la fenêtre. L'assurance ne couvre pas la plongée.",
	"La voiture boit la tasse. Toi, tu sais nager.",
	"Plouf ! Une épave de plus pour les poissons.",
]
const CURRENT_LINES: Array[String] = [
	"Le courant te ramène vers l'île. Cuba, ce sera pour une autre fois.",
	"Trop loin ! Le courant te renvoie à Puerto Ghetto.",
]

## Vitesse (m/s) d'une voiture à partir de laquelle elle renverse l'héroïne.
const HIT_SPEED := 3.0
## Vitesse de chute (m/s) supportée sans se faire mal (environ 7 m de haut).
const SAFE_FALL_SPEED := 12.0
## Temps passé au sol, morte, avant de se réveiller à l'hôpital.
const DEATH_TIME := 3.5
## Les mains en l'air, menottée, avant la sortie du commissariat.
const ARREST_TIME := 2.8
const REVIVE_MESSAGES: Array[String] = [
	"Réveil à l'hôpital. Facture : %d $. Le chirurgien a gardé un rein en souvenir.",
	"Ressuscitée aux urgences ! Les soins : %d $, et on t'a volé tes chaussettes.",
	"Hôpital Santa Clara : recousue en vitesse pour %d $. Ne rigole pas trop fort.",
]
const THROWN_MESSAGES: Array[String] = [
	"Vol plané ! Le casque, c'était en option.",
	"Par-dessus le guidon. Note artistique : 9,5.",
	"Atterrissage en douceur… sur le bitume.",
	"La moto va bien. Toi, moins.",
]
## Crash en hélicoptère ou en avion (J7).
const CRASH_MESSAGES: Array[String] = [
	"Crash ! L'appareil est en miettes. Toi, presque.",
	"Atterrissage… disons définitif.",
	"Le pilote automatique, c'était toi.",
]
## En montant dans un avion posé (J7) : nom, vitesse de décollage (km/h).
const PLANE_START_MESSAGE := "%s : pousse à fond dans l'axe de la piste, il décolle seul passé %d km/h (« Monter » pour grimper plus vite)."
## Pareil avec deux joysticks (pas de décollage tout seul).
const PLANE_START_MESSAGE_TWO_STICKS := "%s : gaz à fond, « Monter » passé %d km/h pour décoller."
const ARREST_MESSAGES: Array[String] = [
	"Une nuit au poste. Amende : %d $, et tes armes ont « disparu » de la fourrière.",
	"Relâchée ! L'inspecteur a gardé tes armes et %d $ pour « les frais de dossier ».",
	"Dehors ! Caution : %d $. Tes armes ? Quelles armes ?",
]

var spawn_transform: Transform3D
## Où l'on se réveille après être morte (l'hôpital) et où l'on ressort après
## une arrestation (le commissariat). Sans île : la planque.
var hospital_transform := Transform3D(Basis(), Vector3.INF)
var station_transform := Transform3D(Basis(), Vector3.INF)
## Véhicule conduit, ou null à pied.
var vehicle: Vehicle
## Quelqu'un conduit pour elle (Acte 4, 4/6), et elle a le buste dehors.
var chauffeur: Chauffeur
var leaning := false

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _coyote := 0.0
var _jump_buffer := 0.0
var _nearby_vehicle: Vehicle = null
var _nearby_shop: ShopSite = null
var _hint := ""
## L'indication « Aborder »/« Braquer » d'un bateau voisin est affichée.
var _boat_hint_shown := false
## Invite du garage de la planque affichée (Bitume 5/6).
var _garage_hint_shown := false
## Vitesse de chute la plus forte depuis qu'on a quitté le sol.
var _fall_speed := 0.0
## Temps restant au sol (renversée) ; morte : avant le réveil.
var _down_time := 0.0
var _dead := false
## Menottée : secondes avant la sortie du commissariat.
var _arrest_time := 0.0
var _hit_cooldown := 0.0
## On ne se fait pas renverser par la voiture qu'on vient de quitter.
var _left_vehicle: Vehicle = null
var _left_time := 0.0
var _eat_time := 0.0
## Attentes, salut, inclinaison, foule (jalon « Vie »).
var idle := PlayerIdle.new()
var _last_yaw := 0.0
var _rng := RandomNumberGenerator.new()
## En mer : elle nage (et plonge tant que `_dive_time` > 0).
var _swimming := false
var _dive_time := 0.0
var _dive_cooldown := 0.0
var _current_warned := false
## Chemin d'une montée (échelle, bord) : points, distance parcourue.
var _climb := PackedVector3Array()
var _climb_done := 0.0

@onready var model: Node3D = $Model
## Sacs de billets sur le dos (braquage de la banque, J8) : chacun la ralentit
## de BAG_SLOW (`set_loot_bags`).
var loot_bags := 0
const BAG_SLOW := 0.12
var _bag_nodes: Array[MeshInstance3D] = []
var _tray: MeshInstance3D
static var _tray_mesh: ArrayMesh
static var _bag_mesh: ArrayMesh
## Bruits de pas et de portières (J9).
var foley: AudioStreamPlayer3D
## Pas joués (un par demi-foulée de l'animation).
var steps := 0
var _step_half := 0
## Marisol, animée par le shader des personnages.
var visual: CharacterVisual
## Ses armes et ses coups.
var combat: Combat
@onready var camera_rig: CameraRig = $CameraRig
@onready var _collision: CollisionShape3D = $Collision


func _ready() -> void:
	add_to_group(&"player")
	visual = CharacterVisual.new()
	visual.name = "Marisol"
	model.add_child(visual)
	_dress(Outfits.current())
	GameState.outfit_changed.connect(_dress)
	foley = AudioStreamPlayer3D.new()
	foley.name = "Bruits"
	foley.unit_size = 4.0
	foley.max_distance = 40.0
	add_child(foley)
	combat = Combat.new()
	combat.name = "Combat"
	add_child(combat)
	combat.setup(self)
	spawn_transform = global_transform
	_rng.randomize()
	EventBus.respawn_requested.connect(respawn)
	EventBus.shop_closed.connect(_on_shop_closed)
	EventBus.player_spawned.emit(self)


## Elle porte la tenue `id` (Outfits).
func _dress(id: StringName) -> void:
	visual.setup(Outfits.look(id), CharacterModel.PLAYER_ROW)


func _physics_process(delta: float) -> void:
	if vehicle:
		idle.reset()
		visual.set_body(0.0, 0.0)
		if chauffeur:
			_ride(delta)
		else:
			combat.idle()
			_drive()
		return
	_hit_cooldown = maxf(_hit_cooldown - delta, 0.0)
	_left_time = maxf(_left_time - delta, 0.0)
	if _arrest_time > 0.0:
		combat.idle()
		_step_arrested(delta)
		return
	if _down_time > 0.0 or _dead:
		combat.idle()
		_step_down(delta)
		return
	if not _climb.is_empty():
		combat.idle()
		_step_climb(delta)
		return
	_update_swimming()
	if _swimming:
		# Le fusil-harpon tire aussi dans l'eau (Cabines 5/6).
		if combat.weapon().underwater:
			combat.step(delta)
		else:
			combat.idle()
		_step_swim(delta)
		return

	var on_floor := is_on_floor()
	_coyote = coyote_time if on_floor else maxf(_coyote - delta, 0.0)
	if Input.is_action_just_pressed(&"jump"):
		_jump_buffer = jump_buffer_time
	else:
		_jump_buffer = maxf(_jump_buffer - delta, 0.0)

	if not on_floor:
		velocity.y -= _gravity * delta
	if _jump_buffer > 0.0 and _coyote > 0.0:
		velocity.y = jump_velocity
		_jump_buffer = 0.0
		_coyote = 0.0
	elif Input.is_action_just_released(&"jump") and velocity.y > 0.0:
		velocity.y *= jump_cut

	var input := InputRouter.get_move_vector()
	var max_speed := sprint_speed * GameState.sprint_bonus() if Input.is_action_pressed(&"sprint") else run_speed
	max_speed *= load_factor() * combat.speed_factor()
	var target := camera_rig.get_yaw_basis() * Vector3(input.x, 0.0, input.y) * max_speed
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var accel := air_acceleration
	if on_floor:
		accel = ground_acceleration if target.length_squared() > 0.01 else ground_deceleration
	horizontal = horizontal.move_toward(target, accel * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	if not on_floor:
		_fall_speed = maxf(_fall_speed, -velocity.y)
	move_and_slide()
	if is_on_floor() and _fall_speed > 0.0:
		_land(_fall_speed)
		_fall_speed = 0.0
	_push_bodies()
	combat.step(delta)
	_turn_model(delta)
	_animate(delta, on_floor)

	if global_position.y < fall_limit and not Interiors.inside:
		respawn()
	if _down_time > 0.0 or _dead:
		return
	_check_vehicle_hits()
	_update_interaction()


func respawn() -> void:
	respawn_at(spawn_transform)


## Réapparaît là, debout, sans élan.
func respawn_at(xform: Transform3D) -> void:
	if vehicle:
		exit_vehicle()
	_dead = false
	_arrest_time = 0.0
	_down_time = 0.0
	_fall_speed = 0.0
	_eat_time = 0.0
	_set_swimming_off()
	if not _climb.is_empty():
		_climb = PackedVector3Array()
		_collision.set_deferred(&"disabled", false)
	visual.set_pose(CharacterVisual.Pose.NONE, true)
	visual.blend_speed = 7.0
	place(xform)
	EventBus.player_spawned.emit(self)


## La pose là, tournée comme `xform`, caméra derrière elle. Le corps reste
## droit et sans rotation : c'est le modèle qui tourne (`_turn_model` lui donne
## des angles du monde ; un corps tourné la faisait marcher de travers).
func place(xform: Transform3D) -> void:
	global_transform = Transform3D(Basis.IDENTITY, xform.origin)
	var forward := -xform.basis.z
	if Vector2(forward.x, forward.z).length_squared() > 0.0001:
		model.rotation.y = atan2(-forward.x, -forward.z)
	camera_rig.yaw = model.rotation.y
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	camera_rig.snap()


## Là où elle regarde, à plat (dans le monde).
func facing() -> Vector3:
	var f := model.global_basis * Vector3.FORWARD
	f.y = 0.0
	return f.normalized() if f.length_squared() > 0.0001 else Vector3.FORWARD


# --- Véhicules -----------------------------------------------------------------

func enter_vehicle(target: Vehicle) -> void:
	# Une carcasse qui a sauté : il n'y a plus de siège.
	if target.exploded:
		return
	# Quelqu'un au volant (ou à la barre) : on le sort (sans ménagement).
	var npc := target.driver
	if npc and npc != self and npc.has_method(&"carjacked"):
		npc.call(&"carjacked", self)
	_set_swimming_off()
	vehicle = target
	target.set_driver(self)
	model.visible = false
	# Marisol au volant (visible à travers les vitres), ou en selle.
	visual.reparent(target.seat_parent(), false)
	visual.position = TrafficCar.seat_position(target.data, visual.look.height)
	visual.rotation = Vector3.ZERO
	visual.set_pose(TrafficCar.seated_pose(target.data), true)
	_collision.set_deferred(&"disabled", true)
	velocity = Vector3.ZERO
	camera_rig.set_target(target, true)
	InputRouter.calibrate_tilt()
	_set_hint("")
	EventBus.vehicle_entered.emit(target)
	_door_sound(target, &"portiere_ferme")
	if target is Helicopter and (target as Helicopter).landed:
		EventBus.toast_requested.emit("%s : le rotor se lance... « Monter » pour décoller." % target.data.display_name)
	elif target is Airplane and (target as Airplane).landed:
		if Settings.fly_scheme == Settings.FlyScheme.TWO_STICKS:
			EventBus.toast_requested.emit(PLANE_START_MESSAGE_TWO_STICKS % [target.data.display_name, roundi(target.data.stall_speed_kmh)])
		else:
			EventBus.toast_requested.emit(PLANE_START_MESSAGE % [target.data.display_name,
					roundi(target.data.stall_speed_kmh * Airplane.AUTO_ROTATE_AT)])


func exit_vehicle() -> void:
	set_chauffeur(null)
	var target := vehicle
	vehicle = null
	_left_vehicle = target
	_left_time = 1.0
	target.set_driver(null)
	visual.reparent(model, false)
	visual.position = Vector3.ZERO
	visual.rotation = Vector3.ZERO
	visual.set_pose(CharacterVisual.Pose.NONE, true)
	global_position = _find_exit_position(target)
	reset_physics_interpolation()
	model.visible = true
	model.rotation.y = target.global_rotation.y
	_collision.set_deferred(&"disabled", false)
	velocity = Vector3.ZERO
	camera_rig.set_target(self, false)
	# D'un bateau au large : directement à l'eau, elle nage.
	if (target.data.is_boat() or target.data.has_floats()) and Sea.active():
		var p := global_position
		var surface := Sea.height_at(p.x, p.z)
		if p.y < surface + 0.5 and surface - Sea.floor_at(p.x, p.z) > SWIM_DEPTH:
			global_position.y = surface + SWIM_RISE
			_start_swimming()
	EventBus.vehicle_exited.emit(target)
	_door_sound(target, &"portiere_ouvre")


# --- Passagère (Acte 4, 4/6) ---------------------------------------------------------

## Quelqu'un conduit à sa place (`Chauffeur`), ou null : elle reprend le
## volant. Passagère, elle vise à 360° par la fenêtre (Combat, `leaning`).
func set_chauffeur(who: Chauffeur) -> void:
	if who == null and chauffeur == null:
		return
	if chauffeur:
		chauffeur.leave()
	chauffeur = who
	leaning = false
	combat.idle()
	if vehicle:
		combat.ride(vehicle if who else null)
		_sit()
	EventBus.seat_changed.emit(who != null)


func is_passenger() -> bool:
	return vehicle != null and chauffeur != null


## Assise à sa place : au volant, ou à droite.
func _sit() -> void:
	visual.position = Squad.seat_position(vehicle.data, 0, visual.look.height) if chauffeur \
			else TrafficCar.seat_position(vehicle.data, visual.look.height)
	visual.rotation = Vector3.ZERO
	visual.set_pose(TrafficCar.seated_pose(vehicle.data), true)


## Une image de passagère : la voiture roule, elle tire. Quand elle vise,
## elle sort le buste par la fenêtre, face à sa cible.
func _ride(delta: float) -> void:
	chauffeur.step(delta)
	if vehicle == null:
		return
	global_position = vehicle.global_position
	combat.step(delta)
	var yaw := combat.facing_yaw()
	var out := not is_nan(yaw) and not combat.weapon().melee
	if out != leaning:
		leaning = out
		if out:
			visual.position = window_position(vehicle.data)
		else:
			_sit()
	if leaning:
		visual.set_pose(combat.upper_pose())
		visual.global_basis = Basis(Vector3.UP, lerp_angle(visual.global_rotation.y, yaw, 1.0 - exp(-14.0 * delta))).scaled(
				Vector3.ONE * visual.look.height)
	visual.animate(delta, 0.0)
	if Input.is_action_just_pressed(&"interact"):
		if chauffeur.locked:
			EventBus.toast_requested.emit("Les portières sont verrouillées. « On descend au terminus. »")
		else:
			exit_vehicle()
	elif Input.is_action_just_pressed(&"tow") and vehicle.tow == null:
		swap_seats()


## Le buste dehors, fenêtre de droite (les jambes restent dans la portière).
static func window_position(data: VehicleData) -> Vector3:
	var sill := data.ground_clearance + data.body_size.y
	return Vector3(data.body_size.x * 0.5 - 0.06, sill - 0.82, data.cabin_offset_z - data.cabin_size.z * 0.5 + 0.85)


## « Concha conduit » / « Je conduis » (sa chauffeuse est à bord).
func swap_seats() -> void:
	if vehicle == null or (chauffeur and chauffeur.locked):
		return
	if chauffeur:
		set_chauffeur(null)
		return
	var squad := Squad.current
	var mate := squad.driver_aboard(vehicle) if squad else null
	if mate:
		set_chauffeur(Chauffeur.new(vehicle, mate.visual, squad.map))


func _drive() -> void:
	if Input.is_action_just_pressed(&"tow") and vehicle.tow == null:
		swap_seats()
		if chauffeur:
			return
	if vehicle is Airplane:
		_pilot(vehicle as Airplane)
	elif vehicle is Helicopter:
		_fly(vehicle as Helicopter)
	else:
		vehicle.assisted = Settings.drive_assist and not vehicle is Boat
		vehicle.input_throttle = InputRouter.get_throttle()
		vehicle.input_brake = InputRouter.get_brake()
		vehicle.input_steer = InputRouter.get_steer()
		vehicle.input_handbrake = InputRouter.is_handbrake()
	global_position = vehicle.global_position
	var workshop := Workshop.current
	var at_workshop := workshop != null and workshop.in_bay(vehicle)
	var garage := Garage.current
	var at_garage := not at_workshop and garage != null and garage.in_bay(vehicle)
	# En bateau, presque arrêtée le long d'un autre : elle peut l'aborder.
	var other: Vehicle = null
	if vehicle is Boat and absf(vehicle.speed) < BOARD_SPEED:
		other = boat_near(vehicle.data.body_size.x * 0.5 + 0.5)
	if vehicle.tow:
		_update_tow(vehicle.tow)
	elif at_workshop:
		_set_hint(Workshop.HINT)
	elif at_garage:
		_set_hint(garage.hint_for(vehicle))
	elif other:
		_set_hint(boat_hint(other, "Aborder"))
	elif _hint == Workshop.HINT or _boat_hint_shown or _garage_hint_shown:
		_set_hint("")
	_boat_hint_shown = other != null
	_garage_hint_shown = at_garage
	if Input.is_action_just_pressed(&"interact"):
		if at_workshop:
			velocity = Vector3.ZERO
			EventBus.workshop_opened.emit(workshop, vehicle)
		elif at_garage:
			var result := garage.store(vehicle, self)
			EventBus.toast_requested.emit(result[1])
		elif other:
			board(other)
		else:
			exit_vehicle()


## Aux commandes d'un hélicoptère (J7). Un joystick : il va là où on pousse
## (par rapport à la caméra) et s'y tourne tout seul, Monter / Descendre pour
## l'altitude. Deux joysticks : celui de gauche monte, descend et tourne,
## celui de droite fait pencher (avancer, reculer, glisser de côté).
func _fly(heli: Helicopter) -> void:
	var left := InputRouter.get_move_vector()
	if Settings.fly_scheme == Settings.FlyScheme.TWO_STICKS:
		var tilt := InputRouter.get_tilt_stick()
		var forward := -heli.global_basis.z
		var heading := Basis(Vector3.UP, atan2(-forward.x, -forward.z))
		heli.auto_yaw = false
		heli.input_yaw = left.x
		heli.input_climb = clampf(-left.y + InputRouter.get_fly_climb(), -1.0, 1.0)
		heli.input_move = heading * Vector3(tilt.x, 0.0, tilt.y)
	else:
		heli.auto_yaw = true
		heli.input_yaw = 0.0
		heli.input_climb = InputRouter.get_fly_climb()
		heli.input_move = camera_rig.get_yaw_basis() * Vector3(left.x, 0.0, left.y)


## Aux commandes d'un avion (J7). Un joystick : il roule puis vole là où on
## pousse (gaz selon la poussée ; lâché : freins au sol, croisière en l'air),
## Monter / Descendre pour décoller, monter et descendre. Deux joysticks :
## celui de gauche fait les gaz (haut) et le palonnier (côtés), celui de droite
## est le manche (côtés : incliner, tirer : monter, pousser : descendre).
func _pilot(plane: Airplane) -> void:
	var left := InputRouter.get_move_vector()
	if Settings.fly_scheme == Settings.FlyScheme.TWO_STICKS:
		var stick := InputRouter.get_tilt_stick()
		plane.auto_yaw = false
		plane.input_move = Vector3.ZERO
		plane.input_power = clampf(-left.y, -1.0, 1.0)
		plane.input_yaw = left.x
		plane.input_roll = stick.x
		plane.input_climb = clampf(stick.y + InputRouter.get_fly_climb(), -1.0, 1.0)
	else:
		plane.auto_yaw = true
		plane.input_yaw = 0.0
		plane.input_roll = 0.0
		plane.input_move = camera_rig.get_yaw_basis() * Vector3(left.x, 0.0, left.y)
		plane.input_power = clampf(left.length(), 0.0, 1.0)
		plane.input_climb = InputRouter.get_fly_climb()


## Gros choc à deux-roues (Vehicle.throw_rider) : elle passe par-dessus le
## guidon avec la vitesse `velocity` d'avant le choc, et se fait mal.
func thrown_off(from: Vehicle, velocity: Vector3, impact: float) -> void:
	if vehicle != from:
		return
	exit_vehicle()
	# Au-dessus de la selle (pas dans la moto), lancée vers l'avant.
	var top := from.data.ground_clearance + from.data.body_size.y + from.data.cabin_size.y
	global_position = from.global_position + Vector3.UP * (top + 0.3)
	reset_physics_interpolation()
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	knock_down(flat * 0.7 + Vector3.UP * (2.5 + flat.length() * 0.15), 1.8 + flat.length() * 0.05)
	_hit_cooldown = 1.5
	hurt(thrown_damage(impact), "Chute de %s" % from.data.display_name)
	if not _dead:
		var lines := CRASH_MESSAGES if from is Aircraft else THROWN_MESSAGES
		EventBus.toast_requested.emit(lines[_rng.randi() % lines.size()])


## Le véhicule explose avec elle dedans : éjectée par la portière (les dégâts
## viennent du souffle, voir Explosion).
func blown_out(from: Vehicle) -> void:
	if vehicle != from:
		return
	exit_vehicle()
	var out := global_position - from.global_position
	out.y = 0.0
	out = out.normalized() if out.length_squared() > 0.01 else -from.global_basis.x
	knock_down(from.linear_velocity * 0.5 + out * 4.0 + Vector3.UP * 4.0, 1.8)


## Le véhicule coule (Vehicle._update_water) : elle sort par la fenêtre et
## remonte à la nage, côté conducteur.
func bail_out(from: Vehicle) -> void:
	if vehicle != from:
		return
	exit_vehicle()
	var at := from.global_position - from.global_basis.x * (from.data.body_size.x * 0.5 + 0.9)
	at.y = Sea.height_at(at.x, at.z) + SWIM_RISE
	global_position = at
	reset_physics_interpolation()
	velocity = Vector3.ZERO
	model.rotation.y = from.global_rotation.y
	_start_swimming()
	EventBus.toast_requested.emit(SINK_LINES[_rng.randi() % SINK_LINES.size()])


## Blessure d'une chute de deux-roues : légère à 30 km/h, mortelle vers 110.
static func thrown_damage(impact: float) -> float:
	return clampf((impact - Vehicle.THROW_IMPACT) * 4.0 + 8.0, 8.0, 150.0)


## Dépanneuse : la voiture juste derrière s'accroche (ou se lâche) au bouton
## « Remorquer ».
func _update_tow(hitch: TowHitch) -> void:
	if Input.is_action_just_pressed(&"tow"):
		hitch.toggle()
	if hitch.towed:
		_set_hint("Lâcher : %s" % hitch.towed.data.display_name)
		return
	var target := hitch.find_target()
	_set_hint("Remorquer : %s" % (target[0] as Vehicle).data.display_name if not target.is_empty() else "")


## Côté conducteur d'abord, puis passager, arrière, avant, et le toit en dernier recours.
## D'un bateau : sur un ponton ou un quai à portée s'il y en a un (au sec),
## sinon à l'eau, côté pilote.
func _find_exit_position(target: Vehicle) -> Vector3:
	var data := target.data
	# D'un hélicoptère ou d'un avion en vol : elle saute, à côté de la porte.
	if target is Aircraft and not (target as Aircraft).landed and (target as Aircraft).ground_gap > 1.5:
		return target.global_transform * Vector3(-(data.body_size.x * 0.5 + 0.9), data.ground_clearance, -0.4)
	var boat := (data.is_boat() or (target is Seaplane and (target as Seaplane).afloat > 0)) and Sea.active()
	var side := data.body_size.x * 0.5 + 0.7
	var ends := data.body_size.z * 0.5 + 0.8
	var candidates: Array[Vector3] = [
		Vector3(-side, 0, -0.3), Vector3(side, 0, -0.3),
		Vector3(0, 0, ends), Vector3(0, 0, -ends),
	]
	if boat:
		# Un ponton ou un quai un peu plus loin (le bateau n'est pas collé).
		for extra: float in [0.8, 1.6, 2.4]:
			candidates.append_array([Vector3(-side - extra, 0, -0.3), Vector3(side + extra, 0, -0.3),
					Vector3(0, 0, ends + extra), Vector3(0, 0, -ends - extra)])
	var space := get_world_3d().direct_space_state
	var shape := PhysicsShapeQueryParameters3D.new()
	shape.shape = _collision.shape
	shape.collision_mask = collision_mask
	shape.exclude = [get_rid()]
	for dry_only: bool in ([true, false] if boat else [false]):
		for offset in candidates:
			var point := target.global_transform * offset
			var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(
					point + Vector3.UP * 2.0, point + Vector3.DOWN * 3.0, 1))
			if not ground.is_empty():
				point = ground["position"]
			elif boat:
				point.y = Sea.height_at(point.x, point.z) + SWIM_RISE
			if dry_only and (ground.is_empty() or point.y < Sea.height_at(point.x, point.z) + 0.25):
				continue
			shape.transform = Transform3D(Basis.IDENTITY, point + Vector3.UP * 0.95)
			if space.intersect_shape(shape, 1).is_empty():
				return point + Vector3.UP * 0.05
	return target.global_position + Vector3.UP * (data.ground_clearance + data.body_size.y + data.cabin_size.y + 0.5)


## Un braquage en cours d'abord (on crie), puis le comptoir de boutique (on y
## est venue exprès), un donneur de missions, la porte de la planque (dormir),
## sinon un véhicule.
func _update_interaction() -> void:
	var robbed := ShopSite.robbing
	if robbed and robbed.counter.global_position.distance_to(global_position) < Holdup.LEAVE_RANGE:
		_nearby_shop = null
		_nearby_vehicle = null
		_set_hint(SHOUT_HINT)
		if Input.is_action_just_pressed(&"interact"):
			robbed.shout()
		return
	_nearby_shop = Shops.counter_near(get_tree(), global_position)
	if _nearby_shop:
		_nearby_vehicle = null
		_set_hint(_nearby_shop.hint_text())
		if Input.is_action_just_pressed(&"interact") and _nearby_shop.is_open():
			open_shop(_nearby_shop)
		return
	var missions := Missions.current
	var giver := missions.giver_near(global_position) if missions else null
	if giver:
		_nearby_vehicle = null
		_set_hint("Parler à %s" % giver.display_name)
		if Input.is_action_just_pressed(&"interact"):
			missions.offer(giver)
		return
	# Le geste d'une étape de mission, à pied (le putt chez le Don).
	var deed_text := missions.action_text() if missions else ""
	if not deed_text.is_empty():
		_nearby_vehicle = null
		_set_hint(deed_text)
		if Input.is_action_just_pressed(&"interact"):
			missions.act()
		return
	var hideout := Hideout.current
	if hideout and hideout.is_near(global_position):
		_nearby_vehicle = null
		_set_hint(Hideout.HINT)
		if Input.is_action_just_pressed(&"interact"):
			hideout.sleep()
		return
	# Devant la porte d'un intérieur (mairie, musée...), ou de sa sortie.
	var interiors := Interiors.current
	var portal := interiors.portal_near(global_position) if interiors else {}
	if not portal.is_empty():
		_nearby_vehicle = null
		_set_hint(Interiors.hint_for(portal))
		if Input.is_action_just_pressed(&"interact"):
			interiors.use(portal)
		return
	# Dedans : le lit, l'armoire, l'infirmière, le curé, les scellés.
	var deed := InteriorActions.near(global_position)
	if not deed.is_empty():
		_nearby_vehicle = null
		_set_hint(deed[1])
		if Input.is_action_just_pressed(&"interact"):
			var said := InteriorActions.act(deed[0])
			if not said.is_empty():
				EventBus.toast_requested.emit(said)
		return
	# La roulette du casino (Acte 4, 1/6).
	var casino := Casino.current
	if casino and casino.near_roulette(global_position):
		_nearby_vehicle = null
		_set_hint(Casino.HINT)
		if Input.is_action_just_pressed(&"interact"):
			var answer := Casino.play()
			if not answer.is_empty():
				EventBus.toast_requested.emit(answer)
		return
	# Devant le comptoir d'un business (Les Affaires 1/6) : l'acheter, vider
	# sa caisse, un cubano, un alibi.
	var affairs := Businesses.current
	# La borne du trottoir de l'Arcade Galaxia (Retours 3/5) : 1 $ la partie.
	if affairs and affairs.near_cabinet(global_position):
		_nearby_vehicle = null
		_set_hint(Businesses.cabinet_hint())
		if Input.is_action_just_pressed(&"interact"):
			var said := Businesses.play_cabinet()
			if not said.is_empty():
				EventBus.toast_requested.emit(said)
		return
	var affair := affairs.near(global_position) if affairs else null
	if affair:
		var text := Businesses.hint_for(affair)
		if not text.is_empty():
			_nearby_vehicle = null
			_set_hint(text)
			if Input.is_action_just_pressed(&"interact"):
				var said := Businesses.act(affair)
				if not said.is_empty():
					EventBus.toast_requested.emit(said)
			return
	# Son équipe (Les Affaires 4/6) : « Reste ici / Suis-moi » près d'un de
	# ses gars, « Recruter » près d'un des siens en rose.
	var squad := Squad.current
	if squad:
		var mate := squad.mate_near(global_position)
		if mate:
			_nearby_vehicle = null
			_set_hint(squad.toggle_hint())
			if Input.is_action_just_pressed(&"interact"):
				EventBus.toast_requested.emit(squad.toggle())
			return
		var crew := Specialists.current
		var role := crew.near(global_position) if crew else &""
		if role != &"":
			_nearby_vehicle = null
			_set_hint("Recruter %s (%d / %d)" % [Specialists.title(role), mini(squad.size() + 1, Squad.MAX), Squad.MAX])
			if Input.is_action_just_pressed(&"interact"):
				crew.hire(role)
			return
		var recruit := squad.recruit_candidate(global_position)
		if recruit:
			_nearby_vehicle = null
			_set_hint("Recruter (%d / %d)" % [squad.size() + 1, Squad.MAX])
			if Input.is_action_just_pressed(&"interact"):
				squad.recruit(recruit)
			return
	# Une cabine qui sonne (Cabines 1/6) : décrocher.
	var calls := PayphoneCalls.current
	if calls and calls.can_answer(global_position):
		_nearby_vehicle = null
		_set_hint(PayphoneCalls.HINT)
		if Input.is_action_just_pressed(&"interact"):
			calls.answer()
		return
	# Recherchée, devant une cabine : un coup de fil à Lebœuf (acte 2).
	var map := Missions.current.world.map if Missions.current and Missions.current.world else null
	if map and Bribe.available(map, global_position):
		_nearby_vehicle = null
		_set_hint(Bribe.HINT % Bribe.current_price())
		if Input.is_action_just_pressed(&"interact"):
			Bribe.pay()
		return
	# Devant une cabine qui marche : composer un numéro (Cabines 3/6 : les
	# codes de triche).
	if map and PhoneDial.current and Bribe.booth_near(map, global_position) >= 0:
		_nearby_vehicle = null
		_set_hint(DIAL_HINT)
		if Input.is_action_just_pressed(&"interact"):
			PhoneDial.current.open()
		return
	if _update_roof_ladder():
		return
	_update_nearby_vehicle()
	if _nearby_vehicle and Input.is_action_just_pressed(&"interact"):
		enter_vehicle(_nearby_vehicle)


## Échelle d'un toit (J7 : l'hôpital) : au pied, on grimpe ; en haut, au
## bord, on redescend. Vrai si on est à l'une ou l'autre.
func _update_roof_ladder() -> bool:
	var below := Sea.ladder_near(global_position, LADDER_REACH)
	if not below.is_empty() and below.has("ground"):
		_nearby_vehicle = null
		_set_hint(CLIMB_HINT)
		if Input.is_action_just_pressed(&"interact"):
			climb_ladder(below)
		return true
	var above := roof_ladder_above(global_position)
	if not above.is_empty():
		_nearby_vehicle = null
		_set_hint(DESCEND_HINT)
		if Input.is_action_just_pressed(&"interact"):
			descend_ladder(above)
		return true
	return false


## L'échelle d'un toit dont elle (en `p`) est au sommet, ou vide.
static func roof_ladder_above(p: Vector3) -> Dictionary:
	for ladder in Sea.ladders:
		if not ladder.has("ground"):
			continue
		var top: Vector3 = ladder["position"]
		var landing := top - (ladder["out"] as Vector3) * 0.6
		if p.y > top.y - 0.5 and p.y < top.y + 1.0 and Vector2(p.x - landing.x, p.z - landing.z).length() < 1.3:
			return ladder
	return {}


## Redescend l'échelle d'un toit : elle passe le bord, descend, pied à terre.
func descend_ladder(ladder: Dictionary) -> void:
	var top: Vector3 = ladder["position"]
	var out: Vector3 = ladder["out"]
	var foot := top + out * 0.45
	_start_climb(PackedVector3Array([global_position, top + Vector3.UP * 0.15, Vector3(foot.x, top.y + 0.15, foot.z),
			Vector3(foot.x, float(ladder["ground"]) + 0.05, foot.z)]), -out)


## Face au vendeur, le menu d'achat s'ouvre (le HUD met le jeu en pause).
func open_shop(site: ShopSite) -> void:
	velocity = Vector3.ZERO
	var to_vendor := site.vendor.global_position - global_position
	model.rotation.y = atan2(-to_vendor.x, -to_vendor.z)
	# Essayage : dos à la caisse, la caméra a la place de la voir en pied.
	if site.shop.kind == ShopModel.CLOTHES:
		model.rotation.y += PI
	EventBus.shop_opened.emit(site)


func _on_shop_closed(ate: bool) -> void:
	if ate and vehicle == null and not _dead:
		_eat_time = 2.5


func _update_nearby_vehicle() -> void:
	var best: Vehicle = null
	var best_distance := ENTER_DISTANCE
	for node in get_tree().get_nodes_in_group(Vehicle.GROUP):
		var v := node as Vehicle
		if v == null or not _can_take(v):
			continue
		# Distance à la boîte de la carrosserie, dans le repère du véhicule.
		var local := v.global_transform.affine_inverse() * global_position
		var half := v.data.body_size * 0.5
		var closest := Vector3(clampf(local.x, -half.x, half.x), local.y, clampf(local.z, -half.z, half.z))
		var distance := Vector2(local.x - closest.x, local.z - closest.z).length()
		if distance < best_distance:
			best_distance = distance
			best = v
	_nearby_vehicle = best
	if best == null:
		_set_hint("")
	elif best.driver is TrafficCar:
		_set_hint("Braquer : %s" % best.data.display_name)
	elif best.has_meta(&"rental_price"):
		_set_hint(rental_hint(best))
	else:
		_set_hint("Voler : %s" % best.data.display_name)


## Libre, ou avec un conducteur qu'on peut sortir (voiture presque arrêtée).
## Pas un véhicule de décor ni une voiture en remorque.
func _can_take(v: Vehicle) -> bool:
	if v.exploded or not v.data.drivable or v.towed_by != null or v.has_meta(&"mission_locked"):
		return false
	if v.driver == null:
		return true
	return v.driver != self and v.driver.has_method(&"can_be_carjacked") and v.driver.call(&"can_be_carjacked")


func _set_hint(text: String) -> void:
	if text != _hint:
		_hint = text
		EventBus.interaction_hint_changed.emit(text)


func _animate(delta: float, on_floor: bool) -> void:
	# Au sommet du saut, la vitesse s'annule : elle reste en l'air.
	var airborne := not on_floor and (absf(velocity.y) > 1.5 or visual.get_target_pose() == CharacterVisual.Pose.JUMP)
	visual.set_axis(velocity.y / 6.0 if airborne else 0.0)
	var speed := Vector2(velocity.x, velocity.z).length()
	# Elle mange ce qu'elle vient d'acheter (on arrête si elle repart).
	_eat_time = 0.0 if speed > 0.8 or airborne else maxf(_eat_time - delta, 0.0)
	var upper := combat.upper_pose() as CharacterVisual.Pose
	if upper != CharacterVisual.Pose.NONE:
		_eat_time = 0.0
	var pose := CharacterVisual.Pose.NONE
	var blend := 7.0
	if airborne:
		pose = CharacterVisual.Pose.JUMP
		blend = 10.0
	elif upper != CharacterVisual.Pose.NONE:
		# Viser, frapper : vite, et directement (sans repasser par la marche).
		pose = upper
		blend = 14.0
	elif _eat_time > 0.0:
		pose = CharacterVisual.Pose.EAT
	# Attentes et salut (immobile), inclinaison dans les virages, foule.
	var yaw_rate := wrapf(model.rotation.y - _last_yaw, -PI, PI) / maxf(delta, 0.0001)
	_last_yaw = model.rotation.y
	var world := IslandWorld.current
	var walkers: Array = world.pedestrians.active() if is_instance_valid(world) and world.pedestrians else []
	var waiting := idle.update(delta, global_position, speed, yaw_rate, pose != CharacterVisual.Pose.NONE or not on_floor, walkers)
	if pose == CharacterVisual.Pose.NONE and waiting != CharacterVisual.Pose.NONE:
		pose = waiting
		blend = 3.0
		if not is_nan(idle.face_yaw):
			model.rotation.y = lerp_angle(model.rotation.y, idle.face_yaw, 1.0 - exp(-8.0 * delta))
	visual.set_body(idle.lean, idle.tuck)
	visual.set_pose(pose, false, airborne or upper != CharacterVisual.Pose.NONE)
	visual.blend_speed = blend
	visual.animate(delta, speed)
	_footsteps(on_floor and not airborne, speed)


# --- Nage (J7) ----------------------------------------------------------------------

func is_swimming() -> bool:
	return _swimming


## Sous l'eau (plongée) : on ne la voit plus.
func is_diving() -> bool:
	return _swimming and _dive_time > 0.0


## En train de monter une échelle ou de se hisser.
func is_climbing() -> bool:
	return not _climb.is_empty()


## Elle nage dès qu'il y a assez d'eau sous elle et qu'elle y est entrée
## (pas sur un ponton) ; elle reprend pied là où elle a pied.
func _update_swimming() -> void:
	if not Sea.active() or Interiors.inside:
		if _swimming:
			_stop_swimming()
		return
	var p := global_position
	if not _swimming and p.y > Sea.MAX_HEIGHT:
		return
	var surface := Sea.height_at(p.x, p.z)
	var depth := surface - Sea.floor_at(p.x, p.z)
	if _swimming:
		if depth < STAND_DEPTH or p.y > surface + 0.5:
			_stop_swimming()
	elif depth > SWIM_DEPTH and p.y < surface - 0.1 and (not is_on_floor() or p.y < surface - 0.5):
		_start_swimming()


func _start_swimming() -> void:
	_swimming = true
	_dive_time = 0.0
	_dive_cooldown = 0.0
	_eat_time = 0.0
	if velocity.y < -3.0:
		Sea.splash(global_position, clampf(-velocity.y / 6.0, 0.6, 2.0))
	velocity.y *= 0.3
	# Pas de blessure en tombant dans l'eau, même de haut.
	_fall_speed = 0.0
	_nearby_vehicle = null
	_nearby_shop = null
	_set_hint("")
	visual.set_pose(CharacterVisual.Pose.SWIM)
	visual.blend_speed = 6.0
	EventBus.player_swimming.emit(true)


func _stop_swimming() -> void:
	_set_swimming_off()
	visual.set_pose(CharacterVisual.Pose.NONE)
	visual.blend_speed = 5.0
	_set_hint("")


## Plus dans l'eau (sortie, échelle, réapparition) : le HUD le sait.
func _set_swimming_off() -> void:
	_dive_time = 0.0
	_current_warned = false
	if _swimming:
		_swimming = false
		EventBus.player_swimming.emit(false)


func _step_swim(delta: float) -> void:
	var p := global_position
	var surface := Sea.height_at(p.x, p.z)
	var bottom := Sea.floor_at(p.x, p.z)
	# Plongée : un instant sous l'eau, puis elle remonte.
	_dive_cooldown = maxf(_dive_cooldown - delta, 0.0)
	if _dive_time > 0.0:
		_dive_time -= delta
		if _dive_time <= 0.0:
			_dive_time = 0.0
			_dive_cooldown = DIVE_COOLDOWN
	elif Input.is_action_just_pressed(&"jump") and _dive_cooldown <= 0.0:
		_dive_time = DIVE_TIME
		Sea.splash(p, 0.5)
	var target_y := surface + SWIM_RISE
	if _dive_time > 0.0:
		target_y = maxf(surface - DIVE_DEPTH, bottom + 0.3)
	velocity.y = lerpf(velocity.y, clampf((target_y - p.y) * 4.0, -3.0, 3.0), 1.0 - exp(-6.0 * delta))

	var input := InputRouter.get_move_vector()
	var max_speed := SWIM_SPRINT if Input.is_action_pressed(&"sprint") else SWIM_SPEED
	var wish := camera_rig.get_yaw_basis() * Vector3(input.x, 0.0, input.y) * max_speed
	var drift := Sea.current_at(p.x, p.z)
	if drift.length_squared() > 0.25 and not _current_warned:
		_current_warned = true
		EventBus.toast_requested.emit(CURRENT_LINES[_rng.randi() % CURRENT_LINES.size()])
	elif drift == Vector3.ZERO:
		_current_warned = false
	var horizontal := Vector3(velocity.x, 0.0, velocity.z).move_toward(wish + drift, SWIM_ACCEL * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	move_and_slide()
	# Elle regarde là où elle nage (pas là où le courant l'emporte).
	if wish.length_squared() > 0.05:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-wish.x, -wish.z), 1.0 - exp(-6.0 * delta))
	# Immobile en surface : elle fait du surplace.
	var still := wish.length_squared() < 0.05 and _dive_time <= 0.0
	visual.set_pose(CharacterVisual.Pose.TREAD if still else CharacterVisual.Pose.SWIM)
	visual.blend_speed = 4.0
	visual.animate(delta, maxf(wish.length() * 0.5, 0.6))
	_check_vehicle_hits()
	if not is_down():
		_update_swim_interaction()


## Échelle à portée, sinon bord bas devant elle : bouton Action.
func _update_swim_interaction() -> void:
	if _dive_time > 0.0:
		_set_hint("")
		return
	var ladder := Sea.ladder_near(global_position, LADDER_REACH)
	if not ladder.is_empty():
		_set_hint("Monter à l'échelle")
		if Input.is_action_just_pressed(&"interact"):
			climb_ladder(ladder)
		return
	var boat := boat_near()
	if boat:
		_set_hint(boat_hint(boat, "Monter"))
		if Input.is_action_just_pressed(&"interact"):
			enter_vehicle(boat)
		return
	var ledge := find_ledge()
	if ledge != Vector3.INF:
		_set_hint("Se hisser")
		if Input.is_action_just_pressed(&"interact"):
			hoist(ledge)
		return
	_set_hint("")


## Un bateau qu'elle peut prendre, le long duquel elle nage (ou null) ;
## `reach` : en plus, depuis la barre de son bateau (sa demi-largeur).
func boat_near(reach := 0.0) -> Vehicle:
	var best: Vehicle = null
	var best_distance := ENTER_DISTANCE + 0.6 + reach
	for node in get_tree().get_nodes_in_group(Vehicle.GROUP):
		var b := node as Vehicle
		if b == null or b == vehicle or not (b is Boat or b is Seaplane) or not _can_take(b):
			continue
		var local := b.global_transform.affine_inverse() * global_position
		if absf(local.y) > 3.0:
			continue
		var half := b.data.body_size * 0.5
		var closest := Vector2(clampf(local.x, -half.x, half.x), clampf(local.z, -half.z, half.z))
		var distance := Vector2(local.x, local.z).distance_to(closest)
		if distance < best_distance:
			best_distance = distance
			best = b
	return best


## Ce qu'elle peut faire d'un bateau : le braquer (un patron à la barre), le
## louer, ou y monter (`verb` : « Monter », « Aborder »).
static func boat_hint(boat: Vehicle, verb: String) -> String:
	if boat.driver != null:
		return "Braquer : %s" % boat.data.display_name
	if boat.has_meta(&"rental_price"):
		return rental_hint(boat)
	return "%s : %s" % [verb, boat.data.display_name]


## D'un bateau à l'autre : elle lâche la barre du sien et saute à bord.
func board(other: Vehicle) -> void:
	var old := vehicle
	if old:
		vehicle = null
		_left_vehicle = old
		_left_time = 1.0
		old.set_driver(null)
		EventBus.vehicle_exited.emit(old)
	enter_vehicle(other)


## « Louer : Delfín 900 (40 $) », ou « Voler » quand elle n'a pas de quoi payer.
static func rental_hint(v: Vehicle) -> String:
	var price: int = v.get_meta(&"rental_price")
	if GameState.can_afford(price):
		return "Louer : %s (%d $)" % [v.data.display_name, price]
	return "Voler : %s" % v.data.display_name


## Un bord où se hisser juste devant elle (ponton, bateau, rocher bas), libre
## au-dessus ; Vector3.INF s'il n'y en a pas. Pas le sable : on y marche.
func find_ledge() -> Vector3:
	var p := global_position
	var surface := Sea.height_at(p.x, p.z)
	var ahead := p + facing() * HOIST_REACH
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(Vector3(ahead.x, surface + HOIST_HEIGHT + 0.4, ahead.z),
			Vector3(ahead.x, surface - 0.4, ahead.z), 1)
	query.exclude = [get_rid()]
	var hit := space.intersect_ray(query)
	if hit.is_empty() or hit["collider"] is IslandBuilder.TerrainBody or (hit["normal"] as Vector3).y < 0.7:
		return Vector3.INF
	var top: Vector3 = hit["position"]
	if top.y - surface > HOIST_HEIGHT:
		return Vector3.INF
	var shape := PhysicsShapeQueryParameters3D.new()
	shape.shape = _collision.shape
	shape.collision_mask = collision_mask
	shape.exclude = [get_rid()]
	shape.transform = Transform3D(Basis.IDENTITY, top + _collision.position + Vector3.UP * 0.08)
	if not space.intersect_shape(shape, 1).is_empty():
		return Vector3.INF
	return top


## Se hisse sur le bord `top` : elle monte au-dessus, puis avance dessus.
func hoist(top: Vector3) -> void:
	var p := global_position
	_start_climb(PackedVector3Array([p, Vector3(p.x, top.y + 0.15, p.z), top + Vector3.UP * 0.05]), top - p)


## Monte l'échelle `ladder` (Sea.ladder_near) : elle s'y accroche, grimpe,
## puis passe le bord.
func climb_ladder(ladder: Dictionary) -> void:
	var top: Vector3 = ladder["position"]
	var out: Vector3 = ladder["out"]
	var p := global_position
	var foot := top + out * 0.45
	foot.y = p.y
	_start_climb(PackedVector3Array([p, foot, Vector3(foot.x, top.y + 0.15, foot.z), top - out * 0.9 + Vector3.UP * 0.05]), -out)


func _start_climb(path: PackedVector3Array, toward: Vector3) -> void:
	_set_swimming_off()
	_climb = path
	_climb_done = 0.0
	velocity = Vector3.ZERO
	toward.y = 0.0
	if toward.length_squared() > 0.001:
		model.rotation.y = atan2(-toward.x, -toward.z)
	_collision.set_deferred(&"disabled", true)
	_set_hint("")
	visual.set_pose(CharacterVisual.Pose.CLIMB)
	visual.blend_speed = 10.0


func _step_climb(delta: float) -> void:
	_climb_done += CLIMB_SPEED * delta
	var left := _climb_done
	var at := _climb[_climb.size() - 1]
	var finished := true
	for i in range(1, _climb.size()):
		var length := _climb[i - 1].distance_to(_climb[i])
		if left <= length:
			at = _climb[i - 1].lerp(_climb[i], left / maxf(length, 0.001))
			finished = false
			break
		left -= length
	global_position = at
	velocity = Vector3.ZERO
	visual.animate(delta, 1.2)
	if finished:
		_climb = PackedVector3Array()
		_collision.set_deferred(&"disabled", false)
		visual.set_pose(CharacterVisual.Pose.NONE)
		visual.blend_speed = 6.0
		_fall_speed = 0.0


# --- Blessures -------------------------------------------------------------------

## Blesse l'héroïne ; à zéro, elle meurt (et se réveille à l'hôpital).
func hurt(amount: float, cause: String) -> void:
	if _dead or _arrest_time > 0.0 or amount <= 0.0:
		return
	var killed := GameState.damage(GameState.absorb(amount))
	EventBus.player_hurt.emit(amount, cause)
	visual.flinch()
	if killed:
		_die(cause)


## Renversée : elle part avec `push` (m/s), puis reste au sol `seconds`.
func knock_down(push: Vector3, seconds: float) -> void:
	if vehicle:
		return
	velocity = push
	_down_time = maxf(_down_time, seconds)
	_eat_time = 0.0
	visual.blend_speed = 10.0
	_nearby_vehicle = null
	_nearby_shop = null
	_set_hint("")


## À terre, morte ou menottée : elle ne fait plus rien.
func is_down() -> bool:
	return _down_time > 0.0 or _dead or _arrest_time > 0.0


func is_arrested() -> bool:
	return _arrest_time > 0.0


## La police lui passe les menottes : mains en l'air quelques secondes, puis
## sortie du commissariat (amende, armes confisquées).
func arrest() -> void:
	# Pas dans l'eau ni sur l'échelle : les menottes attendront le quai.
	if _dead or _arrest_time > 0.0 or _swimming or not _climb.is_empty():
		return
	if vehicle:
		exit_vehicle()
	_arrest_time = ARREST_TIME
	_down_time = 0.0
	_eat_time = 0.0
	velocity.x = 0.0
	velocity.z = 0.0
	visual.set_pose(CharacterVisual.Pose.HANDS_UP)
	visual.blend_speed = 8.0
	_nearby_vehicle = null
	_nearby_shop = null
	_set_hint("")
	EventBus.player_arrested.emit()


func _step_arrested(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	if not is_on_floor():
		velocity.y -= _gravity * delta
	move_and_slide()
	visual.set_pose(CharacterVisual.Pose.HANDS_UP)
	visual.animate(delta, 0.0)
	_arrest_time -= delta
	if _arrest_time > 0.0:
		return
	_arrest_time = 0.0
	var fine := GameState.arrest()
	respawn_at(_or_home(station_transform))
	EventBus.toast_requested.emit(ARREST_MESSAGES[_rng.randi() % ARREST_MESSAGES.size()] % fine)


## Un lieu de réapparition, ou la planque s'il n'y en a pas.
func _or_home(xform: Transform3D) -> Transform3D:
	return spawn_transform if xform.origin == Vector3.INF else xform


func is_dead() -> bool:
	return _dead


func _die(cause: String) -> void:
	_dead = true
	if vehicle:
		exit_vehicle()
	_down_time = DEATH_TIME
	_set_hint("")
	EventBus.player_died.emit(cause)


## Au sol : elle glisse, s'arrête, reste allongée, puis se relève (ou se réveille
## à l'hôpital si elle est morte).
func _step_down(delta: float) -> void:
	var on_floor := is_on_floor()
	var p := global_position
	if Sea.active() and not Interiors.inside and Sea.depth_at(p.x, p.z) > SWIM_DEPTH and p.y < Sea.height_at(p.x, p.z) + 0.2:
		# À l'eau : elle flotte (sur le dos), l'élan s'amortit vite.
		var float_y := Sea.height_at(p.x, p.z) - 0.1
		velocity.y = lerpf(velocity.y, clampf((float_y - p.y) * 3.0, -3.0, 3.0), 1.0 - exp(-5.0 * delta))
		var drift := Vector3(velocity.x, 0.0, velocity.z).move_toward(Vector3.ZERO, 6.0 * delta)
		velocity.x = drift.x
		velocity.z = drift.z
		_fall_speed = 0.0
		if not _swimming:
			_swimming = true
			EventBus.player_swimming.emit(true)
		on_floor = true
	elif on_floor:
		var flat := Vector3(velocity.x, 0.0, velocity.z).move_toward(Vector3.ZERO, 14.0 * delta)
		velocity.x = flat.x
		velocity.z = flat.z
	else:
		velocity.y -= _gravity * delta
	move_and_slide()
	# En l'air, le temps passe moins vite (elle ne se relève pas en vol).
	_down_time -= delta * (1.0 if on_floor else 0.3)
	visual.set_pose(CharacterVisual.Pose.LIE if on_floor else CharacterVisual.Pose.FLAIL, false, true)
	visual.animate(delta, 0.0)
	if global_position.y < fall_limit and not Interiors.inside:
		_down_time = 0.0
	if _down_time > 0.0:
		return
	if _dead:
		_revive()
	else:
		_down_time = 0.0
		visual.set_pose(CharacterVisual.Pose.NONE)
		visual.blend_speed = 4.0


func _revive() -> void:
	var lost := GameState.revive()
	respawn_at(_or_home(hospital_transform))
	if lost > 0:
		EventBus.toast_requested.emit(REVIVE_MESSAGES[_rng.randi() % REVIVE_MESSAGES.size()] % lost)
	else:
		EventBus.toast_requested.emit("Réveil à l'hôpital. Pas un sou sur toi : on t'a soignée à l'aspirine.")


func _land(speed: float) -> void:
	if speed > 2.5:
		visual.land((speed - 1.0) / 8.0)
	if speed <= SAFE_FALL_SPEED:
		return
	if speed > SAFE_FALL_SPEED + 4.0:
		knock_down(Vector3(velocity.x, 0.0, velocity.z) * 0.3, 1.2)
	hurt((speed - SAFE_FALL_SPEED) * 6.0, "Chute mortelle")


## Une voiture qui fonce sur elle la renverse (comme les passants).
func _check_vehicle_hits() -> void:
	if _hit_cooldown > 0.0:
		return
	for node in get_tree().get_nodes_in_group(Vehicle.GROUP):
		var v := node as Vehicle
		if v == null or (v == _left_vehicle and _left_time > 0.0):
			continue
		var vel := vehicle_velocity(v)
		var speed := vel.length()
		if speed < HIT_SPEED:
			continue
		var to_me := global_position - v.global_position
		if to_me.length_squared() > 64.0 or absf(to_me.y) > 2.5:
			continue
		var local := v.global_transform.affine_inverse() * global_position
		var half := v.data.body_size * 0.5
		if absf(local.x) > half.x + 0.45 or absf(local.z) > half.z + 0.45:
			continue
		to_me.y = 0.0
		# Devant la voiture (dans le sens où elle roule), pas en train de la frôler.
		if to_me.normalized().dot(vel / speed) < 0.35:
			continue
		_hit_by(v, vel, speed)
		return


func _hit_by(v: Vehicle, vel: Vector3, speed: float) -> void:
	_hit_cooldown = 1.0
	if not v.on_rails:
		v.apply_central_impulse(-vel / speed * minf(speed, 20.0) * 50.0)
	EventBus.stimulus_emitted.emit(&"accident", global_position, 25.0, v)
	knock_down(vel * 0.75 + Vector3.UP * (2.0 + speed * 0.2), 1.4 + speed * 0.05)
	hurt(clampf((speed - HIT_SPEED) * 4.5, 5.0, 150.0), "Renversée par : %s" % v.data.display_name)


## Vitesse d'un véhicule, qu'il soit physique ou sur les rails de la circulation.
static func vehicle_velocity(v: Vehicle) -> Vector3:
	if v.on_rails:
		return -v.global_basis.z * v.speed
	return v.linear_velocity


func _turn_model(delta: float) -> void:
	# En visant ou en frappant : face à la cible.
	var aim := combat.facing_yaw()
	if not is_nan(aim):
		model.rotation.y = lerp_angle(model.rotation.y, aim, 1.0 - exp(-22.0 * delta))
		return
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	if flat.length_squared() < 0.05:
		return
	# Le « devant » du modèle est l'axe -Z.
	var angle := atan2(-flat.x, -flat.z)
	model.rotation.y = lerp_angle(model.rotation.y, angle, 1.0 - exp(-turn_sharpness * delta))


func _push_bodies() -> void:
	var speed_factor := Vector2(velocity.x, velocity.z).length() / run_speed
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		var body := collision.get_collider() as RigidBody3D
		if body == null:
			continue
		var push := -collision.get_normal()
		push.y = 0.0
		if push.length_squared() < 0.001:
			continue
		body.apply_impulse(push.normalized() * push_force * speed_factor,
				collision.get_position() - body.global_position)


# --- Sacs de butin (J8) -------------------------------------------------------------

## Ce que les sacs lui laissent de sa vitesse à pied.
func load_factor() -> float:
	return maxf(1.0 - BAG_SLOW * loot_bags, 0.5)


## `count` sacs de billets sur le dos (0 : plus rien). Dessinés sur le modèle.
func set_loot_bags(count: int) -> void:
	loot_bags = maxi(count, 0)
	while _bag_nodes.size() < loot_bags:
		var bag := MeshInstance3D.new()
		bag.name = "Sac%d" % _bag_nodes.size()
		bag.mesh = bag_mesh()
		bag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var i := _bag_nodes.size()
		# Sur le dos, les uns sur les autres ; un en bandoulière au-delà.
		bag.position = Vector3(0.18 * (i % 2 * 2 - 1) * (1 if i > 0 else 0), 1.05 + 0.18 * (i / 2), 0.22)
		model.add_child(bag)
		_bag_nodes.append(bag)
	for i in _bag_nodes.size():
		_bag_nodes[i].visible = i < loot_bags


## Sac de toile vert kaki marqué « $ » (partagé, aussi posé dans la chambre forte).
static func bag_mesh() -> ArrayMesh:
	if _bag_mesh:
		return _bag_mesh
	var kit := MeshKit.new()
	var canvas := Color(0.42, 0.45, 0.3)
	kit.add_box(Vector3(0.36, 0.3, 0.26), Transform3D(Basis.IDENTITY, Vector3(0, 0.15, 0)), canvas)
	kit.add_box(Vector3(0.18, 0.08, 0.16), Transform3D(Basis.IDENTITY, Vector3(0, 0.33, 0)), canvas.darkened(0.2))
	kit.add_box(Vector3(0.12, 0.14, 0.01), Transform3D(Basis.IDENTITY, Vector3(0, 0.16, 0.135)), Color(0.95, 0.85, 0.3))
	_bag_mesh = kit.commit(MeshKit.vertex_color_material())
	return _bag_mesh


## Le plateau de la serveuse, dans la main gauche levée (Acte 4, 4/6).
func set_tray(on: bool) -> void:
	if on and _tray == null:
		_tray = MeshInstance3D.new()
		_tray.name = "Plateau"
		_tray.mesh = tray_mesh()
		_tray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_tray.position = Vector3(-0.42, 1.12, -0.36)
		model.add_child(_tray)
	if _tray:
		_tray.visible = on


## Plateau d'argent, quatre coupes et une crevette.
static func tray_mesh() -> ArrayMesh:
	if _tray_mesh:
		return _tray_mesh
	var kit := MeshKit.new()
	var silver := Color(0.82, 0.84, 0.88)
	kit.add_cylinder(0.2, 0.17, 0.02, 14, Transform3D(Basis.IDENTITY, Vector3.ZERO), silver)
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		var at := Vector3(cos(a) * 0.1, 0.0, sin(a) * 0.1)
		kit.add_cylinder(0.022, 0.022, 0.008, 6, Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.015), silver.lightened(0.3))
		kit.add_cylinder(0.005, 0.005, 0.07, 4, Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.05), silver.lightened(0.3))
		kit.add_cylinder(0.024, 0.01, 0.07, 6, Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.12), Color(0.98, 0.85, 0.45))
	kit.add_box(Vector3(0.05, 0.025, 0.025), Transform3D(Basis(Vector3.UP, 0.6), Vector3(0, 0.022, 0)), Color(1.0, 0.5, 0.4))
	_tray_mesh = kit.commit(MeshKit.vertex_color_material())
	return _tray_mesh


# --- Bruits de pas et portières (J9) --------------------------------------------------

## Un pas à chaque demi-foulée de l'animation, sur un sol dur ou mou.
func _footsteps(grounded: bool, speed: float) -> void:
	# Le talon se pose à un quart et à trois quarts du cycle.
	var half := int(fposmod(visual.phase - PI * 0.5, TAU) / PI)
	if half == _step_half:
		return
	_step_half = half
	if not grounded or speed < 0.8 or _swimming or vehicle != null:
		return
	steps += 1
	foley.stop()
	foley.stream = SoundKit.get_sound(&"pas_dur" if hard_ground() else &"pas_mou")
	foley.volume_db = -16.0 + minf(speed / run_speed, 1.6) * 5.0
	foley.pitch_scale = randf_range(0.9, 1.1)
	foley.play()


## Sol dur sous ses pieds : route, trottoir, béton, plancher, bois ; ou en ville.
func hard_ground() -> bool:
	var world := IslandWorld.current
	if not is_instance_valid(world) or world.map == null:
		return true
	var p := global_position
	if not is_nan(world.map.building_floor_at(p.x, p.z)):
		return true
	var surface := world.map.surface_at(p.x, p.z)
	if surface in [Surfaces.Type.ASPHALT, Surfaces.Type.CONCRETE, Surfaces.Type.WOOD]:
		return true
	var zone := world.map.zone_at(p.x, p.z)
	return zone != null and zone.pedestrian_density >= 1.0 and surface != Surfaces.Type.SAND


## Portière d'une voiture fermée (pas d'une moto, d'un bateau ou d'un jet-ski).
func _door_sound(car: Vehicle, id: StringName) -> void:
	if car == null or car.data == null or car.data.is_open():
		return
	foley.stop()
	foley.stream = SoundKit.get_sound(id)
	foley.volume_db = -6.0
	foley.pitch_scale = randf_range(0.95, 1.05)
	foley.play()
