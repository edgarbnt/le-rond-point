class_name GameState
extends Node
## État de la partie affiché par l'interface : date, heure, budget, popularité (nœud « EtatPartie »).
## L'hôte fait autorité : il modifie l'état, les clients le reçoivent par le réseau.
## Valeurs de départ : data/depart.json.

signal changed

const DATA_PATH := "res://data/depart.json"
const MONTHS := ["janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre", "octobre",
	"novembre", "décembre"]
const WEEKDAYS := ["dimanche", "lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi"]
enum Counter { OPEN, LUNCH, CLOSED }

## Propriétés synchronisées (écrites par l'hôte). Les setters préviennent l'interface.
var date := "2026-03-14":  ## AAAA-MM-JJ
	set(v):
		if v != date:
			date = v
			changed.emit()
var hour := 8.5:
	set(v):
		if not is_equal_approx(v, hour):
			hour = v
			changed.emit()
var budget := 260000:  ## en euros
	set(v):
		if v != budget:
			budget = v
			changed.emit()
## Décalage (en jours) entre le calendrier de l'histoire (data/journees.json) et celui de la partie (ticket #117) :
## la journée 1 tombe le jour réel où la partie commence. 0 : les dates de l'histoire (captures, tests).
var date_offset := 0
var popularity := 58.0:  ## en %
	set(v):
		if not is_equal_approx(v, popularity):
			popularity = clampf(v, 0.0, 100.0)
			changed.emit()

var start_budget := 260000
var reelection_threshold := 50.0
var cube_value := 10000
var campaign_popularity := 50.0  ## popularité au début de la journée 1 (ticket #80)
var start_range := Vector2(50, 65)  ## bornes de la popularité de départ, fixée par la campagne
var campaign_scale := {}  ## barème de la campagne : action -> points de popularité (fiche 01)
var counter_hours := {"ouverture": 8.5, "pause_debut": 12.0, "pause_fin": 13.5, "fermeture": 17.0}


func _init() -> void:
	name = "EtatPartie"
	_load_start()
	var cfg := SceneReplicationConfig.new()
	for prop in [":date", ":hour", ":budget", ":popularity", ":date_offset"]:
		var path := NodePath("." + prop)
		cfg.add_property(path)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
		cfg.property_set_spawn(path, false)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_config = cfg
	sync.replication_interval = 0.2  # l'état change rarement
	add_child(sync)


func _enter_tree() -> void:
	set_multiplayer_authority(1)  # l'hôte


func _ready() -> void:
	add_to_group("bug_state")
	add_to_group("etat_partie")


func _load_start() -> void:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if not d is Dictionary:
		Log.error("partie", "Fichier illisible : " + DATA_PATH)
		return
	date = d["date"]
	hour = float(d["heure"])
	budget = int(d["budget"])
	start_budget = budget
	popularity = float(d["popularite"])
	reelection_threshold = float(d["seuil_reelection"])
	cube_value = int(d["valeur_cube"])
	counter_hours = d["guichet"]
	campaign_popularity = float(d.get("popularite_campagne", 50))
	var r: Dictionary = d.get("popularite_depart", {"min": 50, "max": 65})
	start_range = Vector2(float(r["min"]), float(r["max"]))
	campaign_scale = d.get("bareme_campagne", {})


## Les points de popularité d'une action de campagne (barème de la fiche 01), 0 si elle n'y est pas.
func campaign_points(action: String) -> float:
	var v: Variant = campaign_scale.get(action, 0.0)
	return float(v) if (v is float or v is int) else 0.0


## Une date de l'histoire (AAAA-MM-JJ), décalée au calendrier de cette partie.
func story_date(d: String) -> String:
	return shift_date(d, date_offset)


## Une date AAAA-MM-JJ décalée de `days` jours (pur).
static func shift_date(d: String, days: int) -> String:
	if days == 0:
		return d
	var t := Time.get_unix_time_from_datetime_string(d + "T12:00:00") + days * 86400
	return Time.get_date_string_from_unix_time(t)


## Le nombre de jours de `from` à `to` (pur, AAAA-MM-JJ).
static func days_between(from: String, to: String) -> int:
	var a := Time.get_unix_time_from_datetime_string(from + "T12:00:00")
	var b := Time.get_unix_time_from_datetime_string(to + "T12:00:00")
	return roundi((b - a) / 86400.0)


## Le décalage d'une partie reprise (pur, ticket #136) : l'éphéméride saute à la date réelle, les jours passés sans
## jouer passent dans le village. Sans date d'enregistrement ou sans date du jour (tests), rien ne bouge.
static func resume_offset(saved_offset: int, saved_on: String, today_date: String) -> int:
	if saved_on == "" or today_date == "":
		return saved_offset
	return saved_offset + maxi(days_between(saved_on, today_date), 0)


## La date réelle d'aujourd'hui (AAAA-MM-JJ, heure locale).
static func today() -> String:
	return Time.get_date_string_from_system()


## L'ambiance (data/ambiances.json) qui va avec le mois d'une date (pur) : printemps, été, rentrée, automne…
static func season_for(d: String) -> String:
	var m := int(d.split("-")[1]) if d.count("-") == 2 else 3
	match m:
		3, 5: return "elections"  # printemps
		4: return "budget"  # printemps pluvieux
		6, 7, 8: return "marche"  # été
		9: return "projet"  # rentrée
		10: return "travaux"  # automne
		_: return "reception"  # novembre à février : arbres nus


## « lundi 2 février 2026 » (pur).
static func long_date(d: String) -> String:
	var p := d.split("-")
	if p.size() != 3:
		return d
	var wd: int = Time.get_datetime_dict_from_datetime_string(d + "T12:00:00", true)["weekday"]
	return "%s %d %s %s" % [WEEKDAYS[wd], int(p[2]), MONTHS[int(p[1]) - 1], p[0]]


## La popularité de départ (pure) : celle de la fin de campagne, bornée (entre 50 et 65 %).
static func starting_popularity(campaign: float, bounds: Vector2) -> float:
	return clampf(campaign, bounds.x, bounds.y)


## Les jours francs entre deux dates (pur) : les jours entiers entre l'envoi et la séance, sans compter ni l'un ni
## l'autre. Envoi le lundi 14, séance le vendredi 18 : 15, 16 et 17, soit 3 (`[convocation-3-jours-francs]`).
static func clear_days(sent: String, meeting: String) -> int:
	var a := Time.get_unix_time_from_datetime_string(sent + "T12:00:00")
	var b := Time.get_unix_time_from_datetime_string(meeting + "T12:00:00")
	return maxi(roundi((b - a) / 86400.0) - 1, 0)


## La séance est-elle régulièrement convoquée ? (au moins 3 jours francs : communes de moins de 3 500 habitants)
static func regular_convocation(sent: String, meeting: String) -> bool:
	return sent != "" and clear_days(sent, meeting) >= 3


## L'état du guichet selon l'heure (horaires de la fiche 00).
func counter_state() -> Counter:
	if hour < float(counter_hours["ouverture"]) or hour >= float(counter_hours["fermeture"]):
		return Counter.CLOSED
	if hour >= float(counter_hours["pause_debut"]) and hour < float(counter_hours["pause_fin"]):
		return Counter.LUNCH
	return Counter.OPEN


func date_parts() -> Dictionary:
	var p := date.split("-")
	return {"year": int(p[0]), "month": int(p[1]), "day": int(p[2])}


## Jour de la semaine en toutes lettres (« samedi »).
func weekday_name() -> String:
	var parts := date_parts()
	var unix := Time.get_unix_time_from_datetime_dict({"year": parts["year"], "month": parts["month"], "day": parts["day"],
		"hour": 12, "minute": 0, "second": 0})
	return WEEKDAYS[Time.get_datetime_dict_from_unix_time(unix)["weekday"]]


func month_name() -> String:
	return MONTHS[int(date_parts()["month"]) - 1]


## « 260 000 € » (espaces insécables entre les milliers).
static func format_euros(amount: int) -> String:
	var digits := str(absi(amount))
	var out := ""
	while digits.length() > 3:
		out = " " + digits.right(3) + out
		digits = digits.left(digits.length() - 3)
	return ("-" if amount < 0 else "") + digits + out + " €"


func is_authority() -> bool:
	return not multiplayer.has_multiplayer_peer() or is_multiplayer_authority()


## Pour les rapports de bug (F8).
func bug_state() -> Dictionary:
	return {"date": date, "heure": Ambiance.format_hour(hour), "budget": budget, "popularite": popularity}
