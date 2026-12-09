class_name MapPoints
extends RefCounted
## Les points de la carte (ticket #367, docs/systemes/16-la-carte.md, « Les points ») : qui ils sont, leur niveau
## d'importance, et leur place à l'écran sans jamais se recouvrir.
##
## Un point : {cle, niveau, sorte, monde: Vector3, nom, habitant, objectif, lieu, chose, joueur}.
##   niveau 1 : la mission (cibles de l'étape en cours) ; grand, doré, toujours visible
##   niveau 2 : les quêtes des habitants découvertes, les moments de son rôle ; moyen, bleu (orange pour les moments)
##   niveau 3 : les gens (joueurs, habitants rencontrés) ; petits, les habitants apparaissent en zoomant
##   niveau 4 : les lieux et les choses (boîtes aux lettres) ; petits pictogrammes neutres, en zoomant
##
## `layout` (pur) place les points à l'écran : du plus important au moins important ; deux points de même niveau qui
## se touchent se regroupent (« 3 » dans une pastille) ; un point moins important qui touche un plus important est
## caché à ce zoom. Les joueurs sont à part : la flèche « vous êtes ici » est toujours là, par-dessus.

const LIEUX_PATH := "res://data/lieux.json"
const GAP := 3.0  ## (pixels) l'écart minimal entre deux points
const SHOW_PEOPLE := 1.4  ## (fois le zoom du village entier) les habitants apparaissent
const SHOW_PLACES := 1.9  ## les lieux et les choses apparaissent
const NEAR_TARGET := 0.8  ## (m) une cible de la mission sur un habitant : c'est lui
const HIDDEN_Y := -10.0  ## un habitant sous le sol est rentré chez lui (Schedules.HIDDEN_Y)

static var _data := {}


## Les lieux et les choses (data/lieux.json), lus une fois.
static func data() -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open(LIEUX_PATH, FileAccess.READ)
		var d: Variant = JSON.parse_string(f.get_as_text()) if f != null else null
		_data = d if d is Dictionary else {"lieux": [], "choses": {}}
	return _data


static func lieu(id: String) -> Dictionary:
	for l: Dictionary in data().get("lieux", []):
		if str(l.get("id", "")) == id:
			return l
	return {}


## La taille d'un point (rayon, pixels) selon son niveau et le zoom (`k` : fois le zoom du village entier) : un point
## de niveau 1 n'est jamais plus petit qu'un point de niveau 2 (règle 2 du document).
static func radius(niveau: int, k: float) -> float:
	var near := clampf((k - 1.0) / 1.5, 0.0, 1.0)
	match niveau:
		1:
			return lerpf(10.0, 14.0, near)
		2:
			return lerpf(7.5, 9.5, near)
		3:
			return lerpf(6.0, 9.0, near)
	return lerpf(6.0, 8.0, near)


## Ce point se montre-t-il à ce zoom ?
static func shown_at(p: Dictionary, k: float) -> bool:
	match int(p["niveau"]):
		3:
			return p["sorte"] == "joueur" or k >= SHOW_PEOPLE
		4:
			return k >= SHOW_PLACES
	return true


## Place les points (pur). `at` : leur position à l'écran (même ordre que `points`), `k` : le zoom. Renvoie les
## pastilles : [{points: [indices], at, r, niveau, sorte}] ; les joueurs n'y sont pas (dessinés à part).
static func layout(points: Array, at: Array, k: float, frame := Rect2(-1e9, -1e9, 2e9, 2e9)) -> Array:
	var order: Array = []
	for i in points.size():
		var p: Dictionary = points[i]
		if p["sorte"] != "joueur" and shown_at(p, k) and frame.has_point(at[i]):
			order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		return int(points[a]["niveau"]) < int(points[b]["niveau"]) if points[a]["niveau"] != points[b]["niveau"] else a < b)
	var placed: Array = []
	for i: int in order:
		var p: Dictionary = points[i]
		placed.append({"points": [i], "at": at[i], "r": radius(int(p["niveau"]), k), "niveau": int(p["niveau"]),
			"sorte": str(p["sorte"])})
	# tant que deux pastilles se touchent : même niveau, elles se regroupent ; sinon la moins importante s'efface
	var changed := true
	var guard := 0
	while changed and guard < 400:
		changed = false
		guard += 1
		for a in placed.size():
			for b in range(a + 1, placed.size()):
				var pa: Dictionary = placed[a]
				var pb: Dictionary = placed[b]
				if (pa["at"] as Vector2).distance_to(pb["at"]) >= float(pa["r"]) + float(pb["r"]) + GAP:
					continue
				if pa["niveau"] == pb["niveau"]:
					var n := (pa["points"] as Array).size() + (pb["points"] as Array).size()
					pa["at"] = ((pa["at"] as Vector2) * (pa["points"] as Array).size()
						+ (pb["at"] as Vector2) * (pb["points"] as Array).size()) / n
					pa["points"] = (pa["points"] as Array) + (pb["points"] as Array)
					pa["r"] = radius(int(pa["niveau"]), k) + (3.0 if n > 1 else 0.0)  # (une pastille groupée, un peu plus grande)
					if pa["sorte"] != pb["sorte"]:
						pa["sorte"] = "groupe"
				# (sinon b, rangé après a, est le moins important : il s'efface à ce zoom)
				placed.remove_at(b)
				changed = true
				break
			if changed:
				break
	return placed


## Deux pastilles se recouvrent-elles ? (pur ; les tests vérifient que `layout` n'en laisse aucune.)
static func overlapping(placed: Array) -> bool:
	for a in placed.size():
		for b in range(a + 1, placed.size()):
			if (placed[a]["at"] as Vector2).distance_to(placed[b]["at"]) < float(placed[a]["r"]) + float(placed[b]["r"]):
				return true
	return false


# ---------------------------------------------------------------- les points du village

## Tous les points du moment, pour le joueur local (`me`).
static func collect(tree: SceneTree, me: Player) -> Array:
	var out: Array = []
	var village := tree.get_first_node_in_group("village") as Village if tree != null else null
	var on_mission := {}  # habitant -> objectif (une cible de la mission sur lui)
	var q := QuestEngine.current()
	if q != null and not q.quest.is_empty() and not q.is_finished():
		for o: Dictionary in q.current_step().get("objectifs", []):
			var id := str(o.get("id", ""))
			if q.done.has(id) or not q.targets.has(id):
				continue
			for at: Vector3 in q.targets[id]:
				var who := _resident_at(village, at)
				if who != "":
					on_mission[who] = o
				out.append({"cle": "mission:%s:%.1f:%.1f" % [id, at.x, at.z], "niveau": 1, "sorte": "mission",
					"monde": at, "nom": str(o.get("texte", "")), "objectif": o, "habitant": who})
	for spot: Dictionary in side_spots():
		out.append({"cle": "quete:%s:%.1f:%.1f" % [spot["quete"], spot["monde"].x, spot["monde"].z], "niveau": 2,
			"sorte": spot["sorte"], "monde": spot["monde"], "nom": spot["texte"], "quete": spot["quete"]})
	for pl in tree.get_nodes_in_group("player"):
		var player := pl as Player
		if player != null:
			out.append({"cle": "joueur:%d" % player.peer_id, "niveau": 3, "sorte": "joueur",
				"monde": player.global_position, "nom": "Vous" if player == me else str(player.name), "joueur": player})
	if village != null:
		var known := _known(me)
		for npc: PersonModel in village.all_npcs:
			var id := str(npc.get_meta("habitant", ""))
			if id == "" or not known.has(id) or on_mission.has(id) or npc.global_position.y < HIDDEN_Y:
				continue
			out.append({"cle": "habitant:" + id, "niveau": 3, "sorte": "habitant", "monde": npc.global_position,
				"nom": str(Residents.by_id(id).get("nom", id)), "habitant": id, "noeud": npc})
		var chose: Dictionary = (data().get("choses", {}) as Dictionary).get("boite_aux_lettres", {})
		for i in village.house_mailboxes.size():
			var mb: Vector3 = village.house_mailboxes[i]
			out.append({"cle": "boite:%d" % i, "niveau": 4, "sorte": "chose", "monde": Vector3(mb.x, 0, mb.z),
				"nom": str(chose.get("nom", "Une boîte aux lettres")), "chose": "boite_aux_lettres"})
	for l: Dictionary in data().get("lieux", []):
		var c: Array = l.get("centre", [0, 0])
		out.append({"cle": "lieu:" + str(l["id"]), "niveau": 4, "sorte": "lieu",
			"monde": Vector3(float(c[0]), 0, float(c[1])), "nom": str(l.get("nom", "")), "lieu": str(l["id"])})
	return out


## L'habitant qui se tient sur cette cible ("" : personne).
static func _resident_at(village: Village, at: Vector3) -> String:
	if village == null:
		return ""
	for npc: PersonModel in village.all_npcs:
		var g := npc.global_position
		if Vector2(g.x - at.x, g.z - at.z).length() < NEAR_TARGET and npc.has_meta("habitant"):
			return str(npc.get_meta("habitant"))
	return ""


## Les habitants que le joueur local a rencontrés (ils ont une relation avec sa place).
static func _known(me: Player) -> Dictionary:
	var out := {}
	var rel := Relations.current()
	if rel == null:
		return out
	var place := rel.place_of(me.peer_id) if me != null else 1
	for h: Dictionary in Residents.all():
		if rel.table.has("%s:%d" % [h["id"], place]):
			out[str(h["id"])] = true
	return out


## Les lieux des quêtes des habitants découvertes et des moments de son rôle (ticket #295) :
## [{monde, texte, sorte (« quete » ou « moment »), quete}].
static func side_spots() -> Array:
	var out := []
	var side := SideQuests.current()
	if side == null:
		return out
	for id: String in side.targets:
		var moments := SideQuests.is_moments(side.defs.get(id, {}))
		for oid: String in side.targets[id]["cibles"]:
			if moments and not Notebook._side_objective_mine(side, id, oid):
				continue
			for at: Vector3 in side.targets[id]["cibles"][oid]:
				out.append({"monde": at, "texte": str(side.targets[id]["titre"]), "sorte": "moment" if moments else "quete",
					"quete": id})
	return out
