"""Les objets des occupations (ticket #298, docs/systemes/12-personnages-vivants.md) : ce que les habitants tiennent en
main quand ils s'occupent (balai, arrosoir, mètre…). Chaque objet est tenu par son origine (le creux de la main) ;
repère du jeu à la main tendue au repos : +x à droite, +z vers le haut (Blender), -y devant soi. L'orientation dans la
main se règle dans data/occupations.json (« en_main »)."""
import math, os, sys
sys.path.insert(0, os.path.dirname(__file__))
from kit import *
import bpy
from kit import _finish

PAILLE = "c9a85c"; PAILLE_D = "a88a44"; ZINC = "9aa3a8"; ZINC_D = "7d868c"; VERT = "4f8a5f"; JUTE = "c8a874"
JUTE_D = "a98d5e"; CUIVRE = "c8743a"; TERRE = "c0674a"; TERRE_D = "a5553c"; GRIS = "8d8a86"


def torus(major, minor, loc, color, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=20, minor_segments=8,
                                     location=loc, rotation=rot)
    return _finish(bpy.context.object, color, 0)


def balai():
    """Le balai de Gérard (à l'échelle des grosses têtes : la main à 0,45 m du sol) : manche de bois tenu au tiers
    haut, brosse de paille liée au fil rouge."""
    cyl(0.013, 0.82, (0, 0, -0.2), WOOD, 10, bevel=0.003)
    blob(0.018, (0, 0, 0.21), WOOD_D, sub=1)
    cyl(0.018, 0.04, (0, 0, -0.6), METAL, 10, bevel=0.003)
    box((0.24, 0.055, 0.045), (0, 0, -0.63), WOOD_D, 0.012)
    box((0.23, 0.05, 0.07), (0, 0, -0.69), PAILLE, 0.015)
    for k in range(6):  # les touffes, un peu en désordre
        x = -0.1 + k * 0.04
        box((0.03, 0.04, 0.04), (x, (k % 2 - 0.5) * 0.01, -0.73 - (k % 3) * 0.005), PAILLE_D, 0.008)
    box((0.235, 0.058, 0.01), (0, 0, -0.66), RED, 0.003)  # le fil qui lie la paille


def arrosoir():
    """L'arrosoir en zinc de Monique : tenu par l'anse du dessus, le bec devant soi, la pomme au bout."""
    cyl(0.07, 0.15, (0, 0.015, -0.14), ZINC, 18, bevel=0.008)
    cyl(0.074, 0.016, (0, 0.015, -0.215), ZINC_D, 18, bevel=0.005)
    cyl(0.05, 0.01, (0, 0.015, -0.062), ZINC_D, 16, bevel=0.003)
    for s in (-1, 1):  # l'anse du dessus, en arceau
        box((0.013, 0.013, 0.06), (0, 0.015 + s * 0.045, -0.035), ZINC_D, 0.005, rot=(s * 0.5, 0, 0))
    box((0.013, 0.07, 0.013), (0, 0.015, 0.0), ZINC_D, 0.005)
    cyl(0.011, 0.22, (0, -0.14, -0.105), ZINC, 10, rot=(1.0, 0, 0), bevel=0.002, r2=0.009)  # le bec, vers l'avant et le haut
    cyl(0.024, 0.02, (0, -0.235, -0.043), ZINC_D, 14, rot=(1.0, 0, 0), bevel=0.003)  # la pomme
    blob(0.009, (0, -0.247, -0.035), "6a8fb0", sub=1)  # une goutte qui perle


def metre():
    """Le mètre ruban de M. Calculo : le boîtier jaune dans la main droite, le ruban tiré vers la gauche."""
    box((0.06, 0.03, 0.06), (0, 0, 0), YELLOW, 0.012)
    cyl(0.018, 0.032, (0, 0, 0), METAL, 12, rot=(math.pi / 2, 0, 0), bevel=0.003)
    box((0.42, 0.004, 0.018), (-0.24, 0, -0.018), YELLOW, 0.001)
    for k in range(9):  # les graduations
        box((0.003, 0.0045, 0.01 if k % 2 else 0.015), (-0.05 - k * 0.045, 0, -0.013), INK, 0)
    box((0.005, 0.01, 0.025), (-0.452, 0, -0.018), METAL, 0.002)  # le crochet du bout


def sac():
    """Le sac de grain de Sylvie : toile de jute, ventru, noué en haut (on le tient à bras le corps)."""
    blob(0.13, (0, 0, -0.16), JUTE, scale=(1.05, 0.75, 1.25), sub=3)
    cyl(0.035, 0.045, (0, 0, -0.005), JUTE_D, 10, bevel=0.008, r2=0.025)
    blob(0.025, (0, 0, 0.03), JUTE_D, scale=(1.3, 1, 0.8), sub=1)
    box((0.2, 0.015, 0.045), (0, -0.09, -0.16), "b8452f", 0.008, rot=(-0.12, 0, 0))  # la bande imprimée


def cable():
    """Le câble que répare Nadia : une boucle de fil noir, les deux bouts dénudés (cuivre), une pince rouge."""
    torus(0.075, 0.012, (0, 0, 0), INK, rot=(math.pi / 2, 0, 0))
    for s in (-1, 1):
        cyl(0.01, 0.1, (s * 0.1, -0.02, 0.06), INK, 8, rot=(0, s * 0.7, 0), bevel=0)
        cyl(0.006, 0.03, (s * 0.135, -0.02, 0.1), CUIVRE, 6, rot=(0, s * 0.7, 0), bevel=0)
    box((0.016, 0.012, 0.09), (0.03, -0.03, -0.09), RED, 0.005, rot=(0, 0.2, 0))  # la pince
    box((0.016, 0.012, 0.09), (-0.01, -0.03, -0.09), RED, 0.005, rot=(0, -0.2, 0))
    box((0.03, 0.014, 0.05), (0.01, -0.03, -0.02), METAL, 0.005)


def journal():
    """Le journal ouvert (« L'Écho des Dossiers ») : deux pages en V, tenu par le bas, les colonnes vers le lecteur."""
    for s in (-1, 1):
        box((0.19, 0.004, 0.26), (s * 0.092, 0.008, 0.12), PAPER, 0.001, rot=(0, 0, s * 0.18))
        for k in range(8):  # les colonnes, du côté qu'on voit de face
            box((0.14 if k % 3 else 0.08, 0.002, 0.009), (s * 0.092, -0.003, 0.21 - k * 0.025), GRIS, 0,
                rot=(0, 0, s * 0.18))
    box((0.17, 0.002, 0.025), (-0.092, -0.005, 0.235), RED, 0, rot=(0, 0, -0.18))  # le gros titre


def carnet():
    """Le carnet à spirale (on y note tout), tenu dans la main gauche, ouvert vers soi."""
    box((0.08, 0.01, 0.11), (0, 0, 0.05), BLUE, 0.004)
    box((0.074, 0.005, 0.104), (0, 0.008, 0.05), PAPER, 0.002)
    box((0.07, 0.012, 0.008), (0, 0.004, 0.105), METAL, 0.003)  # la spirale


def telephone():
    """Le téléphone portable : coque sombre, écran bleuté vers soi."""
    box((0.05, 0.01, 0.1), (0, 0, 0.03), "1d2129", 0.006)
    box((0.042, 0.004, 0.085), (0, 0.006, 0.03), "7fb6e0", 0.002)


def marteau():
    """Le marteau de Bernard : manche de bois, tête d'acier qui frappe devant soi."""
    cyl(0.012, 0.24, (0, 0, 0.05), WOOD, 10, bevel=0.003)
    box((0.032, 0.11, 0.032), (0, -0.015, 0.17), METAL, 0.006)
    cyl(0.019, 0.016, (0, -0.077, 0.17), "5b616b", 10, rot=(math.pi / 2, 0, 0), bevel=0.003)  # la panne qui frappe


def tasse():
    """La tasse du café : porcelaine blanche, café noir, l'anse dans la main."""
    cyl(0.03, 0.06, (0.045, 0, 0.0), WHITE, 16, bevel=0.005, r2=0.026)
    cyl(0.026, 0.004, (0.045, 0, 0.028), "4a2f1f", 16, bevel=0)
    torus(0.014, 0.005, (0.01, 0, 0.0), WHITE, rot=(math.pi / 2, 0, 0))
    cyl(0.048, 0.007, (0.045, 0, -0.032), WHITE, 18, bevel=0.003)  # la soucoupe


def tracts():
    """La liasse de tracts de M. Jean-Pierre (« Votez pour le bon sens ! ») : tenue par le bas, imprimés en bleu."""
    for k in range(4):
        box((0.11, 0.003, 0.15), (k * 0.003, -k * 0.003, 0.07 + k * 0.002), PAPER, 0.001, rot=(0, 0, k * 0.05))
    box((0.09, 0.002, 0.035), (0.009, -0.014, 0.12), BLUE, 0)
    box((0.075, 0.002, 0.009), (0.009, -0.014, 0.08), RED, 0)


def pot_fleurs():
    """Le pot de géraniums que Monique arrose (sur la table du conseil) : terre cuite, feuilles, fleurs rouges."""
    cyl(0.085, 0.14, (0, 0, 0.07), TERRE, 16, bevel=0.01, r2=0.11)
    cyl(0.118, 0.03, (0, 0, 0.14), TERRE_D, 16, bevel=0.008)
    cyl(0.1, 0.01, (0, 0, 0.15), "5a3f2c", 16, bevel=0)
    for k in range(7):
        a = k * math.tau / 7
        blob(0.05, (math.cos(a) * 0.06, math.sin(a) * 0.06, 0.19 + (k % 2) * 0.02), LEAVES[k % 3], scale=(1, 1, 0.7))
    for k in range(5):
        a = k * math.tau / 5 + 0.3
        blob(0.03, (math.cos(a) * 0.05, math.sin(a) * 0.05, 0.25 + (k % 2) * 0.03), RED, sub=1)


def billot():
    """Le billot de Bernard : une souche courte où il plante ses clous (le dessus à 0,28 m), un clou à moitié rentré."""
    cyl(0.17, 0.26, (0, 0, 0.13), TRUNK, 14, bevel=0.02)
    cyl(0.15, 0.02, (0, 0, 0.265), "c9a27a", 14, bevel=0.005)
    for k in range(3):  # les cernes
        torus(0.04 + k * 0.035, 0.004, (0, 0, 0.276), "a9825d")
    cyl(0.005, 0.05, (0.03, -0.02, 0.3), METAL, 6, bevel=0)
    cyl(0.012, 0.004, (0.03, -0.02, 0.326), METAL, 8, bevel=0)


run({"outil_balai": balai, "outil_arrosoir": arrosoir, "outil_metre": metre, "outil_sac": sac,
     "outil_cable": cable, "outil_journal": journal, "outil_carnet": carnet, "outil_telephone": telephone,
     "outil_marteau": marteau, "outil_tasse": tasse, "outil_tracts": tracts, "pot_fleurs": pot_fleurs, "billot": billot})
