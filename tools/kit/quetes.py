"""Les décors des quêtes (ticket #214, lot 5) : aux dimensions de scripts/world/quest_spots.gd."""
import math, os, sys
sys.path.insert(0, os.path.dirname(__file__))
from kit import *

GRILLAGE = "a4abb6"


def podium():
    """Le podium de la fête : estrade en planches, jupe rouge, deux marches, pupitre."""
    for k in range(6):
        box((2.4, 0.26, 0.06), (0, -0.66 + k * 0.265, 0.37), WOOD, 0.012)
    box((2.36, 1.56, 0.34), (0, 0, 0.17), WOOD_D, 0.02)
    box((2.42, 0.03, 0.14), (0, -0.81, 0.33), RED, 0.01)  # la jupe
    for k in range(5):
        box((0.06, 0.035, 0.24), (-0.96 + k * 0.48, -0.825, 0.16), RED, 0.01)
    box((0.8, 0.4, 0.2), (0, -1.0, 0.1), WOOD_D, 0.02)  # les marches
    box((0.8, 0.2, 0.2), (0, -0.9, 0.3), WOOD_D, 0.02)
    box((0.4, 0.3, 0.9), (0.6, 0.3, 0.85), WOOD_D, 0.03)  # le pupitre
    box((0.46, 0.34, 0.04), (0.6, 0.28, 1.31), WOOD, 0.01, rot=(-0.25, 0, 0))
    box((0.24, 0.02, 0.18), (0.6, 0.14, 0.95), BLUE, 0.005)
    cyl(0.012, 0.3, (0.65, 0.2, 1.45), METAL, 6, rot=(0.4, 0, 0))  # le micro
    blob(0.035, (0.65, 0.14, 1.59), METAL, sub=1)


def guirlande():
    """La guirlande de fanions entre deux mâts haubanés."""
    for x in (-2.0, 2.0):
        cyl(0.045, 2.6, (x, 0, 1.3), WOOD_D, 8)
        blob(0.06, (x, 0, 2.62), WOOD_D, sub=1)
        box((0.3, 0.3, 0.06), (x, 0, 0.03), STONE_D, 0.01)
    n = 12
    pts = [(-2.0 + 4.0 * t, 2.45 - 0.35 * math.sin(t * math.pi)) for t in [k / n for k in range(n + 1)]]
    for (x0, z0), (x1, z1) in zip(pts, pts[1:]):
        L = math.hypot(x1 - x0, z1 - z0)
        cyl(0.008, L, ((x0 + x1) / 2, 0, (z0 + z1) / 2), INK, 4, rot=(0, math.pi / 2 - math.atan2(z1 - z0, x1 - x0), 0), bevel=0)
    cols = [BLUE, WHITE, RED]
    for i in range(1, n):
        x, z = pts[i]
        mesh("fanion", [(-0.11, 0, 0), (0.11, 0, 0), (0, 0, -0.26)], [(0, 1, 2)], cols[i % 3], loc=(x, 0, z - 0.01))
        mesh("fanion_d", [(-0.11, 0.004, 0), (0, 0.004, -0.26), (0.11, 0.004, 0)], [(0, 1, 2)], cols[i % 3], loc=(x, 0, z - 0.01))


def tables():
    """Deux grandes tables de banquet nappées, couverts et carafe."""
    for y in (-0.7, 0.7):
        box((2.6, 0.8, 0.04), (0, y, 0.74), WHITE, 0.01)
        box((2.62, 0.82, 0.2), (0, y, 0.64), "eef0f2", 0.01)  # la nappe qui tombe
        for x in (-1.2, 1.2):
            for s in (-1, 1):
                box((0.05, 0.05, 0.56), (x, y + s * 0.34, 0.28), WOOD_D, 0.01)
        for k in range(4):
            x = -0.9 + k * 0.6
            for s in (-1, 1):
                cyl(0.09, 0.015, (x, y + s * 0.26, 0.77), WHITE, 12, bevel=0.003)
                cyl(0.025, 0.08, (x + 0.13, y + s * 0.26, 0.8), "cfe1ea", 8, r2=0.03, bevel=0)
        cyl(0.05, 0.22, (0.3, y, 0.87), "cfe1ea", 10, r2=0.03, bevel=0)
        blob(0.07, (-0.3, y, 0.8), FLOWERS[0], sub=1)


def arche():
    """L'arche fleurie du mariage : deux montants en treillis, arc, guirlande de fleurs."""
    for x in (-0.9, 0.9):
        for y in (-0.06, 0.06):
            box((0.04, 0.04, 2.2), (x, y, 1.1), WHITE, 0.008)
        for k in range(7):
            box((0.04, 0.14, 0.03), (x, 0, 0.2 + k * 0.3), WHITE, 0.005)
        box((0.3, 0.3, 0.06), (x, 0, 0.03), WHITE, 0.01)
    n = 10
    for i in range(n):
        a0, a1 = math.pi * i / n, math.pi * (i + 1) / n
        x0, z0 = -0.9 * math.cos(a0), 2.2 + 0.35 * math.sin(a0)
        x1, z1 = -0.9 * math.cos(a1), 2.2 + 0.35 * math.sin(a1)
        L = math.hypot(x1 - x0, z1 - z0) + 0.02
        box((L, 0.14, 0.06), ((x0 + x1) / 2, 0, (z0 + z1) / 2), WHITE, 0.01, rot=(0, -math.atan2(z1 - z0, x1 - x0), 0))
    for i in range(15):
        a = math.pi * i / 14
        blob(0.08, (-0.9 * math.cos(a), -0.02, 2.2 + 0.35 * math.sin(a) + 0.05), FLOWERS[i % 4], sub=1)
        if i % 2 == 0:
            blob(0.07, (-0.9 * math.cos(a) + 0.05, 0.03, 2.2 + 0.35 * math.sin(a)), LEAVES[i % 3], sub=1)
    for x in (-0.9, 0.9):
        for k in range(5):
            blob(0.06, (x + 0.05 * (k % 2 * 2 - 1), -0.07, 0.5 + k * 0.35), [LEAVES[1], FLOWERS[k % 4]][k % 2], sub=1)


def _enclos(troue):
    """L'enclos des poules : piquets, grillage en panneaux, poulailler sur pieds ; troué : un panneau arraché."""
    for i in range(8):
        a = i * math.tau / 8
        cyl(0.04, 0.85, (math.cos(a) * 1.6, -math.sin(a) * 1.6, 0.42), WOOD_D, 6)
    for i in range(8):
        a = (i + 0.5) * math.tau / 8
        c, s = math.cos(a) * 1.48, -math.sin(a) * 1.48
        rot = (0, 0, math.pi / 2 - a)
        if troue and i == 2:
            box((0.5, 0.02, 0.3), (c, s, 0.18), GRILLAGE, 0.003, rot=(0.6, 0, math.pi / 2 - a))  # le bout arraché
            continue
        for z in (0.14, 0.42, 0.7):
            box((1.22, 0.015, 0.02), (c, s, z), GRILLAGE, 0.0, rot=rot)
        for k in range(7):
            box((0.015, 0.015, 0.58), (c + math.cos(rot[2]) * (-0.54 + k * 0.18), s + math.sin(rot[2]) * (-0.54 + k * 0.18), 0.42), GRILLAGE, 0.0)
    # le poulailler (game (0.4, -0.5) → Blender (0.4, 0.5))
    for x in (0.2, 0.6):
        for y in (0.33, 0.67):
            box((0.04, 0.04, 0.12), (x, y, 0.06), WOOD_D, 0.005)
    box((0.5, 0.4, 0.32), (0.4, 0.5, 0.28), WOOD, 0.02)
    for k in range(4):
        box((0.52, 0.012, 0.02), (0.4, 0.297, 0.16 + k * 0.08), WOOD_D, 0.003)
    box((0.12, 0.01, 0.14), (0.4, 0.295, 0.24), INK, 0.003)  # la trappe
    mesh("toit", [(-0.3, -0.25, 0), (0.3, -0.25, 0), (0.3, 0.25, 0), (-0.3, 0.25, 0), (-0.3, 0, 0.14), (0.3, 0, 0.14)],
         [(0, 1, 5, 4), (2, 3, 4, 5), (0, 4, 3), (1, 2, 5)], ROOF, loc=(0.4, 0.5, 0.44))
    box((0.1, 0.3, 0.02), (0.4, 0.15, 0.06), WOOD, 0.005, rot=(-0.4, 0, 0))  # la rampe
    for k in range(5):
        blob(0.025, (-0.3 + k * 0.17, -0.3 + (k % 2) * 0.4, 0.015), "e8d79a", sub=1)  # le grain


def enclos():
    _enclos(False)


def enclos_troue():
    _enclos(True)


def rampe_planches():
    """Les planches de la rampe de skate, en tas, et quelques vis."""
    for k in range(4):
        box((2.0, 0.3, 0.04), (0, -(k - 1.5) * 0.32 + 0.02 * k, 0.04 + k * 0.05), WOOD, 0.008, rot=(0, 0, -0.05 * k))
    for k in range(2):
        box((1.4, 0.08, 0.08), (0.2 - k * 0.3, 0.7, 0.04 + k * 0.08), WOOD_D, 0.01, rot=(0, 0, 0.2 * k))
    box((0.24, 0.16, 0.12), (-0.8, 0.7, 0.06), RED, 0.02)  # la caisse à outils


def rampe():
    """La rampe montée : courbe en planches sur une ossature, rebord en métal (2 × 1,6 m, 0,8 m de haut)."""
    n = 8
    W = 2.0
    pts = []
    for i in range(n + 1):
        t = i / n
        a = t * math.pi / 2
        pts.append((-0.8 + 1.6 * math.sin(a), 0.8 * (1 - math.cos(a))))
    for (y0, z0), (y1, z1) in zip(pts, pts[1:]):
        L = math.hypot(y1 - y0, z1 - z0) + 0.01
        box((W, L, 0.03), (0, -(y0 + y1) / 2, (z0 + z1) / 2), WOOD, 0.006, rot=(math.atan2(z1 - z0, -(y1 - y0)), 0, 0))
    for x in (-W / 2 + 0.03, 0, W / 2 - 0.03):
        box((0.05, 1.6, 0.05), (x, 0, 0.025), WOOD_D, 0.008)
        box((0.05, 0.05, 0.8), (x, -0.78, 0.4), WOOD_D, 0.008)
        box((0.04, 0.9, 0.04), (x, -0.4, 0.4), WOOD_D, 0.006, rot=(0.78, 0, 0))
    box((W, 0.2, 0.03), (0, -0.88, 0.8), WOOD, 0.006)  # la plateforme
    cyl(0.025, W, (0, -0.8, 0.81), METAL, 8, rot=(0, math.pi / 2, 0))  # le rebord


def statue_sale():
    """La mousse et les fientes sur la statue du fondateur."""
    for k in range(7):
        blob(0.07 + 0.02 * (k % 3), (-0.22 + k * 0.08, -0.3, 1.1 + (k % 3) * 0.22), "6e8a4c" if k % 2 else "7c9a58",
             scale=(1.3, 0.5, 0.8), sub=1)
    for k in range(5):
        blob(0.03, (-0.16 + k * 0.09, -0.3, 1.5 + (k % 2) * 0.12), "f2f0e6", scale=(1, 0.6, 1.4), sub=1)


def cables():
    """Les câbles qui pendent derrière l'ordinateur de la mairie, en boucles."""
    cols = [BLUE, RED, YELLOW, "3c8a5a", INK, ORANGE]
    for k in range(6):
        x = -0.25 + k * 0.1
        h = 0.6 + k * 0.08
        cyl(0.014, h, (x, 0, 0.7 - h / 2 + 0.1), cols[k], 6, bevel=0)
        cyl(0.05, 0.028, (x + 0.03, 0, 0.7 - h + 0.12), cols[k], 10, rot=(math.pi / 2, 0, 0), bevel=0)
    box((0.6, 0.1, 0.06), (0, 0, 0.83), METAL, 0.01)  # la goulotte
    box((0.2, 0.06, 0.05), (0.15, -0.05, 0.12), "e8e2d4", 0.01)  # la multiprise


def nid_de_poule():
    """Le nid-de-poule : un trou sombre aux bords cassés, des éclats de goudron."""
    mesh("trou", [(math.cos(a) * 0.36 * (1 + 0.15 * math.sin(3 * a)), math.sin(a) * 0.25 * (1 + 0.2 * math.cos(2 * a)), 0)
                  for a in [k * math.tau / 10 for k in range(10)]], [tuple(range(10))], "3a342e", loc=(0, 0, 0.051))
    for x, y, a in ((0.42, -0.1, 0.3), (-0.38, 0.18, 1.1), (0.1, -0.34, 2.0), (-0.15, 0.3, 0.6)):
        box((0.1, 0.08, 0.03), (x, y, 0.06), "8a8276", 0.01, rot=(0, 0, a))


run({"podium": podium, "guirlande": guirlande, "tables_banquet": tables, "arche": arche, "enclos": enclos,
     "enclos_troue": enclos_troue, "rampe_planches": rampe_planches, "rampe": rampe, "statue_sale": statue_sale,
     "cables": cables, "nid_de_poule": nid_de_poule})
