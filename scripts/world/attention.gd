class_name Attention
extends Node
## Le régisseur de l'attention (ticket #276, docs/systemes/10-attention.md), nœud « Attention », chez l'hôte : il décide
## qui a le droit de prendre la parole sans qu'on le lui demande. Un monde calme, la mission d'abord ; une seule chose
## appelle l'attention à la fois.
##
## Une remarque en passant (salut, souvenir, rumeur) n'est permise que si :
##   - la partie a commencé depuis QUIET_START (le joueur découvre le village et sa mission en paix) ;
##   - personne ne fait le tuto ;
##   - le joueur n'est pas en conversation, et n'a rien entendu en passant depuis REMARK_GAP ;
##   - cet habitant ne lui a rien dit depuis NPC_GAP, et ne vient pas de lui parler (AFTER_TALK) ;
##   - la phrase n'a jamais été dite à ce joueur par cet habitant (jamais deux fois la même).

const QUIET_START := 240.0  ## (secondes de jeu) aucune remarque au début de la partie
const REMARK_GAP := 180.0  ## au plus une remarque en passant par joueur toutes les 3 min, tous habitants confondus
## (50 s avant l'essai du chapitre, #286 : six remarques en 8 min ; le seuil de qualité : une toutes les 3 min)
const NPC_GAP := 300.0  ## un même habitant ne refait une remarque au même joueur qu'après 5 min
const AFTER_TALK := 120.0  ## après une conversation, il le laisse tranquille 2 min

var clock := 0.0
var _last_any := {}  ## joueur -> instant de sa dernière remarque entendue
var _last_pair := {}  ## « habitant:joueur » -> instant
var _talked := {}  ## « habitant:joueur » -> fin de la dernière conversation
var _said := {}  ## « habitant:joueur » -> [phrases déjà dites]


func _init() -> void:
	name = "Attention"


func _ready() -> void:
	add_to_group("attention")


static func current() -> Attention:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("attention") as Attention if tree != null else null


func _process(delta: float) -> void:
	clock += delta


## (pur sur l'état) Cette remarque peut-elle être dite à ce joueur maintenant ?
func may_remark(resident: String, peer: int, line: String) -> bool:
	if clock < QUIET_START or _tutorial_running() or _in_conversation(peer):
		return false
	var key := "%s:%d" % [resident, peer]
	if clock - float(_last_any.get(peer, -INF)) < REMARK_GAP:
		return false
	if clock - float(_last_pair.get(key, -INF)) < NPC_GAP:
		return false
	if clock - float(_talked.get(key, -INF)) < AFTER_TALK:
		return false
	return not (_said.get(key, []) as Array).has(line)


## La remarque est dite : on la retient.
func remarked(resident: String, peer: int, line: String) -> void:
	var key := "%s:%d" % [resident, peer]
	_last_any[peer] = clock
	_last_pair[key] = clock
	if not _said.has(key):
		_said[key] = []
	(_said[key] as Array).append(line)


## Une conversation avec cet habitant vient d'avoir lieu (il laisse le joueur tranquille un moment).
func talked(resident: String, peer: int) -> void:
	_talked["%s:%d" % [resident, peer]] = clock


func _tutorial_running() -> bool:
	var t := Tutorial.current()
	return t != null and t.active()


func _in_conversation(peer: int) -> bool:
	var c := Conversations.current()
	if c != null and c.pending.has(peer):
		return true
	var f := DialogueFocus.current()
	return peer == multiplayer.get_unique_id() and f != null and f.is_open()


func describe() -> String:
	return "%.0f s · remarques retenues : %d" % [clock, _said.size()]
