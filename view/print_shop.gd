class_name PrintShop
extends Node
## Prints names, numbers and crests for jerseys. Each picture is drawn once, then shared.

const MOST := 140                       # about 1.5 MB each
const MOST_PHONE := 50                  # two whole teams and the referees, and then some (D322)
const AT_ONCE := 6                      # a phone draws this many in one go: all of them at the same time takes a lot of memory that it never gets back
static var _done := {}
static var _me: PrintShop
var _queue: Array = []
var _busy := false


static func order(m: ShaderMaterial, f: Figure) -> void:
	var last := Teams.last_name(f.called).to_upper()
	var key := "%s|%d|%s|%s|%s|%s|%s" % [last, f.number, f.team_short, f.shirt.to_html(), f.trim.to_html(), Logo.key(f.look.logo), f.letter]
	if _done.has(key):
		m.set_shader_parameter("print", _done[key])
		return
	if DisplayServer.get_name() == "headless" or not f.is_inside_tree():
		return
	if _me == null or not is_instance_valid(_me):
		_me = PrintShop.new()
		_me.process_mode = Node.PROCESS_MODE_ALWAYS
		f.get_tree().root.add_child.call_deferred(_me)
	_me._queue.append([key, m, last, f.number, f.team_short, f.shirt, f.trim, f.look.logo, f.letter])


func _process(_dt: float) -> void:
	if _busy or _queue.is_empty():
		return
	_busy = true
	var phone := OS.has_feature("mobile")
	var jobs := _queue.slice(0, AT_ONCE) if phone else _queue.duplicate()
	_queue = _queue.slice(jobs.size())
	var views := []
	var made := {}
	for j: Array in jobs:                          # draw them all in one go
		if _done.has(j[0]) or made.has(j[0]):
			continue
		made[j[0]] = true
		var v := SubViewport.new()
		v.size = Vector2i(384, 768)
		v.transparent_bg = true
		v.render_target_update_mode = SubViewport.UPDATE_ONCE
		add_child(v)
		_draw(v, j)
		views.append([j[0], v])
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	for one: Array in views:
		var im: Image = (one[1] as SubViewport).get_texture().get_image()
		im.generate_mipmaps()
		_done[one[0]] = ImageTexture.create_from_image(im)
		if _done.size() > (MOST_PHONE if phone else MOST):                    # jerseys still being worn keep their own hold on the picture
			_done.erase(_done.keys()[0])
		one[1].queue_free()
	for j: Array in jobs:
		if _done.has(j[0]):
			(j[1] as ShaderMaterial).set_shader_parameter("print", _done[j[0]])
	_busy = false


func _draw(v: SubViewport, j: Array) -> void:
	var shirt: Color = j[5]
	var trim: Color = j[6]
	var ink := trim
	if absf(ink.get_luminance() - shirt.get_luminance()) < 0.22:
		ink = Color(0.97, 0.97, 0.95) if shirt.get_luminance() < 0.5 else Color(0.04, 0.05, 0.08)
	var edge := Color(0.03, 0.035, 0.05) if ink.get_luminance() > 0.3 else Color(0.97, 0.97, 0.97)
	var block := load("res://assets/fonts/Graduate-Regular.ttf")
	if j[3] > 0:
		_word(v, str(j[3]), block, 235, ink, edge, 22, Rect2(-60, 92, 504, 290))
	if j[2] != "":
		var thin: Font = load("res://assets/fonts/BarlowCondensed-Bold.ttf")
		var room := 230.0 + clampf(len(j[2]) - 9, 0, 6) * 7.0       # a long name goes wider, then gets smaller, then gets squeezed
		var px := Style.fit(thin, j[2], 74, room, 44)
		_word(v, j[2], thin, px, ink, edge, 10 if px > 60 else 6, Rect2(-60, 18, 504, 84), room / maxf(room, thin.get_string_size(j[2], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x))
	if j[4] != "":
		var badge := Logo.new()
		var wide := 352.0 if int((j[7] as Dictionary).sign) == 19 else 296.0 if (j[7] as Dictionary).has("under") else 256.0      # words need the room
		badge.position = Vector2(192 - wide * 0.5, 384 + 174 - wide * 0.5)
		badge.size = Vector2(wide, wide)
		v.add_child(badge)
		badge.show_logo(j[7], j[4])
	if j[8] != "":                                 # captain and assistants
		_word(v, j[8], block, 64, ink, edge, 10, Rect2(268, 372, 80, 80))


func _word(v: SubViewport, what: String, font: Font, size: int, ink: Color, edge: Color, line: int, at: Rect2, squeeze := 1.0) -> void:
	var l := Label.new()
	l.text = what
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", ink)
	l.add_theme_color_override("font_outline_color", edge)
	l.add_theme_constant_override("outline_size", line)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size = Vector2(at.size.x / squeeze, at.size.y)
	l.scale.x = squeeze
	l.position = at.position
	v.add_child(l)

