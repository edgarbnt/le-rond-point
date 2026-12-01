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
	if days.days.is_empty():
		msg = "au moins une journée"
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


## Chapitre 1 (décision du 01/12/2026) : chaque journée mène la quête du rond-point, sans législation réelle.
func test_chaque_journee_mene_le_rond_point() -> String:
	var days: Node = DaysScript.new()
	var msg := ""
	for d: Dictionary in days.days:
		if str(d.get("quete", "")) != "rond_point":
			msg = "journée %d : quête « %s » (attendu : rond_point)" % [d["numero"], d.get("quete", "")]
		if d.has("regles"):
			msg = "journée %d : plus de règles réelles" % d["numero"]
	days.free()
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
	if state.date != "2026-09-15" or not is_equal_approx(state.hour, 8.5):
		msg = "la journée 2 commence le 15 septembre 2026 à 8h30"
	await tree.create_timer(0.1).timeout
	if msg == "" and not (state.hour > 8.5 and state.hour < 17.0):
		msg = "l'heure avance (%.2f)" % state.hour
	await tree.create_timer(0.15).timeout
	if msg == "" and not days.ellipse.begins_with("Quelques jours plus tard…"):
		msg = "à 17h, le carton d'ellipse (« %s »)" % days.ellipse
	await tree.create_timer(0.25).timeout
	if msg == "" and (days.day != 2 or state.date != "2026-09-21" or days.ellipse != ""):
		msg = "après l'ellipse, la journée 3 (21 septembre)"
	days.queue_free()
	state.queue_free()
	await tree.process_frame
	return msg


func test_le_facteur_passe_a_8h30_et_13h30() -> String:
	var days: Node = DaysScript.new()
	var state: Node = StateScript.new()
	days.state = state
	days.day = 1
	days.calendar = 1
	state.hour = 9.0
	var a: float = days.next_round()
	state.hour = 14.0
	var b: float = days.next_round()
	days.free()
	state.free()
	if not is_equal_approx(a, 24.0 + 13.5):
		return "à 9h, le prochain passage est à 13h30 (%.2f)" % a
	return "" if is_equal_approx(b, 48.0 + 8.5) else "à 14h, le prochain passage est le lendemain à 8h30 (%.2f)" % b



## Ticket #199 : en partie libre, minuit fait avancer la date sans carton ni retour à 8h30.
func test_minuit_avance_la_date() -> String:
	var days: Node = DaysScript.new()
	var state: Node = StateScript.new()
	days.state = state
	days.start_day(0)
	var before: String = state.date
	state.hour = 23.9
	days.midnight(0.05)
	var msg := ""
	if state.date == before:
		msg = "la date n'a pas avancé"
	elif not is_equal_approx(state.hour, 0.05):
		msg = "l'heure doit continuer après minuit (%.2f)" % state.hour
	elif days.ellipse != "":
		msg = "pas de carton à minuit"
	elif days.calendar != 1:
		msg = "un jour de calendrier de plus"
	days.free()
	state.free()
	return msg
