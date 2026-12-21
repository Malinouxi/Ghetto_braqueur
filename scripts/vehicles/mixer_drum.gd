class_name MixerDrum
extends MeshInstance3D
## La toupie d'une bétonnière (Cabines 4/6) : elle tourne sans cesse sur son
## axe (Z local), comme il se doit, tant qu'on la voit.

const SPEED := 1.6


func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end = 120.0


func _process(delta: float) -> void:
	if is_visible_in_tree():
		rotate_object_local(Vector3.BACK, SPEED * delta)
