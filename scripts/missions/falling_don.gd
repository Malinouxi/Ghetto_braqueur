class_name FallingDon
extends Node3D
## Don Fortuna, jeté de son propre hélicoptère : il tombe en battant des bras
## (et en chantant), jusqu'à l'eau ou au sol.

const GRAVITY := 11.0

var map: IslandMap
var velocity := Vector3.ZERO
var visual: CharacterVisual
var done := false


static func drop(parent: Node, on: IslandMap, at: Vector3, v: Vector3) -> FallingDon:
	var d := FallingDon.new()
	d.name = "DonQuiTombe"
	d.map = on
	d.velocity = v
	d.position = at
	parent.add_child(d)
	d.visual = CharacterVisual.new()
	d.add_child(d.visual)
	d.visual.setup(MissionCatalog.look(&"fortuna"))
	d.visual.set_pose(CharacterVisual.Pose.FLAIL, true)
	return d


func _physics_process(delta: float) -> void:
	if done:
		return
	velocity.y -= GRAVITY * delta
	position += velocity * delta
	rotation.x += 2.2 * delta
	visual.animate(delta, 0.0)
	var ground := map.ground_at(position.x, position.z) if map else 0.0
	var sea := Sea.height_at(position.x, position.z)
	if position.y > maxf(ground, sea):
		return
	done = true
	if sea > ground:
		Sea.splash(Vector3(position.x, sea, position.z), 2.0)
		visible = false
	else:
		position.y = ground
		rotation.x = 0.0
		visual.set_pose(CharacterVisual.Pose.LIE, true)
