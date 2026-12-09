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

## Distance maximale à la carrosserie pour monter dans un véhicule.
const ENTER_DISTANCE := 2.0
## Invite pendant un braquage (le bouton Action devient « Crier »).
const SHOUT_HINT := "Crier : « Le fric, vite ! »"

@export var run_speed := 5.5
@export var sprint_speed := 8.5
@export var ground_acceleration := 35.0
@export var ground_deceleration := 45.0
@export var air_acceleration := 8.0
@export var jump_velocity := 6.2
## Part de la vitesse verticale gardée si on lâche le saut tôt (petit saut).
@export var jump_cut := 0.5
@export var turn_sharpness := 14.0
@export var coyote_time := 0.12
@export var jump_buffer_time := 0.15
## Force avec laquelle on pousse les objets dynamiques (caisses...).
@export var push_force := 2.5
## En dessous de cette altitude, on réapparaît.
@export var fall_limit := -40.0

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
var vehicle: Vehicle = null

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _coyote := 0.0
var _jump_buffer := 0.0
var _nearby_vehicle: Vehicle = null
var _nearby_shop: ShopSite = null
var _hint := ""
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
var _rng := RandomNumberGenerator.new()

@onready var model: Node3D = $Model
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
	visual.setup(CharacterLook.marisol(), CharacterModel.PLAYER_ROW)
	combat = Combat.new()
	combat.name = "Combat"
	add_child(combat)
	combat.setup(self)
	spawn_transform = global_transform
	_rng.randomize()
	EventBus.respawn_requested.connect(respawn)
	EventBus.shop_closed.connect(_on_shop_closed)
	EventBus.player_spawned.emit(self)


func _physics_process(delta: float) -> void:
	if vehicle:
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

	if global_position.y < fall_limit:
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
	# Quelqu'un au volant : on le sort (sans ménagement).
	var npc := target.driver as TrafficCar
	if npc:
		npc.carjacked(self)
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


func exit_vehicle() -> void:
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
	EventBus.vehicle_exited.emit(target)


func _drive() -> void:
	vehicle.input_throttle = InputRouter.get_throttle()
	vehicle.input_brake = InputRouter.get_brake()
	vehicle.input_steer = InputRouter.get_steer()
	vehicle.input_handbrake = InputRouter.is_handbrake()
	global_position = vehicle.global_position
	var workshop := Workshop.current
	var at_workshop := workshop != null and workshop.in_bay(vehicle)
	if vehicle.tow:
		_update_tow(vehicle.tow)
	elif at_workshop:
		_set_hint(Workshop.HINT)
	elif _hint == Workshop.HINT:
		_set_hint("")
	if Input.is_action_just_pressed(&"interact"):
		if at_workshop:
			velocity = Vector3.ZERO
			EventBus.workshop_opened.emit(workshop, vehicle)
		else:
			exit_vehicle()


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
		EventBus.toast_requested.emit(THROWN_MESSAGES[_rng.randi() % THROWN_MESSAGES.size()])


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
func _find_exit_position(target: Vehicle) -> Vector3:
	var data := target.data
	var side := data.body_size.x * 0.5 + 0.7
	var ends := data.body_size.z * 0.5 + 0.8
	var candidates: Array[Vector3] = [
		Vector3(-side, 0, -0.3), Vector3(side, 0, -0.3),
		Vector3(0, 0, ends), Vector3(0, 0, -ends),
	]
	var space := get_world_3d().direct_space_state
	var shape := PhysicsShapeQueryParameters3D.new()
	shape.shape = _collision.shape
	shape.collision_mask = collision_mask
	shape.exclude = [get_rid()]
	for offset in candidates:
		var point := target.global_transform * offset
		var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(
				point + Vector3.UP * 2.0, point + Vector3.DOWN * 3.0, 1))
		if not ground.is_empty():
			point = ground["position"]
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
	var hideout := Hideout.current
	if hideout and hideout.is_near(global_position):
		_nearby_vehicle = null
		_set_hint(Hideout.HINT)
		if Input.is_action_just_pressed(&"interact"):
			hideout.sleep()
		return
	_update_nearby_vehicle()
	if _nearby_vehicle and Input.is_action_just_pressed(&"interact"):
		enter_vehicle(_nearby_vehicle)


## Face au vendeur, le menu d'achat s'ouvre (le HUD met le jeu en pause).
func open_shop(site: ShopSite) -> void:
	velocity = Vector3.ZERO
	var to_vendor := site.vendor.global_position - global_position
	model.rotation.y = atan2(-to_vendor.x, -to_vendor.z)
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
	else:
		_set_hint("Voler : %s" % best.data.display_name)


## Libre, ou avec un conducteur qu'on peut sortir (voiture presque arrêtée).
## Pas un véhicule de décor ni une voiture en remorque.
func _can_take(v: Vehicle) -> bool:
	if not v.data.drivable or v.towed_by != null or v.has_meta(&"mission_locked"):
		return false
	if v.driver == null:
		return true
	var npc := v.driver as TrafficCar
	return npc != null and npc.can_be_carjacked()


func _set_hint(text: String) -> void:
	if text != _hint:
		_hint = text
		EventBus.interaction_hint_changed.emit(text)


func _animate(delta: float, on_floor: bool) -> void:
	var airborne := not on_floor and absf(velocity.y) > 1.5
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
	elif upper != CharacterVisual.Pose.NONE:
		# Viser, frapper : vite, et directement (sans repasser par la marche).
		pose = upper
		blend = 14.0
	elif _eat_time > 0.0:
		pose = CharacterVisual.Pose.EAT
	visual.set_pose(pose, false, airborne or upper != CharacterVisual.Pose.NONE)
	visual.blend_speed = blend
	visual.animate(delta, speed)


# --- Blessures -------------------------------------------------------------------

## Blesse l'héroïne ; à zéro, elle meurt (et se réveille à l'hôpital).
func hurt(amount: float, cause: String) -> void:
	if _dead or _arrest_time > 0.0 or amount <= 0.0:
		return
	var killed := GameState.damage(amount)
	EventBus.player_hurt.emit(amount, cause)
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
	if _dead or _arrest_time > 0.0:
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
	if on_floor:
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
	if global_position.y < fall_limit:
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
