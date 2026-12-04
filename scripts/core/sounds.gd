class_name Sounds
extends RefCounted
## Sons provisoires fabriqués par le code, en attendant les vrais (palier P15 · Audio).

static var _honk: AudioStreamWAV


## « Pouet pouet » de klaxon de vélo : deux notes d'un son nasillard (onde carrée adoucie).
static func honk() -> AudioStreamWAV:
	if _honk != null:
		return _honk
	var rate := 22050
	var data := PackedByteArray()
	for note: Array in [[466.0, 0.14], [0.0, 0.05], [392.0, 0.18]]:
		var n := int(rate * float(note[1]))
		for i in n:
			var t := float(i) / rate
			var v := 0.0
			if note[0] > 0.0:
				var phase := fmod(t * float(note[0]), 1.0)
				v = (1.0 if phase < 0.5 else -1.0) * 0.35 + sin(t * float(note[0]) * TAU) * 0.25
				v *= minf(1.0, minf(t / 0.01, (float(note[1]) - t) / 0.03))  # sans clic au début et à la fin
			var s := int(clampf(v, -1.0, 1.0) * 32767.0)
			data.append(s & 0xff)
			data.append((s >> 8) & 0xff)
	_honk = AudioStreamWAV.new()
	_honk.format = AudioStreamWAV.FORMAT_16_BITS
	_honk.mix_rate = rate
	_honk.stereo = false
	_honk.data = data
	return _honk


# ---------------------------------------------------------------- sons des cinématiques (ticket #262)
# Fabriqués par le code comme le klaxon, en attendant la banque de sons du chantier Q4 (docs/systemes/07-son.md).
# Chaque cinématique les nomme (data/cinematiques/*.json) ; `named(nom)` les donne, `NAMES` les liste (tests).

const NAMES := ["klaxon", "klaxon_voiture", "klaxon_camion", "moteurs", "carton", "fanfare", "ellipse", "porte",
	"marteau", "applaudissements", "murmure", "accelere", "chantier",
	"ciseaux", "foule"]
const RATE := 22050
static var _named: Dictionary = {}


## Le son de ce nom (null s'il n'existe pas).
static func named(sound_name: String) -> AudioStream:
	if _named.has(sound_name):
		return _named[sound_name]
	var s: AudioStream = null
	match sound_name:
		"klaxon":
			s = honk()
		"klaxon_voiture":  # deux notes désaccordées, nasillardes : une petite voiture qui s'impatiente
			s = _render(0.55, func(t: float) -> float:
				return (_square(t * 415.0) * 0.22 + _square(t * 523.0) * 0.18) * _env(t, 0.55, 0.01, 0.06))
		"klaxon_camion":  # grave et long
			s = _render(1.1, func(t: float) -> float:
				return (_saw(t * 155.0) * 0.25 + _saw(t * 196.0) * 0.2 + _square(t * 233.0) * 0.08) * _env(t, 1.1, 0.03, 0.12))
		"moteurs":  # des moteurs au ralenti, en boucle (le bouchon)
			s = _render(2.0, func(t: float) -> float:
				var chug := 0.55 + 0.45 * sin(t * TAU * 11.0)
				return (_saw(t * 46.0) * 0.16 + _saw(t * 61.0) * 0.1 + sin(t * TAU * 92.0) * 0.05) * chug, true)
		"carton":  # un « boum » sourd : le carton tombe
			s = _render(1.2, func(t: float) -> float:
				return (sin(t * TAU * (58.0 - 18.0 * t)) * 0.7 + _noise(t) * 0.12 * exp(-t * 30.0)) * exp(-t * 4.0))
		"fanfare":  # ta-da-da-daaa : quatre notes de cuivres (le titre)
			s = _render(1.6, func(t: float) -> float:
				var notes := [[0.0, 0.14, 392.0], [0.16, 0.12, 392.0], [0.3, 0.12, 523.25], [0.46, 1.1, 659.25]]
				var v := 0.0
				for n: Array in notes:
					var u: float = t - float(n[0])
					if u >= 0.0 and u < float(n[1]):
						var f: float = float(n[2]) * (1.0 + 0.004 * sin(u * TAU * 5.5))
						v += (_saw(u * f) * 0.22 + _square(u * f * 0.5) * 0.08) * _env(u, float(n[1]), 0.02, 0.08)
				return v)
		"ellipse":  # un accord d'accordéon qui gonfle puis s'éteint (« Six semaines plus tard… »)
			s = _render(4.5, func(t: float) -> float:
				var v := 0.0
				for f: float in [261.63, 329.63, 392.0, 523.25]:
					v += _saw(t * f * (1.0 + 0.003 * sin(t * TAU * 5.0))) * 0.06 + _saw(t * f * 1.004) * 0.05
				return v * minf(1.0, t / 0.8) * clampf((4.5 - t) / 2.2, 0.0, 1.0))
		"porte":  # la porte de la mairie : un loquet, un grincement court
			s = _render(0.6, func(t: float) -> float:
				var click := _noise(t) * 0.5 * exp(-t * 60.0)
				var creak := _square(t * (310.0 + 120.0 * t)) * 0.06 * clampf((t - 0.08) / 0.05, 0.0, 1.0) * exp(-(t - 0.08) * 5.0) \
					if t > 0.08 else 0.0
				return click + creak)
		"marteau":  # le marteau du président : deux coups secs sur la table (le conseil, ticket #288)
			s = _render(0.7, func(t: float) -> float:
				var v := 0.0
				for at: float in [0.0, 0.28]:
					var u := t - at
					if u >= 0.0:
						v += (sin(u * TAU * 190.0) * 0.5 + _noise(u) * 0.4) * exp(-u * 38.0)
				return v)
		"applaudissements":  # une petite salle qui applaudit : des claquements secs, irréguliers, qui retombent
			s = _render(3.2, func(t: float) -> float:
				var v := 0.0
				for k in 7:  # sept paires de mains, chacune à son rythme
					var rate := 5.2 + k * 0.63
					var u := fmod(t * rate + k * 0.37, 1.0) / rate
					v += _noise(t + k) * 0.14 * exp(-u * 160.0)
				return v * minf(1.0, t / 0.15) * clampf((3.2 - t) / 1.2, 0.0, 1.0))
		"murmure":  # la salle qui chuchote (le suspense du dépouillement), en boucle
			s = _render(2.0, func(t: float) -> float:
				var swell := 0.5 + 0.5 * sin(t * TAU * 0.5)
				return (_noise(t) * 0.05 + sin(t * TAU * (170.0 + 30.0 * sin(t * TAU * 3.0))) * 0.012) * (0.6 + 0.4 * swell), true)
		"accelere":  # l'accéléré du chantier (ticket #290) : une horloge qui s'emballe sur un souffle qui monte
			s = _render(3.6, func(t: float) -> float:
				var rate := 4.0 + t * t * 2.2  # tic-tac de plus en plus rapide
				var u := fmod(t * rate, 1.0) / rate
				var tick := sin(u * TAU * (1900.0 if int(t * rate) % 2 == 0 else 1500.0)) * 0.22 * exp(-u * 260.0)
				var whoosh := _noise(t) * 0.07 * minf(1.0, t / 2.5)
				return (tick + whoosh) * clampf((3.6 - t) / 0.5, 0.0, 1.0))
		"chantier":  # un chantier au loin, en boucle : un moteur qui tourne, un coup de pelle sur le métal
			s = _render(3.0, func(t: float) -> float:
				var chug := 0.6 + 0.4 * sin(t * TAU * 7.0)
				var engine := (_saw(t * 52.0) * 0.08 + sin(t * TAU * 104.0) * 0.03) * chug
				var u := fmod(t, 1.5)
				var clank := sin(u * TAU * 820.0) * 0.12 * exp(-u * 30.0) + _noise(t) * 0.08 * exp(-u * 45.0)
				return engine + clank, true)
		"ciseaux":  # le ruban coupé (l'inauguration, ticket #291) : deux « clic » de lames, un « fssst » de tissu
			s = _render(0.7, func(t: float) -> float:
				var v := 0.0
				for at: float in [0.0, 0.16]:
					var u := t - at
					if u >= 0.0:
						v += (sin(u * TAU * 2600.0) * 0.25 + _noise(u) * 0.3) * exp(-u * 90.0)
				var rip := _noise(t * 1.7) * 0.12 * clampf((t - 0.18) / 0.04, 0.0, 1.0) * exp(-maxf(t - 0.18, 0.0) * 9.0)
				return v + rip)
		"foule":  # la foule qui acclame : un « ouais ! » qui gonfle, des sifflets, puis qui retombe
			s = _render(4.0, func(t: float) -> float:
				var swell := minf(1.0, t / 0.35) * clampf((4.0 - t) / 2.0, 0.0, 1.0)
				var crowd := _noise(t) * 0.16 + sin(t * TAU * (220.0 + 40.0 * sin(t * TAU * 2.3))) * 0.025
				var whistle := 0.0
				for k in 3:
					var u := t - (0.4 + k * 0.9)
					if u >= 0.0 and u < 0.55:
						whistle += sin(u * TAU * (1800.0 + 600.0 * u + k * 150.0)) * 0.07 * sin(PI * u / 0.55)
				return crowd * swell + whistle)
	if s != null:
		_named[sound_name] = s
	return s


static func has(sound_name: String) -> bool:
	return NAMES.has(sound_name)


## Fabrique un son de `seconds` secondes à partir d'une fonction du temps (valeurs de -1 à 1) ; `loop` : en boucle.
static func _render(seconds: float, wave: Callable, loop := false) -> AudioStreamWAV:
	var n := int(RATE * seconds)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var v: float = wave.call(float(i) / RATE)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = n
	return w


static func _square(phase: float) -> float:
	return 1.0 if fmod(phase, 1.0) < 0.5 else -1.0


static func _saw(phase: float) -> float:
	return fmod(phase, 1.0) * 2.0 - 1.0


## Un bruit déterministe (le même à chaque fois).
static func _noise(t: float) -> float:
	return fmod(sin(t * 12345.678) * 43758.5453, 1.0)


## Enveloppe sans clic : montée en `attack`, descente sur les `release` dernières secondes.
static func _env(t: float, length: float, attack: float, release: float) -> float:
	return clampf(minf(t / attack, (length - t) / release), 0.0, 1.0)
