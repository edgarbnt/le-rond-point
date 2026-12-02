# Système · Les conversations

> Chantier Q2. Le contenu (sujets, choix, effets) reste en données (`data/conversations/`, voir
> [`../conversations.md`](../conversations.md)) ; ce document décide **quand** et **comment** on parle.

## Deux choses différentes

| | **Conversation** | **Remarque en passant** |
|---|---|---|
| Qui la lance | **Le joueur**, avec « [E] Parler à Gérard » | L'habitant, quand on passe près de lui |
| Contenu | Tout : quêtes, projet, choix, promesses | Seulement de l'ambiance : « Bonjour Monsieur le Maire ! », une plainte sur la météo, un souvenir |
| Forme | Écran de dialogue : fond assombri, l'habitant de face en grand, son nom au-dessus, ses lignes une à une, les choix | Une petite bulle au-dessus de sa tête, 2 à 3 s |
| Fin | **Seulement par le joueur** | Toute seule |

**Règle d'or : une remarque en passant ne porte jamais d'information de quête**, ne fait jamais avancer une quête et
ne parle jamais du rond-point avant que le joueur ait abordé le sujet. Aujourd'hui, `world/talk_zone.gd` fait parler
du projet quand on passe à côté : ces répliques deviennent des sujets de conversation.

## Le déroulé d'une conversation

1. Le joueur appuie sur **E** face à l'habitant. L'habitant se tourne vers lui, le joueur s'arrête.
2. L'écran s'assombrit en fondu (0,25 s), l'habitant apparaît de face, en grand, son nom au-dessus.
3. Chaque ligne s'écrit à la machine, avec la voix en charabia. **Elle reste affichée jusqu'à ce que le joueur
   appuie** (E, clic, A). Un second appui pendant l'écriture affiche la ligne entière.
4. Les **choix** sont numérotés (1, 2, 3 ou souris, ou croix directionnelle) ; il y a **toujours** une sortie
   (« Au revoir », « Je repasserai »).
5. À la fin, retour en fondu. Si la conversation a changé quelque chose (relation, quête, budget), une petite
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

## Comment c'est construit

- `ConversationSession` (`scripts/dialogue/conversation_session.gd`) : l'état d'une conversation (habitant, joueur,
  ligne en cours, choix), ouverte par l'action « Parler » de l'`Interactable` de l'habitant, fermée uniquement par
  `close(reason)` (choix de sortie, Échap, bousculade, déconnexion).
- `DialogueScreen` (fusion de `ui/dialogue.gd` et `ui/dialogue_focus.gd`) : l'affichage décrit plus haut.
- `Remarks` (remplace `world/talk_zone.gd`) : les remarques en passant, limitées comme ci-dessus.

## Tests

- Aucune ligne des remarques ne contient un mot de quête (liste de mots du rond-point) ; test de données.
- Une session ouverte reste ouverte tant qu'aucune entrée ne la ferme (on simule 60 s sans rien).
- Deux joueurs, un habitant : le second reçoit « occupé ».
- Capture : écran de dialogue avec 3 choix ; remarque en passant.
