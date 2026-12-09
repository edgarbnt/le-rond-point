class_name SpeechFloor
extends RefCounted
## Le tour de parole d'une conversation (ticket #365, docs/systemes/17-clarte.md §3) : une réplique ne commence que
## quand la précédente a fini de s'écrire, puis après un temps de lecture (0,5 s + 0,03 s par lettre, au plus 2,5 s).
## Le joueur peut presser E : la bulle se complète d'un coup, la suivante vient aussitôt après.
##
## Tenu par `Dialogue`, sur chaque ordinateur (les répliques arrivent dans le même ordre partout) :
##   floor.push(speaker, header, text, kind) elle attend son tour
##   floor.next_due(delta, state) -> {}      la réplique à donner maintenant, ou {} (pur, testé)

const READ_BASE := 0.5
const READ_PER_CHAR := 0.03
const READ_MAX := 2.5

var lines: Array[Dictionary] = []  ## [{speaker, header, text, kind}] qui attendent leur tour
var current := -1  ## l'identifiant de la réplique qui a la parole (-1 : personne)
var _reading := -1.0  ## temps de lecture restant une fois la frappe finie (-1 : pas encore commencé)
var _text := ""


## Le temps de lecture d'une réplique, une fois écrite (pur).
static func read_time(text: String) -> float:
	return minf(READ_BASE + READ_PER_CHAR * text.length(), READ_MAX)


func push(speaker: Node3D, header: String, text: String, kind := "conversation") -> void:
	lines.append({"speaker": speaker, "header": header, "text": text, "kind": kind})


## Où en est la réplique qui a la parole : "attend" (pas encore à l'écran, derrière une autre de la même personne),
## "ecrit" (elle s'écrit), "lue" (écrite : on la lit), "partie" (sa bulle s'est fermée).
## Rend la réplique suivante à donner ({} : pas encore) ; `skip` : le joueur a pressé E, on ne la fait pas attendre.
func next_due(delta: float, state: String, skip := false) -> Dictionary:
	if current >= 0:
		match state:
			"attend", "ecrit":
				return {}
			"lue":
				if _reading < 0.0:
					_reading = read_time(_text)
				_reading -= delta
				if _reading > 0.0 and not skip:
					return {}
	if lines.is_empty():
		current = -1
		return {}
	var line: Dictionary = lines.pop_front()
	_text = str(line["text"])
	_reading = -1.0
	return line


## Donne l'identifiant de la réplique qui vient de recevoir la parole.
func took(id: int) -> void:
	current = id


## Plus rien à dire ni à lire ?
func idle() -> bool:
	return lines.is_empty() and current < 0
