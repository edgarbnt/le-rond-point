#!/usr/bin/env bash
# Publie une galerie de captures sur la branche « captures » (ticket #47), utilisé par l'action « Captures ».
#   tools/publier-captures.sh DOSSIER_GALERIE pr-48    remplace pr-48/ par la galerie
#   tools/publier-captures.sh "" pr-48                 retire pr-48/ (PR fermée sans être fusionnée)
#   tools/publier-captures.sh --garder pr-48           PR fusionnée : sa galerie reste dans l'historique
# On garde les galeries des 15 dernières PR fusionnées (les plus anciennes sont retirées).
# La branche ne garde qu'un seul commit (réécrit à chaque fois) : les vieilles images ne s'accumulent pas.
# Elle ne contient que des galeries, jamais de code ; elle ne se fusionne pas.
set -euo pipefail
src="$1"
dest="$2"
HISTORIQUE=15
REPO="${REPO:?}"
url="${CAPTURES_REMOTE:-https://x-access-token:${GH_TOKEN:?}@github.com/${REPO}.git}"  # (CAPTURES_REMOTE : essais locaux)
work="$(mktemp -d)"

if git ls-remote --exit-code --heads "$url" captures >/dev/null 2>&1; then
  git clone -q --depth 1 --branch captures "$url" "$work"
else
  git init -q "$work"
  git -C "$work" checkout -q -b captures
  git -C "$work" remote add origin "$url"
fi
cd "$work"
if [ "$src" = "--garder" ]; then
  [ -d "$dest" ] && date -u +%Y-%m-%d > "$dest/FUSIONNEE"
  # n'en garder que les plus récentes
  ls -d pr-*/FUSIONNEE 2>/dev/null | cut -d/ -f1 | sort -t- -k2 -n -r | tail -n +$((HISTORIQUE + 1)) | xargs -r rm -rf
else
  rm -rf "$dest"
  if [ -n "$src" ]; then
    cp -r "$OLDPWD/$src" "$dest"
  fi
fi

# page d'accueil de la branche : la galerie de main et celles des PR ouvertes
{
  echo "# Galeries de captures du jeu"
  echo
  echo "Publiées automatiquement par l'action « Captures » (ticket #47). Rien à modifier à la main."
  echo
  [ -d main ] && echo "## [Dernière version de \`main\`](main/README.md)" && echo
  echo "## PR en cours"
  echo
  for d in $(ls -d pr-* 2>/dev/null | sort -t- -k2 -n -r); do
    [ -f "$d/FUSIONNEE" ] && continue
    echo "- [PR #${d#pr-}](${d}/README.md) · [la PR](https://github.com/${REPO}/pull/${d#pr-})"
  done
  echo
  echo "## Historique : les ${HISTORIQUE} dernières PR fusionnées"
  echo
  for d in $(ls -d pr-* 2>/dev/null | sort -t- -k2 -n -r); do
    [ -f "$d/FUSIONNEE" ] || continue
    echo "- [PR #${d#pr-}](${d}/README.md), fusionnée le $(cat "$d/FUSIONNEE") · [la PR](https://github.com/${REPO}/pull/${d#pr-})"
  done
} > README.md

git config user.name "github-actions[bot]"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
git checkout -q --orphan nouvelle
git add -A
git commit -q -m "Galeries de captures (${dest})"
git branch -M nouvelle captures
for i in 1 2 3; do
  git push -q -f origin captures && break
  sleep $((i * 5))
done
echo "Publié : https://github.com/${REPO}/tree/captures/${dest}"
