class_name MissionFigure
extends Node3D
## Un personnage de mission debout quelque part (StepMeet) : il se tourne vers
## elle quand elle approche et parle avec les mains. Rien d'autre.

const NOTICE := 9.0

var visual: CharacterVisual
var _talking := 0.0
var _pose := CharacterVisual.Pose.NONE


func dress(look: CharacterLook, pose := CharacterVisual.Pose.NONE) -> void:
	_pose = pose
	visual = CharacterVisual.new()
	add_child(visual)
	visual.setup(look)
	visual.set_pose(pose, true)


func talk(seconds := 12.0) -> void:
	_talking = seconds


func _process(delta: float) -> void:
	if visual == null:
		return
	_talking = maxf(_talking - delta, 0.0)
	visual.set_pose(CharacterVisual.Pose.TALK if _talking > 0.0 else _pose)
	visual.animate(delta, 0.0)
	var p := get_tree().get_first_node_in_group(&"player") as Node3D
	if p and p.global_position.distance_to(global_position) < NOTICE:
		var to := p.global_position - global_position
		if Vector2(to.x, to.z).length() > 0.3:
			rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-5.0 * delta))
