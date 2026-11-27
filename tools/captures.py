#!/usr/bin/env python3
"""Captures de référence du jeu (liste dans tools/captures.json).

    python3 tools/captures.py liste                          nom et arguments de chaque capture
    python3 tools/captures.py prendre SORTIE [--projet DIR]  prend toutes les captures (projet : un autre checkout)

Les captures sont déterministes (temps du jeu à pas fixe, même hasard) : deux séries du même code sont identiques.
"""
import argparse
import json
import os
import subprocess
import sys
import time

OUTILS = os.path.dirname(os.path.abspath(__file__))
LISTE = os.path.join(OUTILS, "captures.json")


def captures():
    with open(LISTE, encoding="utf-8") as f:
        return json.load(f)["captures"]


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


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sous = p.add_subparsers(dest="commande", required=True)
    sous.add_parser("liste").set_defaults(f=cmd_liste)
    pr = sous.add_parser("prendre")
    pr.add_argument("sortie")
    pr.add_argument("--projet")
    pr.set_defaults(f=cmd_prendre)
    args = p.parse_args()
    sys.exit(args.f(args) or 0)


if __name__ == "__main__":
    main()
