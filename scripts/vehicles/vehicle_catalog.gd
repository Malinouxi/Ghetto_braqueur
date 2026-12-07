class_name VehicleCatalog
extends RefCounted
## Liste des véhicules disponibles (menu de debug, apparition).

const PATHS: Array[String] = [
	"res://data/vehicles/grosso_familia.tres",
	"res://data/vehicles/sedanita.tres",
	"res://data/vehicles/vendetta_turbo.tres",
	"res://data/vehicles/mulo_4x4.tres",
	# Voiture de police (J4) : jamais tirée au hasard dans les quartiers.
	"res://data/vehicles/patrulla.tres",
]


static func load_all() -> Array[VehicleData]:
	var result: Array[VehicleData] = []
	for path in PATHS:
		var data := load(path) as VehicleData
		if data:
			result.append(data)
	return result
