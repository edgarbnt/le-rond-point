"""Les objets qu'on porte (ticket #214, lot 5) : aux tailles de scripts/objects/prop_models.gd (SIZES), posés sur
z = 0 (le jeu les recentre sur leur boîte de collision). La chemise reste dans le code (couleur de famille, pictogramme) ;
le cône, la bordure et la jardinière sont ceux du chantier (chantier.py)."""
import math, os, sys
sys.path.insert(0, os.path.dirname(__file__))
from kit import *

ENCRE = "6b2fa0"; STYLO = "2448a8"; CHAT = "f59a4a"; CHAT_D = "dc8640"


def tampon():
    """Le tampon encreur (0,12 × 0,16 × 0,08) : semelle encrée, socle, col tourné, pommeau rond."""
    box((0.11, 0.07, 0.014), (0, 0, 0.007), ENCRE, 0.003)
    box((0.12, 0.08, 0.045), (0, 0, 0.036), WOOD_D, 0.008)
    cyl(0.018, 0.05, (0, 0, 0.083), WOOD, 10, r2=0.014)
    blob(0.038, (0, 0, 0.128), WOOD, scale=(1, 0.9, 0.8))


def stylo():
    """Le stylo à bille (0,24 m selon x) : corps hexagonal, capuchon et agrafe, pointe."""
    cyl(0.014, 0.17, (-0.015, 0, 0.015), STYLO, 6, rot=(0, math.pi / 2, 0), bevel=0.002)
    cyl(0.016, 0.055, (0.093, 0, 0.015), "1a2f70", 10, rot=(0, math.pi / 2, 0), bevel=0.003)
    box((0.04, 0.006, 0.004), (0.09, 0, 0.032), METAL, 0.001)
    cyl(0.012, 0.03, (-0.113, 0, 0.015), "c9ccd2", 8, rot=(0, math.pi / 2, 0), r2=0.002, bevel=0)


def chaise():
    """La chaise de bureau à roulettes : étoile à cinq branches, vérin, assise et dossier rembourrés (dessus de
    l'assise à COTES["SEAT"])."""
    TISSU = "234083"
    f = (COTES["SEAT"] - 0.09) / 0.39  # le pied, sous l'assise
    d = COTES["SEAT"] - 0.48  # le dossier et les accoudoirs suivent l'assise
    for k in range(5):
        a = k * math.tau / 5
        box((0.05, 0.26, 0.04), (math.sin(a) * 0.13, -math.cos(a) * 0.13, 0.07), METAL, 0.01, rot=(0, 0, a))
        cyl(0.025, 0.04, (math.sin(a) * 0.24, -math.cos(a) * 0.24, 0.025), INK, 10, rot=(math.pi / 2, 0, a))
    cyl(0.03, 0.28 * f, (0, 0, 0.09 + 0.14 * f), METAL, 10)
    cyl(0.05, 0.08 * f, (0, 0, 0.09 + 0.03 * f), INK, 10)
    box((0.48, 0.48, 0.09), (0, 0, COTES["SEAT"] - 0.045), TISSU, 0.04, segments=3)
    box((0.05, 0.04, 0.14), (0, 0.2, 0.5 + d), METAL, 0.01)
    box((0.44, 0.08, 0.42), (0, 0.22, 0.73 + d), TISSU, 0.04, segments=3, rot=(-0.08, 0, 0))
    for s in (-1, 1):
        box((0.04, 0.24, 0.03), (s * 0.24, 0.02, 0.64 + d), INK, 0.01)
        box((0.03, 0.03, 0.18), (s * 0.24, 0.1, 0.55 + d), METAL, 0.005)


def tuyau():
    """Le tuyau compteur de trafic (1,7 m selon z du jeu) : boudin de caoutchouc, boîtier orange au bout."""
    cyl(0.026, 1.7, (0, 0, 0.026), INK, 10, rot=(math.pi / 2, 0, 0), bevel=0.004)
    box((0.14, 0.12, 0.09), (0, -0.85, 0.045), ORANGE, 0.02)
    box((0.06, 0.01, 0.03), (0, -0.912, 0.06), INK, 0.003)
    blob(0.01, (0.04, -0.912, 0.07), "6ccf6a", sub=1)


def echelle():
    """L'échelle de l'agent (2 m selon z du jeu), à plat : deux montants, sept barreaux ronds, patins."""
    for x in (-0.18, 0.18):
        box((0.05, 2.0, 0.07), (x, 0, 0.035), WOOD, 0.01)
        for y in (-0.98, 0.98):
            box((0.06, 0.05, 0.075), (x, y, 0.035), INK, 0.01)
    for i in range(7):
        y = -0.8 + i * 1.6 / 6
        cyl(0.018, 0.36, (0, y, 0.035), WOOD_D, 8, rot=(0, math.pi / 2, 0))


def chat():
    """Pompon, le chat de Mme Clocher (tête vers +x) : rond, tigré, la queue en l'air. Les pièces « tete », « queue »
    et « patte_<av|ar>_<g|d> » bougent à part (marcher, s'asseoir, dormir : scripts/world/pompon.gd) ; leurs pivots : le
    cou en (0,09 ; 0,17), la base de la queue en (-0,15 ; 0,14), le haut des pattes à z = 0,08."""
    blob(0.1, (-0.03, 0, 0.12), CHAT, scale=(1.35, 0.85, 0.8))
    blob(0.08, (-0.05, 0, 0.14), CHAT_D, scale=(1.2, 0.8, 0.75))  # le dos tigré, plus foncé
    role("tete")
    blob(0.075, (0.13, 0, 0.19), CHAT, scale=(0.95, 1, 0.9))
    blob(0.035, (0.19, 0, 0.165), WHITE, scale=(0.8, 1.2, 0.8), sub=1)
    blob(0.008, (0.215, 0, 0.175), "f4b8c8", sub=1)
    for s in (-1, 1):
        mesh("oreille", [(0, -0.025, 0), (0, 0.025, 0), (0.01, 0, 0.05)], [(0, 1, 2)], CHAT_D, loc=(0.12, s * 0.04, 0.24))
        mesh("oreille_d", [(0, 0.025, 0), (0, -0.025, 0), (0.01, 0, 0.05)], [(0, 1, 2)], CHAT_D, loc=(0.118, s * 0.04, 0.24))
        box((0.006, 0.018, 0.022), (0.193, s * 0.03, 0.205), "3f6b3a", 0.003)
    for s, side in ((1, "g"), (-1, "d")):
        for x, end in ((0.06, "av"), (-0.12, "ar")):
            role("patte_%s_%s" % (end, side))
            cyl(0.022, 0.08, (x, s * 0.05, 0.04), CHAT, 8, bevel=0.006)
            blob(0.024, (x + 0.01, s * 0.05, 0.012), WHITE, scale=(1.2, 1, 0.6), sub=1)
    role("queue")
    cyl(0.02, 0.2, (-0.2, 0, 0.2), CHAT_D, 8, rot=(0, -0.45, 0))  # la queue, dressée
    blob(0.024, (-0.245, 0, 0.29), CHAT, sub=1)
    role("corps")


def poule():
    """Une poule de Sylvie (tête vers +x) : rousse et blanche, crête, barbillon, bec, queue relevée."""
    blob(0.1, (-0.02, 0, 0.13), WHITE, scale=(1.2, 0.85, 0.85))
    blob(0.06, (-0.04, 0, 0.14), "efe6d6", scale=(1.2, 1.4, 0.7), sub=1)  # les ailes
    blob(0.055, (0.1, 0, 0.21), WHITE)
    for k in range(3):
        blob(0.018, (0.08 + k * 0.02, 0, 0.265 + (k % 2) * 0.01), RED, sub=1)
    blob(0.015, (0.14, 0, 0.17), RED, scale=(0.8, 0.6, 1.4), sub=1)
    mesh("bec", [(0, -0.015, 0.01), (0, 0.015, 0.01), (0, 0, -0.012), (0.04, 0, 0)], [(0, 1, 3), (1, 2, 3), (2, 0, 3), (0, 2, 1)],
         YELLOW, loc=(0.15, 0, 0.2))
    for s in (-1, 1):
        box((0.008, 0.006, 0.014), (0.14, s * 0.03, 0.225), INK, 0.002)
        cyl(0.007, 0.06, (0.0, s * 0.035, 0.03), YELLOW, 6, bevel=0)
        box((0.05, 0.03, 0.006), (0.015, s * 0.035, 0.003), YELLOW, 0.002)
    for k in range(3):
        box((0.02, 0.07, 0.1), (-0.13 - k * 0.012, 0, 0.19 + k * 0.02), "efe6d6", 0.01, rot=(0, -0.5 - k * 0.15, 0))


PIGEON = "8d95a3"; PIGEON_D = "6c7381"; GORGE = "5f8f7a"


def pigeon():
    """Un pigeon de la place (ticket #317), tête vers +x : gris bleuté, gorge irisée, ailes barrées, pattes roses. Les
    pièces « tete », « aile_g » et « aile_d » bougent à part (picorer, s'envoler : scripts/world/pigeons.gd) ; leurs
    pivots : le cou en (0,06 ; 0,15), les épaules en (0,02 ; ±0,045 ; 0,14)."""
    blob(0.085, (-0.01, 0, 0.11), PIGEON, scale=(1.35, 0.85, 0.85))
    blob(0.05, (0.06, 0, 0.15), GORGE, scale=(0.9, 0.95, 1.1), sub=2)  # la gorge irisée
    for k in range(3):  # la queue, en éventail sombre
        box((0.1, 0.035, 0.012), (-0.14, (k - 1) * 0.022, 0.1 - k % 2 * 0.004), PIGEON_D, 0.004, rot=(0, 0.25, (k - 1) * 0.25))
    for s in (-1, 1):  # les pattes
        cyl(0.006, 0.05, (0.0, s * 0.022, 0.025), "d98a8a", 6, bevel=0)
        box((0.035, 0.02, 0.005), (0.012, s * 0.022, 0.003), "d98a8a", 0.002)
    role("tete")
    blob(0.042, (0.1, 0, 0.2), PIGEON, sub=2)
    mesh("bec", [(0, -0.008, 0.006), (0, 0.008, 0.006), (0, 0, -0.006), (0.028, 0, -0.004)],
         [(0, 1, 3), (1, 2, 3), (2, 0, 3), (0, 2, 1)], "3a3a3a", loc=(0.138, 0, 0.198))
    blob(0.008, (0.134, 0, 0.205), "e8e2d6", sub=1)  # la cire, au-dessus du bec
    for s in (-1, 1):
        blob(0.01, (0.118, s * 0.03, 0.21), "e0722e", sub=1)  # l'œil orange
        blob(0.005, (0.122, s * 0.036, 0.211), INK, sub=1)
    for s, r in ((-1, "aile_d"), (1, "aile_g")):
        role(r)
        blob(0.06, (-0.03, s * 0.05, 0.125), PIGEON, scale=(1.5, 0.35, 0.6), sub=2)
        for k in range(2):  # les deux barres noires de l'aile
            box((0.012, 0.012, 0.05), (-0.03 - k * 0.03, s * 0.068, 0.12), "3d4049", 0.003)
    role("corps")


run({"objet_tampon": tampon, "objet_stylo": stylo, "objet_chaise": chaise, "objet_tuyau": tuyau,
     "objet_echelle": echelle, "objet_chat": chat, "objet_poule": poule,
     "pigeon": pigeon})
