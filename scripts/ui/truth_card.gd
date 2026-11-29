class_name TruthCard
extends Control
## « C'est vrai ? » (ticket #63) : la fiche bristol en bas à gauche (planche de DA, section 3), tamponnée « VRAI ».
## Règle n° 2 du projet : tout ce qui est présenté comme vrai doit l'être. La fiche montre la vraie règle derrière ce
## qu'on fait (le document regardé ou porté, sinon l'étape de quête en cours), avec sa référence exacte.
## Seules les règles affichables (statut `verifie` ou `source_officielle`, avec une source) apparaissent ; une règle
## `a_verifier` ne s'affiche jamais : « On vérifie et on vous dit. »
## La fiche n'arrête pas le jeu. Touche « C'est vrai ? » (C) : ouvrir, puis passer à la règle suivante, puis fermer.

const RULES_PATH := "res://data/regles.json"
const DISPLAYABLE := ["verifie", "source_officielle"]
const WIDTH := 340.0
const PAD := Vector2(34, 16)
const LINE_STEP := 21.0  ## lignes bleues du bristol
const MARGIN_X := 24.0  ## marge rouge
const BLUE := Color("2d55a5")
const RED := Color("c8372d")
const INK := Color("2a2118")
const MUTED := Color("6d5f4d")
const LINES := Color("dbe6f5")
const MARGIN := Color("ee8888")
const NOT_YET := "On vérifie et on vous dit."
const NOTHING := "Rien à vérifier ici : regardez un document, ou suivez le pense-bête."

var rules: Array = []  ## les règles montrées : [{texte_jeu, reference}] (déjà filtrées)
var hidden_count := 0  ## règles citées mais pas encore vérifiées
var index := 0
var _height := 160.0
static var _all := {}  ## identifiant -> règle (data/regles.json)


func _init() -> void:
	name = "CestVrai"
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = 26.0
	offset_right = 26.0 + WIDTH
	pivot_offset = Vector2(WIDTH / 2.0, 0)
	rotation = deg_to_rad(-1.5)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_layout()


static func all_rules() -> Dictionary:
	if _all.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(RULES_PATH))
		if d is Dictionary:
			for r: Dictionary in (d as Dictionary).get("regles", []):
				_all[r["id"]] = r
		else:
			Log.error("interface", "Fichier illisible : " + RULES_PATH)
	return _all


## Une règle peut-elle être montrée comme vraie ? (statut vérifié ou source officielle, et au moins une source)
static func displayable(rule: Dictionary) -> bool:
	return DISPLAYABLE.has(rule.get("statut", "")) and not (rule.get("sources", []) as Array).is_empty()


## Les règles à montrer pour ces identifiants : {"montrees": [règles affichables], "cachees": nombre de non vérifiées}.
## Un identifiant inconnu compte comme non vérifié (on ne montre jamais une règle qu'on n'a pas).
static func rules_for(ids: Array) -> Dictionary:
	var shown := []
	var n_hidden := 0
	var all := all_rules()
	for id: Variant in ids:
		var r: Dictionary = all.get(str(id), {})
		if not r.is_empty() and displayable(r):
			if not shown.has(r):
				shown.append(r)
		else:
			n_hidden += 1
	return {"montrees": shown, "cachees": n_hidden}


## Les règles liées à ce que fait le joueur : le document regardé ou porté, puis l'étape de quête en cours.
static func context_ids(doc: Prop, quests: QuestEngine) -> Array:
	var ids := []
	if doc != null and is_instance_valid(doc):
		if not doc.letter.is_empty():
			ids.append_array(doc.letter.get("regles", []))
		elif doc.is_document():
			ids.append_array(Documents.get_type(doc.doc_type).get("regles", []))
	if quests != null:
		ids.append_array(quests.current_step().get("regles", []))
	var days := Days.current()
	if days != null:  # puis celles de la journée (la cinématique : l'inéligibilité des agents, ticket #77)
		ids.append_array(days.current_day().get("regles", []))
	return ids


## Ouvre la fiche avec ces identifiants de règles (affichables seulement).
func open(ids: Array) -> void:
	var r := rules_for(ids)
	rules = r["montrees"]
	hidden_count = r["cachees"]
	index = 0
	visible = true
	_layout()


## Règle suivante ; après la dernière, la fiche se range. Renvoie false si elle est rangée.
func next() -> bool:
	if index + 1 < rules.size():
		index += 1
		_layout()
		return true
	visible = false
	return false


## Le texte affiché (tests) : la règle et sa référence, ou « On vérifie… ».
func shown_text() -> String:
	if rules.is_empty():
		return NOT_YET if hidden_count > 0 else NOTHING
	return "%s\n%s" % [rules[index].get("texte_jeu", ""), rules[index].get("reference", "")]


func _layout() -> void:
	var body := shown_text().split("\n")[0]
	var h := Fonts.text().get_multiline_string_size(body, HORIZONTAL_ALIGNMENT_LEFT, WIDTH - PAD.x - 16, 15).y
	_height = 64.0 + h + (34.0 if not rules.is_empty() else 12.0) + (16.0 if rules.size() > 1 else 0.0)
	offset_top = -26.0 - _height
	offset_bottom = -26.0
	size = Vector2(WIDTH, _height)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2(5, 7), size), Color(0, 0, 0, 0.2))
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)
	var y := 34.0
	while y < size.y:
		draw_line(Vector2(0, y), Vector2(size.x, y), LINES, 1.5)
		y += LINE_STEP
	draw_line(Vector2(MARGIN_X, 0), Vector2(MARGIN_X, size.y), MARGIN, 1.5)
	draw_string(Fonts.heading(), Vector2(PAD.x, 34), "C'EST VRAI ?", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, BLUE)
	if rules.size() > 1:
		draw_string(Fonts.mono(), Vector2(PAD.x, size.y - 10), "%d/%d · [C] suivante" % [index + 1, rules.size()],
			HORIZONTAL_ALIGNMENT_RIGHT, size.x - PAD.x - 16, 11, MUTED)
	var lines := shown_text().split("\n")
	draw_multiline_string(Fonts.text(), Vector2(PAD.x, 60), lines[0], HORIZONTAL_ALIGNMENT_LEFT, size.x - PAD.x - 16, 15, -1,
		INK if not rules.is_empty() else MUTED)
	if not rules.is_empty():
		var ref_y := size.y - (30.0 if rules.size() > 1 else 16.0)
		draw_string(Fonts.mono_bold(), Vector2(PAD.x, ref_y), lines[1], HORIZONTAL_ALIGNMENT_LEFT, size.x - PAD.x - 16, 12, MUTED)
		_stamp(Vector2(size.x - 62, 22))


## Le tampon « VRAI », rouge et de travers, en haut à droite.
func _stamp(center: Vector2) -> void:
	draw_set_transform(center, deg_to_rad(-12), Vector2.ONE)
	var r := Rect2(-44, -17, 88, 34)
	draw_rect(r, Color(RED, 0.9), false, 2.5)
	draw_rect(r.grow(-4), Color(RED, 0.6), false, 1.0)
	draw_string(Fonts.heading(), Vector2(-44, 9), "VRAI", HORIZONTAL_ALIGNMENT_CENTER, 88, 26, Color(RED, 0.9))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
