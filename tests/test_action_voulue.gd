extends RefCounted
## L'action voulue (ticket #382, docs/systemes/18-le-jeu-qui-comprend.md, partie 1 ; trois touches : ticket #402,
## 19-trois-touches.md) : ce que vit le joueur. Au plus une pastille dans le monde, celle de ce qu'il veut (ou devrait)
## faire ; une action par touche ; la pastille ne saute pas d'une cible à l'autre à chaque pas.

const IA := preload("res://scripts/interaction/interactions.gd")
const ActionScript := preload("res://scripts/interaction/interaction_action.gd")
const UI := preload("res://scripts/ui/interface.gd")

var tree: SceneTree


func _at(x: float, z: float) -> Node3D:
	var n := Node3D.new()
	tree.root.add_child(n)
	n.global_position = Vector3(x, 0, z)
	return n


func _a(id: String, key: String, prio: int, who: Node3D = null) -> InteractionAction:
	var a: InteractionAction = ActionScript.make(id, id, key, prio, "pop", Callable())
	a.target = who
	return a


func _ids(actions: Array) -> Array[String]:
	var out: Array[String] = []
	for a: InteractionAction in actions:
		out.append(a.id)
	return out


func _ctx(from := Vector3.ZERO, forward := Vector3(0, 0, 1), mission: Array[Vector3] = [], suite := "") -> Dictionary:
	return {"from": from, "forward": forward, "mission": mission, "suite": suite}


## Ce que montre le jeu : {voulue (id ou ""), liste (ids, dans l'ordre affiché)}.
func _shown(c: Array[InteractionAction], ctx: Dictionary, previous := "") -> Dictionary:
	var f: Dictionary = IA.intent(c, ctx, previous)
	var order: Array[InteractionAction] = []
	order.assign(f["ordre"])
	var shown: Dictionary = IA.per_key(order, f["voulue"], ctx)
	var wanted: InteractionAction = shown["voulue"]
	var rest: Array[String] = []
	for a: InteractionAction in shown["actions"]:
		if a != wanted:
			rest.append(a.id)
	return {"voulue": wanted.id if wanted != null else "", "liste": rest, "cle": f["cle"], "cible": f["cible"]}


## Devant un habitant qui attend le projet, la feuille en main : la pastille « Donner » sur lui, sur Faire ; Poser et
## Lancer sur leurs touches ; lire (ce qu'on tient) ne prend pas Faire quand quelqu'un est devant.
func test_devant_un_habitant_la_feuille_en_main() -> String:
	var gerard := _at(0, 1.0)
	var c: Array[InteractionAction] = [_a("donner", "interact", 70, gerard), _a("lire", "interact", 10),
		_a("poser", "drop", 20), _a("viser", "throw", 20)]
	var s := _shown(c, _ctx())
	var cible: Variant = s["cible"]
	gerard.free()
	if s["voulue"] != "donner":
		return "la pastille devrait être « Donner » : %s" % str(s)
	if s["liste"] != ["poser", "viser"]:
		return "à côté : Poser et Lancer seulement : %s" % str(s["liste"])
	return "" if cible == gerard else "le chevron devrait aller sur Gérard"


## Un habitant seulement à portée, sur le côté (2 m) : pas de pastille ; Faire lit la feuille qu'on tient (rien n'est
## devant), sinon lui parle.
func test_a_portee_sur_le_cote_pas_de_pastille() -> String:
	var monique := _at(2.0, 0.3)
	var c: Array[InteractionAction] = [_a("parler", "interact", 60, monique), _a("lire", "interact", 10), _a("poser", "drop", 20)]
	var s := _shown(c, _ctx())
	var alone := _shown([_a("parler", "interact", 60, monique)] as Array[InteractionAction], _ctx())
	monique.free()
	if s["voulue"] != "":
		return "pas de pastille pour un habitant sur le côté : %s" % str(s)
	if not (s["liste"] as Array).has("lire"):
		return "rien devant : Faire lit la feuille : %s" % str(s)
	return "" if (alone["liste"] as Array).has("parler") else "sans feuille, Faire lui parle : %s" % str(alone)


## Ce que demande la mission l'emporte : Gérard (pas encore pour le projet) à 1,8 m l'emporte sur Nadia, juste devant,
## qui l'est déjà.
func test_la_mission_l_emporte() -> String:
	var nadia := _at(0, 1.0)
	var gerard := _at(1.6, 0.8)
	var talk_g := _a("parler", "interact", 60, gerard)
	var c: Array[InteractionAction] = [_a("parler", "interact", 60, nadia), talk_g]
	var mission: Array[Vector3] = [Vector3(1.6, 0, 0.8)]
	var f: Dictionary = IA.intent(c, _ctx(Vector3.ZERO, Vector3(0, 0, 1), mission))
	nadia.free()
	gerard.free()
	return "" if f["voulue"] == talk_g else "la pastille va à celui que demande la mission"


## Assis, « Se lever » est voulu et garde Faire, même quand une chaise voisine ou un habitant sont devant.
func test_assis_se_lever_garde_faire() -> String:
	var nadia := _at(0, 0.8)
	var c: Array[InteractionAction] = [_a("parler", "interact", 60, nadia), _a("se_lever", "interact", 100)]
	var s := _shown(c, _ctx())
	nadia.free()
	return "" if s["voulue"] == "se_lever" else "assis, « Se lever » est voulu : %s" % str(s)


## En longeant la place devant cinq habitants, la pastille change au plus une fois par seconde, et ne revient jamais
## sur celui d'avant (pas de va-et-vient).
func test_la_pastille_ne_saute_pas() -> String:
	var people: Array[Node3D] = []
	for i in 5:
		people.append(_at(1.5 * i, 1.0))
	var previous := ""
	var changes: Array[float] = []
	var seen: Array[String] = []
	var out := ""
	var t := 0.0
	var dt := 1.0 / 30.0
	while t < 5.5 and out == "":
		var from := Vector3(-0.5 + 1.4 * t, 0, 0)  # (on marche à 1,4 m/s en regardant devant soi, un peu vers eux)
		var c: Array[InteractionAction] = []
		for p in people:
			if Vector2(p.global_position.x - from.x, p.global_position.z - from.z).length() < 2.2:
				c.append(_a("parler", "interact", 60, p))
		var f: Dictionary = IA.intent(c, _ctx(from, Vector3(1, 0, 0.6).normalized()), previous)
		var key := str(f["cle"])
		if key != previous:
			if key != "" and seen.has(key):
				out = "la pastille revient sur %s (va-et-vient)" % key
			if not changes.is_empty() and t - changes.back() < 0.5 and key != "":
				out = "la pastille change deux fois en %.2f s" % (t - changes.back())
			changes.append(t)
			if previous != "":
				seen.append(previous)
			previous = key
		t += dt
	var wanted_changes := changes.size()
	for p in people:
		p.free()
	if out != "":
		return out
	return "" if wanted_changes / 5.5 <= 2.0 else "%d changements en 5,5 s" % wanted_changes


## Debout sur le rouleau, un cône à ses pieds déjà voulu : « Conduire le rouleau » garde Faire (PR #371 : bloqué
## 600 s à l'étape « enrobe »). Contre la pelleteuse, même chose.
func test_l_engin_garde_sa_touche() -> String:
	var roller := _at(0, 0)
	var cone := _at(0, 0.6)
	var drive := _a("poste:monter:rouleau", "interact", 80)
	drive.anchor = roller
	drive.radius = 1.3
	var take := _a("prendre", "interact", 65, cone)
	var c: Array[InteractionAction] = [drive, take]
	var prev: String = IA.want_key(take)
	var s := _shown(c, _ctx(), prev)
	roller.free()
	cone.free()
	return "" if drive.key == "interact" else "« Conduire » a perdu Faire : %s" % str(s)


## La cible d'avant a disparu (une feuille froissée, un habitant rentré) : pas d'erreur, une nouvelle pastille.
func test_la_cible_d_avant_a_disparu() -> String:
	var gone := _at(0, 0.8)
	var prev: String = IA.want_key(_a("prendre", "interact", 65, gone))
	gone.free()
	var other := _at(0.2, 0.7)
	var c: Array[InteractionAction] = [_a("prendre", "interact", 65, other)]
	var s := _shown(c, _ctx(), prev)
	other.free()
	return "" if s["voulue"] == "prendre" else "la nouvelle chose devant soi n'a pas la pastille : %s" % str(s)
