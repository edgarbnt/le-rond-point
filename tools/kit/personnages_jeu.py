"""Les personnages de la fabrique, pour le jeu (ticket #313, docs/systemes/13-nouvelle-image.md et
14-fabrique-des-personnages.md).

Chaque apparence (`data/apparences.json`) est construite par la fabrique validée sur les planches (`tools/da/tete.py` :
une seule surface pour la tête, rien ne flotte), en pose de repos (bras le long du corps, sans objet en main : le jeu
pose les objets dans les mains), puis reçoit un squelette simple et l'exporte en glTF :

    racine (bassin) ─ buste ─ tete
                    │       ├ bras_g ─ avant_bras_g ─ main_g     (g : la gauche du personnage)
                    │       └ bras_d ─ avant_bras_d ─ main_d     (main : sans poids, là où l'on tient un objet)
                    ├ cuisse_g ─ tibia_g
                    └ cuisse_d ─ tibia_d

Les os portent le personnage : le jeu (`PersonModel`) les fait suivre les pivots qu'il anime déjà (marcher, porter,
s'asseoir, gestes). Les poids sont calculés ici : chaque sommet du corps va à l'os dont il est le plus près **en
proportion de l'épaisseur du membre** (un sommet du flanc reste au buste même si le bras est tout près), avec un
fondu aux articulations ; la tête et tout ce qui la coiffe vont à l'os de la tête, d'un bloc.

    tools/godot.sh kit personnages_jeu          # tous → assets/personnages/<id>.glb
    .tools/bpy/bin/python tools/kit/personnages_jeu.py maire gerard
"""
import json
import math
import os
import sys

import bpy
import bmesh  # (après bpy : le module Blender le fournit)
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(ROOT, "tools", "da"))
import maquettes as mq  # noqa: E402
import personnages as P  # noqa: E402
import tete as T  # noqa: E402

OUT = os.path.join(ROOT, "assets", "personnages")
WORN = ("echarpe", "gilet_orange", "badge")  ## les signes portés (les autres sont tenus en main : le jeu les pose)
SHARP = 8.0  ## netteté du partage entre deux os (plus grand : plus raide aux articulations)
## Le plafond de faces de chaque pièce (le visage garde le plus de détail : il se regarde de près). Une pièce sous son
## plafond reste telle quelle : réduire tout dans la même proportion écrasait les yeux à 10 faces (07/12).
PLAFOND = {"tete_peau": 6000, "cheveux": 1600, "echarpe": 1400, "gilet": 1400, "tablier": 1400, "sourcil": 300,
           "moustache": 400, "barbe": 600}
PLAFOND_AUTRE = 900


def alleger(objs):
    """Réduit (fusion d'arêtes) chaque pièce au-dessus de son plafond."""
    for o in objs:
        cap = PLAFOND.get(o.name.split(".")[0].split("__")[0], PLAFOND_AUTRE)
        n = sum(len(p.vertices) - 2 for p in o.data.polygons)  # (en triangles, comme dans le jeu)
        if n <= cap:
            continue
        bpy.context.view_layer.objects.active = o
        m = o.modifiers.new("alleger", "DECIMATE")
        m.ratio = cap / n
        bpy.ops.object.modifier_apply(modifier=m.name)


## Les figurants sans personnalité (décision de l'auteur du 07/12/2026) : tirés au hasard dans un type de la fabrique,
## graine fixe (la même tête d'une partie à l'autre). habitant -> (type, graine)
FIGURANTS = {"conseiller_a": ("promeneur_chien", 3), "conseiller_b": ("retraitee_cabas", 2),
             # les automobilistes qui passent (ticket #369) : au volant des voitures de la cinématique et du carrefour
             "automobiliste_1": ("promeneur_chien", 5), "automobiliste_2": ("retraitee_cabas", 5),
             "automobiliste_3": ("promeneur_chien", 8), "automobiliste_4": ("retraitee_cabas", 7)}


def apparences():
    path = os.path.join(ROOT, "data", "apparences.json")
    data = json.load(open(path, encoding="utf-8"))
    out = {p["id"]: p for p in data["personnages"]}
    for hid, (kind, seed) in FIGURANTS.items():
        a = dict(P.tirage(kind, seed))
        a["id"] = hid
        out[hid] = a
    return out


def articulations(a):
    """Les articulations du corps en pose de repos (les mêmes formules que la fabrique, `personnages.corps`)."""
    b = a.get("ventre", 1.0)
    k_ = a.get("carrure", 1.0)
    fwd = -0.05 * a.get("voute", 0.0)
    sw = 0.17 * k_
    leg, waist, shoulder = 0.40, 0.44, 0.72
    j = {"bassin": Vector((0, 0, leg)), "taille": Vector((0, fwd * 0.5, waist)),
         "cou": Vector((0, fwd, shoulder)), "menton": Vector((0, fwd * 1.6, P.CHIN))}
    for k, s in ((1, "g"), (-1, "d")):
        S = Vector((k * (sw + 0.03), fwd, shoulder - 0.08))
        E, H = P.bras("repos", k, S, sw, fwd, b)
        j["epaule_" + s] = S
        j["coude_" + s] = E
        j["main_" + s] = H
        j["hanche_" + s] = Vector((k * 0.09, 0, leg))
        j["genou_" + s] = Vector((k * 0.1, 0.01, leg * 0.52))
        j["cheville_" + s] = Vector((k * 0.105, 0.0, 0.07))
    # l'épaisseur de chaque membre (pour partager les sommets en proportion)
    torso = max(0.15 * k_, 0.17 * b if b >= 0.95 else 0.15 * k_)
    j["rayons"] = {"racine": 0.17 * k_, "buste": torso, "bras": 0.06, "avant_bras": 0.055, "cuisse": 0.085,
                   "tibia": 0.08}
    return j


def squelette(j, root):
    """L'armature (os orientés du parent vers l'enfant), à la racine du personnage."""
    arm = bpy.data.armatures.new("squelette")
    ob = bpy.data.objects.new("squelette", arm)
    bpy.context.collection.objects.link(ob)
    ob.parent = root
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.edit_bones

    def bone(name, head, tail, parent=None):
        e = eb.new(name)
        e.head = head
        e.tail = tail
        e.roll = 0.0
        if parent:
            e.parent = eb[parent]
        return e

    bone("racine", j["bassin"] - Vector((0, 0, 0.06)), j["taille"])
    bone("buste", j["taille"], j["cou"], "racine")
    bone("tete", j["menton"], j["menton"] + Vector((0, 0, P.H_HEAD)), "buste")
    for s in ("g", "d"):
        bone("bras_" + s, j["epaule_" + s], j["coude_" + s], "buste")
        bone("avant_bras_" + s, j["coude_" + s], j["main_" + s], "bras_" + s)
        # (le creux de la main, sans poids : là où le jeu pose ce qu'on tient)
        bone("main_" + s, j["main_" + s], j["main_" + s] + (j["main_" + s] - j["coude_" + s]).normalized() * 0.05,
             "avant_bras_" + s)
        bone("cuisse_" + s, j["hanche_" + s], j["genou_" + s], "racine")
        bone("tibia_" + s, j["genou_" + s], j["cheville_" + s], "cuisse_" + s)
    bpy.ops.object.mode_set(mode="OBJECT")
    return ob


def _segment_distance(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-9)))
    return (p - (a + ab * t)).length


def poids(mesh_obj, j, rigid=None):
    """Les groupes de sommets : à l'os le plus proche en proportion de l'épaisseur du membre, fondu aux articulations.
    `rigid` : tout le maillage à cet os (la tête et ce qui la coiffe)."""
    bones = {"racine": (j["bassin"] - Vector((0, 0, 0.06)), j["taille"]), "buste": (j["taille"], j["cou"])}
    for s in ("g", "d"):
        bones["bras_" + s] = (j["epaule_" + s], j["coude_" + s])
        bones["avant_bras_" + s] = (j["coude_" + s], j["main_" + s])
        bones["cuisse_" + s] = (j["hanche_" + s], j["genou_" + s])
        bones["tibia_" + s] = (j["genou_" + s], j["cheville_" + s] - Vector((0, 0, 0.08)))

    def radius(n):
        return j["rayons"][n.rsplit("_", 1)[0] if n.endswith(("_g", "_d")) else n]

    groups = {n: mesh_obj.vertex_groups.new(name=n) for n in list(bones) + ["tete"]}
    mw = mesh_obj.matrix_world
    if rigid is None and not mesh_obj.name.split(".")[0].split("__")[0].endswith("_m"):
        # une petite pièce à part (chaussure, bouton, badge) : d'un bloc, à l'os le plus proche de son centre (partagée,
        # la chaussure se déchirait en pointes quand le genou pliait)
        c = sum((mw @ v.co for v in mesh_obj.data.vertices), Vector()) / max(len(mesh_obj.data.vertices), 1)
        rigid = min(bones, key=lambda n: _segment_distance(c, *bones[n]) / radius(n))
        if c.z > j["cou"].z + 0.06:
            rigid = "tete"
    for v in mesh_obj.data.vertices:
        if rigid:
            groups[rigid].add([v.index], 1.0, "REPLACE")
            continue
        p = mw @ v.co
        if p.z > j["cou"].z + 0.06:  # (le haut du cou, sous la tête) : à la tête
            groups["tete"].add([v.index], 1.0, "REPLACE")
            continue
        scores = sorted((_segment_distance(p, a, b) / radius(n), n) for n, (a, b) in bones.items())
        best = scores[:3]
        ws = [(1.0 / max(d, 1e-3)) ** SHARP for d, _ in best]
        total = sum(ws)
        for w, (_, n) in zip(ws, best):
            if w / total > 0.02:
                groups[n].add([v.index], w / total, "REPLACE")


def _couleur(sock):
    """La couleur constante qui arrive sur une prise (un nœud RGB, le mélange au bruit, ou sa valeur)."""
    if not sock.links:
        return tuple(sock.default_value)
    n = sock.links[0].from_node
    if n.type == "RGB":
        return tuple(n.outputs[0].default_value)
    if n.type == "MIX":
        return _couleur(n.inputs[6])
    return (0.8, 0.8, 0.8, 1.0)


def _plain(base, name, color):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bb = next(n for n in base.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = color
    b.inputs["Roughness"].default_value = bb.inputs["Roughness"].default_value
    b.inputs["Metallic"].default_value = bb.inputs["Metallic"].default_value
    return m


def _decouper(me, name, seuils):
    """Découpe le maillage le long des lignes où l'attribut `name` vaut chaque seuil (un sommet ajouté au point exact,
    sur chaque arête qui traverse), pour que chaque face soit d'un seul côté : le bord d'une couleur suit alors la
    vraie courbe, pas l'escalier des faces (l'écharpe et la bouche « en petits carrés », retour de l'auteur, 07/12)."""
    bm = bmesh.new()
    bm.from_mesh(me)
    layer = bm.verts.layers.float_color.get(name)
    if layer is None:
        bm.free()
        return
    for t in seuils:
        cut = []
        for e in list(bm.edges):
            v0, v1 = e.verts
            a, b = v0[layer][0], v1[layer][0]
            if (a - t) * (b - t) < 0 and abs(b - a) > 1e-6:
                f = (t - a) / (b - a)
                _, nv = bmesh.utils.edge_split(e, v0, f)
                nv[layer] = (t, t, t, 1.0)
                cut.append(nv)
        if cut:
            bmesh.ops.connect_verts(bm, verts=cut, check_degenerate=True)
    bm.to_mesh(me)
    bm.free()


def cuire_attributs(objs):
    """Les matières qui lisent un attribut (la bouche creusée dans la peau, les bandes de l'écharpe tricolore et du
    gilet) deviennent une matière par couleur, posée face par face, après une découpe exacte le long des limites : le
    jeu n'a pas à lire les couleurs par sommet, et les bords restent nets et courbes."""
    for o in objs:
        me = o.data
        for slot, m in enumerate(list(me.materials)):
            if m is None or not m.use_nodes:
                continue
            att = next((n for n in m.node_tree.nodes if n.type == "ATTRIBUTE"), None)
            if att is None or att.attribute_name not in me.color_attributes:
                continue
            if me.color_attributes[att.attribute_name].domain != "POINT":
                continue
            b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
            if m.name == "tricolore":
                bands = [(t, tuple(mq.hexrgb(h))) for t, h in ((1 / 3, "c0392b"), (2 / 3, "f2f0ea"), (9, "2a4b8d"))]
            else:
                mix = b.inputs["Base Color"].links[0].from_node
                bands = [(0.5, _couleur(mix.inputs[6])), (9, tuple(mix.inputs[7].default_value))]
            _decouper(me, att.attribute_name, [t for t, _ in bands[:-1]])
            data = me.color_attributes[att.attribute_name].data
            mats = []
            for k, (_, col) in enumerate(bands):
                nm = _plain(m, "%s_%d" % (m.name, k), col)
                if nm.name not in me.materials:
                    me.materials.append(nm)
                mats.append(list(me.materials).index(nm))
            for poly in me.polygons:
                if poly.material_index != slot:
                    continue
                v = sum(data[i].color[0] for i in poly.vertices) / len(poly.vertices)
                poly.material_index = mats[next(k for k, (t, _) in enumerate(bands) if v < t)]
        while len(me.color_attributes):
            me.color_attributes.remove(me.color_attributes[0])


def appliquer(objs):
    """Les modificateurs de la fabrique (le lissage par subdivision, au niveau du rendu des planches) font partie de
    la forme : appliqués avant l'export (sans eux, la tête partait grossière, à facettes)."""
    for o in objs:
        for md in list(o.modifiers):
            if md.type == "SUBSURF":
                md.levels = md.render_levels
            bpy.context.view_layer.objects.active = o
            bpy.ops.object.modifier_apply(modifier=md.name)


def aplatir():
    """Chaque matière à sa couleur franche (la fabrique la mêle à un bruit, que le glTF ne transporte pas ; le grain
    viendra des matières du jeu, #316). Une couleur par sommet (la bouche, l'écharpe tricolore) reste branchée."""
    for m in bpy.data.materials:
        if not m.use_nodes:
            continue
        nt = m.node_tree
        b = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if b is None or not b.inputs["Base Color"].links:
            continue
        mix = b.inputs["Base Color"].links[0].from_node
        if mix.type != "MIX":
            continue
        src = mix.inputs[6]
        nt.links.remove(b.inputs["Base Color"].links[0])
        if src.links:
            nt.links.new(src.links[0].from_socket, b.inputs["Base Color"])
        else:
            b.inputs["Base Color"].default_value = src.default_value
        if b.inputs["Normal"].links:  # (le relief du bruit : pas exporté non plus)
            nt.links.remove(b.inputs["Normal"].links[0])


## Les visages (ticket #315) : nom dans le jeu -> humeur de la fabrique. Chaque personnage porte toutes ses
## variantes de visage ; le jeu montre celle de l'expression (et change pendant un clignement).
VISAGES = {"neutre": "neutre", "content": "content", "fache": "fache", "etonne": "surpris", "endormi": "endormi",
           "gene": "hesitant", "mefiant": "mefiant", "ennuye": "ennuye", "ebloui": "ebloui"}
VARIE = ("tete_peau", "sourcil", "moustache", "barbe", "paupiere", "pupille")  ## ce qui change d'un visage à l'autre
CACHE = {"endormi": ("pupille",)}  ## (les yeux fermés : la pupille dépassait de la paupière)
_compte = [0]


def _nommer(o, jeu):
    """`<pièce>__<visage>__<n>` : le jeu y lit le visage (Godot retire « @ » et « . » des noms)."""
    _compte[0] += 1
    o.name = "%s__%s__%d" % (o.name.split(".")[0].split("__")[0], jeu, _compte[0])


def visages(a, root, head):
    """Les variantes du visage, posées exactement sur la tête (même repère) ; seules les pièces qui changent restent."""
    for o in [o for o in P.descendants(head) if o.type == "MESH" and o.name.split(".")[0] in VARIE]:
        _nommer(o, "neutre")
    for jeu, fab in VISAGES.items():
        if jeu == "neutre":
            continue
        var = P.vide("visage_" + jeu, root)
        var.matrix_world = head.matrix_world.copy()
        bpy.context.view_layer.update()
        T.tete(a, var, fab)
        bpy.context.view_layer.update()
        P.realiser([o for o in P.descendants(var) if o.type in ("META", "CURVE")])
        for o in list(P.descendants(var)):
            if o.type != "MESH":
                continue
            if o.name.split(".")[0] in CACHE.get(jeu, ()):
                bpy.data.objects.remove(o)
            elif o.name.split(".")[0] in VARIE:
                mw = o.matrix_world.copy()
                o.parent = head
                o.matrix_world = mw
                _nommer(o, jeu)
            else:
                bpy.data.objects.remove(o)
        for o in list(P.descendants(var)):
            bpy.data.objects.remove(o)
        bpy.data.objects.remove(var)
    bpy.context.view_layer.update()


def construire(pid, a):
    a = dict(a)
    a["bras"] = ["repos", "repos"]
    a["expression"] = "neutre"  # (les autres visages s'ajoutent ensuite : visages())
    if a.get("signe") not in WORN:
        a["signe"] = None
    root = T.construire(a)
    bpy.context.view_layer.update()
    return root


def exporter(pid, a):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mq.reset() if hasattr(mq, "reset") else None
    root = construire(pid, a)
    j = articulations(a)
    meshes = [o for o in P.descendants(root) if o.type == "MESH" and not o.get("objet", False)]
    for o in [o for o in P.descendants(root) if o.type == "MESH" and o.get("objet", False)]:
        bpy.data.objects.remove(o)
    head = next(o for o in P.descendants(root) if o.type == "EMPTY" and o.name.startswith("tete_"))
    visages(a, root, head)
    meshes = [o for o in P.descendants(root) if o.type == "MESH" and not o.get("objet", False)]
    head_parts = set(P.descendants(head))
    appliquer(meshes)
    alleger(meshes)
    cuire_attributs(meshes)  # (avant les poids : la découpe ajoute des sommets)
    rig = squelette(j, root)
    for o in meshes:
        poids(o, j, "tete" if o in head_parts else None)
        mw = o.matrix_world.copy()
        o.parent = rig
        o.matrix_world = mw
        mod = o.modifiers.new("squelette", "ARMATURE")
        mod.object = rig
    aplatir()
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    for o in meshes:
        o.select_set(True)
    path = os.path.join(OUT, pid + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True,
                              export_skins=True, export_animations=False, export_apply=False)
    faces = sum(len(p.vertices) - 2 for o in meshes for p in o.data.polygons)  # (triangles)
    print("  %-14s %6d triangles  %d pièces" % (pid, faces, len(meshes)))
    return path


if __name__ == "__main__":
    want = [x for x in sys.argv[1:] if not x.startswith("-")]
    looks = apparences()
    for pid in (want or list(looks)):
        if pid.startswith("_"):
            continue
        exporter(pid, looks[pid])
