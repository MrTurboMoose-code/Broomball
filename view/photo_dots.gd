class_name PhotoDots
extends Control
## The photo with eight dots to drag onto the face. While a dot is held, a round window shows what's under the finger.

signal moved
var photo: Image
var head := "m"
var dots := {}
var touched: Array = []
var names: Dictionary
var _tex: Texture2D
var _held := ""
var _off := Vector2.ZERO
var _fresh := false                 # just picked up, not moved yet


func show_photo(im: Image, start: Dictionary) -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	photo = im
	_tex = ImageTexture.create_from_image(im)
	dots = start
	queue_redraw()


func _box() -> Rect2:
	var s := Vector2(photo.get_size())
	var k := minf(size.x / s.x, size.y / s.y)
	return Rect2((size - s * k) * Vector2(0.0, 0.5), s * k)


func _on(id: String) -> Vector2:
	var b := _box()
	return b.position + (dots[id] as Vector2) * b.size.x / photo.get_width()


func _gui_input(e: InputEvent) -> void:
	if photo == null:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:                            # beside the dots, a finger still scrolls the page
			_held = ""
			var best := 46.0
			for id: String in dots:
				if _on(id).distance_to(e.position) < best:
					best = _on(id).distance_to(e.position)
					_held = id
			if _held != "":
				_off = _on(_held) - e.position
				_fresh = true
				accept_event()
		elif _held != "":
			_held = ""
			moved.emit()
			accept_event()
		queue_redraw()
	elif e is InputEventMouseMotion and _held != "":
		var b := _box()
		if _fresh:                               # Android keeps the first bit of a finger's move to itself: go on from there, or the dot jumps
			_fresh = false
			_off = _on(_held) - e.position
		dots[_held] = ((e.position + _off - b.position) * photo.get_width() / b.size.x).clamp(Vector2.ZERO, Vector2(photo.get_size()))
		if not _held in touched:
			touched.append(_held)
		if _held.begins_with("eye") and (dots.eye_r as Vector2).x - (dots.eye_l as Vector2).x > 8.0:
			dots = PhotoFace.follow(dots, head, touched)
		queue_redraw()
		accept_event()


func _draw() -> void:
	if photo == null:
		return
	var b := _box()
	draw_texture_rect(_tex, b, false)
	for id: String in dots:
		var p := _on(id)
		draw_circle(p, 9.0, Color(0, 0, 0, 0.45))
		draw_arc(p, 9.0, 0, TAU, 24, Style.HOT if id == _held else Color.WHITE, 2.5, true)
		draw_circle(p, 2.0, Style.HOT if id == _held else Color.WHITE)
	if _held != "":
		var side := 130.0
		var at := Vector2(b.end.x + 12.0, b.position.y)                     # beside the photo if there's room, or in the far corner
		if at.x + side > size.x:
			at = Vector2(b.end.x - side, b.position.y) if _on(_held).x < b.get_center().x else b.position
		var w := side / 3.0 * photo.get_width() / b.size.x                  # three times as big
		draw_texture_rect_region(_tex, Rect2(at, Vector2(side, side)), Rect2((dots[_held] as Vector2) - Vector2(w, w) * 0.5, Vector2(w, w)))
		draw_rect(Rect2(at, Vector2(side, side)), Color.WHITE, false, 3.0)
		var mid := at + Vector2(side, side) * 0.5
		draw_line(mid - Vector2(12, 0), mid + Vector2(12, 0), Style.HOT, 2.0)
		draw_line(mid - Vector2(0, 12), mid + Vector2(0, 12), Style.HOT, 2.0)
		draw_string(Style.font("bold"), at + Vector2(4, side + 20), names[_held], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
