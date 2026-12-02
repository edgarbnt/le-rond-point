#!/usr/bin/env python3
"""Captures de référence du jeu (liste dans tools/captures.json).

    python3 tools/captures.py liste                          nom et arguments de chaque capture
    python3 tools/captures.py prendre SORTIE [--projet DIR] [--noms N1,N2]
                                                             prend les captures (projet : un autre checkout)
    python3 tools/captures.py comparer [--noms N1,N2] [--reference DIR]
                                                             compare aux captures de main (ticket #164)
    python3 tools/captures.py audit [--noms N1,N2] [--tailles 1280x720,...] [--sortie DIR] [--jobs N]
                                                             vérifie l'interface de chaque capture (ticket #253)

Les captures sont déterministes (temps du jeu à pas fixe, même hasard) : deux séries du même code sont identiques.

Comparer (ticket #164) : la référence, ce sont les captures de la dernière version de main (prises une fois dans un
checkout de main, gardées dans .tools/captures-ref/<commit>/). Les captures de la branche vont dans .tools/captures/,
les images de différence dans .tools/captures/differences/ (la capture en gris pâle, les pixels changés en rouge).
Valider, c'est fusionner : la version fusionnée devient la référence suivante.
`--noms` : une partie du nom suffit (« 58,cafe »).
"""
import argparse
import json
import os
import shutil
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor

OUTILS = os.path.dirname(os.path.abspath(__file__))
RACINE = os.path.dirname(OUTILS)
LISTE = os.path.join(OUTILS, "captures.json")
SEUIL_VISIBLE = 0.0005  # moins de 0,05 % des pixels : un détail (signalé, mais en « léger »)


def captures(noms=None):
    with open(LISTE, encoding="utf-8") as f:
        tout = json.load(f)["captures"]
    if not noms:
        return tout
    parts = [n.strip() for n in noms.split(",") if n.strip()]
    return [c for c in tout if any(p in c["nom"] for p in parts)]


def cmd_liste(_args):
    for c in captures():
        print("\t".join([c["nom"]] + c["args"]))


def prendre(sortie, projet=None, noms=None):
    os.makedirs(sortie, exist_ok=True)
    env = dict(os.environ)
    if projet:
        env["GODOT_PROJECT"] = os.path.abspath(projet)
    liste = captures(noms)
    debut = time.time()
    echecs = 0
    for c in liste:
        out = os.path.join(os.path.abspath(sortie), c["nom"] + ".png")
        if os.path.exists(out):
            os.remove(out)
        t = time.time()
        subprocess.run([os.path.join(OUTILS, "godot.sh"), "shot", out] + c["args"], env=env,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        ok = os.path.exists(out)
        echecs += 0 if ok else 1
        print(f"{'ok   ' if ok else 'ÉCHEC'} {c['nom']} ({time.time() - t:.0f} s)", flush=True)
    print(f"{len(liste) - echecs}/{len(liste)} captures en {time.time() - debut:.0f} s")
    return 1 if echecs else 0


def cmd_prendre(args):
    return prendre(args.sortie, args.projet, args.noms)


def git(*a):
    return subprocess.run(["git", "-C", RACINE] + list(a), capture_output=True, text=True)


def reference_de_main(noms):
    """Les captures de la dernière version de main (prises une fois, dans un checkout de main)."""
    git("fetch", "-q", "origin", "main")
    sha = git("rev-parse", "--short", "origin/main").stdout.strip()
    if not sha:
        sys.exit("Pas de branche origin/main : donner une référence avec --reference DOSSIER.")
    ref = os.path.join(RACINE, ".tools", "captures-ref", sha)
    manquantes = [c["nom"] for c in captures(noms) if not os.path.exists(os.path.join(ref, c["nom"] + ".png"))]
    if manquantes:
        arbre = os.path.join(RACINE, ".tools", "main-" + sha)
        if not os.path.isdir(arbre):
            for vieux in os.listdir(os.path.join(RACINE, ".tools")):  # un seul checkout de main à la fois
                if vieux.startswith("main-"):
                    git("worktree", "remove", "--force", os.path.join(RACINE, ".tools", vieux))
            git("worktree", "prune")
            r = git("worktree", "add", "--detach", arbre, sha)
            if r.returncode != 0:
                sys.exit("Checkout de main impossible : " + r.stderr.strip())
        print(f"Référence : captures de main ({sha}), {len(manquantes)} à prendre…", flush=True)
        prendre(ref, arbre, ",".join(manquantes))
    return ref, sha


def cmd_comparer(args):
    liste = captures(args.noms)
    if not liste:
        sys.exit("Aucune capture ne correspond à --noms.")
    if args.reference:
        ref, origine = os.path.abspath(args.reference), args.reference
    else:
        ref, sha = reference_de_main(args.noms)
        origine = "main (" + sha + ")"
    actuel = os.path.join(RACINE, ".tools", "captures")
    diffs = os.path.join(actuel, "differences")
    print("Captures de la branche…", flush=True)
    prendre(actuel, None, args.noms)
    shutil.rmtree(diffs, ignore_errors=True)
    r = subprocess.run([os.path.join(OUTILS, "godot.sh"), "compare", ref, actuel, diffs] + [c["nom"] for c in liste],
                       capture_output=True, text=True)
    lignes = [l.split("\t") for l in r.stdout.splitlines() if l.count("\t") == 3]
    print(f"\nComparaison avec {origine} :")
    changees = 0
    for nom, etat, part, zone in lignes:
        if etat == "identique":
            print(f"  =       {nom}")
        elif etat in ("nouvelle", "manquante"):
            print(f"  {etat:<7} {nom}")
            changees += 1
        else:
            p = float(part)
            mot = "taille" if etat == "taille" else ("léger" if p < SEUIL_VISIBLE else "CHANGÉE")
            print(f"  {mot:<7} {nom} : {p * 100:.2f} % des pixels, zone {zone}")
            changees += 1
    if len(lignes) != len(liste):
        print(r.stdout[-2000:], r.stderr[-2000:], sep="\n")
        return 1
    print(f"{changees} capture(s) différente(s) sur {len(liste)}." +
          (f" Images de différence : {diffs}" if changees else ""))
    return 0


TAILLES = "1280x720,1920x1080,2560x1080"
NOMS_DEFAUTS = {"chevauchement": "chevauchement", "bulles": "bulles qui se chevauchent", "hors_ecran": "hors de l'écran"}


def auditer_une(c, sortie, tailles):
    """La capture sans écran : la vérification seule, aux tailles demandées. Renvoie (nom, résultats ou None)."""
    out = os.path.join(sortie, c["nom"] + ".png")
    rapport = os.path.join(sortie, c["nom"] + ".interface.json")
    if os.path.exists(rapport):
        os.remove(rapport)
    try:
        subprocess.run([os.path.join(OUTILS, "godot.sh"), "audit-shot", out, "--audit-tailles=" + tailles] + c["args"],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=240)
    except subprocess.TimeoutExpired:
        return c["nom"], None
    if not os.path.exists(rapport):
        return c["nom"], None
    with open(rapport, encoding="utf-8") as f:
        return c["nom"], json.load(f)["resultats"]


def cmd_audit(args):
    """Vérifie l'interface de chaque capture de référence (sans écran : rapide) ; échoue s'il y a un défaut."""
    liste = captures(args.noms)
    sortie = os.path.abspath(args.sortie or os.path.join(RACINE, ".tools", "audit-interface"))
    os.makedirs(sortie, exist_ok=True)
    debut = time.time()
    defauts = 0
    manquantes = []
    jobs = args.jobs or max(1, min(4, os.cpu_count() or 1))
    with ThreadPoolExecutor(max_workers=jobs) as pool:
        for nom, resultats in pool.map(lambda c: auditer_une(c, sortie, args.tailles), liste):
            if resultats is None:
                manquantes.append(nom)
                print(f"ÉCHEC  {nom} : pas de rapport (le jeu n'a pas fini ?)", flush=True)
                continue
            lignes = []
            for r in resultats:
                taille = "x".join(str(int(v)) for v in r["fenetre"])
                for d in r["defauts"]:
                    autre = f" / {d['b']}" if d["b"] else ""
                    lignes.append(f"    {taille:>9}  {NOMS_DEFAUTS.get(d['defaut'], d['defaut'])} : "
                                  f"{d['a']}{autre} ({d['profondeur']} px)")
            defauts += len(lignes)
            print(f"{'ok    ' if not lignes else 'DÉFAUT'} {nom}" + "".join("\n" + l for l in lignes), flush=True)
    print(f"\n{len(liste)} capture(s) × {len(args.tailles.split(','))} taille(s) en {time.time() - debut:.0f} s : "
          f"{defauts} défaut(s), {len(manquantes)} sans rapport. Rapports : {sortie}")
    print("Interface : OK" if defauts == 0 and not manquantes else "Interface : ÉCHEC")
    return 1 if defauts or manquantes else 0


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sous = p.add_subparsers(dest="commande", required=True)
    sous.add_parser("liste").set_defaults(f=cmd_liste)
    pr = sous.add_parser("prendre")
    pr.add_argument("sortie")
    pr.add_argument("--projet")
    pr.add_argument("--noms")
    pr.set_defaults(f=cmd_prendre)
    co = sous.add_parser("comparer")
    co.add_argument("--noms")
    co.add_argument("--reference")
    co.set_defaults(f=cmd_comparer)
    au = sous.add_parser("audit")
    au.add_argument("--noms")
    au.add_argument("--tailles", default=TAILLES)
    au.add_argument("--sortie")
    au.add_argument("--jobs", type=int)
    au.set_defaults(f=cmd_audit)
    args = p.parse_args()
    sys.exit(args.f(args) or 0)


if __name__ == "__main__":
    main()
