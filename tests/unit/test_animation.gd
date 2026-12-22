extends TestSuite
## Refonte des animations : marche et course posées au sol, gestes (coups, recul,
## réception, volant), fondus d'une pose à l'autre, et accord entre le shader
## (character.gdshader) et sa copie en GDScript (CharacterPoses).


func _visual() -> CharacterVisual:
	var v := CharacterVisual.new()
	v.setup(CharacterLook.marisol())
	add_node(v)
	return v


## Code d'une fonction, dans une écriture commune au shader et à GDScript.
static func _body_of(path: String, start: String) -> String:
	var code := FileAccess.get_file_as_string(path)
	var from := code.find(start)
	var out := ""
	for raw: String in code.substr(from).split("\n").slice(1):
		if raw == "}" or raw == "":
			break
		var line := raw.strip_edges()
		if line.begins_with("//") or line.begins_with("#"):
			continue
		for pair: Array in [["float ", ""], ["var ", ""], [":=", "="], ["lerpf(", "mix("], ["maxf(", "max("], ["minf(", "min("],
				["Vector3(", "vec3("], [";", ""]]:
			line = line.replace(pair[0], pair[1])
		out += line + "\n"
	return out


## Les jambes sont recopiées du shader : mêmes formules, au chiffre près.
func test_legs_match_the_shader() -> void:
	for f: Array in [["vec3 leg_cycle(", "static func leg_cycle("], ["float lowest(", "static func lowest("],
			["float strike_curve(", "static func strike_curve("]]:
		var glsl := _body_of("res://shaders/character.gdshader", f[0])
		assert_true(glsl.length() > 40, "%s : trouvée" % f[0])
		assert_eq(_body_of("res://scripts/combat/character_poses.gd", f[1]), glsl, "%s : la même des deux côtés" % f[0])


## Le bassin monte et descend pour que le pied d'appui touche le sol : jamais
## enfoncé, et en l'air seulement en courant.
func test_feet_on_the_ground() -> void:
	for gait: float in [0.0, 0.3, 1.0, 1.5, 2.0]:
		var touching := 0
		for i in 32:
			var ph := TAU * i / 32.0
			var walk := minf(gait, 1.0)
			var run := maxf(gait - 1.0, 0.0)
			var low := minf(CharacterPoses.lowest(CharacterPoses.leg_cycle(ph, walk, run)),
					CharacterPoses.lowest(CharacterPoses.leg_cycle(ph + PI, walk, run)))
			var lift: Vector3 = CharacterPoses.locomotion(ph, gait)["lift"]
			assert_between(low + lift.y, -0.001 if gait >= 1.0 else -0.03, 0.08, "allure %.1f, pas %d" % [gait, i])
			assert_between(lift.y, -0.2, 0.12, "le bassin ne saute pas")
			if low + lift.y < 0.005:
				touching += 1
		if gait > 0.0 and gait <= 1.0:
			assert_eq(touching, 32, "en marchant, toujours un pied au sol (allure %.1f)" % gait)
		elif gait >= 2.0:
			assert_between(touching, 4, 24, "en courant, elle s'envole entre deux appuis")


## Le genou ne plie que d'un côté et la jambe d'appui reste presque tendue.
func test_knees() -> void:
	for i in 64:
		var ph := TAU * i / 64.0
		for run: float in [0.0, 1.0]:
			assert_between(CharacterPoses.leg_cycle(ph, 1.0, run).y, -2.0, 0.0, "genou plié vers l'arrière")
	assert_true(CharacterPoses.leg_cycle(PI * 0.5, 1.0, 0.0).y > -0.25, "talon posé, jambe presque tendue")
	assert_true(CharacterPoses.leg_cycle(-0.5, 1.0, 0.0).y < -0.7, "genou plié en passant la jambe")


## D'une pose à l'autre sans repasser par la marche ; retour à la marche en
## douceur.
func test_poses_blend_directly() -> void:
	var v := _visual()
	v.set_pose(CharacterVisual.Pose.PHONE, true)
	v.set_pose(CharacterVisual.Pose.TALK)
	v.animate(0.05, 0.0)
	assert_eq(v.pose, CharacterVisual.Pose.TALK)
	assert_eq(v.from_pose, CharacterVisual.Pose.PHONE, "elle quitte le téléphone")
	for i in 40:
		v.animate(0.05, 0.0)
	assert_eq(v.from_pose, CharacterVisual.Pose.NONE, "fondu fini")
	assert_almost(v.pose_weight(), 1.0)
	v.set_pose(CharacterVisual.Pose.NONE)
	v.animate(0.05, 0.0)
	assert_between(v.pose_weight(), 0.5, 0.95, "elle revient à la marche peu à peu")
	for i in 40:
		v.animate(0.05, 0.0)
	assert_eq(v.pose, CharacterVisual.Pose.NONE)
	# Un choc en plein fondu : la nouvelle pose prend la place, sans blocage.
	v.set_pose(CharacterVisual.Pose.AIM_ONE)
	v.animate(0.05, 0.0)
	v.set_pose(CharacterVisual.Pose.FLAIL, false, true)
	for i in 40:
		v.animate(0.05, 0.0)
	assert_eq(v.pose, CharacterVisual.Pose.FLAIL)
	assert_almost(v.pose_weight(), 1.0)


## Un coup : armé derrière, tendu au moment du choc, ramené ; la main suit.
func test_strikes_have_a_wind_up() -> void:
	var v := _visual()
	v.set_pose(CharacterVisual.Pose.PUNCH, true)
	v.strike(0.3)
	var armed := v.hand().origin.z
	for i in 13:
		v.animate(0.01, 0.0)
	var hit := v.hand().origin.z
	assert_true(hit < armed - 0.25, "le poing part vers l'avant : %.2f puis %.2f" % [armed, hit])
	for i in 30:
		v.animate(0.01, 0.0)
	assert_true(v.hand().origin.z > hit + 0.05, "il revient en garde")
	v.strike(0.3, true)
	v.animate(0.12, 0.0)
	assert_true(v.gestures().x < 0.0, "le gauche")
	# Au moment du choc de Combat, le bras est presque tendu.
	assert_true(CharacterPoses.strike_curve(Combat.SWING_HIT / Combat.SWING_TIME) > 0.9, "le choc tombe juste")


func test_recoil_landing_and_flinch_fade() -> void:
	var v := _visual()
	v.set_pose(CharacterVisual.Pose.AIM_ONE, true)
	var aim := v.hand().origin.y
	v.recoil(1.0)
	v.animate(0.01, 0.0)
	assert_true(v.hand().origin.y > aim + 0.05, "l'arme monte")
	v.set_pose(CharacterVisual.Pose.NONE, true)
	v.flinch()
	v.land(1.0)
	v.animate(0.12, 0.0)
	assert_true(v.gestures().y < 0.0, "elle encaisse")
	assert_true(v.gestures().z > 0.5, "les genoux fléchissent")
	for i in 60:
		v.animate(0.02, 0.0)
	assert_eq(v.gestures(), Vector4.ZERO, "tout s'efface")


## Penche en avant quand elle démarre, en arrière quand elle freine, pas du
## tout quand on la téléporte.
func test_momentum() -> void:
	var v := _visual()
	for i in 10:
		v.animate(1.0 / 60.0, i * 0.4)
	assert_true(v.momentum() < -0.05, "en avant : %.2f" % v.momentum())
	for i in 10:
		v.animate(1.0 / 60.0, 4.0 - i * 0.4)
	assert_true(v.momentum() > 0.03, "en arrière : %.2f" % v.momentum())
	for i in 60:
		v.animate(1.0 / 60.0, 0.4)
	assert_almost(v.momentum(), 0.0, 0.01)
	v.animate(1.0 / 60.0, 500.0)
	assert_almost(v.momentum(), 0.0, 0.01, "téléportation")


## Chaque pose de l'enum a sa branche dans le shader.
func test_every_pose_is_drawn() -> void:
	var code := FileAccess.get_file_as_string("res://shaders/character.gdshader")
	for id: int in CharacterVisual.Pose.values():
		if id != CharacterVisual.Pose.NONE and id != CharacterVisual.Pose.RELOAD:
			assert_true(code.contains("(id == %d)" % id), "pose %d dans le shader" % id)
	assert_true(code.contains("const int RELOAD = %d;" % CharacterVisual.Pose.RELOAD))
	assert_true(CharacterVisual.Pose.size() < 64, "la pose quittée est rangée au-dessus de 64")
