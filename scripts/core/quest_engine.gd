class_name QuestEngine
extends Node
## Le moteur de quêtes (ticket #61), nœud « Quetes ». Les quêtes sont des données : data/quetes/<id>.json
## (format décrit dans docs/quetes.md). « Les contenus vont dans des fichiers de données, pas en dur dans le code. »
##
## L'hôte fait autorité : il reçoit les événements du jeu (un document remis à un PNJ, un document complété, un
## événement nommé…), vérifie les objectifs de l'étape en cours, joue les actions de fin d'étape et passe à la suivante.
## L'état (quête, étape, objectifs faits) est synchronisé : le pense-bête des clients le lit (ticket #64).

signal step_changed(step_index: int)  ## sur tous les ordinateurs, quand l'étape change
signal objective_done(objective_id: String)
signal quest_finished(quest_id: String)
signal hint_given(text: String)  ## (hôte) la secrétaire générale a donné un indice (ticket #64)

const DIR := "res://data/quetes"
## L'aide graduée (docs/systemes/03-interface.md, « Le jeu rattrape », ticket #336) : sans progrès, le jeu aide de plus
## en plus, doucement ; le compteur repart à chaque progrès et s'arrête en conversation, en cinématique, au tutoriel.
const TALK_DELAY := 60.0  ## un habitant proche (ou un collègue) parle de l'objectif (sa réplique « rattrapage »)
const BEACON_DELAY := 90.0  ## un repère dans le monde, sur la cible la plus proche (l'épingle et sa ligne au sol)
const HINT_DELAY := 120.0  ## l'indice de la secrétaire générale (le plus vague d'abord)
## (mètres) l'habitant qui parle est à portée de voix d'un joueur : en deçà de ce qu'on entend (Dialogue), avec de la
## marge (le joueur marche). À 9 m, la réplique partait dans le vide (on n'entend qu'à 6 m) et comptait pour dite :
## le joueur distrait attendait le repère de 90 s (essai de la PR #352).
const TALK_REACH := Dialogue.HEARING_DISTANCE - 1.0
const HINT_GIVER := "secretaire"
const CONDITIONS := ["remettre", "envoyer", "dossier", "document_complet", "poser", "evenement", "delai", "soutien", "vote", "budget",
	"chantier", "accompagner"]
const RESTOCK_DELAY := 6.0  ## une pile posée par l'étape (le projet sur le banc…) revient si toutes ses feuilles sont parties
const GIVE_REACH := 3.0  ## (hôte) distance max entre le joueur et le PNJ à qui il remet un document (tolérance réseau)
const ACTIONS := ["donner_document", "poser_documents", "dire", "popularite", "budget", "evenement", "changer_date",
	"fin_de_journee", "poser_objet", "relation", "liberer_objet", "chantier", "liberer_habitant", "cinematique"]

## État synchronisé (écrit par l'hôte).
var quest_id := ""
var step_index := -1  ## -1 : pas de quête ; = nombre d'étapes : quête terminée
var done := []  ## identifiants des objectifs faits dans l'étape en cours
var progress := {}  ## avancement affiché d'un objectif : {objectif: "3/7"} (pièces d'un dossier déposées)

var quest := {}  ## la quête chargée (données)
var _step_time := 0.0  ## (hôte) temps passé dans l'étape en cours
var _shown_step := -1
var hint_delay := HINT_DELAY
var last_hint := ""  ## (hôte) dernier indice donné (tests)
var _stuck := 0.0  ## (hôte) temps sans progrès
var _hint_index := 0  ## (hôte) prochain indice de l'étape (du plus vague au plus précis)
var _reminded := false  ## (hôte) « secrétaire GÉNÉRALE de mairie » déjà rappelé
var _counts := {}  ## (hôte) objectif -> nombre de fois réussi (conditions avec « nombre »)
var _convinced := {}  ## (hôte) « objectif:PNJ » déjà servis (on ne convainc pas deux fois le même habitant)
var _actor := 0  ## (hôte) le dernier joueur qui a fait avancer la quête (il reçoit les documents donnés)
var _near_carrier := 0  ## (hôte) le dernier porteur d'un objet compté par « poser » (celui qui l'a posé)
var targets := {}  ## où se font les objectifs de l'étape (ticket #272) : {objectif: [Vector3…]}, calculé par l'hôte
var beacon := Vector3.INF  ## (envoyé à tous) le repère de l'aide à 90 s, ou INF ; s'efface au premier progrès
var memo: Array = []  ## (envoyé à tous) « ce qu'on m'a dit » : les phrases utiles des répliques (« retenir »), ticket #336
var _help := 0  ## (hôte) le dernier palier d'aide donné depuis le dernier progrès (0 : aucun, 1 : réplique, 2 : repère)
var _told := {}  ## (hôte) objectif -> sa réplique de rattrapage a déjà été dite (une fois, pas en boucle)
var _targets_t := 0.0
var _empty_since := {}  ## (hôte) document posé par l'étape -> temps depuis qu'il n'en reste plus une feuille
var staged := true  ## les actions « cinematique » lancent leur scène ; (tests) sans
var secondary := false  ## une quête secondaire (ticket #127) : chez l'hôte seulement, menée par SideQuests


func _init(is_secondary := false) -> void:
	secondary = is_secondary
	name = "Quetes"
	if secondary:
		return  # son état est envoyé aux autres par SideQuests
	var cfg := SceneReplicationConfig.new()
	for prop in [":quest_id", ":step_index", ":done", ":progress", ":targets", ":beacon", ":memo"]:
		var path := NodePath("." + prop)
		cfg.add_property(path)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
		cfg.property_set_spawn(path, true)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_config = cfg
	add_child(sync)


func _enter_tree() -> void:
	set_multiplayer_authority(1)


func _ready() -> void:
	if secondary:
		add_to_group("quetes_secondaires")
		return
	add_to_group("quetes")
	add_to_group("bug_state")


static func current() -> QuestEngine:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("quetes") as QuestEngine if tree != null else null


## (hôte) Ce PNJ a-t-il déjà reçu le document de cet objectif ?
func was_given(objective_id: String, npc_index: int) -> bool:
	return _convinced.has("%s:%d" % [objective_id, npc_index])


## (hôte) Les cibles des objectifs restants de l'étape, mises à jour chaque seconde (envoyées à tous).
func _update_targets(delta: float) -> void:
	_targets_t += delta
	if _targets_t < 1.0:
		return
	_targets_t = 0.0
	var next := {}
	for o: Dictionary in current_step().get("objectifs", []):  # (les données, pas l'affichage)
		var id := str(o.get("id", ""))
		if done.has(id):
			continue
		var at := QuestTargets.of(o, self)
		if not at.is_empty():
			next[id] = at
	if next != targets:
		targets = next


func is_authority() -> bool:
	return is_multiplayer_authority()


# ---------------------------------------------------------------- chargement et validation

## Charge une quête (data/quetes/<id>.json). Renvoie {} et écrit des avertissements si elle est mal écrite.
static func load_quest(id: String) -> Dictionary:
	var path := DIR.path_join(id + ".json")
	if not FileAccess.file_exists(path):
		Log.warn("quetes", "Quête introuvable : " + path)
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary:
		Log.warn("quetes", "Quête illisible (JSON) : " + path)
		return {}
	var problems := validate(d)
	for p in problems:
		Log.warn("quetes", "%s : %s" % [id, p])
	return d if problems.is_empty() else {}


## Les problèmes d'une quête (liste vide : elle est bien écrite).
static func validate(q: Dictionary) -> Array:
	var out := []
	if str(q.get("id", "")) == "" or str(q.get("titre", "")) == "":
		out.append("il manque « id » ou « titre »")
	var steps: Variant = q.get("etapes", null)
	if not steps is Array or (steps as Array).is_empty():
		out.append("il faut au moins une étape (« etapes »)")
		return out
	for s: Variant in steps:
		if not s is Dictionary or not (s as Dictionary).has("id") or not (s as Dictionary).has("objectifs"):
			out.append("une étape sans « id » ou « objectifs »")
			continue
		var step: Dictionary = s
		for o: Variant in step["objectifs"]:
			var obj: Dictionary = o if o is Dictionary else {}
			var cond: Dictionary = obj.get("condition", {})
			if not CONDITIONS.has(cond.get("type", "")):
				out.append("étape %s : condition inconnue « %s »" % [step["id"], cond.get("type", "")])
			if str(obj.get("texte", "")) == "":
				out.append("étape %s : un objectif sans « texte » (pour le pense-bête)" % step["id"])
			if cond.get("type", "") == "poser" and cond.has("objet"):  # un objet (l'échelle, Pompon…), pas un document
				if not PropModels.KINDS.has(str(cond["objet"])):
					out.append("étape %s : objet inconnu « %s »" % [step["id"], cond["objet"]])
			elif cond.get("type", "") in ["remettre", "envoyer", "document_complet", "poser"] and Documents.get_type(str(cond.get("document", ""))).is_empty():
				out.append("étape %s : document inconnu « %s »" % [step["id"], cond.get("document", "")])
			if cond.get("type", "") == "accompagner" and (Residents.by_id(str(cond.get("habitant", ""))).is_empty() \
					or not (cond.get("destination") is Array and (cond["destination"] as Array).size() == 2)):
				out.append("étape %s : « accompagner » sans « habitant » connu ou sans « destination » [x, z]" % step["id"])
			if cond.get("type", "") == "budget" and int(cond.get("montant", 0)) <= 0:
				out.append("étape %s : « budget » sans « montant »" % step["id"])
			if cond.get("type", "") == "soutien" and int(cond.get("nombre", 0)) < 1:
				out.append("étape %s : « soutien » sans « nombre » d'habitants" % step["id"])
			if cond.get("type", "") == "remettre" and str(cond.get("pnj", "")) == "":
				out.append("étape %s : « remettre » sans « pnj »" % step["id"])
			if cond.get("type", "") == "poser" and not (cond.get("pres_de") is Array and (cond["pres_de"] as Array).size() == 2):
				out.append("étape %s : « poser » sans « pres_de » [x, z]" % step["id"])
			if cond.get("type", "") == "dossier":
				var pieces: Variant = cond.get("pieces", null)
				if not pieces is Array or (pieces as Array).is_empty():
					out.append("étape %s : « dossier » sans « pieces »" % step["id"])
				else:
					for pc: Variant in pieces:
						if not pc is Dictionary or Documents.get_type(str((pc as Dictionary).get("document", ""))).is_empty():
							out.append("étape %s : pièce inconnue « %s »" % [step["id"], pc])
			if cond.get("type", "") in ["envoyer", "dossier"] and cond.has("reponse") and Documents.get_type(str(cond["reponse"])).is_empty():
				out.append("étape %s : document de réponse inconnu « %s »" % [step["id"], cond["reponse"]])
			if obj.has("reponse") and not Dialogue.has_line(str(obj["reponse"])):
				out.append("étape %s : réplique inconnue « %s »" % [step["id"], obj["reponse"]])
		for p: Variant in step.get("postes", []):  # les postes des quêtes secondaires (ticket #128)
			var post: Dictionary = p if p is Dictionary else {}
			if not post.has("id") or not post.has("position") or str(post.get("texte", "")) == "":
				out.append("étape %s : un poste sans id, position ou texte" % step["id"])
			elif post.has("dire") and not Dialogue.has_line(str((post["dire"] as Dictionary).get("replique", ""))):
				out.append("étape %s : réplique inconnue « %s »" % [step["id"], post["dire"].get("replique", "")])
		for a: Variant in step.get("a_la_fin", []) + step.get("au_debut", []):
			if not a is Dictionary or not ACTIONS.has((a as Dictionary).get("type", "")):
				out.append("étape %s : action inconnue « %s »" % [step["id"], a])
			elif (a as Dictionary)["type"] == "dire" and not Dialogue.has_line(str((a as Dictionary).get("replique", ""))):
				out.append("étape %s : réplique inconnue « %s »" % [step["id"], (a as Dictionary).get("replique", "")])
			elif (a as Dictionary)["type"] in ["donner_document", "poser_documents"] and Documents.get_type(str((a as Dictionary).get("document", ""))).is_empty():
				out.append("étape %s : document inconnu « %s »" % [step["id"], (a as Dictionary).get("document", "")])
			elif (a as Dictionary).has("reassort") and not Dialogue.has_line(str(((a as Dictionary)["reassort"] as Dictionary).get("replique", ""))):
				out.append("étape %s : réplique de réassort inconnue « %s »" % [step["id"], (a as Dictionary)["reassort"]])
	return out


# ---------------------------------------------------------------- déroulement (hôte)

## Hôte : commence une quête à sa première étape (ou à l'étape `step`, débogage et captures).
func start(id: String, step := 0) -> bool:
	return start_data(id, load_quest(id), step)


## Hôte : commence une quête déjà chargée (quêtes secondaires, tests).
func start_data(id: String, q: Dictionary, step := 0) -> bool:
	if q.is_empty():
		return false
	quest = q
	quest_id = id
	_enter_step(clampi(step, 0, (q["etapes"] as Array).size() - 1))
	Log.info("quetes", "Quête « %s » commencée" % q["titre"])
	return true


func steps() -> Array:
	if quest.is_empty() and quest_id != "":
		quest = load_quest(quest_id)  # chez un client : on charge les mêmes données
	return quest.get("etapes", [])


func current_step() -> Dictionary:
	var s := steps()
	return s[step_index] if step_index >= 0 and step_index < s.size() else {}


func is_finished() -> bool:
	return step_index >= 0 and step_index >= steps().size()


## Les objectifs de l'étape en cours : [{id, texte, fait}], pour le pense-bête.
func objectives() -> Array:
	var out := []
	for o: Dictionary in current_step().get("objectifs", []):
		var text: String = o["texte"]
		if str(progress.get(o["id"], "")) != "":
			text += " (%s)" % progress[o["id"]]
		out.append({"id": o["id"], "texte": text, "fait": done.has(o["id"])})
	return out


func _enter_step(index: int) -> void:
	step_index = index
	done = []
	progress = {}
	_step_time = 0.0
	_progressed()
	_hint_index = 0
	_counts = {}
	_empty_since = {}
	if not is_finished():
		for a: Dictionary in current_step().get("au_debut", []):  # ce qui arrive au début de l'étape
			_act(a)
		var start_progress := {}
		for o: Dictionary in current_step().get("objectifs", []):  # « 0/3 » sur le pense-bête dès le début
			if int(o["condition"].get("nombre", 1)) > 1:
				start_progress[o["id"]] = "0/%d" % int(o["condition"]["nombre"])
		progress = start_progress
	if is_finished():
		Log.info("quetes", "Quête « %s » terminée" % quest.get("titre", quest_id))
		quest_finished.emit(quest_id)
	else:
		Log.info("quetes", "Étape : %s" % current_step().get("titre", current_step()["id"]))


func _physics_process(delta: float) -> void:
	if _shown_step != step_index:  # sur tous les ordinateurs
		_shown_step = step_index
		step_changed.emit(step_index)
	if not is_authority() or quest.is_empty() or is_finished():
		return
	_step_time += delta
	if not _guided():
		_stuck += delta
	_update_targets(delta)
	_restock(delta)
	if not secondary:
		_help_step()
	for o: Dictionary in current_step().get("objectifs", []):
		if done.has(o["id"]):
			continue
		var c: Dictionary = o["condition"]
		if c["type"] == "delai" and _step_time >= float(c.get("secondes", 0.0)):
			_complete(o["id"])
		elif c["type"] == "document_complet":
			_reach(o, _count_complete(str(c["document"])))
		elif c["type"] == "poser":
			var n := _count_near(c)
			if n >= int(c.get("nombre", 1)) and _near_carrier != 0:
				_actor = _near_carrier  # (celui qui l'a posé : l'habitant aidé s'en souviendra, « relation » à la fin)
			_reach(o, n)
		elif c["type"] == "accompagner":  # un habitant nous suit jusque-là (ticket #205)
			var sch := Schedules.current()
			if sch != null:
				var dest: Array = c["destination"]
				sch.escort(str(c["habitant"]), Vector2(float(dest[0]), float(dest[1])), float(c.get("rayon", 1.8)))
				if sch.escort_arrived(str(c["habitant"])):
					var guide := _nearest_player(Vector3(float(dest[0]), 0, float(dest[1])))
					if guide != 0:
						_actor = guide  # (celui qui l'a ramené)
					_complete(o["id"])
		elif c["type"] == "soutien":
			_reach(o, supporters_count(int(c.get("seuil", Relations.SUPPORT))))
		elif c["type"] == "vote":  # le conseil a voté le projet (ticket #173)
			_reach(o, 1 if Council.current() != null and Council.current().adopted else 0)
		elif c["type"] == "chantier":  # une phase du chantier est finie (ticket #175)
			var ch := Chantier.current()
			var i := ch.index_of(str(c["phase"])) if ch != null else -1
			if i >= 0:
				var pr := ch.progress_of(i)
				if progress.get(o["id"], "") != "%d/%d" % [pr.x, pr.y]:
					set_progress(o["id"], "%d/%d" % [pr.x, pr.y])
				if ch.phase > i:
					_complete(o["id"])
		elif c["type"] == "budget":  # le budget communal atteint le montant (ticket #174)
			var state := get_tree().get_first_node_in_group("etat_partie") as GameState
			var have := state.budget if state != null else 0
			var shown := "%s / %s" % [GameState.format_euros(have), GameState.format_euros(int(c["montant"]))]
			if progress.get(o["id"], "") != shown:
				set_progress(o["id"], shown)
			if have >= int(c["montant"]):
				_complete(o["id"])


## (hôte) Le fun d'abord : des joueurs qui ont tout glissé dans les boîtes, tout jeté ou tout donné ne restent pas
## bloqués. Quand il ne reste plus une seule feuille d'une pile posée par l'étape et qu'un objectif reste à faire, la
## pile revient à sa place, avec sa réplique. Seules les piles marquées « reassort » ({pnj, replique}) reviennent : une
## convocation déjà envoyée ne doit pas réapparaître (ticket #318, CI du 08/12).
func _restock(delta: float) -> void:
	var props := Props.current()
	if props == null or done.size() >= current_step().get("objectifs", []).size():
		return
	for a: Dictionary in current_step().get("au_debut", []):
		if str(a.get("type", "")) != "poser_documents" or not a.has("reassort"):
			continue
		var doc_type := str(a["document"])
		var left := false
		for p: Prop in props.all():
			if p.doc_type == doc_type:
				left = true
				break
		if left:
			_empty_since.erase(doc_type)
			continue
		_empty_since[doc_type] = float(_empty_since.get(doc_type, 0.0)) + delta
		if float(_empty_since[doc_type]) < RESTOCK_DELAY:
			continue
		_empty_since.erase(doc_type)
		Log.info("quetes", "Plus une feuille de « %s » : une nouvelle pile revient" % doc_type)
		_act(a)
		var line: Dictionary = a["reassort"]
		if str(line.get("replique", "")) != "":
			_act({"type": "dire", "pnj": line.get("pnj", ""), "replique": line.get("replique", "")})


## Ce que donne un habitant qui soutient le projet quand on le croise, pendant une étape « budget » qui prévoit des
## dons (« don » : euros par habitant ; 0 sinon, ticket #174).
func donation() -> int:
	if quest.is_empty() or is_finished():
		return 0
	for o: Dictionary in current_step().get("objectifs", []):
		if o["condition"]["type"] == "budget" and not done.has(o["id"]):
			return int(o["condition"].get("don", 0))
	return 0


## Le nombre d'habitants qui soutiennent le projet (moteur de relations, ticket #172).
func supporters_count(threshold := Relations.SUPPORT) -> int:
	var rel := Relations.current()
	return rel.supporters(threshold).size() if rel != null else 0


## Conditions d'état (document complet, posé) : `n` documents conviennent maintenant ; avec « nombre », l'avancement.
func _reach(o: Dictionary, n: int) -> void:
	var needed := int(o["condition"].get("nombre", 1))
	if needed > 1 and progress.get(o["id"], "") != "%d/%d" % [mini(n, needed), needed]:
		set_progress(o["id"], "%d/%d" % [mini(n, needed), needed])  # (un de plus sur trois : un progrès)
	if n >= needed:
		_complete(o["id"])


## Conditions d'événement (remise, événement) : une fois de plus. Avec « nombre », il en faut plusieurs ; « effet » :
## ce que rapporte chaque fois ({"popularite": 0.5}).
func _hit(o: Dictionary) -> void:
	var c: Dictionary = o["condition"]
	var n := int(_counts.get(o["id"], 0)) + 1
	_counts[o["id"]] = n
	var effect: Dictionary = c.get("effet", {})
	if effect.has("popularite"):
		var state := get_tree().get_first_node_in_group("etat_partie") as GameState
		if state != null:
			state.popularity += float(effect["popularite"])
	var needed := int(c.get("nombre", 1))
	if needed > 1:
		set_progress(o["id"], "%d/%d" % [mini(n, needed), needed])
	if n >= needed:
		_complete(o["id"])


func _count_complete(doc_type: String) -> int:
	var props := Props.current()
	var n := 0
	if props != null:
		for p in props.all():
			if p.doc_type == doc_type and p.is_complete() and p.wrong_boxes().is_empty():
				n += 1
	return n


## Les documents de ce type posés (pas portés) à moins de `rayon` m du point `pres_de` [x, z].
func _count_near(c: Dictionary) -> int:
	var props := Props.current()
	var n := 0
	if props == null:
		return 0
	var at := Vector2(float(c["pres_de"][0]), float(c["pres_de"][1]))
	_near_carrier = 0
	for p in props.all():
		var match_it := p.kind == str(c["objet"]) if c.has("objet") else p.doc_type == str(c.get("document", ""))
		if match_it and not p.is_carried() \
				and Vector2(p.global_position.x, p.global_position.z).distance_to(at) <= float(c.get("rayon", 1.0)):
			n += 1
			if p.last_carrier != 0:
				_near_carrier = p.last_carrier
	return n


## Hôte : le joueur le plus proche de ce point (0 : aucun).
func _nearest_player(at: Vector3) -> int:
	var best := 0
	var best_d := INF
	for n in get_tree().get_nodes_in_group("player"):
		var pl := n as Player
		if pl != null and pl.global_position.distance_to(at) < best_d:
			best_d = pl.global_position.distance_to(at)
			best = pl.peer_id
	return best


## Les cases qui manquent pour cette condition : toutes les cases, ou seulement `cases` si la condition les nomme.
static func missing_for(doc: Prop, c: Dictionary) -> Array:
	var missing := doc.missing_boxes() + doc.wrong_boxes()
	if c.has("cases"):
		missing = missing.filter(func(b: String) -> bool: return (c["cases"] as Array).has(b))
	return missing


func _complete(objective_id: String) -> void:
	if done.has(objective_id):
		return
	done = done + [objective_id]  # un nouveau tableau : le synchroniseur voit le changement
	_progressed()
	objective_done.emit(objective_id)
	Log.info("quetes", "Objectif fait : %s" % objective_id)
	var all_done := true
	for o: Dictionary in current_step().get("objectifs", []):
		all_done = all_done and done.has(o["id"])
	if all_done:
		for a: Dictionary in current_step().get("a_la_fin", []):
			_act(a)
		_enter_step(step_index + 1)


## Hôte : un événement nommé du jeu (« plateforme_deposee »…), provoqué par le joueur `peer` (0 : personne).
func notify(event_name: String, peer := 0) -> void:
	if not secondary and is_inside_tree():  # les quêtes secondaires, et celles qui se découvrent sur un événement (#127)
		for q: Node in get_tree().get_nodes_in_group("quetes_secondaires"):
			(q as QuestEngine).notify(event_name, peer)
		if SideQuests.current() != null:
			SideQuests.current().notify(event_name, peer)
	if not is_authority() or quest.is_empty() or is_finished():
		return
	for o: Dictionary in current_step().get("objectifs", []):
		var c: Dictionary = o["condition"]
		if c["type"] == "evenement" and c.get("nom", "") == event_name and not done.has(o["id"]):
			if peer != 0:
				_actor = peer
			_hit(o)


## Le joueur local remet le document du dessus de sa pile au PNJ n° `npc_index` (Village.all_npcs).
func request_give(id: String, npc_index: int) -> void:
	if is_authority():
		give_to(multiplayer.get_unique_id(), id, npc_index)
	else:
		_rpc_give.rpc_id(1, id, npc_index)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_give(id: String, npc_index: int) -> void:
	if is_authority():
		give_to(multiplayer.get_remote_sender_id(), id, npc_index)


## Hôte : vérifie la remise (le joueur porte ce document, il est près du PNJ), la joue et fait répondre le PNJ.
## Renvoie le résultat de `give`.
func give_to(peer: int, id: String, npc_index: int) -> String:
	var props := Props.current()
	var village := get_tree().get_first_node_in_group("village") as Village
	var doc := props.find(id) if props != null else null
	if doc == null or doc.carrier != peer or not doc.is_document() or village == null \
			or npc_index < 0 or npc_index >= village.all_npcs.size():
		return "invalide"
	var npc := village.all_npcs[npc_index]
	var player := props._player(peer)
	if player != null and player.global_position.distance_to(npc.global_position) > GIVE_REACH:
		return "invalide"
	var role := village.role_of(npc_index)
	if role == "":
		role = "habitant"  # un électeur, un passant (ticket #78)
	var speaker := role  # l'en-tête de sa bulle (son nom), même quand il compte comme « habitant »
	if doc.doc_type == "projet_rond_point" and player != null:  # un petit moment (ticket #277) : le joueur présente
		var pitch := Dialogue.lines_of("donner_projet_joueur")
		if not pitch.is_empty():
			Dialogue.say(player, str(pitch[randi() % pitch.size()]), Conversations.player_header(peer))
	var objective := _objective_for(doc, role)
	if objective.is_empty() and npc.has_meta("habitant") and not _objective_for(doc, "habitant").is_empty():
		role = "habitant"  # un habitant nommé (Kévin, Nadia…) est aussi un habitant (ticket #178)
		objective = _objective_for(doc, role)
	var engine: QuestEngine = self
	if objective.is_empty():  # peut-être pour une quête secondaire (ticket #127)
		for q: Node in get_tree().get_nodes_in_group("quetes_secondaires"):
			var o := (q as QuestEngine)._objective_for(doc, role)
			if not o.is_empty():
				objective = o
				engine = q
				break
	var council := Council.current()
	if objective.is_empty() and council != null and not council.member_for(role).is_empty():
		# un conseiller municipal : on lui montre le document (il ne le garde pas), sa jauge bouge (ticket #103)
		Dialogue.say(npc, council.show(peer, role, doc), council.header_for(role))
		if Relations.current() != null:
			Relations.current().record_npc(peer, npc_index, "document_montre")
		_feel("montrer", peer, doc, npc)
		return "montre"
	var result := engine.give(peer, doc, role, npc_index)
	if Relations.current() != null:  # un habitant qu'on aide s'en souvient (ticket #124)
		Relations.current().record_npc(peer, npc_index, ("projet_presente" if doc.doc_type == "projet_rond_point" else "aide")
			if result == "" else "document_montre")  # (présenter le projet n'est pas rendre service, ticket #286)
	var angry := false  # un habitant fâché prend quand même le document (jamais bloquant), en grognant (ticket #125)
	if Relations.current() != null and npc.has_meta("habitant"):
		var place := int(Roster.current().member(peer).get("place", peer)) if Roster.current() != null else peer
		angry = Relations.mood(Relations.current().get_relation(str(npc.get_meta("habitant")), place)["sympathie"]) == "fache"
	if result == "" and angry:
		Dialogue.say_line(npc, "remise_fache", speaker)
	elif result == "deja":
		Dialogue.say_line(npc, "remise_deja", speaker)
	elif result == "" and str(objective.get("reponse", "")) == "habitant_projet":
		# sa réaction dit ce qu'il pense du projet, avec du contexte (ticket #277)
		var st := Relations.current().stance(str(npc.get_meta("habitant", ""))) if Relations.current() != null and npc.has_meta("habitant") else "hesite"
		Dialogue.say_line(npc, "reaction_projet_" + st, speaker)
	elif result == "":
		Dialogue.say_line(npc, str(objective.get("reponse", "remise_merci")), speaker)
	elif result.begins_with("incomplet:"):
		Dialogue.say_line(npc, "remise_incomplet", speaker, {"manque": result.trim_prefix("incomplet:")})
	elif doc.doc_type == "projet_rond_point":
		Dialogue.say_line(npc, "remise_projet_en_plus", speaker)  # (déjà assez de monde, ou un figurant à rôle) : il le prend
	else:
		Dialogue.say_line(npc, "remise_pas_pour_moi", speaker)
	# ticket #252 : on tend la feuille ; l'habitant content fait des cœurs, perplexe un « ? » (fâché : rien)
	_feel("donner" if result == "" and not angry else ("montrer" if result == "" or result == "deja" else "refuser"), peer, doc, npc,
		village.all_npcs.find(npc))
	return result


## Hôte : le retour d'une remise, chez tout le monde (Props.play_feel), au-dessus de la tête de l'habitant.
## `npc_index` : l'habitant (village.all_npcs) ; un document qu'il garde (il n'est plus dans le monde) passe de main en
## main dans une petite scène (ticket #332).
func _feel(event: String, peer: int, doc: Prop, npc: Node3D, npc_index := -1) -> void:
	var props := Props.current()
	if props != null:
		var kept := not doc.is_inside_tree()
		props.play_feel(event, peer, doc.prop_id, npc.global_position + Vector3.UP * (PersonModel.HEIGHT + 0.25), npc_index,
			(doc.kind + "|" + doc.family) if kept else "")


func _objective_for(doc: Prop, role: String) -> Dictionary:
	if quest.is_empty() or is_finished():
		return {}
	for o: Dictionary in current_step().get("objectifs", []):
		var c: Dictionary = o["condition"]
		if not done.has(o["id"]) and c["type"] == "remettre" and c.get("pnj", "") == role and c.get("document", "") == doc.doc_type:
			return o
	return {}


## Hôte : le joueur `peer` remet le document `doc` au PNJ de rôle `role`. Renvoie "" (accepté : l'objectif est fait),
## "incomplet:<cases manquantes>" (le PNJ le rend) ou "pas_pour_moi".
## `npc_index` : le PNJ précis (un habitant ne se convainc qu'une fois), -1 s'il ne compte pas.
func give(peer: int, doc: Prop, role: String, npc_index := -1) -> String:
	if quest.is_empty() or is_finished():
		return "pas_pour_moi"
	for o: Dictionary in current_step().get("objectifs", []):
		var c: Dictionary = o["condition"]
		if done.has(o["id"]) or c["type"] != "remettre" or c.get("pnj", "") != role or c.get("document", "") != doc.doc_type:
			continue
		var missing := missing_for(doc, c)
		if not missing.is_empty():
			var names := []
			for c2: Dictionary in Documents.get_type(doc.doc_type).get("cases", []):
				if missing.has(c2["id"]):
					names.append(str(c2.get("libelle", c2["id"])).to_lower())
			return "incomplet:" + ", ".join(names)
		var key := "%s:%d" % [o["id"], npc_index]
		if npc_index >= 0 and _convinced.has(key):
			return "deja"
		if npc_index >= 0:
			_convinced[key] = true
		Log.info("quetes", "Joueur %d remet %s à %s" % [peer, doc.prop_id, role])
		_actor = peer
		var props := Props.current()
		if props != null and c.get("garde", true):
			props.remove_prop(doc.prop_id)  # le PNJ le garde
		_hit(o)
		return ""
	return "pas_pour_moi"


## Hôte : une action de fin d'étape.
func _act(a: Dictionary) -> void:
	var village := get_tree().get_first_node_in_group("village") as Village
	match a["type"]:
		"donner_document":  # un document neuf : dans les bras de celui qui a fait avancer la quête s'il est là, sinon
			# posé devant le PNJ
			var props := Props.current()
			var npc: PersonModel = village.npcs.get(a.get("pnj", ""), null) if village != null else null
			var pos := npc.global_position + npc.global_basis.z * 0.6 + Vector3.UP * 0.3 if npc != null else Vector3.ZERO
			var doc_type := str(a["document"])
			if props != null:
				var doc := props.spawn_document(doc_type, pos, a.get("cases", {}),
					str(a.get("famille", Documents.get_type(doc_type).get("famille", PropModels.DEFAULT_FAMILY))))
				var actor := props._player(_actor)
				if doc != null and _actor != 0 and (npc == null or actor == null or actor.global_position.distance_to(npc.global_position) < GIVE_REACH):
					props.pick(_actor, doc.prop_id, false)
		"poser_documents":  # des documents neufs posés là (tracts sur le banc…) : {document, nombre, position, famille}
			var props := Props.current()
			var doc_type := str(a["document"])
			var at: Array = a.get("position", [0, 0.3, 0])
			var n := int(a.get("nombre", 1))
			for i in n:  # côte à côte (une pile de six basculait et tout tombait par terre, ticket #279)
				if props != null:
					var dx := (i - (n - 1) / 2.0) * float(a.get("ecart", 0.17))
					props.spawn_document(doc_type, Vector3(float(at[0]) + dx, float(at[1]), float(at[2])),
						{}, str(a.get("famille", Documents.get_type(doc_type).get("famille", PropModels.DEFAULT_FAMILY))))
		"dire":
			var npc: PersonModel = village.npcs.get(a.get("pnj", ""), null) if village != null else null
			if npc != null:
				Dialogue.say_line(npc, str(a["replique"]), str(a.get("pnj", "")))
		"relation":  # un habitant s'en souviendra (ticket #127) : {habitant, evenement} (data/relations.json)
			if Relations.current() != null and _actor != 0:
				Relations.current().record(_actor, str(a.get("habitant", "")), str(a.get("evenement", "aide")))
		"popularite":
			var state := get_tree().get_first_node_in_group("etat_partie") as GameState
			if state != null:
				state.popularity += float(a.get("delta", 0))
		"budget":
			var state := get_tree().get_first_node_in_group("etat_partie") as GameState
			if state != null:
				state.budget += int(a.get("delta", 0))
		"evenement":
			notify(str(a.get("nom", "")))
		"changer_date":  # le lendemain dans la même journée de jeu (samedi → dimanche des élections)
			var state := get_tree().get_first_node_in_group("etat_partie") as GameState
			if state != null:
				state.date = state.story_date(str(a["date"])) if a.has("date") else state.date
				state.hour = float(a.get("heure", state.hour))
		"poser_objet":  # un objet neuf posé là (le tuyau compteur…) : {objet, position} ; ou plusieurs : {objet, positions}
			var props := Props.current()
			var at: Array = a.get("position", [0, 0.3, 0])
			if a.has("positions") and props != null:  # (les poules échappées, ticket #205)
				for k in (a["positions"] as Array).size():
					var pp: Array = a["positions"][k]
					if props.find("%s_%d" % [a["objet"], k + 1]) == null:
						props.spawn_object(str(a["objet"]), Vector3(float(pp[0]), float(pp[1]), float(pp[2])))
			elif props != null:
				var where := Vector3(float(at[0]), float(at[1]), float(at[2]))
				var o := props.find("%s_1" % a.get("objet", ""))
				if o == null:
					o = props.spawn_object(str(a.get("objet", "")), where)
				elif a.get("fige", false):  # il existe déjà (Pompon vit sa vie, ticket #300) : le voilà monté là-haut
					o.release_at(Transform3D(o.global_basis, where))
				if o != null and a.get("fige", false):  # coincé là-haut (le chat sur le toit) jusqu'à « liberer_objet »
					o.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
					o.freeze = true
					o.set_meta("fige", true)  # (Pompon ne descend pas tout seul)
		"liberer_objet":  # l'objet coincé descend : {objet (identifiant), position} (ticket #128)
			var props := Props.current()
			var o := props.find(str(a.get("objet", ""))) if props != null else null
			var to: Array = a.get("position", [])
			if o != null:
				if to.size() == 3:
					o.global_position = Vector3(float(to[0]), float(to[1]), float(to[2]))
				o.freeze = false
				o.sleeping = false
				if o.has_meta("fige"):
					o.remove_meta("fige")
					o.set_meta("attend", true)  # descendu, il attend qu'on le porte (Pompon ne repart pas seul)
		"liberer_habitant":  # l'habitant accompagné reprend sa journée : {habitant} (ticket #205)
			if Schedules.current() != null:
				Schedules.current().stop_escort(str(a.get("habitant", "")))
		"cinematique":  # une scène chez tout le monde : {id, params} (data/cinematiques/<id>.json ; tickets #289 à #291)
			var cs := Cutscenes.current()
			if cs != null and staged:
				cs.start(str(a.get("id", "")), (a.get("params", {}) as Dictionary).duplicate())
		"chantier":  # le chantier passe à cette phase : {phase} (ticket #175)
			if Chantier.current() != null:
				Chantier.current().begin(str(a.get("phase", "")))
		"fin_de_journee":  # le carton d'ellipse, puis la journée suivante
			var days := Days.current()
			if days != null:
				days.running = true
				days.end_day(true)


## Hôte : l'objectif « envoyer » de l'étape en cours qui attend ce document (ou {}), voir Mail.
func sent_objective(doc: Prop) -> Dictionary:
	if quest.is_empty() or is_finished():
		return {}
	for o: Dictionary in current_step().get("objectifs", []):
		var c: Dictionary = o["condition"]
		if done.has(o["id"]):
			continue
		if c["type"] == "envoyer" and c.get("document", "") == doc.doc_type:
			return o
		if c["type"] == "dossier":
			for pc: Dictionary in c["pieces"]:
				if pc["document"] == doc.doc_type:
					return o
	return {}


## Hôte : l'avancement affiché d'un objectif (« 3/7 » ; "" pour l'effacer).
## Un avancement nouveau (« 2/3 », un don, une tranche du chantier) est un progrès : l'aide graduée repart de zéro
## (seul le « 1/3 » des conditions d'état le disait : une boîte aux lettres servie laissait l'aide au dernier palier,
## le joueur distrait est resté perdu 600 s, ticket #337).
func set_progress(objective_id: String, text: String) -> void:
	if text != "" and str(progress.get(objective_id, "")) != text:
		_progressed()
	var copy := progress.duplicate()  # un nouveau dictionnaire : le synchroniseur voit le changement
	if text == "":
		copy.erase(objective_id)
	else:
		copy[objective_id] = text
	progress = copy


## Hôte : un objectif de l'étape en cours est fait (la réponse au courrier est arrivée).
func complete_objective(objective_id: String) -> void:
	for o: Dictionary in current_step().get("objectifs", []):
		if o["id"] == objective_id:
			_complete(objective_id)


# ---------------------------------------------------------------- l'aide graduée (ticket #336)

## Un progrès : le compteur repart, le repère s'efface, l'aide recommence au premier palier.
func _progressed() -> void:
	_stuck = 0.0
	_help = 0
	if beacon != Vector3.INF:
		beacon = Vector3.INF


## (hôte) Les paliers, dans l'ordre : 60 s une réplique, 90 s un repère, 120 s l'indice de la secrétaire générale.
## Les délais des paliers suivent `hint_delay` (en proportion : les tests les raccourcissent tous ensemble).
func _help_step() -> void:
	var k := hint_delay / HINT_DELAY
	if _help < 1 and _stuck >= TALK_DELAY * k:
		_help = 1
		if not help_talk():  # personne à portée de voix (ou déjà dit) : le repère tout de suite, sans attendre 30 s
			_help = 2  # de plus (le joueur distrait, parti seul au bout du village : 157 s sans progrès, ticket #337)
			help_beacon()
	if _help < 2 and _stuck >= BEACON_DELAY * k:
		_help = 2
		help_beacon()
	if _stuck >= hint_delay and _hint_index < (current_step().get("indices", []) as Array).size() and _someone_near_giver():
		give_hint()


## Le premier objectif qui reste à faire dans l'étape (données), ou {}.
func next_objective() -> Dictionary:
	for o: Dictionary in current_step().get("objectifs", []):
		if not done.has(o["id"]):
			return o
	return {}


## (hôte) Palier 1 : l'habitant le plus proche d'un joueur (à portée de voix) dit la réplique de rattrapage de
## l'objectif en cours (« rattrapage » dans les données), une fois par objectif. Vrai s'il l'a dite.
func help_talk() -> bool:
	var o := next_objective()
	var line := str(o.get("rattrapage", ""))
	if line == "" or _told.has(str(o["id"])):
		return false
	var near := _nearest_npc_to_player()
	if near.is_empty():
		return false
	_told[str(o["id"])] = true
	Dialogue.say(near[1], line, Dialogue.header_of(str(near[0])))
	Log.info("quetes", "Rattrapage (60 s) : %s" % line)
	return true


## (hôte) Palier 2 : un repère sur la cible restante la plus proche d'un joueur (chaque ordinateur le montre).
func help_beacon() -> void:
	var best := Vector3.INF
	var best_d := INF
	var players := get_tree().get_nodes_in_group("player") if is_inside_tree() else []
	for id: String in targets:
		for at: Vector3 in targets[id]:
			for p: Node in players:
				var d := (p as Node3D).global_position.distance_to(at)
				if d < best_d:
					best_d = d
					best = at
			if players.is_empty() and best == Vector3.INF:
				best = at
	beacon = best
	if best != Vector3.INF:
		Log.info("quetes", "Rattrapage (90 s) : repère en (%.1f ; %.1f)" % [best.x, best.z])


## L'habitant du village le plus proche d'un joueur, à portée de voix (ni la secrétaire générale : elle a son palier) :
## [identifiant, nœud], ou [].
func _nearest_npc_to_player() -> Array:
	var village := get_tree().get_first_node_in_group("village") as Village if is_inside_tree() else null
	if village == null:
		return []
	var best: Array = []
	var best_d := TALK_REACH
	for p: Node in get_tree().get_nodes_in_group("player"):
		for id: String in village.npcs:
			if id == HINT_GIVER:
				continue
			var npc := village.npcs[id] as Node3D
			if npc == null or not npc.is_inside_tree():
				continue
			var d := npc.global_position.distance_to((p as Node3D).global_position)
			if d < best_d:
				best_d = d
				best = [id, npc]
	return best


## (hôte) Une phrase utile vient d'être dite (« retenir » d'une réplique) : elle s'inscrit sur l'ordre de mission et au
## carnet, « Ce qu'on m'a dit » (une fois chacune ; les plus récentes d'abord à l'affichage).
func remember(text: String) -> void:
	if text == "" or memo.has(text):
		return
	memo = memo + [text]  # (un nouveau tableau : le synchroniseur voit le changement)
	Log.info("quetes", "Retenu : %s" % text)


# ---------------------------------------------------------------- indices (ticket #64)

## Hôte : la secrétaire générale donne l'indice suivant de l'étape (du plus vague au plus précis).
## « La secrétaire générale a toujours raison » : la première fois, elle rappelle son titre (règle secretaire-general).
func give_hint() -> void:
	var hints: Array = current_step().get("indices", [])
	if _hint_index >= hints.size():
		return
	last_hint = str(hints[_hint_index])
	_hint_index += 1
	_stuck = 0.0
	var village := get_tree().get_first_node_in_group("village") as Village
	var npc: PersonModel = village.npcs.get(HINT_GIVER, null) if village != null else null
	if npc != null:
		if not _reminded:
			Dialogue.say_line(npc, "secretaire_rappel_titre")
		Dialogue.say(npc, last_hint, Dialogue.header_of(HINT_GIVER))
	_reminded = true
	Log.info("quetes", "Indice %d/%d : %s" % [_hint_index, hints.size(), last_hint])
	hint_given.emit(last_hint)


## Le joueur est-il déjà guidé (une cinématique, le tutoriel) ? Alors on ne compte pas le temps « sans progrès » :
## la secrétaire donnait un indice cinq secondes après la cinématique d'ouverture, en plein tutoriel (film du joueur
## virtuel du 03/12).
func _guided() -> bool:
	var cs := Cutscenes.current()
	if cs != null and cs.playing != "":
		return true
	var tuto := Tutorial.current()
	if tuto != null and tuto.index >= 0 and tuto.index < tuto.steps.size():
		return true
	var talks := Conversations.current()  # en conversation, le compteur s'arrête (ticket #336)
	return talks != null and not talks.pending.is_empty()


## Un joueur est-il à portée de voix de la secrétaire générale ? (Sans joueur ni village, par exemple en test : oui.)
func _someone_near_giver() -> bool:
	var village := get_tree().get_first_node_in_group("village") as Village
	var npc: PersonModel = village.npcs.get(HINT_GIVER, null) if village != null else null
	var players := get_tree().get_nodes_in_group("player")
	if npc == null or players.is_empty():
		return true
	for p: Node in players:
		if (p as Node3D).global_position.distance_to(npc.global_position) <= Dialogue.HEARING_DISTANCE:
			return true
	return false


## Débogage et tests : l'étape en cours est considérée comme faite.
func force_next_step() -> void:
	if not is_authority() or quest.is_empty() or is_finished():
		return
	for o: Dictionary in current_step().get("objectifs", []):
		_complete(o["id"])


## Pour les rapports de bug (F8).
func bug_state() -> Dictionary:
	return {"quete": quest_id, "etape": step_index, "faits": done}
