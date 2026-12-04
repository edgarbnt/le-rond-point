"""La fabrique des personnages, nouvelle méthode (docs/systemes/14-fabrique-des-personnages.md) : essai sur le maire.

Une seule forme continue pour la tête, sculptée par le code (on tire et on pousse une sphère de quadrilatères avec des
retombées douces) ; la bouche creusée dans la peau ; les yeux logés dans leurs orbites ; cheveux, sourcils, moustache et
écharpe faits d'une zone de peau épaissie vers l'extérieur (leur face intérieure est collée à la peau : ils ne peuvent
ni flotter ni s'enfoncer).
"""
import math
import os
import sys

import bpy
import bmesh
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import maquettes as mq  # noqa: E402
import personnages as P  # noqa: E402

N = 72  # quadrilatères par arête de la sphère (assez pour un nez de caricature)


# ---------------------------------------------------------------- la sphère et les déformations

def _sphere():
    """Une sphère de quadrilatères réguliers (cube « sphérifié »)."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=2.0)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=N - 1, use_grid_fill=True)
    for v in bm.verts:
        x, y, z = v.co
        v.co = Vector((x * math.sqrt(max(0, 1 - y * y / 2 - z * z / 2 + y * y * z * z / 3)),
                       y * math.sqrt(max(0, 1 - z * z / 2 - x * x / 2 + z * z * x * x / 3)),
                       z * math.sqrt(max(0, 1 - x * x / 2 - y * y / 2 + x * x * y * y / 3))))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def _bosse(d, k=2):
    """Retombée douce, nulle au-delà de 1 : k = 2 une cloche, k = 4 un dôme à sommet plat (un nez en patate)."""
    return (1 - d ** k) ** 2 if d < 1 else 0.0


class Sculpture:
    """Les déformations d'une tête, évaluées sur la forme de base (un ellipsoïde) : la somme de bosses et de creux."""

    def __init__(self, axes=(0.92, 0.98, 1.08)):
        self.axes = Vector(axes)
        self.bosses = []  # (centre, rayons, amplitude, direction ou None = la normale, k)

    def add(self, c, sig, amp, direction=None, k=2):
        sig = Vector(sig) if not isinstance(sig, (int, float)) else Vector((sig, sig, sig))
        self.bosses.append((Vector(c), sig, amp, Vector(direction).normalized() if direction else None, k))

    def base(self, u):
        """Le point de l'ellipsoïde dans la direction u (unitaire), et sa normale."""
        p = Vector((u.x * self.axes.x, u.y * self.axes.y, u.z * self.axes.z))
        n = Vector((p.x / self.axes.x ** 2, p.y / self.axes.y ** 2, p.z / self.axes.z ** 2)).normalized()
        return p, n

    def point(self, u):
        p, n = self.base(u)
        out = p.copy()
        for c, sig, amp, dr, k in self.bosses:
            d = Vector(((p.x - c.x) / sig.x, (p.y - c.y) / sig.y, (p.z - c.z) / sig.z)).length
            w = _bosse(d, k)
            if w > 0:
                out += (dr if dr is not None else n) * (amp * w)
        return out


def _distance_polyligne(x, z, pts):
    best = 9.0
    for (x0, z0), (x1, z1) in zip(pts, pts[1:]):
        dx, dz = x1 - x0, z1 - z0
        t = max(0.0, min(1.0, ((x - x0) * dx + (z - z0) * dz) / (dx * dx + dz * dz)))
        best = min(best, math.hypot(x - (x0 + t * dx), z - (z0 + t * dz)))
    return best


# ---------------------------------------------------------------- les pièces qui épousent la peau

def coque(name, bm_src, poids, epaisseur, mats, parent, mat_of_face=None, colle=0.006, attribut=None):
    """Une pièce faite d'une zone de peau épaissie : les faces dont tous les sommets ont poids(co) > 0 ; la face
    extérieure est poussée de epaisseur(co) le long de la normale, la face intérieure reste collée sous la peau. Fermée."""
    bm_src.verts.ensure_lookup_table()
    bm_src.normal_update()
    keep = [f for f in bm_src.faces if all(poids(v.co) > 0 for v in f.verts)]
    if not keep:
        return None
    from mathutils.bvhtree import BVHTree
    count = {}
    for f in keep:
        for e in f.edges:
            count[e.index] = count.get(e.index, 0) + 1
    # le bord de la zone suit les carreaux (en marches d'escalier) : on le lisse le long de lui-même, en le reposant
    # sur la peau à chaque pas ; il devient une courbe douce
    pos = {v.index: (v.co.copy(), v.normal.copy()) for f in keep for v in f.verts}
    nb = {}
    for f in keep:
        for e in f.edges:
            if count[e.index] == 1:
                a0, b0 = e.verts[0].index, e.verts[1].index
                nb.setdefault(a0, set()).add(b0)
                nb.setdefault(b0, set()).add(a0)
    tree = BVHTree.FromBMesh(bm_src)
    for _ in range(12):
        new = {}
        for i, ns in nb.items():
            avg = sum((pos[j][0] for j in ns), Vector()) / len(ns)
            q = pos[i][0] * 0.5 + avg * 0.5
            loc, n, _fi, _d = tree.find_nearest(q)
            new[i] = (loc, n) if loc is not None else pos[i]
        pos.update(new)
    bm = bmesh.new()
    outer, inner, vals = {}, {}, {}
    for f in keep:
        for v in f.verts:
            if v.index not in outer:
                co, n = pos[v.index]
                t = epaisseur(v.co)
                outer[v.index] = bm.verts.new(co + n * t)
                inner[v.index] = bm.verts.new(co - n * colle)
                if attribut:
                    vals[outer[v.index]] = vals[inner[v.index]] = attribut[1](v.co)
    for f in keep:
        idx = [v.index for v in f.verts]
        fo = bm.faces.new([outer[i] for i in idx])
        fi = bm.faces.new([inner[i] for i in reversed(idx)])
        if mat_of_face:
            fo.material_index = fi.material_index = mat_of_face(f.calc_center_median())
        for a, b in zip(idx, idx[1:] + idx[:1]):
            e = next(e for e in f.edges if {e.verts[0].index, e.verts[1].index} == {a, b})
            if count[e.index] == 1:
                fw = bm.faces.new([outer[b], outer[a], inner[a], inner[b]])
                if mat_of_face:
                    fw.material_index = fo.material_index
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.verts.index_update()
    order = {v: v.index for v in bm.verts}
    bm.to_mesh(me)
    bm.free()
    if attribut:
        att = me.color_attributes.new(attribut[0], "FLOAT_COLOR", "POINT")
        for v, i in order.items():
            x = vals.get(v, 0.0)
            att.data[i].color = (x, x, x, 1)
    for p in me.polygons:
        p.use_smooth = True
    for m in mats:
        me.materials.append(m)
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    o.parent = parent
    sub = o.modifiers.new("lisse", "SUBSURF")
    sub.levels, sub.render_levels = 1, 2
    return o


def peau_bouche(h):
    """La peau, avec la bouche peinte d'après l'attribut « bouche » (un seuil net sur une valeur douce)."""
    name = "peau_bouche_" + h
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = P.peau(h).copy()
    m.name = name
    nt = m.node_tree
    b = mq._bsdf(m)
    link = next(l for l in nt.links if l.to_socket == b.inputs["Base Color"])
    src = link.from_socket
    att = nt.nodes.new("ShaderNodeAttribute")
    att.attribute_name = "bouche"
    ramp = nt.nodes.new("ShaderNodeMapRange")
    ramp.inputs["From Min"].default_value = 0.48
    ramp.inputs["From Max"].default_value = 0.52
    nt.links.new(att.outputs["Fac"], ramp.inputs["Value"])
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    nt.links.new(ramp.outputs["Result"], mix.inputs[0])
    nt.links.new(src, mix.inputs[6])
    mix.inputs[7].default_value = mq.hexrgb("4a1f1c")
    nt.links.new(mix.outputs[2], b.inputs["Base Color"])
    return m


def tricolore():
    """Bleu, blanc, rouge d'après l'attribut « bande » (0 à 1 en travers de l'écharpe) : des limites nettes et droites."""
    m = bpy.data.materials.get("tricolore")
    if m:
        return m
    m = P.lisse("2a4b8d", 0.55).copy()
    m.name = "tricolore"
    nt = m.node_tree
    b = mq._bsdf(m)
    att = nt.nodes.new("ShaderNodeAttribute")
    att.attribute_name = "bande"
    cur = None
    for lo, col in ((0.0, "c0392b"), (1 / 3, "f2f0ea"), (2 / 3, "2a4b8d")):
        if cur is None:
            rgb = nt.nodes.new("ShaderNodeRGB")
            rgb.outputs[0].default_value = mq.hexrgb(col)
            cur = rgb.outputs[0]
            continue
        rng = nt.nodes.new("ShaderNodeMapRange")
        rng.inputs["From Min"].default_value = lo - 0.01
        rng.inputs["From Max"].default_value = lo + 0.01
        nt.links.new(att.outputs["Fac"], rng.inputs["Value"])
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        nt.links.new(rng.outputs["Result"], mix.inputs[0])
        nt.links.new(cur, mix.inputs[6])
        mix.inputs[7].default_value = mq.hexrgb(col)
        cur = mix.outputs[2]
    nt.links.new(cur, b.inputs["Base Color"])
    return m


def _lisse(t):
    return t * t * (3 - 2 * t) if 0 < t < 1 else (0.0 if t <= 0 else 1.0)


# ---------------------------------------------------------------- la tête du maire

class Bouche:
    """La bouche est une forme pleine, entre la lèvre du haut et celle du bas, autour d'une ligne médiane qui monte aux
    coins (sourire) ou descend (colère). champ(x, z) > 0 dedans, et varie linéairement près du bord : interpolé d'un
    sommet à l'autre, son seuil donne un contour net et courbe. La moustache suit la lèvre du haut."""

    FORMES = {  # largeur, coins, ouverture en haut, en bas, ondulation, penchée
        "neutre": (0.26, 0.02, 0.022, 0.036, 0.0, 0.0),
        "content": (0.34, 0.13, 0.025, 0.11, 0.0, 0.0),
        "fache": (0.25, -0.1, 0.03, 0.045, 0.0, 0.0),
        "hesitant": (0.27, 0.0, 0.022, 0.04, 0.015, 0.04),
    }

    def __init__(self, expr, mz=-0.72):
        self.rond = expr == "surpris"
        self.mz = mz
        self.w, self.lift, self.top, self.bot, self.wave, self.tilt = self.FORMES.get(expr, self.FORMES["neutre"])

    def milieu(self, x):
        t = x / self.w
        return self.mz + self.lift * min(t * t, 1.4) + self.wave * math.sin(x * 18) + self.tilt * max(-1, min(1, t))

    def champ(self, x, z):
        if self.rond:
            return (1 - math.hypot(x / 0.1, (z - self.mz + 0.03) / 0.14)) * 0.1
        t = min(1.0, abs(x) / self.w)
        sh = 1 - t * t
        c = self.milieu(x)
        return min(c + self.top * sh - z, z - (c - self.bot * sh), (self.w - abs(x)) * 0.6)

    def levre_haut(self, x):
        if self.rond:
            return self.mz + 0.12 + 0.05 * x * x
        t = min(1.0, abs(x) / self.w)
        return self.milieu(x) + self.top * (1 - t * t)


SOURCILS = {"neutre": (0.0, 0.1), "content": (0.04, -0.15), "fache": (-0.06, 0.5), "surpris": (0.14, -0.1),
            "hesitant": (0.06, -0.4)}
PAUPIERES = {"neutre": 0.12, "content": 0.22, "fache": 0.35, "surpris": 0.0, "hesitant": 0.25}


def tete_maire(a, head, expr="content"):
    """La tête du maire, en unités de tête (rayon 1, face vers −y) ; renvoie (peau, cheveux)."""
    S = Sculpture()
    # le bas du visage : bajoues, menton ; les joues
    S.add((0, -0.35, -0.6), (0.85, 0.65, 0.42), 0.17)
    S.add((0, -0.8, -0.78), 0.32, 0.06)
    for k in (-1, 1):
        S.add((k * 0.47, -0.72, -0.18), 0.27, 0.09)
        S.add((k * 0.38, -0.9, 0.2), (0.27, 0.36, 0.22), -0.15)  # l'orbite
        S.add((k * 0.37, -0.88, 0.43), (0.26, 0.3, 0.12), 0.05)  # l'arcade
        S.add((k * 0.14, -0.93, -0.22), 0.11, 0.12, (k * 0.3, -1, 0))  # l'aile du nez
        # l'oreille : un lobe tiré vers l'extérieur, à sommet plat
        S.add((k * 0.9, 0.06, 0.02), (0.12, 0.17, 0.27), 0.27, (k, 0.25, 0), 4)
        S.add((k * 1.02, 0.0, 0.03), (0.08, 0.1, 0.16), -0.06, (k, 0, 0))  # le creux de l'oreille
    S.add((0, -0.97, 0.12), (0.11, 0.3, 0.22), 0.17, (0, -1, 0))  # l'arête du nez
    S.add((0, -0.95, -0.12), (0.23, 0.34, 0.23), 0.58, (0, -1, -0.12), 4)  # le nez en patate (de caricature)
    B = Bouche(expr)

    bm = _sphere()
    dirs, fv = {}, {}
    for v in bm.verts:
        u = v.co.normalized()
        dirs[v.index] = u
        p = S.point(u)
        fv[v.index] = -1.0
        if u.y < -0.4:  # la bouche, creusée vers l'intérieur
            f = B.champ(p.x, p.z)
            fv[v.index] = f  # (la couleur se décide avant le creusement, qui déplace les points)
            p += S.base(u)[1] * (-0.05 * _lisse(f / 0.04 + 0.5))
        v.co = p
    bm.normal_update()

    def mouth_v(c):  # 0,5 sur le contour, linéaire autour : le seuil donne un bord net et courbe
        return max(0.0, min(1.0, 0.5 + c / 0.06))
    me = bpy.data.meshes.new("tete_peau")
    bm_copy = bm.copy()
    bm.to_mesh(me)
    for p in me.polygons:
        p.use_smooth = True
    att = me.color_attributes.new("bouche", "FLOAT_COLOR", "POINT")
    for v in me.vertices:
        m_ = mouth_v(fv[v.index]) if fv[v.index] > -1 else 0.0
        att.data[v.index].color = (m_, m_, m_, 1)
    me.materials.append(peau_bouche(a["peau"]))
    skin = bpy.data.objects.new("tete_peau", me)
    bpy.context.collection.objects.link(skin)
    skin.parent = head
    sub = skin.modifiers.new("lisse", "SUBSURF")
    sub.levels, sub.render_levels = 1, 2

    hair_m = P.poil(a["cheveux"])
    lum = sum(int(a["cheveux"][i:i + 2], 16) for i in (0, 2, 4)) / 765.0
    brow_m = P.poil(P.assombrir(a["cheveux"], 0.42 if lum > 0.55 else 0.8))

    # les cheveux : au-dessus d'une ligne qui descend vers la nuque, sauf autour des oreilles ; plus épais en
    # touffes sur les côtés (la couronne grise du maire)
    def hairline(y):
        return 0.74 - 0.66 * _lisse((y + 0.95) / 1.7) - 0.25 * _lisse((y - 0.2) / 0.8)

    def ear_d(c):
        return min((c - Vector((k * 0.95, 0.06, 0.02))).length for k in (-1, 1))

    def hair_w(c):
        wob = 0.05 * math.sin(c.x * 11 + 1.3) + 0.03 * math.sin(c.x * 23)  # la ligne de front, pas une règle
        return min(c.z - hairline(c.y) - wob, ear_d(c) - 0.33)

    def hair_t(c):
        w = hair_w(c)
        t = 0.04 + 0.24 * math.exp(-((abs(c.x) - 0.78) ** 2 + (c.y - 0.2) ** 2 + (c.z - 0.25) ** 2) / 0.06)
        t += 0.1 * math.exp(-(c.x ** 2 + (c.y - 0.85) ** 2 + (c.z + 0.05) ** 2) / 0.12)  # la nuque
        t += 0.05 * max(0.0, math.sin(c.x * 9 + c.z * 3) * math.sin(c.y * 8 + c.z * 5))  # des mèches en touffes
        t += 0.02 * math.sin(c.x * 21 + c.y * 17)
        return 0.004 + max(0.0, t) * _lisse(w / 0.22)
    hair = coque("cheveux", bm_copy, hair_w, hair_t, [hair_m], head)

    # les sourcils : deux zones de peau au-dessus des yeux, épaissies (leur angle dit l'humeur)
    raise_, tilt = SOURCILS.get(expr, SOURCILS["neutre"])
    for k in (-1, 1):
        rz, tl = raise_, tilt
        if expr == "hesitant" and k == 1:
            rz, tl = -0.02, 0.1
        cx, cz = k * 0.39, 0.53 + rz * 1.0
        ang = -k * tl * 1.0  # (bien penchés : l'humeur se lit de loin)

        def brow_w(c, cx=cx, cz=cz, ang=ang):
            if c.y > -0.3:
                return -1
            dx, dz = c.x - cx, c.z - cz
            u = dx * math.cos(ang) + dz * math.sin(ang)
            v = -dx * math.sin(ang) + dz * math.cos(ang)
            return 1 - (u / 0.23) ** 2 - (v / 0.075) ** 2

        coque("sourcil", bm_copy, brow_w, lambda c, f=brow_w: 0.006 + 0.09 * math.sqrt(max(0, f(c))), [brow_m], head)

    # la moustache en brosse : posée sur la lèvre du haut, elle en suit la courbe (remonte quand il sourit, retombe
    # quand il est fâché) et en couvre le bord : la bouche pointe dessous
    def must_w(c):
        if c.y > -0.3 or abs(c.x) > 0.44:
            return -1
        # (elle ne suit qu'un tiers du mouvement des coins : une moustache bouge peu ; son bord bas effleure la lèvre)
        m = B.mz + 0.17 + 0.33 * (B.levre_haut(max(-0.4, min(0.4, c.x))) - B.mz) - 0.06 * c.x * c.x
        return 1 - (c.x / 0.44) ** 2 - ((c.z - m) / 0.085) ** 2
    lip_m = P.poil(P.assombrir(a["cheveux"], 0.78))
    coque("moustache", bm_copy, must_w, lambda c: 0.006 + 0.11 * math.sqrt(max(0, must_w(c))) * (1 + 0.15 * math.sin(c.x * 40)),
          [lip_m], head)

    # les yeux, logés dans leurs orbites
    white = mq.mat("oeil", "f5f3ee", 0.15, noise=0, bump=0)
    pup = mq.mat("pupille", "1a1614", 0.1, noise=0, bump=0)
    lids = PAUPIERES.get(expr, 0.12)
    eye_r = 0.26  # (grands : on lit l'humeur de loin)
    for k in (-1, 1):
        u = Vector((k * 0.38, -0.9, 0.2)).normalized()
        surf = S.point(u)
        n = S.base(u)[1]
        c = surf - n * (eye_r * 0.42)
        P.boule("oeil", eye_r, c, white, head)
        P.boule("pupille", eye_r * 0.46, c + Vector((0, -eye_r * 0.86, -0.01)), pup, head, (1, 0.6, 1))
        lt = tilt * 0.6 if expr != "hesitant" else -0.35
        P.paupiere(eye_r * 1.08, c, eye_r * (0.92 - 1.7 * lids), k * lt, P.peau(a["peau"]), head)
        P.paupiere(eye_r * 1.07, c, -eye_r * 0.62, -k * 0.15, P.peau(a["peau"]), head, bas=True)
    bm.free()
    bm_copy.free()
    return skin, hair


def echarpe(a, root, info, torso):
    """L'écharpe tricolore : une bande du buste épaissie, de l'épaule droite à la hanche gauche (elle l'épouse)."""
    shoulder, waist = info["shoulder"], info["waist"]
    k_ = a.get("carrure", 1)
    top = Vector((-0.11 * k_, 0, shoulder - 0.01))
    bot = Vector((0.2 * k_, 0, waist - 0.07))
    ang = math.atan2(top.z - bot.z, bot.x - top.x)
    nrm = Vector((math.sin(ang), 0, math.cos(ang)))
    c = (top + bot) / 2
    bm = bmesh.new()
    bm.from_mesh(torso.data)
    bm.transform(torso.matrix_basis)
    bm.verts.ensure_lookup_table()
    half = 0.06

    def w(p):
        if not (waist - 0.15 < p.z < shoulder + 0.06) or not (-0.24 * k_ < p.x < 0.3 * k_):
            return -1
        return half - abs((p - c).dot(nrm))

    o = coque("echarpe", bm, w, lambda p: 0.016, [tricolore()], root, None, 0.004,
              ("bande", lambda p: 0.5 + (p - c).dot(nrm) / (2 * half)))
    bm.free()
    return o


def construire(pid="maire", x=0.0, y=0.0, rot=0.0, expr=None):
    a = dict(P.APPARENCES[pid])
    expr = expr or a.get("expression", "neutre")
    root = P.vide("perso_" + a["id"])
    root["apparence"] = a["id"]
    info = P.corps(a, root)
    body = P.realiser([o for o in root.children if o.type == "META"])
    head = P.vide("tete_" + a["id"], root)
    skin, hair = tete_maire(a, head, expr)
    bpy.context.view_layer.update()
    zs = [v.co.z for v in skin.data.vertices]
    chin = min(zs)
    top = max(zs + [v.co.z for v in hair.data.vertices])
    s = P.H_HEAD / (top - chin)
    head.scale = (s, s, s)
    head.location = (0, info["fwd"] * 1.6, P.CHIN - s * chin)
    bpy.context.view_layer.update()
    torso = next(o for o in body if o.name.endswith("haut_m"))
    before = set(bpy.data.objects)
    echarpe(a, root, info, torso)
    for o in set(bpy.data.objects) - before:
        o["objet"] = False
    root.location = (x, y, 0)
    root.rotation_euler.z = rot
    bpy.context.view_layer.update()
    P.MESURES[root.name] = {"mains": [tuple(info["hands"][k][1]) for k in (-1, 1) if info["hands"][k][0] == "repos"],
                            "tete": (top - chin) * s}
    return root
