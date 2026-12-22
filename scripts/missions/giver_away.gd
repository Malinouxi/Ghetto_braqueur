class_name GiverAway
extends Node
## Le donneur n'est plus à sa place (il dîne, il conduit) : caché tant que ce
## nœud vit (props de la mission : rendu à la fin, réussie ou non).

var giver: MissionGiver


static func send(run: MissionRun, id: StringName) -> GiverAway:
	var g := run.missions.giver(id)
	if g == null:
		return null
	var away := GiverAway.new()
	away.giver = g
	g.visible = false
	run.missions.add_child(away)
	run.add_prop(away)
	return away


func _exit_tree() -> void:
	if is_instance_valid(giver):
		giver.visible = true
