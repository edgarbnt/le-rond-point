class_name Patience
extends RefCounted
## La règle d'abandon du joueur virtuel (ticket #326, docs/systemes/11-le-chapitre.md) : on renonce à une cible quand
## on ne s'en rapproche plus, et que rien n'avance dans la partie, pendant `limit` secondes, quelle qu'en soit la
## cause (un mur, une porte où l'on tourne, un habitant planté devant, une cible hors d'atteinte). Elle remplace les
## limites ajoutées une à une (une minute de marche, douze blocages…) qui se recouvraient sans tout couvrir : 455 s
## d'aller-retour dans l'embrasure de la mairie n'en déclenchaient aucune (CI du 04/12).
##
## Le compte ne repart pas quand il fait autre chose entre deux (convaincre, chercher une feuille) : seul compte le
## plus près qu'il ait été de la cible.

const GAIN := 0.5  ## se rapprocher de moins que cela ne compte pas (on piétine)

var target := Vector3.INF
var best := INF
var since := 0.0


## Regarde où il en est : `dist`, ce qui lui reste à faire jusqu'à `at` (le chemin), à l'instant `t`.
func watch(at: Vector3, dist: float, t: float) -> void:
	if target == Vector3.INF or Vector2(at.x - target.x, at.z - target.z).length() > 0.6:
		target = at
		best = dist
		since = t
	elif dist < best - GAIN:
		best = dist
		since = t


## Plus de patience : ni rapproché ni progrès dans la partie (`progress_t`) depuis `limit` secondes.
func exhausted(t: float, progress_t: float, limit: float) -> bool:
	return target != Vector3.INF and t - maxf(since, progress_t) > limit


func reset() -> void:
	target = Vector3.INF
	best = INF
