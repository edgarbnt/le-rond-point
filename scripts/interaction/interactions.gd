class_name Interactions
extends RefCounted
## Le cœur de la liste des actions (docs/systemes/01-interactions.md, ticket #258), en fonctions pures :
## résoudre les conflits de touches, ordonner la liste, retrouver l'action d'un appui.
##
## Règles : une touche = une action à la fois ; la plus prioritaire garde sa touche, l'autre passe sur sa touche de
## repli si elle est libre, sinon elle n'est pas proposée ; la liste est ordonnée par touche (ordre fixe), jamais par
## importance : elle ne saute pas d'une image à l'autre ; 4 lignes au plus.

const KEY_ORDER: Array[String] = ["interact", "use", "drop", "throw", "examine"]
const MAX_LINES := 4


## Les actions retenues, chacune avec sa touche (`key`), dans l'ordre d'affichage.
static func resolve(candidates: Array[InteractionAction]) -> Array[InteractionAction]:
	var by_priority := candidates.duplicate()
	by_priority.sort_custom(func(a: InteractionAction, b: InteractionAction) -> bool:
		return a.priority > b.priority if a.priority != b.priority else a.id < b.id)
	var taken := {}
	var kept: Array[InteractionAction] = []
	for a: InteractionAction in by_priority:
		a.key = ""
		if not taken.has(a.input):
			a.key = a.input
		elif a.fallback_input != "" and not taken.has(a.fallback_input):
			a.key = a.fallback_input
		if a.key != "":
			taken[a.key] = true
			kept.append(a)
	kept = kept.slice(0, MAX_LINES)  # les plus importantes d'abord (trouvé par le joueur virtuel, ticket #269 : « Lire »
	# disparaissait devant un habitant, derrière « Lancer » et « Poser »), puis rangées par touche
	kept.sort_custom(func(a: InteractionAction, b: InteractionAction) -> bool: return _rank(a.key) < _rank(b.key))
	return kept


static func _rank(key: String) -> int:
	var i := KEY_ORDER.find(key)
	return i if i >= 0 else KEY_ORDER.size()


## L'action dont la touche vient d'être enfoncée (ou relâchée : `released`), ou null.
static func for_event(list: Array[InteractionAction], event: InputEvent, released := false) -> InteractionAction:
	for a in list:
		if not a.enabled:
			continue
		if (released and event.is_action_released(a.key)) or (not released and event.is_action_pressed(a.key)):
			return a
	return null


## Ce que les pastilles de touche affichent (ticket #335) (données simples, pour l'interface et les tests).
static func to_rows(list: Array[InteractionAction]) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for a in list:
		rows.append({"id": a.id, "texte": a.label, "touche": a.key, "maintenir": a.hold, "actif": a.enabled, "raison": a.reason,
			"prio": a.priority, "ancre": a.anchor if a.anchor != null else a.target})
	return rows


## La cible gardée : on ne change que si la nouvelle est nettement meilleure (+20 %) ou si l'ancienne n'est plus là
## (pur ; `score` : plus petit = meilleur, -1 = absente).
static func keep_target(previous_score: float, best_score: float) -> bool:
	if previous_score < 0.0:
		return false
	return best_score < 0.0 or best_score > previous_score * 0.8
