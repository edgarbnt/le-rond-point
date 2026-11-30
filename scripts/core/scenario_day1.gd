class_name Day1Scenario
extends Node
## Partie scriptée de la journée 1 (ticket #81, clôture du palier P6) : `--scenario=journee1`, lancée par
## `tools/godot.sh partie-journee1` (un hôte et un client, en CI). Critère du palier : « on joue la journée 1 à 2, du
## lancement à « Six mois plus tard… » ». Le script fait ce que feraient les joueurs, par les vraies mécaniques :
##   1. la cinématique d'ouverture se lance chez les deux ; chacun la passe ;
##   2. campagne : trois tracts posés sur des boîtes aux lettres de maisons (le courrier les distribue) ; le client
##      donne trois tracts à trois habitants (vraie remise, par le réseau) ; les affiches sur les panneaux ; les cartes
##      électorales tamponnées ;
##   3. dimanche : la liste d'émargement à la table ; le client fait voter les cinq électeurs (par le réseau) ; l'hôte
##      dépouille ;
##   4. installation, carton « Six mois plus tard… », journée 2 : chacun écrit JOUR_TEST, QUETE_TEST, POPULARITE_TEST.
## `--serie=DOSSIER` (hôte, avec écran) : une capture à chaque étape, pour l'auteur.

const TIMEOUT := 90.0

var players: Node
var objects: Props
var quests: QuestEngine
var days: Days
var serie := ""
var solo := false  ## en solo (ticket #93) : le joueur fait aussi ce que faisait le client
var _t := -1.0
var _done := {}
var _report_at := -1.0


func _init() -> void:
	name = "ScenarioJournee1"


func _physics_process(delta: float) -> void:
	var me := _me()
	var other := _other()
	if solo and me != null:
		other = me
	if me == null or other == null:
		if _t > 0.0 and multiplayer.is_server():
			_t += delta
			if _report_at < 0.0 or _t > _report_at + (3.0 if serie != "" else 0.0):
				get_tree().quit()
		return
	if _t < 0.0:
		_t = 0.0
		Log.info("scenario", "Journée 1 : les deux joueurs sont là")
	_t += delta
	var main := get_parent()
	if _t > 1.5 and main.get("cinematic") != null and is_instance_valid(main.cinematic) and _once("passer"):
		if serie != "" and multiplayer.is_server():
			_shot("1-cinematique", 0.0)
		_skip_later(main)
	if not multiplayer.is_server() or (solo and other != me):
		return
	var step := quests.step_index if quests.quest_id == "campagne" else -1
	if step == 0 and _t > 3.0 and _once("campagne"):
		_campaign(me, other)
	if step == 1 and _once("dimanche"):
		_sunday(other)
	if step == 2 and _once("depouiller"):
		if serie != "":
			_shot("4-bureau-de-vote", 0.2)
		_count_votes()
	if step == 3 and serie != "" and _once("vue_installation"):
		_shot("5-elus", 0.8)
	if days.ellipse != "" and serie != "" and _once("vue_ellipse"):
		_shot("6-six-mois-plus-tard", 1.0)
	if (int(days.current_day().get("numero", 0)) == 2 and quests.quest_id == "detr" or _t > TIMEOUT) and _once("rapport"):
		_report_at = _t
		if other != me:
			_rpc_report.rpc_id(other.peer_id)
		_report()
	if _report_at >= 0.0 and _t > _report_at + (3.0 if serie != "" else 1.5):
		get_tree().quit()


func _skip_later(main: Node) -> void:
	await get_tree().create_timer(0.6).timeout
	if is_instance_valid(main.cinematic):
		Log.info("scenario", "La cinématique est passée")
		main.cinematic.finish()


## Hôte : la campagne, avec les vraies mécaniques (boîtes aux lettres, remise aux habitants par le client…).
func _campaign(me: Player, other: Player) -> void:
	var village := get_tree().get_first_node_in_group("village") as Village
	var tracts: Array = objects.all().filter(func(p: Prop) -> bool: return p.doc_type == "tract")
	for i in 3:  # trois tracts dans les boîtes aux lettres de trois maisons
		(tracts[i] as Prop).teleport(Transform3D(Basis.IDENTITY, village.house_mailboxes[i] + Vector3.UP * 0.03))
	var habitants := []
	for i in village.all_npcs.size():
		if village.role_of(i) == "":
			habitants.append(i)
	for i in 3:  # le client reçoit trois tracts et va voir trois habitants
		objects.pick(other.peer_id, (tracts[3 + i] as Prop).prop_id, false)
	if other == me:
		_rpc_convince(habitants.slice(0, 3))
	else:
		_rpc_convince.rpc_id(other.peer_id, habitants.slice(0, 3))
	for p in objects.all():
		if p.doc_type == "affiche":
			p.teleport(Transform3D(Basis.IDENTITY, Vector3(4.3, 0.04, -3.0)))
		elif p.doc_type == "carte_electorale":
			p.fill_box("tampon", "ok", me.peer_id, "REÇU LE\n14 MARS 2026")  # comme au bout du mini-jeu du tampon
	if serie != "":
		_shot("2-campagne", 1.5)


## Client : va voir chaque habitant et lui tend un tract (la remise passe par le réseau).
@rpc("authority", "call_remote", "reliable")
func _rpc_convince(indices: Array) -> void:
	var me := _me()
	var village := get_tree().get_first_node_in_group("village") as Village
	for i: int in indices:
		var npc := village.all_npcs[i]
		me.global_position = npc.global_position + npc.global_basis.z * 0.9
		await get_tree().create_timer(0.7).timeout  # l'hôte voit le joueur arriver
		var stack: Array[Prop] = objects.carried_by(me.peer_id)["pile"]
		if stack.is_empty():
			Log.warn("scenario", "Le client n'a plus de tract")
			return
		quests.request_give(stack.back().prop_id, i)
		await get_tree().create_timer(0.4).timeout
	Log.info("scenario", "Le client a distribué ses tracts aux habitants")


## Hôte : dimanche, la liste à la table ; le client fait voter les électeurs.
func _sunday(other: Player) -> void:
	for p in objects.all():
		if p.doc_type == "liste_emargement":
			p.teleport(Transform3D(Basis.IDENTITY, Village.VOTE_TABLE + Vector3(0.45, 0.8, 0)))
	if other == _me():
		_rpc_vote()
	else:
		_rpc_vote.rpc_id(other.peer_id)
	if serie != "":
		_shot("3-dimanche", 1.2)


## Client : derrière la table du bureau de vote, il fait voter les cinq électeurs (par le réseau).
@rpc("authority", "call_remote", "reliable")
func _rpc_vote() -> void:
	var me := _me()
	me.global_position = Village.VOTE_TABLE + Vector3(0, 0, 0.7)
	await get_tree().create_timer(0.8).timeout
	for i in Scrutin.VOTERS:
		Scrutin.current().request("voter")
		await get_tree().create_timer(0.3).timeout
	Log.info("scenario", "Le client a fait voter les électeurs")


## Hôte : le dépouillement, bulletin par bulletin.
func _count_votes() -> void:
	for i in Scrutin.BALLOTS:
		await get_tree().create_timer(0.1).timeout
		Scrutin.current().act(1, "depouiller")


@rpc("authority", "call_remote", "reliable")
func _rpc_report() -> void:
	await get_tree().create_timer(0.3).timeout
	_report()
	get_tree().quit()


func _report() -> void:
	var state := get_tree().get_first_node_in_group("etat_partie") as GameState
	var number := int(days.current_day().get("numero", 0))
	Log.info("test", "JOUR_TEST %d %s" % [number, state.date])
	Log.info("test", "QUETE_TEST %s %d" % [quests.quest_id, quests.step_index])
	Log.info("test", "POPULARITE_TEST %.1f" % state.popularity)
	var sc := Scrutin.current()
	var ok: bool = number == 2 and quests.quest_id == "detr" and state.popularity >= 50.0 and state.popularity <= 65.0 \
		and sc.tally[0] > sc.tally[1]
	Log.info("scenario", "JOURNEE1 OK" if ok else "JOURNEE1 ÉCHEC (journée %d, quête %s, voix %s)" % [number, quests.quest_id, sc.tally])


func _once(step: String) -> bool:
	if _done.has(step):
		return false
	_done[step] = true
	return true


func _shot(shot: String, after: float) -> void:
	await get_tree().create_timer(after).timeout
	await RenderingServer.frame_post_draw
	var path := serie.path_join(shot + ".png")
	get_viewport().get_texture().get_image().save_png(path)
	Log.info("scenario", "Capture : " + path)


func _me() -> Player:
	for p in players.get_children():
		if p is Player and (p as Player).is_local():
			return p
	return null


func _other() -> Player:
	for p in players.get_children():
		if p is Player and not (p as Player).is_local() and not p is Intern:
			return p
	return null
