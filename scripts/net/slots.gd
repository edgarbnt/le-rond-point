class_name Slots
extends RefCounted
## Attribution des places de joueur (0 à 3) : couleur, position de départ.


## Première place libre, ou -1 si la partie est pleine.
static func first_free(used: Array, max_players := 4) -> int:
	for i in max_players:
		if not used.has(i):
			return i
	return -1


static func spawn_position(slot: int) -> Vector3:
	return Vector3(-0.9 + 0.6 * slot, 0.0, 2.0)
