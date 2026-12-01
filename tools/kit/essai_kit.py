# Planche d'essai (DA) : trois objets modélisés dans Blender, à la palette du jeu.
# Chaque matériau s'appelle « c_<hex> » : Godot le remplace par la matière peinte de cette couleur.
import bpy, bmesh, math, sys, os
from mathutils import Vector

OUT = sys.argv[sys.argv.index("--") + 1]

WALL = "efe2c8"; WALL_IN = "f5ead4"; STONE = "d8ccb5"; ROOF = "c8553d"; ROOF_D = "b84a35"
WOOD = "9c6b45"; WOOD_D = "7a5236"; WINDOW = "4a5b78"; METAL = "3a3f4a"; WHITE = "f7f5ef"
BLUE = "2d55a5"; RED = "d8453a"; YELLOW = "f2c230"; TRUNK = "8c6a4a"; INK = "2a2118"
LEAVES = ["6fb36a", "8fc56f", "58a07a"]; SHUTTER = "5f8fb0"; FLOWER = "f4b8c8"


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def mat(hexc):
    name = "c_" + hexc
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name)
        r, g, b = (int(hexc[i:i + 2], 16) / 255.0 for i in (0, 2, 4))
        m.diffuse_color = (r, g, b, 1)
    return m


def finish(obj, color, bevel, segments=2):
    obj.data.materials.append(mat(color))
    if bevel > 0:
        md = obj.modifiers.new("b", "BEVEL")
        md.width = bevel
        md.segments = segments
        md.limit_method = "ANGLE"
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier="b")
    for p in obj.data.polygons:
        p.use_smooth = False
    return obj


def box(size, loc, color, bevel=0.02, rot=(0, 0, 0), segments=2):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = bpy.context.object
    o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    return finish(o, color, bevel, segments)


def cyl(r, depth, loc, color, verts=16, rot=(0, 0, 0), bevel=0.01, r2=None):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=depth, vertices=verts, location=loc, rotation=rot)
    else:
        bpy.ops.mesh.primitive_cone_add(radius1=r, radius2=r2, depth=depth, vertices=verts, location=loc, rotation=rot)
    return finish(bpy.context.object, color, bevel)


def blob(r, loc, color, scale=(1, 1, 1), sub=1):
    bpy.ops.mesh.primitive_ico_sphere_add(radius=r, subdivisions=sub, location=loc)
    o = bpy.context.object
    o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    return finish(o, color, 0)


def prism(w, h, d, loc, color, rot=(0, 0, 0)):
    """Un pignon : triangle de base w, hauteur h, épaisseur d (axe y)."""
    bm = bmesh.new()
    pts = [(-w / 2, -d / 2, 0), (w / 2, -d / 2, 0), (0, -d / 2, h), (-w / 2, d / 2, 0), (w / 2, d / 2, 0), (0, d / 2, h)]
    v = [bm.verts.new(p) for p in pts]
    for f in [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)]:
        bm.faces.new([v[i] for i in f])
    me = bpy.data.meshes.new("pignon")
    bm.to_mesh(me)
    o = bpy.data.objects.new("pignon", me)
    bpy.context.collection.objects.link(o)
    o.location = loc
    o.rotation_euler = rot
    return finish(o, color, 0.02)


def export(name):
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_apply=True)


# ------------------------------------------------------------------ la maison (3,5 × 2,7 m, à l'échelle des personnages)

def window(x, y, z, face, shutters=True, flowers=False):
    """Une fenêtre en arche sur la face (face : +1 avant, -1 arrière, en y ; ou « x+ » / « x- »)."""
    def P(dx, dz, out):  # position dans le repère de la face
        if face in (1, -1):
            return (x + dx, y + face * out, z + dz)
        s = 1 if face == "x+" else -1
        return (x + s * out, y + dx, z + dz)
    rot = (0, 0, 0) if face in (1, -1) else (0, 0, math.pi / 2)
    box((0.66, 0.08, 0.72), P(0, 0, 0.02), WALL_IN, 0.02, rot)
    cyl(0.33, 0.08, P(0, 0.36, 0.02), WALL_IN, 20, rot=(math.pi / 2, 0, rot[2]))
    box((0.5, 0.06, 0.6), P(0, 0, 0.05), WINDOW, 0.01, rot)
    cyl(0.25, 0.06, P(0, 0.3, 0.05), WINDOW, 20, rot=(math.pi / 2, 0, rot[2]))
    box((0.04, 0.07, 0.86), P(0, 0.06, 0.07), WALL_IN, 0.005, rot)
    box((0.5, 0.07, 0.04), P(0, 0.1, 0.07), WALL_IN, 0.005, rot)
    box((0.78, 0.2, 0.07), P(0, -0.4, 0.09), STONE, 0.02, rot)
    if shutters:
        for s in (-1, 1):
            box((0.3, 0.05, 0.86), P(s * 0.5, 0.02, 0.04), SHUTTER, 0.015, rot)
            for k in range(5):
                box((0.25, 0.04, 0.025), P(s * 0.5, -0.32 + k * 0.16, 0.07), "4f7e9e", 0.005, rot)
    if flowers:
        box((0.66, 0.18, 0.16), P(0, -0.55, 0.12), WOOD, 0.03, rot)
        for k in range(5):
            blob(0.07, P(-0.24 + k * 0.12, -0.44, 0.13), [RED, YELLOW, FLOWER][k % 3])


def house():
    reset()
    W, D, H = 3.5, 2.7, 2.3
    box((W + 0.12, D + 0.12, 0.3), (0, 0, 0.15), STONE, 0.04)  # soubassement
    box((W, D, H), (0, 0, H / 2), WALL, 0.05)  # murs
    for sx in (-1, 1):  # chaînes d'angle en pierre
        for sy in (-1, 1):
            for k in range(5):
                long_x = k % 2 == 0
                box((0.34 if long_x else 0.2, 0.2 if long_x else 0.34, 0.24),
                    (sx * (W / 2 - (0.14 if long_x else 0.07)), sy * (D / 2 - (0.07 if long_x else 0.14)), 0.5 + k * 0.38),
                    STONE, 0.03)
    # toit à deux pans, faîtage selon x, débord tout autour, pignons pleins (rien ne manque, de tous les côtés)
    pitch = math.radians(38)
    half = D / 2 + 0.28
    slope = half / math.cos(pitch)
    rh = half * math.tan(pitch)
    for s in (-1, 1):
        prism(D, (D / 2) * math.tan(pitch), 0.12, (s * (W / 2 - 0.06), 0, H), WALL, rot=(0, 0, math.pi / 2))
        box((W + 0.5, slope, 0.12), (0, s * half / 2, H + rh / 2 + 0.06), ROOF, 0.03, rot=(-s * pitch, 0, 0))
        for k in range(5):  # les rangs de tuiles
            t = (k + 0.5) / 5.0
            box((W + 0.52, 0.06, 0.05), (0, s * half * (1 - t), H + 0.12 + rh * t), ROOF_D, 0.01, rot=(-s * pitch, 0, 0))
    cyl(0.09, W + 0.55, (0, 0, H + rh + 0.12), ROOF_D, 12, rot=(0, math.pi / 2, 0))  # faîtage
    box((0.42, 0.42, 1.0), (W / 2 - 0.8, -0.35, H + rh * 0.6 + 0.3), STONE, 0.03)  # cheminée
    box((0.52, 0.52, 0.08), (W / 2 - 0.8, -0.35, H + rh * 0.6 + 0.82), METAL, 0.02)
    # façade avant (y = -D/2) : la porte en arche, sa marche, sa marquise ; deux fenêtres
    fy = -D / 2
    box((0.95, 0.1, 1.75), (0, fy - 0.03, 0.88 + 0.3), STONE, 0.02)
    cyl(0.47, 0.1, (0, fy - 0.03, 1.75 + 0.3), STONE, 24, rot=(math.pi / 2, 0, 0))
    box((0.72, 0.08, 1.62), (0, fy - 0.06, 0.81 + 0.32), WOOD_D, 0.02)
    cyl(0.36, 0.08, (0, fy - 0.06, 1.62 + 0.32), WOOD_D, 24, rot=(math.pi / 2, 0, 0))
    for k in range(3):
        box((0.02, 0.09, 1.4), (-0.24 + k * 0.24, fy - 0.08, 0.95), WOOD, 0.005)
    cyl(0.04, 0.05, (0.24, fy - 0.12, 1.1), YELLOW, 10, rot=(math.pi / 2, 0, 0))
    box((1.15, 0.45, 0.14), (0, fy - 0.25, 0.07), STONE, 0.03)
    box((1.3, 0.55, 0.08), (0, fy - 0.27, 2.32), ROOF, 0.03, rot=(0.3, 0, 0))
    for x in (-1.15, 1.15):
        window(x, fy - 0.04, 1.3, -1, True, x > 0)
    cyl(0.2, 0.1, (0, fy + 0.02, H + 0.65), WALL_IN, 20, rot=(math.pi / 2, 0, 0))  # œil-de-bœuf dans le pignon
    cyl(0.14, 0.12, (0, fy + 0.02, H + 0.65), WINDOW, 20, rot=(math.pi / 2, 0, 0))
    # arrière (y = +D/2) : deux fenêtres ; côtés : une fenêtre chacun
    for x in (-1.0, 1.0):
        window(x, D / 2 + 0.04, 1.3, 1, True)
    window(W / 2 + 0.04, 0, 1.3, "x+", True)
    window(-W / 2 - 0.04, 0, 1.3, "x-", True, True)
    export("maison")


# ------------------------------------------------------------------ la camionnette (2,7 m de long, à l'échelle)

def van():
    reset()
    L, Wd = 2.7, 1.35
    body_z = 0.62
    box((L, Wd, 1.05), (-0.1, 0, body_z + 0.22), WHITE, 0.16, segments=4)  # caisse et cabine, arrondies
    box((0.75, Wd - 0.02, 0.48), (L / 2 + 0.2, 0, body_z - 0.07), WHITE, 0.16, segments=4)  # capot
    box((0.05, Wd - 0.22, 0.5), (L / 2 - 0.13, 0, body_z + 0.43), WINDOW, 0.03, rot=(0, math.radians(-24), 0))  # pare-brise
    box((L - 0.2, Wd + 0.02, 0.1), (-0.05, 0, body_z - 0.1), BLUE, 0.03)  # bande bleue
    for s in (-1, 1):
        box((0.55, 0.04, 0.38), (L / 2 - 0.35, s * (Wd / 2 + 0.005), body_z + 0.42), WINDOW, 0.04)  # vitres de cabine
        box((1.1, 0.04, 0.32), (-0.55, s * (Wd / 2 + 0.005), body_z + 0.42), WINDOW, 0.04)  # vitre arrière
        box((0.04, 0.12, 0.1), (L / 2 - 0.05, s * (Wd / 2 + 0.1), body_z + 0.4), METAL, 0.02)  # rétroviseurs
        box((0.12, 0.06, 0.03), (0.2, s * (Wd / 2 + 0.02), body_z + 0.1), METAL, 0.01)  # poignées
        for x in (L / 2 - 0.05, -L / 2 + 0.5):
            cyl(0.33, 0.12, (x, s * (Wd / 2 - 0.02), body_z - 0.18), "dcd2c0", 24, rot=(math.pi / 2, 0, 0), bevel=0.02)  # passage de roue
            cyl(0.28, 0.24, (x, s * (Wd / 2 - 0.06), 0.28), METAL, 24, rot=(math.pi / 2, 0, 0), bevel=0.05)  # pneu
            cyl(0.15, 0.25, (x, s * (Wd / 2 - 0.05), 0.28), "c9c9c9", 16, rot=(math.pi / 2, 0, 0), bevel=0.02)  # jante
            cyl(0.05, 0.26, (x, s * (Wd / 2 - 0.05), 0.28), METAL, 8, rot=(math.pi / 2, 0, 0), bevel=0.005)
    box((0.16, Wd + 0.06, 0.16), (L / 2 + 0.72, 0, 0.42), METAL, 0.05)  # pare-chocs
    box((0.16, Wd + 0.06, 0.16), (-L / 2 - 0.04, 0, 0.42), METAL, 0.05)
    for s in (-1, 1):
        box((0.06, 0.26, 0.14), (L / 2 + 0.7, s * 0.45, 0.66), YELLOW, 0.03)  # phares
        box((0.06, 0.16, 0.22), (-L / 2 - 0.02, s * 0.52, 0.85), RED, 0.02)  # feux
    box((0.06, 0.5, 0.14), (L / 2 + 0.7, 0, 0.64), METAL, 0.02)  # calandre
    box((L - 0.5, 0.06, 0.06), (-0.2, -0.4, body_z + 0.66), METAL, 0.01)  # barres de toit
    box((L - 0.5, 0.06, 0.06), (-0.2, 0.4, body_z + 0.66), METAL, 0.01)
    export("camionnette")


# ------------------------------------------------------------------ l'arbre

def tree():
    reset()
    cyl(0.32, 0.4, (0, 0, 0.2), TRUNK, 10, r2=0.16)  # empattement des racines
    cyl(0.16, 1.5, (0, 0, 1.1), TRUNK, 10, r2=0.11)
    for a, h, l in [(0.6, 1.75, 0.5), (2.6, 1.85, 0.45), (4.4, 1.7, 0.4)]:
        cyl(0.06, l, (math.cos(a) * l * 0.4, math.sin(a) * l * 0.4, h), TRUNK, 8,
            rot=(math.sin(a) * 0.9, -math.cos(a) * 0.9, 0), r2=0.035)
    lumps = [((0, 0, 2.3), 0.75), ((0.45, 0.2, 2.0), 0.55), ((-0.5, 0.15, 2.05), 0.55), ((0.1, -0.45, 2.1), 0.55),
             ((-0.1, 0.45, 2.15), 0.5), ((0.25, -0.1, 2.75), 0.5), ((-0.3, -0.25, 2.6), 0.45), ((0.5, 0.45, 2.45), 0.4)]
    for i, (p, r) in enumerate(lumps):
        blob(r, p, LEAVES[i % 3], (1, 1, 0.88), sub=2)
    export("arbre")


os.makedirs(OUT, exist_ok=True)
house(); van(); tree()
print("kit : ok")
