class_name DocGames
extends RefCounted
## Les mini-jeux des documents (ticket #60), en calcul pur (testé à part).
## « Courts (2 à 5 s), dans le monde (les autres voient ce qu'on fait), ratables : un tampon de travers, une signature
## illisible… Ça part quand même, et ça revient » (docs/roles-et-mecaniques.md, section 8).

const SIGN_MIN := 0.7  ## signer : maintenir la touche au moins ce temps (la plume trace)…
const SIGN_MAX := 1.8  ## … et pas plus (sinon, on gribouille)
const STAMP_SWEEP := 1.6  ## tamponner : durée d'un aller du curseur sur les cadres du bas
const STAMP_TIMEOUT := 5.0  ## au-delà, le tampon s'abat tout seul (le mini-jeu ne dure jamais plus de 5 s)
const STAMP_EDGE := 0.18  ## dans les 18 % du bord de la case : « de travers »


## Signer : résultat selon la durée d'appui. « ok » ou « travers » (illisible : relâché trop tôt ou trop tard).
static func signature_result(hold: float) -> String:
	return "ok" if hold >= SIGN_MIN and hold <= SIGN_MAX else "travers"


## Tamponner : position du curseur (0 à 1, de gauche à droite sur les cadres du bas) à l'instant t.
static func stamp_cursor(t: float) -> float:
	var k := fmod(t / STAMP_SWEEP, 2.0)
	return k if k <= 1.0 else 2.0 - k  # aller-retour


## Tamponner : résultat selon où tombe le curseur, la case visée occupant [start, end] (0 à 1).
## « ok » au centre de la case, « travers » près du bord, « hors » à côté de la case (elle reste vide).
static func stamp_result(cursor: float, start: float, end: float) -> String:
	if cursor < start or cursor > end:
		return "hors"
	var edge := (end - start) * STAMP_EDGE
	return "travers" if cursor < start + edge or cursor > end - edge else "ok"


## Remplir un champ : l'état de la case selon la proposition choisie (« ok » si elle est valable, « faux » sinon).
static func field_result(case_def: Dictionary, choice: String) -> String:
	var valid: Array = case_def.get("valables", case_def.get("propositions", []))
	return "ok" if valid.has(choice) else "faux"
