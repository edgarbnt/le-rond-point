# Système · Menus, options et builds

> Chantier Q7 (et l'onglet Options du carnet dès Q3).

## Les écrans

- **Menu principal** : le village en fond (caméra qui tourne lentement au-dessus du carrefour), le logo panneau
  routier, « Nouvelle partie », « Continuer », « Rejoindre », « Options », « Quitter ».
- **Lobby** : les joueurs, leur rôle et leur couleur, « On connaît déjà le tuto », « Prêt ».
- **Pause** (Échap) : en coop, le monde **continue** ; menu « Reprendre », « Options », « Retour au menu ».
- **Options** (aussi dans le carnet) :

| Onglet | Réglages |
|---|---|
| Image | Qualité (auto, bas, moyen, haut), résolution, plein écran, synchronisation verticale, limite d'images, échelle d'interface |
| Son | Général, musique, ambiance, effets, voix |
| Commandes | Toutes les touches réassignables (clavier, manette), sensibilité et inversion de la caméra, secousses de caméra (oui / non) |
| Jeu | Vitesse d'écriture des dialogues, rappels du tuto (oui / non) |

Tout est retenu dans `user://reglages.cfg` (existe déjà pour le plein écran).

## La manette

Tout se joue à la manette : glyphes de manette dans la liste d'actions quand on l'utilise (bascule automatique),
navigation des menus et du carnet au stick, vibrations légères sur les chocs (désactivables).

## Les builds

| Plateforme | Format | Note |
|---|---|---|
| Windows | `.exe` + `.pck` | Testé sur le PC (RX 5600 XT) |
| Mac (Apple Silicon) | `.app` dans un `.zip` | Non signé au début : ouvrir par clic droit → Ouvrir la première fois |
| Linux | `.x86_64` dans un `.tar.gz` | Ce qu'on fait déjà |

Les trois builds rejoignent la même partie en réseau local. Un build est produit à la fin de chaque grand chantier.

## Robustesse

- Un joueur qui se déconnecte : son personnage s'endort sur place (drôle), il peut revenir le reprendre.
- L'hôte qui quitte : les autres reviennent au menu avec un message clair, la partie est sauvegardée chez l'hôte.
- Sauvegarde automatique à chaque étape de la quête et toutes les 2 minutes.

## Tests

- Chaque option s'applique et se relit après redémarrage.
- Test de coop : déconnexion et retour d'un joueur.
- Les trois exports se construisent en CI.
