class_name Collection
extends Node3D
## Cabines (2/6) : la collection de l'île (nœud « Collection »), posée par
## `Collectibles` (générateur) :
## - 30 cassettes pirates (`map.cassettes`) : elles tournent sur elles-mêmes
##   et luisent un peu ; on les ramasse en passant dessus (à pied, à la nage
##   ou en voiture). Toutes les PER_SONG, une chanson de plus pour l'autoradio
##   (`SONGS`, calculée seulement quand elle est débloquée : MusicDirector) ;
##   bouton « Radio » au volant (`next_station`, `Settings.radio`) ;
## - 40 flamants roses en plastique de Don Fortuna (`map.fortuna_flamingos`),
##   couronnés d'or : on les casse en les touchant (à pied, ou en voiture
##   lancée), « crac », FLAMINGO_CASH. Jamais réparés. Tous cassés : Don
##   Fortuna envoie ses hommes (`build_fortuna`), et sa vengeance ratée vaut
##   le Pistolet plaqué or.
## Progression dans GameState.flags : CASSETTE_FLAG et FLAMINGO_FLAG (listes
## de numéros), FORTUNA_FLAG (récompense donnée).

## [id de MusicSynth.SONGS, titre, genre], dans l'ordre du déblocage.
const SONGS := [
	[&"italo", "« Amore Turbo »", "italo-disco"],
	[&"hiphop", "« Bloque Nueve »", "hip-hop"],
	[&"merengue", "« Merengue del Muelle »", "merengue"],
	[&"ballade", "« Lágrimas de Neón »", "ballade synthé"],
	[&"puerto_nights", "« Puerto Ghetto Nights »", "le tube de l'île"],
]
const PER_SONG := 6
const CASSETTE_FLAG := "cassettes"
const FLAMINGO_FLAG := "flamants"
const FORTUNA_FLAG := "fortuna_vengee"
const FORTUNA_JOB := &"fortuna"
const FLAMINGO_CASH := 50
## Ramassage d'une cassette : à pied (et à la nage), en véhicule (m, à plat).
const FOOT_REACH := 1.6
const CAR_REACH := 2.6
## Un flamant cassé : à pied, ou par un véhicule plus rapide que FLAMINGO_SPEED.
const FLAMINGO_FOOT := 0.9
const FLAMINGO_CAR := 2.4
const FLAMINGO_SPEED := 3.0
## Écart de hauteur toléré (m).
const HEIGHT_GAP := 2.0
## Tour par seconde (rad/s) et distance où l'on voit une cassette (m).
const SPIN := 2.2
const CASSETTE_DRAW := 160.0
const FLAMINGO_DRAW := 140.0
## Taille de la cassette (une vraie, ×7 : on la voit de loin) ; elle flotte
## à cette hauteur au-dessus de sa place (m), en montant et descendant.
const CASSETTE_SCALE := 7.0
const FLOAT := 0.35
const BOB := 0.12
## Les hommes de Don Fortuna : délai après le dernier flamant, nombre,
## distance où ils apparaissent, nouvel essai après un échec (s).
const FORTUNA_DELAY := 6.0
const FORTUNA_MEN := 6
const FORTUNA_CLEAR := 14.0
const FORTUNA_RETRY := 300.0
## Ils la trouvent dans la rue (près d'une route, m).
const FORTUNA_STREET := 15.0
const FORTUNA_REWARD := 1000
const FORTUNA_AMMO := 72
const PAGER_NUMBER := "555-0040"
const CASSETTE_COLORS: Array[Color] = [Color(1.0, 0.3, 0.7), Color(0.2, 0.85, 1.0), Color(1.0, 0.85, 0.2), Color(0.5, 1.0, 0.4)]

static var current: Collection
static var _cassette_meshes: Array[ArrayMesh] = []
static var _flamingo_mesh: ArrayMesh

var world: IslandWorld
var map: IslandMap
## Numéro → nœud, pour ce qui reste à ramasser ou à casser.
var cassette_nodes := {}
var flamingo_nodes := {}
## Compte à rebours avant les hommes de Don Fortuna (−1 : rien de prévu).
var fortuna_wait := -1.0
var _time := 0.0
var _player_id := 0
var _sound: AudioStreamPlayer


func _ready() -> void:
	current = self
	_sound = AudioStreamPlayer.new()
	_sound.volume_db = -6.0
	add_child(_sound)
	EventBus.mission_passed.connect(_on_mission_passed)
	EventBus.mission_ended.connect(_on_mission_ended)
	# Une partie chargée : tout cassé, mais pas encore puni.
	if all_broken() and not GameState.flags.get(FORTUNA_FLAG, false):
		fortuna_wait = FORTUNA_DELAY


func _exit_tree() -> void:
	if current == self:
		current = null


## Pose ce qui reste de la collection (après la lecture de la sauvegarde).
func setup(island: IslandMap) -> void:
	map = island
	# Préparé même s'ils sont tous cassés (la pluie de flamants, 555-FLAMANT).
	flamingo_mesh()
	for i in map.cassettes.size():
		if not has_cassette(i):
			_add_cassette(i)
	for i in map.fortuna_flamingos.size():
		if not is_broken(i):
			_add_flamingo(i)


func _add_cassette(i: int) -> void:
	var node := MeshInstance3D.new()
	node.name = "Cassette_%d" % i
	node.mesh = cassette_mesh(i)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = CASSETTE_DRAW
	node.position = map.cassettes[i]["position"]
	add_child(node)
	node.set_instance_shader_parameter(&"lights_on", 0.25)
	cassette_nodes[i] = node


func _add_flamingo(i: int) -> void:
	var node := MeshInstance3D.new()
	node.name = "Flamant_%d" % i
	node.mesh = flamingo_mesh()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = FLAMINGO_DRAW
	node.transform = map.fortuna_flamingos[i]
	add_child(node)
	flamingo_nodes[i] = node


# --- Progression (sauvegardée) ---------------------------------------------------------------

static func found() -> Array:
	return GameState.flags.get(CASSETTE_FLAG, [])


static func broken() -> Array:
	return GameState.flags.get(FLAMINGO_FLAG, [])


static func has_cassette(i: int) -> bool:
	for v: Variant in found():
		if int(v) == i:
			return true
	return false


static func is_broken(i: int) -> bool:
	for v: Variant in broken():
		if int(v) == i:
			return true
	return false


static func all_broken() -> bool:
	return broken().size() >= Collectibles.FLAMINGOS


## Les chansons débloquées pour `count` cassettes (par défaut : les siennes).
static func songs_unlocked(count := -1) -> Array[StringName]:
	var n := found().size() if count < 0 else count
	var out: Array[StringName] = []
	for k in mini(n / PER_SONG, SONGS.size()):
		out.append(SONGS[k][0])
	return out


static func song_title(id: StringName) -> String:
	for s: Array in SONGS:
		if s[0] == id:
			return s[1]
	return "Ambiance"


## Le morceau de l'autoradio (&"" : la musique de l'ambiance).
static func station() -> StringName:
	return Settings.radio if Settings.radio in songs_unlocked() else &""


## Morceau suivant : ambiance, puis chaque chanson débloquée.
static func next_station() -> StringName:
	var stations: Array[StringName] = [&""]
	stations.append_array(songs_unlocked())
	var next := stations[(stations.find(station()) + 1) % stations.size()]
	Settings.radio = next
	Settings.save_settings()
	return next


## Texte du bouton « Radio » au volant.
static func radio_text() -> String:
	var s := station()
	return "RADIO : %s" % ("AMBIANCE" if s == &"" else song_title(s).trim_prefix("« ").trim_suffix(" »").to_upper())


# --- En jeu -------------------------------------------------------------------------------

func _player() -> Player:
	var p := instance_from_id(_player_id) as Player if _player_id != 0 else null
	if p == null:
		p = get_tree().get_first_node_in_group(&"player") as Player
		_player_id = p.get_instance_id() if p else 0
	return p


func _physics_process(delta: float) -> void:
	_time += delta
	var spin := _time * SPIN
	for i: int in cassette_nodes:
		var node := cassette_nodes[i] as Node3D
		node.rotation.y = spin + i
		node.position.y = float(map.cassettes[i]["position"].y) + FLOAT + sin(spin * 1.3 + i) * BOB
	var p := _player()
	if p == null or p.is_down():
		_update_fortuna(delta, null)
		return
	var v := p.vehicle
	var at := v.global_position if v else p.global_position
	var reach := CAR_REACH if v else FOOT_REACH
	for i: int in cassette_nodes.keys():
		if _touches(at, map.cassettes[i]["position"], reach):
			collect(i)
	if v == null or absf(v.speed) > FLAMINGO_SPEED:
		var hit := FLAMINGO_CAR if v else FLAMINGO_FOOT
		for i: int in flamingo_nodes.keys():
			if _touches(at, (flamingo_nodes[i] as Node3D).position, hit):
				break_flamingo(i)
	_update_fortuna(delta, p)


static func _touches(at: Vector3, item: Vector3, reach: float) -> bool:
	return Vector2(at.x - item.x, at.z - item.z).length() < reach and absf(at.y - item.y) < HEIGHT_GAP


## Ramasse la cassette `i` (sauvegardé tout de suite).
func collect(i: int) -> void:
	if has_cassette(i):
		return
	var list := found().duplicate()
	list.append(i)
	GameState.flags[CASSETTE_FLAG] = list
	var node: Node = cassette_nodes.get(i)
	if node:
		node.queue_free()
	cassette_nodes.erase(i)
	_play(&"cassette")
	var n := list.size()
	var text := "Cassette pirate %d/%d" % [n, Collectibles.CASSETTES]
	if n % PER_SONG == 0 and n / PER_SONG <= SONGS.size():
		var song: Array = SONGS[n / PER_SONG - 1]
		text += " : nouvelle chanson à la radio, %s (%s) !" % [song[1], song[2]]
		# Elle l'entendra à la prochaine voiture.
		Settings.radio = song[0]
		if world and world.music:
			world.music.ensure_song(song[0])
	elif n == Collectibles.CASSETTES:
		text += " : la collection est complète !"
	EventBus.toast_requested.emit(text)
	_save()


## Casse le flamant `i` : « crac », FLAMINGO_CASH.
func break_flamingo(i: int) -> void:
	if is_broken(i):
		return
	var list := broken().duplicate()
	list.append(i)
	GameState.flags[FLAMINGO_FLAG] = list
	var node: Node3D = flamingo_nodes.get(i)
	if node:
		Sparks.burst(node.position + Vector3.UP * 0.6, Vector3.UP, 6)
		node.queue_free()
	flamingo_nodes.erase(i)
	_play(&"crac")
	GameState.add_money(FLAMINGO_CASH)
	var n := list.size()
	if n >= Collectibles.FLAMINGOS and not GameState.flags.get(FORTUNA_FLAG, false):
		EventBus.toast_requested.emit("Crac ! Le dernier flamant de Don Fortuna. Il ne va pas aimer ça.")
		fortuna_wait = FORTUNA_DELAY
	else:
		EventBus.toast_requested.emit("Crac ! Flamant de Don Fortuna %d/%d : +%d $" % [n, Collectibles.FLAMINGOS, FLAMINGO_CASH])
	_save()


func _play(id: StringName) -> void:
	_sound.stream = SoundKit.get_sound(id)
	_sound.play()


func _save() -> void:
	if is_instance_valid(world) and world.day_night:
		SaveGame.save(world.day_night.hour)


# --- La vengeance de Don Fortuna --------------------------------------------------------------

func _update_fortuna(delta: float, p: Player) -> void:
	if fortuna_wait < 0.0:
		return
	fortuna_wait -= delta
	if fortuna_wait > 0.0:
		return
	fortuna_wait = 2.0
	if p == null or not fortuna_refusal(p.global_position).is_empty():
		return
	fortuna_wait = -1.0
	EventBus.pager_message.emit(PAGER_NUMBER, "Mes quarante flamants. Mes hommes arrivent. — F.")
	Missions.current.start(build_fortuna())


## Les hommes de Don Fortuna peuvent-ils venir maintenant ? "" : oui.
func fortuna_refusal(her: Vector3) -> String:
	var m := Missions.current
	if m == null or m.run != null:
		return "en mission"
	if Jobs.current and Jobs.current.kind != &"":
		return "en service"
	var calls := PayphoneCalls.current
	if calls and (calls.offered or calls.challenge):
		return "défi en cours"
	if GameState.is_dead():
		return "à terre"
	if map and map.road_clearance_at(her.x, her.z).x > FORTUNA_STREET:
		return "loin des rues"
	return ""


static func build_fortuna() -> MissionData:
	var data := MissionData.new()
	data.id = &"vengeance_fortuna"
	data.job = FORTUNA_JOB
	data.giver = &""
	data.act = 0
	data.retry = false
	data.start_banner = false
	data.title = "La vengeance des flamants"
	data.reward = FORTUNA_REWARD
	var e := StepEliminate.new()
	e.count = FORTUNA_MEN
	e.crew = &"fortuna"
	e.style = &"securite"
	e.hostile = true
	e.clear = FORTUNA_CLEAR
	e.text = "Les hommes de Don Fortuna"
	e.provoke_lines = PackedStringArray(["fortuna|Quarante flamants, señorita. Ma défunte mère les avait choisis un par un."])
	data.steps = [e]
	data.outro = PackedStringArray([
		"fortuna|Bon. Tu as du cran. Garde le pistolet de mon homme le plus rapide : il n'en a plus besoin.",
		"marisol|Plaqué or ? Il ne fallait pas.",
	])
	return data


func _on_mission_passed(data: Resource, _reward: int) -> void:
	var mission := data as MissionData
	if mission == null or mission.job != FORTUNA_JOB:
		return
	GameState.flags[FORTUNA_FLAG] = true
	GameState.arsenal.give(&"pistolet_or", FORTUNA_AMMO)
	EventBus.toast_requested.emit("Tu prends : Pistolet plaqué or « Don Fortuna » (dégâts ×1,5).")
	_save()


func _on_mission_ended() -> void:
	# Raté (morte, arrêtée, abandon) : ils reviendront.
	if all_broken() and not GameState.flags.get(FORTUNA_FLAG, false) and fortuna_wait < 0.0:
		fortuna_wait = FORTUNA_RETRY


# --- Maillages (préparés au chargement) ---------------------------------------------------------

## Cassette debout, étiquette de couleur (quatre couleurs), deux bobines.
static func cassette_mesh(i: int) -> ArrayMesh:
	if _cassette_meshes.is_empty():
		for color in CASSETTE_COLORS:
			var kit := MeshKit.new()
			var s := CASSETTE_SCALE
			var body := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * s), Vector3.ZERO)
			kit.add_box(Vector3(0.1, 0.064, 0.012), body, Color(0.2, 0.18, 0.24))
			for side: float in [-1.0, 1.0]:
				kit.add_box(Vector3(0.088, 0.03, 0.002), Transform3D(body.basis, body * Vector3(0, 0.01, 0.0068 * side)), color)
				for x: float in [-0.022, 0.022]:
					var reel := Transform3D(body.basis * Basis(Vector3.RIGHT, PI * 0.5), body * Vector3(x, 0.006, 0.0078 * side))
					kit.add_cylinder(0.009, 0.009, 0.002, 8, reel, Color(0.95, 0.95, 0.9))
			_cassette_meshes.append(kit.commit(MeshKit.vertex_color_material(0.5, true)))
	return _cassette_meshes[i % _cassette_meshes.size()]


## Flamant des pavillons, une petite couronne d'or sur la tête.
static func flamingo_mesh() -> ArrayMesh:
	if _flamingo_mesh == null:
		var kit := MeshKit.new()
		GolfBuilder.flamingo(kit, Transform3D.IDENTITY, 1.1)
		kit.add_cylinder(0.045, 0.055, 0.05, 6, Transform3D(Basis.IDENTITY, Vector3(0, 1.04, -0.2)), WeaponModel.GOLD)
		_flamingo_mesh = kit.commit(MeshKit.vertex_color_material(0.5))
	return _flamingo_mesh
