"""Les six maisons du village (ticket #214). Mêmes emprises et couleurs que le village (scripts/world/village.gd,
_build_houses : largeur × 1,35, profondeur 2,7 m, murs de 2,3 m) ; l'avant (porte) regarde -y, soit +z dans le jeu.
Chaque maison a ses détails : volets, cheminée, jardinières, œil-de-bœuf, appentis, banc, pots de fleurs."""
import math, os, sys
sys.path.insert(0, os.path.dirname(__file__))
from kit import *

H = 2.3
D = 2.7
# [largeur (avant × 1,35), couleur des murs, volets, côté de la cheminée, détails]
# (ticket #316 : les murs en brique du Nord, chacun sa nuance ; les toits en tuile ou en ardoise, `Matters`)
HOUSES = [
    (2.6 * 1.35, "a85a40:brique", SHUTTERS[0], 1, {"oeil": True, "pots": True, "toit": "tuile"}),
    (2.4 * 1.35, "9a4e3a:brique", SHUTTERS[1], -1, {"appentis": 1, "banc": True, "porte": SHUTTERS[1], "toit": "ardoise"}),
    (2.8 * 1.35, "b0644a:brique", SHUTTERS[2], 1, {"oeil": True, "pots": True, "fenetres": 3, "toit": "tuile"}),
    (2.4 * 1.35, "a05038:brique", SHUTTERS[3], -1, {"banc": True, "porte": SHUTTERS[0], "toit": "ardoise"}),
    (2.4 * 1.35, "ac5c44:brique", SHUTTERS[0], 1, {"appentis": -1, "pots": True, "toit": "tuile"}),
    (2.6 * 1.35, "984c36:brique", SHUTTERS[2], -1, {"oeil": True, "banc": True, "toit": "ardoise"}),
]
TOITS = {"tuile": ("b4603f:tuile", "a35537:tuile"), "ardoise": ("4f5a66:ardoise", "434d58:ardoise")}


def house(W, wall, shutter, chim, opt):
    plinth(W, D)
    box((W, D, H), (0, 0, H / 2), wall, 0.05)
    corner_stones(W, D, H)
    box((W + 0.1, D + 0.1, 0.12), (0, 0, H - 0.06), STONE, 0.03)  # la corniche
    tiles, tiles_d = TOITS[opt.get("toit", "tuile")]
    gable_roof(W, D, H, wall=wall, tiles=tiles, tiles_d=tiles_d)
    chimney(chim * W * 0.27, 0.35, H + 0.3, 1.25)
    fy = -D / 2
    door(0, fy, -1, opt.get("porte", WOOD_D))
    n = opt.get("fenetres", 2)
    xs = [-W * 0.3, W * 0.3] if n == 2 else [-W * 0.34, W * 0.34]
    for k, x in enumerate(xs):
        window(x, fy - 0.04, 1.3, -1, shutter, planter=(k == 1 or n == 3))
    # l'arrière et les côtés : des fenêtres aussi (une maison se voit de partout)
    for x in ([-W * 0.25, W * 0.25] if W > 3.4 else [0.0]):
        window(x, D / 2 + 0.04, 1.3, 1, shutter)
    window(W / 2 + 0.04, 0.0, 1.3, "x+", shutter, planter=opt.get("pots", False))
    window(-W / 2 - 0.04, 0.0, 1.3, "x-", shutter)
    if opt.get("oeil"):  # un œil-de-bœuf dans le pignon de droite
        cyl(0.2, 0.1, (W / 2 + 0.02, 0, H + 0.45), WALL_IN, 20, rot=(0, math.pi / 2, 0))
        cyl(0.14, 0.12, (W / 2 + 0.03, 0, H + 0.45), WINDOW, 20, rot=(0, math.pi / 2, 0))
    side = opt.get("appentis", 0)
    if side:  # un appentis de bois contre un côté, son petit toit, sa porte
        x0 = side * (W / 2 + 0.55)
        box((1.1, 1.6, 1.5), (x0, 0.3, 0.75), WOOD, 0.03)
        for k in range(5):  # les planches verticales, sur la face extérieure
            box((0.03, 0.29, 1.42), (x0 + side * 0.565, 0.3 - 0.64 + k * 0.32, 0.73), WOOD_D, 0.005)
        box((1.4, 1.85, 0.08), (x0 + side * 0.06, 0.3, 1.66), ROOF, 0.02, rot=(0, side * 0.28, 0))  # le toit penche vers l'extérieur
        box((0.62, 0.05, 1.1), (x0, 0.3 - 0.83, 0.57), WOOD_D, 0.01)  # la porte, à l'avant
    if opt.get("banc"):  # un banc contre la façade, à côté de la porte
        bx = -W * 0.3
        box((0.9, 0.3, 0.06), (bx, fy - 0.45, 0.44), WOOD, 0.015)
        box((0.9, 0.05, 0.3), (bx, fy - 0.33, 0.66), WOOD, 0.015, rot=(0.25, 0, 0))
        for sx in (-1, 1):
            box((0.06, 0.28, 0.42), (bx + sx * 0.38, fy - 0.45, 0.21), WOOD_D, 0.01)
    if opt.get("pots"):  # des pots de fleurs de part et d'autre de la porte
        for px in (-0.72, W / 2 - 0.3):  # (pas à droite de la porte : la boîte aux lettres du village y est)
            cyl(0.15, 0.3, (px, fy - 0.42, 0.15), "c8553d", 12, r2=0.18)
            blob(0.16, (px, fy - 0.42, 0.34), LEAVES[0], (1, 1, 0.7), sub=1)
            for k in range(3):
                blob(0.09, (px + (k - 1) * 0.08, fy - 0.42 + (k % 2) * 0.05, 0.4), FLOWERS[(k + int(px > 0)) % 4], sub=1)


run({"maison_%d" % i: (lambda h=h: house(*h)) for i, h in enumerate(HOUSES)})
