class_name Pickups
extends Node3D
## Billets à ramasser. Un passant tué (ou racketté) laisse tomber ce qu'il avait
## en poche (ZoneData.pocket_money : peu au ghetto, beaucoup chez les riches).
## On ramasse en passant dessus, à pied ou en voiture. Ça tourne et ça brille
## un peu pour qu'on le voie de loin ; ça disparaît au bout d'un moment.
##
## Aussi des armes posées par terre (la batte près de la planque) : elles
## restent là tant que l'héroïne ne les a pas (et reviennent si elle les perd).
## Et des magots cachés (la cabane de l'ermite) : une seule fois par partie,
## marqués dans GameState.flags.

const MAX_PICKUPS := 12
const LIFETIME := 90.0
const FOOT_RADIUS := 1.3
const CAR_RADIUS := 2.6
const MONEY_GREEN := Color(0.32, 0.66, 0.3)

var map: IslandMap

var _items: Array[Dictionary] = []
var _weapons: Array[Dictionary] = []
var _stashes: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _sound: AudioStreamPlayer

static var _mesh: ArrayMesh
static var _cash_sound: AudioStreamWAV


func _ready() -> void:
	_rng.randomize()
	_sound = AudioStreamPlayer.new()
	_sound.stream = cash_sound()
	_sound.volume_db = -8.0
	add_child(_sound)
	EventBus.stimulus_emitted.connect(_on_stimulus)


func count() -> int:
	return _items.size()


## Somme totale par terre (tests, debug).
func total() -> int:
	var sum := 0
	for item in _items:
		sum += int(item["amount"])
	return sum


func drop_cash(at: Vector3, amount: int) -> void:
	if amount <= 0:
		return
	if _items.size() >= MAX_PICKUPS:
		_remove(0)
	var node := MeshInstance3D.new()
	node.mesh = mesh()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 120.0
	add_child(node)
	node.set_instance_shader_parameter(&"lights_on", 0.35)
	var ground := at
	if map:
		ground.y = map.ground_at(at.x, at.z)
	node.global_position = ground + Vector3.UP * 0.5
	_items.append({"node": node, "amount": amount, "time": 0.0, "base": ground, "phase": _rng.randf() * TAU})


## Pose une arme à ramasser (à pied seulement) en `at`.
func place_weapon(id: StringName, at: Vector3) -> void:
	var node := MeshInstance3D.new()
	node.name = "Arme_%s" % id
	node.mesh = WeaponModel.mesh(id)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 80.0
	# Plus grosse que nature : on la voit de loin.
	node.scale = Vector3.ONE * 1.4
	add_child(node)
	var ground := at
	if map:
		ground.y = map.ground_at(at.x, at.z)
	node.global_position = ground + Vector3.UP * 0.6
	_weapons.append({"node": node, "id": id, "base": ground})


## Armes posées (tests) : [{"node", "id", "base"}].
func weapons() -> Array[Dictionary]:
	return _weapons


## Pose un magot caché en `at` (la liasse flotte à cette hauteur) : `amount` $
## et le message `message` la première fois ; ensuite GameState.flags[flag] le
## garde trouvé, même après un rechargement.
func place_stash(flag: String, at: Vector3, amount: int, message: String) -> void:
	var node := MeshInstance3D.new()
	node.name = "Magot_%s" % flag
	node.mesh = mesh()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 60.0
	node.scale = Vector3.ONE * 1.6
	add_child(node)
	node.set_instance_shader_parameter(&"lights_on", 0.35)
	node.global_position = at
	_stashes.append({"node": node, "flag": flag, "base": at, "amount": amount, "message": message})


## Magots posés (tests) : [{"node", "flag", "base", "amount", "message"}].
func stashes() -> Array[Dictionary]:
	return _stashes


func _physics_process(delta: float) -> void:
	if _items.is_empty() and _weapons.is_empty() and _stashes.is_empty():
		return
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var collector := Vector3.INF
	var radius := FOOT_RADIUS
	if player:
		collector = player.vehicle.global_position if player.vehicle else player.global_position
		radius = CAR_RADIUS if player.vehicle else FOOT_RADIUS
	_update_weapons(delta, player)
	_update_stashes(delta, collector, radius)
	var i := _items.size() - 1
	while i >= 0:
		var item := _items[i]
		item["time"] = float(item["time"]) + delta
		var node: MeshInstance3D = item["node"]
		var base: Vector3 = item["base"]
		var t: float = item["time"]
		node.position = base + Vector3.UP * (0.55 + sin(t * 3.0 + float(item["phase"])) * 0.1)
		node.rotation.y = t * 2.5
		var flat := Vector2(collector.x - base.x, collector.z - base.z)
		if flat.length() < radius and absf(collector.y - base.y) < 2.5:
			GameState.add_money(int(item["amount"]))
			_sound.pitch_scale = _rng.randf_range(0.95, 1.08)
			_sound.play()
			_remove(i)
		elif t > LIFETIME:
			_remove(i)
		i -= 1


func _update_weapons(delta: float, player: Player) -> void:
	for w in _weapons:
		var node: MeshInstance3D = w["node"]
		var id: StringName = w["id"]
		node.visible = not GameState.arsenal.has(id)
		if not node.visible:
			continue
		var base: Vector3 = w["base"]
		node.rotation.y += delta * 1.8
		if player == null or player.vehicle or player.is_down():
			continue
		var to := player.global_position - base
		if Vector2(to.x, to.z).length() < FOOT_RADIUS and absf(to.y) < 2.0:
			var data := WeaponCatalog.find(id)
			GameState.arsenal.give(id, data.ammo_pack if data else 0)
			_sound.pitch_scale = 0.8
			_sound.play()
			EventBus.toast_requested.emit("Tu prends : %s." % (data.display_name if data else String(id)))


func _update_stashes(delta: float, collector: Vector3, radius: float) -> void:
	for stash in _stashes:
		var node: MeshInstance3D = stash["node"]
		node.visible = not GameState.flags.get(stash["flag"], false)
		if not node.visible:
			continue
		node.rotation.y += delta * 1.5
		var base: Vector3 = stash["base"]
		var flat := Vector2(collector.x - base.x, collector.z - base.z)
		if flat.length() < radius + 0.3 and absf(collector.y - base.y) < 2.5:
			GameState.flags[stash["flag"]] = true
			GameState.add_money(int(stash["amount"]))
			_sound.pitch_scale = 0.75
			_sound.play()
			EventBus.toast_requested.emit(stash["message"])


func _remove(i: int) -> void:
	(_items[i]["node"] as Node).queue_free()
	_items.remove_at(i)


func _on_stimulus(kind: StringName, origin: Vector3, _radius: float, source: Node) -> void:
	if kind != &"mort" and kind != &"racket":
		return
	var range_money := Vector2i(2, 12)
	var ped := source as Pedestrian
	if ped and map and ped.zone_index > 0 and ped.zone_index <= map.zones.size():
		range_money = map.zones[ped.zone_index - 1].pocket_money
	var offset := Vector3(_rng.randf_range(-0.8, 0.8), 0.0, _rng.randf_range(-0.8, 0.8))
	drop_cash(origin + offset, _rng.randi_range(range_money.x, range_money.y))


## Liasse de billets avec sa bague de papier.
static func mesh() -> ArrayMesh:
	if _mesh == null:
		var kit := MeshKit.new()
		kit.add_box(Vector3(0.46, 0.14, 0.24), Transform3D.IDENTITY, MONEY_GREEN)
		kit.add_box(Vector3(0.44, 0.02, 0.22), Transform3D(Basis.IDENTITY, Vector3(0, 0.08, 0)), MONEY_GREEN.lightened(0.25))
		kit.add_box(Vector3(0.09, 0.17, 0.26), Transform3D.IDENTITY, Color(0.95, 0.9, 0.72))
		_mesh = kit.commit(MeshKit.vertex_color_material(0.6, true))
	return _mesh


## « Kaching » : deux notes claires qui s'éteignent (synthétisées, pas de fichier).
static func cash_sound() -> AudioStreamWAV:
	if _cash_sound == null:
		var rate := 22050
		var length := int(rate * 0.32)
		var data := PackedByteArray()
		data.resize(length * 2)
		for i in length:
			var t := float(i) / rate
			var f := 1318.5 if t < 0.08 else 1760.0
			var start := 0.0 if t < 0.08 else 0.08
			var env := exp(-(t - start) * 14.0) * minf((t - start) * 400.0, 1.0)
			var v := (sin(TAU * f * t) + 0.35 * sin(TAU * f * 2.0 * t)) * env * 0.45
			data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
		_cash_sound = AudioStreamWAV.new()
		_cash_sound.format = AudioStreamWAV.FORMAT_16_BITS
		_cash_sound.mix_rate = rate
		_cash_sound.data = data
	return _cash_sound
