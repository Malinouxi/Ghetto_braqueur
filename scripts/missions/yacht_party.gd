class_name YachtParty
extends Node3D
## « Fiesta Blanca » sur *La Dolce Mafia* (Acte 4, 5/6) : les invités en blanc
## qui dansent sur la proue et la terrasse, la salsa, et Don Fortuna qui salue
## du haut de sa terrasse. `panic()` : tout le monde à plat ventre, la musique
## s'arrête. `blackout(vrai)` : tout le yacht s'éteint. `climb()` : le Don
## grimpe à l'échelle de corde de son hélicoptère. Aucune cible, aucune
## collision : du décor posé sur le pont (repère du yacht).

const P := CharacterVisual.Pose
const TERRACE := 5.95
## [position, cap, pose]
const GUESTS := [
	[Vector3(-1.6, 3.2, -14.2), 0.6, P.DANCE], [Vector3(-0.4, 3.2, -14.6), -2.4, P.DANCE], [Vector3(1.5, 3.2, -14.0), 2.2, P.TALK],
	[Vector3(1.9, 3.2, -15.0), -0.6, P.TALK], [Vector3(-1.5, 3.2, -16.4), 2.9, P.DANCE], [Vector3(1.4, 3.2, -16.8), 0.3, P.WAVE],
	[Vector3(-2.7, TERRACE, 10.2), 1.2, P.DANCE], [Vector3(-1.9, TERRACE, 11.2), -1.6, P.DANCE], [Vector3(2.6, TERRACE, 10.0), 2.0, P.TALK],
	[Vector3(2.5, TERRACE, 11.1), 0.9, P.EAT],
]
const DON_AT := Vector3(0.0, TERRACE, 11.3)
const PANEL_AT := Vector3(0.0, 3.2, -16.4)
const CLIMB_SPEED := 1.5
const LIGHTS_RANGE := 60.0

var don: CharacterVisual
var guests: Array[CharacterVisual] = []
var ladder: MeshInstance3D
var dark := false
var scared := false
## Le Don : hauteur grimpée (m), jusqu'à `climb_to`.
var climbed := 0.0
var climb_to := 0.0
var music: AudioStreamPlayer3D
var _relight := 0.0


static func of(run: MissionRun) -> YachtParty:
	var v: Variant = run.vars.get("fete")
	return v as YachtParty if is_instance_valid(v) and not (v as Node).is_queued_for_deletion() else null


## La fête de cette mission, créée au besoin.
static func ensure(run: MissionRun) -> YachtParty:
	var party := of(run)
	if party:
		return party
	party = YachtParty.new()
	party.name = "FiestaBlanca"
	run.missions.add_child(party)
	party.global_transform = StepServe.yacht(run.world().map)
	run.add_prop(party)
	run.vars["fete"] = party
	return party


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1985
	for spec: Array in GUESTS:
		var g := CharacterVisual.new()
		add_child(g)
		g.setup(guest_look(rng))
		g.position = spec[0]
		g.rotation.y = spec[1]
		g.set_pose(spec[2], true)
		guests.append(g)
	don = CharacterVisual.new()
	don.name = "Don"
	add_child(don)
	don.setup(MissionCatalog.look(&"fortuna"))
	don.position = DON_AT
	don.rotation.y = PI
	don.set_pose(P.WAVE, true)
	var panel := MeshInstance3D.new()
	panel.name = "TableauElectrique"
	panel.mesh = panel_mesh()
	panel.position = PANEL_AT
	panel.visibility_range_end = 60.0
	add_child(panel)
	music = AudioStreamPlayer3D.new()
	music.bus = Settings.AMBIENCE_BUS
	music.unit_size = 9.0
	music.max_distance = 140.0
	music.position = Vector3(0, TERRACE + 1.0, 9.0)
	add_child(music)
	var world := IslandWorld.current
	if world and world.music:
		music.stream = world.music.stream(&"salsa")
		if music.stream:
			music.play()


func _exit_tree() -> void:
	if dark:
		blackout(false)


## Tenue de soirée : tout le monde en blanc.
static func guest_look(rng: RandomNumberGenerator) -> CharacterLook:
	var S := CharacterLook.Slot
	var l := CharacterLook.random(&"riche", rng)
	var white := Color(0.96, 0.95, 0.92).darkened(rng.randf() * 0.08)
	l.hat = &""
	l.colors[S.TOP] = white
	l.colors[S.BOTTOM] = white.darkened(0.04)
	l.colors[S.SHOES] = white
	return l


## L'armoire électrique de la proue, et son éclair peint.
static func panel_mesh() -> ArrayMesh:
	var kit := MeshKit.new()
	var steel := Color(0.72, 0.74, 0.76)
	kit.add_box(Vector3(0.8, 1.1, 0.35), Transform3D(Basis(), Vector3(0, 0.6, 0)), steel)
	kit.add_box(Vector3(0.7, 0.95, 0.03), Transform3D(Basis(), Vector3(0, 0.62, 0.185)), steel.lightened(0.2))
	for bolt: Array in [[Vector3(0.05, 0.78, 0.21), 0.5], [Vector3(-0.03, 0.55, 0.21), 0.5]]:
		kit.add_box(Vector3(0.07, 0.28, 0.02), Transform3D(Basis(Vector3.BACK, bolt[1]), bolt[0]), Color(1.0, 0.8, 0.1))
	kit.add_box(Vector3(0.09, 0.07, 0.05), Transform3D(Basis(), Vector3(0.27, 0.62, 0.21)), Color(1.0, 0.45, 0.6))
	return kit.commit(MeshKit.vertex_color_material())


func panic() -> void:
	if scared:
		return
	scared = true
	music.stop()
	for g in guests:
		g.set_pose(P.COWER)


## Toutes les lueurs du yacht (et de son hélistation), éteintes ou rendues.
func blackout(on: bool) -> void:
	dark = on
	if not is_inside_tree():
		return
	var value := 0.0 if on or DayNight.night < 0.5 else 1.0
	for node in get_tree().get_nodes_in_group(IslandBuilder.STREET_LIGHTS):
		var g := node as GeometryInstance3D
		if g and (g.global_transform * g.get_aabb()).get_center().distance_to(global_position) < LIGHTS_RANGE:
			g.set_instance_shader_parameter(&"lights_on", value)
	if on:
		music.stop()


## L'échelle de corde pend de `top` (monde) : le Don grimpe.
func climb(top: Vector3) -> void:
	if climb_to > 0.0:
		return
	climb_to = maxf(to_local(top).y - DON_AT.y, 1.0)
	don.set_pose(P.CLIMB)
	don.rotation.y = 0.0
	ladder = MeshInstance3D.new()
	var kit := MeshKit.new()
	var rope := Color(0.75, 0.66, 0.45)
	for side: float in [-0.2, 0.2]:
		kit.add_box(Vector3(0.04, climb_to + 1.0, 0.04), Transform3D(Basis(), Vector3(side, (climb_to + 1.0) * 0.5, 0)), rope)
	for i in int(climb_to / 0.4) + 2:
		kit.add_box(Vector3(0.4, 0.04, 0.05), Transform3D(Basis(), Vector3(0, 0.3 + i * 0.4, 0)), rope.darkened(0.3))
	ladder.mesh = kit.commit(MeshKit.vertex_color_material())
	ladder.position = DON_AT + Vector3(0, 0, -0.35)
	add_child(ladder)


## Le Don est à bord : ni lui ni l'échelle.
func is_boarded() -> bool:
	return climb_to > 0.0 and climbed >= climb_to


func board_now() -> void:
	climb_to = maxf(climb_to, 1.0)
	climbed = climb_to
	don.visible = false
	if ladder:
		ladder.visible = false


func _physics_process(delta: float) -> void:
	for g in guests:
		g.animate(delta, 0.0)
	if don.visible:
		don.animate(delta, CLIMB_SPEED if climb_to > 0.0 else 0.0)
	if climb_to > 0.0 and climbed < climb_to:
		climbed += CLIMB_SPEED * delta
		don.position = DON_AT + Vector3.UP * climbed
		if climbed >= climb_to:
			board_now()
	if dark:
		# (Le cycle du jour rallume parfois tout le monde.)
		_relight -= delta
		if _relight <= 0.0:
			_relight = 0.5
			blackout(true)
