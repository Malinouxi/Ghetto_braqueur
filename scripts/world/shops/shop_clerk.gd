class_name ShopClerk
extends Node3D
## Le vendeur d'une boutique, en tant que cible (groupe Combat.TARGET_GROUP,
## interface décrite dans combat.gd).
##
## - Braqué (« Viser » avec une arme à feu) : le braquage express commence
##   (ShopSite, Holdup).
## - Tant qu'il obéit (braquage en cours), les balles passent au-dessus de sa
##   tête : ce sont des coups de semonce, qui l'impressionnent.
## - Sinon on peut le blesser ou le tuer, comme un passant.

const HEALTH := 50.0

var site: ShopSite
var visual: CharacterVisual
var health := HEALTH
var alive := true


func _init() -> void:
	name = "Caissier"
	add_to_group(Combat.TARGET_GROUP)
	visual = CharacterVisual.new()
	visual.name = "Vendeur"
	add_child(visual)


func is_target_valid() -> bool:
	return alive


func can_take_hit() -> bool:
	return alive and not (site and site.holdup.is_active())


func aim_point() -> Vector3:
	return global_position + Vector3.UP * 1.25


func hit_capsule() -> Array:
	return [global_position + Vector3.UP * 0.25, global_position + Vector3.UP * 1.6, 0.3]


func is_threat() -> bool:
	return false


func take_hit(amount: float, from: Vector3, _direction: Vector3, _weapon: WeaponData) -> bool:
	if not alive:
		return false
	health -= amount
	if health <= 0.0:
		alive = false
		health = 0.0
		visual.set_pose(CharacterVisual.Pose.LIE)
		visual.blend_speed = 6.0
		if site:
			site.on_clerk_killed()
		return true
	visual.set_pose(CharacterVisual.Pose.COWER)
	if site:
		site.on_clerk_hurt(from)
	return false


func aimed_at(from: Vector3, by: Node3D) -> void:
	if alive and site:
		site.on_clerk_aimed(from, by)


## Un nouveau vendeur (après la mort du précédent).
func revive() -> void:
	alive = true
	health = HEALTH
	visual.set_pose(CharacterVisual.Pose.NONE, true)
