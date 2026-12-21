class_name NeonSigns
extends RefCounted
## Enseignes au néon des façades (refonte « Rétro ») : enseignes verticales en
## lame au coin des bâtiments sur rue (HOTEL, CLUB, BAR...), rubans de néon le
## long du toit des hôtels. Plage, marina et centre-ville brillent ; au ghetto
## et au port, quelques enseignes fatiguées dont des lettres grésillent ou sont
## mortes (« MOTEL » qui ne dit plus que « OTEL »).
##
## `plan(map)` tire tout (graine propre à chaque bâtiment : ajouter un bâtiment
## ne change que le sien) ; `build(builder)` en fait, par morceau d'île, un
## maillage de lettres (`shaders/neon.gdshader`, allumé la nuit avec le groupe
## STREET_LIGHTS) et un maillage des panneaux sombres qui les portent.

const SALT := 139
## Lettre : largeur, hauteur, pas vertical (m).
const LETTER_SIZE := Vector2(0.95, 1.25)
const LETTER_PITCH := 1.45
## Panneau en lame : épaisseur, avancée depuis la façade (m).
const BLADE_THICKNESS := 0.18
const BLADE_DEPTH := 1.3
## Le bas de la lame reste au-dessus des enseignes des boutiques (3,35 m).
const BLADE_BOTTOM := 4.3
## Rubans : hauteur du tube, bâtiments d'au moins cette hauteur.
const STRIP_HEIGHT := 0.2
const STRIP_MIN_BUILDING := 9.0
## Lettre spéciale du shader : tube plein (ruban).
const TUBE := 26
enum State { STEADY, BUZZ, DEAD }
const BOARD_COLOR := Color(0.07, 0.05, 0.09)
const VISIBILITY := 320.0
const NEON_SHADER := preload("res://shaders/neon.gdshader")

static var _material: ShaderMaterial


## Lettre du shader pour un caractère (A à Z), -1 sinon.
static func glyph(c: String) -> int:
	var code := c.unicode_at(0) if c.length() > 0 else 0
	return code - 65 if code >= 65 and code <= 90 else -1


## Toutes les enseignes de l'île : une liste de dictionnaires
## {building, kind (&"lame" ou &"ruban"), word, color, states, center, normal,
## along, height}.
static func plan(map: IslandMap) -> Array[Dictionary]:
	var signs: Array[Dictionary] = []
	for i in map.buildings.size():
		var b: IslandMap.Building = map.buildings[i]
		if b.front == 0.0 or b.row != 0 or b.base >= 0:
			continue
		var zone := map.zone_at(b.position.x, b.position.z)
		if zone == null or (zone.neon_signs <= 0.0 and zone.neon_strips <= 0.0):
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = IslandGenerator.spot_seed(SALT, b.position)
		var basis := Basis(Vector3.UP, b.yaw)
		var out := basis.z * b.front
		var along := basis.x
		var facade := b.position + out * (b.size.z * 0.5)
		if rng.randf() < zone.neon_signs and not zone.neon_words.is_empty():
			var word: String = zone.neon_words[rng.randi() % zone.neon_words.size()]
			var height := word.length() * LETTER_PITCH + 0.3
			var top := b.size.y - 0.4
			if top - height >= BLADE_BOTTOM and b.size.x >= 4.0:
				var side := 1.0 if rng.randf() < 0.5 else -1.0
				var states := PackedInt32Array()
				for k in word.length():
					var state := State.STEADY
					if rng.randf() < zone.neon_broken:
						state = State.DEAD if rng.randf() < 0.4 else State.BUZZ
					states.append(state)
				signs.append({
					"building": i, "kind": &"lame", "word": word,
					"color": _pick(zone.neon_colors, rng), "states": states,
					"center": facade + out * (BLADE_DEPTH * 0.5 + 0.02) + along * side * (b.size.x * 0.5 - 0.5)
							+ Vector3.UP * (top - height * 0.5),
					"normal": along, "along": out, "height": height,
				})
		if rng.randf() < zone.neon_strips and b.size.y >= STRIP_MIN_BUILDING:
			var first := _pick(zone.neon_colors, rng)
			var second := _pick(zone.neon_colors, rng)
			for k in 2:
				signs.append({
					"building": i, "kind": &"ruban", "word": "",
					"color": first if k == 0 else second, "states": PackedInt32Array([State.STEADY]),
					"center": facade + out * 0.06 + Vector3.UP * (b.size.y - 0.35 - 0.4 * k),
					"normal": out, "along": along, "height": STRIP_HEIGHT,
					"length": b.size.x - 0.6,
				})
	return signs


static func _pick(colors: PackedColorArray, rng: RandomNumberGenerator) -> Color:
	return colors[rng.randi() % colors.size()] if not colors.is_empty() else Color(1.0, 0.2, 0.6)


## Construit les enseignes, par morceau d'île.
static func build(builder: IslandBuilder) -> void:
	var signs := plan(builder.map)
	if signs.is_empty():
		return
	var node := Node3D.new()
	node.name = "Neons"
	builder.root.add_child(node)
	var tubes := {}
	var boards := {}
	for s: Dictionary in signs:
		var chunk := builder._chunk_of(s["center"])
		if not tubes.has(chunk):
			var kit := MeshKit.new()
			kit.with_uv = true
			tubes[chunk] = kit
			boards[chunk] = MeshKit.new()
		add_sign(tubes[chunk], boards[chunk], s)
	var board_material := MeshKit.vertex_color_material(0.9)
	for chunk: Vector2i in tubes:
		var lit := MeshInstance3D.new()
		lit.name = "Neons_%d_%d" % [chunk.x, chunk.y]
		lit.mesh = (tubes[chunk] as MeshKit).commit(material())
		lit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lit.visibility_range_end = VISIBILITY
		lit.add_to_group(IslandBuilder.STREET_LIGHTS)
		node.add_child(lit)
		var kit: MeshKit = boards[chunk]
		if not kit.is_empty():
			var plates := MeshInstance3D.new()
			plates.name = "Enseignes_%d_%d" % [chunk.x, chunk.y]
			plates.mesh = kit.commit(board_material)
			plates.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			plates.visibility_range_end = VISIBILITY
			node.add_child(plates)


## Matériau des tubes (partagé, préparé au chargement).
static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = NEON_SHADER
	return _material


## Ajoute une enseigne : lettres ou ruban dans `tubes`, panneau dans `boards`.
static func add_sign(tubes: MeshKit, boards: MeshKit, s: Dictionary) -> void:
	var center: Vector3 = s["center"]
	var normal: Vector3 = s["normal"]
	var along: Vector3 = s["along"]
	var color: Color = s["color"]
	var seed := fposmod(center.x * 0.137 + center.z * 0.071, 1.0)
	var states: PackedInt32Array = s["states"]
	if s["kind"] == &"ruban":
		_letter(tubes, center, normal, Vector2(float(s["length"]), STRIP_HEIGHT), TUBE, states[0], color, seed)
		return
	var height: float = s["height"]
	var word: String = s["word"]
	boards.add_box(Vector3(BLADE_THICKNESS, height, BLADE_DEPTH),
			Transform3D(Basis(along.cross(Vector3.UP).normalized(), Vector3.UP, along), center), BOARD_COLOR)
	var top := center.y + height * 0.5 - 0.15
	for side: float in [1.0, -1.0]:
		var n := normal * side
		for k in word.length():
			var c := Vector3(center.x, top - (k + 0.5) * LETTER_PITCH, center.z) + n * (BLADE_THICKNESS * 0.5 + 0.01)
			_letter(tubes, c, n, LETTER_SIZE, glyph(word[k]), states[k], color, seed + k * 0.11)


## Un carré face à `n`, avec la lettre `g` et son état codés dans les UV.
static func _letter(kit: MeshKit, c: Vector3, n: Vector3, size: Vector2, g: int, state: int, color: Color, seed: float) -> void:
	if g < 0:
		return
	var up := Vector3.UP
	var r := up.cross(n).normalized()
	var w := r * size.x * 0.5
	var h := up * size.y * 0.5
	var off := Vector2(2.0 * g, 2.0 * state)
	kit.add_quad(c - w + h, c + w + h, c + w - h, c - w - h, Color(color, fposmod(seed, 1.0)),
			off, off + Vector2(1, 0), off + Vector2(1, 1), off + Vector2(0, 1))
