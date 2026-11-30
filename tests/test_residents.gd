extends RefCounted
## Les habitants en données (ticket #123).

const ResidentsScript := preload("res://scripts/world/residents.gd")
const VillageScript := preload("res://scripts/world/village.gd")

var tree: SceneTree


func test_identifiants_uniques() -> String:
	var ids := {}
	var npcs := {}
	for h: Dictionary in ResidentsScript.all():
		for k: String in ["id", "nom", "pnj", "metier", "apparence", "lieu"]:
			if not h.has(k):
				return "%s : il manque « %s »" % [h.get("id", "?"), k]
		if ids.has(h["id"]) or npcs.has(h["pnj"]):
			return "en double : %s" % h["id"]
		ids[h["id"]] = true
		npcs[h["pnj"]] = true
	return "" if ids.size() >= 10 else "seulement %d habitants" % ids.size()


func test_relations_reciproques() -> String:
	for h: Dictionary in ResidentsScript.all():
		for other: String in h.get("relations", {}):
			var kind := str(h["relations"][other])
			if not ResidentsScript.RELATION_KINDS.has(kind):
				return "%s → %s : relation inconnue « %s »" % [h["id"], other, kind]
			if ResidentsScript.relation(other, h["id"]) != kind:
				return "%s → %s (%s) n'est pas réciproque" % [h["id"], other, kind]
	return ""


func test_les_conseillers_sont_des_habitants() -> String:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/conseillers.json"))
	for c: Dictionary in d["conseillers"]:
		if ResidentsScript.by_npc(c["pnj"]).is_empty():
			return "%s (%s) n'est pas dans data/habitants.json" % [c["nom"], c["pnj"]]
	return ""


func test_le_village_fait_apparaitre_les_habitants() -> String:
	var v: Node3D = VillageScript.new()
	tree.root.add_child(v)
	var msg := ""
	for h: Dictionary in ResidentsScript.all():
		var npc: Node3D = v.npcs.get(h["pnj"], null)
		if npc == null:
			msg = "%s absent du village" % h["nom"]
			break
		var at: Array = h["lieu"]["position"]
		if Vector2(npc.position.x - float(at[0]), npc.position.z - float(at[1])).length() > 0.01:
			msg = "%s n'est pas à sa place" % h["nom"]
			break
	if msg == "" and not (v.npcs["calculo"] as PersonModel).glasses:
		msg = "M. Calculo a perdu ses lunettes"
	v.free()
	return msg
