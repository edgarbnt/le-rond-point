class_name Lips
extends RefCounted
## La bouche qui parle (ticket #369, docs/systemes/12-personnages-vivants.md) : pendant qu'un personnage dit une
## réplique, sa bouche s'ouvre sur chaque syllabe (un groupe de voyelles) et se ferme entre deux, et reste fermée sur
## la ponctuation (une pause). Pur sur le texte et le temps écoulé : une capture au milieu d'une réplique est toujours
## la même. Le modèle de la fabrique montre alors la peau « bouche ouverte » (`PersonRig.set_mouth`).

const SYLLABLES_PER_S := 5.5  ## le débit (une syllabe toutes les 0,18 s)
const OPEN_PART := 0.6  ## la part de chaque syllabe où la bouche est ouverte
const VOWELS := "aeiouyàâäéèêëîïôöùûüœæ"
const PAUSES := ".,;:!?…"


## Le rythme d'une réplique : une case par syllabe (true) ou par pause (false), dans l'ordre.
static func beats(text: String) -> Array[bool]:
	var out: Array[bool] = []
	var in_vowels := false
	for ch in text.to_lower():
		if VOWELS.contains(ch):
			if not in_vowels:
				out.append(true)
			in_vowels = true
			continue
		in_vowels = false
		if PAUSES.contains(ch) and (out.is_empty() or out.back()):
			out.append(false)
	while not out.is_empty() and not out.back():
		out.pop_back()
	return out


## Le temps pour dire la réplique (secondes).
static func duration(text: String) -> float:
	return beats(text).size() / SYLLABLES_PER_S


## La bouche est-elle ouverte, `t` secondes après le début de la réplique ?
static func open_at(text: String, t: float) -> bool:
	if t < 0.0:
		return false
	var b := beats(text)
	var slot := t * SYLLABLES_PER_S
	var i := int(slot)
	return i < b.size() and b[i] and slot - i < OPEN_PART


## Le modèle d'un personnage qui parle (un habitant, un joueur, un acteur de cinématique), ou null.
static func model_of(n: Node) -> PersonModel:
	if n is PersonModel:
		return n as PersonModel
	if n != null and is_instance_valid(n):
		var m: Variant = n.get("model")
		if m is PersonModel:
			return m as PersonModel
		for c in n.get_children():
			if c is PersonModel:
				return c as PersonModel
	return null
