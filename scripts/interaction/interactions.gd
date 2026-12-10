class_name Interactions
extends RefCounted
## Le cœur des actions (docs/systemes/19-trois-touches.md, ticket #402 ; avant : 01-interactions.md, 18-…md), en
## fonctions pures : deviner l'intention (`intent`), garder une action par touche (`per_key` : Faire, Poser, Lancer),
## retrouver l'action d'un appui (`for_event`).

const KEY_ORDER: Array[String] = ["interact", "drop", "throw"]  ## les trois touches (ticket #402) : Faire, Poser, Lancer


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


const SHEET_IDS: Array[String] = ["remplir", "ranger"]  ## la feuille ouverte : elle est devant les yeux
const FRONT_REACH := 2.2  ## (mètres, depuis le bord) « devant moi » pour Faire : la portée de voix (Hands.TALK_REACH)


## Une action par touche (docs/systemes/19-trois-touches.md, ticket #402 : pur). `order` : l'ordre d'intention
## (`intent`), `wanted` : l'action voulue, `ctx` : comme pour `intent`. Faire prend, dans cet ordre : une sortie d'état
## (se lever, descendre, lâcher), ce qu'on fait de la feuille ouverte, l'engin sur lequel on est debout (PR #371 : un
## cône voulu à ses pieds ne doit jamais cacher « Conduire »), l'action voulue, ce qui est devant (dans le
## regard, à portée de voix), ce qu'on fait de ce qu'on tient (lire, tamponner), sinon la première. Les autres
## touches : la première de l'ordre. Rend {actions (rangées par touche), voulue (null si elle n'a pas gardé sa touche)}.
static func per_key(order: Array[InteractionAction], wanted: InteractionAction, ctx: Dictionary) -> Dictionary:
	var by_key := {}
	var e: InteractionAction = null
	var tiers: Array[Callable] = [
		func(a: InteractionAction) -> bool: return is_exit(a),
		func(a: InteractionAction) -> bool: return SHEET_IDS.has(a.id),
		func(a: InteractionAction) -> bool: return standing_on(a, ctx),
		func(a: InteractionAction) -> bool: return a == wanted,
		func(a: InteractionAction) -> bool: return not is_on_self(a) and in_front(a, ctx),
		func(a: InteractionAction) -> bool: return is_on_self(a),
		func(_a: InteractionAction) -> bool: return true]
	for tier in tiers:
		for a in order:
			if a.input == "interact" and tier.call(a):
				e = a
				break
		if e != null:
			break
	for a in order:
		a.key = ""
		if a.input == "interact":
			continue
		if not by_key.has(a.input):
			by_key[a.input] = a
	if e != null:
		by_key["interact"] = e
	var out: Array[InteractionAction] = []
	for k: String in by_key:
		var a: InteractionAction = by_key[k]
		a.key = k
		out.append(a)
	out.sort_custom(func(a: InteractionAction, b: InteractionAction) -> bool: return _rank(a.key) < _rank(b.key))
	return {"actions": out, "voulue": wanted if wanted != null and out.has(wanted) else null}


const LABEL_STILL := 0.15  ## (secondes) l'étiquette s'ouvre quand on s'arrête depuis ce temps (ticket #403)
const LABEL_REACH := 1.4  ## (mètres, depuis le bord) la chose devant : son étiquette s'ouvre d'ici…
const LABEL_MISSION_REACH := 2.0  ## … et une cible de mission d'un peu plus loin


## L'étiquette (docs/systemes/19-trois-touches.md, « Au plus une étiquette », ticket #403 : pur). `e` : l'action de
## Faire (`per_key`) ; `ctx` : comme pour `intent`, plus still (secondes depuis qu'on s'est arrêté) et appris (les
## verbes appris). En marchant, rien ; arrêté, l'action de Faire si sa chose est tout près (une cible de mission : un
## peu plus loin), ou si elle porte sur soi (se lever, lire ce qu'on tient) tant que son verbe n'est pas appris
## (une sortie d'état : toujours). Rend l'action à étiqueter, ou null.
static func label_for(e: InteractionAction, ctx: Dictionary) -> InteractionAction:
	if e == null or float(ctx.get("still", 0.0)) < LABEL_STILL:
		return null
	if is_exit(e):
		return e
	if is_on_self(e):
		return null if (ctx.get("appris", []) as Array).has(verb_of(e.id)) else e
	var who := e.anchor if e.anchor != null else e.target
	if not who.is_inside_tree():
		return null
	var from: Vector3 = ctx.get("from", Vector3.ZERO)
	var d := maxf(Vector2(who.global_position.x - from.x, who.global_position.z - from.z).length() - e.radius, 0.0)
	var cand: Array[InteractionAction] = [e]
	var reach := LABEL_MISSION_REACH if mission_nodes(cand, ctx).has(who.get_instance_id()) else LABEL_REACH
	return e if d <= reach else null


## Le verbe d'une action, celui qu'on apprend (pur) : « poste:monter:velo » -> « poste:monter ».
static func verb_of(id: String) -> String:
	var parts := id.split(":")
	return ":".join(parts.slice(0, 2)) if parts.size() > 1 else id


## Une sortie d'état (pur) : se lever, descendre d'un véhicule, lâcher une charge portée à deux. Elle passe avant tout :
## on n'est jamais coincé assis, au volant ni sous un banc.
static func is_exit(a: InteractionAction) -> bool:
	return a.id == "se_lever" or a.id.begins_with("poste:descendre") or a.id.begins_with("poste:lacher")


## Le joueur est-il debout sur la grande cible de `a` (un engin : `radius`) ? (pur)
static func standing_on(a: InteractionAction, ctx: Dictionary) -> bool:
	var who := a.anchor if a.anchor != null else a.target
	if a.radius <= 0.0 or who == null or not who.is_inside_tree():
		return false
	var from: Vector3 = ctx.get("from", Vector3.ZERO)
	return Vector2(who.global_position.x - from.x, who.global_position.z - from.z).length() <= a.radius


## La cible de `a` est-elle devant le joueur (dans le regard, à portée de voix depuis son bord) ? (pur)
static func in_front(a: InteractionAction, ctx: Dictionary) -> bool:
	var who := a.anchor if a.anchor != null else a.target
	if who == null or not who.is_inside_tree():
		return false
	var from: Vector3 = ctx.get("from", Vector3.ZERO)
	var flat := Vector2(who.global_position.x - from.x, who.global_position.z - from.z)
	var d := maxf(flat.length() - a.radius, 0.0)
	if d > FRONT_REACH:
		return false
	if d <= 0.0 or flat.length() < 0.05:
		return true
	var fwd: Vector3 = ctx.get("forward", Vector3.FORWARD)
	return Vector2(fwd.x, fwd.z).normalized().dot(flat.normalized()) >= REGARD_COS

