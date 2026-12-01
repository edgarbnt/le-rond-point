"""Les meubles de la mairie (ticket #214, lot 5), aux dimensions de scripts/world/village.gd (_build_interior) :
le public est devant (+z dans le jeu, -y ici). Les collisions restent dans le code."""
import math, os, sys
sys.path.insert(0, os.path.dirname(__file__))
from kit import *

PLATEAU = "e3cda5"; MARBRE = "e9e1d2"; ECRAN = "2a2f3a"


def comptoir():
    """Le comptoir du secrétariat (1,5 × 0,42 m, 0,95 m ; plateau 1,6 × 0,5 m) : façade à panneaux, plinthe, sonnette, tamponnier."""
    box((1.5, 0.42, 0.88), (0, 0, 0.47), WOOD, 0.02)
    box((1.52, 0.44, 0.08), (0, 0, 0.04), WOOD_D, 0.01)
    for k in range(3):
        box((0.42, 0.02, 0.6), (-0.5 + k * 0.5, -0.215, 0.5), WOOD_D, 0.015)
        box((0.34, 0.02, 0.52), (-0.5 + k * 0.5, -0.222, 0.5), WOOD, 0.012)
    box((1.6, 0.5, 0.05), (0, 0, 0.975), PLATEAU, 0.012)
    cyl(0.04, 0.02, (-0.55, -0.1, 1.01), METAL, 12, bevel=0.004)  # la sonnette
    blob(0.015, (-0.55, -0.1, 1.03), "c9ccd2", sub=1)
    # le tamponnier (là où était la boîte métallique : 0,4 × 0,3 × 0,3 à x = +0,32, z = -0,1)
    box((0.4, 0.3, 0.06), (0.32, 0.1, 1.03), METAL, 0.01)
    for k in range(4):
        x = 0.18 + k * 0.09
        box((0.05, 0.05, 0.05), (x, 0.1, 1.085), WOOD_D, 0.008)
        cyl(0.012, 0.06, (x, 0.1, 1.14), WOOD, 6)
        blob(0.02, (x, 0.1, 1.18), WOOD, sub=1)
    box((0.12, 0.08, 0.02), (0.32, 0.0, 1.07), "6b2fa0", 0.005)  # l'encreur


def bureau_ordi():
    """Le bureau de l'ordinateur (0,55 × 0,85 m, 0,75 m) : plateau, caisson à tiroirs, pied, clavier, unité centrale."""
    box((0.55, 0.85, 0.04), (0, 0, 0.73), WOOD, 0.01)
    box((0.5, 0.32, 0.68), (0, -0.24, 0.35), WOOD_D, 0.015)  # le caisson
    for k in range(3):
        box((0.02, 0.28, 0.18), (0.255, -0.24, 0.15 + k * 0.21), WOOD, 0.008)
        box((0.012, 0.08, 0.02), (0.268, -0.24, 0.2 + k * 0.21), METAL, 0.004)
    box((0.5, 0.04, 0.7), (0, 0.4, 0.35), WOOD_D, 0.012)  # le pied
    box((0.16, 0.38, 0.025), (0.12, 0, 0.765), "dcdcd8", 0.006)  # le clavier
    box((0.12, 0.33, 0.004), (0.12, 0, 0.778), "c2c2be", 0.002)  # les touches
    box((0.07, 0.1, 0.02), (0.12, -0.28, 0.76), INK, 0.008)  # la souris
    box((0.45, 0.2, 0.42), (-0.02, 0.2, 0.21), ECRAN, 0.02)  # l'unité centrale, sous le plateau
    blob(0.012, (0.21, 0.2, 0.36), "6ccf6a", sub=1)


def table_conseil():
    """La table du conseil (0,8 × 1,8 m, 0,72 m) : plateau à liseré, pieds tournés, sous-main, carafe et micro."""
    box((0.8, 1.8, 0.05), (0, 0, 0.695), WOOD, 0.012)
    box((0.7, 1.7, 0.08), (0, 0, 0.63), WOOD_D, 0.01)
    for x in (-0.32, 0.32):
        for y in (-0.82, 0.82):
            cyl(0.04, 0.6, (x, y, 0.3), WOOD_D, 10, r2=0.03)
    box((0.5, 1.4, 0.006), (0, 0, 0.723), "3f6b3a", 0.002)  # le tapis vert
    for y in (-0.5, 0, 0.5):
        box((0.22, 0.3, 0.004), (0.15, y, 0.728), PAPER, 0.001)
    cyl(0.04, 0.2, (-0.15, 0.2, 0.82), "cfe1ea", 10, r2=0.025, bevel=0)
    cyl(0.03, 0.08, (-0.15, -0.3, 0.76), "cfe1ea", 8, bevel=0)
    cyl(0.04, 0.02, (-0.2, -0.6, 0.73), METAL, 10)  # le micro
    cyl(0.006, 0.18, (-0.2, -0.6, 0.82), METAL, 6, rot=(0.3, 0, 0))


def bureau_maire():
    """Le bureau du maire (0,95 × 0,6 m, 0,75 m) : bureau ministre à deux caissons, cuir vert, sous-main, encrier, plaque."""
    box((0.95, 0.6, 0.05), (0, 0, 0.725), WOOD_D, 0.012)
    box((0.85, 0.5, 0.006), (0, 0, 0.752), "3f6b3a", 0.002)  # le cuir
    for x in (-0.33, 0.33):
        box((0.28, 0.55, 0.7), (x, 0, 0.35), WOOD_D, 0.015)
        for k in range(3):
            box((0.24, 0.02, 0.18), (x, -0.28, 0.15 + k * 0.2), "6c4630", 0.008)
            blob(0.012, (x, -0.295, 0.2 + k * 0.2), YELLOW, sub=1)
    box((0.38, 0.02, 0.3), (0, -0.27, 0.55), "6c4630", 0.008)  # la façade du milieu
    box((0.3, 0.22, 0.006), (0, 0.05, 0.758), PAPER, 0.001)  # le parapheur
    box((0.1, 0.06, 0.05), (0.32, 0.12, 0.78), INK, 0.008)  # l'encrier
    cyl(0.004, 0.14, (0.3, 0.12, 0.85), WHITE, 4, rot=(0, 0.4, 0))
    box((0.26, 0.04, 0.07), (-0.25, -0.18, 0.79), "d9a72a", 0.006, rot=(0.4, 0, 0))  # la plaque


def marianne():
    """Le buste de Marianne sur sa colonne (0,4 m, 0,9 m) : colonne cannelée, buste, bonnet rouge."""
    box((0.44, 0.44, 0.08), (0, 0, 0.04), MARBRE, 0.01)
    cyl(0.16, 0.74, (0, 0, 0.45), MARBRE, 12, r2=0.14)
    box((0.42, 0.42, 0.08), (0, 0, 0.86), MARBRE, 0.01)
    blob(0.15, (0, 0, 1.04), WHITE, scale=(1.1, 0.75, 0.7))  # les épaules
    cyl(0.05, 0.1, (0, 0, 1.17), WHITE, 10)
    blob(0.1, (0, -0.01, 1.32), WHITE, scale=(0.9, 1, 1.1))
    blob(0.105, (0, 0.02, 1.4), ROOF, scale=(1, 1.1, 0.7))  # le bonnet
    blob(0.05, (0, -0.06, 1.47), ROOF, sub=1)
    for s in (-1, 1):
        blob(0.05, (s * 0.07, 0.05, 1.25), "f0ece4", scale=(0.7, 1, 1.4), sub=1)  # les cheveux


def drapeau():
    """Le drapeau du bureau, sur sa hampe et son pied (1,5 m)."""
    cyl(0.12, 0.04, (0, 0, 0.02), METAL, 12, bevel=0.01)
    cyl(0.02, 1.5, (0, 0, 0.75), "d6c9a8", 8)
    blob(0.035, (0, 0, 1.52), "d9a72a", sub=1)
    for i, c in enumerate((BLUE, WHITE, RED)):
        x0 = 0.02 + i * 0.14
        z = 1.3 - 0.03 * i
        box((0.14, 0.015, 0.32), (x0 + 0.07, 0, z), c, 0.004, rot=(0, 0.06 * i, 0))


run({"comptoir_mairie": comptoir, "bureau_ordinateur": bureau_ordi, "table_conseil": table_conseil,
     "bureau_maire": bureau_maire, "marianne": marianne, "drapeau_bureau": drapeau})
