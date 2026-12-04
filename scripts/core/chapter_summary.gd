class_name ChapterSummary
extends RefCounted
## Le bilan de fin de chapitre (ticket #292) : un rapport d'observations définitives (data/bilan.json), la note
## absurde, les chiffres de la partie et les trophées de chacun (data/trophees.json), chaque joueur en a au moins un.
## Pur : construit chez l'hôte d'après la partie, envoyé à tous (Chantier.report, en JSON), affiché par ReportView.

const PATH := "res://data/bilan.json"
const MAX_TROPHIES := 3

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_data = d if d is Dictionary else {}
	return _data


## `game` : {popularite, budget, fontaine, joueurs: [{id, prenom, roles}], compteurs: {id: {compteur: n}}}.
## Renvoie {titre, organisme, objet, tampon, note, note_texte, mention, observations: [texte],
## joueurs: [{prenom, roles, trophees: [{nom, condition}]}]}.
static func build(game: Dictionary) -> Dictionary:
	var d := data()
	var counts: Dictionary = game.get("compteurs", {})
	var lost := 0
	var falls := 0
	for k: Variant in counts:
		lost += int((counts[k] as Dictionary).get("documents_perdus", 0))
		falls += int((counts[k] as Dictionary).get("chutes", 0))
	var mark := grade(float(game.get("popularite", 50.0)), bool(game.get("fontaine", false)), int(game.get("budget", 0)),
		lost, falls)
	var words := {"{pop}": str(roundi(float(game.get("popularite", 50.0)))),
		"{budget}": GameState.format_euros(int(game.get("budget", 0)))}
	var obs: Dictionary = d.get("observations", {})
	var lines: Array = []
	lines.append(_say(obs.get("popularite_haute" if float(game.get("popularite", 0.0)) >= 50.0 else "popularite_basse", ""), words))
	lines.append(_say(obs.get("fontaine" if bool(game.get("fontaine", false)) else "massif", ""), words))
	lines.append(_say(obs.get("budget", ""), words))
	lines.append(_say(obs.get("documents_perdus" if lost > 0 else "aucun_document_perdu", ""), {"{n}": str(lost)}))
	lines.append(_say(obs.get("chutes" if falls > 0 else "aucune_chute", ""), {"{n}": str(falls)}))
	var people: Array = []
	for p: Dictionary in game.get("joueurs", []):
		people.append({"prenom": str(p.get("prenom", "?")), "roles": p.get("roles", []),
			"trophees": trophies_for(counts.get(str(p.get("id", "")), {}))})
	return {"titre": str(d.get("titre", "")), "organisme": str(d.get("organisme", "")), "objet": str(d.get("objet", "")),
		"tampon": str(d.get("tampon", "")), "note": mark, "note_texte": note_text(mark), "mention": mention(mark),
		"observations": lines.filter(func(l: String) -> bool: return l != ""), "joueurs": people}


## La note sur 20, au demi-point (pure).
static func grade(popularity: float, fountain: bool, budget: int, lost: int, falls: int) -> float:
	var c: Dictionary = data().get("criteres", {})
	var n := float(data().get("base", 11.0))
	n += popularity / 10.0 * float(c.get("popularite_par_10", 0.6))
	n += float(c.get("fontaine", 1.5)) if fountain else 0.0
	n += float(c.get("budget_positif", 1.0)) if budget > 0 else 0.0
	n += maxf(lost * float(c.get("document_perdu", -0.25)), float(c.get("documents_perdus_max", -3.0)))
	n += maxf(falls * float(c.get("chute", -0.1)), float(c.get("chutes_max", -2.0)))
	return clampf(roundf(n * 2.0) / 2.0, 0.0, 20.0)


## « 17,5/20 ».
static func note_text(mark: float) -> String:
	var whole := int(mark)
	return ("%d,5/20" % whole) if mark - whole > 0.25 else ("%d/20" % whole)


static func mention(mark: float) -> String:
	for m: Dictionary in data().get("mentions", []):
		if mark >= float(m.get("note_min", 0.0)):
			return str(m["texte"])
	return ""


## Les trophées d'un joueur d'après ses compteurs : ceux qu'il a mérités (3 au plus), sinon un trophée de secours.
static func trophies_for(row: Dictionary) -> Array:
	var out: Array = []
	for t: Dictionary in Stats.load_trophies():
		if out.size() >= MAX_TROPHIES:
			break
		var won := false
		if t.has("pnj"):
			won = int((row.get("pnj_tamponnes", {}) as Dictionary).get(t["pnj"], 0)) > 0
		else:
			won = int(row.get(t.get("compteur", ""), 0)) >= int(t.get("seuil", 1 << 30))
		if won:
			out.append({"nom": str(t["nom"]), "condition": str(t.get("condition", ""))})
	if not out.is_empty():
		return out
	var best: Dictionary = {}
	var best_n := 0
	var last: Dictionary = {}
	for s: Dictionary in data().get("secours", []):
		if not s.has("compteur"):
			last = s
			continue
		var n := int(row.get(s["compteur"], 0))
		if n > best_n:
			best = s
			best_n = n
	var pick := best if not best.is_empty() else last
	return [{"nom": str(pick.get("nom", "")), "condition": str(pick.get("condition", "")).replace("{n}", str(best_n))}]


static func _say(text: Variant, words: Dictionary) -> String:
	var t := str(text)
	for k: String in words:
		t = t.replace(k, str(words[k]))
	return t
