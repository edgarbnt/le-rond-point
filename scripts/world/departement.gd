class_name Departement
extends Node3D
## Le guichet de Mme Bitumier, à la Maison du Département (ticket #104, fiche 02 étapes 3 et 7) : tout au bout de la
## RD 12 (c'est loin : c'est le but). On y prend rendez-vous : elle remet le projet de convention (12 pages, à parapher
## et signer par le maire APRÈS le vote du conseil). On peut aussi lui rapporter la convention signée en main propre :
## elle part comme au courrier, et la réponse (ou la lettre « signature sans habilitation ») arrive à la mairie.
## Le bâtiment et Mme Bitumier sont construits par le village (Village.DEPARTEMENT).

const REACH := 2.0  ## par-dessus le bureau
const EVENT := "rendez_vous_departement"


func _init() -> void:
	name = "Departement"


func _ready() -> void:
	add_to_group("station")


## Mme Bitumier (le PNJ « bitumier » du village), ou null.
func clerk() -> PersonModel:
	var village := get_tree().get_first_node_in_group("village") as Village
	return village.npcs.get("bitumier", null) if village != null else null


## Station : près de Mme Bitumier, lui remettre la convention (en haut de la pile), sinon lui parler.
func prompt_for(player: Player) -> Dictionary:
	var npc := clerk()
	if npc == null or player.global_position.distance_to(npc.global_position) > REACH:
		return {}
	var props := Props.current()
	if props == null:
		return {}
	var stack: Array[Prop] = props.carried_by(player.peer_id)["pile"]
	if not stack.is_empty() and stack.back().doc_type == "convention":
		return {"texte": "Remettre la convention à Mme Bitumier", "action": "remettre"}
	return {"texte": "Prendre rendez-vous avec Mme Bitumier", "action": "rendez_vous"}


func request(action: String) -> void:
	if is_multiplayer_authority():
		act(multiplayer.get_unique_id(), action)
	else:
		_rpc_act.rpc_id(1, action)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_act(action: String) -> void:
	if is_multiplayer_authority():
		act(multiplayer.get_remote_sender_id(), action)


## Hôte : « rendez_vous » (elle remet la convention, s'il n'y en a pas déjà une en circulation) ou « remettre ».
## Renvoie la convention donnée ou remise, ou null.
func act(peer: int, action: String) -> Prop:
	var props := Props.current()
	var npc := clerk()
	if props == null or npc == null:
		return null
	match action:
		"rendez_vous":
			var quests := QuestEngine.current()
			if quests != null:
				quests.notify(EVENT, peer)
			if _in_circulation(props):
				Dialogue.say_line(npc, "bitumier_deja", "bitumier")
				return null
			Dialogue.say_line(npc, "bitumier_rendez_vous", "bitumier")
			var doc := props.spawn_document("convention", npc.global_position + npc.global_basis.z * 0.6 + Vector3.UP * 0.9, {},
				str(Documents.get_type("convention").get("famille", "jaune")))
			if doc != null:
				props.pick(peer, doc.prop_id, false)
				Log.info("departement", "Mme Bitumier remet la convention au joueur %d" % peer)
			return doc
		"remettre":
			var stack: Array[Prop] = props.carried_by(peer)["pile"]
			if stack.is_empty() or stack.back().doc_type != "convention" or Mail.current() == null:
				return null
			var doc: Prop = stack.back()
			Dialogue.say_line(npc, "bitumier_remise", "bitumier")
			Log.info("departement", "Joueur %d remet la convention en main propre" % peer)
			Mail.current().send(doc)  # comme au courrier : la réponse arrive à la mairie
			return doc
	return null


## Une convention existe déjà (dans le village, ou partie au courrier) : elle n'en donne pas une deuxième.
func _in_circulation(props: Props) -> bool:
	for p in props.all():
		if p.doc_type == "convention":
			return true
	var mail := Mail.current()
	if mail != null:
		for item: Dictionary in mail.pending:
			for it: Dictionary in item["items"]:
				if it["doc_type"] == "convention":
					return true
	return false
