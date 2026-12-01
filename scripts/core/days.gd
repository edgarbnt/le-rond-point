class_name Days
extends Node
## Le système de journées (ticket #76), nœud « Journees ». Cadrage : « une journée de mairie (8h30 – 17h) dure environ
## 5 minutes ; une dizaine de journées par partie ; les délais légaux sont sautés par des ellipses ».
## Données : data/journees.json (calendrier de la fiche 00).
##
## Partie libre (ticket #199) : un vrai cycle de 24 h accéléré (secondes_par_heure_libre), sans carton ; la date avance
## à minuit. Partie d'une heure : l'hôte fait tourner l'horloge (GameState.hour) ; à 17h, le carton d'ellipse (« Six mois plus tard… », avec le petit
## bilan de la journée) s'affiche chez tout le monde, puis la journée suivante commence : date, saison, 8h30.
## La journée en cours et le carton sont synchronisés ; chaque ordinateur applique la saison de la journée.
## Une quête pas finie continue le lendemain : rien n'est jamais bloquant.

signal day_started(index: int)  ## sur tous les ordinateurs, quand une journée commence
signal day_ended(index: int)  ## (hôte) 17h : la journée est finie (la sauvegarde, ticket #94)

const DATA_PATH := "res://data/journees.json"
const ELLIPSE_TIME := 4.0  ## secondes de carton d'ellipse (par défaut)

## État synchronisé (écrit par l'hôte).
var day := -1  ## indice de la journée en cours dans `days` (-1 : pas commencé)
var _stay := false  ## (hôte) partie libre : la journée de l'histoire ne change pas (ticket #135)
var ellipse := ""  ## texte du carton d'ellipse affiché, "" sinon
var cinematic := false  ## la cinématique d'ouverture se joue (ticket #77) : chacun la regarde chez lui

var days: Array = []
var running := false  ## (hôte) l'horloge tourne
var ellipse_time := ELLIPSE_TIME
var seconds_per_hour := 35.0  ## partie d'une heure : la journée de mairie (8h30 – 17h)
var seconds_per_hour_free := 60.0  ## partie libre (ticket #199) : 24 h en 24 min, le temps coule sans saut
var calendar := 0  ## (hôte) jours de calendrier écoulés depuis le début (pour le courrier : Days.now)
var start_hour := 8.5
var end_hour := 17.0
var mail_rounds: Array = [8.5, 13.5]
var default_day := 1
var season_override := ""  ## captures : saison imposée (--saison)
var state: GameState
var ambiance: Ambiance
var _ellipse_left := 0.0
var _applied := -1
var _shown_ellipse := ""


func _init() -> void:
	name = "Journees"
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if d is Dictionary:
		days = d.get("journees", [])
		seconds_per_hour = float(d.get("secondes_par_heure", seconds_per_hour))
		seconds_per_hour_free = float(d.get("secondes_par_heure_libre", seconds_per_hour_free))
		start_hour = float(d.get("debut", start_hour))
		end_hour = float(d.get("fin", end_hour))
		mail_rounds = d.get("facteur", mail_rounds)
		default_day = int(d.get("journee_par_defaut", 1))
	else:
		Log.error("journees", "Fichier illisible : " + DATA_PATH)
	var cfg := SceneReplicationConfig.new()
	for prop in [":day", ":ellipse", ":cinematic"]:
		var path := NodePath("." + prop)
		cfg.add_property(path)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
		cfg.property_set_spawn(path, true)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_config = cfg
	add_child(sync)


func _enter_tree() -> void:
	set_multiplayer_authority(1)


func _ready() -> void:
	add_to_group("journees")
	add_to_group("bug_state")


static func current() -> Days:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("journees") as Days if tree != null else null


## L'indice de la journée qui porte ce numéro (1 à 10), ou -1.
func index_of(number: int) -> int:
	for i in days.size():
		if int(days[i]["numero"]) == number:
			return i
	return -1


## L'ambiance d'une journée : celle de l'histoire, ou, à la date réelle (ticket #117), celle du mois où elle tombe.
func season_of(index: int) -> String:
	if state != null and state.date_offset != 0:
		return GameState.season_for(state.story_date(str(days[index]["date"])))
	return str(days[index]["saison"])


func current_day() -> Dictionary:
	return days[day] if day >= 0 and day < days.size() else {}


## Hôte : commence cette journée (date, 8h30) ; la saison suit sur chaque ordinateur.
func start_day(index: int) -> void:
	if index < 0 or index >= days.size():
		return
	start_day_at(index, start_hour)


## Hôte : commence cette journée à cette heure (minuit en partie libre, ticket #199).
func start_day_at(index: int, hour: float) -> void:
	if index < 0 or index >= days.size():
		return
	if day >= 0:
		calendar += 1
	day = index
	ellipse = ""
	if state != null:
		state.date = state.story_date(str(days[index]["date"]))  # décalée à la date réelle (ticket #117)
		state.hour = hour
	Log.info("journees", "Journée %d : %s (%s)" % [days[index]["numero"], days[index]["date"], days[index]["etape"]])


func _physics_process(delta: float) -> void:
	if day != _applied:  # sur tous les ordinateurs : la saison de la journée
		_applied = day
		if ambiance != null and day >= 0:
			ambiance.set_season(season_override if season_override != "" else season_of(day))
		day_started.emit(day)
	if ellipse != _shown_ellipse:
		_shown_ellipse = ellipse
		Interface.show_ellipse(ellipse)
	if not is_multiplayer_authority() or not running or state == null or day < 0:
		return
	if ellipse != "":
		_ellipse_left -= delta
		if _ellipse_left <= 0.0:
			if _stay:
				next_calendar_day()
			elif day + 1 < days.size():
				start_day(day + 1)
			else:
				ellipse = ""
				running = false
		return
	if free_mode():  # ticket #199 : le temps coule, la date avance à minuit, sans carton
		var h := state.hour + delta / seconds_per_hour_free
		if h >= 24.0:
			midnight(h - 24.0)
		else:
			state.hour = h
		return
	state.hour = minf(state.hour + delta / seconds_per_hour, end_hour)
	if state.hour >= end_hour:
		end_day()


## Le temps de jeu d'une heure, en secondes réelles, selon le mode (marche des habitants, comptage).
func hour_seconds() -> float:
	return seconds_per_hour_free if free_mode() else seconds_per_hour


## Une heure de jeu en secondes réelles, même sans nœud « Journees » (tests).
static func current_hour_seconds() -> float:
	var d := current()
	return d.hour_seconds() if d != null else 35.0


## Hôte, partie libre : minuit. La date avance ; l'histoire passe à la journée suivante si sa quête est finie.
func midnight(hour := 0.0) -> void:
	if day < 0 or state == null:
		return
	day_ended.emit(day)  # la sauvegarde
	if not stays(true, _quest_done(), day + 1 >= days.size()):
		start_day_at(day + 1, hour)
		return
	calendar += 1
	state.date_offset += 1
	state.date = state.story_date(str(days[day]["date"]))
	state.hour = hour
	Log.info("journees", "Minuit : %s (toujours « %s »)" % [state.date, days[day]["etape"]])
	day_started.emit(day)


## Hôte : 17h, fermeture : le carton d'ellipse avec le petit bilan de la journée.
## `by_quest` : c'est la quête qui termine la journée (action « fin_de_journee ») : l'histoire avance toujours.
func end_day(by_quest := false) -> void:
	if day < 0:
		return
	_stay = stays(free_mode(), by_quest or _quest_done(), day + 1 >= days.size())
	ellipse = "%s\n%s" % ["Le lendemain…" if _stay else days[day]["ellipse"], summary()]
	_ellipse_left = ellipse_time
	day_ended.emit(day)
	Log.info("journees", "Fin de la journée %d : %s" % [days[day]["numero"], ellipse.replace("\n", " · ")])


## Partie libre (ticket #135) : la journée de l'histoire ne change que si sa quête principale est finie ; sinon, on
## passe au lendemain sans avancer l'histoire. Après la dernière journée, la partie libre continue (pur).
static func stays(free: bool, quest_done: bool, last_day: bool) -> bool:
	return free and (not quest_done or last_day)


func free_mode() -> bool:
	var roster := Roster.current()
	return roster != null and roster.mode == "libre"


func _quest_done() -> bool:
	var q := QuestEngine.current()
	return q == null or q.quest.is_empty() or q.is_finished()


## Hôte : le lendemain, dans la même journée de l'histoire (partie libre) : la date avance d'un jour, il est 8h30.
func next_calendar_day() -> void:
	ellipse = ""
	_stay = false
	calendar += 1
	if state != null:
		state.date_offset += 1
		state.date = state.story_date(str(days[day]["date"]))
		state.hour = start_hour
	Log.info("journees", "Le lendemain : %s (toujours « %s »)" % [state.date if state != null else "?", days[day]["etape"]])
	day_started.emit(day)


## Le petit bilan (rôles-et-mécaniques, « 17h, fermeture ») : budget et popularité.
func summary() -> String:
	if state == null:
		return ""
	return "Budget %s · Popularité %d %%" % [GameState.format_euros(state.budget), roundi(state.popularity)]


## Le temps de la partie en heures, d'une journée à l'autre (pour le courrier).
func now() -> float:
	return calendar * 24.0 + (state.hour if state != null else start_hour)


## Le prochain passage du facteur (même unité que `now`).
func next_round() -> float:
	var t := now()
	for d: int in [calendar, calendar + 1]:
		for r: Variant in mail_rounds:
			var at := d * 24.0 + float(r)
			if at > t + 0.01:
				return at
	return t + 24.0


## Pour les rapports de bug (F8).
func bug_state() -> Dictionary:
	return {"journee": current_day().get("numero", 0), "horloge": running, "ellipse": ellipse}
