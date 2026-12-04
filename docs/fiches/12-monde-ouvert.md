# Fiche 12 · Le monde ouvert

> Demande de l'auteur (30/11/2026) : « un jeu très très ouvert, où on peut découvrir des quêtes, où énormément de
> choses sont à découvrir en dehors de la quête principale, un peu comme GTA ; un moteur de relations très complet ».
> L'auteur a retenu les quatre chantiers : **moteur de relations**, **quêtes à découvrir**, **village plus grand et
> vivant**, **liberté totale**. Cette fiche propose comment les faire ; rien n'est codé avant sa validation.
> Les points marqués **❓** attendent une réponse de l'auteur.

## L'idée en une phrase

Bourg-les-Dossiers devient un **petit monde ouvert** : on peut passer ses journées à faire avancer le rond-point… ou
à aider la boulangère, se brouiller avec le voisin, découvrir pourquoi la cloche de l'église sonne à 13h12, organiser
la fête du village. Le rond-point reste le fil rouge, **jamais une obligation**.

## Ce que ça change dans le cadrage

| Décision actuelle (`cadrage.md`) | Proposition |
|---|---|
| « Une seule grande quête : le rond-point » | Le rond-point est la **quête principale** ; autour, des dizaines de **quêtes secondaires à découvrir**. |
| « Partie d'environ 1 heure », une dizaine de journées | **Partie libre** : on joue autant de journées qu'on veut ; le rond-point se termine en ~10 journées si on s'y tient. ❓ Garder un mode « partie d'une heure » à côté (démo, soirées) ? |
| « Défis secrets : les seules quêtes secondaires » | Les défis secrets restent (entre coéquipiers) ; s'y ajoutent les quêtes des habitants. |
| Les journées passent à 17h (ellipse) | Inchangé : une journée de ~5 min. Mais les **délais** de la quête principale ne bloquent jamais le reste. |
| Guidage « pense-bête + découverte » | Le pense-bête garde la quête principale ; un **carnet** (onglets) liste les quêtes découvertes et les habitants connus. |

## 1. Le moteur de relations

Chaque habitant (PNJ) a une **relation avec chaque joueur**, et une relation avec **l'équipe municipale** dans son
ensemble (ce qui se dit au café).

| Mesure | De | À | Ce qui la fait bouger |
|---|---|---|---|
| **Sympathie** | -100 | +100 | Rendre service, saluer, l'aider dans sa quête (+) ; le bousculer, le tamponner, lui jeter un dossier, l'oublier (−) |
| **Confiance** | 0 | 100 | Tenir ses promesses (quête finie à temps), les documents remplis sans erreur (+) ; promesse non tenue (−) |
| **Dette** | — | — | « Je vous dois un service » : un habitant aidé rend la pareille une fois (prêter son tracteur, témoigner au conseil) |
| **Souvenirs** | — | — | Les 3 dernières choses marquantes que le joueur lui a faites (« Vous m'avez tamponné le front mardi. ») |

Ce que la relation change :
- **Ce qu'il dit** : salutations, répliques, rumeurs ; il cite ses souvenirs (drôle et personnel).
- **Ce qu'il accepte** : un habitant fâché refuse de signer la pétition, un ami prête son échelle.
- **Le conseil municipal** : les conseillers sont des habitants comme les autres ; la jauge « pour / contre » (#103)
  devient une vue de leur relation.
- **La popularité** devient la **moyenne des relations** des habitants avec l'équipe (au lieu d'une jauge à part).
  ❓ D'accord pour fondre la popularité dans les relations ?
- **Les rumeurs** : ce qu'un joueur fait devant témoins se répand (« Il paraît que le maire a dormi sur son bureau »),
  et touche un peu la relation des autres habitants.

Les habitants ont aussi **des relations entre eux** (amis, brouillés, cousins) : aider l'un peut fâcher l'autre.

Données : `data/habitants.json` (personnalité, relations entre eux, goûts : « aime les tracteurs, déteste les
pigeons ») ; état synchronisé par l'hôte et enregistré dans la sauvegarde.

## 2. Les quêtes à découvrir

Le moteur de quêtes (P5) sait déjà lire des quêtes en données : on l'étend à **plusieurs quêtes en même temps**.

Comment on les découvre (jamais sur une carte avec un point d'exclamation) :
- **En parlant** aux habitants (« Mon chat est sur le toit de l'église depuis mardi »).
- **En fouillant** : une lettre oubliée au fond d'une bannette, un registre de 1952 dans le grenier de la mairie.
- **En étant au bon endroit au bon moment** : la cloche qui sonne à 13h12, un tracteur en panne le jeudi.
- **Par les relations** : un habitant ami vient de lui-même demander de l'aide.
- **Par les rumeurs** du café.

Format : `data/quetes/*.json`, comme aujourd'hui, plus un **déclencheur** (`decouverte` : parler à, lire, être à tel
endroit à telle heure, relation ≥ N) et une **récompense** (relation, dette, objet, document, succès).

Premières idées, dans l'esprit du jeu (vraies procédures quand il y en a, sourcées comme toujours) :

| Quête | Découverte | Ce qu'on fait |
|---|---|---|
| Le chat de Mme Clocher | En lui parlant | Récupérer le chat sur le toit (échelle de l'agent, physique) |
| La haie de la discorde | Deux voisins qui se disputent | Trouver la vraie règle (distance de plantation, Code civil, à sourcer), réconcilier ou envenimer |
| La fête du village | Affiche à faire | Demander l'autorisation de buvette, monter le podium, la fanfare |
| Le registre perdu | Dans le grenier | Retrouver qui a vraiment planté le tilleul de la place en 1952 |
| Le mariage de Kévin | Relation ≥ 60 | Le maire célèbre le mariage (vraie cérémonie, articles lus, à sourcer) |
| Les nids-de-poule | Plainte au guichet | L'agent rebouche, avec un tracteur qui cale |
| La cloche de 13h12 | L'entendre à 13h12 | Enquête dans le clocher (mystère, easter egg) |

❓ Combien viser pour une première version ? Proposition : **10 quêtes secondaires**, puis on en ajoute à chaque palier.

## 3. Un village plus grand et vivant

- **Nouveaux lieux** : boulangerie, café-tabac (rumeurs), école, église et son clocher, ferme, garage, cimetière,
  salle des fêtes (existe), lavoir, terrain de foot, bord de rivière. Tous **visitables** (intérieurs).
- **Le village grandit** : ~3 fois la surface actuelle, des chemins et des raccourcis. ❓ Véhicules conduisibles
  (vélo, voiture sans permis, tracteur de l'agent) ?
- **Emplois du temps** : chaque habitant a sa journée (`data/habitants.json`) : la boulangère ouvre à 7h, Bernard
  va à son atelier, Kévin au café à 11h, tout le monde à la sieste… Ils marchent d'un lieu à l'autre (navigation).
- **Le week-end et les fêtes** changent les emplois du temps (marché le samedi, messe le dimanche, 14 juillet).

## 4. La liberté

- On peut **aller partout, entrer partout** (les portes fermées ont une clé quelque part).
- La quête principale n'est **jamais obligatoire** : ses délais déclenchent des conséquences drôles (lettre de
  relance, conseiller qui boude), jamais un arrêt.
- **Pas de restriction de rôle bloquante** pour les quêtes secondaires : les pouvoirs exclusifs restent (signer,
  ordinateur, engins), mais tout le reste est ouvert.
- Les **bêtises** restent permises (règle n° 1 du projet) et ont des **conséquences dans les relations**.

## 5. L'éphéméride à la date réelle (fait : ticket #117)

La partie commence à la date réelle ; tout le calendrier de l'histoire est décalé d'autant (les écarts « trois jours
francs », « six mois plus tard » restent justes) ; la saison suit le mois. Une partie reprise un autre jour **saute à
la date réelle** (décision de l'auteur, ticket #136) : les jours passés sans jouer passent dans le village.

## Découpage proposé en tickets (palier R2)

| Ordre | Ticket | Dépend de |
|---|---|---|
| 1 | Habitants en données (`data/habitants.json`) : personnalité, goûts, relations entre eux | — |
| 2 | Moteur de relations : sympathie, confiance, dette, souvenirs ; synchronisé, sauvegardé, testé | 1 |
| 3 | Les répliques suivent la relation (et citent les souvenirs) | 2 |
| 4 | Plusieurs quêtes en même temps + déclencheurs de découverte + carnet | — |
| 5 | Trois premières quêtes secondaires (chat, haie, nids-de-poule) | 4 |
| 6 | Emplois du temps et déplacements des habitants | 1 |
| 7 | Village agrandi : premiers nouveaux lieux (boulangerie, café, église) | R1 (#116) |
| 8 | Rumeurs (témoins, propagation au café) | 2, 7 |
| 9 | Popularité = moyenne des relations (si validé) | 2 |
| 10 | Quatre quêtes secondaires de plus, week-end et fêtes | 5, 6 |
| 11 | Véhicules conduisibles : vélo, voiture sans permis, tracteur de l'agent | R1 |
| 12 | Trois dernières quêtes secondaires (10 en tout) | 10 |
| 13 | Mode « partie d'une heure » et partie libre (choix au lobby) | 4 |
| 14 | Reprise d'une partie à la date réelle | — |

## Réponses de l'auteur (30/11/2026)

| Question | Décision |
|---|---|
| Mode « partie d'une heure » ? | **Les deux modes** (proposé par Claude, à la demande de l'auteur) : partie libre par défaut ; un mode « une heure » qui enchaîne les journées du rond-point jusqu'à l'inauguration et l'épilogue (démo Steam, soirées). Même monde, mêmes quêtes. |
| Popularité fondue dans les relations ? | **Oui** : la popularité est la moyenne des relations des habitants avec l'équipe. |
| Première version | **10 quêtes secondaires + véhicules conduisibles** (vélo, voiture sans permis, tracteur de l'agent). |
| Reprise un autre jour | **Date réelle** : en reprenant, l'éphéméride saute au jour réel ; les jours passés sans jouer passent dans le village. |

## Idée en réserve : le photographe de la Gazette (04/12/2026)

Proposée pendant la réflexion sur les moments forts ; l'auteur la garde comme idée, **hors des chantiers en cours**.
Un photographe de la Gazette du village passe aux grands moments (un moment de rôle, l'inauguration) et prend la
photo ; elle paraît dans la Gazette et au bilan. À reprendre quand on parlera de la Gazette ou du bilan.
