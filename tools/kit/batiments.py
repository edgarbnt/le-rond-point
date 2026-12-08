"""Les bâtiments visitables (ticket #214, lot 4). Vue en coupe : les murs (abaissés quand on entre) et le toit (caché)
sont deux modèles ; la mairie a aussi sa façade (cachée). Les collisions restent celles du jeu ; les textes (MAIRIE,
enseignes, TP DUBÉTON) sont posés par le jeu devant les plaques.
Repère : celui du jeu, converti (jeu (x, y, z) → Blender (x, −z, y)) ; l'avant (la porte) regarde +z dans le jeu."""
import math, os, sys
sys.path.insert(0, os.path.dirname(__file__))
from kit import *
import kit
kit.SPLIT_SIDES = True  # un morceau par côté : le contrôle du décor voit des murs, pas un bloc plein

T = 0.16  # l'épaisseur des murs (Building.WALL_T)


def G(x, y, z):
    """Une position du jeu en coordonnées Blender."""
    return (x, -z, y)


def gbox(size, pos, color, bevel=0.03, rot_y=0.0):
    """Une boîte en coordonnées du jeu (taille x, y, z ; rotation autour de la verticale)."""
    return box((size[0], size[2], size[1]), G(*pos), color, bevel, rot=(0, 0, rot_y))


def walls_ring(W, D, H, door_w, wall, door_x=0.0, inner=None):
    """Quatre murs (repère local, centré), une ouverture de porte en façade (+z)."""
    hw, hd = W / 2, D / 2
    gbox((W + T, H, T), (0, H / 2, -hd), wall, 0.04)
    for s in (-1, 1):
        gbox((T, H, D + T), (s * hw, H / 2, 0), wall, 0.04)
    left = (door_x - door_w / 2) - (-hw - T / 2)
    right = (hw + T / 2) - (door_x + door_w / 2)
    gbox((left, H, T), (-hw - T / 2 + left / 2, H / 2, hd), wall, 0.04)
    gbox((right, H, T), (hw + T / 2 - right / 2, H / 2, hd), wall, 0.04)


def plinth_ring(W, D, door_w, h=0.34, color=STONE):
    hw, hd = W / 2 + T / 2, D / 2 + T / 2
    gbox((W + T + 0.08, h, 0.05), (0, h / 2, -hd - 0.02), color, 0.015)
    for s in (-1, 1):
        gbox((0.05, h, D + T + 0.08), (s * (hw + 0.02), h / 2, 0), color, 0.015)
        seg = (W + T + 0.08 - door_w - 0.3) / 2
        gbox((seg, h, 0.05), (s * (door_w / 2 + 0.15 + seg / 2), h / 2, hd + 0.02), color, 0.015)


def corners(W, D, H, color=STONE):
    hw, hd = W / 2 + T / 2, D / 2 + T / 2
    for sx in (-1, 1):
        for sz in (-1, 1):
            for k in range(int((H - 0.3) / 0.36)):
                a = k % 2 == 0
                gbox((0.38 if a else 0.22, 0.25, 0.22 if a else 0.38),
                     (sx * (hw - (0.17 if a else 0.09) + 0.02), 0.5 + k * 0.36, sz * (hd - (0.09 if a else 0.17) + 0.02)), color, 0.03)


def gwindow(x, y, z, facing, shutter=None, planter=False, w=0.62, h=0.72):
    """Une fenêtre du kit en coordonnées du jeu ; facing : "+z", "-z", "+x", "-x"."""
    if facing == "+z":
        window(x, -z, y, -1, shutter, planter, w, h)
    elif facing == "-z":
        window(x, -z, y, 1, shutter, planter, w, h)
    elif facing == "+x":
        window(x, -z, y, "x+", shutter, planter, w, h)
    else:
        window(x, -z, y, "x-", shutter, planter, w, h)


def half_disc(r, thick, at, color, n=18):
    """Un demi-disque dressé (arrondi vers le haut), dans le plan de la façade."""
    v = []
    for k in range(n + 1):
        a = math.pi * k / n
        for y in (-thick / 2, thick / 2):
            v.append((math.cos(a) * r, y, math.sin(a) * r))
    f = []
    for k in range(n):
        a0, a1 = 2 * k, 2 * (k + 1)
        f.append((a0, a1, a1 + 1, a0 + 1))
    front = [2 * k for k in range(n + 1)]
    back = [2 * k + 1 for k in range(n + 1)][::-1]
    f.append(tuple(front))
    f.append(tuple(back))
    f.append((0, 1, 2 * n + 1, 2 * n))
    return mesh("demi_disque", v, f, color, at)


def roof_over(W, D, H, color, dark, pitch=36, wall=WALL, along_z=False):
    """Le toit à deux pans d'un bâtiment (faîtage selon x ; `along_z` : selon z, le pignon sur la façade, comme une
    église), corniche en dessous ; renvoie le haut."""
    gbox((W + T + 0.12, 0.12, D + T + 0.12), (0, H + 0.06, 0), STONE, 0.03)
    if not along_z:
        return gable_roof(W + T, D + T, H + 0.12, pitch, 0.3, wall, color, dark, 0.25)
    before = set(bpy.context.scene.objects)
    top = gable_roof(D + T, W + T, H + 0.12, pitch, 0.3, wall, color, dark, 0.25)
    from mathutils import Matrix
    turn = Matrix.Rotation(math.pi / 2, 4, "Z")
    for o in set(bpy.context.scene.objects) - before:
        o.matrix_world = turn @ o.matrix_world
    return top


def door_frame(hd, door_w, H, color=STONE):
    """Les piédroits de la porte (dans les murs), à COTES["DOOR_HEIGHT"], et le dessus de l'ouverture fermé jusqu'au
    linteau du toit (à H - 0,45)."""
    dh = COTES["DOOR_HEIGHT"]
    for s in (-1, 1):
        gbox((0.16, dh, 0.12), (s * (door_w / 2 + 0.08), dh / 2, hd + T / 2 + 0.06), color, 0.03)
    if H - 0.45 > dh + 0.01:
        gbox((door_w + 0.32, H - 0.45 - dh, T + 0.12), (0, (dh + H - 0.45) / 2, hd), color, 0.02)


# ------------------------------------------------------------------ l'église

E = (5.5, 7.5, 3.4)


def eglise_murs():
    W, D, H = E
    dw = COTES["DOUBLE_DOOR_WIDTH"]
    walls_ring(W, D, H, dw, "e6dccb")
    plinth_ring(W, D, dw)
    corners(W, D, H, "d6ccb8")
    door_frame(D / 2, dw, H)
    for s in (-1, 1):  # les contreforts et, entre eux, les fenêtres hautes, sur les côtés
        for z in (-3.0, -1.0, 1.0, 3.0):
            gbox((0.3, H - 0.4, 0.4), (s * (W / 2 + T / 2 + 0.15), (H - 0.4) / 2, z), "d6ccb8", 0.04)
        for z in (-2.0, 0.0, 2.0):
            gwindow(s * (W / 2 + T / 2 + 0.04), 1.9, z, "+x" if s > 0 else "-x", None, False, 0.5, 1.3)
    gwindow(-1.6, 2.0, -D / 2 - T / 2 - 0.04, "-z", None, False, 0.5, 1.3)
    gwindow(1.6, 2.0, -D / 2 - T / 2 - 0.04, "-z", None, False, 0.5, 1.3)
    for s in (-1, 1):
        gwindow(s * 1.75, 1.9, D / 2 + T / 2 + 0.04, "+z", None, False, 0.5, 1.2)
    # la porte, à double vantail, en bois clouté (ouverte : on entre)
    for s in (-1, 1):
        gbox((0.08, COTES["DOOR_HEIGHT"], dw / 2), (s * (dw / 2 - 0.04), COTES["DOOR_HEIGHT"] / 2, D / 2 + T / 2 + dw / 4 - 0.02), WOOD_D, 0.02)


def eglise_toit():
    W, D, H = E
    top = roof_over(W, D, H, ROOF_D, "a33f2c", 42, "e6dccb", along_z=True)
    gbox((COTES["DOUBLE_DOOR_WIDTH"] + 0.32, 0.3, 0.14), (0, H - 0.3, D / 2 + T / 2 + 0.07), "d6ccb8", 0.03)  # le linteau
    cyl(0.55, 0.12, G(0, H + 0.95, D / 2 + T / 2 + 0.02), "d6ccb8", 24, rot=(math.pi / 2, 0, 0))  # la rosace, dans le pignon
    cyl(0.45, 0.14, G(0, H + 0.95, D / 2 + T / 2 + 0.03), WINDOW, 24, rot=(math.pi / 2, 0, 0))
    for k in range(4):  # les meneaux de la rosace, en étoile
        box((0.05, 0.06, 0.88), G(0, H + 0.95, D / 2 + T / 2 + 0.1), "d6ccb8", 0.005, rot=(0, k * math.pi / 4, 0))
    cyl(0.04, 0.6, G(0, top + 0.3, D / 2 + T / 2 + 0.1), METAL, 6)  # la croix, au sommet du pignon
    gbox((0.3, 0.05, 0.05), (0, top + 0.45, D / 2 + T / 2 + 0.1), METAL, 0.01)


# ------------------------------------------------------------------ la boulangerie

B = (5.0, 4.0, 2.6)


def boulangerie_murs():
    W, D, H = B
    dw = COTES["DOOR_WIDTH"]
    walls_ring(W, D, H, dw, "f3e2c4")
    plinth_ring(W, D, dw)
    corners(W, D, H)
    door_frame(D / 2, dw, H)
    hd = D / 2 + T / 2
    for s in (-1, 1):  # les deux vitrines : grand vitrage, châssis de bois peint
        gbox((1.35, 1.25, 0.06), (s * 1.5, 1.2, hd + 0.03), "6d5f4d", 0.02)
        gbox((1.2, 1.1, 0.05), (s * 1.5, 1.2, hd + 0.05), WINDOW, 0.01)
        gbox((0.04, 1.1, 0.07), (s * 1.5, 1.2, hd + 0.07), "6d5f4d", 0.005)
        gbox((1.4, 0.08, 0.2), (s * 1.5, 0.6, hd + 0.08), STONE, 0.02)
        for k in range(3):  # des pains en vitrine
            gbox((0.28, 0.08, 0.08), (s * 1.5 - 0.35 + k * 0.35, 0.7, hd + 0.02), "d9a441", 0.03)
    for s in (-1, 1):
        gwindow(s * (W / 2 + T / 2 + 0.04), 1.3, 0, "+x" if s > 0 else "-x", SHUTTERS[2])
    gwindow(-1.2, 1.3, -hd - 0.04, "-z", SHUTTERS[2])
    gwindow(1.2, 1.3, -hd - 0.04, "-z", SHUTTERS[2])


def boulangerie_toit():
    W, D, H = B
    roof_over(W, D, H, ROOF, ROOF_D, 36, "f3e2c4")
    hd = D / 2 + T / 2
    role("enseigne")  # le linteau et le fond de l'enseigne : une pièce à part, devant le mur
    gbox((COTES["DOOR_WIDTH"] + 0.32, 0.45, 0.14), (0, H - 0.22, hd + 0.07), "f3e2c4", 0.03)  # le linteau
    gbox((max(1.4, 11 * 0.16) + 0.1, 0.36, 0.06), (0, H - 0.22, hd + 0.15), "6d5f4d", 0.02)  # le fond de l'enseigne
    role("store")  # (une pièce à part : le contrôle du décor la voit comme une plaque)
    for s in (-1, 1):  # les stores bannes, rayés rouge et blanc, accrochés au mur
        for k in range(7):
            gbox((0.2, 0.05, 0.64), (s * 1.5 - 0.6 + k * 0.2, H - 0.62, hd + 0.323), RED if k % 2 == 0 else WHITE, 0.0, rot_y=0)
        gbox((1.42, 0.08, 0.05), (s * 1.5, H - 0.68, hd + 0.64), RED, 0.01)
    role("corps")


# ------------------------------------------------------------------ le café-tabac

C = (5.5, 4.2, 2.6)


def cafe_murs():
    W, D, H = C
    dw = COTES["DOOR_WIDTH"]
    walls_ring(W, D, H, dw, "dfe8d0")
    plinth_ring(W, D, dw)
    corners(W, D, H)
    door_frame(D / 2, dw, H)
    hd = D / 2 + T / 2
    for s in (-1, 1):  # les fenêtres de la salle, larges, et leurs petits rideaux
        gbox((1.3, 1.0, 0.06), (s * 1.7, 1.3, hd + 0.03), "3f6b4f", 0.02)
        gbox((1.16, 0.88, 0.05), (s * 1.7, 1.3, hd + 0.05), WINDOW, 0.01)
        gbox((1.16, 0.22, 0.055), (s * 1.7, 1.62, hd + 0.06), "f4e3c8", 0.005)
        gbox((1.4, 0.08, 0.2), (s * 1.7, 0.78, hd + 0.08), STONE, 0.02)
    for s in (-1, 1):
        gwindow(s * (W / 2 + T / 2 + 0.04), 1.3, 0, "+x" if s > 0 else "-x", SHUTTERS[1])
    gwindow(0, 1.3, -hd - 0.04, "-z", SHUTTERS[1])


def cafe_toit():
    W, D, H = C
    roof_over(W, D, H, ROOF, ROOF_D, 34, "dfe8d0")
    hd = D / 2 + T / 2
    role("enseigne")  # le linteau et le fond de l'enseigne : une pièce à part, devant le mur
    gbox((COTES["DOOR_WIDTH"] + 0.32, 0.45, 0.14), (0, H - 0.22, hd + 0.07), "dfe8d0", 0.03)
    gbox((max(1.4, 12 * 0.16) + 0.1, 0.36, 0.06), (0, H - 0.22, hd + 0.15), "3f6b4f", 0.02)
    role("store")  # (une pièce à part : le contrôle du décor la voit comme une plaque)
    for k in range(11):  # le store, vert et crème, sur toute la façade, accroché au mur
        gbox((0.46, 0.05, 0.74), (-2.3 + k * 0.46, H - 0.62, hd + 0.373), "3f8a4f" if k % 2 == 0 else "f4e3c8", 0.0)
    gbox((5.1, 0.1, 0.05), (0, H - 0.7, hd + 0.73), "3f8a4f", 0.01)
    role("corps")


# ------------------------------------------------------------------ le clocher (repère local : centre de la tour)

def clocher():
    gbox((2.2, 7.0, 2.2), (0, 3.5, 0), "e6dccb", 0.05)
    for y in (0.17, 3.0, 6.6):
        gbox((2.36, 0.16 if y > 1 else 0.34, 2.36), (0, y, 0), "d6ccb8", 0.03)
    for sx in (-1, 1):  # chaînes d'angle
        for sz in (-1, 1):
            for k in range(18):
                a = k % 2 == 0
                gbox((0.34 if a else 0.2, 0.25, 0.2 if a else 0.34), (sx * (1.1 - (0.15 if a else 0.08) + 0.03), 0.5 + k * 0.36, sz * (1.1 - (0.08 if a else 0.15) + 0.03)), "d6ccb8", 0.03)
    face = 1.1 + 0.004
    dw = COTES["DOOR_WIDTH"]
    for (y, w, h, c) in [(0.0, dw, COTES["DOOR_HEIGHT"] - dw / 2, WOOD_D), (4.75, 0.7, 0.7, INK)]:  # la porte, l'abat-son
        gbox((w + 0.24, h + 0.12, 0.06), (0, y + (h + 0.12) / 2, face + 0.02), "d6ccb8", 0.02)
        cyl(w / 2 + 0.12, 0.06, G(0, y + h + 0.06, face + 0.02), "d6ccb8", 18, rot=(math.pi / 2, 0, 0))
        gbox((w, h, 0.06), (0, y + h / 2, face + 0.05), c, 0.02)
        cyl(w / 2, 0.06, G(0, y + h, face + 0.05), c, 18, rot=(math.pi / 2, 0, 0))
    for k in range(3):
        gbox((0.62, 0.05, 0.07), (0, 4.95 + k * 0.18, face + 0.09), "6d5f4d", 0.005)  # les lames de l'abat-son
    cyl(0.3, 0.06, G(0, 4.1, face + 0.04), "d6ccb8", 24, rot=(math.pi / 2, 0, 0))  # l'horloge
    cyl(0.25, 0.07, G(0, 4.1, face + 0.06), PAPER, 24, rot=(math.pi / 2, 0, 0))
    gbox((0.03, 0.18, 0.02), (0, 4.17, face + 0.1), INK, 0.005)
    gbox((0.13, 0.03, 0.02), (0.05, 4.1, face + 0.1), INK, 0.005)
    bpy.ops.mesh.primitive_cone_add(radius1=1.75, radius2=0.0, depth=2.6, vertices=8, location=G(0, 7.0 + 1.3, 0), rotation=(0, 0, math.pi / 8))
    from kit import _finish
    _finish(bpy.context.object, ROOF_D, 0.0)
    cyl(0.03, 0.7, G(0, 9.65, 0), METAL, 6)  # la croix et le coq
    gbox((0.3, 0.04, 0.04), (0, 9.8, 0), METAL, 0.005)
    gbox((0.22, 0.14, 0.03), (0, 10.05, 0), YELLOW, 0.01)


# ------------------------------------------------------------------ la mairie (repère du village : origine)
# La mairie à beffroi flamand (ticket #317, docs/systemes/13-nouvelle-image.md) : brique du Nord à joints clairs,
# chaînages et encadrements de pierre, toit d'ardoise ; le beffroi sur le faîtage (tour de brique, horloge, abat-son,
# quatre tourelles, bulbe d'ardoise, lanternon, girouette). L'intérieur garde ses murs clairs (un enduit).

MX0, MX1, MZ0, MZ1, MH = -3.5, 3.5, -9.0, -4.0, 2.4
BRICK = "a0533c:brique"
BRICK_D = "8e4733:brique"
SLATE = "4f5a66:ardoise"
SLATE_D = "434d58:ardoise"
GOLD = "d9a93a"
PIERRE = "ddd2bd"  # la pierre blanche des encadrements (un peu plus claire que les chaînes)


def mairie_murs():
    """Les murs de la mairie (abaissés quand on entre) : façade de part et d'autre de la porte, côtés, fond, et les
    deux cloisons intérieures ; soubassement et chaînes d'angle. Dehors la brique, dedans l'enduit clair."""
    dw = COTES["DOUBLE_DOOR_WIDTH"]  # la porte à deux battants
    wall(MX0, MZ1, -dw / 2, MZ1, BRICK)
    wall(dw / 2, MZ1, MX1, MZ1, BRICK)
    wall(MX0, MZ0, MX1, MZ0, BRICK)
    wall(MX0, MZ0, MX0, MZ1, BRICK)
    wall(MX1, MZ0, MX1, MZ1, BRICK)
    # l'enduit intérieur : une fine plaque contre chaque mur (son dos dans la brique)
    e, k = 0.02, T / 2 + 0.01 - 0.004
    inner = MH - 0.02
    gbox((MX1 - MX0 - T, inner, e), (0, inner / 2, MZ0 + k), WALL_IN, 0.004)
    for s, x in ((-1, MX0), (1, MX1)):
        gbox((e, inner, MZ1 - MZ0 - T), (x - s * k, inner / 2, (MZ0 + MZ1) / 2), WALL_IN, 0.004)
        seg = (MX1 - T / 2) - (dw / 2)
        gbox((seg, inner, e), (s * (dw / 2 + seg / 2), inner / 2, MZ1 - k), WALL_IN, 0.004)
    role("cloison_gauche")
    wall(-1.3, MZ0, -1.3, -6.3, WALL_IN)
    role("cloison_droite")
    wall(1.3, MZ0, 1.3, -7.45, WALL_IN)
    role("corps")
    for sx, x in ((-1, MX0), (1, MX1)):
        for z in (MZ0, MZ1):
            for k in range(6):
                a = k % 2 == 0
                gbox((0.38 if a else 0.22, 0.25, 0.22 if a else 0.38), (x - sx * ((0.11 if a else 0.03)), 0.45 + k * 0.36, z + (0.03 if z == MZ1 else -0.03)), PIERRE, 0.03)
    for s in (-1, 1):  # le soubassement de pierre, sur les côtés et au fond
        gbox((0.05, 0.34, MZ1 - MZ0 + T), (s * (MX1 + T / 2 + 0.02), 0.17, (MZ0 + MZ1) / 2), STONE, 0.015)
    gbox((MX1 - MX0 + T + 0.08, 0.34, 0.05), (0, 0.17, MZ0 - T / 2 - 0.02), STONE, 0.015)
    for s in (-1, 1):  # les côtés et le fond : des fenêtres aussi
        gwindow(s * (MX1 + 0.12), 1.15, -6.5, "+x" if s > 0 else "-x", None)
    for x in (-2.4, 0.0, 2.4):
        gwindow(x, 1.15, MZ0 - 0.12, "-z", None)


def wall(x0, z0, x1, z1, color):
    size = (max(abs(x1 - x0), T), MH, max(abs(z1 - z0), T))
    gbox(size, ((x0 + x1) / 2, MH / 2, (z0 + z1) / 2), color, 0.04)


def mairie_facade():
    """La façade (cachée quand on entre) : quatre fenêtres en arche dans leur encadrement de pierre, les piliers et
    l'imposte de la porte, le cordon, le linteau et la plaque (« MAIRIE » : posé par le jeu, juste devant), le
    soubassement, le seuil, les drapeaux."""
    face = MZ1 + 0.08
    for wx in (-2.7, -1.8, 1.8, 2.7):
        gbox((0.74, 0.92, 0.04), (wx, 1.17, face + 0.018), PIERRE, 0.012)  # l'encadrement de pierre, autour de l'arche
        cyl(0.37, 0.04, G(wx, 1.17 + 0.35, face + 0.018), PIERRE, 20, rot=(math.pi / 2, 0, 0))
        gbox((0.12, 0.12, 0.05), (wx, 1.17 + 0.35 + 0.37 - 0.05, face + 0.024), PIERRE, 0.01)  # la clé
        gwindow(wx, 1.15, face, "+z", None, False, 0.56, 0.7)
    dw, dh = COTES["DOUBLE_DOOR_WIDTH"], COTES["DOOR_HEIGHT"]
    pier = dw / 2 + 0.11  # les piliers, de part et d'autre de la porte
    for s in (-1, 1):
        gbox((0.22, MH - 0.2, 0.12), (s * pier, (MH - 0.2) / 2, face + 0.064), PIERRE, 0.03)
        for k in range(4):  # les bossages des piliers
            gbox((0.26, 0.1, 0.04), (s * pier, 0.35 + k * 0.45, face + 0.14), PIERRE, 0.015)
        seg = MX1 - (pier + 0.11)
        gbox((seg, 0.35, 0.06), (s * (pier + 0.11 + seg / 2), 0.175, face + 0.034), STONE, 0.015)
        gbox((seg - 0.02, 0.08, 0.05), (s * (pier + 0.11 + seg / 2), 1.9, face + 0.03), PIERRE, 0.012)  # le cordon
    gbox((dw, MH - 0.2 - dh - 0.02, 0.05), (0, (dh + MH - 0.2) / 2, face + 0.02), "2d55a5", 0.01)  # l'imposte peinte
    for k in range(3):  # ses petits bois
        gbox((0.03, MH - 0.2 - dh - 0.06, 0.03), (-dw / 4 + k * dw / 4, (dh + MH - 0.2) / 2, face + 0.05), WHITE, 0.004)
    gbox((dw + 0.44, 0.2, 0.12), (0, MH - 0.1, face + 0.064), PIERRE, 0.03)  # le linteau
    gbox((1.3, 0.16, 0.02), (0, MH - 0.096, face + 0.124 + 0.01), WALL_IN, 0.006)  # la plaque (devant : le texte)
    role("seuil")  # (une pièce à part : regroupé avec un côté de la façade, il en élargirait l'enveloppe)
    gbox((dw - 0.06, COTES["STEP"], 0.5), (0, COTES["STEP"] / 2, -3.65), STONE, 0.02)  # le seuil (une marche), entre les piliers
    role("drapeaux")  # (une pièce à part, plantée dans le mur : avec la façade, ils en avançaient l'enveloppe sur les jardinières)
    for s in (-1, 1):  # les drapeaux de la façade, sur leurs hampes
        cyl(0.02, 1.0, G(s * 1.25, 2.05, face + 0.25), "e9e4da", 6, rot=(math.radians(-35), 0, 0))
        for i, c in enumerate([BLUE, WHITE, RED]):
            gbox((0.14, 0.32, 0.02), (s * 1.25 + (i - 1) * 0.14, 2.32, face + 0.55), c, 0.003)
    role("corps")


def lathe(profile, x, y, z, color, n=24, smooth=True):
    """Un volume de révolution autour de la verticale (bulbe, lanternon) : profile = [(rayon, hauteur)…] de bas en
    haut, en coordonnées du jeu ; fermé en bas et en haut."""
    v, f = [], []
    for (r, h) in profile:
        for k in range(n):
            a = 2 * math.pi * k / n
            v.append((math.cos(a) * r, math.sin(a) * r, h))
    for i in range(len(profile) - 1):
        for k in range(n):
            a, b = i * n + k, i * n + (k + 1) % n
            f.append((a, b, b + n, a + n))
    f.append(tuple(range(n))[::-1])
    f.append(tuple(range((len(profile) - 1) * n, len(profile) * n)))
    o = mesh("revolution", v, f, color, G(x, y, z))
    for p in o.data.polygons:
        p.use_smooth = smooth
    return o


BZ = -6.5  # le beffroi, sur le faîtage, au milieu
BW = 1.7  # sa section
B0, B1 = 3.0, 8.2  # le pied de la tour (dans le toit) et sa corniche


def beffroi():
    """Le beffroi flamand, posé sur le faîtage (il part avec le toit quand on entre)."""
    h = B1 - B0
    gbox((BW, h, BW), (0, B0 + h / 2, BZ), BRICK, 0.03)
    for sx in (-1, 1):  # les chaînes d'angle
        for sz in (-1, 1):
            for k in range(int((h - 1.2) / 0.36)):
                a = k % 2 == 0
                gbox((0.34 if a else 0.2, 0.22, 0.2 if a else 0.34),
                     (sx * (BW / 2 - (0.13 if a else 0.06) + 0.025), 4.5 + k * 0.36, BZ + sz * (BW / 2 - (0.06 if a else 0.13) + 0.025)), PIERRE, 0.025)
    for y, th in ((4.55, 0.12), (6.2, 0.1)):  # les cordons de pierre
        gbox((BW + 0.1, th, BW + 0.1), (0, y, BZ), PIERRE, 0.02)
    gbox((BW + 0.34, 0.16, BW + 0.34), (0, B1 - 0.04, BZ), PIERRE, 0.03)  # la corniche, en deux ressauts
    gbox((BW + 0.2, 0.12, BW + 0.2), (0, B1 - 0.18, BZ), PIERRE, 0.025)
    f = BW / 2 + 0.004
    # l'horloge, sur la face qui regarde la place
    cyl(0.5, 0.06, G(0, 5.4, BZ + f + 0.02), PIERRE, 32, rot=(math.pi / 2, 0, 0))
    cyl(0.42, 0.04, G(0, 5.4, BZ + f + 0.055), PAPER, 32, rot=(math.pi / 2, 0, 0))
    for k in range(12):
        a = k * math.pi / 6
        long = k % 3 == 0
        box((0.03, 0.02, 0.09 if long else 0.05), G(math.sin(a) * 0.35, 5.4 + math.cos(a) * 0.35, BZ + f + 0.08), INK, 0.003,
            rot=(0, a, 0))
    box((0.035, 0.02, 0.26), G(0.0, 5.4 + 0.12, BZ + f + 0.09), INK, 0.004)  # la grande aiguille (midi)
    box((0.04, 0.02, 0.18), G(0.06, 5.4 - 0.05, BZ + f + 0.095), INK, 0.004, rot=(0, -2.1, 0))  # la petite (quatre heures)
    cyl(0.035, 0.03, G(0, 5.4, BZ + f + 0.1), GOLD, 10, rot=(math.pi / 2, 0, 0))
    # l'abat-son : deux baies en arche par face, à lames de bois
    for face in range(4):
        rot = face * math.pi / 2
        for bx in (-0.36, 0.36):
            def P(dx, y, out):
                c, s_ = math.cos(rot), math.sin(rot)
                lx, lz = bx + dx, f + out
                return (lx * c + lz * s_, y, -lx * s_ + lz * c + BZ)
            gbox((0.44, 1.0, 0.05), P(0, 7.0, 0.015), PIERRE, 0.01, rot_y=rot)
            cyl(0.22, 0.05, G(*P(0, 7.5, 0.015)), PIERRE, 16, rot=(math.pi / 2, 0, -rot))
            gbox((0.32, 0.92, 0.05), P(0, 6.98, 0.03), INK, 0.008, rot_y=rot)
            cyl(0.16, 0.05, G(*P(0, 7.44, 0.03)), INK, 16, rot=(math.pi / 2, 0, -rot))
            for k in range(5):
                gbox((0.3, 0.04, 0.07), P(0, 6.65 + k * 0.17, 0.06), "6d5f4d", 0.006, rot_y=rot)
    # les quatre tourelles, en encorbellement aux angles
    for sx in (-1, 1):
        for sz in (-1, 1):
            x, z = sx * (BW / 2 + 0.02), BZ + sz * (BW / 2 + 0.02)
            cyl(0.2, 0.18, G(x, B1 - 0.2, z), PIERRE, 12, r2=0.24)
            cyl(0.22, 0.9, G(x, B1 + 0.36, z), BRICK_D, 12)
            cyl(0.25, 0.07, G(x, B1 + 0.82, z), PIERRE, 12)
            cyl(0.26, 0.75, G(x, B1 + 1.22, z), SLATE, 12, r2=0.02)
            blob(0.05, G(x, B1 + 1.62, z), GOLD, sub=1)
    # le tambour, le bulbe, le lanternon, la flèche
    cyl(0.74, 0.4, G(0, B1 + 0.24, BZ), BRICK_D, 8)
    cyl(0.8, 0.08, G(0, B1 + 0.46, BZ), PIERRE, 8)
    y0 = B1 + 0.5
    lathe([(0.76, y0), (0.92, y0 + 0.35), (0.98, y0 + 0.7), (0.9, y0 + 1.05), (0.68, y0 + 1.35), (0.4, y0 + 1.6),
           (0.22, y0 + 1.78), (0.17, y0 + 1.9)], 0, 0, BZ, SLATE, 28)
    y1 = y0 + 1.9
    cyl(0.3, 0.06, G(0, y1 + 0.03, BZ), PIERRE, 16)
    for k in range(8):  # les colonnettes du lanternon, et la cloche dedans
        a = k * math.pi / 4
        cyl(0.03, 0.55, G(math.cos(a) * 0.23, y1 + 0.33, BZ + math.sin(a) * 0.23), WHITE, 6)
    lathe([(0.02, y1 + 0.18), (0.12, y1 + 0.2), (0.1, y1 + 0.35), (0.05, y1 + 0.48), (0.02, y1 + 0.5)], 0, 0, BZ, GOLD, 12)
    cyl(0.32, 0.06, G(0, y1 + 0.63, BZ), PIERRE, 16)
    y2 = y1 + 0.66
    lathe([(0.3, y2), (0.34, y2 + 0.14), (0.26, y2 + 0.34), (0.1, y2 + 0.52), (0.04, y2 + 0.62)], 0, 0, BZ, SLATE_D, 20)
    cyl(0.022, 1.0, G(0, y2 + 1.05, BZ), METAL, 6)
    blob(0.09, G(0, y2 + 0.85, BZ), GOLD, sub=2)
    # la girouette : une flamme dorée et une flèche
    gbox((0.4, 0.2, 0.02), (0.2, y2 + 1.35, BZ), GOLD, 0.004)
    gbox((0.6, 0.025, 0.025), (0.05, y2 + 1.18, BZ), METAL, 0.003)


def mairie_toit():
    """Le toit (caché quand on entre) : corniche, ardoises, fronton, et le beffroi."""
    gbox((7.16, 0.12, 5.16), (0, MH + 0.06, -6.5), PIERRE, 0.04)
    base = MH + 0.12
    # le toit (repère centré sur la mairie)
    import kit as K
    objs_before = set(bpy.context.scene.objects)
    top = K.gable_roof(7.0, 5.0, base, 36, 0.3, BRICK, SLATE, SLATE_D, 0.25)
    for o in set(bpy.context.scene.objects) - objs_before:
        o.location.y += 6.5  # (Blender y = −z du jeu : la mairie est centrée en z = −6,5)
    # le fronton triangulaire de pierre sur la façade, son œil-de-bœuf
    v = [(-1.15, -0.18, 0), (1.15, -0.18, 0), (0, -0.18, 0.8), (-1.15, 0.18, 0), (1.15, 0.18, 0), (0, 0.18, 0.8)]
    f = [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)]
    mesh("fronton", v, f, PIERRE, G(0, base + 0.01, -3.9), bevel=0.02)
    cyl(0.2, 0.04, G(0, base + 0.3, -3.9 + 0.2), STONE, 20, rot=(math.pi / 2, 0, 0))
    cyl(0.15, 0.05, G(0, base + 0.3, -3.9 + 0.205), WINDOW, 20, rot=(math.pi / 2, 0, 0))
    role("beffroi")  # (une pièce à part, plantée dans le toit : le jeu la déclare encastrée)
    beffroi()
    role("corps")


def jardiniere_mairie():
    """Une jardinière fleurie de l'entrée (repère local)."""
    gbox((0.8, 0.35, 0.35), (0, 0.175, 0), WOOD, 0.05)
    gbox((0.72, 0.04, 0.27), (0, 0.33, 0), "6b4a33", 0.01)
    for i in range(5):
        blob(0.09, G(-0.3 + i * 0.15, 0.38, (i % 2) * 0.06 - 0.03), [RED, YELLOW, "f4b8c8"][i % 3], sub=1)
    for i in range(4):
        blob(0.1, G(-0.24 + i * 0.16, 0.36, -0.06 + (i % 2) * 0.12), LEAVES[i % 3], (1, 1, 0.7), sub=1)


# ------------------------------------------------------------------ la salle des fêtes (repère local : son centre)

def salle_des_fetes():
    """Un préau ouvert vers la route (−z) : murets de pierre au fond et sur les côtés, poteaux ronds, la poutre du
    fronton (« SALLE DES FÊTES » : posé par le jeu, côté route), des lampions."""
    gbox((4.2, 0.04, 2.8), (0, 0.02, 0), STONE, 0.01)
    for (size, pos) in [((4.2, 1.1, 0.16), (0, 0.55, 1.4)), ((0.16, 1.1, 2.8), (-2.1, 0.55, 0)), ((0.16, 1.1, 2.8), (2.1, 0.55, 0))]:
        gbox(size, pos, WALL, 0.03)
        gbox((size[0] + 0.06, 0.08, size[2] + 0.06), (pos[0], 1.14, pos[2]), STONE, 0.02)  # la couvertine
    for x in (-2.0, 2.0):
        cyl(0.1, 2.5, G(x, 1.25, -1.35), WOOD_D, 12, r2=0.08)
        cyl(0.13, 0.12, G(x, 0.06, -1.35), STONE, 12)
    for x in (-2.1, 2.1):  # les poteaux du fond, et les deux poutres qui relient
        cyl(0.08, 2.5, G(x, 1.25, 1.35), WOOD_D, 10)
        gbox((0.1, 0.12, 2.9), (x, 2.5, 0), WOOD_D, 0.02)
    gbox((4.3, 0.36, 0.08), (0, 2.55, -1.35), WOOD_D, 0.02)  # le fronton (le texte : devant, côté −z)
    gbox((4.3, 0.12, 0.1), (0, 2.5, 1.35), WOOD_D, 0.02)
    for k in range(9):  # les lampions, d'un poteau à l'autre
        x = -1.8 + k * 0.45
        blob(0.08, G(x, 2.22 - 0.12 * math.sin(k / 8 * math.pi), -1.35), [RED, YELLOW, BLUE, "f4b8c8"][k % 4], (1, 1, 1.3), sub=1)


# ------------------------------------------------------------------ la cabane de l'agent (repère local : son centre)

def cabane():
    """La cabane de TP Dubéton : murs clairs, bandeau bleu, petit toit de tuiles, porte, fenêtre, le panneau de
    l'entreprise (le texte : posé par le jeu), un tas de sable et des palettes."""
    gbox((2.6, 2.1, 1.3), (0, 1.05, 0), "ece6da", 0.04)
    gbox((2.62, 0.18, 1.32), (0, 1.9, 0), BLUE, 0.02)
    import kit as K
    before = set(bpy.context.scene.objects)
    K.gable_roof(2.6, 1.3, 2.0, 30, 0.2, "ece6da", ROOF, ROOF_D, 0.15)
    gbox((0.5, 0.45, 0.04), (0.8, 1.3, 0.67), WINDOW, 0.01)
    gbox((0.6, 0.55, 0.03), (0.8, 1.3, 0.655), WOOD_D, 0.01)
    gbox((COTES["DOOR_WIDTH"], COTES["DOOR_HEIGHT"], 0.05), (-0.8, COTES["DOOR_HEIGHT"] / 2, 0.665), "6d5f4d", 0.02)  # la porte
    gbox((1.3, 0.3, 0.02), (0.55, 1.75, 0.665), BLUE, 0.005)  # le panneau, au-dessus de la fenêtre (texte devant, à z + 0,68)
    bpy.ops.mesh.primitive_cone_add(radius1=0.7, radius2=0.1, depth=0.6, vertices=10, location=G(2.3, 0.3, 0.2))  # le sable
    K._finish(bpy.context.object, "d9c08a", 0.05)
    for k in range(2):  # deux palettes
        gbox((0.9, 0.15, 0.9), (2.0, 0.08 + k * 0.16, 1.8), "b98856", 0.01, rot_y=0.2 * k)
        for j in range(4):
            gbox((0.9, 0.02, 0.12), (2.0, 0.16 + k * 0.16, 1.8 - 0.36 + j * 0.24), "a87848", 0.003, rot_y=0.2 * k)


run({"eglise_murs": eglise_murs, "eglise_toit": eglise_toit, "boulangerie_murs": boulangerie_murs,
     "boulangerie_toit": boulangerie_toit, "cafe_murs": cafe_murs, "cafe_toit": cafe_toit, "clocher": clocher,
     "mairie_murs": mairie_murs, "mairie_facade": mairie_facade, "mairie_toit": mairie_toit,
     "jardiniere_mairie": jardiniere_mairie, "salle_des_fetes": salle_des_fetes, "cabane": cabane})
