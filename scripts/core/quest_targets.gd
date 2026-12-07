class_name QuestTargets
extends RefCounted
## Où se fait un objectif (ticket #272, docs/systemes/04-carnet-et-carte.md) : la carte du carnet les montre, l'épingle
## y mène. Chaque objectif peut le dire dans ses données (« cibles ») ; sinon on le déduit de sa condition :
##
##   evenement tract_distribue        les boîtes aux lettres des maisons pas encore servies
##   remettre (pnj : habitant)        les habitants qui ne l'ont pas encore reçu
##   soutien                          les habitants qui ne sont pas encore pour le projet
##   evenement convocation_distribuee les boîtes aux lettres (la convocation part au courrier)
##   vote                             la table du conseil, dans la mairie
##   chantier (phase)                 les emplacements pas encore faits de la phase
##   evenement ruban_coupe            le ruban, au sud du rond-point
##   evenement (autre)                le poste de l'étape qui le déclenche, ou la charge à porter (puis sa destination)
##   budget, avec dons                les habitants pour le projet qui n'ont pas encore donné ; sinon la fête du
##                                    village si elle est en cours (ses stands) ; si ceux qui donneraient sont
##                                    rentrés chez eux, les portes des maisons (on va dormir : ils reviennent demain) ;
##                                    quand ils ont tous donné, ceux qui ne sont pas encore pour (les convaincre). Sans
##                                    cela, l'épingle restait vide 4 min (essai du chapitre en CI, 04/12)
##   budget, sans dons                « sans lieu » (des quêtes à aider)
##
## « cibles » explicites : {"type": "lieu", "position": [x, z]} · {"type": "pnj", "habitant": "monique"} ·
## {"type": "aucune"} (sans lieu, volontairement).
## Calculées chez l'hôte (il sait qui a déjà reçu quoi), envoyées à tous par QuestEngine.targets.

const NONE := "aucune"


## Les positions (au sol) où se fait cet objectif, dans l'état actuel du monde. [] : sans lieu ou déjà fait.
static func of(objective: Dictionary, engine: QuestEngine) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var tree := Engine.get_main_loop() as SceneTree
	var village := tree.get_first_node_in_group("village") as Village if tree != null else null
	if village == null:
		return out
	var explicit: Dictionary = objective.get("cibles", {})
	if not explicit.is_empty():
		match str(explicit.get("type", "")):
			"lieu":
				var p: Array = explicit.get("position", [0, 0])
				out.append(Vector3(float(p[0]), 0, float(p[1])))
			"pnj":
				var npc := _resident(village, str(explicit.get("habitant", "")))
				if npc != null:
					out.append(_ground(npc.global_position))
		return out
	var c: Dictionary = objective.get("condition", {})
	match str(c.get("type", "")):
		"evenement":
			match str(c.get("nom", "")):
				"tract_distribue", "convocation_distribuee":
					var props := Props.current()
					for i in village.house_mailboxes.size():
						if props == null or not props.served_mailboxes.has(i):
							out.append(_ground(village.house_mailboxes[i]))
				"ruban_coupe":
					var ch := Chantier.current()
					if ch != null:
						out.append(Vector3(ch.center.x, 0, ch.center.y + Chantier.RIBBON_Z))
				_:  # un poste de l'étape qui déclenche cet évènement (commander un café en terrasse…, ticket #278)
					if engine != null:
						for spot: Dictionary in engine.current_step().get("postes", []):
							if str(spot.get("evenement", "")) == str(c.get("nom", "")):
								var sp: Array = spot.get("position", [0, 0])
								out.append(Vector3(float(sp[0]), 0, float(sp[1])))
						# une charge à porter qui le déclenche (le tronc de la VC 3 : sans cible, l'épingle menait
						# ailleurs ; essai du chapitre, ticket #311) : la charge, puis sa destination
						var loads := HeavyLoads.current()
						for charge: Dictionary in engine.current_step().get("charges", []):
							if str(charge.get("evenement", "")) == str(c.get("nom", "")):
								var from: Array = charge.get("depart", [0, 0])
								out.append(loads.target_of(engine.quest_id, charge) if loads != null
									else Vector3(float(from[0]), 0, float(from[1])))
		"remettre":
			for i in village.all_npcs.size():
				var npc := village.all_npcs[i]
				if Conversations.can_talk(npc) and (engine == null or not engine.was_given(str(objective.get("id", "")), i)):
					out.append(_ground(npc.global_position))
		"soutien":
			var rel := Relations.current()
			for npc: PersonModel in village.all_npcs:
				var id := str(npc.get_meta("habitant", ""))
				if id != "" and _present(npc) and rel != null and rel.stance(id) != "pour":
					out.append(_ground(npc.global_position))
		"budget":
			var rel := Relations.current()
			if rel == null or int(c.get("don", 0)) <= 0:
				return out
			var others: Array[Vector3] = []
			var at_home := false
			for npc: PersonModel in village.all_npcs:
				var id := str(npc.get_meta("habitant", ""))
				if id == "" or rel.donors.has(id):
					continue
				if not _present(npc):  # rentré chez lui : il donnera demain, s'il est pour
					at_home = at_home or rel.stance(id) == "pour"
					continue
				if rel.stance(id) == "pour":
					out.append(_ground(npc.global_position))
				else:
					others.append(_ground(npc.global_position))
			if out.is_empty():  # personne à croiser : la fête du village, le cœur de l'étape (5 000 € par stand), si
				out = _fete_targets()  # elle est en cours (le repère montrait Jean-Pierre, qui ne donne jamais : 198 s)
			if out.is_empty() and at_home:  # ceux qui donneraient sont rentrés : on va dormir (les portes des maisons),
				for mb: Vector3 in village.house_mailboxes:  # ils seront là demain (le repère montrait Jean-Pierre,
					out.append(_ground(mb))  # contre le projet, seul dehors la nuit : 416 s, joueur distrait, #337)
			if out.is_empty():
				out = others
		"vote":
			out.append(Vector3(Council.TABLE.x, 0, Council.TABLE.y))
		"chantier":
			var ch := Chantier.current()
			if ch != null:
				var index := ch.index_of(str(c.get("phase", "")))
				var spots := ch.spots(index)
				for k in spots.size():
					if index != ch.phase or not ch.done.has(k):
						var s: Vector2 = spots[k]
						out.append(Vector3(s.x, 0, s.y))
	return out


## Pur : un objectif a-t-il volontairement aucun lieu ?
static func has_no_place(objective: Dictionary) -> bool:
	var explicit: Dictionary = objective.get("cibles", {})
	if str(explicit.get("type", "")) == NONE:
		return true
	var c: Dictionary = objective.get("condition", {})
	return str(c.get("type", "")) == "budget" and int(c.get("don", 0)) <= 0


## Un habitant qu'on peut aller voir : dans le village, visible (rentré chez lui le soir, il n'est plus une cible ; le
## repère montrait la place vide de Gérard, rentré dormir : 150 s sans progrès, joueur distrait en CI, ticket #337).
static func _present(npc: PersonModel) -> bool:
	return npc.is_inside_tree() and npc.is_visible_in_tree()


## Les cibles en cours de la fête du village (quête des habitants « fete_du_village »), [] si elle n'est pas en cours.
static func _fete_targets() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var sq := SideQuests.current()
	if sq == null or not sq.targets.has("fete_du_village"):
		return out
	for oid: String in ((sq.targets["fete_du_village"] as Dictionary).get("cibles", {}) as Dictionary):
		for at: Vector3 in sq.targets["fete_du_village"]["cibles"][oid]:
			out.append(_ground(at))
	return out


static func _ground(at: Vector3) -> Vector3:
	return Vector3(at.x, 0, at.z)


static func _resident(village: Village, id: String) -> PersonModel:
	for npc: PersonModel in village.all_npcs:
		if str(npc.get_meta("habitant", "")) == id:
			return npc
	return null
