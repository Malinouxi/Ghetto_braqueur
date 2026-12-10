class_name VehicleMath
extends RefCounted
## Fonctions de calcul pures des véhicules (faciles à tester).


## Raideur de ressort (N/m) pour une fréquence propre donnée.
static func spring_rate(corner_mass: float, frequency_hz: float) -> float:
	return corner_mass * pow(TAU * frequency_hz, 2.0)


## Coefficient d'amortisseur (N·s/m) pour un taux d'amortissement donné.
static func damper_rate(spring: float, corner_mass: float, damping_ratio: float) -> float:
	return 2.0 * damping_ratio * sqrt(spring * corner_mass)


## Force de suspension : ressort + amortisseur, jamais négative (une roue ne tire pas).
static func suspension_force(compression: float, compression_speed: float,
		spring: float, damper: float, max_force: float) -> float:
	return clampf(spring * compression + damper * compression_speed, 0.0, max_force)


## Force du moteur aux roues : limitée par l'adhérence au démarrage, puis par la puissance.
static func engine_force(power_w: float, max_force: float, speed: float) -> float:
	return minf(max_force, power_w / maxf(absf(speed), 0.1))


## Coefficient de traînée tel que la vitesse maximale soit atteinte à pleine puissance.
static func drag_coefficient(power_w: float, top_speed: float) -> float:
	return power_w / pow(maxf(top_speed, 1.0), 3.0)


## Ramène (longitudinal, latéral) dans le cercle de friction.
## Renvoie la force bornée et, en z, le taux de glisse (0 = accroche, 1 = glisse fort).
static func friction_circle(f_long: float, f_lat: float, max_force: float) -> Vector3:
	var length := Vector2(f_long, f_lat).length()
	if length <= max_force or length <= 0.0:
		return Vector3(f_long, f_lat, 0.0)
	var scale := max_force / length
	return Vector3(f_long * scale, f_lat * scale, clampf(1.0 - scale, 0.0, 1.0))


## Part du braquage disponible selon la vitesse (m/s).
static func steer_factor(speed: float, high_speed_factor: float, reference_speed: float = 40.0) -> float:
	return lerpf(1.0, high_speed_factor, clampf(absf(speed) / reference_speed, 0.0, 1.0))


## Braquage maximal (rad) à `speed` m/s pour ne pas dépasser l'accélération
## latérale `max_lateral` (m/s²) : v²·tan(δ)/empattement ≤ a.
static func grip_steer_limit(speed: float, wheelbase: float, max_lateral: float) -> float:
	var v2 := speed * speed
	if v2 < 0.01:
		return PI * 0.5
	return atan(max_lateral * wheelbase / v2)


## Vitesse de lacet (rad/s) attendue pour un angle de braquage donné.
static func desired_yaw_rate(speed: float, steer_angle: float, wheelbase: float) -> float:
	return speed * tan(steer_angle) / maxf(wheelbase, 0.1)


## Rapport engagé et régime moteur simulés (pour le son et le compteur).
## Renvoie Vector2(rapport, tr/min).
static func gear_and_rpm(speed: float, top_speed: float, gear_count: int,
		idle_rpm: float, redline_rpm: float) -> Vector2:
	var v := absf(speed)
	var count := maxi(gear_count, 1)
	for gear in range(1, count + 1):
		# Rapports de plus en plus longs : 1re courte, dernière jusqu'à la vitesse max.
		var gear_top := top_speed * pow(float(gear) / count, 0.8)
		if v <= gear_top or gear == count:
			var rpm := redline_rpm * v / maxf(gear_top, 0.1)
			return Vector2(gear, clampf(rpm, idle_rpm, redline_rpm))
	return Vector2(count, redline_rpm)
