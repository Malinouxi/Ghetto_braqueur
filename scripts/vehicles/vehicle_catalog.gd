class_name VehicleCatalog
extends RefCounted
## Liste des véhicules disponibles (menu de debug, apparition).

const PATHS: Array[String] = [
	"res://data/vehicles/grosso_familia.tres",
	"res://data/vehicles/sedanita.tres",
	"res://data/vehicles/vendetta_turbo.tres",
	"res://data/vehicles/mulo_4x4.tres",
	# Ville dense : camionnette, dépanneuse (elle remorque), moto.
	"res://data/vehicles/furgon.tres",
	"res://data/vehicles/grua_paco.tres",
	"res://data/vehicles/rayo_250.tres",
	# Taxi (J5) : les courses de taxi (Jobs).
	"res://data/vehicles/taxi.tres",
	# Toute l'île (J6) : moto-cross, scooter, quad, buggy, voiturette de golf.
	"res://data/vehicles/cabra_125.tres",
	"res://data/vehicles/mosquito_50.tres",
	"res://data/vehicles/toro_350.tres",
	"res://data/vehicles/pulga_playera.tres",
	"res://data/vehicles/birdie_royal.tres",
	# Voiture de police (J4) : jamais tirée au hasard dans les quartiers.
	"res://data/vehicles/patrulla.tres",
	# Quad de la police de la plage (J6), pas plus tiré au hasard.
	"res://data/vehicles/toro_policia.tres",
]


static func load_all() -> Array[VehicleData]:
	var result: Array[VehicleData] = []
	for path in PATHS:
		var data := load(path) as VehicleData
		if data:
			result.append(data)
	return result


## Une voiture ordinaire (ni camion, ni moto, ni police) : celles qu'une
## dépanneuse peut emmener.
static func is_car(data: VehicleData) -> bool:
	return data.body_style in [&"sedan", &"wagon", &"sport", &"offroad", &"taxi"]
