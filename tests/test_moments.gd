extends RefCounted
## Un moment fort par rôle et par étape (ticket #295, docs/systemes/11-le-chapitre.md) : chaque rôle a le sien à chaque
## étape du rond-point ; à 1, 2, 3 et 4 joueurs, chacun en vit au moins un par étape (les rôles cumulés) ; chaque
## moment se fait seul, a sa réplique, est atteignable à pied ; jamais bloquant : rangé quand l'étape passe ; compté
## pour le bilan.

const SpotsScript := preload("res://scripts/world/quest_spots.gd")
const SideScript := preload("res://scripts/core/side_quests.gd")
const QuestScript := preload("res://scripts/core/quest_engine.gd")
const StatsScript := preload("res://scripts/core/stats.gd")
const RosterScript := preload("res://scripts/core/roster.gd")
const VillageScript := preload("res://scripts/world/village.gd")
const SummaryScript := preload("res://scripts/core/chapter_summary.gd")

const ROLES: Array[String] = ["maire", "adjoint", "secretaire", "agent"]

var tree: SceneTree


## Les quêtes qui portent des moments : les quêtes de moments, et la fête (ses quatre stands).
func _moment_quests() -> Array:
	var out := []
	for f in DirAccess.get_files_at(QuestScript.DIR):
		if not f.ends_with(".json"):
			continue
		var q := QuestScript.load_quest(f.trim_suffix(".json"))
		var has := false
		for st: Dictionary in q.get("etapes", []):
			for s: Dictionary in st.get("postes", []):
				has = has or bool(s.get("moment", false))
		if has:
			out.append(q)
	return out


## Les étapes du rond-point où une quête vit ses moments : celles de « pendant » ; la fête, à « financer ».
func _steps_of(q: Dictionary) -> Array:
	return SideScript.moment_steps(q)


## {étape du rond-point: {rôle: [moments]}}
func _table() -> Dictionary:
	var out := {}
	for q: Dictionary in _moment_quests():
		for main_step: String in _steps_of(q):
			if not out.has(main_step):
				out[main_step] = {}
			for st: Dictionary in q.get("etapes", []):
				for r in ROLES:
					var found: Array = SideScript.moments_for(st, [r])
					if not found.is_empty():
						out[main_step][r] = (out[main_step].get(r, []) as Array) + found
	return out


func test_chaque_role_a_un_moment_a_chaque_etape() -> String:
	var table := _table()
	for st: Dictionary in QuestScript.load_quest("rond_point").get("etapes", []):
		var id := str(st["id"])
		for r in ROLES:
			if ((table.get(id, {}) as Dictionary).get(r, []) as Array).is_empty():
				return "étape « %s » : pas de moment pour le rôle %s" % [id, r]
	return ""


## À 1, 2, 3 et 4 joueurs (les rôles répartis comme au lobby : à 3, maire + adjoint ; à 2, maire + adjoint et
## secrétaire + agent ; seul, tout), chaque joueur a au moins un moment à chaque étape, et tous les rôles sont tenus.
func test_a_1_2_3_4_joueurs_chacun_ses_moments() -> String:
	var table := _table()
	var steps: Array = QuestScript.load_quest("rond_point").get("etapes", [])
	for n in range(1, 5):
		var main := {}
		var order := []
		for i in n:
			main[i + 1] = ROLES[i]
			order.append(i + 1)
		var roles: Dictionary = RosterScript.distribute(main, order)
		for st: Dictionary in steps:
			for p: int in order:
				var mine := 0
				for r: String in roles[p]:
					mine += ((table.get(str(st["id"]), {}) as Dictionary).get(r, []) as Array).size()
				if mine == 0:
					return "à %d joueur(s), le joueur %d (%s) n'a pas de moment à l'étape « %s »" % [n, p,
						"+".join(roles[p]), st["id"]]
	return ""


## Chaque moment se fait seul (pas « à deux »), avec un geste, une réplique qui existe, un objectif à son nom qui ne se
## montre qu'à son rôle, et son évènement ; les quêtes de moments ne s'annoncent pas comme une quête.
func test_chaque_moment_se_fait_seul_et_se_dit() -> String:
	var dialogues: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogues.json"))
	for q: Dictionary in _moment_quests():
		for st: Dictionary in q.get("etapes", []):
			for s: Dictionary in st.get("postes", []):
				if not s.get("moment", false):
					continue
				var name := "%s:%s" % [q.get("id", "?"), s.get("id", "?")]
				if s.get("a_deux", false):
					return name + " : un moment se vit seul (en solo, on cumule les rôles)"
				if not ROLES.has(str(s.get("role", ""))) or not s.has("geste"):
					return name + " : un rôle et un geste"
				var line := str((s.get("dire", {}) as Dictionary).get("replique", ""))
				if line != "" and not (dialogues["repliques"] as Dictionary).has(line):
					return name + " : réplique inconnue " + line
				if not SideScript.is_moments(q):
					continue
				var obj := {}
				for o: Dictionary in st.get("objectifs", []):
					if str((o.get("condition", {}) as Dictionary).get("nom", "")) == str(s.get("evenement", "")):
						obj = o
				if obj.is_empty() or str(obj.get("role", "")) != str(s["role"]):
					return name + " : un objectif à son rôle, sur son évènement"
				if s.get("decor_fait", "") != "" and not SpotsScript.DECORS.has(str(s["decor_fait"])):
					return name + " : décor inconnu " + str(s["decor_fait"])
	return ""


## Chaque moment est atteignable à pied depuis la place, et l'on s'arrête à portée de son poste (les murs, les
## meubles et les habitants immobiles comptés).
func test_chaque_moment_est_atteignable() -> String:
	var v: Node3D = VillageScript.new()
	tree.root.add_child(v)
	await tree.process_frame
	var nav := NavGrid.build(v)
	var from := Vector3(0.5, 0, 0.5)
	var msg := ""
	for q: Dictionary in _moment_quests():
		for st: Dictionary in q.get("etapes", []):
			for s: Dictionary in st.get("postes", []):
				if msg != "" or not s.get("moment", false):
					continue
				var at := Vector3(float(s["position"][0]), 0, float(s["position"][1]))
				var path: Array[Vector3] = nav.path(from, at)
				if path.is_empty() or Vector2(path.back().x - at.x, path.back().z - at.z).length() > SpotsScript.REACH:
					msg = "%s:%s en (%.1f ; %.1f) : hors d'atteinte (arrivée %s)" % [q.get("id", "?"), s["id"], at.x, at.z,
						str(path.back()) if not path.is_empty() else "aucune"]
	v.free()
	return msg


## Le carnet et la carte ne montrent à chacun que ses moments ; les autres objectifs, à tous.
func test_chacun_ne_voit_que_ses_moments() -> String:
	var q := QuestScript.load_quest("moments_conseil")
	var e: Dictionary = SideScript.entry_for(q, {"etape": 0, "faits": []}, ["secretaire", "agent"])
	var texts := (e["objectifs"] as Array).map(func(o: Dictionary) -> String: return str(o["texte"]))
	if texts.size() != 2 or not str(texts).contains("procès-verbal") or str(texts).contains("séance"):
		return "secrétaire + agent : leurs deux moments seulement (vu : %s)" % str(texts)
	if not SideScript.objective_shown({"id": "x"}, ["maire"]):
		return "un objectif sans rôle se montre à tous"
	return ""


## Jamais bloquant : quand l'étape du rond-point passe, la quête de moments se range sans bruit (plus de poste, plus
## dans le carnet), même si personne n'a vécu ses moments.
func test_l_etape_passe_les_moments_se_rangent() -> String:
	var main: Node = QuestScript.new()
	tree.root.add_child(main)
	var side: Node = SideScript.new()
	tree.root.add_child(side)
	var spots: Node3D = SpotsScript.new()
	tree.root.add_child(spots)
	var msg := ""
	side.discover("moments_conseil")
	side._retire_moments("conseil")
	side._refresh_states()
	if SpotsScript.open_spots(side.defs, side.discovered, side.states, side.used_spots).size() != 4:
		msg = "pendant le conseil : quatre moments ouverts"
	if msg == "" and side.entries().is_empty():
		msg = "pendant le conseil : dans le carnet"
	side._retire_moments("financer")
	side._refresh_states()
	if msg == "" and not SpotsScript.open_spots(side.defs, side.discovered, side.states, side.used_spots).is_empty():
		msg = "le conseil passé : plus aucun poste de moment"
	if msg == "" and not side.entries().is_empty():
		msg = "le conseil passé : plus dans le carnet"
	if msg == "" and side.states["moments_conseil"].get("finie", false):
		msg = "rangée, pas « finie » (ni réussie, ni ratée)"
	var chantier := QuestScript.load_quest("moments_chantier")
	if msg == "" and not SideScript.moment_steps(chantier).has("enrobe"):
		msg = "les moments du chantier restent ouverts pendant toutes ses phases"
	spots.free()
	side.free()
	main.free()
	return msg


## Un moment vécu : l'objectif de son rôle coché, le compteur « moments » du joueur pour le bilan ; quelqu'un sans le
## rôle ne peut pas le prendre à sa place (on ne l'empêche pas d'essayer : on lui dit que ce n'est pas son rôle).
func test_un_moment_vecu_compte_pour_le_bilan() -> String:
	var stats: Node = StatsScript.new()
	tree.root.add_child(stats)
	var main: Node = QuestScript.new()
	tree.root.add_child(main)
	var side: Node = SideScript.new()
	tree.root.add_child(side)
	var spots: Node3D = SpotsScript.new()
	tree.root.add_child(spots)
	var msg := ""
	side.discover("moments_conseil")
	if not spots.act(1, "moments_conseil:maire"):
		msg = "le maire ouvre la séance"
	side._refresh_states()
	if msg == "" and not (side.states["moments_conseil"]["faits"] as Array).has("maire"):
		msg = "l'objectif du maire est coché"
	if msg == "" and stats.get_count(1, "moments") != 1:
		msg = "un moment compté pour le bilan (compté : %d)" % stats.get_count(1, "moments")
	if msg == "" and spots.act(1, "moments_conseil:maire"):
		msg = "un moment ne se vit qu'une fois"
	spots.free()
	side.free()
	main.free()
	stats.free()
	if msg == "":
		var game := {"joueurs": [{"id": "1", "prenom": "Edgar", "roles": ["maire"]}], "compteurs": {"1": {"moments": 7}}}
		var players: Array = SummaryScript.build(game).get("joueurs", [])
		if players.is_empty() or not str(players[0].get("trophees", [])).contains("Toujours là au bon moment"):
			msg = "sept moments vécus : le trophée « Toujours là au bon moment » au bilan"
	return msg


## Le joueur virtuel sait quelle action fait un moment (le poste de son objectif) : il appuie sur celle-là (il imprimait
## le plan de situation en boucle aux moments du conseil, CI du 04/12).
func test_le_joueur_virtuel_sait_quelle_action_fait_un_moment() -> String:
	var main: Node = QuestScript.new()
	tree.root.add_child(main)
	var side: Node = SideScript.new()
	tree.root.add_child(side)
	side.discover("moments_conseil")
	var PlaytestScript: GDScript = load("res://scripts/core/playtest.gd")
	var got := str(PlaytestScript.call("_spot_action", side, "moments_conseil", "secretaire"))
	side.free()
	main.free()
	return "" if got == "poste:moments_conseil:secretaire" else "action attendue : poste:moments_conseil:secretaire (vu : %s)" % got
