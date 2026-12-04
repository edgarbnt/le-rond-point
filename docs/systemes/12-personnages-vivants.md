# Système · Des personnages vivants

> Chantier Q5b (décision de l'auteur du 03/12/2026, tickets #296 à #300). Ce qui fait le plus « cheap » aujourd'hui :
> des personnages qui glissent, des visages figés, des habitants qui attendent sans rien faire. Référence : Untitled
> Goose Game (un monde qui réagit) et GTA VI (des gens occupés, qui ont une vie).

## Le principe

**Chaque personnage a du poids, une humeur et une occupation.** Il bouge comme un corps (élan, rebond), son visage dit
ce qu'il ressent, il fait quelque chose quand on ne lui parle pas, et il réagit aux bêtises avec une conséquence drôle.

## Le mouvement (#296)

Animation **procédurale** (pas de squelette importé : les volumes du kit restent), réglée dans une seule table.

| Moment | Ce qu'on voit |
|---|---|
| Démarrer, s'arrêter | Anticipation (le buste part avant), petit rebond à l'arrêt |
| Marcher, courir | Balancement des bras et du buste, inclinaison dans les virages, pas au rythme de la vitesse |
| Porter | Les bras tiennent vraiment la pile ; plus elle est haute, plus on se cambre et on titube |
| Lancer | On arme (recul du buste), on lance (élan), on suit le geste |
| Recevoir, tomber | Écrasement à la réception, chute avec rebond, relevé en deux temps |

## Les visages (#297)

Les visages peints (`FaceArt`) ont des expressions en données : **neutre, content, surpris, fâché, ennuyé,
ébloui**. Un événement choisit l'expression et sa durée ; on revient doucement à l'humeur du moment
(`Relations` : un habitant fâché garde un sourcil froncé).

## Les occupations (#298)

Dans `data/habitants.json`, chaque habitant a des occupations selon l'heure, avec un objet : Gérard balaie,
Monique arrose ses fleurs, Calculo mesure tout au mètre, Sylvie charge son tracteur, Nadia répare un câble… Une
occupation s'interrompt quand on lui parle (il pose l'objet, se tourne) et reprend après. **Aucun habitant ne reste
figé plus de 30 s sans raison.**

**On n'est jamais coincé par un habitant** (fait, essai du chapitre du 04/12) : qui pousse contre un habitant qui se
déplace, sans courir, pendant 1,5 s se faufile à côté de lui (`Player._squeeze_past`) ; son corps compte de nouveau dès
qu'on s'en est écarté. Jamais à côté d'un habitant qui reste à sa place (il n'enferme personne), ni de celui à qui
l'on peut parler (on venait parler à Brigitte et on entrait dedans). Un habitant revenu à sa place autour de la table du conseil enfermait le joueur. Reste à faire avec #298 :
qu'il s'écarte lui-même, en le disant (« Pardon ! »), plutôt qu'on passe à travers.

## Les bêtises en chaîne (#299)

Une table en données : **événement → réaction**. Jamais de « Game over » (règle 1 du projet), toujours une suite
drôle :

| Événement | Réaction |
|---|---|
| Un dossier jeté par terre | Un habitant le ramasse et vient le rendre en râlant (« C'est à vous, ça ? ») |
| Un habitant bousculé | Il tombe, se relève, s'époussette ; il s'en souvient (souvenir, rumeur) |
| Une chaise à roulettes lancée | Elle renverse ce qu'elle touche ; la secrétaire soupire |
| Un tampon sur un copain | Le tampon reste sur son front jusqu'au soir |

## Les animaux (#300)

Des pigeons sur la place, qui s'envolent en groupe quand on court près d'eux (son d'ailes) et reviennent ; le chat de
Monique, qui se promène selon ses habitudes et qu'on peut porter (il sert sa quête).

## Tests

- Mouvement : aucune pose cassée (membres qui se croisent), pieds au sol à l'arrêt, sur chaque capture.
- Visages : chaque événement donne la bonne expression, puis le retour à l'humeur.
- Occupations : sur une journée accélérée, aucun habitant immobile plus de 30 s hors conversation ou sommeil.
- Réactions : un test par ligne de la table.
- Captures avant/après pour chaque ticket.
