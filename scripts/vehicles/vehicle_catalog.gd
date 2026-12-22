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
	# Retours (4/5) : la fournée des années 80, répartie par quartier
	# (`ZoneData.vehicle_weights`).
	"res://data/vehicles/escarabajo.tres",
	"res://data/vehicles/dos_caballos.tres",
	"res://data/vehicles/cuatro_ele.tres",
	"res://data/vehicles/minimo.tres",
	"res://data/vehicles/tiburon_diosa.tres",
	"res://data/vehicles/golfo_gti.tres",
	"res://data/vehicles/kombi_paz.tres",
	"res://data/vehicles/meharito.tres",
	# Acte 4 (1/6) : la décapotable rose d'Enzo Fortuna (et de ses imitateurs).
	"res://data/vehicles/fantasia_rosa.tres",
	# Voiture de police (J4) : jamais tirée au hasard dans les quartiers.
	"res://data/vehicles/patrulla.tres",
	# Quad de la police de la plage (J6), pas plus tiré au hasard.
	"res://data/vehicles/toro_policia.tres",
]


## Services de la ville (jalon « Vie ») : à part, comme les bateaux (ni la
## circulation ordinaire, ni les voitures garées, ni l'export ne les tirent).
const SERVICE_PATHS: Array[String] = [
	"res://data/vehicles/basurero.tres",
	"res://data/vehicles/bomba_furiosa.tres",
	"res://data/vehicles/ambulancia_milagro.tres",
	# Cabines 4/6 : la bétonnière (« L'abri » du Prophète).
	"res://data/vehicles/betonniere.tres",
]


## Un véhicule des services par nom de fichier (sans .tres).
static func service(file: String) -> VehicleData:
	return load("res://data/vehicles/%s.tres" % file) as VehicleData


## Bateaux (J7) : à part, pour que rien de ce qui roule (circulation, voitures
## garées, export, garage) ne les tire.
const BOAT_PATHS: Array[String] = [
	"res://data/boats/delfin_900.tres",
	"res://data/boats/cigarro_veloz.tres",
	"res://data/boats/pescadora.tres",
	"res://data/boats/bling_bling_32.tres",
	"res://data/boats/vedette_policia.tres",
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


## Aéronefs (J7) : hélicoptères et avions.
const AIR_PATHS: Array[String] = [
	"res://data/aircraft/colibri.tres",
	"res://data/aircraft/angel_urgencias.tres",
	"res://data/aircraft/padrino.tres",
	"res://data/aircraft/gaviota.tres",
	"res://data/aircraft/tucan.tres",
	"res://data/aircraft/pelicano.tres",
	"res://data/aircraft/halcon_policia.tres",
	# Refonte des aéronefs : l'hélico de la base, le birotor, le biplan, le
	# bimoteur, le jet, l'hydravion et l'ULM.
	"res://data/aircraft/mastin_loco.tres",
	"res://data/aircraft/camello.tres",
	"res://data/aircraft/abeja.tres",
	"res://data/aircraft/abuela.tres",
	"res://data/aircraft/flecha_dorada.tres",
	"res://data/aircraft/pato_borracho.tres",
	"res://data/aircraft/murcielago.tres",
]


## Ce que propose le menu de debug : ce qui roule, les bateaux, puis ce qui vole.
static func debug_paths() -> Array[String]:
	var paths := PATHS.duplicate()
	paths.append_array(SERVICE_PATHS)
	paths.append_array(BOAT_PATHS)
	paths.append_array(AIR_PATHS)
	return paths


## Un aéronef par son nom de fichier (« colibri »), ou null.
static func aircraft(file: String) -> VehicleData:
	return load("res://data/aircraft/%s.tres" % file) as VehicleData


static func load_services() -> Array[VehicleData]:
	var result: Array[VehicleData] = []
	for path in SERVICE_PATHS:
		result.append(load(path) as VehicleData)
	return result


static func load_boats() -> Array[VehicleData]:
	var result: Array[VehicleData] = []
	for path in BOAT_PATHS:
		var data := load(path) as VehicleData
		if data:
			result.append(data)
	return result


## Un bateau par son nom de fichier (« cigarro_veloz »), ou null.
static func boat(file: String) -> VehicleData:
	return load("res://data/boats/%s.tres" % file) as VehicleData


## Le véhicule qui convient : un bateau (Boat), un hélicoptère (Helicopter),
## un avion (Airplane) ou ce qui roule (Vehicle).
static func instantiate(data: VehicleData) -> Vehicle:
	if data.is_boat():
		return Boat.create_boat(data)
	if data.is_heli():
		return Helicopter.create_heli(data)
	if data.has_floats():
		return Seaplane.create_seaplane(data)
	if data.is_plane():
		return Airplane.create_plane(data)
	return Vehicle.create(data)
