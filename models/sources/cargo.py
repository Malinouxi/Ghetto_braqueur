# Cargo « Santa Chatarra » (port de Puerto Ghetto), modèle low-poly détaillé.
# exec(open("F:/NEW/Puerto_ghetto/models/sources/lowpoly.py").read()) puis ce fichier.
#
# Mêmes cotes que Docks (SHIP_LENGTH 104, SHIP_BEAM 17, SHIP_DECK 6.6) : origine au
# milieu, à la flottaison ; proue vers +Y (−Z dans Godot). Les conteneurs du pont,
# les noms et les collisions restent dans DocksBuilder : le modèle laisse libres
# les baies (Godot z −30 à 20.6, |x| < 5.1) et l'arrivée de la passerelle (x +7.2,
# Godot z +9, côté quai = +X).

reset_scene()

L = 104.0
HALF = L * 0.5
W = 8.5
DECK = 6.6

ANTIFOULING = mat("coque_bas", (0.42, 0.08, 0.06))
BOOT = mat("coque_ligne", (0.05, 0.05, 0.06))
HULL = mat("coque", (0.07, 0.11, 0.18))
STRIPE = mat("liston", (0.92, 0.92, 0.9))
DECK_M = mat("pont", (0.28, 0.16, 0.11))
DECK_GREEN = mat("pont_vert", (0.16, 0.26, 0.2))
WHITE = mat("blanc", (0.92, 0.92, 0.9))
WHITE_DIRTY = mat("blanc_sale", (0.78, 0.77, 0.72))
STEEL = mat("acier", (0.35, 0.36, 0.37))
DARK = mat("noir", (0.08, 0.08, 0.09))
RUST = mat("rouille", (0.38, 0.18, 0.08))
ORANGE = mat("orange", (0.9, 0.42, 0.05))
FUNNEL = mat("cheminee", (0.9, 0.55, 0.08))
YELLOW = mat("jaune", (0.85, 0.65, 0.08))
RED = mat("rouge", (0.7, 0.08, 0.06))
GLASS = mat("vitre_passerelle", (0.12, 0.18, 0.22))
LAMP = mat("lumiere_hublot", (1.0, 0.85, 0.55), True)
RED_LAMP = mat("lumiere_rouge", (1.0, 0.15, 0.1), True)
GREEN_LAMP = mat("lumiere_verte", (0.1, 1.0, 0.3), True)


def gy(z_godot):
	"""Position le long du navire : z de Godot → y de Blender."""
	return -z_godot


# --- Coque ---------------------------------------------------------------------------
# Couples de la poupe (y −52) à la proue (y +52) : (y, demi-largeur au pont,
# rapport fond/pont, z de la quille, évasement à la flottaison, tonture).
STATIONS = [
	(-HALF, 7.0, 0.0, 1.9, 0.02, 0.5),
	(-HALF + 2.5, 7.8, 0.35, -0.6, 0.02, 0.35),
	(-HALF + 7.0, 8.3, 0.65, -3.0, 0.0, 0.2),
	(-HALF + 14.0, W, 0.9, -4.0, 0.0, 0.05),
	(-10.0, W, 0.95, -4.0, 0.0, 0.0),
	(HALF - 22.0, W, 0.92, -4.0, 0.0, 0.0),
	(HALF - 14.0, W * 0.88, 0.62, -4.0, 0.06, 0.25),
	(HALF - 7.0, W * 0.64, 0.3, -4.0, 0.14, 0.7),
	(HALF - 3.0, W * 0.36, 0.12, -3.6, 0.22, 1.1),
	(HALF - 0.6, W * 0.08, 0.04, -2.2, 0.3, 1.4),
	(HALF, 0.15, 0.02, 0.8, 0.0, 1.5),
]
# Niveaux : quille, bouchain bas, bouchain haut, flottaison, ligne noire, liston, pont.
Z_LEVELS = (None, 0.6, 1.6, 0.8, 1.7, -0.9, 0.0)


def section(st):
	y, wd, ratio, zb, flare, sheer = st
	deck = DECK + sheer
	wl = 1.0 - flare
	zs = [zb, zb + 0.6, zb + 1.6, 0.8, 1.7, deck - 0.9, deck]
	fs = [ratio, ratio + (1.0 - ratio) * 0.62, ratio + (1.0 - ratio) * 0.9, wl, wl + (1.0 - wl) * 0.12, 1.0, 1.0]
	# Niveaux strictement croissants (poupe relevée : la quille passe au-dessus de l'eau).
	for i in range(1, len(zs)):
		zs[i] = max(zs[i], zs[i - 1] + 0.08)
		fs[i] = max(fs[i], fs[i - 1] if zs[i - 1] > 0.8 else 0.0)
	right = [(wd * f, y, z) for f, z in zip(fs, zs)]
	left = [(-p[0], p[1], p[2]) for p in reversed(right)]
	return left + [(0.0, y, zb - 0.01)] + right


def hull_mat(ri, pi, ctr):
	z = ctr.z
	if z < 0.8:
		return ANTIFOULING
	if z < 1.7:
		return BOOT
	if pi == 6 or pi == 7:  # bas de coque au milieu (quille)
		return ANTIFOULING
	return HULL


hull = Builder("Coque")
rings = [section(s) for s in STATIONS]
hull.loft(rings, hull_mat)
# Liston blanc : la bande juste sous le pont, posée un poil dehors.
for r in range(len(rings) - 1):
	for side in (0, 1):
		a, b = rings[r], rings[r + 1]
		ia, ib = (1, 0) if side == 0 else (len(a) - 2, len(a) - 1)
		pa0, pa1, pb0, pb1 = Vector(a[ia]), Vector(a[ib]), Vector(b[ia]), Vector(b[ib])
		mid_a = pa0.lerp(pa1, 0.55)
		mid_b = pb0.lerp(pb1, 0.55)
		top_a = pa0.lerp(pa1, 0.8)
		top_b = pb0.lerp(pb1, 0.8)
		out = Vector((0.04 if side else -0.04, 0, 0))
		hull.quad(mid_a + out, mid_b + out, top_b + out, top_a + out, STRIPE) if side else \
			hull.quad(mid_a + out, top_a + out, top_b + out, mid_b + out, STRIPE)
# Tableau arrière (poupe plate) et pont.
stern = rings[0]
hull.face(stern, RUST)
deck_pts_r = [Vector(r[-1]) for r in rings]
deck_pts_l = [Vector(r[0]) for r in rings]
for i in range(len(rings) - 1):
	hull.quad(deck_pts_l[i], deck_pts_r[i], deck_pts_r[i + 1], deck_pts_l[i + 1],
			DECK_GREEN if deck_pts_r[i].z > DECK + 0.3 else DECK_M)
# Bulbe d'étrave.
hull.sphere(1.6, (0, HALF - 1.2, -2.6), ANTIFOULING, seg=10, rings=6, scale=(1.0, 2.4, 0.9))
# Gouvernail et hélice.
hull.box((0.5, 3.6, 4.4), (0, -HALF + 1.2, -1.9), ANTIFOULING)
BRONZE = mat("bronze", (0.55, 0.38, 0.12))
HUB = Vector((0, -HALF + 4.4, -2.4))
for i in range(4):
	a = math.pi * 0.5 * i + 0.4
	hull.box((0.7, 0.15, 1.5), (0, 0, 0.85), BRONZE, mtx=Matrix.Translation(HUB) @ Matrix.Rotation(a, 4, "Y") @ Matrix.Rotation(0.5, 4, "Z"))
hull.cyl(0.45, 0.3, 1.2, (0, -HALF + 3.8, -2.4), mat("bronze", (0.55, 0.38, 0.12)), seg=8, axis="Y")
# Marques de tirant d'eau (chiffres blancs) à la proue et à la poupe.
for yy in (HALF - 4.5, -HALF + 5.0):
	for side in (-1, 1):
		for k in range(5):
			z = -0.6 + k * 0.5
			x = side * (section_w := (W * (0.5 if yy > 0 else 0.84)) + 0.02)
			hull.box((0.04, 0.35, 0.18), (x, yy, z), WHITE)
# Écubiers (trous des ancres) et ancres.
for side in (-1, 1):
	x = side * W * 0.62
	hull.cyl(0.55, 0.55, 0.3, (x + side * 0.05, HALF - 6.0, 4.6), DARK, seg=10, axis="X")
	hull.box((0.18, 0.3, 1.8), (x + side * 0.22, HALF - 6.0, 3.6), DARK)
	hull.box((0.18, 1.6, 0.3), (x + side * 0.22, HALF - 6.0, 2.8), DARK)
	for dy in (-0.75, 0.75):
		hull.box((0.18, 0.35, 0.5), (x + side * 0.22, HALF - 6.0 + dy, 3.05), DARK)
ship_objs = [hull.finish()]

# --- Pavois, garde-corps et équipements du pont ---------------------------------------
dk = Builder("Pont")
# Pavois (muret) à l'avant sur les 22 derniers mètres, garde-corps ailleurs.
for r in range(len(rings) - 1):
	for side in (0, -1):
		a = Vector(rings[r][side])
		b = Vector(rings[r + 1][side])
		if a.y >= HALF - 22.5:
			up = Vector((0, 0, 1.3))
			inner = Vector((0.18 if side == 0 else -0.18, 0, 0))
			dk.quad(a, b, b + up, a + up, HULL)
			dk.quad(b + inner, a + inner, a + up + inner, b + up + inner, WHITE_DIRTY)
			dk.quad(a + up, b + up, b + up + inner, a + up + inner, WHITE)
# Garde-corps : poteaux tous les 1,6 m, deux lisses, ouverture pour la passerelle.
GANG_Y = gy(9.0)
for side in (-1, 1):
	y = -HALF + 3.0
	prev = None
	while y < HALF - 22.0:
		x = side * (W - 0.15)
		gap = side > 0 and abs(y - GANG_Y) < 1.6
		if not gap:
			dk.box((0.06, 0.06, 1.1), (x, y, DECK + 0.55), WHITE)
			if prev is not None:
				for h in (0.55, 1.1):
					dk.bar((x, prev, DECK + h), (x, y, DECK + h), 0.05, 0.05, WHITE)
			prev = y
		else:
			prev = None
		y += 1.6
# Rambarde de la poupe.
for x in [i * 1.4 - 6.3 for i in range(10)]:
	dk.box((0.06, 0.06, 1.1), (x, -HALF + 0.6, DECK + 0.55 + 0.5), WHITE)
dk.bar((-6.5, -HALF + 0.6, DECK + 1.6), (6.5, -HALF + 0.6, DECK + 1.6), 0.06, 0.06, WHITE)
# Bittes d'amarrage (paires) et chaumards.
for yy in (HALF - 9.0, HALF - 16.0, -HALF + 4.0, -HALF + 10.0, gy(-28.0), gy(24.0)):
	for side in (-1, 1):
		x = side * (W - 1.1) * (0.6 if yy > HALF - 10 else 1.0)
		dk.box((0.9, 1.6, 0.25), (x, yy, DECK + 0.12), STEEL)
		for dy in (-0.45, 0.45):
			dk.cyl(0.2, 0.2, 0.75, (x, yy + dy, DECK + 0.2), DARK, seg=8)
			dk.cyl(0.28, 0.28, 0.08, (x, yy + dy, DECK + 0.95), DARK, seg=8)
# Guindeaux (treuils des ancres) sur le gaillard, chaînes vers les écubiers.
for side in (-1, 1):
	x = side * 2.4
	base_z = DECK + 1.25
	dk.box((1.6, 2.0, 0.9), (x, HALF - 9.5, base_z + 0.45), mat("vert_treuil", (0.12, 0.35, 0.2)))
	dk.cyl(0.65, 0.65, 0.6, (x - side * 0.2, HALF - 9.5, base_z + 1.1), DARK, seg=10, axis="X")
	dk.bar((x, HALF - 8.5, base_z + 0.2), (side * W * 0.62, HALF - 6.0, base_z + 0.05), 0.25, 0.12, DARK)
# Mât de misaine : poteau, nid de pie, feu blanc, antennes.
mast = Vector((0, HALF - 8.0, DECK + 1.3))
dk.cyl(0.3, 0.18, 11.0, mast, WHITE, seg=8)
dk.box((1.6, 1.6, 0.15), mast + Vector((0, 0, 8.0)), WHITE)
for dx in (-0.75, 0.75):
	dk.bar(mast + Vector((dx, -0.75, 8.6)), mast + Vector((dx, 0.75, 8.6)), 0.05, 0.05, WHITE)
	dk.bar(mast + Vector((-0.75, dx, 8.6)), mast + Vector((0.75, dx, 8.6)), 0.05, 0.05, WHITE)
dk.box((2.8, 0.2, 0.2), mast + Vector((0, 0, 9.6)), WHITE)
dk.box((0.35, 0.35, 0.35), mast + Vector((0, 0, 11.2)), LAMP)
dk.box((0.25, 0.25, 0.25), mast + Vector((1.3, 0, 9.85)), RED_LAMP)
dk.box((0.25, 0.25, 0.25), mast + Vector((-1.3, 0, 9.85)), GREEN_LAMP)
# Ponts de saisissage entre les baies de conteneurs (passerelles jaunes à barreaux).
BAYS = [(-30.0, -17.81), (-17.21, -5.02), (-4.42, 7.77), (8.37, 20.56)]
lash_ys = [gy(-30.0) + 0.6] + [gy((BAYS[i][1] + BAYS[i + 1][0]) * 0.5) for i in range(3)] + [gy(20.56) - 0.5]
for ly in lash_ys:
	for x in (-5.4, 5.4):
		dk.box((0.25, 0.25, 2.8), (x, ly, DECK + 1.4), YELLOW)
	dk.box((10.8, 0.3, 0.12), (0, ly, DECK + 2.8), YELLOW)
	dk.box((10.8, 0.12, 0.08), (0, ly, DECK + 1.4), YELLOW)
# Panneaux de cale (sous les conteneurs) : on ne voit que les bords, en vert.
for z0, z1 in BAYS:
	dk.box((10.8, abs(z1 - z0) - 0.2, 0.12), (0, gy((z0 + z1) * 0.5), DECK + 0.04), DECK_GREEN)
# Coursives latérales : bandes jaunes de sécurité.
for side in (-1, 1):
	dk.box((0.18, 70.0, 0.02), (side * 6.2, gy(-5.0), DECK + 0.02), YELLOW)
# Grue de bord entre les conteneurs et le château (côté mer, la passerelle arrive côté quai).
cr = Vector((-3.0, gy(27.5), DECK))
dk.box((2.2, 2.2, 1.2), cr + Vector((0, 0, 0.6)), YELLOW)
dk.cyl(0.9, 0.8, 6.5, cr + Vector((0, 0, 1.2)), YELLOW, seg=10)
dk.box((2.2, 2.0, 2.0), cr + Vector((0.3, 0, 8.4)), YELLOW)
dk.box((0.06, 1.2, 0.8), cr + Vector((1.43, 0, 8.6)), GLASS)
jib_a = cr + Vector((-0.4, 0, 8.6))
jib_b = cr + Vector((-6.0, 14.0, 12.5))
dk.bar(jib_a, jib_b, 0.7, 0.7, YELLOW)
dk.beam(jib_b, jib_b + Vector((0, 0, -9.0)), 0.06, DARK)
dk.box((0.6, 0.6, 0.5), jib_b + Vector((0, 0, -9.3)), DARK)
dk.beam(cr + Vector((0.3, 0, 9.4)), jib_b + Vector((0, 0, 0.3)), 0.05, DARK)
# Évents et manches à air sur le gaillard.
for x, yy in ((-4.0, HALF - 13.0), (4.0, HALF - 13.0), (-6.0, -HALF + 7.0), (6.0, -HALF + 7.0)):
	z0 = DECK + (1.3 if yy > 0 else 0.0)
	dk.cyl(0.25, 0.25, 1.2, (x, yy, z0), WHITE, seg=8)
	dk.cyl(0.4, 0.4, 0.4, (x, yy + 0.15, z0 + 1.3), WHITE, seg=8, axis="Y")
# Treuils d'amarrage à la poupe.
for side in (-1, 1):
	w0 = Vector((side * 4.0, -HALF + 6.0, DECK))
	dk.box((1.4, 1.2, 0.7), w0 + Vector((0, 0, 0.35)), mat("vert_treuil", (0.12, 0.35, 0.2)))
	dk.cyl(0.45, 0.45, 1.4, w0 + Vector((-0.7, 0, 0.95)), mat("cordage", (0.75, 0.62, 0.35)), seg=10, axis="X")
# Mât de pavillon à la poupe.
fp = Vector((0, -HALF + 1.0, DECK))
dk.cyl(0.06, 0.04, 4.0, fp, WHITE, seg=6)
for i, c in enumerate(((0.75, 0.1, 0.08), (0.95, 0.8, 0.1), (0.75, 0.1, 0.08))):
	m = mat("pavillon_%d" % i, c)
	dk.box((0.02, 1.6, 0.35), fp + Vector((0, -0.85, 3.6 - i * 0.35)), m)
ship_objs.append(dk.finish())

# --- Château (Godot z 34.5 à 43.5 : y Blender −43.5 à −34.5, largeur 14) ---------------
ch = Builder("Chateau")
HZ = gy(39.0)  # centre
HW = 14.0
H_FRONT = HZ + 4.5
LEVEL = 2.6
for lvl in range(4):
	w = HW - (0.0 if lvl < 2 else 0.8)
	depth = 9.0 - (0.0 if lvl < 3 else 1.0)
	z = DECK + lvl * LEVEL
	ch.box((w, depth, LEVEL), (0, HZ - (9.0 - depth) * 0.5, z + LEVEL * 0.5), WHITE)
	# Corniche entre les étages.
	ch.box((w + 0.25, depth + 0.25, 0.12), (0, HZ - (9.0 - depth) * 0.5, z + LEVEL), WHITE_DIRTY)
	# Hublots carrés à l'avant et sur les côtés (lumiere : allumés la nuit).
	front = HZ - (9.0 - depth) * 0.5 + depth * 0.5
	x = -w * 0.5 + 1.2
	while x < w * 0.5 - 1.0:
		ch.box((0.55, 0.06, 0.55), (x, front + 0.02, z + 1.4), LAMP)
		ch.box((0.75, 0.04, 0.75), (x, front + 0.005, z + 1.4), STEEL)
		x += 1.35
	back = HZ - (9.0 - depth) * 0.5 - depth * 0.5
	x = -w * 0.5 + 1.6
	while x < w * 0.5 - 1.2:
		if lvl > 0 or abs(x) > 2.0:
			ch.box((0.55, 0.06, 0.55), (x, back - 0.02, z + 1.4), LAMP)
			ch.box((0.75, 0.04, 0.75), (x, back - 0.005, z + 1.4), STEEL)
		x += 1.8
	for side in (-1, 1):
		yy = HZ - 3.0
		while yy < HZ + 4.0:
			ch.box((0.06, 0.55, 0.55), (side * (w * 0.5 + 0.02), yy, z + 1.4), LAMP)
			ch.box((0.04, 0.75, 0.75), (side * (w * 0.5 + 0.005), yy, z + 1.4), STEEL)
			yy += 2.0
# Passerelle de navigation (pont 18 m × 2.6 × 5, à y Godot 12.3, z −1 : vers l'avant).
BR_Z = DECK + 4 * LEVEL + 0.1
BR_Y = HZ + 1.0
ch.box((18.0, 5.0, 2.6), (0, BR_Y, BR_Z + 1.3), WHITE)
ch.box((18.6, 5.6, 0.2), (0, BR_Y, BR_Z + 2.7), WHITE_DIRTY)
# Vitres inclinées sur l'avant et les ailerons.
ch.box((18.02, 0.08, 1.0), (0, BR_Y + 2.52, BR_Z + 1.6), GLASS)
for side in (-1, 1):
	ch.box((0.08, 4.0, 1.0), (side * 9.02, BR_Y, BR_Z + 1.6), GLASS)
	# Ailerons : plancher en porte-à-faux et garde-corps.
	ch.box((2.0, 3.0, 0.15), (side * 10.0, BR_Y + 0.6, BR_Z), WHITE)
	ch.box((0.08, 3.0, 1.0), (side * 11.0, BR_Y + 0.6, BR_Z + 0.55), WHITE)
	ch.box((2.0, 0.08, 1.0), (side * 10.0, BR_Y + 2.1, BR_Z + 0.55), WHITE)
	# Feux de route : vert à tribord (+X), rouge à bâbord.
	ch.box((0.3, 0.3, 0.3), (side * 10.9, BR_Y + 1.9, BR_Z + 1.2), GREEN_LAMP if side > 0 else RED_LAMP)
# Montants des vitres.
for k in range(9):
	x = -8.0 + k * 2.0
	ch.box((0.12, 0.1, 1.0), (x, BR_Y + 2.55, BR_Z + 1.6), WHITE)
# Escaliers extérieurs (échelles de coupée) sur les flancs du château.
for side in (-1, 1):
	for lvl in range(4):
		z0 = DECK + lvl * LEVEL
		x = side * (HW * 0.5 + 0.55)
		a = Vector((x, HZ + 3.6, z0))
		b = Vector((x, HZ - 0.4, z0 + LEVEL))
		if lvl % 2:
			a, b = Vector((x, HZ - 3.6, z0)), Vector((x, HZ + 0.4, z0 + LEVEL))
		ch.bar(a, b, 0.9, 0.1, STEEL)
		ch.bar(a + Vector((side * 0.45, 0, 1.0)), b + Vector((side * 0.45, 0, 1.0)), 0.05, 0.05, WHITE)
		ch.box((1.0, 1.6, 0.1), (x, (b.y + HZ) * 0.5 if lvl % 2 == 0 else (b.y + HZ) * 0.5, z0 + LEVEL), STEEL)
	# Coursive en porte-à-faux à chaque étage, avec garde-corps.
	for lvl in range(1, 4):
		z0 = DECK + lvl * LEVEL
		ch.box((1.1, 9.0, 0.1), (side * (HW * 0.5 + 0.55), HZ, z0), STEEL)
		ch.bar((side * (HW * 0.5 + 1.05), HZ - 4.5, z0 + 1.0), (side * (HW * 0.5 + 1.05), HZ + 4.5, z0 + 1.0), 0.05, 0.05, WHITE)
		for k in range(7):
			ch.box((0.05, 0.05, 1.0), (side * (HW * 0.5 + 1.05), HZ - 4.5 + k * 1.5, z0 + 0.5), WHITE)
# Portes étanches au pied du château (côté avant).
for x in (-4.5, 4.5):
	ch.box((0.9, 0.08, 1.9), (x, H_FRONT + 0.04, DECK + 0.95), STEEL)
	ch.box((0.1, 0.1, 0.1), (x + 0.3, H_FRONT + 0.1, DECK + 1.0), DARK)
# Canots de sauvetage orange dans leurs bossoirs (sur les flancs, 2e étage).
for side in (-1, 1):
	bz = DECK + 2 * LEVEL + 0.6
	bx = side * (HW * 0.5 + 2.2)
	ch.sphere(1.0, (bx, HZ + 0.5, bz), ORANGE, seg=8, rings=4, scale=(1.1, 3.4, 0.8))
	ch.box((1.6, 4.2, 0.6), (bx, HZ + 0.5, bz + 0.45), WHITE)
	for dy in (-1.8, 1.8):
		ch.bar((side * (HW * 0.5 + 0.2), HZ + 0.5 + dy, bz - 1.2), (side * (HW * 0.5 + 0.2), HZ + 0.5 + dy, bz + 2.0), 0.2, 0.2, STEEL)
		ch.bar((side * (HW * 0.5 + 0.2), HZ + 0.5 + dy, bz + 2.0), (bx, HZ + 0.5 + dy, bz + 2.0), 0.2, 0.2, STEEL)
		ch.beam((bx, HZ + 0.5 + dy, bz + 2.0), (bx, HZ + 0.5 + dy, bz + 0.7), 0.04, DARK)
	# Bouées couronnes sur la rambarde.
	for dy in (-3.0, 3.0):
		ch.cyl(0.35, 0.35, 0.1, (side * (HW * 0.5 + 1.08), HZ + dy, DECK + 3 * LEVEL + 0.6), ORANGE, seg=10, axis="X")
# Cheminée (Godot z 42, y Blender −42 ; 3,4 × 4 × 7, au-dessus du château).
FZ = DECK + 4 * LEVEL
fy = gy(42.0)
for k in range(7):
	t0 = k / 7.0
	t1 = (k + 1) / 7.0
	m = DARK if k >= 5 else (WHITE if k == 3 else FUNNEL)
	ch.cyl(1.9 - t0 * 0.15, 1.9 - t1 * 0.15, 1.0, (0, fy - t0 * 0.6, FZ + k), m, seg=12,
			rot=Matrix.Diagonal((1.0, 1.25, 1.0, 1.0)))
ch.cyl(0.35, 0.35, 1.2, (-0.6, fy - 0.6, FZ + 7.0), DARK, seg=6)
ch.cyl(0.35, 0.35, 1.0, (0.6, fy - 0.6, FZ + 7.0), DARK, seg=6)
# Logo de la compagnie (un « C » doré) des deux côtés.
for side in (-1, 1):
	for k in range(7):
		a = math.radians(50 + k * 40)
		ch.box((0.06, 0.32, 0.32), (side * 1.85, fy - 0.2 + math.cos(a) * 0.7, FZ + 3.5 + math.sin(a) * 0.7), mat("or", (0.9, 0.7, 0.15)))
# Mât radar au-dessus de la passerelle : radars, antennes, feux, corne de brume.
rm = Vector((0, BR_Y - 0.5, BR_Z + 2.8))
ch.box((0.5, 0.5, 3.4), rm + Vector((0, 0, 1.7)), WHITE)
ch.box((5.0, 0.4, 0.3), rm + Vector((0, 0, 2.6)), WHITE)
for dx in (-2.2, 2.2):
	ch.box((0.2, 0.2, 0.6), rm + Vector((dx, 0, 2.95)), STEEL)
	ch.box((2.4, 0.25, 0.18), rm + Vector((dx, 0, 3.35)), DARK)
ch.box((0.35, 0.35, 0.35), rm + Vector((0, 0, 3.6)), LAMP)
for dx, h in ((-1.2, 2.5), (1.2, 2.0), (0.6, 3.0)):
	ch.beam(rm + Vector((dx, 0.2, 2.8)), rm + Vector((dx, 0.2, 2.8 + h)), 0.05, WHITE)
ch.sphere(0.45, rm + Vector((-1.8, 1.2, 0.5)), WHITE, seg=8, rings=4)
ch.sphere(0.45, rm + Vector((1.8, 1.2, 0.5)), WHITE, seg=8, rings=4)
ch.cyl(0.15, 0.3, 0.6, rm + Vector((0.6, 1.0, 0.4)), STEEL, seg=6, axis="Y")
# Projecteurs de pont sous les ailerons, tournés vers les conteneurs.
for side in (-1, 1):
	ch.box((0.4, 0.3, 0.3), (side * 6.5, H_FRONT + 0.2, DECK + 3 * LEVEL + 2.3), LAMP)
ship_objs.append(ch.finish())

# Coulures de rouille sur la coque (bandes verticales, collées au bordé).
rs = Builder("Rouille")
import random
rng = random.Random(7)
for k in range(46):
	yy = rng.uniform(-HALF + 14, HALF - 22)
	side = rng.choice((-1, 1))
	z1 = DECK - rng.uniform(0.9, 1.0)
	z0 = z1 - rng.uniform(0.8, 3.2)
	x = side * (W + 0.03)
	w = rng.uniform(0.12, 0.35)
	rs.box((0.03, w, z1 - z0), (x, yy, (z0 + z1) * 0.5), RUST)
ship_objs.append(rs.finish())

print("triangles :", tri_count(ship_objs))
