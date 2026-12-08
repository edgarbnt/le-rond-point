extends RefCounted
## Le jeu rattrape (ticket #336, docs/systemes/03-interface.md « Le jeu rattrape ») : l'aide graduée, ce qu'on m'a dit.

const QuestScript := preload("res://scripts/core/quest_engine.gd")
const Essai := preload("res://tests/quetes_essai.gd")
const MissionOrderScript := preload("res://scripts/ui/mission_order.gd")
const DialogueScript := preload("res://scripts/ui/dialogue.gd")

var tree: SceneTree


func _quests() -> Node:
	var world := Node3D.new()
	tree.root.add_child(world)
	var quests: Node = QuestScript.new()
	world.add_child(quests)
	return quests


func _free(quests: Node) -> void:
	quests.get_parent().queue_free()
	await tree.process_frame


## Les paliers au bon moment (délais raccourcis cent fois : 0,6 s, 0,9 s, 1,2 s) : rien avant 60 s ; à 60 s, personne
## à portée de voix (ici, pas de village) : le repère tout de suite, sur une cible restante (ticket #337) ; l'indice de
## la secrétaire générale à 120 s ; un progrès efface le repère et recommence au premier palier.
func test_les_paliers_au_bon_moment() -> String:
	var quests := _quests()
	quests.hint_delay = 1.2
	quests.start_data("essai", Essai.charger("essai"))
	quests.targets = {"x": [Vector3(3, 0, 4)]}
	var msg := ""
	await tree.create_timer(0.4).timeout
	if quests._help != 0 or quests.beacon != Vector3.INF:
		msg = "rien avant 60 s (palier %d)" % quests._help
	await tree.create_timer(0.35).timeout  # 0,75 s : après 60 s
	if msg == "" and (quests._help != 2 or quests.beacon != Vector3(3, 0, 4)):
		msg = "à 60 s, personne pour le dire : le repère sur la cible (palier %d, %s)" % [quests._help, quests.beacon]
	await tree.create_timer(0.3).timeout  # 1,05 s : après 90 s
	if msg == "" and (quests._help != 2 or quests.beacon != Vector3(3, 0, 4)):
		msg = "à 90 s, toujours le repère (palier %d, %s)" % [quests._help, quests.beacon]
	if msg == "" and quests.last_hint != "":
		msg = "pas d'indice de la secrétaire avant 120 s"
	await tree.create_timer(0.3).timeout  # 1,35 s : après 120 s
	if msg == "" and quests.last_hint == "":
		msg = "à 120 s, l'indice de la secrétaire générale"
	if msg == "":
		quests.force_next_step()
		await tree.process_frame
		if quests.beacon != Vector3.INF or quests._help != 0:
			msg = "un progrès efface le repère et recommence au premier palier"
	await _free(quests)
	return msg


## La réplique de 60 s est entendue : l'habitant qui la dit est choisi à portée de voix du joueur, pas au-delà (choisi
## à 9 m, il parlait dans le vide, on n'entend qu'à 6 m ; la réplique comptait pour dite, PR #352).
func test_la_replique_de_60_s_est_entendue() -> String:
	if QuestScript.TALK_REACH >= DialogueScript.HEARING_DISTANCE - 0.5:
		return "l'habitant du rappel (%.1f m) doit être bien à portée de voix (%.1f m)" % [QuestScript.TALK_REACH,
			DialogueScript.HEARING_DISTANCE]
	return ""


## Un avancement (une boîte aux lettres servie sur trois) est un progrès : le repère s'efface, l'aide repart de zéro
## (elle restait au dernier palier : le joueur distrait, perdu 600 s, ticket #337).
func test_un_avancement_relance_l_aide() -> String:
	var quests := _quests()
	quests.hint_delay = 1.2
	quests.start_data("essai", Essai.charger("essai"))
	quests.targets = {"x": [Vector3(3, 0, 4)]}
	var msg := ""
	await tree.create_timer(1.0).timeout  # après 90 s : le repère
	if quests.beacon == Vector3.INF:
		msg = "la scène : un repère après 90 s"
	quests.set_progress("x", "1/3")
	if msg == "" and (quests.beacon != Vector3.INF or quests._help != 0 or quests._stuck > 0.01):
		msg = "« 1/3 » : le repère s'efface et l'aide repart (palier %d, %s)" % [quests._help, quests.beacon]
	await tree.create_timer(0.75).timeout  # de nouveau 60 s sans rien : l'aide revient (le palier ; la cible posée à la
	if msg == "" and quests._help < 1:  # main a pu être recalculée entre-temps)
		msg = "après l'avancement, l'aide revient (palier %d)" % quests._help
	await _free(quests)
	return msg


## Pendant une conversation, le compteur s'arrête : aucune aide ne coupe ce que fait le joueur.
func test_rien_pendant_une_conversation() -> String:
	var quests := _quests()
	var talks := Conversations.new()
	tree.root.add_child(talks)
	talks.pending = {1: {"pnj": 0, "sujet": "x"}}
	quests.hint_delay = 0.6
	quests.start_data("essai", Essai.charger("essai"))
	await tree.create_timer(0.8).timeout
	var msg := "" if quests._help == 0 and quests.last_hint == "" else "une aide en pleine conversation (palier %d)" % quests._help
	talks.pending = {}
	await tree.create_timer(0.5).timeout
	if msg == "" and quests._help == 0:
		msg = "la conversation finie, le compteur repart"
	talks.queue_free()
	await _free(quests)
	return msg


## Chaque objectif de la mission (la quête principale, qu'on ne peut pas laisser de côté) a sa réplique de rattrapage.
func test_chaque_objectif_de_la_mission_a_sa_replique() -> String:
	var q: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/quetes/rond_point.json"))
	for st: Dictionary in q["etapes"]:
		for o: Dictionary in st["objectifs"]:
			var line := str(o.get("rattrapage", ""))
			if line.length() < 20:
				return "l'objectif « %s » (%s) n'a pas de réplique de rattrapage" % [o["id"], st["id"]]
	return ""


## Chaque réplique qui donne une tâche (dite au début d'une étape) a sa phrase à retenir : si on passe le dialogue,
## elle est sur l'ordre de mission.
func test_chaque_replique_qui_donne_une_tache_se_retient() -> String:
	var lines: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogues.json")) as Dictionary)["repliques"]
	var dir := DirAccess.open("res://data/quetes")
	for f in dir.get_files():
		if not f.ends_with(".json"):
			continue
		var q: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/quetes/" + f))
		for st: Dictionary in q.get("etapes", []):
			for a: Dictionary in st.get("au_debut", []):
				if str(a.get("type", "")) == "dire":
					var id := str(a["replique"])
					if str((lines.get(id, {}) as Dictionary).get("retenir", "")) == "":
						return "%s (%s, étape %s) : pas de phrase « retenir »" % [id, f, st["id"]]
	return ""


## Ce qu'on m'a dit s'inscrit une fois, et l'ordre de mission en montre les trois plus récentes.
func test_ce_qu_on_m_a_dit_sur_l_ordre_de_mission() -> String:
	var quests := _quests()
	quests.start_data("essai", Essai.charger("essai"))
	for t in ["Gérard : le registre est perdu.", "Sylvie : quatre poules.", "Gérard : le registre est perdu.",
			"Kévin : la rampe.", "Nadia : le serveur."]:
		quests.remember(t)
	var heard: Array = quests.memo
	var c: Dictionary = MissionOrderScript.content([], [], {}, {}, {}, heard)
	await _free(quests)
	if heard.size() != 4:
		return "chaque phrase une fois : %s" % [heard]
	var shown: Array = c["entendu"]
	return "" if shown == ["Sylvie : quatre poules.", "Kévin : la rampe.", "Nadia : le serveur."] \
		else "les trois plus récentes sur l'ordre de mission : %s" % [shown]


## La ligne du moment : le premier objectif qui reste, avec son avancement.
func test_la_ligne_du_moment() -> String:
	var quests := _quests()
	quests.start_data("essai", Essai.charger("essai"))
	var first := str((quests.objectives()[0] as Dictionary)["texte"])
	var line := CatchUp.current_line()
	await _free(quests)
	return "" if line == first else "« %s » au lieu de « %s »" % [line, first]
