"""Les six maisons du village : des maisons de ville du Nord à un étage (ticket #318, docs/systemes/13-nouvelle-image.md,
d'après la maquette de la place). Mêmes emprises que le village (scripts/world/village.gd, _build_houses : largeur
× 1,35, profondeur 2,7 m) ; murs de 4 m (Village.HOUSE_H) ; l'avant (porte, au milieu) regarde -y, soit +z dans le jeu.

Ce qui fait une maison du Nord, et qu'on retrouve sur chacune :
- la brique (ou l'enduit crème à chaînes de brique), le soubassement de pierre bleue et son soupirail, le cordon entre
  les étages, la frise de briques sous la corniche, les ancres de fer qui tiennent les planchers ;
- les fenêtres à guillotine : encadrement en saillie, châssis peints en blanc à petits bois, linteau, appui de pierre,
  et les brise-bise (rideaux de dentelle à mi-hauteur) ;
- la porte peinte, son haut vitré à grille, son imposte, sa plaque de numéro émaillée, sa sonnette, sa marche de pierre
  bleue usée et son décrottoir ;
- la gouttière et la descente en zinc, les souches de cheminée aux pignons et leurs mitrons ;
- des signes de vie, différents d'une maison à l'autre : jardinières, pots de géraniums, banc, bouteilles de lait,
  appentis, lucarne, vigne vierge, lanterne.
Tout reste dans le rôle « corps » : le contrôle du décor (DecorCheck, maison_0 en strict) en voit une seule pièce."""
import math, os, sys
sys.path.insert(0, os.path.dirname(__file__))
from kit import *

H = 4.0  # (Village.HOUSE_H)
D = 2.7
PITCH = 42
OVERHANG = 0.2
EAVE = 0.12  # (le débord du toit sur les pignons)
PLINTH = 0.45  # le soubassement
CORDON = 2.5  # le cordon entre le rez-de-chaussée et l'étage
DOWN_Z = 1.22  # le centre des fenêtres du rez-de-chaussée
UP_Z = 3.12  # le centre des fenêtres de l'étage

BLUESTONE = "6d7176:pierre"  # la pierre bleue du soubassement et des marches
SILL = "c9c2b4:pierre"
FRAME = "f3efe6:bois"  # les menuiseries peintes en blanc
GLASS = WINDOW + ":verre"  # (la nuit, les vitres s'allument : Matters.set_night)
LACE = "f6f1e6:tissu"
ZINC = "9aa1a5:zinc"
IRON = "2e3136"
BRASS = "c9a24a"
ENAMEL = "2d55a5"
GERANIUM = ["d8453a", "e0607a", "c93a30"]

# [largeur, murs, porte, toit, détails]
HOUSES = [
    (2.6 * 1.35, "a85a40:brique", "2f5d4a:bois", "tuile",
     {"frise": "d8b48e:brique", "pots": True, "jardinieres": True, "lait": True}),
    (2.4 * 1.35, "ece0c6:enduit", "2d4f7a:bois", "ardoise",
     {"soubassement": "9a4e3a:brique", "chaines": "9a4e3a:brique", "volets": SHUTTERS[1], "appentis": 1, "banc": True}),
    (2.8 * 1.35, "9e5038:brique", "6e2a2a:bois", "ardoise",
     {"frise": "e3cfa8:brique", "etage": 3, "lucarne": True, "jardinieres": True, "lanterne": True}),
    (2.4 * 1.35, "f0e5cd:enduit", "3d6b8a:bois", "tuile",
     {"soubassement": "a05038:brique", "chaines": "a05038:brique", "banc": True, "lait": True, "vigne": True}),
    (2.4 * 1.35, "ac5c44:brique", "4f7a52:bois", "tuile",
     {"frise": "e0c29a:brique", "appentis": -1, "pots": True, "vigne": True}),
    (2.6 * 1.35, "8f4a34:brique", "a8402f:bois", "ardoise",
     {"frise": "d9b892:brique", "lucarne": True, "banc": True, "lanterne": True, "jardinieres": True}),
]
TOITS = {"tuile": ("b4603f:tuile", "a35537:tuile"), "ardoise": ("4f5a66:ardoise", "434d58:ardoise")}


def _at(face, x, y, dx, z, out):
    """Un point sur une façade : `face` -1/+1 (normale -y/+y) ou "x+"/"x-" ; (x, y) : le point de la façade, dx le
    long du mur, z la hauteur, out vers l'extérieur."""
    if face in (1, -1):
        return (x + dx, y + face * out, z)
    s = 1 if face == "x+" else -1
    return (x + s * out, y + dx, z)


def _rot(face):
    return (0, 0, 0) if face in (1, -1) else (0, 0, math.pi / 2)


def sash(x, y, z, face, w=0.6, h=1.05, lintel=SILL, lace=True, shutter=None, planter=False):
    """Une fenêtre à guillotine du Nord : (x, y) sur le mur, z le centre. Encadrement en saillie (la vitre paraît en
    retrait), vitre, deux châssis blancs à petits bois, linteau, appui de pierre ; brise-bise ; persiennes, jardinière."""
    rz = _rot(face)
    P = lambda dx, dz, out: _at(face, x, y, dx, z + dz, out)
    for s in (-1, 1):
        box((0.08, 0.1, h + 0.04), P(s * (w / 2 + 0.04), 0.02, 0.04), lintel, 0.015, rz)
    box((w + 0.26, 0.12, 0.12), P(0, h / 2 + 0.08, 0.05), lintel, 0.02, rz)
    box((w + 0.22, 0.17, 0.07), P(0, -h / 2 - 0.035, 0.075), SILL, 0.02, rz)
    box((w - 0.012, 0.03, h - 0.012), P(0, 0, 0.0075), GLASS, 0.0, rz)  # (bords cachés dans le bois, pas contre lui : #387)
    fw = 0.05
    for s in (-1, 1):
        box((fw, 0.06, h), P(s * (w / 2 - fw / 2), 0, 0.02), FRAME, 0.008, rz)
    box((w - 2 * fw, 0.06, fw), P(0, h / 2 - fw / 2, 0.02), FRAME, 0.008, rz)
    box((w - 2 * fw, 0.06, fw), P(0, -h / 2 + fw / 2, 0.02), FRAME, 0.008, rz)
    box((w - 2 * fw, 0.075, 0.055), P(0, 0.02, 0.036), FRAME, 0.008, rz)  # la traverse (son dos à 6 mm de la vitre : #399)
    for half in (-1, 1):  # les petits bois : un montant dans chaque châssis
        box((0.022, 0.045, h / 2 - fw), P(0, half * (h / 4) + 0.01, 0.02), FRAME, 0.004, rz)
    if lace:  # les brise-bise : la dentelle sur le bas, festonnée
        lh = h * 0.27
        box((w - 2 * fw - 0.01, 0.006, lh), P(0, -h / 2 + fw + lh / 2, 0.024), LACE, 0.0, rz)
        n = 5
        for k in range(n):
            cyl(0.035, 0.006, P(-w / 2 + fw + (k + 0.5) * (w - 2 * fw) / n, -h / 2 + fw + lh, 0.024), LACE, 10,
                rot=(math.pi / 2, 0, rz[2]), bevel=0)
    if shutter:  # des persiennes repliées contre le mur
        for s in (-1, 1):
            box((w * 0.5, 0.04, h + 0.04), P(s * (w * 0.75 + 0.1), 0.02, 0.03), shutter + ":bois", 0.012, rz)
            for k in range(7):
                box((w * 0.42, 0.03, 0.022), P(s * (w * 0.75 + 0.1), -h / 2 + 0.1 + k * (h - 0.16) / 6.0, 0.06),
                    shutter + ":bois", 0.004, rz)
    if planter:  # la jardinière de géraniums, sur l'appui
        box((w + 0.05, 0.17, 0.15), P(0, -h / 2 + 0.07, 0.19), "6e4a32:bois", 0.02, rz)
        for k in range(5):
            dx = -w * 0.42 + k * w * 0.21
            blob(0.075, P(dx, -h / 2 + 0.17, 0.2), LEAVES[k % 3], (1, 1, 0.8), sub=1)
            blob(0.045, P(dx + 0.02, -h / 2 + 0.24, 0.16 + 0.03 * (k % 2)), GERANIUM[k % 3], sub=1)


def front_door(x, y, color, w=COTES["DOOR_WIDTH"], h=COTES["DOOR_HEIGHT"], lintel=SILL):
    """La porte d'une maison du Nord (face -y) : battant peint à panneaux, haut vitré à grille, imposte, linteau et sa
    plaque de numéro émaillée ; sonnette, marche de pierre bleue usée, décrottoir."""
    f = -1
    tr = 0.32  # l'imposte
    for s in (-1, 1):
        box((0.1, 0.11, h + tr + 0.06), (x + s * (w / 2 + 0.05), y + f * 0.04, (h + tr + 0.06) / 2), lintel, 0.015)
    lz = h + tr + 0.13
    box((w + 0.34, 0.13, 0.18), (x, y + f * 0.05, lz), lintel, 0.02)
    box((0.17, 0.012, 0.13), (x, y + f * 0.12, lz), WHITE, 0.004)  # la plaque émaillée, bleue à bord blanc
    box((0.15, 0.012, 0.11), (x, y + f * 0.128, lz), ENAMEL + ":lisse", 0.003)
    # le battant : deux panneaux en relief en bas, le haut vitré derrière une grille de fer
    box((w, 0.05, h), (x, y + f * 0.02, h / 2), color, 0.012)
    for k in range(2):
        box((w * 0.34, 0.03, h * 0.36), (x + (k - 0.5) * w * 0.44, y + f * 0.055, h * 0.24), color, 0.02)
    box((w * 0.72, 0.03, h * 0.32), (x, y + f * 0.04, h * 0.7), GLASS, 0.0)
    for k in range(5):
        box((0.018, 0.02, h * 0.32), (x - w * 0.3 + k * w * 0.15, y + f * 0.065, h * 0.7), IRON, 0.0)
    for zz in (h * 0.6, h * 0.8):
        box((w * 0.72, 0.02, 0.02), (x, y + f * 0.065, zz), IRON, 0.0)
    for zz in (h * 0.53, h * 0.87):  # (les traverses du battant)
        box((w * 0.8, 0.035, 0.05), (x, y + f * 0.05, zz), color, 0.01)
    cyl(0.03, 0.06, (x + w * 0.36, y + f * 0.07, h * 0.5), BRASS, 10, rot=(math.pi / 2, 0, 0))  # la poignée
    box((0.16, 0.012, 0.04), (x, y + f * 0.05, h * 0.42), BRASS, 0.004)  # la fente à lettres
    box((w, 0.06, 0.05), (x, y + f * 0.025, h + 0.025), FRAME, 0.008)  # l'imposte vitrée, ses petits bois
    box((w, 0.03, tr - 0.05), (x, y + f * 0.005, h + 0.05 + (tr - 0.05) / 2), GLASS, 0.0)
    for k in (-1, 1):
        box((0.025, 0.04, tr - 0.05), (x + k * w / 6, y + f * 0.02, h + 0.05 + (tr - 0.05) / 2), FRAME, 0.004)
    box((0.05, 0.02, 0.08), (x + w / 2 + 0.05, y + f * 0.1, 1.12), BRASS, 0.005)  # la sonnette, sur le tableau
    cyl(0.013, 0.02, (x + w / 2 + 0.05, y + f * 0.115, 1.13), WHITE, 8, rot=(math.pi / 2, 0, 0), bevel=0)
    st = COTES["STEP"]  # la marche de pierre bleue, usée (arêtes très arrondies), et le décrottoir de fer
    box((w + 0.5, 0.42, st * 0.55), (x, y + f * 0.21, st * 0.275), BLUESTONE, 0.03)
    box((w + 0.46, 0.4, st * 0.45), (x, y + f * 0.2, st * 0.775), BLUESTONE, 0.05, segments=4)
    sx = x + w / 2 + 0.4
    box((0.24, 0.05, 0.03), (sx, y + f * 0.12, 0.2), IRON, 0.005)
    for s in (-1, 1):
        box((0.025, 0.04, 0.2), (sx + s * 0.12, y + f * 0.12, 0.1), IRON, 0.004)


def gutter(W, front):
    """La gouttière demi-ronde au bas du pan, et la descente jusqu'au sol (à droite de la façade, à gauche derrière)."""
    t = math.tan(math.radians(PITCH))
    s = -1 if front else 1
    yy = s * (D / 2 + OVERHANG - 0.02)
    zz = H - OVERHANG * t - 0.05
    cyl(0.065, W + 2 * EAVE, (0, yy, zz), ZINC, 14, rot=(0, math.pi / 2, 0), bevel=0)
    px = (W / 2 - 0.1) * (1 if front else -1)
    wall_y = s * (D / 2 + 0.045)
    cyl(0.04, abs(yy - wall_y) + 0.12, (px, (yy + wall_y) / 2, zz - 0.15), ZINC, 12, rot=(math.pi / 2 - s * 0.55, 0, 0), bevel=0)
    cyl(0.04, zz - 0.32, (px, wall_y, (zz - 0.32) / 2 + 0.06), ZINC, 12, bevel=0)
    for k in range(4):  # les colliers
        box((0.1, 0.05, 0.03), (px, wall_y - s * 0.023, 0.7 + k * 0.85), IRON, 0.005)
    box((0.1, 0.22, 0.05), (px, wall_y + s * 0.08, 0.07), ZINC, 0.01, rot=(-s * 0.3, 0, 0))  # le dauphin


def stack(x, ridge_z, wall):
    """Une souche de cheminée au pignon, son couronnement de pierre, deux mitrons de terre cuite."""
    h = 0.95
    box((0.55, 0.42, h), (x, 0, ridge_z - 0.2 + h / 2), wall, 0.02)
    box((0.66, 0.53, 0.08), (x, 0, ridge_z - 0.2 + h + 0.04), SILL, 0.02)
    for k in (-1, 1):
        cyl(0.07, 0.24, (x + k * 0.13, 0, ridge_z - 0.2 + h + 0.2), "b4603f:tuile", 12, r2=0.06)


def anchor(x, y, z, face):
    """Une ancre de fer en S (elle tient les poutres du plancher) : le signe du Nord sur les façades de brique."""
    rz = _rot(face)
    box((0.05, 0.03, 0.34), _at(face, x, y, 0, z, 0.01), IRON, 0.008, rz)
    for s in (-1, 1):
        box((0.1, 0.03, 0.045), _at(face, x, y, s * 0.04, z + s * 0.16, 0.01), IRON, 0.008, rz)


def frieze(W, color, z):
    """La frise de briques sous la corniche : des briques en saillie, une sur deux, sur les quatre faces ; un bandeau
    au-dessus."""
    box((W + 0.08, D + 0.08, 0.07), (0, 0, z + 0.1), color, 0.01)
    for (L, other, face) in ((W, D, -1), (W, D, 1), (D, W, "x+"), (D, W, "x-")):
        n = int(L / 0.22)
        for k in range(n):
            dx = -L / 2 + (k + 0.5) * L / n
            if face in (1, -1):
                box((0.11, 0.07, 0.07), (dx, face * (other / 2 + 0.03), z), color, 0.008)
            else:
                box((0.07, 0.11, 0.07), ((1 if face == "x+" else -1) * (other / 2 + 0.03), dx, z), color, 0.008)


def dormer(x, roof, wall):
    """Une lucarne sur le pan avant : sa joue, sa fenêtre, son petit toit à deux pans."""
    t = math.tan(math.radians(PITCH))
    yf = -D / 2 + 0.3
    z0 = H + 0.3 * t - 0.1
    dw, dh, depth = 0.95, 0.85, 0.9
    box((dw, depth, dh), (x, yf + depth / 2, z0 + dh / 2), wall, 0.02)
    sash(x, yf, z0 + 0.5, -1, w=0.5, h=0.5)
    prism_y(dw + 0.24, 0.32, depth + 0.12, (x, yf + depth / 2 - 0.06, z0 + dh - 0.02), roof)
    box((dw + 0.28, 0.05, 0.06), (x, yf - 0.1, z0 + dh), FRAME, 0.01)


def _leaves_mesh(name, leaves, color):
    """Un seul maillage pour des centaines de feuilles : chaque feuille, un losange un peu creusé (5 sommets, 4
    triangles), posé en `c`, tourné vers `n`, de taille `s`, la pointe vers `up`."""
    import bmesh
    from mathutils import Vector
    bm = bmesh.new()
    for c, n, up, s in leaves:
        n = Vector(n).normalized()
        u = (Vector(up) - n * Vector(up).dot(n)).normalized()
        r = n.cross(u)
        c = Vector(c)
        # une feuille de vigne vierge : trois lobes arrondis autour du pétiole, le creux de la nervure au milieu
        mid = bm.verts.new(c + n * s * 0.1)
        ring = [(0.0, 1.0), (0.42, 0.72), (0.86, 0.5), (0.72, 0.06), (0.4, -0.38), (0.0, -0.5),
                (-0.4, -0.38), (-0.72, 0.06), (-0.86, 0.5), (-0.42, 0.72)]
        vs = [bm.verts.new(c + r * (sx * s * 0.8) + u * (sy * s) - n * s * 0.06 * abs(sx)) for sx, sy in ring]
        for i in range(len(vs)):
            bm.faces.new((mid, vs[i], vs[(i + 1) % len(vs)]))
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    import kit
    return kit._finish(o, color, 0)


def vine(W, y, seed=7):
    """La vigne vierge qui grimpe à l'angle de la façade avant (ticket #318) : une souche, des tiges qui montent en
    zigzag et s'écartent, des centaines de petites feuilles plaquées au mur (plus serrées en bas, clairsemées en haut),
    en trois verts."""
    import random
    rnd = random.Random(seed)
    x0 = -W / 2 + 0.16
    blob(0.07, (x0, y - 0.05, 0.42), TRUNK, (1.2, 0.7, 1.1), sub=2)  # la souche, au pied
    top = H - 0.3
    groups = [[], [], []]
    stems = [(x0, 0.45, 0.0, 0.03)]  # (x, z, dérive, rayon)
    k = 0
    while stems and k < 400:
        k += 1
        x, z, drift, r = stems.pop()
        while z < top:
            nz = z + rnd.uniform(0.16, 0.26)
            # (dans le trumeau d'angle : la vigne encadre la première fenêtre, elle ne la couvre pas)
            nx = min(max(x + drift + rnd.uniform(-0.07, 0.07), -W / 2 + 0.04), -W / 2 + 0.34)
            cyl(r, math.hypot(nx - x, nz - z) + 0.01, ((x + nx) / 2, y - 0.025, (z + nz) / 2), TRUNK, 6,
                rot=(0, math.atan2(nx - x, nz - z), 0), bevel=0, r2=r * 0.92)
            # des feuilles le long de la tige, de moins en moins vers le haut
            dense = 1.0 - 0.5 * (nz / top)
            for _ in range(int(12 * dense) + 1):
                t = rnd.random()
                cx = min(x + (nx - x) * t + rnd.uniform(-0.13, 0.13), -W / 2 + 0.44)
                cz = z + (nz - z) * t + rnd.uniform(-0.1, 0.12)
                n = (rnd.uniform(-0.35, 0.35), -1.0, rnd.uniform(-0.1, 0.45))  # vers la rue, un peu vers le ciel
                up = (rnd.uniform(-0.6, 0.6), 0.0, -1.0 if rnd.random() < 0.7 else 1.0)  # le plus souvent pendantes
                groups[rnd.randrange(3)].append(((cx, y - 0.04 - rnd.uniform(0.0, 0.06), cz), n, up, rnd.uniform(0.05, 0.08)))
            if r > 0.012 and rnd.random() < 0.28 and len(stems) < 6:  # une tige part de côté
                stems.append((nx, nz, rnd.uniform(-0.03, 0.05), r * 0.7))
            x, z, r = nx, nz, max(r * 0.97, 0.009)
    for i, g in enumerate(groups):
        if g:
            _leaves_mesh("vigne_%d" % i, g, LEAVES[i])


def house(W, wall, door_color, roof_kind, opt):
    fy = -D / 2
    brick = wall.endswith("brique")
    base = opt.get("soubassement", BLUESTONE)
    lintel = opt.get("chaines", "b5694c:brique" if brick else SILL)
    # le volume, le soubassement (en saillie) et son larmier, le soupirail, le cordon
    box((W, D, H), (0, 0, H / 2), wall, 0.03)
    box((W + 0.08, D + 0.08, PLINTH), (0, 0, PLINTH / 2), base, 0.03)
    box((W + 0.12, D + 0.12, 0.06), (0, 0, PLINTH + 0.03), BLUESTONE, 0.015)
    sx = W / 2 - 0.58
    box((0.42, 0.03, 0.17), (sx, fy - 0.035, 0.24), "1e1c1a", 0.0)
    for k in range(4):
        box((0.02, 0.025, 0.17), (sx - 0.15 + k * 0.1, fy - 0.055, 0.24), IRON, 0.0)
    box((W + 0.1, D + 0.1, 0.09), (0, 0, CORDON), lintel, 0.015)
    if opt.get("chaines"):  # l'enduit : chaînes d'angle en brique
        for sxx in (-1, 1):
            for syy in (-1, 1):
                for k in range(int((H - 0.75) / 0.32)):
                    lx = k % 2 == 0
                    box((0.3 if lx else 0.18, 0.18 if lx else 0.3, 0.14),
                        (sxx * (W / 2 - (0.14 if lx else 0.08)), syy * (D / 2 - (0.08 if lx else 0.14)), 0.6 + k * 0.32),
                        lintel, 0.015)
    # la frise sous la corniche, la corniche
    if opt.get("frise"):
        frieze(W, opt["frise"], H - 0.25)
    else:
        box((W + 0.08, D + 0.08, 0.07), (0, 0, H - 0.15), lintel, 0.01)
    box((W + 0.16, D + 0.16, 0.1), (0, 0, H - 0.05), SILL, 0.02)
    # le toit, ses gouttières, ses souches de cheminée, sa lucarne
    tiles, tiles_d = TOITS[roof_kind]
    top = gable_roof(W, D, H, pitch_deg=PITCH, overhang=OVERHANG, wall=wall, tiles=tiles, tiles_d=tiles_d, eave=EAVE)
    gutter(W, True)
    gutter(W, False)
    for s in (-1, 1):
        stack(s * (W / 2 - 0.32), top, wall if brick else lintel)
    if opt.get("lucarne"):
        dormer(-W * 0.24, tiles, wall if brick else SILL)
    # la façade : la porte au milieu, une fenêtre de chaque côté ; l'étage
    front_door(0, fy, door_color, lintel=lintel)
    for k, x in enumerate((-(W / 2 - 0.58), W / 2 - 0.58)):
        sash(x, fy, DOWN_Z, -1, w=0.6, h=1.12, lintel=lintel, shutter=opt.get("volets"),
             planter=opt.get("jardinieres") and k == 0)
    ups = [-(W / 2 - 0.58), 0.0, W / 2 - 0.58] if opt.get("etage", 2) == 3 else [-W * 0.27, W * 0.27]
    for k, x in enumerate(ups):
        sash(x, fy, UP_Z, -1, w=0.6, h=0.86, lintel=lintel, planter=opt.get("jardinieres") and k == len(ups) - 1)
    if brick:
        for x in (-(W / 2 - 0.24), W / 2 - 0.24):
            anchor(x, fy, CORDON + 0.32, -1)
    # l'arrière : deux fenêtres à l'étage, une en bas, la porte de la cour ; les pignons : une fenêtre à l'étage
    by = D / 2
    for x in (-W * 0.27, W * 0.27):
        sash(x, by, UP_Z, 1, w=0.56, h=0.82, lintel=lintel)
    sash(-W * 0.27, by, DOWN_Z, 1, w=0.6, h=1.0, lintel=lintel)
    box((0.8, 0.06, 1.85), (W * 0.24, by + 0.03, 0.925), door_color, 0.015)
    box((0.95, 0.1, 0.12), (W * 0.24, by + 0.05, 1.92), lintel, 0.015)
    for face, xx in (("x+", W / 2), ("x-", -W / 2)):
        sash(xx, 0.0, UP_Z, face, w=0.5, h=0.78, lintel=lintel)
        if brick:
            for yy in (-0.75, 0.75):
                anchor(xx, yy, CORDON + 0.32, face)
    # les signes de vie
    side = opt.get("appentis", 0)
    if side:  # un appentis de planches contre le pignon, son toit de zinc, sa porte
        x0 = side * (W / 2 + 0.6)
        box((1.2, 1.6, 1.7), (x0, 0.3, 0.85), "8a6a4a:bois", 0.02)
        for k in range(5):
            box((0.03, 0.28, 1.6), (x0 + side * 0.615, 0.3 - 0.64 + k * 0.32, 0.82), "735437:bois", 0.005)
        box((1.5, 1.85, 0.06), (x0 + side * 0.06, 0.3, 1.86), ZINC, 0.01, rot=(0, side * 0.26, 0))
        box((0.62, 0.05, 1.3), (x0, 0.3 - 0.82, 0.67), "735437:bois", 0.01)
        solid((1.3, 1.8, 1.9), (x0, 0.3, 0.95))
    if opt.get("banc"):  # un banc contre la façade, à gauche de la porte
        bx = -(W / 2 - 0.62)
        box((0.9, 0.3, 0.06), (bx, fy - 0.42, 0.44), "8a6a4a:bois", 0.015)
        box((0.9, 0.05, 0.28), (bx, fy - 0.3, 0.66), "8a6a4a:bois", 0.015, rot=(0.22, 0, 0))
        for s in (-1, 1):
            box((0.06, 0.28, 0.42), (bx + s * 0.38, fy - 0.42, 0.21), "735437:bois", 0.01)
        solid((0.9, 0.36, 0.8), (bx, fy - 0.4, 0.4))
    if opt.get("pots"):  # des pots de géraniums à gauche de la marche (à droite : la boîte aux lettres du village)
        for px in (-0.9, -W / 2 + 0.32):
            cyl(0.15, 0.3, (px, fy - 0.36, 0.15), "c8553d:tuile", 14, r2=0.18)
            blob(0.17, (px, fy - 0.36, 0.36), LEAVES[0], (1, 1, 0.75), sub=2)
            solid((0.36, 0.36, 0.5), (px, fy - 0.36, 0.25))
            for k in range(4):
                blob(0.06, (px + (k - 1.5) * 0.08, fy - 0.36 + (k % 2) * 0.06, 0.44), GERANIUM[k % 3], sub=1)
    if opt.get("lait"):  # deux bouteilles de lait sur la marche
        for k in range(2):
            cyl(0.04, 0.2, (-0.6 + k * 0.1, fy - 0.3, COTES["STEP"] + 0.1), WHITE, 10, bevel=0.01)
            cyl(0.042, 0.03, (-0.6 + k * 0.1, fy - 0.3, COTES["STEP"] + 0.215), "c8a230", 10, bevel=0)
    if opt.get("lanterne"):  # la lanterne au-dessus de la porte, sous le cordon
        box((0.04, 0.32, 0.04), (0, fy - 0.16, 2.72), IRON, 0.008)
        box((0.17, 0.17, 0.24), (0, fy - 0.32, 2.62), IRON, 0.01)
        box((0.13, 0.18, 0.18), (0, fy - 0.32, 2.62), "ffd98a", 0.0)
    if opt.get("vigne"):
        vine(W, fy)


if __name__ == "__main__":  # (batiments.py reprend la fenêtre, la porte et les ancres)
    run({"maison_%d" % i: (lambda h=h: house(*h)) for i, h in enumerate(HOUSES)})
