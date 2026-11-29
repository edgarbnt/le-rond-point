class_name Scenario
extends Node
## Partie scriptée à 2 (ticket #33, clôture du palier P4) : `--scenario=partie-a-deux`, lancée par
## `tools/godot.sh partie-a-deux` (un hôte et un client sur le même ordinateur).
## Critère du palier : « à 2 en réseau, on se lance un dossier, on se bouscule, on se tamponne ».
##
## L'hôte mène la partie (son horloge démarre quand les deux joueurs sont là, côte à côte à 60 cm) et dit au client
## quand agir (les deux ordinateurs ne voient pas l'autre joueur arriver au même moment) :
##   0,5 s           l'hôte donne une chemise au client ;
##   1,5 s           le client se tourne vers l'hôte et lui fait une passe ; l'hôte, les mains libres, l'attrape ;
##   passe attrapée  (ou 10 s au plus) l'hôte prend le tampon du maire et tamponne le client ;
##   + 1,5 s         l'hôte bouscule le client, qui tombe (il ne porte plus rien) ;
##   + 3 s           chacun écrit les compteurs des deux joueurs (STATS_J1, STATS_J2) et vérifie ce qu'il attend.
## (Le client réagit avec un délai qui varie : on attend la passe au lieu de compter sur un horaire.)
## `--serie=DOSSIER` (hôte, avec écran) : une capture à chaque étape, pour juger à l'œil si c'est drôle.

const STEPS := {"give": 0.5, "pass": 1.5}
const STAMP_DELAY := 0.4  ## après la passe attrapée
const BUMP_DELAY := 1.5  ## après le tampon
const REPORT_DELAY := 3.0  ## après la bousculade
const SHOTS := {"1-passe": 0.2, "2-tampon": STAMP_DELAY + 0.35, "3-bousculade": STAMP_DELAY + BUMP_DELAY + 0.45,
	"4-apres": STAMP_DELAY + BUMP_DELAY + 1.7}  ## temps depuis la passe attrapée

var players: Node
var objects: Props
var stamps: Stamps
var stats: Stats
var serie := ""  ## dossier des captures (hôte avec écran), ou ""
var _t := -1.0
var _caught_at := -1.0  ## moment où l'hôte a attrapé la passe
var _done := {}


func _init() -> void:
	name = "Scenario"


func _physics_process(delta: float) -> void:
	var me := _me()
	var other := _other()
	if me == null or other == null:
		if _t > 0.0 and multiplayer.is_server():
			get_tree().quit()  # le client est parti après son rapport
		return
	if _t < 0.0:
		_t = 0.0
		Log.info("scenario", "Partie à deux : les deux joueurs sont là")
	_t += delta
	if not multiplayer.is_server():
		return  # le client attend les ordres de l'hôte
	if _step("give"):
		objects.pick(other.peer_id, "conseil_vert", false)
	if _step("pass"):
		_rpc_pass.rpc_id(other.peer_id)
	if _caught_at < 0.0 and _done.has("pass") and (not (objects.carried_by(me.peer_id)["pile"] as Array).is_empty() or _t > 10.0):
		_caught_at = _t
		Log.info("scenario", "Passe attrapée" if _t <= 10.0 else "Pas de passe attrapée au bout de 10 s")
	var since := _t - _caught_at if _caught_at >= 0.0 else -1.0
	if since >= STAMP_DELAY and _once("stamp"):
		objects.pick(me.peer_id, "maire_tampon", false)
		var target := {"kind": "joueur", "id": str(other.peer_id), "pos": Vector3(0, 0.6, 0.17), "normal": Vector3.BACK}
		stamps.stamp(me.peer_id, target)
	if since >= STAMP_DELAY + BUMP_DELAY and _once("bump"):
		me.bump(other, (other.global_position - me.global_position).normalized())
	if serie != "" and since >= 0.0:
		for shot: String in SHOTS:
			if not _done.has(shot) and since >= float(SHOTS[shot]):
				_done[shot] = true
				_capture(serie.path_join(shot + ".png"))
	var report_at := STAMP_DELAY + BUMP_DELAY + REPORT_DELAY
	if since >= report_at and _once("report"):
		_rpc_report.rpc_id(other.peer_id)
		_report(me, other)
	if since >= report_at + 1.5:
		get_tree().quit()  # l'hôte part après le client (sinon le client retournerait au menu)


## Client : faire la passe à l'hôte, maintenant.
@rpc("authority", "call_remote", "reliable")
func _rpc_pass() -> void:
	var me := _me()
	var other := _other()
	if me == null or other == null:
		return
	var to := other.global_position - me.global_position
	me.model.rotation.y = atan2(to.x, to.z)  # se tourner vers l'hôte
	(me.get_node("Mains") as Hands).throw_now(0.1)
	Log.info("scenario", "Le client fait une passe à l'hôte")


## Client : écrire son rapport et partir.
@rpc("authority", "call_remote", "reliable")
func _rpc_report() -> void:
	var me := _me()
	var other := _other()
	if me != null and other != null:
		_report(me, other)
	get_tree().quit()


func _once(step: String) -> bool:
	if _done.has(step):
		return false
	_done[step] = true
	return true


func _step(step: String) -> bool:
	if _done.has(step) or _t < float(STEPS[step]):
		return false
	_done[step] = true
	return true


func _me() -> Player:
	for p in players.get_children():
		if p is Player and (p as Player).is_local():
			return p
	return null


func _other() -> Player:
	for p in players.get_children():
		if p is Player and not (p as Player).is_local():
			return p
	return null


func _report(me: Player, other: Player) -> void:
	var host_id := me.peer_id if multiplayer.is_server() else other.peer_id
	var client_id := other.peer_id if multiplayer.is_server() else me.peer_id
	for row: Array in [["J1", host_id], ["J2", client_id]]:
		var line := ""
		for c: String in Stats.COUNTERS:
			line += "%s=%d " % [c, stats.get_count(row[1], c)]
		Log.info("scenario", "STATS_%s %s" % [row[0], line.strip_edges()])
	var expected := {
		[client_id, "lancers"]: 1, [client_id, "passes"]: 1, [client_id, "chutes"]: 1,
		[host_id, "tampon_collegues"]: 1, [host_id, "bousculades"]: 1,
	}
	var ok := true
	for key: Array in expected:
		if stats.get_count(key[0], key[1]) != expected[key]:
			ok = false
			Log.warn("scenario", "%s du joueur %d : %d au lieu de %d" % [key[1], key[0], stats.get_count(key[0], key[1]), expected[key]])
	var marks := stamps.marks_on((players.get_node(str(client_id)) as Player).model)
	if marks < 1:
		ok = false
		Log.warn("scenario", "Le client devrait porter la marque du tampon")
	Log.info("scenario", "PARTIE OK" if ok else "PARTIE ÉCHEC")


func _capture(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	Log.info("scenario", "Capture : " + path)
