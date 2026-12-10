# Plan de production

> **Document de référence entre les sessions.** Les paliers ici, les tâches détaillées dans les **tickets GitHub**
> (un jalon par palier). Ce fichier ne descend pas plus bas que les cases ci-dessous.
> À lire en début de session, à mettre à jour en fin de session
> (cases cochées, statut des paliers, section « Où on en est »). L'historique détaillé est dans [`journal.md`](journal.md).
>
> Légende : ✅ terminé · 🔄 en cours · ⏳ à faire · ⏸ en pause. Chaque palier a un critère « **Terminé quand** »
> vérifiable : on ne coche pas un palier tant que ce critère n'est pas rempli.

## Où on en est

| | |
|---|---|
| **Dernière mise à jour** | 10/12/2026 |
| **Palier en cours** | **Refonte qualité** (décision de l'auteur du 02/12/2026) : grands chantiers Q1 à Q7, voir [`systemes/README.md`](systemes/README.md). L'échéance du 06/12 est abandonnée. |
| **Prochaine action** | Q1 à Q5, Q5a, Q5b et **Q5c · Clarté et carte** faits ; build 0.3.0 envoyé à l'auteur le 09/12. Son retour : trop d'interactions encore, la carte ne s'ouvre pas avec M (clavier AZERTY), convaincre n'est pas clair, trop de demandes à la fois, dialogues pauvres et partagés, voitures qui traversent les personnages, scintillement. **Q5d · Le jeu qui comprend** (`systemes/18-le-jeu-qui-comprend.md`, tickets #381 à #387) : la carte sur la lettre M (#381), l'action voulue (#382), convaincre (#383), une demande à la fois (#384) chacun sa voix (#385), les voitures attentives (#386) et rien ne scintille (#387) faites ; build 0.4.0 envoyé à l'auteur le 10/12. Son retour : « c'est toujours pas ça », aller crescendo ; conseil bloqué (#397, corrigé), curseur de la carte, scintillement, voitures dans le réverbère. **Q5e · Trois touches** (`systemes/19-trois-touches.md`, tickets #402 à #404) : trois touches, lire tout seul (#402), une étiquette à l'arrêt (#403) avec les bugs #398 à #400, et le crescendo (#404) faits ; build 0.5.0 envoyé à l'auteur le 10/12 : on attend son retour. |
| **Version du jeu** | 0.3.0 |
| **État des tests** | 636 tests automatiques + test de coop + parties scriptées (chapitre 1 à 2) + audit d'interface + joueur virtuel sur tout le chapitre (fini en 15 min environ, au plus 47 s sans progrès, 0 défaut d'interface ; en CI) : tout passe |

## Vue d'ensemble

| Palier | Contenu | Statut |
|---|---|---|
| P0 | Préproduction (concept, cadrage, procédures, fiches, DA) | ✅ |
| P1 | Socle technique (Godot, village, déplacement, coop locale) | ✅ |
| P2 | Outillage qualité (journaux, bugs, tests, débogage, plan, organisation GitHub) | ✅ |
| P3 | Nouveau look (DA dans Godot) | ✅ |
| P4 | Objets physiques et chaos, synchronisés en coop | ✅ |
| P5 | Documents, quêtes en données, « C'est vrai ? » | ✅ |
| P6 | Tranche verticale : cinématique + journée 1 (élections) jouable | ✅ |
| P7 | Lobby, rôles, solo (stagiaire), sauvegarde | ✅ |
| R1 | Grands personnages : corps détaillé, village à l'échelle, éphéméride à la date réelle | ✅ |
| R2 | Monde ouvert : relations, quêtes à découvrir, village vivant, liberté | ✅ |
| R3 | Graphismes B « formes et courbes » : maisons, bâtiments, véhicules, nature et mobilier | ✅ |
| R4 | Décor robuste : contrôle géométrique automatique, règles par type, construction par accroche | ✅ |
| C1 | Chapitre 1 : le rond-point, jouable à 2 de bout en bout (décision du 01/12/2026) : parcours fait, la suite passe dans la refonte | ✅ |
| **Q1** | **Image et sensations** : Forward+, réglages de qualité, lumière, `Feel`, `UiMotion`, tests d'interface | 🔄 |
| Q2 | Prise en main : liste d'actions, conversations sur E, écran propre et interface progressive, ouverture et carton (fait : #262) | 🔄 |
| Q3 | Carnet du maire et carte : cibles de mission, popularité et budget hors de l'écran | ⏳ |
| Q4 | Son : bruitages, ambiances, voix, musique | ⏳ |
| Q5 | Le chapitre de bout en bout : 8 quêtes finies, rôles, conseil, chantier et inauguration mis en scène | ✅ |
| Q5c | Clarté et carte : carte d'étape, ligne d'objectif, une action à la fois, la parole en ordre, la carte du village (décision du 09/12/2026) | ✅ |
| Q5d | Le jeu qui comprend : l'action voulue et les petites actions, la carte sur M, convaincre, une demande à la fois, une voix par habitant, voitures attentives, rien ne scintille (retour sur 0.3.0, 09/12/2026) | ✅ |
| Q5e | Trois touches : Faire, Poser, Lancer ; lire tout seul ; une étiquette à l'arrêt ; le crescendo (retour sur 0.4.0, 10/12/2026) | ✅ |
| Q6 | Le village : un peu plus grand, dense, vivant | ⏳ |
| Q7 | Menus, options, manette, builds Windows, Mac et Linux, robustesse du réseau | ⏳ |
| P8 | Acte « Le projet » (journées 2 – 3) : remplacé par C1 | ⏸ |
| P9 | Acte « Le budget » (journée 4) | ⏸ |
| P10 | Acte « Le marché public » (journées 5 – 6) | ⏸ |
| P11 | Acte « Les autorisations » (journée 7) | ⏸ |
| P12 | Acte « Les travaux » (journées 8 – 9) | ⏸ |
| P13 | Inauguration, épilogue, bilan et trophées | ⏸ |
| P14 | Systèmes transverses : demandes courantes, imprévus, lettres de retour | ⏳ |
| P15 | Audio : musique, charabia, bruitages | ⏳ |
| P16 | Steam : lobbies, invitations, succès | ⏳ |
| P17 | Vérification juridique complète (toutes les règles sur Légifrance) | ⏸ |
| P18 | Finitions : options, accessibilité, performances, traduction anglaise | ⏳ |
| P19 | Démo Steam et tests avec de vrais joueurs | ⏳ |
| P20 | Sortie | ⏳ |

> Depuis le 02/12/2026, le travail suit la **refonte qualité** (Q1 à Q7), décrite dans [`gdd.md`](gdd.md) et
> [`systemes/README.md`](systemes/README.md) (critères « Terminé quand » de chaque chantier). Les paliers P8 à P20
> restent ci-dessous comme historique et réserve : ce qu'ils contenaient d'utile est repris dans Q1 à Q7.

---

## P0 · Préproduction ✅

- [x] Recherche d'idées, choix du concept
- [x] Prototypes web : 6 pistes graphiques, fusion D×B, prototype jouable
- [x] Cadrage des règles (`cadrage.md`)
- [x] Rôles et mécaniques (`roles-et-mecaniques.md`)
- [x] Procédures sourcées (`procedures.md`, `data/regles.json`)
- [x] Histoire, prologue, épilogue
- [x] 12 fiches d'étape (`fiches/`)
- [x] Direction artistique (`direction-artistique.md` + planche)

**Terminé quand** : chaque étape de la partie a sa fiche, la DA est validée. ✔

## P1 · Socle technique ✅

- [x] Projet Godot 4.5, rendu Compatibility, contrôles ZQSD/WASD/manette
- [x] Village porté du prototype, vue en coupe de la mairie
- [x] Joueur 3e personne, caméra
- [x] Coop en réseau local jusqu'à 4 (menu, apparition, synchronisation)
- [x] Tests automatiques, test de coop, captures sans écran, CI GitHub Actions
- [x] Git LFS

**Terminé quand** : deux joueurs se voient bouger en réseau local, tests verts en CI. ✔

## P2 · Outillage qualité ✅

- [x] Journal de partie (`Log`) : fichier par partie, niveaux, catégories, capture des erreurs du moteur
- [x] Rapport de bug F8 : capture, journal, état de la partie
- [x] Affichage de débogage F3
- [x] Modèles de tickets GitHub (bug, idée)
- [x] Captures de référence (`tools/godot.sh captures`), lecture du dernier journal (`tools/godot.sh journaux`)
- [x] Plan (ce fichier), journal de bord, document qualité, protocole de session dans `CLAUDE.md`
- [x] Vérifier la CI sur GitHub après ces ajouts
- [x] Organisation GitHub : jalons (un par palier), étiquettes, modèle de PR, fusion automatique si les tests sont verts
- [x] Droits de décision et circuit ticket → branche → PR dans `CLAUDE.md`

**Terminé quand** : un bug peut être signalé avec F8 et joint à un ticket ; chaque session sait où on en est en lisant ce fichier.

## P3 · Nouveau look ✅

- [x] Personnages à grosse tête (proportions de la planche), attributs de rôle (écharpe, badge, chemise verte, gilet)
- [x] Visages peints : textures par expression (content, énervé, endormi, paniqué, fier), changement en jeu
- [x] Lumière selon l'heure (matin, midi, fin d'après-midi) et palette selon la saison
- [x] Interface papeterie : éphéméride, post-it, fiche cartonnée (budget, popularité), étiquette d'action
- [x] Bulles de dialogue tapées à la machine
- [x] Logo panneau routier dans le menu
- [x] Captures de référence mises à jour (`tools/godot.sh captures` : 10 vues, dont l'interface complète)

**Terminé quand** : les captures de référence ressemblent à la planche de DA. ✔
Écarts restants, non bloquants, en tickets : pluie (#15), ombres et ciel (#23), logo badge et icône (#25) en P18 ;
date de l'éphéméride selon la journée (#24) en P6.

## P4 · Objets physiques et chaos ✅

- [x] Objets portables : prendre, porter (outil en main + pile dans les bras), poser, lancer (#26, #27, #28)
- [x] Pile qui vacille, chute au-delà d'environ 6 documents dans un virage (#29)
- [x] Bousculade : chute en poupée de chiffon, on lâche tout (#30)
- [x] Le tampon : viser, tamponner n'importe quoi (documents, collègues) (#31)
- [x] Synchronisation réseau (l'hôte fait autorité sur les objets) (#26, puis dans chaque ticket)
- [x] Statistiques pour les trophées (chutes, lancers, coups de tampon) (#32)
- [x] Chaises de bureau à roulettes (#35)
- [x] Émotes : applaudir, râler, montrer du doigt (ping), klaxon (#36)
- [x] Test automatique : un objet lancé par le client arrive au même endroit chez l'hôte (#28 ; partie à 2 et clôture : #33)

**Terminé quand** : à 2 en réseau, on se lance un dossier, on se bouscule, on se tamponne, et c'est drôle. ✔
Vérifié par `tools/godot.sh partie-a-deux` (en CI) ; « c'est drôle » se juge sur la série de captures (`SERIE=dossier`).

## P5 · Documents et quêtes en données ✅

- [x] Modèle de document : type, chemise de couleur, cases (champs, signature, tampon, date, agrafe) (#58)
- [x] Vue rapprochée d'un document (formulaire avec ses cases) (#59)
- [x] Mini-jeux courts : signer, tamponner, remplir un champ (#60)
- [x] Format de quête en données (étapes, conditions, pièces, PNJ) + moteur de quêtes (#61, format : `docs/quetes.md`)
- [x] Courrier, envois, retours différés (lettres de retour) (#62)
- [x] « C'est vrai ? » branché sur `data/regles.json` (seules les règles affichables) (#63)
- [x] Pense-bête alimenté par la quête en cours, indices de la secrétaire générale (#64)
- [x] Portage de la quête DETR du prototype comme premier essai (#65)
- [x] Tests : une quête se termine par un chemin scripté ; un document incomplet revient (#61, #62, #65 ; clôture : #66)

**Terminé quand** : la quête DETR se joue de bout en bout à partir de fichiers de données. ✔
Vérifié par `tools/godot.sh partie-detr` (en CI) ; série de captures avec `SERIE=dossier`.

## P6 · Tranche verticale : journée 1 ✅

- [x] Système de journées (horloge, ouverture, pause déjeuner, ellipses, éphéméride) (#76, avec #24)
- [x] Défis secrets entre coéquipiers, un par joueur et par journée (#37)
- [x] Pause déjeuner jouable : pétanque, boulettes de papier (#38)
- [x] Argument de débogage pour aller directement à une journée (`--jour=5`) (#76)
- [x] Cinématique dans la voiture (#77)
- [x] Campagne (tutoriel intégré) (#78)
- [x] Bureau de vote, dépouillement, installation du conseil (#79)
- [x] Popularité de départ calculée (#80)
- [x] Captures et partie scriptée automatique de la journée 1 (#81)

**Terminé quand** : on joue la journée 1 à 2 ou 4, du lancement à « Six mois plus tard… ». ✔
Vérifié à 2 par `tools/godot.sh partie-journee1` (en CI) ; série de captures avec `SERIE=dossier`.

## P7 · Lobby, rôles, solo, sauvegarde ✅

- [x] Lobby : choix des rôles, personnalisation (prénom, apparence) (#90)
- [x] Répartition automatique des rôles à 2 et 3 joueurs (#91)
- [x] Solo : tous les pouvoirs + stagiaire PNJ (#93)
- [x] Pouvoirs exclusifs appliqués (signature, ordinateur ; engins et accueil avec leurs mécaniques) (#92)
- [x] Sauvegarde entre les journées (reprendre une partie) (#94) ; clôture : #95

**Terminé quand** : une partie démarre à 1, 2, 3 ou 4 joueurs avec les bons rôles. ✔
Vérifié par `tools/godot.sh partie-roles` (en CI).

## R1 · Grands personnages ✅

Décision de l'auteur (30/11/2026, maquette #114) : des personnages plus grands et plus précis (« niveau 3, grand »),
un village à leur échelle, et l'éphéméride à la date réelle. Tickets #115 à #117.

- [x] Personnages grands et détaillés par défaut (#115)
- [x] Village à l'échelle des grands personnages (#116)
- [x] Éphéméride à la date réelle (#117)

## R2 · Monde ouvert ✅

Décision de l'auteur (30/11/2026) : un jeu très ouvert, « à la GTA » : moteur de relations, quêtes à découvrir,
village plus grand et vivant, liberté totale (la quête principale n'est jamais obligatoire). Changement du cadrage :
d'abord une fiche de conception à valider (#118), puis les tickets.

- [x] Fiche de conception `docs/fiches/12-monde-ouvert.md` (#118), validée avec les réponses de l'auteur
- [x] Habitants en données (#123)
- [x] Moteur de relations (#124)
- [x] Répliques selon la relation (#125)
- [x] Popularité = relations (#126)
- [x] Plusieurs quêtes, découverte et carnet (#127)
- [x] Trois premières quêtes secondaires (#128)
- [x] Quatre quêtes secondaires de plus, week-end et fêtes (#133)
- [x] Trois dernières quêtes secondaires : 10 en tout (#134)
- [x] Emplois du temps des habitants (#129)
- [x] Village agrandi : église, boulangerie, café-tabac (#130)
- [x] Véhicules conduisibles (#131)
- [x] Rumeurs (#132)
- [x] Reprise d'une partie à la date réelle (#136)
- [x] Partie d'une heure ou libre (#135)

## R3 · Graphismes B ✅

Décision de l'auteur (30/11/2026, maquette #150) : le visuel **B « formes et courbes »** : moins cubique, plus
précis, dans la même direction artistique (matière peinte, palette, sans contour), à la hauteur des nouveaux
personnages. Tickets #152 à #155.

- [x] Les maisons (#152)
- [x] Mairie, église et lieux visitables (#153)
- [x] Les véhicules (#154)
- [x] Nature et mobilier (#155)

## R4 · Décor robuste ✅

Demande de l'auteur (30/11/2026) : s'assurer **par le calcul** qu'aucune pièce du décor ne traverse une autre, ne
flotte ou ne scintille, sans juger des captures à l'œil. Tickets #160 à #164.

- [x] Contrôle géométrique automatique : `tools/godot.sh decor` (#160)
- [x] Règles par type d'objet (#161)
- [x] Véhicules par accroche, zéro erreur (#162)
- [x] Maisons et mobilier : zéro erreur (#163)
- [x] Mairie et lieux visitables : zéro erreur (#167)
- [x] Comparaison automatique des captures (#164)

## C1 · Chapitre 1 : le rond-point 🔄

Décision de l'auteur (01/12/2026, `docs/cadrage.md`) : le but est de construire et d'améliorer sa ville, en monde
ouvert ; le rond-point est le chapitre 1. Plus de législation réelle. Échéance : **dimanche 06/12/2026**.
Jalon « C1 · Chapitre 1 : le rond-point », tickets #171 à #178.

**Terminé quand** : une partie à 2 se joue de la cinématique jusqu'au rond-point fini et inauguré, avec des quêtes
secondaires faites en route et tout le village explorable (partie scriptée à 2 en CI : « Chapitre 1 : OK »).

- [x] Retirer la législation du parcours (#171)
- [x] Quête « Le rond-point » : l'idée et le soutien des habitants (#172)
- [x] Le conseil municipal simplifié : le vote du projet (#173)
- [x] Financer le rond-point (#174)
- [x] Le chantier : baliser et creuser (#175)
- [x] Le chantier : bordures, enrobé, centre (#176)
- [x] Inauguration et fin du chapitre 1 (#177)
- [x] Partie à 2 du chapitre 1 de bout en bout (#178)
- [x] La voiture de la cinématique ne traverse plus ses passagers (#191)
- [x] Retirer les derniers vestiges de l'ancien cadrage, cinématique réécrite (#197)
- [x] Supprimer définitivement l'élection et les anciennes quêtes de test (#200) ; corrigé : le projet glissé dans
  une boîte aux lettres ne comptait pas
- [x] Un vrai cycle jour et nuit, accéléré (#199) : 24 h en 24 min en partie libre, nuit bleutée, lampadaires et
  fenêtres allumés, habitants rentrés (quelques-uns au café), guichet « FERMÉ » la nuit
- [x] Les bulles ne se chevauchent plus ; au clic, l'écran de dialogue en grand (#193)
- [x] Lire la feuille du projet avec [V] : un vrai tract, « [V] lire » quand on porte un document (#204)
- [x] Des quêtes plus variées et plus longues (#205) : 6 nouvelles quêtes de 3 à 4 étapes (chercher, accompagner,
  porter à deux, gestes, choix, conversations), le tracteur rallongé
- [x] Reparler aux habitants : du neuf, des choix, aider ou envoyer bouler, promesses ; rentrer dormir la nuit (#206)
- [x] Des actions à deux et des gestes variés sur les touches (#207) : maintenir, marteler, alterner, suite de touches ;
  postes à deux ; charges lourdes à porter à deux (le piano de Monique)
- [x] La cinématique : voir le bouchon (#218) ; la file au carrefour, leur arrivée, le STOP, les klaxons
- [x] Retirer le stagiaire (#216) : il gênait plus qu'il n'aidait (retour de l'auteur)
- [x] Un tutoriel progressif : le mode d'emploi, la distribution des prospectus guidée (#217)
- [ ] Une vraie partie à 2 jouée par l'auteur, et ses corrections
- [x] Export Linux (#212) : `tools/godot.sh export-linux`, vérifié ici (lancement, données, partie à deux en réseau)
- [ ] Export Windows et partie en réseau local (#196), au dernier moment

Après dimanche (tickets « idée ») : #180 (répliques par un modèle local), #184 (micro-quêtes), #185 (maintenir,
marteler, à deux), #186 (village organique), #194 (habitants à verbes), #195 (objets du village).

## P8 à P13 · Les actes ⏸ (remplacés par C1 le 01/12/2026)

P8 (« Le projet ») : tickets #102 à #107. Fait : #106 (comptage du trafic, plan de situation), #102 (convocation du conseil), #103 (conseillers et lubies).

Pour chaque acte, la fiche correspondante (`docs/fiches/`) sert de cahier des charges. Liste type :

- [ ] Lieux et PNJ (avec leurs lubies)
- [ ] Documents et quête de l'acte (en données)
- [ ] Mini-jeux propres à l'acte
- [ ] Ce qui peut rater et lettres de retour
- [ ] Imprévus propres, bêtises et easter eggs
- [ ] Équilibrage (budget, popularité, durée ~5 min par journée)
- [ ] Partie scriptée automatique de l'acte + captures

| Palier | Acte | Fiche |
|---|---|---|
| P8 | Le projet | `fiches/02-le-projet.md` |
| P9 | Le budget (table aux cubes) | `fiches/03-le-budget.md` |
| P10 | Le marché public (course au recours) | `fiches/04-le-marche-public.md` |
| P11 | Les autorisations (déviation) | `fiches/05-les-autorisations.md` |
| P12 | Les travaux (réception) | `fiches/06-les-travaux.md` |
| P13 | Inauguration, épilogue, bilan, trophées | `fiches/07-…`, `fiches/11-…` |

**Terminé quand** (chaque acte) : il se joue de bout en bout à 1 et à 4 joueurs, sans blocage, en 5 à 10 minutes par journée.

## P14 · Systèmes transverses ⏳

- [ ] Demandes courantes (`fiches/08`) : file d'attente, patience, catalogue
- [ ] Imprévus (`fiches/09`) : tirage, règles, catalogue
- [ ] Lettres de retour (`fiches/10`) : modèle, personnalisation avec des détails de la partie

## P15 · Audio ⏳

- [ ] Voix en charabia par personnage
- [ ] Musique (fanfare, bal musette), tempo d'urgence
- [ ] Bruitages : tampon, papier, photocopieuse, chute, klaxon

## P16 · Steam ⏳

- [ ] Compte Steamworks et page du jeu (par l'auteur)
- [ ] GodotSteam : lobbies, invitations d'amis, transport réseau
- [ ] Succès (repris des trophées)

## P17 · Vérification juridique ⏳

- [ ] Relire sur Légifrance chaque règle `source_officielle` → `verifie`
- [ ] Sourcer ou retirer chaque règle `a_verifier`
- [ ] Sourcer les points « à sourcer » des fiches (bureau de vote, préséances, buvette, etc.)

**Terminé quand** : `data/regles.json` ne contient plus de règle affichée sans statut `verifie`.

## P18 à P20 · Finitions, démo, sortie ⏳

- [ ] Options (graphismes, son, touches), accessibilité (tailles de texte, daltonisme pour les chemises)
- [ ] Performances (cible : 60 i/s sur une machine modeste et le Steam Deck)
- [ ] Traduction anglaise
- [ ] Démo Steam (journée 1, éventuellement 2), tests avec de vrais joueurs, corrections
- [ ] Sortie

---

## Décisions et documents de référence

`cadrage.md` (décisions) · `roles-et-mecaniques.md` · `fiches/` · `procedures.md` · `direction-artistique.md` · `qualite.md`
