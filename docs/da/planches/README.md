# Planches à valider : les personnages de base et les lieux iconiques (ticket #338)

> Décision de l'auteur (04/12/2026, charte `../../direction-artistique.md`, section 6) : **il valide en détail, avant
> que le travail commence, les personnages de base et les lieux iconiques**. Ces planches préparent #313 (générateur
> de personnages), #315 (visages) et #317 (mairie et Grand-Place). Ce sont des **prototypes** : ils fixent une cible
> (silhouettes, signes, couleurs, visages, ambiance), pas les modèles du jeu.

## Comment elles sont faites

- Tout est construit par le code, dans Blender (module Python), avec la chaîne des maquettes de référence :
  - `tools/da/apparences.json` : les personnages **en données** (couleurs, morphologie, coiffure, couvre-chef, signe,
    touche de couleur, expression habituelle) ; prototype de `data/apparences.json` pour #313 ;
  - `tools/da/tete.py` : la **fabrique des personnages** (`../../systemes/14-fabrique-des-personnages.md`, choisie par
    l'auteur après l'essai sur le maire, [essai-tete-maire.png](essai-tete-maire.png)) : la tête est une seule forme
    sculptée (nez, oreilles, orbites, bouche) ; cheveux, sourcils, moustache, barbe, écharpe et gilet sont des zones
    de peau ou de buste épaissies, collées à elles ; les humeurs règlent la même forme ;
  - `tools/da/personnages.py` : le corps, les objets tenus, les **tirages** d'un habitant type, et les **contrôles du
    kit** ;
  - `tools/da/lieux.py` : la mairie à beffroi et la Grand-Place (reprises des maquettes), le carrefour, les signatures ;
  - `tools/da/planches.py` : les rendus (Cycles, processeur) ; `tools/da/assembler.py` : la mise en page, chaque
    planche à côté de sa maquette de référence.
- **Aux cotes de la table** (`scripts/core/proportions.gd`) : chaque personnage fait 1,30 m cheveux compris, sa tête
  0,51 m du menton au haut des cheveux, la main au repos tombe à 0,45 m ; les portes font 1,9 × 0,95 m (la mairie :
  deux battants de 1,9 m), les marches 0,12 m, les assises 0,30 m, les tables 0,55 m.
- **Contrôles du kit** sur les douze personnages : cotes, pied au sol, maillages fermés, aucune face retournée, et
  **rien ne flotte** (chaque pièce touche le corps de proche en proche, à 4 mm près). Rapport :
  [`controles.txt`](controles.txt) (tout passe).
- **Rien ne flotte dans le décor non plus** : chaque pièce des lieux touche le sol ou une chose qui le touche (à 2 cm
  près) ; ce qui n'avait pas de support en a reçu un (potences, tige de selle, hampes scellées…). Place et carrefour :
  0 pièce flottante.
- **Lumière de référence** : celle des maquettes (fin d'après-midi dorée, soleil rasant, ciel du Nord) ; le soir :
  l'heure bleue, fenêtres et lanternes allumées.
- **Caméra de jeu** reproduite à l'identique (`scripts/player/camera_rig.gd` : 4,4 m au-dessus du joueur, 6,8 m
  derrière, visée à 0,8 m, 50° en vertical).

Refaire : `.tools/bpy/bin/python tools/da/planches.py` (une heure environ ; `--rapide` pour un essai, `--seul=fiche_maire`
pour une seule), puis `python3 tools/da/assembler.py`.

## Les planches

| Planche | Ce qu'elle montre | Référence à côté |
|---|---|---|
| [01-roles.png](01-roles.png) | Les quatre rôles (maire, adjoint, secrétaire générale, agent technique), face, trois-quarts, profil, dos | `personnages.png` (colonne « grosse tête ») |
| [02-habitants-1.png](02-habitants-1.png) | Gérard Pinçon, Monique Clocher, Nadia Fibre, Jean-Pierre Opposant, sous quatre angles | `personnages.png` |
| [03-habitants-2.png](03-habitants-2.png) | Sylvie Lavande, Kévin Dumoulin, Bernard Maillet, Thibault Calculo, sous quatre angles | `personnages.png` |
| [04-silhouettes.png](04-silhouettes.png) | Les douze en ombre chinoise, puis en couleur | — |
| [05-vue-de-jeu.png](05-vue-de-jeu.png) | Les douze sur la place, vus de la caméra de jeu, et des détails | `place_grosses_tetes.png` |
| [06-expressions.png](06-expressions.png) | Content, fâché, surpris, hésitant (maire, Monique, Kévin), puis vues de la caméra de jeu | `rapproche_grosses_tetes.png` |
| [07-variantes.png](07-variantes.png) | Le générateur : quatre tirages de deux habitants types, et leurs silhouettes | — |
| [08-grand-place.png](08-grand-place.png) | La mairie à beffroi et la Grand-Place : cadrage de la maquette, caméra de jeu à l'heure dorée et le soir | `place_grosses_tetes.png` |
| [09-grand-place-rapproche.png](09-grand-place-rapproche.png) | Le plan rapproché de la place, à l'heure dorée et le soir | `rapproche_grosses_tetes.png` |
| [10-carrefour.png](10-carrefour.png) | Le carrefour du rond-point avant les travaux : caméra de jeu et plan rapproché, à l'heure dorée et le soir | `place_grosses_tetes.png` |

## Les personnages

Les habitants sont ceux du jeu (`data/habitants.json`). Chacun a **un signe** (objet ou geste) et **une touche de
couleur discrète** qu'on retrouve chez lui.

| Qui | Silhouette et signe | Touche (sur lui · chez lui) |
|---|---|---|
| Le maire | écharpe tricolore, moustache en brosse, bedaine ; il fait le geste | — (l'écharpe suffit) |
| L'adjoint | épis, lunettes carrées, badge au cordon ; mains dans le dos | — (cardigan moutarde de la palette) |
| La secrétaire générale | chignon haut, lunettes rondes, la chemise verte sous le bras | — (blouse bleu-vert de la palette) |
| L'agent technique | casquette, gilet orange à bandes, la pelle | — (tenue olive de la palette) |
| Gérard Pinçon, le doyen | béret, dos voûté, canne, paupières lourdes (il s'endort aux séances) | prune · béret · volets, sa chaise et son chat |
| Monique Clocher, comité des fêtes | permanente rousse, robe ; brandit la maquette de **sa fontaine** | vert sauge · collier · porte, volets, fanions |
| Nadia Fibre, informaticienne | carré noir à frange, tablette allumée | bleu · casque · volets, boîte aux lettres « pas de papier » |
| Jean-Pierre Opposant, ancien maire | feutre, long manteau, **bras croisés** | bordeaux · nœud papillon · porte, volets, plaque « maire honoraire » |
| Sylvie Lavande, agricultrice | chapeau de paille, bottes, fourche sur l'épaule | lavande · foulard · volets de la ferme |
| Kévin Dumoulin, 24 ans | casquette à l'envers, capuche, skate sous le bras | rouge brique · casquette · volets, skate contre le mur |
| Bernard Maillet, boulanger | barbe, tablier fariné, baguettes sous le bras | bleu · liseré du tablier · devanture de la boulangerie |
| Thibault Calculo, bureau d'études | brosse, lunettes au bout du nez, grand plan déplié | vert canard · cravate · plaque « à affiner » |

## Les lieux et les signatures (charte, 3.12)

- **Plein de choses de travers, mais pas toutes** : le panneau d'affichage, le panneau « Ici, bientôt : un
  rond-point », une affiche qui ne tient qu'à un coin, la pile de chemises sur la terrasse, une plaque de rue, le STOP
  de la boulangerie, le panneau du projet et son avenant scotché, le poteau des directions, un cône renversé.
  Droits : la mairie, les maisons, les lampadaires.
- **Plaques de rue émaillées** (noms proposés) : « Grand-Place du Cachet faisant foi », « Rue du Formulaire perdu »,
  « Impasse de la Pièce manquante », « Route du Délai de rigueur », « Rue du Guichet fermé ».
- **Le village raconte ses habitants** : voir le tableau ci-dessus (chaise et chat, fanions, antenne, skate, plaques,
  linge qui sèche, bottes et œufs frais de la ferme, ardoise « La baguette de la mairie : 1,10 € »).
- **Usure « un peu vécu »** : un peu de mousse et de sombre au pied des murs (calculés dans l'espace du monde), volets
  passés par le soleil ; ni fissure ni saleté.
- **L'heure dorée** et **les fenêtres le soir** : un peu plus de la moitié des fenêtres allumées, une silhouette
  derrière un rideau, une télé qui bleuit, le cadran du beffroi éclairé, les lanternes.
- **La mairie** : la porte à deux battants est aux cotes (1,9 m), sous une **imposte vitrée** qui garde le porche
  monumental ; les plans du projet scotchés à une vitre.

## Ce que l'auteur doit trancher

> **Décision de l'auteur (07/12/2026) : planches validées, « OK » pour les 13 recommandations ci-dessous.** Remarque
> ajoutée : les bâtiments ont l'air trop propres ; à reprendre avec les matières (#316) et les maisons (#318), plus
> « vécu » sans aller jusqu'au délabré.

Chaque question a une recommandation ; « OK » valide la recommandation.

1. **Les silhouettes et les signes des douze** (planches 1 à 5) : les valides-tu tels quels ?
   *Recommandation : oui ; #313 les reprend en données (`data/apparences.json`).*
2. **Une seule taille, 1,30 m pour tous** (la table) : la variété passe par la carrure, le ventre, le dos voûté, la
   coiffure, le chapeau et l'objet. *Recommandation : garder 1,30 m pour tous* (portes, mains et tables restent justes ;
   la planche 4 montre que les silhouettes se distinguent sans jouer sur la taille).
3. **Les chapeaux ne comptent pas dans la tête de 0,51 m** (les cheveux, si) : un béret, un feutre ou un chapeau de
   paille dépassent de 1,30 m (jusqu'à 1,42 m environ, bien sous les portes de 1,9 m).
   *Recommandation : oui* (sinon le visage rapetisse sous chaque chapeau).
4. **La secrétaire générale** : la maquette l'habillait en prune avec une chemise orange ; les planches suivent la
   palette du jeu (blouse bleu-vert `SECRETARY_BLOUSE`, chemise verte `FOLDER_GREEN`, le vert des actes de la commune).
   *Recommandation : la palette.*
5. **Des bouches** : les maquettes n'en avaient pas ; la charte veut des bouches marquées (lisibles de la caméra de
   jeu). Les planches leur donnent une bouche en volume, sombre. *Recommandation : oui.*
6. **La touche de couleur chez l'habitant** : ici, les volets (passés) et la porte. Est-ce assez discret ? *Recommandation :
   oui, volets passés et porte ; jamais la façade entière.*
7. **Bernard Maillet devient le boulanger** du carrefour (`data/habitants.json` : « artisan, inquiet pour son commerce
   pendant les travaux » : son commerce est au bord du futur rond-point). *Recommandation : oui.*
8. **L'estaminet de la place** s'appelait « Chez Gérard » dans la maquette, ce qui se confond avec Gérard Pinçon ; les
   planches l'appellent « Le Cachet ». *Recommandation : « Le Cachet ».*
9. **Les noms de rue** proposés ci-dessus : les gardes-tu ? *Recommandation : oui, rangés dans un fichier de données
   (`data/rues.json`) avec #317.*
10. **Le beffroi et la caméra de jeu** : à la caméra actuelle (4,4 m, regard plongeant de 28°), le haut des façades et
    le beffroi sortent du cadre dès qu'on est sur la place (planches 5 et 8). Or la charte veut le beffroi « visible
    de partout ». *Recommandation : sur la place, la caméra relève un peu le regard (réglage du système de caméra,
    avec #317) ; à valider au build.*
11. **La hauteur des étages** : les planches gardent celle de la maquette (2,8 m par étage, deux ou trois étages) ; le
    jeu actuel a des maisons basses (2,3 m de mur). *Recommandation : la maquette, à faire avec #317.*
12. **La caricature des visages** : la nouvelle fabrique (essai validé sur le maire) donne des yeux un peu plus sages
    que la maquette (des boules moins grosses), pour que rien ne flotte et que les lunettes se posent bien.
    *Recommandation : garder ce dosage ; on pourra grossir les yeux au build si les humeurs se lisent mal de loin.*
13. **Les vitrines le soir** (planche 10) : allumées, elles deviennent presque blanches. *Recommandation : une lumière
    plus chaude et plus douce derrière les vitrines, réglée avec la lumière du soir (#317) ; pas de reprise ici.*
