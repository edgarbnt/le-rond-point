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
    gbox((W + T + 0.12, 0.12, D + T + 0.12), (0, H + 0.06, 0), SILL, 0.03)  # la corniche de pierre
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


# ------------------------------------------------------------------ la langue du Nord (ticket #318)
# Les bâtiments parlent comme les maisons (tools/kit/maisons.py) : brique à joints clairs, soubassement de pierre bleue,
# pierre blanche des encadrements, menuiseries peintes, fenêtres à guillotine et brise-bise, ardoise ou tuile, zinc.
from maisons import sash, anchor, BLUESTONE, SILL, FRAME, GLASS, ZINC, IRON, BRASS, LACE

STONE_W = "ddd2bd:pierre"  # la pierre blanche des encadrements
TUILE, TUILE_D = "b4603f:tuile", "a35537:tuile"
ARDOISE, ARDOISE_D = "4f5a66:ardoise", "434d58:ardoise"


def gsash(gx, gy, gz, facing, **kw):
    """Une fenêtre à guillotine (maisons.sash) en coordonnées du jeu : (gx, gz) sur la face du mur, gy le centre."""
    sash(gx, -gz, gy, {"+z": -1, "-z": 1, "+x": "x+", "-x": "x-"}[facing], **kw)


def inner_plaster(W, D, H, door_w):
    """L'enduit clair de l'intérieur (vu dans la vue en coupe) : une fine plaque contre chaque mur."""
    e, k = 0.02, T / 2 + 0.01 - 0.004
    hw, hd, inner = W / 2, D / 2, H - 0.02
    gbox((W - T, inner, e), (0, inner / 2, -hd + k), WALL_IN, 0.004)
    for s in (-1, 1):
        gbox((e, inner, D - T), (s * (hw - k), inner / 2, 0), WALL_IN, 0.004)
        seg = (hw - T / 2) - door_w / 2
        gbox((seg, inner, e), (s * (door_w / 2 + seg / 2), inner / 2, hd - k), WALL_IN, 0.004)


def brick_chains(W, D, H, color, z0=0.5):
    """Les chaînes d'angle en brique d'un mur enduit (une harpe : longue, courte)."""
    hw, hd = W / 2 + T / 2, D / 2 + T / 2
    for sx in (-1, 1):
        for sz in (-1, 1):
            for k in range(int((H - z0 - 0.1) / 0.3)):
                a = k % 2 == 0
                gbox((0.32 if a else 0.18, 0.2, 0.18 if a else 0.32),
                     (sx * (hw - (0.14 if a else 0.07) + 0.015), z0 + 0.1 + k * 0.3, sz * (hd - (0.07 if a else 0.14) + 0.015)), color, 0.015)


def gutters(W, D, H, pitch, over=0.3):
    """Les gouttières de zinc au bas des deux pans (toit de `roof_over`, faîtage selon x) et deux descentes (devant à
    droite, derrière à gauche), leurs colliers, leurs dauphins."""
    before = set(bpy.context.scene.objects)
    t = math.tan(math.radians(pitch))
    zz = H + 0.12 - over * t - 0.05
    for s in (-1, 1):  # s = 1 : la façade (+z)
        gz = s * ((D + T) / 2 + over - 0.02)
        cyl(0.065, W + T + 0.5, G(0, zz, gz), ZINC, 14, rot=(0, math.pi / 2, 0), bevel=0)
        px = s * (W / 2 - 0.05)
        wz = s * (D / 2 + T / 2 + 0.05)
        cyl(0.04, abs(gz - wz) + 0.12, G(px, zz - 0.15, (gz + wz) / 2), ZINC, 12, rot=(math.pi / 2 + s * 0.55, 0, 0), bevel=0)
        cyl(0.04, zz - 0.3, G(px, (zz - 0.3) / 2 + 0.06, wz), ZINC, 12, bevel=0)
        for k in range(int(zz / 0.85)):
            gbox((0.1, 0.03, 0.05), (px, 0.6 + k * 0.85, wz - s * 0.03), IRON, 0.005)
        gbox((0.1, 0.05, 0.22), (px, 0.07, wz + s * 0.08), ZINC, 0.01)
    for o in set(bpy.context.scene.objects) - before:  # une pièce à part, hors du contrôle du décor (Models : « detail »)
        o["role"] = "detail"


def lancet(gx, gy, gz, facing, w=0.5, h=1.4, frame=STONE_W):
    """Une fenêtre haute en arc brisé (l'église) : encadrement de pierre en saillie, vitrail au plomb, appui."""
    rz = {"+z": 0.0, "-z": math.pi, "+x": math.pi / 2, "-x": -math.pi / 2}[facing]
    # (le repère : la fenêtre regarde +z dans le jeu, puis tournée)
    nx, nz = math.sin(rz), math.cos(rz)
    def P(dx, dy, out):
        return G(gx + dx * nz + out * nx, gy + dy, gz - dx * nx + out * nz)
    rot = (math.pi / 2, 0, rz)
    straight = h - w / 2
    gbox((w + 0.24, straight, 0.08), (0, 0, 0), frame, 0.015)  # (placé ci-dessous : un objet par morceau)
    o = bpy.context.object
    o.location = P(0, -h / 2 + straight / 2, 0.03)
    o.rotation_euler = (0, 0, rz)
    half_disc(w / 2 + 0.12, 0.08, P(0, -h / 2 + straight, 0.03), frame).rotation_euler = (0, 0, rz)
    gbox((w - 0.012, straight, 0.04), (0, 0, 0), GLASS, 0.0)  # (ses bords dans l'arc et la pierre, pas contre : #387)
    o = bpy.context.object
    o.location = P(0, -h / 2 + straight / 2 + 0.006, 0.06)
    o.rotation_euler = (0, 0, rz)
    half_disc(w / 2, 0.04, P(0, -h / 2 + straight - 0.004, 0.06), GLASS).rotation_euler = (0, 0, rz)
    for k in range(int(h / 0.22)):  # les plombs : un losange de traverses
        y = -h / 2 + 0.15 + k * 0.22
        if y > h / 2 - w / 2:
            break
        box((w - 0.04, 0.014, 0.014), P(0, y, 0.085), IRON, 0.0, rot=(0, 0, rz))
    box((0.02, 0.014, h - 0.1), P(0, -0.05, 0.085), IRON, 0.0, rot=(0, 0, rz))
    box((w + 0.3, 0.16, 0.08), P(0, -h / 2 - 0.04, 0.08), frame, 0.015, rot=(0, 0, rz))


def shopfront(W, H, hd, wood, glass_xs, glass_w, glass_y0, glass_y1, door_w):
    """La devanture de bois peint d'un commerce du Nord : soubassement à panneaux, pilastres, vitrines à petits bois,
    corniche sous l'enseigne (l'enseigne : le toit du modèle et le jeu, devant)."""
    face = hd
    top = H - 0.5
    for x in (-(W / 2 + T / 2 - 0.06), W / 2 + T / 2 - 0.06, -(door_w / 2 + 0.16), door_w / 2 + 0.16):  # les pilastres
        gbox((0.18, top, 0.08), (x, top / 2, face + 0.04), wood, 0.012)
        gbox((0.24, 0.12, 0.12), (x, 0.06, face + 0.06), wood, 0.012)
        gbox((0.24, 0.1, 0.12), (x, top - 0.05, face + 0.06), wood, 0.012)
    gbox((W + T + 0.1, 0.12, 0.16), (0, top + 0.04, face + 0.08), wood, 0.015)  # la corniche
    for gx in glass_xs:
        gbox((glass_w + 0.08, glass_y0, 0.06), (gx, glass_y0 / 2, face + 0.03), wood, 0.012)  # le soubassement
        for k in (-1, 1):
            gbox((glass_w * 0.38, glass_y0 * 0.6, 0.02), (gx + k * glass_w * 0.23, glass_y0 / 2, face + 0.065), wood, 0.012)
        gbox((glass_w + 0.14, 0.08, 0.16), (gx, glass_y0 + 0.02, face + 0.08), BLUESTONE, 0.015)  # l'appui
        hh = glass_y1 - glass_y0
        gbox((glass_w - 0.012, hh - 0.012, 0.03), (gx, glass_y0 + hh / 2, face + 0.01), GLASS, 0.0)  # (#387)
        for k in (-1, 1):
            gbox((0.06, hh, 0.07), (gx + k * glass_w / 2, glass_y0 + hh / 2, face + 0.035), wood, 0.008)
        gbox((glass_w, 0.06, 0.07), (gx, glass_y1, face + 0.035), wood, 0.008)
        gbox((glass_w, 0.05, 0.05), (gx, glass_y1 - 0.25, face + 0.03), wood, 0.006)  # l'imposte
        for k in (-1, 0, 1):
            gbox((0.025, 0.24, 0.04), (gx + k * glass_w / 4, glass_y1 - 0.12, face + 0.03), wood, 0.004)
        gbox((0.035, hh - 0.25, 0.045), (gx, glass_y0 + (hh - 0.25) / 2, face + 0.03), wood, 0.005)


# ------------------------------------------------------------------ l'église

E = (5.5, 7.5, 3.4)
BRICK_E = "9a4e38:brique"
BRICK_E2 = "8a4532:brique"


def eglise_murs():
    W, D, H = E
    dw, dh = COTES["DOUBLE_DOOR_WIDTH"], COTES["DOOR_HEIGHT"]
    walls_ring(W, D, H, dw, BRICK_E)
    inner_plaster(W, D, H, dw)
    plinth_ring(W, D, dw, 0.45, BLUESTONE)
    corners(W, D, H, STONE_W)
    door_frame(D / 2, dw, H, STONE_W)
    hw, hd = W / 2 + T / 2, D / 2 + T / 2
    for s in (-1, 1):  # les contreforts de brique, leurs larmiers et leurs glacis de pierre ; entre eux, les lancettes
        for z in (-3.0, -1.0, 1.0, 3.0):
            gbox((0.3, H - 0.55, 0.42), (s * (hw + 0.15), (H - 0.55) / 2, z), BRICK_E2, 0.03)
            gbox((0.36, 0.08, 0.48), (s * (hw + 0.17), 1.25, z), STONE_W, 0.02)
            gbox((0.34, 0.12, 0.46), (s * (hw + 0.14), H - 0.5, z), STONE_W, 0.03, rot_y=0)
        for z in (-2.0, 0.0, 2.0):
            lancet(s * hw, 1.95, z, "+x" if s > 0 else "-x")
    for x in (-1.6, 1.6):
        lancet(x, 2.0, -hd, "-z")
    for x in (-1.85, 1.85):
        lancet(x, 1.95, hd, "+z", 0.44, 1.2)
    # le portail : l'archivolte de pierre et son tympan, au-dessus des battants
    half_disc(dw / 2 + 0.2, 0.1, G(0, dh, hd + 0.05), STONE_W)
    half_disc(dw / 2 + 0.06, 0.06, G(0, dh, hd + 0.08), "c9bfa8:pierre")
    gbox((dw + 0.5, 0.1, 0.14), (0, dh - 0.02, hd + 0.07), STONE_W, 0.02)
    for s in (-1, 1):  # les colonnettes du portail
        cyl(0.07, dh - 0.1, G(s * (dw / 2 + 0.14), (dh - 0.1) / 2, hd + 0.1), STONE_W, 12, bevel=0.01)
        gbox((0.2, 0.08, 0.2), (s * (dw / 2 + 0.14), dh - 0.08, hd + 0.1), STONE_W, 0.01)
    # les deux battants de chêne, ouverts (on entre), leurs pentures de fer
    for s in (-1, 1):
        lz = D / 2 + T / 2 + dw / 4 - 0.02
        gbox((0.08, dh, dw / 2), (s * (dw / 2 - 0.04), dh / 2, lz), "5e3d27:bois", 0.02)
        for y in (0.4, dh - 0.4):
            gbox((0.1, 0.06, dw / 2 - 0.1), (s * (dw / 2 - 0.04), y, lz), IRON, 0.005)
    st = COTES["STEP"]  # le parvis : une marche de pierre bleue
    role("parvis")  # (une pièce à part : avec la moitié droite de la façade, son enveloppe couvrait le chemin)
    gbox((dw + 1.0, st, 0.7), (0, st / 2, hd + 0.35), BLUESTONE, 0.03)
    role("corps")


def eglise_toit():
    W, D, H = E
    top = roof_over(W, D, H, ARDOISE, ARDOISE_D, 48, BRICK_E, along_z=True)
    hd = D / 2 + T / 2
    gbox((COTES["DOUBLE_DOOR_WIDTH"] + 0.32, 0.3, 0.14), (0, H - 0.3, hd + 0.07), STONE_W, 0.03)  # le linteau
    cyl(0.6, 0.1, G(0, H + 1.05, hd + 0.02), STONE_W, 32, rot=(math.pi / 2, 0, 0))  # la rosace, dans le pignon
    cyl(0.5, 0.1, G(0, H + 1.05, hd + 0.04), GLASS, 32, rot=(math.pi / 2, 0, 0))  # (son dos dans le mur : #387)
    for k in range(6):  # les rayons de la rosace
        box((0.04, 0.05, 0.98), G(0, H + 1.05, hd + 0.1), STONE_W, 0.005, rot=(0, k * math.pi / 6, 0))
    cyl(0.12, 0.08, G(0, H + 1.05, hd + 0.11), STONE_W, 16, rot=(math.pi / 2, 0, 0))
    gbox((W + T + 0.2, 0.1, 0.12), (0, H + 0.17, hd + 0.03), STONE_W, 0.02)
    cyl(0.035, 0.7, G(0, top + 0.35, hd + 0.1), IRON, 8)  # la croix de fer, au sommet du pignon
    gbox((0.32, 0.05, 0.05), (0, top + 0.5, hd + 0.1), IRON, 0.01)
    gbox((0.4, 0.3, 0.4), (0, top - 0.05, hd + 0.05), STONE_W, 0.03)  # (son socle)


# ------------------------------------------------------------------ la boulangerie

B = (5.0, 4.0, 2.6)
BRICK_B = "a65a3e:brique"
SHOP_B = "6e2b2a:bois"  # la devanture bordeaux


CRUST = "c98a3c"  # la croûte dorée
CRUST_D = "a8672a"  # la miche bien cuite
CRUST_L = "dfae5e"  # le croissant


def bread_window(cx, z, side):
    """(ticket #318) Une vitrine de boulangerie qui se lit de la rue : la tablette, une corbeille d'osier où les
    baguettes se tiennent de biais, deux miches rondes grignées, une rangée de croissants."""
    y = -z  # (Blender : la profondeur)
    gbox((1.1, 0.03, 0.05), (cx, 0.66, z - 0.005), "c9a77a:bois", 0.008)  # la tablette
    bx = cx - side * 0.26
    gbox((0.34, 0.2, 0.05), (bx, 0.78, z), "a87a44:tissu", 0.03)  # la corbeille d'osier
    gbox((0.36, 0.025, 0.055), (bx, 0.885, z), "8a6236:tissu", 0.01)  # son bord tressé
    for k, a in enumerate((-0.16, -0.05, 0.06, 0.17)):  # les baguettes, un peu de biais dans la corbeille
        L = 0.5 - k % 2 * 0.04
        x = bx - 0.1 + k * 0.066 + math.sin(a) * L / 2
        zc = 0.8 + math.cos(a) * L / 2
        cyl(0.03, L, (x, y - 0.01, zc), CRUST, 12, rot=(0, a, 0), bevel=0, r2=0.022)
        for g in (-1, 0, 1):  # les grignes : trois entailles claires, à plat sur la croûte
            t = g * 0.14
            box((0.016, 0.004, 0.05), (x + math.sin(a) * t, y - 0.03, zc + math.cos(a) * t), CRUST_L, 0.0, rot=(0, a + 0.45, 0))
    mx = cx + side * 0.18
    for k in range(2):  # deux miches rondes, la grigne en croix
        px = mx + (k - 0.5) * 0.26
        blob(0.11, (px, y, 0.75), CRUST_D, (1.0, 0.42, 0.62), sub=3)
        box((0.13, 0.01, 0.012), (px, y - 0.047, 0.79), CRUST_L, 0.0, rot=(0, 0.6, 0))
        box((0.13, 0.01, 0.012), (px, y - 0.047, 0.79), CRUST_L, 0.0, rot=(0, -0.6, 0))
    for k in range(4):  # les croissants, sur le devant de la tablette
        px = cx - 0.42 + k * 0.28 + side * 0.02
        for j in (-1, 0, 1):
            blob(0.03 - abs(j) * 0.006, (px + j * 0.032, y - 0.03, 0.695 - abs(j) * 0.008), CRUST_L, (1.2, 0.8, 0.8), sub=2)


def boulangerie_murs():
    W, D, H = B
    dw = COTES["DOOR_WIDTH"]
    walls_ring(W, D, H, dw, BRICK_B)
    inner_plaster(W, D, H, dw)
    plinth_ring(W, D, dw, 0.4, BLUESTONE)
    door_frame(D / 2, dw, H, SHOP_B)
    hd = D / 2 + T / 2
    shopfront(W, H, hd, SHOP_B, (-1.5, 1.5), 1.25, 0.55, 1.85, dw)
    for s in (-1, 1):  # la vitrine (devant la vitre, entre les montants : on la voit de la rue)
        bread_window(s * 1.5, hd + 0.04, s)
    gbox((dw + 0.4, COTES["STEP"], 0.4), (0, COTES["STEP"] / 2, hd + 0.2), BLUESTONE, 0.03)
    for s in (-1, 1):
        gsash(s * (W / 2 + T / 2), 1.35, 0, "+x" if s > 0 else "-x", w=0.62, h=1.0, lintel=STONE_W, shutter=SHUTTERS[2])
    for x in (-1.2, 1.2):
        gsash(x, 1.35, -hd, "-z", w=0.62, h=1.0, lintel=STONE_W)
    for x in (-(W / 2 + T / 2 - 0.25), W / 2 + T / 2 - 0.25):
        anchor(x, -hd, 2.0, -1)


def boulangerie_toit():
    W, D, H = B
    top = roof_over(W, D, H, TUILE, TUILE_D, 40, BRICK_B)
    gutters(W, D, H, 40)
    hd = D / 2 + T / 2
    gbox((0.6, 1.4, 0.48), (-W / 2 + 0.6, top - 0.2, -0.5), BRICK_B, 0.02)  # la cheminée du four, son couronnement
    gbox((0.72, 0.08, 0.6), (-W / 2 + 0.6, top + 0.52, -0.5), SILL, 0.02)
    for k in (-1, 1):
        cyl(0.075, 0.26, G(-W / 2 + 0.6 + k * 0.14, top + 0.69, -0.5), TUILE, 12, r2=0.06)
    role("enseigne")  # le linteau et le fond de l'enseigne : une pièce à part, devant le mur
    gbox((COTES["DOOR_WIDTH"] + 0.32, 0.45, 0.14), (0, H - 0.22, hd + 0.07), SHOP_B, 0.03)  # le linteau
    gbox((max(1.4, 11 * 0.16) + 0.1, 0.36, 0.06), (0, H - 0.22, hd + 0.15), SHOP_B, 0.02)  # le fond de l'enseigne
    gbox((max(1.4, 11 * 0.16) + 0.18, 0.04, 0.08), (0, H - 0.02, hd + 0.15), BRASS, 0.01)
    role("store")  # (une pièce à part : le contrôle du décor la voit comme une plaque)
    for s in (-1, 1):  # les stores bannes, rayés rouge et crème, accrochés au mur, leur lambrequin festonné
        for k in range(7):
            gbox((0.2, 0.05, 0.64), (s * 1.5 - 0.6 + k * 0.2, H - 0.62, hd + 0.323), "b8372d:tissu" if k % 2 == 0 else "f3ead8:tissu", 0.0)
        gbox((1.42, 0.08, 0.05), (s * 1.5, H - 0.68, hd + 0.64), "b8372d:tissu", 0.01)
        for k in range(7):
            cyl(0.07, 0.03, G(s * 1.5 - 0.6 + k * 0.2, H - 0.74, hd + 0.645), "b8372d:tissu" if k % 2 == 0 else "f3ead8:tissu",
                12, rot=(math.pi / 2, 0, 0), bevel=0)
    role("corps")


# ------------------------------------------------------------------ le café-tabac (un estaminet)

C = (5.5, 4.2, 2.6)
WALL_C = "ece2cc:enduit"
CHAIN_C = "a05038:brique"
SHOP_C = "2f5a42:bois"  # la devanture vert bouteille


def cafe_murs():
    W, D, H = C
    dw = COTES["DOOR_WIDTH"]
    walls_ring(W, D, H, dw, WALL_C)
    inner_plaster(W, D, H, dw)
    plinth_ring(W, D, dw, 0.4, "9a4e3a:brique")
    brick_chains(W, D, H, CHAIN_C)
    door_frame(D / 2, dw, H, SHOP_C)
    hd = D / 2 + T / 2
    shopfront(W, H, hd, SHOP_C, (-1.7, 1.7), 1.2, 0.78, 1.85, dw)
    for s in (-1, 1):  # les brise-bise du café, à mi-hauteur, sur leur tringle de laiton
        gbox((1.12, 0.42, 0.006), (s * 1.7, 0.78 + 0.25, hd + 0.03), LACE, 0.0)
        cyl(0.012, 1.18, G(s * 1.7, 1.24, hd + 0.04), BRASS, 8, rot=(0, math.pi / 2, 0), bevel=0)
        for k in range(6):
            cyl(0.04, 0.006, G(s * 1.7 - 0.47 + k * 0.188, 1.24, hd + 0.03), LACE, 10, rot=(math.pi / 2, 0, 0), bevel=0)
    gbox((dw + 0.4, COTES["STEP"], 0.4), (0, COTES["STEP"] / 2, hd + 0.2), BLUESTONE, 0.03)
    for s in (-1, 1):
        gsash(s * (W / 2 + T / 2), 1.35, 0, "+x" if s > 0 else "-x", w=0.62, h=1.0, lintel=CHAIN_C, shutter=SHUTTERS[1])
    gsash(0, 1.35, -hd, "-z", w=0.62, h=1.0, lintel=CHAIN_C)


def cafe_toit():
    W, D, H = C
    top = roof_over(W, D, H, TUILE, TUILE_D, 38, WALL_C)
    gutters(W, D, H, 38)
    hd = D / 2 + T / 2
    for s in (-1, 1):  # les souches de cheminée en brique, aux pignons
        gbox((0.5, 0.95, 0.42), (s * (W / 2 - 0.3), top - 0.05, 0), CHAIN_C, 0.02)
        gbox((0.62, 0.08, 0.54), (s * (W / 2 - 0.3), top + 0.46, 0), SILL, 0.02)
        cyl(0.07, 0.24, G(s * (W / 2 - 0.3), top + 0.62, 0), TUILE, 12, r2=0.06)
    role("enseigne")  # le linteau et le fond de l'enseigne : une pièce à part, devant le mur
    gbox((COTES["DOOR_WIDTH"] + 0.32, 0.45, 0.14), (0, H - 0.22, hd + 0.07), SHOP_C, 0.03)
    gbox((max(1.4, 12 * 0.16) + 0.1, 0.36, 0.06), (0, H - 0.22, hd + 0.15), SHOP_C, 0.02)
    gbox((max(1.4, 12 * 0.16) + 0.18, 0.04, 0.08), (0, H - 0.02, hd + 0.15), BRASS, 0.01)
    role("store")  # (une pièce à part : le contrôle du décor la voit comme une plaque)
    for k in range(11):  # le store, vert et crème, sur toute la façade, accroché au mur, son lambrequin
        c = "2f7a48:tissu" if k % 2 == 0 else "f1e6cf:tissu"
        gbox((0.46, 0.05, 0.74), (-2.3 + k * 0.46, H - 0.62, hd + 0.373), c, 0.0)
        cyl(0.11, 0.03, G(-2.3 + k * 0.46, H - 0.76, hd + 0.735), c, 14, rot=(math.pi / 2, 0, 0), bevel=0)
    gbox((5.1, 0.1, 0.05), (0, H - 0.7, hd + 0.73), "2f7a48:tissu", 0.01)
    role("corps")


# ------------------------------------------------------------------ le clocher (repère local : centre de la tour)

def clocher():
    """La tour de brique, ses chaînes et cordons de pierre, l'abat-son et l'horloge sur chaque face, la flèche
    d'ardoise octogonale et ses quatre lucarnes, la croix et le coq."""
    gbox((2.2, 7.0, 2.2), (0, 3.5, 0), BRICK_E, 0.05)
    gbox((2.36, 0.5, 2.36), (0, 0.25, 0), BLUESTONE, 0.03)
    for y in (3.0, 6.6):
        gbox((2.36, 0.16, 2.36), (0, y, 0), STONE_W, 0.03)
    gbox((2.42, 0.22, 2.42), (0, 6.95, 0), STONE_W, 0.03)  # la corniche
    for sx in (-1, 1):  # chaînes d'angle
        for sz in (-1, 1):
            for k in range(18):
                a = k % 2 == 0
                gbox((0.34 if a else 0.2, 0.25, 0.2 if a else 0.34), (sx * (1.1 - (0.15 if a else 0.08) + 0.03), 0.6 + k * 0.36, sz * (1.1 - (0.08 if a else 0.15) + 0.03)), STONE_W, 0.03)
    face = 1.1 + 0.004
    dw = COTES["DOOR_WIDTH"]
    from mathutils import Matrix
    for side in range(4):  # chaque face : l'abat-son en arc, ses lames, l'horloge ; la porte : devant seulement
        before = set(bpy.context.scene.objects)
        openings = [(4.75, 0.7, 0.75, "2a2622")]
        if side == 0:
            openings.append((0.0, dw, COTES["DOOR_HEIGHT"] - dw / 2, "5e3d27:bois"))
        for (y, w, h, c) in openings:
            gbox((w + 0.24, h + 0.12, 0.06), (0, y + (h + 0.12) / 2, face + 0.02), STONE_W, 0.02)
            cyl(w / 2 + 0.12, 0.06, G(0, y + h + 0.06, face + 0.02), STONE_W, 20, rot=(math.pi / 2, 0, 0))
            gbox((w, h, 0.06), (0, y + h / 2, face + 0.05), c, 0.02)
            cyl(w / 2, 0.06, G(0, y + h, face + 0.05), c, 20, rot=(math.pi / 2, 0, 0))
        for k in range(4):
            gbox((0.62, 0.05, 0.08), (0, 4.9 + k * 0.17, face + 0.09), "6d5f4d:bois", 0.005, rot_y=0)
        cyl(0.36, 0.07, G(0, 4.05, face + 0.04), STONE_W, 32, rot=(math.pi / 2, 0, 0))  # l'horloge
        cyl(0.3, 0.08, G(0, 4.05, face + 0.06), "f4efe2:lisse", 32, rot=(math.pi / 2, 0, 0))
        for h in range(12):
            a = h * math.pi / 6
            gbox((0.025, 0.05, 0.01), (math.sin(a) * 0.25, 4.05 + math.cos(a) * 0.25, face + 0.105), INK, 0.0)
        gbox((0.03, 0.2, 0.015), (0.02, 4.13, face + 0.11), IRON, 0.004)
        gbox((0.15, 0.03, 0.015), (0.06, 4.05, face + 0.115), IRON, 0.004)
        rot = Matrix.Rotation(side * math.pi / 2, 4, "Z")
        for o in set(bpy.context.scene.objects) - before:
            o.matrix_world = rot @ o.matrix_world
    bpy.ops.mesh.primitive_cone_add(radius1=1.62, radius2=0.04, depth=3.2, vertices=8, location=G(0, 7.06 + 1.6, 0), rotation=(0, 0, math.pi / 8))
    from kit import _finish
    _finish(bpy.context.object, ARDOISE, 0.0)
    for side in range(4):  # les quatre lucarnes de la flèche
        a = side * math.pi / 2
        o = gbox((0.42, 0.55, 0.4), (math.sin(a) * 1.3, 7.55, math.cos(a) * 1.3), ARDOISE_D, 0.02)
        o.rotation_euler = (0, 0, a)
        o = gbox((0.26, 0.34, 0.03), (math.sin(a) * 1.515, 7.52, math.cos(a) * 1.515), "2a2622", 0.0)
        o.rotation_euler = (0, 0, a)
    cyl(0.03, 0.8, G(0, 10.65, 0), IRON, 6)  # la croix et le coq
    gbox((0.32, 0.04, 0.04), (0, 10.8, 0), IRON, 0.005)
    gbox((0.24, 0.15, 0.03), (0, 11.08, 0), "c9a24a", 0.01)
    cyl(0.07, 0.1, G(0, 10.25, 0), "c9a24a", 12)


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
    for sx, x in ((-1, MX0), (1, MX1)):  # (1 cm en saillie du mur, pas au ras de lui : #387, #399)
        for z in (MZ0, MZ1):
            for k in range(6):
                a = k % 2 == 0
                gbox((0.38 if a else 0.22, 0.25, 0.22 if a else 0.38), (x - sx * ((0.10 if a else 0.02)), 0.45 + k * 0.36, z + (0.04 if z == MZ1 else -0.04)), PIERRE, 0.03)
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
    v = [(-1.15, -0.18, 0), (1.15, -0.18, 0), (0, -0.18, 0.8), (-1.15, 0.17, 0), (1.15, 0.17, 0), (0, 0.17, 0.8)]  # (dos : pas au ras du pignon, #399)
    f = [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)]
    mesh("fronton", v, f, PIERRE, G(0, base + 0.01, -3.9), bevel=0.02)
    cyl(0.2, 0.04, G(0, base + 0.3, -3.9 + 0.2), STONE, 20, rot=(math.pi / 2, 0, 0))
    cyl(0.15, 0.05, G(0, base + 0.3, -3.9 + 0.21), WINDOW, 20, rot=(math.pi / 2, 0, 0))  # (son dos dans la pierre, pas au ras : #399)
    role("beffroi")  # (une pièce à part, plantée dans le toit : le jeu la déclare encastrée)
    beffroi()
    role("corps")


def jardiniere_mairie():
    """Une jardinière fleurie de l'entrée (repère local)."""
    gbox((0.8, 0.35, 0.35), (0, 0.175, 0), WOOD, 0.05)
    gbox((0.72, 0.04, 0.27), (0, 0.337, 0), "6b4a33", 0.01)  # la terre, 7 mm au-dessus du bord (#387 : sinon elle scintille)
    for i in range(5):
        blob(0.09, G(-0.3 + i * 0.15, 0.38, (i % 2) * 0.06 - 0.03), [RED, YELLOW, "f4b8c8"][i % 3], sub=1)
    for i in range(4):
        blob(0.1, G(-0.24 + i * 0.16, 0.36, -0.06 + (i % 2) * 0.12), LEAVES[i % 3], (1, 1, 0.7), sub=1)


# ------------------------------------------------------------------ la salle des fêtes (repère local : son centre)

def salle_des_fetes():
    """Un préau ouvert vers la route (−z) : murets de brique au fond et sur les côtés, couvertine de pierre bleue,
    poteaux de chêne sur dés de pierre, sol pavé, la poutre du fronton (« SALLE DES FÊTES » : posé par le jeu, côté
    route), des lampions."""
    gbox((4.2, 0.04, 2.8), (0, 0.02, 0), "b8ad9a:pave", 0.01)
    for (size, pos) in [((4.2, 1.1, 0.16), (0, 0.55, 1.4)), ((0.16, 1.1, 2.8), (-2.1, 0.55, 0)), ((0.16, 1.1, 2.8), (2.1, 0.55, 0))]:
        gbox(size, pos, "a65a3e:brique", 0.03)
        gbox((size[0] + 0.08, 0.08, size[2] + 0.08), (pos[0], 1.14, pos[2]), BLUESTONE, 0.02)  # la couvertine
    for x in (-2.0, 2.0):
        cyl(0.1, 2.5, G(x, 1.25, -1.35), "6e4a32:bois", 12, r2=0.08)
        gbox((0.28, 0.14, 0.28), (x, 0.07, -1.35), BLUESTONE, 0.02)
    for x in (-2.1, 2.1):  # les poteaux du fond, et les deux poutres qui relient
        cyl(0.08, 2.5, G(x, 1.25, 1.35), "6e4a32:bois", 10)
        gbox((0.1, 0.12, 2.9), (x, 2.5, 0), "6e4a32:bois", 0.02)
    gbox((4.3, 0.36, 0.08), (0, 2.55, -1.35), "2f4f6a:bois", 0.02)  # le fronton peint (le texte : devant, côté −z)
    gbox((4.36, 0.04, 0.1), (0, 2.75, -1.35), BRASS, 0.01)
    gbox((4.3, 0.12, 0.1), (0, 2.5, 1.35), "6e4a32:bois", 0.02)
    for x in (-2.0, 2.0):  # les jambes de force
        o = gbox((0.07, 0.6, 0.07), (x, 2.15, -1.1), "6e4a32:bois", 0.01)
        o.rotation_euler = (math.radians(-40), 0, 0)
    cyl(0.006, 4.0, G(0, 2.3, -1.35), IRON, 4, rot=(0, math.pi / 2, 0), bevel=0)  # le fil des lampions
    for k in range(9):  # les lampions, d'un poteau à l'autre
        x = -1.8 + k * 0.45
        y = 2.22 - 0.12 * math.sin(k / 8 * math.pi)
        blob(0.08, G(x, y, -1.35), [RED + ":tissu", YELLOW + ":tissu", BLUE + ":tissu", "f4b8c8:tissu"][k % 4], (1, 1, 1.3), sub=2)


# ------------------------------------------------------------------ la cabane de l'agent (repère local : son centre)

def cabane():
    """La cabane de TP Dubéton : bardage de planches peint, bandeau bleu, petit toit de tuiles, porte, fenêtre, le
    panneau de l'entreprise (le texte : posé par le jeu), un tas de sable et des palettes."""
    gbox((2.6, 2.1, 1.3), (0, 1.05, 0), "d9d2c2:bois", 0.03)
    for k in range(12):  # les planches du bardage, sur la façade et le dos
        x = -1.19 + k * 0.217
        for s in (-1, 1):
            gbox((0.02, 1.6, 0.02), (x, 0.95, s * 0.655), "c9c1ae:bois", 0.0)
    gbox((2.66, 0.18, 1.36), (0, 1.9, 0), BLUE + ":lisse", 0.02)
    gbox((2.68, 0.15, 1.38), (0, 0.075, 0), "8c8f8f:pierre", 0.02)
    import kit as K
    K.gable_roof(2.6, 1.3, 2.0, 30, 0.2, "d9d2c2:bois", TUILE, TUILE_D, 0.15)
    gbox((0.5, 0.45, 0.04), (0.8, 1.3, 0.67), GLASS, 0.01)
    gbox((0.6, 0.55, 0.03), (0.8, 1.3, 0.655), "f3efe6:bois", 0.01)
    gbox((0.04, 0.45, 0.05), (0.8, 1.3, 0.685), "f3efe6:bois", 0.005)
    gbox((0.66, 0.06, 0.12), (0.8, 1.0, 0.7), SILL, 0.01)
    gbox((COTES["DOOR_WIDTH"], COTES["DOOR_HEIGHT"], 0.05), (-0.8, COTES["DOOR_HEIGHT"] / 2, 0.665), "4f5f6a:bois", 0.02)  # la porte
    cyl(0.025, 0.05, G(-0.8 + 0.36, 1.0, 0.7), BRASS, 8, rot=(math.pi / 2, 0, 0))
    gbox((1.3, 0.3, 0.02), (0.55, 1.75, 0.665), BLUE + ":lisse", 0.005)  # le panneau (texte devant, à z + 0,68)
    bpy.ops.mesh.primitive_cone_add(radius1=0.7, radius2=0.1, depth=0.6, vertices=16, location=G(2.3, 0.3, 0.2))  # le sable
    K._finish(bpy.context.object, "d9c08a:terre", 0.05)
    for k in range(2):  # deux palettes
        gbox((0.9, 0.15, 0.9), (2.0, 0.08 + k * 0.16, 1.8), "b98856:bois", 0.01, rot_y=0.2 * k)
        for j in range(4):
            gbox((0.9, 0.02, 0.12), (2.0, 0.16 + k * 0.16, 1.8 - 0.36 + j * 0.24), "a87848:bois", 0.003, rot_y=0.2 * k)


run({"eglise_murs": eglise_murs, "eglise_toit": eglise_toit, "boulangerie_murs": boulangerie_murs,
     "boulangerie_toit": boulangerie_toit, "cafe_murs": cafe_murs, "cafe_toit": cafe_toit, "clocher": clocher,
     "mairie_murs": mairie_murs, "mairie_facade": mairie_facade, "mairie_toit": mairie_toit,
     "jardiniere_mairie": jardiniere_mairie, "salle_des_fetes": salle_des_fetes, "cabane": cabane})
