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
