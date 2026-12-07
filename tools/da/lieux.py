"""Les lieux iconiques pour les planches du ticket #338 : la mairie à beffroi et la Grand-Place, le carrefour du
rond-point (avant les travaux). Repris des maquettes (tools/da/maquettes.py), avec les signatures de la charte
(direction-artistique.md, 3.12) : choses de travers (pas toutes), plaques de rue émaillées, la maison qui raconte son
habitant (et sa couleur en touche discrète), usure « un peu vécu » (mousse au pied des murs, volets passés), l'heure
dorée et les fenêtres allumées le soir. Portes et marches aux cotes de la table (scripts/core/proportions.gd).
"""
import math
import os
import random
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import maquettes as mq  # noqa: E402
import personnages as P  # noqa: E402

ROOT = P.ROOT
DOOR_H, DOOR_W, STEP = P.COTES["DOOR_HEIGHT"], P.COTES["DOOR_WIDTH"], P.COTES["STEP"]
DOUBLE_W = P.COTES["DOUBLE_DOOR_WIDTH"]
rng = random.Random(338)
_font = {}

# les plaques de rue : des noms inventés (charte 3.12) ; ce sont des propositions à l'auteur
RUES = {
    "place": ("GRAND-PLACE", "DU CACHET FAISANT FOI"),
    "gauche": ("RUE", "DU FORMULAIRE PERDU"),
    "droite": ("IMPASSE", "DE LA PIÈCE MANQUANTE"),
    "rd12": ("ROUTE", "DU DÉLAI DE RIGUEUR"),
    "vc3": ("RUE", "DU GUICHET FERMÉ"),
}


def font(name="BarlowCondensed-Bold.ttf"):
    if name not in _font:
        _font[name] = bpy.data.fonts.load(os.path.join(ROOT, "assets", "fonts", name))
    return _font[name]


def texte(body, at, size, m, rot=(math.pi / 2, 0, 0), extrude=0.004, f="BarlowCondensed-Bold.ttf", align="CENTER"):
    o = mq.text(body, at, size, m, rot, extrude)
    o.data.font = font(f)
    o.data.align_x = align
    o.data.align_y = "CENTER"
    return o


def tourne(o, rot):
    o.rotation_euler = rot
    return o


# ---------------------------------------------------------------- matières

def mousse(m, h=0.55, force=0.8):
    """L'usure « un peu vécu » : un peu de mousse et de sombre au pied du mur (dans l'espace du monde)."""
    nt = m.node_tree
    b = mq._bsdf(m)
    link = next((l for l in nt.links if l.to_socket == b.inputs["Base Color"]), None)
    if link is None:
        return m
    src = link.from_socket
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(geo.outputs["Position"], sep.inputs[0])
    rmp = nt.nodes.new("ShaderNodeMapRange")
    rmp.inputs["From Min"].default_value = 0.0
    rmp.inputs["From Max"].default_value = h
    rmp.inputs["To Min"].default_value = 1.0
    rmp.inputs["To Max"].default_value = 0.0
    nt.links.new(sep.outputs["Z"], rmp.inputs["Value"])
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 3.5
    noise.inputs["Detail"].default_value = 8
    nt.links.new(geo.outputs["Position"], noise.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeMapRange")
    ramp.inputs["From Min"].default_value = 0.4
    ramp.inputs["From Max"].default_value = 0.65
    nt.links.new(noise.outputs["Fac"], ramp.inputs["Value"])
    mul = nt.nodes.new("ShaderNodeMath")
    mul.operation = "MULTIPLY"
    nt.links.new(rmp.outputs["Result"], mul.inputs[0])
    nt.links.new(ramp.outputs["Result"], mul.inputs[1])
    mul2 = nt.nodes.new("ShaderNodeMath")
    mul2.operation = "MULTIPLY"
    mul2.inputs[1].default_value = force
    nt.links.new(mul.outputs[0], mul2.inputs[0])
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    nt.links.new(mul2.outputs[0], mix.inputs[0])
    nt.links.new(src, mix.inputs[6])
    mix.inputs[7].default_value = mq.hexrgb("4f5a32")
    # et le bas un peu plus sombre (l'ombre de contact, la pluie qui rejaillit)
    dk = nt.nodes.new("ShaderNodeMix")
    dk.data_type = "RGBA"
    dk.blend_type = "MULTIPLY"
    nt.links.new(rmp.outputs["Result"], dk.inputs[0])
    nt.links.new(mix.outputs[2], dk.inputs[6])
    dk.inputs[7].default_value = (0.72, 0.7, 0.68, 1)
    nt.links.new(dk.outputs[2], b.inputs["Base Color"])
    return m


def passe(h, f=0.32):
    """Une couleur de volet « passée » par le soleil : mêlée de crème."""
    c = [int(h[i:i + 2], 16) for i in (0, 2, 4)]
    w = (216, 208, 192)
    return "".join("%02x" % int(c[i] * (1 - f) + w[i] * f) for i in range(3))


def volet_mat(h):
    return mq.mat("volet_" + h, passe(h), 0.8, noise=0.35, bump=0.25, scale=18)


def peinture(h):
    return mq.mat("peint_" + h, h, 0.45, noise=0.12, bump=0.06, scale=14)


def materiaux():
    _font.clear()  # (une nouvelle scène : les polices chargées dans la précédente n'existent plus)
    M = mq.materials()
    for k in ("brique", "brique2", "brique_peinte", "pierre"):
        mousse(M[k])
    M["vitre_allumee"] = P.emission("ffbf78", 4.0)
    M["vitre_douce"] = P.emission("f5a865", 2.2)
    M["vitre_tele"] = P.emission("8fb4ff", 3.0)
    M["ombre_rideau"] = mq.mat("ombre_rideau", "3a2418", 0.9, noise=0, bump=0)
    M["email"] = mq.mat("email", "1f4f9a", 0.18, noise=0.04, bump=0.01, scale=8)
    M["email_blanc"] = mq.mat("email_blanc", "f2efe6", 0.2, noise=0.03, bump=0)
    M["scotch"] = mq.mat("scotch", "e9dcae", 0.35, noise=0.05, bump=0)
    M["papier"] = mq.mat("papier", "f3eee2", 0.85, noise=0.08, bump=0.05, scale=20)
    M["laiton"] = mq.mat("laiton", "b8913f", 0.3, metal=1.0, noise=0.08, bump=0)
    M["stop"] = mq.mat("stop", "b8302a", 0.45, noise=0.05, bump=0.02)
    M["linge"] = [mq.mat("linge_%d" % i, c, 0.9, noise=0.2, bump=0.2, scale=30)
                  for i, c in enumerate(["e8e2d4", "9ab0c8", "d9b8a0", "c9d4b8", "e0c2c6"])]
    M["chat"] = mq.mat("chat", "3a3330", 0.8, noise=0.3, bump=0.3, scale=60)
    M["pot"] = mq.mat("pot", "b56a45", 0.75, noise=0.25, bump=0.2, scale=20)
    M["ligne_route"] = mq.mat("ligne_route", "e8e4da", 0.8, noise=0.45, bump=0.1, scale=12)  # (un peu effacée)
    return M


# ---------------------------------------------------------------- pièces du bâti

def plaque(rue, at, rot_z, M, tilt=0.0):
    """La plaque de rue émaillée : bleu, liseré blanc, deux lignes blanches. (Face vers −y avant rotation.)"""
    small, big = RUES[rue]
    w = 0.25 + 0.026 * len(big)
    root = P.vide("plaque_" + rue)
    o = mq.box("plaque_fond", (w + 0.06, 0.03, 0.42), (0, 0, 0), M["email_blanc"], 0, 0.02)
    o.parent = root
    o = mq.box("plaque", (w, 0.035, 0.36), (0, -0.004, 0), M["email"], 0, 0.015)
    o.parent = root
    o = mq.box("plaque_filet", (w - 0.06, 0.038, 0.012), (0, -0.006, 0.075), M["email_blanc"], 0, 0)
    o.parent = root
    texte(small, (0, -0.03, 0.12), 0.08, M["email_blanc"], extrude=0.002).parent = root
    texte(big, (0, -0.03, -0.04), 0.15, M["email_blanc"], extrude=0.002).parent = root
    root.location = at
    root.rotation_euler = (0, tilt, rot_z)
    return root


def volets(fx, fy, z, w, h, m):
    for s in (-1, 1):
        cx = fx + s * (w / 2 + 0.1 + w * 0.27)
        mq.box("volet", (w * 0.52, 0.05, h + 0.08), (cx, fy - 0.07, z), m, 0, 0.012)
        for j in range(6):
            mq.box("lame_volet", (w * 0.44, 0.03, 0.035), (cx, fy - 0.1, z - h / 2 + 0.15 + j * (h - 0.2) / 5), m, 0, 0.004)


def jardiniere(fx, fy, z, w, M, col="fleurs"):
    mq.box("jardiniere_f", (w + 0.1, 0.22, 0.18), (fx, fy - 0.24, z), M["pot"], 0, 0.02)
    for k in range(5):
        mq.ball("fleur", 0.09, (fx - w * 0.4 + k * w * 0.2, fy - 0.24, z + 0.12), M[col], (1, 0.8, 0.8))


def porte(fx, fy, m, M, w=None, imposte=False):
    """Une porte aux cotes de la table : DOOR_WIDTH × DOOR_HEIGHT, sur une marche de STEP ; encadrement de pierre."""
    w = DOOR_W if w is None else w
    z0 = STEP
    mq.box("encadr_porte", (w + 0.22, 0.12, DOOR_H + 0.14 + (0.5 if imposte else 0)), (fx, fy - 0.03,
           z0 + (DOOR_H + 0.14 + (0.5 if imposte else 0)) / 2 - 0.02), M["pierre"], 0, 0.015)
    mq.box("porte", (w, 0.1, DOOR_H), (fx, fy - 0.06, z0 + DOOR_H / 2), m, 0, 0.012)
    for k in (-1, 1):  # deux panneaux moulurés
        mq.box("panneau_porte", (w * 0.36, 0.11, DOOR_H * 0.32), (fx + k * w * 0.22, fy - 0.07, z0 + DOOR_H * 0.68), m, 0, 0.01)
        mq.box("panneau_porte", (w * 0.36, 0.11, DOOR_H * 0.32), (fx + k * w * 0.22, fy - 0.07, z0 + DOOR_H * 0.27), m, 0, 0.01)
    mq.ball("poignee", 0.035, (fx + w * 0.36, fy - 0.15, z0 + DOOR_H * 0.5), M["laiton"])
    if imposte:
        mq.box("imposte", (w, 0.06, 0.4), (fx, fy - 0.06, z0 + DOOR_H + 0.25), M["vitre"], 0, 0.005)
        for k in range(1, 4):
            mq.box("bois_imposte", (0.025, 0.07, 0.4), (fx - w / 2 + k * w / 4, fy - 0.08, z0 + DOOR_H + 0.25), M["cadre"], 0, 0)
    mq.box("marche", (w + 0.5, 0.5, STEP), (fx, fy - 0.25, STEP / 2), M["pierre"], 0, 0.015)
    mq.box("linteau", (w + 0.34, 0.16, 0.18), (fx, fy - 0.05, z0 + DOOR_H + (0.5 if imposte else 0) + 0.12), M["pierre"], 0, 0.01)


def maison(x, y, w, d, floors, M, wall, roof, door, couleur=None, fleurs=False, extra=None):
    """Une maison du Nord (d'après les maquettes), façade vers −y. couleur : la touche de l'habitant (volets, passés).
    extra(door_x, front_y, wall_h) ajoute ce qui raconte l'habitant."""
    h = floors * 2.8 + 0.4
    mq.box("mur", (w, d, h), (x, y, h / 2), wall, 0, 0.02)
    mq.box("soubassement", (w + 0.04, d + 0.04, 0.5), (x, y, 0.25), M["pierre"], 0, 0.01)
    mq.box("bandeau", (w + 0.06, d + 0.06, 0.12), (x, y, h - 0.06), M["pierre"], 0, 0.01)
    mq.prism_roof("toit", w, d, 2.2, (x, y, h), roof)
    mq.box("cheminee", (0.5, 0.5, 1.6), (x + w * 0.3, y + 0.4, h + 1.6), wall, 0, 0.01)
    fy = y - d / 2
    n = max(1, int(w // 2.2))
    door_x = x
    vm = volet_mat(couleur) if couleur else None
    for f in range(floors):
        for k in range(n):
            fx = x - w / 2 + (k + 0.5) * w / n
            if f == 0 and k == n // 2:
                door_x = fx
                porte(fx, fy, door, M)
                continue
            z = 1.6 + f * 2.8
            mq.window((fx, fy, z), 0.95, 1.4, M)
            if vm is not None and (f > 0 or n > 1):
                volets(fx, fy, z, 0.95, 1.4, vm)
            if fleurs and f > 0:
                jardiniere(fx, fy, z - 0.86, 0.95, M)
    if extra:
        extra(door_x, fy, h)
    return door_x, fy, h


# ---------------------------------------------------------------- ce qui raconte les habitants

def chaise(x, y, rot, M):
    root = P.vide("chaise")
    for o in [mq.box("assise", (0.38, 0.38, 0.04), (0, 0, P.COTES["SEAT"]), M["bois"], 0, 0.006),
              mq.box("dossier", (0.38, 0.04, 0.4), (0, 0.18, P.COTES["SEAT"] + 0.22), M["bois"], 0, 0.006)]:
        o.parent = root
    for px, py in ((-0.16, -0.16), (0.16, -0.16), (-0.16, 0.16), (0.16, 0.16)):
        mq.cyl("pied_chaise", 0.018, P.COTES["SEAT"], (px, py, P.COTES["SEAT"] / 2), M["bois"], 8).parent = root
    root.location = (x, y, 0)
    root.rotation_euler.z = rot
    return root


def chat(x, y, z, M, rot=0.0):
    root = P.vide("chat")
    mq.ball("corps_chat", 0.11, (0, 0, 0.09), M["chat"], (1.5, 0.85, 0.8)).parent = root
    mq.ball("tete_chat", 0.07, (0.15, 0, 0.17), M["chat"]).parent = root
    for k in (-1, 1):
        bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=0.03, depth=0.06, location=(0.17, k * 0.04, 0.24))
        bpy.context.object.data.materials.append(M["chat"])
        bpy.context.object.parent = root
    o = P.tube("queue_chat", (-0.15, 0, 0.06), (-0.22, 0.12, 0.02), 0.018, M["chat"], root)
    root.location = (x, y, z)
    root.rotation_euler.z = rot
    return root


def linge(a, b, M, sag=0.18, mur=None):
    """Une corde à linge entre deux points, du linge qui sèche (un peu de travers) ; mur : le y de la façade, où les
    deux potences sont scellées."""
    a, b = Vector(a), Vector(b)
    if mur is not None:
        for e in (a, b):
            P.tube("potence", Vector((e.x, mur + 0.02, e.z)), e + Vector((0, -0.02, 0)), 0.018, M["metal"], None)
            P.tube("potence_jambe", Vector((e.x, mur + 0.02, e.z - 0.3)), e + Vector((0, 0.08, -0.01)), 0.014, M["metal"], None)
    n = 7
    pts = [a.lerp(b, t / n) - Vector((0, 0, sag * math.sin(math.pi * t / n))) for t in range(n + 1)]
    for i in range(n):
        d = pts[i + 1] - pts[i]
        o = mq.cyl("corde", 0.006, d.length, (pts[i] + pts[i + 1]) / 2, M["encre"], 6)
        o.rotation_euler = Vector((0, 0, 1)).rotation_difference(d).to_euler()
    for i, t in enumerate((0.15, 0.32, 0.5, 0.68, 0.85)):
        p = a.lerp(b, t) - Vector((0, 0, sag * math.sin(math.pi * t)))
        size = [(0.35, 0.02, 0.45), (0.5, 0.02, 0.3), (0.25, 0.02, 0.35), (0.42, 0.02, 0.5), (0.3, 0.02, 0.3)][i]
        d = (b - a).normalized()
        o = mq.box("linge", size, p - Vector((0, 0, size[2] / 2)), M["linge"][i], math.atan2(d.y, d.x), 0.01)
        o.rotation_euler.y = rng.uniform(-0.08, 0.08)


def affiche(at, size, m, rot_z, tilt, M, scotch=True):
    """Une affiche tenue par un bout de scotch, un peu (ou beaucoup) de travers."""
    o = mq.box("affiche", size, at, m, rot_z, 0)
    o.rotation_euler.y = tilt
    if scotch:
        c, s = math.cos(rot_z), math.sin(rot_z)
        hx, hz = size[0] / 2, size[2] / 2
        cx, cz = math.cos(tilt) * (-hx) + math.sin(tilt) * hz, -math.sin(tilt) * (-hx) + math.cos(tilt) * hz
        t = mq.box("scotch", (0.08, 0.012, 0.03), (at[0] + cx * c, at[1] + cx * s - 0.005, at[2] + cz), M["scotch"], rot_z, 0)
        t.parent = o
        t.matrix_parent_inverse = o.matrix_world.inverted()
    return o


def velo(x, y, rot, M, lean=0.12, col="rouge"):
    root = P.vide("velo")
    for wx in (-0.5, 0.5):
        bpy.ops.mesh.primitive_torus_add(major_radius=0.31, minor_radius=0.025, location=(wx, 0, 0.32), rotation=(math.pi / 2, 0, 0))
        bpy.context.object.data.materials.append(M["chaussure"])
        bpy.context.object.parent = root
    mq.box("cadre_velo", (0.95, 0.04, 0.05), (0, 0, 0.55), M[col], 0, 0).parent = root
    mq.box("cadre_velo2", (0.05, 0.04, 0.3), (0.05, 0, 0.42), M[col], 0, 0).parent = root
    mq.box("selle", (0.22, 0.1, 0.05), (0.25, 0, 0.82), M["chaussure"], 0, 0).parent = root
    P.tube("tige_selle", Vector((0.2, 0, 0.55)), Vector((0.25, 0, 0.81)), 0.016, M["metal"], root)
    mq.cyl("guidon", 0.018, 0.45, (-0.4, 0, 0.88), M["metal"], 8, rot=(math.pi / 2, 0, 0)).parent = root
    mq.box("panier", (0.3, 0.3, 0.2), (-0.55, 0, 0.75), M["bois"], 0, 0.01).parent = root
    root.location = (x, y, 0)
    root.rotation_euler = (lean, 0, rot)
    return root


def lanterne_allumee(M):
    """Le soir : les lanternes et le cadran du beffroi s'allument, une lumière chaude dans chaque lanterne."""
    for o in list(bpy.data.objects):
        n = o.name.split(".")[0]
        if n == "lanterne":
            o.data.materials.clear()
            o.data.materials.append(M["vitre_allumee"])
            L = bpy.data.lights.new("lampe", "POINT")
            L.energy = 70
            L.color = (1.0, 0.74, 0.45)
            L.shadow_soft_size = 0.2
            lo = bpy.data.objects.new("lampe", L)
            bpy.context.collection.objects.link(lo)
            lo.location = o.matrix_world.translation - Vector((0, 0, 0.35))


def fenetres_du_soir(M, part=0.55, silhouettes=2, teles=1):
    """Le soir, les fenêtres s'allument une par une : pas toutes ; une silhouette derrière un rideau, une télé."""
    vitres = [o for o in bpy.data.objects if o.name.split(".")[0] in ("vitre", "vitrine", "porte_est", "imposte")]
    r = random.Random(12)
    r.shuffle(vitres)
    lit = vitres[: int(len(vitres) * part)]
    for i, o in enumerate(lit):
        o.data.materials.clear()
        if i < teles:
            o.data.materials.append(M["vitre_tele"])
        else:
            o.data.materials.append(M["vitre_allumee"] if i % 3 else M["vitre_douce"])
        if teles <= i < teles + silhouettes and o.name.startswith("vitre"):
            # une silhouette derrière le rideau : une tête et des épaules sombres, posées devant la vitre
            mw = o.matrix_world
            fwd = (mw.to_3x3() @ Vector((0, -1, 0))).normalized()
            p = mw.translation + fwd * 0.03
            side = (mw.to_3x3() @ Vector((1, 0, 0))).normalized()
            hb = mq.ball("silhouette", 0.17, p + side * 0.12 + Vector((0, 0, 0.05)), M["ombre_rideau"], (1, 0.1, 1.15))
            hb.rotation_euler = o.matrix_world.to_euler()
            sb = mq.ball("silhouette", 0.3, p + side * 0.12 - Vector((0, 0, 0.42)), M["ombre_rideau"], (1, 0.1, 0.55))
            sb.rotation_euler = o.matrix_world.to_euler()


def lumiere_soir(exposure=0.0):
    """L'heure bleue : ciel dégradé, une lune froide et faible ; ce qui éclaire, ce sont les fenêtres et les lanternes."""
    w = bpy.data.worlds.new("ciel_soir")
    bpy.context.scene.world = w
    w.use_nodes = True
    nt = w.node_tree
    bg = nt.nodes["Background"]
    coord = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(coord.outputs["Generated"], sep.inputs[0])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    els = ramp.color_ramp.elements
    els[0].position = 0.0
    els[0].color = mq.hexrgb("8a6f78")
    els[1].position = 0.35
    els[1].color = mq.hexrgb("15204a")
    e = els.new(0.08)
    e.color = mq.hexrgb("4b5684")
    nt.links.new(sep.outputs["Z"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = 1.6
    moon = bpy.data.lights.new("lune", "SUN")
    moon.energy = 1.1
    moon.angle = math.radians(2)
    moon.color = (0.62, 0.72, 1.0)
    mo = bpy.data.objects.new("lune", moon)
    bpy.context.collection.objects.link(mo)
    mo.rotation_euler = (math.radians(-55), 0, math.radians(30))
    bpy.context.scene.view_settings.exposure = exposure


# ---------------------------------------------------------------- la mairie à beffroi

def mairie(x, y, M):
    """La mairie à beffroi des maquettes ; la porte à deux battants aux cotes (DOUBLE_DOOR_WIDTH × DOOR_HEIGHT) sous une
    imposte vitrée qui garde le porche monumental ; les plans du rond-point scotchés à une vitre (de travers)."""
    w, d, h = 12.0, 7.0, 7.4
    mq.box("mairie", (w, d, h), (x, y, h / 2), M["brique"], 0, 0.02)
    for k in (-1, 1):
        for j in range(9):
            mq.box("chaine", (0.5 if j % 2 else 0.7, d + 0.06, 0.38), (x + k * (w / 2 - 0.25), y, 0.6 + j * 0.8), M["pierre"], 0, 0.01)
    mq.box("soubassement", (w + 0.04, d + 0.04, 0.6), (x, y, 0.3), M["pierre"], 0, 0.01)
    mq.box("corniche", (w + 0.3, d + 0.3, 0.35), (x, y, h), M["pierre"], 0, 0.02)
    mq.prism_roof("toit_mairie", w, d, 3.0, (x, y, h + 0.1), M["ardoise"])
    fy = y - d / 2
    for k in range(-2, 3):
        if k == 0:
            continue
        mq.window((x + k * 2.3, fy, 2.2), 1.1, 1.9, M)
        mq.window((x + k * 2.3, fy, 5.1), 1.1, 1.9, M)
    # le perron : trois marches de STEP, le porche de pierre, la porte et son imposte
    for s in range(3):
        mq.box("marche", (4.0 - s * 0.4, 1.4 - s * 0.35, STEP), (x, fy - 0.9 + s * 0.17, STEP / 2 + s * STEP), M["pierre"], 0, 0.01)
    base = 3 * STEP
    mq.box("porche", (DOUBLE_W + 0.9, 0.4, DOOR_H + 1.3), (x, fy - 0.15, base + (DOOR_H + 1.3) / 2), M["pierre"], 0, 0.03)
    for k in (-1, 1):
        mq.box("battant", (DOUBLE_W / 2 - 0.01, 0.2, DOOR_H), (x + k * DOUBLE_W / 4, fy - 0.3, base + DOOR_H / 2), M["porte_bleue"], 0, 0.012)
        for j in (0.3, 0.7):
            mq.box("panneau_porte", (DOUBLE_W / 2 * 0.7, 0.21, DOOR_H * 0.3), (x + k * DOUBLE_W / 4, fy - 0.31, base + DOOR_H * j),
                   M["porte_bleue"], 0, 0.01)
        mq.ball("poignee", 0.04, (x + k * 0.12, fy - 0.42, base + DOOR_H * 0.5), M["laiton"])
    mq.box("imposte", (DOUBLE_W, 0.12, 0.7), (x, fy - 0.3, base + DOOR_H + 0.42), M["vitre"], 0, 0.01)
    for k in range(1, 5):
        mq.box("bois_imposte", (0.03, 0.14, 0.7), (x - DOUBLE_W / 2 + k * DOUBLE_W / 5, fy - 0.32, base + DOOR_H + 0.42), M["cadre"], 0, 0)
    texte("MAIRIE", (x, fy - 0.006, 3.9), 0.5, M["encre"], f="BarlowCondensed-SemiBold.ttf")
    # les plans du rond-point scotchés à la vitre de droite (de travers, un coin qui rebique)
    affiche((x + 2.3, fy - 0.16, 2.35), (0.62, 0.01, 0.46), M["papier"], 0, 0.12, M)
    texte("PROJET", (x + 2.3, fy - 0.175, 2.48), 0.08, M["bleu"], (math.pi / 2, -0.12, 0), 0.001)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.12, minor_radius=0.012, location=(x + 2.3, fy - 0.175, 2.3),
                                     rotation=(math.pi / 2, 0, 0))
    bpy.context.object.data.materials.append(M["bleu"])
    # les drapeaux : la hampe scellée au mur monte en oblique ; le drapeau pend dessous, ses trois bandes le long d'elle
    for side in (-1, 1):
        hx = x + side * 1.9
        A = Vector((hx, fy - 0.01, 3.55))
        D = Vector((0, -0.58, 0.81)).normalized()
        P.tube("hampe", A, A + D * 1.75, 0.025, M["metal"], None)
        for k, col in enumerate(["bleu", "blanc", "rouge"] if side < 0 else ["jaune", "rouge", "jaune"]):
            c = A + D * (0.62 + 0.3 * k) - Vector((0, 0, 0.3))
            o = mq.box("drapeau", (0.02, 0.3 * 0.58 / 0.81 + 0.21, 0.55), c, M[col], 0, 0)
            o.rotation_euler = (math.atan2(0.58, 0.81) * 0 , 0, 0)
            o.scale = (1, 1, 1)
            o.location = c + Vector((0, 0, 0.025))
    # le beffroi
    bx, by, bw = x, y + 0.6, 2.8
    tower = 9.0
    mq.box("beffroi", (bw, bw, tower), (bx, by, h + tower / 2), M["brique"], 0, 0.02)
    for j in range(3):
        mq.box("bandeau_beffroi", (bw + 0.12, bw + 0.12, 0.18), (bx, by, h + 2.6 + j * 3.0), M["pierre"], 0, 0.01)
    mq.box("beffroi_corniche", (bw + 0.4, bw + 0.4, 0.35), (bx, by, h + tower + 0.1), M["pierre"], 0, 0.02)
    fz = by - bw / 2
    mq.cyl("cadran", 0.85, 0.12, (bx, fz - 0.06, h + 4.4), M["cadran"], 48, rot=(math.pi / 2, 0, 0))
    mq.cyl("cadran_bord", 0.92, 0.08, (bx, fz - 0.03, h + 4.4), M["or"], 48, rot=(math.pi / 2, 0, 0))
    # l'heure : cinq heures moins dix (l'heure dorée)
    for name, ln, ang in (("aiguille", 0.62, math.radians(-60)), ("aiguille2", 0.42, math.radians(150))):
        o = mq.box(name, (0.05, 0.02, ln), (bx + math.sin(ang) * ln / 2, fz - 0.14, h + 4.4 + math.cos(ang) * ln / 2), M["encre"], 0, 0)
        o.rotation_euler.y = ang
    for k in (-1, 1):
        mq.box("baie_cadre", (0.8, 0.08, 2.1), (bx + k * 0.65, fz - 0.01, h + 7.0), M["pierre"], 0, 0.01)
        mq.box("baie_fond", (0.6, 0.06, 1.9), (bx + k * 0.65, fz - 0.05, h + 7.0), M["encre"], 0, 0)
        for j in range(7):
            o = mq.box("lame", (0.6, 0.04, 0.06), (bx + k * 0.65, fz - 0.1, h + 6.2 + j * 0.27), M["bois"], 0, 0)
            o.rotation_euler.x = 0.5
    top = h + tower + 0.3
    for cx in (-1, 1):
        for cy in (-1, 1):
            tx, ty = bx + cx * (bw / 2 + 0.05), by + cy * (bw / 2 + 0.05)
            mq.cyl("tourelle", 0.28, 1.1, (tx, ty, top + 0.4), M["brique"], 12)
            bpy.ops.mesh.primitive_cone_add(vertices=12, radius1=0.36, depth=1.3, location=(tx, ty, top + 1.6))
            bpy.context.object.data.materials.append(M["ardoise"])
            mq.ball("pommeau", 0.07, (tx, ty, top + 2.3), M["or"])
    mq.cyl("tambour", 1.15, 1.6, (bx, by, top + 0.8), M["brique"], 8)
    mq.ball("bulbe", 1.35, (bx, by, top + 2.4), M["ardoise"], (1, 1, 1.1))
    mq.cyl("lanternon", 0.45, 1.3, (bx, by, top + 4.2), M["bois"], 8)
    for k in range(8):
        a = k * math.tau / 8
        mq.box("baie", (0.18, 0.05, 0.8), (bx + math.cos(a) * 0.46, by + math.sin(a) * 0.46, top + 4.2), M["vitre"], a + math.pi / 2, 0)
    mq.ball("bulbe2", 0.55, (bx, by, top + 5.1), M["ardoise"], (1, 1, 1.2))
    bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=0.3, depth=1.6, location=(bx, by, top + 6.2))
    bpy.context.object.data.materials.append(M["ardoise"])
    mq.cyl("girouette", 0.03, 1.2, (bx, by, top + 7.4), M["or"])
    mq.ball("boule", 0.12, (bx, by, top + 7.0), M["or"])
    mq.box("coq", (0.5, 0.03, 0.35), (bx + 0.1, by, top + 7.9), M["or"], 0, 0)


def estaminet(x, y, M):
    """L'estaminet de la place : devanture verte, store, terrasse ; la porte aux cotes de la table."""
    maison(x, y, 7.0, 6.0, 2, M, M["brique2"], M["tuile"], M["porte_verte"])
    fy = y - 3.0
    mq.box("devanture", (6.6, 0.15, 2.6), (x, fy - 0.08, 1.5), M["porte_verte"], 0, 0.02)
    for k in (-1, 1):
        mq.box("vitrine", (2.2, 0.05, 1.6), (x + k * 1.8, fy - 0.17, 1.7), M["vitre"], 0, 0)
    mq.box("porte_est", (DOOR_W, 0.05, DOOR_H), (x, fy - 0.17, STEP + DOOR_H / 2), M["vitre"], 0, 0)
    mq.box("enseigne", (5.0, 0.1, 0.55), (x, fy - 0.2, 3.1), M["encre"], 0, 0.01)
    texte("ESTAMINET · LE CACHET", (x, fy - 0.27, 3.1), 0.36, M["or"])
    for k in range(11):
        bpy.ops.mesh.primitive_plane_add(size=1, location=(x - 3.0 + k * 0.6, fy - 0.9 * math.cos(0.35), 2.65))
        o = bpy.context.object
        o.scale = (0.3, 1.8, 1)  # (1,8 m de toile : son bord haut touche le mur, il descend vers la terrasse)
        o.rotation_euler.x = 0.35
        o.data.materials.append(M["store"] if k % 2 == 0 else M["cadre"])
        o.modifiers.new("e", "SOLIDIFY").thickness = 0.01
    seat, top_ = P.COTES["SEAT"], P.COTES["TABLE_TOP"]
    for k, tx in enumerate((-2.0, 0.6, 2.6)):
        ty = fy - 2.2
        mq.cyl("pied", 0.03, top_, (x + tx, ty, top_ / 2), M["metal"])
        mq.cyl("plateau", 0.35, 0.03, (x + tx, ty, top_), M["metal"])
        for a in (0.8, 3.9):
            cx, cy = x + tx + math.cos(a) * 0.6, ty + math.sin(a) * 0.6
            mq.box("assise", (0.4, 0.4, 0.04), (cx, cy, seat), M["bois"], a, 0.005)
            mq.box("dossier", (0.4, 0.04, 0.4), (cx + math.cos(a) * 0.2, cy + math.sin(a) * 0.2, seat + 0.22), M["bois"], a + math.pi / 2, 0.005)
            ca, sa = math.cos(a), math.sin(a)
            for px, py in ((-0.17, -0.17), (0.17, -0.17), (-0.17, 0.17), (0.17, 0.17)):  # (tournés avec l'assise)
                mq.cyl("pied_ch", 0.015, seat, (cx + px * ca - py * sa, cy + px * sa + py * ca, seat / 2), M["metal"], 8)
        mq.cyl("verre", 0.04, 0.14, (x + tx + 0.1, ty, top_ + 0.08), M["vitre"], 12)
    # une pile de chemises oubliée sur une table (qui penche)
    for i in range(5):
        o = mq.box("chemise_pile", (0.32, 0.24, 0.025), (x + 0.6 + i * 0.008, fy - 2.2 + i * 0.006, top_ + 0.03 + i * 0.026),
                   mq.mat("chemise_%d" % i, ["9cc58f", "e9a0a9", "8fb3e0", "f0d36a", "c9a87c"][i], 0.7), 0.25 + i * 0.09, 0.004)
        o.rotation_euler.y = 0.02 * i
    o = mq.box("ardoise_menu", (0.7, 0.05, 0.95), (x + 3.4, fy - 0.6, 0.6), M["encre"], 0.3, 0.01)
    o.rotation_euler.x = -0.12
    texte("Plat du jour :\nCarbonnade", (x + 3.37, fy - 0.68, 0.66), 0.1, M["blanc"], (math.pi / 2 - 0.12, 0, 0.3), 0.002,
          "Caveat-Variable.ttf")


# ---------------------------------------------------------------- la Grand-Place

def grand_place(M, soir=False):
    mq.box("place", (60, 50, 0.1), (0, -5, -0.05), M["pave"], 0, 0)
    mq.box("chaussee", (40, 6, 0.02), (0, 9.5, 0.0), M["bitume"], 0, 0)
    for yy in (6.3, 12.7):
        mq.box("trottoir", (40, 0.6, 0.16), (0, yy, 0.08), M["trottoir"], 0, 0.01)
    for k in range(-6, 7):
        mq.box("ligne", (1.2, 0.12, 0.01), (k * 3.0, 9.5, 0.02), M["ligne_route"], 0, 0)
    mq.turned(lambda: mairie(0, -13.0, M), 0, -13.0)
    mq.turned(lambda: estaminet(10.0, -11.5, M), 10.0, -11.5)
    mq.turned(lambda: maison(-16.5, -11.5, 5.5, 6.0, 3, M, M["brique"], M["ardoise"], M["porte_bleue"]), -16.5, -11.5)

    def monique(dx, fy, h):  # la présidente du comité des fêtes : fanions, fleurs partout, l'affiche de la réunion
        for k in range(9):
            t = k / 8
            bpy.ops.mesh.primitive_cone_add(vertices=3, radius1=0.12, depth=0.25, location=(dx - 1.0 + 2.0 * t, fy - 0.12,
                                            2.55 - 0.18 * math.sin(math.pi * t)), rotation=(math.pi, 0, 0))
            o = bpy.context.object
            o.scale.y = 0.08
            o.data.materials.append(M[["rouge", "jaune", "bleu", "blanc"][k % 4]])
        affiche((dx - 0.75, fy - 0.11, 1.35), (0.32, 0.01, 0.44), M["jaune"], 0, -0.1, M)
        texte("COMITÉ\nDES FÊTES\njeudi 20 h", (dx - 0.75, fy - 0.125, 1.38), 0.055, M["encre"], (math.pi / 2, 0.1, 0), 0.001)
        for k in (-1, 1):
            mq.cyl("pot", 0.17, 0.3, (dx + k * 0.85, fy - 0.35, 0.15), M["pot"], 16)
            mq.ball("fleurs_pot", 0.22, (dx + k * 0.85, fy - 0.35, 0.4), M["fleurs"], (1, 1, 0.8))
    mq.turned(lambda: maison(-9.8, -11.5, 6.2, 6.0, 2, M, M["brique_peinte"], M["tuile"], peinture("5f8a62"), "6f9a6a",
                             True, monique), -9.8, -11.5)

    def jean_pierre(dx, fy, h):  # l'ancien maire : la plaque de laiton, l'affiche à la fenêtre
        mq.box("plaque_laiton", (0.32, 0.03, 0.22), (dx + 0.75, fy - 0.05, 1.45), M["laiton"], 0, 0.01)
        texte("J.-P. OPPOSANT\nmaire honoraire", (dx + 0.75, fy - 0.07, 1.45), 0.04, M["encre"], extrude=0.001)
        affiche((dx - 1.95, fy - 0.15, 4.4), (0.6, 0.01, 0.4), M["papier"], 0, 0.06, M, False)
        texte("UN ROND-POINT,\nC'EST UNE MODE", (dx - 1.95, fy - 0.165, 4.4), 0.07, M["rouge"], (math.pi / 2, -0.06, 0), 0.001)
    mq.turned(lambda: maison(16.2, -11.5, 5.8, 6.0, 3, M, M["brique2"], M["ardoise"], peinture("6a2a30"), "7a2e35",
                             False, jean_pierre), 16.2, -11.5)
    # les côtés de la place
    walls = [M["brique"], M["brique2"], M["brique_peinte"], M["brique"], M["brique2"]]
    roofs = [M["ardoise"], M["tuile"], M["tuile"], M["ardoise"], M["tuile"]]
    doors = [peinture("2f5a46"), peinture("2c4a73"), peinture("7c2a2a"), peinture("2c4a73"), peinture("2f5a46")]

    def gerard(dx, fy, h):  # le doyen : sa chaise devant la porte, son chat sur l'appui de fenêtre
        chaise(dx + 0.95, fy - 0.55, math.pi + 0.3, M)
        chat(dx - 1.1, fy - 0.2, 0.9, M, 0.4)

    def nadia(dx, fy, h):  # l'informaticienne : l'antenne, l'autocollant « pas de papier » sur la boîte aux lettres
        mq.cyl("parabole", 0.32, 0.05, (dx + 1.1, fy - 0.35, 4.6), M["blanc"], 24, rot=(1.2, 0, 0.3))
        mq.box("boite_lettres", (0.32, 0.16, 0.38), (dx + 0.85, fy - 0.1, 1.2), peinture("4f7fb0"), 0, 0.02)
        mq.box("autocollant", (0.22, 0.01, 0.07), (dx + 0.85, fy - 0.19, 1.25), M["blanc"], 0, 0.004)

    def kevin(dx, fy, h):  # le skate contre le mur, un ballon
        o = mq.box("skate_mur", (0.2, 0.03, 0.75), (dx + 0.95, fy - 0.15, 0.42), mq.mat("planche", "a0703f", 0.5), 0, 0.02)
        o.rotation_euler.y = 0.25
        mq.ball("ballon", 0.12, (dx - 0.9, fy - 0.5, 0.12), M["blanc"])

    def calculo(dx, fy, h):  # le bureau d'études : sa plaque, et une pile de plans à la fenêtre
        mq.box("plaque_bureau", (0.42, 0.03, 0.28), (dx + 0.8, fy - 0.05, 1.5), M["email_blanc"], 0, 0.01)
        texte("CALCULO & ASSOCIÉS\nÉtudes · chiffrages\n(à affiner)", (dx + 0.8, fy - 0.07, 1.5), 0.04, M["encre"], extrude=0.001)

    def linge_maison(dx, fy, h):
        linge((dx - 1.3, fy - 0.35, 4.5), (dx + 1.3, fy - 0.35, 4.5), M, mur=fy)
    stories = {(-1, 0): gerard, (-1, 1): nadia, (1, 0): kevin, (1, 1): calculo, (1, 2): linge_maison}
    colors = {(-1, 0): "7a5676", (-1, 1): "4f7fb0", (1, 0): "b5523e", (1, 1): "2f6f6a"}
    for side in (-1, 1):
        yy = -6.0
        for k in range(4):
            w = 4.6 + (k * 7 + (side > 0) * 3) % 4 * 0.6
            fl = 2 + (k + (side > 0)) % 2
            i = (k + (side > 0) * 2) % 5
            cx = side * 15.5
            mq.turned(lambda cx=cx, yy=yy, w=w, fl=fl, i=i, k=k, side=side: maison(
                cx, yy + w / 2, w, 6.0, fl, M, walls[i], roofs[i], doors[i], colors.get((side, k)), k == 2,
                stories.get((side, k))), cx, yy + w / 2, -side * math.pi / 2)
            yy += w + 0.05
    # les plaques de rue : au coin des rues qui partent de la place
    plaque("gauche", (-12.72, -5.6, 3.1), math.pi / 2, M, 0.04)  # (celle-ci penche un peu)
    plaque("droite", (12.72, -5.6, 3.1), -math.pi / 2, M)
    plaque("place", (-4.6, -9.44, 3.0), math.pi, M)
    for tx in (-6.0, 6.0):
        mq.arbre(tx, -6.0, M)
        mq.cyl("grille", 0.6, 0.05, (tx, -6.0, 0.03), M["metal"], 24)
    for lx in (-9.0, 9.0, -15.0, 15.0):
        mq.lampadaire(lx, 5.0, M)
    cols = ["rouge", "jaune", "bleu", "blanc"]
    n = 22
    for k in range(n + 1):
        t = k / n
        px, pz = -6.0 + 12.0 * t, 4.6 - 0.9 * math.sin(math.pi * t)
        if k < n:
            bpy.ops.mesh.primitive_cone_add(vertices=3, radius1=0.16, depth=0.34, location=(px + 0.27, -6.0, 4.6 - 0.9 * math.sin(math.pi * (t + 0.27 / 12.0)) - 0.175),
                                            rotation=(math.pi, 0, rng.uniform(-0.25, 0.25)))
            o = bpy.context.object
            o.scale.y = 0.08
            o.data.materials.append(M[cols[k % 4]])
    for k in range(n):
        t0, t1 = k / n, (k + 1) / n
        a = Vector((-6.0 + 12.0 * t0, -6.0, 4.6 - 0.9 * math.sin(math.pi * t0)))
        b = Vector((-6.0 + 12.0 * t1, -6.0, 4.6 - 0.9 * math.sin(math.pi * t1)))
        d = b - a
        o = mq.cyl("fil", 0.008, d.length, (a + b) / 2, M["encre"], 6)
        o.rotation_euler = Vector((0, 0, 1)).rotation_difference(d).to_euler()
    for k in range(9):
        px, py = rng.uniform(1.8, 4.5), rng.uniform(-1.0, 2.0)
        a = rng.uniform(0, math.tau)
        body = mq.ball("pigeon", 0.09, (px, py, 0.1), M["pigeon"], (1.5, 0.9, 0.9))
        body.rotation_euler.z = a
        mq.ball("tete_pigeon", 0.05, (px + math.cos(a) * 0.12, py + math.sin(a) * 0.12, 0.19), M["pigeon"])
    seat = P.COTES["SEAT"]
    mq.box("banc", (1.8, 0.45, 0.08), (3.0, 1.5, seat), M["bois"], 0, 0.01)
    mq.box("banc_dos", (1.8, 0.06, 0.4), (3.0, 1.72, seat + 0.27), M["bois"], 0, 0.01)
    for k in (-1, 1):
        mq.box("banc_pied", (0.06, 0.45, seat), (3.0 + k * 0.8, 1.5, seat / 2), M["metal"], 0, 0)
    o = mq.cyl("poubelle", 0.25, 0.8, (5.0, 1.5, 0.4), M["porte_verte"], 16)
    o.rotation_euler.x = 0.06  # elle penche un peu (un pied tordu)
    for jx in (-2.4, 2.4):
        mq.box("jardiniere", (1.2, 0.5, 0.45), (jx, -8.6, 0.22), M["pierre"], 0, 0.02)
        mq.ball("fleurs", 0.4, (jx - 0.3, -8.6, 0.55), M["fleurs"], (1, 0.6, 0.5))
        mq.ball("fleurs", 0.4, (jx + 0.3, -8.6, 0.55), M["fleurs"], (1, 0.6, 0.5))

    def panneaux():
        o = mq.box("panneau", (1.4, 0.08, 1.0), (-4.0, -4.2, 1.5), M["bois"], 0, 0.01)
        o.rotation_euler.y = 0.07  # le panneau d'affichage penche (et personne ne le redresse)
        for k in range(5):
            affiche((-4.45 + k * 0.23, -4.25, 1.5 + (k % 2) * 0.12), (0.3, 0.01, 0.4), M["blanc"] if k % 3 else M["jaune"],
                    0, rng.uniform(-0.12, 0.12), M, k % 2 == 0)
        affiche((-3.5, -4.25, 1.25), (0.3, 0.01, 0.4), M["papier"], 0, 0.6, M)  # l'affiche qui ne tient plus qu'à un coin
        mq.cyl("pied_panneau", 0.04, 1.0, (-4.0, -4.2, 0.5), M["metal"])
        o = mq.box("chantier", (1.6, 0.05, 1.0), (7.5, 4.5, 1.6), M["jaune"], -0.2, 0.01)
        o.rotation_euler.y = -0.05
        texte("ICI, BIENTÔT :\nUN ROND-POINT", (7.48, 4.44, 1.62), 0.2, M["encre"], (math.pi / 2, 0.05, -0.2), 0.003)
        for k in (-1, 1):
            mq.cyl("pied_chantier", 0.035, 1.2, (7.5 + k * 0.7, 4.6, 0.6), M["metal"])
    mq.turned(panneaux, 2.0, 0.0)
    vx, vy = 9.0, -3.2
    mq.box("camion", (4.2, 1.8, 1.6), (vx, vy, 1.2), M["blanc"], 0, 0.15)
    mq.box("cabine_vitre", (0.05, 1.5, 0.6), (vx + 2.1, vy, 1.65), M["vitre"], 0, 0)
    for wx in (-1.3, 1.3):
        for wy in (-0.85, 0.85):
            mq.cyl("roue", 0.38, 0.25, (vx + wx, vy + wy, 0.38), M["chaussure"], 24, rot=(math.pi / 2, 0, 0))
    mq.box("pare_brise", (0.05, 1.5, 0.55), (vx - 2.12, vy, 1.62), M["vitre"], 0, 0)
    mq.box("bande", (4.22, 1.82, 0.18), (vx, vy, 0.85), M["porte_bleue"], 0, 0.02)
    texte("TOUT POUR LA FÊTE", (vx + 0.2, vy + 0.92, 1.35), 0.28, M["porte_bleue"], (math.pi / 2, 0, math.pi))
    velo(-6.0, -5.3, 0.0, M, 0.18)
    reste = accrocher()
    if reste:
        print("Décor : flottent encore", reste)
    if soir:
        lanterne_allumee(M)
        fenetres_du_soir(M)
        for o in bpy.data.objects:
            if o.name.split(".")[0] == "cadran":
                o.data.materials.clear()
                o.data.materials.append(P.emission("ffe3b0", 3.0))


# ---------------------------------------------------------------- le carrefour du rond-point (avant les travaux)

def poteau_direction(x, y, M):
    """Le poteau des directions : des flèches dans tous les sens, pas toutes droites."""
    mq.cyl("poteau", 0.045, 2.6, (x, y, 1.3), M["metal"], 12)
    arrows = [("BOURG-LES-DOSSIERS  Centre", 0.0, 2.35, "blanc", 0.0),
              ("Z.A. du Tampon", math.pi, 2.08, "blanc", 0.05),
              ("Déchetterie (fermée)", 0.4, 1.81, "jaune", -0.09),
              ("Toutes directions", math.pi - 0.3, 1.54, "blanc", 0.13)]
    for label, ang, z, col, tilt in arrows:
        root = P.vide("fleche")
        mq.box("fleche_fond", (1.25, 0.04, 0.22), (0.68, 0, 0), M[col], 0, 0.01).parent = root
        bpy.ops.mesh.primitive_cone_add(vertices=3, radius1=0.16, depth=0.04, location=(1.3, 0, 0), rotation=(math.pi / 2, 0, -math.pi / 2))
        bpy.context.object.data.materials.append(M[col])
        bpy.context.object.parent = root
        for s in (-1, 1):
            texte(label, (0.66, s * 0.025, -0.005), 0.12, M["encre"], (math.pi / 2, 0, 0 if s < 0 else math.pi), 0.001).parent = root
        root.location = (x, y, z)
        root.rotation_euler = (0, tilt, ang)


def stop(x, y, rot, M, lean=0.0):
    root = P.vide("stop")
    mq.cyl("mat_stop", 0.035, 2.1, (0, 0, 1.05), M["metal"], 12).parent = root
    o = mq.cyl("stop", 0.32, 0.03, (0, -0.05, 2.0), M["stop"], 8, rot=(math.pi / 2, 0, math.pi / 8))
    o.parent = root
    o = mq.cyl("stop_bord", 0.34, 0.025, (0, -0.04, 2.0), M["blanc"], 8, rot=(math.pi / 2, 0, math.pi / 8))
    o.parent = root
    texte("STOP", (0, -0.07, 2.0), 0.2, M["blanc"], extrude=0.002).parent = root
    root.location = (x, y, 0)
    root.rotation_euler = (0, lean, rot)
    return root


def panneau_projet(x, y, rot, M):
    root = P.vide("panneau_projet")
    mq.box("projet_fond", (1.9, 0.06, 1.3), (0, 0, 1.75), M["blanc"], 0, 0.01).parent = root
    mq.box("projet_bande", (1.9, 0.065, 0.28), (0, 0, 2.27), M["bleu"], 0, 0).parent = root
    for k in (-1, 1):
        mq.cyl("pied_projet", 0.04, 1.15, (k * 0.8, 0.02, 0.58), M["metal"], 10).parent = root
    texte("COMMUNE DE BOURG-LES-DOSSIERS", (0, -0.04, 2.27), 0.12, M["blanc"], extrude=0.002).parent = root
    texte("PROJET DE GIRATOIRE", (0, -0.04, 2.0), 0.2, M["bleu"], extrude=0.002).parent = root
    texte("Coût : 285 000 €\nFinancement : à trouver !\nOuverture : un jour, promis", (0, -0.04, 1.6), 0.1, M["encre"],
          extrude=0.001, f="Archivo-Variable.ttf").parent = root
    a = affiche((0.6, -0.045, 1.35), (0.3, 0.01, 0.22), M["jaune"], 0, -0.3, M)  # l'avenant, scotché de travers
    a.parent = root
    root.location = (x, y, 0)
    root.rotation_euler = (0, 0.04, rot)  # (il penche un peu)
    return root


def boulangerie(x, y, M):
    """La boulangerie de Bernard (sa touche : le bleu de la devanture et des volets)."""
    def extra(dx, fy, h):
        mq.box("devanture_b", (5.2, 0.15, 2.5), (dx, fy - 0.08, 1.45), peinture("3e5f8a"), 0, 0.02)
        for k in (-1, 1):
            mq.box("vitrine", (1.7, 0.05, 1.5), (dx + k * 1.5, fy - 0.17, 1.55), M["vitre"], 0, 0)
            for j in range(3):  # les pains en vitrine
                mq.ball("pain_vitrine", 0.12, (dx + k * 1.5 - 0.5 + j * 0.5, fy - 0.25, 0.95), mq.mat("pain", "c98d45", 0.75), (1.6, 0.6, 0.55))
        mq.box("porte_est", (DOOR_W, 0.05, DOOR_H), (dx, fy - 0.17, STEP + DOOR_H / 2), M["vitre"], 0, 0)
        mq.box("enseigne_b", (4.6, 0.1, 0.5), (dx, fy - 0.2, 2.95), M["cadre"], 0, 0.01)
        texte("BOULANGERIE · PÂTISSERIE", (dx, fy - 0.27, 2.95), 0.32, peinture("3e5f8a"))
        for k in range(9):  # le store bleu et blanc
            bpy.ops.mesh.primitive_plane_add(size=1, location=(dx - 2.4 + k * 0.6, fy - 0.8 * math.cos(0.35), 2.55))
            o = bpy.context.object
            o.scale = (0.3, 1.6, 1)  # (son bord haut touche le mur, il descend vers le trottoir)
            o.rotation_euler.x = 0.35
            o.data.materials.append(peinture("3e5f8a") if k % 2 == 0 else M["cadre"])
            o.modifiers.new("e", "SOLIDIFY").thickness = 0.01
        o = mq.box("ardoise_b", (0.6, 0.05, 0.85), (dx + 2.0, fy - 0.8, 0.5), M["encre"], 0.25, 0.01)
        o.rotation_euler.x = -0.15
        texte("La baguette\nde la mairie :\n1,10 €", (dx + 1.98, fy - 0.86, 0.55), 0.085, M["blanc"], (math.pi / 2 - 0.15, 0, 0.25),
              0.002, "Caveat-Variable.ttf")
    maison(x, y, 6.0, 6.0, 2, M, M["brique"], M["tuile"], peinture("3e5f8a"), "3e5f8a", False, extra)


def ferme(x, y, M):
    """La ferme de Sylvie : la porte charretière, les bottes à la porte, les œufs frais ; volets lavande passés."""
    def extra(dx, fy, h):
        mq.box("porche_ferme", (3.0, 0.2, 2.9), (dx + 1.8, fy - 0.05, 1.45), M["pierre"], 0, 0.02)
        mq.box("porte_charretiere", (2.4, 0.12, 2.5), (dx + 1.8, fy - 0.12, 1.25), M["bois"], 0, 0.01)
        for k in range(7):
            mq.box("planche", (0.03, 0.13, 2.45), (dx + 0.75 + k * 0.35, fy - 0.14, 1.25), assombrir_mat(M), 0, 0)
        for k in (-1, 1):  # les bottes vertes à la porte
            P.boule("botte_porte", 0.07, (dx - 0.75 + k * 0.09, fy - 0.45, 0.2), P.lisse("3f5a3a", 0.3), None, (0.8, 1.2, 2.4))
        o = mq.box("cagette", (0.5, 0.35, 0.22), (dx - 0.8, fy - 0.6, 0.11), M["bois"], 0.2, 0.01)
        for k in range(4):
            mq.ball("legume", 0.07, (dx - 0.95 + k * 0.1, fy - 0.6, 0.25), mq.mat("chou", "6f9a4a", 0.8), (1, 1, 0.9))
        o = mq.box("pancarte_oeufs", (0.55, 0.03, 0.32), (dx + 0.6, fy - 0.08, 1.55), M["bois"], 0, 0.01)
        o.rotation_euler.y = -0.1
        texte("Œufs frais\nsonnez fort", (dx + 0.6, fy - 0.1, 1.55), 0.08, M["blanc"], (math.pi / 2, 0.1, 0), 0.002, "Caveat-Variable.ttf")
        o = P.tube("fourche_mur", (dx - 1.3, fy - 0.25, 0.0), (dx - 1.15, fy - 0.12, 1.4), 0.016, mq.mat("manche", "8a6440", 0.6), None)
    maison(x, y, 7.2, 6.0, 2, M, M["brique2"], M["tuile"], peinture("7a6a90"), "9a88c0", False, extra)


def assombrir_mat(M):
    return mq.mat("bois_sombre", "4f3626", 0.7, noise=0.3, bump=0.2, scale=12)


def carrefour(M, soir=False):
    """Le carrefour de la RD 12 et de la VC 3, avant les travaux : deux STOP (dont un qui penche), le panneau du projet,
    la boulangerie de Bernard, la ferme de Sylvie, le poteau des directions, l'arrêt de car, la cabane du chantier à venir."""
    RW = 5.0  # largeur des chaussées
    mq.box("sol_herbe", (60, 60, 0.1), (0, 0, -0.06), M["herbe"], 0, 0)
    mq.box("rd12", (60, RW, 0.04), (0, 0, 0.0), M["bitume"], 0, 0)
    mq.box("vc3", (RW, 60, 0.041), (0, 0, 0.0), M["bitume"], 0, 0)
    for sx in (-1, 1):  # les trottoirs : un L par coin, sans recouvrement
        for sy in (-1, 1):
            mq.box("trottoir", (13.4, 1.4, 0.14), (sx * (RW / 2 + 6.7), sy * (RW / 2 + 0.7), 0.07), M["trottoir"], 0, 0.01)
            mq.box("trottoir", (1.4, 12.0, 0.14), (sx * (RW / 2 + 0.7), sy * (RW / 2 + 1.4 + 6.0), 0.07), M["trottoir"], 0, 0.01)
    for t in range(-9, 10):  # pointillés interrompus au carrefour, un peu effacés
        if abs(t) > 1:
            mq.box("ligne", (1.2, 0.12, 0.01), (t * 2.6, 0, 0.025), M["ligne_route"], 0, 0)
            mq.box("ligne", (0.12, 1.2, 0.01), (0, t * 2.6, 0.026), M["ligne_route"], 0, 0)
    # (on roule à droite : la ligne et le mot STOP sur la voie de droite de chaque arrivée de la VC 3)
    mq.box("ligne_stop", (RW / 2 - 0.3, 0.3, 0.01), (RW / 4, RW / 2 + 0.4, 0.026), M["ligne_route"], 0, 0)
    mq.box("ligne_stop", (RW / 2 - 0.3, 0.3, 0.01), (-RW / 4, -RW / 2 - 0.4, 0.026), M["ligne_route"], 0, 0)
    texte("STOP", (RW / 4, RW / 2 + 1.5, 0.03), 0.9, M["ligne_route"], (0, 0, math.pi), 0.002)
    texte("STOP", (-RW / 4, -RW / 2 - 1.5, 0.03), 0.9, M["ligne_route"], (0, 0, 0), 0.002)
    for k in range(5):  # le passage piéton sur la VC 3, au nord du carrefour (presque effacé)
        mq.box("pieton", (0.45, 2.0, 0.01), (-1.7 + k * 0.85, -RW / 2 - 2.4, 0.028), M["ligne_route"], 0, 0)
    # les coins : la boulangerie (nord-ouest), la ferme (nord-est), la cabane et le projet (sud-est), l'arrêt (sud-ouest)
    mq.turned(lambda: boulangerie(-RW / 2 - 4.2, -RW / 2 - 5.2, M), -RW / 2 - 4.2, -RW / 2 - 5.2)
    mq.turned(lambda: ferme(RW / 2 + 5.2, -RW / 2 - 5.2, M), RW / 2 + 5.2, -RW / 2 - 5.2)
    # une maison de l'autre côté de la RD 12, au sud-ouest (vue de dos : son jardin, son linge)
    mq.turned(lambda: maison(-RW / 2 - 4.6, RW / 2 + 6.8, 6.4, 5.5, 2, M, M["brique_peinte"], M["ardoise"], peinture("2c4a73"), "4a6f8f"),
              -RW / 2 - 4.6, RW / 2 + 6.8, 0.0)
    plaque("rd12", (-RW / 2 - 1.75, -RW / 2 - 2.16, 3.0), math.pi, M)
    plaque("vc3", (-RW / 2 - 1.18, -RW / 2 - 2.9, 3.0), math.pi / 2, M, -0.05)
    stop(RW / 2 + 0.5, RW / 2 + 0.6, math.pi, M, 0.0)
    stop(-RW / 2 - 0.5, -RW / 2 - 0.6, 0.0, M, -0.12)  # celui-ci penche : quelqu'un l'a accroché en reculant
    panneau_projet(RW / 2 + 3.2, RW / 2 + 2.6, -0.5 + math.pi, M)
    poteau_direction(RW / 2 + 1.0, RW / 2 + 1.0, M)
    # la cabane du chantier à venir
    cx, cy = RW / 2 + 7.5, RW / 2 + 4.5
    mq.box("cabane", (2.6, 1.6, 2.1), (cx, cy, 1.05), mq.mat("cabane", "e0b43c", 0.6, noise=0.2), 0, 0.03)
    mq.box("cabane_toit", (2.8, 1.8, 0.1), (cx, cy, 2.15), M["metal"], 0, 0.02)
    texte("TP DUBÉTON & FILS", (cx, cy - 0.81, 1.6), 0.18, M["encre"])
    for k in range(4):
        mq.box("palette", (1.0, 0.8, 0.12), (cx - 2.2, cy - 0.3, 0.06 + k * 0.118), M["bois"], 0.1 * k - 0.15, 0.01)
    for k in range(3):
        bpy.ops.mesh.primitive_cone_add(vertices=16, radius1=0.17, radius2=0.03, depth=0.5, location=(cx - 1.0 - k * 0.6, cy - 1.3, 0.25))
        bpy.context.object.data.materials.append(mq.mat("cone", "e8742a", 0.6))
        if k == 2:  # un cône renversé
            bpy.context.object.rotation_euler = (math.pi / 2, 0, 0.7)
            bpy.context.object.location.z = 0.17
    # l'arrêt de car (sud-ouest) et ses horaires
    ax, ay = -RW / 2 - 3.2, RW / 2 + 2.2
    mq.box("abri_toit", (2.6, 1.4, 0.08), (ax, ay, 2.3), M["metal"], 0, 0.02)
    mq.box("abri_fond", (2.6, 0.05, 2.2), (ax, ay + 0.65, 1.15), M["vitre"], 0, 0)
    for k in (-1, 1):
        mq.cyl("abri_pied", 0.04, 2.3, (ax + k * 1.25, ay + 0.65, 1.15), M["metal"], 10)
    mq.box("abri_banc", (1.8, 0.35, 0.05), (ax, ay + 0.4, P.COTES["SEAT"]), M["bois"], 0, 0.01)
    affiche((ax + 0.7, ay + 0.61, 1.45), (0.4, 0.01, 0.5), M["papier"], math.pi, 0.08, M)
    texte("HORAIRES\nun mardi\nsur deux", (ax + 0.7, ay + 0.6, 1.47), 0.06, M["encre"], (math.pi / 2, 0.08, math.pi), 0.001)
    # la vie : un tilleul, un lampadaire, une poubelle, un vélo contre la boulangerie
    mq.arbre(RW / 2 + 4.0, -RW / 2 - 1.6, M, 3.8, 1.5)
    for lx, ly in ((-RW / 2 - 3.2, -RW / 2 - 0.95), (-RW / 2 - 0.9, RW / 2 + 0.9)):
        mq.lampadaire(lx, ly, M)
    plaque("rd12", (RW / 2 + 1.08, -RW / 2 - 2.18, 3.0), 0, M, 0.03)  # (la même rue, de l'autre côté : la ferme)
    velo(-RW / 2 - 6.9, -RW / 2 - 1.75, 0.0, M, 0.16, "bleu")
    for k in range(6):
        px, py = rng.uniform(-RW / 2 - 4, -RW / 2 - 1.5), rng.uniform(-RW / 2 - 1.25, -RW / 2 - 0.25)
        a = rng.uniform(0, math.tau)
        body = mq.ball("pigeon", 0.09, (px, py, 0.24), M["pigeon"], (1.5, 0.9, 0.9))
        body.rotation_euler.z = a
        mq.ball("tete_pigeon", 0.05, (px + math.cos(a) * 0.12, py + math.sin(a) * 0.12, 0.33), M["pigeon"])
    # au loin : les champs, une haie, la route qui file
    for k in range(14):
        mq.ball("haie", rng.uniform(0.6, 0.9), (rng.uniform(-28, 28), -28 + rng.uniform(-1, 1), 0.4), M["feuillage"], (1.4, 1, 0.8))
    reste = accrocher()
    if reste:
        print("Décor : flottent encore", reste)
    if soir:
        lanterne_allumee(M)
        fenetres_du_soir(M, 0.6, 1, 1)


SOLS = ("place", "sol", "sol_herbe", "chaussee", "rd12", "vc3", "fond", "trottoir", "pieton", "ligne", "ligne_stop")


def flottants_du_decor(tol=0.02):
    """Le contrôle « rien ne flotte » du décor : chaque objet touche le sol, ou une chose qui le touche (à 2 cm)."""
    objs = [o for o in bpy.context.scene.objects if o.type in ("MESH", "FONT", "CURVE") and not _de_personnage(o)]
    racines = [o for o in objs if o.name.split(".")[0] in SOLS]
    return P.pieces_flottantes(objs, racines, tol)


def _de_personnage(o):
    while o.parent is not None:
        o = o.parent
    return o.name.startswith("perso_")


def accrocher(max_gap=0.15, tol=0.02):
    """L'accroche (docs/systemes/14-fabrique-des-personnages.md, « rien ne flotte ») : chaque pièce du décor qui ne
    touche rien est poussée jusqu'à la surface la plus proche (vers le bas d'abord, puis à l'horizontale), d'au plus
    max_gap. Une pièce et ses enfants bougent ensemble. Renvoie ce qui flotte encore."""
    from mathutils.bvhtree import BVHTree
    dirs = [Vector((0, 0, -1)), Vector((1, 0, 0)), Vector((-1, 0, 0)), Vector((0, 1, 0)), Vector((0, -1, 0)), Vector((0, 0, 1))]
    for _ in range(4):
        bpy.context.view_layer.update()
        floating = flottants_du_decor(tol)
        if not floating:
            return []
        names = {n.split("#")[0] for n in floating}
        groups = {}
        for n in names:
            o = bpy.data.objects.get(n)
            if o is None:
                continue
            r = o
            while r.parent is not None and not r.parent.name.startswith("perso_"):
                r = r.parent
            groups.setdefault(r.name, r)
        flo_objs = set()
        for r in groups.values():
            flo_objs.add(r.name)
            for c in P.descendants(r):
                flo_objs.add(c.name)
        support = []
        for o in bpy.context.scene.objects:
            if o.type in ("MESH", "FONT", "CURVE") and o.name not in flo_objs and not _de_personnage(o):
                for _n, verts, polys in P._morceaux(o, False):
                    support.append(BVHTree.FromPolygons(verts, polys))
        moved = 0
        for r in groups.values():
            pts = []
            for o in [r] + P.descendants(r):
                if o.type in ("MESH", "FONT", "CURVE"):
                    for _n, verts, _p in P._morceaux(o, False):
                        pts += verts[:: max(1, len(verts) // 400)]
            best = None
            for k, d in enumerate(dirs):
                gap = None
                for v in pts:
                    for t in support:
                        hit = t.ray_cast(v, d, max_gap)
                        if hit[0] is not None and (gap is None or hit[3] < gap):
                            gap = hit[3]
                if gap is not None and (best is None or gap < best[0] - (0.03 if k > 0 else 0)):
                    best = (gap, d)
            if best is not None:
                r.location += best[1] * max(0.0, best[0] - 0.002)
                moved += 1
        if not moved:
            break
    bpy.context.view_layer.update()
    return flottants_du_decor(tol)
