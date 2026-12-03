extends RefCounted
## Gestes, postes à deux et charges lourdes (ticket #207).

const GestScript := preload("res://scripts/ui/gestures.gd")
const LoadsScript := preload("res://scripts/world/heavy_loads.gd")
const SpotsScript := preload("res://scripts/world/quest_spots.gd")

var tree: SceneTree


func test_maintenir_relacher_dans_le_vert() -> String:
	var zone := [0.6, 0.8]
	if GestScript.hold_result(GestScript.hold_level(1.0, 2.0), zone) != "trop_tot":
		return "à mi-course : trop tôt"
	if GestScript.hold_result(GestScript.hold_level(1.4, 2.0), zone) != "reussi":
		return "à 70 % : réussi"
	return "" if GestScript.hold_result(GestScript.hold_level(1.9, 2.0), zone) == "trop_tard" else "à 95 % : trop tard"


func test_marteler_en_rythme() -> String:
	if not GestScript.on_beat(0.45, 0.9) or GestScript.on_beat(0.0, 0.9):
		return "le milieu du temps compte, le bord non"
	var a := GestScript.beat_cursor(0.3, 1.0)
	var b := GestScript.beat_cursor(1.7, 1.0)
	return "" if is_equal_approx(a, b) else "aller-retour du curseur"


func test_il_faut_etre_deux() -> String:
	var efforts := {1: 10.0, 2: 9.8}
	if SpotsScript.helpers_now(efforts, 10.1, 0.45) != 2:
		return "deux qui forcent ensemble"
	if SpotsScript.helpers_now(efforts, 10.4, 0.45) != 1:
		return "l'un s'est arrêté"
	return ""


func test_porter_a_deux() -> String:
	var c: Dictionary = LoadsScript.carried_between(Vector3(0, 0, 0), Vector3(2, 0, 0))
	if not (c["pos"] as Vector3).is_equal_approx(Vector3(1, LoadsScript.LIFT, 0)) or not is_equal_approx(float(c["yaw"]), 0.0):
		return "entre les porteurs, dans leur axe"
	var e: Array = LoadsScript.ends(Vector3(1, 0, 0), 0.0, "piano")
	var half := LoadsScript.length_of("piano") / 2.0
	if not (e[0] as Vector3).is_equal_approx(Vector3(1.0 - half, 0, 0)) or not (e[1] as Vector3).is_equal_approx(Vector3(1.0 + half, 0, 0)):
		return "les bouts : %s" % [e]
	# l'angle rend la position des bouts : les porteurs sont au bout
	var turned: Dictionary = LoadsScript.carried_between(Vector3(0, 0, 0), Vector3(0, 0, -2))
	var te: Array = LoadsScript.ends(turned["pos"], turned["yaw"], "table")
	return "" if Vector2(te[1].x, te[1].z).distance_to(Vector2(0, -1.0 - LoadsScript.length_of("table") / 2.0)) < 0.01 else "angle : %s" % [te]


func test_charges_et_gestes_des_quetes() -> String:
	var types := ["maintenir", "marteler", "alterner", "sequence"]
	var n_gestes := 0
	var n_deux := 0
	var n_charges := 0
	for f in DirAccess.get_files_at("res://data/quetes/"):
		var q: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/quetes/" + f))
		for st: Dictionary in q.get("etapes", []):
			for p: Dictionary in st.get("postes", []):
				if p.has("geste"):
					n_gestes += 1
					if not types.has(str(p["geste"].get("type", ""))):
						return "%s : geste inconnu" % p["id"]
					if not p.has("rate"):
						return "%s : il manque le texte du raté" % p["id"]
				if p.get("a_deux", false):
					n_deux += 1
			for c: Dictionary in st.get("charges", []):
				n_charges += 1
				if not LoadsScript.FORMS.has(str(c.get("forme", ""))):
					return "%s : forme inconnue" % c["id"]
				for k: String in ["depart", "destination", "evenement", "texte"]:
					if not c.has(k):
						return "%s : il manque « %s »" % [c["id"], k]
	if n_gestes < 10 or n_deux < 4 or n_charges < 1:
		return "trop peu : %d gestes, %d à deux, %d charges" % [n_gestes, n_deux, n_charges]
	return ""


func test_charges_ouvertes_et_livrees() -> String:
	var defs := {"q": {"etapes": [{"charges": [{"id": "a"}]}, {"charges": [{"id": "b"}]}]}}
	var now: Array = LoadsScript.open_loads(defs, ["q"], {"q": {"etape": 1}}, ["q:charge:a"])
	if now.size() != 2 or not now[0]["livree"] or now[1]["livree"]:
		return "a livrée (reste dans le décor), b à porter : %s" % [now]
	var before: Array = LoadsScript.open_loads(defs, ["q"], {"q": {"etape": 0}}, [])
	return "" if before.size() == 1 else "à l'étape 0, seulement a"


## Ticket #205 : l'habitant qu'on accompagne suit le joueur, sans le coller.
func test_un_habitant_suit() -> String:
	const Sch := preload("res://scripts/world/schedules.gd")
	var p := Sch.follow_step(Vector2.ZERO, Vector2(10, 0), 1.3, 2.0, 1.0)
	if not p.is_equal_approx(Vector2(2, 0)):
		return "il avance vers le joueur, à sa vitesse (%s)" % p
	var q := Sch.follow_step(Vector2(8, 0), Vector2(10, 0), 1.3, 2.0, 1.0)
	if not q.is_equal_approx(Vector2(8.7, 0)):
		return "il s'arrête à 1,3 m derrière (%s)" % q
	return "" if Sch.follow_step(Vector2(9, 0), Vector2(10, 0), 1.3, 2.0, 1.0) == Vector2(9, 0) else "assez près : il attend"


## L'essai du chapitre (#286) : le joueur virtuel joue chaque geste au clavier, selon ses règles, jusqu'à le réussir.
func test_le_joueur_virtuel_reussit_chaque_geste() -> String:
	var g: Gestures = GestScript.new()
	tree.root.add_child(g)
	var bot: Playtest = preload("res://scripts/core/playtest.gd").new()
	var defs := [{"type": "alterner", "coups": 12, "duree": 7.0}, {"type": "sequence", "touches": 4},
		{"type": "marteler", "coups": 3, "tempo": 0.5}, {"type": "maintenir", "duree": 1.0, "zone": [0.6, 0.85]}]
	var msg := ""
	for d: Dictionary in defs:
		var result := {"ok": false, "fini": false}
		g.start(d, "Essai", "", func(ok: bool) -> void:
			result["ok"] = ok
			result["fini"] = true)
		var waited := 0.0
		while not result["fini"] and waited < 8.0:
			var dt := 1.0 / 60.0
			bot._play_gesture(g, dt)
			await tree.process_frame
			waited += tree.root.get_process_delta_time()
		if not result["ok"]:
			msg = "geste « %s » : %s" % [d["type"], "raté" if result["fini"] else "pas fini en 8 s"]
			g.stop(false)
			break
	bot.free()
	g.free()
	return msg
