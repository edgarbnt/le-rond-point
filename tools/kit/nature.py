"""La nature du village (ticket #214) : trois arbres (à l'échelle 1 ; le village les agrandit de 0,8 à 1,3 × 1,35),
la haie trop haute de Bernard, un buisson, le tronc tombé sur la VC 3 et le tronc scié.
Rôles : feuillage_0/1/2 (recoloré selon la saison), branches (l'hiver), accent (fleurs ou fruits de saison)."""
import math, os, sys, random
sys.path.insert(0, os.path.dirname(__file__))
from kit import *


def trunk(h=1.45, r=0.15, flare=0.3, lean=0.0):
    cyl(flare, 0.3, (0, 0, 0.15), TRUNK, 10, r2=r * 1.05)  # l'empattement des racines
    for a in range(4):  # quelques racines qui sortent de terre
        ang = a * math.pi / 2 + 0.4
        box((0.36, 0.1, 0.1), (math.cos(ang) * 0.24, math.sin(ang) * 0.24, 0.04), TRUNK, 0.03, rot=(0, 0.25, ang))
    cyl(r, h, (lean * 0.2, 0, 0.3 + h / 2), TRUNK, 10, r2=r * 0.7)


def crown(lumps, seed, accents=6):
    """Le houppier : des volumes ronds en trois nuances de feuillage, et des fleurs de saison posées dessus."""
    rnd = random.Random(seed)
    for i, (p, r) in enumerate(lumps):
        role("feuillage_%d" % (i % 3))
        blob(r, p, LEAVES[i % 3], (1, 1, 0.86), sub=2)
    role("accent")
    for k in range(accents):
        p, r = lumps[rnd.randrange(len(lumps))]
        a = rnd.uniform(0, math.tau)
        el = rnd.uniform(0.1, 0.9)
        blob(0.06, (p[0] + math.cos(a) * r * math.cos(el), p[1] + math.sin(a) * r * math.cos(el), p[2] + r * 0.86 * math.sin(el)),
             WHITE, sub=1)
    role("corps")


def bare(top, arms):
    """Les branches nues de novembre (cachées le reste de l'année)."""
    role("branches")
    for (dx, dy, dz, length) in arms:
        ang = math.atan2(dy, dx)
        tilt = math.atan2(math.hypot(dx, dy), dz)
        cyl(0.05, length, (dx * length / 2, dy * length / 2, top + dz * length / 2), TRUNK, 8, rot=(0, tilt, ang), r2=0.025)
    role("corps")


def tree_round():
    trunk()
    for a, h, l in [(0.6, 1.5, 0.55), (2.6, 1.6, 0.5), (4.4, 1.45, 0.45)]:  # les branches maîtresses, dans le houppier
        cyl(0.06, l, (math.cos(a) * l * 0.35, math.sin(a) * l * 0.35, h), TRUNK, 8, rot=(math.sin(a) * 0.9, -math.cos(a) * 0.9, 0), r2=0.035)
    crown([((0, 0, 2.15), 0.72), ((0.48, 0.18, 1.9), 0.52), ((-0.5, 0.12, 1.95), 0.52), ((0.1, -0.46, 2.0), 0.52),
           ((-0.1, 0.46, 2.05), 0.48), ((0.22, -0.08, 2.62), 0.5), ((-0.28, -0.24, 2.48), 0.44), ((0.46, 0.42, 2.32), 0.38)], 1)
    bare(1.6, [(0.5, 0.2, 0.8, 0.9), (-0.5, 0.1, 0.8, 0.85), (0.1, -0.5, 0.85, 0.8), (0.0, 0.4, 1.0, 0.7)])


def tree_tall():
    trunk(1.7, 0.14)
    crown([((0, 0, 1.95), 0.5), ((0.05, 0.02, 2.45), 0.5), ((-0.04, -0.03, 2.9), 0.44), ((0.02, 0.04, 3.28), 0.34),
           ((0.3, 0.1, 2.2), 0.36), ((-0.28, -0.12, 2.6), 0.36), ((0.1, -0.3, 2.35), 0.34)], 2, 5)
    bare(1.9, [(0.3, 0.1, 1.0, 1.0), (-0.3, -0.1, 1.0, 0.95), (0.0, 0.3, 1.0, 0.8)])


def tree_fruit():
    trunk(1.05, 0.13, 0.26, 0.4)
    for a in (0.3, 2.3, 4.2):
        cyl(0.055, 0.6, (math.cos(a) * 0.2, math.sin(a) * 0.2, 1.4), TRUNK, 8, rot=(math.sin(a) * 1.0, -math.cos(a) * 1.0, 0), r2=0.03)
    crown([((0, 0, 1.75), 0.62), ((0.5, 0.1, 1.6), 0.46), ((-0.45, 0.2, 1.62), 0.46), ((0.1, -0.45, 1.65), 0.44),
           ((-0.1, 0.45, 1.7), 0.42), ((0.15, 0.0, 2.15), 0.42)], 3, 9)
    bare(1.3, [(0.6, 0.1, 0.6, 0.8), (-0.6, 0.2, 0.6, 0.8), (0.1, -0.6, 0.7, 0.7)])


def hedge(length=4.2, height=2.6):
    """La haie de Bernard, bien trop haute : un pied, et des volumes de feuillage serrés."""
    n = int(length / 0.42)
    for i in range(n):
        x = -length / 2 + (i + 0.5) * length / n
        cyl(0.07, 0.4, (x, 0, 0.2), TRUNK, 8)
    rnd = random.Random(7)
    lumps = []
    levels = max(3, int((height - 0.5) / 0.38))
    for i in range(n):
        x = -length / 2 + (i + 0.5) * length / n
        for k in range(levels):  # des volumes qui se chevauchent : un mur de feuillage, sans trou
            z = 0.55 + k * (height - 0.95) / (levels - 1)
            lumps.append(((x + rnd.uniform(-0.1, 0.1), rnd.uniform(-0.1, 0.1), z), 0.4 + rnd.uniform(0, 0.1)))
    box((length - 0.1, 0.55, height - 0.7), (0, 0, 0.35 + (height - 0.7) / 2), LEAVES[2], 0.15)  # le cœur, sombre
    for i, (p, r) in enumerate(lumps):
        t = rnd.randrange(3)
        role("feuillage_%d" % t)
        blob(r, p, LEAVES[t], (1, 0.8, 0.95), sub=2)
    role("corps")


def bush():
    for i, (p, r) in enumerate([((0, 0, 0.32), 0.38), ((0.3, 0.1, 0.26), 0.28), ((-0.28, 0.08, 0.26), 0.28), ((0.05, -0.25, 0.25), 0.26),
                                ((0.0, 0.05, 0.6), 0.24)]):
        role("feuillage_%d" % (i % 3))
        blob(r, p, LEAVES[i % 3], (1, 1, 0.85), sub=2)
    role("accent")
    for k in range(5):
        a = k * 1.3
        blob(0.05, (math.cos(a) * 0.3, math.sin(a) * 0.3, 0.42), FLOWERS[k % 3], sub=1)
    role("corps")


def log(length=3.2, leaves=True):
    """Un tronc couché selon x : l'écorce (quelques bourrelets), les deux bouts coupés (cernes clairs), des moignons de
    branches ; tombé : encore des feuilles au bout."""
    r = 0.3
    cyl(r, length, (0, 0, r), TRUNK, 14, rot=(0, math.pi / 2, 0), bevel=0.03)
    for k in range(4):  # l'écorce
        cyl(r + 0.02, 0.12, (-length / 2 + 0.5 + k * 0.75, 0, r), "7d5d40", 14, rot=(0, math.pi / 2, 0), bevel=0.02)
    for s in (-1, 1):  # les bouts coupés : les cernes
        cyl(r - 0.03, 0.03, (s * (length / 2 + 0.005), 0, r), "d9b98c", 14, rot=(0, math.pi / 2, 0), bevel=0.005)
        cyl(r * 0.55, 0.035, (s * (length / 2 + 0.01), 0, r), "c9a57a", 12, rot=(0, math.pi / 2, 0), bevel=0.003)
        cyl(r * 0.2, 0.04, (s * (length / 2 + 0.015), 0, r), "b08a5c", 8, rot=(0, math.pi / 2, 0), bevel=0.002)
    for (x, a) in [(-0.6, 0.6), (0.4, 2.2), (0.9, -0.5)]:  # les moignons de branches
        cyl(0.07, 0.4, (x, math.cos(a) * 0.3, r + math.sin(a) * 0.3), TRUNK, 8, rot=(a - math.pi / 2, 0, 0), r2=0.04)
    if leaves:
        for i, (p, rr) in enumerate([((length / 2 + 0.35, 0.1, 0.55), 0.48), ((length / 2 + 0.2, -0.35, 0.4), 0.38),
                                     ((length / 2 + 0.55, 0.35, 0.36), 0.34)]):
            role("feuillage_%d" % (i % 3))
            blob(rr, p, LEAVES[i % 3], (1, 1, 0.8), sub=2)
        role("corps")


run({"arbre_rond": tree_round, "arbre_elance": tree_tall, "arbre_fruitier": tree_fruit, "haie": hedge,
     "haie_taillee": lambda: hedge(4.2, 2.0), "buisson": bush, "tronc_couche": log, "tronc_scie": lambda: log(2.6, False)})
