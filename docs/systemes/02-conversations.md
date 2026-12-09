# Système · Les conversations

> Chantier Q2. Le contenu (sujets, choix, effets) reste en données (`data/conversations/`, voir
> [`../conversations.md`](../conversations.md)) ; ce document décide **quand** et **comment** on parle.

## Deux choses différentes

| | **Conversation** | **Remarque en passant** |
|---|---|---|
| Qui la lance | **Le joueur**, avec « [E] Parler à Gérard » | L'habitant, quand on passe près de lui |
| Contenu | Tout : quêtes, projet, choix, promesses | Seulement de l'ambiance : « Bonjour Monsieur le Maire ! », une plainte sur la météo, un souvenir |
| Forme | Dans le monde, face à face : sa bulle au-dessus de sa tête, son nom en tête de bulle, ses lignes une à une ; les choix en bulles du joueur (#349) | Une petite bulle au-dessus de sa tête, 2 à 3 s |
| Fin | **Seulement par le joueur** | Toute seule |

**Règle d'or : une remarque en passant ne porte jamais d'information de quête**, ne fait jamais avancer une quête et
ne parle jamais du rond-point avant que le joueur ait abordé le sujet. Aujourd'hui, `world/talk_zone.gd` fait parler
du projet quand on passe à côté : ces répliques deviennent des sujets de conversation.

## Le déroulé d'une conversation

1. Le joueur appuie sur **E** face à l'habitant. L'habitant se tourne vers lui, le joueur s'arrête.
2. Rien ne couvre le jeu (décision de l'auteur du 08/12, #349) : les deux personnages se tournent face à face
   (`Schedules.hold`), la caméra se met de biais pour cadrer les deux visages (`15-camera.md`), l'habitant parle
   dans sa bulle, son nom en tête.
3. Chaque ligne s'écrit à la machine, avec la voix en charabia. **Elle reste affichée jusqu'à ce que le joueur
   appuie** (E, clic, A). Un second appui pendant l'écriture affiche la ligne entière.
4. Les **choix** arrivent en bulles du joueur, à côté de sa tête : on choisit aux flèches (ou en survolant à la
   souris ; la bulle choisie s'avance et s'éclaire), on répond avec E ou un clic (elle s'enfonce, rebondit et part
   vers le joueur). Pas de chiffres. Il y a **toujours** une sortie (« Au revoir », « Je repasserai »).
5. À la fin, l'habitant reprend sa journée : il rattrape son emploi du temps en marchant, sans saut. Si la conversation a changé quelque chose (relation, quête, budget), une petite
   notification le dit (« Gérard soutient le projet »).
6. **Échap** à tout moment quitte proprement (équivaut à « Au revoir »).

Pendant la conversation, le joueur ne bouge pas ; s'il est **bousculé** par un copain, la conversation se termine
sur une réplique drôle de l'habitant (règle « le fun d'abord »), jamais en silence.

## En coop

- Les autres joueurs voient les bulles au-dessus de l'habitant et du joueur qui parle, et une petite icône « en
  conversation » au-dessus du joueur.
- Un habitant ne parle qu'à un joueur à la fois ; un second qui appuie sur E voit « Gérard est occupé ».
- L'hôte choisit les sujets et applique les effets (inchangé).

## Les remarques en passant

- Rayon 3 m, une remarque par habitant toutes les 45 s au plus, **une seule à l'écran** dans une zone de 8 m.
- Choisies selon l'humeur, l'heure, les souvenirs (moteur de relations), dans une liste « remarques » des données.
- Jamais pendant une conversation, une cinématique ou le tuto d'une interface.

## Comment c'est construit (fait, ticket #259)

- **Ouvrir** : l'action « Parler à … » de la liste des actions (`player/hands.gd`) appelle `Conversations.talk` chez
  l'hôte. Il interrompt l'habitant, dit d'abord sa réplique propre (`parle` de `data/habitants.json` : M. Calculo, le
  maire sortant) et ce qu'il pense du rond-point ou son don (`Relations.project_remark`), puis un sujet (avec ses
  réponses) ou un bavardage.
- **À qui l'on parle** : à l'habitant qu'on regarde, à 2,2 m au plus (`Hands.TALK_REACH` ; on remet un document à
  1,8 m), le plus dans l'axe du regard l'emportant sur le plus proche, jamais à travers un mur (rayon à 1,2 m de haut :
  tables et comptoirs ne cachent personne). Chaque habitant posté a une place atteignable d'où lui parler
  (`tests/test_talk_reach.gd` ; les conseillers du fond de la table étaient hors de portée, 04/12), et **personne n'en
  cache un autre** : pour chaque habitant posté, au moins quatre cases libres (un bon pas de large) d'où, en le
  regardant, c'est lui qu'on vise (`Hands.pick_npc`, la même règle que le jeu ; ticket #353 : Gérard et Nadia,
  derrière Monique et le conseiller, ne se visaient que d'un seul carreau). Les conseillers sont assis vers l'entrée
  de la table, à portée de voix du hall.
- **La conversation** s'ouvre **à chaque fois** chez le joueur qui parle (`_show_choices`), avec toujours une
  dernière carte **« Au revoir »** (partir poliment, sans conséquence) ; Échap reste « partir sans répondre » (vexe).
- **Les lignes attendent le joueur** : tant que la conversation est ouverte avec un habitant, ses bulles ne s'effacent pas
  toutes seules (`ui/dialogue.gd`) ; un appui (E, clic) affiche la ligne entière, puis passe à la suivante.
- **Le joueur ne bouge pas** pendant la conversation (`player/player.gd`).
- **Un habitant parle à un joueur à la fois** : un second joueur entend « Un instant, je suis à vous. ».
- **Plus de remarques en passant** (#365) : salutations, souvenirs et rumeurs (`Relations.greeting_text`) sont dits
  par l'habitant en ouvrant la conversation. Personne ne parle au joueur parce qu'il passe ; les répliques d'une
  conversation se suivent sur un tour de parole (`SpeechFloor`, `17-clarte.md` §3).

À faire : la bousculade qui termine la conversation sur une réplique drôle ; une seule remarque à l'écran dans 8 m ;
l'icône « en conversation » au-dessus du joueur pour les autres.

## Tests

- Aucune ligne des remarques ne contient un mot de quête (liste de mots du rond-point) ; test de données.
- Une session ouverte reste ouverte tant qu'aucune entrée ne la ferme (on simule 60 s sans rien).
- Deux joueurs, un habitant : le second reçoit « occupé ».
- Capture : écran de dialogue avec 3 choix ; remarque en passant.
