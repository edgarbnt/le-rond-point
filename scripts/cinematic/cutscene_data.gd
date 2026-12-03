class_name CutsceneData
extends RefCounted
## Les cinématiques écrites en données (ticket #262, docs/systemes/08-mise-en-scene.md) : `data/cinematiques/*.json`,
## lues ici, jouées par CutscenePlayer. On les retouche sans toucher au code.
##
## Un fichier : {"id", "acteurs": [...], "plans": [...]}.
##
## Acteurs (`acteurs`), construits par CutsceneCast :
##   {"id", "type": "voiture" | "tracteur" | "camion", "couleur": "2d55a5", "position": [x, y, z], "cap": "-z",
##    "conducteur": "enerve", "visible": false}
##   {"id", "type": "personne", "role": "maire", "dans": "voiture", "place": 0 (0 conducteur … 3), "expression"}
##   {"id", "type": "personne", "pnj": "conseil_0", "position", "angle": 1.57} : l'habitant de ce PNJ
##    (data/habitants.json), à sa ressemblance ; le vrai PNJ du village se cache le temps de la cinématique
##   {"id", "type": "file", "nombre": 4, "position", "pas": [0, 0, 3.6], "cap", "types": [...], "couleurs": [...],
##    "conducteurs": [...]} : des véhicules « id_0 », « id_1 »… et leurs conducteurs « id_0_conducteur »… ;
##    « id » désigne alors toute la file.
##   `cap` : où regarde l'avant (« -z », « +z », « +x », « -x »).
##
## Plans (`plans`), joués l'un après l'autre : {"id", "duree", "camera", "evenements", "reprise", "apres"}.
##   Un plan dure `duree`, et au moins jusqu'à la fin de ses répliques et cartons, plus `apres` (0,35 s).
##   `reprise` : on peut passer la cinématique jusqu'ici (la première fois, pas avant la première reprise).
## Caméra : {"position": P, "vise": P, "fov": 50} (plan fixe) ou {"de": {…}, "a": {…}, "courbe"} (mouvement sur tout le
##   plan) ; « respire » : la caméra à l'épaule (amplitude en mètres). Un point P : [x, y, z], ou
##   {"acteur": "voiture", "decalage": [x, y, z]} (suivi à chaque image : travelling).
##   Courbes : « lineaire », « douce », « sortie » (arrive en douceur), « entree » (part en douceur).
## Évènements (`evenements`, chacun à son instant `t` dans le plan) :
##   {"replique": "voiture_1", "acteur": "maire"}              sous-titre (data/dialogues.json), nom de qui parle ;
##    "valeurs": {"pour": 7} remplace les {clés} du texte
##   {"klaxon": "file_nord_0", "texte": "TÛÛT !", "son": "klaxon_voiture"}
##   {"son": "fanfare"} ; {"son": "…", "acteur": "…"} (dans l'espace) ; {"ambiance": "moteurs"} (en boucle ; "" l'arrête)
##   {"carton": "lieu" | "titre" | "ellipse", "texte", "sous_titre", "duree", "date", "generique", "roles"}
##    (dans « sous_titre » : {date}, {budget} : le budget communal)
##   {"voile": 1.0, "de": 0.0, "duree": 0.8, "couleur": "15110d"}   fondu au noir (ou à une couleur)
##   {"brouillard": 0.012}
##   {"acteur": id | "acteurs": [ids] | "tous", puis une action : "avancer": mètres (+ "duree" ou "vitesse"),
##    "aller": [x, y, z] (+ "duree"), "regarder": id | "devant", "expression", "geste", "emote", "visible"}
##   {"joueurs": [x, y, z], "marche": 1.4}    les joueurs sortent sur le perron (chacun le sien)
##   {"coupe": true}                          la mairie en vue en coupe (murs bas, sans toit) ; rétablie à la fin
##   {"mains": "pour", "pas": 0.85}           (le conseil) remplacé par CouncilCutscene : chacun lève la main à son tour
##   {"chantier": "rejouer", "phase": "creuser", "duree": 3}  l'accéléré : le carrefour pendant cette phase, ses
##                                            emplacements faits un à un ; {"chantier": "maintenant"} : l'état réel ;
##                                            {"chantier": "ruban"} : le rond-point fini, ruban tendu (l'inauguration)
##   {"confettis": [x, y, z], "nombre": 160}  une pluie de confettis
##   {"photo": true}                          la photo souvenir du bilan (l'écran à cet instant, ticket #292)
##   « aller » avec "tourner": true : il se tourne dans le sens de la marche (une voiture sur le rond-point)
##   Un acteur « pnj » sans personnage dans la réplique : son nom d'habitant sous le sous-titre
## Un plan peut avoir « si » : « adopte », « rejete », ou une clé des voix (« abstention » : s'il y en a) ; le plan
## n'est joué que si c'est vrai (CouncilCutscene). Un fichier peut nommer sa « musique » (data/sons.json).

const DIR := "res://data/cinematiques/"
const DIALOGUES := "res://data/dialogues.json"
const LINE_BASE := 1.0  ## secondes de lecture d'une réplique : un temps fixe…
const LINE_PER_CHAR := 0.055  ## … plus un peu par lettre
const AFTER := 0.35  ## un petit temps après la dernière réplique d'un plan
const CURVES := ["lineaire", "douce", "sortie", "entree"]
const HEADINGS := {"-z": Vector3(0, 0, -1), "+z": Vector3(0, 0, 1), "+x": Vector3(1, 0, 0), "-x": Vector3(-1, 0, 0)}
const ACTOR_TYPES := ["voiture", "tracteur", "camion", "personne", "file"]
const ACTIONS := ["avancer", "aller", "regarder", "expression", "geste", "emote", "visible"]
const CARDS := ["lieu", "titre", "ellipse"]
const EVENT_KEYS := ["replique", "klaxon", "son", "ambiance", "carton", "voile", "brouillard", "joueurs", "coupe", "mains",
	"chantier", "confettis", "photo"]

static var _lines: Dictionary = {}


## Lit `data/cinematiques/<id>.json` ({} si absent ou illisible).
static func read(id: String) -> Dictionary:
	var path := DIR + id + ".json"
	if not FileAccess.file_exists(path):
		Log.error("cinematique", "Fichier absent : " + path)
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary:
		Log.error("cinematique", "Fichier illisible : " + path)
		return {}
	return d


## Les identifiants de toutes les cinématiques.
static func all_ids() -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(DIR):
		if f.ends_with(".json"):
			out.append(f.get_basename())
	return out


## Le texte d'une réplique (première ligne), "" si elle n'existe pas.
static func line_text(line_id: String) -> String:
	if _lines.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIALOGUES))
		_lines = (d as Dictionary) if d is Dictionary else {"repliques": {}}
	var lines: Array = (_lines.get("repliques", {}) as Dictionary).get(line_id, {}).get("lignes", [])
	return str(lines[0]) if not lines.is_empty() else ""


## Le texte d'un évènement « replique », ses {clés} remplacées par ses « valeurs ».
static func event_text(e: Dictionary) -> String:
	var values: Variant = e.get("valeurs", {})
	return line_text(str(e.get("replique", ""))).format(values if values is Dictionary else {})


## Le nom d'un personnage de data/dialogues.json (« Le futur maire »), "" s'il n'existe pas.
static func character_name(character: String) -> String:
	line_text("")  # (charge le fichier)
	return str((_lines.get("personnages", {}) as Dictionary).get(character, {}).get("nom", ""))


## Le personnage d'une réplique (« futur_maire »).
static func line_character(line_id: String) -> String:
	line_text("")
	return str((_lines.get("repliques", {}) as Dictionary).get(line_id, {}).get("personnage", ""))


## Combien de temps on lit ce texte (secondes).
static func reading_time(text: String) -> float:
	return LINE_BASE + LINE_PER_CHAR * text.length()


## Le déroulé à plat : {"shots": [{id, start, length, camera, reprise}], "events": [{time, shot, …}], "length"}.
## Les évènements sont triés par instant (à instant égal, dans l'ordre du fichier).
static func compile(data: Dictionary) -> Dictionary:
	var shots: Array[Dictionary] = []
	var events: Array[Dictionary] = []
	var cursor := 0.0
	for i in (data.get("plans", []) as Array).size():
		var s: Dictionary = data["plans"][i]
		var length := float(s.get("duree", 0.0))
		var spoken := false
		for e: Dictionary in s.get("evenements", []):
			var t := float(e.get("t", 0.0))
			var end := t
			if e.has("replique"):
				end = t + reading_time(event_text(e))
				spoken = true
			elif e.has("carton") or e.has("voile") or e.has("chantier"):
				end = t + float(e.get("duree", 0.0))
			length = maxf(length, end + (float(s.get("apres", AFTER)) if e.has("replique") else 0.0))
			var ev := e.duplicate()
			ev["time"] = cursor + t
			ev["shot"] = i
			ev["order"] = events.size()
			events.append(ev)
		if spoken and not s.has("duree"):
			length = maxf(length, 0.5)
		shots.append({"id": str(s.get("id", "plan_%d" % i)), "start": cursor, "length": length,
			"camera": s.get("camera", {}), "reprise": bool(s.get("reprise", false))})
		cursor += length
	events.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["time"]) < float(b["time"]) or (is_equal_approx(float(a["time"]), float(b["time"])) and int(a["order"]) < int(b["order"])))
	return {"shots": shots, "events": events, "length": cursor}


## Les noms « @… » d'un modèle de scène (un groupe ou un acteur choisi à la construction : l'inauguration, #291).
static func _placeholders(v: Variant) -> Array[String]:
	var out: Array[String] = []
	if v is String and (v as String).begins_with("@"):
		out.append(v)
	elif v is Array:
		for x: Variant in v:
			out.append_array(_placeholders(x))
	elif v is Dictionary:
		for x: Variant in (v as Dictionary).values():
			out.append_array(_placeholders(x))
	return out


## Les identifiants d'acteurs d'un fichier (les files donnent aussi leurs véhicules et conducteurs).
static func actor_ids(data: Dictionary) -> Dictionary:
	var ids := {}
	for a: Dictionary in data.get("acteurs", []):
		var id := str(a.get("id", ""))
		ids[id] = str(a.get("type", ""))
		if str(a.get("type", "")) == "file":
			for k in int(a.get("nombre", 0)):
				ids["%s_%d" % [id, k]] = "vehicule"
				ids["%s_%d_conducteur" % [id, k]] = "personne"
		elif a.has("conducteur"):
			ids[id + "_conducteur"] = "personne"
	return ids


## Les erreurs d'un fichier de cinématique ([] : il se lit sans erreur). Vérifie les acteurs, les répliques, les sons,
## les cartons, les courbes, et que chaque évènement fait quelque chose.
static func validate(data: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	if data.is_empty():
		return ["fichier vide ou illisible"]
	var ids := actor_ids(data)
	for k: String in _placeholders(data.get("plans", [])):  # (« @boudeur » : la scène le remplace en la construisant)
		ids[k] = "personne"
	for a: Dictionary in data.get("acteurs", []):
		var type := str(a.get("type", ""))
		if not ACTOR_TYPES.has(type):
			errors.append("acteur %s : type inconnu « %s »" % [a.get("id", "?"), type])
		if a.has("cap") and not HEADINGS.has(str(a["cap"])):
			errors.append("acteur %s : cap inconnu « %s »" % [a.get("id", "?"), a["cap"]])
		if a.has("pnj") and Residents.by_npc(str(a["pnj"])).is_empty():
			errors.append("acteur %s : habitant inconnu « %s »" % [a.get("id", "?"), a["pnj"]])
		if type == "personne" and a.has("dans") and not ids.has(str(a["dans"])):
			errors.append("acteur %s : dans un acteur inconnu « %s »" % [a.get("id", "?"), a["dans"]])
		for k: String in ["expression", "conducteur"]:
			if a.has(k) and not FaceArt.is_known(str(a[k])):
				errors.append("acteur %s : expression inconnue « %s »" % [a.get("id", "?"), a[k]])
		for x: Variant in a.get("conducteurs", []):
			if not FaceArt.is_known(str(x)):
				errors.append("acteur %s : expression inconnue « %s »" % [a.get("id", "?"), x])
	var plans: Array = data.get("plans", [])
	if plans.is_empty():
		errors.append("aucun plan")
	for s: Dictionary in plans:
		var where := "plan %s" % s.get("id", "?")
		errors.append_array(_check_camera(s.get("camera", {}), ids, where))
		for e: Dictionary in s.get("evenements", []):
			errors.append_array(_check_event(e, ids, "%s, t=%s" % [where, e.get("t", "?")]))
	return errors


static func _check_camera(cam: Dictionary, ids: Dictionary, where: String) -> Array[String]:
	var errors: Array[String] = []
	if cam.is_empty():
		return [where + " : pas de caméra"]
	if cam.has("courbe") and not CURVES.has(str(cam["courbe"])):
		errors.append(where + " : courbe inconnue « %s »" % cam["courbe"])
	var keys: Array = [cam.get("de", {}), cam.get("a", {})] if cam.has("de") else [cam]
	for k: Dictionary in keys:
		for p: String in ["position", "vise"]:
			if not k.has(p):
				errors.append(where + " : caméra sans « %s »" % p)
			elif k[p] is Dictionary and not ids.has(str((k[p] as Dictionary).get("acteur", ""))):
				errors.append(where + " : caméra sur un acteur inconnu « %s »" % (k[p] as Dictionary).get("acteur", ""))
	return errors


static func _check_event(e: Dictionary, ids: Dictionary, where: String) -> Array[String]:
	var errors: Array[String] = []
	var known := EVENT_KEYS.any(func(k: String) -> bool: return e.has(k)) \
		or ((e.has("acteur") or e.has("acteurs")) and ACTIONS.any(func(k: String) -> bool: return e.has(k)))
	if not known:
		return [where + " : évènement qui ne fait rien"]
	if e.has("replique"):
		if line_text(str(e["replique"])) == "":
			errors.append(where + " : réplique inconnue « %s »" % e["replique"])
		if not ids.has(str(e.get("acteur", ""))):
			errors.append(where + " : la réplique n'a pas d'acteur connu")
	if e.has("klaxon") and not ids.has(str(e["klaxon"])):
		errors.append(where + " : klaxon d'un acteur inconnu « %s »" % e["klaxon"])
	for k: String in ["son", "ambiance"]:
		if e.has(k) and str(e[k]) != "" and not Sounds.has(str(e[k])):
			errors.append(where + " : son inconnu « %s »" % e[k])
	if e.has("carton") and not CARDS.has(str(e["carton"])):
		errors.append(where + " : carton inconnu « %s »" % e["carton"])
	if e.has("chantier") and not ["rejouer", "maintenant", "ruban"].has(str(e["chantier"])):
		errors.append(where + " : chantier « rejouer », « ruban » ou « maintenant » (pas « %s »)" % e["chantier"])
	if e.has("courbe") and not CURVES.has(str(e["courbe"])):
		errors.append(where + " : courbe inconnue « %s »" % e["courbe"])
	var who: Array = []
	if e.has("acteurs"):
		# « tous », ou un groupe « @foule » que le constructeur de la scène remplit (l'inauguration, ticket #291)
		who = [] if e["acteurs"] is String else (e["acteurs"] as Array)
	elif e.has("acteur") and not e.has("replique") and not e.has("son"):
		who = [e["acteur"]]
	elif e.has("son") and e.has("acteur"):
		who = [e["acteur"]]
	for id: Variant in who:
		if not ids.has(str(id)):
			errors.append(where + " : acteur inconnu « %s »" % id)
	if e.has("regarder") and str(e["regarder"]) != "devant" and not ids.has(str(e["regarder"])):
		errors.append(where + " : regarde un acteur inconnu « %s »" % e["regarder"])
	if e.has("expression") and not FaceArt.is_known(str(e["expression"])):
		errors.append(where + " : expression inconnue « %s »" % e["expression"])
	if e.has("geste") and not PersonModel.GESTURES.has(str(e["geste"])):
		errors.append(where + " : geste inconnu « %s »" % e["geste"])
	if e.has("emote") and not PersonModel.EMOTES.has(str(e["emote"])):
		errors.append(where + " : émote inconnue « %s »" % e["emote"])
	if e.has("avancer") and not e.has("duree") and not e.has("vitesse"):
		errors.append(where + " : « avancer » sans durée ni vitesse")
	return errors


## Un point de la caméra : [x, y, z] ou {"acteur", "decalage"} (résolu par `resolve`).
static func vec(v: Variant, fallback := Vector3.ZERO) -> Vector3:
	if v is Array and (v as Array).size() >= 3:
		return Vector3(float(v[0]), float(v[1]), float(v[2]))
	return fallback


## Une courbe (k de 0 à 1).
static func ease(curve: String, k: float) -> float:
	match curve:
		"douce":
			k = clampf(k, 0.0, 1.0)
			return k * k * k * (k * (6.0 * k - 15.0) + 10.0)  # (plus douce qu'un smoothstep : départ et arrêt sans à-coup)
		"sortie":
			return UiMotion.ease_out(k)
		"entree":
			return UiMotion.ease_in(k)
	return clampf(k, 0.0, 1.0)
