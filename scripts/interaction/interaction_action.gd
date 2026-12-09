class_name InteractionAction
extends RefCounted
## Une action possible pour le joueur local (docs/systemes/01-interactions.md, ticket #258) : ce qu'affiche la liste
## des actions (en bas à droite) et ce qui se passe quand on appuie sur sa touche.

var id := ""  ## identifiant stable (« prendre », « donner », « station:dormir »…)
var label := ""  ## le verbe et son objet : « Donner le projet à Gérard »
var input := "interact"  ## l'action de touche voulue (core/controls.gd)
var fallback_input := ""  ## la touche de repli si `input` est déjà prise (sinon l'action n'est pas proposée)
var priority := 0  ## qui garde la touche en cas de conflit (la plus haute)
var hold := false  ## à maintenir (lancer : on vise en maintenant, on lance en relâchant)
var enabled := true  ## false : affichée grisée, avec la raison
var reason := ""  ## pourquoi elle est grisée (« réservé au maire »)
var feedback := ""  ## le retour que joue l'action (docs/systemes/06-sensations.md) : jamais vide
var target: Node3D = null  ## ce sur quoi elle porte (marqueur dans le monde), ou null
var anchor: Node3D = null  ## où poser sa pastille de touche, si ce n'est pas `target` (un poste, une chaise : ticket #335)
var radius := 0.0  ## la taille de la cible au sol (mètres) : on la vise depuis son bord, pas son centre (un engin)
var run := Callable()  ## ce qui se passe à l'appui


static func make(action_id: String, text: String, key: String, prio: int, what: String, on_press: Callable) -> InteractionAction:
	var a := InteractionAction.new()
	a.id = action_id
	a.label = text
	a.input = key
	a.priority = prio
	a.feedback = what
	a.run = on_press
	return a


## La touche finalement attribuée (après `Interactions.resolve`).
var key := ""


func describe() -> String:
	return "[%s] %s" % [key if key != "" else input, label]
