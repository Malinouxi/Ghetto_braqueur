class_name Palms
extends RefCounted
## Palmiers de l'île (jalon « Rues vivantes ») : quatre espèces, choisies selon
## le quartier, chacune en deux maillages (de près, de loin). Tronc et palmes
## dans une seule surface (`shaders/palm.gdshader`) : un appel de dessin.
## L'alpha de la couleur dit la souplesse du sommet (0 : tronc).

## Cocotier penché ; palmier royal, fût lisse et gaine verte ; palmier éventail
## à jupe de palmes mortes ; dattier trapu et touffu.
enum Species { COCONUT, ROYAL, FAN, DATE }

const SHADER := preload("res://shaders/palm.gdshader")
## Hauteur du tronc et rayon à la base (m, avant l'échelle de l'exemplaire).
const HEIGHT := [7.4, 8.6, 8.0, 4.6]
const RADIUS := [0.27, 0.3, 0.26, 0.42]
## Écart du sommet du tronc avec la verticale (X local).
const LEAN := [1.5, 0.0, 0.25, 0.1]
## Part de chaque espèce, par quartier (dans l'ordre de `Species`).
const MIX := {
	&"plage": [0.7, 0.1, 0.2, 0.0], &"marina": [0.2, 0.6, 0.0, 0.2], &"golf": [0.1, 0.5, 0.0, 0.4],
	&"riche": [0.0, 0.65, 0.1, 0.25], &"moyen": [0.2, 0.2, 0.35, 0.25], &"centre": [0.0, 0.75, 0.25, 0.0],
	&"ghetto": [0.15, 0.0, 0.85, 0.0], &"port": [0.2, 0.0, 0.8, 0.0], &"volcan": [0.65, 0.0, 0.05, 0.3],
}
const MIX_ELSEWHERE := [0.5, 0.1, 0.2, 0.2]

const BARK := Color(0.47, 0.36, 0.25, 0.0)
const BARK_GREY := Color(0.62, 0.59, 0.53, 0.0)
const GREEN := Color(0.16, 0.44, 0.15)
const DRY := Color(0.52, 0.41, 0.22)

static var _meshes := {}
static var _material: ShaderMaterial


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
	return _material


## Espèce du palmier planté en `xform` : toujours la même au même endroit.
static func species_at(map: IslandMap, xform: Transform3D) -> int:
	var p := xform.origin
	var zone := map.zone_at(p.x, p.z) if map else null
	var mix: Array = MIX.get(zone.id, MIX_ELSEWHERE) if zone else MIX_ELSEWHERE
	var roll := float(posmod(hash(Vector2i(roundi(p.x * 10.0), roundi(p.z * 10.0))), 1000)) / 1000.0
	for s in mix.size():
		roll -= float(mix[s])
		if roll < 0.0:
			return s
	return Species.COCONUT


## Sommet du tronc (repère de l'arbre).
static func top_of(species: int) -> Vector3:
	return Vector3(LEAN[species], HEIGHT[species], 0.0)


static func mesh(species: int, far := false) -> ArrayMesh:
	var key := species * 2 + (1 if far else 0)
	if not _meshes.has(key):
		var kit := MeshKit.new()
		if far:
			_build_far(kit, species)
		else:
			_build_near(kit, species)
		_meshes[key] = kit.commit(material())
	return _meshes[key]


## Souche restée en terre, éclats de bois vers le haut.
static func stump_mesh() -> ArrayMesh:
	if not _meshes.has(&"souche"):
		var kit := MeshKit.new()
		kit.add_cylinder(0.34, 0.29, 0.5, 8, Transform3D(Basis.IDENTITY, Vector3(0, 0.15, 0)), BARK, true, Color(0.72, 0.57, 0.36, 0.0))
		for k in 7:
			var a := TAU * k / 7.0
			var p := Vector3(cos(a), 0, sin(a)) * 0.2
			kit.add_cylinder(0.075, 0.0, 0.22 + 0.16 * (k % 3), 4, Transform3D(Basis(Vector3.UP, a), p + Vector3.UP * (0.48 + 0.05 * (k % 3))),
					Color(0.74, 0.58, 0.36, 0.0))
		_meshes[&"souche"] = kit.commit(material())
	return _meshes[&"souche"]


static func coconut_mesh() -> ArrayMesh:
	if not _meshes.has(&"coco"):
		var kit := MeshKit.new()
		_nut(kit, Vector3.ZERO)
		_meshes[&"coco"] = kit.commit(material())
	return _meshes[&"coco"]


static func _nut(kit: MeshKit, at: Vector3) -> void:
	var brown := Color(0.38, 0.27, 0.13, 0.0)
	kit.add_cylinder(0.07, 0.15, 0.13, 6, Transform3D(Basis.IDENTITY, at - Vector3.UP * 0.065), brown, true)
	kit.add_cylinder(0.15, 0.06, 0.14, 6, Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.07), brown.lightened(0.12), true)


# --- De près ------------------------------------------------------------------------

static func _build_near(kit: MeshKit, species: int) -> void:
	var top := top_of(species)
	match species:
		Species.COCONUT:
			_trunk(kit, species, 9, BARK, 0.6, 0.04)
			for k in 5:
				_nut(kit, top + Basis(Vector3.UP, TAU * k / 5.0 + 0.4) * Vector3(0.27, -0.2 - 0.07 * (k % 2), 0))
			for k in 14:
				var ring := k % 3
				_frond(kit, top, TAU * k / 14.0 + 0.2 * ring, 3.3 - 0.25 * ring, 0.35 + 0.65 * ring, 1.9 - 0.45 * ring, 8, 0.62, _green(k))
			for k in 4:
				_frond(kit, top + Vector3.DOWN * 0.2, TAU * k / 4.0 + 0.7, 1.9, -0.5, 2.0, 5, 0.3, DRY)
		Species.ROYAL:
			_trunk(kit, species, 8, BARK_GREY, 0.78, 0.012)
			# Gaine verte et lisse sous la couronne.
			var sheath := Color(0.36, 0.55, 0.25, 0.0)
			kit.add_cylinder(0.24, 0.13, 1.3, 9, Transform3D(Basis.IDENTITY, top + Vector3.UP * 0.55), sheath, false)
			var crown := top + Vector3.UP * 1.15
			for k in 13:
				var ring := k % 3
				_frond(kit, crown, TAU * k / 13.0 + 0.3 * ring, 3.0 - 0.15 * ring, 0.6 + 0.5 * ring, 1.9 - 0.4 * ring, 8, 0.7, _green(k).lightened(0.05))
			kit.add_cylinder(0.05, 0.0, 1.5, 4, Transform3D(Basis.IDENTITY, crown + Vector3.UP * 0.7), Color(0.45, 0.68, 0.28, 0.2), false)
		Species.FAN:
			_trunk(kit, species, 8, BARK.lightened(0.08), 0.75, 0.03)
			# Jupe de palmes mortes, plaquée contre le tronc.
			for k in 12:
				var b := Basis(Vector3.UP, TAU * k / 12.0 + 0.15 * (k % 2))
				var h := -0.1 - 0.35 * (k % 3)
				var c := DRY.darkened(0.1 * (k % 3))
				c.a = 0.2
				var a := top + b * Vector3(0.16, h, 0)
				var low := top + b * Vector3(0.62, h - 1.35, 0)
				var wide := b * Vector3(0, 0, 0.3)
				kit.add_triangle(a, low + wide, low - wide, c)
				kit.add_triangle(low + wide, low + wide * 0.4 + Vector3.DOWN * 0.4, low - wide * 0.1, c.darkened(0.12))
				kit.add_triangle(low + wide * 0.1, low - wide * 0.5 + Vector3.DOWN * 0.32, low - wide, c.darkened(0.12))
			for k in 17:
				var ring := k % 4
				_fan(kit, top, TAU * k / 17.0 + 0.35 * ring, -0.25 + 0.42 * ring, 1.25, 0.95, _green(k).lerp(Color(0.35, 0.5, 0.22), 0.4))
		Species.DATE:
			# Tronc en losanges : bases de palmes coupées.
			_trunk(kit, species, 9, BARK.darkened(0.15), 0.85, 0.09)
			for row in 7:
				for k in 6:
					var a := TAU * (k + 0.5 * (row % 2)) / 6.0
					var y := 0.5 + row * 0.6
					var r := lerpf(RADIUS[species], RADIUS[species] * 0.85, y / HEIGHT[species])
					kit.add_cylinder(0.12, 0.05, 0.3, 4, Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.BACK, -0.6),
							Vector3(cos(a) * r + LEAN[species] * pow(y / HEIGHT[species], 2.0), y, sin(a) * r)), BARK.lightened(0.08 * (k % 2)), true)
			for k in 18:
				var ring := k % 4
				_frond(kit, top, TAU * k / 18.0 + 0.2 * ring, 2.9 - 0.2 * ring, 0.1 + 0.75 * ring, 1.9 - 0.45 * ring, 5, 0.46, _green(k).lerp(Color(0.3, 0.42, 0.28), 0.5))
			for k in 5:
				# Grappes de dattes.
				var p := top + Basis(Vector3.UP, TAU * k / 5.0) * Vector3(0.55, -0.45, 0)
				kit.add_cylinder(0.05, 0.16, 0.5, 5, Transform3D(Basis.IDENTITY, p), Color(0.75, 0.42, 0.1, 0.05), true)


static func _green(k: int) -> Color:
	return GREEN.lightened(0.07 * (k % 3)).lerp(Color(0.33, 0.52, 0.16), 0.18 * ((k * 5) % 4))


## Position le long du tronc (`t` de 0 à 1) : la courbure s'accentue en montant.
static func along(species: int, t: float) -> Vector3:
	return Vector3(LEAN[species] * t * t, HEIGHT[species] * t, 0.0)


static func _trunk(kit: MeshKit, species: int, sides: int, bark: Color, taper: float, ring: float) -> void:
	var rows := 9
	var r0: float = RADIUS[species]
	for k in rows:
		var a := along(species, float(k) / rows)
		var b := along(species, float(k + 1) / rows)
		var ra := lerpf(r0, r0 * taper, float(k) / rows) + (0.12 if k == 0 else 0.0)
		var rb := lerpf(r0, r0 * taper, float(k + 1) / rows)
		_segment(kit, a, b, ra, rb + ring, sides, bark.darkened(0.1 * (k % 2)))


## Tronçon de tube entre `a` et `b`, cercles à plat : les tronçons se suivent
## sans trou.
static func _segment(kit: MeshKit, a: Vector3, b: Vector3, ra: float, rb: float, sides: int, color: Color) -> void:
	for i in sides:
		var u := Vector3(cos(TAU * i / sides), 0, sin(TAU * i / sides))
		var v := Vector3(cos(TAU * (i + 1) / sides), 0, sin(TAU * (i + 1) / sides))
		StreetInfraBuilder._quad(kit, a + u * ra, a + v * ra, b + v * rb, b + u * rb, u + v, color)


## Une palme : nervure arquée (monte de `rise`, retombe de `droop`), et de
## chaque côté une rangée de folioles en dents de peigne.
static func _frond(kit: MeshKit, from: Vector3, yaw: float, length: float, rise: float, droop: float, segments: int, width: float, color: Color) -> void:
	var b := Basis(Vector3.UP, yaw)
	var last := from
	for i in segments:
		var t0 := float(i) / segments
		var t := float(i + 1) / segments
		var next := from + b * Vector3(length * (t - 0.16 * t * t), rise * 2.2 * t * (1.0 - 0.45 * t) - droop * t * t, 0)
		var mid := (last + next) * 0.5
		var w := width * (0.35 + 0.65 * sin(PI * clampf(0.12 + t * 0.86, 0.0, 1.0)))
		var ahead := (next - last) * 0.75
		for s: float in [-1.0, 1.0]:
			var tip := mid + b * Vector3(0, -0.34 * w, s * w) + ahead
			var c := color if s > 0.0 else color.darkened(0.2)
			c.a = clampf(0.08 + t * 0.92, 0.0, 1.0)
			# L'enroulement donne une normale vers le ciel des deux côtés.
			if s > 0.0:
				kit.add_triangle(last, next, tip, c)
			else:
				kit.add_triangle(last, tip, next, c)
			if i % 2 == 0 and i < segments - 1 and w > 0.35:
				# Une foliole de plus, tombante : la palme n'est pas une planche.
				var low := mid + b * Vector3(0, -0.95 * w, s * w * 0.7)
				kit.add_triangle(mid - ahead * 0.3, low, mid + ahead * 0.5, c.darkened(0.25))
		last = next


## Palme en éventail : un pétiole, puis un disque de pointes.
static func _fan(kit: MeshKit, from: Vector3, yaw: float, lift: float, stem: float, size: float, color: Color) -> void:
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, lift)
	var hub := from + b * Vector3(stem, 0, 0)
	var stalk := Color(0.45, 0.5, 0.2, 0.1)
	kit.add_quad(from + b * Vector3(0, 0, -0.03), from + b * Vector3(0, 0, 0.03), hub + b * Vector3(0, 0, 0.03), hub + b * Vector3(0, 0, -0.03), stalk)
	for i in 9:
		var a := lerpf(-1.9, 1.9, i / 8.0)
		var dir := Vector3(cos(a), -0.12 - 0.12 * absf(a), sin(a))
		var side := Vector3(-sin(a), 0, cos(a)) * 0.21 * size
		var c := color.darkened(0.14 * (i % 2))
		c.a = 0.75
		kit.add_triangle(hub, hub + b * (dir * size * 0.62 + side), hub + b * (dir * size), c)
		kit.add_triangle(hub, hub + b * (dir * size), hub + b * (dir * size * 0.62 - side), c)


# --- De loin ------------------------------------------------------------------------

static func _build_far(kit: MeshKit, species: int) -> void:
	var bark := BARK_GREY if species == Species.ROYAL else BARK
	var r: float = RADIUS[species]
	for k in 3:
		_segment(kit, along(species, k / 3.0), along(species, (k + 1) / 3.0), r, r * 0.8, 5, bark)
	var top := top_of(species)
	if species == Species.ROYAL:
		_segment(kit, top, top + Vector3.UP * 1.15, 0.22, 0.12, 5, Color(0.36, 0.55, 0.25, 0.0))
		top += Vector3.UP * 1.1
	var fan := species == Species.FAN
	var count := 9 if species == Species.DATE else 8
	for k in count:
		var b := Basis(Vector3.UP, TAU * k / count)
		var c := _green(k)
		c.a = 0.5
		var rise := 0.4 + 0.6 * (k % 2)
		var mid := top + b * Vector3(1.4, rise, 0)
		var tip := top + b * Vector3(2.1 if fan else 2.8, rise - (0.5 if fan else 1.3), 0)
		var w := b * Vector3(0, -0.15, 0.75 if fan else 0.5)
		var w2 := b * Vector3(0, -0.15, -0.75 if fan else -0.5)
		kit.add_triangle(top, mid, mid + w, c)
		kit.add_triangle(top, mid + w2, mid, c.darkened(0.2))
		kit.add_triangle(mid, tip, mid + w, c)
		kit.add_triangle(mid, mid + w2, tip, c.darkened(0.2))
	if fan:
		kit.add_cylinder(0.55, 0.2, 1.4, 5, Transform3D(Basis.IDENTITY, top + Vector3.DOWN * 0.8), Color(DRY, 0.0), false)
