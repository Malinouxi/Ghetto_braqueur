class_name StepServe
extends MissionStep
## « La serveuse » (Acte 4, 4/6) : à bord de *La Dolce Mafia*, déguisée, elle
## passe avec son plateau aux endroits `spots` (repère du yacht : x, z ; sur le
## pont) et s'y arrête `serve_time` s, pendant que les gardes en smoking la
## regardent (`Disguise`). Démasquée : raté. Fini quand tout est repéré.

const REACH := 1.7
const STILL := 1.2

@export var spots: Array[Vector2] = [Vector2(2.8, 14.6), Vector2(-4.0, 3.0), Vector2(0.0, -15.0), Vector2(4.0, -4.0)]
@export var spot_texts := PackedStringArray()
## Ce qu'elle entend à chaque endroit (« qui|texte »).
@export var gossip := PackedStringArray()
@export var serve_time := 3.0
@export var outfit: StringName = &"serveuse"
## Le grand soir (5/6) : les invités sont là (YachtParty), et si on la
## démasque, la fusillade commence (`run.vars["demasquee"]`) au lieu de rater.
@export var party := false
## Le dernier endroit est inutile si Luz est de l'équipe.
@export var luz_does_last := false
@export var board_text := "Monte à bord par l'échelle de la poupe"
@export var blown_text := "Démasquée ! « Depuis quand les serveuses ont des étoiles ? »"

## Les gardes : [x, z, cap relatif au yacht].
const POSTS := [[3.0, 21.0, 0.0], [-3.3, 13.8, PI * 0.5], [-4.05, -6.0, PI], [2.6, -14.5, PI]]


func _key(run: MissionRun) -> String:
	return "service_%s" % run.step


func guards(run: MissionRun) -> SiteGuards:
	var v: Variant = run.vars.get(_key(run))
	return v as SiteGuards if is_instance_valid(v) and not (v as Node).is_queued_for_deletion() else null


## Un point du pont du yacht, dans le monde.
static func deck(map: IslandMap, at: Vector2) -> Vector3:
	return yacht(map) * Vector3(at.x, Seaside.MAFIA_DECK, at.y)


static func yacht(map: IslandMap) -> Transform3D:
	var y: Dictionary = map.marina["mafia"]
	return Transform3D(Basis(Vector3.UP, y["yaw"]), y["position"])


## Sur l'eau, derrière l'échelle de la poupe.
static func stern(map: IslandMap) -> Vector3:
	return yacht(map) * Vector3(2.2, 0.0, 34.0)


static func on_board(map: IslandMap, p: Vector3) -> bool:
	var local := yacht(map).affine_inverse() * p
	return absf(local.x) < 5.0 and absf(local.z) < 25.0 and p.y > Seaside.MAFIA_DECK - 0.6


func begin(run: MissionRun) -> void:
	run.vars[_key(run) + "_n"] = int(run.vars.get(_key(run) + "_n", 0))
	run.vars[_key(run) + "_t"] = 0.0
	Outfits.give(outfit)
	Outfits.wear(outfit)
	Outfits.clean(outfit)
	GameState.arsenal.select(Arsenal.FISTS)
	# Toujours une équipe neuve : les anciens gardes la connaissent.
	var old := guards(run)
	if old:
		old.queue_free()
	var g := post_guards(run.world())
	run.missions.add_child(g)
	g.spawn_posts()
	run.add_prop(g)
	run.vars[_key(run)] = g
	run.vars["yacht_gardes"] = g
	run.vars.erase("demasquee")
	if party:
		YachtParty.ensure(run)
	var p := run.player()
	if p:
		p.set_tray(true)


## Les gorilles du Don en smoking, sur le pont (aussi pour la fête).
static func post_guards(world: IslandWorld) -> SiteGuards:
	var points := []
	var yaws := []
	var base := yacht(world.map)
	var turn := base.basis.get_euler().y
	for spec: Array in POSTS:
		points.append(base * Vector3(spec[0], Seaside.MAFIA_DECK, spec[1]))
		yaws.append(turn + float(spec[2]))
	var g := SiteGuards.create_site(world, "GardesDuYacht", points, yaws, &"smoking")
	g.solid_floors = true
	g.strict = true
	g.zone = base
	g.zone_half = Vector2(5.2, 25.0)
	return g


## Combien d'arrêts il lui faut.
func needed() -> int:
	return spots.size() - (1 if luz_does_last and Specialists.has(Specialists.PIRATE) else 0)


func done_count(run: MissionRun) -> int:
	return int(run.vars.get(_key(run) + "_n", 0))


func objective(run: MissionRun) -> String:
	var map := run.world().map
	if not on_board(map, run.actor_position()):
		return board_text
	var n := done_count(run)
	var what := spot_texts[n] if n < spot_texts.size() else text
	var g := guards(run)
	var doubt := roundi(g.disguise.suspicion * 100.0) if g else 0
	return "%s (%d / %d)%s" % [what, n + 1, needed(), " · soupçons : %d %%" % doubt if doubt > 0 else ""]


func target(run: MissionRun) -> Vector3:
	var map := run.world().map
	if not on_board(map, run.actor_position()):
		for ladder in map.ladders:
			if ladder.get("site") == &"mafia":
				return ladder["position"]
	return deck(map, spots[mini(done_count(run), spots.size() - 1)])


func target_radius(_run: MissionRun) -> float:
	return 1.2


func flies_there(_run: MissionRun) -> bool:
	return true


func tick(run: MissionRun, delta: float) -> Result:
	var g := guards(run)
	var p := run.player()
	if g == null or p == null:
		run.fail_reason = "Le yacht a levé l'ancre."
		return Result.FAILED
	if g.disguise.blown or (g.hostile and on_board(run.world().map, p.global_position)):
		if party:
			run.vars["demasquee"] = true
			return Result.DONE
		run.fail_reason = blown_text
		return Result.FAILED
	var n := done_count(run)
	if n >= needed():
		return Result.DONE
	var at := deck(run.world().map, spots[n])
	var close := Vector2(at.x - p.global_position.x, at.z - p.global_position.z).length() < REACH \
			and absf(at.y - p.global_position.y) < 1.2 and p.vehicle == null
	var key := _key(run) + "_t"
	if close and p.velocity.length() < STILL:
		run.vars[key] = float(run.vars.get(key, 0.0)) + delta
		if float(run.vars[key]) >= serve_time:
			run.vars[key] = 0.0
			run.vars[_key(run) + "_n"] = n + 1
			if n < gossip.size():
				run.missions.say(PackedStringArray([gossip[n]]))
			if n + 1 >= needed():
				return Result.DONE
	return Result.RUNNING


func finish(run: MissionRun) -> void:
	var p := run.player()
	if p:
		p.set_tray(false)


## Capture : à bord, à la poupe.
func stage(run: MissionRun) -> void:
	var base := yacht(run.world().map)
	run.player().respawn_at(Transform3D(base.basis, base * Vector3(1.5, Seaside.MAFIA_DECK + 0.3, 20.0)))
