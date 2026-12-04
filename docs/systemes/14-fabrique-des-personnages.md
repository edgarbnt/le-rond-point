# Système · La fabrique des personnages (une forme continue, des pièces qui épousent la peau)

> Proposé le 04/12/2026 (ticket #338), après les premières planches : l'auteur aime la DA, mais les personnages
> faits de « boules fondues et de pièces collées » flottaient (yeux, oreilles, cheveux, chapeaux), avaient des
> coutures et un air « rajouté ». Essai sur la tête du maire avant de l'étendre (décision de l'auteur). Sert #313
> (générateur), #315 (visages) et Q5b (animation).

## Le problème de l'ancienne méthode

Chaque trait était une pièce à part, placée par des chiffres : une métaballe rend une surface bien plus petite que son
rayon, donc tout ce qui était « posé dessus » tombait à côté. Corriger pièce par pièce (les yeux, puis les oreilles,
puis les cheveux) est une rustine : on refait le système.

## La méthode

1. **Une seule forme continue pour la tête.** Une sphère de quadrilatères régulière, sculptée par le code : des
   déformations douces (on tire, on pousse, avec une retombée en cloche) font le crâne, la mâchoire, les joues, le
   nez, les oreilles, les orbites et l'arcade. Les traits font partie du visage : pas de couture, rien ne peut
   flotter. Lissée par subdivision.
2. **La bouche est creusée dans la peau** : un sillon le long d'une courbe, et ses faces prennent la matière sombre.
   L'humeur change la courbe.
3. **Ce qui se pose sur la peau en épouse la surface** (cheveux, sourcils, moustache, écharpe) : on prend la zone de
   peau concernée, on l'épaissit vers l'extérieur selon un profil (fin au bord, épais au milieu), et on la ferme. La
   face intérieure est collée à la peau : la pièce ne peut ni flotter ni s'enfoncer.
4. **Les yeux sont dans leurs orbites** : l'orbite est creusée dans la forme, l'œil y est logé ; les paupières sont des
   coques ajustées à l'œil.
5. **Variantes et humeurs = réglages de la même forme** (amplitude des déformations, courbe de la bouche, zone des
   sourcils), pas des pièces différentes ; c'est aussi ce que l'animation (Q5b) saura faire varier.
6. **Les contrôles restent** : maillages fermés, aucune face retournée, cotes de la table, « rien ne flotte » ; et
   chaque image est regardée à pleine taille avant de dire « fait ».

## Où c'est

`tools/da/tete.py` (prototype : la tête du maire) ; comparaison dans `docs/da/planches/essai-tete-maire.png`.
