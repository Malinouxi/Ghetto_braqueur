class_name HelipadsBuilder
extends PartsBuilder
## Les aires des hélistations (voir Helipads) et l'échelle du toit de
## l'hôpital, par partie (voir PartsBuilder) :
## - « ground » : l'aire peinte (disque sombre, cercle et « H » jaunes) ;
## - « small » : l'échelle du toit ;
## - « glow » : les balises du tour de l'aire (la nuit).
## L'aire du yacht est déjà peinte par SeasideBuilder.

const PAD := Color(0.2, 0.21, 0.22)
const MARK := Color(0.95, 0.8, 0.1)
const WHITE := Color(0.92, 0.92, 0.9)
const STEEL := Color(0.62, 0.63, 0.65)
const BEACON := Color(0.3, 1.0, 0.4)
## Balises sur le tour d'une aire.
const BEACONS := 8


static func build(builder: IslandBuilder) -> void:
	if builder.map.helipads.is_empty():
		return
	HelipadsBuilder.new()._run(builder)


func _run(builder: IslandBuilder) -> void:
	_start(builder, "Helistations")
	# L'aire du toit de l'hôpital se voit d'en haut, de loin.
	ranges["ground"] = 900.0
	for pad: Dictionary in map.helipads:
		if pad["painted"]:
			_build_pad(pad)
	for spot: Dictionary in map.aircraft_spots:
		if spot.get("pad", false):
			_build_pad(spot)
	for ladder: Dictionary in map.ladders:
		if ladder.get("site") == &"toit":
			var escape: bool = ladder.get("escape", false)
			DocksBuilder.ladder_mesh(_kit(ladder["position"], "small"), ladder, MARK if escape else STEEL)
			if escape:
				_ladder_sign(ladder)
	_finish()


## Disque sombre, cercle blanc, « H » jaune tourné comme l'hélicoptère posé,
## balises vertes tout autour.
func _build_pad(pad: Dictionary) -> void:
	var at: Vector3 = pad["position"]
	var r: float = pad["radius"]
	var basis := Basis(Vector3.UP, float(pad["yaw"]))
	var ground := _kit(at, "ground")
	ground.add_cylinder(r, r, 0.04, 20, Transform3D(basis, at + Vector3.UP * (LIFT * 0.4)), PAD)
	ground.add_cylinder(r - 0.5, r - 0.5, 0.05, 20, Transform3D(basis, at + Vector3.UP * (LIFT * 0.6)), PAD, true, WHITE)
	ground.add_cylinder(r - 0.8, r - 0.8, 0.06, 20, Transform3D(basis, at + Vector3.UP * (LIFT * 0.8)), PAD)
	# Le « H » : deux jambages le long du cap, une barre en travers.
	var y := LIFT + 0.04
	for bar: Array in [[Vector3(0.45, 0.02, 3.0), Vector3(-0.9, y, 0.0)], [Vector3(0.45, 0.02, 3.0), Vector3(0.9, y, 0.0)],
			[Vector3(1.35, 0.02, 0.45), Vector3(0.0, y, 0.0)]]:
		ground.add_box(bar[0], Transform3D(basis, at + basis * (bar[1] as Vector3)), MARK)
	var glow := _kit(at, "glow")
	for i in BEACONS:
		var a := TAU * i / BEACONS
		var p := at + Vector3(cos(a), 0.0, sin(a)) * (r + 0.15)
		glow.add_box(Vector3(0.18, 0.12, 0.18), Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.06), BEACON)


## Au pied d'une échelle qui mène à un hélicoptère : un panneau « H » jaune
## à hauteur d'yeux, lisible depuis la rue.
func _ladder_sign(ladder: Dictionary) -> void:
	var top: Vector3 = ladder["position"]
	var out: Vector3 = ladder["out"]
	var basis := Basis(Vector3.UP, atan2(out.x, out.z))
	var at := Vector3(top.x, float(ladder["ground"]) + 3.1, top.z) + out * 0.62
	var kit := _kit(at, "small")
	kit.add_box(Vector3(1.0, 1.0, 0.06), Transform3D(basis, at), MARK)
	for bar: Array in [[Vector3(0.14, 0.66, 0.04), Vector3(-0.2, 0.0, 0.05)], [Vector3(0.14, 0.66, 0.04), Vector3(0.2, 0.0, 0.05)],
			[Vector3(0.3, 0.14, 0.04), Vector3(0.0, 0.0, 0.05)]]:
		kit.add_box(bar[0], Transform3D(basis, at + basis * (bar[1] as Vector3)), PAD)
