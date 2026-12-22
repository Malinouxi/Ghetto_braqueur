class_name ShopSite
extends Node3D
## Une boutique dans le monde : modèle, collisions, enseigne lumineuse,
## vendeur, et le comptoir où l'héroïne achète (un repère du groupe
## COUNTER_GROUP qu'elle cherche autour d'elle).
##
## Braquage express (Holdup) : on braque le vendeur (ShopClerk) avec une arme
## à feu. Sac plein : tout le butin, et il appelle la police une fois qu'on
## le laisse tranquille (une étoile). Alarme : on garde ce qu'il y a dans le
## sac, deux étoiles tout de suite. Ensuite, la caisse reste vide un moment.
## Un vendeur tué lâche sa caisse ; un autre le remplace plus tard.

const COUNTER_GROUP := &"shop_counter"
## Distance (m) en dessous de laquelle le vendeur est animé.
const ACTIVE_RANGE := 70.0
## Lumière intérieure de la supérette (une lampe de plus à dessiner : seulement de près).
const LIGHT_RANGE := 45.0
## Rayon autour du repère du comptoir dans lequel on peut acheter.
const BUY_RADIUS := 1.4
## Après un braquage (réussi ou non), la caisse reste vide ce temps-là (s).
const ROB_COOLDOWN := 300.0
## Sac plein : il appelle la police ce temps-là après (s), si on le laisse faire.
const CALL_DELAY := 6.0
## L'alarme sonne ce temps-là (s).
const ALARM_TIME := 25.0
## Un vendeur tué est remplacé après ce temps (s), quand elle est assez loin (m).
const CLERK_RESPAWN := 150.0
const RESPAWN_AWAY := 60.0
## Un coup de feu de l'héroïne à moins de ça du comptoir l'impressionne (m).
const SHOT_RANGE := 12.0
## Largeur des enseignes : magasin (façade de 12 m), stand (panneau de 2,7 m).
const SIGN_WIDTH := 6.6
const STAND_SIGN_WIDTH := 2.45
## Entre deux répliques du vendeur (s).
const LINE_EVERY := 5.0

const START_LINES := [
	"« ¡No dispares! La caisse est à vous ! »",
	"« Doucement, chica, je remplis le sac ! »",
	"« Prenez tout ! J'ai des enfants ! Enfin, un poisson rouge. »",
]
const SHOUT_LINES := [
	"« ¡Rápido! Le fric dans le sac ! »",
	"« Plus vite que ça, abuelo ! »",
	"« Les billets, pas les pièces ! »",
	"« Tu veux finir en tacos ? Remplis ! »",
]
const EMPTY_LINE := "« La caisse est vide, on m'a déjà braqué tout à l'heure ! »"

## Le braquage en cours (pour l'écran), ou null.
static var robbing: ShopSite

var shop: IslandMap.Shop
var index := -1
var data: ShopData
## Le vendeur (son personnage) et la cible qui le porte.
var vendor: CharacterVisual
var clerk: ShopClerk
var counter: Marker3D
var holdup := Holdup.new()
## Braquages réussis (elle est repartie avec de l'argent).
var times_robbed := 0
## Richesse du quartier (0 à 1) : la caisse est plus pleine chez les riches.
var wealth := 0.5
## Vitrines (repère de la boutique) : elles éclatent sous les balles (Breakables).
var panes: Array[AABB] = []
## Verre brisé : centre (repère de la boutique) et rayon, ou rayon < 0.
var glass_shatter := Vector4(0, 0, 0, -1)

var _mesh: MeshInstance3D
var _sign: Label3D
var _light: OmniLight3D
var _alarm: AudioStreamPlayer3D
var _open := true
var _talking := false
var _empty := 0.0
var _call_time := 0.0
var _alarm_time := 0.0
var _dead_time := 0.0
## Le vendeur garde sa pose (mains en l'air, téléphone, recroquevillé) ce temps-là.
var _pose_time := 0.0
var _line_cd := 0.0
var _rng := RandomNumberGenerator.new()


func setup(new_shop: IslandMap.Shop, shop_index: int, vendor_look: CharacterLook, zone_wealth := 0.5) -> void:
	shop = new_shop
	index = shop_index
	wealth = zone_wealth
	data = ShopData.find(shop.id)
	name = "%s_%d" % [shop.id, index]
	transform = shop.transform()
	_rng.seed = index * 7919 + 101
	var kind := shop.kind
	var built := ShopModel.build(data, shop.foundation, shop.step, index * 7919 + 13)

	_mesh = MeshInstance3D.new()
	_mesh.mesh = built["mesh"]
	panes.assign(built["panes"])
	_mesh.visibility_range_end = 450.0
	add_child(_mesh)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	for pair: Array in built["shapes"]:
		var cs := CollisionShape3D.new()
		cs.shape = pair[0]
		cs.transform = pair[1]
		body.add_child(cs)

	_sign = Label3D.new()
	_sign.text = data.sign_text
	_sign.shaded = false
	_sign.double_sided = false
	_sign.outline_size = 10
	_sign.visibility_range_end = 300.0
	if ShopModel.has_store(kind):
		_sign.font_size = 96
		_sign.pixel_size = SignFit.pixel_size(data.sign_text, 96, 10, SIGN_WIDTH, 0.0095)
		_sign.position = Vector3(0.0, 3.55, -ShopModel.SUPERETTE_SIZE.z * 0.5 - 0.15)
	else:
		_sign.font_size = 64
		_sign.pixel_size = SignFit.pixel_size(data.sign_text, 64, 10, STAND_SIGN_WIDTH, 0.0055)
		_sign.position = Vector3(0.0, 3.0, -0.9)
	# Le texte d'un Label3D se lit depuis +Z : on le tourne vers la rue.
	_sign.rotation.y = PI
	add_child(_sign)

	clerk = ShopClerk.new()
	clerk.site = self
	clerk.position = ShopModel.vendor_spot(kind)
	clerk.rotation.y = ShopModel.vendor_yaw(kind)
	add_child(clerk)
	vendor = clerk.visual
	vendor.setup(vendor_look)

	counter = Marker3D.new()
	counter.name = "Comptoir"
	counter.position = ShopModel.buy_spot(kind)
	counter.add_to_group(COUNTER_GROUP)
	counter.set_meta(&"site", self)
	add_child(counter)

	for extra: Array in ShopModel.extra_signs(kind, data):
		var label := Label3D.new()
		var text: String = extra[0]
		label.text = text
		label.font_size = 96
		label.pixel_size = float(extra[2]) / (96.0 * 0.72)
		label.modulate = extra[3]
		label.outline_size = 12
		label.shaded = false
		label.double_sided = false
		label.visibility_range_end = clampf(float(extra[2]) * 400.0, 80.0, 300.0)
		label.position = extra[1]
		label.rotation.y = PI
		add_child(label)
	if kind == ShopModel.CLOTHES:
		_dress_window()
	if ShopModel.has_store(kind):
		_light = OmniLight3D.new()
		_light.position = Vector3(0.0, 3.5, 0.3)
		_light.omni_range = 9.5
		_light.light_energy = 1.3
		_light.light_color = Color(1.0, 0.88, 0.7) if kind == ShopModel.ARMORY else (Color(1.0, 0.94, 0.92) if kind == ShopModel.CLOTHES else Color(0.9, 1.0, 0.95))
		_light.shadow_enabled = false
		_light.visible = false
		add_child(_light)
	_open = not _hours_open()
	_apply_open(not _open)
	EventBus.stimulus_emitted.connect(_on_stimulus)


## Mannequins de la vitrine, dans les premières tenues du magasin.
func _dress_window() -> void:
	for i in mini(StoreFittings.MANNEQUINS.size(), data.items.size()):
		var v := CharacterVisual.new()
		v.name = "Mannequin%d" % i
		v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		v.visibility_range_end = 40.0
		v.position = StoreFittings.MANNEQUINS[i]
		v.rotation.y = [0.25, 0.0, -0.25][i]
		add_child(v)
		v.setup(Outfits.mannequin(data.items[i].outfit))
		v.set_pose([CharacterVisual.Pose.IDLE_HIPS, CharacterVisual.Pose.NONE, CharacterVisual.Pose.TALK][i], true)


func _exit_tree() -> void:
	if robbing == self:
		robbing = null


## Une balle (ou une voiture lancée) touche la façade en `at` : la vitrine
## éclate autour (vrai s'il y avait une vitre là).
func shatter(at: Vector3) -> bool:
	var local := to_local(at)
	for pane in panes:
		if pane.grow(0.2).has_point(local):
			glass_shatter = Vehicle.merge_shatter(glass_shatter, local, 2.2)
			_mesh.set_instance_shader_parameter(&"shatter", glass_shatter)
			return true
	return false


## Vitrines neuves (réparées loin des yeux).
func repair_glass() -> void:
	glass_shatter = Vector4(0, 0, 0, -1)
	_mesh.set_instance_shader_parameter(&"shatter", glass_shatter)


## Ouvert : à l'heure, et le vendeur est là (vivant).
func is_open() -> bool:
	return _hours_open() and clerk.alive and not is_alarm_ringing()


func _hours_open() -> bool:
	return data.is_open(DayNight.clock)


## Texte de l'invite quand l'héroïne est au comptoir.
func hint_text() -> String:
	if _hours_open() and not clerk.alive:
		return "%s : fermé (le vendeur ne répond plus)" % data.display_name
	if _hours_open() and is_alarm_ringing():
		return "%s : fermé (l'alarme sonne)" % data.display_name
	if not is_open():
		return data.closed_text()
	return ("Se changer : %s" if shop.kind == ShopModel.CLOTHES else "Acheter : %s") % data.display_name


## `heroine` : sa position (INF : pas d'héroïne).
func update(delta: float, distance: float, heroine := Vector3.INF) -> void:
	var open := _hours_open()
	if open != _open:
		_apply_open(open)
	if _light:
		_light.visible = distance < LIGHT_RANGE
	_step_robbery(delta, heroine)
	clerk.visible = open and distance < ACTIVE_RANGE
	if clerk.visible:
		if clerk.alive and _pose_time <= 0.0 and not holdup.is_active():
			# Il fait la causette quand l'héroïne est au comptoir.
			var talking := distance < 6.0
			if talking != _talking:
				_talking = talking
				vendor.set_pose(CharacterVisual.Pose.TALK if talking else CharacterVisual.Pose.NONE)
		vendor.animate(delta, 0.0)


func _apply_open(open: bool) -> void:
	_open = open
	_sign.modulate = data.sign_color if open else data.sign_color.darkened(0.75)
	_sign.outline_modulate = data.sign_color.darkened(0.55) if open else Color(0, 0, 0, 0.6)
	# Néons, frigos, ampoules et braises : allumés seulement quand c'est ouvert.
	_mesh.set_instance_shader_parameter(&"lights_on", 1.0 if open else 0.0)
	clerk.visible = open


# --- Braquage express ---------------------------------------------------------------

## Ce qu'il y a dans la caisse ($), selon l'enseigne et le quartier.
func robbery_cash() -> int:
	var base := _rng.randi_range(data.robbery_cash.x, data.robbery_cash.y)
	return roundi(base * (0.7 + 0.6 * wealth))


## La caisse est vide (braquée il y a peu) ?
func is_empty() -> bool:
	return _empty > 0.0


## Le vendeur est braqué (Combat l'appelle à chaque image de visée).
func on_clerk_aimed(_from: Vector3, _by: Node3D) -> void:
	if not _hours_open():
		return
	if holdup.is_active():
		holdup.aimed()
		return
	if not data.can_be_robbed():
		_say(data.refuse_line)
		return
	_hands_up(1.5)
	if _call_time > 0.0:
		# Il n'ose pas décrocher tant qu'on le braque.
		_call_time = CALL_DELAY
	if is_empty() or robbing != null:
		_say(EMPTY_LINE)
		return
	holdup.start(robbery_cash())
	robbing = self
	_pose_time = 0.0
	_say(START_LINES[_rng.randi() % START_LINES.size()], true)


## Elle crie (bouton Action pendant le braquage).
func shout() -> void:
	if holdup.shout():
		_say(SHOUT_LINES[_rng.randi() % SHOUT_LINES.size()], true)


func on_clerk_hurt(_from: Vector3) -> void:
	_pose_time = 4.0


func on_clerk_killed() -> void:
	if holdup.is_active():
		holdup.reset()
	if robbing == self:
		robbing = null
	# Plus personne pour appeler la police.
	_call_time = 0.0
	_dead_time = CLERK_RESPAWN
	_empty = ROB_COOLDOWN
	_pose_time = 0.0
	# Sa caisse tombe devant le comptoir.
	if data.can_be_robbed():
		var world := IslandWorld.current
		if world and world.pickups:
			world.pickups.drop_cash(counter.global_position, robbery_cash() / 2)
	EventBus.stimulus_emitted.emit(&"mort", clerk.global_position, 25.0, clerk)


func _step_robbery(delta: float, heroine: Vector3) -> void:
	_empty = maxf(_empty - delta, 0.0)
	_line_cd = maxf(_line_cd - delta, 0.0)
	if _alarm_time > 0.0:
		_alarm_time -= delta
		if _alarm_time <= 0.0 and _alarm:
			_alarm.stop()
	if not clerk.alive:
		_dead_time -= delta
		if _dead_time <= 0.0 and (heroine == Vector3.INF or heroine.distance_to(global_position) > RESPAWN_AWAY):
			clerk.revive()
			_talking = false
		return
	if _pose_time > 0.0:
		_pose_time -= delta
		if _pose_time <= 0.0:
			_talking = false
			vendor.set_pose(CharacterVisual.Pose.NONE)
	if _call_time > 0.0:
		_call_time -= delta
		if _call_time <= 0.0:
			GameState.wanted.report(&"braquage_express", global_position)
			EventBus.toast_requested.emit("Le caissier a appelé la police.")
	if holdup.is_active():
		var d := counter.global_position.distance_to(heroine) if heroine != Vector3.INF else INF
		match holdup.step(delta, d):
			Holdup.State.DONE:
				_robbed()
			Holdup.State.ALARM:
				_ring_alarm()


## Sac plein : tout est à elle ; il appellera la police.
func _robbed() -> void:
	var gain := holdup.cash
	GameState.add_money(gain)
	holdup.reset()
	_finish()
	_count_robbery(gain)
	_call_time = CALL_DELAY
	vendor.set_pose(CharacterVisual.Pose.PHONE)
	_pose_time = CALL_DELAY + 1.0
	_say("Le sac est plein : %d $ ! Il va appeler la police : file !" % gain, true)


## Il a appuyé sur le bouton : deux étoiles, elle garde ce qu'il y a dans le sac.
func _ring_alarm() -> void:
	var gain := holdup.loot()
	if gain > 0:
		GameState.add_money(gain)
	holdup.reset()
	_finish()
	_count_robbery(gain)
	GameState.wanted.report(&"braquage", global_position)
	_alarm_time = ALARM_TIME
	if _alarm == null:
		_alarm = AudioStreamPlayer3D.new()
		_alarm.name = "Alarme"
		_alarm.stream = PoliceSounds.get_sound(&"alarme")
		_alarm.unit_size = 14.0
		_alarm.max_distance = 140.0
		_alarm.volume_db = -4.0
		_alarm.position = Vector3(0.0, 3.0, 0.0)
		add_child(_alarm)
	if _alarm.is_inside_tree():
		_alarm.play()
	vendor.set_pose(CharacterVisual.Pose.COWER)
	_pose_time = 6.0
	EventBus.stimulus_emitted.emit(&"agression", counter.global_position, 25.0, self)
	if gain > 0:
		_say("L'alarme ! Tu files avec %d $." % gain, true)
	else:
		_say("L'alarme ! Il a appuyé sur le bouton.", true)


func _count_robbery(gain: int) -> void:
	if gain > 0:
		times_robbed += 1
	EventBus.shop_robbed.emit(self, gain)


func _finish() -> void:
	_empty = ROB_COOLDOWN
	if robbing == self:
		robbing = null


func is_alarm_ringing() -> bool:
	return _alarm_time > 0.0


func _hands_up(hold: float) -> void:
	vendor.set_pose(CharacterVisual.Pose.HANDS_UP)
	vendor.blend_speed = 6.0
	_pose_time = maxf(_pose_time, hold)


## Un coup de feu de l'héroïne près du comptoir pendant le braquage : il en
## tremble (le sac se remplit plus vite).
func _on_stimulus(kind: StringName, at: Vector3, _radius: float, source: Node) -> void:
	if kind == &"coup_de_feu" and holdup.is_active() and source is Player \
			and at.distance_to(counter.global_position) < SHOT_RANGE:
		holdup.warning_shot()


## Une réplique du vendeur (pas plus d'une toutes les LINE_EVERY s, sauf `force`).
func _say(text: String, force := false) -> void:
	if text.is_empty() or (_line_cd > 0.0 and not force):
		return
	_line_cd = LINE_EVERY
	EventBus.toast_requested.emit(text)
