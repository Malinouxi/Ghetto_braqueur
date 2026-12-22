class_name HitHeli
extends PoliceHeli
## L'hélicoptère des tueurs de Don Fortuna (« Partie de golf avec le Don »,
## Acte 4, 3/6) : il vole et tire comme celui de la police (cercle, rafales
## depuis la porte), sans projecteur ni sirène, et il la voit toute seule (un
## toit, l'eau la cachent). Il finit par rompre (`leave`) et disparaît au loin.

const MODEL := "padrino"
const BLACK := Color(0.09, 0.08, 0.1)
const KILL_TEXT := "Accident de golf"
## Moins adroit que la police : il faut avoir le temps de courir.
const AIM := 0.42
const DAMAGE := 6.0
const LOOK_EVERY := 0.2
## Parti : retiré à cette distance d'elle (m).
const GONE := 380.0
## Le premier coup de feu, une fois en vue (s).
const WARNING := 3.0

var player: Player
var map: IslandMap

var _fx: CombatFx
var _look_timer := 0.0
var _her := Vector3.ZERO
var _her_v := Vector3.ZERO
var _spotted := false


static func spawn(parent: Node, who: Player, on: IslandMap, xform: Transform3D, speed := 0.0) -> HitHeli:
	var h := HitHeli.new()
	h.name = "TueursEnHelico"
	h.player = who
	h.map = on
	h.data = VehicleCatalog.aircraft(MODEL)
	h._install(parent, xform, speed)
	h.heli.name = "HelicoDesTueurs"
	h.heli.repaint(BLACK)
	h.heli.set_meta(&"mission_locked", true)
	h._fx = CombatFx.new()
	h._fx.name = "Tirs"
	h.add_child(h._fx)
	return h


func leave() -> void:
	leaving = true
	sees = false


func _physics_process(delta: float) -> void:
	if not is_instance_valid(heli) or player == null:
		return
	var at := player.vehicle.global_position if player.vehicle else player.global_position
	var v := player.vehicle.linear_velocity if player.vehicle else player.velocity
	if at.y < Interiors.SURFACE_FROM:
		# Entrée dans un bâtiment : il tourne au-dessus de la porte.
		at = Interiors.surface(at)
		v = Vector3.ZERO
	_her = at
	_her_v = v
	if leaving and heli.global_position.distance_to(at) > GONE:
		heli.queue_free()
		return
	_look_timer -= delta
	if _look_timer <= 0.0:
		_look_timer = LOOK_EVERY
		sees = _can_see()
		if sees and not _spotted:
			_spotted = true
			_shoot_cd = WARNING
	super(delta)


func _can_see() -> bool:
	if leaving or heli.is_wrecked() or player.is_down() or player.is_diving() or Interiors.inside:
		return false
	var chest := _chest()
	if eye().distance_to(chest) > SIGHT * Weather.sight() or not heli.is_inside_tree():
		return false
	_ray.from = eye()
	_ray.to = chest
	return heli.get_world_3d().direct_space_state.intersect_ray(_ray).is_empty()


func _chest() -> Vector3:
	return _her + Vector3.UP * (1.1 if player.vehicle else 1.25)


func _her_position() -> Vector3:
	return _her


func _her_velocity() -> Vector3:
	return _her_v


func _ground_height(p: Vector3) -> float:
	var h := map.height_at(p.x, p.z) if map else 0.0
	return maxf(h, Sea.height_at(p.x, p.z)) if Sea.active() else h


func _crew_look() -> CharacterLook:
	return SiteGuards.guard_look(_rng, &"securite")


## Il tire à vue, de jour comme de nuit ; pas de projecteur.
func _searchlight(_target: Vector3) -> void:
	pass


func _fire(at: Vector3) -> void:
	shot(_fx, self, player, at, _chest(), _her_v, SHOOT_RANGE, AIM, DAMAGE, KILL_TEXT, [heli.get_rid()], _rng)


## Une balle des tueurs, de `muzzle` vers elle : de moins en moins juste de
## loin, quand elle bouge, à bord d'un véhicule ; un mur l'arrête.
static func shot(fx: CombatFx, source: Node3D, who: Player, muzzle: Vector3, chest: Vector3, her_v: Vector3, reach: float,
		aim: float, amount: float, cause: String, own: Array[RID], rng: RandomNumberGenerator) -> void:
	var d := muzzle.distance_to(chest)
	var chance := lerpf(PoliceUnits.ACCURACY.x, PoliceUnits.ACCURACY.y, clampf(d / reach, 0.0, 1.0)) * aim
	chance *= 1.0 - clampf(her_v.length() / 16.0, 0.0, 0.5)
	if who.vehicle:
		chance *= 0.45
	var ray := PhysicsRayQueryParameters3D.create(muzzle, chest, Combat.SHOT_MASK)
	var skip := own.duplicate()
	skip.append(who.get_rid())
	if who.vehicle:
		skip.append(who.vehicle.get_rid())
	ray.exclude = skip
	var space := source.get_world_3d().direct_space_state
	var dir := (chest - muzzle).normalized()
	var stop := chest
	if rng.randf() < chance and not who.is_diving() and space.intersect_ray(ray).is_empty():
		who.hurt(amount, cause)
		fx.impact(chest, -dir, true)
	else:
		dir = Combat.spread(dir, 4.0, rng)
		ray.to = muzzle + dir * (d + 25.0)
		ray.exclude = own
		var wall := space.intersect_ray(ray)
		stop = wall["position"] if not wall.is_empty() else ray.to
		if not wall.is_empty():
			fx.impact(stop, wall["normal"], false)
		elif Sea.active() and stop.y < Sea.height_at(stop.x, stop.z):
			stop = PoliceUnits._water_hit(muzzle, stop)
	fx.muzzle_flash(muzzle, dir, 0.8)
	fx.tracer(muzzle, stop)
	fx.play(&"pm", muzzle, -2.0)
	EventBus.stimulus_emitted.emit(&"coup_de_feu", muzzle, 40.0, source)
