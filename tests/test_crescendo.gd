extends RefCounted
## Le crescendo (ticket #404, docs/systemes/19-trois-touches.md) : chaque verbe arrive avec son moment, une fois ; rien
## n'est verrouillé avant (le geste marche, sans pastille) ; trois fois servi, plus de pastille.

const PresScript := preload("res://scripts/core/presentations.gd")
const PropsScript := preload("res://scripts/objects/props.gd")

var tree: SceneTree


func _moments() -> Array:
	return (JSON.parse_string(FileAccess.get_file_as_string(PresScript.FILE)) as Dictionary)["moments"]


## Les moments des données : chaque verbe du document, et chaque personnage existe.
func test_les_moments_du_document() -> String:
	var verbs := []
	for m: Dictionary in _moments():
		verbs.append(m["verbe"])
		var who := str(m.get("qui", ""))
		if who != "" and Residents.by_id(who).is_empty():
			return "« %s » : personne ne s'appelle %s" % [m["verbe"], who]
		if who != "" and str(m.get("replique", "")) == "":
			return "« %s » : %s ne dit rien" % [m["verbe"], who]
	for v: String in ["poser", "lire", "glisser", "tamponner", "lancer", "conduire"]:
		if not verbs.has(v):
			return "pas de moment pour « %s »" % v
	return ""


## Quel moment arrive, selon ce que vit le joueur (pur).
func test_quel_moment() -> String:
	var list := _moments()
	var far := {"dehors": true, "kevin": 20.0, "engin": false}
	var cases := [
		["", "", far, [], ""], ["objet", "", far, [], "poser"], ["feuille", "", far, ["poser"], "lire"],
		["feuille", "convocation", far, ["poser", "lire"], "glisser"], ["tampon", "", far, ["poser"], "tamponner"],
		["", "", {"dehors": true, "kevin": 4.0}, [], "lancer"], ["", "", {"dehors": false, "kevin": 4.0}, [], ""],
		["", "", {"engin": true}, [], "conduire"], ["objet", "", far, ["poser"], ""]]
	for c: Array in cases:
		var got := PresScript.moment_for(c[0], c[1], c[2], c[3], list)
		if got != c[4]:
			return "tenu « %s » (%s), vu %s, déjà %s : « %s » au lieu de « %s »" % [c[0], c[1], c[2], c[3], got, c[4]]
	return ""


## Le ballon de Kévin retombe aux pieds du maire.
func test_le_ballon_arrive_aux_pieds() -> String:
	var from := Vector3(0.6, 1.1, 1.4)
	var to := Vector3(-2.0, 0.15, -1.0)
	var v := PresScript.ball_velocity(from, to, 1.0)
	var g := float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	var at := from + v * 1.0 + Vector3(0, -0.5 * g, 0)
	return "" if at.distance_to(to) < 0.01 else "le ballon arrive en %s, pas en %s" % [at, to]


## Expérience : avant le moment du ballon, aucune pastille « Lancer » (mais le geste est là) ; après, la pastille
## à côté du maire ; trois lancers plus tard, plus rien.
func test_lancer_montre_au_bon_moment() -> String:
	var pres: Presentations = PresScript.new()
	tree.root.add_child(pres)
	var players := Node3D.new()
	tree.root.add_child(players)
	var props: Node3D = PropsScript.new()
	tree.root.add_child(props)
	props.players_root = players
	var me := Player.new()
	me.name = "1"
	me.peer_id = 1
	players.add_child(me)
	await tree.process_frame
	var hands: Hands = me.get_node("Mains")
	hands._still = 1.0
	KeyPills.uses = {}
	var throw := InteractionAction.make("viser", "Lancer", "throw", 30, "pop", Callable())
	var c: Array[InteractionAction] = [throw]
	var out := ""
	hands._publish(c, null, "")
	if _row(hands, "viser").is_empty():
		out = "avant le moment, le geste n'est pas là : rien n'est verrouillé"
	elif bool(_row(hands, "viser").get("voulue", false)):
		out = "avant le moment, une pastille « Lancer »"
	pres.introduced = ["lancer"]
	hands._publish(c, null, "")
	if out == "" and not bool(_row(hands, "viser").get("voulue", false)):
		out = "après le moment, pas de pastille « Lancer »"
	for i in 3:
		KeyPills.note_use("viser")
	hands._publish(c, null, "")
	if out == "" and bool(_row(hands, "viser").get("voulue", false)):
		out = "après trois lancers, la pastille reste"
	KeyPills.uses = {}
	for n: Node in [pres, players, props]:
		n.queue_free()
	await tree.process_frame
	return out


## « Ce que je sais faire » suit les verbes appris, glisser et conduire compris.
func test_ce_que_je_sais_faire() -> String:
	KeyPills.uses = {}
	for i in 3:
		KeyPills.note_use("glisser")
		KeyPills.note_use("poste:monter:velo")
	var texts := []
	for k: Dictionary in KeyPills.known():
		texts.append(k["texte"])
	KeyPills.uses = {}
	return "" if texts.size() == 2 else "le dos de l'ordre de mission : %s" % str(texts)


static func _row(hands: Hands, id: String) -> Dictionary:
	for r: Dictionary in hands._rows:
		if str(r["id"]) == id:
			return r
	return {}
