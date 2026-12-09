"""La nature du village (ticket #214) : trois arbres (à l'échelle 1 ; le village les agrandit de 0,8 à 1,3 × 1,35),
la haie trop haute de Bernard, un buisson, le tronc tombé sur la VC 3 et le tronc scié.
Rôles : feuillage_0/1/2 (recoloré selon la saison), branches (l'hiver), accent (fleurs ou fruits de saison)."""
import math, os, sys, random
sys.path.insert(0, os.path.dirname(__file__))
from kit import *


from mathutils import Vector, noise

BARK = "6f6253"  # l'écorce grise du tilleul


def leafy(r, loc, color, seed, scale=(1, 1, 0.86), bump=0.2, sub=3, crown_at=None, crown_r=None):
    """Un bouquet de feuillage (ticket #318) : une sphère lisse bosselée par un bruit (des grappes de feuilles, pas des
    facettes) ; le shader du feuillage y ajoute le grain des feuilles, l'ombre intérieure et la lumière qui passe.
    Dans un houppier (`crown_at`, `crown_r` : son centre et ses rayons), chaque sommet garde son ombre (« ao », couleur
    de sommet) : sombre au cœur et dans les creux entre deux bouquets, clair au bord et tourné vers le dehors. Sans elle,
    le houppier était un tas de boules lisses (« nuages bosselés », retour de l'auteur)."""
    o = blob(r, loc, color, scale, sub=sub)
    off = Vector((seed * 3.17, seed * 1.71, seed * 0.37))
    f = 2.4 / r
    for v in o.data.vertices:
        d = noise.noise(v.co * f + off) * 0.82 + noise.noise(v.co * f * 1.8 + off * 2.0) * 0.18  # (pas plus fin que la maille : sinon des facettes)
        v.co += v.normal * r * bump * d
    for p in o.data.polygons:
        p.use_smooth = True
    if crown_at is not None:
        c = Vector(crown_at)
        attr = o.data.color_attributes.new("ao", "FLOAT_COLOR", "POINT")
        o.data.color_attributes.active_color = attr
        center = Vector(loc)
        for v in o.data.vertices:
            w = o.matrix_world @ v.co
            rel = w - c
            out = Vector((rel.x / crown_r[0], rel.y / crown_r[1], rel.z / crown_r[2]))
            depth = min(out.length, 1.25) / 1.25  # 0 au cœur, 1 au bord du houppier
            facing = (w - center).normalized().dot(out.normalized()) if out.length > 1e-4 else 0.0  # vers le dehors
            up = 0.5 + 0.5 * out.normalized().z if out.length > 1e-4 else 0.5  # le dessous du houppier, à l'ombre
            ao = 0.22 + 0.78 * min(1.0, depth ** 1.6 * (0.55 + 0.45 * max(facing, 0.0)) * (0.7 + 0.45 * up))
            attr.data[v.index].color = (ao, ao, ao, 1.0)
    return o


def trunk(h=1.45, r=0.15, flare=0.3, lean=0.0, color=TRUNK):
    cyl(flare, 0.3, (0, 0, 0.15), color, 14, r2=r * 1.05)  # l'empattement des racines
    for a in range(5):  # quelques racines qui sortent de terre
        ang = a * math.tau / 5 + 0.4
        cyl(0.07, 0.42, (math.cos(ang) * 0.24, math.sin(ang) * 0.24, 0.05), color, 8, rot=(0, 1.35, ang), r2=0.03)
    cyl(r, h, (lean * 0.2, 0, 0.3 + h / 2), color, 14, r2=r * 0.72)


def limb(base, tip, r0, r1, color=TRUNK):
    """Une branche de `base` à `tip` (points), qui s'affine."""
    b, t = Vector(base), Vector(tip)
    d = t - b
    q = d.to_track_quat("Z", "Y")
    return cyl(r0, d.length, tuple((b + t) / 2), color, 10, rot=q.to_euler(), r2=r1)


def crown(center, radii, n, seed, r=(0.36, 0.5), core=3, accents=8, bottom=-0.45, flat=0.86):
    """Le houppier : `n` bouquets répartis sur l'enveloppe d'un ellipsoïde (spirale de Fibonacci, le dessous dégagé),
    un cœur plein, trois nuances (rôles feuillage_0/1/2, recolorés selon la saison) ; des fleurs de saison dessus.
    Renvoie les points d'accroche des branches."""
    rnd = random.Random(seed)
    cx, cy, cz = center
    pts = []
    k = 0
    i = 0
    while k < n and i < n * 3:
        i += 1
        z = 1 - 2 * (i + 0.5) / (n * 1.5)
        if z < bottom:
            continue
        a = i * 2.39996 + seed
        rr = math.sqrt(max(0.0, 1 - z * z))
        j = rnd.uniform(0.82, 1.0)
        pts.append((cx + math.cos(a) * rr * radii[0] * j, cy + math.sin(a) * rr * radii[1] * j, cz + z * radii[2] * j))
        k += 1
    for c in range(core):  # le cœur : on ne voit pas à travers le houppier
        a = c * math.tau / max(core, 1)
        pts.append((cx + math.cos(a) * radii[0] * 0.3, cy + math.sin(a) * radii[1] * 0.3, cz + (c % 2) * 0.2 - 0.1))
    for i, p in enumerate(pts):
        role("feuillage_%d" % (i % 3))
        big = i >= len(pts) - core
        rr = radii[0] * 0.55 if big else rnd.uniform(*r)
        leafy(rr, p, LEAVES[i % 3], seed * 31 + i, (1, 1, flat), bump=0.26, sub=2 if big else 3,
              crown_at=center, crown_r=(radii[0] + r[1], radii[1] + r[1], radii[2] + r[1]))
    role("accent")
    for k in range(accents):
        p = pts[rnd.randrange(len(pts) - core)]
        a = rnd.uniform(0, math.tau)
        blob(0.05, (p[0] + math.cos(a) * 0.25, p[1] + math.sin(a) * 0.25, p[2] + 0.3), WHITE, sub=1)
    role("corps")
    return pts


def bare(top, arms, color=TRUNK):
    """Les branches nues de novembre (cachées le reste de l'année) : des branches, et leurs rameaux."""
    role("branches")
    rnd = random.Random(int(top * 100))
    for (dx, dy, dz, length) in arms:
        b = Vector((0, 0, top))
        t = b + Vector((dx, dy, dz)).normalized() * length
        limb(b, t, 0.05, 0.025, color)
        for k in range(3):  # les rameaux
            m = b.lerp(t, 0.45 + k * 0.2)
            tw = m + Vector((dx + rnd.uniform(-0.6, 0.6), dy + rnd.uniform(-0.6, 0.6), dz + 0.4)).normalized() * length * 0.4
            limb(m, tw, 0.022, 0.01, color)
    role("corps")


def tree_round():
    """Le tilleul de la place : tronc gris, houppier ovale et dense, branches maîtresses qu'on devine dans les trous."""
    trunk(1.55, 0.16, 0.32, color=BARK)
    top = 1.85
    for a, l, up in [(0.5, 0.75, 0.9), (2.2, 0.7, 0.8), (3.8, 0.8, 0.85), (5.3, 0.65, 1.0)]:
        limb((0, 0, top - 0.1), (math.cos(a) * l, math.sin(a) * l, top + up * 0.7), 0.08, 0.04, BARK)
    crown((0, 0, 2.6), (1.0, 1.0, 0.95), 58, 1, r=(0.24, 0.34), core=5, accents=9)
    bare(top, [(0.5, 0.2, 0.8, 1.1), (-0.5, 0.1, 0.8, 1.05), (0.1, -0.5, 0.85, 1.0), (0.0, 0.4, 1.0, 0.9),
               (-0.3, -0.3, 1.0, 0.95)], BARK)


def tree_tall():
    """Le charme élancé : un houppier en colonne."""
    trunk(1.7, 0.14)
    limb((0, 0, 1.9), (0.25, 0.1, 2.6), 0.07, 0.035)
    limb((0, 0, 2.0), (-0.2, -0.15, 2.9), 0.07, 0.035)
    crown((0, 0, 2.65), (0.62, 0.62, 1.15), 44, 2, r=(0.2, 0.29), core=4, accents=6, bottom=-0.6)
    bare(1.9, [(0.3, 0.1, 1.0, 1.1), (-0.3, -0.1, 1.0, 1.05), (0.0, 0.3, 1.0, 0.9)])


def tree_fruit():
    """Le pommier : tronc court et penché, houppier bas et large, fleurs ou fruits selon la saison."""
    trunk(1.05, 0.13, 0.26, 0.4)
    for a in (0.3, 2.3, 4.2):
        limb((0.08, 0, 1.3), (math.cos(a) * 0.55, math.sin(a) * 0.55, 1.75), 0.06, 0.03)
    crown((0.05, 0, 1.85), (0.85, 0.85, 0.6), 40, 3, r=(0.21, 0.3), core=4, accents=12, bottom=-0.35)
    bare(1.3, [(0.6, 0.1, 0.6, 0.85), (-0.6, 0.2, 0.6, 0.85), (0.1, -0.6, 0.7, 0.75)])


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
        leafy(r, p, LEAVES[t], 70 + i, (1, 0.8, 0.95))
    role("corps")


def bush():
    for i, (p, r) in enumerate([((0, 0, 0.32), 0.38), ((0.3, 0.1, 0.26), 0.28), ((-0.28, 0.08, 0.26), 0.28), ((0.05, -0.25, 0.25), 0.26),
                                ((0.0, 0.05, 0.6), 0.24)]):
        role("feuillage_%d" % (i % 3))
        leafy(r, p, LEAVES[i % 3], 90 + i, (1, 1, 0.85))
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
            leafy(rr, p, LEAVES[i % 3], 110 + i, (1, 1, 0.8))
        role("corps")


run({"arbre_rond": tree_round, "arbre_elance": tree_tall, "arbre_fruitier": tree_fruit, "haie": hedge,
     "haie_taillee": lambda: hedge(4.2, 2.0), "buisson": bush, "tronc_couche": log, "tronc_scie": lambda: log(2.6, False)})
