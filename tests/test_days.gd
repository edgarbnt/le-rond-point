extends RefCounted
## Système de journées (tickets #76 et #24).

const DaysScript := preload("res://scripts/core/days.gd")
const StateScript := preload("res://scripts/core/game_state.gd")
const MailScript := preload("res://scripts/objects/mail.gd")

var tree: SceneTree


func _months(saison: String) -> int:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ambiances.json"))
	for s: Dictionary in d["saisons"]:
		if s["id"] == saison:
			var m: String = str(s["date"]).split(" ")[0].to_lower()
			return StateScript.MONTHS.find(m) + 1
	return -1


func test_chaque_journee_a_une_date_qui_correspond_a_sa_saison() -> String:
	var days: Node = DaysScript.new()
	var msg := ""
	if days.days.size() != 10:
		msg = "dix journées (fiche 00)"
	for d: Dictionary in days.days:
		var month := int(str(d["date"]).split("-")[1])
		var season_month := _months(str(d["saison"]))
		if season_month < 0:
			msg = "journée %d : saison inconnue « %s »" % [d["numero"], d["saison"]]
		elif absi(month - season_month) > 1:
			msg = "journée %d (%s) : la saison « %s » est d'un autre mois" % [d["numero"], d["date"], d["saison"]]
		if str(d.get("ellipse", "")) == "":
			msg = "journée %d : il manque le carton d'ellipse" % d["numero"]
	days.free()
	return msg


func test_jours_de_la_semaine_de_la_fiche() -> String:
	var days: Node = DaysScript.new()
	var state: Node = StateScript.new()
	var expected := {1: "samedi", 2: "lundi", 3: "vendredi", 4: "mardi", 10: "samedi"}
	var msg := ""
	for n: int in expected:
		state.date = days.days[days.index_of(n)]["date"]
		if state.weekday_name() != expected[n]:
			msg = "journée %d : %s, pas %s" % [n, state.weekday_name(), expected[n]]
	days.free()
	state.free()
	return msg


func test_l_horloge_tourne_puis_ellipse_puis_journee_suivante() -> String:
	var days: Node = DaysScript.new()
	var state: Node = StateScript.new()
	tree.root.add_child(state)
	days.state = state
	days.seconds_per_hour = 0.02  # une journée en 0,17 s
	days.ellipse_time = 0.2
	tree.root.add_child(days)
	days.start_day(1)
	days.running = true
	var msg := ""
	if state.date != "2026-09-14" or not is_equal_approx(state.hour, 8.5):
		msg = "la journée 2 commence le lundi 14 septembre 2026 à 8h30"
	await tree.create_timer(0.1).timeout
	if msg == "" and not (state.hour > 8.5 and state.hour < 17.0):
		msg = "l'heure avance (%.2f)" % state.hour
	await tree.create_timer(0.15).timeout
	if msg == "" and not days.ellipse.begins_with("3 jours francs plus tard…"):
		msg = "à 17h, le carton d'ellipse (« %s »)" % days.ellipse
	await tree.create_timer(0.25).timeout
	if msg == "" and (days.day != 2 or state.date != "2026-09-18" or days.ellipse != ""):
		msg = "après l'ellipse, la journée 3 (vendredi 18 septembre)"
	days.queue_free()
	state.queue_free()
	await tree.process_frame
	return msg


func test_le_facteur_passe_a_8h30_et_13h30() -> String:
	var days: Node = DaysScript.new()
	var state: Node = StateScript.new()
	days.state = state
	days.day = 1
	state.hour = 9.0
	var a: float = days.next_round()
	state.hour = 14.0
	var b: float = days.next_round()
	days.free()
	state.free()
	if not is_equal_approx(a, 24.0 + 13.5):
		return "à 9h, le prochain passage est à 13h30 (%.2f)" % a
	return "" if is_equal_approx(b, 48.0 + 8.5) else "à 14h, le prochain passage est le lendemain à 8h30 (%.2f)" % b


func test_c_est_vrai_montre_les_regles_de_la_journee_1() -> String:
	var days: Node = DaysScript.new()
	tree.root.add_child(days)
	days.day = 0
	var ids: Array = TruthCard.context_ids(null, null)
	days.queue_free()
	await tree.process_frame
	return "" if ids.has("ineligibilite-agents") else "journée 1 : « C'est vrai ? » montre l'inéligibilité des agents"
