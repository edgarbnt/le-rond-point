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
## `max_lines` : combien en garder.
static func resolve(candidates: Array[InteractionAction], max_lines := MAX_LINES) -> Array[InteractionAction]:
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
	kept = kept.slice(0, max_lines)  # les plus importantes d'abord (trouvé par le joueur virtuel, ticket #269 : « Lire »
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
## `wanted` : l'action voulue (la pastille dans le monde, `intent`) ; les autres vont dans la liste en bas à droite.
static func to_rows(list: Array[InteractionAction], wanted: InteractionAction = null) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for a in list:
		rows.append({"id": a.id, "texte": a.label, "touche": a.key, "maintenir": a.hold, "actif": a.enabled, "raison": a.reason,
			"prio": a.priority, "ancre": a.anchor if a.anchor != null else a.target, "voulue": a == wanted})
	return rows


## Une action « sur soi » : sans cible ni ancre (ce qu'on porte, la feuille ouverte, se lever, descendre, lâcher la
## charge qu'on tient…). Elle ne fait pas concurrence aux cibles : sa pastille est à côté du personnage (pur).
static func is_on_self(a: InteractionAction) -> bool:
	return a.anchor == null and a.target == null


## La cible gardée : on ne change que si la nouvelle est nettement meilleure (+20 %) ou si l'ancienne n'est plus là
## (pur ; `score` : plus petit = meilleur, -1 = absente).
static func keep_target(previous_score: float, best_score: float) -> bool:
	if previous_score < 0.0:
		return false
	return best_score < 0.0 or best_score > previous_score * 0.8


# ---------------------------------------------------------------- l'action voulue (ticket #382)
# docs/systemes/18-le-jeu-qui-comprend.md, partie 1 : le jeu devine ce que le joueur veut faire (ou devrait faire) et
# le propose, seul, au-dessus de la chose ou de la tête du maire ; tout le reste va dans la liste en bas à droite.

const MISSION_WEIGHT := 3.0  ## l'action fait avancer la mission (le plus fort)
const REGARD_WEIGHT := 2.0  ## on s'est arrêté devant la chose, à moins de 1,2 m
const SUITE_WEIGHT := 2.0  ## la suite logique de ce qu'on vient de faire (prendre une feuille : la lire)
const NEAR_WEIGHT := 0.5  ## un peu de proximité, pour départager
const WANT_THRESHOLD := 2.0  ## en dessous, pas de pastille : tout va dans la liste
const WANT_HYSTERESIS := 1.3  ## la pastille ne change que pour une intention nettement plus forte (+30 %)
const REGARD_FULL := 0.9  ## (mètres, depuis le bord de la cible) regardée pleinement jusqu'ici…
const REGARD_NONE := 1.4  ## … plus du tout au-delà (entre les deux, en douceur : pas de clignotement)
const REGARD_COS := 0.5  ## « devant » : à moins de 60° du regard
const MISSION_NEAR := 1.8  ## (mètres) une cible de mission : la chose est à cette distance d'un point de mission
const MISSION_VERB := 50  ## une action « de mission » est un vrai verbe (donner, parler, glisser, un poste…), pas poser
const MODAL_PRIORITY := 80  ## une action sur soi aussi prioritaire est la sortie d'un état (se lever, descendre, lâcher)
const NEAR_REACH := 2.5
const LIST_LINES := 4  ## la liste en bas à droite : quatre lignes au plus


## La note d'intention d'une action (pure). `ctx` : {from (Vector3, le joueur), forward (Vector3, son regard),
## suite (String, l'action attendue après ce qu'on vient de faire)}. `on_mission` : sa cible est une cible de mission
## (`mission_nodes`).
static func intent_score(a: InteractionAction, ctx: Dictionary, on_mission := false) -> float:
	var from: Vector3 = ctx.get("from", Vector3.ZERO)
	var score := a.priority / 100.0
	if str(ctx.get("suite", "")) == a.id:
		score += SUITE_WEIGHT
	if is_on_self(a):
		if a.priority >= MODAL_PRIORITY:
			score += SUITE_WEIGHT  # assis, au volant, en train de viser : en sortir est ce qu'on veut
		return score
	var who := a.anchor if a.anchor != null else a.target
	var at := who.global_position if who.is_inside_tree() else Vector3.INF
	if at == Vector3.INF:
		return score
	var flat := Vector2(at.x - from.x, at.z - from.z)
	var d := maxf(flat.length() - a.radius, 0.0)
	var fwd: Vector3 = ctx.get("forward", Vector3.FORWARD)
	var f2 := Vector2(fwd.x, fwd.z).normalized()
	var facing := 1.0 if flat.length() < 0.05 or d <= 0.0 else f2.dot(flat.normalized())
	if facing >= REGARD_COS:
		score += REGARD_WEIGHT * clampf((REGARD_NONE - d) / (REGARD_NONE - REGARD_FULL), 0.0, 1.0)
	score += NEAR_WEIGHT * clampf(1.0 - d / NEAR_REACH, 0.0, 1.0)
	if on_mission and a.priority >= MISSION_VERB:
		score += MISSION_WEIGHT
	return score


## Les cibles de mission parmi les candidates (pur) : chaque point de mission (`ctx.mission`, Array[Vector3]) désigne
## la cible la plus proche de lui, à moins de MISSION_NEAR (deux habitants côte à côte : seul celui du point compte).
## Rend {id d'instance: true}.
static func mission_nodes(candidates: Array[InteractionAction], ctx: Dictionary) -> Dictionary:
	var out := {}
	for p: Vector3 in ctx.get("mission", []):
		var best: Node3D = null
		var best_d := MISSION_NEAR
		for a in candidates:
			if is_on_self(a):
				continue
			var who := a.anchor if a.anchor != null else a.target
			if not who.is_inside_tree():
				continue
			var d := Vector2(p.x - who.global_position.x, p.z - who.global_position.z).length()
			if d < best_d:
				best_d = d
				best = who
		if best != null:
			out[best.get_instance_id()] = true
	return out


## La clé d'une action pour l'hystérésis : son verbe et sa cible (pure).
static func want_key(a: InteractionAction) -> String:
	if a == null:
		return ""
	var who := a.anchor if a.anchor != null else a.target
	return "%s@%d" % [a.id, who.get_instance_id() if who != null else 0]


## L'action voulue, et les autres dans l'ordre d'intention (pure). `ctx` : voir `intent_score`, plus mission
## (Array[Vector3], les points de la mission et des quêtes en cours). Rend :
## {voulue (InteractionAction ou null), ordre (Array[InteractionAction], la voulue d'abord), cible (Node3D : celle de
## la voulue, sinon celle de la première action sur une cible ; pour le chevron), cle (String, à rendre la fois
## suivante dans `previous`)}.
static func intent(candidates: Array[InteractionAction], ctx: Dictionary, previous := "") -> Dictionary:
	var scored: Array = []
	var missions := mission_nodes(candidates, ctx)
	for a in candidates:
		var who := a.anchor if a.anchor != null else a.target
		scored.append([a, intent_score(a, ctx, who != null and missions.has(who.get_instance_id()))])
	scored.sort_custom(func(x: Array, y: Array) -> bool:
		return float(x[1]) > float(y[1]) if not is_equal_approx(float(x[1]), float(y[1])) \
			else (x[0] as InteractionAction).priority > (y[0] as InteractionAction).priority)
	var wanted: InteractionAction = null
	if not scored.is_empty() and float(scored[0][1]) >= WANT_THRESHOLD:
		wanted = scored[0][0]
	if previous != "":  # celle d'avant reste, tant qu'une autre n'est pas nettement plus voulue
		for s: Array in scored:
			if want_key(s[0]) == previous:
				var kept := float(s[1]) * WANT_HYSTERESIS
				var best := float(scored[0][1])
				if kept >= WANT_THRESHOLD and kept >= best:
					wanted = s[0]
				break
	var order: Array[InteractionAction] = []
	if wanted != null:
		order.append(wanted)
	for s: Array in scored:
		if s[0] != wanted:
			order.append(s[0])
	var node: Node3D = null
	for a in order:
		if not is_on_self(a):
			node = a.anchor if a.anchor != null else a.target
			break
	if wanted != null:
		node = null if is_on_self(wanted) else (wanted.anchor if wanted.anchor != null else wanted.target)
	return {"voulue": wanted, "ordre": order, "cible": node, "cle": want_key(wanted)}


## Ce qui s'affiche (pur) : les touches se donnent par priorité (`resolve` : descendre du rouleau garde E, même quand
## le cône à ses pieds est l'action voulue, qui passe alors sur sa touche de repli ; PR #371) ; puis l'action voulue
## (si elle a gardé une touche) et les LIST_LINES suivantes dans l'ordre d'intention, rangées par touche.
## `order` : l'ordre d'intention (`intent`). Rend {actions, voulue}.
static func arrange(order: Array[InteractionAction], wanted: InteractionAction) -> Dictionary:
	var keyed := resolve(order, order.size())
	if wanted != null and not keyed.has(wanted):
		wanted = null  # (sa touche et sa touche de repli sont prises : pas de pastille plutôt qu'une fausse)
	var out: Array[InteractionAction] = []
	if wanted != null:
		out.append(wanted)
	var n := 0
	for a in order:
		if a != wanted and keyed.has(a) and n < LIST_LINES:
			out.append(a)
			n += 1
	out.sort_custom(func(a: InteractionAction, b: InteractionAction) -> bool: return _rank(a.key) < _rank(b.key))
	return {"actions": out, "voulue": wanted}
