class_name Conversations
extends Node
## Reparler aux habitants (ticket #206), nœud « Conversations ». Touche d'action devant un habitant (les mains vides
## ou sans document à remettre) : il aborde un sujet, et le joueur répond en choisissant (écran de dialogue en grand).
## Chaque réponse a des conséquences : sympathie et confiance de l'habitant (moteur de relations), celles de ses voisins
## ou rivaux, la popularité, le budget, une dette ; une promesse qui devra être tenue avant une date ; une quête à
## découvrir. Quand un habitant n'a plus de sujet, il bavarde (selon l'heure, son humeur, l'avancée du rond-point).
##
## Données : data/conversations/*.json (un fichier par habitant, plus « passants » et « commun »). Format :
##   {"sujets": [ {id, habitants, si, priorite, repetable, pause_jours, dit: [lignes], choix: [...]}, … ],
##    "bavardage": [ {habitants, si, lignes: [...]}, … ]}
## habitants : ["gerard"], ["tous"] (les habitants nommés) ou ["passants"] (les anonymes). Un choix :
##   {texte, ton, reponse, effets: {sympathie, confiance, dette, popularite, budget, autres: {habitant: n}},
##    promesse: {id, jours, tenue_si: {quete | etape | sujet}}, tient: id (ou [ids]) de promesse, quete: id, evenement: nom (pour une quête), suite: id}
## ton : l'événement du moteur de relations joué d'abord (TONS) ; il porte les souvenirs, les rumeurs et les goûts.
## si : conditions (toutes vraies) : voir `matches`.
##
## Réseau : l'hôte choisit le sujet et applique les effets ; tout le monde entend l'habitant et la réponse du joueur
## (bulles) ; seul le joueur qui parle voit les choix, chez lui.

const DATA_DIR := "res://data/conversations/"
const REACH := 2.4  ## distance pour parler
const TONS := {"ecoute": "ecoute", "aide": "aide", "promet": "promet", "esquive": "esquive", "bouler": "envoye_bouler",
	"paye": "paye", "blague": "blague", "flatte": "flatte", "franchise": "franchise",
	"argumente": "argumente"}  ## ton -> événement de relations
const PROMISE_KEPT := "promesse_tenue"
const PROMISE_BROKEN := "promesse_non_tenue"
const LEAVE := "plante_la"  ## partir sans répondre
const PASSANTS := "passants"

var topics := {}  ## id -> sujet
var chatter: Array = []  ## [{habitants, si, lignes}]
## (hôte) « habitant:place » -> {id_sujet: jour où il a été abordé}
var seen := {}
## (hôte) promesses en cours : [{id, habitant, place, echeance (jour), tenue_si, texte}]
var promises: Array = []
var kept := {}  ## (hôte) « id:place » -> true : promesses tenues (ou échues)
var pending := {}  ## (hôte) joueur -> {pnj (indice), sujet}
var talks := 0  ## (hôte) conversations entamées (tests)
var _greeted := {}  ## (hôte) « habitant:place » -> le jour où il nous a dit bonjour (ticket #385)
var _said := {}  ## (hôte) « habitant:place » -> lignes de bavardage déjà dites
var _check := 0.0


var _told := {}  ## (hôte) « habitant:place » -> l'avis sur le projet qu'il nous a déjà donné ; « …:parle » : sa phrase dite
const SHOW := "Lui montrer : %s"  ## avec une feuille en main, toujours proposé avant « Au revoir » (ticket #402)
const GOODBYE := "Au revoir"  ## la sortie polie, toujours proposée (ticket #259)
const POLITE_LEAVE := -2  ## réponse « Au revoir » (-1 : partir sans répondre, Échap)


func _init() -> void:
	name = "Conversations"
	_load()


func _enter_tree() -> void:
	set_multiplayer_authority(1)


func _ready() -> void:
	add_to_group("conversations")
	add_to_group("bug_state")


static func current() -> Conversations:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("conversations") as Conversations if tree != null else null


func _load() -> void:
	for f in DirAccess.get_files_at(DATA_DIR):
		if not f.ends_with(".json"):
			continue
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_DIR + f))
		if not d is Dictionary:
			Log.error("conversations", "Fichier illisible : " + DATA_DIR + f)
			continue
		for t: Dictionary in d.get("sujets", []):
			if topics.has(t["id"]):
				Log.error("conversations", "Sujet en double : " + str(t["id"]))
			topics[t["id"]] = t
		chatter.append_array(d.get("bavardage", []))


# ---------------------------------------------------------------- choisir un sujet (pur)

## Ce sujet (ou ce bavardage) concerne-t-il cet habitant ? (pur) "" : un passant anonyme.
static func concerns(entry: Dictionary, resident: String) -> bool:
	var who: Array = entry.get("habitants", ["tous"])
	if resident == "":
		return who.has(PASSANTS)
	return who.has(resident) or who.has("tous")


## Les conditions d'un sujet sont-elles réunies ? (pur) `ctx` : voir `context`.
##   humeur: ["ami", "neutre", "fache"]   sympathie_min / sympathie_max   confiance_min / confiance_max   dette_min
##   heure_min / heure_max (heure_min > heure_max : à cheval sur minuit)   nuit: true/false   jour_min
##   etapes: ["financer", …] (étape en cours du rond-point, « fini » après l'inauguration)   etape_min: "baliser"
##   avis: ["pour", "hesite", "contre"]   apres: id (sujet déjà abordé)   pas_apres: id
##   quete_finie / quete_pas_finie: id   quete_etape: "quete:etape"   promesse: id (en cours)   promesse_tenue / promesse_rompue: id
##   week_end: true/false   saison: ["projet", …]
static func matches(cond: Dictionary, ctx: Dictionary) -> bool:
	for k: String in cond:
		var v: Variant = cond[k]
		match k:
			"humeur":
				if not (v as Array).has(ctx.get("humeur", "neutre")):
					return false
			"sympathie_min":
				if int(ctx.get("sympathie", 0)) < int(v):
					return false
			"sympathie_max":
				if int(ctx.get("sympathie", 0)) > int(v):
					return false
			"confiance_min":
				if int(ctx.get("confiance", 30)) < int(v):
					return false
			"confiance_max":
				if int(ctx.get("confiance", 30)) > int(v):
					return false
			"dette_min":
				if int(ctx.get("dette", 0)) < int(v):
					return false
			"heure_min", "heure_max":
				pass  # ensemble, plus bas
			"nuit":
				if bool(ctx.get("nuit", false)) != bool(v):
					return false
			"jour_min":
				if int(ctx.get("jour", 0)) < int(v):
					return false
			"etapes":
				if not (v as Array).has(ctx.get("etape", "")):
					return false
			"etape_min":
				if int(ctx.get("etape_index", -1)) < STEPS.find(str(v)):
					return false
			"etape_max":
				if int(ctx.get("etape_index", -1)) > STEPS.find(str(v)):
					return false
			"avis":
				if not (v as Array).has(ctx.get("avis", "hesite")):
					return false
			"apres":
				if not (ctx.get("vus", {}) as Dictionary).has(str(v)):
					return false
			"pas_apres":
				if (ctx.get("vus", {}) as Dictionary).has(str(v)):
					return false
			"quete_etape":  # une quête secondaire en est à cette étape : « poules_sylvie:merci »
				if not (ctx.get("etapes_quetes", []) as Array).has(str(v)):
					return false
			"quete_finie":
				if not (ctx.get("quetes_finies", []) as Array).has(str(v)):
					return false
			"quete_pas_finie":
				if (ctx.get("quetes_finies", []) as Array).has(str(v)):
					return false
			"promesse":  # une promesse en cours (ou l'une de celles de la liste)
				var any := false
				for id: Variant in (v if v is Array else [v]):
					any = any or (ctx.get("promesses", []) as Array).has(str(id))
				if not any:
					return false
			"promesse_tenue":
				if not (ctx.get("tenues", []) as Array).has(str(v)):
					return false
			"promesse_rompue":
				if not (ctx.get("rompues", []) as Array).has(str(v)):
					return false
			"week_end":
				if bool(ctx.get("week_end", false)) != bool(v):
					return false
			"saison":
				if not (v as Array).has(ctx.get("saison", "")):
					return false
	if cond.has("heure_min") or cond.has("heure_max"):
		var h := float(ctx.get("heure", 12.0))
		var lo := float(cond.get("heure_min", 0.0))
		var hi := float(cond.get("heure_max", 24.0))
		if lo <= hi and (h < lo or h >= hi):
			return false
		if lo > hi and h < lo and h >= hi:  # à cheval sur minuit (22h – 2h)
			return false
	return true


## Les étapes du rond-point, dans l'ordre (data/quetes/rond_point.json), puis « fini ».
const STEPS := ["idee", "soutien", "conseil", "financer", "baliser", "creuser", "bordures", "enrobe", "centre",
	"inauguration", "fini"]


## Le sujet à aborder (pur) : parmi ceux qui concernent l'habitant et dont les conditions sont réunies, pas encore
## abordés (ou répétables après leur pause), la plus haute priorité, puis au hasard (`roll` dans [0, 1[). {} : aucun.
static func pick(all: Dictionary, resident: String, ctx: Dictionary, roll: float) -> Dictionary:
	var best: Array = []
	var best_p := -INF
	var seen_topics: Dictionary = ctx.get("vus", {})
	for t: Dictionary in all.values():
		if t.get("seulement_suite", false) or not concerns(t, resident) or not matches(t.get("si", {}), ctx):
			continue
		if seen_topics.has(t["id"]):
			if not t.get("repetable", false):
				continue
			if int(ctx.get("jour", 0)) - int(seen_topics[t["id"]]) < int(t.get("pause_jours", 1)):
				continue
		var p := float(t.get("priorite", 0))
		if p > best_p:
			best_p = p
			best = [t]
		elif p == best_p:
			best.append(t)
	if best.is_empty():
		return {}
	best.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["id"]) < str(b["id"]))  # même tirage partout
	return best[mini(int(roll * best.size()), best.size() - 1)]


## Les arguments proposés à cet habitant (pur, ticket #383) : le bon (`right`) et deux autres, toujours les mêmes
## pour lui (on peut revenir réessayer), puis les réponses qui ne sont pas des arguments. Rangs dans `choices`.
static func argument_choices(choices: Array, right: String, resident: String) -> Array[int]:
	var args: Array[int] = []
	var others: Array[int] = []
	for i in choices.size():
		if (choices[i] as Dictionary).has("argument"):
			args.append(i)
		else:
			others.append(i)
	var out: Array[int] = []
	var wrong: Array[int] = []
	for i in args:
		if str(choices[i]["argument"]) == right:
			out.append(i)
		else:
			wrong.append(i)
	var roll := absi(hash(resident))
	while out.size() < 3 and not wrong.is_empty():
		out.append(wrong.pop_at(roll % wrong.size()))
		roll = roll / 7 + 3
	out.sort()
	out.append_array(others)
	return out


## Une ligne de bavardage (pur) : les lignes qui conviennent, pas encore dites (sinon on recommence le tour).
## Renvoie {ligne, dites (la liste mise à jour)}.
static func chatter_line(pool: Array, resident: String, ctx: Dictionary, said: Array, roll: float) -> Dictionary:
	var lines: Array = Voices.chatter(resident).duplicate()  # ses bavardages à lui (ticket #385)
	var common: Array = []
	for b: Dictionary in pool:
		if concerns(b, resident) and matches(b.get("si", {}), ctx):
			# ses phrases à lui d'abord ; les phrases de tout le monde seulement s'il n'en a pas (sinon tous les
			# habitants disent la même chose : retour de l'auteur, 03/12, ticket #277)
			if (b.get("habitants", []) as Array).has("tous"):
				common.append_array(b.get("lignes", []))
			else:
				lines.append_array(b.get("lignes", []))
	if lines.is_empty():
		lines = common
	if lines.is_empty():
		return {"ligne": "", "dites": said}
	var fresh := lines.filter(func(l: String) -> bool: return not said.has(l) and not Voices.recent.has(l))
	if fresh.is_empty():  # (le village vient de tout dire : seulement ce qu'il ne nous a pas dit, à nous)
		fresh = lines.filter(func(l: String) -> bool: return not said.has(l))
	var next := said.duplicate()
	if fresh.is_empty():
		fresh = lines
		next = []
	var line: String = fresh[mini(int(roll * fresh.size()), fresh.size() - 1)]
	Voices.remember(line)
	next.append(line)
	return {"ligne": line, "dites": next}


# ---------------------------------------------------------------- contexte

## Ce qu'il faut savoir pour choisir un sujet : la relation, l'heure, l'avancée du rond-point, les quêtes…
func context(resident: String, place: int) -> Dictionary:
	var ctx := {"humeur": "neutre", "sympathie": 0, "confiance": 30, "dette": 0, "avis": "hesite"}
	var rel := Relations.current()
	if rel != null and resident != "":
		var r := rel.get_relation(resident, place)
		ctx["sympathie"] = r["sympathie"]
		ctx["confiance"] = r["confiance"]
		ctx["dette"] = r["dette"]
		ctx["humeur"] = Relations.mood(int(r["sympathie"]))
		ctx["avis"] = rel.stance(resident)
	var state := get_tree().get_first_node_in_group("etat_partie") as GameState if is_inside_tree() else null
	if state != null:
		ctx["heure"] = state.hour
		ctx["nuit"] = Ambiance.is_night(state.hour)
		ctx["week_end"] = Schedules.WEEKEND.has(state.weekday_name())
	var days := Days.current()
	ctx["jour"] = days.calendar if days != null else 0
	if days != null and days.ambiance != null:
		ctx["saison"] = str(days.ambiance.season.get("id", ""))
	var q := QuestEngine.current()
	var step := ""
	if q != null and q.quest_id == Relations.PROJECT_QUEST:
		step = "fini" if q.is_finished() else str(q.current_step().get("id", ""))
	ctx["etape"] = step
	ctx["etape_index"] = STEPS.find(step)
	var finished := []
	var at_step := []
	var sq := SideQuests.current()
	if sq != null:
		for id: String in sq.states:
			var st: Dictionary = sq.states[id]
			if st.get("finie", false):
				finished.append(id)
			else:
				var steps: Array = sq.defs.get(id, {}).get("etapes", [])
				var i := int(st.get("etape", -1))
				if i >= 0 and i < steps.size():
					at_step.append("%s:%s" % [id, steps[i]["id"]])
	ctx["quetes_finies"] = finished
	ctx["etapes_quetes"] = at_step
	ctx["vus"] = seen.get("%s:%d" % [resident, place], {})
	var open := []
	for p: Dictionary in promises:
		if int(p["place"]) == place:
			open.append(p["id"])
	ctx["promesses"] = open
	var held := []
	var broken := []
	for k: String in kept:
		if k.ends_with(":%d" % place):
			(held if kept[k] else broken).append(k.rsplit(":", true, 1)[0])
	ctx["tenues"] = held
	ctx["rompues"] = broken
	return ctx


# ---------------------------------------------------------------- parler (réseau)

## Joueur local : il parle à ce PNJ (indice dans Village.all_npcs).
func request_talk(npc_index: int) -> void:
	if is_multiplayer_authority():
		talk(multiplayer.get_unique_id(), npc_index)
	else:
		_rpc_talk.rpc_id(1, npc_index)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_talk(npc_index: int) -> void:
	if is_multiplayer_authority():
		talk(multiplayer.get_remote_sender_id(), npc_index)


## Joueur local : sa réponse (indice du choix ; -1 : il part sans répondre).
func request_choose(topic_id: String, choice: int) -> void:
	if is_multiplayer_authority():
		choose(multiplayer.get_unique_id(), topic_id, choice)
	else:
		_rpc_choose.rpc_id(1, topic_id, choice)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_choose(topic_id: String, choice: int) -> void:
	if is_multiplayer_authority():
		choose(multiplayer.get_remote_sender_id(), topic_id, choice)


## Hôte : le joueur `peer` parle à ce PNJ. Renvoie l'identifiant du sujet abordé ("" : bavardage, ou impossible).
## Ticket #259 : une conversation ne commence que sur E (ici), ouvre l'écran en grand chez ce joueur, et ne se ferme
## que par lui (« Au revoir », Échap). Elle commence par la réplique propre de l'habitant (« parle ») et par ce qu'il
## pense du rond-point (ou son don) : ces informations ne se disent plus en passant.
func talk(peer: int, npc_index: int) -> String:
	var npc := _npc(npc_index)
	var player := _player(peer)
	if npc == null or player == null or player.global_position.distance_to(npc.global_position) > REACH + 0.5:
		return ""
	for other: int in pending:
		if other != peer and int((pending[other] as Dictionary).get("pnj", -1)) == npc_index:
			Dialogue.say(npc, "Un instant, je suis à vous.", header_of(npc))  # un habitant parle à un joueur à la fois
			return ""
	var resident := str(npc.get_meta("habitant", ""))
	var rel := Relations.current()
	var place := rel.place_of(peer) if rel != null else peer
	if rel != null and resident != "" and not rel.table.has("%s:%d" % [resident, place]):
		rel.record(peer, resident, "rencontre")  # dans le carnet
	Dialogue.interrupt(npc)  # il arrête de saluer pour vous parler
	if Attention.current() != null and resident != "":
		Attention.current().talked(resident, peer)  # il nous laissera tranquilles un moment après (ticket #276)
	var opened := false
	var side := SideQuests.current()
	if side != null:  # ses ennuis (quêtes « parler ») se découvrent quand on lui parle (ticket #269)
		var confided := side.notify_talk(resident)
		if confided != "":  # la demande qu'il gardait pour plus tard : il la confie maintenant (ticket #384)
			Dialogue.say(npc, CONFIDE_LINE, header_of(npc),
				Dialogue.CONVERSATION, floor_of(npc_index))
			opened = true
		elif resident != "" and side.waiting_for(resident) != "":  # il en parle, mais ne la confie pas encore
			Dialogue.say(npc, waiting_line(resident, side.busy_with()), header_of(npc), Dialogue.CONVERSATION,
				floor_of(npc_index))
			opened = true
	# un souvenir de notre relation, ou une rumeur : il nous le dit d'abord (avant le ticket #365, en passant près de lui)
	var memory := rel.greeting_text(resident, peer) if rel != null and resident != "" else ""
	if memory != "":
		Dialogue.say(npc, memory, header_of(npc), Dialogue.CONVERSATION, floor_of(npc_index))
		opened = true
	var key0 := "%s:%d" % [resident, place]
	var knows_us := not (seen.get(key0, {}) as Dictionary).is_empty()  # il s'est déjà présenté (ticket #277)
	var today := Days.current().calendar if Days.current() != null else 0
	if not opened and knows_us and int(_greeted.get(key0, -1)) != today and not Voices.lines_for(resident, "salut_neutre").is_empty():
		# son bonjour à lui, une fois par jour (ticket #385) : chaleureux, neutre ou froid selon notre relation
		var mood := Relations.mood(int(rel.get_relation(resident, place)["sympathie"])) if rel != null else "neutre"
		Dialogue.say(npc, Voices.say(resident, "salut_" + mood, Dialogue.lines_of("salut_" + mood)), header_of(npc),
			Dialogue.CONVERSATION, floor_of(npc_index))
		_greeted[key0] = today
		opened = true
	var own := Residents.by_id(resident).get("parle", {}) as Dictionary if resident != "" else {}
	if knows_us and not own.is_empty() and Dialogue.has_line(str(own.get("replique", ""))) and not _told.has(key0 + ":parle"):
		Dialogue.say_line(npc, str(own["replique"]), "", {}, Dialogue.CONVERSATION, floor_of(npc_index))  # sa phrase à lui, une fois
		_told[key0 + ":parle"] = true
		opened = true
	# son avis sur le rond-point : seulement s'il a changé depuis la dernière fois qu'il nous l'a dit (jamais « contre »
	# puis « pour » sans raison, ticket #277)
	var now_stance := rel.stance(resident) if rel != null and resident != "" and Relations.project_in_progress() else ""
	# … ou s'il est pour et qu'on récolte les dons : il donne même s'il nous a déjà dit qu'il était pour (ticket #286)
	var gives := now_stance == "pour" and rel.would_donate(resident)
	# (il donne dès la première rencontre : la présentation passait d'abord, le don n'arrivait qu'à la conversation
	# suivante, et un joueur pressé passait à côté ; joueur distrait, 127 s sans progrès, ticket #337)
	if now_stance != "" and ((knows_us and str(_told.get(key0, "")) != now_stance) or gives):
		var remark := rel.project_remark(resident)
		if remark != "":
			Dialogue.say(npc, remark, header_of(npc), Dialogue.CONVERSATION, floor_of(npc_index))
			_told[key0] = now_stance
			opened = true
	var ctx := context(resident, place)
	var t := pick(topics, resident, ctx, randf())
	talks += 1
	if t.is_empty():
		if not opened:
			var key := "%s:%d" % [resident, place]
			var c := chatter_line(chatter, resident, ctx, _said.get(key, []), randf())
			_said[key] = c["dites"]
			Dialogue.say(npc, _fill(str(c["ligne"]) if c["ligne"] != "" else "…", resident), header_of(npc),
				Dialogue.CONVERSATION, floor_of(npc_index))
		_send_choices(peer, npc_index, "", PackedStringArray(), PackedStringArray())  # rien à répondre : « Au revoir »
		return ""
	pending[peer] = {"pnj": npc_index, "sujet": ""}  # (déjà en conversation : _open ne l'interrompt pas)
	_open(peer, npc_index, t)
	return str(t["id"])


func _open(peer: int, npc_index: int, t: Dictionary) -> void:
	var npc := _npc(npc_index)
	var resident := str(npc.get_meta("habitant", ""))
	var rel := Relations.current()
	var place := rel.place_of(peer) if rel != null else peer
	var key := "%s:%d" % [resident, place]
	var vus: Dictionary = (seen.get(key, {}) as Dictionary).duplicate()
	var days := Days.current()
	vus[t["id"]] = days.calendar if days != null else 0
	seen[key] = vus
	var lines: Array = t.get("dit", [])
	var own := Voices.topic_lines(resident, str(t["id"]))  # un sujet commun, dit avec sa voix (ticket #385)
	if not own.is_empty():
		lines = [Voices.pick(own)]
	if not pending.has(peer):  # une nouvelle conversation : il arrête de saluer pour vous parler
		Dialogue.interrupt(npc)
	for l: String in lines:
		Dialogue.say(npc, _fill(l, resident), header_of(npc), Dialogue.CONVERSATION, floor_of(npc_index))
	var choices: Array = t.get("choix", [])
	var shown: Array[int] = []  # les réponses proposées (leurs rangs dans « choix »)
	if t.get("arguments", false):  # trois arguments, dont le bon (ticket #383)
		shown = argument_choices(choices, str(Residents.by_id(resident).get("argument", "")), resident)
	else:
		for i in choices.size():
			shown.append(i)
	if choices.is_empty():
		pending.erase(peer)
		_send_choices(peer, npc_index, "", PackedStringArray(), PackedStringArray())  # il a tout dit : « Au revoir »
		return
	pending[peer] = {"pnj": npc_index, "sujet": t["id"], "choix": shown}
	var labels := PackedStringArray()
	var costs := PackedStringArray()
	for i in shown:
		var c: Dictionary = choices[i]
		labels.append(_fill(str(c["texte"]), resident))
		var b := int((c.get("effets", {}) as Dictionary).get("budget", 0))
		costs.append(GameState.format_euros(b) if b != 0 else "")
	Log.info("conversations", "%s aborde « %s » avec le joueur %d" % [header_of(npc), t["id"], peer])
	_send_choices(peer, npc_index, str(t["id"]), labels, costs)


## Hôte : l'écran de dialogue en grand chez le joueur qui parle (chez lui seulement).
func _send_choices(peer: int, npc_index: int, topic_id: String, labels: PackedStringArray, costs: PackedStringArray) -> void:
	if peer == multiplayer.get_unique_id():
		_show_choices(npc_index, topic_id, labels, costs)
	else:
		_show_choices.rpc_id(peer, npc_index, topic_id, labels, costs)


## Chez le joueur qui parle : l'écran de dialogue en grand, avec les réponses, et toujours une sortie polie
## (« Au revoir », la dernière carte ; Échap reste « partir sans répondre », qui vexe).
@rpc("authority", "call_remote", "reliable")
func _show_choices(npc_index: int, topic_id: String, labels: PackedStringArray, costs: PackedStringArray) -> void:
	var npc := _npc(npc_index)
	var focus := DialogueFocus.current()
	if npc == null or focus == null:
		return
	var all := Array(labels)
	var all_costs := Array(costs)
	var sheet := _held_sheet()  # une feuille en main : on peut la lui montrer (« Faire » lui parle, ticket #402)
	var show_at := -1
	if sheet != null:
		show_at = all.size()
		all.append(SHOW % sheet.display_name().to_lower())
		all_costs.append("")
	var bye := all.size()
	all.append(GOODBYE)
	all_costs.append("")
	focus.open_choices(npc, all, all_costs, func(k: int) -> void:
		if k == bye or k == show_at:
			if topic_id != "":
				request_choose(topic_id, POLITE_LEAVE)
			focus.close()
			if k == show_at and is_instance_valid(sheet) and QuestEngine.current() != null:
				QuestEngine.current().request_give(sheet.prop_id, npc_index)
		elif topic_id != "":
			request_choose(topic_id, k))


## La feuille du dessus de la pile du joueur de cet ordinateur, ou null.
func _held_sheet() -> Prop:
	var props := Props.current()
	if props == null:
		return null
	var pile: Array = props.carried_by(multiplayer.get_unique_id())["pile"]
	return pile.back() if not pile.is_empty() and (pile.back() as Prop).is_document() else null


## Hôte : le joueur `peer` répond `choice` (-1 : il part sans répondre). Renvoie vrai si la réponse est jouée.
func choose(peer: int, topic_id: String, choice: int) -> bool:
	var p: Dictionary = pending.get(peer, {})
	if p.is_empty() or p["sujet"] != topic_id or not topics.has(topic_id):
		return false
	pending.erase(peer)
	var npc := _npc(int(p["pnj"]))
	if npc == null:
		return false
	var resident := str(npc.get_meta("habitant", ""))
	var rel := Relations.current()
	var place := rel.place_of(peer) if rel != null else peer
	var choices: Array = topics[topic_id].get("choix", [])
	var shown: Array = p.get("choix", [])
	if choice >= 0 and choice < shown.size():
		choice = int(shown[choice])  # (le rang à l'écran : celui dans « choix »)
	elif choice >= 0 and not shown.is_empty():
		choice = choices.size()  # (hors de ce qui était proposé : comme partir sans répondre)
	if choice == POLITE_LEAVE:  # « Au revoir » : on part poliment, sans vexer (ticket #259)
		Log.info("conversations", "Le joueur %d prend congé de %s" % [peer, header_of(npc)])
		return true
	if choice < 0 or choice >= choices.size():
		if rel != null and resident != "":
			rel.record_place(place, resident, LEAVE)
		Log.info("conversations", "Le joueur %d plante là %s" % [peer, header_of(npc)])
		return true
	var c: Dictionary = choices[choice]
	var player := _player(peer)
	Dialogue.interrupt(npc)  # (ce qu'il n'avait pas fini de dire : on lui a répondu)
	if player != null:  # notre réplique, puis la sienne quand la nôtre est écrite et lue (SpeechFloor, ticket #365)
		Dialogue.say(player, _fill(str(c["texte"]), resident), player_header(peer), Dialogue.CONVERSATION,
			floor_of(int(p["pnj"])))
	var side := SideQuests.current()  # une demande quand on en a déjà une : il la garde pour plus tard (ticket #384)
	var deferred := c.has("quete") and side != null and not side.discovered.has(str(c["quete"])) \
		and side.defs.has(str(c["quete"])) and SideQuests.is_request(side.defs[str(c["quete"])]) \
		and not side.can_confide(resident)
	apply(c, resident, place)
	var reply: Variant = c.get("reponse", "")
	var own_reply := Voices.topic_reply(resident, topic_id, choice)  # sa réponse à lui (ticket #385)
	if own_reply != "":
		reply = own_reply
	if deferred:
		reply = waiting_line(resident, side.busy_with())
	if c.has("argument") and resident != "":  # un argument : le bon convainc, un mauvais ne fâche pas (ticket #383)
		var h := Residents.by_id(resident)
		if str(h.get("argument", "")) != "" and str(h["argument"]) == str(c["argument"]):
			if rel != null:
				rel.record_place(place, resident, "convaincu")
			reply = str(h.get("convaincu_dit", "Vu comme ça… D'accord. Je suis pour."))
		Log.info("conversations", "%s : argument « %s » %s" % [resident, c["argument"],
			"(le bon)" if str(h.get("argument", "")) == str(c["argument"]) else "(pas le bon)"])
	for l: String in (reply if reply is Array else [reply]):
		if l != "":
			Dialogue.say(npc, _fill(l, resident), header_of(npc), Dialogue.CONVERSATION, floor_of(int(p["pnj"])))
	Log.info("conversations", "Le joueur %d répond « %s » (%s)" % [peer, c["texte"], c.get("ton", "")])
	if c.has("suite") and topics.has(str(c["suite"])):
		_open(peer, int(p["pnj"]), topics[str(c["suite"])])
	return true


## Hôte : les conséquences d'une réponse.
func apply(c: Dictionary, resident: String, place: int) -> void:
	var rel := Relations.current()
	var e: Dictionary = c.get("effets", {})
	var ton := str(c.get("ton", ""))
	if rel != null and resident != "":
		if TONS.has(ton):
			rel.record_place(place, resident, TONS[ton])
		rel.adjust(resident, place, int(e.get("sympathie", 0)), int(e.get("confiance", 0)), int(e.get("dette", 0)))
	if rel != null:
		var others: Dictionary = e.get("autres", {})
		for o: String in others:
			rel.adjust(o, place, int(others[o]))
	var state := get_tree().get_first_node_in_group("etat_partie") as GameState
	if state != null:
		state.popularity = clampf(state.popularity + float(e.get("popularite", 0)), 0.0, 100.0)
		state.budget += int(e.get("budget", 0))
	if c.has("promesse"):
		var pr: Dictionary = c["promesse"]
		var days := Days.current()
		var today := days.calendar if days != null else 0
		promises.append({"id": pr["id"], "habitant": resident, "place": place, "echeance": today + int(pr.get("jours", 2)),
			"tenue_si": pr.get("tenue_si", {}), "texte": c["texte"]})
		Log.info("conversations", "Promesse « %s » à %s (avant le jour %d)" % [pr["id"], resident, today + int(pr.get("jours", 2))])
	if c.has("tient"):  # une promesse (ou plusieurs) tenue par cette réponse
		for id: Variant in (c["tient"] if c["tient"] is Array else [c["tient"]]):
			_settle(str(id), place, true)
	if c.has("quete") and SideQuests.current() != null:  # (une place libre, sinon elle attend : ticket #384)
		SideQuests.current().offer(str(c["quete"]), resident)
	if c.has("evenement") and QuestEngine.current() != null:  # une réponse qui fait avancer une quête (ticket #205)
		QuestEngine.current().notify(str(c["evenement"]))


## Hôte : une promesse est tenue (ou rompue) : l'habitant s'en souvient.
func _settle(id: String, place: int, held: bool) -> void:
	for p: Dictionary in promises.duplicate():
		if p["id"] == id and int(p["place"]) == place:
			promises.erase(p)
			kept["%s:%d" % [id, place]] = held
			var rel := Relations.current()
			if rel != null:
				rel.record_place(place, str(p["habitant"]), PROMISE_KEPT if held else PROMISE_BROKEN)
			Log.info("conversations", "Promesse « %s » %s" % [id, "tenue" if held else "rompue"])


## Hôte : les promesses tenues par les faits (quête finie, étape du rond-point atteinte), ou échues.
func _process(delta: float) -> void:
	_check += delta
	if _check < 1.0 or not is_multiplayer_authority() or promises.is_empty():
		return
	_check = 0.0
	var days := Days.current()
	var today := days.calendar if days != null else 0
	for p: Dictionary in promises.duplicate():
		var ctx := context(str(p["habitant"]), int(p["place"]))
		var cond: Dictionary = p.get("tenue_si", {})
		var done := (cond.has("quete") and (ctx["quetes_finies"] as Array).has(str(cond["quete"]))) \
			or (cond.has("etape") and int(ctx["etape_index"]) >= STEPS.find(str(cond["etape"])))
		if done:
			_settle(str(p["id"]), int(p["place"]), true)
		elif today > int(p["echeance"]):
			_settle(str(p["id"]), int(p["place"]), false)


# ---------------------------------------------------------------- outils

## Ce que dit un habitant qui a un service à demander quand on en a déjà un en cours (ticket #384) : sa réplique
## (« attente_dit » dans data/habitants.json), « {occupe} » : avec qui l'on est occupé.
static func waiting_line(resident: String, busy: String) -> String:
	var line := str(Residents.by_id(resident).get("attente_dit", WAITING_DEFAULT))
	return line.replace("{occupe}", busy if busy != "" else "vos affaires")


const WAITING_DEFAULT := "J'aurais bien un service à vous demander… mais vous avez déjà fort à faire avec {occupe}. Revenez me voir !"


## Ce qu'il dit quand il confie enfin la demande qu'il gardait (ticket #384) ; la carte de la quête en dit le titre.
const CONFIDE_LINE := "Vous avez un moment, maintenant ? Alors j'ai un service à vous demander, justement."


## Peut-on parler à ce PNJ ? Les habitants nommés et les passants ; pas les figurants à rôle (le maire sortant…).
static func can_talk(npc: Node3D) -> bool:
	if npc == null or not npc.visible:
		return false
	if npc.has_meta("habitant"):
		return true
	var village := npc.get_tree().get_first_node_in_group("village") as Village if npc.is_inside_tree() else null
	return village != null and not village.npcs.values().has(npc)


## « Parler à Gérard » ; « Parler au passant ».
static func talk_label(npc: Node3D) -> String:
	var n := short_name(npc)
	return "Parler au passant" if n == "" else "Parler à " + n


## Comment les pastilles appellent un habitant : son prénom (« Thibault »), ou « M. … » ; "" pour un passant. Le même
## nom sur toutes les pastilles d'une cible (« Donner … à » et « Parler à », ticket #364).
static func short_name(npc: Node3D) -> String:
	if npc == null:
		return ""
	var h := Residents.by_id(str(npc.get_meta("habitant", "")))
	if h.is_empty():
		return ""
	var n := str(h["nom"])
	return n if n.begins_with("M. ") or n.begins_with("Un") else n.split(" ")[0]


func _npc(i: int) -> PersonModel:
	var village := get_tree().get_first_node_in_group("village") as Village
	return village.all_npcs[i] if village != null and i >= 0 and i < village.all_npcs.size() else null


func _player(peer: int) -> Player:
	for p in get_tree().get_nodes_in_group("player"):
		if p is Player and (p as Player).peer_id == peer:
			return p
	return null


## « Gérard Pinçon · retraité… » ; un passant : « Un habitant ».
## Le tour de parole d'une conversation avec l'habitant n° `npc_index` (Dialogue, SpeechFloor ; le même partout).
static func floor_of(npc_index: int) -> String:
	return "conv:%d" % npc_index


static func header_of(npc: Node3D) -> String:
	var h := Residents.by_id(str(npc.get_meta("habitant", "")))
	return "%s · %s" % [h["nom"], h.get("metier", "")] if not h.is_empty() else "Un habitant"


## L'en-tête de bulle d'un joueur : « Dominique · Futur maire ».
static func player_header(peer: int) -> String:
	var roster := Roster.current()
	var m := roster.member(peer) if roster != null else {}
	if m.is_empty():
		return "Vous"
	return "%s · %s" % [m.get("prenom", "?"), Roster.ROLE_NAMES.get(str(m.get("role", "")), "")]


## Remplace {prenom} (le prénom de l'habitant), {budget}… dans une ligne.
func _fill(line: String, resident: String) -> String:
	var state := get_tree().get_first_node_in_group("etat_partie") as GameState
	var h := Residents.by_id(resident)
	return line.format({"prenom": str(h.get("nom", "")).split(" ")[0], "souci_dit": str(h.get("souci_dit", "")), "budget": GameState.format_euros(state.budget) if state != null else "",
		"popularite": "%d %%" % roundi(state.popularity) if state != null else ""})


## Pour les rapports de bug (F8).
func bug_state() -> Dictionary:
	return {"promesses": promises, "conversations": talks}
