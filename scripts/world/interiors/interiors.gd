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
	return null


## Remet l'état à zéro (sortie de l'île, tests).
static func reset() -> void:
	inside = false
	here = null


## Ce que la ville suit d'elle : sa position, ou la porte du bâtiment où
## elle est (passants, circulation, police, GPS).
static func surface(p: Vector3) -> Vector3:
	if inside and here and is_instance_valid(here):
		return here.door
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


## L'intérieur dont elle est devant la porte : celle du bâtiment dehors, celle
## de sortie dedans ; null sinon.
func portal_near(p: Vector3) -> Interior:
	if busy:
		return null
	if inside:
		return here if here and here.exit_near(p) else null
	for it in list:
		if it.door_near(p):
			return it
	return null


## Texte du bouton Action devant `it`.
static func hint_for(it: Interior) -> String:
	return EXIT_HINT if inside else ENTER_HINT % it.plan.title


## Passe la porte de `it` (entrer ou sortir).
func use(it: Interior) -> void:
	if inside:
		leave()
	else:
		enter(it)


## L'intérieur d'un genre (LandmarkModel), ou null.
func find(kind: StringName) -> Interior:
	for it in list:
		if it.plan.kind == kind:
			return it
	return null


func enter(it: Interior) -> void:
	if busy or it == null:
		return
	await _through(it.entry_transform(), it)
	EventBus.interior_entered.emit(it)


func leave() -> void:
	if busy or not inside:
		return
	var it := here
	await _through(it.outside, null)
	EventBus.interior_exited.emit(it)


## Entre ou sort tout de suite, sans fondu (captures, tests).
func jump(it: Interior, xform := Transform3D.IDENTITY) -> void:
	var player := world.player if world else null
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
