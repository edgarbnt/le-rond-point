extends RefCounted
## Le banc de mesure des performances et les réglages qu'il a fait naître (ticket #319, docs/systemes/05-image.md).

const BenchScript := preload("res://scripts/core/bench.gd")
const QualityScript := preload("res://scripts/core/quality.gd")
const CountrysideScript := preload("res://scripts/world/countryside.gd")

var tree: SceneTree


func test_le_banc_lit_les_niveaux_demandes() -> String:
	if BenchScript.parse_levels("bas,haut") != ["bas", "haut"]:
		return "« bas,haut » : %s" % [BenchScript.parse_levels("bas,haut")]
	if BenchScript.parse_levels("") != ["bas", "moyen", "haut"]:
		return "sans précision : les trois niveaux"
	if BenchScript.parse_levels("ultra,bas,bas") != ["bas"]:
		return "un niveau inconnu est ignoré, un doublon aussi"
	return ""


func test_le_1_pourcent_lent_et_le_verdict() -> String:
	var frames := PackedFloat32Array()
	for i in 99:
		frames.append(10.0)
	frames.append(40.0)  # une saccade
	if not is_equal_approx(BenchScript.slow_percentile(frames), 40.0):
		return "le 1 %% lent doit voir la saccade (%.1f)" % BenchScript.slow_percentile(frames)
	if BenchScript.verdict("haut", 15.0, 20.0) != "tenu":
		return "60 i/s tenus en haut"
	if BenchScript.verdict("haut", 20.0, 22.0) != "trop lent":
		return "50 i/s en haut : trop lent"
	if BenchScript.verdict("bas", 25.0, 80.0) != "saccades":
		return "bas, moyenne tenue mais 1 % lent à 80 ms : saccades"
	return ""


func test_le_bas_allege_les_modeles_et_les_ombres() -> String:
	var low: Dictionary = QualityScript.PRESETS["bas"]
	var high: Dictionary = QualityScript.PRESETS["haut"]
	for k in ["lod", "shadow_distance"]:
		for lv: String in QualityScript.LEVELS:
			if not (QualityScript.PRESETS[lv] as Dictionary).has(k):
				return "le niveau « %s » doit régler « %s »" % [lv, k]
	if float(low["lod"]) <= float(high["lod"]):
		return "en bas, les modèles simplifiés viennent plus tôt"
	if float(low["shadow_distance"]) >= float(high["shadow_distance"]):
		return "en bas, les ombres du soleil portent moins loin"
	return ""


func test_la_campagne_ne_projette_pas_d_ombre() -> String:
	var c: Node3D = CountrysideScript.new()
	tree.root.add_child(c)
	await tree.process_frame
	var msg := ""
	var n := 0
	for g: Node in c.find_children("*", "GeometryInstance3D", true, false):
		n += 1
		if (g as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			msg = "« %s » projette une ombre : loin du village, elle ne se voit pas et coûte une passe par découpe" % g.name
			break
	if msg == "" and n < 5:
		msg = "la campagne devrait avoir des haies, des peupliers, des fermes (%d)" % n
	c.queue_free()
	await tree.process_frame
	return msg
