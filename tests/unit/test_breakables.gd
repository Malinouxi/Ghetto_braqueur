extends TestSuite
## La casse (Ville dense, 5/5) : lampadaires et feux pliés en voiture, cabines
## renversées, bouches d'incendie en geyser, vitrines et vitres qui éclatent,
## et tout qui se répare loin de l'héroïne.

const SEDAN := "res://data/vehicles/sedanita.tres"
const ShopTests := preload("res://tests/unit/test_shops.gd")

var _far := Vector3(5000, 0, 5000)


func test_lamppost_bends_when_hit_fast() -> void:
	_ground()
	var b := _breakables()
	var post := _prop(b, &"lampadaire", Vector3(0, 0, -25))
	var car := await _launch(Vector3.ZERO, 14.0)
	var passed := false
	for i in 4 * 60:
		await tree.physics_frame
		if car.global_position.z < -30.0:
			passed = true
			break
	assert_true(post.broken, "lampadaire plié")
	assert_true(passed, "la voiture passe à travers (la collision est coupée à temps)")
	assert_true(car.linear_velocity.length() > 6.0, "en perdant un peu de vitesse seulement")
	assert_true(post.wreck != null, "une épave à sa place")
	assert_true(_ray_blocked(Vector3(-2, 2, -25), Vector3(2, 2, -25)) == false, "plus de collision")
	# Loin de l'héroïne, il est réparé.
	b.tracked = func() -> Vector3: return Vector3(0, 0, -25) + Vector3(Breakables.RESTORE_DISTANCE - 20.0, 0, 0)
	b._restore_far()
	assert_true(post.broken, "pas réparé sous son nez")
	b.tracked = func() -> Vector3: return _far
	b._restore_far()
	await physics_frames(2)
	assert_false(post.broken, "réparé de loin")
	assert_true(post.wreck == null, "plus d'épave")
	assert_true(_ray_blocked(Vector3(-2, 2, -25), Vector3(2, 2, -25)), "la collision revient")


func test_lamppost_stops_a_slow_car() -> void:
	_ground()
	var b := _breakables()
	var post := _prop(b, &"lampadaire", Vector3(0, 0, -12))
	var car := await _launch(Vector3.ZERO, 4.0)
	await physics_frames(4 * 60)
	assert_false(post.broken, "à 15 km/h, on cogne sans plier")
	assert_true(car.global_position.z > -12.0, "la voiture reste devant")


func test_booth_needs_a_strong_hit_and_stops_working() -> void:
	_ground()
	var b := _breakables()
	var booth := _prop(b, &"cabine", Vector3(0, 0, -15))
	booth.point = 7
	await _launch(Vector3.ZERO, 7.0)
	await physics_frames(3 * 60)
	assert_false(booth.broken, "à 25 km/h, une cabine tient le coup")
	assert_false(Breakables.point_broken(7), "on peut encore y appeler")
	cleanup()
	_ground()
	b = _breakables()
	booth = _prop(b, &"cabine", Vector3(0, 0, -15))
	booth.point = 7
	await _launch(Vector3.ZERO, 14.0)
	await physics_frames(2 * 60)
	assert_true(booth.broken, "à 50 km/h, elle est renversée")
	assert_true(Breakables.point_broken(7), "plus d'appel à la police de là")
	b.restore_piece(booth)
	assert_false(Breakables.point_broken(7), "réparée, elle resert")


func test_hydrant_geyser_lifts_a_car() -> void:
	_ground()
	var b := _breakables()
	var hydrant := _prop(b, &"bouche_incendie", Vector3(0, 0, -10))
	var car := await _launch(Vector3.ZERO, 5.0)
	for i in 3 * 60:
		await tree.physics_frame
		if hydrant.broken:
			break
	assert_true(hydrant.broken, "arrachée en roulant dessus")
	assert_true(hydrant.jet != null and hydrant.jet.emitting, "un geyser")
	car.queue_free()
	# Une voiture garée juste au-dessus décolle.
	var parked := Vehicle.create(load(SEDAN))
	parked.position = Vector3(0, 0.3, -10)
	add_node(parked)
	var top := 0.0
	for i in 3 * 60:
		await tree.physics_frame
		top = maxf(top, parked.global_position.y)
	assert_true(top > 1.0, "le jet soulève la voiture (%.1f m)" % top)
	hydrant.jet_time = 0.02
	await physics_frames(3)
	assert_false(hydrant.jet.emitting, "le geyser finit par s'arrêter")


func test_broken_signal_puts_the_junction_on_amber() -> void:
	_ground()
	var map := IslandMap.new()
	var j := IslandMap.Junction.new()
	j.node = &"carrefour"
	j.signal_offset = 3.0
	map.junctions.append(j)
	# Hors de la scène : on ne regarde que ses feux.
	var traffic := Traffic.new()
	traffic.set_signals_working(j, true)
	var b := _breakables()
	b.map = map
	b.traffic = traffic
	var hit := _prop(b, &"feu", Vector3(0, 0, -20), 0, Vector2(3.0, 0.0))
	var other := _prop(b, &"feu", Vector3(30, 0, -20), 0, Vector2(3.0, 1.0))
	await _launch(Vector3.ZERO, 13.0)
	await physics_frames(3 * 60)
	assert_true(hit.broken, "feu plié")
	assert_eq(other.signal_group, float(TrafficSignals.BROKEN), "les autres feux clignotent à l'orange")
	assert_false(traffic._signals.has(&"carrefour"), "la circulation passe chacun son tour")
	b.restore_piece(hit)
	assert_eq(other.signal_group, 1.0, "réparé : chacun retrouve son groupe")
	assert_true(traffic._signals.has(&"carrefour"), "et les voitures respectent de nouveau les feux")
	traffic.free()


func test_bullets_shatter_storefronts_and_car_windows() -> void:
	_ground()
	var b := _breakables()
	var xf := Transform3D(Basis(Vector3.UP, 0.4), Vector3(10, 1.45, 4))
	var pane := b.add_window(xf, Vector2(2.0, 0.9))
	EventBus.bullet_hit.emit(xf * Vector3(3.0, 0, 0), Vector3.FORWARD, null)
	assert_false(pane.broken, "à côté de la vitrine : rien")
	EventBus.bullet_hit.emit(xf * Vector3(1.0, 0.3, 0.02), xf.basis.z, null)
	assert_true(pane.broken, "dans la vitrine : elle éclate")
	assert_true(pane.wreck != null, "verre brisé à la place")
	b.restore_pane(pane)
	assert_false(pane.broken, "réparée")
	# Vitres d'une voiture : à hauteur des vitres seulement.
	var car := Vehicle.create(load(SEDAN))
	car.position = Vector3(-6, 0.3, 0)
	add_node(car)
	await physics_frames(20)
	var top := car.data.ground_clearance + car.data.body_size.y
	EventBus.bullet_hit.emit(car.to_global(Vector3(0, top - 0.3, 0)), Vector3.LEFT, car)
	assert_true(car.glass_shatter.w < 0.0, "une balle dans la portière ne casse pas la vitre")
	EventBus.bullet_hit.emit(car.to_global(Vector3(car.data.cabin_size.x * 0.5, top + 0.4, 0.2)), Vector3.LEFT, car)
	assert_true(car.glass_shatter.w > 0.0, "une balle dans la vitre la brise")
	var first := car.glass_shatter
	EventBus.bullet_hit.emit(car.to_global(Vector3(-car.data.cabin_size.x * 0.5, top + 0.4, 0.2)), Vector3.RIGHT, car)
	assert_true(car.glass_shatter.w > first.w, "une deuxième balle de l'autre côté agrandit le trou")


func test_car_crashing_into_a_storefront_shatters_it() -> void:
	_ground()
	var b := _breakables()
	# Un mur en travers de la route, une vitrine dessus (côté rue : +Z, vers la voiture).
	_wall(-20.0)
	var xf := Transform3D(Basis(Vector3.UP, PI), Vector3(0, 1.45, -20.03))
	var slow := b.add_window(xf, Vector2(2.5, 0.9))
	await _launch(Vector3.ZERO, 4.0)
	await physics_frames(5 * 60)
	assert_false(slow.broken, "au pas, on cogne la façade sans casser la vitrine")
	cleanup()
	_ground()
	b = _breakables()
	_wall(-20.0)
	var fast := b.add_window(xf, Vector2(2.5, 0.9))
	await _launch(Vector3.ZERO, 13.0)
	await physics_frames(2 * 60)
	assert_true(fast.broken, "lancée, la voiture fait éclater la vitrine")
	assert_true(fast.wreck != null, "verre brisé")


func test_shop_window_shatters_under_bullets() -> void:
	var shops := Shops.new()
	shops.map = ShopTests._map()
	add_node(shops)
	var b := Breakables.new()
	b.shops = shops
	b.tracked = func() -> Vector3: return Vector3.ZERO
	add_node(b)
	var site: ShopSite = null
	for s in shops.sites:
		if not s.panes.is_empty():
			site = s
			break
	assert_true(site != null, "une supérette a des vitrines")
	assert_eq(b.panes.size() > 0, true, "ses vitrines sont connues de la casse")
	var pane: AABB = site.panes[0]
	var at := site.to_global(pane.get_center() + Vector3(0, 0, -0.1))
	EventBus.bullet_hit.emit(at, site.global_basis.z, site)
	assert_true(site.glass_shatter.w > 0.0, "la vitrine de la supérette éclate")
	b.tracked = func() -> Vector3: return _far
	b._restore_far()
	assert_true(site.glass_shatter.w < 0.0, "réparée de loin")


func test_merge_shatter_covers_both_hits() -> void:
	var zone := Vehicle.merge_shatter(Vector4(0, 0, 0, -1), Vector3(1, 0, 0), 1.0)
	assert_eq(zone, Vector4(1, 0, 0, 1), "premier trou")
	assert_eq(Vehicle.merge_shatter(zone, Vector3(1.2, 0, 0), 0.5), zone, "un trou dans le trou : rien ne change")
	var both := Vehicle.merge_shatter(zone, Vector3(-3, 0, 0), 1.0)
	assert_almost(both.w, 3.0, 0.001, "assez grand pour les deux")
	assert_almost(both.x, -1.0, 0.001, "centré entre les deux")


# --- Outils -------------------------------------------------------------------------

func _ground() -> void:
	var body := StaticBody3D.new()
	body.set_meta(Surfaces.META_KEY, Surfaces.Type.ASPHALT)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 2, 400)
	shape.shape = box
	shape.position.y = -1.0
	body.add_child(shape)
	add_node(body)


## Une façade en travers de la route, sa face côté rue à `z`.
func _wall(z: float) -> void:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(12, 4, 0.5)
	shape.shape = box
	wall.add_child(shape)
	wall.position = Vector3(0, 2, z - 0.25)
	add_node(wall)


func _breakables() -> Breakables:
	var b := Breakables.new()
	b.tracked = func() -> Vector3: return Vector3.ZERO
	add_node(b)
	return b


## Un objet comme ceux d'IslandBuilder : une instance de MultiMesh et sa forme
## dans un corps statique (ajoutée directement au serveur physique).
func _prop(b: Breakables, kind: StringName, at: Vector3, junction := -1, signal_data := Vector2.ZERO) -> Breakables.Piece:
	var prop := IslandMap.Prop.new()
	prop.kind = kind
	prop.position = at
	prop.junction = junction
	prop.traffic_signal = signal_data
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = kind == &"feu"
	mm.mesh = PropMeshes.mesh(kind)
	mm.instance_count = 1
	var xform := Transform3D(Basis.IDENTITY, at)
	mm.set_instance_transform(0, xform)
	if mm.use_custom_data:
		mm.set_instance_custom_data(0, Color(signal_data.x, signal_data.y, 0, 0))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = mm
	add_node(instance)
	var body := StaticBody3D.new()
	add_node(body)
	var shape := -1
	var collision := PropMeshes.collision(kind)
	if not collision.is_empty():
		PhysicsServer3D.body_add_shape(body.get_rid(), (collision[0] as Shape3D).get_rid(), xform * Transform3D(Basis.IDENTITY, collision[1]))
		body.set_meta(&"shape", collision[0])
		shape = 0
	return b.add_prop(prop, [mm, 0, body.get_rid() if shape >= 0 else RID(), shape])


## Une berline posée, puis lancée vers -Z à `speed` m/s (moteur au filet).
func _launch(at: Vector3, speed: float) -> Vehicle:
	var car := Vehicle.create(load(SEDAN))
	car.position = at + Vector3(0, 0.3, 0)
	add_node(car)
	await physics_frames(30)
	car.input_handbrake = false
	car.input_throttle = 0.15
	car.linear_velocity = Vector3(0, 0, -speed)
	return car


func _ray_blocked(from: Vector3, to: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to)
	return not tree.root.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Jalon « Monde » : une terrasse de café se renverse au premier choc, sans
## arrêter la voiture, et revient quand elle est loin.
func test_terrace_tips_over_without_stopping_the_car() -> void:
	_ground()
	var b := _breakables()
	var terrace := _prop(b, &"terrasse", Vector3(0, 0, -14))
	var car := await _launch(Vector3.ZERO, 6.0)
	await physics_frames(3 * 60)
	assert_true(terrace.broken, "tables et chaises renversées")
	assert_true(terrace.wreck != null and terrace.wreck.get_child_count() == 2, "mobilier couché et débris")
	assert_true(car.global_position.z < -16.0, "la voiture continue")
	b.tracked = func() -> Vector3: return _far
	b._restore_far()
	assert_false(terrace.broken, "remise en place de loin")
