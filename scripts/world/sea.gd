class_name Sea
extends Node3D
## La mer (J7) : une houle calculée de la même façon pour l'image (le shader
## soulève le maillage) et pour la physique (nage, flottaison des voitures,
## bateaux plus tard). Calme près des côtes, plus forte au large.
##
## La hauteur de l'eau en (x, z) est une somme de sinusoïdes verticales
## (`WAVES`) : trois longues vagues de houle et un clapot court. La houle
## d'un endroit dépend de sa distance au rivage (`swell_at` : 0 au bord, 1 au
## large) ; elle est lue dans une petite texture (une valeur par sommet de la
## grille de l'île) que le shader et `height_at` interpolent pareil.
##
## Le maillage suit la caméra : une grille de mailles de 1,6 m sous elle, de
## plus en plus grandes au loin (jusqu'à 500 m), puis un anneau plat jusqu'à
## l'horizon. Chaque vague s'efface au loin avant que les mailles ne soient
## trop grandes pour elle (sinon elle crénellerait).
##
## Au bord de la carte, un courant ramène vers l'île (`current_at`).

## [direction (degrés, d'où elle va), longueur d'onde (m), amplitude (m),
## phase, houle (sinon clapot), effacée à l'image de… à… (m du centre)].
const WAVES := [
	[205.0, 64.0, 0.75, 0.0, true, 250.0, 480.0],
	[240.0, 41.0, 0.45, 1.7, true, 120.0, 200.0],
	[170.0, 26.0, 0.25, 4.1, true, 60.0, 110.0],
	[300.0, 11.0, 0.12, 2.3, false, 25.0, 50.0],
]
const GRAVITY := 9.81
## Part de la houle et du clapot gardée au bord (calme près des côtes).
const SWELL_NEAR := 0.12
const CHOP_NEAR := 0.5
## La houle monte de SWELL_FROM à SWELL_FULL mètres du rivage.
const SWELL_FROM := 40.0
const SWELL_FULL := 350.0
## Hauteur maximale possible de l'eau (somme des amplitudes) : au-dessus, sec.
const MAX_HEIGHT := 1.6
## Grille du maillage : 2 × GRID_HALF mailles, la première de GRID_STEP m,
## grossissantes (`grid_offset`) ; anneau plat jusqu'à FAR m (au-delà de la
## vue de la caméra en hélicoptère, CameraRig.HELI_FAR).
const GRID_HALF := 64
const GRID_STEP := 1.6
const GRID_GROWTH := 0.00152
const FAR := 8000.0
## Courant du bord : commence à CURRENT_MARGIN m au-delà de la grille de
## l'île, atteint CURRENT_SPEED (m/s) CURRENT_RAMP m plus loin.
const CURRENT_MARGIN := 150.0
const CURRENT_RAMP := 120.0
const CURRENT_SPEED := 5.0
const WATER_SHADER := preload("res://shaders/water.gdshader")
const SPLASH_RATE := 22050

static var current: Sea
## Échelles pour sortir de l'eau (`IslandMap.ladders`) : {"position" : haut
## de l'échelle, au bord ; "out" : vers l'eau (à plat) ; "bottom" : pied}.
static var ladders: Array[Dictionary] = []
## Horloge de la mer (s) : avance avec la physique.
static var time := 0.0
static var _map: IslandMap
static var _basins: Array[Dictionary] = []
static var _swell := PackedFloat32Array()
static var _origin := Vector2.ZERO
static var _cell := 8.0
static var _size := Vector2i.ZERO
static var _rect := Rect2()
static var _dir := PackedVector2Array()
static var _k := PackedFloat32Array()
static var _omega := PackedFloat32Array()
static var _amp := PackedFloat32Array()
static var _phase := PackedFloat32Array()
static var _is_swell: Array[bool] = []
static var _splash_sound: AudioStreamWAV

var _mesh: MeshInstance3D
var _material: ShaderMaterial
var _splash: CPUParticles3D
var _splash_noise: AudioStreamPlayer3D


## La mer de l'île `map` (relief de `heights` pour la couleur selon la
## profondeur). Sans carte (tests) : calme partout, pas de courant.
static func create(map: IslandMap, heights: Texture2D) -> Sea:
	var sea := Sea.new()
	sea.name = "Mer"
	setup(map)
	sea._build(heights)
	return sea


static func setup(map: IslandMap) -> void:
	_prepare_waves()
	_map = map
	_swell = PackedFloat32Array()
	_rect = Rect2()
	ladders = []
	_basins = []
	if map == null:
		return
	ladders = map.ladders
	_basins = map.basins
	_origin = map.origin
	_cell = map.cell
	_size = Vector2i(map.width, map.depth)
	_rect = Rect2(map.origin, map.size_meters())
	_swell.resize(map.width * map.depth)
	for k in _swell.size():
		var s := smoothstep(SWELL_FROM, SWELL_FULL, -map.coast[k])
		# Même valeur que dans la texture (un octet) : image et physique pareilles.
		_swell[k] = roundf(s * 255.0) / 255.0


static func reset() -> void:
	_map = null
	ladders = []
	_basins = []
	_swell = PackedFloat32Array()
	_rect = Rect2()
	time = 0.0


static func _prepare_waves() -> void:
	if _k.size() == WAVES.size():
		return
	for w: Array in WAVES:
		var angle := deg_to_rad(float(w[0]))
		var k := TAU / float(w[1])
		_dir.append(Vector2(cos(angle), sin(angle)))
		_k.append(k)
		_omega.append(sqrt(GRAVITY * k))
		_amp.append(float(w[2]))
		_phase.append(float(w[3]))
		_is_swell.append(bool(w[4]))


## Une mer dans la scène (l'île) : sinon personne ne nage.
static func active() -> bool:
	return current != null


## L'échelle dont le pied est à moins de `reach` m de `p` (qui est en bas), ou {}.
static func ladder_near(p: Vector3, reach: float) -> Dictionary:
	for ladder in ladders:
		var top: Vector3 = ladder["position"]
		var foot: Vector3 = top + (ladder["out"] as Vector3) * 0.45
		if p.y < top.y - 0.8 and Vector2(p.x - foot.x, p.z - foot.z).length() < reach:
			return ladder
	return {}


## Houle d'un endroit : 0 au bord (calme), 1 au large.
static func swell_at(x: float, z: float) -> float:
	if _swell.is_empty():
		return 0.0
	var fx := clampf((x - _origin.x) / _cell, 0.0, _size.x - 1.0)
	var fz := clampf((z - _origin.y) / _cell, 0.0, _size.y - 1.0)
	var i := mini(int(fx), _size.x - 2)
	var j := mini(int(fz), _size.y - 2)
	var tx := fx - i
	var tz := fz - j
	var k := j * _size.x + i
	var top := lerpf(_swell[k], _swell[k + 1], tx)
	var bottom := lerpf(_swell[k + _size.x], _swell[k + _size.x + 1], tx)
	return lerpf(top, bottom, tz)


## Hauteur de l'eau en (x, z) à l'instant `at` (par défaut : maintenant).
static func height_at(x: float, z: float, at := NAN) -> float:
	_prepare_waves()
	var t := time if is_nan(at) else at
	var s := swell_at(x, z)
	var h := 0.0
	for i in _k.size():
		var f := lerpf(SWELL_NEAR if _is_swell[i] else CHOP_NEAR, 1.0, s)
		h += _amp[i] * f * sin(_k[i] * (_dir[i].x * x + _dir[i].y * z) - _omega[i] * t + _phase[i])
	return h


## Pente de l'eau (dh/dx, dh/dz) : pour pencher ce qui flotte.
static func slope_at(x: float, z: float) -> Vector2:
	_prepare_waves()
	var s := swell_at(x, z)
	var g := Vector2.ZERO
	for i in _k.size():
		var f := lerpf(SWELL_NEAR if _is_swell[i] else CHOP_NEAR, 1.0, s)
		g += _dir[i] * (_amp[i] * f * _k[i] * cos(_k[i] * (_dir[i].x * x + _dir[i].y * z) - _omega[i] * time + _phase[i]))
	return g


## Fond sous l'eau : le terrain de l'île (-30 m au-delà de sa grille), plus
## profond au pied des quais (`IslandMap.basins`).
static func floor_at(x: float, z: float) -> float:
	if _map == null:
		return -30.0
	var h := _map.height_at(x, z)
	for basin in _basins:
		if (basin["rect"] as Rect2).has_point(Vector2(x, z)):
			h = minf(h, basin["depth"])
	return h


## Profondeur d'eau en (x, z) : surface moins fond (négatif sur la terre).
static func depth_at(x: float, z: float) -> float:
	return height_at(x, z) - floor_at(x, z)


## Courant du bord de la carte (m/s, à plat), vers l'île.
## Décalage d'un point hors de la grille de l'île (m, nul dedans) : du point
## de la grille le plus proche jusqu'à lui (turbulences : Aircraft).
static func beyond_island(x: float, z: float) -> Vector2:
	if not _rect.has_area():
		return Vector2.ZERO
	var p := Vector2(x, z)
	return p - p.clamp(_rect.position, _rect.end)


static func current_at(x: float, z: float) -> Vector3:
	if not _rect.has_area():
		return Vector3.ZERO
	var inner := _rect.grow(CURRENT_MARGIN)
	var p := Vector2(x, z)
	var inside := p.clamp(inner.position, inner.end)
	var out := p - inside
	var d := out.length()
	if d < 0.01:
		return Vector3.ZERO
	var push := -out / d * CURRENT_SPEED * smoothstep(0.0, CURRENT_RAMP, d)
	return Vector3(push.x, 0.0, push.y)


## Décalage du sommet n de la grille (m) : 1,6 m près de la caméra,
## de plus en plus loin ; l'anneau (n = ±(GRID_HALF + 1)) part à l'horizon.
static func grid_offset(n: int) -> float:
	var a := absi(n)
	var o := FAR if a > GRID_HALF else GRID_STEP * a + GRID_GROWTH * a * a * a
	return o * signf(n)


## Paramètres des vagues pour le shader (mêmes constantes que `height_at`).
static func shader_waves() -> Array:
	_prepare_waves()
	var waves := []
	var info := []
	for i in _k.size():
		var w: Array = WAVES[i]
		waves.append(Vector4(_dir[i].x, _dir[i].y, _k[i], _amp[i]))
		info.append(Vector4(1.0 if _is_swell[i] else 0.0, float(w[5]), float(w[6]), 0.0))
	return [waves, info]


## Phases des quatre vagues à l'instant `t`, pour le shader (dans [0, 2π[).
static func shader_phases(t: float) -> Vector4:
	_prepare_waves()
	var p := Vector4.ZERO
	for i in mini(_k.size(), 4):
		p[i] = fposmod(-_omega[i] * t + _phase[i], TAU)
	return p


func _build(heights: Texture2D) -> void:
	_material = ShaderMaterial.new()
	_material.shader = WATER_SHADER
	if _map:
		_material.set_shader_parameter(&"height_map", heights)
		_material.set_shader_parameter(&"map_origin", _map.origin)
		_material.set_shader_parameter(&"map_size", _map.size_meters())
		var bytes := PackedByteArray()
		bytes.resize(_swell.size())
		for k in _swell.size():
			bytes[k] = roundi(_swell[k] * 255.0)
		var image := Image.create_from_data(_size.x, _size.y, false, Image.FORMAT_R8, bytes)
		_material.set_shader_parameter(&"swell_map", ImageTexture.create_from_image(image))
		_material.set_shader_parameter(&"swell_origin", _origin)
		_material.set_shader_parameter(&"swell_cell", _cell)
		_material.set_shader_parameter(&"swell_size", Vector2(_size))
	var params := shader_waves()
	_material.set_shader_parameter(&"waves", params[0])
	_material.set_shader_parameter(&"wave_info", params[1])
	_material.set_shader_parameter(&"near_factor", Vector2(SWELL_NEAR, CHOP_NEAR))
	_mesh = MeshInstance3D.new()
	_mesh.name = "Surface"
	_mesh.mesh = build_grid_mesh()
	_mesh.material_override = _material
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	_update_phases()


func _ready() -> void:
	current = self
	_splash = VehicleModel.build_wheel_particles()
	_splash.name = "Eclaboussures"
	_splash.one_shot = true
	_splash.explosiveness = 0.9
	_splash.amount = 24
	ParticleBuffer.blank(_splash)
	_splash.lifetime = 1.1
	_splash.spread = 28.0
	_splash.gravity = Vector3(0, -9.0, 0)
	_splash.initial_velocity_min = 2.5
	_splash.initial_velocity_max = 6.0
	_splash.damping_min = 0.0
	_splash.damping_max = 0.5
	_splash.color = Color(0.88, 0.95, 1.0)
	add_child(_splash)
	_splash_noise = AudioStreamPlayer3D.new()
	_splash_noise.name = "Plouf"
	_splash_noise.stream = splash_sound()
	_splash_noise.unit_size = 8.0
	_splash_noise.max_distance = 80.0
	add_child(_splash_noise)


func _exit_tree() -> void:
	if current == self:
		current = null
		reset()


func _physics_process(delta: float) -> void:
	time += delta


func _process(_delta: float) -> void:
	if _mesh == null:
		return
	var camera := get_viewport().get_camera_3d()
	if camera:
		var at := camera.global_position
		_mesh.global_position = Vector3(snappedf(at.x, GRID_STEP), 0.0, snappedf(at.z, GRID_STEP))
	_update_phases()


func _update_phases() -> void:
	_material.set_shader_parameter(&"wave_phase", shader_phases(time))


## Gerbe d'eau et « plouf » (plus fort pour une voiture que pour Marisol).
static func splash(at: Vector3, strength := 1.0) -> void:
	var sea := current
	if sea == null or sea._splash == null:
		return
	sea._splash.global_position = Vector3(at.x, height_at(at.x, at.z), at.z)
	sea._splash.amount = clampi(roundi(16.0 * strength), 8, 48)
	ParticleBuffer.blank(sea._splash)
	sea._splash.initial_velocity_max = 4.0 + 2.5 * strength
	sea._splash.restart()
	sea._splash_noise.global_position = sea._splash.global_position
	sea._splash_noise.volume_db = -6.0 + 4.0 * clampf(strength - 1.0, 0.0, 2.0)
	sea._splash_noise.play()


## La grille qui suit la caméra (sommets à plat, soulevés par le shader).
static func build_grid_mesh() -> ArrayMesh:
	var n := GRID_HALF + 1
	var side := n * 2 + 1
	var verts := PackedVector3Array()
	verts.resize(side * side)
	var normals := PackedVector3Array()
	normals.resize(side * side)
	for b in side:
		for a in side:
			verts[b * side + a] = Vector3(grid_offset(a - n), 0.0, grid_offset(b - n))
			normals[b * side + a] = Vector3.UP
	var indices := PackedInt32Array()
	indices.resize((side - 1) * (side - 1) * 6)
	var q := 0
	for b in side - 1:
		for a in side - 1:
			var k := b * side + a
			indices[q] = k
			indices[q + 1] = k + 1
			indices[q + 2] = k + side
			indices[q + 3] = k + 1
			indices[q + 4] = k + side + 1
			indices[q + 5] = k + side
			q += 6
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.custom_aabb = AABB(Vector3(-FAR, -MAX_HEIGHT - 0.5, -FAR), Vector3(FAR * 2.0, MAX_HEIGHT * 2.0 + 1.0, FAR * 2.0))
	return mesh


## « Plouf » synthétisé : un souffle qui claque puis retombe en gouttes.
static func splash_sound() -> AudioStreamWAV:
	if _splash_sound:
		return _splash_sound
	var rng := RandomNumberGenerator.new()
	rng.seed = 2207
	var n := int(SPLASH_RATE * 0.9)
	var data := PackedByteArray()
	data.resize(n * 2)
	var low := 0.0
	var drip := 0.0
	for i in n:
		var t := float(i) / SPLASH_RATE
		var white := rng.randf_range(-1.0, 1.0)
		low = lerpf(low, white, 0.12 + 0.3 * exp(-t * 20.0))
		var body := low * exp(-t * 7.0) * minf(t * 120.0, 1.0)
		if rng.randf() < 0.0012:
			drip = rng.randf_range(0.2, 0.5) * exp(-t * 3.0)
		drip *= 0.993
		var s := body * 1.6 + drip * sin(t * TAU * (900.0 + 400.0 * drip))
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	_splash_sound = AudioStreamWAV.new()
	_splash_sound.format = AudioStreamWAV.FORMAT_16_BITS
	_splash_sound.mix_rate = SPLASH_RATE
	_splash_sound.data = data
	return _splash_sound
