extends RefCounted
## Le joueur virtuel passe les portes (ticket #326) : de la place du village jusqu'à une place à la table du conseil,
## dans la mairie, sans tourner devant la porte (essais du 04/12 : plus de 60 s devant l'entrée).

const VillageScript := preload("res://scripts/world/village.gd")
const PlaytestScript := preload("res://scripts/core/playtest.gd")

var tree: SceneTree


## Marche jusqu'à `to` avec la marche du joueur virtuel ; renvoie le temps mis (INF s'il n'arrive pas en `limit` s).
func _walk_time(from: Vector3, to: Vector3, limit: float) -> Array:
	var v: Node3D = VillageScript.new()
	tree.root.add_child(v)
	var players := Node3D.new()
	tree.root.add_child(players)
	var p := Player.new()
	p.name = "1"
	p.peer_id = 1
	players.add_child(p)
	p.global_position = from + Vector3(0, 0.1, 0)
	var bot: Node = PlaytestScript.new()
	bot.player = p
	bot._finished = true  # (on ne fait que marcher)
	tree.root.add_child(bot)
	for _i in 3:
		await tree.physics_frame
	var t := 0.0
	var dt := 1.0 / float(Engine.physics_ticks_per_second)
	var decide := 0.0
	var arrived := INF
	while t < limit:
		decide += dt
		if decide >= PlaytestScript.DECIDE_EVERY:
			decide = 0.0
			bot._t = t
			bot._walk(to)
		await tree.physics_frame
		t += dt
		if Vector2(p.global_position.x - to.x, p.global_position.z - to.z).length() < 0.4:
			arrived = t
			break
	var stuck: int = bot._stuck_events
	var at := p.global_position
	bot.free()
	players.free()
	v.free()
	return [arrived, stuck, at]


func test_de_la_place_a_la_table_du_conseil() -> String:
	var r: Array = await _walk_time(Vector3(0, 0, 1.0), Vector3(-1.6, 0, -6.0), 30.0)
	if float(r[0]) == INF:
		return "pas arrivé en 30 s (bloqué %d fois, fini en %s)" % [r[1], r[2]]
	return "" if int(r[1]) == 0 else "arrivé en %.1f s mais bloqué %d fois" % [r[0], r[1]]



## Les places d'où le joueur virtuel parle aux conseillers ou pose le projet (relevées dans les essais du 04/12) :
## il y arrive de la place, d'un côté ou de l'autre de la porte, sans se bloquer.
func test_les_places_des_essais() -> String:
	for c: Array in [[Vector3(-2.8, 0, -3.5), Vector3(-2.5, 0, -5.9)], [Vector3(1.0, 0, -2.9), Vector3(-2.4, 0, -5.9)],
			[Vector3(-1.3, 0, -2.3), Vector3(-2.1, 0, -6.0)], [Vector3(2.3, 0, -3.6), Vector3(-2.7, 0, -6.0)],
			[Vector3(6.0, 0, 1.7), Vector3(-2.4, 0, -5.4)]]:
		var r: Array = await _walk_time(c[0], c[1], 20.0)
		if float(r[0]) == INF or int(r[1]) > 0:
			return "de %s à %s : %s s, bloqué %d fois" % [c[0], c[1], r[0], r[1]]
	return ""


## Une cible dans une salle pleine (Gérard, assis au fond de la table) : le chemin arrive d'où on la voit, jamais
## derrière le mur de la mairie (il poussait contre la façade, essai du 04/12) ; vide s'il n'y en a pas.
func test_le_chemin_n_arrive_pas_derriere_un_mur() -> String:
	var v: Node3D = VillageScript.new()
	tree.root.add_child(v)
	for _i in 3:
		await tree.physics_frame
	var nav: NavGrid = NavGrid.build(v)
	var space := v.get_world_3d().direct_space_state
	var to := Vector3(-3.0, 0, -7.8)
	var sees := func(p: Vector3) -> bool: return Hands.sight_clear(space, p, to)
	var path := nav.path(Vector3(-4.1, 0, -3.5), to, false, sees)
	var msg := ""
	if not path.is_empty() and not sees.call(path.back()):
		msg = "le chemin finit en %s, d'où l'on ne voit pas la cible" % path.back()
	if msg == "" and not path.is_empty() and path.back().x < VillageScript.MAIRIE_MIN.x:
		msg = "le chemin finit dehors, derrière le mur (%s)" % path.back()
	v.free()
	return msg
