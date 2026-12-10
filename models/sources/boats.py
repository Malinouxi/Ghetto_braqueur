# Bateaux pilotables de Puerto Ghetto (low-poly détaillé) : jet-ski, hors-bord
# « cigarette » (et la vedette de la police), bateau de pêche, vedette « Bling Bling ».
# exec(lowpoly.py), exec(cars.py), exec(bikes.py) (read_tres, G, Bike), puis ce
# fichier, puis build_all_boats(). Export : models/boats/<nom du .tres>.glb.
#
# Repère de Godot écrit dans le code (passé par G()) : origine à la flottaison,
# au milieu ; proue −Z. Le pilote est posé par le jeu (BoatModel.seat) : sa selle
# ou son siège reste au même endroit que dans l'ancien modèle.

BOAT_FILES = ["delfin_900", "cigarro_veloz", "vedette_policia", "pescadora", "bling_bling_32"]
WATERLINE = 0.06
ARCH_Z = 1.6
ARCH_HEIGHT = 1.3


def boat_mats(k):
	M = k.M
	M.update({
		"antifouling": mat("antifouling", (0.45, 0.1, 0.08)),
		"navy": mat("marine", (0.08, 0.12, 0.3)),
		"teak": mat("teck", (0.55, 0.36, 0.2)),
		"teak_dark": mat("teck_joints", (0.32, 0.2, 0.11)),
		"steel": mat("inox", (0.6, 0.62, 0.64)),
		"cushion": mat("coussins", (0.9, 0.86, 0.76)),
		"orange": mat("orange", (1.0, 0.45, 0.05)),
		"rust": mat("rouille", (0.5, 0.25, 0.12)),
		"net": mat("filet", (0.2, 0.35, 0.25)),
		"rope": mat("cordage", (0.75, 0.68, 0.5)),
		"deck_grey": mat("pont_gris", (0.22, 0.22, 0.25)),
		"port": mat("lumiere_babord", (0.95, 0.1, 0.08), True),
		"starboard": mat("lumiere_tribord", (0.1, 0.85, 0.2), True),
		"lamp": mat("lumiere_mat", (1.0, 0.95, 0.75), True),
		"accent": mat("bleu_police", (0.1, 0.22, 0.55)),
	})
	return M


def _smooth(a, b, t):
	t = t * t * (3.0 - 2.0 * t)
	return a + (b - a) * t


def stations_fine(st, n=4):
	"""Sous-divise les couples [z, demi-fond, demi-pont, bas, pont] (lissés)."""
	out = []
	for i in range(len(st) - 1):
		a, b = st[i], st[i + 1]
		for j in range(n):
			t = j / n
			row = [a[0] + (b[0] - a[0]) * t]
			for c in range(1, 5):
				row.append(_smooth(a[c], b[c], t) if i > 0 else a[c] + (b[c] - a[c]) * (1.0 - (1.0 - t) ** 2))
			out.append(row)
	out.append(list(st[-1]))
	return out


def hull(k, st, m_top, m_bottom, m_deck, m_stripe, deck_gap=None, rail=None):
	"""Coque à couples, section en V à bouchain : quille, bouchain, flottaison,
	liston (deux points), livet. Pont posé dessus (sauf entre deck_gap)."""
	M = k.M
	rings = []
	tops = []
	for z, hb, ht, y0, y1 in stations_fine(st):
		hb = max(hb, 0.03)
		ht = max(ht, 0.05)
		keel = y0
		chine_y = y0 + max(0.04, hb * 0.28)
		chine_y = min(chine_y, y1 - 0.2)
		def half(y):
			t = max(0.0, min(1.0, (y - chine_y) / max(y1 - chine_y, 0.01)))
			return hb + (ht - hb) * math.sqrt(t)
		s_hi = y1 - 0.07
		s_lo = y1 - 0.18
		wl = min(max(WATERLINE, chine_y + 0.01), s_lo - 0.01)
		prof = [(ht, y1), (half(s_hi), s_hi), (half(s_lo), s_lo), (half(wl), wl), (hb, chine_y), (0.0, keel)]
		ring = [G(-x, y, z) for x, y in prof] + [G(x, y, z) for x, y in reversed(prof[:-1])]
		rings.append(ring)
		tops.append((z, ht, y1))
	n = len(rings[0])

	def mof(ri, pi, ctr):
		if ctr.z < WATERLINE + 0.001:
			return m_bottom
		if pi in (1, n - 3):
			return m_stripe
		return m_top
	k.b.loft(rings, mof)
	# Étrave et tableau arrière.
	k.b.face(rings[0], m_top)
	k.b.face(list(reversed(rings[-1])), m_top)
	# Pont (bordé de teck en lattes si m_deck est le teck).
	for i in range(len(tops) - 1):
		za, ha, ya = tops[i]
		zb, hbb, yb = tops[i + 1]
		zc = (za + zb) * 0.5
		if deck_gap and deck_gap[0] < zc < deck_gap[1]:
			continue
		k.deck.quad(G(-ha * 0.98, ya + 0.005, za), G(-hbb * 0.98, yb + 0.005, zb), G(hbb * 0.98, yb + 0.005, zb), G(ha * 0.98, ya + 0.005, za), m_deck)
	# Lisse de pavois (bourrelet) le long du livet.
	if rail:
		for side in (-1, 1):
			for i in range(len(tops) - 1):
				za, ha, ya = tops[i]
				zb, hbb, yb = tops[i + 1]
				k.b.bar(G(side * (ha + 0.015), ya - 0.02, za), G(side * (hbb + 0.015), yb - 0.02, zb), 0.05, 0.05, rail)
	return tops


def deck_at(tops, z):
	"""(demi-largeur, hauteur) du pont à z."""
	for i in range(len(tops) - 1):
		za, ha, ya = tops[i]
		zb, hb, yb = tops[i + 1]
		if za <= z <= zb:
			t = (z - za) / max(zb - za, 1e-4)
			return ha + (hb - ha) * t, ya + (yb - ya) * t
	return tops[-1][1], tops[-1][2]


def nav_lights(k, half_beam, y, z, mast_top):
	M = k.M
	k.box((0.06, 0.08, 0.16), (-half_beam, y, z), M["port"], b=k.lb)
	k.box((0.06, 0.08, 0.16), (half_beam, y, z), M["starboard"], b=k.lb)
	k.cyl_y(0.05, 0.05, 0.1, (mast_top[0], mast_top[1] - 0.05, mast_top[2]), M["lamp"], seg=8, b=k.lb)


def cleat(k, x, y, z):
	M = k.M
	k.box((0.04, 0.04, 0.05), (x, y + 0.02, z), M["steel"])
	k.box((0.04, 0.025, 0.18), (x, y + 0.05, z), M["steel"])


def railing(k, pts, h, m=None):
	"""Filière en inox : montants et main courante le long de pts (x, y, z)."""
	m = m or k.M["steel"]
	for i, p in enumerate(pts):
		k.tube(p, (p[0], p[1] + h, p[2]), 0.025, m, seg=4)
		if i:
			q = pts[i - 1]
			k.tube((q[0], q[1] + h, q[2]), (p[0], p[1] + h, p[2]), 0.03, m, seg=4)


# --- Jet-ski (Delfín 900) --------------------------------------------------------

def jetski(k):
	M, d = k.M, k.d
	gc = d["ground_clearance"]
	hb = d["body_size"][0] * 0.5
	l = d["body_size"][2] * 0.5
	dk = gc + d["body_size"][1]
	tops = hull(k, [[-l, 0.05, 0.12, gc + 0.38, dk - 0.05], [-l * 0.55, hb * 0.55, hb * 0.85, gc + 0.04, dk],
			[l * 0.2, hb * 0.75, hb, gc, dk - 0.1], [l, hb * 0.72, hb * 0.95, gc + 0.02, dk - 0.14]],
			M["white"], M["dark"], M["deck_grey"], M["paint"])
	# Capot bombé devant le guidon, prise d'air et liserés.
	k.blob((hb * 0.55, 0.2, l * 0.42), (0, dk + 0.02, -l * 0.48), M["paint"], seg=12, rings=6)
	k.box((0.3, 0.05, 0.2), (0, dk + 0.2, -l * 0.62), M["dark"], rx=0.25)
	for side in (-1, 1):
		k.box((0.04, 0.03, l * 0.6), (side * hb * 0.32, dk + 0.18, -l * 0.5), M["white"], rx=0.08)
		k.box((0.18, 0.02, l * 0.75), (side * hb * 0.68, dk - 0.06, l * 0.2), M["rubber"])
	# Selle à deux étages et dosseret, poignée du passager.
	k.box((0.44, 0.12, 1.15), (0, dk + 0.1, l * 0.3), M["seat"])
	k.box((0.38, 0.06, 1.05), (0, dk + 0.18, l * 0.3), M["seat"])
	k.box((0.4, 0.04, 0.012), (0, dk + 0.2, l * 0.2), M["paint"])
	k.box((0.48, 0.12, 0.3), (0, dk + 0.06, l * 0.78), M["paint"])
	k.tube((-0.18, dk + 0.22, l * 0.62), (0.18, dk + 0.22, l * 0.62), 0.03, M["steel"], seg=4)
	# Colonne, guidon, poignées, rétroviseurs, compteur.
	k.tube((0, dk + 0.2, -l * 0.3), (0, dk + 0.48, -l * 0.18), 0.08, M["dark"])
	k.box((0.2, 0.1, 0.12), (0, dk + 0.46, -l * 0.2), M["paint"])
	k.grips(dk + 0.5, -l * 0.17, 0.7, M["dark"])
	k.cyl_y(0.04, 0.04, 0.02, (0, dk + 0.52, -l * 0.22), M["glass"], seg=8, b=k.gb)
	for side in (-1, 1):
		k.mirror((side * 0.18, dk + 0.44, -l * 0.3), side, 0.16, 0.045)
	# Tuyère, plateforme de remontée, échelle, anneau de traction.
	k.cyl_z(0.12, 0.1, 0.25, (0, gc + 0.22, l + 0.18), M["dark"], seg=10)
	k.box((hb * 1.4, 0.04, 0.2), (0, gc + 0.42, l - 0.05), M["rubber"])
	k.box((0.3, 0.02, 0.1), (0, gc + 0.2, l + 0.05), M["steel"])
	k.cyl_z(0.03, 0.03, 0.03, (0, dk - 0.05, -l * 0.98 + 0.03), M["steel"], seg=6)
	k.box((0.22, 0.06, 0.04), (0, dk + 0.16, -l * 0.86), M["head"], b=k.lb)


# --- Hors-bord « cigarette » (Cigarro Veloz, vedette de la police) --------------

def cigarette(k, police=False):
	M, d = k.M, k.d
	gc = d["ground_clearance"]
	hb = d["body_size"][0] * 0.5
	l = d["body_size"][2] * 0.5
	dk = gc + d["body_size"][1]
	c0, c1 = -0.3, l * 0.62
	top = M["white"] if police else M["paint"]
	stripe = M["accent"] if police else M["white"]
	tops = hull(k, [[-l, 0.04, 0.1, dk - 0.35, dk + 0.08], [-l * 0.55, hb * 0.4, hb * 0.86, gc + 0.12, dk + 0.03],
			[0.0, hb * 0.68, hb, gc, dk], [l, hb * 0.68, hb * 0.96, gc, dk - 0.05]],
			top, M["dark"], top, stripe, deck_gap=(c0, c1), rail=M["steel"])
	# Bandes de course sur le pont avant (en flèche).
	for i, (x, m) in enumerate(((-0.25, M["white"]), (0.25, M["navy"]))):
		for j in range(6):
			za = -l * 0.9 + j * (l * 0.9 - 0.4) / 6
			zb = za + (l * 0.9 - 0.4) / 6
			ha, ya = deck_at(tops, za)
			hbb, yb = deck_at(tops, zb)
			k.deck.quad(G(x - 0.12, ya + 0.02, za), G(x - 0.12, yb + 0.02, zb), G(x + 0.12, yb + 0.02, zb), G(x + 0.12, ya + 0.02, za), M["accent"] if police and i == 1 else m)
	# Cockpit creusé : plancher, parois capitonnées, baquets, banquette, tableau.
	k.box((hb * 1.7, 0.05, c1 - c0), (0, dk - 0.42, (c0 + c1) * 0.5), M["deck_grey"])
	for side in (-1, 1):
		h0, y0 = deck_at(tops, c0)
		h1, y1 = deck_at(tops, c1)
		w = min(h0, h1) - 0.05
		k.box((0.1, 0.44, c1 - c0), (side * w, dk - 0.2, (c0 + c1) * 0.5), M["cushion"])
		k.box((0.16, 0.05, c1 - c0 + 0.1), (side * (w + 0.02), dk + 0.02, (c0 + c1) * 0.5), M["teak"] if not police else M["deck_grey"])
		k.box((0.55, 0.3, 0.55), (side * 0.5, dk - 0.25, 0.45), M["cushion"])
		k.box((0.55, 0.5, 0.12), (side * 0.5, dk + 0.0, 0.75), M["cushion"], rx=0.1)
		k.box((0.06, 0.25, 0.5), (side * 0.75, dk - 0.05, 0.45), M["cushion"])
		for j in range(3):
			k.box((0.5, 0.008, 0.012), (side * 0.5, dk - 0.095, 0.3 + j * 0.15), M["white"])
	k.box((hb * 1.5, 0.35, 0.6), (0, dk - 0.22, c1 - 0.4), M["cushion"])
	k.box((hb * 1.5, 0.45, 0.12), (0, dk - 0.0, c1 - 0.05), M["cushion"], rx=0.15)
	k.box((hb * 1.6, 0.25, 0.3), (0, dk - 0.05, c0 + 0.05), M["dark"])
	# Volant, cadrans, manettes de gaz.
	wheel = (-0.5, dk + 0.15, c0 + 0.25)
	k.tube((-0.5, dk + 0.02, c0 + 0.12), wheel, 0.035, M["steel"])
	k.b.cyl(0.15, 0.15, 0.025, G(*wheel), M["dark"], seg=12, axis="Z", rot=Matrix.Rotation(math.pi * 0.5 - 0.7, 4, "X"))
	for x in (-0.25, -0.12, 0.0, 0.12):
		k.cyl_z(0.04, 0.04, 0.012, (x, dk + 0.06, c0 + 0.19), M["glass"], seg=8, b=k.gb)
	for x in (-0.15, -0.08):
		k.tube((x + 0.3, dk + 0.08, c0 + 0.25), (x + 0.3, dk + 0.22, c0 + 0.3), 0.03, M["steel"], seg=4)
	# Pare-brise bas, enveloppant, cadre inox.
	k.box((hb * 1.7, 0.4, 0.03), (0, dk + 0.17, c0 - 0.1), M["glass"], rx=-0.9, b=k.gb)
	for side in (-1, 1):
		k.box((0.35, 0.3, 0.03), (side * hb * 0.82, dk + 0.13, c0 + 0.02), M["glass"], rx=-0.6, ry=side * 1.0, b=k.gb)
	k.tube((-hb * 0.85, dk + 0.33, c0 - 0.0), (hb * 0.85, dk + 0.33, c0 - 0.0), 0.025, M["steel"], seg=4)
	# Capot moteur à l'arrière, ouïes, prises d'air, embases et hélices.
	hl, yl = deck_at(tops, c1)
	k.box((hb * 1.5, 0.12, l - c1 - 0.15), (0, dk + 0.03, (c1 + l) * 0.5), M["navy"] if police else M["dark"])
	for j in range(4):
		k.box((hb * 1.1, 0.02, 0.06), (0, dk + 0.1, c1 + 0.25 + j * 0.22), M["dark"] if police else M["steel"])
	for side in (-1, 1):
		k.box((0.16, 0.14, 0.4), (side * hb * 0.55, dk + 0.14, c1 + 0.5), M["steel"], rx=0.2)
		k.box((0.18, 0.55, 0.3), (side * 0.5, gc + 0.1, l + 0.15), M["dark"])
		k.box((0.06, 0.25, 0.25), (side * 0.5, gc - 0.12, l + 0.2), M["dark"])
		k.cyl_z(0.05, 0.05, 0.08, (side * 0.5, gc - 0.15, l + 0.38), M["steel"], seg=8)
		for j in range(3):
			a = j * 2.0 * math.pi / 3
			k.box((0.03, 0.16, 0.05), (side * 0.5 + math.cos(a) * 0.07, gc - 0.15 + math.sin(a) * 0.07, l + 0.36), M["steel"], rz=a)
	# Taquets, anneau d'étrave, nom de l'engin en bande.
	for side in (-1, 1):
		h, y = deck_at(tops, -l * 0.7)
		cleat(k, side * h * 0.7, y, -l * 0.7)
		h, y = deck_at(tops, l * 0.9)
		cleat(k, side * h * 0.75, y, l * 0.9)
	if police:
		# Arceau (le gyrophare est posé dessus), projecteur, antenne, défenses.
		topy = dk + ARCH_HEIGHT
		for side in (-1, 1):
			k.tube((side * hb * 0.8, dk - 0.05, ARCH_Z + 0.3), (side * hb * 0.8, topy, ARCH_Z), 0.08, M["steel"])
			k.tube((side * hb * 0.8, dk + 0.4, ARCH_Z + 0.2), (side * hb * 0.6, dk + 0.02, ARCH_Z + 0.75), 0.05, M["steel"])
		k.box((hb * 1.6 + 0.14, 0.1, 0.3), (0, topy, ARCH_Z), M["accent"])
		k.cyl_z(0.08, 0.1, 0.14, (hb * 0.55, topy + 0.12, ARCH_Z - 0.05), M["dark"], seg=8)
		k.cyl_z(0.085, 0.085, 0.01, (hb * 0.55, topy + 0.12, ARCH_Z - 0.19), M["head"], seg=8, b=k.lb)
		k.tube((-hb * 0.6, topy, ARCH_Z + 0.1), (-hb * 0.62, topy + 1.0, ARCH_Z + 0.15), 0.015, M["dark"], seg=4)
		for z in (-1.5, 0.2, 1.8):
			for side in (-1, 1):
				h, y = deck_at(tops, z)
				k.cyl_y(0.07, 0.07, 0.45, (side * (h + 0.07), y - 0.6, z), M["orange"], seg=8)
	nav_lights(k, hb * 0.86, dk + 0.05, -l * 0.45, (0, dk + 0.6, c0 - 0.2))
	k.tube((0, dk + 0.3, c0 - 0.2), (0, dk + 0.55, c0 - 0.2), 0.03, M["steel"], seg=4)


# --- Bateau de pêche (Pescadora) -------------------------------------------------

def fishing(k):
	M, d = k.M, k.d
	gc = d["ground_clearance"]
	hb = d["body_size"][0] * 0.5
	l = d["body_size"][2] * 0.5
	dk = gc + d["body_size"][1]
	cx, cy, cz_ = d["cabin_size"]
	cz = d["cabin_offset_z"]
	tops = hull(k, [[-l, 0.08, hb * 0.3, 0.1, dk + 0.65], [-l * 0.55, hb * 0.55, hb * 0.9, gc + 0.15, dk + 0.25],
			[l * 0.2, hb * 0.7, hb, gc, dk], [l, hb * 0.6, hb * 0.92, gc + 0.25, dk + 0.05]],
			M["paint"], M["antifouling"], M["teak"], M["white"])
	# Lattes du pont.
	for j in range(-3, 4):
		k.box((0.012, 0.004, l * 1.5), (j * 0.38, dk + 0.012, l * 0.2), M["teak_dark"])
	# Pavois : lisse et chandeliers, sabords de dégagement.
	for side in (-1, 1):
		pts = []
		for j in range(7):
			z = -l * 0.5 + j * (l * 1.45) / 6
			h, y = deck_at(tops, z)
			pts.append((side * h * 0.94, max(y, dk) + 0.0, z))
		for i, p in enumerate(pts):
			k.box((0.06, 0.45, 0.06), (p[0], p[1] + 0.22, p[2]), M["white"])
			if i:
				q = pts[i - 1]
				k.b.bar(G(q[0], q[1] + 0.45, q[2]), G(p[0], p[1] + 0.45, p[2]), 0.09, 0.06, M["white"])
				k.b.bar(G(q[0], q[1] + 0.12, q[2]), G(p[0], p[1] + 0.12, p[2]), 0.03, 0.2, M["paint"])
	# Pneus de défense le long des flancs.
	for z in (-1.8, -0.4, 1.0, 2.4):
		for side in (-1, 1):
			h, y = deck_at(tops, z)
			k.b.cyl(0.2, 0.2, 0.16, G(side * (h + 0.06), y - 0.45, z), M["rubber"], seg=8, axis="X")
	# Timonerie : murs, vitres, porte, toit débordant, mât et feux.
	k.box((cx, cy * 0.55, cz_), (0, dk + cy * 0.275, cz), M["white"])
	k.box((cx, cy * 0.12, cz_), (0, dk + cy * 0.94, cz), M["white"])
	for x in (-cx * 0.5 + 0.04, cx * 0.5 - 0.04):
		for z in (cz - cz_ * 0.5 + 0.04, cz + cz_ * 0.5 - 0.04):
			k.box((0.08, cy * 0.33, 0.08), (x, dk + cy * 0.715, z), M["white"])
	k.box((cx + 0.02, cy * 0.33, cz_ + 0.02), (0, dk + cy * 0.715, cz), M["glass"], b=k.gb)
	k.box((0.6, cy * 0.5, 0.03), (0.3, dk + cy * 0.3, cz + cz_ * 0.5 + 0.01), M["paint"])
	k.box((0.04, 0.04, 0.02), (0.08, dk + cy * 0.3, cz + cz_ * 0.5 + 0.03), M["steel"])
	k.box((cx + 0.3, 0.08, cz_ + 0.4), (0, dk + cy + 0.04, cz), M["paint"])
	k.box((cx + 0.34, 0.06, 0.06), (0, dk + cy + 0.0, cz - cz_ * 0.5 - 0.2), M["white"])
	# Bouée couronne sur la timonerie, essuie-glace, klaxon.
	k.b.cyl(0.2, 0.2, 0.06, G(-cx * 0.5 - 0.03, dk + cy * 0.3, cz), M["orange"], seg=10, axis="X")
	mast = (0, dk + cy, cz + 0.3)
	k.cyl_y(0.05, 0.04, 2.2, mast, M["steel"], seg=6)
	k.tube((-0.45, mast[1] + 1.6, mast[2]), (0.45, mast[1] + 1.6, mast[2]), 0.05, M["steel"], seg=4)
	k.box((0.5, 0.06, 0.12), (0, mast[1] + 1.9, mast[2]), M["dark"])
	k.cyl_y(0.06, 0.06, 0.1, (0.35, mast[1] + 0.05, mast[2] + 0.3), M["dark"], seg=8)
	# Gréement du mât vers la proue et la poupe.
	k.tube((0, mast[1] + 2.0, mast[2]), (0, dk + 0.6, -l + 0.4), 0.012, M["rope"], seg=4)
	# Portique arrière et enrouleur de filet, poulies, câbles.
	gantry = l * 0.8
	for side in (-1, 1):
		k.tube((side * hb * 0.8, dk, gantry), (side * hb * 0.55, dk + 2.6, gantry + 0.3), 0.14, M["rust"])
	k.tube((-hb * 0.6, dk + 2.55, gantry + 0.3), (hb * 0.6, dk + 2.55, gantry + 0.3), 0.14, M["rust"])
	k.cyl_x(0.12, 0.12, 0.1, (0, dk + 2.42, gantry + 0.35), M["steel"], seg=8)
	k.tube((0, dk + 2.42, gantry + 0.35), (0, dk + 0.9, l * 0.45), 0.015, M["steel"], seg=4)
	k.cyl_x(0.5, 0.5, hb * 1.1, (0, dk + 0.55, l * 0.45), M["net"], seg=12)
	for side in (-1, 1):
		k.cyl_x(0.56, 0.56, 0.05, (side * hb * 0.57, dk + 0.55, l * 0.45), M["rust"], seg=12)
		k.box((0.06, 0.6, 0.1), (side * hb * 0.6, dk + 0.28, l * 0.45), M["rust"])
	# Flotteurs du filet, caisses à poisson, casier.
	for j in range(4):
		bz = -0.6 + j * (l * 0.6 + 0.6) / 3
		k.box((0.28, 0.28, 0.28), ((1.0 if j % 2 == 0 else -1.0) * (hb * 0.93), dk + 0.2, bz), M["orange"])
	for j in range(3):
		k.box((0.5, 0.22, 0.35), (-0.3 + j * 0.05, dk + 0.11 + j * 0.22, l * 0.1), M["white"] if j % 2 else M["blue"])
	k.box((0.6, 0.4, 0.6), (0.7, dk + 0.2, l * 0.15), M["rope"])
	nav_lights(k, cx * 0.5 + 0.03, dk + cy * 0.8, cz - cz_ * 0.3, (mast[0], mast[1] + 2.25, mast[2]))
	k.box((0.3, 0.12, 0.06), (0, dk + cy * 0.95, cz - cz_ * 0.5 - 0.03), M["lamp"], b=k.lb)
	# Siège du patron dans la timonerie, barre.
	s = (-0.45, dk + 0.5, cz + 0.4)
	k.box((0.45, 0.08, 0.45), (s[0], s[1] - 0.04, s[2]), M["seat"])
	k.tube((s[0], dk, s[2]), (s[0], s[1] - 0.08, s[2]), 0.06, M["steel"])
	k.b.cyl(0.22, 0.22, 0.03, G(s[0], s[1] + 0.35, s[2] - 0.55), M["teak"], seg=12, axis="Z", rot=Matrix.Rotation(math.pi * 0.5 - 0.3, 4, "X"))


# --- Vedette « Bling Bling » -----------------------------------------------------

def cruiser(k):
	M, d = k.M, k.d
	gc = d["ground_clearance"]
	hb = d["body_size"][0] * 0.5
	l = d["body_size"][2] * 0.5
	dk = gc + d["body_size"][1]
	cx, cy, cz_ = d["cabin_size"]
	cz = d["cabin_offset_z"]
	tops = hull(k, [[-l, 0.06, hb * 0.2, dk - 0.6, dk + 0.25], [-l * 0.5, hb * 0.5, hb * 0.88, gc + 0.1, dk + 0.08],
			[l * 0.2, hb * 0.72, hb, gc, dk], [l, hb * 0.7, hb * 0.97, gc + 0.05, dk - 0.02]],
			M["white"], M["navy"], M["teak"], M["paint"], rail=M["steel"])
	for j in range(-4, 5):
		k.box((0.01, 0.004, l * 1.7), (j * 0.32, dk + 0.012, 0.0), M["teak_dark"])
	# Hublots allongés dans la coque.
	for side in (-1, 1):
		for z in (-2.4, -1.6, -0.8):
			h, y = deck_at(tops, z)
			k.box((0.02, 0.12, 0.5), (side * (h - 0.06), y - 0.35, z), M["glass"], b=k.gb)
	# Cabine aux angles arrondis, vitres teintées, pare-brise incliné.
	k.box((cx, cy * 0.5, cz_), (0, dk + cy * 0.25, cz), M["white"])
	k.box((cx - 0.1, cy * 0.15, cz_ - 0.1), (0, dk + cy * 0.92, cz), M["white"])
	k.box((cx + 0.02, cy * 0.4, cz_ * 0.88), (0, dk + cy * 0.65, cz), M["glass"], b=k.gb)
	k.box((cx * 0.9, 0.5, 0.04), (0, dk + cy * 0.8, cz - cz_ * 0.5 - 0.1), M["glass"], rx=-0.6, b=k.gb)
	k.box((cx + 0.04, 0.05, cz_ + 0.02), (0, dk + cy * 0.45, cz), M["paint"])
	# Pont avant : bain de soleil, guindeau, ancre, balcon en inox.
	k.box((1.6, 0.14, 1.4), (0, dk + 0.08, -2.5), M["cushion"])
	k.box((1.6, 0.08, 0.3), (0, dk + 0.18, -1.95), M["cushion"], rx=0.25)
	k.box((0.25, 0.15, 0.3), (0, dk + 0.08, -l + 0.9), M["steel"])
	k.box((0.08, 0.25, 0.08), (0, dk - 0.05, -l + 0.15), M["steel"])
	for side in (-1, 1):
		pts = []
		for z in (-l + 0.4, -l + 1.2, -l + 2.2, cz - cz_ * 0.5):
			h, y = deck_at(tops, z)
			pts.append((side * (h - 0.06), y, z))
		railing(k, pts, 0.6)
		cleat(k, side * (deck_at(tops, -l + 1.0)[0] - 0.15), deck_at(tops, -l + 1.0)[1], -l + 1.0)
		cleat(k, side * (deck_at(tops, l - 0.4)[0] - 0.15), deck_at(tops, l - 0.4)[1], l - 0.4)
	# Fly-bridge : console, sièges du pilote, toit sur montants, radar.
	top = dk + cy
	helm = cz + 1.1
	k.box((cx - 0.2, 0.5, 0.35), (0, top + 0.25, helm - 0.8), M["white"])
	k.box((cx - 0.3, 0.05, 0.4), (0, top + 0.6, helm - 1.0), M["dark"], rx=-0.5)
	for x in (-0.6, -0.4):
		k.cyl_z(0.05, 0.05, 0.01, (x, top + 0.62, helm - 0.82), M["glass"], seg=8, b=k.gb)
	wheel = (-0.5, top + 0.65, helm - 0.55)
	k.b.cyl(0.18, 0.18, 0.025, G(*wheel), M["steel"], seg=12, axis="Z", rot=Matrix.Rotation(math.pi * 0.5 - 0.6, 4, "X"))
	for side in (-1, 1):
		k.box((0.6, 0.3, 0.55), (side * 0.5, top + 0.2, helm), M["cushion"])
		k.box((0.6, 0.45, 0.12), (side * 0.5, top + 0.55, helm + 0.3), M["cushion"], rx=0.15)
		for z in (helm + 0.6, helm - 0.9):
			k.tube((side * (cx * 0.5 - 0.1), top, z), (side * (cx * 0.5 - 0.1), top + 1.45, z), 0.06, M["steel"], seg=6)
		k.tube((side * (cx * 0.5), top + 0.5, helm - 1.2), (side * (cx * 0.5), top + 0.5, helm + 0.9), 0.04, M["steel"], seg=4)
	k.box((cx - 0.1, 0.07, 1.8), (0, top + 1.48, helm - 0.15), M["white"])
	k.box((cx + 0.02, 0.04, 1.84), (0, top + 1.44, helm - 0.15), M["paint"])
	k.box((0.6, 0.08, 0.18), (0, top + 1.62, helm - 0.3), M["white"])
	k.cyl_y(0.03, 0.03, 0.12, (0, top + 1.52, helm - 0.3), M["steel"], seg=6)
	k.tube((0.3, top + 1.5, helm + 0.4), (0.32, top + 2.4, helm + 0.45), 0.015, M["white"], seg=4)
	# Escalier du fly (côté tribord), cockpit arrière, plateforme de bain, échelle.
	for j in range(5):
		k.box((0.5, 0.04, 0.2), (cx * 0.5 - 0.3, dk + 0.25 + j * 0.25, cz + cz_ * 0.5 + 0.15 + j * 0.15), M["teak"])
	k.box((hb * 1.6, 0.4, 0.5), (0, dk + 0.2, l - 0.6), M["cushion"])
	for side in (-1, 1):
		k.box((0.45, 0.4, 1.4), (side * (hb * 0.8 - 0.2), dk + 0.2, l - 1.4), M["cushion"])
	k.box((0.9, 0.06, 0.7), (0, dk + 0.38, l - 1.6), M["teak"])
	k.box((hb * 1.7, 0.12, 0.8), (0, 0.3, l + 0.35), M["teak"])
	for j in range(6):
		k.box((hb * 1.7, 0.01, 0.012), (0, 0.365, l + 0.02 + j * 0.13), M["teak_dark"])
	for j in range(3):
		k.tube((0.7, 0.36 - j * 0.2, l + 0.72), (0.9, 0.36 - j * 0.2, l + 0.72), 0.025, M["steel"], seg=4)
	k.tube((0.7, 0.36, l + 0.72), (0.7, -0.1, l + 0.72), 0.025, M["steel"], seg=4)
	k.tube((0.9, 0.36, l + 0.72), (0.9, -0.1, l + 0.72), 0.025, M["steel"], seg=4)
	nav_lights(k, hb * 0.9, dk + 0.1, -l * 0.35, (0, top + 1.6, helm - 0.15))
	k.box((cx + 0.04, 0.06, cz_ * 0.6), (0, dk + 0.05, cz), M["lamp"], b=k.lb)
	# Éclairage sous-marin (bleu) à la poupe.
	for side in (-1, 1):
		k.cyl_z(0.06, 0.06, 0.02, (side * 0.6, -0.15, l + 0.01), mat("lumiere_bleue", (0.2, 0.6, 1.0), True), seg=8, b=k.lb)


class BoatKit(Bike):
	"""Comme Bike (mêmes primitives), sans roues : fiche dans data/boats."""

	def __init__(self, name):
		self.name = name
		self.d = read_tres("../boats/" + name)
		self.M = bike_mats()
		self.b = Builder("Caisse")
		self.lb = Builder("Feux")
		self.gb = Builder("Vitres")
		# Ponts : surfaces ouvertes, gardées dans le sens où elles sont écrites
		# (vers le haut) au lieu d'être réorientées par Blender.
		self.deck = Builder("Pont")

	def finish(self):
		out = Bike.finish(self)
		out.append(finish_open(self.deck))
		return out


def build_boat(name, reset=True):
	if reset:
		reset_scene()
	k = BoatKit(name)
	boat_mats(k)
	style = k.d["body_style"]
	if style == "jetski":
		jetski(k)
	elif style == "cigarette":
		cigarette(k, police=k.d.get("police", False))
	elif style == "fishing":
		fishing(k)
	else:
		cruiser(k)
	return k.finish()


def build_all_boats(export=True):
	out = {}
	os.makedirs(PROJECT + "models/boats", exist_ok=True)
	for name in BOAT_FILES:
		objs = build_boat(name)
		out[name] = tri_count(objs)
		if export:
			export_glb(PROJECT + "models/boats/%s.glb" % name, objs)
	return out


def boat_gallery():
	reset_scene()
	x = 0.0
	for name in BOAT_FILES:
		objs = build_boat(name, reset=False)
		for o in objs:
			o.location.x += x
		x += 4.5
