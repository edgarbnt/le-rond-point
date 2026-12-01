"""Les véhicules (ticket #214, lot 2). Aux dimensions et repères de scripts/world/vehicle_style.gd, que les fonctions
de VehicleStyle gardent : sièges, garde au sol, roues aux mêmes places.
Repère Blender : l'avant regarde -y (le jeu : +z). Les véhicules « dessinés l'avant vers -z » dans VehicleStyle (voiture,
camionnette, tracteur, camion) sont tournés d'un demi-tour par le jeu : leur coordonnée y Blender est le z du jeu.
Les autres (vélo, voiture sans permis, pelleteuse, rouleau) : y Blender = −z du jeu.
« c_teinte » (et « c_teinte_sombre ») : la couleur du véhicule, donnée par le jeu."""
import math, os, sys
sys.path.insert(0, os.path.dirname(__file__))
from kit import *

TINT = "teinte"
TINT_D = "teinte_sombre"
SEAT = "3c3a40"
CHROME = "c9ccd1"
GLASS = "a9c1d8"  # une vitre bleutée (pas la couleur des fenêtres : elles s'allument la nuit)
TYRE = "2a2a2e"
LAMP = "fff3c4"


def wheel(x, y, r, w, hub=CHROME):
    """Une roue d'axe x : pneu, flanc, jante, moyeu (y : position le long du véhicule)."""
    cyl(r, w, (x, y, r), TYRE, 20, rot=(0, math.pi / 2, 0), bevel=r * 0.18)
    s = 1 if x > 0 else -1
    cyl(r * 0.62, w + 0.02, (x + s * 0.01, y, r), hub, 16, rot=(0, math.pi / 2, 0), bevel=0.01)
    cyl(r * 0.22, w + 0.05, (x + s * 0.02, y, r), METAL, 8, rot=(0, math.pi / 2, 0), bevel=0.005)


def seg(a, b, t, color):
    """Une poutre carrée de `a` à `b` (dans le plan y-z)."""
    dy, dz = b[1] - a[1], b[2] - a[2]
    length = math.hypot(dy, dz)
    box((t, length + t * 0.6, t), (a[0], (a[1] + b[1]) / 2, (a[2] + b[2]) / 2), color, 0.03, rot=(math.atan2(dz, dy), 0, 0))


def lamp(x, y, z, r=0.07, face=-1):
    cyl(r + 0.015, 0.05, (x, y, z), CHROME, 14, rot=(math.pi / 2, 0, 0), bevel=0.01)
    cyl(r, 0.06, (x, y + face * 0.01, z), LAMP, 14, rot=(math.pi / 2, 0, 0), bevel=0.01)


def car():
    """Une petite décapotable à la française (toile roulée à l'arrière) : on voit les passagers. 2,3 × 1,3 m, avant à
    y = −1,15 ; sièges et dossiers comme VehicleStyle.CAR_SEATS (assise à 0,34 m)."""
    w = 1.3
    box((w - 0.04, 2.2, 0.12), (0, 0, 0.16), TINT_D, 0.04)  # le plancher
    box((w - 0.06, 0.78, 0.42), (0, -0.78, 0.42), TINT, 0.16, segments=4)  # le capot, arrondi
    box((w - 0.36, 0.06, 0.2), (0, -1.15, 0.4), CHROME, 0.03)  # la calandre
    for k in range(4):
        box((w - 0.42, 0.03, 0.02), (0, -1.18, 0.34 + k * 0.045), METAL, 0.005)
    box((w - 0.06, 0.4, 0.38), (0, 0.98, 0.39), TINT, 0.16, segments=4)  # le coffre bombé
    for s in (-1, 1):  # les flancs (portières basses), les ailes sur les roues
        box((0.07, 1.25, 0.34), (s * (w / 2 - 0.05), 0.2, 0.37), TINT, 0.03)
        box((0.02, 0.5, 0.02), (s * (w / 2 - 0.01), -0.05, 0.47), CHROME, 0.005)  # le jonc chromé
        box((0.03, 0.12, 0.04), (s * (w / 2 - 0.0), 0.32, 0.42), CHROME, 0.01)  # la poignée
        for yy in (-0.75, 0.75):
            box((0.26, 0.62, 0.16), (s * (w / 2 + 0.03), yy, 0.43), TINT, 0.07, segments=3)  # l'aile
            wheel(s * (w / 2 + 0.03), yy, 0.2, 0.16)
        lamp(s * 0.42, -1.12, 0.52, 0.07)  # les phares, ronds, sur les ailes
        box((0.12, 0.05, 0.08), (s * 0.48, 1.18, 0.42), RED, 0.02)  # les feux
        box((0.05, 0.08, 0.06), (s * (w / 2 + 0.02), -0.5, 0.86), CHROME, 0.01)  # rétroviseurs
    box((w - 0.08, 0.07, 0.1), (0, -1.22, 0.24), CHROME, 0.03)  # pare-chocs
    box((w - 0.08, 0.07, 0.1), (0, 1.22, 0.24), CHROME, 0.03)
    # le pare-brise : cadre fin et vitre claire
    for s in (-1, 1):
        cyl(0.02, 0.36, (s * (w / 2 - 0.16), -0.55, 0.81), CHROME, 8)
    box((w - 0.3, 0.035, 0.04), (0, -0.55, 0.99), CHROME, 0.01)
    # (pas de vitre pleine : on voit les passagers au travers du cadre, dans la cinématique)
    box((0.5, 0.04, 0.08), (0, -0.45, 0.66), METAL, 0.01)  # le tableau de bord
    cyl(0.1, 0.03, (-0.29, -0.38, 0.62), METAL, 14, rot=(math.radians(60), 0, 0))  # le volant
    # les sièges (VehicleStyle.CAR_SEATS), les dossiers avant, la banquette arrière
    for (sx, sy) in [(-0.29, -0.17), (0.29, -0.17), (-0.29, 0.59), (0.29, 0.59)]:
        box((0.36, 0.26, 0.12), (sx, sy - 0.03, 0.28), SEAT, 0.03)
        if sy < 0:
            box((0.36, 0.07, 0.4), (sx, sy + 0.14, 0.42), SEAT, 0.03)
    box((w - 0.2, 0.08, 0.34), (0, 0.79, 0.5), SEAT, 0.03)
    cyl(0.12, w - 0.16, (0, 0.92, 0.66), "d9cdb8", 14, rot=(0, math.pi / 2, 0), bevel=0.03)  # la toile roulée


def van():
    """La camionnette de M. Calculo : caisse arrière haute, cabine, capot court ; 2,5 m × 0,98 m. Avant à y = −1,3."""
    box((0.98, 1.5, 0.92), (0, 0.2, 0.61), WHITE, 0.12, segments=3)  # la caisse
    box((0.96, 0.66, 0.66), (0, -0.86, 0.48), WHITE, 0.14, segments=3)  # la cabine
    box((0.94, 0.4, 0.42), (0, -1.36, 0.36), WHITE, 0.1, segments=3)  # le capot
    box((0.84, 0.04, 0.4), (0, -1.2, 0.73), WINDOW, 0.02, rot=(math.radians(-18), 0, 0))  # le pare-brise
    for s in (-1, 1):
        box((0.03, 0.4, 0.3), (s * 0.485, -0.86, 0.66), WINDOW, 0.02)  # vitres de cabine
        box((0.02, 1.4, 0.07), (s * 0.495, 0.2, 0.43), BLUE, 0.01)  # la bande bleue
        box((0.06, 0.1, 0.12), (s * 0.52, -1.08, 0.7), METAL, 0.02)  # rétros
        for yy in (-1.25, 0.55):
            box((0.16, 0.48, 0.16), (s * 0.49, yy, 0.36), "e7e2d8", 0.06)  # passage de roue
            wheel(s * 0.49, yy, 0.17, 0.13)
        lamp(s * 0.3, -1.57, 0.42, 0.06)
        box((0.06, 0.04, 0.14), (s * 0.4, 0.96, 0.5), RED, 0.01)
    box((0.86, 0.08, 0.1), (0, -1.6, 0.22), METAL, 0.03)
    box((0.9, 0.08, 0.1), (0, 0.97, 0.22), METAL, 0.03)
    box((0.04, 0.02, 0.8), (0.0, 0.965, 0.6), METAL, 0.005)  # les portes arrière
    box((0.08, 0.03, 0.04), (0.1, 0.97, 0.6), CHROME, 0.005)
    for s in (-1, 1):
        box((0.04, 1.2, 0.04), (s * 0.36, 0.2, 1.1), METAL, 0.01)  # barres de toit


def tractor():
    """Le tracteur (vert, ou jaune) : capot à l'avant (y −0,65 … 0,45), plancher et siège à y = 0,75 (assise 0,82 m),
    grandes roues arrière (r 0,4), petites devant ; cabine vitrée sur montants, échappement."""
    box((0.62, 1.1, 0.55), (0, -0.1, 0.78), TINT, 0.12, segments=3)  # le capot
    box((0.5, 0.06, 0.42), (0, -0.66, 0.78), METAL, 0.02)  # la calandre
    for k in range(5):
        box((0.44, 0.03, 0.02), (0, -0.69, 0.62 + k * 0.08), "5a6170", 0.005)
    box((0.62, 0.6, 0.12), (0, 0.75, 0.68), TINT_D, 0.03)  # le plancher
    box((0.44, 0.6, 0.18), (0, 0.4, 0.38), METAL, 0.03)  # le châssis, sous le plancher
    box((0.36, 0.3, 0.08), (0, 0.83, 0.78), SEAT, 0.02)  # le siège
    box((0.36, 0.06, 0.3), (0, 0.98, 0.93), SEAT, 0.02)
    cyl(0.12, 0.02, (0, 0.45, 1.02), METAL, 14, rot=(math.radians(50), 0, 0))  # le volant
    for s in (-1, 1):
        wheel(s * 0.41, 0.75, 0.4, 0.22)  # les grandes roues arrière
        box((0.22, 0.76, 0.05), (s * 0.43, 0.75, 0.84), TINT_D, 0.02)  # garde-boue
        wheel(s * 0.39, -0.4, 0.23, 0.16)  # les petites, devant
        lamp(s * 0.2, -0.66, 0.96, 0.06)
    for x in (-0.27, 0.27):  # la cabine : quatre montants, un toit, la vitre avant
        for y in (0.49, 1.01):
            cyl(0.03, 0.66, (x, y, 1.07), INK, 8)
    box((0.68, 0.68, 0.07), (0, 0.75, 1.43), TINT, 0.03)
    box((0.5, 0.02, 0.56), (0, 0.49, 1.07), GLASS, 0.01)
    cyl(0.05, 0.62, (0.2, -0.3, 1.36), METAL, 10)  # l'échappement
    cyl(0.07, 0.06, (0.2, -0.3, 1.69), METAL, 10)


def truck():
    """Le camion : grande caisse (y −0,9 … 1,7), cabine rouge à l'avant (y −1,7 … −0,9), six roues."""
    box((0.95, 2.6, 1.3), (0, 0.4, 0.9), TINT, 0.1, segments=3)
    for k in range(6):  # les nervures de la caisse
        box((0.97, 0.04, 1.2), (0, -0.7 + k * 0.45, 0.9), TINT_D, 0.01)
    box((0.9, 0.8, 0.95), (0, -1.3, 0.73), RED, 0.12, segments=3)
    box((0.76, 0.03, 0.36), (0, -1.71, 0.98), GLASS, 0.01)
    box((0.7, 0.04, 0.2), (0, -1.71, 0.5), METAL, 0.02)
    for s in (-1, 1):
        box((0.03, 0.4, 0.32), (s * 0.455, -1.3, 0.95), GLASS, 0.01)
        for yy in (1.3, 0.5, -1.3):
            wheel(s * 0.54, yy, 0.2, 0.14)
        lamp(s * 0.3, -1.71, 0.35, 0.06)
        box((0.06, 0.1, 0.12), (s * 0.5, -1.62, 1.1), METAL, 0.02)
    box((0.9, 0.08, 0.1), (0, -1.74, 0.24), METAL, 0.03)


def bike():
    """Le vélo (avant vers +z dans le jeu : y Blender = −z) : roues fines à rayons, cadre rouge, selle, guidon, panier."""
    for y in (-0.5, 0.5):
        bpy.ops.mesh.primitive_torus_add(major_radius=0.27, minor_radius=0.03, location=(0, y, 0.3), rotation=(0, math.pi / 2, 0),
                                         major_segments=24, minor_segments=6)
        o = bpy.context.object
        o.data.materials.append(mat(TYRE)); o["role"] = "corps"
        cyl(0.04, 0.08, (0, y, 0.3), METAL, 8, rot=(0, math.pi / 2, 0))
        for k in range(6):
            a = k * math.pi / 6
            cyl(0.006, 0.5, (0, y, 0.3), CHROME, 4, rot=(a, 0, 0), bevel=0)
    for (p, l, rx) in [((0, 0.0, 0.3), 1.0, math.pi / 2), ((0, 0.12, 0.55), 0.5, 0.3), ((0, -0.42, 0.6), 0.62, -0.25),
                       ((0, -0.15, 0.62), 0.6, math.pi / 2 + 0.25)]:
        cyl(0.025, l, p, RED, 8, rot=(rx, 0, 0), bevel=0)
    box((0.16, 0.26, 0.05), (0, 0.19, 0.81), INK, 0.02)
    cyl(0.02, 0.52, (0, -0.49, 0.91), METAL, 8, rot=(0, math.pi / 2, 0))
    box((0.3, 0.22, 0.14), (0, -0.58, 0.82), WOOD, 0.03)
    for k in range(3):
        box((0.31, 0.02, 0.02), (0, -0.58, 0.77 + k * 0.05), WOOD_D, 0.003)


def microcar():
    """La voiture sans permis jaune (avant vers +z : y Blender = −z) : petite coque, montants, toit, pare-brise."""
    box((1.2, 2.0, 0.55), (0, 0, 0.48), YELLOW, 0.18, segments=4)
    for x in (-0.47, 0.47):
        for y in (-0.65, 0.75):
            cyl(0.035, 0.8, (x, y, 1.15), "c9a225", 8)
    box((1.08, 1.6, 0.08), (0, 0.05, 1.59), YELLOW, 0.04)
    box((0.86, 0.03, 0.74), (0, -0.65, 1.15), GLASS, 0.01)
    for s in (-1, 1):
        for y in (-0.65, 0.65):
            wheel(s * 0.67, y, 0.22, 0.14)
        lamp(s * 0.38, -1.0, 0.6, 0.05)
        box((0.1, 0.04, 0.06), (s * 0.4, 1.0, 0.6), RED, 0.01)
    box((0.9, 0.06, 0.08), (0, -1.03, 0.28), METAL, 0.02)
    box((0.9, 0.06, 0.08), (0, 1.03, 0.28), METAL, 0.02)
    box((0.9, 0.5, 0.06), (0, 0.4, 0.78), SEAT, 0.02)


def excavator():
    """La pelleteuse jaune (avant +z : y Blender = −z) : chenilles, plateforme, cabine, moteur, bras, godet au sol."""
    for s in (-1, 1):
        box((0.26, 1.32, 0.32), (s * 0.4, 0, 0.16), INK, 0.1, segments=3)
        for y in (-0.42, 0.0, 0.42):
            cyl(0.09, 0.28, (s * 0.4, y, 0.16), METAL, 12, rot=(0, math.pi / 2, 0))
    box((1.04, 1.0, 0.1), (0, 0, 0.37), METAL, 0.02)
    box((0.6, 0.6, 0.7), (-0.15, 0.1, 0.77), YELLOW, 0.08, segments=3)
    box((0.44, 0.03, 0.34), (-0.15, -0.21, 0.86), GLASS, 0.01)
    box((0.34, 0.8, 0.4), (0.32, 0.05, 0.62), "d9a72a", 0.06)
    box((0.64, 0.64, 0.06), (-0.15, 0.1, 1.15), INK, 0.02)
    foot = (-0.48, 0.56)  # (y, z) : le pied du bras, devant la cabine
    elbow = (-1.25, 1.15)  # le coude, en haut
    tip = (-1.72, 0.3)  # le bout du balancier, au-dessus du godet
    box((0.16, 0.22, 0.26), (0.18, foot[0], foot[1]), "d9a72a", 0.03)
    seg((0.18,) + foot, (0.18,) + elbow, 0.13, YELLOW)  # la flèche
    seg((0.18,) + elbow, (0.18,) + tip, 0.11, YELLOW)  # le balancier
    cyl(0.07, 0.17, (0.18, elbow[0], elbow[1]), "d9a72a", 10, rot=(0, math.pi / 2, 0))  # l'articulation
    box((0.36, 0.26, 0.22), (0.18, tip[0] - 0.05, 0.13), METAL, 0.04)  # le godet, posé au sol
    for k in range(4):
        box((0.04, 0.06, 0.06), (0.06 + k * 0.08, tip[0] - 0.2, 0.04), METAL, 0.01)  # ses dents
    for x in (-0.35, 0.05):
        lamp(x, -0.24, 0.6, 0.05)


def roller():
    """Le rouleau compresseur jaune (avant +z : y Blender = −z) : la bille devant, la caisse, le siège sous un toit."""
    cyl(0.3, 0.9, (0, -0.55, 0.3), "b9bec7", 22, rot=(0, math.pi / 2, 0), bevel=0.03)
    for s in (-1, 1):
        box((0.06, 0.5, 0.34), (s * 0.48, -0.55, 0.47), YELLOW, 0.02)
        wheel(s * 0.4, 0.35, 0.25, 0.16)
    box((1.02, 0.2, 0.08), (0, -0.55, 0.68), YELLOW, 0.02)
    box((0.64, 0.7, 0.42), (0, 0.3, 0.46), YELLOW, 0.08, segments=3)
    box((0.34, 0.3, 0.08), (0, 0.4, 0.71), SEAT, 0.02)
    for x in (-0.2, 0.2):
        for y in (0.06, 0.54):
            cyl(0.025, 0.6, (x, y, 0.97), INK, 8)
    box((0.56, 0.62, 0.06), (0, 0.3, 1.3), YELLOW, 0.03)
    for s in (-1, 1):
        lamp(s * 0.2, 0.66, 0.55, 0.05, face=1)


run({"voiture": car, "camionnette": van, "tracteur": tractor, "camion": truck, "velo": bike,
     "voiture_sans_permis": microcar, "pelleteuse": excavator, "rouleau": roller})
