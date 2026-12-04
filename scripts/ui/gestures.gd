class_name Gestures
extends CanvasLayer
## Les gestes (ticket #207), nœud « Gestes » : au lieu d'un simple appui, un poste de quête peut demander un geste,
## joué chez le joueur (local), avec sa petite carte au-dessus de l'étiquette d'action :
##   maintenir  {"type": "maintenir", "zone": [0.62, 0.8], "duree": 2.0}   maintenir [E], relâcher dans la zone verte
##              (trop tôt : on recommence ; trop tard : raté)
##   marteler   {"type": "marteler", "coups": 5, "tempo": 0.9}             [E] quand le curseur passe au milieu
##              (trois coups à côté : raté)
##   alterner   {"type": "alterner", "coups": 20, "duree": 7.0}            ◀ ▶ (Q / D) l'un après l'autre, vite
##              (le temps est écoulé : raté)
##   sequence   {"type": "sequence", "touches": 4}                          les flèches dans l'ordre (une erreur : on
##              recommence la suite)
## Raté : le texte « rate » du poste (une bêtise drôle), et on peut réessayer. Échap ou s'éloigner : on abandonne.
## À deux ("a_deux") : la jauge est celle de l'hôte, qui n'avance que si deux joueurs forcent en même temps ; chaque
## bon geste envoie un « effort » (fonction `effort`).

signal finished(ok: bool)

const CARD := Vector2(440, 132)
const BOTTOM := 150.0
const INK := Color("2a2118")
const PAPER := Color("f6f1e6")
const GREEN := Color("3f8a4f")
const RED := Color("c8372d")
const BLUE := Color("2d55a5")
const HIT_WINDOW := 0.13  ## marteler : écart toléré autour du milieu (sur 1)
const ALT_DRAIN := 0.04  ## alterner : la jauge redescend un peu si on s'arrête (par seconde)
const ARROWS := ["move_forward", "move_back", "move_left", "move_right"]
const ARROW_GLYPHS := {"move_forward": "▲", "move_back": "▼", "move_left": "◀", "move_right": "▶"}

var def := {}  ## le geste en cours ({} : aucun)
var title := ""
var fail_text := ""
var together := false  ## à deux : jauge de l'hôte
var shared := 0.0  ## à deux : la jauge reçue de l'hôte
var helpers := 0  ## à deux : combien forcent en ce moment (vu par l'hôte)
var progress := 0.0
var t := 0.0
var misses := 0
var last_side := ""
var seq: Array = []
var seq_pos := 0
var holding := false
var message := ""
var _message_left := 0.0
var _effort: Callable
var _done_cb: Callable
var _card: Control
var _was_frozen := false
var _arms_held := false  ## « Dans les bras » rangé pour la carte (jusqu'à ce qu'elle soit partie)
var auto_play := false  ## tests (--geste-auto) : un bon geste toutes les 0,15 s
var _auto := 0.0


func _init() -> void:
	name = "Gestes"
	layer = 14


func _ready() -> void:
	add_to_group("gestes")
	_card = Control.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.draw.connect(_draw_card)
	UiAudit.set_shapes(_card, _shapes)  # ce que dessine la carte (vérification de l'interface, ticket #253)
	add_child(_card)
	visible = false


static func current() -> Gestures:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("gestes") as Gestures if tree != null else null


func active() -> bool:
	return not def.is_empty()


## Commence un geste. `on_done(ok)` à la fin ; `effort` (à deux) : appelé à chaque bon geste.
func start(gesture: Dictionary, what: String, failure: String, on_done: Callable, effort := Callable()) -> void:
	def = gesture
	title = what
	fail_text = failure if failure != "" else "Raté ! On recommence ?"
	together = gesture.get("a_deux", false) and effort.is_valid()
	_effort = effort
	_done_cb = on_done
	shared = 0.0
	helpers = 0
	_reset()
	var me := _me()
	if me != null:
		_was_frozen = me.frozen
		me.frozen = true  # les flèches servent au geste
	visible = true
	Interface.suppress_arms("geste", true)
	_arms_held = true  # la carte monte là où est « Dans les bras » (chevauchement, CI du 04/12)
	_card.pivot_offset = _card.get_viewport_rect().size * Vector2(0.5, 1.0)  # la carte monte du bas de l'écran
	# elle descend vers sa place (ticket #252) : « Dans les bras », juste dessous, tient la sienne le temps de partir ;
	# en montant du bas, la carte y entrait (3 px, joueur virtuel, ticket #295 ; règle de 03-interface.md)
	UiMotion.enter(_card, Vector2(0, -16))
	Log.info("gestes", "%s : %s%s" % [title, gesture.get("type", "?"), " (à deux)" if together else ""])


func _reset() -> void:
	progress = 0.0
	t = 0.0
	misses = 0
	last_side = ""
	holding = false
	seq_pos = 0
	seq = []
	for i in int(def.get("touches", 4)):
		seq.append(ARROWS[randi() % ARROWS.size()])


## Fin du geste (réussi ou abandonné).
func stop(ok: bool) -> void:
	if not active():
		return
	def = {}
	# (« Dans les bras » revient une fois la carte rangée, pas pendant qu'elle part : `_process`)
	UiMotion.leave(_card, false, Vector2(0, 18))  # la carte s'en va (son dernier dessin reste le temps de partir)
	var me := _me()
	if me != null:
		me.frozen = _was_frozen
	if _done_cb.is_valid():
		_done_cb.call(ok)
	finished.emit(ok)


## À deux : l'état de la jauge, envoyé par l'hôte.
func set_shared(value: float, n: int) -> void:
	shared = value
	helpers = n
	_card.queue_redraw()


func _fail() -> void:
	Log.info("gestes", "%s : raté" % title)
	message = fail_text
	_message_left = 2.2
	_reset()


func _hit() -> void:
	if together and _effort.is_valid():
		_effort.call()


# ---------------------------------------------------------------- règles (pures)

## maintenir : où en est la jauge après `held` secondes (0 → 1, au-delà : trop serré).
static func hold_level(held: float, duration: float) -> float:
	return held / maxf(duration, 0.01)


## maintenir : relâché à ce niveau, c'est… « trop_tot », « reussi » ou « trop_tard ».
static func hold_result(level: float, zone: Array) -> String:
	if level < float(zone[0]):
		return "trop_tot"
	return "reussi" if level <= float(zone[1]) else "trop_tard"


## marteler : la position du curseur (0 → 1 → 0, un aller-retour par temps).
static func beat_cursor(time: float, tempo: float) -> float:
	var x := fposmod(time / maxf(tempo, 0.05), 2.0)
	return x if x <= 1.0 else 2.0 - x


## marteler : un coup à ce moment tombe-t-il au milieu ?
static func on_beat(time: float, tempo: float) -> bool:
	return absf(beat_cursor(time, tempo) - 0.5) <= HIT_WINDOW


# ---------------------------------------------------------------- déroulement

func _process(delta: float) -> void:
	if _message_left > 0.0:
		_message_left -= delta
	if not active():
		if _arms_held and not on_screen():
			_arms_held = false
			Interface.suppress_arms("geste", false)  # la carte partie, « Dans les bras » reprend sa place (essai du 04/12)
		return
	t += delta
	match str(def.get("type", "")):
		"maintenir":
			if holding:
				progress = hold_level(t, float(def.get("duree", 2.0)))
				if together and int(t * 5.0) != int((t - delta) * 5.0):
					_hit()  # tenir, c'est forcer
				if progress > 1.15 and not together:
					holding = false
					_fail()
		"alterner":
			progress = maxf(progress - ALT_DRAIN * delta, 0.0)
			if not together and t > float(def.get("duree", 7.0)):
				_fail()
	if auto_play and active():
		_auto += delta
		if _auto >= 0.15:
			_auto = 0.0
			_auto_step()
	if together and shared >= 1.0:
		stop(true)
	_card.queue_redraw()


func _input(event: InputEvent) -> void:
	if not active():
		return
	if event.is_action_pressed("ui_cancel"):
		stop(false)
		get_viewport().set_input_as_handled()
		return
	var used := false
	match str(def.get("type", "")):
		"maintenir":
			if event.is_action_pressed("interact"):
				holding = true
				t = 0.0
				used = true
			elif event.is_action_released("interact") and holding:
				holding = false
				used = true
				if together:
					progress = 0.0
				else:
					match hold_result(progress, def.get("zone", [0.6, 0.8])):
						"reussi":
							stop(true)
						"trop_tard":
							_fail()
						_:
							message = "Pas assez ! Encore."
							_message_left = 1.4
							progress = 0.0
		"marteler":
			if event.is_action_pressed("interact"):
				used = true
				if on_beat(t, float(def.get("tempo", 0.9))):
					progress += 1.0 / float(def.get("coups", 5))
					_hit()
					if progress >= 0.999 and not together:
						stop(true)
				else:
					misses += 1
					message = "À côté !"
					_message_left = 0.6
					if misses >= 3 and not together:
						_fail()
		"alterner":
			for side: String in ["move_left", "move_right"]:
				if event.is_action_pressed(side):
					used = true
					if side != last_side:
						last_side = side
						progress = minf(progress + 1.0 / float(def.get("coups", 20)), 1.0)
						_hit()
						if progress >= 0.999 and not together:
							stop(true)
		"sequence":
			for a: String in ARROWS:
				if event.is_action_pressed(a):
					used = true
					if seq[seq_pos] == a:
						seq_pos += 1
						_hit()
						if seq_pos >= seq.size():
							if together:
								seq_pos = 0
							else:
								stop(true)
					else:
						message = "Mauvais engrenage !"
						_message_left = 1.0
						seq_pos = 0
	if used:
		get_viewport().set_input_as_handled()


## Tests : joue un bon coup, quel que soit le geste.
func _auto_step() -> void:
	match str(def.get("type", "")):
		"maintenir":
			if together:
				_hit()
			else:
				stop(true)
		"sequence":
			seq_pos += 1
			_hit()
			if seq_pos >= seq.size() and not together:
				stop(true)
		_:
			progress = minf(progress + 0.2, 1.0)
			_hit()
			if progress >= 0.999 and not together:
				stop(true)


func _me() -> Player:
	for p in get_tree().get_nodes_in_group("player"):
		if p is Player and (p as Player).is_local():
			return p
	return null


# ---------------------------------------------------------------- dessin

## La carte du geste, en bas au centre (coordonnées d'interface).
func card_rect() -> Rect2:
	var screen := _card.get_viewport_rect().size
	return Rect2(Vector2((screen.x - CARD.x) / 2.0, screen.y - BOTTOM - CARD.y), CARD)


## L'étiquette du raté, au-dessus de la carte.
func message_rect() -> Rect2:
	var r := card_rect()
	var mw := minf(Fonts.text_bold().get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 24.0, CARD.x + 120)
	return Rect2(r.position.x + (CARD.x - mw) / 2.0, r.position.y - 40, mw, 30)


## Ce qu'occupe la carte à l'écran (coordonnées d'interface) : la liste des actions s'en écarte.
## La carte est-elle à l'écran ? Pendant le geste, et le temps qu'elle se range après (la liste des actions l'évite
## jusqu'au bout : elle s'étendait sur la carte qui partait, 32 px, essai du 04/12).
func on_screen() -> bool:
	return active() or (_card != null and _card.visible)


func screen_shapes() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for r: Rect2 in _shapes():
		out.append(r)
	return out


func _shapes() -> Array:
	var out := [card_rect()]
	if _message_left > 0.0:
		out.append(message_rect())
	return out


func _draw_card() -> void:
	var r := card_rect()
	_card.draw_rect(Rect2(r.position + Vector2(3, 4), r.size), Color(0, 0, 0, 0.22))
	_card.draw_rect(r, PAPER)
	_card.draw_rect(r, INK, false, 2.0)
	var x := r.position.x + 16.0
	var w := CARD.x - 32.0
	_card.draw_string(Fonts.text_bold(), Vector2(x, r.position.y + 26), title, HORIZONTAL_ALIGNMENT_LEFT, w, 17, INK)
	var bar := Rect2(x, r.position.y + 58, w, 22)
	var hint := ""
	var value := shared if together else progress
	match str(def.get("type", "")):
		"maintenir":
			if not together:
				var z: Array = def.get("zone", [0.6, 0.8])
				_card.draw_rect(Rect2(bar.position.x + bar.size.x * float(z[0]), bar.position.y, bar.size.x * (float(z[1]) - float(z[0])), bar.size.y), Color(GREEN, 0.35))
			hint = "Maintenir [E]" + (" ensemble" if together else ", lâcher dans le vert")
		"marteler":
			var c := beat_cursor(t, float(def.get("tempo", 0.9)))
			var mid := bar.position.x + bar.size.x * 0.5
			_card.draw_rect(Rect2(mid - bar.size.x * HIT_WINDOW, bar.position.y - 8, bar.size.x * HIT_WINDOW * 2.0, 6), Color(GREEN, 0.5))
			_card.draw_rect(Rect2(bar.position.x + bar.size.x * c - 3, bar.position.y - 12, 6, 10), RED)
			hint = "[E] quand le curseur est au milieu"
		"alterner":
			hint = "◀ ▶  (Q / D) l'un après l'autre, vite !" + ("" if together else "   %d s" % maxi(0, ceili(float(def.get("duree", 7.0)) - t)))
		"sequence":
			var gx := x
			for i in seq.size():
				var col := GREEN if i < seq_pos else INK
				_card.draw_string(Fonts.mono_bold(), Vector2(gx, bar.position.y + bar.size.y + 30), str(ARROW_GLYPHS[seq[i]]),
					HORIZONTAL_ALIGNMENT_LEFT, -1, 22, col)
				gx += 30.0
			hint = "Les flèches (ZQSD) dans l'ordre"
	_card.draw_rect(bar, Color(INK, 0.08))
	_card.draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(value, 0.0, 1.0), bar.size.y)), BLUE if value <= 1.0 else RED)
	_card.draw_rect(bar, INK, false, 1.5)
	if together:
		var solo := get_tree().get_nodes_in_group("player").size() < 2
		var who := "Seul : plus lent" if solo else "À deux : %d / 2" % helpers
		_card.draw_string(Fonts.mono_bold(), Vector2(x, r.position.y + 48), who, HORIZONTAL_ALIGNMENT_RIGHT, w, 13,
			GREEN if helpers >= 2 or solo else RED)
		if helpers < 2 and not solo:
			hint = "Il faut être deux ! " + hint
	_card.draw_string(Fonts.mono(), Vector2(x, r.end.y - 14), hint + "  ·  [Échap]", HORIZONTAL_ALIGNMENT_LEFT, w, 12, Color(INK, 0.7))
	if _message_left > 0.0:  # le raté (ou « À côté ! ») sur une étiquette, au-dessus de la carte
		var mr := message_rect()
		_card.draw_rect(mr, INK)
		_card.draw_string(Fonts.text_bold(), mr.position + Vector2(12, 21), message, HORIZONTAL_ALIGNMENT_LEFT, mr.size.x - 24, 17, Color.WHITE)
