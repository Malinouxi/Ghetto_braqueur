# Ce qui vole à Puerto Ghetto (low-poly détaillé) : six hélicoptères et huit avions, une
# cellule par appareil (`shape` du .tres), refaits après la v1.9.
# exec(lowpoly.py), exec(cars.py), exec(bikes.py), puis ce fichier, puis
# build_all_aircraft(). Export : models/aircraft/<nom du .tres>.glb.
#
# Cotes dans le repère de Godot (x, y haut, z arrière ; passées par G()). Le siège de la
# pilote, les moyeux, les hélices, les roues et les ailes (collisions) sont ceux de
# HeliModel.SPECS et PlaneModel.SPECS : changer les deux ensemble (test_models.gd vérifie).
# Rotors et hélices sont dans le jeu (ils tournent). Matériau « peinture » = body_color,
# « bande » = accent_color du .tres.
#
# Une coque (`Skin`) est un tube à couples lissés ; on y découpe ensuite les vitres, les
# portes et les bandes comme au cutter, d'après un polygone vu de côté ou de dessus.

AIR_FILES = ["colibri", "angel_urgencias", "halcon_policia", "padrino", "mastin_loco", "camello",
	"gaviota", "pelicano", "tucan", "abeja", "abuela", "flecha_dorada", "pato_borracho", "murcielago"]

FONT = {
	"A": "01110 10001 11111 10001 10001", "B": "11110 10001 11110 10001 11110", "C": "01111 10000 10000 10000 01111",
	"D": "11110 10001 10001 10001 11110", "E": "11111 10000 11110 10000 11111", "F": "11111 10000 11110 10000 10000",
	"G": "01111 10000 10011 10001 01111", "H": "10001 10001 11111 10001 10001", "I": "01110 00100 00100 00100 01110",
	"J": "00111 00010 00010 10010 01100", "L": "10000 10000 10000 10000 11111", "M": "10001 11011 10101 10001 10001",
	"N": "10001 11001 10101 10011 10001", "O": "01110 10001 10001 10001 01110", "P": "11110 10001 11110 10000 10000",
	"R": "11110 10001 11110 10010 10001", "S": "01111 10000 01110 00001 11110", "T": "11111 00100 00100 00100 00100",
	"U": "10001 10001 10001 10001 01110", "V": "10001 10001 10001 01010 00100", "Z": "11111 00010 00100 01000 11111",
	"0": "01110 10011 10101 11001 01110", "1": "00100 01100 00100 00100 01110", "2": "11110 00001 01110 10000 11111",
	"3": "11110 00001 01110 00001 11110", "4": "10010 10010 11111 00010 00010", "5": "11111 10000 11110 00001 11110",
	"6": "01110 10000 11110 10001 01110", "7": "11111 00001 00010 00100 00100", "8": "01110 10001 01110 10001 01110",
	"9": "01110 10001 01111 00001 01110", "-": "00000 00000 01110 00000 00000", " ": "00000 00000 00000 00000 00000",
}


class AirKit(Bike):
	def __init__(self, name):
		self.name = name
		self.d = read_tres("../aircraft/" + name)
		self.f = self.d["ground_clearance"]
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
			"cabin": mat("lumiere_hublot", (1.0, 0.85, 0.55), True),
			"panel": mat("tableau", (0.16, 0.16, 0.18)),
			"interior": mat("habitacle", (0.35, 0.33, 0.3)),
			"leather": mat("cuir", (0.42, 0.22, 0.12)),
			"olive": mat("kaki", (0.2, 0.23, 0.13)),
			"steel": mat("acier", (0.38, 0.39, 0.41)),
			"brass": mat("laiton", (0.6, 0.42, 0.15)),
			"wood": mat("bois", (0.45, 0.28, 0.13)),
			"lred": mat("bande_rouge", (0.75, 0.06, 0.05)),
			"lwhite": mat("blanc_laque", (0.95, 0.95, 0.93)),
			"lblack": mat("bande_noire", (0.05, 0.05, 0.06)),
			"lgold": mat("bande_or", (0.85, 0.62, 0.18)),
			"sail_a": mat("voile_a", (0.95, 0.25, 0.5)),
			"sail_b": mat("voile_b", (0.98, 0.8, 0.12)),
			"sail_c": mat("voile_c", (0.1, 0.65, 0.75)),
		})
		self.b = Builder("Caisse")
		self.lb = Builder("Feux")
		self.gb = Builder("Vitres")

	# --- Voilures, fuseaux, roues -------------------------------------------------

	def wing(self, secs, m, tip=None, mirror=True, tip_from=1e9, taper=True):
		"""Aile : coupes [x, y, bord d'attaque z, corde, épaisseur], profil arrondi devant."""
		prof = [(0.0, 0.0), (0.02, 0.28), (0.1, 0.52), (0.3, 0.6), (0.62, 0.4), (1.0, 0.03),
			(1.0, -0.03), (0.62, -0.2), (0.3, -0.36), (0.1, -0.34), (0.02, -0.2)]
		sides = (-1, 1) if mirror else (1,)
		for s in sides:
			rings = [[G(s * x, y + h * t, z0 + c * u) for u, h in prof] for x, y, z0, c, t in secs]
			self.b.loft(rings, lambda ri, pi, ctr: (tip or m) if abs(ctr.x) > tip_from else m, close=True)
			self.b.face(list(reversed(rings[-1])), tip or m)
			if not mirror or secs[0][0] > 0.01:
				self.b.face(rings[0], m)

	def fin(self, secs, m, x=0.0):
		"""Dérive : coupes [y, bord d'attaque z, corde, épaisseur]."""
		prof = [(0.0, 0.0), (0.12, 0.5), (0.4, 0.5), (1.0, 0.08), (1.0, -0.08), (0.4, -0.5), (0.12, -0.5)]
		rings = [[G(x + h * t, y, z0 + c * u) for u, h in prof] for y, z0, c, t in secs]
		self.b.loft(rings, lambda *a: m, close=True)
		self.b.face(rings[0], m)
		self.b.face(list(reversed(rings[-1])), m)

	def lathe(self, sts, at, mof, seg=14, cap0=True, cap1=True):
		"""Fuseau le long de z : [z, rayon, (matériau)] autour de (x, y)."""
		x, y = at
		rings = [[G(x + math.cos(2 * math.pi * i / seg) * s[1], y + math.sin(2 * math.pi * i / seg) * s[1], s[0])
			for i in range(seg)] for s in sts]
		self.b.loft(rings, lambda ri, pi, c: sts[ri][2] if len(sts[ri]) > 2 else mof, close=True)
		if cap0:
			self.b.face(rings[0], sts[0][2] if len(sts[0]) > 2 else mof)
		if cap1:
			self.b.face(list(reversed(rings[-1])), sts[-2][2] if len(sts[-2]) > 2 else mof)

	def wheel(self, x, y, z, r, w, spat=None):
		self.cyl_x(r * 0.86, r, w * 0.3, (x - w * 0.35, y, z), self.M["rubber"], seg=14)
		self.cyl_x(r, r, w * 0.4, (x, y, z), self.M["rubber"], seg=14)
		self.cyl_x(r, r * 0.86, w * 0.3, (x + w * 0.35, y, z), self.M["rubber"], seg=14)
		self.cyl_x(r * 0.5, r * 0.5, w * 1.06, (x, y, z), self.M["chrome"], seg=10)
		if spat:
			self.blob((w * 0.95, r * 0.8, r * 1.75), (x, y + r * 0.35, z + r * 0.15), spat, seg=12, rings=7)

	def seat_at(self, x, y, z, m=None, w=0.46, back=0.62):
		"""Siège : le dessus du coussin à y."""
		m = m or self.M["interior"]
		self.box((w, 0.12, 0.46), (x, y - 0.06, z), m)
		self.box((w, back, 0.1), (x, y + back * 0.5 - 0.02, z + 0.27), m, rx=0.14)
		self.box((w * 0.55, 0.16, 0.08), (x, y + back + 0.08, z + 0.32), m)
		self.box((w * 0.7, 0.18, 0.3), (x, y - 0.2, z), self.M["dark"])
		for s in (-1, 1):
			self.box((0.04, back * 0.9, 0.012), (x + s * w * 0.22, y + back * 0.5, z + 0.215), self.M["lred"], rx=0.14)

	def panel_at(self, w, y, z, h=0.28, n=5):
		self.box((w, h, 0.22), (0, y, z), self.M["panel"], rx=-0.25)
		for i in range(n):
			x = (i - (n - 1) * 0.5) * w * 0.8 / max(n - 1, 1)
			self.cyl_z(0.045, 0.045, 0.012, (x, y + 0.04, z + 0.135), self.M["white"], seg=8)
			self.cyl_z(0.035, 0.035, 0.014, (x, y + 0.04, z + 0.138), self.M["dark"], seg=8)

	def oriented(self, pts, m, normal=None):
		"""Face dont le sens est déjà le bon : `finish` recalcule les normales, et y
		retournait des morceaux isolés d'une coque découpée (des trous dans le jeu)."""
		pts = [Vector(p) for p in pts]
		n = Vector(normal) if normal else (pts[1] - pts[0]).cross(pts[2] - pts[0])
		if not hasattr(self, "known"):
			self.known = []
			bm, recalc = self.b.bm, bmesh.ops.recalc_face_normals

			def finish(*args, **kw):
				# Même travail que Builder.finish, puis les faces connues remises à l'endroit.
				bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
				recalc(bm, faces=bm.faces)
				bm.normal_update()
				for f, want in self.known:
					if f.is_valid and f.normal.dot(want) < 0:
						f.normal_flip()
				return finish_open(self.b)
			self.b.finish = finish
		self.known.append((self.b.face(pts, m), n))

	def text(self, word, at, h, m, skin=None, sides=(-1, 1), slant=0.0):
		"""Lettres peintes sur les flancs, centrées en (x, y, z), hautes de h."""
		px = h / 5.0
		width = (len(word) * 6 - 1) * px
		for s in sides:
			for ci, ch in enumerate(word):
				rows = FONT[ch].split()
				for ri, row in enumerate(rows):
					run = 0
					while run < 5:
						if row[run] != "1":
							run += 1
							continue
						end = run + 1
						pts = []
						for c, r in ((run, ri), (end, ri), (end, ri + 1), (run, ri + 1)):
							u = (ci * 6 + c) * px - width * 0.5 + slant * (2.5 - r) * px
							y = at[1] + (2.5 - r) * px
							z = at[2] - s * u
							x = (skin.side_x(z, y) if skin else at[0]) + 0.014
							pts.append(G(s * x, y, z))
						self.oriented(pts, m, G(s, 0, 0))
						run = end

	def antenna(self, a, c, t=0.018):
		self.tube(a, c, t, self.M["dark"], seg=4)

	def nav(self, x, y, z):
		"""Feux de position : rouge à gauche, vert à droite."""
		self.blob((0.06, 0.05, 0.12), (-x, y, z), self.M["red"], seg=6, rings=4, b=self.lb)
		self.blob((0.06, 0.05, 0.12), (x, y, z), self.M["green"], seg=6, rings=4, b=self.lb)

	def beacon(self, at, r=0.07):
		self.cyl_y(r * 1.2, r * 1.2, 0.03, at, self.M["dark"], seg=8)
		self.blob((r, r, r), (at[0], at[1] + 0.05, at[2]), self.M["red"], seg=8, rings=4, b=self.lb)


# --- Coques lissées, découpées ----------------------------------------------------

def _pchip(xs, ys, x):
	"""Interpolation cubique monotone (pas de bosse entre deux couples)."""
	n = len(xs)
	if x <= xs[0]:
		return ys[0]
	if x >= xs[-1]:
		return ys[-1]
	h = [xs[i + 1] - xs[i] for i in range(n - 1)]
	s = [(ys[i + 1] - ys[i]) / h[i] for i in range(n - 1)]
	d = [s[0]] + [0.0 if s[i - 1] * s[i] <= 0 else 2 * s[i - 1] * s[i] / (s[i - 1] + s[i]) for i in range(1, n - 1)] + [s[-1]]
	i = max(j for j in range(n - 1) if xs[j] <= x)
	t = (x - xs[i]) / h[i]
	return ((1 + 2 * t) * (1 - t) ** 2 * ys[i] + t * (1 - t) ** 2 * h[i] * d[i]
		+ t * t * (3 - 2 * t) * ys[i + 1] + t * t * (t - 1) * h[i] * d[i + 1])


class Skin:
	"""Coque : couples [z, demi-largeur, bas, haut, hauteur du plus large (0-1), carré (2 =
	ellipse, 4 = boîte arrondie)], lissés le long de z."""

	def __init__(self, k, sts, m, seg=20, step=0.3, cap=None):
		self.k = k
		self.sts = sts
		zs = [s[0] for s in sts]
		cuts = set(round(z, 4) for z in zs)
		for a, b in zip(zs, zs[1:]):
			n = max(int(round((b - a) / step)), 1)
			for j in range(1, n):
				cuts.add(round(a + (b - a) * j / n, 4))
		self.seg = seg
		rings = [self.ring(z) for z in sorted(cuts)]
		self.faces = []
		for a, b in zip(rings, rings[1:]):
			for i in range(seg):
				j = (i + 1) % seg
				self.faces.append([[a[i], a[j], b[j], b[i]], m])
		self.faces.append([rings[0][::-1], cap or m])
		self.faces.append([rings[-1][:], cap or m])

	def at(self, z):
		zs = [s[0] for s in self.sts]
		return [_pchip(zs, [s[c] for s in self.sts], z) for c in range(1, 6)]

	def ring(self, z):
		hw, y0, y1, wy, n = self.at(z)
		yc = y0 + (y1 - y0) * wy
		out = []
		for i in range(self.seg):
			a = 2 * math.pi * (i + 0.5) / self.seg
			c, s = math.cos(a), math.sin(a)
			x = hw * math.copysign(abs(c) ** (2 / n), c)
			y = yc + ((y1 - yc) if s > 0 else (yc - y0)) * math.copysign(abs(s) ** (2 / n), s)
			out.append(Vector((x, y, z)))
		return out

	def side_x(self, z, y):
		"""Demi-largeur de la coque facettée à cet endroit du flanc (pour y coller des lettres)."""
		best = 0.0
		for pts, _m in self.faces:
			for i in range(1, len(pts) - 1):
				a, b, c = pts[0], pts[i], pts[i + 1]
				if a.x + b.x + c.x <= 0:
					continue
				d = (b.z - a.z) * (c.y - a.y) - (c.z - a.z) * (b.y - a.y)
				if abs(d) < 1e-9:
					continue
				u = ((z - a.z) * (c.y - a.y) - (c.z - a.z) * (y - a.y)) / d
				v = ((b.z - a.z) * (y - a.y) - (z - a.z) * (b.y - a.y)) / d
				if u >= -1e-6 and v >= -1e-6 and u + v <= 1 + 1e-6:
					best = max(best, a.x + (b.x - a.x) * u + (c.x - a.x) * v)
		return best

	def band(self, pts, m, **kw):
		"""Bande brisée : [(z, bas, haut)], un quadrilatère par tronçon."""
		for a, b in zip(pts, pts[1:]):
			self.paint([(a[0], a[1]), (b[0], b[1]), (b[0], b[2]), (a[0], a[2])], m, **kw)

	def half(self, z, y):
		"""Demi-largeur de la coque (idéale) à cet endroit du flanc."""
		hw, y0, y1, wy, n = self.at(z)
		yc = y0 + (y1 - y0) * wy
		r = min(abs(y - yc) / max((y1 - yc) if y > yc else (yc - y0), 1e-3), 0.999)
		return hw * (1 - r ** n) ** (1 / n)

	def paint(self, poly, m, view="side", side=0, only=None):
		"""Découpe la coque suivant un polygone convexe [(z, y)] vu de côté (ou [(x, z)] vu
		de dessus, « top ») et peint l'intérieur. `side` : un seul flanc ; `only` : ne
		repeint que ces matériaux."""
		u, v = (2, 1) if view == "side" else (0, 2)
		area = sum(poly[i][0] * poly[(i + 1) % len(poly)][1] - poly[(i + 1) % len(poly)][0] * poly[i][1] for i in range(len(poly)))
		if area < 0:
			poly = poly[::-1]
		out = []
		for pts, old in self.faces:
			cx = sum(p.x for p in pts) / len(pts)
			if (side and cx * side <= 0) or (only and old not in only):
				out.append([pts, old])
				continue
			inside, rest = pts, []
			for i in range(len(poly)):
				a, b = poly[i], poly[(i + 1) % len(poly)]
				dist = [(b[0] - a[0]) * (p[v] - a[1]) - (b[1] - a[1]) * (p[u] - a[0]) for p in inside]
				scale = math.hypot(b[0] - a[0], b[1] - a[1]) or 1.0
				dist = [0.0 if abs(x / scale) < 1e-4 else x / scale for x in dist]
				if max(dist) <= 0.0:
					inside = None
					break
				if min(dist) >= 0.0:
					continue
				keep, drop = [], []
				for j in range(len(inside)):
					p, q = inside[j], inside[(j + 1) % len(inside)]
					dp, dq = dist[j], dist[(j + 1) % len(inside)]
					if dp >= 0:
						keep.append(p)
					if dp <= 0:
						drop.append(p)
					if dp * dq < 0:
						c = p.lerp(q, dp / (dp - dq))
						keep.append(c)
						drop.append(c)
				if len(drop) >= 3:
					rest.append(drop)
				inside = keep if len(keep) >= 3 else None
				if inside is None:
					break
			if inside is None:
				out.append([pts, old])  # hors du polygone : intact
				continue
			for r in rest:
				out.append([r, old])
			out.append([inside, m])
		self.faces = out

	def window(self, poly, m, frame=None, w=0.035, **kw):
		"""Une vitre et son joint."""
		cu = sum(p[0] for p in poly) / len(poly)
		cv = sum(p[1] for p in poly) / len(poly)
		big = []
		for p in poly:
			d = math.hypot(p[0] - cu, p[1] - cv) or 1.0
			big.append((p[0] + (p[0] - cu) / d * w * 1.4, p[1] + (p[1] - cv) / d * w * 1.4))
		self.paint(big, frame or self.k.M["dark"], **kw)
		self.paint(poly, m, **kw)

	def line(self, a, b, m, w=0.018, **kw):
		"""Un trait (porte, panneau)."""
		dx, dy = b[0] - a[0], b[1] - a[1]
		d = math.hypot(dx, dy)
		nx, ny = -dy / d * w * 0.5, dx / d * w * 0.5
		self.paint([(a[0] + nx, a[1] + ny), (b[0] + nx, b[1] + ny), (b[0] - nx, b[1] - ny), (a[0] - nx, a[1] - ny)], m, **kw)

	def door(self, z0, z1, y0, y1, m=None, **kw):
		m = m or self.k.M["dark"]
		for a, b in (((z0, y0), (z0, y1)), ((z1, y0), (z1, y1)), ((z0, y0), (z1, y0)), ((z0, y1), (z1, y1))):
			self.line(a, b, m, **kw)

	def done(self):
		for pts, m in self.faces:
			clean = []
			for p in pts:
				if not clean or (p - clean[-1]).length > 1e-4:
					clean.append(p)
			while len(clean) > 2 and (clean[0] - clean[-1]).length <= 1e-4:
				clean.pop()
			if len(clean) >= 3:
				# En éventail nous-mêmes : les morceaux sont convexes vus de côté, mais
				# pas tout à fait plans, et l'export y faisait des triangles perdus.
				for i in range(1, len(clean) - 1):
					a, b, c = clean[0], clean[i], clean[i + 1]
					if (b - a).cross(c - a).length > 1e-7:
						self.k.oriented([G(*a), G(*b), G(*c)], m)


def skids(k, half, z0, z1, feet, belly, thick=0.09):
	"""Patins : tubes relevés devant, arceaux bombés jusqu'au ventre."""
	m = k.M["skid"]
	for s in (-1, 1):
		x = s * half
		pts = [(x, 0.05, z1), (x, 0.05, z0), (x, 0.12, z0 - 0.2), (x, 0.3, z0 - 0.34)]
		for a, b in zip(pts, pts[1:]):
			k.tube(a, b, thick, m, seg=8)
		k.box((thick * 1.3, 0.025, (z1 - z0) * 0.3), (x, 0.1, (z0 + z1) * 0.5), k.M["dark"])
		for z in feet:
			arc = [(x, 0.05, z), (s * half * 0.93, belly * 0.55, z), (s * half * 0.7, belly - 0.02, z), (s * half * 0.35, belly + 0.08, z)]
			for a, b in zip(arc, arc[1:]):
				k.tube(a, b, thick * 0.9, m, seg=6)


def mast(k, y0, y1, z, r=0.09):
	"""Mât du rotor, plateau cyclique et biellettes."""
	M = k.M
	k.cyl_y(r * 2.4, r * 1.5, 0.14, (0, y0, z), M["steel"], seg=12)
	k.cyl_y(r, r * 0.8, y1 - y0 - 0.1, (0, y0, z), M["steel"], seg=10)
	k.cyl_y(r * 2.2, r * 2.2, 0.05, (0, (y0 + y1) * 0.5, z), M["dark"], seg=12)
	for i in range(3):
		a = 2 * math.pi * i / 3
		k.tube((math.cos(a) * r * 2, (y0 + y1) * 0.5, z + math.sin(a) * r * 2), (math.cos(a) * r * 1.5, y1 - 0.13, z + math.sin(a) * r * 1.5), 0.025, M["chrome"], seg=4)


def tail_hub(k, at, r=0.07):
	"""Renvoi d'angle du rotor de queue (le rotor est dans le jeu, à `at`)."""
	x, y, z = at
	k.cyl_x(r, r * 0.8, abs(x), (x * 0.5, y, z), k.M["steel"], seg=8)


# --- Hélicoptères -----------------------------------------------------------------

def heli_bulle(k):
	"""Colibrí : la bulle en plexiglas et la queue en treillis des hélicos de tournage."""
	M, f = k.M, k.f
	body = Skin(k, [
		[-1.78, 0.08, 1.02, 1.22, 0.5, 2.0], [-1.68, 0.36, 0.78, 1.55, 0.5, 2.0], [-1.4, 0.62, 0.56, 1.9, 0.48, 2.1],
		[-0.9, 0.8, 0.42, 2.13, 0.45, 2.2], [-0.35, 0.84, 0.4, 2.18, 0.45, 2.3], [0.1, 0.78, 0.44, 2.1, 0.45, 2.4],
		[0.4, 0.62, 0.56, 1.9, 0.45, 2.4]], M["glass"], seg=24, step=0.22)
	# Plancher peint, montants de la bulle, portes, cloison du moteur.
	body.paint([(-2, 0), (1, 0), (1, 0.98), (-1.1, 0.8), (-2, 0.86)], M["paint"])
	body.paint([(-2, 0.86), (-1.1, 0.8), (1, 0.98), (1, 1.06), (-1.1, 0.88), (-2, 0.94)], M["stripe"])
	body.paint([(0.12, 0), (1, 0), (1, 3), (0.12, 3)], M["paint"])
	body.paint([(-0.03, -2), (0.03, -2), (0.03, 0.15), (-0.03, 0.15)], M["dark"], view="top", only=[M["glass"]])
	for z in (-0.95, -0.1):
		body.line((z, 0.7), (z + 0.05, 2.3), M["dark"], w=0.045, only=[M["glass"]])
	body.door(-0.93, -0.08, 0.5, 0.92, w=0.02)
	body.done()
	for s in (-1, 1):
		k.box((0.03, 0.03, 0.14), (s * 0.85, 1.08, -0.18), M["chrome"])
	# Cabine : banquette, tableau sur colonne, manches.
	for x in (-0.36, 0.36):
		k.seat_at(x, f + 0.45, -0.38, M["leather"], w=0.5, back=0.55)
		k.tube((x, 0.6, -0.8), (x, 1.12, -0.86), 0.03, M["dark"], seg=5)
		k.box((0.3, 0.05, 0.12), (x, 0.72, -1.25), M["steel"], rx=0.6)
	k.box((0.22, 0.6, 0.18), (0, 0.85, -1.15), M["panel"])
	k.panel_at(0.62, 1.2, -1.12, h=0.26, n=4)
	# Moteur nu : bloc, cylindres à ailettes, turbine, pots, réservoirs en selle.
	k.box((0.55, 0.65, 0.75), (0, 1.15, 0.78), M["steel"])
	for s in (-1, 1):
		for j in range(3):
			for q in range(4):
				k.cyl_x(0.12, 0.12, 0.03, (s * (0.32 + q * 0.05), 1.12, 0.52 + j * 0.26), M["alu"], seg=10)
		k.tube((s * 0.42, 0.98, 0.5), (s * 0.42, 0.9, 1.15), 0.09, M["brass"], seg=8)
		k.tube((s * 0.42, 0.9, 1.15), (s * 0.5, 0.78, 1.45), 0.08, M["brass"], seg=8)
		k.blob((0.24, 0.3, 0.52), (s * 0.58, 1.78, 0.62), M["paint"], seg=14, rings=8)
		k.cyl_z(0.247, 0.247, 0.1, (s * 0.58, 1.78, 0.67), M["stripe"], seg=14)
		k.cyl_y(0.05, 0.05, 0.05, (s * 0.58, 2.06, 0.5), M["chrome"], seg=8)
		k.tube((s * 0.5, 1.5, 0.35), (s * 0.12, 2.25, 0.2), 0.04, M["skid"], seg=5)
		k.tube((s * 0.5, 0.75, 0.35), (s * 0.3, 0.75, 1.2), 0.05, M["skid"], seg=5)
	k.cyl_y(0.34, 0.34, 0.1, (0, 1.5, 0.8), M["dark"], seg=16)
	k.cyl_y(0.2, 0.26, 0.18, (0, 1.6, 0.8), M["alu"], seg=14)
	mast(k, 1.9, 2.75, 0.15, 0.075)
	# Queue en treillis à trois longerons, croisillons.
	a = [(-0.34, 0.85, 0.6), (0.34, 0.85, 0.6), (0.0, 1.55, 0.6)]
	b = [(-0.07, 1.72, 5.2), (0.07, 1.72, 5.2), (0.0, 1.95, 5.2)]
	lerp = lambda p, q, t: tuple(p[i] + (q[i] - p[i]) * t for i in range(3))
	for p, q in zip(a, b):
		k.tube(p, q, 0.055, M["paint"], seg=6)
	n = 9
	for i in range(n):
		t0, t1 = i / n, (i + 1) / n
		for j in range(3):
			p, q = j, (j + 1) % 3
			s0, s1 = (p, q) if i % 2 else (q, p)
			k.tube(lerp(a[s0], b[s0], t0), lerp(a[s1], b[s1], t1), 0.028, M["paint"], seg=4)
			k.tube(lerp(a[p], b[p], t1), lerp(a[q], b[q], t1), 0.026, M["paint"], seg=4)
	k.tube((0, 1.62, 0.9), (0, 1.99, 5.1), 0.04, M["steel"], seg=6)
	k.fin([[1.2, 5.0, 0.38, 0.04], [2.0, 5.05, 0.3, 0.04]], M["stripe"], x=-0.06)
	k.wing([[0.0, 1.72, 4.35, 0.36, 0.05], [0.62, 1.72, 4.4, 0.3, 0.04]], M["stripe"])
	k.tube((0, 1.7, 5.1), (0, 1.05, 5.55), 0.035, M["skid"], seg=5)
	k.tube((0, 1.05, 5.55), (0, 1.15, 5.8), 0.035, M["skid"], seg=5)
	tail_hub(k, (0.2, 1.95, 5.15))
	skids(k, 0.98, -1.3, 1.35, (-0.75, 0.6), 0.5)
	k.cyl_z(0.13, 0.15, 0.16, (0.0, 0.42, -1.05), M["chrome"], seg=12)
	k.cyl_z(0.13, 0.13, 0.02, (0.0, 0.42, -1.2), M["lamp"], seg=12, b=k.lb)
	k.nav(0.88, 0.62, -0.5)
	k.beacon((0, 2.05, 5.0), 0.05)
	k.antenna((0, 2.15, -0.5), (0, 2.5, -0.1))


def heli_utilitaire(k):
	"""Ángel de Urgencias : cabine haute et ronde, portes arrière, treuil."""
	M, f = k.M, k.f
	body = Skin(k, [
		[-2.62, 0.18, 0.95, 1.25, 0.5, 2.2], [-2.5, 0.48, 0.72, 1.5, 0.45, 2.3], [-2.1, 0.8, 0.52, 1.9, 0.42, 2.6],
		[-1.5, 0.96, 0.45, 2.3, 0.42, 3.0], [-0.6, 1.0, 0.45, 2.42, 0.45, 3.4], [0.8, 1.0, 0.45, 2.42, 0.45, 3.4],
		[1.4, 0.9, 0.62, 2.4, 0.5, 3.0], [1.95, 0.62, 1.05, 2.32, 0.55, 2.6], [2.3, 0.36, 1.5, 2.25, 0.5, 2.2]],
		M["paint"], seg=24, step=0.3)
	belt = [(-3, 0.95), (-1.9, 0.95), (0.4, 1.02), (2.6, 1.62), (2.6, 1.86), (0.4, 1.28), (-1.9, 1.17), (-3, 1.17)]
	body.paint(belt[:2] + belt[6:], M["stripe"])
	body.paint([belt[1], belt[2], belt[5], belt[6]], M["stripe"])
	body.paint([belt[2], belt[3], belt[4], belt[5]], M["stripe"])
	body.window([(-3, 1.24), (-1.78, 1.24), (-1.42, 2.14), (-1.9, 2.3), (-3, 2.3)], M["glass"])
	body.paint([(-0.035, -3), (0.035, -3), (0.035, -1), (-0.035, -1)], M["paint"], view="top", only=[M["glass"], M["dark"]])
	body.window([(-2.2, 0.62), (-1.85, 0.62), (-1.85, 0.88), (-2.35, 0.88)], M["glass"])
	body.window([(-1.52, 1.34), (-0.72, 1.34), (-0.72, 2.1), (-1.25, 2.1)], M["glass"])
	body.window([(-0.48, 1.38), (0.12, 1.38), (0.12, 2.1), (-0.48, 2.1)], M["glass"])
	body.window([(0.24, 1.42), (0.84, 1.42), (0.84, 2.1), (0.24, 2.1)], M["glass"])
	body.door(-1.62, -0.62, 0.62, 2.2)
	body.door(-0.56, 0.95, 0.58, 2.2)
	body.done()
	for s in (-1, 1):
		k.box((0.025, 0.05, 2.2), (s * 1.0, 0.54, 0.9), M["steel"])
		k.box((0.03, 0.035, 0.16), (s * 1.0, 1.28, -0.75), M["chrome"])
		k.box((0.03, 0.035, 0.16), (s * 1.01, 1.28, -0.45), M["chrome"])
		k.box((0.3, 0.04, 0.9), (s * 1.05, 0.36, -0.9), M["dark"])
		# L'étoile de vie sur la porte coulissante.
		for a in range(3):
			k.box((0.02, 0.44, 0.13), (s * 1.012, 0.86, 0.55), M["blue"], rx=a * math.pi / 3)
	k.text("ANGEL", (0, 1.88, 1.42), 0.26, M["lred"], skin=body, slant=0.2)
	# Carénage des deux turbines : prises d'air, tuyères, grilles.
	cowl = Skin(k, [[-1.05, 0.2, 2.3, 2.42, 0.2, 2.4], [-0.7, 0.5, 2.25, 2.68, 0.2, 2.8], [0.0, 0.62, 2.2, 2.86, 0.2, 3.0],
		[1.0, 0.58, 2.2, 2.82, 0.2, 3.0], [1.75, 0.34, 2.15, 2.6, 0.3, 2.6]], M["stripe"], seg=18, step=0.35)
	for j in range(4):
		cowl.line((0.45 + j * 0.12, 2.42), (0.52 + j * 0.12, 2.68), M["dark"], w=0.05)
	cowl.done()
	for s in (-1, 1):
		k.lathe([[-0.86, 0.14, M["dark"]], [-0.84, 0.17, M["steel"]], [-0.4, 0.2, M["steel"]]], (s * 0.36, 2.55), M["steel"], seg=12)
		k.tube((s * 0.4, 2.52, 1.2), (s * 0.62, 2.6, 1.6), 0.24, M["steel"], seg=10)
		k.cyl_z(0.09, 0.09, 0.02, (s * 0.63, 2.605, 1.63), M["dark"], seg=10)
	mast(k, 2.8, 3.2, 0.1, 0.1)
	# Poutre haute, plan horizontal à deux dérives, dérive centrale.
	boom = Skin(k, [[1.9, 0.38, 1.55, 2.28, 0.5, 2.4], [2.6, 0.26, 1.78, 2.24, 0.5, 2.2], [4.5, 0.17, 1.94, 2.22, 0.5, 2.0],
		[5.95, 0.12, 2.02, 2.24, 0.5, 2.0]], M["paint"], seg=14, step=0.6)
	boom.paint([(4.4, 0), (4.8, 0), (5.1, 3), (4.7, 3)], M["stripe"])
	boom.done()
	k.fin([[2.05, 5.35, 0.75, 0.12], [2.9, 5.85, 0.5, 0.08]], M["stripe"])
	k.wing([[0.0, 2.1, 5.0, 0.5, 0.09], [1.15, 2.1, 5.05, 0.42, 0.07]], M["paint"])
	for s in (-1, 1):
		k.fin([[1.72, 5.1, 0.55, 0.05], [2.1, 4.98, 0.62, 0.05], [2.62, 5.2, 0.45, 0.04]], M["stripe"], x=s * 1.16)
	k.tube((0, 2.0, 5.7), (0, 1.55, 6.05), 0.045, M["skid"], seg=5)
	tail_hub(k, (0.22, 2.72, 6.1))
	skids(k, 1.12, -1.75, 1.35, (-1.1, 0.65), 0.48, 0.1)
	# Cabine : pilote et copilote, tableau, brancard derrière.
	for x in (-0.45, 0.45):
		k.seat_at(x, f + 0.48, -1.2, M["interior"])
		k.tube((x, 0.62, -1.62), (x, 1.16, -1.68), 0.03, M["dark"], seg=5)
	k.panel_at(1.4, 1.2, -2.0, n=6)
	k.box((0.62, 0.1, 1.75), (0.35, 1.0, 0.35), M["lwhite"])
	k.box((0.55, 0.05, 0.4), (0.35, 1.08, -0.3), M["lred"])
	k.box((1.7, 0.06, 2.2), (0, 0.56, 0.2), M["interior"])
	# Treuil, projecteur, feux, gyrophares.
	k.box((0.14, 0.24, 0.5), (1.12, 2.28, -0.55), M["steel"])
	k.tube((1.12, 2.4, -0.6), (1.38, 2.42, -0.7), 0.06, M["dark"], seg=6)
	k.cyl_x(0.12, 0.12, 0.1, (1.38, 2.38, -0.7), M["lred"], seg=10)
	k.tube((1.42, 2.32, -0.7), (1.42, 1.95, -0.7), 0.015, M["chrome"], seg=4)
	k.box((0.06, 0.1, 0.06), (1.42, 1.92, -0.7), M["amber"])
	k.cyl_z(0.13, 0.15, 0.1, (0, 0.6, -2.3), M["chrome"], seg=12)
	k.cyl_z(0.13, 0.13, 0.02, (0, 0.6, -2.41), M["lamp"], seg=12, b=k.lb)
	for s in (-1, 1):
		k.blob((0.07, 0.07, 0.1), (s * 0.5, 2.4, -1.3), M["amber"], seg=8, rings=4, b=k.lb)
	k.nav(1.05, 0.9, 0.95)
	k.beacon((0, 2.86, 0.75))
	k.antenna((0, 2.2, 3.0), (0, 2.65, 3.3))


def heli_ranger(k):
	"""Halcón de la Policía : le nez pointu et la ligne fine des poursuites télévisées."""
	M, f = k.M, k.f
	body = Skin(k, [
		[-2.5, 0.05, 1.0, 1.1, 0.5, 2.0], [-2.35, 0.26, 0.82, 1.3, 0.45, 2.1], [-1.9, 0.56, 0.58, 1.62, 0.42, 2.3],
		[-1.35, 0.8, 0.44, 2.05, 0.42, 2.5], [-0.8, 0.9, 0.42, 2.26, 0.44, 2.8], [0.2, 0.9, 0.42, 2.3, 0.46, 2.9],
		[0.9, 0.72, 0.6, 2.22, 0.5, 2.6], [1.5, 0.42, 0.98, 2.05, 0.52, 2.3], [2.1, 0.24, 1.32, 1.9, 0.5, 2.0]],
		M["paint"], seg=24, step=0.28)
	body.band([(-3, 0, 0.84), (0.5, 0, 0.84), (1.4, 0, 1.12), (3, 0, 1.62)], M["stripe"])
	body.band([(-3, 0.84, 0.9), (0.5, 0.84, 0.9), (1.4, 1.12, 1.18), (3, 1.62, 1.68)], M["lgold"])
	body.window([(-3, 1.2), (-1.72, 1.2), (-0.98, 2.1), (-1.6, 2.3), (-3, 2.3)], M["glass"])
	body.paint([(-0.035, -3), (0.035, -3), (0.035, -0.7), (-0.035, -0.7)], M["paint"], view="top", only=[M["glass"], M["dark"]])
	body.window([(-2.15, 0.7), (-1.75, 0.62), (-1.75, 0.9), (-2.2, 0.94)], M["glass"])
	body.window([(-1.42, 1.18), (-0.55, 1.18), (-0.55, 2.02), (-0.86, 2.02)], M["glass"])
	body.window([(-0.36, 1.2), (0.42, 1.24), (0.42, 1.98), (-0.36, 2.02)], M["glass"])
	body.door(-1.5, -0.46, 0.55, 2.1)
	body.door(-0.44, 0.55, 0.55, 2.08)
	body.done()
	k.text("POLICIA", (0, 1.03, -0.42), 0.17, M["lblack"], skin=body)
	for s in (-1, 1):
		k.box((0.03, 0.035, 0.14), (s * 0.905, 1.13, -0.56), M["chrome"])
	cowl = Skin(k, [[-0.75, 0.16, 2.18, 2.3, 0.2, 2.4], [-0.35, 0.4, 2.1, 2.55, 0.2, 2.6], [0.3, 0.46, 2.05, 2.68, 0.2, 2.8],
		[1.0, 0.4, 2.0, 2.56, 0.2, 2.6], [1.7, 0.2, 1.85, 2.2, 0.3, 2.3]], M["paint"], seg=16, step=0.32)
	cowl.paint([(-0.55, 2.24), (-0.25, 2.24), (-0.25, 2.46), (-0.4, 2.46)], M["dark"])
	for j in range(4):
		cowl.line((0.55 + j * 0.1, 2.2), (0.6 + j * 0.1, 2.44), M["dark"], w=0.04)
	cowl.done()
	for s in (-1, 1):
		k.tube((s * 0.2, 2.48, 0.85), (s * 0.3, 2.78, 1.12), 0.2, M["steel"], seg=10)
		k.cyl_y(0.075, 0.075, 0.02, (s * 0.305, 2.78, 1.13), M["dark"], seg=8)
	mast(k, 2.62, 3.05, 0.1, 0.085)
	boom = Skin(k, [[1.7, 0.33, 1.18, 1.98, 0.5, 2.1], [2.4, 0.2, 1.46, 1.88, 0.5, 2.0], [5.9, 0.1, 1.8, 2.0, 0.5, 2.0]], M["paint"], seg=14, step=0.7)
	boom.paint([(1.6, 0), (6, 0), (6, 1.88), (1.6, 1.42)], M["stripe"])
	boom.done()
	k.fin([[1.05, 6.0, 0.35, 0.06], [1.9, 5.5, 0.6, 0.1], [2.8, 6.0, 0.36, 0.06]], M["stripe"], x=-0.06)
	k.wing([[0.0, 1.78, 4.2, 0.42, 0.07], [0.95, 1.78, 4.25, 0.36, 0.05]], M["paint"])
	for s in (-1, 1):
		k.fin([[1.55, 4.3, 0.36, 0.03], [2.05, 4.36, 0.28, 0.03]], M["stripe"], x=s * 0.95)
	k.tube((0, 1.8, 5.6), (0, 0.95, 6.1), 0.04, M["skid"], seg=5)
	tail_hub(k, (0.2, 1.98, 5.85))
	skids(k, 1.02, -1.5, 1.3, (-0.95, 0.6), 0.46)
	for x in (-0.4, 0.4):
		k.seat_at(x, f + 0.45, -0.75, M["interior"])
		k.tube((x, 0.6, -1.15), (x, 1.08, -1.22), 0.03, M["dark"], seg=5)
	k.panel_at(1.15, 1.08, -1.65, n=5)
	k.box((1.5, 0.12, 0.45), (0, 0.92, 0.35), M["interior"])
	k.box((1.5, 0.6, 0.1), (0, 1.25, 0.62), M["interior"])
	# Projecteur de poursuite, haut-parleurs, antennes, gyrophares.
	k.tube((0, 0.45, -1.4), (0, 0.32, -1.4), 0.1, M["dark"], seg=8)
	k.cyl_z(0.15, 0.17, 0.26, (0, 0.24, -1.28), M["dark"], seg=12, tilt=-0.25)
	k.cyl_z(0.15, 0.15, 0.02, (0, 0.17, -1.54), M["lamp"], seg=12, b=k.lb, tilt=-0.25)
	for s in (-1, 1):
		k.cyl_z(0.06, 0.11, 0.2, (s * 0.82, 0.42, -0.95), M["steel"], seg=8)
	k.blob((0.08, 0.06, 0.12), (0.4, 0.44, 0.9), mat("lumiere_bleue", (0.1, 0.25, 1.0), True), seg=8, rings=4, b=k.lb)
	k.blob((0.08, 0.06, 0.12), (-0.4, 0.44, 0.9), M["red"], seg=8, rings=4, b=k.lb)
	k.nav(1.0, 1.78, 4.4)
	k.beacon((0, 2.66, 0.55), 0.06)
	k.antenna((0, 0.45, 0.4), (0, 0.15, 0.65))
	k.antenna((0, 1.9, 2.6), (0, 2.4, 2.9))


def heli_fenestron(k):
	"""Il Padrino : long nez, train rentrant, queue carénée, filets d'or."""
	M, f = k.M, k.f
	body = Skin(k, [
		[-3.05, 0.04, 1.0, 1.08, 0.5, 2.0], [-2.85, 0.26, 0.82, 1.24, 0.45, 2.1], [-2.3, 0.62, 0.6, 1.55, 0.42, 2.3],
		[-1.7, 0.88, 0.5, 2.0, 0.42, 2.6], [-1.0, 0.98, 0.46, 2.28, 0.45, 3.0], [0.6, 0.98, 0.46, 2.3, 0.46, 3.1],
		[1.3, 0.8, 0.62, 2.22, 0.5, 2.8], [2.1, 0.45, 1.0, 2.06, 0.5, 2.3], [2.9, 0.26, 1.3, 1.92, 0.5, 2.0]],
		M["paint"], seg=26, step=0.28)
	for y, w in ((0.98, 0.05), (0.88, 0.022)):
		body.line((-3.2, y - 0.02), (0.6, y), M["lgold"], w=w)
		body.line((0.6, y), (3.0, y + 0.55), M["lgold"], w=w)
	body.window([(-3.2, 1.24), (-2.0, 1.24), (-1.28, 2.1), (-1.9, 2.3), (-3.2, 2.3)], M["glass"], M["lblack"])
	body.paint([(-0.03, -3.2), (0.03, -3.2), (0.03, -0.9), (-0.03, -0.9)], M["paint"], view="top", only=[M["glass"], M["lblack"]])
	body.window([(-1.72, 1.24), (-0.82, 1.24), (-0.82, 2.06), (-1.16, 2.06)], M["glass"], M["lgold"])
	for z in (-0.62, 0.06, 0.74):
		body.window([(z, 1.3), (z + 0.5, 1.3), (z + 0.5, 1.98), (z, 1.98)], M["glass"], M["lgold"])
	body.door(-1.8, -0.72, 0.6, 2.16, M["lgold"], w=0.012)
	body.door(-0.7, 0.62, 0.6, 2.16, M["lgold"], w=0.012)
	body.done()
	for s in (-1, 1):
		k.box((0.03, 0.035, 0.16), (s * 0.99, 1.12, -0.84), M["gold"])
		k.box((0.03, 0.035, 0.16), (s * 0.99, 1.12, -0.56), M["gold"])
	cowl = Skin(k, [[-1.1, 0.14, 2.2, 2.3, 0.2, 2.4], [-0.6, 0.46, 2.15, 2.56, 0.2, 2.7], [0.2, 0.58, 2.1, 2.7, 0.2, 3.0],
		[1.1, 0.5, 2.05, 2.6, 0.2, 2.8], [2.2, 0.2, 1.85, 2.15, 0.3, 2.2]], M["paint"], seg=18, step=0.32)
	cowl.paint([(-0.75, 2.26), (-0.3, 2.26), (-0.3, 2.44), (-0.6, 2.44)], M["dark"])
	cowl.line((-1.2, 2.24), (2.3, 2.02), M["lgold"], w=0.025)
	cowl.done()
	for s in (-1, 1):
		k.tube((s * 0.3, 2.42, 1.15), (s * 0.48, 2.5, 1.6), 0.2, M["chrome"], seg=10)
		k.cyl_z(0.075, 0.075, 0.02, (s * 0.485, 2.5, 1.62), M["dark"], seg=8)
	mast(k, 2.66, 3.0, 0.1, 0.1)
	boom = Skin(k, [[2.4, 0.33, 1.14, 1.98, 0.5, 2.1], [3.2, 0.21, 1.42, 1.86, 0.5, 2.0], [5.0, 0.15, 1.55, 1.85, 0.5, 2.0]], M["paint"], seg=14, step=0.6)
	boom.line((2.3, 1.5), (5.1, 1.7), M["lgold"], w=0.04)
	boom.done()
	# Queue carénée : l'anneau du rotor (percé), la grande dérive au-dessus.
	cx, cy, r0 = 5.55, 1.62, 0.56
	n = 20
	for s in (-1, 1):
		ins = [(cx + math.cos(2 * math.pi * i / n) * r0, cy + math.sin(2 * math.pi * i / n) * r0) for i in range(n)]
		outs = [(cx + math.cos(2 * math.pi * i / n) * 0.84, cy + math.sin(2 * math.pi * i / n) * 0.8) for i in range(n)]
		for i in range(n):
			j = (i + 1) % n
			k.b.face([G(s * 0.15, ins[i][1], ins[i][0]), G(s * 0.15, ins[j][1], ins[j][0]), G(s * 0.1, outs[j][1], outs[j][0]), G(s * 0.1, outs[i][1], outs[i][0])], M["paint"])
			if s > 0:
				k.b.face([G(-0.15, ins[i][1], ins[i][0]), G(-0.15, ins[j][1], ins[j][0]), G(0.15, ins[j][1], ins[j][0]), G(0.15, ins[i][1], ins[i][0])], M["gold"])
				k.b.face([G(-0.1, outs[i][1], outs[i][0]), G(-0.1, outs[j][1], outs[j][0]), G(0.1, outs[j][1], outs[j][0]), G(0.1, outs[i][1], outs[i][0])], M["paint"])
	k.cyl_x(0.12, 0.12, 0.1, (-0.08, cy, cx), M["steel"], seg=10)
	for i in range(3):
		a = 2 * math.pi * i / 3 + 0.5
		k.tube((-0.1, cy, cx), (-0.1, cy + math.sin(a) * r0, cx + math.cos(a) * r0), 0.05, M["paint"], seg=5)
	k.fin([[2.25, 5.35, 0.95, 0.16], [2.85, 5.8, 0.68, 0.12], [2.95, 5.95, 0.5, 0.08]], M["paint"])
	k.wing([[0.0, 1.7, 4.2, 0.5, 0.08], [1.25, 1.7, 4.28, 0.42, 0.06]], M["paint"], tip=M["lgold"])
	for s in (-1, 1):
		k.fin([[1.4, 4.35, 0.42, 0.04], [2.2, 4.55, 0.32, 0.04]], M["paint"], x=s * 1.27)
	# Train : diabolo devant, roues principales sur leurs jambes.
	for s in (-1, 1):
		k.wheel(s * 0.12, 0.2, -1.95, 0.2, 0.12)
		k.wheel(s * 0.98, 0.26, 0.85, 0.26, 0.18)
		k.tube((s * 0.86, 0.28, 0.85), (s * 0.6, 0.85, 0.65), 0.09, M["chrome"], seg=8)
	k.tube((0, 0.2, -1.95), (0, 0.8, -1.88), 0.08, M["chrome"], seg=8)
	# Cabine : cuir crème, bar, rideaux rouges derrière.
	for x in (-0.44, 0.44):
		k.seat_at(x, f + 0.48, -1.1, M["cream"])
		k.tube((x, 0.62, -1.5), (x, 1.14, -1.58), 0.03, M["dark"], seg=5)
	k.panel_at(1.3, 1.16, -2.0, n=6)
	k.box((1.6, 0.14, 0.5), (0, 0.95, 0.75), M["cream"])
	k.box((1.6, 0.7, 0.12), (0, 1.32, 1.05), M["cream"])
	k.box((1.7, 0.85, 0.03), (0, 1.6, -0.68), M["seat_red"])
	k.box((0.4, 0.35, 0.3), (0, 0.75, 0.0), M["wood"])
	k.cyl_z(0.12, 0.14, 0.08, (0, 0.66, -2.42), M["gold"], seg=12)
	k.cyl_z(0.12, 0.12, 0.02, (0, 0.66, -2.51), M["lamp"], seg=12, b=k.lb)
	k.nav(1.32, 1.72, 4.5)
	k.beacon((0, 2.7, 0.75), 0.06)


def heli_huey(k):
	"""Mastín Loco : l'hélico de la base, portes ouvertes, mitrailleuse et paniers à roquettes."""
	M, f = k.M, k.f
	body = Skin(k, [
		[-3.55, 0.3, 0.95, 1.3, 0.5, 2.6], [-3.4, 0.6, 0.76, 1.52, 0.45, 2.7], [-2.95, 0.95, 0.62, 1.86, 0.42, 3.0],
		[-2.4, 1.16, 0.56, 2.34, 0.42, 3.4], [-1.7, 1.22, 0.55, 2.52, 0.45, 4.0], [0.9, 1.22, 0.55, 2.55, 0.46, 4.0],
		[1.6, 1.0, 0.78, 2.55, 0.5, 3.4], [2.3, 0.6, 1.2, 2.45, 0.52, 2.6], [3.0, 0.34, 1.5, 2.3, 0.5, 2.2]],
		M["paint"], seg=26, step=0.35)
	# Camouflage : grandes taches sombres.
	for poly in ([(-3.7, 0.9), (-2.9, 0.5), (-2.3, 0.9), (-2.6, 1.3), (-3.4, 1.35)], [(0.9, 0.4), (2.2, 0.8), (2.6, 1.7), (1.7, 2.1), (1.0, 1.5)],
			[(-1.75, 2.1), (-0.5, 2.3), (0.3, 3), (-1.6, 3)], [(1.2, 2.25), (2.8, 2.05), (3.1, 2.6), (1.6, 2.8)]):
		body.paint(poly, M["stripe"])
	body.window([(-3.7, 1.36), (-2.72, 1.36), (-2.18, 2.26), (-2.7, 2.42), (-3.7, 2.42)], M["glass"])
	body.paint([(-0.04, -4), (0.04, -4), (0.04, -2), (-0.04, -2)], M["paint"], view="top", only=[M["glass"], M["dark"]])
	body.window([(-3.25, 0.72), (-2.75, 0.72), (-2.75, 1.05), (-3.3, 1.05)], M["glass"])
	body.window([(-2.42, 1.42), (-1.72, 1.42), (-1.72, 2.24), (-2.04, 2.24)], M["glass"])
	body.door(-2.55, -1.6, 0.68, 2.36)
	# La soute ouverte des deux côtés.
	body.paint([(-1.45, 0.78), (0.75, 0.78), (0.75, 2.3), (-1.45, 2.3)], M["dark"])
	body.faces = [fc for fc in body.faces if fc[1] is not M["dark"] or not (-1.4 < sum(p.z for p in fc[0]) / len(fc[0]) < 0.7 and 0.8 < sum(p.y for p in fc[0]) / len(fc[0]) < 2.28)]
	body.done()
	k.box((2.3, 0.06, 2.4), (0, 0.76, -0.35), M["steel"])
	k.box((2.2, 0.05, 2.4), (0, 2.34, -0.35), M["olive"])
	k.box((2.2, 1.6, 0.06), (0, 1.55, 0.82), M["olive"])
	for s in (-1, 1):
		# Porte coulissée à l'arrière, son hublot, le rail.
		k.box((0.05, 1.5, 1.35), (s * 1.24, 1.55, 1.25), M["paint"])
		k.box((0.06, 0.6, 0.7), (s * 1.245, 1.82, 1.2), M["glass"])
		k.box((0.05, 0.05, 3.2), (s * 1.24, 2.36, 0.2), M["steel"])
		# Banquette de toile, mitrailleuse sur pivot, bande de cartouches.
		k.box((0.4, 0.06, 1.7), (s * 0.5, 1.15, -0.2), M["seat_red"])
		k.tube((s * 1.1, 0.8, -1.0), (s * 1.25, 1.35, -1.0), 0.07, M["dark"], seg=6)
		k.box((0.14, 0.18, 0.7), (s * 1.3, 1.45, -1.0), M["dark"])
		k.tube((s * 1.3, 1.46, -1.3), (s * 1.3, 1.46, -2.05), 0.05, M["steel"], seg=6)
		k.box((0.2, 0.2, 0.3), (s * 1.12, 1.35, -0.85), M["brass"])
		# Paniers à roquettes sur leur bras.
		k.box((0.5, 0.08, 0.3), (s * 1.4, 0.82, 0.25), M["olive"])
		k.lathe([[-0.55, 0.25, M["dark"]], [-0.54, 0.25, M["olive"]], [0.95, 0.25, M["olive"]], [1.1, 0.16, M["olive"]]], (s * 1.68, 0.78), M["olive"], seg=14)
		for i in range(7):
			a = 2 * math.pi * i / 6
			r = 0.0 if i == 6 else 0.15
			k.cyl_z(0.055, 0.02, 0.14, (s * 1.68 + math.cos(a) * r, 0.78 + math.sin(a) * r, -0.52), M["lred"], seg=8)
		cowl = Skin(k, [[-1.3, 0.24, 2.42, 2.6, 0.2, 2.6], [-0.7, 0.6, 2.35, 2.95, 0.2, 3.0], [0.4, 0.68, 2.35, 3.12, 0.2, 3.2],
		[1.5, 0.56, 2.3, 3.02, 0.2, 3.0], [2.5, 0.3, 2.2, 2.7, 0.3, 2.4]], M["paint"], seg=18, step=0.4)
	cowl.paint([(-0.95, 2.52), (-0.45, 2.52), (-0.45, 2.84), (-0.7, 2.84)], M["dark"])
	for j in range(5):
		cowl.line((0.8 + j * 0.13, 2.6), (0.86 + j * 0.13, 2.9), M["dark"], w=0.05)
	cowl.done()
	k.lathe([[2.2, 0.26, M["steel"]], [3.0, 0.23, M["steel"]], [2.98, 0.17, M["dark"]], [2.7, 0.16, M["dark"]]], (0, 2.62), M["steel"], seg=14)
	mast(k, 3.05, 3.6, 0.1, 0.12)
	boom = Skin(k, [[2.8, 0.36, 1.46, 2.34, 0.5, 2.2], [4.0, 0.27, 1.75, 2.28, 0.5, 2.1], [7.3, 0.14, 2.02, 2.3, 0.5, 2.0]], M["paint"], seg=14, step=0.8)
	boom.paint([(4.4, 0), (5.6, 0), (5.2, 3), (4.0, 3)], M["stripe"])
	boom.paint([(6.5, 0), (6.8, 0), (6.8, 3), (6.5, 3)], M["lgold"])
	boom.done()
	k.text("EJERCITO", (0, 2.02, 4.1), 0.2, M["lwhite"], skin=boom)
	k.fin([[2.1, 6.75, 0.85, 0.16], [3.45, 7.5, 0.55, 0.1]], M["paint"])
	k.wing([[0.0, 2.12, 5.4, 0.6, 0.09], [1.4, 2.12, 5.5, 0.48, 0.07]], M["paint"])
	k.tube((0, 2.05, 7.2), (0, 1.3, 7.8), 0.06, M["skid"], seg=6)
	tail_hub(k, (0.28, 3.25, 7.75), 0.09)
	skids(k, 1.32, -2.4, 1.7, (-1.6, 0.9), 0.6, 0.12)
	for x in (-0.6, 0.6):
		k.seat_at(x, f + 0.55, -2.05, M["olive"], w=0.52)
		k.tube((x, 0.7, -2.5), (x, 1.25, -2.56), 0.035, M["dark"], seg=5)
	k.panel_at(1.7, 1.26, -2.98, n=7)
	# Gueule de requin au nez, coupe-câbles, phares.
	k.fin([[2.5, -2.3, 0.3, 0.03], [2.95, -2.15, 0.08, 0.03]], M["dark"])
	for s in (-1, 1):
		k.cyl_z(0.12, 0.13, 0.06, (s * 0.35, 0.74, -3.28), M["steel"], seg=10)
		k.cyl_z(0.11, 0.11, 0.02, (s * 0.35, 0.74, -3.35), M["lamp"], seg=10, b=k.lb)
	k.nav(1.3, 2.45, -1.6)
	k.beacon((0, 3.12, 0.9))
	k.antenna((0, 2.3, 4.0), (0, 3.0, 4.4))


def heli_tandem(k):
	"""El Camello : deux rotors, deux bosses, une rampe derrière."""
	M, f = k.M, k.f
	body = Skin(k, [
		[-5.35, 0.3, 1.0, 1.5, 0.5, 2.6], [-5.15, 0.68, 0.76, 1.9, 0.45, 2.8], [-4.6, 1.04, 0.6, 2.5, 0.45, 3.2],
		[-3.9, 1.24, 0.55, 2.9, 0.48, 3.8], [-3.0, 1.28, 0.55, 3.0, 0.5, 4.4], [3.2, 1.28, 0.55, 3.0, 0.5, 4.4],
		[4.3, 1.22, 1.1, 3.0, 0.5, 4.0], [5.3, 1.1, 1.95, 3.0, 0.5, 3.4]], M["paint"], seg=26, step=0.6)
	body.paint([(-5.5, 1.2), (6, 1.2), (6, 1.5), (-5.5, 1.5)], M["stripe"])
	body.paint([(-5.5, 1.56), (6, 1.56), (6, 1.63), (-5.5, 1.63)], M["stripe"])
	body.window([(-5.5, 1.62), (-4.72, 1.62), (-4.1, 2.62), (-4.6, 2.8), (-5.5, 2.8)], M["glass"])
	body.paint([(-0.04, -6), (0.04, -6), (0.04, -3.8), (-0.04, -3.8)], M["paint"], view="top", only=[M["glass"], M["dark"]])
	body.window([(-5.1, 0.85), (-4.65, 0.78), (-4.65, 1.1), (-5.15, 1.14)], M["glass"])
	body.window([(-4.42, 1.7), (-3.72, 1.7), (-3.72, 2.55), (-4.05, 2.55)], M["glass"])
	for z in (-2.3, -1.1, 0.1, 1.3, 2.5):
		pts = [(z + math.cos(math.pi * i / 4) * 0.24, 2.12 + math.sin(math.pi * i / 4) * 0.24) for i in range(8)]
		body.window(pts, M["glass"], M["steel"], w=0.03)
	body.door(-3.45, -2.62, 0.72, 2.6, side=1)
	body.done()
	k.text("CARGA CAMELLO", (0, 1.35, -0.1), 0.22, M["lwhite"], skin=body)
	# Pylônes : la bosse de devant, la grande de derrière avec ses turbines.
	hump = Skin(k, [[-4.35, 0.2, 2.6, 2.86, 0.2, 2.4], [-3.9, 0.52, 2.6, 3.28, 0.2, 2.8], [-3.3, 0.58, 2.6, 3.42, 0.2, 3.0], [-2.4, 0.46, 2.6, 3.22, 0.2, 2.8],
		[-1.4, 0.3, 2.6, 3.06, 0.2, 2.6], [2.0, 0.3, 2.6, 3.06, 0.2, 2.6]], M["paint"], seg=16, step=0.4)
	hump.done()
	pylon = Skin(k, [[1.6, 0.28, 2.7, 3.08, 0.3, 2.6], [2.5, 0.48, 2.7, 3.8, 0.4, 2.6], [3.3, 0.55, 2.7, 4.42, 0.4, 2.8], [4.3, 0.5, 2.7, 4.42, 0.4, 2.8],
		[5.6, 0.2, 2.8, 4.0, 0.5, 2.4]], M["stripe"], seg=18, step=0.4)
	pylon.paint([(2.2, 3.35), (2.75, 3.35), (3.05, 3.85), (2.6, 3.85)], M["dark"])
	pylon.done()
	for s in (-1, 1):
		k.lathe([[2.7, 0.24, M["dark"]], [2.72, 0.32, M["steel"]], [3.1, 0.38, M["steel"]], [4.4, 0.36, M["paint"]], [5.1, 0.24, M["steel"]], [5.08, 0.18, M["dark"]], [4.8, 0.16, M["dark"]]],
			(s * 0.88, 3.24), M["paint"], seg=14)
		# Réservoirs de flanc, train à quatre jambes.
		tank = Skin(k, [[-2.6, 0.06, 0.8, 1.0, 0.5, 2.2], [-2.2, 0.26, 0.58, 1.18, 0.5, 2.8], [2.4, 0.26, 0.58, 1.18, 0.5, 2.8], [3.0, 0.08, 0.8, 1.0, 0.5, 2.2]], M["paint"], seg=12, step=1.2)
		for fc in tank.faces:
			fc[0] = [Vector((p.x + s * 1.38, p.y, p.z)) for p in fc[0]]
		tank.done()
		for z, r in ((-2.9, 0.34), (2.75, 0.34)):
			k.wheel(s * 1.42, r, z, r, 0.22)
			if z < 0:
				k.wheel(s * 1.14, r, z, r, 0.22)
			k.tube((s * 1.28, r, z), (s * 1.18, 0.95, z - 0.1), 0.13, M["steel"], seg=8)
	mast(k, 3.38, 3.72, -3.4, 0.12)
	mast(k, 4.38, 4.76, 3.7, 0.12)
	# Rampe arrière baissée d'un cran, charnières, cargaison en caisses.
	k.b.bar(G(0, 0.72, 3.45), G(0, 1.62, 5.35), 2.0, 0.1, M["steel"])
	for s in (-1, 1):
		k.tube((s * 1.0, 0.95, 3.9), (s * 1.0, 2.2, 5.0), 0.05, M["chrome"], seg=5)
	for x, z, h in ((-0.35, 1.2, 0.8), (0.4, 0.2, 0.7), (-0.2, -1.0, 0.9)):
		k.box((0.9, h, 0.9), (x, 0.7 + h * 0.5, z), M["wood"])
	k.box((2.3, 0.08, 7.0), (0, 0.68, -0.4), M["steel"])
	for x in (-0.6, 0.6):
		k.seat_at(x, f + 0.95, -3.85, M["interior"], w=0.52)
		k.tube((x, 0.98, -4.3), (x, 1.62, -4.38), 0.035, M["dark"], seg=5)
	k.box((2.0, 0.35, 0.6), (0, 0.85, -4.0), M["dark"])
	k.panel_at(1.6, 1.62, -4.72, n=7)
	for s in (-1, 1):
		k.cyl_z(0.13, 0.15, 0.08, (s * 0.4, 0.92, -4.98), M["steel"], seg=10)
		k.cyl_z(0.13, 0.13, 0.02, (s * 0.4, 0.92, -5.1), M["lamp"], seg=10, b=k.lb)
	k.nav(1.36, 2.6, -3.4)
	k.beacon((0, 4.44, 4.5))
	k.beacon((0, 3.06, 0.3))
	k.antenna((0, 3.05, -0.8), (0, 3.4, -0.4))


# --- Avions -----------------------------------------------------------------------

def cockpit(k, y, z, seats, panel_z, panel_y, w, m=None, yoke=True):
	for x in seats:
		k.seat_at(x, y, z, m, w=0.44, back=0.55)
		if yoke:
			k.tube((x, panel_y - 0.1, panel_z + 0.1), (x, panel_y - 0.02, panel_z + 0.35), 0.035, k.M["dark"], seg=5)
			k.box((0.24, 0.05, 0.04), (x, panel_y - 0.02, panel_z + 0.36), k.M["dark"])
	k.panel_at(w, panel_y, panel_z, n=5)


def cowling(k, front, r, at, m, depth=0.1):
	"""Moteur en étoile : anneau du capot, cylindres, carter."""
	x, y = at
	k.lathe([[front, r * 0.8, k.M["chrome"]], [front - 0.0, r * 0.9, k.M["chrome"]], [front + 0.12, r, m], [front + 0.7, r, m], [front + 0.72, r * 0.8, m]], at, m, seg=18, cap0=False)
	k.lathe([[front + 0.1, 0.12, k.M["steel"]], [front + 0.3, r * 0.45, k.M["steel"]], [front + 0.31, r * 0.9, k.M["dark"]]], at, k.M["steel"], seg=14)
	for i in range(7):
		a = 2 * math.pi * i / 7
		k.tube((x + math.cos(a) * r * 0.35, y + math.sin(a) * r * 0.35, front + 0.25), (x + math.cos(a) * r * 0.85, y + math.sin(a) * r * 0.85, front + 0.25), r * 0.28, k.M["alu"], seg=6)


def surfaces(k, half, y, z1, m=None):
	"""Traits des volets et ailerons (dessus de l'aile, bord de fuite en z1)."""
	m = m or k.M["dark"]
	for s in (-1, 1):
		k.box((half * 0.36, 0.012, 0.018), (s * half * 0.72, y, z1 - 0.32), m)
		k.box((half * 0.36, 0.012, 0.018), (s * half * 0.32, y, z1 - 0.36), m)
		k.box((0.018, 0.012, 0.34), (s * half * 0.52, y, z1 - 0.16), m)


def wing_lights(k, half, y, z, lamp_x, lamp_y, lamp_z):
	k.nav(half - 0.02, y, z)
	k.cyl_z(0.13, 0.13, 0.03, (-lamp_x, lamp_y, lamp_z), k.M["lamp"], seg=10, b=k.lb)


def plane_haute(k):
	"""Gaviota : l'avion-école à aile haute, bandes en flèche."""
	M = k.M
	half = k.d["wingspan"] * 0.5
	body = Skin(k, [
		[-3.18, 0.3, 1.12, 1.72, 0.5, 2.6], [-3.0, 0.46, 0.94, 1.88, 0.5, 2.8], [-2.4, 0.56, 0.82, 2.0, 0.5, 3.0],
		[-1.9, 0.6, 0.8, 2.12, 0.48, 3.2], [-1.35, 0.62, 0.8, 2.44, 0.45, 3.6], [-0.2, 0.62, 0.8, 2.46, 0.45, 3.6],
		[0.6, 0.55, 0.88, 2.3, 0.48, 3.2], [1.6, 0.4, 1.12, 2.06, 0.5, 2.8], [3.4, 0.2, 1.45, 1.95, 0.5, 2.4], [4.85, 0.07, 1.66, 1.9, 0.5, 2.2]],
		M["paint"], seg=22, step=0.35)
	body.band([(-3.3, 1.18, 1.42), (-0.2, 1.18, 1.42), (5, 1.74, 1.84)], M["stripe"])
	body.band([(-3.3, 1.06, 1.12), (-0.2, 1.06, 1.12), (5, 1.67, 1.7)], M["lblack"])
	body.window([(-2.02, 1.94), (-1.8, 1.8), (-1.42, 1.8), (-1.32, 2.36), (-1.6, 2.44), (-2.1, 2.44)], M["glass"])
	body.window([(-1.28, 1.66), (-0.45, 1.66), (-0.45, 2.28), (-1.2, 2.28)], M["glass"])
	body.window([(-0.32, 1.7), (0.35, 1.76), (0.2, 2.24), (-0.32, 2.28)], M["glass"])
	body.window([(0.45, 1.86), (0.95, 1.9), (0.6, 2.22), (0.32, 2.24)], M["glass"])
	body.door(-1.36, -0.38, 0.95, 2.34)
	body.done()
	k.text("PG-86G", (0, 1.86, 1.75), 0.22, M["lblack"], skin=body)
	for s in (-1, 1):
		k.box((0.02, 0.03, 0.13), (s * 0.625, 1.56, -0.5), M["chrome"])
		k.box((0.24, 0.1, 0.03), (s * 0.2, 1.62, -3.17), M["dark"])
		k.tube((s * 0.3, 0.92, -2.7), (s * 0.32, 0.72, -2.45), 0.07, M["steel"], seg=6)
		k.box((0.22, 0.03, 0.18), (s * 0.78, 0.62, -0.75), M["dark"])
	k.cyl_z(0.14, 0.17, 0.1, (0, 1.45, -3.14), M["chrome"], seg=12)
	cockpit(k, 1.12, -0.85, (-0.28, 0.28), -1.62, 1.66, 1.05)
	k.box((1.0, 0.1, 0.42), (0, 1.1, 0.1), M["interior"])
	k.box((1.0, 0.55, 0.1), (0, 1.4, 0.38), M["interior"], rx=0.15)
	k.wing([[0.0, 2.42, -1.72, 1.5, 0.22], [half * 0.5, 2.44, -1.72, 1.5, 0.2], [half - 0.12, 2.47, -1.62, 1.2, 0.14], [half, 2.5, -1.5, 0.95, 0.06]], M["paint"], M["stripe"], tip_from=half - 1.2)
	surfaces(k, half, 2.53, -0.28)
	for s in (-1, 1):
		k.b.bar(G(s * 0.58, 0.98, -0.95), G(s * half * 0.5, 2.38, -1.1), 0.05, 0.15, M["paint"])
		k.cyl_y(0.05, 0.05, 0.02, (s * 1.3, 2.55, -1.3), M["chrome"], seg=8)
	k.fin([[1.85, 3.5, 1.35, 0.1], [2.2, 3.95, 0.98, 0.1], [3.0, 4.42, 0.62, 0.07]], M["paint"])
	k.fin([[1.95, 4.62, 0.32, 0.08], [3.02, 4.86, 0.2, 0.05]], M["stripe"])
	k.wing([[0.0, 1.78, 4.0, 0.95, 0.1], [1.65, 1.78, 4.25, 0.62, 0.07]], M["paint"], M["stripe"], tip_from=1.2)
	for s in (-1, 1):
		k.wheel(s * 1.0, 0.3, -0.4, 0.3, 0.17, M["paint"])
		k.b.bar(G(s * 1.0, 0.5, -0.4), G(s * 0.42, 0.95, -0.5), 0.06, 0.16, M["skid"])
	k.wheel(0, 0.3, -2.6, 0.3, 0.16, M["paint"])
	k.tube((0, 0.55, -2.6), (0, 0.95, -2.72), 0.09, M["chrome"], seg=8)
	wing_lights(k, half, 2.5, -1.1, 1.7, 2.42, -1.73)
	k.beacon((0, 3.02, 4.72), 0.05)
	k.antenna((0, 2.45, 0.2), (0, 2.85, 0.6))
	k.tube((-half * 0.6, 2.38, -1.5), (-half * 0.6, 2.38, -1.95), 0.025, M["chrome"], seg=5)


def plane_brousse(k):
	"""Pelícano Lento : le camion du ciel, moteur en étoile et gros pneus."""
	M = k.M
	half = k.d["wingspan"] * 0.5
	body = Skin(k, [
		[-2.75, 0.55, 0.92, 2.02, 0.5, 2.1], [-2.3, 0.62, 0.84, 2.1, 0.5, 2.5], [-1.75, 0.68, 0.8, 2.28, 0.48, 3.2],
		[-1.3, 0.72, 0.78, 2.56, 0.46, 4.0], [0.6, 0.72, 0.78, 2.56, 0.46, 4.4], [1.4, 0.6, 0.95, 2.42, 0.5, 3.8],
		[3.2, 0.32, 1.35, 2.2, 0.5, 3.0], [4.85, 0.1, 1.7, 2.05, 0.5, 2.4]], M["paint"], seg=22, step=0.4)
	body.band([(-3, 0, 1.2), (1.0, 0, 1.2), (5, 0, 1.84)], M["stripe"])
	body.band([(-3, 1.27, 1.36), (1.0, 1.27, 1.36), (5, 1.89, 1.95)], M["stripe"])
	body.window([(-1.95, 2.1), (-1.75, 1.86), (-1.4, 1.86), (-1.3, 2.46), (-1.5, 2.56), (-2.0, 2.56)], M["glass"])
	body.window([(-1.22, 1.62), (-0.42, 1.62), (-0.42, 2.38), (-1.14, 2.38)], M["glass"])
	for z in (-0.1, 0.48):
		pts = [(z + 0.2 + math.cos(math.pi * i / 5) * 0.2, 1.95 + math.sin(math.pi * i / 5) * 0.24) for i in range(10)]
		body.window(pts, M["glass"])
	body.door(-1.3, -0.34, 0.92, 2.44)
	body.door(-0.2, 0.92, 0.95, 2.32)
	body.done()
	k.text("PELICANO", (0, 1.62, 1.55), 0.2, M["stripe"], skin=body)
	cowling(k, -3.3, 0.64, (0, 1.55), M["paint"])
	k.lathe([[-2.62, 0.56, M["lblack"]], [-2.5, 0.6, M["lblack"]]], (0, 1.5), M["lblack"], seg=18)
	k.tube((0.5, 0.98, -2.45), (0.6, 0.8, -1.6), 0.13, M["brass"], seg=8)
	k.box((0.3, 0.25, 0.35), (0, 0.86, -2.55), M["dark"])
	cockpit(k, 1.12, -0.85, (-0.3, 0.3), -1.6, 1.72, 1.15, M["leather"])
	for x, y, z in ((-0.3, 1.15, 0.25), (0.32, 1.1, 0.15), (0.0, 1.1, 0.85)):
		k.box((0.55, 0.5, 0.5), (x, y, z), M["wood"], ry=0.1)
	k.box((1.25, 0.05, 2.4), (0, 0.84, 0.1), M["steel"])
	k.wing([[0.0, 2.55, -1.85, 1.75, 0.26], [half - 0.1, 2.62, -1.85, 1.75, 0.2], [half, 2.64, -1.7, 1.4, 0.1]], M["paint"], M["stripe"], tip_from=half - 0.9)
	surfaces(k, half, 2.69, -0.12)
	for s in (-1, 1):
		k.b.bar(G(s * 0.68, 0.95, -0.85), G(s * half * 0.52, 2.52, -1.05), 0.07, 0.18, M["skid"])
		k.tube((s * half * 0.3, 1.86, -0.95), (s * half * 0.3, 2.5, -0.7), 0.035, M["skid"], seg=5)
		k.wheel(s * 1.08, 0.4, -0.4, 0.4, 0.34)
		k.tube((s * 0.95, 0.4, -0.4), (s * 0.5, 0.98, -0.45), 0.13, M["skid"], seg=8)
		k.tube((s * 0.95, 0.42, -0.4), (s * 0.55, 0.95, 0.2), 0.06, M["skid"], seg=6)
	k.wheel(0, 0.36, -2.5, 0.36, 0.26)
	k.tube((0, 0.4, -2.5), (0, 0.95, -2.5), 0.12, M["skid"], seg=8)
	k.fin([[2.05, 3.2, 1.65, 0.12], [2.5, 3.8, 1.12, 0.12], [3.15, 4.1, 0.8, 0.1], [3.35, 4.3, 0.55, 0.05]], M["paint"])
	k.fin([[2.0, 4.6, 0.36, 0.09], [3.3, 4.78, 0.26, 0.05]], M["stripe"])
	k.wing([[0.0, 1.95, 3.95, 1.0, 0.12], [1.95, 1.95, 4.05, 0.85, 0.09]], M["paint"], M["stripe"], tip_from=1.5)
	for s in (-1, 1):
		k.tube((s * 0.1, 1.72, 4.4), (s * 1.0, 1.93, 4.4), 0.04, M["skid"], seg=5)
	wing_lights(k, half, 2.62, -1.0, 1.8, 2.52, -1.88)
	k.beacon((0, 2.75, -0.2), 0.06)
	k.antenna((0, 2.55, 0.8), (0, 3.2, 1.2))


def plane_voltige(k):
	"""Tucán Loco : verrière en goutte, aile basse, nez rayé. Il aime être sur le dos."""
	M = k.M
	half = k.d["wingspan"] * 0.5
	body = Skin(k, [
		[-3.35, 0.24, 1.14, 1.58, 0.5, 2.0], [-3.0, 0.4, 0.98, 1.74, 0.5, 2.2], [-2.2, 0.5, 0.86, 1.86, 0.5, 2.4],
		[-1.2, 0.54, 0.8, 1.88, 0.48, 2.6], [0.4, 0.52, 0.82, 1.86, 0.5, 2.6], [1.8, 0.36, 1.05, 1.84, 0.5, 2.3],
		[3.4, 0.18, 1.35, 1.78, 0.5, 2.1], [4.8, 0.06, 1.55, 1.72, 0.5, 2.0]], M["paint"], seg=22, step=0.35)
	body.paint([(-3.5, 0), (-1.0, 0), (-0.2, 1.25), (-3.5, 1.25)], M["stripe"])
	body.paint([(-0.62, 0), (-0.34, 0), (0.62, 1.4), (1.6, 3), (1.3, 3), (0.34, 1.4)], M["stripe"])
	body.paint([(0.1, 0), (0.24, 0), (1.9, 3), (1.76, 3)], M["stripe"])
	body.paint([(2.6, 0), (5, 0), (5, 3), (3.4, 3)], M["stripe"])
	body.paint([(-0.2, -3.5), (0.2, -3.5), (0.26, -1.4), (-0.26, -1.4)], M["lblack"], view="top", only=[M["paint"]])
	for j in range(3):
		body.line((-2.75 + j * 0.16, 1.32), (-2.65 + j * 0.16, 1.62), M["dark"], w=0.05)
	body.done()
	k.text("PG-13L", (0, 1.5, 2.15), 0.2, M["lblack"], skin=body)
	# La verrière en goutte, arceaux.
	bub = Skin(k, [[-1.45, 0.1, 1.6, 1.84, 0.4, 2.0], [-1.05, 0.38, 1.55, 2.18, 0.35, 2.1], [-0.4, 0.45, 1.5, 2.48, 0.32, 2.2], [0.3, 0.42, 1.5, 2.42, 0.32, 2.2],
		[1.0, 0.28, 1.55, 2.1, 0.35, 2.1], [1.55, 0.08, 1.65, 1.84, 0.4, 2.0]], M["glass"], seg=20, step=0.22)
	for z in (-0.92, 0.62):
		bub.line((z, 1), (z + 0.08, 3), M["stripe"], w=0.06)
	bub.done()
	k.seat_at(0, 1.2, -0.35, M["lblack"], w=0.46, back=0.6)
	k.panel_at(0.78, 1.66, -1.0, h=0.24, n=4)
	k.tube((0, 1.0, -0.72), (0, 1.5, -0.76), 0.035, M["dark"], seg=5)
	# Aile basse à damier au bout.
	k.wing([[0.0, 1.02, -1.35, 1.75, 0.26], [half * 0.3, 1.04, -1.3, 1.6, 0.22], [half - 0.15, 1.2, -1.02, 1.0, 0.13], [half, 1.24, -0.9, 0.75, 0.05]], M["paint"], M["stripe"], tip_from=half - 1.5)
	for s in (-1, 1):
		for i in range(3):
			for j in range(2):
				if (i + j) % 2 == 0:
					k.box((0.4, 0.012, 0.36), (s * (half - 1.4 + i * 0.42), 1.262 + 0.02 * i, -0.72 + j * 0.36), M["lwhite"], rz=0.0)
		k.wheel(s * 1.3, 0.28, -0.55, 0.28, 0.16, M["stripe"])
		k.b.bar(G(s * 1.3, 0.45, -0.55), G(s * 1.2, 1.02, -0.6), 0.09, 0.22, M["paint"])
		k.lathe([[-2.55, 0.06, M["steel"]], [-1.95, 0.075, M["steel"]], [-1.94, 0.05, M["dark"]]], (s * 0.52, 1.2), M["steel"], seg=8)
	surfaces(k, half * 0.7, 1.22, 0.28)
	k.wheel(0, 0.26, -2.5, 0.26, 0.15, M["stripe"])
	k.tube((0, 0.5, -2.5), (0, 0.95, -2.62), 0.08, M["chrome"], seg=8)
	k.fin([[1.72, 2.9, 1.95, 0.1], [2.0, 3.75, 1.12, 0.1], [2.95, 4.35, 0.62, 0.07]], M["paint"])
	k.fin([[1.62, 4.55, 0.38, 0.08], [2.98, 4.8, 0.24, 0.05]], M["stripe"])
	k.wing([[0.0, 1.66, 3.85, 0.95, 0.1], [1.55, 1.7, 4.2, 0.6, 0.06]], M["paint"], M["stripe"], tip_from=1.1)
	wing_lights(k, half, 1.24, -0.55, 1.9, 1.06, -1.29)
	k.beacon((0, 2.96, 4.66), 0.05)


def plane_biplan(k):
	"""La Abeja : le biplan d'épandage, haubans, cockpit ouvert, rampes à pesticide."""
	M = k.M
	half = k.d["wingspan"] * 0.5
	body = Skin(k, [
		[-2.35, 0.5, 1.2, 2.3, 0.5, 2.1], [-1.7, 0.54, 1.1, 2.36, 0.5, 2.5], [-0.8, 0.52, 1.05, 2.36, 0.5, 2.8],
		[0.2, 0.5, 1.05, 2.34, 0.5, 2.8], [1.15, 0.44, 1.12, 2.36, 0.5, 2.6], [1.9, 0.36, 1.24, 2.22, 0.5, 2.4],
		[3.2, 0.2, 1.45, 1.98, 0.5, 2.2], [4.4, 0.07, 1.62, 1.86, 0.5, 2.0]], M["paint"], seg=20, step=0.4)
	for j in range(4):
		z = 1.5 + j * 0.62
		body.paint([(z, 0), (z + 0.3, 0), (z + 0.42, 3), (z + 0.12, 3)], M["stripe"])
	body.paint([(-2.4, 0), (-1.6, 0), (-1.3, 3), (-2.4, 3)], M["stripe"])
	# Le trou du cockpit.
	hole = [(-0.36, 0.2), (0.36, 0.2), (0.36, 1.12), (-0.36, 1.12)]
	body.paint(hole, M["rubber"], view="top", only=[M["paint"], M["stripe"]])
	body.faces = [fc for fc in body.faces if fc[1] is not M["rubber"] or sum(p.y for p in fc[0]) / len(fc[0]) < 1.9]
	body.done()
	k.tube((-0.36, 2.36, 0.2), (-0.36, 2.38, 1.12), 0.07, M["leather"], seg=6)
	k.tube((0.36, 2.36, 0.2), (0.36, 2.38, 1.12), 0.07, M["leather"], seg=6)
	k.tube((-0.36, 2.38, 1.12), (0.36, 2.38, 1.12), 0.07, M["leather"], seg=6)
	k.box((0.75, 0.04, 0.95), (0, 1.35, 0.62), M["dark"])
	k.seat_at(0, 1.72, 0.7, M["leather"], w=0.48, back=0.5)
	k.panel_at(0.66, 2.08, 0.12, h=0.24, n=3)
	# Pare-brise à trois pans, appuie-tête caréné, trémie.
	k.box((0.5, 0.36, 0.02), (0, 2.56, 0.08), M["glass"], rx=-0.45)
	for s in (-1, 1):
		k.box((0.02, 0.34, 0.3), (s * 0.27, 2.52, 0.24), M["glass"], ry=s * 0.25)
	k.blob((0.2, 0.2, 0.6), (0, 2.36, 1.55), M["paint"], seg=12, rings=6)
	k.box((0.55, 0.1, 0.7), (0, 2.38, -0.85), M["steel"])
	k.cyl_y(0.2, 0.2, 0.06, (0, 2.42, -0.85), M["lred"], seg=12)
	cowling(k, -2.85, 0.6, (0, 1.75), M["stripe"])
	for s in (-1, 1):
		k.tube((s * 0.45, 1.3, -2.1), (s * 0.52, 1.15, -1.3), 0.1, M["brass"], seg=8)
	# Les deux ailes, mâts en N, haubans croisés.
	k.wing([[0.0, 3.05, -1.65, 1.35, 0.18], [half - 0.3, 3.12, -1.65, 1.35, 0.16], [half, 3.14, -1.45, 0.95, 0.06]], M["paint"], M["stripe"], tip_from=half - 1.0)
	k.wing([[0.0, 1.22, -1.05, 1.3, 0.18], [half - 0.8, 1.34, -1.05, 1.3, 0.16], [half - 0.5, 1.36, -0.85, 0.95, 0.06]], M["paint"], M["stripe"], tip_from=half - 1.5)
	surfaces(k, half, 3.19, -0.3)
	for s in (-1, 1):
		x = s * half * 0.68
		k.b.bar(G(x, 1.36, -0.85), G(x, 3.06, -1.4), 0.05, 0.13, M["wood"])
		k.b.bar(G(x, 1.36, 0.0), G(x, 3.06, -0.6), 0.05, 0.13, M["wood"])
		k.b.bar(G(x, 1.36, 0.0), G(x, 3.06, -1.4), 0.04, 0.09, M["wood"])
		for z in (-1.3, -0.6):
			k.tube((s * 0.4, 2.3, z + 0.1), (s * 0.7, 3.04, z), 0.045, M["steel"], seg=5)
			k.tube((s * 0.5, 1.26, z + 0.4), (x, 3.04, z), 0.016, M["chrome"], seg=4)
			k.tube((s * 0.7, 3.04, z), (x, 1.38, z + 0.4), 0.016, M["chrome"], seg=4)
		# Rampe d'épandage sous l'aile basse et ses buses.
		k.tube((s * 0.5, 0.98, 0.2), (s * (half - 0.8), 1.12, 0.2), 0.05, M["alu"], seg=6)
		for i in range(7):
			xx = 0.9 + i * (half - 1.9) / 6
			k.cyl_y(0.02, 0.035, 0.1, (s * xx, 0.92 + 0.03 * xx, 0.2), M["lred"], seg=5)
		# Train classique : roues en avant, jambes haubanées.
		k.wheel(s * 0.95, 0.36, -1.35, 0.36, 0.2)
		k.b.bar(G(s * 0.9, 0.4, -1.35), G(s * 0.42, 1.15, -1.0), 0.07, 0.15, M["skid"])
		k.tube((s * 0.9, 0.4, -1.35), (s * 0.4, 1.12, -1.6), 0.05, M["skid"], seg=5)
	k.tube((-0.9, 0.38, -1.35), (0.9, 0.38, -1.35), 0.06, M["skid"], seg=6)
	k.wheel(0, 0.93, 4.05, 0.17, 0.1)
	k.tube((0, 0.95, 4.05), (0, 1.62, 3.7), 0.06, M["skid"], seg=6)
	k.fin([[1.85, 3.25, 1.3, 0.1], [2.35, 3.75, 0.95, 0.1], [2.85, 4.1, 0.62, 0.07]], M["stripe"])
	k.fin([[1.6, 4.3, 0.45, 0.08], [2.5, 4.55, 0.4, 0.07], [2.88, 4.6, 0.2, 0.04]], M["paint"])
	k.wing([[0.0, 1.85, 3.45, 1.0, 0.1], [1.45, 1.85, 3.65, 0.8, 0.07], [1.6, 1.85, 3.85, 0.45, 0.04]], M["paint"], M["stripe"], tip_from=1.0)
	k.text("ABEJA", (0, 1.72, 0.0), 0.34, M["lblack"], skin=body)
	wing_lights(k, half, 3.14, -1.0, 1.6, 1.2, -1.07)
	k.beacon((0, 2.86, 4.5), 0.05)


def plane_bimoteur(k):
	"""La Abuela del Aire : vieux bimoteur à roulette de queue, tout en alu poli."""
	M = k.M
	M["paint"] = mat("alu_poli", (0.74, 0.76, 0.78))
	half = k.d["wingspan"] * 0.5
	body = Skin(k, [
		[-5.3, 0.1, 1.6, 1.86, 0.5, 2.0], [-5.05, 0.42, 1.28, 2.2, 0.48, 2.1], [-4.4, 0.78, 0.98, 2.62, 0.45, 2.2],
		[-3.6, 0.98, 0.84, 2.95, 0.45, 2.3], [-2.8, 1.05, 0.8, 3.2, 0.46, 2.3], [-1.5, 1.08, 0.8, 3.22, 0.48, 2.3], [1.6, 1.05, 0.86, 3.16, 0.5, 2.3],
		[3.4, 0.82, 1.2, 3.0, 0.5, 2.2], [5.4, 0.42, 1.8, 2.72, 0.5, 2.1], [7.1, 0.1, 2.25, 2.5, 0.5, 2.0]], M["paint"], seg=26, step=0.5)
	body.paint([(-5.5, 1.62), (7.3, 1.98), (7.3, 2.2), (-5.5, 1.82)], M["stripe"])
	body.paint([(-5.5, 1.5), (7.3, 1.88), (7.3, 1.93), (-5.5, 1.55)], M["lgold"])
	body.paint([(-0.45, -5.4), (0.45, -5.4), (0.3, -3.6), (-0.3, -3.6)], M["lblack"], view="top", only=[M["paint"]])
	body.window([(-3.85, 2.66), (-3.1, 2.66), (-2.95, 3.0), (-3.2, 3.3), (-3.85, 3.3)], M["glass"])
	body.window([(-2.95, 2.5), (-2.3, 2.5), (-2.3, 2.92), (-2.8, 2.96)], M["glass"])
	body.paint([(-0.04, -4.2), (0.04, -4.2), (0.04, -2.8), (-0.04, -2.8)], M["paint"], view="top", only=[M["glass"], M["dark"]])
	for i in range(6):
		z = -1.7 + i * 0.72
		body.window([(z, 2.16), (z + 0.4, 2.16), (z + 0.4, 2.6), (z, 2.6)], M["glass"])
	body.door(2.7, 3.5, 1.35, 2.8, side=-1)
	for z in (-2.05, 0.9, 2.4, 4.2):
		body.line((z, 0), (z, 4), M["steel"], w=0.014)
	body.done()
	k.text("LA ABUELA DEL AIRE", (0, 2.86, 0.4), 0.2, M["stripe"], skin=body)
	k.text("PG-1938", (0, 2.32, 4.9), 0.24, M["lblack"], skin=body)
	cockpit(k, 2.02, -2.75, (-0.42, 0.42), -3.5, 2.5, 1.3, M["leather"])
	k.box((1.7, 0.06, 6.2), (0, 1.3, 0.2), M["interior"])
	k.box((1.5, 0.3, 1.2), (0, 1.75, -2.85), M["dark"])
	for i in range(4):
		for s in (-1, 1):
			k.seat_at(s * 0.55, 1.75, -1.2 + i * 1.05, M["seat_red"], w=0.5)
	# Aile basse en flèche au bout, nacelles, moteurs en étoile.
	k.wing([[0.0, 1.32, -2.1, 3.0, 0.42], [2.7, 1.38, -2.05, 2.8, 0.38], [half - 0.5, 1.86, -1.35, 1.35, 0.18], [half, 1.92, -1.05, 0.8, 0.06]], M["paint"], M["stripe"], tip_from=half - 1.4)
	surfaces(k, half * 0.62, 1.68, 0.55, M["steel"])
	for s in (-1, 1):
		nac = Skin(k, [[-2.6, 0.62, 1.22, 2.46, 0.5, 2.0], [-1.6, 0.6, 1.16, 2.4, 0.5, 2.1], [-0.4, 0.46, 1.16, 2.14, 0.5, 2.1], [1.2, 0.08, 1.4, 1.66, 0.5, 2.0]], M["paint"], seg=16, step=0.5)
		nac.paint([(-3, 2.0), (1.4, 1.5), (1.4, 1.62), (-3, 2.12)], M["stripe"])
		for fc in nac.faces:
			fc[0] = [Vector((p.x + s * 2.7, p.y, p.z)) for p in fc[0]]
		nac.done()
		cowling(k, -3.3, 0.68, (s * 2.7, 1.85), M["paint"])
		k.tube((s * 3.2, 1.45, -2.4), (s * 3.28, 1.4, -1.3), 0.14, M["brass"], seg=8)
		k.wheel(s * 2.7, 0.52, -1.5, 0.52, 0.34)
		for q in (-0.24, 0.24):
			k.tube((s * 2.7 + q, 0.52, -1.5), (s * 2.7 + q, 1.4, -1.35), 0.1, M["steel"], seg=8)
		k.tube((s * 2.7, 0.7, -1.4), (s * 2.7, 1.3, -0.4), 0.08, M["steel"], seg=6)
	k.wheel(0, 1.32, 6.1, 0.22, 0.14)
	k.tube((0, 1.34, 6.1), (0, 2.15, 5.85), 0.1, M["steel"], seg=8)
	k.fin([[2.6, 4.6, 2.4, 0.16], [3.2, 5.5, 1.6, 0.16], [4.1, 6.0, 1.05, 0.12], [4.35, 6.3, 0.6, 0.06]], M["paint"])
	k.fin([[2.45, 6.85, 0.5, 0.12], [4.2, 6.95, 0.35, 0.08]], M["stripe"])
	k.wing([[0.0, 2.5, 5.6, 1.5, 0.16], [2.6, 2.56, 6.05, 0.9, 0.1], [2.95, 2.58, 6.3, 0.5, 0.04]], M["paint"], M["stripe"], tip_from=2.2)
	wing_lights(k, half, 1.92, -0.7, 5.0, 1.62, -1.72)
	k.beacon((0, 3.24, 0.5))
	k.antenna((0, 3.2, -1.6), (0, 3.75, -1.3), 0.03)
	k.tube((0, 3.74, -1.3), (0, 4.34, 6.4), 0.012, M["dark"], seg=4)


def plane_jet(k):
	"""Flecha Dorada : le jet du sénateur. Deux réacteurs, un minibar, zéro question."""
	M = k.M
	half = k.d["wingspan"] * 0.5
	body = Skin(k, [
		[-6.3, 0.03, 1.3, 1.36, 0.5, 2.0], [-6.0, 0.18, 1.12, 1.5, 0.5, 2.0], [-5.2, 0.44, 0.9, 1.78, 0.48, 2.1],
		[-4.3, 0.66, 0.78, 2.08, 0.46, 2.1], [-3.5, 0.76, 0.74, 2.36, 0.46, 2.2], [-2.6, 0.8, 0.74, 2.42, 0.48, 2.2], [1.6, 0.8, 0.74, 2.42, 0.48, 2.2],
		[3.2, 0.62, 0.98, 2.38, 0.52, 2.1], [4.8, 0.32, 1.42, 2.26, 0.55, 2.0], [5.9, 0.1, 1.78, 2.08, 0.5, 2.0]], M["paint"], seg=26, step=0.42)
	body.band([(-6.4, 1.3, 1.32), (-3.5, 1.3, 1.42), (1.0, 1.3, 1.5), (6, 1.86, 2.0)], M["stripe"])
	body.band([(-6.4, 1.24, 1.26), (1.0, 1.18, 1.23), (6, 1.76, 1.8)], M["lblack"])
	body.window([(-4.5, 1.92), (-3.75, 1.78), (-3.45, 2.3), (-3.75, 2.44), (-4.5, 2.44)], M["glass"], M["lblack"])
	body.window([(-3.62, 1.76), (-3.1, 1.76), (-3.1, 2.1), (-3.34, 2.2)], M["glass"], M["lblack"])
	body.paint([(-0.035, -5), (0.035, -5), (0.035, -3.3), (-0.035, -3.3)], M["lblack"], view="top", only=[M["glass"]])
	for i in range(5):
		z = -1.55 + i * 0.68
		pts = [(z + math.cos(math.pi * j / 5) * 0.17, 1.84 + math.sin(math.pi * j / 5) * 0.21) for j in range(10)]
		body.window(pts, M["glass"], M["chrome"], w=0.025)
	body.door(-2.75, -2.05, 0.95, 2.26, side=-1, w=0.014)
	body.done()
	k.text("FLECHA", (0, 1.98, 3.2), 0.24, M["stripe"], skin=body, slant=0.35)
	cockpit(k, 1.28, -3.35, (-0.33, 0.33), -4.05, 1.66, 0.95, M["cream"])
	k.box((1.0, 0.05, 5.0), (0, 0.98, -0.6), M["seat_red"])
	for i in range(3):
		for s in (-1, 1):
			k.seat_at(s * 0.42, 1.28, -1.3 + i * 1.1, M["cream"], w=0.44, back=0.55)
	k.box((0.4, 0.5, 0.4), (0.4, 1.2, 1.7), M["wood"])
	# Aile en flèche, winglets, réacteurs, empennage en T.
	k.wing([[0.0, 0.98, -0.7, 2.7, 0.3], [half * 0.45, 1.06, 0.15, 1.75, 0.2], [half - 0.12, 1.2, 0.95, 0.95, 0.1]], M["paint"], M["stripe"], tip_from=half - 0.8)
	surfaces(k, half * 0.8, 1.21, 1.86, M["steel"])
	for s in (-1, 1):
		k.fin([[1.18, 0.98, 0.92, 0.05], [1.9, 1.5, 0.5, 0.03]], M["stripe"], x=s * (half - 0.06))
		k.lathe([[2.0, 0.3, M["dark"]], [2.0, 0.36, M["chrome"]], [1.92, 0.4, M["chrome"]], [2.06, 0.44, M["paint"]], [3.0, 0.45, M["paint"]], [3.9, 0.36, M["steel"]], [4.3, 0.27, M["steel"]], [4.28, 0.2, M["dark"]], [3.9, 0.16, M["dark"]]], (s * 1.18, 1.98), M["paint"], seg=16)
		k.cyl_z(0.04, 0.12, 0.2, (s * 1.18, 1.98, 2.02), M["steel"], seg=10)
		for i in range(10):
			a = 2 * math.pi * i / 10
			k.tube((s * 1.18, 1.98, 1.995), (s * 1.18 + math.cos(a) * 0.3, 1.98 + math.sin(a) * 0.3, 1.995), 0.03, M["steel"], seg=4)
		k.box((0.5, 0.12, 1.3), (s * 0.72, 1.95, 3.0), M["paint"])
		k.wheel(s * 1.2, 0.28, 0.9, 0.28, 0.2)
		k.tube((s * 1.2, 0.3, 0.9), (s * 1.15, 1.0, 0.8), 0.1, M["chrome"], seg=8)
		k.box((0.03, 0.4, 0.5), (s * 1.34, 0.72, 0.85), M["paint"])
	for q in (-0.09, 0.09):
		k.wheel(q, 0.22, -3.7, 0.22, 0.1)
	k.tube((0, 0.24, -3.7), (0, 0.88, -3.6), 0.08, M["chrome"], seg=8)
	k.fin([[2.1, 3.6, 2.2, 0.16], [2.6, 4.35, 1.6, 0.16], [3.85, 5.3, 1.05, 0.12]], M["paint"])
	k.fin([[2.2, 5.6, 0.36, 0.1], [3.8, 6.1, 0.26, 0.07]], M["stripe"])
	k.lathe([[4.95, 0.03], [5.3, 0.12], [6.3, 0.1], [6.7, 0.02]], (0, 3.9), M["stripe"], seg=10)
	k.wing([[0.0, 3.88, 5.15, 1.15, 0.12], [1.9, 3.9, 5.75, 0.6, 0.06]], M["paint"], M["stripe"], tip_from=1.4)
	wing_lights(k, half - 0.05, 1.22, 1.2, 1.1, 1.02, -0.25)
	k.beacon((0, 2.42, 0.3), 0.06)
	k.lathe([[5.85, 0.08, M["dark"]], [6.0, 0.05, M["dark"]]], (0, 1.93), M["dark"], seg=8)


def plane_hydravion(k):
	"""Pato Borracho : posé sur deux flotteurs, il préfère l'eau à la piste."""
	M = k.M
	half = k.d["wingspan"] * 0.5
	u = 1.05
	body = Skin(k, [[z, w, a + u, b + u, c, e] for z, w, a, b, c, e in [
		[-3.2, 0.26, 1.14, 1.66, 0.5, 2.3], [-2.95, 0.46, 0.94, 1.86, 0.5, 2.5], [-2.3, 0.58, 0.82, 2.0, 0.5, 2.8],
		[-1.8, 0.64, 0.78, 2.16, 0.48, 3.2], [-1.3, 0.68, 0.76, 2.48, 0.46, 3.6], [0.4, 0.68, 0.76, 2.48, 0.46, 3.6],
		[1.3, 0.52, 0.95, 2.28, 0.5, 3.2], [3.2, 0.24, 1.35, 2.02, 0.5, 2.5], [4.9, 0.08, 1.66, 1.92, 0.5, 2.2]]], M["paint"], seg=22, step=0.35)
	body.band([(-3.4, 1.0, 2.2), (0.6, 1.0, 2.2), (5, 1.0, 2.76)], M["stripe"])
	body.band([(-3.4, 2.26, 2.34), (0.6, 2.26, 2.34), (5, 2.82, 2.88)], M["lred"])
	# Un bec de canard peint sur le capot, deux yeux.
	body.paint([(-3.4, 2.3), (-2.72, 2.42), (-2.72, 2.72), (-3.4, 2.8)], M["lgold"])
	body.window([(-1.95, 3.0), (-1.75, 2.84), (-1.42, 2.84), (-1.32, 3.42), (-1.5, 3.52), (-2.0, 3.52)], M["glass"])
	body.window([(-1.22, 2.66), (-0.42, 2.66), (-0.42, 3.34), (-1.14, 3.34)], M["glass"])
	body.window([(-0.28, 2.7), (0.42, 2.74), (0.3, 3.3), (-0.28, 3.34)], M["glass"])
	body.door(-1.3, -0.34, 1.98, 3.4)
	body.done()
	for s in (-1, 1):
		x = body.half(-2.45, 2.86) + 0.01
		k.cyl_x(0.12, 0.12, 0.02, (s * x, 2.82, -2.42), M["lwhite"], seg=12)
		k.cyl_x(0.06, 0.06, 0.03, (s * (x + 0.005), 2.82, -2.45), M["lblack"], seg=10)
	k.text("PATO", (0, 2.62, 1.35), 0.28, M["lblack"], skin=body)
	k.cyl_z(0.15, 0.2, 0.1, (0, 2.45, -3.16), M["chrome"], seg=12)
	cockpit(k, 2.15, -0.85, (-0.3, 0.3), -1.62, 2.74, 1.1, M["leather"])
	k.box((1.1, 0.1, 0.42), (0, 2.1, 0.15), M["leather"])
	k.wing([[0.0, 3.52, -1.8, 1.65, 0.24], [half * 0.55, 3.55, -1.8, 1.65, 0.22], [half - 0.15, 3.62, -1.62, 1.25, 0.14], [half, 3.66, -1.45, 0.9, 0.05]], M["paint"], M["stripe"], tip_from=half - 1.3)
	surfaces(k, half, 3.67, -0.2)
	for s in (-1, 1):
		k.b.bar(G(s * 0.65, 2.0, -0.85), G(s * half * 0.52, 3.5, -1.05), 0.06, 0.16, M["stripe"])
		# Flotteurs : étrave relevée, redan, quille, gouvernail.
		fl = Skin(k, [[-3.55, 0.05, 0.62, 0.78, 0.6, 2.2], [-3.1, 0.24, 0.3, 0.86, 0.6, 2.3], [-2.2, 0.36, 0.08, 0.88, 0.6, 2.6], [-0.4, 0.38, 0.0, 0.88, 0.6, 2.8],
			[-0.3, 0.38, 0.1, 0.88, 0.6, 2.8], [1.4, 0.28, 0.28, 0.84, 0.6, 2.6], [2.5, 0.06, 0.55, 0.78, 0.6, 2.2]], M["paint"], seg=16, step=0.45)
		fl.paint([(-4, 0), (3, 0), (3, 0.62), (-4, 0.42)], M["stripe"])
		fl.paint([(-4, 0.42), (3, 0.62), (3, 0.67), (-4, 0.47)], M["lred"])
		for fc in fl.faces:
			fc[0] = [Vector((p.x + s * 1.3, p.y, p.z)) for p in fc[0]]
		fl.done()
		for z0, z1 in ((-2.1, -1.7), (0.5, 0.2)):
			k.tube((s * 1.3, 0.84, z0), (s * 0.55, 1.9, z1), 0.09, M["skid"], seg=7)
			k.tube((s * 1.3, 0.84, z0), (-s * 0.45, 1.86, z1), 0.03, M["chrome"], seg=4)
		k.tube((s * 1.3, 0.84, 0.5), (s * 0.55, 1.88, -1.6), 0.05, M["skid"], seg=5)
		k.box((0.03, 0.5, 0.26), (s * 1.3, 0.5, 2.55), M["lred"])
		k.box((0.3, 0.02, 1.4), (s * 1.3, 0.89, -0.9), M["dark"])
		k.box((0.06, 0.05, 0.12), (s * 1.3, 0.92, -2.9), M["steel"])
	for z in (-2.1, 0.5):
		k.tube((-1.3, 0.82, z), (1.3, 0.82, z), 0.08, M["skid"], seg=7)
	k.fin([[1.9 + u, 3.4, 1.45, 0.12], [2.3 + u, 3.95, 1.0, 0.12], [3.15 + u, 4.4, 0.62, 0.07]], M["paint"])
	k.fin([[1.55 + u, 4.6, 0.36, 0.09], [3.18 + u, 4.84, 0.22, 0.05]], M["stripe"])
	k.fin([[1.1 + u, 4.0, 0.5, 0.05], [1.7 + u, 3.6, 1.0, 0.08]], M["paint"])
	k.wing([[0.0, 1.85 + u, 4.0, 0.98, 0.1], [1.75, 1.85 + u, 4.2, 0.7, 0.07]], M["paint"], M["stripe"], tip_from=1.3)
	wing_lights(k, half, 3.66, -1.0, 1.8, 3.5, -1.82)
	k.beacon((0, 3.16 + u, 4.72), 0.05)


def plane_ulm(k):
	"""El Murciélago : un deltaplane, une chaise de jardin et un moteur de tondeuse."""
	M = k.M
	half = k.d["wingspan"] * 0.5
	# La voile : panneaux de couleur entre les lattes, tendue sur les tubes.
	nose = (0.0, 3.1, -1.75)
	n = 6
	def edge(t):
		lead = Vector((half * t, 3.1 - 0.12 * t + 0.0, -1.75 + 2.35 * t))
		trail = Vector((half * t, 3.0 + 0.22 * t, 0.75 + 0.75 * t - 0.5 * math.sin(math.pi * t)))
		return lead, trail
	cols = ["sail_a", "sail_a", "sail_b", "sail_b", "sail_c", "sail_c"]
	for s in (-1, 1):
		for i in range(n):
			a0, b0 = edge(i / n)
			a1, b1 = edge((i + 1) / n)
			ring = []
			for a, b in ((a0, b0), (a1, b1)):
				row = []
				for j in range(6):
					t = j / 5
					p = a.lerp(b, t)
					p.y += 0.26 * math.sin(math.pi * min(t * 1.25, 1.0)) * (1.0 - 0.5 * abs(p.x) / half)
					row.append(p)
				ring.append(row)
			for j in range(5):
				up = [ring[0][j], ring[1][j], ring[1][j + 1], ring[0][j + 1]]
				k.b.face([G(s * p.x, p.y + 0.012, p.z) for p in up], M[cols[i]])
				k.b.face([G(s * p.x, p.y - 0.012, p.z) for p in reversed(up)], M[cols[i]])
			k.tube((s * a1.x, a1.y + 0.03, a1.z), (s * b1.x, b1.y + 0.03, b1.z), 0.02, M["alu"], seg=4)
		lead, _t = edge(1.0)
		k.tube((0, 3.1, -1.75), (s * lead.x, lead.y, lead.z), 0.08, M["alu"], seg=8)
		k.tube((s * half * 0.52, 3.04, -0.1), (0, 3.02, -0.1), 0.06, M["alu"], seg=6)
		# Haubans vers la barre de contrôle et le poinçon.
		k.tube((s * half * 0.52, 3.05, -0.1), (s * 0.62, 1.62, -0.75), 0.014, M["chrome"], seg=4)
		k.tube((s * half * 0.52, 3.08, -0.1), (0, 3.75, 0.0), 0.014, M["chrome"], seg=4)
		k.tube((s * 0.62, 1.62, -0.75), (0, 3.0, -0.2), 0.045, M["alu"], seg=6)
	k.tube((-0.62, 1.62, -0.75), (0.62, 1.62, -0.75), 0.05, M["dark"], seg=6)
	k.tube((0, 3.08, -1.75), (0, 3.0, 0.9), 0.07, M["alu"], seg=6)
	k.tube((0, 3.0, 0.0), (0, 3.78, 0.0), 0.045, M["alu"], seg=6)
	k.tube((0, 3.76, 0.0), (0, 3.1, -1.75), 0.014, M["chrome"], seg=4)
	k.tube((0, 3.76, 0.0), (0, 3.02, 0.9), 0.014, M["chrome"], seg=4)
	# Le tricycle : mât, poutre, siège, carénage de nez, bulle.
	k.tube((0, 0.62, 0.35), (0, 3.0, -0.02), 0.09, M["paint"], seg=8)
	k.tube((0, 0.62, 0.45), (0, 0.55, -1.35), 0.09, M["paint"], seg=8)
	pod = Skin(k, [[-2.0, 0.06, 0.55, 0.72, 0.5, 2.0], [-1.6, 0.26, 0.42, 0.98, 0.45, 2.2], [-1.05, 0.36, 0.36, 1.1, 0.4, 2.4], [-0.6, 0.38, 0.36, 0.72, 0.5, 2.6], [0.1, 0.36, 0.38, 0.62, 0.5, 2.6]],
		M["paint"], seg=16, step=0.22)
	pod.paint([(-2.1, 0.6), (0.2, 0.5), (0.2, 0.58), (-2.1, 0.7)], M["stripe"])
	pod.done()
	k.box((0.52, 0.42, 0.02), (0, 1.24, -1.1), M["glass"], rx=-0.6)
	k.seat_at(0, 0.88, -0.3, M["stripe"], w=0.44, back=0.62)
	k.box((0.42, 0.05, 0.04), (0, 0.66, -1.35), M["steel"])
	# Moteur, réservoir, pot, cadre de l'hélice propulsive.
	k.box((0.34, 0.4, 0.42), (0, 1.35, 0.75), M["steel"])
	for q in range(5):
		k.box((0.4, 0.02, 0.44), (0, 1.24 + q * 0.07, 0.75), M["alu"])
	k.tube((0.2, 1.3, 0.75), (0.42, 1.1, 0.8), 0.09, M["brass"], seg=8)
	k.cyl_y(0.09, 0.09, 0.5, (0.45, 0.85, 0.8), M["steel"], seg=10)
	k.cyl_z(0.05, 0.05, 0.3, (0, 1.45, 1.22), M["steel"], seg=8)
	k.tube((0, 1.2, 0.35), (0, 1.2, 0.7), 0.08, M["paint"], seg=6)
	k.blob((0.2, 0.16, 0.28), (0, 0.78, 0.6), M["lred"], seg=10, rings=6)
	for s in (-1, 1):
		k.wheel(s * 0.85, 0.25, 0.5, 0.25, 0.15, M["paint"])
		k.tube((s * 0.8, 0.28, 0.5), (0, 0.62, 0.35), 0.06, M["skid"], seg=6)
		k.tube((s * 0.8, 0.28, 0.5), (0, 1.0, 0.3), 0.035, M["skid"], seg=5)
		# Une guirlande lumineuse, pour les vols de nuit déconseillés.
		for i in range(4):
			p, _b = edge(0.2 + i * 0.22)
			k.blob((0.05, 0.05, 0.05), (s * p.x, p.y - 0.08, p.z + 0.05), M["amber" if i % 2 else "lamp"], seg=6, rings=4, b=k.lb)
	k.wheel(0, 0.24, -1.55, 0.24, 0.14)
	k.tube((-0.1, 0.24, -1.55), (-0.1, 0.62, -1.45), 0.04, M["skid"], seg=5)
	k.tube((0.1, 0.24, -1.55), (0.1, 0.62, -1.45), 0.04, M["skid"], seg=5)
	k.cyl_z(0.09, 0.1, 0.06, (0, 0.78, -1.86), M["chrome"], seg=10)
	k.cyl_z(0.09, 0.09, 0.02, (0, 0.78, -1.93), M["lamp"], seg=10, b=k.lb)
	k.nav(half - 0.04, 2.98, 0.75)


SHAPES = {
	"bulle": heli_bulle, "utilitaire": heli_utilitaire, "ranger": heli_ranger, "fenestron": heli_fenestron,
	"huey": heli_huey, "tandem": heli_tandem, "aile_haute": plane_haute, "brousse": plane_brousse,
	"voltige": plane_voltige, "biplan": plane_biplan, "bimoteur": plane_bimoteur, "jet": plane_jet,
	"hydravion": plane_hydravion, "ulm": plane_ulm,
}


def build_aircraft(name, reset=True):
	if reset:
		reset_scene()
	k = AirKit(name)
	SHAPES[k.d["shape"]](k)
	return k.finish()


def build_all_aircraft(export=True, only=None):
	out = {}
	os.makedirs(PROJECT + "models/aircraft", exist_ok=True)
	for name in only or AIR_FILES:
		objs = build_aircraft(name)
		out[name] = tri_count(objs)
		if export:
			export_glb(PROJECT + "models/aircraft/%s.glb" % name, objs)
	return out
