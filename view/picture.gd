class_name Picture
extends RefCounted
## Somebody's own picture as a team logo. Kept as a small WebP in the team's file, so it goes wherever the team goes, also to a friend online.
## A logo with a picture has "pic" (the WebP as text) and "cut" (take the plain background out: 0 no, 1 around it, 2 everywhere).

const SIDE := 256                       # it's never shown much bigger than this
const NEAR := 0.17                      # how close to the background's colour still counts as background
static var _made := {}                  # what's been worked out already


## A picture file as the text to keep, or "" if it isn't one.
static func from_file(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() > 60_000_000 or f.get_length() < 16:
		return ""
	return from_bytes(f.get_buffer(f.get_length()))


## Goes by what's in the file, not by its name.
static func from_bytes(raw: PackedByteArray) -> String:
	var im := unpack(raw)
	if im == null:
		return ""
	im.convert(Image.FORMAT_RGBA8)
	var box := im.get_used_rect()                    # see-through edges don't count
	if box.size.x < 1 or box.size.y < 1:
		return ""
	im = im.get_region(box)
	var k := float(SIDE) / maxi(box.size.x, box.size.y)
	im.resize(maxi(roundi(box.size.x * k), 1), maxi(roundi(box.size.y * k), 1), Image.INTERPOLATE_LANCZOS if k < 1.0 else Image.INTERPOLATE_CUBIC)
	for q: float in [0.92, 0.8, 0.6, 0.4, 0.2]:      # nearly always fits the first time
		var out := Marshalls.raw_to_base64(im.save_webp_to_buffer(true, q))
		if out.length() <= Teams.PIC_MOST:
			return out
	return ""


## The picture in a file, the right way up, or null.
static func unpack(raw: PackedByteArray) -> Image:
	var im := Image.new()
	var bad := ERR_FILE_UNRECOGNIZED
	if raw.size() < 16:
		return null
	if raw[0] == 0x89 and raw[1] == 0x50:
		bad = im.load_png_from_buffer(raw)
	elif raw[0] == 0xFF and raw[1] == 0xD8:
		bad = im.load_jpg_from_buffer(raw)
	elif raw.slice(0, 4).get_string_from_ascii() == "RIFF" and raw.slice(8, 12).get_string_from_ascii() == "WEBP":
		bad = im.load_webp_from_buffer(raw)
	elif raw[0] == 0x42 and raw[1] == 0x4D:
		bad = im.load_bmp_from_buffer(raw)
	if bad != OK or im.is_empty():
		return null
	match turned(raw):
		2: im.flip_x()
		3: im.rotate_180()
		4: im.flip_y()
		5:
			im.rotate_90(CLOCKWISE)
			im.flip_x()
		6: im.rotate_90(CLOCKWISE)
		7:
			im.rotate_90(COUNTERCLOCKWISE)
			im.flip_x()
		8: im.rotate_90(COUNTERCLOCKWISE)
	return im


## Phones save photos lying on their side, with a note in the file that says which way is up (1 to 8, 1 = as it is).
static func turned(raw: PackedByteArray) -> int:
	if raw.size() < 40 or raw[0] != 0xFF or raw[1] != 0xD8:
		return 1
	var at := 2
	while at + 4 < raw.size() and raw[at] == 0xFF and raw[at + 1] != 0xDA:
		var long := (raw[at + 2] << 8) + raw[at + 3]
		if raw[at + 1] == 0xE1 and at + 18 < raw.size() and raw.slice(at + 4, at + 8).get_string_from_ascii() == "Exif":
			var t := at + 10
			var small := raw[t] == 0x49                # which end of a number comes first
			var two := func(o: int) -> int: return 0 if o + 1 >= raw.size() else (raw[o] + (raw[o + 1] << 8) if small else (raw[o] << 8) + raw[o + 1])
			var dir: int = t + (two.call(t + 4) + (two.call(t + 6) << 16) if small else (two.call(t + 4) << 16) + two.call(t + 6))
			for k in mini(two.call(dir), 64):
				if two.call(dir + 2 + k * 12) == 0x0112:
					return clampi(two.call(dir + 2 + k * 12 + 8), 1, 8)
			return 1
		at += 2 + long
	return 1


## Is it a small WebP? Looked up in the file itself before anything is unpacked, because it can come from another PC.
static func safe(raw: PackedByteArray) -> bool:
	if raw.size() < 30 or raw.slice(0, 4).get_string_from_ascii() != "RIFF" or raw.slice(8, 12).get_string_from_ascii() != "WEBP":
		return false
	var w := 0
	var h := 0
	match raw.slice(12, 16).get_string_from_ascii():
		"VP8X":
			w = 1 + raw[24] + (raw[25] << 8) + (raw[26] << 16)
			h = 1 + raw[27] + (raw[28] << 8) + (raw[29] << 16)
		"VP8 ":
			w = (raw[26] + (raw[27] << 8)) & 0x3FFF
			h = (raw[28] + (raw[29] << 8)) & 0x3FFF
		"VP8L":
			var bits := raw.decode_u32(21)
			w = 1 + (bits & 0x3FFF)
			h = 1 + ((bits >> 14) & 0x3FFF)
	return w > 0 and h > 0 and w <= SIDE and h <= SIDE


## Ready to draw, or null if the text isn't a picture after all.
static func texture(g: Dictionary) -> Texture2D:
	var id := key(g)
	if not _made.has(id):
		if _made.size() > 60:
			_made.clear()
		_made[id] = _unpack(g)
	return _made[id]


static func key(g: Dictionary) -> String:
	return "%d %d" % [str(g.get("pic", "")).hash(), int(g.get("cut", 0))]


static func _unpack(g: Dictionary) -> Texture2D:
	var raw := Marshalls.base64_to_raw(g.pic)
	var im := Image.new()
	if not safe(raw) or im.load_webp_from_buffer(raw) != OK or im.get_width() > SIDE or im.get_height() > SIDE:
		return null
	im.convert(Image.FORMAT_RGBA8)
	if int(g.get("cut", 0)) > 0:
		cut_out(im, int(g.cut) > 1)
	var box := im.get_used_rect()
	if box.size.x < 2 or box.size.y < 2:
		return null
	im = im.get_region(box)
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)


## The colour behind it, if there's one plain colour all the way round. Null if there isn't.
static func behind(im: Image) -> Variant:
	var w := im.get_width() - 1
	var h := im.get_height() - 1
	var all: Array[Color] = []
	for n in 24:
		var t := n / 23.0
		for at: Vector2i in [Vector2i(roundi(w * t), 0), Vector2i(roundi(w * t), h), Vector2i(0, roundi(h * t)), Vector2i(w, roundi(h * t))]:
			all.append(im.get_pixelv(at))
	var best := all[0]
	var most := -1
	for c in all.slice(0, 40):
		var n := all.filter(func(o: Color) -> bool: return _far(o, c) < NEAR and o.a > 0.5).size()
		if n > most:
			most = n
			best = c
	return best if most > all.size() * 0.6 else null


static func _far(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


## everywhere: also the bits closed in by the picture, like the holes in letters.
static func cut_out(im: Image, everywhere: bool) -> void:
	var back: Variant = behind(im)
	if back == null:
		return
	var w := im.get_width()
	var h := im.get_height()
	var gone := PackedByteArray()
	gone.resize(w * h)
	var todo := PackedInt32Array()
	for y in h:
		for x in w:
			if everywhere or x == 0 or y == 0 or x == w - 1 or y == h - 1:
				todo.append(y * w + x)
	while not todo.is_empty():
		var at := todo[todo.size() - 1]
		todo.resize(todo.size() - 1)
		if gone[at] != 0:
			continue
		var x := at % w
		var y := at / w
		var c := im.get_pixel(x, y)
		var d := _far(c, back) if c.a > 0.1 else 0.0
		if d > NEAR:
			gone[at] = 1                                   # looked at, stays
			continue
		gone[at] = 2
		im.set_pixel(x, y, Color(c, 0.0))
		if everywhere:
			continue
		if x > 0: todo.append(at - 1)
		if x < w - 1: todo.append(at + 1)
		if y > 0: todo.append(at - w)
		if y < h - 1: todo.append(at + w)
	_soften(im, gone, back)


## The last bit of the edge is a mix of the picture and the old background: work out how much of each, so there's no pale rim left.
static func _soften(im: Image, gone: PackedByteArray, back: Color) -> void:
	var w := im.get_width()
	var h := im.get_height()
	var from := im.duplicate() as Image
	for y in h:
		for x in w:
			if gone[y * w + x] == 2:
				continue
			var rim := false
			var full := from.get_pixel(x, y)                # the strongest colour close by is the picture itself
			var far := _far(full, back)
			for dy in range(maxi(-2, -y), mini(3, h - y)):
				for dx in range(maxi(-2, -x), mini(3, w - x)):
					if gone[(y + dy) * w + x + dx] == 2:
						rim = true
						continue
					var o := from.get_pixel(x + dx, y + dy)
					var d := _far(o, back)
					if o.a > 0.9 and d > far:
						far = d
						full = o
			if rim and far > 0.01:
				var c := from.get_pixel(x, y)
				var part := clampf(_far(c, back) / far, 0.0, 1.0)
				im.set_pixel(x, y, Color(full, c.a * part) if part < 0.97 else c)
