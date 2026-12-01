extends RefCounted
## L'éphéméride à la date réelle (ticket #117) : le calendrier de l'histoire, décalé.

const GS := preload("res://scripts/core/game_state.gd")
const DaysScript := preload("res://scripts/core/days.gd")

var tree: SceneTree


func test_decaler_une_date() -> String:
	if GS.shift_date("2026-03-14", 0) != "2026-03-14":
		return "sans décalage, la date ne bouge pas"
	if GS.shift_date("2026-03-14", 261) != "2026-11-30":
		return "14 mars + 261 jours : %s" % GS.shift_date("2026-03-14", 261)
	if GS.shift_date("2026-12-31", 1) != "2027-01-01":
		return "passage d'année : %s" % GS.shift_date("2026-12-31", 1)
	return ""


func test_jours_entre_deux_dates() -> String:
	var n: int = GS.days_between("2026-03-14", "2026-11-30")
	return "" if n == 261 and GS.days_between("2026-11-30", "2026-03-14") == -261 else "%d jours" % n


func test_saison_selon_le_mois() -> String:
	var got := [GS.season_for("2026-12-05"), GS.season_for("2027-07-14"), GS.season_for("2026-09-14"),
		GS.season_for("2026-10-20"), GS.season_for("2026-03-15")]
	return "" if got == ["reception", "marche", "projet", "travaux", "printemps"] else str(got)


func test_date_en_toutes_lettres() -> String:
	var d: String = GS.long_date("2026-02-02")
	return "" if d == "lundi 2 février 2026" else d


func test_journee_a_la_date_reelle() -> String:
	var state: Node = GS.new()
	tree.root.add_child(state)
	var days: Node = DaysScript.new()
	days.state = state
	tree.root.add_child(days)
	var msg := ""
	state.date_offset = GS.days_between(str(days.days[0]["date"]), "2026-11-30")  # la partie commence le 30 novembre
	days.start_day(0)
	if state.date != "2026-11-30":
		msg = "journée 1 : %s (attendu : le jour réel)" % state.date
	days.start_day(1)  # l'écart de l'histoire est gardé
	if msg == "" and state.date != GS.shift_date(str(days.days[1]["date"]), state.date_offset):
		msg = "journée 2 : %s" % state.date
	if msg == "" and days.season_of(0) != "reception":
		msg = "fin novembre, ambiance %s (attendu : arbres nus)" % days.season_of(0)
	state.date_offset = 0
	if msg == "" and days.season_of(0) != str(days.days[0]["saison"]):
		msg = "sans décalage, l'ambiance de l'histoire"
	days.free()
	state.free()
	return msg


## Ticket #136 : reprendre une partie un autre jour.
func test_reprise_a_la_date_reelle() -> String:
	var four: int = GS.resume_offset(10, "2026-12-01", "2026-12-05")
	var same: int = GS.resume_offset(10, "2026-12-01", "2026-12-01")
	var old_save: int = GS.resume_offset(10, "", "2026-12-05")
	var test_run: int = GS.resume_offset(10, "2026-12-01", "")
	if four != 14:
		return "enregistrée le 1er, reprise le 5 : 4 jours ont passé (%d)" % four
	return "" if same == 10 and old_save == 10 and test_run == 10 else "%d / %d / %d" % [same, old_save, test_run]


## Ticket #135 : partie libre ou d'une heure.
func test_partie_libre_ou_d_une_heure() -> String:
	if DaysScript.stays(false, false, false):
		return "partie d'une heure : les journées s'enchaînent même si la quête n'est pas finie"
	if not DaysScript.stays(true, false, false):
		return "partie libre : quête pas finie, on reste dans la même journée de l'histoire"
	if DaysScript.stays(true, true, false):
		return "partie libre : quête finie, la journée suivante de l'histoire"
	return "" if DaysScript.stays(true, true, true) else "partie libre : après la dernière journée, on continue"


func test_le_lendemain_en_partie_libre() -> String:
	var state: Node = GS.new()
	tree.root.add_child(state)
	var days: Node = DaysScript.new()
	days.state = state
	tree.root.add_child(days)
	days.start_day(1)
	var before: String = state.date
	days.next_calendar_day()
	var msg := ""
	if state.date != GS.shift_date(before, 1) or days.day != 1:
		msg = "le lendemain : %s (journée %d), attendu %s" % [state.date, days.day, GS.shift_date(before, 1)]
	days.start_day(2)  # la journée suivante de l'histoire reste décalée d'un jour
	if msg == "" and state.date != GS.shift_date(str(days.days[2]["date"]), 1):
		msg = "journée suivante : %s" % state.date
	days.free()
	state.free()
	return msg
