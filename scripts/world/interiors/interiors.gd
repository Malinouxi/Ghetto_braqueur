class_name Interiors
extends Node3D
## Les intérieurs visitables (jalon « Intérieurs », phase 3 du plan
## « Évolution du monde ») : la mairie, le musée, l'école, le bunker de la
## base militaire. Façon années 90 : devant la porte, le bouton Action devient
## « Entrer : Mairie » ; fondu au noir, et elle se retrouve dans l'intérieur,
## construit sous le bâtiment à DEPTH (rien d'autre n'est là-dessous).
##
## Dedans (`inside`) : éclairage à part (DayNight), ni pluie ni bruits de la
## rue (Weather, MusicDirector), caméra courte qui ne dessine rien de l'île
## (CameraRig.set_indoors), pas de nage ni de chute hors du monde (Player). La
## ville continue de vivre autour de la porte : passants, circulation, police
## et GPS suivent la porte (surface()) et pas sa position à −500 m.
##
## Elle ressort par la même porte. Réapparue ailleurs (morte, arrêtée,
## téléportée), elle n'est plus dedans.

## Profondeur des intérieurs (m).
const DEPTH := -500.0
## Au-dessus de ça, elle n'est plus dedans (réapparue dehors).
const SURFACE_FROM := DEPTH * 0.5
## Tombée sous le plancher (ça ne devrait pas arriver) : remise à l'entrée.
const FALL_BELOW := DEPTH - 30.0
## Fondu au noir (s), et noir tenu le temps de poser la scène.
const FADE := 0.25
const HOLD := 0.12
const ENTER_HINT := "Entrer : %s"
const EXIT_HINT := "Sortir"

## Le gestionnaire de l'île (null hors de l'île).
static var current: Interiors
## Elle est dans un intérieur.
static var inside := false
## L'intérieur où elle est (null dehors). Remis à null à la sortie de l'arbre.
static var here: Interior
## La porte par laquelle elle est entrée (Interior.doors) : la ville l'attend là.
static var door_index := 0

var world: IslandWorld
var map: IslandMap
var list: Array[Interior] = []
## Fondu en cours (on ne repasse pas la porte pendant ce temps).
var busy := false

var _layer: CanvasLayer
var _black: ColorRect


## Le plan intérieur d'un genre de bâtiment (LandmarkModel), ou null.
static func plan_for(kind: StringName) -> InteriorPlan:
	match kind:
		LandmarkModel.MAIRIE:
			return MairiePlan.new()
		LandmarkModel.MUSEE:
			return MuseePlan.new()
		LandmarkModel.ECOLE:
			return EcolePlan.new()
		LandmarkModel.BASE:
			return BasePlan.new()
		ServiceModel.COMMISSARIAT:
			return CommissariatPlan.new()
		ServiceModel.HOPITAL:
			return HopitalPlan.new()
		LandmarkModel.EGLISE:
			return EglisePlan.new()
		LandmarkModel.PLANQUE:
			return PlanquePlan.new()
		LandmarkModel.DISCO:
			return DiscoPlan.new()
	return null


## Remet l'état à zéro (sortie de l'île, tests).
static func reset() -> void:
	inside = false
	here = null
	door_index = 0


## Ce que la ville suit d'elle : sa position, ou la porte du bâtiment où
## elle est (passants, circulation, police, GPS).
static func surface(p: Vector3) -> Vector3:
	if inside and here and is_instance_valid(here):
		return here.doors[clampi(door_index, 0, here.doors.size() - 1)]["outside"]
	return p


func _ready() -> void:
	current = self
	reset()
	if map:
		for svc in map.services:
			var plan := plan_for(svc.kind)
			if plan == null:
				continue
			var it := Interior.create(plan, svc, map)
			add_child(it)
			list.append(it)
	_layer = CanvasLayer.new()
	_layer.layer = 40
	_layer.visible = false
	add_child(_layer)
	_black = ColorRect.new()
	_black.color = Color(0.0, 0.0, 0.0)
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_STOP
	_layer.add_child(_black)


func _exit_tree() -> void:
	if current == self:
		current = null
		reset()


## La porte devant laquelle elle est : celle d'un bâtiment dehors, une
## sortie dedans. {"interior": Interior, "door": numéro}, ou {} si aucune.
func portal_near(p: Vector3) -> Dictionary:
	if busy:
		return {}
	if inside:
		var i := here.exit_near(p) if here else -1
		return {"interior": here, "door": i} if i >= 0 else {}
	for it in list:
		var i := it.door_near(p)
		if i >= 0:
			return {"interior": it, "door": i}
	return {}


## Texte du bouton Action devant la porte `portal` (portal_near).
static func hint_for(portal: Dictionary) -> String:
	var it: Interior = portal["interior"]
	var i: int = portal["door"]
	if inside:
		return EXIT_HINT if i == 0 else "%s (%s)" % [EXIT_HINT, String(it.doors[i]["name"]).to_lower()]
	return ENTER_HINT % (it.plan.title if i == 0 else "%s (%s)" % [it.plan.title, String(it.doors[i]["name"]).to_lower()])


## Passe la porte `portal` (portal_near) : entrer ou sortir.
func use(portal: Dictionary) -> void:
	if inside:
		leave(portal["door"])
	else:
		enter(portal["interior"], portal["door"])


## L'intérieur d'un genre (LandmarkModel), ou null.
func find(kind: StringName) -> Interior:
	for it in list:
		if it.plan.kind == kind:
			return it
	return null


## Entre dans `it` par sa porte `door`.
func enter(it: Interior, door := 0) -> void:
	if busy or it == null:
		return
	door_index = door
	await _through(it.entry_transform(door), it)
	EventBus.interior_entered.emit(it)


## Sort par la porte `door` (−1 : celle par laquelle elle est entrée).
func leave(door := -1) -> void:
	if busy or not inside:
		return
	var it := here
	var i := door_index if door < 0 else door
	await _through(it.outside_transform(i), null)
	EventBus.interior_exited.emit(it)


## Entre tout de suite, sans fondu (captures, tests), par la porte principale
## ou posée en `xform`.
func jump(it: Interior, xform := Transform3D.IDENTITY) -> void:
	var player := world.player if world else null
	door_index = 0
	if player:
		player.place(it.entry_transform() if xform == Transform3D.IDENTITY else xform)
	_set_inside(it)


## Fondu au noir, elle passe en `xform`, l'intérieur `it` (null : dehors).
func _through(xform: Transform3D, it: Interior) -> void:
	busy = true
	var player := world.player if world else null
	if player:
		player.process_mode = Node.PROCESS_MODE_DISABLED
	_layer.visible = true
	_black.modulate.a = 0.0
	SoundKit.ui(&"portiere_ferme", -10.0)
	await create_tween().tween_property(_black, "modulate:a", 1.0, FADE).finished
	if player:
		player.place(xform)
	_set_inside(it)
	await get_tree().create_timer(HOLD).timeout
	if player:
		player.process_mode = Node.PROCESS_MODE_INHERIT
	await create_tween().tween_property(_black, "modulate:a", 0.0, FADE).finished
	_layer.visible = false
	busy = false


func _set_inside(it: Interior) -> void:
	if here and is_instance_valid(here) and here != it:
		here.set_active(false)
	here = it
	inside = it != null
	if it:
		it.set_active(true)
	if world and world.player:
		world.player.camera_rig.set_indoors(inside)


func _physics_process(_delta: float) -> void:
	if not inside or busy or world == null or world.player == null:
		return
	var p := world.player.global_position
	if p.y > SURFACE_FROM:
		# Réapparue dehors (hôpital, commissariat, téléportation).
		var it := here
		_set_inside(null)
		EventBus.interior_exited.emit(it)
	elif p.y < FALL_BELOW and here:
		world.player.place(here.entry_transform())
