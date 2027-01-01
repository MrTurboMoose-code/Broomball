class_name Menu
extends CanvasLayer
## The menus. A computer game plays behind them.

var _films := []                           # the Save Video buttons: [button, which highlight]
var main: Node3D
var t: Dictionary
var page := ""
var _root: Control
var _col: VBoxContainer
var _note: Label
var _code: LineEdit
var _host_box: VBoxContainer
var _near_box: VBoxContainer
var _near: Nearby
var _duel: Duel
var _names: Array[Label] = []
var _people: Array[VBoxContainer] = []
var maker: Creator
var _soon := -1.0
var _turn: Label
var _shade: ColorRect
var _mid: Control


func _ready() -> void:
	PhoneCamera.tidy()                           # a photo from the camera never stays behind
	t = main.text.menu
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	Style.use()
	var bg := TextureRect.new()                 # dark on the left where the words are, clear on the right where the game is
	var g := GradientTexture2D.new()
	g.fill_to = Vector2(1, 0)
	g.gradient = Gradient.new()
	g.gradient.offsets = PackedFloat32Array([0.0, 0.42, 0.75, 1.0])
	g.gradient.colors = PackedColorArray([Color(0.02, 0.03, 0.06, 0.95), Color(0.02, 0.03, 0.06, 0.86), Color(0.02, 0.03, 0.06, 0.30), Color(0.02, 0.03, 0.06, 0.10)])
	bg.texture = g
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root = bg
	_shade = ColorRect.new()                    # a calm background behind whoever you're making
	_shade.color = Color(0.05, 0.07, 0.11, 0.80)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(_shade)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_duel = Duel.new()
	bg.add_child(_duel)
	_duel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_duel.anchor_left = 0.53
	_duel.offset_top = 40
	_duel.offset_bottom = -90
	for k in 2:
		var l := Label.new()
		l.add_theme_font_override("font", Style.font("big"))
		l.add_theme_font_size_override("font_size", 28)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bg.add_child(l)
		l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		l.anchor_top = 1.0
		l.offset_top = -92
		l.offset_bottom = -48
		l.anchor_left = 0.545 if k == 0 else 0.775
		l.anchor_right = 0.755 if k == 0 else 0.985
		_names.append(l)
	_turn = Label.new()
	_turn.text = t.turn
	_turn.add_theme_font_size_override("font_size", 16)
	_turn.modulate.a = 0.6
	_turn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bg.add_child(_turn)
	_turn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_turn.anchor_left = 0.53
	_turn.anchor_top = 1.0
	_turn.offset_top = -40
	for k in 2:                                  # who's playing on each team, standing on its name
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_END
		v.add_theme_constant_override("separation", 5)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.add_child(v)
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		v.offset_top = 40
		v.offset_bottom = -100
		v.anchor_left = _names[k].anchor_left
		v.anchor_right = _names[k].anchor_right
		_people.append(v)
	maker = Creator.new(self)
	var mid := MarginContainer.new()
	bg.add_child(mid)
	_mid = mid
	mid.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	mid.add_theme_constant_override("margin_left", 64)
	_col = VBoxContainer.new()
	_col.alignment = BoxContainer.ALIGNMENT_CENTER
	_col.add_theme_constant_override("separation", 12)
	if main.phone:                               # rows are taller there, so long pages scroll
		var roll := ScrollContainer.new()
		roll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		roll.follow_focus = true
		roll.set_deferred("scroll_deadzone", 12)
		roll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER      # a finger scrolls it; the bar was a gray line across the players (playtest, R42)
		mid.add_child(roll)
		mid.add_theme_constant_override("margin_left", 64 + int(main.hud.touch.inset.x))
		mid.add_theme_constant_override("margin_top", 14)
		mid.add_theme_constant_override("margin_bottom", 14)
		_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
		roll.add_child(_col)
	else:
		mid.add_child(_col)


func open(which: String) -> void:
	visible = true
	page = which
	for c in _col.get_children():
		_col.remove_child(c)
		c.queue_free()
	_note = null
	_host_box = null
	_near_box = null
	if _near:
		_near.close()
		_near = null
	_team_picks.clear()
	_hits = {}
	_ask = {}
	if _shown_keys:
		_shown_keys.queue_free()
		_shown_keys = null
	_col.add_theme_constant_override("separation", 5 if which == "home" else 3 if which in ["settings", "controls"] else (2 if main.phone else 4) if which in ["host", "quick", "couch"] else 7 if which in ["season", "cup"] else 12)      # the long ones
	main.fit_teams(which in TWO_TEAMS)
	call("_" + which)
	if main.phone:
		_for_thumbs()
		var roll: ScrollContainer = _col.get_parent()
		roll.scroll_vertical = 0
		roll.queue_sort.call_deferred()
	elif which == "settings":                        # a lot of rows: a little lower, so they all fit
		for c: Control in _col.find_children("*", "Control", true, false):
			if c.custom_minimum_size.y >= 40.0:
				c.custom_minimum_size.y = 37.0
	_beside()
	var rolls := _mid.find_children("*", "ScrollContainer", true, false)
	for r: ScrollContainer in rolls:                 # nothing has its place yet, so there's nothing to scroll to
		r.follow_focus = false
		MoreBelow.on(r)
	for c in _col.find_children("*", "Button", true, false):
		if not c.has_meta("small"):
			(c as Button).grab_focus()
			break
	for r: ScrollContainer in rolls:
		r.follow_focus = true


## Big enough for a finger.
func _for_thumbs() -> void:
	var tall: float = main.hud.touch.set_up.row_height
	for c: Control in _col.find_children("*", "BaseButton", true, false) + _col.find_children("*", "LineEdit", true, false) + _col.find_children("*", "HSlider", true, false):
		var s := c.custom_minimum_size
		if c is BaseButton:                       # a finger that starts on a button can still scroll the page
			c.mouse_filter = Control.MOUSE_FILTER_PASS
		c.custom_minimum_size = s * 1.6 if s.x > 0.0 and s.x < 40.0 else Vector2(maxf(s.x, tall), maxf(s.y, tall))


func close() -> void:
	visible = false
	if _near:
		_near.close()
		_near = null
	get_viewport().gui_release_focus()


func _unhandled_input(e: InputEvent) -> void:
	if visible and page != "home" and e.is_action_pressed("ui_cancel"):
		match page:
			"create": open("home")
			"my_players", "my_teams": open("create")
			"season_people", "season_rules": open(_which)
			"controls": open("settings")
			"player": maker.leave_player()
			"photo": open("player")
			"team": maker.leave_team()
			_: _go_home()
		get_viewport().set_input_as_handled()


func _go_home() -> void:
	if main.net:
		main.net.close()
		main.net = null
	open("home")


## What's shown on the right for this page.
func _beside() -> void:
	_soon = -1.0
	var making := page in ["player", "team", "photo"]
	_show_teams(page in TWO_TEAMS)
	show_people()
	if page == "lobby":
		show_lobby()
	if page in ["season", "cup"]:
		var s: Season = main.get(page)
		if s == null:
			_show_just_mine()
		elif s.foe() != "":
			_show_pair(main._with_own(s.book[s.d.mine], true), main._with_own(s.book[s.foe()], false))
	_turn.visible = making
	_shade.visible = making or page == "controls"
	if making:
		_duel.visible = true
		maker.show_on(_duel, page)


## Something was changed in the creator: dress the figure again, but not for every little move of the mouse.
func redraw_soon() -> void:
	if _soon < 0.0:
		_soon = 0.12


func typing() -> bool:
	return DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD) and DisplayServer.virtual_keyboard_get_height() > 10


func _process(dt: float) -> void:
	if main.phone and visible:                   # the phone's keyboard comes up: what you're typing in moves to the top of the screen
		var e := get_viewport().gui_get_focus_owner() as LineEdit
		var up: bool = e != null and typing()
		_mid.position.y = minf(80.0 - (e.get_global_rect().position.y - _mid.position.y), 0.0) if up else 0.0
	maker.poll(dt)
	if page == "couch" and visible:
		for k in _lit.size():
			if _lit[k] > 0.0:
				_lit[k] -= dt
				if _lit[k] <= 0.0:
					_shine(k)
	if _near:
		_near.poll(dt)
	if _soon >= 0.0 and visible:
		_soon -= dt
		if _soon < 0.0:
			_beside()


## Your friends' own teams have arrived (or gone): refresh the team choices.
func friend_teams() -> void:
	if page == "host":
		for c: Dictionary in _team_picks:
			c.opts.assign(_team_list())
		_paint_teams()
		_beside()


# ---------------------------------------------------------------- pieces
func _title(what: String, size := 34) -> void:
	var l := _text(what.to_upper(), int(size * 1.35))
	l.add_theme_font_override("font", Style.font("big"))
	var bar := ColorRect.new()                  # an orange stroke under it
	bar.color = Style.HOT
	bar.custom_minimum_size = Vector2(90, 5)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_col.add_child(bar)
	var gap := Control.new()
	gap.custom_minimum_size.y = 8
	_col.add_child(gap)


## Both teams in their uniforms, beside the choices.
func _show_teams(on: bool) -> void:
	_duel.visible = on
	for l in _names:
		l.visible = on
	if not on:
		return
	_show_hits()
	_show_pair(main.side(main.opt.team, true), main.side(main.opt.foe, false))


func _show_just_mine() -> void:
	_show_teams(true)
	_names[1].visible = false
	_duel.hide_second()


func _show_pair(h: Dictionary, a: Dictionary) -> void:
	_duel.visible = true
	for l in _names:
		l.visible = true
	var looks: Array = main.shirts(h, a)
	_duel.show_teams(looks, h, a)
	for k in 2:
		var c: Color = looks[k][0]
		_names[k].text = ((h if k == 0 else a).name as String).to_upper()
		var room: float = get_viewport().get_visible_rect().size.x * (_names[k].anchor_right - _names[k].anchor_left) - 44.0      # long names get smaller, not wider
		_names[k].add_theme_font_size_override("font_size", Style.fit(_names[k].get_theme_font("font"), _names[k].text, 28, room))
		_names[k].add_theme_stylebox_override("normal", Style.plate(c, 0.12))
		_names[k].add_theme_color_override("font_color", Style.on(c))


func _text(what: String, size := 18) -> Label:
	var l := Label.new()
	l.text = what
	l.add_theme_font_size_override("font_size", size)
	_col.add_child(l)
	return l


func _button(what: String, act: Callable, into: Control = null) -> Button:
	var b := Button.new()
	b.text = what
	b.add_theme_font_size_override("font_size", 25)
	b.custom_minimum_size = Vector2(400, 50)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(act)
	(into if into else _col).add_child(b)
	return b


## A choice with arrows either side that the menus remember. `opts` is [[value, label], ...].
func _pick(label: String, key: String, opts: Array, changed := Callable()) -> void:
	var now := [main.opt[key]]
	var again := _choose(label, opts, main.opt[key], func(v: Variant) -> void:
		var was: Variant = main.opt[key]
		main.opt[key] = v
		if key in ["team", "foe"] and page in TWO_TEAMS and main.opt.team == main.opt.foe:
			_not_twice(key, int(was))
		main.save_options()
		if changed.is_valid():
			changed.call(), now)
	if key in ["team", "foe"]:
		_team_picks.append({"key": key, "now": now, "opts": opts, "paint": again})


const TWO_TEAMS := ["quick", "host", "couch", "silly"]
var _team_picks: Array[Dictionary] = []


## A team can't play itself. Your own team swaps with the other one; the other one is stepped over.
func _not_twice(key: String, was: int) -> void:
	var n: int = main.teams.size()
	if key == "team" and main.plays(was):
		main.opt.foe = was
	else:
		var by := -1 if posmod(int(main.opt.foe) - was, n) == n - 1 else 1
		main.opt.foe = posmod(int(main.opt.foe) + by, n)
		while not main.plays(main.opt.foe) or main.opt.foe == main.opt.team:
			main.opt.foe = posmod(int(main.opt.foe) + by, n)
	_paint_teams()


func _paint_teams() -> void:
	for c: Dictionary in _team_picks:
		c.now[0] = main.opt[c.key]
		(c.paint as Callable).call()


## The same for anything: `changed` gets the new value. Gives back a way to draw it again if the choices change.
func _choose(label: String, opts: Array, value: Variant, changed: Callable, now := [null]) -> Callable:
	now[0] = value
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_col.add_child(row)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size.x = LABEL
	l.add_theme_font_size_override("font_size", 21)
	l.add_theme_color_override("font_color", Style.DIM)
	row.add_child(l)
	var chip := ColorRect.new()                 # the team's colour
	chip.custom_minimum_size = Vector2(10, 40)
	chip.color = Color.TRANSPARENT
	var val := Button.new()
	val.add_theme_font_size_override("font_size", 21)
	val.custom_minimum_size = Vector2(330, 42)
	val.clip_text = true
	var paint := func() -> void:
		for o: Array in opts:
			if o[0] == now[0]:
				val.text = o[1]
				chip.color = Color.TRANSPARENT
				if o.size() > 2:
					chip.color = o[2]
	var step := func(by: int) -> void:
		if opts.is_empty():                              # nothing to pick from (yet)
			return
		var at := 0
		for k in opts.size():
			if opts[k][0] == now[0]:
				at = k
		now[0] = opts[(at + by + opts.size()) % opts.size()][0]
		paint.call()
		changed.call(now[0])
	for by: int in [-1, 0, 1]:
		if by == 0:
			row.add_child(chip)
			val.pressed.connect(step.bind(1))
			row.add_child(val)
		else:
			var b := Button.new()
			b.text = "<" if by < 0 else ">"
			b.custom_minimum_size = Vector2(44, 44)
			b.focus_mode = Control.FOCUS_NONE
			b.set_meta("small", true)
			b.pressed.connect(step.bind(by))
			row.add_child(b)
	paint.call()
	return paint


const LABEL := 124


func _row(label: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_col.add_child(row)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size.x = LABEL
	l.add_theme_font_size_override("font_size", 21)
	l.add_theme_color_override("font_color", Style.DIM)
	row.add_child(l)
	return row


func _gap(h: float) -> void:
	var g := Control.new()
	g.custom_minimum_size.y = h
	_col.add_child(g)


## A list that scrolls when it gets long.
func _scroll(most: float) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.follow_focus = true
	MoreBelow.on(s)
	_col.add_child(s)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	v.custom_minimum_size.x = 440
	s.add_child(v)
	var fit := func() -> void: s.custom_minimum_size = Vector2(460, minf(v.get_combined_minimum_size().y, most))
	v.minimum_size_changed.connect(fit)
	return v


func _entry(label: String, now: String, most: int, changed: Callable) -> void:
	var e := LineEdit.new()
	e.text = now
	e.max_length = most
	e.select_all_on_focus = true
	e.add_theme_font_size_override("font_size", 21)
	e.custom_minimum_size = Vector2(350 if most > 3 else 90, 42)
	e.text_changed.connect(changed)
	_row(label).add_child(e)


## Little squares of colour, and a last one that opens every colour there is.
func _swatch(label: String, colours: Array, now: String, changed: Callable) -> void:
	var row := _row(label)
	var grid := GridContainer.new()
	grid.columns = 12
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 3)
	row.add_child(grid)
	var any := ColorPickerButton.new()
	var cells: Array[Button] = []
	var mark := func(c: Color) -> void:
		any.color = c
		for k in cells.size():
			var own := Color(colours[k] as String)
			var box := Style.plate(own, 0.0, 2, Vector4.ZERO)
			var on := own.is_equal_approx(c)
			box.set_border_width_all(3 if on else 1)
			box.border_color = Style.HOT if on else Color(1, 1, 1, 0.18)
			for st: String in ["normal", "hover", "pressed"]:
				cells[k].add_theme_stylebox_override(st, box)
	var ring := Style.plate(Color.TRANSPARENT, 0.0, 2, Vector4.ZERO)
	ring.set_border_width_all(3)
	ring.border_color = Color.WHITE
	for c: String in colours:
		var b := Button.new()
		b.custom_minimum_size = Vector2(26, 23)
		b.set_meta("small", true)
		b.add_theme_stylebox_override("focus", ring)
		b.pressed.connect(func() -> void:
			mark.call(Color(c))
			changed.call(c))
		grid.add_child(b)
		cells.append(b)
	any.custom_minimum_size = Vector2(50, 49)
	any.edit_alpha = false
	any.set_meta("small", true)
	any.color_changed.connect(func(c: Color) -> void:
		mark.call(c)
		changed.call("#" + c.to_html(false)))
	row.add_child(any)
	mark.call(Color(now))


func _slider(label: String, now: float, lo: float, hi: float, by: float, changed: Callable, words := Callable()) -> HSlider:
	var row := _row(label)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = by
	s.value = now
	s.custom_minimum_size = Vector2(300, 32)
	row.add_child(s)
	var v := Label.new()
	v.custom_minimum_size.x = 44 if not words.is_valid() else 80
	v.add_theme_font_size_override("font_size", 21)
	row.add_child(v)
	var say := func(x: float) -> void: v.text = "%.1f" % x if not words.is_valid() else str(words.call(x))
	s.set_meta("say", say)
	say.call(now)
	s.value_changed.connect(func(x: float) -> void:
		say.call(x)
		changed.call(x))
	return s


## A button that asks once more before it does it.
func _sure(what: String, ask: String, act: Callable, into: Control = null) -> Button:
	var b := _button(what, func() -> void: pass, into)
	b.add_theme_font_size_override("font_size", 19)
	b.custom_minimum_size.y = 38
	b.pressed.connect(func() -> void:
		if b.text == ask:
			act.call()
		else:
			b.text = ask)
	b.focus_exited.connect(func() -> void: b.text = what)
	return b


func _team_list() -> Array:
	var out := []
	for k: int in main.teams.size():
		if main.plays(k):
			out.append([k, Teams.called(main.teams[k]), Color(main.teams[k].shirt as String)])
	return out


# ---------------------------------------------------------------- pages
func _home() -> void:
	_title(main.text.title, 54)
	var name_up: Label = _col.get_child(0)
	name_up.mouse_filter = Control.MOUSE_FILTER_STOP
	name_up.gui_input.connect(_knock)
	_button(t.quick, open.bind("quick"))
	_button(t.season, open.bind("season"))
	_button(t.cup, open.bind("cup"))
	if not main.phone:
		_button(t.couch, open.bind("couch"))
	_button(t.online, open.bind("online"))
	var beside := HBoxContainer.new()            # the secret one goes next to Practice: one more row and the page wouldn't fit
	beside.add_theme_constant_override("separation", 10)
	_col.add_child(beside)
	_button(t.practice, main.start_practice, beside)
	if main.opt.silly:
		_button(main.text.silly.open, open.bind("silly"), beside).custom_minimum_size.x = 200
	_button(t.create, open.bind("create"))
	_button(main.text.best.list, open.bind("kept"))
	_button(t.settings, open.bind("settings"))
	if not main.phone:                           # there the back button does that
		_button(t.quit, func() -> void: get_tree().quit())
	_text(_version(), 14).name = "Version"


var _knocks := 0

## Pressing BROOMBALL five times brings the secret button out, or puts it away again.
func _knock(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		return
	_knocks += 1
	if _knocks < 5:
		return
	_knocks = 0
	main.opt.silly = not main.opt.silly
	main.save_options()
	main.sounds.play("horn" if main.opt.silly else "tap", 0.5)
	open.bind("home").call_deferred()


## Minigames and silly things (data/silly.json).
func _silly() -> void:
	var words: Dictionary = main.text.silly
	_title(words.open)
	_league_choice(_show_teams.bind(true))
	_pick(t.your_team, "team", _team_list(), _show_teams.bind(true))
	_pick(t.foe, "foe", _team_list(), _show_teams.bind(true))
	_pick(t.skill, "skill", _skills())
	_pick(t.minutes, "minutes", _lengths())
	if Silly.find(main.opt.silly_mode).is_empty():
		main.opt.silly_mode = Silly.modes[0].id
	var about := Label.new()
	_pick(words.mode, "silly_mode", Silly.modes.map(func(m: Dictionary) -> Array: return [m.id, words.names.get(m.id, m.id)]), func() -> void:
		about.text = words.about.get(main.opt.silly_mode, ""))
	about.text = words.about.get(main.opt.silly_mode, "")
	about.add_theme_font_size_override("font_size", 17)
	about.add_theme_color_override("font_color", Style.DIM)
	_col.add_child(about)
	var start := _button(t.start, func() -> void:
		main.fit_teams(true)
		main.start_silly(main.opt.silly_mode))
	_button(t.back, open.bind("home"))
	start.grab_focus.call_deferred()


## The plays you kept.
func _kept() -> void:
	_title(main.text.best.list)
	var all: Array[Dictionary] = main.best.kept()
	if all.is_empty():
		_text(main.text.best.none, 21)
	var into := _col
	if not main.phone and all.size() > 6:        # there the whole page scrolls
		var roll := ScrollContainer.new()
		roll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		roll.follow_focus = true
		roll.custom_minimum_size = Vector2(760, 440)
		_col.add_child(roll)
		into = VBoxContainer.new()
		into.add_theme_constant_override("separation", 10)
		roll.add_child(into)
	for k: Dictionary in all:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		into.add_child(row)
		var chip := ColorRect.new()
		chip.custom_minimum_size = Vector2(8, 44)
		chip.color = k.colour
		row.add_child(chip)
		var l := Label.new()
		l.text = "%s\n%s     %s" % [k.name, k.line, k.date]
		l.custom_minimum_size.x = 500
		l.add_theme_font_size_override("font_size", 17)
		row.add_child(l)
		var go := _button(main.text.best.watch, func() -> void: main.watch_kept(k.file, main.best.angle_of(k.file)), row)
		var no := _sure(t_delete(), t_sure(), func() -> void:
			main.best.forget(k.file)
			open("kept"), row)
		var these: Array[Button] = [go, no]
		if k.goal:                                # from where: each one can be a video
			var from := _button(angle_word(main.best.angle_of(k.file)), func() -> void: pass, row)
			from.pressed.connect(func() -> void:
				main.best.next_angle(k.file)
				from.text = angle_word(main.best.angle_of(k.file))
				_video_words())
			row.move_child(from, go.get_index())
			these.append(from)
		else:
			var gap := Control.new()               # so the buttons line up
			gap.custom_minimum_size.x = 150
			row.add_child(gap)
			row.move_child(gap, go.get_index())
		if Filming.can():
			var v := _button("", _video.bind(k), row)
			row.move_child(v, no.get_index())
			these.append(v)
			_films.append([v, k.file])
		for b: Button in these:
			b.add_theme_font_size_override("font_size", 19)
			b.custom_minimum_size = Vector2(105 if b == go or b == no else 150, 42)
			b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_video_words()
	if not main.film.changed.is_connected(_video_words):
		main.film.changed.connect(_video_words)
	_button(t.back, open.bind("home"))


func _video(k: Dictionary) -> void:
	var angle: int = main.best.angle_of(k.file)
	var one := Filming.name_of(k.file, angle)
	if str(main.film.done.get(one, "")) != "":
		main.film.show(one)
	else:
		main.film.start(k, angle)


func angle_word(angle: int) -> String:
	return main.text.best.angles if angle == Highlights.ALL else (main.text.best.angle as String).format({"n": angle + 1})


## Every Save Video button says how its own highlight is doing.
func _video_words() -> void:
	_films = _films.filter(func(f: Array) -> bool: return is_instance_valid(f[0]) and not (f[0] as Button).is_queued_for_deletion())
	for f: Array in _films:
		_video_word(f[0], Filming.name_of(f[1], main.best.angle_of(f[1])))


func _video_word(b: Button, file: String) -> void:
	var w: Dictionary = main.text.best
	b.text = w.video_busy if main.film.busy == file else (w.video if not main.film.done.has(file) else (w.video_show if main.film.done[file] != "" else w.video_bad))
	b.disabled = main.film.busy != ""


func t_delete() -> String:
	return main.text.creator.delete


func t_sure() -> String:
	return main.text.creator.sure


func _version() -> String:
	return (t.version as String).format({"v": ProjectSettings.get_setting("application/config/version")})


## One press of a phone's back button too many shouldn't close the game.
func back_again(secs: float) -> void:
	var l: Label = _col.find_child("Version", true, false)
	l.text = t.back_again
	l.add_theme_font_size_override("font_size", 20)
	l.create_tween().tween_callback(func() -> void:
		l.text = _version()
		l.add_theme_font_size_override("font_size", 14)).set_delay(secs)


func _create() -> void:
	maker.home()


func _my_players() -> void:
	maker.players()


func _my_teams() -> void:
	maker.teams()


func _player() -> void:
	maker.player_page()


func _photo() -> void:
	maker.photo_page()


func _team() -> void:
	maker.team_page()


func _skills() -> Array:
	return [["easy", main.skills.easy.name], ["medium", main.skills.medium.name], ["hard", main.skills.hard.name]]


func _lengths() -> Array:
	var mins := []
	for n: int in [2, 3, 5, 8, 18]:
		mins.append([n, (t.minutes_value as String).format({"n": n})])
	return mins


## Men's, women's or mixed. The teams beside the menu change with it, and so does whether there's any hitting.
func _league_choice(changed: Callable) -> void:
	_pick(t.league, "league", Teams.KINDS.map(func(k: String) -> Array: return [k, t.leagues[k]]), func() -> void:
		main.fit_teams(page in TWO_TEAMS)
		for c: Dictionary in _team_picks:
			c.opts.assign(_team_list())
		_paint_teams()
		changed.call())


var _hits := {}                         # the hitting row: only one answer in a mixed game
var _hits_for := Callable()             # what the game would be


func _show_hits() -> void:
	if not page in ["quick", "host", "season", "cup", "season_rules"] or _hits.is_empty():
		return
	var none: bool = _hits_for.call() == "mixed"
	(_hits.opts as Array).assign([["none", t.contact_mixed]] if none else [["big", t.contact_big], ["book", t.contact_book], ["none", t.contact_none]])
	_hits.now[0] = "none" if none else main.opt.contact
	(_hits.paint as Callable).call()


## for_what: men's, women's or mixed, asked again whenever a team changes.
func _game_choices(for_what: Callable) -> void:
	_pick(t.skill, "skill", _skills())
	_pick(t.minutes, "minutes", _lengths())
	_hits = {"now": [""], "opts": []}
	_hits_for = for_what
	_hits.paint = _choose(t.contact, _hits.opts, "", func(v: String) -> void:
		if _hits_for.call() != "mixed":
			main.opt.contact = v
			main.save_options(), _hits.now)
	_show_hits()
	_pick(t.place, "place", [["mix", t.place_mix], ["arena", t.place_arena], ["old", t.place_old], ["lake", t.place_lake], ["stclaude", t.place_stclaude], ["minnedosa", t.place_minnedosa]])
	_pick(t.rink, "ice", [["mix", t.rink_mix], ["cold", t.rink_cold], ["warm", t.rink_warm], ["freezing", t.rink_freezing], ["humid", t.rink_humid], ["snowy", t.rink_snowy]])


func _quick() -> void:
	_title(t.quick)
	_league_choice(_show_teams.bind(true))
	_pick(t.your_team, "team", _team_list(), _show_teams.bind(true))
	_pick(t.foe, "foe", _team_list(), _show_teams.bind(true))
	_game_choices(_picked_league)
	_stay_choice()
	var start := _button(t.start, func() -> void:
		main.fit_teams(true)
		main.start_game())
	_button(t.back, open.bind("home"))
	if not main.phone:
		_text(t.esc, 15)
	start.grab_focus.call_deferred()


func _picked_league() -> String:
	return main.opt.league


## Two to four people on this PC. Hitting and the rink are the ones last picked for a quick game.
func _couch() -> void:
	main.share_pads()
	_title(t.couch)
	_league_choice(_show_teams.bind(true))
	_pick(t.one_team, "team", _team_list(), _show_teams.bind(true))
	_pick(t.two_team, "foe", _team_list(), _show_teams.bind(true))
	_names_of.clear()
	for k in main.HANDS.size():
		_person(k)
	var found: int = main.pads().size()
	_text((t.pads_found as String).format({"n": found}) if found > 0 else t.need_pad, 18).add_theme_color_override("font_color", Style.DIM)
	_pick(t.skill, "skill", _skills())
	_pick(t.minutes, "minutes", _lengths())
	var start := _button(t.start, func() -> void:
		main.fit_teams(true)
		main.start_couch())
	start.name = "Go"
	start.disabled = found == 0
	_button(t.back, open.bind("home"))
	if found > 0:
		start.grab_focus.call_deferred()


var _names_of: Array[Label] = []        # P1 to P4 on that page
var _lit := [0.0, 0.0, 0.0, 0.0]        # how long each still shines, after a press on what they play with

## One of the people here: what they play with, and for which team.
func _person(k: int) -> void:
	var all := []
	var can: bool = main.can_join(k)
	if k > 1 or main.opt[main.HANDS[k]] == "off":
		all.append(["off", t.player_off, Color.TRANSPARENT])
	if can:
		for w: String in main.hands_here():
			all.append([w, t.keys if w == "keys" else (t.pad as String).format({"n": w.trim_prefix("pad")}), main.RING[k]])
	_choose("P%d" % (k + 1), all, main.opt[main.HANDS[k]], func(what: String) -> void:
		main.pick_hand(k, what)
		_couch_again.call_deferred())
	var row: HBoxContainer = _col.get_child(-1)
	_names_of.append(row.get_child(0))
	var on := false
	for b: Node in row.get_children():
		if b is Button:
			b.disabled = not can
			if b.custom_minimum_size.x > 300.0:
				b.custom_minimum_size.x = 212.0
				on = can and main.opt[main.HANDS[k]] != "off"
	var team := Button.new()
	team.name = "Team"
	team.add_theme_font_size_override("font_size", 21)
	team.custom_minimum_size = Vector2(110, 42)
	team.set_meta("small", true)
	team.disabled = not on
	var words := [t.one_team, t.two_team]
	team.text = words[main.opt[main.SIDES[k]]] if on else ""
	team.pressed.connect(func() -> void:
		main.opt[main.SIDES[k]] = 1 - int(main.opt[main.SIDES[k]])
		team.text = words[main.opt[main.SIDES[k]]]
		main.save_options())
	row.add_child(team)
	_shine(k)


## Press anything on a gamepad and its player lights up, so you can see which one you're holding.
func _input(e: InputEvent) -> void:
	if visible and not _ask.is_empty():
		_hear(e)
		return
	if not visible or page != "couch":
		return
	var who := -1
	if e is InputEventJoypadButton and e.pressed or e is InputEventJoypadMotion and absf(e.axis_value) > 0.5:
		who = main.whose(e.device)
	elif e is InputEventKey and e.pressed:
		who = main.whose(-1)
	if who >= 0:
		_lit[who] = 0.6
		_shine(who)


func _shine(k: int) -> void:
	var l := _names_of[k]
	if _lit[k] > 0.0:
		l.add_theme_stylebox_override("normal", Style.plate(main.RING[k], 0.0, 3, Vector4.ZERO))
		l.add_theme_color_override("font_color", Style.INK)
	else:
		l.remove_theme_stylebox_override("normal")
		l.add_theme_color_override("font_color", Style.DIM)


## Draw the page again, with the same row still picked.
func _couch_again() -> void:
	main.save_options()
	var all := _col.find_children("*", "Button", true, false)
	var at := all.find(get_viewport().gui_get_focus_owner())
	open("couch")
	_focus_on.call_deferred(at)


func _focus_on(at: int) -> void:
	var all := _col.find_children("*", "Button", true, false)
	if at >= 0 and at < all.size():
		(all[at] as Button).grab_focus()


func pads_changed() -> void:
	if page == "couch":
		_couch_again()


func _stay_choice() -> void:
	_pick(t.defence, "defence", Match.DEFENCES.map(func(k: String) -> Array: return [k, main.text.defences[k]]))
	var spots := [[-1, t.stay_ball]]
	for k in 5:
		spots.append([k, main.text.creator.jobs[Teams.JOBS[k]]])
	_pick(t.stay, "stay", spots)


# ---------------------------------------------------------------- the season
var _which := "season"                 # or "cup": which one these pages are about


## The words for it. A tournament only has its own where they're different.
func _words() -> Dictionary:
	var w: Dictionary = main.text.season
	return w if _which == "season" else w.merged(main.text.cup, true)


func _cup() -> void:
	_which = "cup"
	_event()


func _season() -> void:
	_which = "season"
	_event()


func _event() -> void:
	var w := _words()
	var s: Season = main.get(_which)
	_title(t[_which])
	if s == null:
		_text(w.about, 19)
		_league_choice(_show_just_mine)
		_pick(t.your_team, "team", _team_list(), _show_just_mine)
		_game_choices(_picked_league)
		_stay_choice()
		_button(w.start, func() -> void:
			main.new_season(_which)
			open(_which))
		_button(t.back, open.bind("home"))
		return
	_standings(s, w)
	var foe := s.foe()
	var line: String
	if s.over():
		line = w.you_won if s.d.champion == s.d.mine else (w.champion as String).format({"team": s.d.champion})
	elif s.in_playoffs():
		var stage: String = w.semi if s.d.round == s.normal_rounds() else w["final"]
		line = (w.next as String).format({"what": stage, "foe": foe}) if foe != "" else w.out
	else:
		var what: String = w.days[s.d.round] if s.weekend() else (w.game as String).format({"n": s.d.round + 1, "all": s.normal_rounds()})
		line = (w.next as String).format({"what": what, "foe": foe}) if foe != "" else (w.bye as String).format({"what": what})
	_text(line, 23).add_theme_font_override("font", Style.font("bold"))
	if foe != "":
		_small(w.play, main.start_season_game.bind(_which))
	elif not s.over():
		_small(w.finish if s.in_playoffs() else w.skip, func() -> void:
			if s.in_playoffs(): s.finish()
			else: s.play_round()
			main.save_season(_which)
			open(_which))
	_small(w.people, open.bind("season_people"))
	if not s.over():
		_small(w.rules, open.bind("season_rules"))
	_sure(w.again, w.sure, func() -> void:
		main.set(_which, null)
		open(_which))
	_small(t.back, open.bind("home"))


func _small(what: String, act: Callable) -> void:
	var b := _button(what, act)
	b.add_theme_font_size_override("font_size", 21)
	b.custom_minimum_size.y = 40


func _grid(columns: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 1)
	_col.add_child(g)
	return g


func _standings(s: Season, w: Dictionary) -> void:
	for pool: int in ([0, 1] if s.weekend() else [-1]):
		_table(s, w, pool)
	_text(w.top_four, 15).modulate.a = 0.7


func _table(s: Season, w: Dictionary, pool: int) -> void:
	var g := _grid(8)
	main.hud._cell(g, w.pools[pool] if pool >= 0 else "", 17, 250, Style.PAPER, "bold", HORIZONTAL_ALIGNMENT_LEFT)
	for k: String in w.heads:
		main.hud._cell(g, k, 16, 38, Style.DIM)
	var n := 0
	for r: Array in s.table(pool):
		n += 1
		var c := Style.HOT if r[0] == s.d.mine else (Style.PAPER if n <= (4 if pool < 0 else 2) else Style.DIM)
		main.hud._cell(g, "%d   %s" % [n, r[0]], 19, 250, c, "bold" if r[0] == s.d.mine else "medium", HORIZONTAL_ALIGNMENT_LEFT)
		for k: int in [1, 2, 3, 4, 5, 6, 7]:
			main.hud._cell(g, str(r[k]), 19, 38, c, "bold" if k == 7 else "medium")


func _season_people() -> void:
	var w := _words()
	var s: Season = main.get(_which)
	_title(w.people)
	var g := _grid(5)
	for k: Array in [["", 220], ["", 60], [main.text.sheet.g, 62], [main.text.sheet.a, 62], [w.points, 62]]:
		main.hud._cell(g, k[0], 16, k[1], Style.DIM)
	for r: Array in s.leaders(10):
		var c := Style.HOT if r[1] == s.d.mine else Style.PAPER
		main.hud._cell(g, r[0], 19, 220, c, "medium", HORIZONTAL_ALIGNMENT_LEFT)
		main.hud._cell(g, s.book[r[1]].short, 19, 60, c, "medium", HORIZONTAL_ALIGNMENT_LEFT)
		for k: int in [2, 3, 4]:
			main.hud._cell(g, str(r[k]), 19, 62, c)
	if not s.d.results.is_empty():
		_gap(4)
		_text(w.last, 21).add_theme_font_override("font", Style.font("bold"))
		for r: Array in s.last_round():
			_text("%s  %d  -  %d  %s%s" % [r[0], int(r[2]), int(r[3]), r[1], w.in_overtime if r[4] else ""], 18)
	_small(t.back, open.bind(_which))


func _season_rules() -> void:
	_title(main.text.season.rules)
	_game_choices(func() -> String: return (main.get(_which) as Season).league() if main.get(_which) else "")
	_stay_choice()
	_button(t.back, open.bind(_which))


func _settings() -> void:
	_title(t.settings)
	if main.phone:
		_pick(t.simple, "easy", [[true, main.text.controls_easy], [false, main.text.controls_all]])
		_pick(t.saver, "saver", [[true, t.yes], [false, t.no]])
	_pick(t.quality, "quality", ([["ultra", t.quality_ultra]] if main.can_ultra() else []) + [["high", t.quality_high], ["medium", t.quality_medium], ["low", t.quality_low]], func() -> void:
		main.opt.auto = false
		main.set_quality(main.opt.quality)
		main.save_options())
	_slider(t.bright, main.opt.bright, 60, 150, 5, func(v: float) -> void:
		main.opt.bright = int(v)
		main.set_quality(main.opt.quality)
		main.save_options(), func(v: float) -> String: return "%d%%" % int(v))
	_pick(t.ball, "ball", [["orange", t.ball_orange], ["blue", t.ball_blue]], main.paint_ball)
	_pick(t.camera, "camera", [["close", t.camera_close], ["normal", t.camera_normal], ["far", t.camera_far]])
	var shows: String = "no" if not main.opt.replay else ("all" if main.opt.save_replay else "some")
	_choose(t.replay, [["all", t.yes], ["some", t.replay_some], ["no", t.no]], shows, func(v: Variant) -> void:
		main.opt.replay = v != "no"
		main.opt.save_replay = v == "all"
		main.save_options(), [shows])
	_pick(main.text.best.title_case, "best", [[true, t.yes], [false, t.no]])
	_pick(t.scenes, "scenes", [[true, t.yes], [false, t.no]])
	var loud := []
	for n: int in [0, 20, 40, 60, 80, 100]:
		loud.append([n, "%d%%" % n if n > 0 else t.no])
	var quiet := [[0, t.no], [25, "25%"], [50, "50%"], [75, "75%"], [100, "100%"]]
	_pick(t.volume, "volume", loud, func() -> void: main.sounds.set_volume(main.opt.volume, main.opt.crowd))
	_pick(t.announcer, "announcer", [["all", t.announcer_all], ["big", t.announcer_big], ["off", t.no]], func() -> void: main.announcer.set_how(main.opt.announcer))
	_pick(t.crowd, "crowd", quiet, func() -> void: main.sounds.set_volume(main.opt.volume, main.opt.crowd))
	_pick(t.music, "music", quiet, func() -> void: main.sounds.set_music(main.opt.music))
	_pick(t.injuries, "injuries", [[true, t.yes], [false, t.no]])
	_pick(t.hit_others, "hit_others", [[true, t.allowed], [false, t.not_allowed]])
	_pick(t.fights, "fights", [[true, t.yes], [false, t.no]])
	if main.phone:
		_button(t.back, open.bind("home"))
		return
	var last := HBoxContainer.new()                 # side by side, or the page is too long for the screen
	last.add_theme_constant_override("separation", 8)
	_col.add_child(last)
	for b: Button in [_button(t.back, open.bind("home"), last), _button(t.controls, open.bind("controls"), last), _button(t.fullscreen, func() -> void: main.hud.toggle_fullscreen(), last)]:
		b.custom_minimum_size.x = 150


# ---------------------------------------------------------------- your own keys and buttons
var _ask := {}                            # the button that's waiting for a press: id, pad, bt
var _key_bts: Array = []                  # [id, pad, the button]
var _shown_keys: ControlsPicture          # the same picture as on the pause screen, beside the list
var _pad_shown := false

func _controls() -> void:
	_title(t.controls)
	_key_bts.clear()
	var grid := _grid(3)
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 3)
	for what: String in ["", t.keys, (t.pad as String).format({"n": ""}).strip_edges()]:
		_cell(what, grid)
	for id: String in main.text.actions:
		var a: Dictionary = main.text.actions[id]
		_cell(a.name, grid)
		if id == "move":
			var four := HBoxContainer.new()
			four.add_theme_constant_override("separation", 4)
			grid.add_child(four)
			for way: String in ["up", "left", "down", "right"]:
				_key_button(way, false, four, 47)
			_cell(main.text.button_names.sticks[0], grid)
			continue
		_key_button(id, false, grid, 200)
		if a.has("stick"):
			_cell(main.text.button_names.sticks[1], grid)
		else:
			_key_button(id, true, grid, 130)
	_gap(4)
	var last := HBoxContainer.new()
	last.add_theme_constant_override("separation", 8)
	_col.add_child(last)
	for b: Button in [_button(t.back, open.bind("settings"), last), _button(t.reset, _reset_keys, last)]:
		b.custom_minimum_size = Vector2(150, 40)
		b.add_theme_font_size_override("font_size", 21)
	_pad_shown = main.pad_last
	_show_keys()


func _cell(what: String, into: Control) -> void:
	var l := Label.new()
	l.text = what
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", Style.DIM)
	into.add_child(l)


func _key_button(id: String, pad: bool, into: Control, wide: float) -> void:
	var b := Button.new()
	b.name = "%s_%s" % ["pad" if pad else "key", id]
	b.add_theme_font_size_override("font_size", 18)
	b.custom_minimum_size = Vector2(wide, 32)
	b.clip_text = true
	if wide < 60.0:                              # room for more than one letter
		for look: String in ["normal", "hover", "pressed", "focus"]:
			var box := b.get_theme_stylebox(look, "Button").duplicate() as StyleBox
			box.content_margin_left = 5.0
			box.content_margin_right = 3.0
			b.add_theme_stylebox_override(look, box)
	b.pressed.connect(func() -> void:
		_ask = {"id": id, "pad": pad, "bt": b}
		b.text = t.press if wide > 60.0 else "...")
	b.focus_entered.connect(func() -> void:
		if _pad_shown != pad:
			_pad_shown = pad
			_show_keys())
	into.add_child(b)
	_key_bts.append([id, pad, b])


## Waiting for the new one. The wrong kind of press, Esc or Start leaves it as it was.
func _hear(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		return
	get_viewport().set_input_as_handled()
	var code: Variant = null
	if e is InputEventJoypadMotion:
		if _ask.pad and e.axis_value > 0.5:
			code = Controls.TRIGGER + e.axis
		if code == null or not Controls.allowed(code, true):            # a stick, or a trigger on its way
			return
	elif not e.is_pressed() or e.is_echo():
		return
	elif e is InputEventJoypadButton:
		code = e.button_index if _ask.pad and e.button_index != JOY_BUTTON_START else null
	elif e is InputEventKey:
		if not _ask.pad and e.physical_keycode != KEY_ESCAPE:
			code = e.physical_keycode if e.physical_keycode != KEY_NONE else e.keycode
	elif e is InputEventMouseButton:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
			return
		code = -e.button_index if not _ask.pad else null
	else:
		return
	if code != null and not Controls.allowed(code, _ask.pad):           # one the game needs itself: still waiting
		return
	if code != null:
		Controls.bind(_ask.id, code, _ask.pad)
		_keep_keys()
	_ask = {}
	_show_keys()


func _reset_keys() -> void:
	Controls.use({}, false)
	Controls.use({}, true)
	_keep_keys()
	_show_keys()


func _keep_keys() -> void:
	main.opt.own_keys = Controls.changed(false)
	main.opt.own_pad = Controls.changed(true)
	main.save_options()
	main.hud._how_for = ""                       # the pause screen draws its picture again


func _show_keys() -> void:
	for k: Array in _key_bts:
		var b: Button = k[2]
		b.text = ControlsPicture.pad_words(k[0]) if k[1] else Controls.name_of(k[0], false)
		b.add_theme_font_size_override("font_size", Style.fit(b.get_theme_font("font"), b.text, 18, b.custom_minimum_size.x - (22.0 if b.custom_minimum_size.x > 60.0 else 9.0)))
	if _shown_keys:
		_shown_keys.queue_free()
	_shown_keys = ControlsPicture.yours(main.text, _pad_shown)
	if _shown_keys:
		_root.add_child(_shown_keys)
		_place_keys()


## Beside the list, as big as there's room for.
func _place_keys() -> void:
	var screen := get_viewport().get_visible_rect().size
	var from := 64.0 + 560.0 + 24.0
	var big := _shown_keys.custom_minimum_size
	var s := minf((screen.x - from - 16.0) / big.x, 1.0)
	_shown_keys.scale = Vector2.ONE * s
	_shown_keys.position = Vector2(from, (screen.y - big.y * s) * 0.5)


func _online() -> void:
	_title(t.online)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_col.add_child(row)
	var l := _text(t.my_name)
	l.reparent(row)
	var e := LineEdit.new()
	e.text = main.opt.name
	e.placeholder_text = Nearby.device_name()
	e.max_length = 16
	e.add_theme_font_size_override("font_size", 20)
	e.custom_minimum_size = Vector2(300, 42)
	e.set_meta("small", true)
	e.text_changed.connect(func(x: String) -> void:
		main.opt.name = x
		main.save_options())
	row.add_child(e)
	_button(t.host, func() -> void: open("host"))
	_text(t.near)
	_near_box = VBoxContainer.new()
	_near_box.add_theme_constant_override("separation", 8)
	_col.add_child(_near_box)
	var cfg := Net.load_cfg()
	if int(cfg.near_port) > 0:
		_near = Nearby.new()
		_near.changed.connect(_show_near)
		_near.look(int(cfg.near_port), Net.version())
	_show_near()
	_text(t.code)
	_code = LineEdit.new()
	_code.text = main.opt.code
	_code.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_code.add_theme_font_size_override("font_size", 20)
	_code.custom_minimum_size = Vector2(400, 46)
	_code.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_code.text_submitted.connect(func(_x: String) -> void: _join())
	_col.add_child(_code)
	if main.phone:                               # codes are long, and your friend sends them in a message
		_button(t.paste, func() -> void: _code.text = DisplayServer.clipboard_get().strip_edges().left(60))
	_button(t.join_go, _join)
	_note = _text("", 18)
	_button(t.back, _go_home)


## The games on this Wi-Fi, as they come and go.
func _show_near() -> void:
	if _near_box == null or main.net:            # already joining one
		return
	var at := get_viewport().gui_get_focus_owner()
	var held: String = at.get_meta("game", "") if at else ""
	for c in _near_box.get_children():
		_near_box.remove_child(c)
		c.queue_free()
	var found: Dictionary = _near.games if _near else {}
	if found.is_empty():
		var l := _text(t.near_none, 16)
		l.modulate.a = 0.75
		l.reparent(_near_box)
	for id: String in found:
		var g: Dictionary = found[id]
		var b := _button((t.near_join if g.same else t.near_old).format({"who": g.who, "n": g.people, "most": g.most}), _join_near.bind(g), _near_box)
		b.set_meta("game", id)
		b.disabled = not g.same
		if main.phone:
			b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, main.hud.touch.set_up.row_height)
			b.mouse_filter = Control.MOUSE_FILTER_PASS
		if id == held and g.same:
			b.grab_focus()
	if held != "" and not found.has(held):           # it was picked with the keys, and it's gone
		_code.grab_focus()


func _join_near(g: Dictionary) -> void:
	if main.net:
		return
	main.net = Net.new()
	main.net.start_join(main, "%s:%d" % [g.address, g.port])


func _join() -> void:
	var c := _code.text.strip_edges()
	if c == "" or main.net:
		return
	main.opt.code = c
	main.save_options()
	main.net = Net.new()
	main.net.start_join(main, c)


func _host() -> void:
	_title(t.host)
	_host_box = VBoxContainer.new()
	_host_box.add_theme_constant_override("separation", 6)
	_col.add_child(_host_box)
	_note = _text(t.waiting, 20)
	_league_choice(_tell)
	_pick(t.your_team, "team", _team_list(), _tell)
	_pick(t.foe, "foe", _team_list(), _tell)
	_sides = {"now": [0], "opts": [["", ""]]}
	_sides.paint = _choose(t.side, _sides.opts, "", func(k: Variant) -> void:
		if k is int:
			main.net.split(k)
		else:                                # nobody else is in yet: this is for when they are
			main.opt.side = k
			main.save_options(), _sides.now)
	_show_sides()
	_game_choices(_picked_league)
	var b := _button(t.start, func() -> void: main.net.start_match())
	b.disabled = true
	b.name = "Go"
	_button(t.back, _go_home)
	host_info("", Net.addresses(), false)
	main.net = Net.new()
	main.net.start_host(main)


func _tell() -> void:
	_show_teams(true)
	if main.net:
		main.net.lobby_changed()


var _sides := {}                        # host: the row to share people out with


## Five people: all on your team, 4 against 1, 3 against 2 and so on, your own team first.
func _show_sides() -> void:
	var opts: Array = _sides.opts
	opts.clear()
	var n: int = main.net.guests.size() + 1 if main.net else 1
	if n == 1:
		opts.append_array([["against", t.sides_against], ["together", t.sides_together]])
		_sides.now[0] = main.opt.side
	else:
		for k: int in main.net.splits():
			opts.append([k, t.sides_together if k == n else (t.sides_split as String).format({"n": k, "m": n - k})])
		_sides.now[0] = main.net._count(0)
	(_sides.paint as Callable).call()


## You're in somebody's game, and they haven't started yet.
func _lobby() -> void:
	_title("")
	_note = _text("", 20)
	_mine = {"now": [-1], "opts": [], "at": -9999}
	_mine.paint = _choose(t.your_team, _mine.opts, -1, func(k: int) -> void:
		_mine.at = Time.get_ticks_msec()
		main.net.pick_team(k), _mine.now)
	_mine.row = _col.get_child(-1)
	_mine.row.visible = false
	_button(t.swap_side, func() -> void: main.net.change_side(0))
	_button(t.leave, func() -> void:
		main.net.close()
		main.net = null
		open("online"))


var _mine := {}                         # guest: the row to pick a team with


func _show_my_pick(d: Dictionary) -> void:
	_mine.row.visible = d.pick
	if not d.pick:
		return
	(_mine.row.get_child(0) as Label).text = t.your_team if d.people[d.you][1] == 1 else t.foe
	(_mine.opts as Array).clear()
	for k: int in d.teams.size():
		if k != d.team and d.teams[k][0] != "":      # taken, or a club that doesn't play in this kind of game
			_mine.opts.append([k, d.teams[k][0], Color(d.teams[k][1] as String)])
	if Time.get_ticks_msec() - int(_mine.at) > 700:      # still clicking through them: the host's answer is a step behind
		_mine.now[0] = d.foe
	(_mine.paint as Callable).call()


## Guest: the host has said who's in and what teams they've picked.
func show_lobby() -> void:
	if page != "lobby" or main.net == null or main.net.lobby.is_empty():
		return
	var d: Dictionary = main.net.lobby
	var who: String = d.people[0][0]
	(_col.get_child(0) as Label).text = (t.lobby as String).format({"who": who}).to_upper()
	note_text((t.joined as String).format({"who": who}))
	_show_my_pick(d)
	var look := var_to_str([d.home, d.away]).md5_text()
	if look != _lobby_look or not _duel.visible:       # new figures only for new teams
		_lobby_look = look
		_show_pair(d.home, d.away)
	show_people()


var _lobby_look := ""


## Everybody who's in, over the name of their team. Those you may move have an arrow, and go to the other team when you press them.
func show_people() -> void:
	for v in _people:
		for c in v.get_children():
			v.remove_child(c)
			c.queue_free()
	if main.net == null or not page in ["host", "lobby"]:
		return
	if page == "host":
		_show_sides()
	var all: Array = main.net.people()
	if all.size() < 2:
		return
	for k in all.size():
		var side: int = all[k][1]
		var b := Button.new()
		b.text = (all[k][0] as String) if not all[k][2] else ("%s   >" if side == 0 else "<   %s") % all[k][0]
		b.clip_text = true
		b.focus_mode = Control.FOCUS_NONE
		b.disabled = not all[k][2]
		b.add_theme_font_size_override("font_size", 19)
		b.add_theme_color_override("font_disabled_color", Style.PAPER)
		b.custom_minimum_size.y = 46 if main.phone else 34
		b.pressed.connect(func() -> void: main.net.change_side(k))
		_people[side].add_child(b)
	for v in _people:
		if v.get_child_count() == 0:
			var l := Label.new()
			l.text = t.nobody
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.add_theme_font_size_override("font_size", 19)
			v.add_child(l)


## The host page: the code and addresses to hand out.
func host_info(code: String, addresses: Array[String], failed: bool) -> void:
	if _host_box == null:
		return
	for c in _host_box.get_children():
		c.queue_free()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_host_box.add_child(row)
	var l := Label.new()
	l.add_theme_font_size_override("font_size", 20)
	l.text = t.host_no_code if failed else (t.host_wait if code == "" else t.host_code + "  " + code)
	row.add_child(l)
	if code != "":
		var b := Button.new()
		b.text = t.host_copy
		b.set_meta("small", true)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func() -> void: DisplayServer.clipboard_set(code))
		row.add_child(b)
	var a := Label.new()
	a.add_theme_font_size_override("font_size", 15)
	a.modulate.a = 0.8
	a.text = t.host_near.format({"who": main.my_name(), "where": "  ".join(addresses)})
	_host_box.add_child(a)


func note(key: String) -> void:
	note_text(t.get(key, key))


func note_text(what: String) -> void:
	if _note:
		_note.text = what


func can_start(yes: bool) -> void:
	var b: Button = _col.find_child("Go", true, false)
	if b:
		b.disabled = not yes
