extends RefCounted
## Huit quêtes secondaires finies et drôles (tickets #293 et #294, docs/systemes/11-le-chapitre.md) : chat de Monique,
## poules de Sylvie, café de Jean-Pierre, registre perdu ; statue du fondateur, mariage de Kévin, nids-de-poule, cloche
## de 13 h 12. Chacune se découvre en parlant, chaque objectif a une cible sur la carte, il y a au moins une action à
## plusieurs, une récompense visible et une fin drôle.

const SpotsScript := preload("res://scripts/world/quest_spots.gd")
const SideScript := preload("res://scripts/core/side_quests.gd")
const QuestScript := preload("res://scripts/core/quest_engine.gd")

const QUETES: Array[String] = ["chat_monique", "poules_sylvie", "cafe_jean_pierre", "registre_perdu",
		"statue_fondateur", "mariage_kevin", "nids_de_poule", "cloche_13h12"]
const REWARDS := ["budget", "relation", "popularite"]

var tree: SceneTree


func _def(id: String) -> Dictionary:
	return QuestScript.load_quest(id)


## Une découverte « en parlant » : parler à l'habitant, ou un sujet de conversation (éventuellement avec une heure) ;
## « ou » : l'une des façons au moins (la cloche s'entend aussi depuis la place).
static func _talked(trigger: Dictionary) -> bool:
	var t := str(trigger.get("type", ""))
	if t in ["parler", "conversation"]:
		return true
	if t in ["et", "ou"]:
		return (trigger.get("conditions", []) as Array).any(func(c: Dictionary) -> bool: return _talked(c))
	return false


func test_elles_se_decouvrent_en_parlant() -> String:
	for id in QUETES:
		if not _talked(_def(id).get("decouverte", {})):
			return "%s : elle doit se découvrir en parlant (sur E)" % id
	return ""


## Chaque objectif a un endroit : un objet à poser quelque part, un poste de l'étape ou une charge à porter quelque
## part qui fait son évènement.
func test_chaque_objectif_a_sa_cible() -> String:
	for id in QUETES:
		for st: Dictionary in _def(id)["etapes"]:
			var events := {}
			for p: Dictionary in st.get("postes", []):
				if (p.get("position", []) as Array).size() == 2:
					events[str(p.get("evenement", ""))] = true
			for ch: Dictionary in st.get("charges", []):
				if (ch.get("destination", []) as Array).size() == 2:
					events[str(ch.get("evenement", ""))] = true
			for o: Dictionary in st.get("objectifs", []):
				var c: Dictionary = o["condition"]
				var placed := str(c.get("type", "")) == "poser" and (c.get("pres_de", []) as Array).size() == 2
				var spot := str(c.get("type", "")) == "evenement" and events.has(str(c.get("nom", "")))
				var told := not (o.get("cibles", {}) as Dictionary).is_empty()  # (une cible donnée : « parler à Sylvie »)
				if not placed and not spot and not told:
					return "%s, étape %s : « %s » n'a pas de cible sur la carte" % [id, st["id"], o["texte"]]
	return ""


func test_au_moins_une_action_a_plusieurs() -> String:
	for id in QUETES:
		var together := false
		for st: Dictionary in _def(id)["etapes"]:
			for p: Dictionary in st.get("postes", []):
				together = together or bool(p.get("a_deux", false))
			together = together or not (st.get("charges", []) as Array).is_empty()  # (une charge se porte à deux)
		if not together:
			return "%s : au moins une action à plusieurs (« a_deux »)" % id
	return ""


## La fin : un habitant parle (la chute drôle, à la fin de l'étape ou par son dernier poste) et la récompense se voit
## (budget, relation, popularité).
func test_une_fin_drole_et_une_recompense() -> String:
	for id in QUETES:
		var last: Dictionary = (_def(id)["etapes"] as Array).back()
		var said := false
		var rewarded := false
		for a: Dictionary in last.get("a_la_fin", []):
			said = said or (str(a["type"]) == "dire" and Dialogue.has_line(str(a.get("replique", ""))))
			rewarded = rewarded or str(a["type"]) in REWARDS
		for p: Dictionary in last.get("postes", []):
			said = said or Dialogue.has_line(str((p.get("dire", {}) as Dictionary).get("replique", "")))
		if not said or not rewarded:
			return "%s : la fin doit faire parler un habitant (%s) et récompenser (%s)" % [id, said, rewarded]
	return ""


## Test d'expérience : le café et le registre se jouent de bout en bout par leurs postes (les autres posent des
## objets : `test_quests`, partie scriptée du chapitre).
func test_le_cafe_et_le_registre_se_jouent_jusqu_au_bout() -> String:
	var main: Node = QuestScript.new()
	tree.root.add_child(main)
	var side: Node = SideScript.new()
	tree.root.add_child(side)
	var spots: Node3D = SpotsScript.new()
	tree.root.add_child(spots)
	var msg := ""
	for plan: Array in [["cafe_jean_pierre", "offrir", "trinquer"], ["registre_perdu", "archives", "montrer"]]:
		var id: String = plan[0]
		side.discover(id)
		for k in range(1, plan.size()):
			if msg == "" and not spots.act(1, "%s:%s" % [id, plan[k]]):
				msg = "%s : le poste « %s » ne marche pas" % [id, plan[k]]
			side._refresh_states()
		if msg == "" and not side.states[id]["finie"]:
			msg = "%s doit être finie" % id
	spots.free()
	side.free()
	main.free()
	return msg


## La cloche se découvre en l'entendant sonner midi à 13 h 12 près de l'église, ou en parlant à Gérard après 13 h 12 ;
## pas en lui parlant le matin.
func test_la_cloche_s_entend_ou_se_raconte() -> String:
	var trig: Dictionary = _def("cloche_13h12")["decouverte"]
	if not SideScript.triggered(trig, {"joueurs": [Vector3(-14.0, 0, -10.0)], "heure": 13.25}):
		return "on l'entend près de l'église à 13 h 15"
	if SideScript.triggered(trig, {"joueurs": [Vector3(-14.0, 0, -10.0)], "heure": 9.0}):
		return "pas à 9 h"
	if not SideScript.triggered(trig, {"joueurs": [Vector3(20.0, 0, 20.0)], "heure": 15.0, "parle_a": "gerard"}):
		return "Gérard la raconte l'après-midi"
	if SideScript.triggered(trig, {"joueurs": [Vector3(20.0, 0, 20.0)], "heure": 10.0, "parle_a": "gerard"}):
		return "pas le matin"
	return ""


## Un poste « à deux » réservé à un rôle sert au nom de celui qui l'a : l'agent tasse, le maire tient la plaque.
func test_a_deux_au_nom_de_celui_qui_a_le_role() -> String:
	var roster := Roster.new()
	tree.root.add_child(roster)
	roster.members = {"1": {"role": "maire"}, "2": {"role": "agent"}}
	var maire := 1
	var agent := 2
	var msg := ""
	if Roster.current() != roster:
		msg = "l'équipe du test doit être l'équipe courante"
	elif SpotsScript._doer({"role": "agent"}, [maire, agent]) != agent:
		msg = "le poste de l'agent sert au nom de l'agent"
	elif SpotsScript._doer({}, [maire, agent]) != maire:
		msg = "sans rôle : le premier"
	roster.free()
	return msg


## Test d'expérience : la cloche et les nids-de-poule se jouent de bout en bout par leurs postes, et Gérard a le mot
## de la fin.
func test_la_cloche_et_les_nids_se_jouent_jusqu_au_bout() -> String:
	var main: Node = QuestScript.new()
	tree.root.add_child(main)
	var side: Node = SideScript.new()
	tree.root.add_child(side)
	var spots: Node3D = SpotsScript.new()
	tree.root.add_child(spots)
	var msg := ""
	for plan: Array in [["cloche_13h12", "monter", "regler"], ["nids_de_poule", "nid_1", "nid_2", "nid_3"]]:
		var id: String = plan[0]
		side.discover(id)
		for k in range(1, plan.size()):
			if msg == "" and not spots.act(1, "%s:%s" % [id, plan[k]]):
				msg = "%s : le poste « %s » ne marche pas" % [id, plan[k]]
			side._refresh_states()
		if msg == "" and not side.states[id]["finie"]:
			msg = "%s doit être finie" % id
	spots.free()
	side.free()
	main.free()
	return msg
