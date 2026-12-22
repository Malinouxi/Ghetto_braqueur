class_name StepFiesta
extends MissionStep
## « Fiesta en el yate » (Acte 4, 5/6), le bouquet : les masques tombent. Les
## gardes en smoking tirent, du renfort sort du salon, tout le yacht est dans
## le noir (si elle n'a pas été démasquée avant ; plus longtemps avec Luz), El
## Mudo couvre d'un chalutier (s'il est recruté), Concha a amené un hors-bord
## (de même). Pendant ce temps un hélicoptère noir vient cueillir le Don sur
## sa terrasse. Fini quand il décolle.

@export var dark_time := 26.0
@export var dark_time_luz := 45.0
@export var reinforcements_after := 13.0
@export var lend: StringName = &"pm"
@export var lend_ammo := 180
@export var speedboat: VehicleData
@export var perch_boat: VehicleData
@export var dark_lines := PackedStringArray()
@export var blown_lines := PackedStringArray()
@export var luz_line := "luz|(au bipeur) Panne générale. Rosita dit bonjour."
@export var concha_line := "concha|(au bipeur) Hors-bord devant l'échelle. Je ne coupe pas le moteur. Jamais."
@export var mudo_line := "mudo|(au bipeur) ..."

const HELI_FROM := Vector3(-330.0, 55.0, 340.0)
const HOVER := Vector3(0.0, 15.5, 11.3)
## Vue des gardes dans le noir (m).
const DARK_SIGHT := 9.0
const BOAT := &"horsbord"
## Le renfort : [x, z, cap].
const BACKUP := [[3.95, 9.0, PI], [-3.95, 9.0, PI], [3.95, -9.0, 0.0], [-3.95, -9.0, 0.0]]


static func guards(run: MissionRun) -> SiteGuards:
	var v: Variant = run.vars.get("yacht_gardes")
	return v as SiteGuards if is_instance_valid(v) and not (v as Node).is_queued_for_deletion() else null


static func heli(run: MissionRun) -> DonHeli:
	var v: Variant = run.vars.get("don_helico")
	return v as DonHeli if is_instance_valid(v) and not (v as Node).is_queued_for_deletion() else null


## Aire de l'aérodrome où il se pose.
static func airfield_spot(map: IslandMap) -> Vector3:
	for pad: Dictionary in map.helipads:
		if pad.get("site") == &"aerodrome":
			var frame := Transform3D(Basis(Vector3.UP, float(pad["yaw"])), pad["position"])
			var best: Vector3 = pad["position"]
			for k in 16:
				# À côté de l'aire, déjà prise par son hélicoptère.
				var at := frame * (Vector3(18.0, 0.0, 0.0).rotated(Vector3.UP, k * TAU / 16.0))
				at.y = map.ground_at(at.x, at.z)
				if absf(at.y - best.y) < 0.6 and map.coast_distance_at(at.x, at.z) > 10.0 and not Collectibles.in_building(map, at, 7.0) \
						and _parking_free(map, at):
					return at
			return best
	return map.landmark("Aérodrome")["position"]


## Ni avion ni hélicoptère garé là.
static func _parking_free(map: IslandMap, at: Vector3) -> bool:
	for spot: Dictionary in AircraftSpots.spots_of(map):
		if (spot["position"] as Vector3).distance_to(at) < 13.0:
			return false
	return true


static func call_heli(run: MissionRun) -> DonHeli:
	var map := run.world().map
	var y := StepServe.yacht(map)
	var h := DonHeli.fetch(map, y * HELI_FROM, y * HOVER, airfield_spot(map))
	run.missions.add_child(h)
	run.add_prop(h)
	run.vars["don_helico"] = h
	return h


func begin(run: MissionRun) -> void:
	var p := run.player()
	if p:
		p.set_tray(false)
	var party := YachtParty.ensure(run)
	party.panic()
	var blown := bool(run.vars.get("demasquee", false))
	var luz := Specialists.has(Specialists.PIRATE)
	var g := guards(run)
	if g == null:
		g = StepServe.post_guards(run.world())
		run.missions.add_child(g)
		g.spawn_posts()
		run.add_prop(g)
		run.vars["yacht_gardes"] = g
	g.dress_code = []
	g.kill_text = "Abattue à une fête où elle n'était pas invitée"
	run.vars["noir"] = 0.0 if blown else dark_time_luz if luz else dark_time
	run.vars["renfort"] = false
	run.vars["fete_debut"] = run.elapsed
	run.vars.erase("don_helico")
	if not blown:
		party.blackout(true)
	_see(run, blown)
	g.provoke()
	call_heli(run)
	if lend != &"":
		var loan := WeaponLoan.lend(lend, lend_ammo)
		run.missions.add_child(loan)
		run.add_prop(loan)
	var said := blown_lines if blown else dark_lines
	if luz and not blown:
		said = said + PackedStringArray([luz_line])
	var map := run.world().map
	var y := StepServe.yacht(map)
	if Specialists.has(Specialists.CHAUFFEUSE) and speedboat and run.vehicle(BOAT) == null:
		run.spawn_vehicle(BOAT, speedboat, Color(0, 0, 0, 0), Transform3D(y.basis * Basis(Vector3.UP, PI), y * Vector3(-4.5, 0.0, 31.0)))
		said = said + PackedStringArray([concha_line])
	if Specialists.has(Specialists.TIREUR) and perch_boat:
		_post_mudo(run, y)
		said = said + PackedStringArray([mudo_line])
	run.missions.say(said)


## El Mudo, debout sur le toit d'un chalutier, à tribord arrière.
func _post_mudo(run: MissionRun, y: Transform3D) -> void:
	var boat := run.spawn_vehicle(&"chalutier", perch_boat, Color(0, 0, 0, 0), Transform3D(Basis(), y * Vector3(46.0, 0.0, 12.0)))
	var m := Marksman.post(run.missions, boat.global_position + Vector3.UP * 3.0, y.origin)
	m.deck = boat
	run.add_prop(m)
	run.vars["mudo_yacht"] = m


func _see(run: MissionRun, lit: bool) -> void:
	for key: String in ["yacht_gardes", "yacht_renfort"]:
		var c: Variant = run.vars.get(key)
		if is_instance_valid(c):
			(c as GangCrew).sight = GangCrew.SIGHT if lit else DARK_SIGHT


func is_dark(run: MissionRun) -> bool:
	return float(run.vars.get("noir", 0.0)) > 0.0


func objective(run: MissionRun) -> String:
	var h := heli(run)
	var party := YachtParty.of(run)
	var now := text
	if h and h.leg == DonHeli.Leg.HOLD and party:
		now = "Le Don grimpe dans son hélicoptère !"
	return "%s%s" % [now, " · noir complet : %d s" % ceili(float(run.vars["noir"])) if is_dark(run) else ""]


func target(run: MissionRun) -> Vector3:
	return StepServe.yacht(run.world().map) * YachtParty.DON_AT


func shows_marker(_run: MissionRun) -> bool:
	return false


func flies_there(_run: MissionRun) -> bool:
	return true


func tick(run: MissionRun, delta: float) -> Result:
	advance(run, delta)
	var h := heli(run)
	var party := YachtParty.of(run)
	if h == null or party == null:
		run.fail_reason = "La fête est finie."
		return Result.FAILED
	if h.leg == DonHeli.Leg.HOLD:
		party.climb(h.global_position)
		if party.is_boarded():
			h.aboard = true
	return Result.DONE if h.leg == DonHeli.Leg.GO else Result.RUNNING


## Le noir, le renfort et l'hélicoptère.
func advance(run: MissionRun, delta: float) -> void:
	var h := heli(run)
	if h:
		h.advance(delta, run.actor_position())
	dim(run, delta)
	if not bool(run.vars["renfort"]) and run.elapsed - float(run.vars["fete_debut"]) > reinforcements_after:
		run.vars["renfort"] = true
		_send_backup(run)


## Le noir passe (aussi pendant StepDonFlight).
static func dim(run: MissionRun, delta: float) -> void:
	var left := float(run.vars.get("noir", 0.0))
	if left <= 0.0:
		return
	run.vars["noir"] = left - delta
	if left <= delta:
		relight(run)


static func relight(run: MissionRun) -> void:
	run.vars["noir"] = 0.0
	var party := YachtParty.of(run)
	if party and party.dark:
		party.blackout(false)
	for key: String in ["yacht_gardes", "yacht_renfort"]:
		var c: Variant = run.vars.get(key)
		if is_instance_valid(c):
			(c as GangCrew).sight = GangCrew.SIGHT


func _send_backup(run: MissionRun) -> void:
	var y := StepServe.yacht(run.world().map)
	var turn := y.basis.get_euler().y
	var points := []
	var yaws := []
	for spec: Array in BACKUP:
		points.append(y * Vector3(spec[0], Seaside.MAFIA_DECK, spec[1]))
		yaws.append(turn + float(spec[2]))
	var g := SiteGuards.create_site(run.world(), "RenfortDuYacht", points, yaws, &"smoking")
	g.dress_code = []
	g.solid_floors = true
	run.missions.add_child(g)
	g.spawn_posts()
	run.add_prop(g)
	run.vars["yacht_renfort"] = g
	_see(run, not is_dark(run))
	g.provoke()
	EventBus.toast_requested.emit("Du renfort sort du salon !")


func stage(run: MissionRun) -> void:
	var y := StepServe.yacht(run.world().map)
	run.player().respawn_at(Transform3D(y.basis, y * Vector3(1.5, Seaside.MAFIA_DECK + 0.3, 21.5)))
