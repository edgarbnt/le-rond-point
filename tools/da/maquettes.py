"""Maquettes de direction artistique (demande de l'auteur du 03/12/2026) : « satire semi-réaliste », un village du Nord
chaleureux, et deux silhouettes de personnages à comparer. Rendu Cycles (processeur), tout construit par le code.

    .tools/bpy/bin/python tools/da/maquettes.py [DOSSIER] [--rapide]

Écrit dans DOSSIER (par défaut docs/da/maquettes/) :
  place_elances.png      la Grand-Place vue comme en jeu, personnages en caricature élancée
  place_grosses_tetes.png  la même, personnages à grosse tête
  personnages.png        les deux silhouettes côte à côte, en gros plan
Ce sont des maquettes : elles montrent une cible (matières, lumière, silhouettes), pas des modèles du jeu.
"""
import math
import os
import random
import sys

import bpy
import addon_utils  # après bpy
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ARGS = [a for a in sys.argv[1:] if not a.startswith("--")]
OUT = ARGS[0] if ARGS else os.path.join(ROOT, "docs", "da", "maquettes")
FAST = "--rapide" in sys.argv
RES = (640, 360) if FAST else (1600, 900)
SAMPLES = 16 if FAST else 96
rng = random.Random(7)


# ---------------------------------------------------------------- outils

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    addon_utils.enable("cycles", default_set=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = SAMPLES
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 6
    sc.render.resolution_x, sc.render.resolution_y = RES
    sc.render.film_transparent = False
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Medium High Contrast"


def hexrgb(h, a=1.0):
    """Une couleur « web » (sRGB) en valeur linéaire, comme l'attend Cycles."""
    def lin(c):
        c /= 255.0
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (lin(int(h[0:2], 16)), lin(int(h[2:4], 16)), lin(int(h[4:6], 16)), a)


def _bsdf(m):
    return next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")


def mat(name, color, rough=0.7, metal=0.0, sss=0.0, noise=0.15, bump=0.15, scale=6.0):
    """Une matière « réelle mais un peu peinte » : couleur, rugosité, une variation douce et un léger relief."""
    m = bpy.data.materials.get(name)
    if m is not None:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = _bsdf(m)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if sss > 0:
        b.inputs["Subsurface Weight"].default_value = sss
        b.inputs["Subsurface Radius"].default_value = (0.9, 0.4, 0.25)
        b.inputs["Subsurface Scale"].default_value = 0.03
    tex = nt.nodes.new("ShaderNodeTexNoise")
    tex.inputs["Scale"].default_value = scale
    tex.inputs["Detail"].default_value = 6.0
    ramp = nt.nodes.new("ShaderNodeMix")
    ramp.data_type = "RGBA"
    ramp.blend_type = "MULTIPLY"
    ramp.inputs["Factor"].default_value = noise
    ramp.inputs[6].default_value = hexrgb(color)
    nt.links.new(tex.outputs["Fac"], ramp.inputs[7])
    nt.links.new(ramp.outputs[2], b.inputs["Base Color"])
    if bump > 0:
        bp = nt.nodes.new("ShaderNodeBump")
        bp.inputs["Strength"].default_value = bump
        nt.links.new(tex.outputs["Fac"], bp.inputs["Height"])
        nt.links.new(bp.outputs["Normal"], b.inputs["Normal"])
    return m


def brick_mat(name, c1, c2, mortar="cfc6b8", scale=9.0, row=0.25, width=0.5, flat=False):
    """La brique du Nord : briques nuancées, joints clairs, relief des joints."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = _bsdf(m)
    b.inputs["Roughness"].default_value = 0.85
    coord = nt.nodes.new("ShaderNodeTexCoord")
    br = nt.nodes.new("ShaderNodeTexBrick")
    br.inputs["Color1"].default_value = hexrgb(c1)
    br.inputs["Color2"].default_value = hexrgb(c2)
    br.inputs["Mortar"].default_value = hexrgb(mortar)
    br.inputs["Scale"].default_value = scale
    br.inputs["Mortar Size"].default_value = 0.018
    br.inputs["Brick Width"].default_value = width
    br.inputs["Row Height"].default_value = row
    br.inputs["Bias"].default_value = 0.0
    br.offset = 0.5
    # la texture brique est plane (x, y) : on la déroule sur les murs (x + y, hauteur), ou à plat pour un sol
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    comb = nt.nodes.new("ShaderNodeCombineXYZ")
    nt.links.new(coord.outputs["Object"], sep.inputs[0])
    if flat:
        nt.links.new(sep.outputs["X"], comb.inputs["X"])
        nt.links.new(sep.outputs["Y"], comb.inputs["Y"])
    else:
        add = nt.nodes.new("ShaderNodeMath")
        add.operation = "ADD"
        nt.links.new(sep.outputs["X"], add.inputs[0])
        nt.links.new(sep.outputs["Y"], add.inputs[1])
        nt.links.new(add.outputs[0], comb.inputs["X"])
        nt.links.new(sep.outputs["Z"], comb.inputs["Y"])
    nt.links.new(comb.outputs[0], br.inputs["Vector"])
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 40.0
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = "MULTIPLY"
    mix.inputs["Factor"].default_value = 0.25
    nt.links.new(br.outputs["Color"], mix.inputs[6])
    nt.links.new(noise.outputs["Fac"], mix.inputs[7])
    nt.links.new(mix.outputs[2], b.inputs["Base Color"])
    bp = nt.nodes.new("ShaderNodeBump")
    bp.inputs["Strength"].default_value = 0.5
    bp.inputs["Distance"].default_value = 0.01
    nt.links.new(br.outputs["Fac"], bp.inputs["Height"])
    nt.links.new(bp.outputs["Normal"], b.inputs["Normal"])
    return m


def box(name, size, at, m, rot=0.0, bevel=0.01):
    bpy.ops.mesh.primitive_cube_add(size=1, location=at, rotation=(0, 0, rot))
    o = bpy.context.object
    o.name = name
    o.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    o.data.materials.append(m)
    if bevel > 0:
        md = o.modifiers.new("b", "BEVEL")
        md.width = bevel
        md.segments = 2
    return o


def cyl(name, r, h, at, m, verts=24, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=h, location=at, vertices=verts, rotation=rot)
    o = bpy.context.object
    o.name = name
    o.data.materials.append(m)
    bpy.ops.object.shade_smooth()
    return o


def ball(name, r, at, m, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, location=at, segments=32, ring_count=16)
    o = bpy.context.object
    o.name = name
    o.scale = scale
    o.data.materials.append(m)
    bpy.ops.object.shade_smooth()
    return o


def prism_roof(name, w, d, h, at, m, rot=0.0):
    """Un toit à deux pans (ardoise) : prisme triangulaire, faîtage selon x."""
    import bmesh
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    hw, hd = w / 2 + 0.15, d / 2 + 0.2
    v = [bm.verts.new(p) for p in [(-hw, -hd, 0), (hw, -hd, 0), (hw, hd, 0), (-hw, hd, 0), (-hw, 0, h), (hw, 0, h)]]
    for f in [(0, 1, 5, 4), (2, 3, 4, 5), (0, 4, 3), (1, 2, 5), (0, 3, 2, 1)]:
        bm.faces.new([v[i] for i in f])
    bm.to_mesh(me)
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    o.location = at
    o.rotation_euler.z = rot
    o.data.materials.append(m)
    md = o.modifiers.new("s", "SOLIDIFY")
    md.thickness = 0.06
    return o


def text(body, at, size, m, rot=(math.pi / 2, 0, 0), extrude=0.01, font_bold=True):
    bpy.ops.object.text_add(location=at, rotation=rot)
    o = bpy.context.object
    o.data.body = body
    o.data.size = size
    o.data.extrude = extrude
    o.data.align_x = "CENTER"
    o.data.materials.append(m)
    return o


# ---------------------------------------------------------------- matières

def materials():
    M = {}
    M["brique"] = brick_mat("brique", "7a3020", "8f3f2a", mortar="b5aa98", scale=5.0)
    M["brique2"] = brick_mat("brique2", "6b3328", "84442f", mortar="aaa090", scale=5.0)
    M["brique_peinte"] = brick_mat("brique_peinte", "e6d7bc", "ecdfc7", mortar="d4c6ac", scale=5.0)  # une façade chaulée
    M["pierre"] = mat("pierre", "d9cfbc", 0.8, noise=0.25, bump=0.3, scale=14)
    M["ardoise"] = brick_mat("ardoise", "3c4148", "474d55", mortar="2b2f35", scale=3.5, row=0.5, width=0.35)
    M["tuile"] = brick_mat("tuile", "9a4a32", "a9573a", mortar="6d3424", scale=3.5, row=0.45, width=0.4)
    M["pave"] = brick_mat("pave", "6f6a64", "86807a", mortar="4a4743", scale=6, row=0.5, width=0.6, flat=True)
    M["trottoir"] = mat("trottoir", "a8a39b", 0.9, noise=0.2, bump=0.2, scale=30)
    M["bitume"] = mat("bitume", "3d3d3f", 0.95, noise=0.3, bump=0.3, scale=60)
    M["vitre"] = mat("vitre", "2a3440", 0.08, metal=0.2, noise=0.05, bump=0)
    M["cadre"] = mat("cadre", "f3efe6", 0.45, noise=0.05, bump=0.02)
    M["porte_verte"] = mat("porte_verte", "2f5a46", 0.4, noise=0.08, bump=0.05)
    M["porte_rouge"] = mat("porte_rouge", "7c2a2a", 0.4, noise=0.08, bump=0.05)
    M["porte_bleue"] = mat("porte_bleue", "2c4a73", 0.4, noise=0.08, bump=0.05)
    M["bois"] = mat("bois", "6b4a33", 0.6, noise=0.35, bump=0.2, scale=12)
    M["metal"] = mat("metal", "2b2f33", 0.35, metal=0.8, noise=0.1, bump=0.05)
    M["or"] = mat("or", "c8a24a", 0.3, metal=1.0, noise=0.05, bump=0)
    M["herbe"] = mat("herbe", "5d7a3c", 0.9, noise=0.4, bump=0.3, scale=20)
    M["feuillage"] = mat("feuillage", "56733a", 0.85, noise=0.5, bump=0.8, scale=14)
    M["tronc"] = mat("tronc", "4f3d2e", 0.9, noise=0.4, bump=0.5)
    M["store"] = mat("store", "8b1e2b", 0.7, noise=0.1, bump=0.05)
    M["rouge"] = mat("rouge", "c0392b", 0.5)
    M["blanc"] = mat("blanc", "f2f0ea", 0.5)
    M["bleu"] = mat("bleu", "2a4b8d", 0.5)
    M["jaune"] = mat("jaune", "e7b52c", 0.5)
    M["cadran"] = mat("cadran", "f4f0e4", 0.4, noise=0.05, bump=0)
    M["encre"] = mat("encre", "1e1b18", 0.5, noise=0, bump=0)
    M["fleurs"] = mat("fleurs", "d24a5c", 0.6, noise=0.3, bump=0.4, scale=30)
    # personnages
    M["peau"] = mat("peau", "e2b296", 0.5, sss=0.25, noise=0.08, bump=0.02, scale=30)
    M["peau2"] = mat("peau2", "b98566", 0.5, sss=0.25, noise=0.08, bump=0.02, scale=30)
    M["costume"] = mat("costume", "2d3340", 0.65, noise=0.15, bump=0.1, scale=60)
    M["chemise"] = mat("chemise", "eef0f2", 0.6, noise=0.05, bump=0.05, scale=80)
    M["gilet"] = mat("gilet", "7a3b54", 0.85, noise=0.25, bump=0.3, scale=90)
    M["jupe"] = mat("jupe", "5b5f66", 0.8, noise=0.2, bump=0.2, scale=90)
    M["cheveux"] = mat("cheveux", "3b2a20", 0.55, noise=0.4, bump=0.4, scale=60)
    M["cheveux_gris"] = mat("cheveux_gris", "b9b4ad", 0.55, noise=0.4, bump=0.4, scale=60)
    M["oeil"] = mat("oeil", "f5f3ee", 0.15, noise=0, bump=0)
    M["pupille"] = mat("pupille", "1a1614", 0.1, noise=0, bump=0)
    M["chemise_dossier"] = mat("chemise_dossier", "e5862d", 0.6, noise=0.05, bump=0.02)
    M["pigeon"] = mat("pigeon", "7d8189", 0.7, noise=0.3, bump=0.2, scale=40)
    M["chaussure"] = mat("chaussure", "1f1a17", 0.35, noise=0.1, bump=0.05)
    M["peau3"] = mat("peau3", "d99a7c", 0.5, sss=0.25, noise=0.1, bump=0.02, scale=30)
    M["pull"] = mat("pull", "2e4a6b", 0.9, noise=0.25, bump=0.35, scale=120)
    M["velours"] = mat("velours", "6a4c35", 0.9, noise=0.3, bump=0.3, scale=150)
    M["manteau"] = mat("manteau", "a33a2c", 0.8, noise=0.2, bump=0.2, scale=90)
    M["pantalon_gris"] = mat("pantalon_gris", "54565b", 0.8, noise=0.2, bump=0.2, scale=90)
    M["cheveux_blancs"] = mat("cheveux_blancs", "dcd6cc", 0.6, noise=0.3, bump=0.4, scale=60)
    M["casquette"] = mat("casquette", "3b3f3a", 0.85, noise=0.3, bump=0.3, scale=90)
    return M


# ---------------------------------------------------------------- le décor : une Grand-Place du Nord

def window(at, w, h, M, rot=0.0, shutters=None):
    """Une fenêtre à petits carreaux, encadrement de pierre claire, appui saillant."""
    x, y, z = at
    c, s = math.cos(rot), math.sin(rot)
    def off(dx, dy):
        return (x + dx * c - dy * s, y + dx * s + dy * c)
    ox, oy = off(0, -0.04)
    box("encadr", (w + 0.16, 0.1, h + 0.16), (ox, oy, z), M["pierre"], rot, 0.01)
    ox, oy = off(0, -0.08)
    box("vitre", (w, 0.04, h), (ox, oy, z), M["vitre"], rot, 0)
    for k in (-1, 0, 1):  # les petits bois
        ox, oy = off(k * w / 3, -0.11)
        box("bois", (0.025, 0.02, h), (ox, oy, z), M["cadre"], rot, 0)
    for k in (-1, 1):
        ox, oy = off(0, -0.11)
        box("bois", (w, 0.02, 0.025), (ox, oy, z + k * h / 6), M["cadre"], rot, 0)
    ox, oy = off(0, -0.12)
    box("appui", (w + 0.26, 0.16, 0.06), (ox, oy, z - h / 2 - 0.08), M["pierre"], rot, 0.01)


def maison(x, y, w, d, floors, M, wall, roof, door, rot=0.0, gable=True):
    h = floors * 2.8 + 0.4
    box("mur", (w, d, h), (x, y, h / 2), wall, rot, 0.02)
    box("soubassement", (w + 0.04, d + 0.04, 0.5), (x, y, 0.25), M["pierre"], rot, 0.01)
    box("bandeau", (w + 0.06, d + 0.06, 0.12), (x, y, h - 0.06), M["pierre"], rot, 0.01)
    prism_roof("toit", w, d, 2.2 if gable else 1.4, (x, y, h), roof, rot)
    # cheminée
    box("cheminee", (0.5, 0.5, 1.6), (x + w * 0.3, y + 0.4, h + 1.6), wall, rot, 0.01)
    fy = y - d / 2
    for f in range(floors):
        n = max(1, int(w // 2.2))
        for k in range(n):
            fx = x - w / 2 + (k + 0.5) * w / n
            if f == 0 and k == n // 2:
                box("porte", (1.0, 0.12, 2.1), (fx, fy - 0.02, 1.05 + 0.3), door, rot, 0.01)
                box("linteau", (1.2, 0.16, 0.18), (fx, fy - 0.05, 2.5), M["pierre"], rot, 0.01)
                continue
            window((fx, fy, 1.6 + f * 2.8), 0.95, 1.4, M)


def mairie(x, y, M):
    """La mairie à beffroi : brique, chaînages de pierre, horloge, flèche d'ardoise, drapeaux."""
    w, d, h = 12.0, 7.0, 7.4
    box("mairie", (w, d, h), (x, y, h / 2), M["brique"], 0, 0.02)
    for k in (-1, 1):  # chaînages d'angle
        for j in range(9):
            box("chaine", (0.5 if j % 2 else 0.7, d + 0.06, 0.38), (x + k * (w / 2 - 0.25), y, 0.6 + j * 0.8), M["pierre"], 0, 0.01)
    box("corniche", (w + 0.3, d + 0.3, 0.35), (x, y, h), M["pierre"], 0, 0.02)
    prism_roof("toit_mairie", w, d, 3.0, (x, y, h + 0.1), M["ardoise"])
    fy = y - d / 2
    for k in range(-2, 3):
        if k == 0:
            continue
        window((x + k * 2.3, fy, 2.0), 1.1, 1.9, M)
        window((x + k * 2.3, fy, 5.1), 1.1, 1.9, M)
    # le porche et le perron
    box("porche", (2.6, 0.4, 3.6), (x, fy - 0.15, 1.8), M["pierre"], 0, 0.03)
    box("porte_mairie", (1.7, 0.2, 2.8), (x, fy - 0.3, 1.7), M["porte_bleue"], 0, 0.01)
    for s in range(3):
        box("marche", (4.0 - s * 0.4, 1.4 - s * 0.35, 0.18), (x, fy - 0.9 + s * 0.17, 0.09 + s * 0.18), M["pierre"], 0, 0.01)
    text("MAIRIE", (x, fy - 0.36, 4.0), 0.42, M["encre"])
    # drapeaux : deux hampes inclinées de part et d'autre du porche
    for side in (-1, 1):
        hx = x + side * 1.9
        cyl("hampe", 0.025, 1.7, (hx, fy - 0.6, 4.0), M["metal"], 8, rot=(math.radians(-35), 0, 0))
        for k, col in enumerate(["bleu", "blanc", "rouge"] if side < 0 else ["jaune", "rouge", "jaune"]):
            box("drapeau", (0.26, 0.02, 0.55), (hx + 0.16 + k * 0.26 - 0.4 * (side > 0) * 0, fy - 1.05, 4.15), M[col], 0, 0)
    # le beffroi flamand : une tour élancée, des tourelles d'angle, un bulbe d'ardoise et un lanternon
    bx, by, bw = x, y + 0.6, 2.8
    tower = 9.0
    box("beffroi", (bw, bw, tower), (bx, by, h + tower / 2), M["brique"], 0, 0.02)
    for j in range(3):  # bandeaux de pierre
        box("bandeau_beffroi", (bw + 0.12, bw + 0.12, 0.18), (bx, by, h + 2.6 + j * 3.0), M["pierre"], 0, 0.01)
    box("beffroi_corniche", (bw + 0.4, bw + 0.4, 0.35), (bx, by, h + tower + 0.1), M["pierre"], 0, 0.02)
    fz = by - bw / 2
    cyl("cadran", 0.85, 0.12, (bx, fz - 0.06, h + 4.4), M["cadran"], 48, rot=(math.pi / 2, 0, 0))
    cyl("cadran_bord", 0.92, 0.08, (bx, fz - 0.03, h + 4.4), M["or"], 48, rot=(math.pi / 2, 0, 0))
    box("aiguille", (0.05, 0.02, 0.62), (bx, fz - 0.14, h + 4.62), M["encre"], 0, 0)
    box("aiguille2", (0.45, 0.02, 0.05), (bx + 0.2, fz - 0.14, h + 4.4), M["encre"], 0, 0)
    for k in (-1, 1):  # les abat-sons : deux hautes baies, des lames de bois dans l'ombre
        box("baie_cadre", (0.8, 0.08, 2.1), (bx + k * 0.65, fz - 0.01, h + 7.0), M["pierre"], 0, 0.01)
        box("baie_fond", (0.6, 0.06, 1.9), (bx + k * 0.65, fz - 0.05, h + 7.0), M["encre"], 0, 0)
        for j in range(7):
            o = box("lame", (0.6, 0.04, 0.06), (bx + k * 0.65, fz - 0.1, h + 6.2 + j * 0.27), M["bois"], 0, 0)
            o.rotation_euler.x = 0.5
    top = h + tower + 0.3
    for cx in (-1, 1):  # les tourelles d'angle
        for cy in (-1, 1):
            tx, ty = bx + cx * (bw / 2 + 0.05), by + cy * (bw / 2 + 0.05)
            cyl("tourelle", 0.28, 1.1, (tx, ty, top + 0.4), M["brique"], 12)
            bpy.ops.mesh.primitive_cone_add(vertices=12, radius1=0.36, depth=1.3, location=(tx, ty, top + 1.6))
            bpy.context.object.data.materials.append(M["ardoise"])
            ball("pommeau", 0.07, (tx, ty, top + 2.3), M["or"])
    cyl("tambour", 1.15, 1.6, (bx, by, top + 0.8), M["brique"], 8)
    ball("bulbe", 1.35, (bx, by, top + 2.4), M["ardoise"], (1, 1, 1.1))
    cyl("lanternon", 0.45, 1.3, (bx, by, top + 4.2), M["bois"], 8)
    for k in range(8):
        a = k * math.tau / 8
        box("baie", (0.18, 0.05, 0.8), (bx + math.cos(a) * 0.46, by + math.sin(a) * 0.46, top + 4.2), M["vitre"], a + math.pi / 2, 0)
    ball("bulbe2", 0.55, (bx, by, top + 5.1), M["ardoise"], (1, 1, 1.2))
    bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=0.3, depth=1.6, location=(bx, by, top + 6.2))
    bpy.context.object.data.materials.append(M["ardoise"])
    cyl("girouette", 0.03, 1.2, (bx, by, top + 7.4), M["or"])
    ball("boule", 0.12, (bx, by, top + 7.0), M["or"])
    box("coq", (0.5, 0.03, 0.35), (bx + 0.1, by, top + 7.9), M["or"], 0, 0)


def estaminet(x, y, M):
    maison(x, y, 7.0, 6.0, 2, M, M["brique2"], M["tuile"], M["porte_verte"])
    fy = y - 3.0
    # la devanture : boiseries vertes, store rouge, enseigne
    box("devanture", (6.6, 0.15, 2.6), (x, fy - 0.08, 1.5), M["porte_verte"], 0, 0.02)
    for k in (-1, 1):
        box("vitrine", (2.2, 0.05, 1.6), (x + k * 1.8, fy - 0.17, 1.7), M["vitre"], 0, 0)
    box("porte_est", (1.0, 0.05, 2.1), (x, fy - 0.17, 1.25), M["vitre"], 0, 0)
    box("enseigne", (5.0, 0.1, 0.55), (x, fy - 0.2, 3.1), M["encre"], 0, 0.01)
    text("ESTAMINET · CHEZ GÉRARD", (x, fy - 0.27, 2.98), 0.28, M["or"])
    # le store à rayures (rouge et crème)
    for k in range(11):
        bpy.ops.mesh.primitive_plane_add(size=1, location=(x - 3.0 + k * 0.6, fy - 0.9, 2.65))
        o = bpy.context.object
        o.scale = (0.3, 0.9, 1)
        o.rotation_euler.x = -0.35
        o.data.materials.append(M["store"] if k % 2 == 0 else M["cadre"])
    # la terrasse : tables et chaises de bistrot
    for k, tx in enumerate((-2.0, 0.6, 2.6)):
        ty = fy - 2.2
        cyl("pied", 0.03, 0.75, (x + tx, ty, 0.375), M["metal"])
        cyl("plateau", 0.35, 0.03, (x + tx, ty, 0.76), M["metal"])
        for a in (0.8, 3.9):
            cx, cy = x + tx + math.cos(a) * 0.6, ty + math.sin(a) * 0.6
            box("assise", (0.4, 0.4, 0.04), (cx, cy, 0.46), M["bois"], a, 0.005)
            box("dossier", (0.4, 0.04, 0.45), (cx + math.cos(a) * 0.2, cy + math.sin(a) * 0.2, 0.7), M["bois"], a + math.pi / 2, 0.005)
            for px, py in ((-0.17, -0.17), (0.17, -0.17), (-0.17, 0.17), (0.17, 0.17)):
                cyl("pied_ch", 0.015, 0.46, (cx + px, cy + py, 0.23), M["metal"], 8)
        cyl("verre", 0.04, 0.14, (x + tx + 0.1, ty, 0.84), M["vitre"], 12)
    # l'ardoise du menu
    box("ardoise_menu", (0.7, 0.05, 0.95), (x + 3.4, fy - 0.6, 0.6), M["encre"], 0.3, 0.01)
    text("Plat du jour :\nCarbonnade", (x + 3.38, fy - 0.66, 0.85), 0.09, M["blanc"], (math.pi / 2, 0, 0.3), 0.002, False)


def arbre(x, y, M, h=4.2, r=1.7):
    """Un tilleul : tronc qui s'évase, branches, et un houppier de touffes bosselées (pas une boule lisse)."""
    cyl("tronc", 0.17, h, (x, y, h / 2), M["tronc"], 10)
    for a in range(4):
        ang = a * math.pi / 2 + 0.4
        cyl("branche", 0.07, 1.4, (x + math.cos(ang) * 0.35, y + math.sin(ang) * 0.35, h + 0.3), M["tronc"], 8,
            rot=(math.sin(ang) * -0.6, math.cos(ang) * 0.6, 0))
    tex = bpy.data.textures.get("touffes") or bpy.data.textures.new("touffes", "CLOUDS")
    tex.noise_scale = 0.35
    for k in range(16):
        u, v = rng.uniform(0, math.tau), rng.uniform(0.15, 1.0)
        at = (x + math.cos(u) * r * v * 0.8, y + math.sin(u) * r * v * 0.8, h + 0.6 + rng.uniform(-0.3, 1.3) * (1.2 - v))
        o = ball("feuilles", r * rng.uniform(0.38, 0.55), at, M["feuillage"], (1, 1, 0.85))
        d = o.modifiers.new("d", "DISPLACE")
        d.texture = tex
        d.strength = 0.35
        d.mid_level = 0.5


def lampadaire(x, y, M):
    cyl("mat", 0.06, 3.6, (x, y, 1.8), M["metal"], 12)
    cyl("socle", 0.14, 0.4, (x, y, 0.2), M["metal"], 12)
    box("lanterne", (0.34, 0.34, 0.5), (x, y, 3.8), M["vitre"], 0.785, 0.02)
    bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=0.32, depth=0.3, location=(x, y, 4.2), rotation=(0, 0, 0.785))
    bpy.context.object.data.materials.append(M["metal"])


def turned(build, cx, cy, angle=math.pi):
    """Construit puis fait pivoter autour de (cx, cy) : par défaut 180°, la façade regarde la place (+y)."""
    from mathutils import Matrix
    before = set(bpy.data.objects)
    build()
    bpy.context.view_layer.update()  # les matrices des objets retouchés après création (rotation) doivent être à jour
    rot = Matrix.Translation((cx, cy, 0)) @ Matrix.Rotation(angle, 4, "Z") @ Matrix.Translation((-cx, -cy, 0))
    for o in set(bpy.data.objects) - before:
        if o.parent is None:
            o.matrix_world = rot @ o.matrix_world


def decor(M):
    # le sol : la place pavée, la chaussée, les trottoirs
    box("place", (60, 50, 0.1), (0, -5, -0.05), M["pave"], 0, 0)
    box("chaussee", (40, 6, 0.02), (0, 9.5, 0.0), M["bitume"], 0, 0)
    for yy in (6.3, 12.7):
        box("trottoir", (40, 0.6, 0.16), (0, yy, 0.08), M["trottoir"], 0, 0.01)
    for k in range(-6, 7):  # la ligne blanche
        box("ligne", (1.2, 0.12, 0.01), (k * 3.0, 9.5, 0.02), M["blanc"], 0, 0)
    turned(lambda: mairie(0, -13.0, M), 0, -13.0)
    turned(lambda: estaminet(10.0, -11.5, M), 10.0, -11.5)
    turned(lambda: maison(-16.5, -11.5, 5.5, 6.0, 3, M, M["brique"], M["ardoise"], M["porte_bleue"]), -16.5, -11.5)
    turned(lambda: maison(-9.8, -11.5, 6.2, 6.0, 2, M, M["brique_peinte"], M["tuile"], M["porte_verte"]), -9.8, -11.5)
    turned(lambda: maison(16.2, -11.5, 5.8, 6.0, 3, M, M["brique2"], M["ardoise"], M["porte_bleue"]), 16.2, -11.5)
    # les côtés de la place : des rangées de maisons qui se font face (le cadre se referme)
    walls = [M["brique"], M["brique2"], M["brique_peinte"], M["brique"], M["brique2"]]
    roofs = [M["ardoise"], M["tuile"], M["tuile"], M["ardoise"], M["tuile"]]
    doors = [M["porte_verte"], M["porte_bleue"], M["porte_rouge"], M["porte_bleue"], M["porte_verte"]]
    for side in (-1, 1):
        yy = -6.0
        for k in range(4):
            w = 4.6 + (k * 7 + (side > 0) * 3) % 4 * 0.6
            fl = 2 + (k + (side > 0)) % 2
            i = (k + (side > 0) * 2) % 5
            cx = side * 15.5
            turned(lambda cx=cx, yy=yy, w=w, fl=fl, i=i: maison(cx, yy + w / 2, w, 6.0, fl, M, walls[i], roofs[i], doors[i]),
                   cx, yy + w / 2, -side * math.pi / 2)
            yy += w + 0.05
    for tx in (-6.0, 6.0):  # deux tilleuls taillés
        arbre(tx, -6.0, M)
        cyl("grille", 0.6, 0.05, (tx, -6.0, 0.03), M["metal"], 24)
    for lx in (-9.0, 9.0, -15.0, 15.0):
        lampadaire(lx, 5.0, M)
    # une guirlande de fanions entre les deux tilleuls (le village prépare sa fête)
    cols = ["rouge", "jaune", "bleu", "blanc"]
    n = 22
    for k in range(n + 1):
        t = k / n
        px, pz = -6.0 + 12.0 * t, 4.6 - 0.9 * math.sin(math.pi * t)
        if k < n:
            bpy.ops.mesh.primitive_cone_add(vertices=3, radius1=0.16, depth=0.34, location=(px + 0.27, -3.0, pz - 0.2),
                                            rotation=(math.pi, 0, 0))
            o = bpy.context.object
            o.location.y = -6.0
            o.scale.y = 0.08
            o.data.materials.append(M[cols[k % 4]])
    for k in range(n):
        t0, t1 = k / n, (k + 1) / n
        a = Vector((-6.0 + 12.0 * t0, -6.0, 4.6 - 0.9 * math.sin(math.pi * t0)))
        b = Vector((-6.0 + 12.0 * t1, -6.0, 4.6 - 0.9 * math.sin(math.pi * t1)))
        d = b - a
        o = cyl("fil", 0.008, d.length, (a + b) / 2, M["encre"], 6)
        o.rotation_euler = Vector((0, 0, 1)).rotation_difference(d).to_euler()
    # des pigeons
    for k in range(9):
        px, py = rng.uniform(1.8, 4.5), rng.uniform(-1.0, 2.0)
        a = rng.uniform(0, math.tau)
        body = ball("pigeon", 0.09, (px, py, 0.1), M["pigeon"], (1.5, 0.9, 0.9))
        body.rotation_euler.z = a
        ball("tete_pigeon", 0.05, (px + math.cos(a) * 0.12, py + math.sin(a) * 0.12, 0.19), M["pigeon"])
    # le banc, la poubelle, les jardinières
    box("banc", (1.8, 0.45, 0.08), (3.0, 1.5, 0.45), M["bois"], 0, 0.01)
    box("banc_dos", (1.8, 0.06, 0.4), (3.0, 1.72, 0.72), M["bois"], 0, 0.01)
    for k in (-1, 1):
        box("banc_pied", (0.06, 0.45, 0.45), (3.0 + k * 0.8, 1.5, 0.22), M["metal"], 0, 0)
    cyl("poubelle", 0.25, 0.8, (5.0, 1.5, 0.4), M["porte_verte"], 16)
    for jx in (-2.4, 2.4):
        box("jardiniere", (1.2, 0.5, 0.45), (jx, -8.6, 0.22), M["pierre"], 0, 0.02)
        ball("fleurs", 0.4, (jx - 0.3, -8.6, 0.55), M["fleurs"], (1, 0.6, 0.5))
        ball("fleurs", 0.4, (jx + 0.3, -8.6, 0.55), M["fleurs"], (1, 0.6, 0.5))
    def panneaux():
        # le panneau d'affichage municipal (l'humour : la paperasse)
        box("panneau", (1.4, 0.08, 1.0), (-4.0, -4.2, 1.5), M["bois"], 0, 0.01)
        for k in range(5):
            box("affiche", (0.3, 0.01, 0.4), (-4.45 + k * 0.23, -4.25, 1.5 + (k % 2) * 0.12),
                M["blanc"] if k % 3 else M["jaune"], rng.uniform(-0.1, 0.1), 0)
        cyl("pied_panneau", 0.04, 1.0, (-4.0, -4.2, 0.5), M["metal"])
        # le panneau de chantier : « Ici, bientôt, un rond-point »
        box("chantier", (1.6, 0.05, 1.0), (7.5, 4.5, 1.6), M["jaune"], -0.2, 0.01)
        text("ICI, BIENTÔT :\nUN ROND-POINT", (7.48, 4.44, 1.72), 0.15, M["encre"], (math.pi / 2, 0, -0.2), 0.003)
        for k in (-1, 1):
            cyl("pied_chantier", 0.035, 1.2, (7.5 + k * 0.7, 4.6, 0.6), M["metal"])
    turned(panneaux, 2.0, 0.0)
    # une vieille camionnette (la silhouette, sans marque)
    vx, vy = 9.0, -3.2
    box("camion", (4.2, 1.8, 1.6), (vx, vy, 1.2), M["blanc"], 0, 0.15)
    box("cabine_vitre", (0.05, 1.5, 0.6), (vx + 2.1, vy, 1.65), M["vitre"], 0, 0)
    for wx in (-1.3, 1.3):
        for wy in (-0.85, 0.85):
            cyl("roue", 0.38, 0.25, (vx + wx, vy + wy, 0.38), M["chaussure"], 24, rot=(math.pi / 2, 0, 0))
    box("pare_brise", (0.05, 1.5, 0.55), (vx - 2.12, vy, 1.62), M["vitre"], 0, 0)
    box("bande", (4.22, 1.82, 0.18), (vx, vy, 0.85), M["porte_bleue"], 0, 0.02)
    text("TOUT POUR LA FÊTE", (vx + 0.2, vy + 0.92, 1.35), 0.2, M["porte_bleue"], (math.pi / 2, 0, math.pi))
    # un vélo couché contre le tilleul
    for wx in (-0.55, 0.55):
        bpy.ops.mesh.primitive_torus_add(major_radius=0.33, minor_radius=0.025, location=(-6.0 + wx, -5.3, 0.34),
                                         rotation=(math.pi / 2, 0, 0))
        bpy.context.object.data.materials.append(M["chaussure"])
    box("cadre_velo", (1.0, 0.04, 0.05), (-6.0, -5.3, 0.6), M["rouge"], 0, 0)
    box("selle", (0.25, 0.1, 0.05), (-5.65, -5.3, 0.92), M["chaussure"], 0, 0)
    cyl("guidon", 0.02, 0.5, (-6.45, -5.3, 0.95), M["metal"], 8, rot=(math.pi / 2, 0, 0))


# ---------------------------------------------------------------- les personnages

_meta_id = [0]


class Blob:
    """Un volume organique (métaballes) : des capsules et des ellipsoïdes qui se fondent, une seule matière."""

    def __init__(self, what, m, parent, gain=1.0):
        self.gain = gain  # un élément paraît plus petit que son rayon (seuil) : on compense
        _meta_id[0] += 1
        self.mb = bpy.data.metaballs.new("mb%d%s" % (_meta_id[0], what))
        self.mb.resolution = 0.05
        self.mb.render_resolution = 0.012
        self.mb.threshold = 0.6
        self.obj = bpy.data.objects.new("mb%d%s" % (_meta_id[0], what), self.mb)  # une famille par nom de base
        bpy.context.collection.objects.link(self.obj)
        self.obj.data.materials.append(m)
        self.obj.parent = parent

    def ell(self, at, r, size=(1, 1, 1), stiff=2.0):
        e = self.mb.elements.new()
        e.type = "ELLIPSOID"
        e.co = at
        e.radius = r * self.gain
        e.size_x, e.size_y, e.size_z = size
        e.stiffness = stiff
        return e

    def cap(self, p0, p1, r, stiff=2.0):
        p0, p1 = Vector(p0), Vector(p1)
        d = p1 - p0
        e = self.mb.elements.new()
        e.type = "CAPSULE"
        e.co = (p0 + p1) / 2
        e.radius = r * self.gain
        e.size_x = d.length / 2
        e.rotation = Vector((1, 0, 0)).rotation_difference(d.normalized())
        e.stiffness = stiff
        return e


ROLES = {
    # haut, bas, peau, cheveux, ventre, nez, carrure
    "maire": ("costume", "costume", "peau", "cheveux_gris", 1.35, 1.25, 1.1),
    "secretaire": ("gilet", "jupe", "peau2", "cheveux", 0.9, 0.85, 0.85),
    "habitant": ("pull", "velours", "peau3", "cheveux_gris", 1.15, 1.5, 1.05),
    "habitante": ("manteau", "pantalon_gris", "peau", "cheveux_blancs", 1.0, 1.05, 0.95),
}


def personnage(x, y, rot, style, M, role, pose=0.0):
    """style « elance » : caricature aux proportions presque réelles (tête un peu forte, nez marqué, longs membres) ;
    « grosse_tete » : tête de 40 % de la hauteur, petit corps, très lisible de loin.
    Construit face à -y en local ; rot tourne le personnage. pose : de 0 (repos) à 1 (geste du bras droit)."""
    top, bottom, skin_n, hair_n, belly, nose, broad = ROLES[role]
    root = bpy.data.objects.new("perso_%s_%s" % (role, style), None)
    bpy.context.collection.objects.link(root)
    big = style == "grosse_tete"
    H = 1.82 if not big else 1.3
    head_r = 0.14 if not big else 0.255
    leg = H * (0.48 if not big else 0.3)
    torso_h = H * (0.29 if not big else 0.25)
    sw = (0.19 if not big else 0.17) * broad  # demi-largeur des épaules
    skin = Blob("peau", M[skin_n], root)
    cloth = Blob("haut", M[top], root, 1.45)
    pants = Blob("bas", M[bottom], root, 1.4)
    hair = Blob("cheveux", M[hair_n], root)
    lr = 0.075 if not big else 0.08
    # jambes (un peu écartées), bassin
    for k in (-1, 1):
        pants.cap((k * 0.09, 0, leg), (k * 0.1, 0.01, leg * 0.52), lr)
        pants.cap((k * 0.1, 0.01, leg * 0.52), (k * 0.105, 0.0, 0.1), lr * 0.8)
        ball("chaussure", 0.085, (k * 0.105, -0.06, 0.055), M["chaussure"], (0.85, 1.6, 0.6))
    pants.ell((0, 0, leg + 0.02), 0.17, (1.0 * broad, 0.75, 0.6))
    # le buste : la taille, la poitrine, le ventre (en avant), les épaules
    waist = leg + 0.04
    chest = waist + torso_h * 0.7
    shoulder = waist + torso_h
    cloth.cap((0, 0, waist + 0.03), (0, 0, shoulder - 0.12), 0.15 * broad)  # un buste d'une pièce
    if belly > 1.0:
        cloth.ell((0, -0.05 * belly, waist + torso_h * 0.3), 0.17 * belly, (0.95, 0.85, 0.8), 2.5)
    cloth.cap((-sw, 0, shoulder - 0.08), (sw, 0, shoulder - 0.08), 0.07)  # la ligne d'épaules, basse et ronde
    # bras : le gauche le long du corps, le droit fait un geste selon la pose
    ar = 0.05 if not big else 0.055
    al = torso_h * (0.95 if not big else 0.9)
    for k in (-1, 1):
        s0 = Vector((k * (sw + 0.03), 0, shoulder - 0.1))
        if k == 1 and pose > 0:
            elbow = s0 + Vector((0.12, -0.12 * pose, -al * 0.45))
            hand = elbow + Vector((0.02, -0.22 * pose, al * 0.25 * pose))
        else:
            elbow = s0 + Vector((k * 0.05, 0.02, -al * 0.5))
            hand = elbow + Vector((k * 0.02, -0.04, -al * 0.48))
        cloth.cap(s0, elbow, ar)
        cloth.cap(elbow, hand, ar * 0.85)
        skin.ell(hand + Vector((0, -0.01, -0.035)), 0.05 if not big else 0.055, (0.8, 0.7, 1.1))
    # le cou et la tête : un crâne, une mâchoire, un nez de caricature, des oreilles
    neck_top = shoulder + 0.0
    skin.cap((0, 0.01, shoulder - 0.04), (0, 0.0, neck_top + 0.03), 0.05 if not big else 0.07)
    hz = neck_top + head_r * 0.95
    skin.ell((0, 0, hz + head_r * 0.05), head_r, (0.92, 0.98, 1.08))
    skin.ell((0, -head_r * 0.25, hz - head_r * 0.45), head_r * 0.7, (1.0 * (0.9 + 0.1 * belly), 0.95, 0.7))  # la mâchoire
    skin.ell((0, -head_r * 0.95, hz - head_r * 0.08), head_r * 0.24 * nose, (0.75, 1.0 + 0.5 * nose, 1.0), 3.0)  # le nez
    for k in (-1, 1):
        skin.ell((k * head_r * 0.92, 0.02, hz), head_r * 0.22, (0.45, 0.8, 1.15), 3.0)
        # les yeux (blanc, pupille), les sourcils
        ex, ey, ez = k * head_r * 0.34, -head_r * 0.8, hz + head_r * 0.16
        ball("oeil", head_r * 0.16, (ex, ey, ez), M["oeil"])
        ball("pupille", head_r * 0.075, (ex * 0.95, ey - head_r * 0.14, ez - head_r * 0.01), M["pupille"])
        o = ball("sourcil", head_r * 0.13, (ex * 1.05, ey - head_r * 0.08, ez + head_r * 0.24), M[hair_n], (1.7, 0.55, 0.45))
        o.rotation_euler.y = -k * (0.25 if role in ("maire", "habitant") else -0.15)
    for o in list(bpy.context.collection.objects):
        if o.parent is None and o.type == "MESH" and o.name.split(".")[0] in ("chaussure", "oeil", "pupille", "sourcil"):
            o.parent = root
    # les signes de chacun
    if role == "maire":
        hair.ell((0, head_r * 0.2, hz + head_r * 0.45), head_r * 0.85, (1.0, 0.95, 0.55))
        for k in (-1, 1):
            hair.ell((k * head_r * 0.75, head_r * 0.25, hz + head_r * 0.1), head_r * 0.35, (0.6, 1, 1))
            hair.ell((k * head_r * 0.28, -head_r * 0.98, hz - head_r * 0.38), head_r * 0.28, (1.5, 0.6, 0.5), 3.0)  # moustache
        for k, col in enumerate(["bleu", "blanc", "rouge"]):  # l'écharpe tricolore : un anneau en bandoulière
            rr = 0.125 * broad * 1.45  # le buste visible (le seuil des métaballes le rend plus fin que son rayon)
            bpy.ops.mesh.primitive_torus_add(major_radius=rr, minor_radius=0.022, major_segments=48, minor_segments=8,
                                             location=(0, 0, 0))
            o = bpy.context.object
            o.data.materials.append(M[col])
            bpy.ops.object.shade_smooth()
            o.scale = (1.55, 1.0 + 0.6 * (belly - 1.0), 1.0)  # un cylindre coupé en biais : de l'épaule à la hanche
            o.rotation_euler = (0, 0.9, 0)
            o.location = (0.035 * (k - 1), -0.015 - 0.03 * (belly - 1.0), waist + torso_h * 0.5)
            o.parent = root
    elif role == "secretaire":
        hair.ell((0, head_r * 0.1, hz + head_r * 0.3), head_r * 1.0, (1.0, 1.0, 0.78))
        hair.ell((0, head_r * 0.85, hz + head_r * 0.55), head_r * 0.42)  # le chignon
        for k in (-1, 1):
            hair.ell((k * head_r * 0.7, head_r * 0.1, hz - head_r * 0.05), head_r * 0.4, (0.55, 0.9, 1.1))
            bpy.ops.mesh.primitive_torus_add(major_radius=head_r * 0.24, minor_radius=head_r * 0.028,
                                             location=(k * head_r * 0.34, -head_r * 1.0, hz + head_r * 0.16),
                                             rotation=(math.pi / 2, 0, 0))
            bpy.context.object.data.materials.append(M["metal"])
            bpy.context.object.parent = root
        o = box("dossier", (0.3, 0.03, 0.4), (-sw - 0.1, -0.12, waist + torso_h * 0.35), M["chemise_dossier"], 0.25, 0.005)
        o.parent = root
    elif role == "habitant":
        for k in (-1, 1):
            hair.ell((k * head_r * 0.3, -head_r * 0.98, hz - head_r * 0.36), head_r * 0.32, (1.5, 0.65, 0.55), 3.0)
        cyl("casquette", head_r * 1.0, head_r * 0.35, (0, 0.0, hz + head_r * 0.62), M["casquette"], 32).parent = root
        o = ball("visiere", head_r * 0.75, (0, -head_r * 0.75, hz + head_r * 0.5), M["casquette"], (1.0, 0.8, 0.12))
        o.parent = root
    elif role == "habitante":
        for j in range(9):  # la permanente
            a = j / 9 * math.tau
            hair.ell((math.cos(a) * head_r * 0.7, math.sin(a) * head_r * 0.6 + head_r * 0.15, hz + head_r * 0.45),
                     head_r * 0.38)
        hair.ell((0, head_r * 0.2, hz + head_r * 0.7), head_r * 0.5)
        o = box("cabas", (0.28, 0.14, 0.3), (-sw - 0.16, -0.02, waist - 0.05), M["store"], 0, 0.03)
        o.parent = root
        cyl("poireau", 0.025, 0.45, (-sw - 0.12, -0.02, waist + 0.2), M["herbe"], 8, rot=(0.2, 0, 0)).parent = root
    root.location = (x, y, 0)
    root.rotation_euler.z = rot
    return root


# ---------------------------------------------------------------- lumière et caméra

def lumiere(side=1):
    """side=+1 : le soleil vient de +y (la place), -1 : de -y."""
    w = bpy.data.worlds.new("ciel")
    bpy.context.scene.world = w
    w.use_nodes = True
    nt = w.node_tree
    bg = nt.nodes["Background"]
    sky = nt.nodes.new("ShaderNodeTexSky")
    try:
        sky.sky_type = "MULTIPLE_SCATTERING"
    except TypeError:
        sky.sky_type = "NISHITA"
    sky.sun_disc = False  # le soleil, c'est la lampe (le disque du ciel brûlerait tout)
    sky.sun_elevation = math.radians(14)
    sky.sun_rotation = math.radians(215)
    sky.air_density = 1.4
    sky.aerosol_density = 2.5
    # des nuages du Nord : un bruit étiré selon la direction de vue, mélangé au ciel
    coord = nt.nodes.new("ShaderNodeTexCoord")
    mapn = nt.nodes.new("ShaderNodeMapping")
    mapn.inputs["Scale"].default_value = (1.0, 1.0, 3.5)
    nt.links.new(coord.outputs["Generated"], mapn.inputs["Vector"])
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 2.2
    noise.inputs["Detail"].default_value = 8.0
    noise.inputs["Roughness"].default_value = 0.6
    nt.links.new(mapn.outputs["Vector"], noise.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.5
    ramp.color_ramp.elements[1].position = 0.72
    nt.links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(coord.outputs["Generated"], sep.inputs[0])
    horizon = nt.nodes.new("ShaderNodeMapRange")  # pas de nuages sous l'horizon
    horizon.inputs["From Min"].default_value = 0.0
    horizon.inputs["From Max"].default_value = 0.12
    nt.links.new(sep.outputs["Z"], horizon.inputs["Value"])
    amount = nt.nodes.new("ShaderNodeMath")
    amount.operation = "MULTIPLY"
    nt.links.new(ramp.outputs["Color"], amount.inputs[0])
    nt.links.new(horizon.outputs["Result"], amount.inputs[1])
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    nt.links.new(amount.outputs[0], mix.inputs[0])
    nt.links.new(sky.outputs["Color"], mix.inputs[6])
    mix.inputs[7].default_value = (1.6, 1.45, 1.3, 1.0)  # le blanc chaud des nuages
    nt.links.new(mix.outputs[2], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = 0.25
    sun = bpy.data.lights.new("soleil", "SUN")
    sun.energy = 4.5
    sun.angle = math.radians(3.5)
    sun.color = (1.0, 0.76, 0.52)
    so = bpy.data.objects.new("soleil", sun)
    bpy.context.collection.objects.link(so)
    so.rotation_euler = (math.radians(-62 * side), 0, math.radians(-55 * side))


def camera(at, look, lens=32, dof=None, shift_y=0.0):
    cam = bpy.data.cameras.new("cam")
    cam.lens = lens
    cam.shift_y = shift_y  # décentrement : on cadre haut sans faire pencher les verticales
    if dof:
        cam.dof.use_dof = True
        cam.dof.focus_distance = dof[0]
        cam.dof.aperture_fstop = dof[1]
    o = bpy.data.objects.new("cam", cam)
    bpy.context.collection.objects.link(o)
    o.location = at
    d = Vector(look) - Vector(at)
    o.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = o


def render(name):
    os.makedirs(OUT, exist_ok=True)
    bpy.context.scene.render.filepath = os.path.join(OUT, name)
    bpy.ops.render.render(write_still=True)
    print("Maquette :", os.path.join(OUT, name))


def scene_place(style):
    reset()
    M = materials()
    decor(M)
    face = math.pi  # face à la caméra (+y)
    personnage(-0.9, 4.6, face + math.radians(-40), style, M, "maire", pose=1.0)
    personnage(0.2, 4.9, face + math.radians(45), style, M, "secretaire")
    personnage(4.6, 1.5, face + math.radians(-70), style, M, "habitant")
    personnage(-3.4, 3.0, face + math.radians(60), style, M, "habitante")
    personnage(8.7, -4.9, face + math.radians(160), style, M, "habitant")
    personnage(11.2, -6.0, face + math.radians(-20), style, M, "habitante")
    personnage(-7.5, -3.0, face + math.radians(100), style, M, "secretaire")
    lumiere(+1)
    camera((2.0, 15.5, 3.0), (-0.3, -6.0, 3.0), 20, shift_y=0.11)
    render("place_%s.png" % ("elances" if style == "elance" else "grosses_tetes"))


def scene_rapproche(style):
    """Un plan de dialogue : le maire et la secrétaire, l'estaminet et le beffroi derrière."""
    reset()
    M = materials()
    decor(M)
    face = math.pi
    personnage(-0.5, 2.4, face + math.radians(-28), style, M, "maire", pose=1.0)
    personnage(0.5, 2.55, face + math.radians(32), style, M, "secretaire")
    personnage(-3.0, -1.5, face + math.radians(-30), style, M, "habitante")
    lumiere(+1)
    look_z = 1.38 if style == "elance" else 0.85
    camera((0.7, 6.0, look_z + 0.2), (0.0, 2.4, look_z), 34 if style == "elance" else 30, dof=(3.6, 2.8))
    render("rapproche_%s.png" % ("elances" if style == "elance" else "grosses_tetes"))


def scene_personnages():
    reset()
    M = materials()
    box("sol", (14, 16, 0.1), (0, -4, -0.05), M["pave"], 0, 0)
    box("fond", (12, 0.2, 5), (0, 2.0, 2.5), M["brique"], 0, 0)
    roles = ["maire", "secretaire", "habitant", "habitante"]
    for i, r in enumerate(roles):
        personnage(-3.05 + i * 0.8, 0, math.radians(-8 + 6 * i), "elance", M, r, pose=1.0 if r == "maire" else 0.0)
        personnage(0.65 + i * 0.8, 0, math.radians(-8 + 6 * i), "grosse_tete", M, r, pose=1.0 if r == "maire" else 0.0)
    text("CARICATURE ÉLANCÉE", (-1.85, 1.85, 2.2), 0.15, M["cadre"])
    text("GROSSE TÊTE", (1.85, 1.85, 2.2), 0.15, M["cadre"])
    lumiere(-1)
    camera((0.0, -10.5, 1.15), (0.0, 0.0, 0.98), 46, dof=(10.5, 5.6))
    render("personnages.png")


if __name__ == "__main__":
    which = [a for a in sys.argv[1:] if a.startswith("--seul=")]
    only = which[0].split("=", 1)[1] if which else ""
    if only in ("", "elances"):
        scene_place("elance")
    if only in ("", "grosses_tetes"):
        scene_place("grosse_tete")
    if only in ("", "rapproche_elances"):
        scene_rapproche("elance")
    if only in ("", "rapproche_grosses_tetes"):
        scene_rapproche("grosse_tete")
    if only in ("", "personnages"):
        scene_personnages()
