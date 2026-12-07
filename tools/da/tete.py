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
    keep, seen = [], set()
    for f in bm_src.faces:  # (une face en double dans la source n'est gardée qu'une fois)
        key = frozenset(v.index for v in f.verts)
        if key not in seen and all(poids(v.co) > 0 for v in f.verts):
            seen.add(key)
            keep.append(f)
    # un sommet où la zone ne se touche que par un coin (en « nœud papillon ») ferait une pièce ouverte : on retire
    # les faces autour, jusqu'à ce que le bord soit une courbe simple
    while True:
        cnt = {}
        for f in keep:
            for e in f.edges:
                key = frozenset((e.verts[0].index, e.verts[1].index))
                cnt[key] = cnt.get(key, 0) + 1
        deg = {}
        for key, n in cnt.items():
            if n == 1:
                for i in key:
                    deg[i] = deg.get(i, 0) + 1
        pinch = {i for i, d in deg.items() if d > 2}
        if not pinch:
            break
        keep = [f for f in keep if not any(v.index in pinch for v in f.verts)]
    if not keep:
        return None
    from mathutils.bvhtree import BVHTree
    count = {}  # (par paire de sommets : la source peut avoir une arête en double)
    for f in keep:
        for e in f.edges:
            key = frozenset((e.verts[0].index, e.verts[1].index))
            count[key] = count.get(key, 0) + 1
    # le bord de la zone suit les carreaux (en marches d'escalier) : on le lisse le long de lui-même, en le reposant
    # sur la peau à chaque pas ; il devient une courbe douce
    pos = {v.index: (v.co.copy(), v.normal.copy()) for f in keep for v in f.verts}
    nb = {}
    for f in keep:
        for e in f.edges:
            if count[frozenset((e.verts[0].index, e.verts[1].index))] == 1:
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
    walls = set()
    for f in keep:
        idx = [v.index for v in f.verts]
        fo = bm.faces.new([outer[i] for i in idx])
        fi = bm.faces.new([inner[i] for i in reversed(idx)])
        if mat_of_face:
            fo.material_index = fi.material_index = mat_of_face(f.calc_center_median())
        for a, b in zip(idx, idx[1:] + idx[:1]):
            if count[frozenset((a, b))] == 1 and frozenset((a, b)) not in walls:  # (une arête en double dans la source : une paroi)
                walls.add(frozenset((a, b)))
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
        # (les expressions du jeu, ticket #315 : décision de l'auteur du 07/12/2026)
        "endormi": (0.2, -0.02, 0.016, 0.026, 0.0, 0.0),
        "mefiant": (0.23, -0.04, 0.018, 0.03, 0.0, 0.06),
        "ennuye": (0.25, -0.07, 0.018, 0.028, 0.0, 0.0),
        "ebloui": (0.36, 0.16, 0.03, 0.15, 0.0, 0.0),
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
            "hesitant": (0.06, -0.4), "endormi": (-0.03, -0.05), "mefiant": (-0.05, 0.3), "ennuye": (-0.02, -0.2),
            "ebloui": (0.16, -0.18)}
SOURCIL_LEVE = {"hesitant": (-0.02, 0.1), "mefiant": (0.13, -0.25)}  ## le sourcil de gauche à part (un seul levé)
PAUPIERES = {"neutre": 0.12, "content": 0.22, "fache": 0.35, "surpris": 0.0, "hesitant": 0.25, "endormi": 1.15,
             "mefiant": 0.42, "ennuye": 0.48, "ebloui": 0.0}


EX = 0.45  # l'écart des yeux (de l'axe au centre de l'orbite) : les deux yeux ne se touchent pas, le nez passe entre

NEZ = {  # le nez : (centre, rayons, amplitude, direction, forme) ; la forme 4 fait un bout rond et plein
    # (la saillie reste sous 0,45 R : de profil, un nez de caricature, pas un bec)
    "patate": [((0, -0.95, -0.12), (0.23, 0.34, 0.23), 0.52, (0, -1, -0.12), 4)],
    "rond": [((0, -0.95, -0.1), (0.18, 0.3, 0.18), 0.3, (0, -1, -0.1), 4)],
    "long": [((0, -0.95, -0.06), (0.15, 0.3, 0.2), 0.34, (0, -1, -0.15), 4)],
    "pointu": [((0, -0.95, -0.04), (0.14, 0.3, 0.19), 0.32, (0, -1, 0.05), 3)],
    "crochu": [((0, -0.95, 0.04), (0.14, 0.3, 0.2), 0.3, (0, -1, 0.0), 3),
               ((0, -0.95, -0.14), (0.12, 0.3, 0.1), 0.16, (0, -1, -0.6), 3)],
}


def _boucles(n=46):
    """Les centres des boucles d'une permanente : répartis régulièrement sur le haut de la tête (spirale dorée)."""
    out = []
    for i in range(n * 2):
        z = 1 - (i + 0.5) / n
        if z < -0.25:
            break
        r_ = math.sqrt(max(0.0, 1 - z * z))
        ang = i * 2.399963
        out.append(Vector((math.cos(ang) * r_ * 0.95, math.sin(ang) * r_ * 1.0, z * 1.1)))
    return out


BOUCLES = _boucles()


def _hair_shell(style):
    """Une coiffure : (zone, épaisseur) en fonctions du point de peau c (unités de tête)."""
    def ear_d(c):
        return min((c - Vector((k * 0.95, 0.06, 0.02))).length for k in (-1, 1))

    def wob(c):
        return 0.05 * math.sin(c.x * 11 + 1.3) + 0.03 * math.sin(c.x * 23)

    def line(front, side, back):
        def h(y):
            return front - (front - side) * _lisse((y + 0.95) / 1.15) - (side - back) * _lisse((y - 0.2) / 0.8)
        return h

    def meches(c, a=0.05):
        return a * max(0.0, math.sin(c.x * 9 + c.z * 3) * math.sin(c.y * 8 + c.z * 5)) + 0.02 * math.sin(c.x * 21 + c.y * 17)

    if style in ("couronne_pleine", "courte", "brosse", "epis", "chignon", "queue", "permanente_haute"):
        front = {"courte": 0.72, "brosse": 0.72, "epis": 0.7, "chignon": 0.74, "queue": 0.72,
                 "permanente_haute": 0.66}.get(style, 0.74)
        h = line(front, 0.08, -0.3)

        def w(c):
            return min(c.z - h(c.y) - wob(c), ear_d(c) - 0.33)

        def t(c):
            if style == "couronne_pleine":
                v = 0.04 + 0.24 * math.exp(-((abs(c.x) - 0.78) ** 2 + (c.y - 0.2) ** 2 + (c.z - 0.25) ** 2) / 0.06)
                v += 0.1 * math.exp(-(c.x ** 2 + (c.y - 0.85) ** 2 + (c.z + 0.05) ** 2) / 0.12) + meches(c)
            elif style == "brosse":  # le dessus coupé à plat
                v = max(0.04, min(0.22, (1.18 - c.z) / 0.9)) if c.z > 0.5 else 0.05
                v += 0.01 * math.sin(c.x * 30) * math.sin(c.y * 30)
            elif style == "epis":  # des épis pointus, en couronne
                v = 0.06 + meches(c, 0.03)
                for i in range(7):
                    ang = i / 7 * math.tau
                    sp = Vector((math.cos(ang) * 0.45, math.sin(ang) * 0.45 + 0.1, 0.92))
                    v += 0.3 * _bosse((c - sp).length / 0.17)
            elif style == "permanente_haute":  # des boucles : de petits dômes ronds, serrés, beaucoup de volume
                v = 0.14 + 0.13 * max(_bosse((c - q).length / 0.21) for q in BOUCLES)
                v += 0.1 * _lisse((c.z - 0.3) / 0.6)
            elif style in ("chignon", "queue"):  # tirés en arrière, plaqués
                v = 0.045 + meches(c, 0.02)
            else:
                v = 0.06 + meches(c, 0.04)
            return 0.004 + max(0.0, v) * _lisse(w(c) / 0.2)
        return w, t
    if style in ("couronne", "degarni"):  # le dessus chauve, une couronne autour : pas un bandeau
        top, back = (0.5, 0.34) if style == "couronne" else (0.3, 0.06)

        def edge(c):  # le bord haut : au-dessus des oreilles, plus bas sur la nuque, irrégulier (mèches)
            side = abs(c.x) / max(0.2, math.hypot(c.x, c.y))
            return back + (top - back) * side + 0.08 * math.sin(c.y * 9 + c.x * 6) + 0.05 * math.sin(c.x * 21 + c.y * 4)

        def w(c):
            bottom = -0.25 - 0.6 * _lisse((c.y - 0.05) / 0.6)  # derrière, elle descend jusqu'au cou (pas de bandeau)
            front = c.y + 0.08 + 0.04 * math.sin(c.z * 14)  # derrière la tempe (pas de touffe isolée devant l'oreille)
            return min(edge(c) - c.z, c.z - bottom, front, ear_d(c) - 0.3)

        def t(c):
            v = 0.05 + 0.07 * math.exp(-((abs(c.x) - 0.8) ** 2 + (c.y - 0.1) ** 2 + (c.z - 0.1) ** 2) / 0.07)
            v += meches(c, 0.04)
            return 0.004 + max(0.0, v) * _lisse(w(c) / 0.3)
        return w, t
    if style == "carre":  # le carré : une frange haute (le front reste libre), les côtés jusqu'à la mâchoire
        def w(c):
            face = c.y < -0.45 and abs(c.x) < 0.62 and c.z < 0.68 + wob(c) * 0.5
            if face:
                return -1
            return c.z + 0.45  # (il couvre les oreilles)

        def t(c):
            v = 0.09 + 0.1 * _lisse((-c.z + 0.2) / 0.6) + meches(c, 0.02)
            return 0.004 + max(0.0, v) * _lisse(w(c) / 0.12)
        return w, t
    raise ValueError(style)


def tete(a, head, expr="content"):
    """Une tête (unités de tête : rayon 1, face vers −y), d'après son apparence ; renvoie (peau, cheveux)."""
    S = Sculpture()
    b = a.get("ventre", 1.0)
    jowl = max(0.0, (b - 0.8) / 0.6)
    S.add((0, -0.35, -0.6), (0.85, 0.65, 0.42), 0.06 + 0.11 * jowl)  # le bas du visage, les bajoues
    S.add((0, -0.8, -0.78), 0.32, 0.06)
    for k in (-1, 1):
        S.add((k * 0.47, -0.72, -0.18), 0.27, 0.06 + 0.04 * jowl)
        S.add((k * EX, -0.9, 0.2), (0.25, 0.36, 0.22), -0.15)  # l'orbite
        S.add((k * EX, -0.88, 0.43), (0.25, 0.3, 0.12), 0.05)  # l'arcade
        S.add((k * 0.12, -0.93, -0.2), 0.1, 0.09, (k * 0.3, -1, 0))  # l'aile du nez
        S.add((k * 0.9, 0.06, 0.02), (0.12, 0.17, 0.27), 0.27, (k, 0.25, 0), 4)  # l'oreille
        S.add((k * 1.02, 0.0, 0.03), (0.08, 0.1, 0.16), -0.06, (k, 0, 0))
    S.add((0, -0.97, 0.12), (0.11, 0.3, 0.22), 0.15, (0, -1, 0))  # l'arête du nez
    for nz in NEZ[a.get("nez", "rond")]:
        S.add(*nz)
    B = Bouche(expr)

    bm = _sphere()
    fv = {}
    for v in bm.verts:
        u = v.co.normalized()
        p = S.point(u)
        fv[v.index] = -1.0
        if u.y < -0.4:  # la bouche, creusée vers l'intérieur
            f = B.champ(p.x, p.z)
            fv[v.index] = f  # (la couleur se décide avant le creusement, qui déplace les points)
            p += S.base(u)[1] * (-0.05 * _lisse(f / 0.04 + 0.5))
        v.co = p
    bm.normal_update()
    me = bpy.data.meshes.new("tete_peau")
    bm_copy = bm.copy()
    bm.to_mesh(me)
    for p in me.polygons:
        p.use_smooth = True
    att = me.color_attributes.new("bouche", "FLOAT_COLOR", "POINT")
    for v in me.vertices:
        m_ = max(0.0, min(1.0, 0.5 + fv[v.index] / 0.06)) if fv[v.index] > -1 else 0.0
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
    lip_m = P.poil(P.assombrir(a["cheveux"], 0.78))
    style = a["coiffure"]
    hw, ht = _hair_shell(style)
    hair = coque("cheveux", bm_copy, hw, ht, [hair_m], head)
    if style in ("chignon", "queue"):  # le chignon, la queue : un volume fondu, planté dans la coiffure
        g = 1 / P.ratio(2.0)
        blob = mq.Blob("cheveux_volume", hair_m, head, g)
        if style == "chignon":
            u = Vector((0, 0.45, 0.9)).normalized()
            pt, n = S.point(u), S.base(u)[1]
            blob.ell(pt + n * 0.2, 0.32)
        else:
            u = Vector((0, 0.95, 0.3)).normalized()
            pt, n = S.point(u), S.base(u)[1]
            blob.cap(pt + n * 0.02, pt + n * 0.3 + Vector((0, 0.12, -0.75)), 0.15)
            blob.ell(pt + n * 0.05, 0.17)
        P.realiser([blob.obj])

    raise_, tilt = SOURCILS.get(expr, SOURCILS["neutre"])
    for k in (-1, 1):
        rz, tl = raise_, tilt
        if expr in SOURCIL_LEVE and k == 1:
            rz, tl = SOURCIL_LEVE[expr]
        cx, cz = k * (EX + 0.01), 0.53 + rz * 1.0
        ang = -k * tl * 1.0  # (bien penchés : l'humeur se lit de loin)

        def brow_w(c, cx=cx, cz=cz, ang=ang):
            if c.y > -0.3:
                return -1
            dx, dz = c.x - cx, c.z - cz
            u = dx * math.cos(ang) + dz * math.sin(ang)
            v = -dx * math.sin(ang) + dz * math.cos(ang)
            return 1 - (u / 0.23) ** 2 - (v / 0.075) ** 2

        coque("sourcil", bm_copy, brow_w, lambda c, f=brow_w: 0.006 + 0.09 * math.sqrt(max(0, f(c))), [brow_m], head)

    mo = a.get("moustache")
    if mo or a.get("barbe"):
        wid, hh, th = (0.44, 0.085, 0.11) if mo != "fine" else (0.38, 0.05, 0.06)

        def must_w(c):
            if c.y > -0.3 or abs(c.x) > wid:
                return -1
            m = B.mz + 0.17 + 0.33 * (B.levre_haut(max(-0.4, min(0.4, c.x))) - B.mz) - 0.06 * c.x * c.x
            return 1 - (c.x / wid) ** 2 - ((c.z - m) / hh) ** 2
        coque("moustache", bm_copy, must_w,
              lambda c: 0.006 + th * math.sqrt(max(0, must_w(c))) * (1 + 0.15 * math.sin(c.x * 40)), [lip_m], head)
    if a.get("barbe"):  # la barbe : le bas du visage, autour de la bouche (qui reste libre)
        def beard_w(c):
            if c.y > 0.15:
                return -1
            return min(-0.3 - c.z + 0.04 * math.sin(c.x * 12), -B.champ(c.x, c.z) - 0.03)
        coque("barbe", bm_copy, beard_w, lambda c: 0.004 + (0.12 + 0.03 * math.sin(c.x * 17) * math.sin(c.z * 13))
              * _lisse(beard_w(c) / 0.12), [lip_m], head)

    white = mq.mat("oeil", "f5f3ee", 0.15, noise=0, bump=0)
    pup = mq.mat("pupille", "1a1614", 0.1, noise=0, bump=0)
    lids = min(0.85 if expr != "endormi" else 1.15, PAUPIERES.get(expr, 0.12) + a.get("paupieres", 0.0) * (0 if expr in ("surpris", "ebloui") else 1))
    eye_r = 0.235
    eyes = []
    for k in (-1, 1):
        u = Vector((k * EX, -0.9, 0.2)).normalized()
        surf = S.point(u)
        n = S.base(u)[1]
        c = surf - n * (eye_r * 0.42)
        eyes.append(c)
        P.boule("oeil", eye_r, c, white, head)
        P.boule("pupille", eye_r * 0.46, c + Vector((0, -eye_r * 0.86, -0.01)), pup, head, (1, 0.6, 1))
        lt = tilt * 0.6 if expr != "hesitant" else -0.35
        P.paupiere(eye_r * 1.08, c, eye_r * (0.92 - 1.7 * lids), k * lt, P.peau(a["peau"]), head)
        P.paupiere(eye_r * 1.07, c, -eye_r * 0.62, -k * 0.15, P.peau(a["peau"]), head, bas=True)
    lu = a.get("lunettes")
    if lu:
        lunettes(lu, eyes, eye_r, S, head)
    bm.free()
    bm_copy.free()
    return skin, hair


def _surface_y(S, x, z):
    """Le y de la peau (face avant) au point (x, z), par quelques pas de recherche sur la sculpture."""
    u = Vector((x, -0.9, z)).normalized()
    for _ in range(6):
        p = S.point(u)
        u = (u + Vector((x - p.x, 0, z - p.z))).normalized()
    return S.point(u).y


def lunettes(kind, eyes, eye_r, S, head):
    """Les lunettes : chaque verre posé devant son œil, appuyé sur la pommette ; le pont sur le nez ; les branches
    vont jusqu'à la tête, au-dessus de l'oreille (tout touche)."""
    m = P.lisse("2a2622", 0.3, 0.4)
    ring = {"rondes": (0.21, (1, 1, 1)), "carrees": (0.2, (1.12, 1, 0.85)), "demi_lune": (0.19, (1.1, 1, 0.62))}[kind]
    # les verres sont écartés : entre leurs bords intérieurs, au moins GAP (le nez passe, ils ne se touchent jamais)
    GAP = 0.3
    half = ring[0] * ring[1][0] + 0.045
    eyes = [Vector((k * max(abs(c.x), half + GAP / 2), c.y, c.z)) for k, c in zip((-1, 1), eyes)]
    low = -0.12 if kind == "demi_lune" else 0.0
    ys = []
    for k, c in zip((-1, 1), eyes):  # le verre se pose devant la peau tout autour de lui (pas seulement devant l'œil)
        for i in range(24):
            ang = i / 24 * math.tau
            ys.append(_surface_y(S, c.x + math.cos(ang) * ring[0] * ring[1][0], c.z + low + math.sin(ang) * ring[0] * ring[1][2]))
        ys.append(c.y - eye_r)
    cy = min(ys) - 0.04
    for k, c in zip((-1, 1), eyes):
        center = Vector((c.x, cy, c.z + low))
        P.anneau("lunette", ring[0], 0.045, center, m, head, ring[1], (math.pi / 2, 0, 0))
        ear = S.point(Vector((k * 0.95, 0.0, 0.3)).normalized())
        P.tube("branche", center + Vector((k * ring[0] * ring[1][0], 0.02, 0)), ear + Vector((-k * 0.03, 0, 0)), 0.03, m, head)
    nose = S.point(Vector((0, -1, 0.18 + low)).normalized())
    # le pont : un petit arc d'un bord intérieur à l'autre, qui passe au-dessus du nez (il ne traverse pas les verres)
    zb = eyes[0].z + low + 0.03
    xi = abs(eyes[0].x) - ring[0] * ring[1][0] + 0.01
    P.courbe("pont", [Vector((-xi, cy, zb)), Vector((0, cy - 0.02, zb + 0.06)), Vector((xi, cy, zb))], 0.032, m, head)
    P.tube("appui_nez", Vector((0, cy - 0.01, zb + 0.05)), nose, 0.025, m, head)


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


def gilet(a, root, info, torso):
    """Le gilet orange de l'agent : le buste épaissi (sans les manches), deux bandes claires peintes par un attribut."""
    shoulder, waist = info["shoulder"], info["waist"]
    k_ = a.get("carrure", 1)
    bm = bmesh.new()
    bm.from_mesh(torso.data)
    bm.transform(torso.matrix_basis)
    bands = (waist + 0.1, waist + 0.2)

    def w(p):
        return min(p.z - (waist - 0.06), shoulder - 0.03 - p.z, 0.2 * k_ - abs(p.x))

    def stripe(p):
        return max(0.0, min(1.0, 0.5 + max(0.02 - abs(p.z - z) for z in bands) / 0.02))
    o = coque("gilet", bm, w, lambda p: 0.02, [bandes_gilet()], root, None, 0.004, ("bande", stripe))
    bm.free()
    return o


def tablier(a, root, info, body):
    """Le tablier fariné : le devant du buste et des cuisses épaissi (il épouse le ventre) ; un liseré de la touche de
    l'habitant en haut (peint par un attribut)."""
    shoulder, waist = info["shoulder"], info["waist"]
    touche = a.get("touche") or "3e5f8a"
    mat = tablier_mat(touche)
    for part, z0, z1 in (("haut_m", waist - 0.02, shoulder - 0.06), ("bas_m", 0.22, waist + 0.02)):
        src = next((o for o in body if o.name.endswith(part)), None)
        if src is None:
            continue
        bm = bmesh.new()
        bm.from_mesh(src.data)
        bm.transform(src.matrix_basis)

        def w(p, z0=z0, z1=z1):
            if p.y > -0.02:
                return -1
            return min(p.z - z0, z1 - p.z, 0.15 - abs(p.x))

        coque("tablier", bm, w, lambda p: 0.012, [mat], root, None, 0.004,
              ("bande", lambda p: max(0.0, min(1.0, 0.5 + (p.z - (shoulder - 0.1)) / 0.02))))
        bm.free()


def tablier_mat(touche):
    name = "tablier_" + touche
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = mq.mat("tablier_base", "f0ece2", 0.9, noise=0.2, bump=0.2, scale=60).copy()
    m.name = name
    nt = m.node_tree
    b = mq._bsdf(m)
    src = next(l for l in nt.links if l.to_socket == b.inputs["Base Color"]).from_socket
    att = nt.nodes.new("ShaderNodeAttribute")
    att.attribute_name = "bande"
    rng = nt.nodes.new("ShaderNodeMapRange")
    rng.inputs["From Min"].default_value = 0.48
    rng.inputs["From Max"].default_value = 0.52
    nt.links.new(att.outputs["Fac"], rng.inputs["Value"])
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    nt.links.new(rng.outputs["Result"], mix.inputs[0])
    nt.links.new(src, mix.inputs[6])
    mix.inputs[7].default_value = mq.hexrgb(touche)
    nt.links.new(mix.outputs[2], b.inputs["Base Color"])
    return m


def bandes_gilet():
    m = bpy.data.materials.get("gilet_orange")
    if m:
        return m
    m = P.lisse("f08a24", 0.7).copy()
    m.name = "gilet_orange"
    nt = m.node_tree
    b = mq._bsdf(m)
    att = nt.nodes.new("ShaderNodeAttribute")
    att.attribute_name = "bande"
    rng = nt.nodes.new("ShaderNodeMapRange")
    rng.inputs["From Min"].default_value = 0.48
    rng.inputs["From Max"].default_value = 0.52
    nt.links.new(att.outputs["Fac"], rng.inputs["Value"])
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    nt.links.new(rng.outputs["Result"], mix.inputs[0])
    mix.inputs[6].default_value = mq.hexrgb("f08a24")
    mix.inputs[7].default_value = mq.hexrgb("e8e8e0")
    nt.links.new(mix.outputs[2], b.inputs["Base Color"])
    return m


def construire(pid="maire", x=0.0, y=0.0, rot=0.0, expr=None):
    """Un personnage, nouvelle méthode : le corps, la tête d'une pièce mise aux cotes de la table, les vêtements qui
    épousent le corps, les objets dans les mains."""
    a = dict(P.APPARENCES[pid]) if isinstance(pid, str) else dict(pid)
    expr = expr or a.get("expression", "neutre")
    root = P.vide("perso_" + a["id"])
    root["apparence"] = a["id"]
    info = P.corps(a, root)
    body = P.realiser([o for o in root.children if o.type == "META"])
    head = P.vide("tete_" + a["id"], root)
    skin, hair = tete(a, head, expr)
    bpy.context.view_layer.update()
    zs = [v.co.z for v in skin.data.vertices]
    chin = min(zs)
    hz = [v.co.z for o in head.children if o.type == "MESH" and "cheveux" in o.name for v in o.data.vertices]
    top = max(zs + hz)
    s = P.H_HEAD / (top - chin)
    if a.get("chapeau"):  # posé sur le haut réel des cheveux (au milieu)
        mid = [v.co.z for o in (skin, hair) if o for v in o.data.vertices if abs(v.co.x) < 0.3 and abs(v.co.y) < 0.3]
        P.chapeau(a["chapeau"], a, head, 1.05, max(mid) - 0.02)
    head.scale = (s, s, s)
    head.location = (0, info["fwd"] * 1.6, P.CHIN - s * chin)
    bpy.context.view_layer.update()
    torso = next(o for o in body if o.name.endswith("haut_m"))
    worn = set(bpy.data.objects)
    if a.get("signe") == "echarpe":
        echarpe(a, root, info, torso)
    if a.get("signe") == "gilet_orange":
        gilet(a, root, info, torso)
    if a.get("tablier"):
        tablier(a, root, info, body)
    held = set(bpy.data.objects)
    a2 = dict(a)
    if a2.get("signe") in ("echarpe", "gilet_orange"):
        a2["signe"] = None
    a2["tablier"] = False
    P.signes(a2, root, info, body)
    for o in set(bpy.data.objects) - held:
        o["objet"] = True
    root.location = (x, y, 0)
    root.rotation_euler.z = rot
    bpy.context.view_layer.update()
    P.realiser([o for o in P.descendants(root) if o.type in ("META", "CURVE")])
    P.MESURES[root.name] = {"mains": [tuple(info["hands"][k][1]) for k in (-1, 1) if info["hands"][k][0] == "repos"],
                            "tete": (top - chin) * s}
    return root
