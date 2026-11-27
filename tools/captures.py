#!/usr/bin/env python3
"""Captures de référence du jeu et galerie avant / après (ticket #47).

    python3 tools/captures.py liste                         nom et arguments de chaque capture (pour tools/godot.sh)
    python3 tools/captures.py prendre SORTIE [--projet DIR] prend toutes les captures (projet : un autre checkout)
    python3 tools/captures.py comparer AVANT APRES SORTIE [--depot o/r --pr N --lien URL]
                                                            compare deux séries : images JPEG, différences,
                                                            README.md (galerie GitHub), index.html (curseur),
                                                            commentaire.md (pour la PR), rapport.json
    python3 tools/captures.py galerie DOSSIER SORTIE [--titre T]   galerie d'une seule série (dernière version de main)

La liste des captures est dans tools/captures.json. Comparer demande Pillow (pip install pillow).
"""
import argparse
import html
import json
import os
import shutil
import subprocess
import sys
import time

OUTILS = os.path.dirname(os.path.abspath(__file__))
LISTE = os.path.join(OUTILS, "captures.json")

# Un pixel « change » si une de ses couleurs bouge de plus de SEUIL_PIXEL (sur 255) ;
# une capture est « modifiée » si plus de SEUIL_PART de ses pixels changent.
# Les captures sont déterministes (temps à pas fixe, même hasard) : deux séries du même code sont identiques au pixel
# près (mesuré : 0,0000 %). Le seuil ne sert qu'à ignorer d'infimes écarts d'arrondi du rendu.
SEUIL_PIXEL = 24
SEUIL_PART = 0.0005
QUALITE_JPEG = 85
LARGEUR_COMMENTAIRE = 420


def captures():
    with open(LISTE, encoding="utf-8") as f:
        return json.load(f)["captures"]


# ------------------------------------------------------------------ prendre les captures

def cmd_liste(_args):
    for c in captures():
        print("\t".join([c["nom"]] + c["args"]))


def cmd_prendre(args):
    os.makedirs(args.sortie, exist_ok=True)
    env = dict(os.environ)
    if args.projet:
        env["GODOT_PROJECT"] = os.path.abspath(args.projet)
    debut = time.time()
    echecs = 0
    for c in captures():
        out = os.path.join(os.path.abspath(args.sortie), c["nom"] + ".png")
        t = time.time()
        subprocess.run([os.path.join(OUTILS, "godot.sh"), "shot", out] + c["args"], env=env,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        ok = os.path.exists(out)
        echecs += 0 if ok else 1
        print(f"{'ok   ' if ok else 'ÉCHEC'} {c['nom']} ({time.time() - t:.0f} s)", flush=True)
    print(f"{len(captures()) - echecs}/{len(captures())} captures en {time.time() - debut:.0f} s")
    return 1 if echecs else 0


# ------------------------------------------------------------------ comparer

def _image(path):
    from PIL import Image
    return Image.open(path).convert("RGB") if path and os.path.exists(path) else None


def difference(a, b):
    """Part des pixels qui changent entre deux images (1.0 si les tailles diffèrent), et une image des différences."""
    from PIL import Image, ImageChops
    if a.size != b.size:
        return 1.0, None
    r, g, bl = ImageChops.difference(a, b).split()
    ecart = ImageChops.lighter(ImageChops.lighter(r, g), bl)  # le plus grand écart des trois couleurs
    masque = ecart.point(lambda v: 255 if v > SEUIL_PIXEL else 0)
    part = masque.histogram()[255] / (a.size[0] * a.size[1])
    # différences en magenta sur l'image d'après, assombrie
    fond = Image.blend(b, Image.new("RGB", b.size, (0, 0, 0)), 0.55)
    rose = Image.new("RGB", b.size, (255, 0, 160))
    return part, Image.composite(rose, fond, masque)


def _jpeg(img, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, "JPEG", quality=QUALITE_JPEG, optimize=True)


def cmd_comparer(args):
    sortie = args.sortie
    if os.path.exists(sortie):
        shutil.rmtree(sortie)
    lignes = []
    for c in captures():
        av = _image(os.path.join(args.avant, c["nom"] + ".png"))
        ap = _image(os.path.join(args.apres, c["nom"] + ".png"))
        ligne = dict(c, statut="identique", part=0.0, avant=None, apres=None, diff=None)
        if ap is None:
            ligne["statut"] = "absente"
        elif av is None:
            ligne["statut"] = "nouvelle"
        else:
            part, diff = difference(av, ap)
            ligne["part"] = round(part, 5)
            if part > SEUIL_PART:
                ligne["statut"] = "modifiée"
                if diff is not None:
                    _jpeg(diff, os.path.join(sortie, "diff", c["nom"] + ".jpg"))
                    ligne["diff"] = "diff/%s.jpg" % c["nom"]
        if av is not None:
            _jpeg(av, os.path.join(sortie, "avant", c["nom"] + ".jpg"))
            ligne["avant"] = "avant/%s.jpg" % c["nom"]
        if ap is not None:
            _jpeg(ap, os.path.join(sortie, "apres", c["nom"] + ".jpg"))
            ligne["apres"] = "apres/%s.jpg" % c["nom"]
        lignes.append(ligne)
    titre = args.titre or ("Captures de la PR #%s" % args.pr if args.pr else "Captures avant / après")
    with open(os.path.join(sortie, "rapport.json"), "w", encoding="utf-8") as f:
        json.dump({"titre": titre, "captures": lignes}, f, ensure_ascii=False, indent=2)
    with open(os.path.join(sortie, "README.md"), "w", encoding="utf-8") as f:
        f.write(markdown_galerie(titre, lignes, args))
    with open(os.path.join(sortie, "index.html"), "w", encoding="utf-8") as f:
        f.write(html_galerie(titre, lignes, args))
    with open(os.path.join(sortie, "commentaire.md"), "w", encoding="utf-8") as f:
        f.write(commentaire(lignes, args))
    print(resume(lignes))
    return 0


def cmd_galerie(args):
    """Une seule série (la dernière version de main) : comparée à elle-même, tout est « identique »."""
    args.avant, args.apres = args.dossier, args.dossier
    args.pr, args.depot, args.lien, args.sha = None, None, None, getattr(args, "sha", None)
    cmd_comparer(args)
    # pas besoin des images « avant » pour une galerie simple
    shutil.rmtree(os.path.join(args.sortie, "avant"), ignore_errors=True)
    with open(os.path.join(args.sortie, "rapport.json"), encoding="utf-8") as f:
        rapport = json.load(f)
    for ligne in rapport["captures"]:
        ligne["avant"] = None
    with open(os.path.join(args.sortie, "README.md"), "w", encoding="utf-8") as f:
        f.write(markdown_galerie(rapport["titre"], rapport["captures"], args, simple=True))
    with open(os.path.join(args.sortie, "index.html"), "w", encoding="utf-8") as f:
        f.write(html_galerie(rapport["titre"], rapport["captures"], args, simple=True))
    os.remove(os.path.join(args.sortie, "commentaire.md"))
    return 0


# ------------------------------------------------------------------ textes

ICONES = {"modifiée": "🟠", "nouvelle": "🆕", "absente": "⚠️", "identique": "⚪"}


def resume(lignes):
    compte = {}
    for l in lignes:
        compte[l["statut"]] = compte.get(l["statut"], 0) + 1
    morceaux = []
    for statut, mot in [("modifiée", "modifiée"), ("nouvelle", "nouvelle"), ("absente", "absente"), ("identique", "identique")]:
        n = compte.get(statut, 0)
        if n:
            morceaux.append("%d %s%s" % (n, mot, "s" if n > 1 else ""))
    return " · ".join(morceaux)


def pourcent(part):
    """0.0123 -> « 1,23 % » (à la française)."""
    return ("%.2f" % (part * 100)).replace(".", ",") + "\u202f%"


def _url(args, chemin):
    """Adresse d'une image publiée sur la branche « captures » (visible dans un commentaire, dépôt privé compris)."""
    return "https://github.com/%s/blob/captures/pr-%s/%s?raw=true" % (args.depot, args.pr, chemin)


def commentaire(lignes, args):
    marque = "<!-- galerie-captures -->"
    changees = [l for l in lignes if l["statut"] in ("modifiée", "nouvelle", "absente")]
    out = [marque, "## 📸 Captures du jeu", "", "**%s** par rapport à `main`." % resume(lignes), ""]
    if args.sha:
        out.append("Commit `%s`." % args.sha[:7])
        out.append("")
    if not changees:
        out += ["Aucune capture modifiée : rien n'a changé à l'écran sur les vues de référence.", ""]
    for l in changees:
        out.append("### %s %s · %s" % (ICONES[l["statut"]], l["nom"], l["titre"]))
        out.append("%s%s" % (l["description"], " (%s des pixels)" % pourcent(l["part"]) if l["statut"] == "modifiée" else ""))
        out.append("")
        if l["statut"] == "modifiée":
            out.append("| Avant (`main`) | Après (cette PR) |")
            out.append("|---|---|")
            out.append("| <img src=\"%s\" width=\"%d\"> | <img src=\"%s\" width=\"%d\"> |" % (
                _url(args, l["avant"]), LARGEUR_COMMENTAIRE, _url(args, l["apres"]), LARGEUR_COMMENTAIRE))
            if l["diff"]:
                out.append("")
                out.append("<details><summary>Où ça change (en rose)</summary>\n\n<img src=\"%s\" width=\"%d\">\n\n</details>"
                           % (_url(args, l["diff"]), LARGEUR_COMMENTAIRE * 2))
        elif l["statut"] == "nouvelle":
            out.append("<img src=\"%s\" width=\"%d\">" % (_url(args, l["apres"]), LARGEUR_COMMENTAIRE * 2))
        else:
            out.append("La capture n'a pas pu être prise sur cette PR : le jeu a peut-être planté (voir les journaux de l'action).")
        out.append("")
    autres = [l for l in lignes if l["statut"] == "identique" and l["apres"]]
    if autres:
        out.append("<details><summary>%s</summary>\n" % ("La capture identique" if len(autres) == 1
                                                         else "Les %d captures identiques" % len(autres)))
        for l in autres:
            out.append("**%s · %s** : %s\n\n<img src=\"%s\" width=\"%d\">\n" % (
                l["nom"], l["titre"], l["description"], _url(args, l["apres"]), LARGEUR_COMMENTAIRE * 2))
        out.append("</details>")
        out.append("")
    liens = ["[Galerie complète sur GitHub](https://github.com/%s/tree/captures/pr-%s)" % (args.depot, args.pr)]
    if args.lien:
        liens.append("[page avec curseur avant / après (à télécharger, ouvrir `index.html`)](%s)" % args.lien)
    out.append(" · ".join(liens))
    out.append("")
    out.append("<sub>Captures prises par l'action « Captures » (rendu logiciel, 1280 × 720). Elles informent, elles ne "
               "bloquent pas la fusion. Seuil : %s des pixels.</sub>" % pourcent(SEUIL_PART))
    return "\n".join(out) + "\n"


def markdown_galerie(titre, lignes, args, simple=False):
    out = ["# %s" % titre, ""]
    if not simple:
        out += ["**%s** par rapport à `main`." % resume(lignes), ""]
    if getattr(args, "sha", None):
        out += ["Commit `%s`." % args.sha[:7], ""]
    out += ["La page `index.html` de ce dossier (à télécharger) permet de glisser de l'avant à l'après.", ""]
    for l in lignes:
        etat = "" if simple else " · %s %s" % (ICONES[l["statut"]], l["statut"])
        out.append("## %s · %s%s" % (l["nom"], l["titre"], etat))
        out.append(l["description"])
        out.append("")
        if not simple and l["avant"] and l["apres"] and l["statut"] != "identique":
            out.append("| Avant (`main`) | Après |")
            out.append("|---|---|")
            out.append("| <img src=\"%s\" width=\"440\"> | <img src=\"%s\" width=\"440\"> |" % (l["avant"], l["apres"]))
            if l["diff"]:
                out.append("")
                out.append("Où ça change (en rose) :\n\n<img src=\"%s\" width=\"600\">" % l["diff"])
        elif l["apres"]:
            out.append("<img src=\"%s\" width=\"880\">" % l["apres"])
        else:
            out.append("_Capture absente._")
        out.append("")
    return "\n".join(out) + "\n"


def html_galerie(titre, lignes, args, simple=False):
    e = html.escape
    cartes = []
    for l in lignes:
        etat = "" if simple else '<span class="badge %s">%s</span>' % (
            {"modifiée": "mod", "nouvelle": "new", "absente": "abs"}.get(l["statut"], "same"), e(l["statut"]))
        if not simple and l["avant"] and l["apres"]:
            vue = ('<div class="slider"><img src="%s" alt="après"><div class="avant"><img src="%s" alt="avant"></div>'
                   '<input type="range" min="0" max="100" value="50" aria-label="Avant / après"></div>'
                   '<p class="aide">← avant (main) · après (PR) →</p>' % (e(l["apres"]), e(l["avant"])))
            if l["diff"]:
                vue += '<details><summary>Où ça change (en rose)</summary><img src="%s" alt="différences"></details>' % e(l["diff"])
        elif l["apres"]:
            vue = '<img src="%s" alt="%s">' % (e(l["apres"]), e(l["titre"]))
        else:
            vue = "<p><em>Capture absente.</em></p>"
        cartes.append('<section class="carte" data-statut="%s"><h2>%s · %s %s</h2><p>%s</p>%s</section>' % (
            e(l["statut"]), e(l["nom"]), e(l["titre"]), etat, e(l["description"]), vue))
    filtre = "" if simple else ('<label><input type="checkbox" id="seulement"> seulement les captures modifiées ou nouvelles</label>'
                                '<p class="resume">%s</p>' % e(resume(lignes)))
    return """<!doctype html>
<html lang="fr"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>%s</title>
<style>
:root { --fond: #f3ede3; --papier: #fbf8f0; --encre: #2a2118; --bleu: #2d55a5; --kraft: #c9a87c; }
body { margin: 0; background: var(--fond); color: var(--encre); font: 16px/1.5 system-ui, sans-serif; }
header { background: var(--kraft); padding: 16px 24px; }
h1 { margin: 0; font-size: 22px; text-transform: uppercase; letter-spacing: .03em; }
main { max-width: 1100px; margin: 0 auto; padding: 16px; }
.resume { font-weight: 600; }
.carte { background: var(--papier); border: 1px solid #e0d6c4; border-radius: 6px; padding: 12px 16px; margin: 16px 0; }
.carte h2 { font-size: 18px; margin: 0 0 4px; }
.carte img { width: 100%%; display: block; border-radius: 3px; }
.badge { font-size: 13px; padding: 2px 8px; border-radius: 10px; margin-left: 8px; vertical-align: middle; }
.mod { background: #f0a25a; } .new { background: #8fb3e0; } .abs { background: #e0533f; color: #fff; } .same { background: #e8e1d3; }
.slider { position: relative; }
.slider .avant { position: absolute; inset: 0; overflow: hidden; width: 50%%; border-right: 2px solid var(--bleu); }
.slider .avant img { width: auto; height: 100%%; max-width: none; }
.slider input { position: absolute; inset: 0; width: 100%%; height: 100%%; opacity: 0; cursor: ew-resize; margin: 0; }
.aide { font-size: 13px; color: #6b5d4c; margin: 4px 0 0; }
.cache { display: none; }
</style></head><body>
<header><h1>%s</h1></header>
<main>%s%s</main>
<script>
document.querySelectorAll('.slider').forEach(function (s) {
  var avant = s.querySelector('.avant'), img = avant.querySelector('img'), r = s.querySelector('input');
  function maj() { avant.style.width = r.value + '%%'; img.style.width = s.clientWidth + 'px'; }
  r.addEventListener('input', maj); window.addEventListener('resize', maj); maj();
});
var c = document.getElementById('seulement');
if (c) c.addEventListener('change', function () {
  document.querySelectorAll('.carte').forEach(function (e) {
    e.classList.toggle('cache', c.checked && e.dataset.statut === 'identique');
  });
});
</script></body></html>
""" % (e(titre), e(titre), filtre, "\n".join(cartes))


# ------------------------------------------------------------------

def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sous = p.add_subparsers(dest="commande", required=True)
    sous.add_parser("liste").set_defaults(f=cmd_liste)
    pr = sous.add_parser("prendre")
    pr.add_argument("sortie")
    pr.add_argument("--projet")
    pr.set_defaults(f=cmd_prendre)
    co = sous.add_parser("comparer")
    co.add_argument("avant")
    co.add_argument("apres")
    co.add_argument("sortie")
    co.add_argument("--depot", default="edgarbnt/le-rond-point")
    co.add_argument("--pr")
    co.add_argument("--sha")
    co.add_argument("--lien", help="lien vers l'artefact (page avec curseur)")
    co.add_argument("--titre")
    co.set_defaults(f=cmd_comparer)
    ga = sous.add_parser("galerie")
    ga.add_argument("dossier")
    ga.add_argument("sortie")
    ga.add_argument("--titre", default="Le Rond-Point : captures de main")
    ga.add_argument("--sha")
    ga.set_defaults(f=cmd_galerie)
    args = p.parse_args()
    sys.exit(args.f(args) or 0)


if __name__ == "__main__":
    main()
