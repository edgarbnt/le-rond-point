# Système · Les sensations (« le jeu répond »)

> Chantier Q1 pour la bibliothèque, puis chaque chantier l'utilise. C'est ce qui sépare un jeu « travaillé » d'un
> prototype : **chaque action du joueur produit un retour qu'on voit et qu'on entend**.

## La règle

Toute action de la liste d'actions (voir `01-interactions.md`) déclare son retour : **animation** du personnage,
**son**, et selon le cas **particules**, **secousse** de caméra, **mouvement d'interface**. Un test refuse une action
sans retour.

| Action | Animation | Son | En plus |
|---|---|---|---|
| Prendre | Le personnage se penche, tend le bras | Froissement / objet selon la matière | L'objet « saute » dans la main (petit rebond) |
| Poser | Il se penche, dépose | Petit choc selon la matière | Poussière légère |
| Glisser dans une boîte | Il enfonce la feuille dans la fente | Clapet de la boîte | Le drapeau de la boîte se lève ; ligne rayée sur le pense-bête |
| Donner | Il tend la feuille, l'habitant la prend | « Merci » en charabia | Petit cœur ou point d'interrogation selon la réaction |
| Lancer | Élan, bras qui fouette | Souffle | Arc de visée, impact |
| Tamponner | Bras levé, frappe | **Clac** sonore | Secousse légère, encre qui gicle |
| Bousculer | Épaule en avant | Choc + cri en charabia | Le copain part en culbute, ses feuilles volent |
| Courir | Penché, bras plus amples | Pas plus rapides | Petits nuages de poussière |

## La bibliothèque `Feel`

`scripts/core/feel.gd` : de petites fonctions qu'on appelle partout, réglées une fois pour toutes.

- `Feel.pop(node)` : petit rebond d'échelle (1 → 1,15 → 1 en 0,2 s).
- `Feel.squash(node, axis)` : écrasement à l'atterrissage, à l'impact.
- `Feel.shake(strength)` : secousse de la caméra du joueur local (faible par défaut, réglable dans les options,
  désactivable).
- `Feel.burst(kind, at)` : particules (`poussiere`, `papier`, `encre`, `etincelles`, `coeurs`, `feuilles`) en
  `GPUParticles3D` partagées.
- `Feel.hitstop(seconds)` : micro-arrêt (0,05 s) pour les chocs forts (tampon, bousculade).

## Les mouvements d'interface `UiMotion`

`scripts/ui/ui_motion.gd` : toutes les apparitions et disparitions d'interface passent par là, avec les mêmes
durées et courbes (cohérence = impression de soin).

| Mouvement | Durée | Courbe |
|---|---|---|
| Entrer (glisser + fondu) | 0,2 s | sortie douce (ease out back léger) |
| Sortir | 0,15 s | ease in |
| Mettre en avant (pulse) | 0,3 s | ease in out |
| Compter (un nombre qui change : +3 popularité) | 0,6 s | ease out, chiffres qui défilent |

Rien n'apparaît ni ne disparaît d'un coup.

## Les animations des personnages

Elles restent procédurales (`world/person_model.gd`), mais gagnent : **anticipation** (on se prépare avant de
lancer), **poids** (le corps suit avec un léger retard), **gestes d'interaction** (se pencher, tendre, enfoncer,
frapper), **regard** (la tête se tourne vers la cible de l'action et vers celui qui parle).

## Tests

- Chaque `InteractionAction` déclare `feedback` (non vide) : test sur toutes les actions de la partie scriptée.
- Pur : les courbes de `UiMotion` et `Feel.pop` (valeurs aux instants clés).
- Captures : un instant au milieu de chaque geste (prendre, glisser, donner, tamponner).
