# Ce qui vole à Puerto Ghetto (low-poly détaillé) : l'hélicoptère « œuf » des années 80
# (quatre livrées : Colibrí, Ángel de Urgencias, Halcón de la Policía, Il Padrino) et
# l'avionnette à aile haute (Gaviota, Pelícano, Tucán).
# exec(lowpoly.py), exec(cars.py), exec(bikes.py), puis ce fichier, puis
# build_all_aircraft(). Export : models/aircraft/<nom du .tres>.glb.
#
# Cotes dans le repère de Godot (passées par G()), reprises de HeliModel et PlaneModel :
# le moyeu du rotor, le rotor de queue, l'hélice, les roues, l'aile (collision) et le
# siège de la pilote restent où le jeu les attend. Rotors et hélice sont dans le jeu
# (ils tournent). Matériau « peinture » = body_color, « bande » = accent_color du .tres.

AIR_FILES = ["colibri", "angel_urgencias", "halcon_policia", "padrino", "gaviota", "pelicano", "tucan"]

# HeliModel
H_STATIONS = [
	[-1.85, 0.25, 0.2, 0.45, 0.95],
	[-1.45, 0.65, 0.55, 0.15, 1.5],
	[-0.7, 0.9, 0.75, 0.0, 1.75],
	[0.6, 0.92, 0.72, 0.0, 1.75],
	[1.3, 0.7, 0.5, 0.15, 1.65],
	[1.6, 0.35, 0.3, 0.5, 1.45],
]
GLASS_FROM = 0.8
BELLY_TO = 0.38
H_TAIL_END = 5.7
TAIL_ROTOR = (0.16, 2.25, 5.5)
HUB_Z = 0.15

# PlaneModel
P_WHEELS = [(-1.0, -0.4), (1.0, -0.4), (0.0, -2.6)]
P_WHEEL_R = 0.3
WING_Y = 2.45
WING_Z = -1.0
WING_CHORD = 1.5
PROP_HUB = (0.0, 1.45, -3.35)
P_TAIL_END = 4.9


def _smooth(a, b, t):
	t = t * t * (3.0 - 2.0 * t)
	return a + (b - a) * t


class AirKit(Bike):
	def __init__(self, name):
		self.name = name
		self.d = read_tres("../aircraft/" + name)
		self.M = bike_mats()
		text = open(PROJECT + "data/aircraft/%s.tres" % name, encoding="utf-8").read()
		m = re.search(r"^accent_color = Color\(([^)]*)\)", text, re.M)
		a = tuple(float(x) for x in m.group(1).split(",")) if m else (0.8, 0.1, 0.1)
		self.M.update({
			"stripe": mat("bande", a[:3]),
			"glass": mat("vitre", (0.14, 0.2, 0.26)),
			"skid": mat("patins", (0.55, 0.56, 0.58)),
			"red": mat("lumiere_rouge", (1.0, 0.1, 0.06), True),
			"green": mat("lumiere_verte", (0.1, 0.9, 0.25), True),
			"lamp": mat("lumiere_phare", (1.0, 0.95, 0.8), True),
			"panel": mat("tableau", (0.16, 0.16, 0.18)),
			"interior": mat("habitacle", (0.35, 0.33, 0.3)),
		})
		self.b = Builder("Caisse")
		self.lb = Builder("Feux")
		self.gb = Builder("Vitres")


def rounded_profile(hb, ht, y0, y1, levels):
	"""Section arrondie (moitié droite, de bas en haut) : demi-largeurs hb en bas,
	ht en haut ; `levels` = hauteurs imposées (coupures de couleur)."""
	h = y1 - y0
	ys = [y0, y0 + h * 0.1]
	for lv in levels:
		ys.append(min(max(lv, y0 + h * 0.12), y1 - h * 0.12))
	ys += [y1 - h * 0.1, y1]
	ys = sorted(set(round(y, 4) for y in ys))
	pts = []
	for y in ys:
		t = (y - y0) / max(h, 1e-4)
		w = hb + (ht - hb) * t
		# Arrondi : resserré tout en bas et tout en haut.
		round_k = math.sin(math.pi * min(max(t, 0.0), 1.0)) ** 0.35
		pts.append((w * (0.55 + 0.45 * round_k), y))
	return pts


def loft_body(k, stations, mof, levels):
	"""Fuselage à couples [z, demi-bas, demi-haut, bas, haut] (hauteurs absolues)."""
	rings = []
	counts = None
	for z, hb, ht, y0, y1 in stations:
		prof = rounded_profile(hb, ht, y0, y1, levels)
		if counts is None:
			counts = len(prof)
		# Même nombre de points partout (les niveaux hors du couple sont rabattus).
		while len(prof) < counts:
			prof.insert(-1, ((prof[-1][0] + prof[-2][0]) * 0.5, (prof[-1][1] + prof[-2][1]) * 0.5))
		prof = prof[:counts]
		ring = [G(-x, y, z) for x, y in reversed(prof)] + [G(x, y, z) for x, y in prof[1:-1]]
		# Anneau fermé : haut gauche → bas → haut droit (bas et haut au centre).
		ring = [G(0, prof[-1][1], z)] + [G(-x, y, z) for x, y in reversed(prof[1:-1])] + [G(0, prof[0][1], z)] + [G(x, y, z) for x, y in prof[1:-1]]
		rings.append(ring)
	k.b.loft(rings, mof, close=True)
	k.b.face(rings[0], mof(0, 0, Vector(rings[0][0])))
	k.b.face(list(reversed(rings[-1])), mof(len(rings) - 1, 0, Vector(rings[-1][0])))
	return rings


# --- Hélicoptère ---------------------------------------------------------------

def heli(k):
	M, d = k.M, k.d
	f = d["ground_clearance"]
	police = d.get("police", False)
	name = k.name
	st = [[z, hb, ht, f + y0, f + y1] for z, hb, ht, y0, y1 in H_STATIONS]
	# Couples intermédiaires pour arrondir l'œuf.
	fine = []
	for i in range(len(st) - 1):
		a, b = st[i], st[i + 1]
		for j in range(2):
			t = j / 2
			fine.append([a[c] + (b[c] - a[c]) * (t if c == 0 else _smooth(0, 1, t)) for c in range(5)])
	fine.append(st[-1])
	glass_until = -0.7

	def mof(ri, pi, ctr):
		y = ctr.z
		zz = -ctr.y
		if y < f + BELLY_TO:
			return M["stripe"]
		if y > f + GLASS_FROM + 0.01 and zz < glass_until:
			return M["glass"]
		return M["paint"]
	loft_body(k, fine, mof, [f + BELLY_TO, f + GLASS_FROM])
	# Fenêtres de portière (en relief) et bande sous les vitres, poignées, marche.
	for side in (-1, 1):
		k.box((0.03, 0.62, 1.15), (side * 0.86, f + 1.12, -0.1), M["glass"])
		k.box((0.035, 0.05, 1.2), (side * 0.865, f + 0.8, -0.1), M["dark"])
		k.box((0.03, 0.08, 1.9), (side * 0.9, f + 0.72, 0.0), M["stripe"])
		k.box((0.03, 0.03, 0.14), (side * 0.89, f + 0.95, 0.35), M["chrome"])
		k.box((0.25, 0.03, 0.3), (side * 0.9, f + 0.1, -0.2), M["dark"])
		k.box((0.035, 1.0, 0.04), (side * 0.87, f + 0.95, 0.5), M["dark"])
	# Montant central de la bulle, essuie-glace.
	k.tube((0, f + 0.75, -1.84), (0, f + 1.62, -1.2), 0.04, M["dark"], seg=4)
	k.tube((-0.25, f + 0.85, -1.65), (-0.05, f + 1.15, -1.55), 0.015, M["dark"], seg=4)
	# Intérieur : deux sièges, tableau de bord, manche, palonniers.
	for x in (-0.4, 0.4):
		k.box((0.5, 0.1, 0.5), (x, f + 0.4, -0.5), M["interior"])
		k.box((0.5, 0.65, 0.1), (x, f + 0.75, -0.22), M["interior"], rx=0.12)
		k.box((0.06, 0.4, 0.06), (x, f + 0.65, -0.25), M["dark"])
	k.box((1.3, 0.25, 0.25), (0, f + 0.8, -1.3), M["panel"], rx=-0.4)
	for x in (-0.45, -0.25, 0.05, 0.25):
		k.cyl_z(0.05, 0.05, 0.01, (x, f + 0.86, -1.42), M["glass"], seg=8)
	k.tube((-0.4, f + 0.12, -0.85), (-0.4, f + 0.62, -0.95), 0.03, M["dark"], seg=4)
	k.box((0.6, 0.6, 0.06), (0, f + 0.6, 0.55), M["interior"])
	# Carénage du moteur galbé, prises d'air, grilles, échappement, mât.
	k.blob((0.48, 0.22, 0.95), (0, f + 1.85, 0.4), M["paint"], seg=12, rings=6)
	k.box((0.95, 0.2, 1.7), (0, f + 1.82, 0.35), M["paint"])
	k.box((0.6, 0.18, 1.1), (0, f + 2.05, 0.45), M["paint"])
	for side in (-1, 1):
		k.box((0.03, 0.14, 0.35), (side * 0.48, f + 1.9, -0.25), M["dark"])
		for j in range(4):
			k.box((0.02, 0.012, 0.3), (side * 0.485, f + 1.84 + j * 0.035, 0.7), M["dark"])
	k.cyl_z(0.1, 0.09, 0.45, (0.18, f + 1.95, 1.55), M["trim"], seg=8, tilt=0.2)
	k.cyl_z(0.075, 0.075, 0.02, (0.18, f + 1.95, 1.56), M["dark"], seg=8)
	rh = d.get("rotor_height", 2.75)
	k.cyl_y(0.12, 0.07, rh - f - 2.1, (0, f + 2.1, HUB_Z), M["trim"], seg=8)
	k.cyl_y(0.16, 0.16, 0.05, (0, f + 2.12, HUB_Z), M["dark"], seg=8)
	for side in (-1, 1):
		k.tube((side * 0.1, f + 2.15, HUB_Z), (side * 0.06, rh - 0.12, HUB_Z), 0.025, M["chrome"], seg=4)
	# Poutre de queue ronde effilée, dérive, stabilisateur à plaques, patin de queue.
	z0, z1 = 1.4, H_TAIL_END
	boom_rot = Matrix.Rotation(math.pi * 0.5 - math.atan2(0.33, z1 - z0), 4, "X")
	k.b.cyl(0.21, 0.08, z1 - z0, G(0, f + 1.05, z0), M["paint"], seg=10, axis="Z", rot=boom_rot)
	k.b.cyl(0.2, 0.19, 0.4, G(0, f + 1.05 + 0.33 * 0.6 / (z1 - z0), z0 + 0.6), M["stripe"], seg=10, axis="Z", rot=boom_rot)
	fin = [(z1 - 0.55, f + 1.25), (z1 - 0.2, f + 1.25), (z1 + 0.3, f + 2.15), (z1 - 0.05, f + 2.2)]
	for side in (-1, 1):
		k.b.face([G(side * 0.04, y, z) for z, y in fin], M["stripe"])
	for i in range(4):
		za, ya = fin[i]
		zb, yb = fin[(i + 1) % 4]
		k.b.quad(G(-0.04, ya, za), G(0.04, ya, za), G(0.04, yb, zb), G(-0.04, yb, zb), M["stripe"])
	k.box((1.4, 0.05, 0.32), (0, f + 1.32, z1 - 0.8), M["paint"])
	for side in (-1, 1):
		k.box((0.04, 0.3, 0.3), (side * 0.7, f + 1.36, z1 - 0.8), M["stripe"])
	k.tube((0, f + 1.2, z1 - 0.4), (0, f + 0.75, z1 - 0.1), 0.04, M["skid"], seg=4)
	k.cyl_x(0.08, 0.08, 0.16, (0.08, TAIL_ROTOR[1], TAIL_ROTOR[2]), M["trim"], seg=8)
	# Patins : tubes ronds relevés devant, arceaux, marchepieds.
	for side in (-1, 1):
		x = side * 0.95
		k.tube((x, 0.05, 1.35), (x, 0.05, -1.5), 0.09, M["skid"], seg=6)
		k.tube((x, 0.05, -1.5), (x, 0.24, -1.78), 0.09, M["skid"], seg=6)
		for z in (-0.85, 0.75):
			k.tube((x, 0.05, z), (side * 0.75, f - 0.05, z), 0.08, M["skid"], seg=6)
			k.tube((side * 0.75, f - 0.05, z), (side * 0.5, f + 0.03, z), 0.08, M["skid"], seg=6)
	# Feux : phare d'atterrissage, position, anticollision.
	k.box((0.24, 0.14, 0.06), (0, f + 0.22, -1.62), M["lamp"], b=k.lb)
	k.box((0.08, 0.08, 0.12), (-0.72, f + 0.32, -1.0), M["red"], b=k.lb)
	k.box((0.08, 0.08, 0.12), (0.72, f + 0.32, -1.0), M["green"], b=k.lb)
	k.cyl_y(0.06, 0.06, 0.1, (0, f + 2.2, z1 + 0.22), M["red"], seg=8, b=k.lb)
	k.cyl_y(0.08, 0.08, 0.06, (0, f - 0.05, 0.3), M["red"], seg=8, b=k.lb)
	k.box((0.06, 0.04, 0.1), (0, f + 2.25, 0.2), M["red"], b=k.lb)
	# Livrées.
	if police:
		# Projecteur orientable sous le nez, haut-parleur, antennes.
		k.box((0.1, 0.2, 0.1), (0.5, f - 0.05, -1.25), M["dark"])
		k.cyl_z(0.13, 0.15, 0.25, (0.5, f - 0.2, -1.2), M["dark"], seg=10, tilt=-0.3)
		k.cyl_z(0.13, 0.13, 0.02, (0.5, f - 0.27, -1.45), M["lamp"], seg=10, b=k.lb, tilt=-0.3)
		k.box((0.25, 0.15, 0.2), (-0.5, f - 0.05, -1.0), M["trim"])
		k.tube((0, f + 0.0, 0.9), (0, f - 0.45, 1.2), 0.015, M["dark"], seg=4)
		k.tube((0.3, f + 1.75, 1.3), (0.35, f + 2.2, 1.5), 0.015, M["dark"], seg=4)
	elif name == "angel_urgencias":
		# Croix ambulance remplacée par une étoile de vie bleue sur les portes arrière,
		# treuil de sauvetage, crochet, gyrophare orange.
		for side in (-1, 1):
			for a in range(3):
				k.box((0.02, 0.36, 0.1), (side * 0.89, f + 1.15, 0.45), M["blue"], rx=a * math.pi / 3)
		k.box((0.12, 0.2, 0.6), (0.95, f + 1.6, -0.5), M["dark"])
		k.tube((0.95, f + 1.6, -0.75), (1.05, f + 1.75, -0.85), 0.05, M["dark"], seg=4)
		k.cyl_y(0.05, 0.05, 0.08, (0, f + 1.98, -0.4), M["amber"], seg=8, b=k.lb)
	elif name == "padrino":
		# Chromes et filets dorés, sièges en cuir crème, rideaux tirés à l'arrière.
		for side in (-1, 1):
			k.box((0.032, 0.025, 2.2), (side * 0.905, f + 0.62, 0.05), M["gold"])
			k.box((0.032, 0.025, 1.2), (side * 0.875, f + 1.45, -0.1), M["gold"])
		for x in (-0.4, 0.4):
			k.box((0.52, 0.04, 0.52), (x, f + 0.46, -0.5), M["cream"])
		k.box((1.5, 0.55, 0.03), (0, f + 1.1, 0.45), M["seat_red"])
	else:
		# Colibrí : flammes de course sur les flancs.
		for side in (-1, 1):
			for j in range(3):
				k.box((0.032, 0.07, 0.45 - j * 0.1), (side * 0.905, f + 0.55 + j * 0.09, 0.95 + j * 0.05), M["dark"])


# --- Avionnette ----------------------------------------------------------------

def plane(k):
	M, d = k.M, k.d
	half = d.get("wingspan", 11.0) * 0.5
	# Fuselage à couples, du capot à la queue.
	st = [
		[-3.25, 0.38, 0.34, 1.1, 1.8],
		[-2.9, 0.55, 0.5, 0.88, 2.0],
		[-2.4, 0.6, 0.55, 0.82, 2.08],
		[-1.6, 0.6, 0.55, 0.8, 2.38],
		[-0.6, 0.6, 0.55, 0.8, 2.4],
		[0.0, 0.58, 0.5, 0.82, 2.35],
		[0.8, 0.5, 0.42, 0.95, 2.15],
		[2.0, 0.36, 0.3, 1.2, 2.0],
		[3.5, 0.2, 0.18, 1.45, 1.95],
		[P_TAIL_END, 0.1, 0.08, 1.62, 1.9],
	]
	cab0, cab1, belt = -1.6, 0.0, 1.62

	def mof(ri, pi, ctr):
		y = ctr.z
		zz = -ctr.y
		if zz < -2.4:
			return M["dark"] if zz < -2.9 else M["paint"]
		if cab0 < zz < cab1 and y > belt + 0.01:
			return M["glass"]
		if 1.18 < y < 1.36:
			return M["stripe"]
		return M["paint"]
	loft_body(k, st, mof, [1.18, 1.36, belt])
	# Montants des vitres, porte, marchepied, poignée.
	for side in (-1, 1):
		for z in (-1.6, -0.75, 0.0):
			k.box((0.04, 0.75, 0.06), (side * 0.6, 2.0, z), M["paint"])
		k.box((0.02, 0.02, 0.9), (side * 0.6, 1.0, -1.15), M["dark"])
		k.box((0.02, 0.9, 0.02), (side * 0.6, 1.4, -0.72), M["dark"])
		k.box((0.02, 0.03, 0.12), (side * 0.61, 1.45, -0.85), M["chrome"])
		k.box((0.25, 0.03, 0.18), (side * 0.75, 0.62, -0.7), M["dark"])
		k.tube((side * 0.58, 0.9, -0.7), (side * 0.75, 0.62, -0.7), 0.03, M["dark"], seg=4)
	# Pare-brise incliné (vitré) et toit.
	k.box((1.06, 0.6, 0.04), (0, 2.12, -1.85), M["glass"], rx=-0.85)
	# Intérieur : deux sièges, tableau, manches.
	for x in (-0.28, 0.28):
		k.box((0.42, 0.1, 0.45), (x, 1.07, -0.85), M["interior"])
		k.box((0.42, 0.6, 0.08), (x, 1.4, -0.6), M["interior"], rx=0.15)
		k.tube((x, 1.0, -1.35), (x, 1.5, -1.45), 0.035, M["dark"], seg=4)
		k.box((0.2, 0.04, 0.04), (x, 1.5, -1.45), M["dark"])
	k.box((1.05, 0.28, 0.2), (0, 1.72, -1.6), M["panel"], rx=-0.3)
	for x in (-0.35, -0.2, 0.0, 0.2, 0.35):
		k.cyl_z(0.04, 0.04, 0.01, (x, 1.76, -1.71), M["glass"], seg=8)
	# Capot moteur : prises d'air, échappements, entrée du radiateur d'huile.
	for side in (-1, 1):
		k.box((0.25, 0.15, 0.05), (side * 0.2, 1.8, -3.24), M["rubber"])
		k.cyl_z(0.035, 0.035, 0.2, (side * 0.45, 0.95, -2.65), M["trim"], seg=6, tilt=-0.4)
		for j in range(4):
			k.box((0.02, 0.012, 0.25), (side * 0.56, 1.5 + j * 0.06, -2.7), M["trim"])
	k.box((0.3, 0.12, 0.2), (0, 0.9, -3.05), M["rubber"])
	k.cyl_z(0.12, 0.14, 0.08, (0, 1.45, -3.22), M["trim"], seg=10)
	# Aile haute : profil (bord d'attaque arrondi), saumons et bandes, ailerons, volets.
	prof = [(-0.75, 0.0), (-0.68, 0.07), (-0.45, 0.1), (0.1, 0.07), (0.75, 0.0), (0.1, -0.03), (-0.45, -0.04), (-0.68, -0.03)]
	xs = [-half, -half + 1.2, -half + 1.25, -0.6, 0.6, half - 1.25, half - 1.2, half]
	rings = [[G(x, WING_Y + py, WING_Z + pz) for pz, py in prof] for x in xs]

	def wmof(ri, pi, ctr):
		x = ctr.x
		if abs(x) > half - 1.2:
			return M["stripe"]
		return M["paint"]
	k.b.loft(rings, wmof, close=True)
	k.b.face(rings[0], M["stripe"])
	k.b.face(list(reversed(rings[-1])), M["stripe"])
	for side in (-1, 1):
		k.box((half * 0.42, 0.01, 0.02), (side * half * 0.62, WING_Y + 0.04, WING_Z + 0.35), M["dark"])
		k.box((half * 0.35, 0.01, 0.02), (side * half * 0.25, WING_Y + 0.05, WING_Z + 0.4), M["dark"])
		k.box((0.012, 0.012, 0.35), (side * half * 0.41, WING_Y + 0.05, WING_Z + 0.55), M["dark"])
		# Mâts en V vers le fuselage, avec jambe de force.
		k.b.bar(G(side * 0.55, 1.0, -0.6), G(side * half * 0.51, WING_Y - 0.06, -0.6), 0.06, 0.12, M["skid"])
		k.b.bar(G(side * 0.55, 1.0, -0.8), G(side * half * 0.51, WING_Y - 0.06, -1.3), 0.06, 0.12, M["skid"])
		k.tube((side * half * 0.3, 1.82, -0.9), (side * half * 0.3, WING_Y - 0.06, -0.9), 0.03, M["skid"], seg=4)
		# Bouchon de réservoir et tube de Pitot.
		k.cyl_y(0.04, 0.04, 0.02, (side * 1.2, WING_Y + 0.1, WING_Z - 0.3), M["chrome"], seg=6)
	k.tube((-half * 0.7, WING_Y - 0.05, WING_Z - 0.3), (-half * 0.7, WING_Y - 0.05, WING_Z - 0.95), 0.02, M["chrome"], seg=4)
	# Empennage : dérive (gouverne à la couleur de la bande), stabilisateur et profondeur.
	fin = [(P_TAIL_END - 1.4, 1.95), (P_TAIL_END - 0.1, 1.9), (P_TAIL_END + 0.05, 3.0), (P_TAIL_END - 0.45, 3.0)]
	for side in (-1, 1):
		k.b.face([G(side * 0.05, y, z) for z, y in fin], M["paint"])
	for i in range(4):
		za, ya = fin[i]
		zb, yb = fin[(i + 1) % 4]
		k.b.quad(G(-0.05, ya, za), G(0.05, ya, za), G(0.05, yb, zb), G(-0.05, yb, zb), M["paint"])
	k.box((0.11, 1.0, 0.35), (0, 2.45, P_TAIL_END - 0.05), M["stripe"])
	te = P_TAIL_END
	plan = [(0.0, te - 1.0), (1.7, te - 0.2), (1.7, te + 0.15), (-1.7, te + 0.15), (-1.7, te - 0.2)]
	plan = [(x, -z) for x, z in plan]
	prism(k.b, plan, plan, 1.78, 1.84, M["paint"], cap_bottom=True)
	for sgn in (-1, 1):
		k.box((1.5, 0.065, 0.3), (sgn * 0.85, 1.81, te + 0.06), M["stripe"])
	# Train fixe : roues carénées (pantalons), jambes à ressort, roulette avant.
	for i, (x, z) in enumerate(P_WHEELS):
		nose = i == len(P_WHEELS) - 1
		c = (x, P_WHEEL_R, z)
		k.cyl_x(P_WHEEL_R, P_WHEEL_R, 0.15, c, M["rubber"], seg=12)
		k.cyl_x(P_WHEEL_R * 0.5, P_WHEEL_R * 0.5, 0.17, c, M["chrome"], seg=8)
		k.blob((0.13, 0.22, 0.48), (x, P_WHEEL_R + 0.08, z + 0.05), M["paint"], seg=10, rings=5)
		if nose:
			k.tube((0, P_WHEEL_R + 0.1, z), (0, 0.95, z - 0.15), 0.07, M["skid"], seg=6)
			k.tube((0, 0.75, z - 0.1), (0, 0.95, z - 0.15), 0.12, M["dark"], seg=6)
		else:
			k.b.bar(G(x, P_WHEEL_R + 0.12, z), G(x * 0.4, 0.95, z), 0.07, 0.14, M["skid"])
	# Feux : phare d'atterrissage (aile gauche), position, anticollision, stroboscope.
	k.box((0.3, 0.1, 0.06), (-1.6, WING_Y - 0.06, WING_Z - WING_CHORD * 0.5 - 0.01), M["lamp"], b=k.lb)
	k.box((0.1, 0.1, 0.2), (-half - 0.04, WING_Y, WING_Z), M["red"], b=k.lb)
	k.box((0.1, 0.1, 0.2), (half + 0.04, WING_Y, WING_Z), M["green"], b=k.lb)
	k.box((0.12, 0.12, 0.12), (0, 3.04, P_TAIL_END - 0.42), M["lamp"], b=k.lb)
	k.cyl_y(0.05, 0.05, 0.06, (0, 2.4, -0.3), M["red"], seg=8, b=k.lb)
	k.tube((0, 2.4, 0.4), (0, 2.75, 0.8), 0.015, M["dark"], seg=4)
	# Immatriculation peinte (bandes sombres) sur l'arrière du fuselage.
	for side in (-1, 1):
		for j in range(4):
			k.box((0.02, 0.22, 0.1), (side * (0.42 - 0.03 * j), 1.62, 1.1 + j * 0.2), M["dark"])


def build_aircraft(name, reset=True):
	if reset:
		reset_scene()
	k = AirKit(name)
	if k.d["body_style"] == "heli":
		heli(k)
	else:
		plane(k)
	return k.finish()


def build_all_aircraft(export=True):
	out = {}
	os.makedirs(PROJECT + "models/aircraft", exist_ok=True)
	for name in AIR_FILES:
		objs = build_aircraft(name)
		out[name] = tri_count(objs)
		if export:
			export_glb(PROJECT + "models/aircraft/%s.glb" % name, objs)
	return out


def air_gallery():
	reset_scene()
	x = 0.0
	for name in AIR_FILES:
		objs = build_aircraft(name, reset=False)
		for o in objs:
			o.location.x += x
		x += 4.5 if "heli" in name or x < 15 else 13.0
