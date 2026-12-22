class_name InteriorLight
extends RefCounted
## Carte de lumière d'un intérieur, vue de dessus (shaders/interior.gdshader) :
## une bande par étage, CELL m par case. R : lumière (plafonniers, lustres et
## fenêtres de la même pièce) ; G : ombre au pied des meubles et des murs ;
## B : hauteur sous plafond. Calculée une fois, au chargement.

const CELL := 0.5
## Lumière d'une case loin de toute lampe, et d'une pièce sans lampe.
const BASE := 0.42
const UNLIT := 0.72
const MAX_LIGHT := 1.45
## Portée de l'ombre de contact (m) et sa force.
const CONTACT := 0.7
const CONTACT_DARK := 0.42

const SHADER := preload("res://shaders/interior.gdshader")


## Le matériau d'un intérieur : sa carte, ses étages, son soubassement.
static func material(plan: InteriorPlan, kit: InteriorKit) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	var area := plan.bounds()
	var list := plan.floors()
	m.set_shader_parameter(&"light_map", ImageTexture.create_from_image(bake(plan, kit)))
	m.set_shader_parameter(&"area", Vector4(area.position.x, area.position.y, area.size.x, area.size.y))
	var ys := Vector4.ZERO
	for i in mini(list.size(), 4):
		ys[i] = list[i]
	m.set_shader_parameter(&"floors", ys)
	m.set_shader_parameter(&"floor_count", mini(list.size(), 4))
	m.set_shader_parameter(&"wainscot", plan.wainscot)
	m.set_shader_parameter(&"lamp_tint", Vector3(plan.lamp_tint.r, plan.lamp_tint.g, plan.lamp_tint.b))
	return m


static func bake(plan: InteriorPlan, kit: InteriorKit) -> Image:
	var area := plan.bounds()
	var list := plan.floors()
	var w := maxi(ceili(area.size.x / CELL), 2)
	var h := maxi(ceili(area.size.y / CELL), 2)
	var levels := mini(list.size(), 4)
	var light := PackedFloat32Array()
	light.resize(w * h * levels)
	light.fill(BASE)
	var tall := PackedFloat32Array()
	tall.resize(w * h * levels)
	tall.fill(3.5)
	var step := Vector2(area.size.x / w, area.size.y / h)
	for r: Array in plan.rooms:
		var level := list.find(float(r[2]))
		if level < 0 or level >= levels:
			continue
		var rect: Rect2 = r[1]
		var lamps: Array = []
		for lamp: Array in kit.lamps:
			var p: Vector3 = lamp[0]
			if rect.grow(0.6).has_point(Vector2(p.x, p.z)) and p.y > float(r[2]) and p.y < float(r[2]) + float(r[3]) + 0.6:
				lamps.append(lamp)
		var from := ((rect.position - area.position) / step).floor()
		var to := ((rect.end - area.position) / step).ceil()
		for j in range(maxi(int(from.y), 0), mini(int(to.y), h)):
			for i in range(maxi(int(from.x), 0), mini(int(to.x), w)):
				var at := area.position + Vector2(i + 0.5, j + 0.5) * step
				var sum := BASE if not lamps.is_empty() else UNLIT
				for lamp: Array in lamps:
					var p: Vector3 = lamp[0]
					var reach: float = lamp[2]
					var d2 := (at.x - p.x) * (at.x - p.x) + (at.y - p.z) * (at.y - p.z)
					sum += float(lamp[1]) / (1.0 + d2 / (reach * reach) * 2.2)
				var k := (level * h + j) * w + i
				light[k] = minf(sum, MAX_LIGHT)
				tall[k] = float(r[3])
	var shade := _contact(kit, area, list, levels, w, h, step)
	var image := Image.create_empty(w, h * levels, false, Image.FORMAT_RGBA8)
	for y in h * levels:
		for x in w:
			var k := y * w + x
			image.set_pixel(x, y, Color(light[k] * 0.5, shade[k], tall[k] / 16.0))
	return image


## L'ombre de ce qui touche chaque plancher (murs et meubles solides).
static func _contact(kit: InteriorKit, area: Rect2, list: Array[float], levels: int, w: int, h: int, step: Vector2) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(w * h * levels)
	out.fill(1.0)
	for pair: Array in kit.shapes:
		var box := pair[0] as BoxShape3D
		var xf: Transform3D = pair[1]
		if box == null or absf(xf.basis.y.y) < 0.99:
			continue
		var low := xf.origin.y - box.size.y * 0.5
		if box.size.y < 0.25:
			continue
		var level := -1
		for i in levels:
			if absf(low - list[i]) < 0.2:
				level = i
		if level < 0:
			continue
		var half := Vector2(box.size.x, box.size.z) * 0.5
		var reach := half.length() + CONTACT
		var c := Vector2(xf.origin.x, xf.origin.z)
		var from := ((c - Vector2(reach, reach) - area.position) / step).floor()
		var to := ((c + Vector2(reach, reach) - area.position) / step).ceil()
		var inv := xf.basis.inverse()
		for j in range(maxi(int(from.y), 0), mini(int(to.y), h)):
			for i in range(maxi(int(from.x), 0), mini(int(to.x), w)):
				var at := area.position + Vector2(i + 0.5, j + 0.5) * step - c
				var local := inv * Vector3(at.x, 0.0, at.y)
				var gap := Vector2(maxf(absf(local.x) - half.x, 0.0), maxf(absf(local.z) - half.y, 0.0)).length()
				if gap < CONTACT:
					var k := (level * h + j) * w + i
					out[k] = minf(out[k], lerpf(1.0 - CONTACT_DARK, 1.0, gap / CONTACT))
	return out
