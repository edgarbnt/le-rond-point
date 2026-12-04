extends RefCounted
## Le carrefour vivant (ticket #287) : ce que voit le joueur depuis la place, selon l'heure et le chantier.

const CarScript := preload("res://scripts/world/crossroads_traffic.gd")

var tree: SceneTree


func _on_vc3_north(p: Dictionary) -> bool:
	var pos: Vector3 = p["pos"]
	return absf(pos.x - 7.0) < 2.0 and pos.z < 0.5


func test_l_etat_suit_le_chantier() -> String:
	var got := [CarScript.mode_of(false, false), CarScript.mode_of(true, false), CarScript.mode_of(true, true)]
	return "" if got == ["file", "deviation", "fluide"] else str(got)


## À 8 h avant le projet : une vraie file, visible depuis la place (sur la VC 3, au nord du STOP, à portée de vue).
func test_file_visible_a_8_h() -> String:
	var n8 := CarScript.queue_length(8.0)
	var n13 := CarScript.queue_length(13.0)
	if n8 < 6 or n13 > 3 or CarScript.queue_length(3.0) != 0:
		return "longueurs : 8 h %d, 13 h %d, 3 h %d" % [n8, n13, CarScript.queue_length(3.0)]
	for k in 20:  # à tout moment du cycle
		var t := 8.0 * 100.0 + k * 0.37
		var waiting := 0
		for p: Dictionary in CarScript.poses(t, 8.0, "file"):
			if _on_vc3_north(p) and (p["pos"] as Vector3).z > -27.0:  # dans le village (rayon 26 m)
				waiting += 1
		if waiting < n8 - 2:  # (pendant qu'une passe le STOP, la suivante n'est pas encore au bout)
			return "à t = %.1f s, %d voitures en vue (file de %d)" % [t, waiting, n8]
	return ""


## Les voitures de la file ne se chevauchent jamais, et la file avance sans sauter (une voiture garde sa couleur).
func test_la_file_avance_sans_chevauchement() -> String:
	var last := {}
	for k in 120:
		var t := 1000.0 + k * 0.1
		var ps: Array = CarScript.poses(t, 8.0, "file")
		for i in ps.size():
			for j in range(i + 1, ps.size()):
				var a: Vector3 = ps[i]["pos"]
				var b: Vector3 = ps[j]["pos"]
				if absf(a.x - b.x) < 1.2 and absf(a.z - b.z) < CarScript.CAR_HALF.y * 2.0 - 0.05:
					return "à t = %.1f s : les voitures %d et %d se chevauchent" % [t, ps[i]["voiture"], ps[j]["voiture"]]
		for p: Dictionary in ps:
			var id: int = p["voiture"]
			var pos: Vector3 = p["pos"]
			if last.has(id) and (last[id] as Vector3).distance_to(pos) > 1.6:
				return "à t = %.1f s : la voiture %d saute de %.1f m" % [t, id, (last[id] as Vector3).distance_to(pos)]
			last[id] = pos
	return ""


## Pendant le chantier : personne ne passe la barrière, chacun fait demi-tour.
func test_deviation_personne_ne_passe() -> String:
	for k in 200:
		var t := 500.0 + k * 0.1
		for p: Dictionary in CarScript.poses(t, 10.0, "deviation"):
			var pos: Vector3 = p["pos"]
			if pos.z + CarScript.CAR_HALF.y > CarScript.BARRIER_Z:  # l'avant de la voiture
				return "à t = %.1f s, une voiture passe la barrière (z = %.1f)" % [t, pos.z]
	return ""


## Après l'inauguration : plus aucune file au nord du carrefour ; les voitures restent sur l'anneau.
func test_plus_de_file_apres_l_inauguration() -> String:
	for k in 100:
		var t := 8.0 * 100.0 + k * 0.29
		for p: Dictionary in CarScript.poses(t, 8.0, "fluide"):
			var pos: Vector3 = p["pos"]
			var r := Vector2(pos.x - 7.0, pos.z - 3.0).length()
			if absf(r - CarScript.RING_R) > 0.01:
				return "une voiture hors de l'anneau (rayon %.2f)" % r
	return ""


## Ça klaxonne aux heures de pointe, pas en continu ; le même moment sur tous les ordinateurs (pur).
func test_les_klaxons() -> String:
	var shouts := 0
	for n in 30:
		var ev: Dictionary = CarScript.event_of(n * CarScript.CYCLE + 0.1, 8.0, "file")
		if not ev.is_empty():
			shouts += 1
	if shouts < 5 or shouts > 20:
		return "%d coups de klaxon sur 30 voitures" % shouts
	var a: Dictionary = CarScript.event_of(123.4, 8.0, "file")
	return "" if a == CarScript.event_of(123.4, 8.0, "file") else "le même instant doit donner le même moment"


## Le nœud se construit et montre la file (sans état de partie, il ne fait rien ; avec, il place les voitures).
func test_le_noeud_montre_la_file() -> String:
	var state: Node = preload("res://scripts/core/game_state.gd").new()
	tree.root.add_child(state)
	state.hour = 8.0
	var c: Node3D = CarScript.new()
	tree.root.add_child(c)
	await tree.process_frame
	await tree.process_frame
	var shown := 0
	for car: Node3D in c.cars:
		if car.visible:
			shown += 1
	c.free()
	state.free()
	return "" if shown >= 5 else "%d voitures visibles à 8 h" % shown
