"""Le kit Blender (ticket #214) : la bibliothèque commune des modèles du jeu.

Chaque script de famille (maisons.py, nature.py…) construit ses objets avec ces outils, puis `export(nom)` écrit
assets/modeles/<nom>.glb. Règles :
- couleurs de la palette du jeu (scripts/core/palette.gd) : chaque matériau s'appelle « c_<hex> », le jeu le remplace
  par la matière peinte de cette couleur ;
- à l'échelle des personnages : les cotes viennent de scripts/core/proportions.gd (COTES["TABLE_TOP"]…, ticket #312) ; le sol est à z = 0 ; l'avant de l'objet regarde -y (Blender), soit +z dans le
  jeu ;
- les pièces sont fusionnées par « rôle » : « corps » (tout ce qui est fixe), « feuillage_0/1/2 » (recoloré selon la
  saison, nuance gardée), « branches » (arbres nus, cachées par défaut), « accent » (fleurs et fruits de saison).
Rien n'est retouché à la main : tout se régénère (tools/godot.sh kit).
"""
import bpy, bmesh, math, os, sys
from mathutils import Vector

OUT = os.environ.get("KIT_OUT", os.path.join(os.path.dirname(__file__), "..", "..", "assets", "modeles"))


def _proportions():
	"""La table des cotes du jeu (scripts/core/proportions.gd), relue telle quelle : « const NOM := nombre »."""
	import re
	path = os.path.join(os.path.dirname(__file__), "..", "..", "scripts", "core", "proportions.gd")
	out = {}
	for line in open(path, encoding="utf-8"):
		m = re.match(r"const (\w+) := (-?[0-9.]+)", line)
		if m:
			out[m.group(1)] = float(m.group(2))
	return out


COTES = _proportions()  # COTES["TABLE_TOP"], COTES["SEAT"], COTES["DOOR_HEIGHT"]…

# la palette du jeu (scripts/core/palette.gd)
WALL = "efe2c8"; WALL_IN = "f5ead4"; STONE = "d8ccb5"; STONE_D = "c2b59c"; ROOF = "c8553d"; ROOF_D = "b84a35"
WOOD = "9c6b45"; WOOD_D = "7a5236"; WINDOW = "4a5b78"; METAL = "3a3f4a"; WHITE = "f7f5ef"; PAPER = "fbf8f0"
BLUE = "2d55a5"; RED = "d8453a"; ORANGE = "f08a24"; YELLOW = "f2c230"; TRUNK = "8c6a4a"; INK = "2a2118"
ROAD = "a79e90"; GROUND = "9cc27e"
LEAVES = ["6fb36a", "8fc56f", "58a07a"]
SHUTTERS = ["4a6f8f", "4f8a5f", "b84a35", "6d5f4d"]
FLOWERS = [RED, YELLOW, "f4b8c8", WHITE]

_role = "corps"


def reset():
    global _solids
    _solids = 0
    bpy.ops.wm.read_factory_settings(use_empty=True)


def role(name):
    """Les pièces qui suivent ont ce rôle (jusqu'au prochain appel)."""
    global _role
    _role = name


def mat(hexc):
    """« rrggbb », ou « rrggbb:brique » : la couleur et la matière de la nouvelle image (`Matters`, ticket #316 : brique,
    ardoise, tuile, pave…) ; le jeu lit « c_rrggbb_brique »."""
    hexc, _, kind = hexc.partition(":")
    name = "c_" + hexc + ("_" + kind if kind else "")
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name)
        try:
            r, g, b = (int(hexc[i:i + 2], 16) / 255.0 for i in (0, 2, 4))
        except ValueError:  # « teinte » : la couleur est donnée par le jeu (un véhicule, ses variantes)
            r, g, b = 0.6, 0.6, 0.6
        m.diffuse_color = (r, g, b, 1)
    return m


def _finish(o, color, bevel, segments=2):
    o.data.materials.append(mat(color))
    if bevel > 0:
        md = o.modifiers.new("b", "BEVEL")
        md.width = bevel
        md.segments = segments
        md.limit_method = "ANGLE"
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.modifier_apply(modifier="b")
    for p in o.data.polygons:
        p.use_smooth = False
    o["role"] = _role
    return o


def box(size, loc, color, bevel=0.02, rot=(0, 0, 0), segments=2):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = bpy.context.object
    o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    return _finish(o, color, min(bevel, min(size) * 0.45) if bevel > 0 else 0, segments)


_solids = 0


def solid(size, loc):
    """Un obstacle (pavé droit, sans rotation) : ce qui dépasse du corps d'un modèle et qu'on ne traverse pas (un banc,
    un appentis, des pots). Exporté en boîte invisible « solide_N » ; le jeu en fait une collision (`Models`) que voient
    les joueurs, les objets et la grille des chemins. (Bernard attendait debout dans le banc de sa maison, #318.)"""
    global _solids
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    o = bpy.context.object
    o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    o["role"] = "solide_%d" % _solids
    _solids += 1
    return o


def cyl(r, depth, loc, color, verts=16, rot=(0, 0, 0), bevel=0.01, r2=None):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=depth, vertices=verts, location=loc, rotation=rot)
    else:
        bpy.ops.mesh.primitive_cone_add(radius1=r, radius2=r2, depth=depth, vertices=verts, location=loc, rotation=rot)
    return _finish(bpy.context.object, color, bevel)


def blob(r, loc, color, scale=(1, 1, 1), sub=2):
    bpy.ops.mesh.primitive_ico_sphere_add(radius=r, subdivisions=sub, location=loc)
    o = bpy.context.object
    o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    return _finish(o, color, 0)


def mesh(name, verts, faces, color, loc=(0, 0, 0), rot=(0, 0, 0), bevel=0.0):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    o.location = loc
    o.rotation_euler = rot
    return _finish(o, color, bevel)


def prism_y(w, h, d, loc, color):
    """Un pignon : triangle de base `w` (axe x), de hauteur `h` (axe z), épais de `d` (axe y)."""
    v = [(-w / 2, -d / 2, 0), (w / 2, -d / 2, 0), (0, -d / 2, h), (-w / 2, d / 2, 0), (w / 2, d / 2, 0), (0, d / 2, h)]
    f = [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)]
    return mesh("pignon", v, f, color, loc, bevel=0.015)


SPLIT_SIDES = False  # bâtiments : le « corps » est fusionné par côté (le contrôle du décor : des plaques, pas un bloc)


def _side_of(o, box):
    """Le côté du bâtiment le plus proche du centre de cette pièce : avant, arriere, gauche, droite."""
    c = sum((o.matrix_world @ v.co for v in o.data.vertices), Vector()) / max(len(o.data.vertices), 1)
    d = {"avant": abs(c.y - box[0][1]), "arriere": abs(c.y - box[1][1]), "gauche": abs(c.x - box[0][0]), "droite": abs(c.x - box[1][0])}
    side = min(d, key=d.get)
    if side == "avant":  # la façade, en deux de part et d'autre de la porte (au milieu) : elle ne la bouche pas
        side += "_g" if c.x < -0.01 else "_d"
    return side


def export(name):
    """Fusionne les pièces par rôle, puis écrit assets/modeles/<name>.glb."""
    groups = {}
    objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    box = None
    if SPLIT_SIDES and objs:
        pts = [o.matrix_world @ v.co for o in objs for v in o.data.vertices]
        box = (Vector((min(p.x for p in pts), min(p.y for p in pts), 0)), Vector((max(p.x for p in pts), max(p.y for p in pts), 0)))
    for o in objs:
        r = o.get("role", "corps")
        if box is not None and r == "corps":
            r = "corps_" + _side_of(o, box)
        groups.setdefault(r, []).append(o)
    for r, objs in groups.items():
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        if len(objs) > 1:
            bpy.ops.object.join()
        j = bpy.context.view_layer.objects.active
        j.name = r
        j.data.name = r
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_apply=True,
                              export_yup=True, export_vertex_color="ACTIVE")  # (l'ombre du houppier, « ao » : nature.py)
    n = sum(len(o.data.polygons) for o in bpy.context.scene.objects if o.type == "MESH")
    print("  %-28s %6d faces" % (name, n))


# ------------------------------------------------------------------ pièces communes : le bâti

def window(x, y, z, face, shutter=None, planter=False, w=0.62, h=0.72):
    """Une fenêtre en arche sur une façade : face +1/-1 (normale +y/-y) ou "x+"/"x-". (x, y, z) : le centre, sur la
    face du mur. Encadrement, vitre, meneau et traverse, appui de pierre ; volets à lames ; jardinière fleurie."""
    def P(dx, dz, out):
        if face in (1, -1):
            return (x + dx, y + face * out, z + dz)
        s = 1 if face == "x+" else -1
        return (x + s * out, y + dx, z + dz)
    rz = 0 if face in (1, -1) else math.pi / 2
    box((w, 0.08, h), P(0, 0, 0.02), WALL_IN, 0.02, (0, 0, rz))
    cyl(w / 2, 0.08, P(0, h / 2, 0.02), WALL_IN, 20, rot=(math.pi / 2, 0, rz))
    box((w - 0.12, 0.06, h - 0.1), P(0, 0, 0.05), WINDOW, 0.01, (0, 0, rz))
    cyl(w / 2 - 0.06, 0.06, P(0, h / 2 - 0.05, 0.05), WINDOW, 20, rot=(math.pi / 2, 0, rz))
    box((0.04, 0.07, h + 0.15), P(0, 0.06, 0.07), WALL_IN, 0.005, (0, 0, rz))
    box((w - 0.12, 0.07, 0.04), P(0, 0.08, 0.07), WALL_IN, 0.005, (0, 0, rz))
    box((w + 0.16, 0.2, 0.07), P(0, -h / 2 - 0.03, 0.09), STONE, 0.02, (0, 0, rz))
    if shutter:
        for s in (-1, 1):
            box((w * 0.48, 0.05, h + 0.12), P(s * (w * 0.74 + 0.02), 0.03, 0.04), shutter, 0.015, (0, 0, rz))
            for k in range(5):
                box((w * 0.4, 0.04, 0.025), P(s * (w * 0.74 + 0.02), -h / 2 + 0.08 + k * (h / 5.0), 0.07), shutter, 0.005, (0, 0, rz))
    if planter:
        box((w, 0.18, 0.16), P(0, -h / 2 - 0.2, 0.14), WOOD, 0.03, (0, 0, rz))
        for k in range(5):
            blob(0.07, P(-w * 0.38 + k * w * 0.19, -h / 2 - 0.1, 0.15), FLOWERS[k % 3], sub=1)


def door(x, y, face=-1, color=WOOD_D, w=None, h=None, awning=True):
    """Une porte en arche, son encadrement de pierre, sa marche, sa poignée ; une marquise de tuiles. Par défaut, la
    porte de la table des cotes : COTES["DOOR_WIDTH"] de large, COTES["DOOR_HEIGHT"] sous la clé de l'arche."""
    w = COTES["DOOR_WIDTH"] if w is None else w
    h = COTES["DOOR_HEIGHT"] - w / 2 - 0.06 if h is None else h  # la partie droite, sous l'arche
    f = face
    box((w + 0.22, 0.1, h + 0.1), (x, y + f * 0.03, h / 2 + 0.05), STONE, 0.02)
    cyl(w / 2 + 0.11, 0.1, (x, y + f * 0.03, h + 0.05), STONE, 24, rot=(math.pi / 2, 0, 0))
    box((w, 0.08, h), (x, y + f * 0.06, h / 2 + 0.06), color, 0.02)
    cyl(w / 2, 0.08, (x, y + f * 0.06, h + 0.06), color, 24, rot=(math.pi / 2, 0, 0))
    for k in range(3):
        box((0.02, 0.09, h - 0.2), (x - w / 3 + k * w / 3, y + f * 0.08, h / 2), WOOD, 0.005)
    cyl(0.04, 0.05, (x + w * 0.32, y + f * 0.12, h * 0.55), YELLOW, 10, rot=(math.pi / 2, 0, 0))
    box((w + 0.45, 0.45, COTES["STEP"]), (x, y + f * 0.25, COTES["STEP"] / 2), STONE, 0.03)
    if awning:
        box((w + 0.6, 0.55, 0.08), (x, y + f * 0.27, h + 0.62), ROOF, 0.03, rot=(f * -0.3, 0, 0))


def gable_roof(W, D, H, pitch_deg=38, overhang=0.28, wall=WALL, tiles=ROOF, tiles_d=ROOF_D, eave=0.25):
    """Un toit à deux pans (faîtage selon x) : pignons pleins, pans débordants, rangs de tuiles, faîtage arrondi.
    Renvoie la hauteur du faîtage."""
    pitch = math.radians(pitch_deg)
    rise = (D / 2) * math.tan(pitch)
    ridge = (0.0, H + rise)
    half = D / 2 + overhang
    low = (half, H - overhang * math.tan(pitch))  # le bord du débord (y, z)
    length = math.hypot(low[0], ridge[1] - low[1])
    thick = 0.12
    nx = math.sin(pitch)  # la normale du pan (vers le haut et l'extérieur), pour poser les tuiles dessus
    nz = math.cos(pitch)
    for s in (-1, 1):
        prism_y(D, rise, 0.12, (s * (W / 2 - 0.06), 0, H), wall).rotation_euler = (0, 0, math.pi / 2)
        cy, cz = s * low[0] / 2, (ridge[1] + low[1]) / 2
        box((W + 2 * eave, length, thick), (0, cy + s * nx * thick / 2, cz + nz * thick / 2), tiles, 0.03, rot=(-s * pitch, 0, 0))
        n = max(5, int(length / 0.28))
        for k in range(n):
            t = (k + 0.6) / n
            yy = s * low[0] * (1 - t)
            zz = low[1] + t * (ridge[1] - low[1])
            box((W + 2 * eave + 0.02, 0.08, 0.05), (0, yy + s * nx * (thick + 0.02), zz + nz * (thick + 0.02)), tiles_d, 0.012,
                rot=(-s * pitch, 0, 0))
    top = ridge[1] + thick + 0.04
    cyl(0.11, W + 2 * eave + 0.06, (0, 0, top), tiles_d, 12, rot=(0, math.pi / 2, 0))
    return top


def corner_stones(W, D, H, z0=0.35, color=STONE):
    """Les chaînes d'angle : des pierres alternées aux quatre coins."""
    n = int((H - z0) / 0.36)
    for sx in (-1, 1):
        for sy in (-1, 1):
            for k in range(n):
                long_x = k % 2 == 0
                box((0.36 if long_x else 0.2, 0.2 if long_x else 0.36, 0.25),
                    (sx * (W / 2 - (0.15 if long_x else 0.07)), sy * (D / 2 - (0.07 if long_x else 0.15)), z0 + 0.15 + k * 0.36),
                    color, 0.03)


def plinth(W, D, h=0.32, color=STONE):
    box((W + 0.12, D + 0.12, h), (0, 0, h / 2), color, 0.04)


def chimney(x, y, z, h=1.0):
    box((0.42, 0.42, h), (x, y, z + h / 2), STONE, 0.03)
    box((0.52, 0.52, 0.09), (x, y, z + h + 0.04), STONE_D, 0.02)
    box((0.18, 0.18, 0.16), (x, y, z + h + 0.16), METAL, 0.01)


def run(builders):
    """Construit et exporte chaque objet : builders = {nom: fonction}."""
    only = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for name, fn in builders.items():
        if only and name not in only:
            continue
        reset()
        role("corps")
        fn()
        export(name)
