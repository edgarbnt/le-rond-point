extends RefCounted
## Lumière selon l'heure, couleurs selon la saison (data/ambiances.json).

const AmbianceScript := preload("res://scripts/world/ambiance.gd")
const VillageScript := preload("res://scripts/world/village.gd")
const COLOR_FIELDS := ["ciel_haut", "ciel_horizon", "sol", "feuillage"]
const FIELDS := ["id", "nom", "saison", "date", "accent", "arbres_nus", "couvert", "pluie"]

var tree: SceneTree


func test_toutes_les_saisons_se_chargent() -> String:
	var d: Dictionary = AmbianceScript.load_data()
	var seasons: Array = d.get("saisons", [])
	if seasons.size() != 7:
		return "7 ambiances attendues (planche), %d trouvées" % seasons.size()
	for s: Dictionary in seasons:
		for f: String in FIELDS + COLOR_FIELDS:
			if not s.has(f):
				return "%s : champ « %s » manquant" % [s.get("id", "?"), f]
		for f: String in COLOR_FIELDS:
			if not Color.html_is_valid(str(s[f])):
				return "%s : couleur « %s » invalide" % [s["id"], f]
		if s["accent"] != null and not Color.html_is_valid(str(s["accent"])):
			return "%s : accent invalide" % s["id"]
	var ids := seasons.map(func(s: Dictionary) -> String: return s["id"])
	return "" if ids.has(d.get("saison_par_defaut")) else "saison par défaut inconnue"


func test_moments_dans_l_ordre() -> String:
	var moments: Array = AmbianceScript.load_data().get("moments", [])
	var ids := moments.map(func(m: Dictionary) -> String: return str(m["id"]))
	for want: String in ["nuit", "aube", "matin", "midi", "fin_apres_midi", "crepuscule"]:  # ticket #199 : 24 h
		if not ids.has(want):
			return "moment « %s » attendu" % want
	for i in moments.size() - 1:
		if float(moments[i]["heure"]) >= float(moments[i + 1]["heure"]):
			return "moments pas dans l'ordre des heures"
	return ""


func test_lecture_de_l_heure() -> String:
	var cases := {"16:45": 16.75, "8h30": 8.5, "12": 12.0, "9.25": 9.25, "midi": -1.0}
	for text: String in cases:
		if not is_equal_approx(AmbianceScript.parse_hour(text), cases[text]):
			return "« %s » lu %s" % [text, AmbianceScript.parse_hour(text)]
	return "" if AmbianceScript.format_hour(16.75) == "16h45" else "format de l'heure"


func test_soleil_haut_a_midi() -> String:
	var morning: float = AmbianceScript.sun_elevation(8.5)
	var noon: float = AmbianceScript.sun_elevation(12.5)
	var evening: float = AmbianceScript.sun_elevation(16.75)
	if not (noon > morning + 15.0 and noon > evening + 15.0 and morning > 5.0 and evening > 5.0):
		return "hauteurs du soleil : %.0f / %.0f / %.0f" % [morning, noon, evening]
	var east: float = AmbianceScript.sun_azimuth(8.5)
	return "" if east > AmbianceScript.sun_azimuth(16.75) else "le soleil doit aller de l'est vers l'ouest"


func test_trouver_par_identifiant_ou_saison() -> String:
	var a: Node = AmbianceScript.new()
	var by_id: Dictionary = a.find_season("travaux")
	var by_name: Dictionary = a.find_season("automne")
	var unknown: Dictionary = a.find_season("mousson")
	a.free()
	return "" if by_id.get("id") == "travaux" and by_name.get("id") == "travaux" and unknown.is_empty() else "recherche de saison"


func test_l_heure_passe_en_douceur() -> String:
	var a: Node = AmbianceScript.new()
	tree.root.add_child(a)
	a.set_hour(8.5, false)
	a.set_hour(16.75)
	var light_before: Vector3 = a.sun.rotation_degrees
	a._process(0.1)
	var moved: float = a.hour - 8.5
	var light_after: Vector3 = a.sun.rotation_degrees
	for i in 200:
		a._process(0.1)
	var arrived: bool = is_equal_approx(a.hour, 16.75)
	a.free()
	if moved <= 0.0:
		return "l'heure n'avance pas"
	if moved > AmbianceScript.HOURS_PER_SECOND * 0.1 + 0.001:
		return "saut de %.2f h en 0,1 s" % moved
	if light_before == light_after:
		return "le soleil ne bouge pas avec l'heure"
	return "" if arrived else "l'heure n'arrive pas à la cible"


func test_teinte_chaude_le_soir() -> String:
	var a: Node = AmbianceScript.new()
	var noon: Color = a.moment_tint(12.5)
	var evening: Color = a.moment_tint(16.75)
	a.free()
	return "" if noon.is_equal_approx(Color.WHITE) and evening.r > evening.b + 0.1 else "teintes : %s / %s" % [noon, evening]


func test_novembre_arbres_nus() -> String:
	var v: Node3D = VillageScript.new()
	tree.root.add_child(v)
	var a: Node = AmbianceScript.new()
	tree.root.add_child(a)
	a.set_season("reception")
	var leaves := tree.get_nodes_in_group(AmbianceScript.GROUP_LEAVES)
	var branches := tree.get_nodes_in_group(AmbianceScript.GROUP_BRANCHES)
	var bare := leaves.size() > 0 and branches.size() > 0 and leaves.all(func(n: Node3D) -> bool: return not n.visible) \
		and branches.all(func(n: Node3D) -> bool: return n.visible)
	a.set_season("travaux")
	var autumn := Painted.foliage(Color(a.season["feuillage"]))  # le feuillage au vent (ticket #251), couleur des données
	var orange := leaves.any(func(n: MeshInstance3D) -> bool: return n.visible and n.material_override == autumn)
	var warm: bool = Color(a.season["feuillage"]).r > Color(a.season["feuillage"]).g
	a.free()
	v.free()
	if not warm:
		return "le feuillage d'automne doit être roux"
	if not bare:
		return "en novembre, les arbres doivent être nus"
	return "" if orange else "en automne, le feuillage doit prendre la couleur de la saison"


## Ticket #199 : le jour et la nuit s'enchaînent sans saut, la nuit n'est jamais noire.
func test_cycle_de_24_heures() -> String:
	if AmbianceScript.daylight(12.0) < 0.99 or AmbianceScript.daylight(2.0) > 0.01 or AmbianceScript.daylight(23.0) > 0.01:
		return "midi : jour ; 2h et 23h : nuit"
	if not AmbianceScript.is_night(23.0) or AmbianceScript.is_night(12.0) or AmbianceScript.is_night(19.0):
		return "is_night faux"
	var a: Node = AmbianceScript.new()
	var prev: float = a.moment_clarity(0.0)
	for k in 24 * 12:  # tous les 5 minutes : pas d'à-coup de clarté
		var c: float = a.moment_clarity(k / 12.0)
		if absf(c - prev) > 0.05:
			a.free()
			return "à-coup de clarté à %.2fh" % (k / 12.0)
		if c < 0.35:
			a.free()
			return "trop sombre à %.2fh (%.2f)" % [k / 12.0, c]
		prev = c
	var wrap: bool = (a.moment_tint(23.99) as Color).is_equal_approx(a.moment_tint(0.0)) or \
		(a.moment_tint(23.99) as Color).r - (a.moment_tint(0.0) as Color).r < 0.01
	a.free()
	return "" if wrap else "la teinte saute à minuit"
