"""Le chantier du rond-point (ticket #214, lot 5) : aux dimensions de scripts/world/chantier.gd."""
import math, os, sys
sys.path.insert(0, os.path.dirname(__file__))
from kit import *

BETON = "e2dbcd"; EAU = "8fc4e8"; TERRE = "8c6a4a"; TERRE_D = "77593d"


def cone():
    """Le cône de chantier : socle carré noir, cône orange à deux bandes réfléchissantes (0,58 m)."""
    box((0.3, 0.3, 0.04), (0, 0, 0.02), INK, 0.015)
    cyl(0.16, 0.5, (0, 0, 0.29), ORANGE, 16, r2=0.03, bevel=0.005)
    cyl(0.123, 0.07, (0, 0, 0.24), WHITE, 16, r2=0.104, bevel=0)
    cyl(0.085, 0.06, (0, 0, 0.41), WHITE, 16, r2=0.068, bevel=0)


def bordure():
    """La bordure de béton : chanfreinée côté route, joints (0,56 × 0,16 × 0,14 m ; longueur selon x)."""
    box((0.56, 0.16, 0.1), (0, 0, 0.05), BETON, 0.01)
    mesh("chanfrein", [(-0.28, -0.08, 0.1), (0.28, -0.08, 0.1), (0.28, 0.08, 0.1), (-0.28, 0.08, 0.1),
                       (-0.28, 0.0, 0.14), (0.28, 0.0, 0.14), (0.28, 0.08, 0.14), (-0.28, 0.08, 0.14)],
         [(0, 1, 5, 4), (4, 5, 6, 7), (1, 2, 6, 5), (3, 0, 4, 7), (2, 3, 7, 6)], BETON)
    for x in (-0.279, 0.279):
        box((0.004, 0.162, 0.14), (x, 0, 0.07), "c9c0ae", 0.0)


def jardiniere():
    """La jardinière de l'îlot : bac de terre cuite à rebord, feuillage en touffe, fleurs (0,28 m)."""
    cyl(0.15, 0.16, (0, 0, 0.08), ROOF, 12, r2=0.13, bevel=0.01)
    cyl(0.16, 0.03, (0, 0, 0.16), ROOF_D, 12, bevel=0.005)
    cyl(0.13, 0.02, (0, 0, 0.165), TERRE, 12, bevel=0)
    for k in range(5):
        a = k * math.tau / 5
        blob(0.07, (math.cos(a) * 0.06, math.sin(a) * 0.06, 0.21), LEAVES[k % 3], sub=1)
    for k, c in enumerate((RED, YELLOW, WHITE, "f4b8c8")):
        a = k * math.tau / 4 + 0.4
        cyl(0.006, 0.08, (math.cos(a) * 0.07, math.sin(a) * 0.07, 0.24), "4f7a3c", 4, bevel=0)
        blob(0.03, (math.cos(a) * 0.07, math.sin(a) * 0.07, 0.29), c, sub=1)


def massif():
    """Le massif du centre de l'îlot (sans la fontaine) : une grosse jardinière basse."""
    cyl(0.34, 0.14, (0, 0, 0.07), STONE, 16, bevel=0.015)
    cyl(0.3, 0.02, (0, 0, 0.145), TERRE, 16, bevel=0)
    for k in range(8):
        a = k * math.tau / 8
        blob(0.09, (math.cos(a) * 0.18, math.sin(a) * 0.18, 0.2), LEAVES[k % 3], sub=1)
        blob(0.035, (math.cos(a + 0.3) * 0.2, math.sin(a + 0.3) * 0.2, 0.28), FLOWERS[k % 4], sub=1)
    blob(0.12, (0, 0, 0.24), LEAVES[1], sub=1)


def fontaine():
    """La fontaine de Monique : bassin mouluré, eau, colonne, vasque, jet (dans la même empreinte : 0,42 m)."""
    cyl(0.42, 0.06, (0, 0, 0.03), STONE_D, 24, bevel=0.01)
    cyl(0.4, 0.16, (0, 0, 0.13), STONE, 24, bevel=0.015)
    cyl(0.34, 0.02, (0, 0, 0.2), EAU, 24, bevel=0)
    cyl(0.09, 0.08, (0, 0, 0.24), STONE_D, 12, bevel=0.01)
    cyl(0.07, 0.38, (0, 0, 0.45), STONE, 12, r2=0.06)
    for z in (0.32, 0.6):
        cyl(0.085, 0.03, (0, 0, z), STONE_D, 12, bevel=0.005)
    cyl(0.2, 0.08, (0, 0, 0.68), STONE, 16, r2=0.12, bevel=0.01)
    cyl(0.17, 0.015, (0, 0, 0.715), EAU, 16, bevel=0)
    cyl(0.02, 0.1, (0, 0, 0.77), STONE_D, 8)
    blob(0.035, (0, 0, 0.83), EAU, sub=1)
    for k in range(4):  # les filets d'eau qui retombent de la vasque
        a = k * math.tau / 4
        box((0.03, 0.01, 0.42), (math.cos(a) * 0.19, math.sin(a) * 0.19, 0.44), EAU, 0.0, rot=(0, 0, a + math.pi / 2))


def tas():
    """Un tas de terre retournée, avec une pelle plantée."""
    blob(0.2, (0, 0, 0.04), TERRE_D, scale=(1, 0.9, 0.55), sub=1)
    blob(0.12, (0.1, 0.06, 0.1), TERRE, scale=(1, 1, 0.7), sub=1)
    box((0.02, 0.02, 0.4), (-0.05, 0, 0.28), WOOD, 0.005, rot=(0, 0.3, 0))
    box((0.12, 0.015, 0.14), (-0.01, 0, 0.08), METAL, 0.005, rot=(0, 0.3, 0))


def ruban():
    """Le ruban de l'inauguration : deux potelets blancs, ruban tricolore, gros nœud (2,2 m)."""
    H = 1.1
    for x in (-H, H):
        cyl(0.1, 0.04, (x, 0, 0.02), METAL, 12, bevel=0.01)
        cyl(0.04, 0.88, (x, 0, 0.46), WHITE, 10, r2=0.035)
        blob(0.05, (x, 0, 0.92), ROOF_D, sub=1)
    w = 2 * H / 3
    for k, c in enumerate((BLUE, WHITE, RED)):
        box((w, 0.02, 0.08), (-H + w * (k + 0.5), 0, 0.75), c, 0.004)
    for s in (-1, 1):  # le nœud
        mesh("boucle", [(0, 0, 0), (s * 0.12, 0, 0.07), (s * 0.12, 0, -0.07)], [(0, 1, 2) if s > 0 else (0, 2, 1)], RED,
             loc=(0, -0.02, 0.75))
        mesh("boucle_d", [(0, 0, 0), (s * 0.12, 0, -0.07), (s * 0.12, 0, 0.07)], [(0, 1, 2) if s > 0 else (0, 2, 1)], RED,
             loc=(0, 0.02, 0.75))
        box((0.03, 0.02, 0.14), (s * 0.04, -0.02, 0.66), RED, 0.003, rot=(0, s * 0.3, 0))
    blob(0.035, (0, -0.02, 0.75), ROOF_D, sub=1)


run({"cone": cone, "bordure": bordure, "jardiniere_ilot": jardiniere, "massif": massif, "fontaine": fontaine,
     "tas_terre": tas, "ruban": ruban})
