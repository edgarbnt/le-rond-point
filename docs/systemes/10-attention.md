# Système · L'attention (le monde calme, la mission d'abord)

> Chantier Q2b « Le flow », ticket #276. Retour de l'auteur (03/12/2026) : « il y a des interactions de partout,
> trop de bulles, trop de gens, on ne comprend pas ce qu'on doit faire » ; « on passe à côté des gens et ils parlent
> sans qu'on leur ait demandé » ; « M. Calculo parle en boucle » ; « il dit des répliques au loin ».

## Le principe

**Une seule chose appelle l'attention à la fois, et c'est d'abord la mission.** Le village vit autour du joueur, mais
il ne le sollicite pas : on va vers les gens, ils ne viennent pas vers nous. Ce qui parle sans qu'on demande est
rare, bref, jamais répété, jamais important (l'important se dit en conversation, sur E).

## Les règles (régisseur `Attention`, chez l'hôte)

Une **remarque en passant** (salut, souvenir, rumeur) n'est dite que si :

| Règle | Valeur | Pourquoi |
|---|---|---|
| La partie a commencé depuis | 4 min | Le joueur découvre le village et sa mission en paix |
| Personne ne fait le tuto | — | On apprend sans être interrompu |
| Le joueur n'est pas en conversation | — | Une voix à la fois |
| Dernière remarque entendue par ce joueur | > 3 min (le seuil de qualité du chapitre, `11-le-chapitre.md`) | Le monde est calme |
| Dernière remarque de cet habitant à ce joueur | > 5 min | Pas de « boucle » |
| Dernière conversation avec cet habitant | > 2 min | On vient de le quitter : il nous laisse |
| Cette phrase, déjà dite à ce joueur par lui | jamais | Jamais deux fois la même |
| Distance | < 2 m | On n'entend personne au loin ; les bulles ne s'affichent pas au-delà de 6 m |

À la fin d'une conversation, les répliques encore en attente de l'habitant **s'effacent** : il ne continue pas de
parler dans le dos du joueur.

## Ce qui n'est plus permis

- Parler du rond-point, d'une quête, d'un don en passant (seulement en conversation : ticket #259).
- Découvrir une quête en passant à côté de quelqu'un (« parler » = sur E : ticket #269).
- Des figurants immobiles sur la place, sans rien à dire (retirés : ticket #279).

## Mesures (joueur virtuel)

Le rapport du joueur virtuel compte : les bulles par minute, les phrases entendues sans avoir rien demandé, les
répétitions. Cible : aucune phrase non demandée pendant le tuto ; au plus une par minute ensuite.
