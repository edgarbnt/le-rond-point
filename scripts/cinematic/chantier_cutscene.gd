class_name ChantierCutscene
extends RefCounted
## Le passage d'une phase du chantier à la suivante, mis en scène (ticket #290) : `data/cinematiques/chantier.json`
## est un modèle, complété ici d'après les paramètres {fini: phase finie, suivante: phase qui commence} et les
## textes de chaque phase (data/chantier.json : « ellipse » {texte, sous_titre}, « camera » du plan de découverte).
## - les plans « si »: "fini" (l'accéléré) ne sont gardés que si une phase vient de finir ; « si »: "suivante" (le
##   carton d'ellipse, la découverte de la nouvelle tâche) que si une phase commence ;
## - dans les textes : {fini} (identifiant de la phase finie), {ellipse}, {sous_titre}, {titre} (de la suivante) ;
## - un plan « suivante » prend la caméra de la phase qui commence (la sienne, dans le modèle, sert si la phase n'en a
##   pas : un plan sans caméra ne se valide pas).
## Pur : les mêmes paramètres donnent la même cinématique sur tous les ordinateurs.

const ID := "chantier"


static func build(params: Dictionary) -> Dictionary:
	var data := CutsceneData.read(ID).duplicate(true)
	if data.is_empty():
		return {}
	var done := str(params.get("fini", ""))
	var next := str(params.get("suivante", ""))
	var phase := phase_data(next)
	var ellipse: Dictionary = phase.get("ellipse", {})
	var words := {"{fini}": done, "{ellipse}": str(ellipse.get("texte", "Le lendemain…")),
		"{sous_titre}": str(ellipse.get("sous_titre", "")), "{titre}": str(phase.get("titre", ""))}
	var plans: Array = []
	for s: Dictionary in data.get("plans", []):
		var cond := str(s.get("si", ""))
		if (cond == "fini" and done == "") or (cond == "suivante" and next == ""):
			continue
		var shot: Dictionary = _fill(s, words)
		shot.erase("si")
		if cond == "suivante" and phase.has("camera"):
			shot["camera"] = (phase["camera"] as Dictionary).duplicate(true)
		plans.append(shot)
	data["plans"] = plans
	return data


## La phase de ce nom dans data/chantier.json ({} si aucune).
static func phase_data(id: String) -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(Chantier.DATA_PATH))
	if not d is Dictionary or id == "":
		return {}
	for p: Dictionary in (d as Dictionary).get("phases", []):
		if str(p.get("id", "")) == id:
			return p
	return {}


## Remplace les {mots} dans toutes les chaînes (récursif).
static func _fill(v: Variant, words: Dictionary) -> Variant:
	if v is String:
		var text := str(v)
		for k: String in words:
			text = text.replace(k, str(words[k]))
		return text
	if v is Dictionary:
		var out := {}
		for k: Variant in v:
			out[k] = _fill(v[k], words)
		return out
	if v is Array:
		return (v as Array).map(func(x: Variant) -> Variant: return _fill(x, words))
	return v
