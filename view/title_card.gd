class_name TitleCard
extends Control
## The writing over a cutscene, like on TV: who's playing, who's lining up, the score, who won.

var main: Node3D
var _mode := ""
var _in := 0.0
var _k := 0                              # which team
var _tag := ""                           # the small line on top
var _event := ""
var _big := ""
var _line := ""
var _crests: Array[Logo] = []


func set_up(m: Node3D, event: String) -> void:
	main = m
	_event = event
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for k in 2:
		var l := Logo.new()
		l.size = Vector2(108, 108)
		l.visible = false
		add_child(l)
		l.show_logo(Wardrobe.team(main.sim.m.teams[k]).logo, main.sim.m.teams[k].short)
		_crests.append(l)


func _put(mode: String, tag: String) -> void:
	if mode != _mode:
		_in = 0.0
	_mode = mode
	_tag = tag


func clear() -> void: _put("", "")
func show_match() -> void: _put("match", _event)


func show_team(k: int) -> void:
	_in = 0.0
	_k = k
	_put("team", _event)


func show_score() -> void:
	var g: Match = main.sim.m
	_put("score", main.text.scenes.final_score_ot if g.half > 2 else main.text.scenes.final_score)


func show_winner(k: int, cup: bool) -> void:
	_k = k
	_big = (main.text.scenes.cup if cup else main.text.scenes.win).format({"team": (main.sim.m.teams[k].name as String).to_upper()})
	_put("winner", _event)


## A penalty or an injury: what it was, who, and one more line.
func show_call(k: int, what: String, line: String, who: String) -> void:
	_in = 0.0
	_k = k
	_big = what
	_line = line
	_put("call", who)


func _process(dt: float) -> void:
	_in = move_toward(_in, 1.0, dt * 2.6)
	queue_redraw()


func _draw() -> void:
	var s := get_viewport_rect().size
	var side := maxf(s.x * 0.03, 34.0)
	var skip: String = main.text.scenes.skip_touch if main.controls.by_touch() else main.text.scenes.skip
	var f := Style.font("medium")
	var w := f.get_string_size(skip, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
	draw_string(f, Vector2(s.x - side - w + 1, s.y - 21), skip, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(0, 0, 0, 0.6))
	draw_string(f, Vector2(s.x - side - w, s.y - 22), skip, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(1, 1, 1, 0.75))
	for l in _crests:
		l.visible = false
	var e := 1.0 - pow(1.0 - _in, 3.0)
	match _mode:
		"match", "score": _versus(s, e)
		"team": _one(s, e)
		"winner", "call": _winner(s, e)


## A slanted strip.
func _slab(x: float, y: float, w: float, h: float, c: Color) -> void:
	if w < 2.0: return
	var n := h * 0.17
	draw_colored_polygon(PackedVector2Array([Vector2(x + n, y), Vector2(x + w + n, y), Vector2(x + w, y + h), Vector2(x, y + h)]), c)


## Words made to fit a width.
func _fit(what: String, at: Vector2, w: float, size: int, c: Color, right := false, face := "bold") -> void:
	var f := Style.font(face)
	while size > 14 and f.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > w:
		size -= 1
	draw_string(f, at, what, HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT, w, size, c)


func _crest(k: int, at: Vector2, e: float) -> void:
	_crests[k].visible = true
	_crests[k].position = at
	_crests[k].modulate.a = clampf(e * 2.0 - 1.0, 0.0, 1.0)


func _top_tag(mid: float, y: float, e: float) -> void:
	if _tag == "": return
	var f := Style.font("big")
	var w := f.get_string_size(_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x + 46.0
	_slab(mid - w * 0.5 * e, y - 36, w * e, 36, Style.HOT)
	if e > 0.75:
		draw_string(f, Vector2(mid - w * 0.5 + 25, y - 9), _tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, Color(Style.INK, e * 4.0 - 3.0))


## Both teams, with VS or the score in the middle.
func _versus(s: Vector2, e: float) -> void:
	var g: Match = main.sim.m
	var wide := minf(590.0, s.x * 0.38)
	var y := s.y - 206.0
	var mid := s.x * 0.5
	var a := clampf(e * 3.0 - 2.0, 0.0, 1.0)
	_slab(mid - wide * e + 4, y + 5, wide * 2.0 * e, 112, Color(0, 0, 0, 0.35))
	_slab(mid - wide * e, y, wide * 2.0 * e, 112, Color(Style.INK, 0.95))
	for k in 2:
		var c := Color(g.teams[k].shirt as String)
		var x := mid - wide * e if k == 0 else mid + (wide - 140.0) * e
		_slab(x, y, 140.0 * e, 112, c)
		_crest(k, Vector2(x + 25, y + 2), e)
		var room := wide - 140.0 - 100.0
		var at := Vector2(mid - wide + 158, y + 70) if k == 0 else Vector2(mid + 78, y + 70)
		var lost: bool = _mode == "score" and g.won_by == 1 - k
		_fit((g.teams[k].name as String).to_upper(), at, room, 40, Color(Style.DIM if lost else Color.WHITE, a), k == 1)
	_slab(mid - wide * e, y + 112, wide * 2.0 * e, 6, Style.HOT)
	var f := Style.font("big")
	var what: String = "%d - %d" % g.result() if _mode == "score" else main.text.scenes.versus
	var size := 60 if _mode == "score" else 52
	var w := f.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(f, Vector2(mid - w * 0.5, y + 76), what, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(Style.HOT, a))
	_top_tag(mid, y, e)


## One team lining up: who's captain and who's in net.
func _one(s: Vector2, e: float) -> void:
	var team: Dictionary = main.sim.m.teams[_k]
	var wide := minf(760.0, s.x * 0.6)
	var x := maxf(s.x * 0.05, 60.0)
	var y := s.y - 206.0
	var a := clampf(e * 3.0 - 2.0, 0.0, 1.0)
	_slab(x + 4, y + 5, wide * e, 112, Color(0, 0, 0, 0.35))
	_slab(x, y, wide * e, 112, Color(Style.INK, 0.95))
	_slab(x, y, minf(140.0, wide * e), 112, Color(team.shirt as String))
	_slab(x, y + 112, wide * e, 6, Style.HOT)
	_crest(_k, Vector2(x + 25, y + 2), e)
	_fit((team.name as String).to_upper(), Vector2(x + 164, y + 54), wide - 190, 48, Color(1, 1, 1, a))
	var c: Dictionary = team.players[0]
	_fit((main.text.scenes.line_up as String).format({"cn": int(c.number), "captain": c.name, "gn": int(team.goalie.number), "goalie": team.goalie.name}), Vector2(x + 162, y + 92), wide - 190, 25, Color(Style.DIM, a), false, "medium")


func _winner(s: Vector2, e: float) -> void:
	var team: Dictionary = main.sim.m.teams[_k]
	var g: Match = main.sim.m
	var called := _mode == "call"
	var wide := minf(780.0 if called else 980.0, s.x * 0.74)
	var x := (s.x - wide) * 0.5
	var y := s.y - 206.0
	var a := clampf(e * 3.0 - 2.0, 0.0, 1.0)
	_slab(x + 4, y + 5, wide * e, 112, Color(0, 0, 0, 0.35))
	_slab(x, y, wide * e, 112, Color(Style.INK, 0.95))
	_slab(x, y, minf(140.0, wide * e), 112, Color(team.shirt as String))
	_slab(x, y + 112, wide * e, 6, Style.HOT)
	_crest(_k, Vector2(x + 25, y + 2), e)
	_fit(_big, Vector2(x + 164, y + 56), wide - 195, 50, Color(1, 1, 1, a), false, "big")
	_fit(_line if called else "%s  %d  -  %d  %s" % [g.teams[0].name, g.score[0], g.score[1], g.teams[1].name], Vector2(x + 162, y + 94), wide - 195, 25, Color(Style.DIM, a), false, "medium")
	_top_tag(s.x * 0.5, y, e)
