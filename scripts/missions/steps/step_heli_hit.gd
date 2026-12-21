class_name StepHeliHit
extends MissionStep
## Le contrat Béton (Cabines 6/6, le Notaire) : abattre l'hélicoptère du
## promoteur (PromoterHeli), posé sur l'hélistation `site` (« hopital »),
## avant qu'il ne soit trop loin. L'hélicoptère qui y attend d'habitude
## (AircraftSpots) est retiré le temps de la mission (il revient quand elle
## est loin). Il file vers `heading` (décalage, m).

@export var site: StringName = &"hopital"
@export var file := "colibri"
@export var heading := Vector3(0, 0, 800)
@export var escaped_text := "Don Ladrillo s'est envolé vers Miami. Le Notaire déchire le contrat."


func begin(run: MissionRun) -> void:
	var world := run.world()
	var map := world.map if world else null
	var pad := pad_of(map, site)
	var at := Helipads.heli_transform(pad) if not pad.is_empty() else Transform3D(Basis(), run.actor_position())
	var heli := PromoterHeli.create(file, map, at, at.origin + heading)
	if world and world.aircraft_spots:
		var spots := world.aircraft_spots
		for i in spots.spots.size():
			if (spots.spots[i]["position"] as Vector3).distance_to(at.origin) > 6.0:
				continue
			spots.held[i] = heli.get_instance_id()
			var craft := spots.crafts[i]
			if is_instance_valid(craft) and craft.driver == null:
				craft.queue_free()
				spots.crafts[i] = null
	run.missions.add_child(heli)
	run.add_prop(heli)
	run.vars["helico"] = heli


static func pad_of(map: IslandMap, which: StringName) -> Dictionary:
	if map == null:
		return {}
	for pad: Dictionary in map.helipads:
		if pad["site"] == which:
			return pad
	return {}


func heli(run: MissionRun) -> PromoterHeli:
	var h: Variant = run.vars.get("helico")
	return h as PromoterHeli if h != null and is_instance_valid(h) else null


func tick(run: MissionRun, delta: float) -> Result:
	var h := heli(run)
	if h == null:
		run.fail_reason = escaped_text
		return Result.FAILED
	if h.is_down():
		return Result.DONE
	if h.escaped():
		run.fail_reason = escaped_text
		return Result.FAILED
	h.advance(delta, run.actor_position())
	return Result.RUNNING


func objective(run: MissionRun) -> String:
	var h := heli(run)
	if h == null:
		return text
	if h.state == PromoterHeli.State.WAIT:
		return "%s · il attend sur le toit (%d s)" % [text, ceili(h.timer)]
	return "%s · abats-le avant qu'il soit loin (%d %%)" % [text, roundi(h.health / PromoterHeli.HEALTH * 100.0)]


func target(run: MissionRun) -> Vector3:
	var h := heli(run)
	return h.global_position if h else Vector3.INF


func flies_there(run: MissionRun) -> bool:
	var h := heli(run)
	return h != null and h.state != PromoterHeli.State.WAIT
