extends RefCounted
## Le moteur de relations (ticket #124).

const RelationsScript := preload("res://scripts/world/relations.gd")
const ResidentsScript := preload("res://scripts/world/residents.gd")

var tree: SceneTree


func _make() -> Node:
	var r: Node = RelationsScript.new()
	tree.root.add_child(r)
	return r


func test_les_gouts_comptent() -> String:
	var e := {"sympathie": 3, "gout": "fetes"}
	var plain: int = RelationsScript.sympathy_delta(e, {"aime": [], "deteste": []})
	var likes: int = RelationsScript.sympathy_delta(e, {"aime": ["fetes"]})
	var hates: int = RelationsScript.sympathy_delta(e, {"deteste": ["fetes"]})
	return "" if plain == 3 and likes == 6 and hates == -6 else "%d / %d / %d" % [plain, likes, hates]


func test_bousculer_fache_et_laisse_un_souvenir() -> String:
	var r := _make()
	r.record(5, "kevin", "bouscule")
	var rel: Dictionary = r.get_relation("kevin", 5)
	var msg := ""
	if rel["sympathie"] >= 0:
		msg = "sympathie %d après une bousculade" % rel["sympathie"]
	elif (rel["souvenirs"] as Array).size() != 1 or rel["souvenirs"][0]["quoi"] != "m'a renversé":
		msg = "souvenirs : %s" % [rel["souvenirs"]]
	elif r.get_relation("kevin", 6)["sympathie"] != 0:
		msg = "un autre joueur n'est pas concerné"
	r.free()
	return msg


func test_gerard_deteste_le_bruit() -> String:
	var r := _make()
	r.record(1, "gerard", "bouscule")
	r.record(1, "kevin", "bouscule")
	var g: int = r.get_relation("gerard", 1)["sympathie"]
	var k: int = r.get_relation("kevin", 1)["sympathie"]
	r.free()
	return "" if g < k else "Gérard (%d) devrait en vouloir plus que Kévin (%d)" % [g, k]


func test_une_fois_par_jour() -> String:
	var r := _make()
	for i in 5:
		r.record(1, "monique", "applaudi")
	var s: int = r.get_relation("monique", 1)["sympathie"]
	r.free()
	return "" if s == 6 else "applaudir 5 fois : sympathie %d (attendu 6 : une fois par jour, elle aime les fêtes)" % s


func test_aider_cree_une_dette_et_les_souvenirs_sont_limites() -> String:
	var r := _make()
	for i in 5:
		r.record(2, "bernard", "aide")
	var rel: Dictionary = r.get_relation("bernard", 2)
	r.free()
	if rel["dette"] != 5 or rel["confiance"] <= 30:
		return "dette %d, confiance %d" % [rel["dette"], rel["confiance"]]
	return "" if (rel["souvenirs"] as Array).size() == 3 else "%d souvenirs (3 au plus)" % (rel["souvenirs"] as Array).size()


func test_sympathie_bornee_et_equipe() -> String:
	var r := _make()
	for i in 20:
		r.record(1, "sylvie", "bouscule")
	r.record(2, "sylvie", "aide")
	var s: int = r.get_relation("sylvie", 1)["sympathie"]
	var team: float = r.team_sympathy("sylvie")
	r.free()
	if s != -100:
		return "sympathie %d (bornée à -100)" % s
	return "" if is_equal_approx(team, (-100.0 + 15.0) / 2.0) else "équipe : %.1f" % team  # (« aide » : +15, ticket #286)


func test_habitant_inconnu_ignore() -> String:
	var r := _make()
	r.record(1, "fantome", "aide")
	r.record(1, "kevin", "evenement_inconnu")
	var empty: bool = r.table.is_empty()
	r.free()
	return "" if empty else "un habitant ou un événement inconnu ne doit rien changer"


## Ticket #125 : ce que dit un habitant selon la relation.
func test_humeur_selon_la_sympathie() -> String:
	var got := [RelationsScript.mood(50), RelationsScript.mood(0), RelationsScript.mood(-40)]
	return "" if got == ["ami", "neutre", "fache"] else str(got)


func test_un_souvenir_est_cite_une_fois() -> String:
	var rel := {"sympathie": -30, "souvenirs": [{"quoi": "m'a renversé", "evenement": "bouscule", "date": "2026-09-14"}]}
	var cited := {}
	var first: Dictionary = RelationsScript.greeting_for(rel, cited, "kevin:0")
	if first["replique"] != "souvenir_bouscule" or first["date"] != "2026-09-14":
		return "d'abord le souvenir : %s" % first
	cited[first["souvenir"]] = true
	var then: Dictionary = RelationsScript.greeting_for(rel, cited, "kevin:0")
	return "" if then["replique"] == "salut_fache" else "ensuite le salut fâché : %s" % then


func test_les_repliques_existent() -> String:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogues.json"))
	var r: Dictionary = RelationsScript.new().events
	for id: String in ["salut_ami", "salut_neutre", "salut_fache", "remise_fache"]:
		if not d["repliques"].has(id):
			return "réplique manquante : " + id
	for e: String in r:
		if (r[e] as Dictionary).has("souvenir") and not d["repliques"].has("souvenir_" + e):
			return "réplique manquante : souvenir_" + e
	return "" if RelationsScript.short_date("2026-09-14") == "14 septembre" else RelationsScript.short_date("2026-09-14")


## Ticket #126 : la popularité suit la moyenne des relations.
func test_la_popularite_suit_les_relations() -> String:
	var state: Node = preload("res://scripts/core/game_state.gd").new()
	tree.root.add_child(state)
	var r := _make()
	state.popularity = 58.0
	r.record(1, "kevin", "bouscule")  # −15 pour Kévin, un habitant sur 12
	var n := ResidentsScript.all().size()
	var want := 58.0 + (-15.0 / n) / 2.0
	var after: float = state.popularity
	r.record(1, "monique", "aide")
	var helped: float = state.popularity
	r.free()
	state.free()
	if absf(after - want) > 0.01:
		return "après une bousculade : %.2f %% (attendu %.2f %%)" % [after, want]
	return "" if helped > after else "aider Monique doit faire remonter la popularité"


## Ticket #132 : les rumeurs.
func test_les_temoins_puis_tout_le_village() -> String:
	var v: Node3D = preload("res://scripts/world/village.gd").new()
	tree.root.add_child(v)
	var r := _make()
	r.record(1, "kevin", "bouscule")  # sur la place : Jean-Pierre et M. Calculo voient la scène
	var msg := ""
	var jp: int = r.get_relation("jean_pierre", 1)["sympathie"]
	var sylvie: int = r.get_relation("sylvie", 1)["sympathie"]
	if jp >= 0:
		msg = "Jean-Pierre a tout vu : sympathie %d" % jp
	elif sylvie != 0:
		msg = "Sylvie est aux champs : elle ne sait rien encore (%d)" % sylvie
	else:
		r._spread_rumors()  # le lendemain
		if r.get_relation("sylvie", 1)["sympathie"] >= 0:
			msg = "le lendemain, Sylvie doit l'avoir appris"
		elif r.get_relation("jean_pierre", 1)["sympathie"] != jp:
			msg = "un témoin ne compte pas deux fois"
	var heard: Dictionary = RelationsScript.rumor_for(r.rumors, "sylvie", 1, {})
	if msg == "" and (heard.is_empty() or heard["qui"] != "kevin"):
		msg = "Sylvie doit pouvoir en parler : %s" % heard
	if msg == "" and not RelationsScript.rumor_for(r.rumors, "kevin", 1, {}).is_empty():
		msg = "Kévin ne se raconte pas sa propre rumeur"
	r.free()
	v.free()
	return msg
