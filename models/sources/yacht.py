# « La Dolce Mafia », le yacht du parrain (au mouillage au large de la marina).
# exec(open(".../lowpoly.py").read()) puis ce fichier.
#
# Cotes de Seaside : longueur 48, largeur 9, pont principal à 3,2 m ; origine au
# milieu, à la flottaison, proue vers +Y (−Z dans Godot). L'hélistation (rayon 4,2,
# centre à 18,2 m vers la poupe : y −22,4 à −14), l'échelle de poupe (x +2,25) et
# le nom restent dessinés par SeasideBuilder : le modèle laisse ces places libres.

import random

reset_scene()

L = 48.0
HALF = L * 0.5
W = 4.5
DECK = 3.2

HULL = mat("coque", (0.03, 0.05, 0.12))
BOTTOM = mat("coque_bas", (0.12, 0.04, 0.05))
GOLD = mat("or", (0.85, 0.65, 0.2))
WHITE = mat("blanc", (0.95, 0.95, 0.93))
CREAM = mat("creme", (0.9, 0.86, 0.76))
TEAK = mat("teck", (0.62, 0.42, 0.24))
TEAK_DARK = mat("teck_fonce", (0.45, 0.29, 0.15))
STEEL = mat("inox", (0.62, 0.63, 0.65))
DARK = mat("noir", (0.08, 0.08, 0.09))
SMOKE = mat("vitre_fumee", (0.06, 0.08, 0.12))
POOL = mat("eau_jacuzzi", (0.2, 0.75, 0.8))
RED = mat("rouge", (0.7, 0.06, 0.08))
GREEN = mat("vert", (0.06, 0.45, 0.15))
LAMP = mat("lumiere_doree", (1.0, 0.82, 0.5), True)
BLUE_LAMP = mat("lumiere_bleue", (0.2, 0.6, 1.0), True)
RED_LAMP = mat("lumiere_rouge", (1.0, 0.15, 0.1), True)
GREEN_LAMP = mat("lumiere_verte", (0.1, 1.0, 0.3), True)

objs = []

# --- Coque ------------------------------------------------------------------------
# (y, demi-largeur au pont, rapport fond/pont, z de la quille, évasement, tonture)
STATIONS = [
	(-HALF, 4.2, 0.6, -0.3, 0.0, 0.0),
	(-HALF + 3.0, 4.45, 0.55, -1.4, 0.0, 0.0),
	(-8.0, W, 0.45, -1.9, 0.0, 0.0),
	(4.0, 4.4, 0.35, -1.9, 0.02, 0.0),
	(11.0, 3.95, 0.22, -1.8, 0.06, 0.1),
	(16.0, 3.2, 0.12, -1.6, 0.12, 0.25),
	(20.0, 2.1, 0.06, -1.1, 0.2, 0.45),
	(22.8, 0.9, 0.03, -0.2, 0.3, 0.6),
	(HALF, 0.08, 0.01, 1.6, 0.3, 0.7),
]


def section(st):
	y, wd, ratio, zb, flare, sheer = st
	deck = DECK + sheer
	wl = 1.0 - flare
	zs = [zb, zb + 0.35, zb + 0.9, 0.35, 0.6, deck - 0.75, deck - 0.55, deck]
	fs = [ratio, ratio + (1 - ratio) * 0.6, ratio + (1 - ratio) * 0.88, wl, wl + (1 - wl) * 0.15, 0.99, 1.0, 1.0]
	for i in range(1, len(zs)):
		zs[i] = max(zs[i], zs[i - 1] + 0.06)
	right = [(wd * f, y, z) for f, z in zip(fs, zs)]
	left = [(-p[0], p[1], p[2]) for p in reversed(right)]
	return left + [(0.0, y, zb - 0.01)] + right


def hull_mat(ri, pi, ctr):
	if ctr.z < 0.35:
		return BOTTOM
	if ctr.z < 0.6:
		return GOLD
	if pi in (1, 15):  # bande entre deck−0.75 et deck−0.55 : liston doré
		return GOLD
	return HULL


hb = Builder("Coque")
rings = [section(s) for s in STATIONS]
hb.loft(rings, hull_mat)
hb.face(rings[0], HULL)
for i in range(len(rings) - 1):
	a_l, a_r, b_l, b_r = Vector(rings[i][0]), Vector(rings[i][-1]), Vector(rings[i + 1][0]), Vector(rings[i + 1][-1])
	hb.quad(a_l, a_r, b_r, b_l, TEAK)
# Hublots allongés le long de la coque (cabines), allumés la nuit.
for side in (-1, 1):
	for k, yy in enumerate((-4.5, -1.0, 2.5, 6.0, 9.2)):
		x = side * (W + 0.02 if yy < 4 else (4.42 if yy < 8 else 4.1))
		hb.box((0.05, 2.2, 0.32), (x, yy, 1.9), LAMP if k % 3 != 1 else SMOKE)
		hb.box((0.04, 2.4, 0.46), (x - side * 0.01, yy, 1.9), DARK)
# Feux sous-marins bleus à la poupe et le long de la coque (le parrain aime l'effet).
for side in (-1, 1):
	for yy in (-20.0, -14.0, -8.0):
		hb.box((0.05, 0.9, 0.12), (side * (W + 0.03), yy, 0.15), BLUE_LAMP)
# Tableau arrière : porte du garage à annexe, bande dorée.
hb.box((5.0, 0.06, 0.7), (-0.8, -HALF - 0.03, 0.85), DARK)
hb.box((8.2, 0.05, 0.14), (0, -HALF - 0.04, 2.6), GOLD)
# Ancre et écubier à la proue.
for side in (-1, 1):
	hb.box((0.06, 0.5, 0.9), (side * 2.0, 19.8, 2.2), STEEL)
	hb.box((0.06, 0.9, 0.18), (side * 2.0, 19.8, 1.75), STEEL)
objs.append(hb.finish())

# --- Pont : pavois, garde-corps, mobilier -----------------------------------------
dk = Builder("Pont")
# Pavois blanc sur l'avant (y > 12), surmonté d'une main courante inox.
for r in range(len(rings) - 1):
	for side in (0, -1):
		a, b = Vector(rings[r][side]), Vector(rings[r + 1][side])
		if a.y >= 11.0:
			up = Vector((0, 0, 0.9))
			inn = Vector((0.12 if side == 0 else -0.12, 0, 0))
			dk.quad(a, b, b + up, a + up, WHITE)
			dk.quad(b + inn, a + inn, a + up + inn, b + up + inn, CREAM)
			dk.bar(a + up + inn * 0.5, b + up + inn * 0.5, 0.18, 0.06, TEAK)
# Garde-corps inox sur les passavants (y −24 à 11), ouverts à la poupe (échelle).
for side in (-1, 1):
	y = -HALF + 1.0
	prev = None
	while y <= 11.0:
		x = side * (W - 0.1 if y > -HALF + 3 else 4.3)
		dk.box((0.05, 0.05, 1.0), (x, y, DECK + 0.5), STEEL)
		if prev is not None:
			dk.bar((x, prev, DECK + 1.0), (x, y, DECK + 1.0), 0.05, 0.05, STEEL)
			dk.bar((x, prev, DECK + 0.5), (x, y, DECK + 0.5), 0.03, 0.03, STEEL)
		prev = y
		y += 1.5
# Rambarde de la poupe à bâbord seulement (l'échelle est à tribord, x +2,25).
for x in (-4.1, -3.3, -2.5, -1.7, -0.9):
	dk.box((0.05, 0.05, 1.0), (x, -HALF + 0.35, DECK + 0.5), STEEL)
dk.bar((-4.1, -HALF + 0.35, DECK + 1.0), (-0.9, -HALF + 0.35, DECK + 1.0), 0.05, 0.05, STEEL)
# Mât de pavillon (italien, évidemment).
fp = Vector((-3.4, -HALF + 0.6, DECK))
dk.cyl(0.05, 0.03, 3.2, fp, STEEL, seg=6)
for i, m in enumerate((GREEN, WHITE, RED)):
	dk.box((0.02, 0.5, 0.9), fp + Vector((0, -0.25 - i * 0.5, 2.7)), m)
# Plage avant : bains de soleil, coussins, guindeau, taquets.
for x in (-1.3, 1.3):
	dk.box((2.2, 3.6, 0.35), (x, 15.2, DECK + 0.35), CREAM)
	dk.box((2.2, 0.6, 0.35), (x, 16.7, DECK + 0.6), CREAM)
	dk.box((0.6, 0.35, 0.12), (x - 0.5, 16.5, DECK + 0.85), WHITE)
	dk.box((0.6, 0.35, 0.12), (x + 0.5, 16.5, DECK + 0.85), WHITE)
dk.box((5.0, 4.0, 0.15), (0, 15.2, DECK + 0.1), TEAK_DARK)
dk.box((0.9, 0.9, 0.45), (0, 20.0, DECK + 0.6), STEEL)
dk.cyl(0.3, 0.3, 0.5, (0, 20.0, DECK + 0.8), DARK, seg=8, axis="X")
for yy in (18.0, 8.0, -6.0, -20.0):
	for side in (-1, 1):
		dk.box((0.5, 0.12, 0.12), (side * (W - 0.4) * (0.75 if yy > 15 else 1.0), yy, DECK + 0.1), STEEL)
# Annexe (petit hors-bord blanc) sur ses berceaux, devant la timonerie.
tx, ty = 0.0, 11.6
dk.sphere(1.0, (tx, ty, DECK + 0.8), WHITE, seg=10, rings=4, scale=(1.05, 2.4, 0.55))
dk.box((1.5, 3.2, 0.1), (tx, ty, DECK + 1.1), CREAM)
dk.box((0.9, 0.6, 0.5), (tx, ty + 0.3, DECK + 1.35), DARK)
for dy in (-1.2, 1.2):
	dk.box((2.0, 0.2, 0.5), (tx, ty + dy, DECK + 0.25), TEAK_DARK)
objs.append(dk.finish())

# --- Superstructure : trois étages, fronts inclinés, vitres fumées ---------------
sp = Builder("Superstructure")
LEVELS = [
	# (arrière, avant, largeur, z bas, hauteur, recul du haut à l'avant, nez)
	(-13.4, 13.0, 7.8, DECK, 2.6, 2.4, 3.0),
	(-9.0, 9.2, 6.8, DECK + 2.75, 2.5, 2.2, 2.8),
	(-2.0, 6.0, 5.6, DECK + 5.5, 2.2, 1.6, 2.0),
]
tops = []
for li, (y0, y1, w, z0, h, rake, nose) in enumerate(LEVELS):
	over = 0.5 if li == 0 else 1.6  # casquette arrière (le bas laisse l'hélistation libre)
	bottom = plan_nose(y0, y1, w, nose, k=5, tail=0.4)
	top = plan_nose(y0, y1 - rake, w - 0.3, max(nose - 0.4, 0.6), k=5, tail=0.4)
	prism(sp, bottom, top, z0, z0 + h, WHITE)
	# Bandeau de vitres fumées tout autour, un peu en saillie.
	gb = plan_nose(y0 + 0.6, y1 - rake * 0.25, w + 0.04, nose, k=5, tail=0.4)
	gt = plan_nose(y0 + 0.6, y1 - rake * 0.8, w - 0.18, max(nose - 0.3, 0.6), k=5, tail=0.4)
	lo = [Vector((p[0], p[1], z0 + h * 0.3)) for p in gb]
	hi = [Vector((p[0], p[1], z0 + h * 0.78)) for p in gt]
	for i in range(len(lo) - 1):  # pas le côté arrière (portes vitrées à part)
		j = i + 1
		if lo[i].y < y0 + 0.7 and lo[j].y < y0 + 0.7:
			continue
		sp.face([lo[i], lo[j], hi[j], hi[i]], SMOKE)
	# Toit débordant (casquette) avec un filet de lumière dorée dessous.
	roof = scale_plan(plan_nose(y0 - over, y1 - rake + 0.3, w + 0.5, max(nose - 0.2, 0.8), k=5, tail=0.6), 1.0)
	hi_roof = prism(sp, roof, roof, z0 + h, z0 + h + 0.15, WHITE)
	led = plan_nose(y0 - over + 0.1, y1 - rake + 0.2, w + 0.42, max(nose - 0.2, 0.8), k=5, tail=0.6)
	ll = [Vector((p[0], p[1], z0 + h - 0.02)) for p in led]
	lh = [Vector((p[0] * 1.002, p[1], z0 + h + 0.02)) for p in led]
	for i in range(len(ll)):
		j = (i + 1) % len(ll)
		sp.face([ll[i], ll[j], lh[j], lh[i]], LAMP)
	# Portes vitrées à l'arrière.
	sp.box((w - 1.6, 0.05, h * 0.75), (0, y0 - 0.02, z0 + h * 0.4), SMOKE)
	# Poteaux sous la casquette arrière.
	for x in (-(w * 0.5 - 0.3), w * 0.5 - 0.3):
		sp.box((0.12, 0.12, h), (x, y0 - over + 0.3, z0 + h * 0.5), WHITE)
	tops.append((y0, y1, w, z0 + h + 0.15))
# Pont supérieur arrière : jacuzzi, transats, bar.
jz = LEVELS[0][3] + LEVELS[0][4] + 0.15
sp.box((6.6, 4.2, 0.05), (0, -11.2, jz + 0.02), TEAK)
sp.cyl(1.5, 1.5, 0.55, (0, -12.2, jz), WHITE, seg=14)
sp.cyl(1.32, 1.32, 0.02, (0, -12.2, jz + 0.5), POOL, seg=14)
for x in (-2.4, 2.4):
	sp.box((0.75, 1.9, 0.3), (x, -11.6, jz + 0.3), CREAM)
	sp.bar((x, -10.8, jz + 0.4), (x, -10.2, jz + 0.85), 0.75, 0.12, CREAM)
sp.box((2.0, 0.6, 1.0), (0, -9.8, jz + 0.5), TEAK_DARK)
for x in (-0.6, 0.0, 0.6):
	sp.cyl(0.04, 0.04, 0.3, (x, -9.8, jz + 1.0), mat("bouteille", (0.2, 0.5, 0.2)), seg=5)
# Garde-corps vitrés du pont supérieur (sur les côtés de l'arrière).
for side in (-1, 1):
	sp.box((0.04, 4.0, 0.9), (side * (LEVELS[0][2] * 0.5 + 0.2), -11.3, jz + 0.45), SMOKE)
	sp.bar((side * (LEVELS[0][2] * 0.5 + 0.2), -13.3, jz + 0.92), (side * (LEVELS[0][2] * 0.5 + 0.2), -9.3, jz + 0.92), 0.06, 0.06, STEEL)
# Fly : arceau radar doré, radômes, antennes, feux de navigation.
y0, y1, w, zt = tops[2]
for side in (-1, 1):
	sp.bar((side * 2.2, -1.0, zt), (side * 1.4, -2.2, zt + 2.2), 0.35, 0.5, WHITE)
sp.box((3.4, 0.6, 0.4), (0, -2.2, zt + 2.3), WHITE)
sp.box((3.5, 0.62, 0.08), (0, -2.2, zt + 2.12), GOLD)
sp.sphere(0.45, (-0.9, -2.2, zt + 2.8), WHITE, seg=8, rings=4)
sp.sphere(0.35, (0.9, -2.2, zt + 2.7), WHITE, seg=8, rings=4)
sp.box((2.0, 0.15, 0.1), (0, -2.0, zt + 3.4), DARK)
sp.box((0.1, 0.1, 0.8), (0, -2.0, zt + 3.0), WHITE)
for dx, hgt in ((-1.6, 1.8), (1.6, 1.4)):
	sp.beam((dx, -2.4, zt + 2.5), (dx, -2.4, zt + 2.5 + hgt), 0.05, WHITE)
sp.box((0.25, 0.25, 0.25), (0, -2.0, zt + 3.6), LAMP)
for side in (-1, 1):
	sp.box((0.2, 0.3, 0.2), (side * 3.5, 9.0, DECK + 2.6), GREEN_LAMP if side > 0 else RED_LAMP)
# Poste de pilotage sur le fly : console, sièges, pare-brise.
sp.box((2.0, 0.8, 1.0), (0, 3.6, zt + 0.5), WHITE)
sp.bar((-1.0, 4.0, zt + 1.0), (1.0, 4.0, zt + 1.0), 0.05, 0.05, DARK)
sp.box((2.2, 0.05, 0.4), (0, 4.05, zt + 1.2), SMOKE)
for x in (-0.6, 0.6):
	sp.box((0.6, 0.6, 0.5), (x, 2.6, zt + 0.25), CREAM)
	sp.box((0.6, 0.12, 0.7), (x, 2.3, zt + 0.6), CREAM)
# Bains de soleil sur le fly, à l'arrière de l'arceau.
sp.box((3.6, 2.0, 0.3), (0, -0.2, zt + 0.15), CREAM)
objs.append(sp.finish())

print("triangles :", tri_count(objs))
