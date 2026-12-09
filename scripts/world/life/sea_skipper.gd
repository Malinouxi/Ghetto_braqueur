class_name SeaSkipper
extends Node
## Patron d'un bateau au large (J7, SeaTraffic) : il suit sa voie sur la
## boucle des bateaux, sur rails (le bateau n'a pas de physique), posé sur la
## houle, penché dans les virages.
##
## Il ralentit derrière un autre bateau de sa voie et s'arrête devant
## l'héroïne (à la nage ou en bateau) ou quand elle se colle à sa coque : elle
## peut alors monter à bord. Braqué, il saute à l'eau sans demander son reste
## et le bateau repasse en physique (SeaTraffic en remet un autre plus tard,
## loin d'elle).

## Freinage et accélération (m/s²).
const BRAKE := 4.0
const ACCEL := 1.5
## Il s'arrête à cette distance de ce qui est devant lui (m).
const STOP_GAP := 6.0
## Ce qui est devant, à moins de ça (m), le fait ralentir.
const LOOK_AHEAD := 90.0
## Elle à moins de ça de la coque (m) : il s'arrête et attend.
const HOLD_DISTANCE := 7.0
const HOLD_TIME := 2.0
## Assez lent pour qu'elle monte à bord (m/s).
const BOARD_SPEED := 1.5
## Le nez se lève en vitesse (rad, à pleine vitesse, × data.planing).
const PLANING_PITCH := 0.07
const DIVE_LINES: Array[String] = [
	"Le patron saute à l'eau : « ¡Mi barco ! Je n'ai même pas fini de le payer ! »",
	"Le patron plonge : « Prenez-le, il est assuré ! Enfin, je crois... »",
	"Le patron à la flotte : « Ma femme va me tuer ! »",
]

var sea_traffic: SeaTraffic
var boat: Boat
var visual: CharacterVisual
## Place dans la flotte (SeaTraffic.FLEET).
var slot := 0
## Abscisse sur la boucle (m), sens de marche (±1), voie (m à sa droite).
var s := 0.0
var dir := 1
var lane := 8.0
var cruise := 5.0
var speed := 0.0
var gone := false
## Il attend (elle est collée à lui) encore ce temps (s).
var held := 0.0
var _yaw := NAN


func setup(new_traffic: SeaTraffic, new_boat: Boat, look: CharacterLook) -> void:
	sea_traffic = new_traffic
	boat = new_boat
	name = "Patron"
	boat.add_child(self)
	visual = CharacterVisual.new()
	visual.name = "Barreur"
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.visibility_range_end = 120.0
	boat.seat_parent().add_child(visual)
	visual.setup(look)
	visual.set_pose(TrafficCar.seated_pose(boat.data), true)
	visual.position = TrafficCar.seat_position(boat.data, look.height)
	boat.set_driver(self)
	boat.set_on_rails(true)


## Avance d'une image : vitesse voulue (ce qu'il y a devant, l'héroïne), puis
## pose sur la houle si `pose` (près de la caméra).
func advance(delta: float, gap: float, heroine_gap: float, pose: bool) -> void:
	held = maxf(held - delta, 0.0)
	if heroine_gap < HOLD_DISTANCE:
		held = HOLD_TIME
	var target := cruise
	if held > 0.0:
		target = 0.0
	elif gap < LOOK_AHEAD:
		target = minf(target, sqrt(2.0 * BRAKE * maxf(gap - STOP_GAP, 0.0)))
	speed = move_toward(speed, target, (ACCEL if target > speed else BRAKE) * delta)
	s = wrapf(s + speed * dir * delta, 0.0, sea_traffic.length)
	if pose:
		boat.visible = true
		boat.rail_move(pose_transform(delta), speed, 0.0)
	else:
		boat.visible = false
		_yaw = NAN


## Où il est sur sa voie, posé sur la houle : cap de la route, gîte dans les
## virages, nez levé en vitesse.
func pose_transform(delta: float) -> Transform3D:
	var p := sea_traffic.lane_point(s, dir, lane)
	var t := sea_traffic.tangent_at(s) * dir
	var yaw := atan2(-t.x, -t.y)
	var turn := 0.0 if is_nan(_yaw) or delta <= 0.0 else wrapf(yaw - _yaw, -PI, PI) / delta
	_yaw = yaw
	var d := boat.data
	var bank := clampf(atan(speed * turn / 9.81), -d.bank, d.bank)
	var top := maxf(d.top_speed_kmh / 3.6, 1.0)
	var planing := d.planing * clampf(speed / top * 2.0, 0.0, 1.0)
	var slope := Sea.slope_at(p.x, p.y) * 0.6
	var tilt := Basis.from_euler(Vector3(-slope.y, 0.0, slope.x))
	var basis := tilt * Basis(Vector3.UP, yaw) * Basis.from_euler(Vector3(planing * PLANING_PITCH, 0.0, bank))
	return Transform3D(basis, Vector3(p.x, Sea.height_at(p.x, p.y) + planing * 0.15, p.y))


## Peut-elle monter à bord (presque arrêté, encore à la barre) ?
func can_be_carjacked() -> bool:
	return not gone and visual != null and absf(speed) < BOARD_SPEED


## L'héroïne monte à bord : il saute à l'eau, le bateau repasse en physique.
func carjacked(by: Node3D) -> void:
	if gone:
		return
	gone = true
	var side := boat.global_transform * Vector3(-boat.data.body_size.x * 0.5 - 1.2, 0.0, 0.0)
	if Sea.active():
		Sea.splash(Vector3(side.x, Sea.height_at(side.x, side.z), side.z), 1.3)
	if visual:
		visual.queue_free()
		visual = null
	boat.visible = true
	boat.set_on_rails(false, Vector3.ZERO)
	if boat.driver == self:
		boat.set_driver(null)
	sea_traffic.skipper_lost(self)
	EventBus.toast_requested.emit(DIVE_LINES[randi() % DIVE_LINES.size()])
	EventBus.crime_committed.emit(&"braquage_bateau", boat.global_position, 2, by)
	queue_free()
