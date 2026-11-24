extends RefCounted

const S := preload("res://scripts/net/slots.gd")


func test_premiere_place_libre() -> String:
	if S.first_free([]) != 0:
		return "partie vide : la place 0 devrait être libre"
	if S.first_free([0, 1]) != 2:
		return "places 0 et 1 prises : la 2 devrait être libre"
	if S.first_free([0, 2]) != 1:
		return "un joueur parti libère sa place"
	return ""


func test_partie_pleine() -> String:
	return "" if S.first_free([0, 1, 2, 3]) == -1 else "une 5e place a été donnée"


func test_departs_distincts() -> String:
	return "" if S.spawn_position(0).distance_to(S.spawn_position(1)) > 0.4 else "deux joueurs apparaissent au même endroit"
