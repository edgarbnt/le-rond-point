"""Les planches à valider du ticket #338 : les personnages de base et les lieux iconiques, rendus dans Blender (Cycles,
processeur) sous la lumière de référence des maquettes. Ce script fait les rendus bruts ; tools/da/assembler.py les met
en page à côté des maquettes de référence (docs/da/planches/).

    .tools/bpy/bin/python tools/da/planches.py [--rapide] [--seul=nom1,nom2] [--dossier=…]

Les rendus bruts vont dans .tools/planches/rendus/ ; le rapport des contrôles du kit dans docs/da/planches/controles.txt.
"""
import math
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import maquettes as mq  # noqa: E402
import personnages as P  # noqa: E402
import lieux as L  # noqa: E402
import tete as T  # noqa: E402  (la nouvelle fabrique : docs/systemes/14-fabrique-des-personnages.md)

ROOT = P.ROOT
FAST = "--rapide" in sys.argv
_seul = [a.split("=", 1)[1] for a in sys.argv if a.startswith("--seul=")]
SEUL = _seul[0].split(",") if _seul else []
_dos = [a.split("=", 1)[1] for a in sys.argv if a.startswith("--dossier=")]
OUT = _dos[0] if _dos else os.path.join(ROOT, ".tools", "planches", "rendus")
mq.OUT = OUT
RAPPORT = os.path.join(ROOT, "docs", "da", "planches", "controles.txt")

ROLES = ["maire", "adjoint", "secretaire", "agent"]
HABITANTS = ["gerard", "monique", "nadia", "jean_pierre", "sylvie", "kevin", "bernard", "calculo"]
ANGLES = [("face", 0.0), ("trois-quarts", math.radians(-38)), ("profil", math.radians(-90)), ("dos", math.radians(180))]

# la caméra de jeu (scripts/player/camera_rig.gd) : 4,4 m au-dessus du joueur, 6,8 m derrière, visée à +0,8 m, 50°
CAM_H, CAM_D, CAM_LOOK, CAM_FOV = 4.4, 6.8, 0.8, 50.0

controles = []


def scene(res, samples):
    mq.reset()
    sc = bpy.context.scene
    sc.render.resolution_x, sc.render.resolution_y = (res[0] // 2, res[1] // 2) if FAST else res
    sc.cycles.samples = 12 if FAST else samples
    return L.materiaux()


def camera_jeu(px, py, yaw=0.0):
    """La caméra du jeu derrière un joueur en (px, py) ; yaw = 0 : la caméra est au sud (+y), on regarde vers −y."""
    cx, cy = px + math.sin(yaw) * CAM_D, py + math.cos(yaw) * CAM_D
    mq.camera((cx, cy, CAM_H), (px, py, CAM_LOOK), 30)
    cam = bpy.context.scene.camera.data
    cam.sensor_fit = "VERTICAL"
    cam.angle_y = math.radians(CAM_FOV)


def perso(pid, x, y, rot, expr=None, check=True):
    root = T.construire(pid, x, y, rot, expr)
    if check:
        ok, lines = P.controle(root)
        controles.append((ok, lines))
    return root


def fond_mur(M, profondeur=16, largeur=14):
    mq.box("sol", (largeur, profondeur, 0.1), (0, -4, -0.05), M["pave"], 0, 0)
    mq.box("fond", (largeur - 2, 0.2, 5), (0, 2.0, 2.5), M["brique"], 0, 0)


def rendre(name):
    mq.render(name)


# ---------------------------------------------------------------- les personnages

def fiche(pid):
    """Un personnage sous quatre angles (face, trois-quarts, profil, dos), devant le mur de brique des maquettes."""
    M = scene((1200, 675), 64)
    fond_mur(M)
    for i, (_n, rot) in enumerate(ANGLES):
        perso(pid, -1.29 + i * 0.86, 0.0, rot, check=(i == 0))
    mq.lumiere(-1)
    mq.camera((0.0, -6.2, 0.82), (0.0, 0.0, 0.7), 50)
    rendre("fiche_%s.png" % pid)


def rangee(ids, name, alpha=False, spacing=0.8, rot=math.radians(-22), exprs=None):
    """Tous les personnages en rang, de trois quarts (et la même rangée sans décor, pour les silhouettes)."""
    M = scene((2400, 760), 64)
    if not alpha:
        fond_mur(M, 16, 24)
    n = len(ids)
    for i, pid in enumerate(ids):
        perso(pid, (i - (n - 1) / 2) * spacing, 0.0, rot, (exprs or {}).get(pid), check=False)
    mq.lumiere(-1)
    width = n * spacing + 0.4
    cam_d = width / 2 / math.tan(math.radians(39.6) / 2) * 0.97
    mq.camera((0.0, -cam_d, 0.75), (0.0, 0.0, 0.72), 50)
    if alpha:
        sc = bpy.context.scene
        sc.render.film_transparent = True
        sc.cycles.samples = 1
        sc.cycles.use_denoising = False
    rendre(name)


def expressions(pid):
    """Quatre fois le même habitant, quatre humeurs : content, fâché, surpris, hésitant (gros plan des têtes)."""
    M = scene((1600, 520), 64)
    fond_mur(M)
    for i, e in enumerate(["content", "fache", "surpris", "hesitant"]):
        perso(pid, -1.2 + i * 0.8, 0.0, math.radians(-8), e, check=False)
    mq.lumiere(-1)
    mq.camera((0.0, -7.6, 1.1), (0.0, 0.0, 1.06), 85)
    rendre("expressions_%s.png" % pid)


def expressions_de_loin():
    """Les mêmes humeurs vues de la caméra de jeu, sur la place : le joueur au centre, les quatre autour."""
    M = scene((1600, 900), 64)
    L.grand_place(M)
    px, py = 0.6, 1.2
    perso("secretaire", px, py, 0.0 + math.pi, "neutre", check=False)
    spots = [(-2.2, -0.8), (-0.6, -1.5), (1.4, -1.4), (3.0, -0.6)]
    for (x, y), e in zip(spots, ["content", "fache", "surpris", "hesitant"]):
        perso("maire", x, y, math.pi + math.radians(-10 + 6 * x), e, check=False)
    mq.lumiere(+1)
    camera_jeu(px, py)
    rendre("expressions_de_loin.png")


def variantes():
    ids = [P.tirage("retraitee_cabas", s)["id"] for s in range(1, 5)] + [P.tirage("promeneur_chien", s)["id"] for s in range(1, 5)]
    rangee(ids, "variantes.png", spacing=0.95, rot=math.radians(-28))


# ---------------------------------------------------------------- les lieux

PLACE_GENS = [  # (personnage, x, y, rotation, expression) : sur la place, autour du joueur
    ("maire", -0.4, 4.3, math.pi + math.radians(-30), "content"),
    ("secretaire", 0.6, 4.6, math.pi + math.radians(40), None),
    ("adjoint", 2.6, 2.4, math.pi + math.radians(-80), None),
    ("agent", -4.6, 0.6, math.pi + math.radians(70), None),
    ("gerard", 3.6, 1.2, math.pi + math.radians(-120), None),
    ("monique", -2.6, 2.0, math.pi + math.radians(50), "content"),
    ("nadia", 5.6, 3.2, math.pi + math.radians(-60), None),
    ("jean_pierre", -1.4, -1.6, math.pi + math.radians(20), "fache"),
    ("sylvie", -5.6, 3.0, math.pi + math.radians(110), "content"),
    ("kevin", 1.4, -0.8, math.pi + math.radians(-150), None),
    ("bernard", 6.4, -0.6, math.pi + math.radians(-30), None),
    ("calculo", -3.6, -2.6, math.pi + math.radians(30), None),
]


def place(cadrage, soir):
    M = scene((1600, 900), 64 if not soir else 96)
    L.grand_place(M, soir)
    if cadrage == "maquette":  # le cadrage exact de place_grosses_tetes.png
        for pid, x, y, rot, e in [("maire", -0.9, 4.6, math.pi + math.radians(-40), "content"),
                                  ("secretaire", 0.2, 4.9, math.pi + math.radians(45), None),
                                  ("gerard", 4.6, 1.5, math.pi + math.radians(-70), None),
                                  ("monique", -3.4, 3.0, math.pi + math.radians(60), "content"),
                                  ("bernard", 8.7, -4.9, math.pi + math.radians(160), None),
                                  ("sylvie", 11.2, -6.0, math.pi + math.radians(-20), None),
                                  ("kevin", -7.5, -3.0, math.pi + math.radians(100), None),
                                  ("agent", -1.6, -2.4, math.pi + math.radians(20), None)]:
            perso(pid, x, y, rot, e, check=False)
        mq.lumiere(+1)
        mq.camera((2.0, 15.5, 3.0), (-0.3, -6.0, 3.0), 20, shift_y=0.11)
    elif cadrage == "jeu":
        for pid, x, y, rot, e in PLACE_GENS:
            perso(pid, x, y - 3.4, rot, e, check=False)
        camera_jeu(0.6, 1.2)
    else:  # le plan rapproché de rapproche_grosses_tetes.png
        perso("maire", -0.5, 2.4, math.pi + math.radians(-28), "content", check=False)
        perso("secretaire", 0.5, 2.55, math.pi + math.radians(32), "surpris", check=False)
        perso("monique", -3.0, -1.5, math.pi + math.radians(-30), "content", check=False)
        perso("gerard", 2.6, -2.8, math.pi + math.radians(-60), None, check=False)
        mq.camera((0.7, 6.0, 1.05), (0.0, 2.4, 0.85), 30, dof=(3.6, 2.8))
    if soir:
        L.lumiere_soir(0.9)
    elif cadrage != "maquette":
        mq.lumiere(+1)
    rendre("place_%s_%s.png" % (cadrage, "soir" if soir else "doree"))


def carrefour(cadrage, soir):
    M = scene((1600, 900), 64 if not soir else 96)
    L.carrefour(M, soir)
    gens = [("bernard", -4.4, -3.4, math.pi + math.radians(-20), "hesitant"),
            ("sylvie", 5.8, -3.6, math.pi + math.radians(30), "content"),
            ("kevin", 1.0, 1.0, math.pi + math.radians(-70), None),
            ("gerard", -5.2, 3.2, math.pi + math.radians(40), None),
            ("agent", 3.6, 3.8, math.pi + math.radians(-35), "content"),
            ("calculo", 4.8, 6.0, math.pi + math.radians(-80), None)]
    for pid, x, y, rot, e in gens:
        perso(pid, x, y, rot, e, check=False)
    if cadrage == "jeu":
        camera_jeu(2.0, 3.4)
    else:  # au pied de la boulangerie : la plaque, le STOP qui penche, Bernard et ses baguettes
        mq.camera((-0.2, 3.0, 1.15), (-3.6, -3.6, 1.35), 26, dof=(6.5, 4.0))
    if soir:
        L.lumiere_soir(0.9)
    else:
        mq.lumiere(+1)
    rendre("carrefour_%s_%s.png" % (cadrage, "soir" if soir else "doree"))


# ---------------------------------------------------------------- le programme

TRAVAUX = {}
for pid in ROLES + HABITANTS:
    TRAVAUX["fiche_" + pid] = (lambda pid=pid: fiche(pid))
TRAVAUX["rangee"] = lambda: rangee(ROLES + HABITANTS, "rangee.png", exprs={p: P.APPARENCES[p].get("expression") for p in ROLES + HABITANTS})
TRAVAUX["silhouettes"] = lambda: rangee(ROLES + HABITANTS, "silhouettes.png", alpha=True)
for pid in ("maire", "monique", "kevin"):
    TRAVAUX["expressions_" + pid] = (lambda pid=pid: expressions(pid))
TRAVAUX["expressions_de_loin"] = expressions_de_loin
TRAVAUX["variantes"] = variantes
TRAVAUX["variantes_silhouettes"] = lambda: rangee([P.tirage("retraitee_cabas", s)["id"] for s in range(1, 5)] +
                                                  [P.tirage("promeneur_chien", s)["id"] for s in range(1, 5)],
                                                  "variantes_silhouettes.png", alpha=True, spacing=0.95, rot=math.radians(-28))
for cad in ("maquette", "jeu", "rapproche"):
    for soir in (False, True):
        if cad == "maquette" and soir:
            continue
        TRAVAUX["place_%s_%s" % (cad, "soir" if soir else "doree")] = (lambda c=cad, s=soir: place(c, s))
for cad in ("jeu", "rapproche"):
    for soir in (False, True):
        TRAVAUX["carrefour_%s_%s" % (cad, "soir" if soir else "doree")] = (lambda c=cad, s=soir: carrefour(c, s))


def ecrire_rapport():
    if not controles:
        return
    os.makedirs(os.path.dirname(RAPPORT), exist_ok=True)
    ok = all(c[0] for c in controles)
    with open(RAPPORT, "w", encoding="utf-8") as f:
        f.write("Contrôles du kit sur les personnages prototypes (tools/da/planches.py, ticket #338)\n")
        f.write("Table : scripts/core/proportions.gd ; hauteur %.2f m, tête %.2f m, main %.2f m, tolérance %.2f m.\n\n" % (
            P.H_TOTAL, P.H_HEAD, P.H_HAND, P.TOL))
        for _ok, lines in controles:
            f.write("\n".join(lines) + "\n\n")
        f.write("Résultat : %s\n" % ("tout passe" if ok else "ÉCHECS"))
    print("Contrôles :", "tout passe" if ok else "ÉCHECS", "→", RAPPORT)


if __name__ == "__main__":
    for name, fn in TRAVAUX.items():
        if SEUL and name not in SEUL and not any(name.startswith(s.rstrip("*")) for s in SEUL if s.endswith("*")):
            continue
        print("== Planche :", name, flush=True)
        fn()
    if not SEUL or any(s.startswith("fiche") for s in SEUL):
        ecrire_rapport()
