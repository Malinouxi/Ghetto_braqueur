class_name Helipads
extends RefCounted
## Hélistations (J7) : une sur l'aire de l'aérodrome, une sur le toit de
## l'hôpital (on y monte par une échelle sur la façade, côté cour), une à la
## poupe de *La Dolce Mafia*. Chacune a son hélicoptère (AircraftSpots le crée et
## le remet en place quand elle est loin). Dernière passe du générateur, sans
## tirage au sort : rien ne bouge ailleurs sur l'île.
##
## `IslandMap.helipads` : {"site", "position" (dessus de l'aire), "yaw" (cap
## de l'hélicoptère posé), "radius", "heli" (fichier de data/aircraft),
## "painted" (l'aire est à dessiner : pas celle du yacht, déjà peinte)}.

## Rayon d'une aire peinte (m).
const PAD_RADIUS := 5.0
## Aire de l'aérodrome, au sud des avionnettes.
const AIRFIELD_PAD := Vector2(-1048.0, -896.0)
const AIRFIELD_YAW := PI * 0.5
## Sur le toit de l'hôpital (repère du bâtiment, ServiceModel) : centre de
## l'aire à plat, et l'échelle de la façade (x).
const HOSPITAL_PAD := Vector2(-4.5, 4.0)
const HOSPITAL_LADDER_X := -11.2
## Rayon de l'aire du yacht (plus étroite : la poupe fait 9 m).
const YACHT_PAD_RADIUS := 4.2


static func place(gen: IslandGenerator) -> void:
	var map := gen.map
	var pads: Array[Dictionary] = []
	if not map.airfield.is_empty():
		var at := Vector3(AIRFIELD_PAD.x, 0.0, AIRFIELD_PAD.y)
		at.y = map.height_at(at.x, at.z)
		pads.append({"site": &"aerodrome", "position": at, "yaw": AIRFIELD_YAW, "radius": PAD_RADIUS,
				"heli": "colibri", "painted": true})
	for svc in map.services:
		if svc.kind != ServiceModel.HOPITAL:
			continue
		var xf := svc.transform()
		var roof := ServiceModel.roof_height(svc.kind)
		pads.append({"site": &"hopital", "position": xf * Vector3(HOSPITAL_PAD.x, roof, HOSPITAL_PAD.y),
				"yaw": svc.yaw + PI * 0.5, "radius": PAD_RADIUS, "heli": "angel_urgencias", "painted": true})
		# Échelle sur la façade, au bout à gauche (côté cour, vers la rue).
		var fz := ServiceModel.facade_z(svc.kind)
		map.ladders.append({"position": xf * Vector3(HOSPITAL_LADDER_X, roof, fz), "out": xf.basis * Vector3.FORWARD,
				"bottom": svc.position.y, "ground": svc.position.y, "site": &"toit"})
		break
	if map.marina.has("mafia"):
		var yacht: Dictionary = map.marina["mafia"]
		var xf := Transform3D(Basis(Vector3.UP, yacht["yaw"]), yacht["position"])
		var half: float = yacht["length"] * 0.5
		pads.append({"site": &"yacht", "position": xf * Vector3(0.0, Seaside.MAFIA_DECK, half - Seaside.MAFIA_PAD),
				"yaw": float(yacht["yaw"]) + PI * 0.5, "radius": YACHT_PAD_RADIUS, "heli": "padrino", "painted": false})
	map.helipads = pads


## Où poser l'hélicoptère d'une aire : nez au cap de l'aire, le centre du
## rotor (pas les patins, la queue dépasse derrière) au milieu.
static func heli_transform(pad: Dictionary) -> Transform3D:
	var basis := Basis(Vector3.UP, float(pad["yaw"]))
	var at: Vector3 = pad["position"]
	return Transform3D(basis, at - basis * Vector3(0.0, 0.0, HeliModel.HUB_Z) + Vector3.UP * 0.05)
