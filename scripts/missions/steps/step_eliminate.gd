class_name StepEliminate
extends MissionStep
## Éliminer une bande de Requins du Bitume postée au lieu `place` (+
## `offset`) : `count` Requins, plus le Grand Kévin si `boss`. Ils attaquent
## quand elle approche (ou tout de suite si `hostile`). Fini quand ils sont
## tous à terre. La bande est retenue sous le nom `crew`.

@export var place := ""
@export var offset := Vector3.ZERO
@export var count := 4
@export var boss := false
@export var crew: StringName = &"requins"
@export var hostile := false
@export var aggro_range := GangCrew.AGGRO_RANGE
## Répliques quand la bande ouvre le feu (une fois).
@export var provoke_lines := PackedStringArray()
## &"requins" ou &"barracudas" (acte 2) ; `open_ground` : sur un terre-plein.
@export var style := &"requins"
@export var open_ground := false
## Dernière vague d'une guerre de territoire (Les Affaires 3/6) : ils tirent
## en rafales (pistolets-mitrailleurs).
@export var rapid := false
## Temps pour en venir à bout (s, 0 : pas de limite), depuis le début de la
## mission (une contre-attaque).
@export var time_limit := 0.0
@export var late_text := "Trop tard !"
## Ils apparaissent au moins à cette distance du lieu (m) : une bande qui
## vient la chercher là où elle est (les hommes de Don Fortuna).
@export var clear := 0.0


func begin(run: MissionRun) -> void:
	if run.crew(crew) != null:
		return
	var c := run.spawn_crew(crew, run.resolve(place) + offset, count, boss, clear, style, open_ground)
	c.aggro_range = aggro_range
	c.rapid = rapid
	if hostile:
		c.provoke()


func target(run: MissionRun) -> Vector3:
	var c := run.crew(crew)
	if c == null:
		return Vector3.INF
	var g := c.nearest_alive(run.actor_position())
	return g.global_position + Vector3.UP * 0.6 if g else Vector3.INF


func objective(run: MissionRun) -> String:
	var c := run.crew(crew)
	if c == null:
		return text
	var left := c.alive_count()
	var chief := c.boss()
	if time_limit > 0.0:
		return "%s (%d) %s" % [text, left, StepGoTo.clock_text(maxf(time_limit - run.elapsed, 0.0))]
	if chief and chief.alive:
		return "%s (le Grand Kévin et %d Requins)" % [text, left - 1] if left > 1 else "%s (le Grand Kévin)" % text
	return "%s (%d)" % [text, left]


func tick(run: MissionRun, _delta: float) -> Result:
	var c := run.crew(crew)
	if c == null:
		run.fail_reason = "La bande a disparu."
		return Result.FAILED
	var said := "taunt_%s" % run.step
	if time_limit > 0.0 and run.elapsed > time_limit and c.alive_count() > 0:
		run.fail_reason = late_text
		return Result.FAILED
	if c.hostile and not run.vars.get(said, false):
		run.vars[said] = true
		run.missions.say(provoke_lines)
	return Result.DONE if c.alive_count() == 0 else Result.RUNNING
