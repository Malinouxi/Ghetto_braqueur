# Outils communs des modèles Blender de Ghetto Braqueur (low-poly détaillé).
# Exécuté dans Blender (MCP) : exec(open(".../lowpoly.py").read()).
#
# Repère : Blender Z vers le haut, +Y = l'avant du modèle. À l'export glTF, Godot
# reçoit (x, z, -y) : +Y Blender devient −Z dans Godot (l'avant des véhicules).
# Couleurs : la couleur de base de chaque matériau est la couleur de sommet que le
# jeu utilisera (mêmes valeurs que les constantes Color() du code). Matériaux
# « lumiere_* » : allumés la nuit ; « vitre_* » : verre du jeu.

import bpy
import bmesh
import math
from mathutils import Vector, Matrix

_mats = {}


def reset_scene():
	for o in list(bpy.data.objects):
		bpy.data.objects.remove(o, do_unlink=True)
	for m in list(bpy.data.meshes):
		bpy.data.meshes.remove(m)
	for m in list(bpy.data.materials):
		bpy.data.materials.remove(m)
	_mats.clear()


def mat(name, color, emissive=False):
	"""Matériau à couleur unie (r, g, b), réutilisé par nom."""
	if name in _mats:
		return _mats[name]
	m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
	m.use_nodes = True
	bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
	bsdf.inputs["Base Color"].default_value = (color[0], color[1], color[2], 1.0)
	bsdf.inputs["Roughness"].default_value = 0.7
	if emissive:
		bsdf.inputs["Emission Color"].default_value = (color[0], color[1], color[2], 1.0)
		bsdf.inputs["Emission Strength"].default_value = 2.0
	m.diffuse_color = (color[0], color[1], color[2], 1.0)
	_mats[name] = m
	return m


class Builder:
	"""Accumule des faces dans un bmesh, une couleur (matériau) par face."""

	def __init__(self, name):
		self.name = name
		self.bm = bmesh.new()
		self.materials = []

	def _mi(self, m):
		if m not in self.materials:
			self.materials.append(m)
		return self.materials.index(m)

	def face(self, pts, m, flip=False):
		vs = [self.bm.verts.new(Vector(p)) for p in (reversed(pts) if flip else pts)]
		f = self.bm.faces.new(vs)
		f.material_index = self._mi(m)
		return f

	def quad(self, a, b, c, d, m):
		return self.face([a, b, c, d], m)

	def box(self, size, at, m, rot_z=0.0, mtx=None, open_bottom=False):
		"""Pavé centré en `at` (taille x, y, z), tourné de rot_z autour de Z."""
		sx, sy, sz = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5
		c = [Vector((x, y, z)) for z in (-sz, sz) for y in (-sy, sy) for x in (-sx, sx)]
		r = Matrix.Rotation(rot_z, 4, "Z")
		t = Matrix.Translation(Vector(at)) @ r
		if mtx is not None:
			t = mtx @ t
		c = [t @ v for v in c]
		faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
		if open_bottom:
			faces = faces[1:]
		for f in faces:
			self.face([c[i] for i in f], m)

	def cyl(self, r0, r1, h, at, m, seg=8, axis="Z", caps=True, mtx=None, rot=None):
		"""Cylindre (ou cône) de hauteur h, base centrée en `at`, le long de l'axe."""
		rings = []
		for k, (r, z) in enumerate(((r0, 0.0), (r1, h))):
			ring = []
			for i in range(seg):
				a = 2.0 * math.pi * i / seg
				ring.append(Vector((math.cos(a) * r, math.sin(a) * r, z)))
			rings.append(ring)
		basis = Matrix.Identity(4)
		if axis == "X":
			basis = Matrix.Rotation(math.pi * 0.5, 4, "Y")
		elif axis == "Y":
			basis = Matrix.Rotation(-math.pi * 0.5, 4, "X")
		t = Matrix.Translation(Vector(at)) @ (rot if rot is not None else Matrix.Identity(4)) @ basis
		if mtx is not None:
			t = mtx @ t
		rings = [[t @ v for v in ring] for ring in rings]
		for i in range(seg):
			j = (i + 1) % seg
			self.face([rings[0][i], rings[0][j], rings[1][j], rings[1][i]], m)
		if caps:
			if r1 > 0.001:
				self.face(rings[1], m)
			if r0 > 0.001:
				self.face(list(reversed(rings[0])), m)

	def beam(self, a, b, thick, m, seg=4):
		"""Barre ronde (seg côtés) de a à b."""
		a, b = Vector(a), Vector(b)
		d = b - a
		length = d.length
		if length < 1e-4:
			return
		rot = d.to_track_quat("Z", "Y").to_matrix().to_4x4()
		self.cyl(thick * 0.5, thick * 0.5, length, (0, 0, 0), m, seg=seg, caps=False,
				mtx=Matrix.Translation(a) @ rot)

	def bar(self, a, b, w, h, m):
		"""Barre carrée de section w × h de a à b (h le long de Z si possible)."""
		a, b = Vector(a), Vector(b)
		d = b - a
		length = d.length
		if length < 1e-4:
			return
		rot = d.to_track_quat("Y", "Z").to_matrix().to_4x4()
		self.box((w, length, h), (0, length * 0.5, 0), m, mtx=Matrix.Translation(a) @ rot)

	def sphere(self, r, at, m, seg=8, rings=5, scale=(1, 1, 1)):
		pts = []
		for k in range(rings + 1):
			phi = math.pi * k / rings
			row = []
			for i in range(seg):
				a = 2.0 * math.pi * i / seg
				row.append(Vector((math.sin(phi) * math.cos(a) * r * scale[0] + at[0],
						math.sin(phi) * math.sin(a) * r * scale[1] + at[1],
						math.cos(phi) * r * scale[2] + at[2])))
			pts.append(row)
		for k in range(rings):
			for i in range(seg):
				j = (i + 1) % seg
				if k == 0:
					self.face([pts[0][i], pts[1][j], pts[1][i]], m)
				elif k == rings - 1:
					self.face([pts[k][i], pts[k][j], pts[k + 1][i]], m)
				else:
					self.face([pts[k][i], pts[k][j], pts[k + 1][j], pts[k + 1][i]], m)

	def loft(self, rings, m_of_face, close=False):
		"""Relie des anneaux de même taille (listes de points) par des quads.
		m_of_face(i_ring, i_point, centre) donne le matériau."""
		for r in range(len(rings) - 1):
			a, b = rings[r], rings[r + 1]
			n = len(a) if close else len(a) - 1
			for i in range(n):
				j = (i + 1) % len(a)
				pts = [a[i], a[j], b[j], b[i]]
				ctr = sum((Vector(p) for p in pts), Vector()) / 4.0
				self.face(pts, m_of_face(r, i, ctr))

	def finish(self, collection=None, merge=0.0005):
		bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=merge)
		bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
		me = bpy.data.meshes.new(self.name)
		self.bm.to_mesh(me)
		self.bm.free()
		for m in self.materials:
			me.materials.append(m)
		ob = bpy.data.objects.new(self.name, me)
		(collection or bpy.context.scene.collection).objects.link(ob)
		return ob


def finish_open(builder, collection=None):
	"""Comme finish, sans recalculer les normales (surfaces ouvertes déjà orientées)."""
	me = bpy.data.meshes.new(builder.name)
	builder.bm.to_mesh(me)
	builder.bm.free()
	for m in builder.materials:
		me.materials.append(m)
	ob = bpy.data.objects.new(builder.name, me)
	(collection or bpy.context.scene.collection).objects.link(ob)
	return ob


def export_glb(path, objects):
	bpy.ops.object.select_all(action="DESELECT")
	for o in objects:
		o.select_set(True)
	bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
			export_apply=True, export_normals=False, export_materials="EXPORT")


def tri_count(objects):
	n = 0
	for o in objects:
		for p in o.data.polygons:
			n += len(p.vertices) - 2
	return n


def plan_nose(y0, y1, w, nose, k=5, tail=0.0):
	"""Plan (x, y) d'un rouf vu de dessus, dans le sens trigonométrique : arrière
	droit de y0 (coins chanfreinés de `tail`), côtés à ±w/2, avant arrondi sur
	`nose` mètres jusqu'à y1."""
	h = w * 0.5
	pts = [(-h + tail, y0), (h - tail, y0), (h, y0 + tail)]
	for i in range(k + 1):
		a = math.pi * 0.5 * i / k
		pts.append((h * math.cos(a), y1 - nose + nose * math.sin(a)))
	for i in range(1, k + 1):
		a = math.pi * 0.5 + math.pi * 0.5 * i / k
		pts.append((h * math.cos(a), y1 - nose + nose * math.sin(a)))
	pts.append((-h, y0 + tail))
	return pts


def prism(b, bottom, top, z0, z1, m, m_top=None, cap_bottom=False, cap_top=True):
	"""Relie deux plans (même nombre de points) à z0 et z1 : bords, dessus (et
	dessous). Renvoie les points 3D du haut."""
	lo = [Vector((p[0], p[1], z0)) for p in bottom]
	hi = [Vector((p[0], p[1], z1)) for p in top]
	n = len(lo)
	for i in range(n):
		j = (i + 1) % n
		b.face([lo[i], lo[j], hi[j], hi[i]], m)
	if cap_top:
		b.face(hi, m_top or m)
	if cap_bottom:
		b.face(list(reversed(lo)), m)
	return hi


def scale_plan(plan, sx, sy=None, dy=0.0):
	sy = sx if sy is None else sy
	return [(p[0] * sx, p[1] * sy + dy) for p in plan]
