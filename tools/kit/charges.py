"""Les charges lourdes qu'on porte à deux (ticket #214, lot 5). Longueur selon x, aux dimensions de
scripts/world/heavy_loads.gd (FORMS) ; les poignées jaunes des deux bouts restent posées par le jeu."""
import math, os, sys
sys.path.insert(0, os.path.dirname(__file__))
from kit import *

PIANO = "2b2321"; VELOURS = "9b6fa8"; VELOURS_D = "86599a"; LAITON = "d9a72a"


def piano():
    """Le piano droit de Monique : caisse noire, clavier, pupitre, pédales, petits pieds tournés (1,5 m)."""
    L = 1.5
    box((L, 0.5, 0.9), (0, 0.03, 0.62), PIANO, 0.04, segments=3)  # la caisse
    box((L + 0.04, 0.54, 0.05), (0, 0.03, 1.09), "3a302c", 0.02)  # le couvercle
    box((L - 0.1, 0.26, 0.08), (0, -0.32, 0.7), PIANO, 0.02)  # le plateau du clavier
    box((L - 0.2, 0.2, 0.03), (0, -0.33, 0.755), WHITE, 0.004)
    for i in range(22):
        if i % 7 in (2, 6):
            continue
        box((0.025, 0.11, 0.025), (-0.63 + i * 0.06, -0.28, 0.78), PIANO, 0.003)
    box((0.5, 0.03, 0.26), (0, -0.2, 0.95), "3a302c", 0.01, rot=(0.18, 0, 0))  # le pupitre
    box((0.3, 0.01, 0.2), (0, -0.215, 0.96), PAPER, 0.002, rot=(0.18, 0, 0))  # la partition
    for x in (-0.12, 0, 0.12):
        box((0.04, 0.12, 0.02), (x, -0.3, 0.06), LAITON, 0.005)  # les pédales
    for x in (-L / 2 + 0.08, L / 2 - 0.08):
        cyl(0.05, 0.5, (x, -0.38, 0.4), PIANO, 10, r2=0.035)  # les pieds du clavier
        cyl(0.05, 0.17, (x, 0.03, 0.085), PIANO, 10)
    for x in (-0.45, 0.45):
        box((0.04, 0.02, 0.04), (x, -0.22, 0.4), LAITON, 0.008)  # les chandeliers repliés


def armoire():
    """L'armoire normande : corniche, deux portes moulurées, entrée de serrure, pieds en boule (1,2 m)."""
    L = 1.2
    box((L, 0.6, 1.7), (0, 0, 1.0), WOOD_D, 0.03)
    box((L + 0.1, 0.68, 0.1), (0, 0, 1.88), WOOD_D, 0.03)  # la corniche
    box((L + 0.04, 0.64, 0.12), (0, 0, 0.18), WOOD_D, 0.03)  # la plinthe
    for s in (-1, 1):
        x = s * L * 0.245
        box((L * 0.46, 0.04, 1.52), (x, -0.31, 1.0), WOOD, 0.02)
        box((L * 0.34, 0.03, 0.55), (x, -0.335, 1.35), WOOD_D, 0.02)  # les panneaux moulurés
        box((L * 0.34, 0.03, 0.55), (x, -0.335, 0.66), WOOD_D, 0.02)
        blob(0.035, (s * 0.05, -0.35, 1.02), LAITON, sub=1)
        for y in (-0.24, 0.24):
            blob(0.06, (s * (L / 2 - 0.08), y, 0.06), WOOD_D, sub=1)
    box((0.04, 0.02, 0.1), (0, -0.35, 1.1), LAITON, 0.005)


def table():
    """La table de banquet : plateau en planches, pieds tournés, entretoise (2,2 m)."""
    L = 2.2
    for k in range(5):
        box((L, 0.17, 0.06), (0, -0.36 + k * 0.18, 0.75), WOOD, 0.012)
    for x in (-1, 1):
        for y in (-1, 1):
            cyl(0.045, 0.7, (x * (L / 2 - 0.14), y * 0.34, 0.36), WOOD_D, 10, r2=0.032)
        box((0.06, 0.7, 0.08), (x * (L / 2 - 0.14), 0, 0.66), WOOD_D, 0.01)
    box((L - 0.3, 0.06, 0.06), (0, 0, 0.18), WOOD_D, 0.01)


def panneau():
    """Le grand panneau à porter : plaque blanche cerclée de bleu, deux pieds (1,8 m)."""
    L = 1.8
    box((L, 0.06, 0.9), (0, 0, 0.75), WHITE, 0.02)
    box((L + 0.04, 0.05, 0.06), (0, 0, 1.2), BLUE, 0.01)
    box((L + 0.04, 0.05, 0.06), (0, 0, 0.3), BLUE, 0.01)
    for s in (-1, 1):
        box((0.06, 0.05, 0.9), (s * (L / 2 + 0.01), 0, 0.75), BLUE, 0.01)
        box((0.06, 0.06, 0.32), (s * L * 0.4, 0, 0.15), METAL, 0.01)
        box((0.3, 0.2, 0.04), (s * L * 0.4, 0, 0.02), METAL, 0.01)
    box((L * 0.7, 0.01, 0.1), (0, -0.035, 0.95), BLUE, 0.003)
    box((L * 0.5, 0.01, 0.06), (0, -0.035, 0.75), "8a93a3", 0.003)


def canape():
    """Le canapé en velours : assise en deux coussins, dossier, accoudoirs ronds, pieds (2 m)."""
    L = 2.0
    box((L - 0.2, 0.8, 0.22), (0, 0, 0.22), VELOURS_D, 0.04)
    for s in (-1, 1):
        box((L / 2 - 0.14, 0.62, 0.14), (s * (L / 4 - 0.05), -0.07, 0.4), VELOURS, 0.06, segments=3)
        box((L / 2 - 0.14, 0.2, 0.44), (s * (L / 4 - 0.05), 0.32, 0.62), VELOURS, 0.07, segments=3)
        box((0.2, 0.85, 0.42), (s * (L / 2 - 0.1), 0, 0.42), VELOURS_D, 0.06, segments=3)
        cyl(0.11, 0.85, (s * (L / 2 - 0.1), 0, 0.63), VELOURS_D, 14, rot=(math.pi / 2, 0, 0))
        for y in (-0.33, 0.33):
            cyl(0.03, 0.12, (s * (L / 2 - 0.12), y, 0.06), WOOD_D, 8, r2=0.02)


def statue():
    """La statue du fondateur, à déménager : socle mouluré, personnage en redingote, la main tendue (1 m)."""
    box((0.6, 0.6, 0.5), (0, 0, 0.25), STONE_D, 0.03)
    box((0.68, 0.68, 0.08), (0, 0, 0.54), STONE, 0.02)
    box((0.3, 0.01, 0.12), (0, -0.305, 0.3), LAITON, 0.004)
    box((0.34, 0.24, 0.5), (0, 0, 0.83), STONE, 0.05)  # la redingote
    box((0.3, 0.22, 0.32), (0, 0, 1.2), STONE, 0.05)
    blob(0.13, (0, 0, 1.48), STONE)
    box((0.22, 0.2, 0.05), (0, 0, 1.6), STONE_D, 0.02)  # le chapeau
    box((0.14, 0.14, 0.14), (0, 0, 1.68), STONE_D, 0.02)
    box((0.08, 0.36, 0.08), (0.2, -0.14, 1.28), STONE, 0.03, rot=(0.3, 0, 0))  # le bras tendu
    box((0.08, 0.08, 0.36), (-0.21, 0, 1.12), STONE, 0.03)


run({"charge_piano": piano, "charge_armoire": armoire, "charge_table": table, "charge_panneau": panneau,
     "charge_canape": canape, "charge_statue": statue})
