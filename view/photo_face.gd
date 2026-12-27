class_name PhotoFace
extends RefCounted
## A face from a photo. Eight dots say where the eyes, nose, mouth, chin and cheeks are; the photo is bent until they sit where the model's are, and laid over the skin.
## A player keeps only the small result ("photo": pic, tone, hair, eyes, long, square), never the photo itself or what the phone wrote in it. It's never sent to a friend.

const SIDE := 256
const DOTS := ["eye_l", "eye_r", "nose", "mouth_l", "mouth_r", "chin", "cheek_l", "cheek_r"]      # left and right as you look at the photo
static var fit: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/face_fit.json"))
static var _made := {}


# ---------------------------------------------------------------- the photo
## The right way up and not too big, or null if it isn't a picture.
static func open(path: String) -> Image:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 16 or f.get_length() > 60_000_000:
		return null
	var raw := f.get_buffer(f.get_length())
	var im := Picture.unpack(raw)
	if im == null:
		return null
	var k := 1000.0 / maxi(im.get_width(), im.get_height())
	if k < 1.0:
		im.resize(maxi(roundi(im.get_width() * k), 1), maxi(roundi(im.get_height() * k), 1), Image.INTERPOLATE_LANCZOS)
	return im


static func start(size: Vector2) -> Dictionary:
	return follow({"eye_l": Vector2(size.x * 0.36, size.y * 0.44), "eye_r": Vector2(size.x * 0.64, size.y * 0.44)}, "m", [])


## Dots nobody has moved yet go along with the eyes, the way they sit on an ordinary face.
static func follow(dots: Dictionary, head: String, moved: Array) -> Dictionary:
	var a := spot(head, "eye_l")
	var b := spot(head, "eye_r")
	var turn := (dots.eye_r - dots.eye_l as Vector2)
	var k := turn.length() / (b - a).length()
	var out := {}
	for id: String in DOTS:
		if dots.has(id) and (id in moved or id.begins_with("eye")):
			out[id] = dots[id]
		else:
			out[id] = dots.eye_l + ((spot(head, id) - a) * k * Vector2(0.86 if id.begins_with("cheek") else 1.0, 1.0)).rotated(turn.angle())
	return out


static func spot(head: String, id: String) -> Vector2:
	var p: Array = fit.heads[head].spots[id]
	return Vector2(p[0], p[1])


# ---------------------------------------------------------------- bending it
static func make(photo: Image, dots: Dictionary, head: String) -> Dictionary:
	var from: Array[Vector2] = []
	var to: Array[Vector2] = []
	for id in DOTS:
		var s := spot(head, id)
		if id.begins_with("cheek"):              # a little further out, so nothing from behind them shows
			s.x = 0.5 + (s.x - 0.5) * 1.05
		from.append(s)
		to.append(dots[id])
	var bend := _bend(from, to)
	const G := 32                                # worked out on a coarse net, and straight lines in between
	var net := PackedVector2Array()
	for y in G + 1:
		for x in G + 1:
			net.append(_at(bend, from, Vector2(x, y) / G))
	var out := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	var small := photo.duplicate() as Image
	small.convert(Image.FORMAT_RGBA8)
	var step := net[G * (G + 1) / 2 + G / 2].distance_to(net[G * (G + 1) / 2 + G / 2 + 1]) * G / SIDE      # photo pixels for each of ours
	if step > 1.6:
		small.resize(maxi(int(small.get_width() / step * 1.3), 8), maxi(int(small.get_height() / step * 1.3), 8), Image.INTERPOLATE_LANCZOS)
	var k := Vector2(small.get_size()) / Vector2(photo.get_size())
	var room := small.get_size() - Vector2i(2, 2)
	const C := 8
	var sum := []
	var many := []
	sum.resize(C * C)
	sum.fill(Vector3.ZERO)
	many.resize(C * C)
	many.fill(0)
	for y in SIDE:
		for x in SIDE:
			var g := Vector2(x + 0.5, y + 0.5) * G / SIDE
			var c := Vector2i(g)
			var t := g - Vector2(c)
			var n := c.y * (G + 1) + c.x
			var p := (net[n].lerp(net[n + 1], t.x)).lerp(net[n + G + 1].lerp(net[n + G + 2], t.x), t.y) * k - Vector2(0.5, 0.5)
			if p.x < 0.0 or p.y < 0.0 or p.x > room.x or p.y > room.y:
				continue
			var q := Vector2i(p)
			var e := p - Vector2(q)
			var col := small.get_pixelv(q).lerp(small.get_pixel(q.x + 1, q.y), e.x).lerp(small.get_pixel(q.x, q.y + 1).lerp(small.get_pixel(q.x + 1, q.y + 1), e.x), e.y)
			col.a = 1.0
			out.set_pixel(x, y, col)
			if Vector2((x / float(SIDE) - 0.5) / 0.30, (y / float(SIDE) - 0.45) / 0.42).length() < 1.0:
				var cell := y * C / SIDE * C + x * C / SIDE
				sum[cell] += Vector3(col.r, col.g, col.b)
				many[cell] += 1
	_even_light(out, sum, many, C)
	return _look(out, dots, head)


## A lamp on one side: what's brighter there than on the other side is taken half off one and put half on the other. A beard is on both sides, so it stays.
static func _even_light(im: Image, sum: Array, many: Array, c: int) -> void:
	var gain := Image.create_empty(c, c, false, Image.FORMAT_RGBF)
	for y in c:
		for x in c:
			var o := y * c + c - 1 - x
			var n := y * c + x
			var g := Vector3.ONE
			if many[n] > 60 and many[o] > 60:
				var here: Vector3 = sum[n] / many[n] + Vector3.ONE * 0.02
				g = ((here + sum[o] / many[o] + Vector3.ONE * 0.02) * 0.5 / here).clamp(Vector3.ONE * 0.6, Vector3.ONE * 1.6)
			gain.set_pixel(x, y, Color(g.x, g.y, g.z))
	gain.resize(SIDE, SIDE, Image.INTERPOLATE_CUBIC)
	for y in SIDE:
		for x in SIDE:
			var p := im.get_pixel(x, y)
			if p.a > 0.0:
				var g := gain.get_pixel(x, y)
				im.set_pixel(x, y, Color(minf(p.r * g.r, 1.0), minf(p.g * g.g, 1.0), minf(p.b * g.b, 1.0), 1.0))


static func _look(im: Image, dots: Dictionary, head: String) -> Dictionary:
	var nose := spot(head, "nose")
	var eye := spot(head, "eye_r")
	var skin := Vector3.ZERO
	var n := 0
	var dark: Array[Color] = []
	var iris := Color(0, 0, 0)
	for y in SIDE:
		for x in SIDE:
			var at := Vector2(x, y) / SIDE
			var c := im.get_pixel(x, y)
			if c.a < 0.5:
				continue
			var ring := minf(at.distance_to(eye), at.distance_to(spot(head, "eye_l"))) * SIDE
			if ring > 2.0 and ring < 5.5 and absf(at.y - eye.y) * SIDE < 3.0:                 # round the pupil
				iris += c.srgb_to_linear()
			if absf(absf(at.x - 0.5) - 0.17) < 0.045 and absf(at.y - nose.y + 0.02) < 0.035:      # under the eyes: no beard there
				var l := c.srgb_to_linear()
				skin += Vector3(l.r, l.g, l.b)
				n += 1
			elif absf(absf(at.x - 0.5) - (eye.x - 0.5)) < 0.08 and at.y > eye.y - 0.15 and at.y < eye.y - 0.045:
				dark.append(c)
	skin = skin / n if n > 0 else Vector3(0.6, 0.35, 0.25)
	dark.sort_custom(func(a: Color, b: Color) -> bool: return a.get_luminance() < b.get_luminance())
	var hair := Vector3(0.15, 0.1, 0.07)
	if dark.size() > 40:                         # the eyebrows: the darkest bit over the eyes
		hair = Vector3.ZERO
		for c in dark.slice(0, dark.size() / 8):
			hair += Vector3(c.r, c.g, c.b) / (dark.size() / 8)
	var eyes: float = (dots.eye_r - dots.eye_l as Vector2).length()
	var down: Vector2 = dots.chin - (dots.eye_l + dots.eye_r) * 0.5
	var mine := spot(head, "chin").y - eye.y
	# half of it: a selfie from close by makes the middle of a face look bigger than it is
	var longer := down.length() / eyes * (eye.x - spot(head, "eye_l").x) - mine
	return {"pic": Marshalls.raw_to_base64(im.save_webp_to_buffer(true, 0.88)), "tone": "#" + Color(skin.x, skin.y, skin.z).linear_to_srgb().to_html(false), "hair": "#" + Color(hair.x, hair.y, hair.z).to_html(false),
		"long": snappedf(clampf(longer * 0.5 / float(fit.heads[head].shapes.long[1]), -0.6, 1.0), 0.05), "square": 0.3, "eyes": "blue" if iris.b > iris.r * 0.9 else "brown"}


## A thin plate that goes through all the dots and is as smooth as it can be in between. [weights x, weights y]
static func _bend(from: Array[Vector2], to: Array[Vector2]) -> Array:
	var n := from.size()
	var m := n + 3
	var rows := []
	for r in m:
		var row := PackedFloat64Array()
		row.resize(m + 2)
		if r < n:
			for c in n:
				row[c] = _plate(from[r].distance_to(from[c])) + (0.0004 if r == c else 0.0)
			row[n] = 1.0
			row[n + 1] = from[r].x
			row[n + 2] = from[r].y
			row[m] = to[r].x
			row[m + 1] = to[r].y
		else:
			for c in n:
				row[c] = [1.0, from[c].x, from[c].y][r - n]
		rows.append(row)
	for c in m:
		var best := c
		for r in range(c, m):
			if absf(rows[r][c]) > absf(rows[best][c]):
				best = r
		var top: PackedFloat64Array = rows[best]
		rows[best] = rows[c]
		if absf(top[c]) < 1e-12:
			top[c] = 1e-12
		var div := top[c]
		for k in range(c, m + 2):
			top[k] /= div
		rows[c] = top
		for r in m:
			if r != c:
				var row: PackedFloat64Array = rows[r]
				var by := row[c]
				if by != 0.0:
					for k in range(c, m + 2):
						row[k] -= by * top[k]
					rows[r] = row
	return [rows.map(func(r: PackedFloat64Array) -> float: return r[m]), rows.map(func(r: PackedFloat64Array) -> float: return r[m + 1])]


static func _plate(r: float) -> float:
	return r * r * log(r) if r > 1e-6 else 0.0


static func _at(bend: Array, from: Array[Vector2], p: Vector2) -> Vector2:
	var n := from.size()
	var out := Vector2(bend[0][n] + bend[0][n + 1] * p.x + bend[0][n + 2] * p.y, bend[1][n] + bend[1][n + 1] * p.x + bend[1][n + 2] * p.y)
	for k in n:
		var u := _plate(p.distance_to(from[k]))
		out += Vector2(bend[0][k], bend[1][k]) * u
	return out


# ---------------------------------------------------------------- keeping it, and putting it on
static func texture(face: Dictionary) -> Texture2D:
	var id: int = (face.pic as String).hash()
	if not _made.has(id):
		if _made.size() > 40:
			_made.clear()
		var im := Image.new()
		var raw := Marshalls.base64_to_raw(face.pic)
		if not Picture.safe(raw) or im.load_webp_from_buffer(raw) != OK:
			return null
		im.convert(Image.FORMAT_RGBA8)
		im.generate_mipmaps()
		_made[id] = ImageTexture.create_from_image(im)
	return _made[id]


static func map_of(head: String) -> Texture2D:
	if not _made.has(head):
		_made[head] = ImageTexture.create_from_image(load("res://assets/look/face_map_%s.res" % head) as Image)
	return _made[head]


## What the skin shader needs. skin: which of the usual skins is underneath, so neck and ears can be brought to the same colour.
static func wear(face: Dictionary, head: String, skin: int, mirrored: bool) -> Dictionary:
	var pic := texture(face)
	if pic == null:
		return {}
	var t := Color(face.tone as String).srgb_to_linear()
	var b: Array = fit.heads[head].skins[skin % (fit.heads[head].skins as Array).size()]
	var usual := Color(b[0] * 0.71, b[1] * 0.60, b[2] * 0.57)      # as bright as that skin is on everybody else
	var bright := clampf(lerpf(1.0, usual.get_luminance() / maxf(t.get_luminance(), 0.01), 0.5), 0.7, 1.4)
	var tone := Color(clampf(t.r * bright / b[0], 0.05, 4.0), clampf(t.g * bright / b[1], 0.05, 4.0), clampf(t.b * bright / b[2], 0.05, 4.0))
	return {"face_on": 1.0, "face_pic": pic, "face_map": map_of(head), "face_part": Vector4(fit.part[0], fit.part[1], fit.part[2], fit.part[3]), "face_bright": bright, "face_flip": 1.0 if mirrored else 0.0, "tone": tone.linear_to_srgb()}


## The usual skin that's closest, to start with.
static func nearest_skin(face: Dictionary, head: String) -> int:
	var t := Color(face.tone as String).srgb_to_linear()
	var best := 0
	var least := 1e9
	for k in (fit.heads[head].skins as Array).size():
		var b: Array = fit.heads[head].skins[k]
		var gap := absf(log(maxf(t.get_luminance(), 0.01) / Color(b[0] * 0.71, b[1] * 0.60, b[2] * 0.57).get_luminance()))
		if gap < least - 0.05:
			least = gap
			best = k
	return best
