extends RefCounted
## Écran propre (ticket #260, docs/systemes/03-interface.md) : partie neuve sans tuto fait = rien à l'écran ; un
## élément débloqué n'apparaît que quand il sert (l'éphéméride et la fiche quelques secondes après un changement).

const UI := preload("res://scripts/ui/interface.gd")

var tree: SceneTree


func test_partie_neuve_ecran_vide() -> String:
	UI.reset_unlocked(false)
	var ui: CanvasLayer = UI.new()
	tree.root.add_child(ui)
	var one: Array[String] = ["Glisser le projet dans les boîtes aux lettres"]
	ui.post_it.set_objectives(one)
	var shown := []
	for id: String in UI.HUD_IDS:
		if ui.wants(id):
			shown.append(id)
	ui.free()
	UI.reset_unlocked(true)
	return "" if shown.is_empty() else "partie neuve : rien ne doit être affiché (vu : %s)" % shown


func test_un_element_debloque_ne_se_montre_que_quand_il_sert() -> String:
	UI.reset_unlocked(true)
	var ui: CanvasLayer = UI.new()
	tree.root.add_child(ui)
	var msg := ""
	if ui.wants("pense_bete"):
		msg = "le pense-bête vide ne s'affiche pas"
	var one: Array[String] = ["Glisser le projet"]
	ui.post_it.set_objectives(one)
	if msg == "" and not ui.wants("pense_bete"):
		msg = "le pense-bête s'affiche quand il y a une mission"
	if msg == "" and (ui.wants("fiche") or ui.wants("ephemeride")):
		msg = "budget, popularité et date ne restent pas affichés en permanence"
	ui.flash("fiche")
	if msg == "" and not ui.wants("fiche"):
		msg = "la fiche se montre quand le budget change"
	ui._update_hud(UI.FLASH_TIME + 0.5)
	if msg == "" and ui.wants("fiche"):
		msg = "puis se range quelques secondes après"
	ui.hud_hidden = true
	if msg == "" and ui.wants("pense_bete"):
		msg = "pendant une cinématique, rien"
	ui.free()
	return msg
