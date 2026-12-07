"""Prototype du générateur de personnages (planches du ticket #338, préalable à #313).

Un personnage est décrit en données (tools/da/apparences.json : couleurs, morphologie, coiffure, couvre-chef, signe,
touche de couleur). Il est construit en volumes fondus (métaballes, comme les maquettes de tools/da/maquettes.py),
converti en maillage, puis mis aux cotes de la table (scripts/core/proportions.gd) :
  - la tête (menton → haut des cheveux) fait HEAD_HEIGHT, le menton est à CHARACTER_HEIGHT − HEAD_HEIGHT ;
  - le personnage fait donc CHARACTER_HEIGHT, cheveux compris ; un chapeau dépasse (il n'est pas compté) ;
  - au repos, le centre de la main est à HAND_HEIGHT.
`controle(root)` vérifie ces cotes et le maillage (fermé, aucune face retournée, pied au sol).
Le visage joue : `expression` = neutre, content, fache, surpris, hesitant (sourcils, paupières, bouche).
"""
import json
import math
import os
import random
import re
import sys

import bpy
import bmesh
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import maquettes as mq  # noqa: E402  (matières et volumes des maquettes de référence)

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def _cotes():
    out = {}
    for line in open(os.path.join(ROOT, "scripts", "core", "proportions.gd"), encoding="utf-8"):
        m = re.match(r"const (\w+) := (-?[0-9.]+)", line)
        if m:
            out[m.group(1)] = float(m.group(2))
    return out


COTES = _cotes()
H_TOTAL = COTES["CHARACTER_HEIGHT"]
H_HEAD = COTES["HEAD_HEIGHT"]
H_HAND = COTES["HAND_HEIGHT"]
CHIN = H_TOTAL - H_HEAD
TOL = COTES["TOLERANCE"]

APPARENCES = {p["id"]: p for p in json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "apparences.json"),
                                                     encoding="utf-8"))["personnages"]}

R = 0.255  # rayon nominal de la tête (avant la mise aux cotes)

# ---------------------------------------------------------------- des volumes à la bonne taille
# Une métaballe rend une surface bien plus petite que son rayon (le seuil de 0,6 coupe le champ) : un crâne dessiné
# avec un rayon R n'en faisait que 0,55 R, et tout ce qui était posé dessus (oreilles, nez, moustache, cheveux,
# chapeau, yeux) flottait devant (retour de l'auteur, 04/12/2026). On mesure une fois ce rétrécissement, par raideur,
# et la tête est construite avec des volumes « vrais » : le rayon demandé est le rayon obtenu.

_RATIO = {}


def ratio(stiff):
    """Rayon obtenu / rayon demandé, pour une métaballe seule de cette raideur (mesuré une fois)."""
    if stiff not in _RATIO:
        mb = bpy.data.metaballs.new("etalon")
        mb.threshold = 0.6
        mb.resolution = 0.01
        e = mb.elements.new()
        e.type = "BALL"
        e.radius = 1.0
        e.stiffness = stiff
        o = bpy.data.objects.new("etalon", mb)
        bpy.context.collection.objects.link(o)
        bpy.context.view_layer.update()
        me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
        _RATIO[stiff] = max(v.co.x for v in me.vertices)
        bpy.data.meshes.remove(me)
        bpy.data.objects.remove(o)
        bpy.data.metaballs.remove(mb)
    return _RATIO[stiff]


class Vrai(mq.Blob):
    """La tête, dessinée sur un crâne de rayon R, portée sur le crâne réellement obtenu : les volumes gardent leurs
    rayons (ils rétrécissent comme le crâne) et leurs positions sont rapprochées dans la même proportion ; chaque pièce
    se pose donc sur le crâne au lieu de flotter, et la forme reste celle des maquettes."""

    def ell(self, at, r, size=(1, 1, 1), stiff=2.0):
        return super().ell(Vector(at) * ratio(2.0), r, size, stiff)

    def cap(self, p0, p1, r, stiff=2.0):
        k = ratio(2.0)
        return super().cap(Vector(p0) * k, Vector(p1) * k, r, stiff)

# ---------------------------------------------------------------- matières des personnages


def tissu(h):
    return mq.mat("tissu_" + h, h, 0.85, noise=0.22, bump=0.3, scale=90)


def peau(h):
    return mq.mat("peau_" + h, h, 0.5, sss=0.25, noise=0.08, bump=0.02, scale=30)


def poil(h):
    return mq.mat("cheveux_" + h, h, 0.55, noise=0.4, bump=0.4, scale=60)


def lisse(h, rough=0.45, metal=0.0):
    return mq.mat("lisse_%s_%d" % (h, int(rough * 100)), h, rough, metal, noise=0.06, bump=0.02)


def emission(h, force):
    name = "lum_%s_%d" % (h, int(force * 10))
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = mq._bsdf(m)
    b.inputs["Base Color"].default_value = mq.hexrgb(h)
    b.inputs["Emission Color"].default_value = mq.hexrgb(h)
    b.inputs["Emission Strength"].default_value = force
    return m


def assombrir(h, f):
    c = [int(h[i:i + 2], 16) for i in (0, 2, 4)]
    return "".join("%02x" % max(0, min(255, int(v * f))) for v in c)


# ---------------------------------------------------------------- petits outils

def vide(name, parent=None):
    o = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(o)
    o.parent = parent
    return o


def piece(o, parent):
    o.parent = parent
    return o


def boule(name, r, at, m, parent, scale=(1, 1, 1), rot=(0, 0, 0)):
    o = mq.ball(name, r, at, m, scale)
    o.rotation_euler = rot
    return piece(o, parent)


def tube(name, a, b, r, m, parent, verts=12):
    a, b = Vector(a), Vector(b)
    d = b - a
    o = mq.cyl(name, r, d.length, (a + b) / 2, m, verts)
    o.rotation_euler = Vector((0, 0, 1)).rotation_difference(d).to_euler()
    return piece(o, parent)


def bloc(name, size, at, m, parent, rot=(0, 0, 0), bevel=0.01):
    o = mq.box(name, size, at, m, 0, bevel)
    o.rotation_euler = rot
    return piece(o, parent)


def anneau(name, major, minor, at, m, parent, scale=(1, 1, 1), rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=40, minor_segments=10,
                                     location=at)
    o = bpy.context.object
    o.name = name
    o.data.materials.append(m)
    bpy.ops.object.shade_smooth()
    o.scale = scale
    o.rotation_euler = rot
    return piece(o, parent)


def courbe(name, pts, r, m, parent):
    """Un trait en volume (bouche) : une courbe lisse à travers les points, fermée aux deux bouts."""
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = r
    cu.bevel_resolution = 4
    cu.use_fill_caps = True
    sp = cu.splines.new("BEZIER")
    sp.bezier_points.add(len(pts) - 1)
    for p, q in zip(sp.bezier_points, pts):
        p.co = q
        p.handle_left_type = p.handle_right_type = "AUTO"
    o = bpy.data.objects.new(name, cu)
    bpy.context.collection.objects.link(o)
    o.data.materials.append(m)
    return piece(o, parent)


def realiser(objs):
    """Métaballes et courbes → maillages (lisses), à la même place."""
    dg = bpy.context.evaluated_depsgraph_get()
    out = []
    for o in list(objs):
        if o.type == "META":
            o.data.resolution = o.data.render_resolution
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    for o in list(objs):
        if o.type not in ("META", "CURVE"):
            continue
        ev = o.evaluated_get(dg)
        me = bpy.data.meshes.new_from_object(ev)
        if len(me.vertices) == 0:  # un membre d'une famille de métaballes : sa géométrie est chez la mère
            bpy.data.meshes.remove(me)
            bpy.data.objects.remove(o)
            continue
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(me)
        bm.free()
        for p in me.polygons:
            p.use_smooth = True
        no = bpy.data.objects.new(o.name.split(".")[0] + "_m", me)
        bpy.context.collection.objects.link(no)
        if len(me.materials) == 0:
            for s in o.material_slots:
                me.materials.append(s.material)
        no.parent = o.parent
        no.matrix_basis = o.matrix_basis.copy()
        no["chapeau"] = o.get("chapeau", False)
        no["objet"] = o.get("objet", False)
        bpy.data.objects.remove(o)
        out.append(no)
    bpy.context.view_layer.update()
    return out


def descendants(o):
    out = []
    for c in o.children:
        out.append(c)
        out += descendants(c)
    return out


def sommets_monde(o):
    dg = bpy.context.evaluated_depsgraph_get()
    ev = o.evaluated_get(dg)
    me = ev.to_mesh()
    mw = o.matrix_world
    pts = [mw @ v.co for v in me.vertices]
    ev.to_mesh_clear()
    return pts


# ---------------------------------------------------------------- le corps

def bras(pose, k, S, sw, fwd, b):
    """Coude et centre de la main d'un bras, selon sa pose (k : −1 à droite du personnage, +1 à gauche)."""
    V = Vector
    if pose == "repos":
        return S + V((k * 0.035, 0.015, -0.10)), V((k * (sw + 0.075), fwd * 0.5 - 0.01, H_HAND))
    if pose == "geste":
        return S + V((k * 0.09, -0.09, -0.07)), S + V((k * 0.13, -0.27, 0.03))
    if pose == "dos":
        return S + V((k * 0.04, 0.10, -0.10)), V((k * 0.07, 0.19, 0.47))
    if pose == "croises":
        return V((k * (sw + 0.05), -0.08, 0.53)), V((-k * 0.07, -0.23, 0.585 + 0.025 * k))
    if pose == "sous_bras":
        return S + V((k * 0.05, 0.03, -0.10)), V((k * (sw + 0.05), -0.14, 0.52))
    if pose == "devant":
        return V((k * (sw + 0.03), -0.10, 0.53)), V((k * 0.15, -0.29 - 0.06 * max(0, b - 1), 0.58))
    if pose == "leve":
        return S + V((k * 0.09, -0.03, 0.11)), S + V((k * 0.10, -0.06, 0.28))
    if pose == "epaule":
        return S + V((k * 0.10, -0.10, -0.07)), S + V((k * 0.03, -0.14, 0.06))
    if pose in ("canne", "pelle"):
        return S + V((k * 0.06, -0.05, -0.09)), V((k * (sw + 0.12), -0.16, 0.48))
    if pose == "tablette":
        return S + V((k * 0.05, -0.02, -0.11)), V((k * 0.08, -0.27, 0.60))
    if pose == "poche":
        return S + V((k * 0.05, 0.03, -0.10)), V((k * (sw + 0.03), -0.03, 0.44))
    raise ValueError(pose)


def corps(a, root):
    b = a.get("ventre", 1.0)
    k_ = a.get("carrure", 1.0)
    voute = a.get("voute", 0.0)
    skin = mq.Blob("peau", peau(a["peau"]), root)
    haut = mq.Blob("haut", tissu(a["haut"]), root, 1.45)
    bas = mq.Blob("bas", tissu(a["bas"]), root, 1.4)
    leg, waist, shoulder = 0.40, 0.44, 0.72
    fwd = -0.05 * voute
    sw = 0.17 * k_
    lr = 0.08
    jupe = a.get("jupe")
    shoes = lisse(a.get("chaussures", "1f1a17"), 0.35)
    for k in (-1, 1):
        if jupe:  # sous la jupe : des jambes en collant (la couleur du bas, assombrie)
            leg_m = mq.Blob("jambe", tissu(assombrir(a["bas"], 0.55)) if jupe is True else peau(a["peau"]), root, 1.3)
            leg_m.cap((k * 0.08, 0, 0.30), (k * 0.1, 0.0, 0.1), lr * 0.62)
        elif a.get("manteau"):  # sous le long manteau, seul le bas des jambes dépasse (rien ne le traverse)
            bas.cap((k * 0.1, 0.01, 0.2), (k * 0.105, 0.0, 0.1), lr * 0.8)
        else:
            bas.cap((k * 0.09, 0, leg), (k * 0.1, 0.01, leg * 0.52), lr)
            bas.cap((k * 0.1, 0.01, leg * 0.52), (k * 0.105, 0.0, 0.1), lr * 0.8)
        if a.get("bottes"):
            bm_ = mq.Blob("botte", lisse(a["chaussures"], 0.3), root, 1.3)
            bm_.cap((k * 0.105, 0.0, 0.07), (k * 0.105, 0.0, 0.24), 0.075)
            bm_.ell((k * 0.105, -0.06, 0.055), 0.08, (0.95, 1.6, 0.7))
        else:
            boule("chaussure", 0.085, (k * 0.105, -0.06, 0.055), shoes, root, (0.85, 1.6, 0.6))
    if not a.get("manteau"):
        bas.ell((0, 0, leg + 0.02), 0.17, (1.0 * k_, 0.75, 0.6))
    if jupe:  # la jupe (ou la robe) : un cône doux de la taille au genou
        bottom = 0.24 if jupe is True else 0.17
        n = 5
        for i in range(n):
            t = i / (n - 1)
            z = waist - t * (waist - bottom)
            bas.ell((0, 0.0, z), 0.135 + 0.04 * t, (1.0 * k_ + 0.08 * t, 0.8, 0.7))
    # le buste
    haut.cap((0, 0, waist + 0.03), (0, fwd, shoulder - 0.12), 0.15 * k_)
    if b >= 0.95:
        haut.ell((0, -0.05 * b + fwd * 0.3, waist + 0.08), 0.17 * b, (0.95, 0.85, 0.8), 2.5)
    haut.cap((-sw, fwd, shoulder - 0.08), (sw, fwd, shoulder - 0.08), 0.07)
    if a.get("manteau"):  # le long manteau : jusqu'au genou, un peu évasé
        for i in range(4):
            t = i / 3
            haut.ell((0, 0.01, waist - t * 0.24), 0.155 + 0.03 * t, (k_ * 1.05, 0.8, 0.7))
    if a.get("capuche"):
        haut.ell((0, 0.13 - fwd, shoulder + 0.02), 0.11, (1.4, 0.8, 0.75))
    skin.cap((0, fwd, shoulder - 0.04), (0, fwd * 1.3, 0.88), 0.085)  # (un cou qui porte la grosse tête)
    # les bras
    hands = {}
    poses = a.get("bras", ["repos", "repos"])
    for k, pose in zip((-1, 1), poses):
        S = Vector((k * (sw + 0.03), fwd, shoulder - 0.08))
        E, Hc = bras(pose, k, S, sw, fwd, b)
        wrist = Hc + (E - Hc).normalized() * 0.04
        haut.cap(S, E, 0.055)
        haut.cap(E, wrist, 0.047)
        skin.ell(Hc, 0.052, (0.85, 0.75, 1.0))
        hands[k] = (pose, Hc.copy(), E.copy())
    return {"hands": hands, "fwd": fwd, "sw": sw, "waist": waist, "shoulder": shoulder, "belly": b}


# ---------------------------------------------------------------- la tête et le visage

EXPRESSIONS = {
    # sourcils : hauteur (×R), inclinaison (+ : bout intérieur en bas, l'air fâché) ; paupières : fermeture (0 à 1) ;
    # bouche : forme ; regard : décalage des pupilles
    "neutre": {"sourcils": (0.0, 0.08), "paupieres": 0.12, "bouche": "neutre", "regard": (0, 0)},
    "content": {"sourcils": (0.05, -0.18), "paupieres": 0.22, "bouche": "sourire", "regard": (0, 0)},
    "fache": {"sourcils": (-0.07, 0.55), "paupieres": 0.38, "bouche": "fache", "regard": (0, 0)},
    "surpris": {"sourcils": (0.17, -0.12), "paupieres": 0.0, "bouche": "o", "regard": (0, 0)},
    "hesitant": {"sourcils": (0.07, -0.42), "paupieres": 0.25, "bouche": "hesitant", "regard": (0.25, -0.15)},
}


def coiffure(style, hair, r):
    """Les coiffures, dessinées sur le crâne (ellipsoïde de centre (0, 0, 0,05 R), demi-axes 0,92 / 0,98 / 1,08 R) : une
    calotte un peu plus grande que lui, décalée vers l'arrière et le haut, laisse le front libre au-dessus des sourcils."""
    c = style

    def calotte(z=0.25, grow=1.03, flat=1.0, stiff=2.0, y=0.16):
        # (reculée : la ligne des cheveux passe vers 0,75 R ; le front reste de la peau, les sourcils se lisent)
        hair.ell((0, r * y, r * z), r * grow, (0.98, 1.03, 0.98 * flat), stiff)

    def cotes(z=0.02, size=0.34):
        for k in (-1, 1):
            hair.ell((k * r * 0.86, r * 0.22, r * z), r * size, (0.6, 1.1, 1.0))
        hair.ell((0, r * 0.82, r * z), r * 0.5, (1.4, 0.55, 0.85))
    if c in ("couronne", "degarni"):
        cotes()
    elif c == "couronne_pleine":
        calotte(0.28, 1.0)
        cotes(0.1, 0.36)
    elif c == "chignon":
        calotte()
        hair.ell((0, r * 0.5, r * 1.15), r * 0.38, (1.0, 1.0, 0.9))
    elif c == "epis":
        calotte()
        for i in range(7):
            a = (i / 7) * math.tau
            x, y = math.cos(a) * r * 0.42, math.sin(a) * r * 0.42 + r * 0.1
            hair.cap((x, y, r * 1.0), (x * 1.3, y * 1.3, r * 1.32), r * 0.14, 2.5)
    elif c == "courte":
        calotte()
        hair.ell((0, r * 0.5, -r * 0.1), r * 0.7, (1.25, 0.75, 1.0))
    elif c == "brosse":
        calotte(0.36, 1.0, 0.82, 3.0)
        hair.ell((0, r * 0.5, -r * 0.1), r * 0.7, (1.25, 0.75, 1.0))
    elif c == "queue":
        calotte()
        hair.cap((0, r * 1.0, r * 0.35), (0, r * 1.35, -r * 0.5), r * 0.18)
        hair.ell((0, r * 1.38, -r * 0.62), r * 0.2)
    elif c == "carre":
        calotte(0.25, 1.06)
        for k in (-1, 1):
            hair.ell((k * r * 0.8, r * 0.12, -r * 0.35), r * 0.45, (0.6, 1.05, 1.3))
        hair.ell((0, r * 0.62, -r * 0.3), r * 0.62, (1.45, 0.65, 1.1))
        hair.ell((0, -r * 0.62, r * 0.88), r * 0.38, (1.5, 0.45, 0.38))  # la frange, haute : le front se voit
    elif c == "permanente_haute":
        calotte()
        for j in range(10):
            a = j / 10 * math.tau
            hair.ell((math.cos(a) * r * 0.86, math.sin(a) * r * 0.78 + r * 0.22, r * 0.55), r * 0.42)
        for j in range(6):
            a = j / 6 * math.tau + 0.3
            hair.ell((math.cos(a) * r * 0.48, math.sin(a) * r * 0.44 + r * 0.22, r * 1.05), r * 0.38)
        hair.ell((0, r * 0.25, r * 1.25), r * 0.4)
        for k in (-1, 1):
            hair.ell((k * r * 0.88, r * 0.25, -r * 0.05), r * 0.36)
    else:
        raise ValueError(c)


def chapeau(kind, a, head, r, top):
    """Un couvre-chef, posé sur le haut réel de la tête (top, mesuré) ; il dépasse de la cote (il n'est pas compté)."""
    objs = []
    touche = a.get("touche") or "6d5f4d"
    if kind == "beret":
        m = tissu(touche)
        objs.append(boule("beret", r * 0.66, (r * 0.1, r * 0.08, top - r * 0.08), m, head, (1.05, 1.05, 0.33), (0.05, 0.26, 0)))
        objs.append(tube("queue_beret", (r * 0.15, r * 0.1, top + r * 0.08), (r * 0.17, r * 0.1, top + r * 0.18), r * 0.035, m, head))
    elif kind in ("casquette_agent", "casquette_envers"):
        col = assombrir(a["haut"], 0.85) if kind == "casquette_agent" else touche
        m = tissu(col)
        objs.append(boule("casquette", r * 0.9, (0, r * 0.06, top - r * 0.36), m, head, (1.0, 1.05, 0.52)))
        vy = -r * 0.85 if kind == "casquette_agent" else r * 0.9
        objs.append(boule("visiere", r * 0.6, (0, vy, top - r * 0.42), m, head, (0.85, 0.8, 0.08),
                          (0.12 if kind == "casquette_agent" else -0.12, 0, 0)))
    elif kind in ("feutre", "paille"):
        if kind == "feutre":
            m, band, brim = tissu("4a4038"), tissu(touche), r * 1.2
        else:
            m = mq.mat("paille", "d8b56a", 0.9, noise=0.45, bump=0.6, scale=180)
            band, brim = tissu(touche), r * 1.36
        objs.append(mq.cyl("calotte", r * 0.76, r * 0.46, (0, r * 0.04, top - r * 0.02), m, 32))
        objs.append(boule("dessus", r * 0.76, (0, r * 0.04, top + r * 0.2), m, head, (1, 1, 0.22)))
        objs.append(mq.cyl("bord", brim, r * 0.05, (0, r * 0.02, top - r * 0.24), m, 48))
        objs.append(mq.cyl("ruban", r * 0.775, r * 0.1, (0, r * 0.04, top - r * 0.17), band, 32))
        for o in objs:
            o.parent = head
    for o in objs:
        o["chapeau"] = True
    return objs


def paupiere(radius, at, cut, slope, m, parent, bas=False):
    """Une demi-sphère fermée : la sphère est coupée par le plan z = cut + slope·x (repère de l'œil), on garde le haut."""
    bpy.ops.mesh.primitive_uv_sphere_add(radius=radius, location=(0, 0, 0), segments=32, ring_count=16)
    o = bpy.context.object
    o.name = "paupiere"
    bm = bmesh.new()
    bm.from_mesh(o.data)
    no = Vector((-slope, 0, 1)).normalized()
    if bas:  # la paupière du bas : on garde ce qui est sous le plan
        no = -no
    res = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, cut), plane_no=no,
                                 clear_inner=True)
    edges = [e for e in res["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
    bmesh.ops.holes_fill(bm, edges=edges)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(o.data)
    bm.free()
    for p in o.data.polygons:
        p.use_smooth = True
    o.data.materials.append(m)
    o.location = at
    return piece(o, parent)


def visage(a, head, r, expr, skin_obj, hair_obj, lip_obj=None):
    """Yeux, paupières, sourcils, lunettes et bouche, posés sur la surface de la tête (déjà en maillage)."""
    e = dict(EXPRESSIONS[expr])
    eye_r = r * 0.27  # (de grands yeux : on lit l'humeur de loin)
    white = mq.mat("oeil", "f5f3ee", 0.15, noise=0, bump=0)
    pup = mq.mat("pupille", "1a1614", 0.1, noise=0, bump=0)
    lum = sum(int(a["cheveux"][i:i + 2], 16) for i in (0, 2, 4)) / 765.0
    brow_m = poil(assombrir(a["cheveux"], 0.42 if lum > 0.55 else 0.8))
    lid_m = peau(a["peau"])
    lids = min(0.85, e["paupieres"] + a.get("paupieres", 0.0) * (0.0 if expr == "surpris" else 1.0))
    raise_, tilt = e["sourcils"]
    gx, gz = e["regard"]
    targets = [o for o in (skin_obj, hair_obj, lip_obj) if o is not None]

    def surf(x, z, objs=None):
        best = None
        for o in (objs or targets):
            ok, loc, _n, _i = o.ray_cast(Vector((x, -2.0, z)), Vector((0, 1, 0)))
            if ok and (best is None or loc.y < best):
                best = loc.y
        return best if best is not None else -r * 0.45

    eye_fronts = []
    for k in (-1, 1):
        # l'œil est posé sur la surface réelle du visage (les métaballes rétrécissent le volume), enfoncé de moitié
        ex, ez = k * r * 0.37, r * 0.2
        ey = surf(ex, ez, [skin_obj]) + eye_r * 0.45
        eye_fronts.append(ey - eye_r)
        boule("oeil", eye_r, (ex, ey, ez), white, head)
        pr = r * (0.105 if expr == "surpris" else 0.125)
        boule("pupille", pr, (ex * 0.95 + gx * r * 0.12, ey - eye_r * 0.86, ez - r * 0.01 + gz * r * 0.1), pup, head,
              (1, 0.6, 1))
        # la paupière du haut : une coque de peau autour de l'œil, coupée par un plan qui descend (et penche avec les
        # sourcils : le coin intérieur plus bas, l'air fâché ; plus haut, l'air inquiet)
        cut = eye_r * (0.92 - 1.7 * lids)
        lt = tilt * 0.6 if expr != "hesitant" else -0.35
        paupiere(eye_r * 1.08, (ex, ey, ez), cut, k * lt, lid_m, head)
        paupiere(eye_r * 1.07, (ex, ey, ez), -eye_r * 0.62, -k * 0.15, lid_m, head, bas=True)
        # le sourcil : épais et marqué (on le lit de loin)
        rz, tl = raise_, tilt
        if expr == "hesitant" and k == 1:  # l'hésitation : un sourcil monte, l'autre pas
            rz, tl = -0.02, 0.12
        bz = ez + eye_r * 1.25 + r * rz * 1.4
        o = boule("sourcil", r * 0.21, (ex * 1.05, surf(ex * 1.05, bz) + r * 0.07, bz), brow_m,
                  head, (2.0, 0.62, 0.62),
                  (0, -k * tl, 0))
    # les lunettes
    lu = a.get("lunettes")
    if lu:
        m = lisse("2a2622", 0.3, 0.4)
        if lu == "demi_lune":  # basses, on regarde par-dessus
            gy = min(eye_fronts) - r * 0.03
            for k in (-1, 1):
                anneau("lunette", r * 0.28, r * 0.04, (k * r * 0.37, gy, r * 0.02), m, head, (1.15, 1, 0.62),
                       (math.pi / 2, 0, 0))
                tube("branche", (k * r * 0.66, gy + r * 0.02, r * 0.04), (k * r * 0.95, gy + r * 0.6, r * 0.2), r * 0.028, m, head)
            tube("pont", (-r * 0.12, gy - r * 0.03, r * 0.05), (r * 0.12, gy - r * 0.03, r * 0.05), r * 0.03, m, head)
        else:
            sc = (1.0, 1, 1.0) if lu == "rondes" else (1.18, 1, 0.82)
            gy = min(eye_fronts) - r * 0.04
            for k in (-1, 1):
                anneau("lunette", r * 0.36, r * 0.045, (k * r * 0.37, gy, r * 0.2), m, head, sc, (math.pi / 2, 0, 0))
                tube("branche", (k * r * 0.72, gy + r * 0.02, r * 0.22), (k * r * 0.95, gy + r * 0.6, r * 0.22), r * 0.03, m, head)
            tube("pont", (-r * 0.06, gy - r * 0.02, r * 0.24), (r * 0.06, gy - r * 0.02, r * 0.24), r * 0.035, m, head)
    # la bouche : posée sur la surface (peau, barbe ou moustache), sous le nez

    mz = -r * (0.56 if a.get("moustache") else 0.5)
    if a.get("barbe"):
        mz = -r * 0.55
    mouth = mq.mat("bouche", "4a1f1c", 0.6, noise=0.05, bump=0)
    shape = e["bouche"]
    if shape == "o":
        y = surf(0, mz - r * 0.03)
        boule("bouche_o", r * 0.18, (0, y + r * 0.05, mz - r * 0.05), mouth, head, (0.82, 0.45, 1.15))
    else:
        w = r * (0.42 if shape == "sourire" else 0.32)
        prof = {"neutre": [0.03, 0.0, -0.01, 0.0, 0.03], "sourire": [0.16, 0.03, 0.0, 0.03, 0.16],
                "fache": [-0.1, -0.005, 0.03, -0.005, -0.1], "hesitant": [0.04, -0.03, 0.02, -0.04, -0.01]}[shape]
        tilt = 0.05 if shape == "hesitant" else 0.0
        pts = []
        for i, dz in enumerate(prof):
            x = -w + i * w / 2
            z = mz + r * dz + tilt * x
            pts.append(Vector((x, surf(x, z) + r * 0.03, z)))
        courbe("bouche", pts, r * (0.085 if shape == "sourire" else 0.072), mouth, head)


def tete(a, head, expr):
    r = R
    skin = Vrai("tete", peau(a["peau"]), head)
    b = a.get("ventre", 1.0)
    skin.ell((0, 0, r * 0.05), r, (0.92, 0.98, 1.08))
    skin.ell((0, -r * 0.25, -r * 0.45), r * 0.7, (0.9 + 0.1 * b, 0.95, 0.7))
    nez = a.get("nez", "rond")
    if nez == "rond":
        skin.ell((0, -r * 0.95, -r * 0.08), r * 0.25, (0.85, 1.25, 0.9), 3.0)
    elif nez == "patate":
        skin.ell((0, -r * 0.97, -r * 0.12), r * 0.31, (0.95, 1.2, 0.95), 3.0)
    elif nez == "long":
        skin.ell((0, -r * 1.02, -r * 0.06), r * 0.22, (0.72, 1.8, 0.85), 3.0)
    elif nez == "pointu":
        skin.ell((0, -r * 1.0, -r * 0.02), r * 0.21, (0.65, 1.7, 0.8), 3.0)
    elif nez == "crochu":
        skin.ell((0, -r * 0.92, r * 0.02), r * 0.21, (0.6, 1.3, 1.1), 3.0)
        skin.ell((0, -r * 1.12, -r * 0.12), r * 0.18, (0.75, 1.1, 1.0), 3.0)
    for k in (-1, 1):
        skin.ell((k * r * 0.92, 0.02, 0), r * 0.2, (0.45, 0.8, 1.15), 3.0)
    hair = Vrai("cheveux", poil(a["cheveux"]), head)
    coiffure(a["coiffure"], hair, r)
    hair_lip = Vrai("moustache", poil(a["cheveux"]), head)  # moustache et barbe : posées sur la mâchoire
    mo = a.get("moustache")
    if mo == "brosse":
        for k in (-1, 1):
            hair_lip.ell((k * r * 0.28, -r * 0.98, -r * 0.36), r * 0.2, (1.6, 0.62, 0.55), 3.0)
    elif mo == "fine":
        for k in (-1, 1):
            hair_lip.ell((k * r * 0.23, -r * 1.0, -r * 0.34), r * 0.12, (1.8, 0.5, 0.45), 3.0)
    if a.get("barbe"):
        hair_lip.ell((0, -r * 0.45, -r * 0.62), r * 0.5, (1.1, 0.85, 0.7))
        for k in (-1, 1):
            hair_lip.ell((k * r * 0.6, -r * 0.2, -r * 0.35), r * 0.35, (0.6, 1.0, 1.2))
            hair_lip.ell((k * r * 0.25, -r * 0.98, -r * 0.34), r * 0.15, (1.6, 0.6, 0.55), 3.0)
    meshes = realiser([o for o in head.children if o.type == "META"])
    skin_o = next(o for o in meshes if "tete" in o.name)
    hair_o = next((o for o in meshes if "cheveux" in o.name), None)
    lip_o = next((o for o in meshes if "moustache" in o.name), None)
    rk = r * ratio(2.0)  # le rayon réel du crâne : le visage et le chapeau se règlent sur lui
    visage(a, head, rk, expr, skin_o, hair_o, lip_o)
    if a.get("chapeau"):
        top = max(v.co.z for o in (skin_o, hair_o) if o is not None for v in o.data.vertices if abs(v.co.x) < r * 0.3)
        chapeau(a["chapeau"], a, head, rk, top)
    return skin_o, hair_o


# ---------------------------------------------------------------- les signes (objets et gestes)

def _surface_y(objs, x, z):
    best = None
    for o in objs:
        inv = o.matrix_world.inverted()
        org = inv @ Vector((x, -2.0, z))
        d = (inv.to_3x3() @ Vector((0, 1, 0))).normalized()
        ok, loc, _n, _i = o.ray_cast(org, d)
        if ok:
            w = o.matrix_world @ loc
            if best is None or w.y < best:
                best = w.y
    return best


def _largeur(objs, z, y=0.0):
    """Demi-largeur (x) et demi-profondeur (y) du buste à la hauteur z (par lancer de rayons)."""
    def cast(org, d):
        best = None
        for o in objs:
            inv = o.matrix_world.inverted()
            ok, loc, _n, _i = o.ray_cast(inv @ org, (inv.to_3x3() @ d).normalized())
            if ok:
                w = o.matrix_world @ loc
                dist = (w - org).length
                best = dist if best is None or dist < best else best
        return best
    hx = 2.0 - (cast(Vector((2.0, y, z)), Vector((-1, 0, 0))) or 2.0)
    fy = 2.0 - (cast(Vector((0, -2.0, z)), Vector((0, 1, 0))) or 2.0)
    by = 2.0 - (cast(Vector((0, 2.0, z)), Vector((0, -1, 0))) or 2.0)
    return hx, fy, by


def signes(a, root, info, body):
    hands = info["hands"]
    touche = a.get("touche")
    sig = a.get("signe")
    waist, shoulder, b = info["waist"], info["shoulder"], info["belly"]
    torso = [o for o in body if "haut" in o.name]
    Rh = hands[-1][1]
    Lh = hands[1][1]
    if sig == "echarpe":  # l'écharpe tricolore, en bandoulière (de l'épaule droite à la hanche gauche)
        # le plan de coupe va de l'épaule droite (−x) à la hanche gauche (+x) : l'anneau en est la section du buste
        _hx, fy, by = _largeur(torso, waist + 0.1)
        top = Vector((-0.11 * a.get("carrure", 1), 0, shoulder - 0.01))
        bot = Vector((0.2 * a.get("carrure", 1), 0, waist - 0.07))
        half = (bot - top).length / 2
        ang = math.atan2(top.z - bot.z, bot.x - top.x)
        c = (top + bot) / 2
        depth = (fy + by) / 2 * 1.05
        for i, col in enumerate(["2a4b8d", "f2f0ea", "c0392b"]):
            off = Vector((math.sin(ang), 0, math.cos(ang))) * 0.036 * (i - 1)
            anneau("echarpe", half, 0.02, (c.x + off.x, (by - fy) / 2, c.z + off.z), lisse(col, 0.55), root,
                   (1.0, depth / half, 1.0), (0, ang, 0))
    if sig == "badge":  # le badge au bout de son cordon
        hx, fy, by = _largeur(torso, shoulder - 0.06)
        anneau("cordon", 0.075, 0.009, (0, -fy * 0.55, shoulder - 0.05), lisse("2d55a5", 0.6), root, (1.0, 1.3, 1.0),
               (0.95, 0, 0))
        y = _surface_y(torso, 0.0, 0.57) or -0.18
        bloc("badge", (0.075, 0.012, 0.095), (0, y - 0.012, 0.57), lisse("f2f0ea", 0.35), root, (0.12, 0, 0), 0.006)
        bloc("badge_bande", (0.076, 0.013, 0.025), (0, y - 0.013, 0.605), lisse("2d55a5", 0.4), root, (0.12, 0, 0), 0.004)
    if sig == "dossier":
        bloc("dossier", (0.27, 0.03, 0.36), (Rh.x - 0.06, Rh.y + 0.06, Rh.z + 0.02), lisse("9cc58f", 0.6), root,
             (0.1, 0.0, -0.35), 0.006)
        bloc("etiquette", (0.12, 0.032, 0.05), (Rh.x - 0.06, Rh.y + 0.05, Rh.z + 0.12), lisse("f2f0ea", 0.5), root,
             (0.1, 0, -0.35), 0.003)
    if sig == "gilet_orange":
        g = mq.Blob("gilet", lisse("f08a24", 0.7), root, 1.6)
        g.cap((0, 0, waist + 0.03), (0, info["fwd"], shoulder - 0.12), 0.152 * a.get("carrure", 1))
        if b >= 0.95:
            g.ell((0, -0.05 * b, waist + 0.08), 0.172 * b, (0.95, 0.85, 0.8), 2.5)
        gil = realiser([g.obj])
        for z in (waist + 0.1, waist + 0.2):
            hx, fy, by = _largeur(gil, z)
            anneau("bande", 1.0, 0.016, (0, (by - fy) / 2, z), lisse("e8e8e0", 0.3), root,
                   (hx + 0.004, (fy + by) / 2 + 0.004, 1.0))
    if a.get("signe") == "gilet_orange" or "pelle" in (hands[-1][0], hands[1][0]):
        k = -1 if hands[-1][0] == "pelle" else 1
        H = hands[k][1]
        wood = mq.mat("manche", "8a6440", 0.6, noise=0.3, bump=0.2, scale=20)
        tube("manche", (H.x + k * 0.02, H.y, 0.12), (H.x, H.y, H.z + 0.12), 0.017, wood, root)
        tube("poignee", (H.x - 0.06, H.y, H.z + 0.12), (H.x + 0.06, H.y, H.z + 0.12), 0.02, wood, root)
        boule("pelle", 0.1, (H.x + k * 0.02, H.y - 0.01, 0.12), lisse("4a4f55", 0.35, 0.8), root, (0.8, 0.13, 1.2), (0.15, 0, 0))
    if sig == "canne":
        H = hands[-1][1]
        wood = mq.mat("canne", "5a3a24", 0.4, noise=0.2, bump=0.1, scale=20)
        tube("canne", (H.x - 0.04, H.y - 0.04, 0.0 + 0.012), (H.x, H.y, H.z + 0.03), 0.014, wood, root)
        anneau("crosse", 0.04, 0.014, (H.x + 0.035, H.y, H.z + 0.04), wood, root, (1, 1, 1), (math.pi / 2, 0, 0))
    if sig == "fontaine":  # la maquette de sa fontaine, brandie bien haut
        H = Lh
        st = mq.mat("pierre_claire", "d9cfbc", 0.8, noise=0.25, bump=0.3, scale=40)
        base = H.z + 0.04
        mq.cyl("f_base", 0.085, 0.04, (H.x, H.y, base), st, 24).parent = root
        mq.cyl("f_colonne", 0.022, 0.12, (H.x, H.y, base + 0.07), st, 12).parent = root
        mq.cyl("f_vasque", 0.07, 0.025, (H.x, H.y, base + 0.13), st, 24).parent = root
        mq.cyl("f_colonne2", 0.014, 0.07, (H.x, H.y, base + 0.17), st, 12).parent = root
        mq.cyl("f_vasque2", 0.042, 0.02, (H.x, H.y, base + 0.2), st, 20).parent = root
        boule("f_eau", 0.022, (H.x, H.y, base + 0.23), lisse("7fb0d8", 0.1), root, (1, 1, 1.6))
    if a["id"] == "monique" and touche:  # le collier de perles vertes
        for i in range(11):
            ang = math.pi * (0.15 + 0.7 * i / 10)
            boule("perle", 0.017, (math.cos(ang) * 0.095, info["fwd"] - math.sin(ang) * 0.1 - 0.02, shoulder - 0.02 - math.sin(ang) * 0.03),
                  lisse(touche, 0.3), root)
    if sig == "tablette":
        H = Lh
        bloc("tablette", (0.2, 0.012, 0.15), (H.x - 0.05, H.y - 0.01, H.z + 0.03), lisse("2a2a30", 0.3), root, (-0.85, 0, 0.15),
             0.008)
        bloc("ecran", (0.18, 0.006, 0.13), (H.x - 0.05, H.y - 0.006, H.z + 0.036), emission("bcd8f5", 2.0), root,
             (-0.85, 0, 0.15), 0.002)
    if touche and a["id"] == "nadia":  # le casque autour du cou
        m = lisse(touche, 0.35)
        anneau("casque", 0.115, 0.014, (0, -0.01, shoulder + 0.02), m, root, (1.0, 0.95, 1.0), (0.25, 0, 0))
        for k in (-1, 1):
            mq.cyl("ecouteur", 0.045, 0.04, (k * 0.115, -0.04, shoulder + 0.0), m, 20, rot=(0, math.pi / 2, 0)).parent = root
    if a["id"] == "jean_pierre" and touche:  # le nœud papillon
        y = (_surface_y(torso, 0, shoulder - 0.02) or -0.12)
        m = lisse(touche, 0.5)
        for k in (-1, 1):
            boule("noeud", 0.03, (k * 0.03, y - 0.015, shoulder - 0.02), m, root, (1.2, 0.5, 0.8))
        boule("noeud_c", 0.016, (0, y - 0.02, shoulder - 0.02), m, root)
    if sig == "fourche":  # la fourche sur l'épaule
        H = Lh
        d = Vector((0.06, 0.55, 0.83)).normalized()
        a0, a1 = H - d * 0.3, H + d * 0.72
        wood = mq.mat("manche", "8a6440", 0.6, noise=0.3, bump=0.2, scale=20)
        tube("manche_f", a0, a1, 0.016, wood, root)
        metal = lisse("4a4f55", 0.35, 0.8)
        side = Vector((1, 0, 0))
        tube("traverse", a1 - side * 0.09, a1 + side * 0.09, 0.012, metal, root)
        for i in range(4):
            o = a1 + side * (-0.075 + i * 0.05)
            tube("dent", o, o + d * 0.24, 0.008, metal, root)
    if touche and a["id"] == "sylvie":  # le foulard lavande
        anneau("foulard", 0.085, 0.032, (0, info["fwd"], shoulder + 0.01), tissu(touche), root)
        boule("noeud_f", 0.045, (0, info["fwd"] - 0.1, shoulder - 0.04), tissu(touche), root, (1, 0.6, 1.3))
    if sig == "skate":
        H = Rh
        wood = mq.mat("planche", "a0703f", 0.5, noise=0.3, bump=0.1, scale=15)
        o = bloc("skate", (0.022, 0.62, 0.18), (H.x - 0.05, H.y + 0.12, H.z + 0.02), wood, root, (0.55, 0, 0), 0.02)
        for s in (-1, 1):
            for t in (-1, 1):
                c = Vector((H.x - 0.074, H.y + 0.12 + s * 0.2 * math.cos(0.55), H.z + 0.02 + s * 0.2 * math.sin(0.55)))
                c += Vector((0, -t * 0.06 * math.sin(0.55), t * 0.06 * math.cos(0.55)))
                mq.cyl("roue", 0.028, 0.03, c, lisse("e6e1d6", 0.4), 16, rot=(0, math.pi / 2, 0)).parent = root
    if sig == "baguettes":
        H = Rh
        pain = mq.mat("pain", "c98d45", 0.75, noise=0.35, bump=0.5, scale=25)
        for i in range(3):
            o = H + Vector((-0.02 - i * 0.03, 0.02, -0.02 + i * 0.02))
            d = Vector((-0.25, -0.75, 0.6)).normalized()
            tube("baguette", o - d * 0.28, o + d * 0.3, 0.028, pain, root)
        bloc("papier", (0.12, 0.1, 0.12), H + Vector((-0.05, 0.03, 0.0)), lisse("efe8dc", 0.8), root, (0.6, 0.0, 0.3), 0.02)
    if sig == "cabas":  # le cabas au bout du bras, un poireau qui dépasse
        H = Rh
        m = tissu(touche or "8a6f5a")
        bloc("cabas", (0.2, 0.12, 0.22), (H.x, H.y, H.z - 0.14), m, root, (0, 0, 0.1), 0.035)
        anneau("anse", 0.07, 0.009, (H.x, H.y, H.z - 0.04), m, root, (1, 1, 1.2), (math.pi / 2, 0, 0.1))
        tube("poireau", (H.x + 0.03, H.y - 0.02, H.z - 0.1), (H.x + 0.06, H.y - 0.03, H.z + 0.2), 0.022,
             mq.mat("poireau", "e6e8d0", 0.6), root)
        tube("poireau_vert", (H.x + 0.06, H.y - 0.03, H.z + 0.18), (H.x + 0.09, H.y - 0.04, H.z + 0.34), 0.03,
             mq.mat("poireau_vert", "5f8a3a", 0.7), root)
    if sig == "chien":  # le chien en laisse (sa couleur : le collier)
        H = Rh
        poil_c = mq.mat("chien_" + a.get("chien", "8a6a4a"), a.get("chien", "8a6a4a"), 0.8, noise=0.3, bump=0.3, scale=50)
        c = mq.Blob("chien", poil_c, root)
        dx, dy = H.x - 0.38, -0.32
        c.cap((dx - 0.14, dy, 0.17), (dx + 0.14, dy, 0.17), 0.075)
        for sx in (-1, 1):
            for sy in (-1, 1):
                c.cap((dx + sx * 0.12, dy + sy * 0.04, 0.15), (dx + sx * 0.12, dy + sy * 0.045, 0.03), 0.028)
        c.ell((dx - 0.2, dy, 0.27), 0.075, (1.15, 0.9, 0.95))
        c.ell((dx - 0.28, dy, 0.25), 0.04, (1.3, 0.8, 0.8))
        c.cap((dx + 0.15, dy, 0.2), (dx + 0.25, dy, 0.3), 0.02)
        for sy in (-1, 1):
            boule("oreille_chien", 0.035, (dx - 0.18, dy + sy * 0.05, 0.31), poil_c, root, (0.7, 0.5, 1.4), (sy * 0.4, 0, 0))
        boule("truffe", 0.016, (dx - 0.32, dy, 0.255), mq.mat("pupille", "1a1614", 0.1), root)
        col = tissu(touche or "b5523e")
        anneau("collier", 0.05, 0.012, (dx - 0.15, dy, 0.24), col, root, (1, 1, 1), (0, 0.9, 0))
        a0, a1 = Vector((H.x, H.y, H.z - 0.02)), Vector((dx - 0.12, dy, 0.25))
        mid = (a0 + a1) / 2 - Vector((0, 0, 0.06))
        courbe("laisse", [a0, mid, a1], 0.006, col, root)
    if a.get("tablier"):  # le tablier fariné, qui suit le ventre ; son liseré a la couleur de Bernard
        t = mq.Blob("tablier", mq.mat("tablier", "f0ece2", 0.9, noise=0.2, bump=0.2, scale=60), root, 1.0)
        rows = []
        for i in range(9):
            z = 0.24 + i * 0.05
            rows.append([z, _surface_y(torso, 0.0, z) or 0.0])
        front = min(range(len(rows)), key=lambda i: rows[i][1])
        for i in range(front):  # sous le ventre, il tombe droit
            rows[i][1] = rows[front][1] + 0.012 * (front - i)
        for z, y in rows:
            t.ell((0, y + 0.03, z), 0.07, (2.7, 0.3, 1.1), 2.0)
        if touche:
            y = _surface_y(torso, 0.0, 0.66) or -0.18
            tube("liseré", (-0.13, y - 0.005, 0.655), (0.13, y - 0.005, 0.655), 0.012, tissu(touche), root)
            anneau("bretelle", 0.09, 0.01, (0, -0.06, shoulder - 0.02), tissu(touche), root, (1, 1.2, 1), (0.6, 0, 0))
    if a.get("cravate") and touche:
        c = mq.Blob("cravate", tissu(touche), root, 1.0)
        for i in range(6):
            z = shoulder - 0.04 - i * 0.045
            y = _surface_y(torso, 0.0, z) or -0.18
            c.ell((0, y + 0.004, z), 0.032 + 0.004 * i, (1.0, 0.35, 1.5))
    if sig == "plan":  # le grand plan déplié, tenu à deux mains
        mid = (Rh + Lh) / 2
        up = Vector((0, math.sin(0.45), math.cos(0.45)))  # la feuille penche vers lui (il la lit)
        front = Vector((0, -math.cos(0.45), math.sin(0.45)))
        bloc("plan", (0.5, 0.006, 0.34), mid + up * 0.12, mq.mat("plan", "dbe6ef", 0.85, noise=0.1, bump=0), root,
             (-0.45, 0, 0), 0.002)
        bleu = lisse("3d6ea8", 0.7)
        for i in range(4):
            bloc("trait", (0.38 - i * 0.07, 0.006, 0.012), mid + up * (0.04 + 0.05 * i) + front * 0.004, bleu, root,
                 (-0.45, 0, 0), 0)
    bpy.context.view_layer.update()


# ---------------------------------------------------------------- construire et contrôler

MESURES = {}  # racine -> mesures de construction (mains au repos, hauteur de tête), pour controle()


def construire(pid, x=0.0, y=0.0, rot=0.0, expr=None, override=None):
    """Construit un personnage (face à −y en local), aux cotes de la table. Renvoie la racine."""
    a = dict(APPARENCES[pid]) if isinstance(pid, str) else dict(pid)
    if override:
        a.update(override)
    expr = expr or a.get("expression", "neutre")
    root = vide("perso_" + a["id"])
    root["apparence"] = a["id"]
    info = corps(a, root)
    body = realiser([o for o in root.children if o.type == "META"])
    head = vide("tete_" + a["id"], root)
    skin_o, hair_o = tete(a, head, expr)
    # la mise aux cotes : du menton (bas de la peau) au haut des cheveux (sans chapeau)
    zs = [p.z for p in sommets_monde(skin_o)]
    tops = zs + ([p.z for p in sommets_monde(hair_o)] if hair_o else [])
    chin, top = min(zs), max(tops)
    s = H_HEAD / (top - chin)
    head.scale = (s, s, s)
    head.location = (0, info["fwd"] * 1.6, CHIN - s * chin)
    bpy.context.view_layer.update()
    before = set(bpy.data.objects)
    signes(a, root, info, body)
    for o in set(bpy.data.objects) - before:
        o["objet"] = True
    realiser([o for o in descendants(root) if o.type in ("META", "CURVE")])
    root.location = (x, y, 0)
    root.rotation_euler.z = rot
    bpy.context.view_layer.update()
    MESURES[root.name] = {"mains": [tuple(info["hands"][k][1]) for k in (-1, 1) if info["hands"][k][0] == "repos"],
                          "tete": (top - chin) * s}
    return root


def controle(root):
    """Les contrôles du kit sur un personnage : cotes de la table, pied au sol, maillages fermés, aucune face retournée.
    Renvoie (ok, lignes)."""
    lines = []
    ok = True
    objs = [o for o in descendants(root) if o.type == "MESH"]
    allz, nohat = [], []
    bad_open, bad_flip, n_faces = [], [], 0
    dg = bpy.context.evaluated_depsgraph_get()
    for o in objs:
        ev = o.evaluated_get(dg)
        me = ev.to_mesh()
        bm = bmesh.new()
        bm.from_mesh(me)
        bm.transform(o.matrix_world)
        ev.to_mesh_clear()
        n_faces += len(bm.faces)
        zs = [v.co.z for v in bm.verts]
        allz += [min(zs), max(zs)]
        if not o.get("chapeau", False) and not o.get("objet", False):
            nohat.append(max(zs))
        if any(not e.is_manifold for e in bm.edges):
            bad_open.append(o.name)
        # le volume signé de chaque morceau : négatif = faces retournées
        bm.faces.ensure_lookup_table()
        seen = set()
        for f0 in bm.faces:
            if f0.index in seen:
                continue
            stack, vol = [f0], 0.0
            seen.add(f0.index)
            while stack:
                f = stack.pop()
                vs = [v.co for v in f.verts]
                for i in range(1, len(vs) - 1):
                    vol += vs[0].dot(vs[i].cross(vs[i + 1])) / 6.0
                for e in f.edges:
                    for g in e.link_faces:
                        if g.index not in seen:
                            seen.add(g.index)
                            stack.append(g)
            if vol < -1e-9:
                bad_flip.append(o.name)
                break
        bm.free()
    a = root["apparence"]
    height = max(nohat)
    feet = min(allz)
    chin = CHIN
    loc = root.matrix_world
    mains = MESURES[root.name]["mains"]
    def chk(cond, text):
        nonlocal ok
        ok = ok and cond
        lines.append(("  ok  " if cond else "  ÉCHEC ") + text)
    chk(abs(height - H_TOTAL) <= TOL, "hauteur %.3f m, cheveux compris, sans chapeau (table : %.2f ± %.2f)" % (height, H_TOTAL, TOL))
    head_h = MESURES[root.name]["tete"]
    chk(abs(head_h - H_HEAD) <= TOL, "tête %.3f m, du menton au haut des cheveux (table : %.2f)" % (head_h, H_HEAD))
    for m in mains:
        chk(abs(m[2] - H_HAND) <= 0.03, "main au repos à %.3f m (table : %.2f ± 0,03)" % (m[2], H_HAND))
    chk(-0.005 <= feet <= 0.02, "pied au sol : point le plus bas à %.3f m" % feet)
    chk(not bad_open, "maillages fermés (%d objets, %d faces)%s" % (len(objs), n_faces, (" — ouverts : " + ", ".join(bad_open)) if bad_open else ""))
    chk(not bad_flip, "aucune face retournée%s" % ((" — retournées : " + ", ".join(bad_flip)) if bad_flip else ""))
    body = [o for o in objs if o.name.split(".")[0].endswith("haut_m")]
    flot = pieces_flottantes(objs, body, 0.004, lambda o: o.name.split(".")[0].endswith("_m"))
    chk(not flot, "rien ne flotte : chaque pièce touche le corps, de proche en proche (à 4 mm près)%s" % (
        (" — flottent : " + ", ".join(flot)) if flot else ""))
    return ok, ["%s (%s)" % (APPARENCES.get(a, {}).get("nom", a), a)] + lines


# ---------------------------------------------------------------- les tirages du générateur (variantes d'un habitant type)

PEAUX = ["f0c9a6", "d9a07a", "f2d2b6", "c88b62", "e2b296", "b98566", "8d5a3c"]
HABITS = ["7d8a9a", "8a6f5a", "6f7f6a", "a58a6a", "5f6b7a", "9a7f8f", "7a6a5a", "b0a08a", "4f5f6f", "8f9a8a", "a08070"]
TOUCHES = ["b5523e", "6f9a6a", "4f7fb0", "7a5676", "c9a13d", "2f6f6a", "9a88c0", "7a2e35"]
TYPES = {
    "retraitee_cabas": {
        "nom": "La retraitée au cabas", "signe": "cabas", "bras": ["repos", "repos"], "jupe": True,
        "coiffure": ["permanente_haute", "chignon", "carre", "courte"],
        "cheveux": ["dcd6cc", "b9b4ad", "e8e2d8", "c9c2b8", "8a7a6a"],
        "chapeau": [None, None, None, "beret"], "lunettes": [None, "rondes", "demi_lune", None],
        "nez": ["rond", "pointu", "patate", "crochu"], "moustache": [None]},
    "promeneur_chien": {
        "nom": "Le promeneur et son chien", "signe": "chien", "bras": ["repos", "poche"],
        "coiffure": ["couronne", "courte", "degarni", "brosse", "epis"],
        "cheveux": ["3b2a20", "8a6a4c", "b9b4ad", "5a3f2c", "1f1a1a"],
        "chapeau": [None, "beret", "casquette_envers", "feutre", None], "lunettes": [None, None, "carrees", "rondes"],
        "nez": ["patate", "long", "rond", "crochu"], "moustache": [None, "brosse", "fine"], "barbe": [False, False, True]},
}


def tirage(kind, seed):
    """Un habitant tiré au sort dans un type : morphologie, coiffure, habits et touche changent ; le signe reste."""
    t = TYPES[kind]
    r = random.Random(seed * 7919 + len(kind))
    a = {"id": "%s_%d" % (kind, seed), "nom": t["nom"], "signe": t["signe"], "bras": list(t["bras"]),
         "jupe": t.get("jupe", False)}
    def pick(lst, step):  # (les tirages voisins ne se ressemblent pas : chaque trait avance d'un pas différent)
        return lst[(seed * step + r.randrange(2)) % len(lst)]
    a["peau"] = pick(PEAUX, 3)
    a["cheveux"] = pick(t["cheveux"], 2)
    a["coiffure"] = pick(t["coiffure"], 1)
    a["haut"] = pick(HABITS, 4)
    a["bas"] = r.choice([h for h in HABITS if h != a["haut"]])
    a["chaussures"] = r.choice(["1f1a17", "4a3426", "3a2a1e", "6a3a2a"])
    a["ventre"] = round(r.uniform(0.85, 1.4), 2)
    a["carrure"] = round(r.uniform(0.85, 1.2), 2)
    a["voute"] = r.choice([0.0, 0.0, 0.5, 1.0])
    a["nez"] = pick(t["nez"], 3)
    a["touche"] = pick(TOUCHES, 3)
    a["expression"] = r.choice(["neutre", "content", "content", "hesitant"])
    ch = t["chapeau"][seed % len(t["chapeau"])]
    if ch:
        a["chapeau"] = ch
    lu = t["lunettes"][(seed + 1) % len(t["lunettes"])]
    if lu:
        a["lunettes"] = lu
    mo = t["moustache"][seed % len(t["moustache"])]
    if mo:
        a["moustache"] = mo
    if r.choice(t.get("barbe", [False])):
        a["barbe"] = True
    a["chien"] = r.choice(["8a6a4a", "d9c4a0", "3a3330", "b07a48"])
    APPARENCES[a["id"]] = a
    return a


# ---------------------------------------------------------------- rien ne flotte

def _morceaux(o, islands=True):
    """Les morceaux d'un objet (ses îlots de maillage), en coordonnées du monde : [(nom, sommets, faces)]."""
    dg = bpy.context.evaluated_depsgraph_get()
    ev = o.evaluated_get(dg)
    try:
        me = ev.to_mesh()
    except RuntimeError:
        return []
    mw = o.matrix_world
    verts = [mw @ v.co for v in me.vertices]
    polys = [tuple(p.vertices) for p in me.polygons]
    ev.to_mesh_clear()
    if not polys:
        return []
    if not islands:
        return [(o.name, verts, polys)]
    parent = list(range(len(verts)))

    def find(x):
        while parent[x] != x:
            parent[x] = parent[parent[x]]
            x = parent[x]
        return x
    for p in polys:
        a0 = find(p[0])
        for v in p[1:]:
            b0 = find(v)
            if a0 != b0:
                parent[b0] = a0
    groups = {}
    for p in polys:
        groups.setdefault(find(p[0]), []).append(p)
    out = []
    for k, (root, ps) in enumerate(groups.items()):
        idx = sorted({v for p in ps for v in p})
        remap = {v: i for i, v in enumerate(idx)}
        out.append(("%s#%d" % (o.name, k) if len(groups) > 1 else o.name, [verts[v] for v in idx],
                    [tuple(remap[v] for v in p) for p in ps]))
    return out


def pieces_flottantes(objs, racines, tol=0.01, islands_of=lambda o: False):
    """Les pièces qui ne sont reliées à aucune racine (le corps, le sol) par une chaîne de pièces qui se touchent
    (à `tol` près). Un objet dont `islands_of(o)` est vrai compte chacun de ses îlots comme une pièce : un volume coupé
    en morceaux est un morceau qui flotte."""
    from mathutils.bvhtree import BVHTree
    parts = []
    for o in objs:
        for name, verts, polys in _morceaux(o, islands_of(o)):
            lo = Vector((min(v.x for v in verts), min(v.y for v in verts), min(v.z for v in verts)))
            hi = Vector((max(v.x for v in verts), max(v.y for v in verts), max(v.z for v in verts)))
            parts.append({"nom": name, "obj": o, "v": verts, "p": polys, "lo": lo, "hi": hi, "bvh": None})
    cell = 1.0
    grid = {}
    for i, pt in enumerate(parts):
        for gx in range(int(math.floor((pt["lo"].x - tol) / cell)), int(math.floor((pt["hi"].x + tol) / cell)) + 1):
            for gy in range(int(math.floor((pt["lo"].y - tol) / cell)), int(math.floor((pt["hi"].y + tol) / cell)) + 1):
                grid.setdefault((gx, gy), []).append(i)

    def bvh(pt):
        if pt["bvh"] is None:
            pt["bvh"] = BVHTree.FromPolygons(pt["v"], pt["p"])
        return pt["bvh"]

    def touch(a, b):
        if any(a["lo"][k] > b["hi"][k] + tol or b["lo"][k] > a["hi"][k] + tol for k in range(3)):
            return False
        if bvh(a).overlap(bvh(b)):
            return True
        for x, y in ((a, b), (b, a)):
            vs = x["v"]
            step = max(1, len(vs) // 3000)
            t = bvh(y)
            for v in vs[::step]:
                if t.find_nearest(v, tol)[0] is not None:
                    return True
        return False
    seen = set()
    queue = [i for i, pt in enumerate(parts) if pt["obj"] in racines]
    seen.update(queue)
    while queue:
        i = queue.pop()
        a = parts[i]
        cands = set()
        for gx in range(int(math.floor((a["lo"].x - tol) / cell)), int(math.floor((a["hi"].x + tol) / cell)) + 1):
            for gy in range(int(math.floor((a["lo"].y - tol) / cell)), int(math.floor((a["hi"].y + tol) / cell)) + 1):
                cands.update(grid.get((gx, gy), []))
        for j in cands:
            if j not in seen and touch(a, parts[j]):
                seen.add(j)
                queue.append(j)
    return [pt["nom"] for i, pt in enumerate(parts) if i not in seen]
