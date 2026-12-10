# Deux-roues et engins de loisir de Puerto Ghetto (low-poly détaillé) : moto,
# moto-cross, scooter, quads (dont celui de la police de la plage), buggy, voiturette.
# exec(lowpoly.py), exec(cars.py) (pour read_tres), puis ce fichier, puis build_all_bikes().
#
# Les cotes sont écrites dans le repère de Godot (x, y haut, z arrière) et passées
# dans celui de Blender par G() : on garde au centimètre près la selle, le guidon,
# le volant et le mât du gyrophare de l'ancien modèle (le pilote y est posé par le
# jeu). Les roues restent dans le jeu (elles tournent et braquent).

BIKE_FILES = ["rayo_250", "cabra_125", "mosquito_50", "toro_350", "toro_policia", "pulga_playera", "birdie_royal"]

MOTO_SEAT = 0.86
CROSS_SEAT = 0.95
SCOOTER_SEAT = 0.8
QUAD_SEAT = 0.88
QUAD_MAST = 1.3
BUGGY_SEAT = 0.62
CART_SEAT = 0.72


def G(x, y, z):
	"""Point du repère de Godot → Blender."""
	return (x, -z, y)


def rest_ground(d):
	f = d.get("suspension_frequency", 1.8)
	return min(9.8 / (2.0 * math.pi * f) ** 2, d.get("suspension_rest", 0.3))


def bike_mats():
	return {
		"paint": mat("peinture", (0.8, 0.8, 0.8)),
		"dark": mat("noir", (0.08, 0.08, 0.1)),
		"trim": mat("garniture", (0.25, 0.25, 0.27)),
		"alu": mat("alu", (0.62, 0.62, 0.64)),
		"chrome": mat("chrome", (0.8, 0.8, 0.82)),
		"rubber": mat("caoutchouc", (0.05, 0.05, 0.06)),
		"seat": mat("selle", (0.1, 0.09, 0.09)),
		"cream": mat("creme", (0.93, 0.9, 0.82)),
		"seat_red": mat("sieges_rouges", (0.55, 0.1, 0.08)),
		"plate": mat("plaque", (0.97, 0.95, 0.88)),
		"gold": mat("or", (0.85, 0.65, 0.2)),
		"spring": mat("ressort", (0.9, 0.55, 0.1)),
		"blue": mat("bleu_police", (0.15, 0.3, 0.75)),
		"green": mat("vert_sac", (0.12, 0.3, 0.18)),
		"white": mat("blanc", (0.95, 0.95, 0.93)),
		"glass": mat("vitre", (0.12, 0.16, 0.22)),
		"head": mat("lumiere_phare", (1.0, 0.95, 0.75), True),
		"tail": mat("lumiere_feu", (0.9, 0.08, 0.05), True),
		"amber": mat("lumiere_orange", (1.0, 0.55, 0.05), True),
	}


class Bike:
	"""Un engin : trois builders (carrosserie, feux, vitres) en coordonnées Godot."""

	def __init__(self, name):
		self.name = name
		self.d = read_tres(name)
		d = self.d
		self.M = bike_mats()
		self.g = rest_ground(d)
		self.r = d["wheel_radius"]
		self.ww = d["wheel_width"]
		self.axle = self.g + self.r
		self.fz = -d["wheelbase"] * 0.5
		self.rz = d["wheelbase"] * 0.5
		self.half = d["track_width"] * 0.5
		self.b = Builder("Caisse")
		self.lb = Builder("Feux")
		self.gb = Builder("Vitres")

	# --- Primitives en coordonnées Godot --------------------------------------

	def box(self, size, at, m, rx=0.0, ry=0.0, rz=0.0, b=None):
		"""Pavé (taille Godot x, y, z), tourné de rx autour de X (Godot), ry autour de Y."""
		b = b or self.b
		mtx = (Matrix.Translation(Vector(G(*at))) @ Matrix.Rotation(ry, 4, "Z")
				@ Matrix.Rotation(rx, 4, "X") @ Matrix.Rotation(rz, 4, "Y"))
		b.box((size[0], size[2], size[1]), (0, 0, 0), m, mtx=mtx)

	def tube(self, a, c, thick, m, seg=6, b=None):
		(b or self.b).beam(G(*a), G(*c), thick, m, seg=seg)

	def cyl_x(self, r0, r1, length, center, m, seg=10, b=None):
		"""Cylindre le long de X (Godot), centré."""
		x, y, z = center
		(b or self.b).cyl(r0, r1, length, G(x - length * 0.5, y, z), m, seg=seg, axis="X")

	def cyl_z(self, r0, r1, length, front, m, seg=10, tilt=0.0, b=None):
		"""Cylindre le long de l'axe de la moto, de `front` vers l'avant (−Z Godot) :
		r0 à l'arrière, r1 devant (phares, pots). tilt : le nez qui monte."""
		rot = Matrix.Rotation(tilt, 4, "X")
		(b or self.b).cyl(r0, r1, length, G(*front), m, seg=seg, axis="Y", rot=rot)

	def cyl_y(self, r0, r1, h, base, m, seg=10, b=None):
		(b or self.b).cyl(r0, r1, h, G(*base), m, seg=seg, axis="Z")

	def blob(self, size, at, m, seg=10, rings=6, b=None):
		"""Ellipsoïde (réservoir, carénage) de demi-axes Godot."""
		(b or self.b).sphere(1.0, G(*at), m, seg=seg, rings=rings, scale=(size[0], size[2], size[1]))

	def lamp(self, r, at, m_body=None, depth=0.1, seg=10):
		"""Phare rond tourné vers l'avant : cuvette chromée et glace allumée."""
		x, y, z = at
		self.cyl_z(r * 0.85, r, depth, (x, y, z + depth), m_body or self.M["chrome"], seg=seg)
		self.cyl_z(r * 0.82, r * 0.82, 0.012, (x, y, z + 0.004), self.M["head"], seg=seg, b=self.lb)

	def fins(self, w, d, at, n, step, m=None):
		for k in range(n):
			self.box((w, 0.022, d), (at[0], at[1] + k * step, at[2]), m or self.M["dark"])

	def mirror(self, root, side, length=0.2, r=0.045):
		x, y, z = root
		tip = (x + side * 0.05, y + length, z - 0.02)
		self.tube(root, tip, 0.016, self.M["chrome"], seg=4)
		self.b.cyl(r, r, 0.015, G(tip[0], tip[1] + 0.02, tip[2] + 0.01), self.M["chrome"], seg=8, axis="Y")

	def grips(self, y, z, width, m=None):
		"""Guidon tubulaire et poignées en caoutchouc."""
		M = self.M
		self.tube((-width * 0.5, y, z), (width * 0.5, y, z), 0.026, m or M["chrome"])
		for side in (-1, 1):
			self.cyl_x(0.024, 0.024, 0.12, (side * (width * 0.5 - 0.06), y, z), M["rubber"], seg=6)
			self.box((0.04, 0.012, 0.07), (side * (width * 0.5 - 0.16), y + 0.015, z - 0.05), M["dark"])

	def finish(self):
		out = [self.b.finish()]
		if self.lb.bm.faces:
			out.append(self.lb.finish())
		else:
			self.lb.bm.free()
		if self.gb.bm.faces:
			out.append(self.gb.finish())
		else:
			self.gb.bm.free()
		return out


# --- Moto (Rayo 250) ------------------------------------------------------------

def moto(k):
	M, g, r = k.M, k.g, k.r
	axle, fz, rz = k.axle, k.fz, k.rz
	seat = g + MOTO_SEAT
	# Moteur : carter arrondi, cylindre incliné à ailettes, culasse, carburateur.
	k.box((0.28, 0.26, 0.4), (0, g + 0.4, -0.02), M["alu"])
	k.cyl_x(0.13, 0.13, 0.3, (0, g + 0.36, 0.08), M["alu"], seg=10)
	k.cyl_x(0.08, 0.08, 0.32, (0, g + 0.4, -0.16), M["trim"], seg=8)
	for i in range(4):
		k.box((0.3, 0.022, 0.2), (0, g + 0.56 + i * 0.05, -0.12 - i * 0.012), M["dark"], rx=-0.2)
	k.box((0.22, 0.06, 0.18), (0, g + 0.77, -0.17), M["alu"], rx=-0.2)
	k.cyl_x(0.045, 0.045, 0.1, (-0.1, g + 0.6, 0.05), M["alu"], seg=8)
	k.blob((0.06, 0.05, 0.07), (-0.2, g + 0.6, 0.1), M["chrome"], seg=8, rings=4)
	# Cadre double berceau.
	head = (0, seat + 0.14, fz + 0.2)
	for side in (-1, 1):
		x = side * 0.07
		k.tube((x, seat - 0.05, rz - 0.55), (x * 0.3, head[1] - 0.02, head[2] + 0.04), 0.045, M["dark"])
		k.tube((x, g + 0.24, 0.22), (x, g + 0.24, -0.26), 0.04, M["dark"])
		k.tube((x, g + 0.24, -0.26), (x * 0.3, head[1] - 0.1, head[2] + 0.04), 0.04, M["dark"])
		k.tube((x, g + 0.24, 0.22), (x, seat - 0.08, 0.36), 0.04, M["dark"])
	k.tube((0, seat - 0.08, 0.36), (0, seat - 0.06, rz - 0.1), 0.04, M["dark"])
	k.cyl_z(0.04, 0.04, 0.2, (head[0], head[1] - 0.12, head[2] + 0.12), M["dark"], seg=8, tilt=-0.5)
	# Réservoir en goutte, genouillères, bouchon, filet et logo.
	k.blob((0.16, 0.11, 0.28), (0, seat + 0.05, -0.16), M["paint"], seg=12, rings=7)
	k.cyl_y(0.035, 0.035, 0.03, (0, seat + 0.15, -0.2), M["chrome"], seg=8)
	for side in (-1, 1):
		k.box((0.012, 0.05, 0.36), (side * 0.155, seat + 0.05, -0.16), M["cream"])
		k.box((0.02, 0.08, 0.1), (side * 0.14, seat - 0.01, -0.02), M["rubber"])
		k.box((0.012, 0.04, 0.06), (side * 0.163, seat + 0.05, -0.22), M["chrome"])
	# Selle à plis, sangle chromée, cache latéral, coque arrière et feu.
	k.box((0.27, 0.07, 0.62), (0, seat - 0.03, 0.36), M["seat"])
	k.box((0.25, 0.04, 0.58), (0, seat + 0.02, 0.36), M["seat"])
	for i in range(5):
		k.box((0.262, 0.008, 0.012), (0, seat + 0.042, 0.14 + i * 0.1), M["dark"])
	k.box((0.276, 0.012, 0.03), (0, seat - 0.02, 0.4), M["chrome"])
	for side in (-1, 1):
		k.box((0.03, 0.2, 0.3), (side * 0.13, seat - 0.16, 0.3), M["paint"])
		k.box((0.008, 0.04, 0.16), (side * 0.146, seat - 0.14, 0.3), M["cream"])
	k.box((0.2, 0.08, 0.3), (0, seat - 0.03, 0.78), M["paint"], rx=0.1)
	k.box((0.14, 0.05, 0.03), (0, seat - 0.03, 0.94), M["tail"], b=k.lb)
	k.box((0.17, 0.12, 0.012), (0, seat - 0.17, 0.95), M["plate"], rx=-0.2)
	for side in (-1, 1):
		k.tube((side * 0.08, seat - 0.08, 0.9), (side * 0.15, seat - 0.08, 0.9), 0.012, M["dark"])
		k.box((0.04, 0.03, 0.04), (side * 0.17, seat - 0.08, 0.9), M["amber"], b=k.lb)
	# Garde-boue arrondis (arc de lamelles).
	for z0, r0, a0, a1, w in ((rz, r + 0.06, -0.15, 1.6, 0.15), (fz, r + 0.05, 1.7, 2.9, 0.13)):
		n = 6
		for i in range(n):
			ta = a0 + (a1 - a0) * i / n
			tb = a0 + (a1 - a0) * (i + 1) / n
			pa = (0, axle + math.sin(ta) * r0, z0 + math.cos(ta) * r0)
			pb = (0, axle + math.sin(tb) * r0, z0 + math.cos(tb) * r0)
			k.b.bar(G(*pa), G(*pb), w, 0.025, M["chrome"] if z0 == fz else M["paint"])
	# Bras oscillant, amortisseurs à ressort, chaîne et pignon.
	for side in (-1, 1):
		k.tube((side * 0.1, g + 0.36, 0.18), (side * 0.1, axle, rz), 0.045, M["dark"])
		k.tube((side * 0.11, axle + 0.04, rz - 0.06), (side * 0.11, seat - 0.08, 0.42), 0.032, M["chrome"])
		k.tube((side * 0.11, axle + 0.1, rz - 0.09), (side * 0.11, seat - 0.16, 0.38), 0.055, M["spring"], seg=6)
	k.tube((0.13, g + 0.32, 0.06), (0.13, axle + 0.04, rz), 0.03, M["trim"], seg=4)
	k.tube((0.13, g + 0.26, 0.06), (0.13, axle - 0.06, rz), 0.03, M["trim"], seg=4)
	k.cyl_x(0.12, 0.12, 0.012, (0.135, axle, rz), M["alu"], seg=12)
	# Échappement : coude, tube et silencieux conique.
	k.tube((0.12, g + 0.5, -0.24), (0.17, g + 0.24, 0.05), 0.055, M["chrome"])
	k.tube((0.17, g + 0.24, 0.05), (0.17, g + 0.33, 0.45), 0.055, M["chrome"])
	k.cyl_z(0.06, 0.045, 0.44, (0.17, g + 0.4, 0.88), M["chrome"], seg=10, tilt=-0.16)
	k.cyl_y(0.035, 0.035, 0.02, (0.17, g + 0.41, 0.885), M["dark"], seg=8)
	# Fourche avec soufflets, té, guidon, compteurs, rétroviseurs, phare, clignotants.
	crown = (head[0], head[1] + 0.06, head[2] - 0.04)
	for side in (-1, 1):
		k.tube((side * 0.085, axle, fz), (side * 0.085, crown[1], crown[2]), 0.038, M["chrome"])
		mid = (side * 0.085, axle + (crown[1] - axle) * 0.35, fz + (crown[2] - fz) * 0.35)
		k.tube((side * 0.085, axle + 0.02, fz + 0.01), mid, 0.055, M["alu"])
	k.box((0.24, 0.05, 0.08), (0, crown[1], crown[2]), M["alu"])
	bar_y = crown[1] + 0.14
	k.tube(crown, (0, bar_y, crown[2] + 0.08), 0.04, M["dark"])
	k.grips(bar_y, crown[2] + 0.08, 0.66)
	for side in (-1, 1):
		k.mirror((side * 0.24, bar_y, crown[2] + 0.08), side)
		k.box((0.05, 0.04, 0.06), (side * 0.18, crown[1] - 0.05, crown[2] - 0.12), M["amber"], b=k.lb)
	for side in (-1, 1):
		k.cyl_y(0.045, 0.045, 0.05, (side * 0.06, bar_y + 0.02, crown[2] + 0.02), M["dark"], seg=8)
		k.cyl_y(0.038, 0.038, 0.006, (side * 0.06, bar_y + 0.07, crown[2] + 0.02), M["glass"], seg=8, b=k.gb)
	k.lamp(0.1, (0, crown[1] - 0.04, crown[2] - 0.18), depth=0.13)
	# Repose-pieds, sélecteur, béquille.
	for side in (-1, 1):
		k.tube((side * 0.1, g + 0.3, 0.22), (side * 0.25, g + 0.3, 0.22), 0.03, M["dark"])
		k.cyl_x(0.02, 0.02, 0.08, (side * 0.23, g + 0.3, 0.22), M["rubber"], seg=6)
	k.tube((-0.12, g + 0.2, 0.08), (-0.2, g + 0.02, 0.2), 0.025, M["dark"], seg=4)


# --- Moto-cross (Cabra 125) -------------------------------------------------------

def cross(k):
	M, g, r = k.M, k.g, k.r
	axle, fz, rz = k.axle, k.fz, k.rz
	seat = g + CROSS_SEAT
	# Moteur à ailettes et carter.
	k.box((0.24, 0.28, 0.36), (0, g + 0.48, -0.04), M["alu"])
	k.cyl_x(0.12, 0.12, 0.27, (0, g + 0.44, 0.06), M["alu"], seg=10)
	for i in range(4):
		k.box((0.28, 0.02, 0.2), (0, g + 0.64 + i * 0.04, -0.14), M["dark"])
	k.cyl_x(0.04, 0.04, 0.1, (-0.1, g + 0.62, 0.04), M["alu"], seg=8)
	# Cadre fin.
	head = (0, seat + 0.1, fz + 0.36)
	for side in (-1, 1):
		x = side * 0.06
		k.tube((x, seat - 0.1, 0.12), (x * 0.3, head[1], head[2] + 0.04), 0.04, M["dark"])
		k.tube((x, g + 0.32, 0.12), (x, g + 0.34, -0.26), 0.035, M["dark"])
		k.tube((x, g + 0.34, -0.26), (x * 0.3, head[1] - 0.1, head[2] + 0.04), 0.035, M["dark"])
		k.tube((x, seat - 0.1, 0.12), (x, seat - 0.08, 0.8), 0.03, M["dark"])
	# Réservoir étroit et ouïes de radiateur avec numéro.
	k.blob((0.12, 0.09, 0.2), (0, seat + 0.02, -0.22), M["paint"], seg=10, rings=6)
	k.cyl_y(0.03, 0.03, 0.03, (0, seat + 0.1, -0.26), M["dark"], seg=8)
	for side in (-1, 1):
		k.box((0.04, 0.26, 0.32), (side * 0.15, seat - 0.1, -0.28), M["paint"], ry=side * 0.2)
		k.box((0.008, 0.1, 0.18), (side * 0.175, seat - 0.07, -0.29), M["plate"], ry=side * 0.2)
		k.box((0.01, 0.07, 0.02), (side * 0.18, seat - 0.07, -0.31), M["dark"], ry=side * 0.2)
		k.box((0.01, 0.07, 0.02), (side * 0.18, seat - 0.07, -0.26), M["dark"], ry=side * 0.2)
		k.box((0.02, 0.2, 0.06), (side * 0.12, seat - 0.12, -0.38), M["dark"])
	# Selle longue et plate, plaques latérales à numéro.
	k.box((0.22, 0.07, 0.8), (0, seat - 0.03, 0.24), M["seat"])
	k.box((0.18, 0.03, 0.76), (0, seat + 0.015, 0.22), M["seat"])
	for side in (-1, 1):
		k.box((0.02, 0.2, 0.32), (side * 0.12, seat - 0.16, 0.46), M["plate"])
		k.box((0.022, 0.11, 0.03), (side * 0.13, seat - 0.16, 0.42), M["dark"])
		k.box((0.022, 0.11, 0.03), (side * 0.13, seat - 0.16, 0.5), M["dark"])
	# Garde-boue arrière relevé, avant en bec.
	k.box((0.17, 0.025, 0.58), (0, seat - 0.02, 0.82), M["paint"], rx=0.18)
	k.box((0.12, 0.05, 0.25), (0, seat - 0.06, 0.95), M["paint"], rx=0.18)
	k.box((0.08, 0.04, 0.02), (0, seat + 0.03, 1.08), M["tail"], b=k.lb)
	crown = (head[0], head[1] + 0.08, head[2] - 0.04)
	k.box((0.16, 0.025, 0.6), (0, crown[1] - 0.12, crown[2] - 0.2), M["paint"], rx=-0.12)
	k.box((0.1, 0.02, 0.2), (0, crown[1] - 0.1, crown[2] - 0.45), M["paint"], rx=-0.35)
	# Bras oscillant, amortisseur central à ressort.
	for side in (-1, 1):
		k.tube((side * 0.09, g + 0.4, 0.12), (side * 0.09, axle, rz), 0.045, M["alu"])
	k.tube((0, axle + 0.16, rz - 0.4), (0, seat - 0.12, 0.2), 0.035, M["chrome"])
	k.tube((0, axle + 0.2, rz - 0.38), (0, seat - 0.18, 0.22), 0.07, M["spring"], seg=6)
	k.tube((0.12, g + 0.42, 0.02), (0.12, axle, rz), 0.025, M["trim"], seg=4)
	# Échappement relevé : coude sous le moteur, pot le long de la selle.
	k.tube((0.1, g + 0.6, -0.22), (0.14, g + 0.36, 0.0), 0.05, M["chrome"])
	k.tube((0.14, g + 0.36, 0.0), (0.15, seat - 0.16, 0.45), 0.05, M["chrome"])
	k.cyl_z(0.05, 0.05, 0.42, (0.15, seat - 0.06, 0.86), M["alu"], seg=10, tilt=-0.24)
	# Longue fourche dorée à fourreaux, té, guidon large et sa mousse.
	for side in (-1, 1):
		k.tube((side * 0.08, axle, fz), (side * 0.08, crown[1], crown[2]), 0.04, M["gold"])
		mid = (side * 0.08, axle + (crown[1] - axle) * 0.45, fz + (crown[2] - fz) * 0.45)
		k.tube((side * 0.08, axle - 0.02, fz), mid, 0.055, M["dark"])
	k.box((0.22, 0.05, 0.08), (0, crown[1], crown[2]), M["alu"])
	bar_y = crown[1] + 0.12
	k.grips(bar_y, crown[2] + 0.06, 0.78, M["alu"])
	k.box((0.22, 0.06, 0.06), (0, bar_y + 0.03, crown[2] + 0.06), M["paint"])
	# Plaque à numéro devant le guidon, petit phare.
	k.box((0.26, 0.24, 0.02), (0, crown[1] - 0.02, crown[2] - 0.1), M["plate"], rx=-0.25)
	k.box((0.05, 0.13, 0.02), (-0.045, crown[1], crown[2] - 0.12), M["dark"], rx=-0.25)
	k.box((0.05, 0.13, 0.02), (0.045, crown[1], crown[2] - 0.12), M["dark"], rx=-0.25)
	k.box((0.1, 0.05, 0.02), (0, crown[1] - 0.11, crown[2] - 0.13), M["head"], b=k.lb)
	# Repose-pieds crantés.
	for side in (-1, 1):
		k.box((0.12, 0.03, 0.06), (side * 0.17, g + 0.4, 0.12), M["alu"])


# --- Scooter (Mosquito 50) --------------------------------------------------------

def scooter(k):
	M, g, r = k.M, k.g, k.r
	axle, fz, rz = k.axle, k.fz, k.rz
	seat = g + SCOOTER_SEAT
	# Plancher et tapis strié.
	k.box((0.36, 0.08, 0.62), (0, g + 0.29, -0.02), M["paint"])
	for i in range(6):
		k.box((0.3, 0.012, 0.03), (0, g + 0.336, -0.26 + i * 0.09), M["rubber"])
	# Tablier galbé (plus étroit en haut), boîte à gants derrière.
	rows = []
	for i, (y, w, z) in enumerate(((0.28, 0.4, fz + 0.4), (0.5, 0.46, fz + 0.36), (0.75, 0.42, fz + 0.33), (0.98, 0.3, fz + 0.3))):
		rows.append((y, w, z))
	for i in range(len(rows) - 1):
		y0, w0, z0 = rows[i]
		y1, w1, z1 = rows[i + 1]
		for side in (-1, 1):
			k.b.quad(G(side * w0 * 0.5, g + y0, z0), G(side * w1 * 0.5, g + y1, z1),
					G(side * w1 * 0.5, g + y1, z1 + 0.06), G(side * w0 * 0.5, g + y0, z0 + 0.06), M["paint"])
		k.b.quad(G(-w0 * 0.5, g + y0, z0), G(w0 * 0.5, g + y0, z0), G(w1 * 0.5, g + y1, z1), G(-w1 * 0.5, g + y1, z1), M["paint"])
		k.b.quad(G(-w0 * 0.5, g + y0, z0 + 0.06), G(-w1 * 0.5, g + y1, z1 + 0.06), G(w1 * 0.5, g + y1, z1 + 0.06), G(w0 * 0.5, g + y0, z0 + 0.06), M["cream"])
	k.box((0.2, 0.14, 0.08), (0, g + 0.7, fz + 0.42), M["cream"])
	k.box((0.05, 0.02, 0.01), (0, g + 0.74, fz + 0.465), M["chrome"])
	k.box((0.12, 0.3, 0.1), (0, g + 0.5, fz + 0.31), M["paint"])
	# Logo et klaxon chromé sur le tablier.
	k.box((0.1, 0.04, 0.012), (0, g + 0.62, fz + 0.32), M["chrome"])
	k.cyl_z(0.04, 0.04, 0.012, (0, g + 0.44, fz + 0.322), M["chrome"], seg=8)
	# Garde-boue avant englobant, fourche courte.
	k.blob((0.09, 0.06, 0.2), (0, axle + r + 0.05, fz), M["paint"], seg=10, rings=5)
	k.tube((0, axle, fz + 0.04), (0, g + 1.0, fz + 0.28), 0.055, M["dark"])
	k.tube((0.06, axle, fz), (0.04, axle + 0.18, fz + 0.06), 0.03, M["dark"])
	# Carénage arrière en coque (bombé), bande crème, aération.
	k.blob((0.22, 0.17, 0.42), (0, g + 0.5, rz - 0.22), M["paint"], seg=12, rings=7)
	k.box((0.4, 0.08, 0.62), (0, g + 0.62, rz - 0.22), M["paint"])
	for side in (-1, 1):
		k.box((0.012, 0.03, 0.46), (side * 0.205, g + 0.48, rz - 0.22), M["cream"])
		for i in range(4):
			k.box((0.012, 0.014, 0.1), (side * 0.215, g + 0.4 + i * 0.03, rz - 0.42), M["dark"])
	# Moteur visible sous la coque, pot.
	k.box((0.14, 0.12, 0.4), (-0.05, axle + 0.04, rz - 0.18), M["alu"])
	k.tube((0.1, g + 0.2, rz - 0.3), (0.12, axle + 0.04, rz + 0.1), 0.06, M["chrome"])
	k.cyl_z(0.05, 0.04, 0.24, (0.13, axle + 0.07, rz + 0.22), M["chrome"], seg=8, tilt=-0.2)
	# Selle biplace, poignée chromée, porte-bagages, top-case.
	k.box((0.3, 0.08, 0.66), (0, seat - 0.06, 0.3), M["seat"])
	k.box((0.26, 0.05, 0.3), (0, seat - 0.005, 0.2), M["seat"])
	k.box((0.26, 0.04, 0.3), (0, seat - 0.01, 0.46), M["seat"])
	k.box((0.31, 0.012, 0.66), (0, seat - 0.09, 0.3), M["cream"])
	for side in (-1, 1):
		k.tube((side * 0.15, seat - 0.05, 0.6), (side * 0.15, seat - 0.02, rz + 0.18), 0.022, M["chrome"])
	k.box((0.3, 0.02, 0.26), (0, seat - 0.02, rz + 0.08), M["chrome"])
	k.box((0.34, 0.24, 0.3), (0, seat + 0.12, rz + 0.08), M["cream"])
	k.box((0.32, 0.03, 0.28), (0, seat + 0.25, rz + 0.08), M["cream"])
	k.box((0.08, 0.03, 0.01), (0, seat + 0.16, rz + 0.235), M["chrome"])
	k.box((0.18, 0.05, 0.02), (0, g + 0.6, rz + 0.17), M["tail"], b=k.lb)
	k.box((0.14, 0.09, 0.01), (0, g + 0.46, rz + 0.18), M["plate"])
	for side in (-1, 1):
		k.box((0.04, 0.03, 0.03), (side * 0.17, g + 0.62, rz + 0.15), M["amber"], b=k.lb)
	# Guidon carené : phare rond, compteur, rétroviseurs ronds, petit pare-brise.
	head = (0, g + 1.02, fz + 0.3)
	k.blob((0.15, 0.065, 0.1), head, M["paint"], seg=10, rings=5)
	k.grips(head[1] + 0.03, head[2] + 0.06, 0.62)
	for side in (-1, 1):
		k.mirror((side * 0.22, head[1] + 0.04, head[2] + 0.06), side, 0.24, 0.05)
		k.box((0.05, 0.035, 0.03), (side * 0.13, head[1] - 0.02, head[2] - 0.09), M["amber"], b=k.lb)
	k.lamp(0.075, (0, head[1] + 0.01, head[2] - 0.11), depth=0.06)
	k.cyl_y(0.05, 0.05, 0.03, (0, head[1] + 0.06, head[2] + 0.04), M["dark"], seg=8)
	k.cyl_y(0.042, 0.042, 0.005, (0, head[1] + 0.09, head[2] + 0.04), M["glass"], seg=8, b=k.gb)
	k.box((0.26, 0.18, 0.012), (0, head[1] + 0.16, head[2] - 0.02), M["glass"], rx=-0.35, b=k.gb)
	# Béquille centrale.
	k.box((0.24, 0.03, 0.04), (0, g + 0.06, 0.25), M["dark"])


# --- Quad (Toro 350, Toro Policía) -------------------------------------------------

def quad(k, police=False):
	M, g, r = k.M, k.g, k.r
	axle, fz, rz, half, ww = k.axle, k.fz, k.rz, k.half, k.ww
	seat = g + QUAD_SEAT
	body = M["white"] if police else M["paint"]
	# Châssis tubulaire et moteur.
	for side in (-1, 1):
		k.tube((side * 0.16, g + 0.3, fz - 0.2), (side * 0.16, g + 0.3, rz + 0.1), 0.045, M["dark"])
		k.tube((side * 0.16, g + 0.3, fz - 0.2), (side * 0.18, g + 0.62, fz + 0.1), 0.04, M["dark"])
	k.box((0.34, 0.3, 0.6), (0, g + 0.48, 0.0), M["alu"])
	k.cyl_x(0.13, 0.13, 0.36, (0, g + 0.44, 0.12), M["alu"], seg=10)
	for i in range(4):
		k.box((0.4, 0.022, 0.22), (0, g + 0.5 + i * 0.05, -0.08), M["dark"])
	# Triangles de suspension vers les roues.
	for z in (fz, rz):
		for side in (-1, 1):
			k.tube((side * 0.15, g + 0.32, z - 0.08), (side * (half - ww * 0.5 - 0.02), axle, z), 0.035, M["dark"])
			k.tube((side * 0.15, g + 0.42, z + 0.08), (side * (half - ww * 0.5 - 0.02), axle + 0.06, z), 0.035, M["dark"])
			k.tube((side * 0.2, g + 0.62, z), (side * (half - ww * 0.5 - 0.05), axle + 0.02, z), 0.05, M["spring"], seg=6)
	# Ailes bombées au-dessus des roues (en arc), reliées par les carénages.
	for z in (fz, rz):
		for side in (-1, 1):
			cx = side * half
			n = 6
			r0 = r + 0.08
			for i in range(n):
				ta = 0.15 + (math.pi - 0.3) * i / n
				tb = 0.15 + (math.pi - 0.3) * (i + 1) / n
				pa = (cx, axle + math.sin(ta) * r0, z + math.cos(ta) * r0)
				pb = (cx, axle + math.sin(tb) * r0, z + math.cos(tb) * r0)
				k.b.bar(G(*pa), G(*pb), ww + 0.12, 0.04, body)
			k.box((0.05, 0.16, r * 2.0 + 0.1), (side * (half - ww * 0.5 - 0.08), axle + r - 0.02, z), body)
			if police:
				k.box((ww + 0.13, 0.02, 0.12), (cx, axle + r + 0.1, z), M["blue"])
	inner = half * 2.0 - ww - 0.1
	k.blob((inner * 0.5, 0.12, 0.3), (0, g + 0.66, fz + 0.02), body, seg=10, rings=5)
	k.box((inner, 0.12, 0.5), (0, g + 0.62, fz + 0.02), body)
	k.box((inner, 0.16, 0.5), (0, g + 0.7, rz - 0.04), body)
	k.box((inner - 0.04, 0.04, 0.46), (0, g + 0.79, rz - 0.04), body)
	# Porte-bagages tubulaires devant et derrière.
	for z in (fz - 0.02, rz + 0.02):
		for i in range(3):
			k.tube((-0.31, g + 0.83, z + (i - 1) * 0.16), (0.31, g + 0.83, z + (i - 1) * 0.16), 0.025, M["dark"], seg=4)
		for side in (-1, 1):
			k.tube((side * 0.31, g + 0.83, z - 0.18), (side * 0.31, g + 0.83, z + 0.18), 0.025, M["dark"], seg=4)
			k.tube((side * 0.31, g + 0.83, z), (side * 0.26, g + 0.72, z), 0.025, M["dark"], seg=4)
	# Pare-buffle.
	k.tube((-0.3, g + 0.52, fz - 0.34), (0.3, g + 0.52, fz - 0.34), 0.045, M["dark"])
	k.tube((-0.22, g + 0.4, fz - 0.32), (0.22, g + 0.4, fz - 0.32), 0.04, M["dark"])
	for side in (-1, 1):
		k.tube((side * 0.28, g + 0.52, fz - 0.34), (side * 0.22, g + 0.7, fz - 0.2), 0.04, M["dark"])
	# Réservoir, selle, repose-pieds crantés.
	k.blob((0.16, 0.09, 0.18), (0, seat - 0.04, -0.18), body, seg=10, rings=5)
	k.cyl_y(0.03, 0.03, 0.03, (0, seat + 0.04, -0.2), M["chrome"], seg=8)
	k.box((0.3, 0.08, 0.62), (0, seat - 0.05, 0.22), M["seat"])
	k.box((0.26, 0.04, 0.58), (0, seat - 0.0, 0.22), M["seat"])
	for side in (-1, 1):
		k.box((0.2, 0.025, 0.42), (side * 0.3, g + 0.36, 0.04), M["alu"])
		for i in range(4):
			k.box((0.2, 0.012, 0.02), (side * 0.3, g + 0.378, -0.12 + i * 0.1), M["dark"])
	# Guidon et phares.
	col = (0, g + 1.02, -0.4)
	k.tube((0, g + 0.72, -0.32), col, 0.045, M["dark"])
	k.box((0.18, 0.06, 0.1), (0, col[1] - 0.02, col[2] - 0.04), body)
	k.grips(col[1], col[2], 0.72, M["dark"])
	k.cyl_y(0.04, 0.04, 0.02, (0, col[1] + 0.02, col[2] - 0.04), M["glass"], seg=8, b=k.gb)
	for side in (-1, 1):
		k.box((0.16, 0.09, 0.05), (side * 0.14, g + 0.7, fz - 0.22), M["dark"])
		k.box((0.14, 0.07, 0.02), (side * 0.14, g + 0.7, fz - 0.25), M["head"], b=k.lb)
		k.box((0.1, 0.05, 0.02), (side * 0.2, g + 0.72, rz + 0.22), M["tail"], b=k.lb)
	# Échappement à droite, vers l'arrière, pot conique.
	k.tube((0.18, g + 0.5, 0.1), (0.24, g + 0.6, rz - 0.1), 0.06, M["chrome"])
	k.cyl_z(0.065, 0.05, 0.3, (0.24, g + 0.62, rz + 0.18), M["chrome"], seg=10, tilt=-0.1)
	if police:
		# Mât du gyrophare sur le porte-bagages, coffre noir marqué, antenne.
		k.box((0.05, QUAD_MAST - 0.84, 0.05), (0, g + (QUAD_MAST + 0.84) * 0.5, rz + 0.05), M["dark"])
		k.box((0.5, 0.24, 0.32), (0, g + 0.96, rz + 0.08), M["dark"])
		k.box((0.52, 0.04, 0.34), (0, g + 1.09, rz + 0.08), M["dark"])
		for side in (-1, 1):
			k.box((0.01, 0.06, 0.2), (side * 0.255, g + 0.97, rz + 0.08), M["blue"])
		k.tube((-0.2, g + 1.0, rz + 0.2), (-0.22, g + 1.7, rz + 0.24), 0.008, M["dark"], seg=4)


# --- Buggy (Pulga Playera) -------------------------------------------------------

def buggy(k):
	M, g, r, d = k.M, k.g, k.r, k.d
	axle, fz, rz, half, ww = k.axle, k.fz, k.rz, k.half, k.ww
	bottom = d["ground_clearance"]
	sz = d["body_size"][2]
	seat = (-0.3, g + BUGGY_SEAT, 0.25)
	tub_w = half * 2.0 - ww - 0.14
	top = bottom + 0.42
	# Coque en fibre : baignoire aux flancs arrondis (couples lissés), nez en pointe.
	stations = [(fz - 0.85, 0.55, 0.16, 0.26), (fz - 0.6, 0.8, 0.05, 0.36), (fz - 0.2, 1.0, 0.0, 0.4),
			(fz + 0.4, 1.0, 0.0, 0.42), (rz - 0.4, 1.0, 0.0, 0.42), (rz, 0.95, 0.04, 0.38), (rz + 0.5, 0.82, 0.08, 0.36)]
	rings = []
	for z, wk, lo, hi in stations:
		w = tub_w * 0.5 * wk
		y0 = bottom + lo
		y1 = bottom + hi
		ring = [G(-w * 0.85, y0, z), G(w * 0.85, y0, z), G(w, y0 + (y1 - y0) * 0.4, z), G(w * 0.96, y1, z), G(-w * 0.96, y1, z), G(-w, y0 + (y1 - y0) * 0.4, z)]
		rings.append(ring)
	k.b.loft(rings, lambda ri, pi, c: M["paint"], close=True)
	k.b.face(list(reversed(rings[0])), M["paint"])
	k.b.face(rings[-1], M["paint"])
	# Capot avant incliné (on l'ouvre pour le coffre) et ses charnières.
	k.box((tub_w * 0.8, 0.05, 0.7), (0, bottom + 0.44, fz - 0.3), M["paint"], rx=0.18)
	k.box((tub_w * 0.6, 0.01, 0.05), (0, bottom + 0.42, fz + 0.04), M["dark"])
	# Ailes évasées (arcs) sur les gros pneus.
	for z in (fz, rz):
		for side in (-1, 1):
			cx = side * half
			r0 = r + 0.09
			n = 6
			for i in range(n):
				ta = 0.1 + (math.pi - 0.2) * i / n
				tb = 0.1 + (math.pi - 0.2) * (i + 1) / n
				pa = (cx, axle + math.sin(ta) * r0, z + math.cos(ta) * r0)
				pb = (cx, axle + math.sin(tb) * r0, z + math.cos(tb) * r0)
				k.b.bar(G(*pa), G(*pb), ww + 0.16, 0.05, M["paint"])
			k.box((half - tub_w * 0.5 - ww * 0.5 + 0.06, 0.05, r * 2.0), (side * (tub_w * 0.5 + (half - tub_w * 0.5 - ww * 0.5) * 0.5), axle + r - 0.04, z), M["paint"])
	# Bras de suspension visibles et amortisseurs.
	for z in (fz, rz):
		for side in (-1, 1):
			k.tube((side * tub_w * 0.45, bottom + 0.1, z), (side * (half - ww * 0.5), axle, z), 0.04, M["dark"])
			k.tube((side * tub_w * 0.45, top, z + 0.1), (side * (half - ww * 0.5 - 0.04), axle + 0.06, z), 0.06, M["spring"], seg=6)
	# Intérieur : plancher, deux baquets à coutures, volant à trois branches, levier.
	k.box((tub_w - 0.1, 0.03, 1.4), (0, top - 0.02, 0.1), M["dark"])
	for side in (-1, 1):
		x = side * abs(seat[0])
		k.box((0.42, 0.1, 0.45), (x, seat[1] - 0.05, seat[2]), M["seat_red"])
		k.box((0.42, 0.55, 0.1), (x, seat[1] + 0.24, seat[2] + 0.27), M["seat_red"], rx=0.2)
		for sx in (-1, 1):
			k.box((0.06, 0.12, 0.5), (x + sx * 0.2, seat[1] + 0.02, seat[2] + 0.05), M["seat_red"])
		k.box((0.3, 0.012, 0.012), (x, seat[1] + 0.005, seat[2] + 0.05), M["dark"])
		k.box((0.012, 0.4, 0.012), (x, seat[1] + 0.25, seat[2] + 0.22), M["dark"], rx=0.2)
	wheel_at = (seat[0], seat[1] + 0.36, seat[2] - 0.5)
	k.tube((wheel_at[0], wheel_at[1] - 0.3, wheel_at[2] - 0.25), wheel_at, 0.04, M["dark"])
	k.b.cyl(0.17, 0.17, 0.03, G(*wheel_at), M["dark"], seg=14, axis="Z", rot=Matrix.Rotation(math.pi * 0.5 - 0.5, 4, "X"))
	k.tube((0.0, top, 0.0), (0.02, top + 0.25, -0.05), 0.025, M["chrome"], seg=4)
	k.blob((0.03, 0.03, 0.03), (0.02, top + 0.27, -0.05), M["dark"], seg=6, rings=4)
	# Tableau de bord : deux cadrans.
	k.box((tub_w - 0.2, 0.1, 0.12), (0, top + 0.06, fz + 0.52), M["dark"])
	for x in (-0.38, -0.22):
		k.cyl_z(0.04, 0.04, 0.01, (x, top + 0.07, fz + 0.455), M["glass"], seg=8, b=k.gb)
	# Arceau derrière les sièges, cadre de pare-brise (sans vitre).
	bar_z = seat[2] + 0.42
	bar_top = g + 1.62
	for side in (-1, 1):
		k.tube((side * (tub_w * 0.5 - 0.06), top, bar_z), (side * 0.48, bar_top, bar_z + 0.05), 0.06, M["chrome"])
		k.tube((side * 0.46, bar_top - 0.02, bar_z + 0.05), (side * 0.4, top, bar_z + 0.75), 0.05, M["chrome"])
		k.tube((side * (tub_w * 0.5 - 0.05), top + 0.05, fz + 0.45), (side * (tub_w * 0.5 - 0.08), top + 0.42, fz + 0.52), 0.035, M["chrome"])
	k.tube((-0.5, bar_top, bar_z + 0.05), (0.5, bar_top, bar_z + 0.05), 0.06, M["chrome"])
	k.tube((-(tub_w * 0.5 - 0.08), top + 0.42, fz + 0.52), (tub_w * 0.5 - 0.08, top + 0.42, fz + 0.52), 0.035, M["chrome"])
	# Projecteurs sur l'arceau.
	for x in (-0.3, -0.1, 0.1, 0.3):
		k.cyl_z(0.05, 0.06, 0.07, (x, bar_top + 0.07, bar_z), M["dark"], seg=8)
		k.cyl_z(0.05, 0.05, 0.01, (x, bar_top + 0.07, bar_z - 0.072), M["head"], seg=8, b=k.lb)
	# Moteur à plat à l'arrière : carter, cylindres à ailettes, filtre, pots.
	k.box((0.62, 0.26, 0.42), (0, bottom + 0.38, rz + 0.25), M["alu"])
	for side in (-1, 1):
		k.cyl_x(0.1, 0.1, 0.14, (side * 0.38, bottom + 0.34, rz + 0.25), M["trim"], seg=8)
		for i in range(4):
			k.cyl_x(0.12, 0.12, 0.012, (side * (0.33 + i * 0.03), bottom + 0.34, rz + 0.25), M["dark"], seg=8)
	k.cyl_y(0.1, 0.1, 0.1, (0.12, bottom + 0.51, rz + 0.2), M["chrome"], seg=10)
	k.cyl_y(0.12, 0.12, 0.08, (-0.14, bottom + 0.51, rz + 0.25), M["dark"], seg=10)
	for side in (-1, 1):
		k.cyl_z(0.05, 0.05, 0.42, (side * 0.2, bottom + 0.22, rz + 0.58), M["chrome"], seg=8)
	# Roue de secours couchée sur le capot (pneu et jante).
	spare_at = (0, bottom + 0.6, fz - 0.15)
	k.b.cyl(r * 0.8, r * 0.8, ww * 0.8, G(*spare_at), M["rubber"], seg=12, axis="Z", rot=Matrix.Rotation(math.pi * 0.5 - 0.45, 4, "X"))
	k.b.cyl(r * 0.5, r * 0.5, ww * 0.8 + 0.01, G(*spare_at), M["alu"], seg=10, axis="Z", rot=Matrix.Rotation(math.pi * 0.5 - 0.45, 4, "X"))
	# Phares ronds, feux arrière, pare-chocs tubulaires.
	for side in (-1, 1):
		k.lamp(0.09, (side * 0.34, bottom + 0.6, fz - 0.55), depth=0.1)
		k.box((0.14, 0.08, 0.03), (side * (tub_w * 0.5 - 0.12), bottom + 0.32, sz * 0.5 - 0.42), M["tail"], b=k.lb)
	k.tube((-0.4, bottom + 0.16, fz - 0.9), (0.4, bottom + 0.16, fz - 0.9), 0.05, M["chrome"])
	k.tube((-0.45, bottom + 0.16, rz + 0.6), (0.45, bottom + 0.16, rz + 0.6), 0.05, M["chrome"])
	for side in (-1, 1):
		k.tube((side * 0.3, bottom + 0.16, rz + 0.6), (side * 0.3, bottom + 0.2, rz + 0.4), 0.035, M["dark"])
		k.tube((side * 0.3, bottom + 0.16, fz - 0.9), (side * 0.3, bottom + 0.2, fz - 0.7), 0.035, M["dark"])


# --- Voiturette de golf (Birdie Royal) ------------------------------------------

def cart(k):
	M, g, r, d = k.M, k.g, k.r, k.d
	fz, rz, half, ww = k.fz, k.rz, k.half, k.ww
	bottom = d["ground_clearance"]
	sx, sy, sz = d["body_size"]
	top = bottom + sy
	seat = (-0.25, g + CART_SEAT, 0.3)
	arch = r + 0.07
	# Caisse à passages de roue arrondis (profil extrudé sur la largeur).
	prof = [(-sz * 0.5, bottom), (fz - arch, bottom)]
	for z0 in (fz, rz):
		for i in range(7):
			a = math.pi - math.pi * i / 6
			prof.append((z0 + math.cos(a) * arch, max(bottom, g + r + math.sin(a) * arch)))
		if z0 == fz:
			prof.append((rz - arch, bottom))
	prof += [(sz * 0.5, bottom), (sz * 0.5, top), (-sz * 0.5, top)]
	w = sx * 0.5
	for side in (-1, 1):
		k.b.face([G(side * w, y, z) for z, y in prof], M["paint"], flip=side < 0)
	for i in range(len(prof)):
		z0, y0 = prof[i]
		z1, y1 = prof[(i + 1) % len(prof)]
		k.b.quad(G(-w, y0, z0), G(w, y0, z0), G(w, y1, z1), G(-w, y1, z1), M["paint"])
	# Intérieur des passages de roue, noir.
	for z0 in (fz, rz):
		for side in (-1, 1):
			k.box((0.02, r + 0.05, arch * 2.0), (side * (half - ww * 0.5 - 0.03), g + r + 0.02, z0), M["dark"])
	# Capot avant bombé avec écusson, pare-chocs noirs arrondis.
	k.blob((sx * 0.46, 0.14, 0.34), (0, top + 0.02, -sz * 0.5 + 0.34), M["paint"], seg=12, rings=6)
	k.cyl_z(0.04, 0.04, 0.01, (0, top + 0.1, -sz * 0.5 + 0.06), M["gold"], seg=8)
	for z in (-sz * 0.5 - 0.04, sz * 0.5 + 0.04):
		k.box((sx * 0.96, 0.1, 0.1), (0, bottom + 0.1, z), M["rubber"])
		for side in (-1, 1):
			k.cyl_y(0.05, 0.05, 0.1, (side * sx * 0.48, bottom + 0.05, z), M["rubber"], seg=8)
	# Plancher strié, banquette et dossier capitonnés, accoudoirs.
	k.box((sx - 0.12, 0.02, 0.6), (0, top + 0.01, fz + 0.75), M["dark"])
	for i in range(5):
		k.box((sx - 0.2, 0.01, 0.025), (0, top + 0.025, fz + 0.5 + i * 0.12), M["rubber"])
	k.box((sx - 0.1, seat[1] - top - 0.1, 0.55), (0, (seat[1] - 0.1 + top) * 0.5, seat[2] + 0.05), M["paint"])
	k.box((sx - 0.12, 0.1, 0.55), (0, seat[1] - 0.05, seat[2] + 0.05), M["cream"])
	k.box((sx - 0.12, 0.42, 0.1), (0, seat[1] + 0.24, seat[2] + 0.32), M["cream"], rx=0.12)
	for x in (-0.25, 0.0, 0.25):
		k.box((0.012, 0.36, 0.11), (x, seat[1] + 0.24, seat[2] + 0.31), M["white"], rx=0.12)
		k.box((0.012, 0.11, 0.5), (x, seat[1] - 0.04, seat[2] + 0.05), M["white"])
	for side in (-1, 1):
		k.box((0.06, 0.18, 0.5), (side * (sx * 0.5 - 0.03), seat[1] + 0.06, seat[2] + 0.05), M["paint"])
	# Colonne et volant, porte-gobelet, panier à balles.
	wheel_at = (seat[0], seat[1] + 0.38, seat[2] - 0.55)
	k.tube((seat[0] * 0.6, top + 0.15, -sz * 0.5 + 0.55), wheel_at, 0.04, M["dark"])
	k.b.cyl(0.16, 0.16, 0.03, G(*wheel_at), M["dark"], seg=14, axis="Z", rot=Matrix.Rotation(math.pi * 0.5 - 0.6, 4, "X"))
	k.box((sx - 0.2, 0.08, 0.12), (0, top + 0.2, -sz * 0.5 + 0.6), M["dark"])
	k.cyl_y(0.04, 0.04, 0.04, (0.3, top + 0.24, -sz * 0.5 + 0.6), M["chrome"], seg=8)
	for i in range(3):
		k.blob((0.022, 0.022, 0.022), (0.1 + i * 0.05, top + 0.26, -sz * 0.5 + 0.6), M["white"], seg=6, rings=4)
	# Toit sur quatre montants, pare-brise en deux parties.
	roof = g + 1.85
	pf = -sz * 0.5 + 0.55
	pb = seat[2] + 0.38
	for side in (-1, 1):
		for z in (pf, pb):
			k.tube((side * (sx * 0.5 - 0.06), top, z), (side * (sx * 0.5 - 0.06), roof, z + (0.05 if z == pf else 0.0)), 0.04, M["chrome"])
	k.box((sx + 0.06, 0.05, pb - pf + 0.4), (0, roof + 0.025, (pf + pb) * 0.5), M["cream"])
	k.box((sx - 0.04, 0.04, pb - pf + 0.3), (0, roof + 0.07, (pf + pb) * 0.5), M["cream"])
	k.box((sx + 0.08, 0.04, 0.03), (0, roof + 0.0, pf - 0.15), M["paint"])
	k.box((sx - 0.14, 0.28, 0.02), (0, roof - 0.56, pf + 0.0), M["glass"], rx=-0.1, b=k.gb)
	k.box((sx - 0.14, 0.28, 0.02), (0, roof - 0.26, pf + 0.03), M["glass"], rx=-0.1, b=k.gb)
	k.box((sx - 0.12, 0.025, 0.03), (0, roof - 0.41, pf + 0.02), M["chrome"])
	# Sac de golf sanglé à l'arrière, ses clubs et leurs couvre-bois.
	bag = (0.0, top + 0.42, sz * 0.5 - 0.2)
	rot = Matrix.Rotation(0.35, 4, "X")
	k.b.cyl(0.14, 0.14, 0.85, G(bag[0], bag[1] - 0.42, bag[2] - 0.12), M["green"], seg=10, axis="Z", rot=rot)
	k.b.cyl(0.15, 0.15, 0.06, G(bag[0], bag[1] + 0.3, bag[2] + 0.12), M["cream"], seg=10, axis="Z", rot=rot)
	k.box((0.04, 0.5, 0.02), (0, bag[1] - 0.05, bag[2] + 0.16), M["cream"], rx=-0.35)
	for i in range(4):
		tip = (bag[0] + (i - 1.5) * 0.06, bag[1] + 0.62, bag[2] + 0.18)
		k.tube((bag[0] + (i - 1.5) * 0.05, bag[1] + 0.3, bag[2] + 0.1), tip, 0.02, M["chrome"], seg=4)
		if i % 2 == 0:
			k.blob((0.045, 0.06, 0.05), tip, M["seat_red"], seg=6, rings=4)
		else:
			k.box((0.07, 0.06, 0.09), tip, M["dark"])
	k.box((sx - 0.1, 0.04, 0.04), (0, top + 0.3, sz * 0.5 - 0.06), M["chrome"])
	# Phares et feux.
	for side in (-1, 1):
		k.box((0.2, 0.1, 0.03), (side * (sx * 0.5 - 0.2), top + 0.12, -sz * 0.5 + 0.005), M["chrome"])
		k.box((0.18, 0.08, 0.02), (side * (sx * 0.5 - 0.2), top + 0.12, -sz * 0.5 - 0.005), M["head"], b=k.lb)
		k.box((0.12, 0.06, 0.03), (side * (sx * 0.5 - 0.15), top - 0.06, sz * 0.5 + 0.01), M["tail"], b=k.lb)


BIKE_BUILDERS = {"moto": moto, "cross": cross, "scooter": scooter, "quad": quad, "buggy": buggy, "golfcart": cart}


def build_bike(name, reset=True):
	if reset:
		reset_scene()
	k = Bike(name)
	style = k.d["body_style"]
	if style == "quad":
		quad(k, police=k.d.get("police", False))
	else:
		BIKE_BUILDERS[style](k)
	return k.finish()


def build_all_bikes(export=True):
	out = {}
	for name in BIKE_FILES:
		objs = build_bike(name)
		out[name] = tri_count(objs)
		if export:
			export_glb(PROJECT + "models/vehicles/%s.glb" % name, objs)
	return out


def bike_gallery():
	reset_scene()
	x = 0.0
	for name in BIKE_FILES:
		objs = build_bike(name, reset=False)
		for o in objs:
			o.location.x += x
		x += 2.2
