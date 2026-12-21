extends TestSuite
## Les Affaires (4/6) : son équipe. Recruter un de ses gars en rose (deux au
## plus), il la suit, monte et descend de sa voiture, tire sur une bande
## hostile et jamais sur un passant, prend des balles à sa place, « Reste ici
## / Suis-moi », perdu quand il meurt, l'équipe rentre quand elle meurt.

const IslandTests := preload("res://tests/unit/test_island.gd")

var _world: IslandWorld
var _toasts: Array[String] = []


func cleanup() -> void:
	if _world and is_instance_valid(_world):
		_world.free()
	_world = null
	if EventBus.toast_requested.is_connected(_on_toast):
		EventBus.toast_requested.disconnect(_on_toast)
	_toasts.clear()
	GameState.new_game()
	super()


func _on_toast(text: String) -> void:
	_toasts.append(text)


## Un monde réduit, elle sur un trottoir du ghetto, son équipe.
func _setup() -> Squad:
	GameState.new_game()
	var map := IslandTests._map()
	_world = IslandWorld.new()
	_world.map = map
	_world.player = (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	add_node(_world.player)
	var at := _street_spot()
	# Un sol plat sous elle (le monde réduit n'a pas de collisions de terrain).
	var floor := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	floor.add_child(shape)
	floor.position = at - Vector3(0, 0.5, 0)
	add_node(floor)
	_world.player.global_position = at + Vector3.UP * 0.1
	var squad := Squad.new()
	squad.map = map
	add_node(squad)
	EventBus.toast_requested.connect(_on_toast)
	return squad


## Une place de trottoir dans Chez Chucho (rue droite autour).
func _street_spot() -> Vector3:
	var turf := Turf.new()
	turf.setup(IslandTests._map())
	var at: Vector3 = turf.posts[0]
	turf.free()
	return at


func _look() -> CharacterLook:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	return Turf.crew_look(CharacterLook.random(&"ghetto", rng))


func test_seats_by_vehicle() -> void:
	assert_eq(Squad.seats(load("res://data/vehicles/sedanita.tres")), 2, "berline : deux places")
	assert_eq(Squad.seats(load("res://data/vehicles/rayo_250.tres")), 0, "moto : aucune")
	assert_eq(Squad.seats(load("res://data/vehicles/pulga_playera.tres")), 1, "voiture ouverte : une")


func test_follows_her() -> void:
	var squad := _setup()
	var her := _world.player.global_position
	var f := squad.add_mate(_look(), her + Vector3(3, 0, 0))
	assert_eq(squad.size(), 1)
	assert_true(f.is_in_group(Combat.TARGET_GROUP), "une cible (on peut le blesser)")
	assert_false(f.is_threat(), "pas une menace")
	_world.player.global_position = her + Vector3(0, 0, 14)
	await physics_frames(150)
	var p := _world.player.global_position
	var d := Vector2(f.global_position.x - p.x, f.global_position.z - p.z).length()
	assert_true(d < 5.0, "il l'a rattrapée (%.1f m)" % d)


func test_two_at_most() -> void:
	var squad := _setup()
	squad.add_mate(_look(), _world.player.global_position + Vector3(2, 0, 0))
	assert_false(squad.is_full())
	var second := squad.add_mate(_look(), _world.player.global_position + Vector3(-2, 0, 0))
	assert_true(squad.is_full(), "deux au plus")
	assert_eq(second.slot, 1, "de l'autre côté")
	assert_true(second.mate_name != squad.followers()[0].mate_name, "deux prénoms")


func test_recruit_pink_pedestrian() -> void:
	var squad := _setup()
	var peds := Pedestrians.new()
	peds.map = IslandTests._map()
	add_node(peds)
	peds.process_mode = Node.PROCESS_MODE_DISABLED
	squad.pedestrians = peds
	var at := _world.player.global_position + Vector3(1.2, 0, 0)
	var ped := peds.spawn_fleeing(_look(), at, 0.0, at + Vector3(50, 0, 0), false)
	assert_true(squad.recruit_candidate(_world.player.global_position) == null, "un passant ordinaire : non")
	ped.her_crew = true
	assert_true(squad.recruit_candidate(_world.player.global_position) == ped, "un de ses gars en rose")
	var f := squad.recruit(ped)
	assert_true(f != null and squad.size() == 1, "il la suit")
	assert_false(peds.active().has(ped), "le passant laisse la place")
	assert_eq(f.visual.look.colors[CharacterLook.Slot.TOP], Turf.PINK_TOP, "même blouson")
	assert_false(_toasts.is_empty(), "il le dit")


func test_stay_and_follow() -> void:
	var squad := _setup()
	var her := _world.player.global_position
	var f := squad.add_mate(_look(), her + Vector3(1.0, 0, 0))
	assert_eq(squad.mate_near(her), f)
	assert_eq(squad.toggle_hint(), "Reste ici")
	squad.toggle()
	assert_true(f.waiting)
	assert_eq(squad.toggle_hint(), "Suis-moi")
	var post := f.global_position
	_world.player.global_position = her + Vector3(0, 0, 14)
	await physics_frames(60)
	assert_true(f.global_position.distance_to(post) < 1.0, "il garde son coin")
	squad.toggle()
	assert_false(f.waiting, "il suit de nouveau")


func test_rides_with_her() -> void:
	var squad := _setup()
	var her := _world.player.global_position
	var v := Vehicle.create(load("res://data/vehicles/sedanita.tres"))
	v.transform = Transform3D(Basis.IDENTITY, her + Vector3(0, 0.6, -4))
	add_node(v)
	var a := squad.add_mate(_look(), her + Vector3(2, 0, 0))
	var b := squad.add_mate(_look(), her + Vector3(-2, 0, 0))
	await physics_frames(10)
	_world.player.enter_vehicle(v)
	await physics_frames(200)
	assert_true(a.seated() and b.seated(), "ils sont montés (%s, %s)" % [a.seated(), b.seated()])
	assert_true(a.seat != b.seat, "chacun sa place")
	assert_true(a.visual.get_parent() == v.seat_parent(), "assis dans la voiture")
	assert_false(a.is_target_valid(), "pas une cible assis")
	_world.player.exit_vehicle()
	await physics_frames(3)
	assert_false(a.seated() or b.seated(), "ils descendent avec elle")
	assert_true(a.visual.get_parent() == a, "à pied")
	assert_true(a.global_position.distance_to(v.global_position) < 4.0, "à côté de la portière")


func test_no_room_on_a_bike() -> void:
	var squad := _setup()
	var her := _world.player.global_position
	var v := Vehicle.create(load("res://data/vehicles/rayo_250.tres"))
	v.transform = Transform3D(Basis.IDENTITY, her + Vector3(0, 0.6, -3))
	add_node(v)
	var a := squad.add_mate(_look(), her + Vector3(2, 0, 0))
	_world.player.enter_vehicle(v)
	await physics_frames(60)
	assert_false(a.seated(), "pas de place sur une moto : il attend")


## Une bande hostile : il tire dessus. Un passant : jamais.
func test_shoots_enemies_not_passers_by() -> void:
	var squad := _setup()
	var her := _world.player.global_position
	var f := squad.add_mate(_look(), her + Vector3(1.5, 0, 0))
	var peds := Pedestrians.new()
	peds.map = IslandTests._map()
	add_node(peds)
	peds.process_mode = Node.PROCESS_MODE_DISABLED
	var ped := peds.spawn_fleeing(_look(), her + Vector3(6, 0, 0), 0.0, her + Vector3(60, 0, 0), false)
	squad._pick_targets()
	assert_true(f.target == null, "un passant n'est pas une cible")
	var crew := GangCrew.create(null)
	crew.map = IslandTests._map()
	add_node(crew)
	crew.spawn(her + Vector3(0, 0, 12), 2)
	squad._pick_targets()
	assert_true(f.target == null, "une bande calme : on ne tire pas")
	crew.provoke()
	crew.aggro_range = 0.0
	var health := 0.0
	for g in crew.members:
		health += g.health
	squad._pick_targets()
	assert_true(f.target != null and f.target is Gangster, "une bande hostile : il vise")
	for i in 40:
		f.shot_cd = 0.0
		f.target = crew.members[0] if crew.members[0].alive else crew.members[-1]
		squad.shoot(f, f.target)
	var after := 0.0
	for g in crew.members:
		after += maxf(g.health, 0.0)
	assert_true(after < health, "il les touche")
	assert_true(ped.alive and ped.health > 30.0, "le passant n'a rien")


func test_takes_bullets_for_her() -> void:
	var squad := _setup()
	var her := _world.player.global_position
	var f := squad.add_mate(_look(), her + Vector3(0, 0, 4))
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	var decoys := 0
	for i in 100:
		if squad.decoy_for(her + Vector3(0, 0, 10), 10.0, rng) == f:
			decoys += 1
	assert_between(decoys, 35, 65, "une fois sur deux, plus près qu'elle (%d)" % decoys)
	var far := 0
	for i in 50:
		if squad.decoy_for(her + Vector3(0, 0, -10), 10.0, rng) != null:
			far += 1
	assert_eq(far, 0, "plus loin qu'elle : jamais lui")


func test_dies_and_is_lost() -> void:
	var squad := _setup()
	var f := squad.add_mate(_look(), _world.player.global_position + Vector3(2, 0, 0))
	var name := f.mate_name
	f.take_hit(1000.0, f.global_position + Vector3(0, 0, 3), Vector3(0, 0, -1), null)
	assert_eq(squad.size(), 0, "perdu")
	assert_true(_toasts.any(func(t: String) -> bool: return t.contains(name)), "on le pleure")
	await physics_frames(5)
	assert_false(squad.is_full())


func test_squad_goes_home_when_she_dies() -> void:
	var squad := _setup()
	squad.add_mate(_look(), _world.player.global_position + Vector3(2, 0, 0))
	EventBus.player_died.emit("test")
	assert_eq(squad.size(), 0, "ils rentrent au quartier")


func test_combat_never_auto_aims_mates() -> void:
	var squad := _setup()
	var f := squad.add_mate(_look(), _world.player.global_position + Vector3(0, 0, -3))
	var combat := _world.player.combat
	assert_false(combat._can_aim_at(f), "jamais visé d'office")
