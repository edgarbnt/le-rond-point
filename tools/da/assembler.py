"""Met en page les planches du ticket #338 (docs/da/planches/) à partir des rendus de tools/da/planches.py, chacune à
côté de la maquette de référence qui lui correspond (docs/da/maquettes/).

    python3 tools/da/assembler.py [DOSSIER_DES_RENDUS]
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RENDUS = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, ".tools", "planches", "rendus")
OUT = os.path.join(ROOT, "docs", "da", "planches")
REF = os.path.join(ROOT, "docs", "da", "maquettes")
FONTS = os.path.join(ROOT, "assets", "fonts")

PAPER = (239, 231, 216)
INK = (42, 33, 24)
SOFT = (110, 96, 80)
KRAFT = (201, 168, 124)
BLUE = (31, 79, 154)
W = 2000
M = 40  # marge

NOMS = {"maire": "Le maire", "adjoint": "L'adjoint", "secretaire": "La secrétaire générale", "agent": "L'agent technique",
        "gerard": "Gérard Pinçon", "monique": "Monique Clocher", "nadia": "Nadia Fibre", "jean_pierre": "Jean-Pierre Opposant",
        "sylvie": "Sylvie Lavande", "kevin": "Kévin Dumoulin", "bernard": "Bernard Maillet", "calculo": "Thibault Calculo"}
SIGNES = {"maire": "écharpe tricolore, moustache, bedaine ; le geste", "adjoint": "épis, lunettes carrées, badge ; mains dans le dos",
          "secretaire": "chignon, lunettes rondes, la chemise verte sous le bras", "agent": "casquette, gilet orange, la pelle",
          "gerard": "béret · canne · dos voûté · paupières lourdes", "monique": "permanente rousse · brandit sa fontaine · collier vert",
          "nadia": "carré à frange · tablette allumée · casque bleu", "jean_pierre": "feutre · long manteau · bras croisés · nœud bordeaux",
          "sylvie": "chapeau de paille · fourche · bottes · foulard lavande", "kevin": "casquette à l'envers · capuche · skate · rouge brique",
          "bernard": "barbe · tablier fariné · baguettes · liseré bleu", "calculo": "brosse · lunettes au bout du nez · grand plan · cravate"}
ROLES = ["maire", "adjoint", "secretaire", "agent"]
HABITANTS = ["gerard", "monique", "nadia", "jean_pierre", "sylvie", "kevin", "bernard", "calculo"]


def font(name, size):
    return ImageFont.truetype(os.path.join(FONTS, name), size)


TITLE = font("BarlowCondensed-Bold.ttf", 58)
SUB = font("Archivo-Variable.ttf", 24)
LABEL = font("BarlowCondensed-SemiBold.ttf", 30)
SMALL = font("Archivo-Variable.ttf", 20)
TAG = font("BarlowCondensed-Bold.ttf", 24)


def rendu(name):
    p = os.path.join(RENDUS, name)
    return Image.open(p).convert("RGBA") if os.path.exists(p) else None


def ref(name):
    return Image.open(os.path.join(REF, name)).convert("RGBA")


def fit(img, w):
    return img.resize((w, round(img.height * w / img.width)), Image.LANCZOS)


class Planche:
    def __init__(self, numero, titre, sous_titre):
        self.blocks = []
        self.numero, self.titre, self.sous_titre = numero, titre, sous_titre

    def add(self, fn, h):
        self.blocks.append((fn, h))

    def image(self, img, w=W - 2 * M, label=None, x=M, tag=None):
        im = fit(img, w)
        h = im.height + (44 if label else 0)

        def draw(c, d, y):
            c.alpha_composite(im, (x, y))
            if tag:
                tw = d.textlength(tag, font=TAG) + 24
                d.rectangle([x + 12, y + 12, x + 12 + tw, y + 48], fill=KRAFT)
                d.text((x + 24, y + 16), tag, font=TAG, fill=INK)
            if label:
                d.text((x, y + im.height + 8), label, font=LABEL, fill=INK)
        self.add(draw, h)

    def row(self, items, gap=24, labels=None, tags=None):
        """Plusieurs images côte à côte, à la même hauteur."""
        n = len(items)
        total = W - 2 * M - gap * (n - 1)
        ratios = [i.width / i.height for i in items]
        h_img = total / sum(ratios)
        ims = [i.resize((round(h_img * r), round(h_img)), Image.LANCZOS) for i, r in zip(items, ratios)]
        h = ims[0].height + (44 if labels else 0)

        def draw(c, d, y):
            x = M
            for k, im in enumerate(ims):
                c.alpha_composite(im, (x, y))
                if tags and tags[k]:
                    tw = d.textlength(tags[k], font=TAG) + 24
                    d.rectangle([x + 12, y + 12, x + 12 + tw, y + 48], fill=KRAFT)
                    d.text((x + 24, y + 16), tags[k], font=TAG, fill=INK)
                if labels and labels[k]:
                    d.text((x, y + im.height + 8), labels[k], font=LABEL, fill=INK)
                x += im.width + gap
        self.add(draw, h)

    def text(self, lines, f=SUB, color=SOFT):
        h = len(lines) * (f.size + 10) + 6

        def draw(c, d, y):
            for k, l in enumerate(lines):
                d.text((M, y + k * (f.size + 10)), l, font=f, fill=color)
        self.add(draw, h)

    def save(self, name):
        head = 150
        H = head + sum(h + 26 for _f, h in self.blocks) + 70
        c = Image.new("RGBA", (W, H), PAPER + (255,))
        d = ImageDraw.Draw(c)
        # le titre, comme un coup de tampon (un peu de travers : notre signature)
        stamp = Image.new("RGBA", (W, 110), (0, 0, 0, 0))
        sd = ImageDraw.Draw(stamp)
        sd.text((M, 14), "PLANCHE %s · %s" % (self.numero, self.titre.upper()), font=TITLE, fill=BLUE)
        stamp = stamp.rotate(0.6, resample=Image.BICUBIC, center=(M, 60))
        c.alpha_composite(stamp, (0, 10))
        d.text((M, 104), self.sous_titre, font=SUB, fill=SOFT)
        y = head
        for fn, h in self.blocks:
            fn(c, d, y)
            y += h + 26
        d.text((M, H - 50), "Ticket #338 · prototypes Blender (tools/da/planches.py), aux cotes de la table : 1,30 m, tête 0,51 m, "
               "main 0,45 m · lumière de référence : fin d'après-midi dorée", font=SMALL, fill=SOFT)
        os.makedirs(OUT, exist_ok=True)
        c.convert("RGB").save(os.path.join(OUT, name), optimize=True)
        print("Planche :", os.path.join(OUT, name))


def legende_angles(p):
    p.text(["De gauche à droite, pour chacun : face · trois-quarts · profil · dos."], SUB)


def fiches(numero, titre, ids, nom, ref_crop):
    p = Planche(numero, titre, "Chaque personnage sous quatre angles, devant le mur de la maquette ; son signe, visible de loin.")
    legende_angles(p)
    for i in range(0, len(ids), 2):
        pair = [rendu("fiche_%s.png" % k) for k in ids[i:i + 2]]
        if None in pair:
            continue
        p.row(pair, labels=["%s : %s" % (NOMS[k], SIGNES[k]) for k in ids[i:i + 2]])
    r = ref("personnages.png").crop(ref_crop)
    p.text(["À côté, la référence : la colonne « grosse tête » de docs/da/maquettes/personnages.png (elle fait foi)."], SUB)
    p.image(r, w=1100, tag="RÉFÉRENCE · maquette personnages.png")
    p.save(nom)


def silhouette(img, color=INK):
    a = img.split()[3].point(lambda v: 255 if v > 110 else 0)
    out = Image.new("RGBA", img.size, PAPER + (255,))
    ink = Image.new("RGBA", img.size, color + (255,))
    out.paste(ink, (0, 0), a)
    return out


def noms_sous(ids, img_w, n, prefix=None):
    def draw(c, d, y):
        step = (W - 2 * M) / n
        for k, pid in enumerate(ids):
            t = (prefix[k] if prefix else NOMS.get(pid, pid))
            tw = d.textlength(t, font=SMALL)
            d.text((M + step * (k + 0.5) - tw / 2, y), t, font=SMALL, fill=INK)
    return draw, 28


def planche_silhouettes():
    col, al = rendu("rangee.png"), rendu("silhouettes.png")
    if col is None or al is None:
        return
    p = Planche("4", "Les silhouettes", "Les douze, en ombre chinoise : chacun doit se reconnaître à sa seule silhouette, avant son visage.")
    ids = ROLES + HABITANTS
    sil = silhouette(al)
    p.image(sil, tag="EN NOIR")
    courts = ["Le maire", "L'adjoint", "La secrétaire", "L'agent", "Gérard", "Monique", "Nadia", "Jean-Pierre",
              "Sylvie", "Kévin", "Bernard", "Calculo"]  # (les noms entiers se chevauchaient)
    p.add(*noms_sous(ids, W, len(ids), courts))
    p.image(col, tag="EN COULEUR (mêmes poses)")
    p.text(["Ce qui fait la silhouette : le couvre-chef (béret, feutre, paille, casquettes), la coiffure (permanente, chignon, épis,",
            "carré), l'objet tenu (fontaine, fourche, pelle, canne, skate, baguettes, plan, dossier, tablette) et le geste (bras croisés,",
            "mains dans le dos, bras levé). La taille est la même pour tous (1,30 m, la table) : rien ne repose sur elle."], SUB)
    p.save("04-silhouettes.png")


def planche_vue_de_jeu():
    jeu = rendu("place_jeu_doree.png")
    if jeu is None:
        return
    p = Planche("5", "Les habitants vus de la caméra de jeu",
                "La caméra du jeu (4,4 m au-dessus du joueur, 6,8 m derrière, 50°) : on doit reconnaître chacun de loin.")
    p.image(jeu, tag="CAMÉRA DE JEU · la secrétaire joue, au centre")
    w, h = jeu.size
    crops = [jeu.crop((int(w * 0.05), int(h * 0.12), int(w * 0.40), int(h * 0.48))),
             jeu.crop((int(w * 0.38), int(h * 0.12), int(w * 0.73), int(h * 0.48))),
             jeu.crop((int(w * 0.64), int(h * 0.12), int(w * 0.99), int(h * 0.48)))]
    p.row(crops, tags=["DÉTAIL ×1,7", "DÉTAIL ×1,7", "DÉTAIL ×1,7"])
    p.row([ref("place_grosses_tetes.png")], tags=["RÉFÉRENCE · place_grosses_tetes.png (cadrage de maquette, plus loin)"])
    p.save("05-vue-de-jeu.png")


def planche_expressions():
    rows = [rendu("expressions_%s.png" % k) for k in ("maire", "monique", "kevin")]
    if None in rows:
        return
    p = Planche("6", "Les visages et leurs humeurs", "Quatre humeurs de base : sourcils, paupières et bouche, marqués pour se lire de loin.")
    p.add(*noms_sous(["content", "fache", "surpris", "hesitant"], W, 4, ["content", "fâché", "surpris", "hésitant"]))
    for r, k in zip(rows, ("maire", "monique", "kevin")):
        p.image(r, tag=NOMS[k].upper())
    loin = rendu("expressions_de_loin.png")
    if loin is not None:
        w, h = loin.size
        crop = loin.crop((int(w * 0.1), int(h * 0.18), int(w * 0.9), int(h * 0.62)))
        p.text(["Les mêmes humeurs du maire, vues de la caméra de jeu (la secrétaire joue) : de gauche à droite content, fâché,",
                "surpris, hésitant. Image entière, puis détail."], SUB)
        p.row([loin, crop], tags=["CAMÉRA DE JEU", "DÉTAIL"])
    r = ref("rapproche_grosses_tetes.png").crop((480, 300, 1240, 620))
    p.image(r, w=900, tag="RÉFÉRENCE · rapproche_grosses_tetes.png (visages sans bouche)")
    p.save("06-expressions.png")


def planche_variantes():
    col, al = rendu("variantes.png"), rendu("variantes_silhouettes.png")
    if col is None:
        return
    p = Planche("7", "Le générateur : quatre tirages par habitant type",
                "Deux habitants types ; le générateur tire la morphologie, la coiffure, le chapeau, les habits et la touche de couleur.")
    p.image(col, tag="LA RETRAITÉE AU CABAS ×4 · LE PROMENEUR ET SON CHIEN ×4")
    if al is not None:
        p.image(silhouette(al), tag="EN NOIR")
    p.text(["Le signe du type reste (le cabas et son poireau, le chien en laisse) ; tout le reste change d'un tirage à l'autre.",
            "La touche de chacun est sur le cabas ou sur le collier du chien, jamais sur toute la tenue."], SUB)
    p.save("07-variantes.png")


def planche_place():
    a, b, c = rendu("place_maquette_doree.png"), rendu("place_jeu_doree.png"), rendu("place_jeu_soir.png")
    if a is None:
        return
    p = Planche("8", "La mairie à beffroi et la Grand-Place",
                "Au cadrage de la maquette, puis à la caméra de jeu, à l'heure dorée et le soir.")
    p.row([ref("place_grosses_tetes.png"), a], tags=["RÉFÉRENCE · place_grosses_tetes.png", "PROTOTYPE · même cadrage"])
    if b is not None and c is not None:
        p.row([b, c], tags=["CAMÉRA DE JEU · HEURE DORÉE", "CAMÉRA DE JEU · LE SOIR"])
    p.text(["Les signatures : plaques émaillées (« Grand-Place du Cachet faisant foi », « Rue du Formulaire perdu », « Impasse",
            "de la Pièce manquante »), panneau d'affichage et panneau du projet qui penchent, affiche qui ne tient qu'à un coin, pile de",
            "chemises sur la terrasse ; mousse au pied des murs, volets passés ; chaque maison montre qui y vit (voir la planche 9)."], SUB)
    p.save("08-grand-place.png")


def planche_rapproche():
    a, b = rendu("place_rapproche_doree.png"), rendu("place_rapproche_soir.png")
    if a is None:
        return
    p = Planche("9", "La Grand-Place en plan rapproché", "Le plan de dialogue de la maquette : visages, matières, la mairie derrière.")
    p.row([ref("rapproche_grosses_tetes.png"), a], tags=["RÉFÉRENCE · rapproche_grosses_tetes.png", "PROTOTYPE · HEURE DORÉE"])
    if b is not None:
        p.image(b, w=1300, tag="PROTOTYPE · LE SOIR")
    p.text(["Chez qui ? La maison claire à droite de la mairie : Monique (fanions du comité des fêtes, fleurs, l'affiche de la réunion,",
            "porte et volets vert sauge). Sur les côtés : Gérard (sa chaise devant la porte, son chat), Nadia (l'antenne, la boîte aux lettres",
            "« pas de papier »), Kévin (le skate contre le mur), Calculo (sa plaque « à affiner »), le linge qui sèche ; au fond à droite,",
            "Jean-Pierre (plaque de laiton « maire honoraire », l'affiche « Un rond-point, c'est une mode »)."], SUB)
    p.save("09-grand-place-rapproche.png")


def planche_carrefour():
    ims = [rendu("carrefour_%s.png" % k) for k in ("jeu_doree", "jeu_soir", "rapproche_doree", "rapproche_soir")]
    if None in ims:
        return
    p = Planche("10", "Le carrefour du rond-point, avant les travaux",
                "La RD 12 et la VC 3 : la boulangerie de Bernard, la ferme de Sylvie, le panneau du projet, deux STOP.")
    p.row(ims[:2], tags=["CAMÉRA DE JEU · HEURE DORÉE", "CAMÉRA DE JEU · LE SOIR"])
    p.row(ims[2:], tags=["PLAN RAPPROCHÉ · HEURE DORÉE", "PLAN RAPPROCHÉ · LE SOIR"])
    p.text(["Pas de maquette du carrefour : il se juge à la même aune que la place (planche 8). De travers : le STOP de la",
            "boulangerie, le panneau du projet et son avenant scotché, le poteau des directions, un cône renversé ; droits : les maisons."], SUB)
    p.image(ref("place_grosses_tetes.png"), w=900, tag="RÉFÉRENCE · place_grosses_tetes.png")
    p.save("10-carrefour.png")


if __name__ == "__main__":
    fiches("1", "Les quatre rôles", ROLES, "01-roles.png", (840, 380, 1480, 660))
    fiches("2", "Les habitants (1/2)", HABITANTS[:4], "02-habitants-1.png", (840, 380, 1480, 660))
    fiches("3", "Les habitants (2/2)", HABITANTS[4:], "03-habitants-2.png", (840, 380, 1480, 660))
    planche_silhouettes()
    planche_vue_de_jeu()
    planche_expressions()
    planche_variantes()
    planche_place()
    planche_rapproche()
    planche_carrefour()
