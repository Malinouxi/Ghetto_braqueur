class_name HeistSite
extends Node3D
## Ce qu'on braque dans un bâtiment (J8) : ses vitrines (`JewelCase`) et ses
## caméras (`SecurityCamera`), posées par Services dans le repère du
## bâtiment. `arm(true)` pendant un braquage : on peut les casser.

static var all: Array[HeistSite] = []

var service: IslandMap.Service
var cases: Array[JewelCase] = []
var cameras: Array[SecurityCamera] = []


static func create(svc: IslandMap.Service) -> HeistSite:
	var site := HeistSite.new()
	site.service = svc
	site.name = "Braquage_" + svc.name.validate_node_name()
	site.transform = svc.transform()
	if svc.kind == LandmarkModel.BIJOUTERIE:
		for at in LandmarkModel.jewel_cases():
			var c := JewelCase.new()
			c.position = at
			site.add_child(c)
			site.cases.append(c)
	for cam: Array in LandmarkModel.heist_cameras(svc.kind):
		var sc := SecurityCamera.new()
		sc.position = cam[0]
		sc.rotation.y = float(cam[1])
		site.add_child(sc)
		site.cameras.append(sc)
	return site


## Le site d'un bâtiment par son nom (« Bijouterie Oro Puro »), ou null.
static func named(site_name: String) -> HeistSite:
	for s in all:
		if is_instance_valid(s) and s.service.name == site_name:
			return s
	return null


func _enter_tree() -> void:
	if not all.has(self):
		all.append(self)


func _exit_tree() -> void:
	all.erase(self)


var armed := false
var _check := 0.0


## Plus de mission en cours (ratée, abandonnée) : on désarme.
func _physics_process(delta: float) -> void:
	if not armed:
		return
	_check -= delta
	if _check > 0.0:
		return
	_check = 1.0
	if Missions.current == null or Missions.current.run == null:
		arm(false)


func arm(on: bool) -> void:
	armed = on
	for c in cases:
		c.armed = on
	for c in cameras:
		c.armed = on


## Tout remis à neuf (début d'un braquage).
func repair() -> void:
	for c in cases:
		c.repair()
	for c in cameras:
		c.repair()


func broken_cases() -> int:
	var n := 0
	for c in cases:
		if c.broken:
			n += 1
	return n


## Une caméra en état la filme.
func filmed(at: Vector3) -> bool:
	for c in cameras:
		if c.sees(at):
			return true
	return false


func working_cameras() -> int:
	var n := 0
	for c in cameras:
		if not c.broken:
			n += 1
	return n


## Dans le bâtiment (emprise du toit, à 1 m près).
func is_inside(at: Vector3) -> bool:
	var local := global_transform.affine_inverse() * at
	var s := LandmarkModel.size_of(service.kind)
	var fz := LandmarkModel.facade_z(service.kind)
	return absf(local.x) < s.x * 0.5 + 1.0 and local.z > fz - 1.0 and local.z < s.z * 0.5 + 1.0 \
			and local.y > -2.0 and local.y < s.y
