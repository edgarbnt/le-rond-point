extends RefCounted
## Le bilan de fin de chapitre (ticket #292) : un rapport d'observations définitives, une note absurde, les chiffres
## de la partie, au moins un trophée drôle par joueur (en données) ; la feuille entre et sort, le tampon s'abat.

const SummaryScript := preload("res://scripts/core/chapter_summary.gd")
const ViewScript := preload("res://scripts/ui/report_view.gd")

const GAME := {"popularite": 72.0, "budget": 4200, "fontaine": true,
	"joueurs": [{"id": "1", "prenom": "Edgar", "roles": ["maire"]}, {"id": "2", "prenom": "Léa", "roles": ["agent"]},
		{"id": "3", "prenom": "Sam", "roles": ["adjoint", "secretaire"]}],
	"compteurs": {"1": {"rubans_coupes": 1, "documents_perdus": 3}, "2": {"lancers": 7, "chutes": 4}, "3": {}}}

var tree: SceneTree


func test_le_rapport_dit_la_partie() -> String:
	var r := SummaryScript.build(GAME)
	for k: String in ["titre", "organisme", "tampon", "note_texte", "mention"]:
		if str(r.get(k, "")) == "":
			return "le rapport a son « %s »" % k
	var text := " ".join(r["observations"])
	if not text.contains("72 %") or not text.contains("fontaine") or not text.contains("3 documents") \
			or not text.contains("4 chutes"):
		return "les observations disent la partie : %s" % text
	return ""


## Une note absurde mais juste : au demi-point, entre 0 et 20 ; une bonne partie a une meilleure note qu'une mauvaise.
func test_la_note() -> String:
	var good := SummaryScript.grade(90.0, true, 10000, 0, 0)
	var bad := SummaryScript.grade(10.0, false, 0, 40, 60)
	if good <= bad or good > 20.0 or bad < 0.0 or fmod(good * 2.0, 1.0) != 0.0:
		return "notes %.1f et %.1f" % [good, bad]
	if SummaryScript.note_text(17.5) != "17,5/20" or SummaryScript.note_text(12.0) != "12/20":
		return "« 17,5/20 » (%s)" % SummaryScript.note_text(17.5)
	if SummaryScript.mention(good) == SummaryScript.mention(bad):
		return "la mention change avec la note"
	return ""


## Chaque joueur a au moins un trophée : ceux qu'il a mérités, sinon celui de ce qu'il a le plus fait, sinon le
## dernier recours ; jamais plus de trois.
func test_chacun_son_trophee() -> String:
	var r := SummaryScript.build(GAME)
	var names := {}
	for p: Dictionary in r["joueurs"]:
		var t: Array = p["trophees"]
		if t.is_empty() or t.size() > 3:
			return "%s a %d trophées" % [p["prenom"], t.size()]
		names[p["prenom"]] = str(t[0]["nom"])
	if names["Edgar"] != "Les ciseaux d'or":
		return "Edgar a coupé le ruban (%s)" % names["Edgar"]
	if names["Léa"] != "Bras armé de la République":
		return "Léa a surtout lancé des choses (%s)" % names["Léa"]
	if names["Sam"] != "Témoin de l'histoire":
		return "Sam n'a rien fait : le dernier recours (%s)" % names["Sam"]
	var seven := str(r["joueurs"][1]["trophees"][0]["condition"])
	return "" if seven.contains("7") else "la condition dit le nombre (%s)" % seven


## À l'écran : la feuille arrive (pas d'un coup), le tampon tombe après elle, Échap la range, puis elle disparaît.
func test_la_feuille_entre_tamponnee_et_sort() -> String:
	var v: Control = ViewScript.new()
	tree.root.add_child(v)
	v.size = Vector2(1280, 720)
	v.show_report(JSON.stringify(SummaryScript.build(GAME)))
	var msg := ""
	if not v.is_shown() or v._card != 0.0:
		msg = "elle arrive (pas posée d'un coup)"
	if msg == "" and ViewScript.stamp_at(0.1) != 0.0:
		msg = "le tampon attend que la feuille soit posée"
	v._process(0.05)
	v._process(0.05)
	if msg == "" and v._card != 0.0:
		msg = "la feuille attend que l'interface de jeu soit rangée (rien n'entre sur ce qui sort)"
	for i in 28:
		v._process(0.05)
	if msg == "" and (v._card < 1.0 or not v._stamped or ViewScript.stamp_at(v._clock) < 1.0):
		msg = "après 1,5 s : posée et tamponnée"
	if msg == "":
		var esc := InputEventAction.new()
		esc.action = "ui_cancel"
		esc.pressed = true
		v._unhandled_input(esc)
		if v.is_shown():
			msg = "Échap la range"
	for i in 20:
		v._process(0.05)
	if msg == "" and v.visible:
		msg = "puis elle disparaît"
	v.free()
	return msg


## L'interface de jeu (l'ordre de mission tenu en main, ticket #334) se range pendant le bilan et ne revient qu'une fois la feuille tout à fait
## partie, pas pendant qu'elle s'en va (audit d'interface du 04/12 : le post-it se recollait sous la feuille).
func test_l_interface_attend_que_le_bilan_soit_parti() -> String:
	var UI: GDScript = load("res://scripts/ui/interface.gd")
	UI.reset_unlocked(true)
	var ui: CanvasLayer = UI.new()
	tree.root.add_child(ui)
	Input.action_press("mission")  # le joueur tient son ordre de mission tout du long
	var msg := ""
	if not ui.wants("mission"):
		msg = "sans bilan, l'ordre de mission se montre (touche maintenue)"
	ui.report_view.show_report(JSON.stringify(SummaryScript.build(GAME)))
	if msg == "" and ui.wants("mission"):
		msg = "pendant le bilan, l'interface de jeu se range"
	for i in 30:
		ui.report_view._process(0.05)
	ui.report_view._close()
	ui.report_view._process(0.05)
	if msg == "" and ui.wants("mission"):
		msg = "le bilan s'en va : l'interface attend qu'il soit parti"
	for i in 20:
		ui.report_view._process(0.05)
	if msg == "" and not ui.wants("mission"):
		msg = "le bilan parti, l'interface revient"
	Input.action_release("mission")
	ui.free()
	return msg


## Après la scène d'inauguration, l'interface de jeu attend le bilan qui suit (elle revenait quelques images entre les
## deux, audit d'interface du 04/12) ; sans bilan, elle revient quand même au bout de quelques secondes.
func test_l_interface_ne_revient_pas_entre_la_scene_et_le_bilan() -> String:
	var UI: GDScript = load("res://scripts/ui/interface.gd")
	UI.reset_unlocked(true)
	var ui: CanvasLayer = UI.new()
	tree.root.add_child(ui)
	Input.action_press("mission")
	var msg := ""
	ui.hold_for_report()
	ui._process(0.1)
	if ui.wants("mission"):
		msg = "la scène finie, le bilan va suivre : l'interface de jeu l'attend"
	ui.report_view.show_report(JSON.stringify(SummaryScript.build(GAME)))
	ui._process(0.1)
	if msg == "" and ui.wants("mission"):
		msg = "le bilan est là : l'interface reste rangée"
	ui.report_view.show_report("")
	for i in 20:
		ui.report_view._process(0.05)
		ui._process(0.05)
	if msg == "" and not ui.wants("mission"):
		msg = "le bilan parti, l'interface revient"
	ui.hold_for_report()
	for i in 40:
		ui._process(0.1)
	if msg == "" and not ui.wants("mission"):
		msg = "sans bilan, l'interface revient au bout de quelques secondes"
	Input.action_release("mission")
	ui.free()
	return msg
