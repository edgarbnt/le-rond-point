extends RefCounted
## La mairie à beffroi et la Grand-Place (ticket #317, scripts/world/grand_place.gd, scripts/world/pigeons.gd) : ce
## que voit le joueur.

const GP := preload("res://scripts/world/grand_place.gd")
const Pg := preload("res://scripts/world/pigeons.gd")

var tree: SceneTree


## La mairie a son beffroi : il domine la place (plus haut que le clocher de l'église), avec son horloge.
func test_la_mairie_a_son_beffroi() -> String:
	var roof := Models.instance("mairie_toit")
	var tower := roof.find_child("beffroi", true, false) as MeshInstance3D
	var msg := ""
	if tower == null:
		msg = "pas de beffroi sur le toit de la mairie"
	else:
		var top := tower.get_aabb().end.y
		if top < 10.0:
			msg = "le beffroi culmine à %.1f m : il ne domine pas la place" % top
	roof.free()
	return msg


## Les fanions passent au-dessus des têtes : au plus bas, plus haut qu'un personnage qui porte quelque chose.
func test_on_passe_sous_les_fanions() -> String:
	for g: Array in GP.GARLANDS:
		var low := GP.lowest(g[0], g[1], g[2])
		if low < GP.MIN_HEIGHT or low < Proportions.CHARACTER_HEIGHT + 0.3:
			return "une guirlande descend à %.2f m" % low
	return ""


func _pigeons(passer: Array) -> Pigeons:
	var p: Pigeons = Pg.new()
	p.scarers = func() -> Array: return passer
	tree.root.add_child(p)
	p.set_process(false)  # (le test avance le temps lui-même)
	return p


## Un passant approche : le pigeon s'envole, ses voisins avec lui (une volée), et ils montent se percher.
func test_les_pigeons_s_envolent() -> String:
	var passer: Array = []
	var p := _pigeons(passer)
	var msg := ""
	if p.flying() != 0:
		msg = "des pigeons volent déjà au départ"
	var first: Dictionary = p.birds[0]
	var node := first["node"] as Node3D
	var start := node.position
	for b: Dictionary in p.birds:  # une petite volée autour du premier
		if b != first:
			(b["node"] as Node3D).position = start + Vector3(0.5, 0, 0.3)
			break
	passer.append(start + Vector3(0.6, 0, 0))
	var high := 0.0
	for i in 60:
		p.step(1.0 / 30.0)
		high = maxf(high, node.position.y)
	if msg == "" and p.flying() < 2:
		msg = "%d pigeon(s) en l'air : pas de volée" % p.flying()
	if msg == "" and high < start.y + 0.8:
		msg = "le pigeon ne prend pas son envol (%.2f m)" % high
	p.free()
	return msg


## Une fois le passant parti, ils redescendent tous sur les pavés, loin de lui, hors des obstacles.
func test_les_pigeons_reviennent() -> String:
	var passer: Array = [Vector3(0, 0, -1)]
	var p := _pigeons(passer)
	for b: Dictionary in p.birds:
		(b["node"] as Node3D).position = Vector3(0.3, Pg.GROUND_Y, -1.2)
	for i in 60:
		p.step(1.0 / 30.0)
	passer.clear()
	passer.append(Vector3(-4.0, 0, 0.6))  # il s'éloigne, au bord de la place
	for i in 40 * 30:
		p.step(1.0 / 30.0)
	var msg := ""
	if p.flying() != 0:
		msg = "%d pigeon(s) encore en l'air après 40 s" % p.flying()
	for b: Dictionary in p.birds:
		var at := (b["node"] as Node3D).position
		if msg == "" and absf(at.y - Pg.GROUND_Y) > 0.01:
			msg = "un pigeon « au sol » flotte (%.2f m)" % at.y
		if msg == "" and p._blocked(at):
			msg = "un pigeon s'est posé dans un obstacle (%s)" % str(at)
	p.free()
	return msg


## Les affiches drôles : un titre et un texte chacune, pas plus que de feuilles sur les deux panneaux.
func test_les_affiches() -> String:
	var d := GP.data()
	var posters: Array = d.get("panneaux", [])
	if posters.is_empty() or posters.size() > GP.SHEETS.size() * 2:
		return "%d affiches pour %d feuilles" % [posters.size(), GP.SHEETS.size() * 2]
	for t: Array in posters:
		if t.size() != 2 or str(t[0]).strip_edges() == "" or str(t[1]).strip_edges() == "":
			return "une affiche sans titre ou sans texte : %s" % str(t)
	if str((d.get("chevalet", {}) as Dictionary).get("texte", "")) == "":
		return "l'ardoise de l'estaminet est vide"
	return ""
