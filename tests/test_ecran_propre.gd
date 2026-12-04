extends RefCounted
## Écran propre (ticket #260, docs/systemes/03-interface.md) : partie neuve sans tuto fait = rien à l'écran ; un
## élément débloqué n'apparaît que quand il sert (l'ordre de mission tant qu'on maintient A, ticket #334 ; la fiche
## quelques secondes après un changement).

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
	var one: Array[String] = ["Glisser le projet"]
	ui.post_it.set_objectives(one)
	if ui.wants("mission"):
		msg = "l'ordre de mission reste en poche tant qu'on ne maintient pas A"
	Input.action_press("mission")
	if msg == "" and not ui.wants("mission"):
		msg = "A maintenue : l'ordre de mission vient en main"
	if msg == "" and ui.wants("fiche"):
		msg = "budget et popularité ne restent pas affichés en permanence"
	ui.flash("fiche")
	if msg == "" and not ui.wants("fiche"):
		msg = "la fiche se montre quand le budget change"
	ui._update_hud(UI.FLASH_TIME + 0.5)
	if msg == "" and ui.wants("fiche"):
		msg = "puis se range quelques secondes après"
	ui.hud_hidden = true
	if msg == "" and ui.wants("mission"):
		msg = "pendant une cinématique, rien"
	Input.action_release("mission")
	ui.free()
	return msg
