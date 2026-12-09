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


const PER_TARGET := 2  ## une cible : son action principale, et au plus une seconde (ticket #364)
const PRIORITY_METERS := 0.01  ## une priorité de 100 vaut un mètre de moins dans le choix de la cible
const SWITCH_MARGIN := 0.3  ## (mètres) on ne change de cible que pour une nettement meilleure (pas de clignotement)


## Une action « sur soi » : sans cible ni ancre (ce qu'on porte, la feuille ouverte, se lever, descendre, lâcher la
## charge qu'on tient…). Elle ne fait pas concurrence aux cibles : sa pastille est à côté du personnage (pur).
static func is_on_self(a: InteractionAction) -> bool:
	return a.anchor == null and a.target == null


## Une action à la fois (ticket #364, docs/systemes/17-clarte.md, partie 2) : parmi tout ce qu'on peut faire, une seule
## cible (la personne, la chose ou le poste qu'on vise) et au plus PER_TARGET actions sur elle ; les actions sur soi
## restent. La cible : la plus proche du point `ahead` (devant le joueur), un peu avancée par la priorité de sa
## meilleure action ; celle d'avant (`previous`) est gardée tant qu'une autre n'est pas nettement meilleure
## (SWITCH_MARGIN). Rend {actions, cible} (pur).
static func focus(candidates: Array[InteractionAction], ahead: Vector3, previous: Variant = null,
		from := Vector3.INF) -> Dictionary:
	var on_self: Array[InteractionAction] = []
	var groups := {}  # id d'instance -> {noeud, actions}
	for a in candidates:
		if is_on_self(a):
			on_self.append(a)
			continue
		var who := a.anchor if a.anchor != null else a.target
		var k := who.get_instance_id()
		if not groups.has(k):
			groups[k] = {"noeud": who, "actions": []}
		(groups[k]["actions"] as Array).append(a)
	var chosen: Array = []
	var node: Node3D = null
	var best := -1
	var best_score := INF
	var prev_score := INF
	for k: int in groups:
		var g: Dictionary = groups[k]
		var top := 0
		var radius := 0.0
		for a: InteractionAction in g["actions"]:
			top = maxi(top, a.priority)
			radius = maxf(radius, a.radius)
		var at := (g["noeud"] as Node3D).global_position
		var score := flat_distance(at, ahead, from) - radius - top * PRIORITY_METERS
		if score < best_score:
			best_score = score
			best = k
		if is_instance_valid(previous) and g["noeud"] == previous:
			prev_score = score
	if prev_score < INF and best_score > prev_score - SWITCH_MARGIN:
		best = (previous as Node3D).get_instance_id()
	if best >= 0:
		chosen = groups[best]["actions"]
		node = groups[best]["noeud"]
	chosen.sort_custom(func(a: InteractionAction, b: InteractionAction) -> bool:
		return a.priority > b.priority if a.priority != b.priority else a.id < b.id)
	var out: Array[InteractionAction] = []
	for a: InteractionAction in chosen.slice(0, PER_TARGET):
		out.append(a)
	out.append_array(on_self)
	return {"actions": out, "cible": node}


## Distance à plat de `at` au segment `from` → `ahead` (du joueur au point devant lui) ; au seul point `ahead` sans
## `from`. Une chose sous ses pieds (le véhicule où l'on est debout, son siège à l'origine) compte autant qu'une chose
## devant lui : la priorité les départage (essai du chapitre, PR #371 : « Prendre le cône » cachait « Conduire le
## rouleau »). Une grande cible (un engin, `InteractionAction.radius`) se mesure depuis son bord : la note devient
## négative quand on est dessus, et elle l'emporte alors sur la petite chose posée à ses pieds, même retenue avant
## (essai du chapitre, PR #371 : « Prendre le cône » cachait encore « Conduire la pelleteuse ») (pur).
static func flat_distance(at: Vector3, ahead: Vector3, from := Vector3.INF) -> float:
	var p := Vector2(at.x, at.z)
	var b := Vector2(ahead.x, ahead.z)
	if from == Vector3.INF:
		return p.distance_to(b)
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, Vector2(from.x, from.z), b))


## La cible gardée : on ne change que si la nouvelle est nettement meilleure (+20 %) ou si l'ancienne n'est plus là
## (pur ; `score` : plus petit = meilleur, -1 = absente).
static func keep_target(previous_score: float, best_score: float) -> bool:
	if previous_score < 0.0:
		return false
	return best_score < 0.0 or best_score > previous_score * 0.8
