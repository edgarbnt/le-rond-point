class_name Interface
extends CanvasLayer
## Interface « papeterie administrative » posée sur le jeu (planche de DA, section 3) :
## éphéméride (date, heure, guichet) et fiche cartonnée (budget, popularité).
## Le post-it du pense-bête et l'étiquette d'action viendront s'y ajouter (ticket #7).

var ephemeride: Ephemeride
var gauge_card: GaugeCard


func _init() -> void:
	name = "Interface"
	layer = 10
	ephemeride = Ephemeride.new()
	add_child(ephemeride)
	gauge_card = GaugeCard.new()
	add_child(gauge_card)


## Branche l'affichage sur l'état de la partie (mis à jour à chaque changement).
func bind(state: GameState) -> void:
	ephemeride.bind(state)
	gauge_card.bind(state)
