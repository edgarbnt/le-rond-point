class_name ImageDiff
extends RefCounted
## Comparaison de deux captures, pixel par pixel (ticket #164) : la part des pixels changés, la zone qui les contient,
## et une image de différence (la nouvelle capture en gris pâle, les pixels changés en rouge).
## Un pixel a changé si l'une de ses composantes (R, V, B) diffère de plus de `threshold` (sur 255).

const THRESHOLD := 12  ## (le rendu logiciel est déterministe : le seuil n'absorbe que les arrondis)


## Renvoie {"tailles_differentes", "changes" (nombre de pixels), "part" (0 à 1), "zone" (Rect2i), "image" (différence)}.
static func compare(before: Image, after: Image, threshold := THRESHOLD) -> Dictionary:
	if before.get_size() != after.get_size():
		return {"tailles_differentes": true, "changes": after.get_width() * after.get_height(), "part": 1.0,
			"zone": Rect2i(Vector2i.ZERO, after.get_size()), "image": after}
	var a := before.duplicate() as Image
	var b := after.duplicate() as Image
	a.convert(Image.FORMAT_RGB8)
	b.convert(Image.FORMAT_RGB8)
	var da := a.get_data()
	var db := b.get_data()
	var out := PackedByteArray()
	out.resize(db.size())
	var w := b.get_width()
	var changed := 0
	var lo := Vector2i(w, b.get_height())
	var hi := Vector2i(-1, -1)
	var i := 0
	var n := db.size()
	while i < n:
		var d := maxi(absi(da[i] - db[i]), maxi(absi(da[i + 1] - db[i + 1]), absi(da[i + 2] - db[i + 2])))
		if d > threshold:
			changed += 1
			out[i] = 230
			out[i + 1] = 40
			out[i + 2] = 40
			var p := i / 3
			var x := p % w
			var y := p / w
			lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
			hi = Vector2i(maxi(hi.x, x), maxi(hi.y, y))
		else:
			var g := (int(db[i]) + int(db[i + 1]) + int(db[i + 2])) / 3
			var pale := 170 + g / 3  # la nouvelle capture, en gris pâle
			out[i] = pale
			out[i + 1] = pale
			out[i + 2] = pale
		i += 3
	var diff := Image.create_from_data(w, b.get_height(), false, Image.FORMAT_RGB8, out)
	var zone := Rect2i(lo, hi - lo + Vector2i.ONE) if changed > 0 else Rect2i()
	return {"tailles_differentes": false, "changes": changed, "part": float(changed) / float(w * b.get_height()),
		"zone": zone, "image": diff}
