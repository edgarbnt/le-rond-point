"""Le mobilier du village (ticket #214, lot 3). Aux dimensions d'avant (scripts/world/village.gd) : les textes posés
par le jeu (STOP, AFFICHAGE MUNICIPAL, le panneau du projet) restent devant les faces avant (+z dans le jeu, -y ici).
La lanterne des lampadaires garde sa couleur (ffe6a3) : elle s'allume la nuit."""
import math, os, sys
sys.path.insert(0, os.path.dirname(__file__))
from kit import *

FONTE = "33373f"  # la fonte (bancs, lampadaires)
LANTERN = "ffe6a3"
POSTE = "f2c230"


def bench():
    """Le banc de la place : pieds en fonte moulurés, assise et dossier en lattes ; 1,1 m, assise à COTES["SEAT"]."""
    f = (COTES["SEAT"] - 0.025) / 0.36  # les pieds, à la hauteur de l'assise
    d = COTES["SEAT"] - 0.385  # le dossier et les accoudoirs suivent l'assise
    for x in (-0.46, 0.46):
        box((0.06, 0.34, 0.05), (x, 0, 0.32 * f), FONTE, 0.015)  # la traverse sous l'assise
        for s in (-1, 1):
            box((0.05, 0.05, 0.4 * f), (x, s * 0.1, 0.18 * f), FONTE, 0.015, rot=(s * 0.35, 0, 0))
        box((0.05, 0.05, 0.42), (x, 0.19, 0.55 + d), FONTE, 0.015, rot=(0.22, 0, 0))  # le montant du dossier
        cyl(0.035, 0.3, (x, -0.02, 0.58 + d), FONTE, 10, rot=(math.pi / 2, 0, 0))  # l'accoudoir
        cyl(0.045, 0.05, (x, -0.17, 0.58 + d), FONTE, 10, rot=(math.pi / 2, 0, 0))
    for k in range(3):
        box((1.12, 0.09, 0.05), (0, 0.1 - k * 0.1, COTES["SEAT"] - 0.025), WOOD, 0.015)
    for k in range(3):
        box((1.12, 0.035, 0.08), (0, 0.2 + k * 0.03, 0.5 + d + k * 0.11), WOOD, 0.012, rot=(0.22, 0, 0))


def lamp():
    """Le lampadaire de style : socle mouluré, fût cannelé et ses bagues, lanterne à quatre vitres, chapeau, fleuron.
    Lanterne à 2,4 m (Village.LAMP_H)."""
    H = 2.4
    cyl(0.15, 0.12, (0, 0, 0.06), FONTE, 12, bevel=0.02)
    cyl(0.12, 0.25, (0, 0, 0.24), FONTE, 12, r2=0.07, bevel=0.01)
    cyl(0.055, H - 0.3, (0, 0, 0.35 + (H - 0.3) / 2), FONTE, 12, r2=0.04)
    for z in (0.6, 1.3, 2.0):
        cyl(0.07, 0.05, (0, 0, z), "4a4f58", 12, bevel=0.01)
    cyl(0.1, 0.08, (0, 0, H + 0.02), FONTE, 8, bevel=0.01)
    cyl(0.12, 0.26, (0, 0, H + 0.19), LANTERN, 6, r2=0.16, bevel=0.0)  # la lanterne (s'allume la nuit)
    for k in range(6):  # les montants de la lanterne
        a = k * math.pi / 3
        cyl(0.012, 0.28, (math.cos(a) * 0.14, math.sin(a) * 0.14, H + 0.19), FONTE, 4, bevel=0.0)
    cyl(0.22, 0.16, (0, 0, H + 0.4), FONTE, 6, r2=0.02, bevel=0.0)  # le chapeau
    blob(0.05, (0, 0, H + 0.52), FONTE, sub=1)


def mailbox_place():
    """La boîte aux lettres de la place (jaune, sur pied) : 0,4 × 0,32 m, dessus plat à COTES["CABINET_TOP"] (on y pose
    les chemises)."""
    f = COTES["CABINET_TOP"] / 0.7
    box((0.3, 0.24, 0.12 * f), (0, 0, 0.06 * f), "4a4f58", 0.02)  # le pied
    box((0.4, 0.32, 0.56 * f), (0, 0, 0.4 * f), POSTE, 0.06, segments=3)
    box((0.42, 0.34, 0.03), (0, 0, COTES["CABINET_TOP"] - 0.015), "d9a72a", 0.01)  # le dessus plat
    box((0.22, 0.02, 0.03), (0, -0.17, 0.53 * f), INK, 0.005)  # la fente
    box((0.26, 0.015, 0.12), (0, -0.165, 0.32 * f), BLUE, 0.005)  # la plaque des levées
    for k in range(3):
        box((0.2, 0.01, 0.015), (0, -0.172, 0.32 * f - 0.03 + k * 0.03), WHITE, 0.002)


def mailbox_house():
    """La boîte aux lettres d'une maison : sur un poteau de bois ; boîte jaune (dessus à COTES["CABINET_TOP"])."""
    d = COTES["CABINET_TOP"] - 0.825  # la boîte descend avec le dessus ; le poteau raccourcit d'autant
    box((0.06, 0.06, 0.62 + d), (0, 0, (0.62 + d) / 2.0), WOOD_D, 0.01)
    box((0.34, 0.26, 0.2), (0, 0, 0.71 + d), POSTE, 0.05, segments=3)
    cyl(0.13, 0.32, (0, 0, 0.79 + d), POSTE, 12, rot=(0, math.pi / 2, 0), bevel=0.01)  # le dessus arrondi
    box((0.32, 0.24, 0.02), (0, 0, 0.815 + d), "d9a72a", 0.005)
    box((0.16, 0.015, 0.025), (0, -0.135, 0.74 + d), INK, 0.004)
    box((0.04, 0.03, 0.1), (0.18, 0, 0.77 + d), RED, 0.005)  # le petit drapeau


def notice_board():
    """Le panneau d'affichage municipal : deux poteaux, un cadre, un fond liège, un petit toit ; face à +z dans le
    jeu (le titre est posé par le jeu au-dessus, à 1,82 m)."""
    for x in (-0.52, 0.52):
        box((0.07, 0.07, 1.9), (x, 0, 0.95), FONTE, 0.015)
    box((1.18, 0.05, 0.94), (0, 0, 1.3), WOOD_D, 0.02)  # le cadre
    box((1.06, 0.02, 0.82), (0, -0.03, 1.3), "c9a57a", 0.005)  # le liège
    box((1.34, 0.3, 0.06), (0, 0.02, 1.95), ROOF, 0.02, rot=(0.2, 0, 0))  # le petit toit
    for k, (x, z, c) in enumerate([(-0.3, 1.45, WHITE), (0.15, 1.38, "f0d36a"), (0.32, 1.12, WHITE), (-0.2, 1.1, "e9a0a9")]):
        d = k * 0.004  # (chaque feuille 4 mm devant la précédente : deux feuilles qui se chevauchent scintillaient, #387)
        box((0.26, 0.01, 0.32), (x, -0.045 - d, z), c, 0.002)  # des feuilles punaisées
        box((0.03, 0.012, 0.03), (x, -0.052 - d, z + 0.13), RED, 0.003)


def stop_sign():
    """Le panneau STOP : poteau galvanisé, plaque octogonale rouge à liseré blanc (le texte : posé par le jeu)."""
    cyl(0.035, 1.75, (0, 0, 0.875), "c9c2b8", 10)
    bpy.ops.mesh.primitive_cylinder_add(radius=0.27, depth=0.03, vertices=8, location=(0, -0.04, 1.8), rotation=(math.pi / 2, 0, math.pi / 8))
    o = bpy.context.object
    o.rotation_euler = (math.pi / 2, math.pi / 8, 0)
    from kit import _finish
    _finish(o, WHITE, 0.005)
    # (sa face avant 4 mm devant la blanche ; son dos DANS la plaque blanche : les deux dos étaient dans le même plan et
    # scintillaient vus de derrière, ticket #399)
    bpy.ops.mesh.primitive_cylinder_add(radius=0.245, depth=0.026, vertices=8, location=(0, -0.046, 1.8))
    o = bpy.context.object
    o.rotation_euler = (math.pi / 2, math.pi / 8, 0)
    _finish(o, "c8372d", 0.004)
    box((0.08, 0.06, 0.05), (0, 0.0, 1.8), "c9c2b8", 0.01)  # le collier


def project_sign():
    """Le panneau du projet, au carrefour : deux poteaux de bois, le panneau blanc, son bandeau bleu (textes : jeu)."""
    for x in (-0.5, 0.5):
        box((0.07, 0.07, 2.15), (x, 0.02, 1.07), "a07e58", 0.015)
    box((1.26, 0.04, 0.76), (0, 0.02, 1.75), WOOD, 0.015)  # le cadre (sa face avant à z = 0 : les textes devant)
    box((1.18, 0.012, 0.66), (0, -0.006, 1.73), PAPER, 0.003)
    box((1.18, 0.013, 0.12), (0, -0.011, 2.04), BLUE, 0.003)  # (5 mm devant le panneau blanc : #387)


def monument():
    """Le monument aux morts : emmarchement, socle et sa plaque, obélisque, une couronne au pied."""
    box((1.2, 1.2, 0.14), (0, 0, 0.07), "cfc6b6", 0.03)
    box((1.0, 1.0, 0.14), (0, 0, 0.21), "d6cebd", 0.03)
    box((0.7, 0.7, 0.55), (0, 0, 0.555), "d9d1c2", 0.03)
    box((0.78, 0.78, 0.08), (0, 0, 0.87), "cfc6b6", 0.02)
    box((0.4, 0.02, 0.26), (0, -0.36, 0.56), "b8ad98", 0.005)  # la plaque
    for k in range(4):
        box((0.3, 0.01, 0.015), (0, -0.372, 0.48 + k * 0.05), "8c8274", 0.002)
    bpy.ops.mesh.primitive_cone_add(radius1=0.24, radius2=0.12, depth=2.0, vertices=4, location=(0, 0, 1.91), rotation=(0, 0, math.pi / 4))
    from kit import _finish
    _finish(bpy.context.object, "e3dccf", 0.01)
    bpy.ops.mesh.primitive_cone_add(radius1=0.12, radius2=0.0, depth=0.2, vertices=4, location=(0, 0, 3.01), rotation=(0, 0, math.pi / 4))
    _finish(bpy.context.object, "e3dccf", 0.005)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.17, minor_radius=0.05, location=(0, -0.5, 0.32), rotation=(math.radians(75), 0, 0),
                                     major_segments=16, minor_segments=6)
    _finish(bpy.context.object, "4f8a5f", 0.0)
    for k in range(5):
        a = k * math.tau / 5
        blob(0.035, (math.cos(a) * 0.17, -0.5 - 0.02, 0.32 + math.sin(a) * 0.17), RED, sub=1)


def cafe_table():
    """La table de bistrot : pied en fonte, plateau rond à COTES["TABLE_TOP"]."""
    T = COTES["TABLE_TOP"]
    cyl(0.2, 0.04, (0, 0, 0.02), FONTE, 12, bevel=0.01)
    cyl(0.035, T - 0.08, (0, 0, (T - 0.08) / 2.0 + 0.02), FONTE, 10)
    cyl(0.38, 0.04, (0, 0, T - 0.02), WHITE, 20, bevel=0.012)
    cyl(0.39, 0.02, (0, 0, T - 0.045), "d9d1c2", 20, bevel=0.004)


def cafe_chair():
    """La chaise de bistrot bleue : quatre pieds, assise à COTES["SEAT"], dossier arrondi (encombrement : 0,36 m)."""
    S = COTES["SEAT"]
    d = S - 0.44  # le dossier suit l'assise
    for x in (-0.14, 0.14):
        for y in (-0.14, 0.14):
            cyl(0.018, S - 0.04, (x, y, (S - 0.04) / 2.0), FONTE, 6)
    box((0.36, 0.36, 0.04), (0, 0, S - 0.02), BLUE, 0.015)
    for x in (-0.15, 0.15):
        cyl(0.018, 0.36, (x, 0.16, 0.6 + d), FONTE, 6)
    box((0.34, 0.04, 0.16), (0, 0.17, 0.72 + d), BLUE, 0.015)


def chevalet():
    """Le chevalet de l'estaminet (ticket #317) : une ardoise dans un cadre de bois, en A, face à +z dans le jeu ; le
    menu est posé par le jeu, devant l'ardoise (penchée de 0,2 rad vers l'arrière, centre à 0,55 m)."""
    for s in (-1, 1):  # les deux panneaux en A : devant l'ardoise, derrière une planche
        t = -s * 0.2  # (le haut de chaque panneau penche vers l'autre)
        box((0.62, 0.04, 0.95), (0, -s * 0.1, 0.48), WOOD, 0.015, rot=(t, 0, 0))
    box((0.52, 0.02, 0.8), (0, -0.124, 0.5), "2f3437", 0.004, rot=(-0.2, 0, 0))  # l'ardoise
    box((0.5, 0.012, 0.012), (0, 0, 0.3), WOOD_D, 0.003)  # la chaînette entre les deux pieds


run({"banc": bench, "lampadaire": lamp, "boite_poste": mailbox_place, "boite_maison": mailbox_house,
     "panneau_affichage": notice_board, "panneau_stop": stop_sign, "panneau_projet": project_sign, "monument": monument,
     "table_cafe": cafe_table, "chaise_cafe": cafe_chair,
     "chevalet": chevalet})
