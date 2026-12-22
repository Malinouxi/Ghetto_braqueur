# Voitures de Puerto Ghetto (low-poly détaillé, années 80), une par fichier de
# data/vehicles/*.tres : les cotes (caisse, habitacle, roues, suspensions) sont lues
# dans le .tres, pour que les roues tombent dans leurs passages et que le conducteur
# reste à sa place. exec(lowpoly.py) puis ce fichier, puis build_all().
#
# Repère : +Y = l'avant (−Z dans Godot), Z vers le haut, origine = celle du
# véhicule (sous le sol au repos, voir VehicleModel.rest_ground). Les roues, la
# rampe de gyrophares, le bras de la dépanneuse et le lettrage restent dans le jeu.
# Matériau « peinture » : remplacé en jeu par la couleur de la voiture.

import os
import re

PROJECT = "F:/NEW/Puerto_ghetto/"
CAR_FILES = ["sedanita", "taxi", "grosso_familia", "vendetta_turbo", "patrulla", "mulo_4x4", "furgon", "grua_paco", "blindado"]
# Retours (4/5) : la fournée des années 80 (silhouette = clé « shape » du .tres).
CLASSIC_FILES = ["escarabajo", "dos_caballos", "cuatro_ele", "minimo", "tiburon_diosa", "golfo_gti", "kombi_paz", "meharito",
		# Acte 4 (1/6) : la décapotable d'Enzo Fortuna.
		"fantasia_rosa"]

FENDER = 0.06
ARCH_GAP = 0.05


def read_tres(name):
	text = open(PROJECT + "data/vehicles/%s.tres" % name, encoding="utf-8").read()
	d = {"suspension_frequency": 1.8, "suspension_rest": 0.3, "wealth_tier": 1, "ground_clearance": 0.3}
	for key, val in re.findall(r"^(\w+) = (.+)$", text, re.M):
		v = val.strip()
		m = re.match(r"Vector3\(([^)]*)\)", v)
		if m:
			d[key] = tuple(float(x) for x in m.group(1).split(","))
		elif v.startswith("&\""):
			d[key] = v[2:-1]
		elif v.startswith("\""):
			d[key] = v[1:-1]
		elif v in ("true", "false"):
			d[key] = v == "true"
		else:
			try:
				d[key] = float(v)
			except ValueError:
				pass
	return d


def materials():
	return {
		"paint": mat("peinture", (0.8, 0.8, 0.8)),
		"dark": mat("noir", (0.08, 0.08, 0.1)),
		"trim": mat("garniture", (0.25, 0.25, 0.27)),
		"rubber": mat("caoutchouc", (0.05, 0.05, 0.06)),
		"chrome": mat("chrome", (0.8, 0.8, 0.82)),
		"glass": mat("vitre", (0.12, 0.16, 0.22)),
		"seat": mat("sieges", (0.32, 0.2, 0.14)),
		"seat_dark": mat("sieges_sombres", (0.14, 0.13, 0.13)),
		"wood": mat("bois", (0.45, 0.27, 0.12)),
		"white": mat("blanc", (0.95, 0.95, 0.93)),
		"plate": mat("plaque", (0.92, 0.88, 0.62)),
		"blue": mat("bleu_police", (0.15, 0.3, 0.75)),
		"head": mat("lumiere_phare", (1.0, 0.95, 0.75), True),
		"tail": mat("lumiere_feu", (0.9, 0.08, 0.05), True),
		"amber": mat("lumiere_orange", (1.0, 0.55, 0.05), True),
		"taxi_sign": mat("lumiere_taxi", (1.0, 0.92, 0.55), True),
		"reverse": mat("feu_recul", (0.85, 0.85, 0.82)),
		"orange": mat("orange", (0.95, 0.6, 0.08)),
		"stripe": mat("bande", (0.8, 0.2, 0.1)),
		"stripe2": mat("bande_claire", (0.95, 0.6, 0.1)),
		"boom": mat("potence", (0.16, 0.16, 0.17)),
	}


class Car:
	def __init__(self, d):
		self.d = d
		self.M = materials()
		self.style = d.get("body_style", "sedan")
		self.sx, self.sy, self.sz = d["body_size"]
		self.gc = d["ground_clearance"]
		self.cx, self.cy, self.cz = d["cabin_size"]
		self.coz = d.get("cabin_offset_z", 0.2)
		self.r = d.get("wheel_radius", 0.33)
		self.ww = d.get("wheel_width", 0.22)
		self.wb = d.get("wheelbase", 2.6)
		self.tw = d.get("track_width", 1.5)
		self.tier = int(d.get("wealth_tier", 1))
		f = d["suspension_frequency"]
		self.rest = min(9.8 / (2.0 * math.pi * f) ** 2, d["suspension_rest"])
		self.top = self.gc + self.sy
		self.h = self.sx * 0.5
		self.wc = self.rest + self.r  # centre des roues au repos
		self.R = self.r + 0.07  # rayon du passage de roue
		wheel_top = self.rest + 2.0 * self.r
		self.fender_top = max(self.top, wheel_top + 0.04)
		opening = min(wheel_top + ARCH_GAP, self.top - FENDER)
		self.arch_top = min(self.top, wheel_top + ARCH_GAP) if opening < wheel_top + 0.01 else opening
		self.cab_y = -self.coz  # centre de l'habitacle (le long de Y)
		self.b = Builder("Caisse")
		self.lights = []

	# --- Caisse --------------------------------------------------------------------
	def inner(self, front):
		return self.tw * 0.5 - self.ww * 0.5 - (0.12 if front else 0.05)

	def ring(self, y, widths=1.0, top=None, bottom=None, arch=None, front_axle=True):
		"""Anneau de la caisse (fermé) : bas, bas de caisse, niveau des roues,
		pli de ceinture, épaule, dessus. arch = hauteur du bord du passage de
		roue (None hors passage) : sous ce bord, la caisse rentre à l'intérieur."""
		h = self.h * widths
		z0 = self.gc if bottom is None else bottom
		zt = self.top if top is None else top
		ze = self.wc
		xin = h
		if arch is not None:
			ze = arch
			xin = self.inner(front_axle)
		ze = min(max(ze, z0 + 0.14), zt - 0.02) if arch is None else ze
		crease = max(zt - 0.13, ze + 0.02) if arch is None else max(zt - 0.13, ze + 0.02)
		pts_r = [
			(xin * 0.94 if arch is None else xin, z0),
			(xin, z0 + 0.1),
			(h, ze),
			(h, crease),
			(h * 0.975, max(zt - 0.045, crease + 0.01)),
			(h * 0.9, zt),
		]
		if arch is not None:
			pts_r[1] = (xin, max(ze - 0.02, z0 + 0.1))
			pts_r[0] = (xin, z0)
		right = [Vector((x, y, z)) for x, z in pts_r]
		left = [Vector((-p.x, y, p.z)) for p in reversed(right)]
		return [Vector((0, y, z0))] + right + [Vector((0, y, zt))] + left

	def body(self, nose_drop=0.08, tail_drop=0.05, nose_round=0.14, front_lift=0.06, rear_lift=0.05, boxy=False):
		L2 = self.sz * 0.5
		stations = []  # (y, ring)
		w_nose = 0.985 if boxy else 0.93
		stations.append(self.ring(L2, w_nose, self.top - nose_drop, self.gc + front_lift))
		stations.append(self.ring(L2 - nose_round, 0.995 if boxy else 0.985, self.top - nose_drop * 0.35, self.gc + front_lift * 0.4))
		axles = [(self.wb * 0.5, True), (-self.wb * 0.5, False)]
		for ya, front in axles:
			k = 8
			raise_top = self.fender_top > self.top + 0.001
			arch_rings = []
			for i in range(k + 1):
				t = math.pi * i / k
				y = ya + self.R * math.cos(t)
				ze = self.wc + self.R * math.sin(t)
				ze = min(ze, self.arch_top)
				zt = self.top
				if raise_top:
					zt = max(self.top, min(self.fender_top, ze + 0.06))
				arch_rings.append(self.ring(y, 1.0, zt, None, ze, front))
			# Entrée et sortie du passage : la caisse pleine juste à côté.
			before = self.ring(ya + self.R, 1.0)
			after = self.ring(ya - self.R, 1.0)
			stations.append(before)
			stations.extend(arch_rings)
			stations.append(after)
		stations.append(self.ring(-L2 + nose_round, 0.995 if boxy else 0.985, self.top - tail_drop * 0.35, self.gc + rear_lift * 0.4))
		stations.append(self.ring(-L2, 0.99 if boxy else 0.95, self.top - tail_drop, self.gc + rear_lift))
		M = self.M

		def body_mat(ri, pi, ctr):
			# Faces sous le bord d'un passage de roue (dedans de l'aile) : noires.
			n = len(stations[0])
			a, bnext = stations[ri], stations[ri + 1]
			inside = abs(a[1].x) < self.h * 0.9 or abs(bnext[1].x) < self.h * 0.9
			if pi == 0 or pi == n - 1:
				return M["dark"]
			if pi in (1, 2, n - 3, n - 2) and inside:
				return M["dark"]
			return M["paint"]

		self.b.loft(stations, body_mat, close=True)
		self.b.face(stations[0], M["paint"])
		self.b.face(list(reversed(stations[-1])), M["paint"])
		# Blocs sombres entre les roues (on ne voit pas à travers la voiture).
		for ya, front in axles:
			xin = self.inner(front)
			self.b.box((xin * 2.0 - 0.02, self.R * 2.0, self.arch_top - self.gc - 0.02), (0, ya, (self.gc + self.arch_top) * 0.5), M["dark"])

	# --- Habitacle -----------------------------------------------------------------
	def cabin(self, front_rake=0.55, rear_rake=0.45, tumble=0.86, belt=0.2, roof=0.06, b_pillar=True, glass_back=True,
			pillar_w=0.07, c_pillar=0.0):
		M = self.M
		zb = self.top
		zw = zb + self.cy * belt  # bas des vitres
		zr = zb + self.cy - roof  # haut des vitres
		hw = self.cx * 0.5
		yf, yr = self.cab_y + self.cz * 0.5, self.cab_y - self.cz * 0.5
		win_h = zr - zw
		fr = front_rake * win_h
		rr = rear_rake * win_h
		bot = [(-hw, yr), (hw, yr), (hw, yf), (-hw, yf)]
		top = [(-hw * tumble, yr + rr), (hw * tumble, yr + rr), (hw * tumble, yf - fr), (-hw * tumble, yf - fr)]
		b = self.b
		# Ceinture peinte (jusqu'au bas des vitres).
		prism(b, bot, bot, zb, zw, M["paint"], cap_top=False)
		# Vitres (verre transparent du jeu) : un ruban tout autour.
		g = Builder("Vitres") if not hasattr(self, "gb") else self.gb
		self.gb = g
		lo = [Vector((p[0], p[1], zw)) for p in bot]
		hi = [Vector((p[0], p[1], zr)) for p in top]
		for i in range(4):
			j = (i + 1) % 4
			if i == 0 and not glass_back:
				b.face([lo[i], lo[j], hi[j], hi[i]], M["paint"])
				continue
			g.face([lo[i], lo[j], hi[j], hi[i]], M["glass"])
		# Toit (un peu débordant) avec un léger bombé.
		rf = [(x * 1.02, y + (0.02 if y > self.cab_y else -0.02)) for x, y in top]
		rt = [(x * 0.9, y - (0.06 if y > self.cab_y else -0.06)) for x, y in top]
		prism(b, rf, rt, zr, zr + roof + 0.025, M["paint"])
		# Montants : A (pare-brise), C (lunette), B (au milieu si la cabine est longue).
		for sx in (-1, 1):
			b.bar((sx * (hw - pillar_w * 0.5), yf - 0.02, zw), (sx * (hw * tumble - pillar_w * 0.5), yf - fr - 0.02, zr + 0.01), pillar_w, pillar_w, M["paint"])
			cw = max(pillar_w, c_pillar)
			b.bar((sx * (hw - cw * 0.5), yr + 0.02 + c_pillar * 0.5, zw), (sx * (hw * tumble - cw * 0.5), yr + rr + 0.02 + c_pillar * 0.5, zr + 0.01), cw, pillar_w if c_pillar == 0 else c_pillar, M["paint"])
			if b_pillar:
				ym = (yf - fr * 0.5 + yr + rr * 0.5) * 0.5
				b.bar((sx * (hw - 0.002), ym, zw), (sx * (hw * (1 + tumble) * 0.5), ym, zr + 0.01), 0.04, 0.09, M["dark"])
			# Joint de la vitre (bas de la vitre, noir).
			b.bar((sx * (hw + 0.005), yr + 0.05, zw + 0.01), (sx * (hw + 0.005), yf - 0.05, zw + 0.01), 0.02, 0.03, M["dark"])
		self.zw, self.zr, self.yf, self.yr, self.fr, self.rr, self.hw = zw, zr, yf, yr, fr, rr, hw
		# Essuie-glaces.
		for sx in (-0.35, 0.25):
			b.bar((sx * hw, yf + 0.05, zw + 0.02), (sx * hw + 0.35, yf - fr * 0.25, zw + win_h * 0.25), 0.02, 0.015, M["dark"])

	def interior(self, rear_bench=True):
		M = self.M
		hw = self.cx * 0.5
		zb = self.top
		yf = self.cab_y + self.cz * 0.5
		yr = self.cab_y - self.cz * 0.5
		b = self.b
		floor = zb + 0.02
		b.box((self.cx - 0.08, self.cz - 0.06, 0.02), (0, self.cab_y, zb + 0.005), M["dark"])
		# Tableau de bord, compteurs, volant (à gauche).
		b.box((self.cx - 0.1, 0.32, 0.16), (0, yf - 0.2, zb + self.cy * 0.25 + 0.05), M["dark"])
		b.box((0.4, 0.05, 0.1), (-hw * 0.45, yf - 0.37, zb + self.cy * 0.3 + 0.05), M["trim"])
		wheel = Vector((-self.tw * 0.22, yf - 0.48, zb + self.cy * 0.38))
		b.cyl(0.17, 0.17, 0.03, wheel, M["dark"], seg=10, axis="Y", caps=True,
				rot=Matrix.Rotation(-0.45, 4, "X"))
		b.bar(wheel, wheel + Vector((0, 0.25, -0.12)), 0.05, 0.05, M["dark"])
		seat_y = yf - 0.75 - 0.32
		seat_m = M["seat"] if self.tier >= 2 or self.style in ("wagon", "sedan") else M["seat_dark"]
		for sx in (-1, 1):
			x = sx * self.tw * 0.22
			b.box((self.cx * 0.34, 0.5, 0.12), (x, seat_y + 0.25, zb + 0.12), seat_m)
			b.box((self.cx * 0.34, 0.1, self.cy * 0.5), (x, seat_y - 0.03, zb + 0.12 + self.cy * 0.25), seat_m)
			b.box((self.cx * 0.2, 0.08, 0.1), (x, seat_y - 0.03, zb + 0.12 + self.cy * 0.55), seat_m)
		if rear_bench and self.cz > 1.9:
			by = yr + 0.45
			b.box((self.cx - 0.2, 0.5, 0.12), (0, by + 0.1, zb + 0.16), seat_m)
			b.box((self.cx - 0.2, 0.1, self.cy * 0.5), (0, by - 0.16, zb + 0.16 + self.cy * 0.25), seat_m)

	# --- Avant, arrière, flancs ---------------------------------------------------------
	def front(self, lamps="square", grille=True, bumper=None, bumper_h=0.16, lamp_y=None):
		M = self.M
		b = self.b
		L2 = self.sz * 0.5
		bumper = bumper or (M["chrome"] if self.tier >= 1 else M["trim"])
		zl = self.gc + self.sy * 0.6 if lamp_y is None else lamp_y
		yface = L2 + 0.005
		# Pare-chocs avant et arrière (avec bande caoutchouc).
		for sgn in (1, -1):
			yb = sgn * (L2 + 0.04)
			b.box((self.sx * 1.01, 0.14, bumper_h), (0, yb, self.gc + 0.12), bumper)
			b.box((self.sx * 1.012, 0.142, 0.035), (0, yb, self.gc + 0.13), M["rubber"])
			for sx in (-1, 1):
				b.box((0.14, 0.3, bumper_h), (sx * (self.h - 0.02), yb - sgn * 0.12, self.gc + 0.12), bumper)
		if grille:
			gw = self.sx - 0.95 if lamps != "popup" else self.sx * 0.45
			b.box((gw, 0.03, 0.17), (0, yface + 0.005, zl), M["dark"])
			for k in range(5):
				b.box((gw, 0.035, 0.012), (0, yface + 0.012, zl - 0.07 + k * 0.035), M["chrome"] if self.tier >= 1 else M["trim"])
		for sx in (-1, 1):
			x = sx * (self.h - 0.25)
			if lamps == "square":
				b.box((0.34, 0.03, 0.15), (x, yface + 0.008, zl), M["chrome"])
				self.L().box((0.3, 0.03, 0.12), (x, yface + 0.02, zl), M["head"])
				self.L().box((0.12, 0.03, 0.06), (sx * (self.h - 0.06), yface - 0.03, zl - 0.06), M["amber"])
			elif lamps == "round":
				for dx in (-0.08, 0.1):
					b.cyl(0.09, 0.09, 0.02, (x + sx * dx, yface, zl), M["chrome"], seg=10, axis="Y")
					self.L().cyl(0.075, 0.075, 0.02, (x + sx * dx, yface + 0.015, zl), M["head"], seg=10, axis="Y")
			elif lamps == "popup":
				# Phares escamotables (fermés) et feux longue portée dans le bouclier.
				b.box((0.42, 0.34, 0.012), (sx * (self.h - 0.32), L2 - 0.36, self.top - 0.03), M["dark"])
				self.L().box((0.32, 0.03, 0.06), (sx * (self.h - 0.3), yface + 0.01, self.gc + 0.27), M["head"])
				self.L().box((0.14, 0.03, 0.05), (sx * (self.h - 0.08), yface - 0.03, self.gc + 0.27), M["amber"])
		# Plaque avant.
		b.box((0.42, 0.02, 0.11), (0, L2 + 0.115, self.gc + 0.13), M["plate"])

	def rear(self, style="strip", lamp_y=None):
		M = self.M
		b = self.b
		L2 = self.sz * 0.5
		zl = self.gc + self.sy * 0.62 if lamp_y is None else lamp_y
		yface = -L2 - 0.005
		if style == "strip":
			for sx in (-1, 1):
				self.L().box((self.sx * 0.3, 0.03, 0.13), (sx * (self.h - self.sx * 0.17), yface - 0.008, zl), M["tail"])
				b.box((0.12, 0.03, 0.13), (sx * (self.h - self.sx * 0.36), yface - 0.008, zl), M["reverse"])
				self.L().box((0.12, 0.03, 0.05), (sx * (self.h - 0.08), yface - 0.01, zl - 0.09), M["amber"])
			b.box((self.sx * 0.3, 0.025, 0.14), (0, yface - 0.004, zl), M["dark"])
		elif style == "round":
			for sx in (-1, 1):
				for dx in (0.0, 0.2):
					self.L().cyl(0.07, 0.07, 0.02, (sx * (self.h - 0.18 - dx), yface - 0.01, zl), M["tail"], seg=10, axis="Y")
		elif style == "tall":
			for sx in (-1, 1):
				self.L().box((0.16, 0.03, 0.42), (sx * (self.h - 0.1), yface - 0.008, zl), M["tail"])
				self.L().box((0.16, 0.03, 0.08), (sx * (self.h - 0.1), yface - 0.008, zl - 0.26), M["amber"])
		b.box((0.42, 0.02, 0.11), (0, -L2 - 0.115, self.gc + 0.13), M["plate"])
		# Pot d'échappement.
		b.cyl(0.035, 0.035, 0.25, (-self.h * 0.55, -L2 - 0.1, self.gc + 0.04), M["chrome"] if self.tier >= 1 else M["trim"], seg=6, axis="Y")

	def sides(self, trim_strip=True, handles=True, mirrors=True, doors=1):
		M = self.M
		b = self.b
		zline = self.gc + self.sy * 0.55
		arch_f = self.wb * 0.5 - self.R
		arch_r = -self.wb * 0.5 + self.R
		strip = M["chrome"] if self.tier >= 1 else M["dark"]
		for sx in (-1, 1):
			x = sx * (self.h + 0.006)
			if trim_strip:
				b.box((0.02, arch_f - arch_r - 0.1, 0.035), (x, (arch_f + arch_r) * 0.5, zline), strip)
				b.box((0.02, self.sz * 0.5 - self.wb * 0.5 - self.R - 0.15, 0.035), (x, (self.sz * 0.5 + self.wb * 0.5 + self.R) * 0.5, zline), strip)
				b.box((0.02, self.sz * 0.5 - self.wb * 0.5 - self.R - 0.15, 0.035), (x, -(self.sz * 0.5 + self.wb * 0.5 + self.R) * 0.5, zline), strip)
			# Joints des portières (verticaux), du capot au bas de caisse.
			yf = self.cab_y + self.cz * 0.5
			yr = self.cab_y - self.cz * 0.5
			seams = [yf - 0.05]
			if doors == 2:
				seams += [self.cab_y + 0.02, yr + 0.15]
			else:
				seams += [yr + 0.2]
			# Pas de joint dans un passage de roue (il cacherait le pneu).
			reach = self.wb * 0.5 + self.R + 0.03
			seams = [arch_f - 0.03 if arch_f < ys < reach else arch_r + 0.03 if -reach < ys < arch_r else ys for ys in seams]
			for ys in seams:
				b.box((0.015, 0.015, self.top - self.gc - 0.12), (x, ys, (self.top + self.gc + 0.1) * 0.5), M["dark"])
			if handles:
				for ys in seams[:-1]:
					b.box((0.025, 0.14, 0.035), (x + sx * 0.004, ys - 0.18, self.top - 0.12), M["chrome"])
			if mirrors:
				my = yf - 0.12
				b.bar((sx * self.h, my, self.top + 0.06), (sx * (self.h + 0.12), my, self.top + 0.1), 0.03, 0.03, M["dark"])
				b.box((0.06, 0.1, 0.09), (sx * (self.h + 0.15), my - 0.02, self.top + 0.12), M["paint"] if self.tier >= 2 else M["dark"])
		# Bouchon d'essence (à droite, derrière).
		b.cyl(0.05, 0.05, 0.01, (self.h + 0.004, -self.wb * 0.5 + self.R + 0.25, self.top - 0.15), M["trim"], seg=8, axis="X")

	def L(self):
		if not hasattr(self, "lb"):
			self.lb = Builder("Feux")
		return self.lb

	def finish(self):
		objs = [self.b.finish()]
		if hasattr(self, "gb"):
			objs.append(self.gb.finish())
		if hasattr(self, "lb"):
			objs.append(self.lb.finish())
		return objs


# --- Modèles ----------------------------------------------------------------------

def sedan(c, police=False, taxi=False):
	M = c.M
	c.body(nose_drop=0.07, tail_drop=0.04)
	c.cabin(front_rake=0.6, rear_rake=0.5, tumble=0.85)
	c.interior()
	c.front(lamps="square")
	c.rear(style="strip")
	c.sides(doors=2)
	b = c.b
	# Antenne d'autoradio.
	b.beam((c.h - 0.1, -c.sz * 0.5 + 0.5, c.top), (c.h - 0.1, -c.sz * 0.5 + 0.45, c.top + 0.7), 0.012, M["dark"])
	# Couvercle du coffre et capot (joints).
	for y in (c.cab_y + c.cz * 0.5 + 0.12, c.cab_y - c.cz * 0.5 - 0.12):
		b.box((c.sx * 0.86, 0.015, 0.012), (0, y, c.top + 0.004), M["dark"])
	if police:
		top = c.top
		hood_end = c.cab_y + c.cz * 0.5
		trunk = c.cab_y - c.cz * 0.5
		front_end = c.sz * 0.5 - 0.2
		rear_end = -c.sz * 0.5 + 0.18
		b.box((c.sx * 0.88, front_end - hood_end, 0.02), (0, (front_end + hood_end) * 0.5, top + 0.006), M["dark"])
		b.box((c.sx * 0.88, trunk - rear_end, 0.02), (0, (trunk + rear_end) * 0.5, top + 0.006), M["dark"])
		doors = c.wb - 2.0 * c.R - 0.1
		for sx in (-1, 1):
			b.box((0.02, doors, c.sy * 0.3), (sx * (c.h + 0.008), 0, c.gc + c.sy * 0.18), M["dark"])
			b.box((0.02, doors, 0.1), (sx * (c.h + 0.01), 0, c.gc + c.sy * 0.6), M["blue"])
			# Projecteur orientable au pied du montant.
			b.cyl(0.07, 0.06, 0.14, (sx * (c.cx * 0.5 + 0.06), c.cab_y + c.cz * 0.5 - 0.15, c.top + 0.25), M["chrome"], seg=8, axis="Y")
		# Pare-buffle.
		L2 = c.sz * 0.5
		b.box((c.sx * 0.66, 0.08, 0.06), (0, L2 + 0.2, c.gc + 0.42), M["dark"])
		b.box((c.sx * 0.66, 0.08, 0.06), (0, L2 + 0.2, c.gc + 0.18), M["dark"])
		for sx in (-1, 1):
			b.box((0.06, 0.08, 0.42), (sx * c.sx * 0.3, L2 + 0.2, c.gc + 0.27), M["dark"])
			b.bar((sx * c.sx * 0.3, L2 + 0.2, c.gc + 0.1), (sx * c.sx * 0.3, L2 + 0.02, c.gc + 0.1), 0.05, 0.05, M["dark"])
		# Socle de la rampe de gyrophares (la rampe est faite par le jeu).
		b.box((c.cx * 0.8, 0.3, 0.05), (0, c.cab_y + 0.1, c.top + c.cy + 0.025), M["dark"])
	if taxi:
		doors = c.wb - 2.0 * c.R - 0.1
		squares = 10
		for sx in (-1, 1):
			for k in range(squares):
				for row in range(2):
					m = M["white"] if (k + row) % 2 == 0 else M["dark"]
					b.box((0.02, doors / squares, 0.07), (sx * (c.h + 0.009), -doors * 0.5 + (k + 0.5) * doors / squares, c.gc + c.sy * 0.5 + 0.02 + row * 0.07), m)
		roof = c.top + c.cy
		b.box((0.62, 0.26, 0.04), (0, c.cab_y, roof + 0.02), M["dark"])
		c.L().box((0.56, 0.2, 0.17), (0, c.cab_y, roof + 0.125), M["taxi_sign"])
		b.box((0.58, 0.22, 0.02), (0, c.cab_y, roof + 0.22), M["dark"])


def wagon(c):
	M = c.M
	c.body(nose_drop=0.07, tail_drop=0.02)
	c.cabin(front_rake=0.6, rear_rake=0.12, tumble=0.9)
	c.interior()
	c.front(lamps="round")
	c.rear(style="tall")
	c.sides(doors=2)
	b = c.b
	wood = c.wb - 2.0 * c.R - 0.1
	for sx in (-1, 1):
		x = sx * (c.h + 0.008)
		b.box((0.02, wood, c.sy * 0.45), (x, 0, c.gc + c.sy * 0.5), M["wood"])
		b.box((0.022, wood + 0.04, 0.03), (x, 0, c.gc + c.sy * 0.73), M["chrome"])
		b.box((0.022, wood + 0.04, 0.03), (x, 0, c.gc + c.sy * 0.27), M["chrome"])
		rear_wood = c.sz * 0.5 - c.wb * 0.5 - c.R - 0.15
		b.box((0.02, rear_wood, c.sy * 0.45), (x, -(c.sz * 0.5 + c.wb * 0.5 + c.R) * 0.5, c.gc + c.sy * 0.5), M["wood"])
	# Galerie de toit chromée.
	roof = c.top + c.cy
	for sx in (-1, 1):
		b.bar((sx * c.cx * 0.4, c.cab_y + c.cz * 0.35, roof + 0.07), (sx * c.cx * 0.4, c.cab_y - c.cz * 0.4, roof + 0.07), 0.04, 0.04, M["chrome"])
		for k in range(3):
			b.box((0.04, 0.04, 0.07), (sx * c.cx * 0.4, c.cab_y + (k - 1) * c.cz * 0.35, roof + 0.035), M["chrome"])
	for k in range(4):
		b.box((c.cx * 0.8, 0.03, 0.025), (0, c.cab_y + (k - 1.5) * c.cz * 0.2, roof + 0.09), M["chrome"])
	# Valise sur la galerie (la famille part en vacances).
	b.box((0.7, 0.5, 0.25), (0.15, c.cab_y - 0.2, roof + 0.22), mat("valise", (0.55, 0.32, 0.15)))
	b.box((0.72, 0.06, 0.26), (0.15, c.cab_y - 0.2, roof + 0.22), M["dark"])


def sport(c):
	M = c.M
	c.d["_nose_drop"] = 0.2
	c.body(nose_drop=0.2, tail_drop=0.03, nose_round=0.22, front_lift=0.04)
	c.cabin(front_rake=1.35, rear_rake=1.1, tumble=0.78, belt=0.12, b_pillar=False, c_pillar=0.0)
	c.interior(rear_bench=False)
	c.front(lamps="popup", grille=False, bumper=M["paint"], bumper_h=0.14)
	c.rear(style="strip")
	c.sides(trim_strip=False, doors=1)
	b = c.b
	L2 = c.sz * 0.5
	# Aileron sur deux pieds.
	b.box((c.sx * 0.95, 0.35, 0.05), (0, -L2 + 0.2, c.top + 0.22), M["paint"])
	for sx in (-1, 1):
		b.box((0.06, 0.06, 0.2), (sx * c.sx * 0.35, -L2 + 0.2, c.top + 0.1), M["dark"])
		b.box((0.02, 0.37, 0.12), (sx * c.sx * 0.475, -L2 + 0.2, c.top + 0.22), M["paint"])
	# Persiennes noires sur la lunette arrière.
	for k in range(6):
		t = (k + 0.5) / 6.0
		y = c.yr + c.rr * t + 0.02
		z = c.zw + (c.zr - c.zw) * t + 0.02
		b.box((c.cx * 0.8, 0.04, 0.02), (0, y, z), M["dark"])
	# Prises d'air latérales et bande noire « TURBO ».
	for sx in (-1, 1):
		for k in range(4):
			b.box((0.02, 0.05, 0.1), (sx * (c.h + 0.007), -c.wb * 0.5 + c.R + 0.25 + k * 0.08, c.gc + c.sy * 0.6), M["dark"])
		b.box((0.02, c.wb - 2 * c.R - 0.3, 0.05), (sx * (c.h + 0.008), 0.05, c.gc + 0.12), M["dark"])
	# Échappements doubles.
	for sx in (-1, 1):
		b.cyl(0.045, 0.045, 0.2, (sx * 0.3, -L2 - 0.08, c.gc + 0.06), M["chrome"], seg=8, axis="Y")


def offroad(c):
	M = c.M
	c.body(nose_drop=0.03, tail_drop=0.02, nose_round=0.06, front_lift=0.12, rear_lift=0.1, boxy=True)
	c.cabin(front_rake=0.18, rear_rake=0.05, tumble=0.96, belt=0.18)
	c.interior()
	c.front(lamps="round", bumper=M["dark"], bumper_h=0.2)
	c.rear(style="tall")
	c.sides(trim_strip=False, doors=1)
	b = c.b
	L2 = c.sz * 0.5
	# Élargisseurs d'ailes noirs autour des passages de roue.
	for ya in (c.wb * 0.5, -c.wb * 0.5):
		for sx in (-1, 1):
			for k in range(7):
				t0 = math.pi * k / 7
				t1 = math.pi * (k + 1) / 7
				a = (sx * (c.h + 0.05), ya + c.R * math.cos(t0), c.wc + c.R * math.sin(t0))
				bb = (sx * (c.h + 0.05), ya + c.R * math.cos(t1), c.wc + c.R * math.sin(t1))
				b.bar(a, bb, 0.1, 0.07, M["dark"])
	# Arceau, galerie et rampe de phares.
	roof = c.top + c.cy
	b.box((c.cx * 0.95, c.cz * 0.85, 0.05), (0, c.cab_y, roof + 0.08), M["dark"])
	for sx in (-1, 1):
		for k in range(3):
			b.box((0.05, 0.05, 0.08), (sx * c.cx * 0.45, c.cab_y + (k - 1) * c.cz * 0.4, roof + 0.04), M["dark"])
	for k in range(4):
		x = (k - 1.5) * 0.28
		b.box((0.2, 0.12, 0.15), (x, c.cab_y + c.cz * 0.42, roof + 0.18), M["dark"])
		b.box((0.16, 0.02, 0.11), (x, c.cab_y + c.cz * 0.42 + 0.065, roof + 0.18), M["reverse"])
	# Roue de secours à l'arrière, tuba, pare-buffle, treuil.
	sp = (0, -L2 - c.ww - 0.02, c.top - 0.05)
	b.cyl(c.r, c.r, c.ww, sp, M["rubber"], seg=14, axis="Y")
	b.cyl(c.r * 0.55, c.r * 0.55, c.ww + 0.02, sp, M["trim"], seg=8, axis="Y")
	b.bar((c.h - 0.05, c.cab_y + c.cz * 0.5, c.top - 0.1), (c.h - 0.05, c.cab_y + c.cz * 0.5 - 0.15, c.top + c.cy), 0.08, 0.08, M["dark"])
	for sx in (-1, 1):
		b.box((0.07, 0.07, 0.55), (sx * c.sx * 0.32, L2 + 0.2, c.gc + 0.3), M["dark"])
	b.box((c.sx * 0.7, 0.07, 0.07), (0, L2 + 0.2, c.gc + 0.55), M["dark"])
	b.box((0.4, 0.2, 0.16), (0, L2 + 0.14, c.gc + 0.14), M["trim"])
	# Bavettes.
	for sx in (-1, 1):
		b.box((0.3, 0.02, 0.25), (sx * (c.tw * 0.5), -c.wb * 0.5 - c.R - 0.05, c.gc + 0.02), M["rubber"])


def van(c):
	M = c.M
	b = c.b
	c.body(nose_drop=0.12, tail_drop=0.0, nose_round=0.2, boxy=True)
	cab = 1.2
	zb = c.top
	hw = c.cx * 0.5
	yf = c.cab_y + c.cz * 0.5
	yr = c.cab_y - c.cz * 0.5
	wall = c.cy - 0.12
	belt = c.cy * 0.26
	zw = zb + belt
	zr = zb + wall
	# Cabine vitrée à l'avant, pare-brise incliné.
	g = Builder("Vitres")
	c.gb = g
	rake = 0.35
	prism(b, [(-hw, yf - cab), (hw, yf - cab), (hw, yf), (-hw, yf)], [(-hw, yf - cab), (hw, yf - cab), (hw, yf), (-hw, yf)], zb, zw, M["paint"])
	lo = [Vector((-hw, yf, zw)), Vector((hw, yf, zw))]
	hi = [Vector((-hw * 0.97, yf - rake, zr)), Vector((hw * 0.97, yf - rake, zr))]
	g.face([lo[1], lo[0], hi[0], hi[1]], M["glass"])
	for sx in (-1, 1):
		g.face([Vector((sx * hw, yf, zw)), Vector((sx * hw, yf - cab + 0.05, zw)), Vector((sx * hw, yf - cab + 0.05, zr)), Vector((sx * hw * 0.97, yf - rake, zr))], M["glass"])
		b.bar((sx * (hw - 0.04), yf - 0.02, zw), (sx * (hw * 0.97 - 0.04), yf - rake, zr), 0.08, 0.08, M["paint"])
		b.box((0.08, 0.08, zr - zw), (sx * (hw - 0.04), yf - cab + 0.04, (zw + zr) * 0.5), M["paint"])
	# Caisse de chargement (pleine).
	b.box((c.cx, c.cz - cab, wall), (0, (yf - cab + yr) * 0.5, zb + wall * 0.5), M["paint"])
	# Toit, nez arrondi au-dessus du pare-brise.
	b.box((c.cx + 0.02, c.cz - rake + 0.02, 0.12), (0, c.cab_y - rake * 0.5, zr + 0.06), M["paint"])
	# Cloison derrière les sièges.
	b.box((c.cx - 0.1, 0.03, zr - zw), (0, yf - cab + 0.06, (zw + zr) * 0.5), M["dark"])
	# Bandes décoratives, porte coulissante, portes arrière.
	mid = (yf - cab + yr) * 0.5
	cargo = c.cz - cab
	for sx in (-1, 1):
		b.box((0.02, cargo - 0.12, 0.16), (sx * (hw + 0.008), mid, zw + 0.14), M["stripe"])
		b.box((0.02, cargo - 0.12, 0.06), (sx * (hw + 0.008), mid, zw + 0.01), M["stripe2"])
	b.box((c.cx - 0.1, 0.02, 0.16), (0, yr - 0.006, zw + 0.14), M["stripe"])
	door = yf - cab - 0.05
	for y in (door, door - 1.05):
		b.box((0.02, 0.025, wall - 0.12), (hw + 0.006, y, zb + wall * 0.5), M["dark"])
	b.box((0.025, cargo - 0.3, 0.04), (hw + 0.01, mid - 0.1, zr - 0.12), M["trim"])
	b.box((0.03, 0.14, 0.05), (hw + 0.015, door - 0.15, zw + 0.3), M["chrome"])
	b.box((0.025, 0.02, wall - 0.08), (0, yr - 0.006, zb + wall * 0.5), M["dark"])
	for sx in (-1, 1):
		g.face([Vector((sx * 0.14, yr - 0.006, zw + 0.25)), Vector((sx * 0.76, yr - 0.006, zw + 0.25)),
				Vector((sx * 0.76, yr - 0.006, zr - 0.12)), Vector((sx * 0.14, yr - 0.006, zr - 0.12))], M["glass"])
	b.box((0.14, 0.03, 0.04), (0.12, yr - 0.012, zw + 0.3), M["chrome"])
	# Galerie de toit, marchepied.
	for sx in (-1, 1):
		b.bar((sx * hw * 0.84, c.cab_y + 0.2 + c.cz * 0.35, zr + 0.16), (sx * hw * 0.84, c.cab_y + 0.2 - c.cz * 0.35, zr + 0.16), 0.05, 0.05, M["trim"])
		for k in range(3):
			b.box((0.04, 0.04, 0.1), (sx * hw * 0.84, c.cab_y + 0.2 + (k - 1) * c.cz * 0.32, zr + 0.11), M["trim"])
	for k in range(4):
		b.box((c.cx * 0.84, 0.04, 0.035), (0, c.cab_y + 0.2 + (k - 1.5) * c.cz * 0.22, zr + 0.19), M["trim"])
	b.box((c.sx * 0.5, 0.22, 0.05), (0, -c.sz * 0.5 - 0.12, c.gc + 0.06), M["dark"])
	# Intérieur de la cabine.
	b.box((c.cx - 0.1, cab - 0.1, 0.03), (0, yf - cab * 0.5, zb + 0.02), M["dark"])
	b.box((c.cx - 0.12, 0.32, 0.14), (0, yf - 0.2, zw + 0.07), M["dark"])
	for sx in (-1, 1):
		b.box((c.cx * 0.36, 0.1, (zr - zw) * 0.6), (sx * c.tw * 0.22, yf - cab + 0.18, zw + (zr - zw) * 0.3), M["seat_dark"])
		b.box((c.cx * 0.36, 0.45, 0.12), (sx * c.tw * 0.22, yf - cab + 0.45, zw - 0.02), M["seat_dark"])
	b.cyl(0.18, 0.18, 0.03, (-c.tw * 0.22, yf - 0.45, zw + 0.25), M["dark"], seg=10, axis="Y", rot=Matrix.Rotation(-0.7, 4, "X"))
	c.front(lamps="square", lamp_y=c.gc + c.sy * 0.55)
	c.rear(style="tall", lamp_y=c.gc + c.sy * 0.75)
	for sx in (-1, 1):
		b.bar((sx * hw, yf - 0.15, zw + 0.05), (sx * (hw + 0.14), yf - 0.15, zw + 0.12), 0.03, 0.03, M["dark"])
		b.box((0.06, 0.12, 0.22), (sx * (hw + 0.17), yf - 0.17, zw + 0.15), M["dark"])


def tow(c):
	M = c.M
	b = c.b
	c.body(nose_drop=0.1, tail_drop=0.0, nose_round=0.15, boxy=True)
	c.cabin(front_rake=0.28, rear_rake=0.0, tumble=0.97, belt=0.24, b_pillar=False, glass_back=True)
	c.interior(rear_bench=False)
	c.front(lamps="round", bumper=M["chrome"], bumper_h=0.2)
	c.rear(style="tall")
	c.sides(trim_strip=False, doors=1, handles=True)
	s_x, top = c.sx, c.top
	bed = c.cab_y - c.cz * 0.5
	rear = -c.sz * 0.5
	length = bed - rear - 0.15
	for sx in (-1, 1):
		x = sx * (s_x * 0.5 - 0.21)
		b.box((0.42, length, 0.5), (x, bed - 0.15 - length * 0.5, top + 0.25), M["paint"])
		b.box((0.44, length + 0.02, 0.03), (x, bed - 0.15 - length * 0.5, top + 0.51), M["trim"])
		for k in range(2):
			b.box((0.02, 0.2, 0.04), (sx * (s_x * 0.5 + 0.005), bed - 0.15 - length * (0.28 + k * 0.45), top + 0.38), M["chrome"])
			b.box((0.015, 0.012, 0.4), (sx * (s_x * 0.5 + 0.005), bed - 0.15 - length * (0.05 + k * 0.5), top + 0.25), M["dark"])
	# Potence (deux montants, flèche, câble, crochet), treuil, échappement.
	head = Vector((0, rear + 0.4, top + 1.55))
	for sx in (-1, 1):
		b.bar((sx * 0.5, bed - 0.35, top), head + Vector((sx * 0.09, 0, 0)), 0.13, 0.13, M["boom"])
		b.bar((sx * 0.55, rear + 0.2, top), head + Vector((sx * 0.09, 0, -0.1)), 0.1, 0.1, M["boom"])
	tip = Vector((0, rear - 0.6, top + 1.25))
	b.bar(head + Vector((0, 0.1, 0.05)), tip, 0.15, 0.15, M["paint"])
	b.cyl(0.09, 0.09, 0.2, tip + Vector((-0.1, 0, 0)), M["dark"], seg=8, axis="X")
	hook = Vector((0, rear - 0.62, top + 0.35))
	b.beam(tip, hook, 0.025, M["dark"])
	b.box((0.05, 0.05, 0.18), hook - Vector((0, 0, 0.09)), M["chrome"])
	b.box((0.05, 0.14, 0.05), hook - Vector((0, -0.05, 0.18)), M["chrome"])
	b.cyl(0.15, 0.15, 0.75, (-0.375, bed - 0.55, top + 0.18), M["dark"], seg=10, axis="X")
	b.cyl(0.06, 0.06, 1.35, (s_x * 0.5 - 0.1, bed - 0.1, top), M["chrome"], seg=8)
	# Pare-buffle chromé.
	L2 = c.sz * 0.5
	b.box((s_x * 0.78, 0.08, 0.34), (0, L2 + 0.16, c.gc + 0.24), M["chrome"])
	for sx in (-1, 1):
		b.box((0.06, 0.06, 0.5), (sx * s_x * 0.3, L2 + 0.16, c.gc + 0.3), M["chrome"])
	# Rampe de feux orange sur le toit.
	roof = top + c.cy
	b.box((c.cx * 0.86, 0.3, 0.06), (0, c.cab_y + 0.15, roof + 0.03), M["dark"])
	for k in range(3):
		c.L().box((0.38, 0.22, 0.13), ((k - 1) * 0.52, c.cab_y + 0.15, roof + 0.125), M["amber"])
	# Plateau (tôle striée) entre les coffres.
	b.box((s_x - 0.9, length, 0.02), (0, bed - 0.15 - length * 0.5, top + 0.01), M["trim"])


def armored(c):
	"""Fourgon blindé des Transportes Fortaleza (J8) : caisse d'acier rivetée,
	meurtrières, pare-buffle, gyrophare orange, portes arrière à grosses
	charnières (c'est là qu'on perce)."""
	M = c.M
	b = c.b
	c.body(nose_drop=0.1, tail_drop=0.0, nose_round=0.08, boxy=True)
	cab = 1.35
	zb = c.top
	hw = c.cx * 0.5
	yf = c.cab_y + c.cz * 0.5
	yr = c.cab_y - c.cz * 0.5
	wall = c.cy - 0.1
	zw = zb + c.cy * 0.3
	zr = zb + wall
	g = Builder("Vitres")
	c.gb = g
	rake = 0.25
	prism(b, [(-hw, yf - cab), (hw, yf - cab), (hw, yf), (-hw, yf)], [(-hw, yf - cab), (hw, yf - cab), (hw, yf), (-hw, yf)], zb, zw, M["paint"])
	# Pare-brise étroit derrière une grille, vitres latérales réduites.
	lo = [Vector((-hw * 0.9, yf, zw + 0.05)), Vector((hw * 0.9, yf, zw + 0.05))]
	hi = [Vector((-hw * 0.88, yf - rake, zr - 0.15)), Vector((hw * 0.88, yf - rake, zr - 0.15))]
	g.face([lo[1], lo[0], hi[0], hi[1]], M["glass"])
	for sx in (-1, 1):
		g.face([Vector((sx * hw, yf - 0.1, zw + 0.1)), Vector((sx * hw, yf - cab + 0.2, zw + 0.1)),
				Vector((sx * hw, yf - cab + 0.2, zr - 0.2)), Vector((sx * hw, yf - rake - 0.1, zr - 0.2))], M["glass"])
		b.bar((sx * (hw - 0.05), yf - 0.02, zw), (sx * (hw - 0.05), yf - rake, zr), 0.12, 0.12, M["paint"])
		b.box((0.1, 0.1, zr - zw), (sx * (hw - 0.05), yf - cab + 0.05, (zw + zr) * 0.5), M["paint"])
		# Montants du pare-brise et barreaux de la grille.
	for k in range(5):
		x = (k - 2) * hw * 0.36
		b.bar((x, yf + 0.02, zw + 0.05), (x * 0.98, yf - rake + 0.02, zr - 0.15), 0.03, 0.03, M["dark"])
	# Caisse d'acier, toit, bandeau sous le toit.
	b.box((c.cx, c.cz - cab, wall), (0, (yf - cab + yr) * 0.5, zb + wall * 0.5), M["paint"])
	b.box((c.cx + 0.04, c.cz - rake + 0.02, 0.14), (0, c.cab_y - rake * 0.5, zr + 0.07), M["paint"])
	mid = (yf - cab + yr) * 0.5
	cargo = c.cz - cab
	for sx in (-1, 1):
		# Rivets en rangées, bandeau jaune « FORTALEZA », meurtrières.
		for row in range(3):
			z = zb + 0.15 + row * (wall - 0.3) * 0.5
			for k in range(9):
				y = yf - cab - 0.15 - k * (cargo - 0.3) / 8.0
				b.box((0.03, 0.05, 0.05), (sx * (hw + 0.012), y, z), M["chrome"])
		b.box((0.02, cargo - 0.4, 0.28), (sx * (hw + 0.008), mid, zb + wall * 0.62), M["stripe2"])
		for y in (mid + cargo * 0.25, mid - cargo * 0.25):
			b.box((0.03, 0.22, 0.07), (sx * (hw + 0.015), y, zb + wall * 0.32), M["dark"])
	# Portes arrière : deux battants, grosses charnières, poignée, serrure.
	b.box((0.03, 0.02, wall - 0.1), (0, yr - 0.008, zb + wall * 0.5), M["dark"])
	for sx in (-1, 1):
		for z in (zb + 0.25, zb + wall - 0.25):
			b.box((0.14, 0.06, 0.12), (sx * (hw - 0.08), yr - 0.02, z), M["trim"])
		b.box((0.04, 0.05, 0.3), (sx * 0.12, yr - 0.03, zb + wall * 0.5), M["chrome"])
	b.cyl(0.08, 0.08, 0.05, (0, yr - 0.03, zb + wall * 0.62), M["chrome"], seg=10, axis="Y")
	# Pare-buffle, marchepied, gyrophare orange, antenne radio.
	L2 = c.sz * 0.5
	b.box((c.sx * 0.86, 0.1, 0.36), (0, L2 + 0.18, c.gc + 0.3), M["dark"])
	for sx in (-1, 1):
		b.box((0.08, 0.08, 0.6), (sx * c.sx * 0.32, L2 + 0.18, c.gc + 0.36), M["dark"])
	b.box((c.sx * 0.6, 0.26, 0.06), (0, -L2 - 0.14, c.gc + 0.1), M["trim"])
	roof = zr + 0.14
	b.cyl(0.12, 0.12, 0.06, (0, c.cab_y + c.cz * 0.3, roof + 0.03), M["dark"], seg=10)
	c.L().cyl(0.1, 0.09, 0.16, (0, c.cab_y + c.cz * 0.3, roof + 0.14), M["amber"], seg=10)
	b.bar((hw * 0.7, c.cab_y - c.cz * 0.3, roof), (hw * 0.7, c.cab_y - c.cz * 0.3 - 0.05, roof + 0.9), 0.02, 0.02, M["dark"])
	# Intérieur de la cabine.
	b.box((c.cx - 0.1, cab - 0.1, 0.03), (0, yf - cab * 0.5, zb + 0.02), M["dark"])
	b.box((c.cx - 0.12, 0.32, 0.14), (0, yf - 0.2, zw + 0.07), M["dark"])
	for sx in (-1, 1):
		b.box((c.cx * 0.36, 0.1, (zr - zw) * 0.6), (sx * c.tw * 0.22, yf - cab + 0.18, zw + (zr - zw) * 0.3), M["seat_dark"])
		b.box((c.cx * 0.36, 0.45, 0.12), (sx * c.tw * 0.22, yf - cab + 0.45, zw - 0.02), M["seat_dark"])
	b.box((c.cx - 0.1, 0.05, zr - zb - 0.1), (0, yf - cab + 0.02, (zb + zr) * 0.5), M["dark"])
	b.cyl(0.18, 0.18, 0.03, (-c.tw * 0.22, yf - 0.45, zw + 0.25), M["dark"], seg=10, axis="Y", rot=Matrix.Rotation(-0.7, 4, "X"))
	c.front(lamps="square", lamp_y=c.gc + c.sy * 0.55)
	c.rear(style="tall", lamp_y=c.gc + c.sy * 0.75)
	for sx in (-1, 1):
		b.bar((sx * hw, yf - 0.15, zw + 0.05), (sx * (hw + 0.14), yf - 0.15, zw + 0.12), 0.03, 0.03, M["dark"])
		b.box((0.06, 0.12, 0.22), (sx * (hw + 0.17), yf - 0.17, zw + 0.15), M["dark"])


# --- Retours (4/5) : la fournée des années 80 ---------------------------------------
# Des silhouettes de série qu'on croisait partout : chaque voiture prend sa forme dans
# la clé « shape » de son .tres (le style, lui, reste celui du jeu : sedan, van, offroad).

def top_z(c, y, nd, td, nr):
	"""Hauteur du dessus de la caisse en y (body() avec ces nose_drop, tail_drop, nose_round)."""
	L2 = c.sz * 0.5
	drop = nd if y >= 0 else td
	ya = abs(y)
	full = c.wb * 0.5 + c.R
	if ya >= L2 - nr:
		t = (ya - (L2 - nr)) / max(nr, 1e-3)
		return c.top - drop * (0.35 + 0.65 * t)
	if ya >= full:
		t = (ya - full) / max(L2 - nr - full, 1e-3)
		return c.top - drop * 0.35 * t
	return c.top


def lid_h(t, h0, h1):
	"""Hauteur d'un capot bombé (au-dessus de c.top) à la fraction t de sa longueur."""
	return h1 + (h0 - h1) * math.cos(t * math.pi * 0.5)


def lid(c, y0, y1, h0, h1, w0, w1, m, n=6, base=0.15, z0=None):
	"""Capot ou malle bombés, posés sur la caisse : de y0 (hauteur h0 au-dessus de
	c.top, largeur w0) à y1 (h1, w1), arrondis vers y1."""
	rings = []
	for i in range(n + 1):
		t = i / n
		y = y0 + (y1 - y0) * t
		w = (w0 + (w1 - w0) * t) * 0.5
		ref = c.top if z0 is None else z0
		zt = ref + lid_h(t, h0, h1)
		zb = ref - base
		rings.append([Vector((0, y, zb)), Vector((w, y, zb)), Vector((w, y, zt - 0.07)), Vector((w * 0.75, y, zt)),
				Vector((0, y, zt + 0.01)), Vector((-w * 0.75, y, zt)), Vector((-w, y, zt - 0.07)), Vector((-w, y, zb))])
	c.b.loft(rings, lambda ri, pi, ctr: m, close=True)
	c.b.face(rings[0], m)
	c.b.face(list(reversed(rings[-1])), m)


def flares(c, m, depth=0.12, thick=0.08, k=9, out=0.0):
	"""Ailes rondes autour des passages de roue (arcs de barres)."""
	b = c.b
	for ya in (c.wb * 0.5, -c.wb * 0.5):
		for sx in (-1, 1):
			x = sx * (c.h + out)
			r = c.R + thick * 0.5
			for i in range(k):
				t0 = math.pi * i / k
				t1 = math.pi * (i + 1) / k
				a = (x, ya + r * math.cos(t0), c.wc + r * math.sin(t0))
				bb = (x, ya + r * math.cos(t1), c.wc + r * math.sin(t1))
				b.bar(a, bb, depth, thick, m)


def roof_slab(c, m, roof, inset=0.0):
	"""Toit d'une autre couleur, posé sur celui de cabin(roof=roof)."""
	hw = c.hw * 0.8
	y0 = c.yr + c.rr + 0.06 + inset
	y1 = c.yf - c.fr - 0.06 - inset
	c.b.box((hw * 2.0, max(y1 - y0, 0.1), 0.02), (0, (y0 + y1) * 0.5, c.zr + roof + 0.035), m)


def round_lamp(c, x, y, z, r=0.09, depth=0.1, shell=None):
	"""Phare rond tourné vers l'avant (+Y), dans son boîtier."""
	M = c.M
	c.b.cyl(r + 0.015, r + 0.005, depth, (x, y, z), shell or M["chrome"], seg=12, axis="Y")
	c.L().cyl(r, r, 0.02, (x, y + depth - 0.012, z), M["head"], seg=12, axis="Y")


def bug(c):
	"""Escarabajo : tout en rondeurs, ailes rapportées, phares sur les ailes."""
	M = c.M
	b = c.b
	nd, td, nr = 0.14, 0.14, 0.4
	c.body(nose_drop=nd, tail_drop=td, nose_round=nr, front_lift=0.1, rear_lift=0.08)
	c.cabin(front_rake=0.55, rear_rake=0.95, tumble=0.76, belt=0.08, roof=0.06, b_pillar=False, pillar_w=0.08)
	L2 = c.sz * 0.5
	# Toit en dôme : deux moitiés bombées depuis le milieu.
	ym = (c.yf - c.fr + c.yr + c.rr) * 0.5
	zr = c.zr + 0.085
	w = c.hw * 2.0 * 0.82
	lid(c, ym, c.yf - c.fr - 0.02, 0.07, -0.03, w, w * 0.92, c.M["paint"], n=4, base=0.06, z0=zr)
	lid(c, ym, c.yr + c.rr + 0.02, 0.07, -0.03, w, w * 0.92, c.M["paint"], n=4, base=0.06, z0=zr)
	# Capot avant et capot moteur tout ronds.
	lid(c, c.yf - 0.02, L2 - 0.03, 0.17, -0.1, c.cx * 0.95, c.sx * 0.62, c.M["paint"])
	lid(c, c.yr + c.rr * 0.3, -L2 + 0.03, 0.2, -0.08, c.cx * 0.9, c.sx * 0.62, c.M["paint"])
	c.interior()
	c.front(lamps="none", grille=False)
	c.rear(style="none")
	c.sides(trim_strip=True, doors=1)
	flares(c, M["paint"], depth=0.2, thick=0.13, k=10, out=-0.02)
	L2 = c.sz * 0.5
	run = c.wb - 2.0 * c.R - 0.1
	for sx in (-1, 1):
		# Marchepied entre les ailes.
		b.box((0.16, run, 0.05), (sx * (c.h + 0.02), 0, c.gc + 0.08), M["dark"])
		# Phare rond dans le haut de l'aile avant.
		y = c.wb * 0.5 + c.R * 0.55
		round_lamp(c, sx * (c.h - 0.08), y, c.wc + c.R * 0.8, r=0.085, depth=0.16, shell=M["paint"])
		# Feux arrière en goutte sur les ailes arrière.
		c.L().box((0.08, 0.05, 0.16), (sx * (c.h - 0.08), -c.wb * 0.5 - c.R * 0.6, c.wc + c.R * 0.75), M["tail"])
		c.L().box((0.06, 0.05, 0.05), (sx * (c.h - 0.08), -c.wb * 0.5 - c.R * 0.6, c.wc + c.R * 0.75 - 0.11), M["amber"])
	# Poignée du capot avant, ouïes du moteur à l'arrière.
	ln = L2 - 0.03 - (c.yf - 0.02)
	t = 0.82
	b.box((0.14, 0.05, 0.03), (0, c.yf - 0.02 + ln * t, c.top + lid_h(t, 0.17, -0.1) + 0.01), M["chrome"])
	lr = (c.yr + c.rr * 0.3) - (-L2 + 0.03)
	for k in range(5):
		t = 0.45 + k * 0.08
		b.box((0.4, 0.03, 0.025), (0, c.yr + c.rr * 0.3 - lr * t, c.top + lid_h(t, 0.2, -0.08) + 0.012), M["dark"])


def deuche(c):
	"""Dos Caballos : capot ondulé, toit de toile, phares sur tiges, ailes rapportées."""
	M = c.M
	b = c.b
	nd, td, nr = 0.12, 0.1, 0.3
	c.body(nose_drop=nd, tail_drop=td, nose_round=nr, front_lift=0.08, rear_lift=0.06)
	c.cabin(front_rake=0.3, rear_rake=0.95, tumble=0.84, belt=0.14, roof=0.05, pillar_w=0.06)
	c.interior()
	c.front(lamps="none", grille=True, lamp_y=c.gc + c.sy * 0.45)
	c.rear(style="round", lamp_y=c.gc + c.sy * 0.55)
	c.sides(trim_strip=False, doors=2)
	flares(c, M["paint"], depth=0.16, thick=0.1, k=9, out=-0.01)
	L2 = c.sz * 0.5
	# Capot étroit qui plonge, ondulé : nervures du pare-brise au nez ; malle bombée.
	y0, y1 = c.yf - 0.02, L2 - 0.02
	lid(c, y0, y1, 0.1, -0.12, c.cx * 0.8, c.sx * 0.5, M["paint"])
	lid(c, c.yr + c.rr * 0.5, -L2 + 0.03, 0.22, -0.06, c.cx * 0.85, c.sx * 0.6, M["paint"])
	for k in range(5):
		x = (k - 2.0) * 0.12
		for i in range(4):
			ta, tb = 0.05 + i * 0.22, 0.05 + (i + 1) * 0.22
			b.bar((x, y0 + (y1 - y0) * ta, c.top + lid_h(ta, 0.1, -0.12) + 0.012), (x, y0 + (y1 - y0) * tb, c.top + lid_h(tb, 0.1, -0.12) + 0.012), 0.03, 0.022, M["paint"])
	# Toit de toile (et son rouleau à l'arrière).
	toile = mat("toile", (0.17, 0.18, 0.16))
	roof_slab(c, toile, 0.05, inset=0.05)
	b.cyl(0.06, 0.06, c.cx * 0.75, (-c.cx * 0.375, c.yr + c.rr + 0.12, c.zr + 0.11), toile, seg=8, axis="X")
	# Phares ronds au bout de leurs tiges, au-dessus des ailes avant.
	for sx in (-1, 1):
		y = c.wb * 0.5 + 0.12
		z = c.top + 0.08
		b.bar((sx * 0.3, y - 0.05, top_z(c, y, nd, td, nr)), (sx * (c.h - 0.2), y, z), 0.03, 0.03, M["dark"])
		round_lamp(c, sx * (c.h - 0.2), y + 0.03, z + 0.06, r=0.085, depth=0.14, shell=M["paint"])
		# Clignotants ronds sur les ailes.
		c.L().cyl(0.035, 0.035, 0.03, (sx * (c.h + 0.02), c.wb * 0.5 - c.R - 0.05, c.wc + 0.15), M["amber"], seg=8, axis="X")
		# Marchepied.
		b.box((0.1, c.wb - 2.0 * c.R - 0.1, 0.04), (sx * (c.h + 0.01), 0, c.gc + 0.06), M["dark"])


def cuatro(c):
	"""Cuatro Ele : une boîte honnête, hayon droit, baguettes grises, galerie."""
	M = c.M
	b = c.b
	c.body(nose_drop=0.06, tail_drop=0.01, nose_round=0.1, front_lift=0.05, rear_lift=0.03, boxy=True)
	c.cabin(front_rake=0.4, rear_rake=0.03, tumble=0.95, belt=0.2, roof=0.06, c_pillar=0.12)
	c.interior()
	c.front(lamps="square", grille=True, bumper=M["trim"])
	c.rear(style="tall", lamp_y=c.gc + c.sy * 0.62)
	c.sides(trim_strip=False, doors=2)
	run = c.wb - 2.0 * c.R - 0.1
	for sx in (-1, 1):
		b.box((0.03, run, 0.07), (sx * (c.h + 0.012), 0, c.gc + c.sy * 0.42), M["trim"])
	# Galerie de toit (deux barres, trois traverses).
	roof = c.top + c.cy
	for sx in (-1, 1):
		b.bar((sx * c.cx * 0.4, c.cab_y + c.cz * 0.3, roof + 0.06), (sx * c.cx * 0.4, c.cab_y - c.cz * 0.35, roof + 0.06), 0.035, 0.035, M["dark"])
	for k in range(3):
		b.box((c.cx * 0.8, 0.03, 0.025), (0, c.cab_y + (k - 1) * c.cz * 0.3, roof + 0.08), M["dark"])
	# Grille d'aération devant le pare-brise, joint du hayon.
	b.box((c.cx * 0.7, 0.08, 0.02), (0, c.yf + 0.12, c.top + 0.008), M["dark"])
	b.box((c.cx * 0.9, 0.015, 0.012), (0, -c.sz * 0.5 + 0.02, c.top - 0.02), M["dark"])


def mini_car(c):
	"""Mínimo 1000 : minuscule, toit blanc, phares de rallye, bandes sur le capot."""
	M = c.M
	b = c.b
	c.body(nose_drop=0.07, tail_drop=0.04, nose_round=0.14, front_lift=0.05, rear_lift=0.04, boxy=True)
	c.cabin(front_rake=0.3, rear_rake=0.2, tumble=0.9, belt=0.16, roof=0.06, pillar_w=0.06)
	c.interior(rear_bench=False)
	c.front(lamps="round", grille=True)
	c.rear(style="round")
	c.sides(trim_strip=False, doors=1)
	roof_slab(c, M["white"], 0.06, inset=-0.03)
	L2 = c.sz * 0.5
	for sx in (-1, 1):
		# Phares de rallye sur le pare-chocs, bandes blanches sur le capot.
		round_lamp(c, sx * 0.22, L2 + 0.12, c.gc + 0.3, r=0.065, depth=0.08)
		b.box((0.1, L2 - c.yf - 0.1, 0.01), (sx * 0.16, (L2 + c.yf) * 0.5, c.top + 0.004), M["white"])
		# Nervure soudée au pied du pare-brise et élargisseurs noirs.
		b.box((0.03, 0.03, c.cy * 0.2), (sx * (c.cx * 0.5 + 0.01), c.yf + 0.02, c.top + c.cy * 0.1), M["paint"])
	flares(c, M["dark"], depth=0.06, thick=0.05, k=7, out=0.02)


def ds(c):
	"""Tiburón Diosa : nez de requin, roues arrière carénées, toit clair, clignotants en trompette."""
	M = c.M
	b = c.b
	nd, td, nr = 0.2, 0.1, 0.42
	c.body(nose_drop=nd, tail_drop=td, nose_round=nr, front_lift=0.14, rear_lift=0.06)
	# Long capot en pente douce, malle qui s'effile.
	lid(c, c.cab_y + c.cz * 0.5 - 0.02, c.sz * 0.5 - 0.02, 0.06, -0.22, c.cx * 0.95, c.sx * 0.75, c.M["paint"], n=7)
	lid(c, c.cab_y - c.cz * 0.5 + 0.02, -c.sz * 0.5 + 0.03, 0.06, -0.08, c.cx * 0.95, c.sx * 0.7, c.M["paint"])
	c.cabin(front_rake=0.95, rear_rake=1.5, tumble=0.8, belt=0.12, roof=0.06, pillar_w=0.06)
	c.interior()
	c.front(lamps="round", grille=False, bumper_h=0.1, lamp_y=c.gc + 0.21)
	c.rear(style="none")
	c.sides(trim_strip=True, doors=2)
	roof_slab(c, M["white"], 0.06, inset=-0.02)
	L2 = c.sz * 0.5
	ya = -c.wb * 0.5
	for sx in (-1, 1):
		# Jupe sur la roue arrière (on ne voit que le bas du pneu).
		zlo = c.wc + c.r * 0.66
		b.box((0.035, 2.0 * c.R + 0.06, c.top - 0.06 - zlo), (sx * (c.h + 0.005), ya, (zlo + c.top - 0.06) * 0.5), M["paint"])
		b.box((0.04, 2.0 * c.R + 0.06, 0.02), (sx * (c.h + 0.01), ya, zlo), M["chrome"])
		# Clignotants en trompette au bout du toit.
		c.L().cyl(0.05, 0.035, 0.16, (sx * c.hw * 0.78, c.yr + c.rr - 0.1, c.zr + 0.05), M["amber"], seg=8, axis="Y")
		# Feux arrière discrets sous la malle.
		c.L().box((0.16, 0.03, 0.07), (sx * (c.h - 0.2), -L2 - 0.008, c.top - td - 0.08), M["tail"])
	# Chevrons chromés sur le nez (le sigle de la maison).
	y = L2 - 0.03
	for k in range(2):
		z = c.top - nd - 0.05 - k * 0.05
		b.bar((-0.12, y + 0.02, z), (0, y + 0.03, z + 0.03), 0.02, 0.02, M["chrome"])
		b.bar((0.12, y + 0.02, z), (0, y + 0.03, z + 0.03), 0.02, 0.02, M["chrome"])


def hatch(c):
	"""Golfo GTI : bicorps carré, liseré rouge sur la calandre, élargisseurs, becquet."""
	M = c.M
	b = c.b
	c.body(nose_drop=0.06, tail_drop=0.02, nose_round=0.12, front_lift=0.05, rear_lift=0.04, boxy=True)
	c.cabin(front_rake=0.6, rear_rake=0.4, tumble=0.86, belt=0.2, roof=0.06, c_pillar=0.25)
	c.interior()
	c.front(lamps="round", grille=True, bumper=M["dark"])
	c.rear(style="strip", lamp_y=c.gc + c.sy * 0.66)
	c.sides(trim_strip=False, doors=1)
	L2 = c.sz * 0.5
	zl = c.gc + c.sy * 0.6
	b.box((c.sx - 0.9, 0.04, 0.025), (0, L2 + 0.03, zl + 0.1), M["stripe"])
	run = c.wb - 2.0 * c.R - 0.1
	for sx in (-1, 1):
		b.box((0.02, run, 0.09), (sx * (c.h + 0.008), 0, c.gc + 0.15), M["dark"])
		b.box((0.022, run, 0.02), (sx * (c.h + 0.01), 0, c.gc + 0.2), M["stripe"])
	flares(c, M["dark"], depth=0.07, thick=0.05, k=7, out=0.02)
	b.box((c.cx * 0.88, 0.2, 0.04), (0, c.yr + c.rr - 0.04, c.zr + 0.08), M["dark"])
	b.cyl(0.035, 0.035, 0.22, (c.h * 0.4, -L2 - 0.1, c.gc + 0.05), M["chrome"], seg=6, axis="Y")


def combi(c):
	"""Kombi Paz y Amor : la caisse haute, deux tons, pare-brise en deux, une fleur à la
	place du sigle, une planche de surf sur la galerie."""
	M = c.M
	b = c.b
	c.body(nose_drop=0.0, tail_drop=0.0, nose_round=0.22, front_lift=0.1, rear_lift=0.08, boxy=True)
	white = M["white"]
	zb = c.top
	hw = c.cx * 0.5
	L2 = c.sz * 0.5
	yf = c.cab_y + c.cz * 0.5
	yr = c.cab_y - c.cz * 0.5
	zw = zb + 0.3
	zr = zb + c.cy - 0.14
	rake = 0.12
	rect = [(-hw, yr), (hw, yr), (hw, yf), (-hw, yf)]
	# Ceinture de la couleur de la voiture, jusqu'au bas des vitres.
	prism(b, rect, rect, zb, zw, M["paint"], cap_top=False)
	g = Builder("Vitres")
	c.gb = g
	# Pare-brise en deux, un peu incliné, et son montant central.
	for sx in (-1, 1):
		x0, x1 = sx * 0.03, sx * (hw - 0.05)
		g.face([Vector((x0, yf, zw)), Vector((x1, yf, zw)), Vector((x1 * 0.98, yf - rake, zr)), Vector((x0, yf - rake, zr))][::(1 if sx > 0 else -1)], M["glass"])
	b.bar((0, yf + 0.01, zw), (0, yf - rake + 0.01, zr), 0.06, 0.05, white)
	# Flancs : vitres entre des montants blancs ; vitre arrière.
	panes = [(yf - 0.05, yf - 0.9)]
	y = yf - 1.0
	while y - 0.7 > yr + 0.25:
		panes.append((y, y - 0.7))
		y -= 0.8
	for sx in (-1, 1):
		x = sx * hw
		edges = [yf]
		for p0, p1 in panes:
			ytop0 = yf - rake if p0 > yf - rake else p0
			g.face([Vector((x, p1, zw)), Vector((x, p0, zw)), Vector((x, ytop0, zr)), Vector((x, p1, zr))][::(1 if sx > 0 else -1)], M["glass"])
		# Montants (entre les vitres) et bandeau sous le toit.
		cuts = [yr] + [p for pane in panes for p in pane] + [yf]
		cuts.sort()
		for i in range(0, len(cuts) - 1, 2):
			a, bb = cuts[i], cuts[i + 1]
			if bb - a > 0.01:
				b.box((0.04, bb - a, zr - zw), (sx * (hw - 0.02), (a + bb) * 0.5, (zw + zr) * 0.5), white)
		b.bar((sx * (hw - 0.02), yf - 0.01, zw), (sx * (hw - 0.02), yf - rake, zr), 0.05, 0.05, white)
	b.box((c.cx - 0.04, 0.04, zr - zw), (0, yr + 0.02, (zw + zr) * 0.5), white)
	g.face([Vector((-hw * 0.6, yr - 0.005, zw + 0.1)), Vector((hw * 0.6, yr - 0.005, zw + 0.1)), Vector((hw * 0.6, yr - 0.005, zr - 0.06)), Vector((-hw * 0.6, yr - 0.005, zr - 0.06))][::-1], M["glass"])
	# Toit blanc, bombé.
	top = [(-hw, yr), (hw, yr), (hw, yf - rake), (-hw, yf - rake)]
	inner = [(x * 0.9, y * 0.97) for x, y in top]
	prism(b, top, inner, zr, zr + 0.13, white)
	# Le « V » blanc sur le nez et la fleur à la place du sigle.
	zmid = c.gc + c.sy * 0.25
	for sx in (-1, 1):
		b.bar((sx * (c.h - 0.06), L2 + 0.012, zb + 0.02), (0, L2 + 0.012, zmid), 0.05, 0.03, white)
	b.cyl(0.11, 0.11, 0.02, (0, L2 + 0.015, zb - 0.12), white, seg=12, axis="Y")
	fleur = mat("fleur", (0.95, 0.45, 0.65))
	for k in range(6):
		a = k * math.pi / 3.0
		b.cyl(0.045, 0.045, 0.015, (0.07 * math.cos(a), L2 + 0.026, zb - 0.12 + 0.07 * math.sin(a)), fleur, seg=8, axis="Y")
	b.cyl(0.04, 0.04, 0.02, (0, L2 + 0.03, zb - 0.12), M["orange"], seg=8, axis="Y")
	c.front(lamps="none", grille=False)
	for sx in (-1, 1):
		round_lamp(c, sx * (c.h - 0.22), L2 + 0.0, c.gc + c.sy * 0.45, r=0.09, depth=0.06)
		c.L().box((0.1, 0.03, 0.05), (sx * (c.h - 0.22), L2 + 0.01, c.gc + c.sy * 0.75), M["amber"])
	c.rear(style="round", lamp_y=c.gc + c.sy * 0.7)
	# Intérieur : sol, tableau de bord, banquettes.
	b.box((c.cx - 0.1, c.cz - 0.1, 0.02), (0, c.cab_y, zb + 0.01), M["dark"])
	b.box((c.cx - 0.1, 0.25, 0.14), (0, yf - 0.15, zw - 0.05), M["dark"])
	for k, y in enumerate((yf - 0.85, yf - 2.0, yr + 0.5)):
		b.box((c.cx - 0.2, 0.45, 0.12), (0, y, zb + 0.32), M["seat"])
		b.box((c.cx - 0.2, 0.08, 0.45), (0, y - 0.25, zb + 0.55), M["seat"])
	b.cyl(0.18, 0.18, 0.03, (-c.tw * 0.22, yf - 0.4, zw + 0.15), M["dark"], seg=10, axis="Y", rot=Matrix.Rotation(-1.0, 4, "X"))
	# Galerie et planche de surf.
	roof = zr + 0.13
	for sx in (-1, 1):
		b.bar((sx * hw * 0.82, yf - 0.4, roof + 0.06), (sx * hw * 0.82, yr + 0.3, roof + 0.06), 0.035, 0.035, M["chrome"])
		for y in (yf - 0.5, (yf + yr) * 0.5, yr + 0.4):
			b.box((0.035, 0.035, 0.06), (sx * hw * 0.82, y, roof + 0.03), M["chrome"])
	for y in (yf - 0.6, yr + 0.5):
		b.box((c.cx * 0.85, 0.035, 0.03), (0, y, roof + 0.08), M["chrome"])
	board = mat("planche", (1.0, 0.85, 0.2))
	b.box((0.5, 2.0, 0.06), (0.1, c.cab_y - 0.1, roof + 0.13), board)
	b.box((0.32, 0.35, 0.06), (0.1, c.cab_y + 1.05, roof + 0.13), board)
	b.box((0.06, 2.3, 0.065), (0.1, c.cab_y + 0.05, roof + 0.13), M["stripe"])
	# Grille du moteur, à l'arrière.
	for k in range(6):
		b.box((0.6, 0.02, 0.02), (0, -L2 - 0.006, zb - 0.06 - k * 0.04), M["dark"])
	for sx in (-1, 1):
		for ys in (yf - 0.95, yf - 1.05):
			# La porte avant est au-dessus de la roue : le joint part du haut du passage.
			z0 = c.arch_top + 0.02 if abs(abs(ys) - c.wb * 0.5) < c.R + 0.03 else c.gc + 0.05
			z1 = zb - 0.07
			b.box((0.015, 0.015, z1 - z0), (sx * (c.h + 0.006), ys, (z0 + z1) * 0.5), M["dark"])


def mehari(c):
	"""Meharito Playa : caisse de plastique nervurée, ouverte, pare-brise rabattable,
	arceau, roue de secours sur le capot."""
	M = c.M
	b = c.b
	c.body(nose_drop=0.05, tail_drop=0.02, nose_round=0.1, front_lift=0.06, rear_lift=0.05, boxy=True)
	hw = c.cx * 0.5
	yf = c.cab_y + c.cz * 0.5
	yr = c.cab_y - c.cz * 0.5
	zb = c.top
	c.yf, c.yr, c.zw, c.zr, c.fr, c.rr, c.hw = yf, yr, zb, zb + c.cy, 0.0, 0.0, hw
	# Baquet : plancher, tableau de bord, sièges (interior()).
	c.interior(rear_bench=False)
	b.box((c.cx, 0.25, 0.08), (0, yf - 0.12, zb + 0.04), M["paint"])
	# Pare-brise dans son cadre.
	zh = zb + c.cy * 0.85
	g = Builder("Vitres")
	c.gb = g
	g.face([Vector((-hw + 0.05, yf, zb + 0.06)), Vector((hw - 0.05, yf, zb + 0.06)), Vector((hw - 0.05, yf - 0.18, zh)), Vector((-hw + 0.05, yf - 0.18, zh))], M["glass"])
	for sx in (-1, 1):
		b.bar((sx * (hw - 0.03), yf, zb), (sx * (hw - 0.03), yf - 0.18, zh), 0.05, 0.05, M["dark"])
	b.bar((-hw + 0.03, yf - 0.18, zh), (hw - 0.03, yf - 0.18, zh), 0.05, 0.05, M["dark"])
	# Arceau derrière les sièges, bâche roulée.
	ya = yr + 0.35
	for sx in (-1, 1):
		b.bar((sx * (hw - 0.05), ya, zb), (sx * (hw - 0.08), ya, zb + c.cy), 0.05, 0.05, M["dark"])
	b.bar((-hw + 0.08, ya, zb + c.cy), (hw - 0.08, ya, zb + c.cy), 0.05, 0.05, M["dark"])
	b.cyl(0.08, 0.08, c.cx * 0.8, (-c.cx * 0.4, ya - 0.1, zb + 0.1), mat("toile", (0.17, 0.18, 0.16)), seg=8, axis="X")
	# Flancs nervurés (sans portes : une échancrure sombre).
	for sx in (-1, 1):
		for k in range(3):
			b.box((0.03, c.wb - 2.0 * c.R - 0.1, 0.04), (sx * (c.h + 0.012), 0, c.gc + 0.16 + k * 0.13), M["paint"])
		b.box((0.02, c.cz * 0.55, 0.05), (sx * (c.h + 0.015), c.cab_y + 0.1, zb - 0.02), M["dark"])
	c.front(lamps="square", grille=True, bumper=M["trim"])
	c.rear(style="strip")
	# Roue de secours couchée sur le capot.
	L2 = c.sz * 0.5
	sp = (0, (yf + L2) * 0.5, zb)
	b.cyl(c.r, c.r, c.ww, sp, M["rubber"], seg=14, axis="Z")
	b.cyl(c.r * 0.55, c.r * 0.55, c.ww + 0.02, sp, M["trim"], seg=8, axis="Z")
	for sx in (-1, 1):
		b.bar((sx * c.h, yf - 0.1, zb + 0.06), (sx * (c.h + 0.1), yf - 0.1, zb + 0.12), 0.03, 0.03, M["dark"])
		b.box((0.05, 0.1, 0.09), (sx * (c.h + 0.13), yf - 0.12, zb + 0.14), M["dark"])


def cabrio(c):
	"""Fantasía Rosa : la décapotable d'Enzo Fortuna. Long capot, ailerons, chromes,
	pare-brise incliné, capote repliée, sellerie blanche, flamant en bouchon de radiateur."""
	M = c.M
	b = c.b
	white = M["white"]
	c.body(nose_drop=0.07, tail_drop=0.03, nose_round=0.16, front_lift=0.05, rear_lift=0.05)
	hw = c.cx * 0.5
	yf = c.cab_y + c.cz * 0.5
	yr = c.cab_y - c.cz * 0.5
	zb = c.top
	c.yf, c.yr, c.zw, c.zr, c.fr, c.rr, c.hw = yf, yr, zb, zb + c.cy, 0.0, 0.0, hw
	M["seat"] = white
	M["seat_dark"] = white
	c.interior(rear_bench=True)
	b.box((c.cx, 0.28, 0.07), (0, yf - 0.12, zb + 0.035), M["paint"])
	# Pare-brise dans son cadre chromé.
	zh = zb + c.cy
	lean = 0.34
	g = Builder("Vitres")
	c.gb = g
	g.face([Vector((-hw + 0.05, yf, zb + 0.05)), Vector((hw - 0.05, yf, zb + 0.05)), Vector((hw - 0.12, yf - lean, zh - 0.02)), Vector((-hw + 0.12, yf - lean, zh - 0.02))], M["glass"])
	for sx in (-1, 1):
		b.bar((sx * (hw - 0.03), yf, zb), (sx * (hw - 0.1), yf - lean, zh), 0.05, 0.05, M["chrome"])
	b.bar((-hw + 0.1, yf - lean, zh), (hw - 0.1, yf - lean, zh), 0.05, 0.05, M["chrome"])
	b.box((0.2, 0.03, 0.06), (0, yf - lean - 0.06, zh - 0.06), M["dark"])
	# Rebords de l'habitacle, capote repliée derrière la banquette.
	for sx in (-1, 1):
		b.box((0.08, c.cz - 0.1, 0.06), (sx * (hw - 0.02), c.cab_y, zb + 0.03), M["paint"])
	for k, r in enumerate((0.12, 0.09)):
		b.cyl(r, r, c.cx - 0.1, (-(c.cx - 0.1) * 0.5, yr + 0.1 - k * 0.16, zb + 0.1 - k * 0.02), white, seg=10, axis="X")
	L2 = c.sz * 0.5
	# Ailerons qui montent vers l'arrière, coiffés d'un jonc chromé.
	for sx in (-1, 1):
		x = sx * (c.h - 0.09)
		for k in range(5):
			z = 0.04 + 0.035 * k
			y = yr - 0.05 - (L2 + yr - 0.05) * (k + 0.5) / 5.0
			b.box((0.1, (L2 + yr) / 5.0 + 0.01, z), (x, y, zb + z * 0.5 - 0.01), M["paint"])
		b.bar((x, yr - 0.05, zb + 0.05), (x, -L2 + 0.03, zb + 0.2), 0.03, 0.02, M["chrome"])
		c.L().box((0.09, 0.03, 0.14), (x, -L2 + 0.0, zb + 0.09), M["tail"])
		# Jonc de flanc, rétroviseurs.
		b.box((0.015, c.sz * 0.86, 0.03), (sx * (c.h + 0.008), 0, c.gc + c.sy * 0.72), M["chrome"])
		b.bar((sx * (hw - 0.02), yf - 0.1, zb + 0.05), (sx * (c.h + 0.06), yf - 0.12, zb + 0.13), 0.025, 0.025, M["chrome"])
		b.box((0.12, 0.05, 0.08), (sx * (c.h + 0.08), yf - 0.13, zb + 0.16), M["chrome"])
	c.front(lamps="square", grille=True)
	c.rear(style="strip")
	c.sides(trim_strip=False, doors=1)
	# Flamant chromé au bout du capot.
	b.bar((0, L2 - 0.12, zb - 0.06), (0, L2 - 0.12, zb + 0.08), 0.02, 0.02, M["chrome"])
	b.box((0.04, 0.12, 0.05), (0, L2 - 0.13, zb + 0.09), M["chrome"])
	b.bar((0, L2 - 0.08, zb + 0.1), (0, L2 - 0.05, zb + 0.19), 0.018, 0.018, M["chrome"])
	b.box((0.02, 0.06, 0.02), (0, L2 - 0.03, zb + 0.19), M["chrome"])


CLASSICS = {"bug": bug, "deuche": deuche, "cuatro": cuatro, "mini": mini_car, "ds": ds, "hatch": hatch,
		"combi": combi, "mehari": mehari, "cabrio": cabrio}


BUILDERS = {"sedan": sedan, "taxi": lambda c: sedan(c, taxi=True), "police": lambda c: sedan(c, police=True),
		"wagon": wagon, "sport": sport, "offroad": offroad, "van": van, "tow": tow, "blinde": armored}


def build_car(name, reset=True):
	if reset:
		reset_scene()
	d = read_tres(name)
	c = Car(d)
	shape = d.get("shape", "")
	(CLASSICS[shape] if shape in CLASSICS else BUILDERS[c.style])(c)
	return c.finish()


def build_all(export=True):
	out = {}
	os.makedirs(PROJECT + "models/vehicles", exist_ok=True)
	for name in CAR_FILES:
		objs = build_car(name)
		out[name] = tri_count(objs)
		if export:
			export_glb(PROJECT + "models/vehicles/%s.glb" % name, objs)
	return out


def gallery():
	"""Toutes les voitures côte à côte (pour les regarder dans Blender)."""
	reset_scene()
	x = 0.0
	for name in CAR_FILES:
		objs = build_car(name, reset=False)
		for o in objs:
			o.location.x += x
		x += 3.0
