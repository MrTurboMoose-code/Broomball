class_name Hud
extends CanvasLayer
## Scoreboard, banner, little map, pause screen, end of game and the feel sliders.

signal tuned
signal style_pressed
signal shooter_pressed
signal goalie_pressed
signal leave_pressed
signal again_pressed
signal pause_pressed

var text: Dictionary = {}
var tune: Dictionary = {}
var defaults: Dictionary = {}
var panel: PanelContainer
var pause: Control

var _score: Label
var _shot: Label
var _hint: Label
var _keys: Label
var _fps: Label
var _rows := {}
var _who: Label
var _style_bt: Button
var _shooter_bt: Button
var _goalie_bt: Button                  # practice: how good the goalie is
var _board: Scoreboard
var _banner: Banner
var _tag := ""                        # a call, in small letters under the clock
var _tag_t := 0.0
var main: Node3D
var touch: Touch
var _coming := false                  # a penalty has been spotted and is waiting for the whistle
var _tally: Tally                     # who did what this game
var for_season := ""                  # "season" or "cup": the end screen carries on to that page
var _sheet: VBoxContainer             # who did what, on the end screen
var _again_bt: Button
var _now: Sim
var _plate: Plate
var _lines: Lines
var _map: MiniMap
var _live: Control
var _skip: Button                        # stops a replay
var _end: Control
var _end_text: Label
var _end_title: Label
var _choice_row: Control
var _replaying := false
var _goals: ScrollContainer              # after the game: the plays you can watch again
var _goals_col: VBoxContainer
var _goals_bt: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Style.use()
	_score = _label(30, Control.PRESET_TOP_LEFT, Vector2(28, 14), "bold")
	_shot = _label(18, Control.PRESET_TOP_LEFT, Vector2(24, 52))
	_who = _label(16, Control.PRESET_TOP_LEFT, Vector2(24, 80))
	_who.modulate.a = 0.85
	_hint = _label(16, Control.PRESET_BOTTOM_LEFT, Vector2(28, -34))
	_hint.modulate.a = 0.75
	_live = LiveTag.new()
	_live.set("word", text.replay)
	add_child(_live)
	_live.position = Vector2(28, 24)
	_skip = Button.new()
	_skip.text = text.best.skip
	_skip.focus_mode = Control.FOCUS_NONE                # so space or enter can't press it
	_skip.visible = false
	_skip.pressed.connect(func() -> void: main.skip_replay())
	add_child(_skip)
	_banner = Banner.new()
	add_child(_banner)
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_banner.position += Vector2(0, -112)
	_plate = Plate.new()
	add_child(_plate)
	_plate.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_plate.position += Vector2(28, -98)
	_lines = Lines.new()
	add_child(_lines)
	_lines.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_lines.position += Vector2(34, -108)
	for k in 3:                                 # more people on this PC: theirs are over the lines, and over the little map
		var plate := Plate.new()
		add_child(plate)
		_plates.append(plate)
	_lines2 = Lines.new()
	add_child(_lines2)
	_lines2.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_lines2.position += Vector2(-Lines.WIDE - 94, -182)
	_edges = Edges.new()
	add_child(_edges)
	_edges.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_edges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring_side = FightBars.new()
	add_child(_ring_side)
	_ring_side.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ring_side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sign = DrawSign.new()
	add_child(_sign)
	_sign.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tags = Tags.new()
	add_child(_tags)
	_tags.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board = Scoreboard.new()
	add_child(_board)
	_board.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_map = MiniMap.new()
	add_child(_map)
	_map.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_map.position += Vector2(-MiniMap.SIZE.x - 20, -MiniMap.SIZE.y - 18)
	_lab_line = _label(34, Control.PRESET_CENTER_TOP, Vector2(-200, 104), "bold")
	_lab_line.custom_minimum_size.x = 400
	_lab_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	touch = Touch.new()
	touch.main = main
	touch.words = text.touch
	add_child(touch)
	_build_pause()
	_build_end()
	_build_panel()


func _label(size: int, preset: int, off: Vector2, face := "medium") -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", Style.font(face))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.15))
	l.add_theme_constant_override("outline_size", 6)
	add_child(l)
	l.set_anchors_and_offsets_preset(preset as Control.LayoutPreset)
	l.position += off
	return l


func _build_pause() -> void:
	pause = ColorRect.new()
	(pause as ColorRect).color = Color(0.02, 0.03, 0.06, 0.90)
	add_child(pause)
	pause.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mid := CenterContainer.new()
	pause.add_child(mid)
	mid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 56)
	mid.add_child(row)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	row.add_child(col)
	var title := Label.new()
	_pause_title = title
	title.text = text.paused
	title.add_theme_font_size_override("font_size", 52)
	title.add_theme_font_override("font", Style.font("big"))
	title.mouse_filter = Control.MOUSE_FILTER_STOP
	title.gui_input.connect(_knock)
	col.add_child(title)
	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	col.add_child(buttons)
	for b: Array in [["resume", func() -> void: pause_pressed.emit()], ["fullscreen", toggle_fullscreen], ["leave", _leave]]:
		if b[0] != "fullscreen" or not main.phone:
			var bt := _pause_button(text[b[0]], b[1], buttons)
			if b[0] == "leave":
				_leave_bt = bt
				bt.focus_exited.connect(_ask_leave.bind(false))
	if main.phone:                                   # simple or all the buttons, without leaving the game (playtest, R48)
		_easy_bt = _pause_button("", _swap_easy, col)
	var who := VBoxContainer.new()
	_choice_row = who
	who.add_theme_constant_override("separation", 12)
	col.add_child(who)
	_style_bt = _pause_button("", func() -> void: style_pressed.emit(), who)
	_shooter_bt = _pause_button("", func() -> void: shooter_pressed.emit(), who)
	_goalie_bt = _pause_button("", func() -> void: goalie_pressed.emit(), who)
	_lab_bt = _pause_button("", func() -> void: main.lab.open(), col)
	_how = VBoxContainer.new()
	_how.add_theme_constant_override("separation", 12)
	row.add_child(_how)
	pause.set_meta("first", buttons.get_child(0))
	pause.visible = false


var _leave_bt: Button
var _easy_bt: Button                    # phones only


func _swap_easy() -> void:
	main.opt.easy = not main.opt.easy
	main.save_options()
	show_controls(main.pad_last)


func _show_easy() -> void:
	if _easy_bt:
		_easy_bt.text = text.controls_now + (text.controls_easy if main.opt.easy else text.controls_all)


## Main Menu in the middle of a game: once more to be sure, because the game is gone after that (playtest, R44). Practice has nothing to lose.
func _leave() -> void:
	if main.mode != "game" or _leave_bt.text == text.leave_sure:
		_ask_leave(false)
		leave_pressed.emit()
	else:
		_ask_leave(true)


func _ask_leave(on: bool) -> void:
	_leave_bt.text = text.leave_sure if on else text.leave


func _pause_button(what: String, act: Callable, into: Control) -> Button:
	var bt := Button.new()
	bt.text = what
	bt.custom_minimum_size = Vector2(300, 60 if main.phone else 46)
	bt.alignment = HORIZONTAL_ALIGNMENT_LEFT
	bt.clip_text = true
	bt.pressed.connect(act)
	into.add_child(bt)
	return bt


var _how: VBoxContainer                 # the controls, for whatever is being used right now
var _how_for := ""


func show_controls(pad: bool) -> void:
	_show_easy()
	var which := "controls_pad" if pad else (("controls_simple" if main.opt.easy else "controls_touch") if touch.on else "controls_keys")
	if which == _how_for:
		return
	_how_for = which
	for c in _how.get_children():
		_how.remove_child(c)
		c.queue_free()
	match which:                                     # a picture with the buttons on it (from playtest's testers), and under it what a picture can't show
		"controls_pad", "controls_keys":
			var pic := ControlsPicture.yours(text, pad)
			if pic:
				_how.add_child(pic)
			else:
				_list_controls(pad)
		"controls_touch": _how.add_child(TouchPicture.new(text.touch_picture, touch.set_up, false, text.touch))
		"controls_simple": _how.add_child(TouchPicture.new(text.simple_picture, touch.set_up, true, text.touch))
	var sides := HBoxContainer.new()
	sides.add_theme_constant_override("separation", 44)
	_how.add_child(sides)
	var side: Array[VBoxContainer] = []
	for k in 2:
		side.append(VBoxContainer.new())
		side[k].add_theme_constant_override("separation", 6)
		sides.add_child(side[k])
	for k in (text[which] as Array).size():
		var group: Array = text[which][k]
		var into := side[group[1]]
		var head := Label.new()
		head.text = group[0]
		head.add_theme_font_override("font", Style.font("bold"))
		head.add_theme_font_size_override("font_size", 18)
		head.add_theme_color_override("font_color", Style.HOT)
		into.add_child(head)
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 18)
		grid.add_theme_constant_override("v_separation", 4)
		into.add_child(grid)
		for line: Array in group[2]:
			for j in 2:
				var l := Label.new()
				l.text = Controls.filled(line[j], pad) if j == 0 else line[j]
				l.add_theme_font_size_override("font_size", 18)
				l.add_theme_color_override("font_color", Style.PAPER if j == 0 else Style.DIM)
				l.custom_minimum_size.x = 176 if j == 0 else 226
				grid.add_child(l)
		var gap := Control.new()
		gap.custom_minimum_size.y = 8
		into.add_child(gap)
	var last := HBoxContainer.new()
	last.add_theme_constant_override("separation", 44)
	_how.add_child(last)
	var tip := Label.new()
	tip.text = text.aim_tip
	tip.add_theme_font_size_override("font_size", 18)
	last.add_child(tip)
	var key := Label.new()
	key.text = text.without_ball
	key.add_theme_font_size_override("font_size", 18)
	key.add_theme_color_override("font_color", Style.HOT)
	last.add_child(key)
	key.visible = not _how.find_children("*", "ControlsPicture", true, false).is_empty()      # nothing is orange in the list


func show_choices(golf: bool, who: String, _changed: bool) -> void:
	var style: String = text.style_golf if golf else text.style_drive
	_style_bt.text = text.style + style
	_shooter_bt.text = text.shooter + who
	_goalie_bt.text = text.goalie_now + main.skills[main.drill_level()].name
	_who.text = "%s%s\n%s%s" % [text.style, style, text.shooter, who]


var _pause_title: Label
var _lab_bt: Button
var _lab_line: Label                    # test menu: which fall this is
var _knocks := 0


## Pressing "Paused" often enough in practice brings the test menu out, or puts it away again.
func _knock(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or main.mode != "practice":
		return
	_knocks += 1
	if _knocks < int(main.lab.set_up.taps):
		return
	_knocks = 0
	main.opt.lab = not main.opt.lab
	main.save_options()
	_show_lab()


func _show_lab() -> void:
	_lab_bt.text = main.lab.set_up.open
	_lab_bt.visible = main.lab.on != "" or main.mode == "practice" and main.opt.lab
var _plates: Array[Plate] = []           # the others' on this PC
var _lines2: Lines
var _edges: Edges
var _tags: Tags
var _sign: DrawSign
var _ring_side: FightBars


## Is this on the button that stops a replay?
func on_skip(at: Vector2) -> bool:
	return _skip.visible and _skip.get_global_rect().grow(12).has_point(at)


func over() -> bool:
	return _end.visible


## Your own keys, when they're too far apart to draw: a list.
func _list_controls(pad: bool) -> void:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 4)
	_how.add_child(grid)
	for line: Array in ControlsPicture.list(text, pad):
		for j in 2:
			var l := Label.new()
			l.text = line[j]
			l.add_theme_font_size_override("font_size", 18)
			l.add_theme_color_override("font_color", Style.PAPER if j == 0 else Style.DIM)
			l.custom_minimum_size.x = 156 if j == 0 else 250
			grid.add_child(l)


## The line at the bottom in practice, without the keys you use for something else.
func _still_works(line: String, pad: bool) -> String:
	var codes := {"Back": JOY_BUTTON_BACK, "D-pad Up": JOY_BUTTON_DPAD_UP} if pad else {"R": KEY_R, "T": KEY_T, "G": KEY_G, "H": KEY_H}
	var out := PackedStringArray()
	for part in line.split("     "):
		var key := part.get_slice(":", 0)
		if not codes.has(key) or not Controls.busy(codes[key], pad):
			out.append(part)
	return "     ".join(out)


func toggle_pause() -> void:
	if not _end.visible:
		set_pause(not pause.visible)


## Online it stops for both of you, and either one can carry on.
## Something else than "Paused" at the top.
func say_paused(why: String) -> void:
	_pause_title.text = why


## who: whoever else did it, online.
func set_pause(on: bool, who := "") -> void:
	if on:
		show_controls(main.pad_last)                # for whatever it was paused with, also when that isn't what they play with
	pause.visible = on
	get_tree().paused = on
	if main.phone:
		main._pace()                                 # it's asleep while paused, so now
	main.drop_presses()
	_pause_title.text = (text.friend_paused as String).format({"who": who}) if who != "" else text.paused
	_knocks = 0
	_ask_leave(false)
	_show_lab()
	main.lab.visible = false
	if on:
		(pause.get_meta("first") as Button).grab_focus()
		if main.lab.on != "":
			main.lab.open()


## Paused, and somebody presses something on the other one: its picture. Not for a click, or the buttons would move away from under it.
func _input(e: InputEvent) -> void:
	if pause.visible and get_tree().paused and e.is_pressed() and (e is InputEventKey or e is InputEventJoypadButton):
		main.pad_last = e is InputEventJoypadButton
		show_controls(main.pad_last)


## While it's paused only this part of the game is awake.
func _unhandled_input(e: InputEvent) -> void:
	if pause.visible and (e.is_action_pressed("ui_cancel") or e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_START):
		get_viewport().set_input_as_handled()
		pause_pressed.emit()


func toggle_fullscreen() -> void:
	var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)


func _build_panel() -> void:
	panel = PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Style.PANEL
	box.set_content_margin_all(14)
	box.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel", box)
	add_child(panel)
	var col := VBoxContainer.new()
	panel.add_child(col)
	var title := Label.new()
	title.text = text.tune_title
	col.add_child(title)
	var names: Dictionary = text.tune
	for k: String in names:
		var row := HBoxContainer.new()
		col.add_child(row)
		var l := Label.new()
		l.text = names[k]
		l.custom_minimum_size.x = 330
		l.add_theme_font_size_override("font_size", 14)
		row.add_child(l)
		var s := HSlider.new()
		var base: float = defaults[k]
		s.min_value = base * 0.4
		s.max_value = base * 1.8
		s.step = base * 0.02
		s.value = tune[k]
		s.custom_minimum_size = Vector2(170, 20)
		s.focus_mode = Control.FOCUS_NONE
		row.add_child(s)
		var v := Label.new()
		v.custom_minimum_size.x = 56
		v.add_theme_font_size_override("font_size", 14)
		v.text = "%d%%" % roundi(tune[k] / base * 100.0)
		row.add_child(v)
		_rows[k] = s
		s.value_changed.connect(func(x: float) -> void:
			tune[k] = x
			v.text = "%d%%" % roundi(x / base * 100.0)
			tuned.emit())
	var reset := Button.new()
	reset.text = text.tune_reset
	reset.focus_mode = Control.FOCUS_NONE
	reset.pressed.connect(func() -> void:
		for k: String in _rows:
			(_rows[k] as HSlider).value = defaults[k])
	col.add_child(reset)
	_fps = Label.new()
	_fps.add_theme_font_size_override("font_size", 13)
	col.add_child(_fps)
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.position += Vector2(-16, 16)
	panel.visible = false


func close_all() -> void:
	pause.visible = false
	_end.visible = false
	panel.visible = false
	get_tree().paused = false
	_banner.clear()
	_live.visible = false
	_tag_t = 0.0
	_coming = false


func _build_end() -> void:
	_end = ColorRect.new()
	(_end as ColorRect).color = Color(0.02, 0.03, 0.06, 0.84)
	add_child(_end)
	_end.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mid := CenterContainer.new()
	_end.add_child(mid)
	mid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	mid.add_child(col)
	_end_title = Label.new()
	_end_title.add_theme_font_size_override("font_size", 64)
	_end_title.add_theme_font_override("font", Style.font("big"))
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_end_title)
	_end_text = Label.new()
	_end_text.add_theme_font_size_override("font_size", 27)
	_end_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_end_text)
	_sheet = VBoxContainer.new()
	_sheet.add_theme_constant_override("separation", 14)
	col.add_child(_sheet)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	col.add_child(row)
	for b: Array in [["again", func() -> void: again_pressed.emit()], ["leave", func() -> void: leave_pressed.emit()]]:
		var bt := Button.new()
		bt.text = text[b[0]]
		bt.custom_minimum_size = Vector2(220, 50)
		bt.pressed.connect(b[1])
		row.add_child(bt)
	_goals = ScrollContainer.new()
	_goals.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	MoreBelow.on(_goals)
	_goals.follow_focus = true
	_goals.custom_minimum_size = Vector2(860, 330)
	_goals_col = VBoxContainer.new()
	_goals_col.add_theme_constant_override("separation", 10)
	_goals.add_child(_goals_col)
	_goals.visible = false
	col.add_child(_goals)
	col.move_child(_goals, _sheet.get_index() + 1)
	_goals_bt = Button.new()
	_goals_bt.custom_minimum_size = Vector2(220, 50)
	_goals_bt.pressed.connect(func() -> void: _show_goals(not _goals.visible))
	row.add_child(_goals_bt)
	row.move_child(_goals_bt, 1)
	_again_bt = row.get_child(0)
	_end.set_meta("first", _again_bt)
	_end.visible = false


# ---------------------------------------------------------------- things that happen in a game
func new_game(sim: Sim, tally: Tally) -> void:
	close_all()
	_tally = tally
	_now = sim


## A short call in small letters under the clock: offside, icing and so on.
func tag(what: String, seconds := 2.2) -> void:
	_tag = what
	_tag_t = seconds


## A replay is showing: everything but the banner gets out of the way.
func replay(on: bool) -> void:
	_replaying = on
	_live.visible = on
	if not on:
		_banner.clear()


## One of the best plays: what it was and who did it.
func play(title: String, nm: String, team: Dictionary, colour: Color, line: String) -> void:
	_banner.show_it(title, nm, team, colour, func() -> String: return line, 99.0)


## Watched one from the list after the game: back to the list.
func back_to_end() -> void:
	_end.visible = true
	_show_goals(true)


## After the game: every goal and the other best plays, to watch again or keep.
func _show_goals(on: bool) -> void:
	_sheet.visible = not on
	_goals.visible = on
	_goals_bt.text = text.best.sheet if on else text.best.list
	for c in _goals_col.get_children():
		_goals_col.remove_child(c)
		c.queue_free()
	if not on:
		return
	for c: Dictionary in main.best.listed():
		var w: Dictionary = main.best.words(c)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		_goals_col.add_child(row)
		var says := VBoxContainer.new()
		says.add_theme_constant_override("separation", 0)
		row.add_child(says)
		_cell(says, w.name, 21, 560, Style.PAPER, "bold", HORIZONTAL_ALIGNMENT_LEFT)
		_cell(says, w.line, 17, 560, Style.DIM, "medium", HORIZONTAL_ALIGNMENT_LEFT)
		_small_button(row, text.best.watch, func(_b: Button) -> void:
			_end.visible = false
			main.play_reel("one", [c] as Array[Dictionary]))
		var kb := _small_button(row, text.best.kept if c.has("kept") else text.best.keep, func(b: Button) -> void:
			if main.best.keep(c):
				b.text = text.best.kept
				b.disabled = true)
		kb.disabled = c.has("kept")


func _small_button(row: Control, what: String, act: Callable) -> Button:
	var b := Button.new()
	b.text = what
	b.custom_minimum_size = Vector2(120, touch.set_up.row_height if main.phone else 42)
	b.pressed.connect(act.bind(b))
	row.add_child(b)
	return b


## A cutscene is on: it has its own writing.
func scene(on: bool) -> void:
	_replaying = on
	_live.visible = false
	_banner.clear()


func _name(sim: Sim, idx: int) -> String:
	var info := _info(sim, idx)
	return "#%d  %s" % [int(info.number), (info.name as String).to_upper()]


func _info(sim: Sim, idx: int) -> Dictionary:
	var p := sim.runners[idx]
	return sim.m.teams[p.team].players[p.who]


func _score_line(sim: Sim) -> String:
	var g := sim.m
	return "%s %d  -  %d %s" % [g.teams[0].short, g.score[0], g.score[1], g.teams[1].short]


func goal(sim: Sim, who: int, looks: Array) -> void:
	var team := sim.runners[who].team if who >= 0 else (0 if sim.m.att[0] == signf(sim.bpos.x) else 1)
	var t: Dictionary = sim.m.teams[team]
	var more := ""
	var title: String = text.goal
	if who >= 0:
		var n: int = _tally.of(team, sim.runners[who].who).g
		if n > 0 and n % 3 == 0:
			title = text.hat_trick
		if n > 1:
			more = "      " + (text.tally as String).format({"n": n})
		elif not _tally.last_help.is_empty():
			var names: Array = _tally.last_help.map(func(k: int) -> String: return (t.players[k].name as String).get_slice(" ", 1))
			more = "      " + (text.helped as String).format({"who": (text.and_word as String).join(names)})
	_coming = false
	_banner.show_it(title, _name(sim, who) if who >= 0 else (t.name as String).to_upper(), t, looks[team][0], func() -> String: return _score_line(sim) + more, 99.0)


## Penalties and breaks get the banner. Everything else is a small call under the clock.
func whistle(sim: Sim, kind: String, who: int, looks: Array) -> void:
	if kind == "delayed_penalty":
		_coming = true
		return
	if kind == "too_early" or kind == "penalty_over":
		return
	_coming = false
	if kind == "hurt" and who >= 0:
		var side := sim.runners[who].team
		_banner.show_it(text.hurt, _name(sim, who), sim.m.teams[side], looks[side][0], func() -> String: return (text.hurt_line as String).format({"n": int(sim.m.r.hurt_minutes)}), 99.0)
	elif kind == "no_goal_crease" and who >= 0:
		var side := sim.runners[who].team
		_banner.show_it(text.no_goal, _name(sim, who), sim.m.teams[side], looks[side][0], func() -> String: return text.no_goal_crease_line, 99.0)
	elif who >= 0:
		var team := sim.runners[who].team
		var shot := sim.m.next == "shot"
		_banner.show_it(text[kind], _name(sim, who), sim.m.teams[team], looks[team][0], func() -> String: return penalty_words(sim.m, kind, team, shot), 99.0)
	elif kind == "fighting":
		_banner.show_it(text.fighting, _score_line(sim), {}, Style.HOT, func() -> String: return fight_words(sim.m), 99.0)
	elif kind == "hurt":
		pass
	elif kind in ["half_time", "overtime"]:
		_banner.show_it(text[kind], _score_line(sim), {}, Style.HOT, func() -> String: return text.why[kind], 99.0)
	else:
		tag(text[kind])


## Who pays for a fight: both, or only whoever threw a punch.
func fight_words(g: Match) -> String:
	var paid: Array[int] = []
	for who: int in [g.fight.a, g.fight.b]:
		if g.fight.threw(who) and g.r.penalties:
			paid.append(1 if who % 10 > 4 or who == 11 else 0)
	return (text["fight_line" if paid.size() == 2 else "fight_line_one" if paid.size() == 1 else "fight_line_none"] as String).format({"n": g.minutes("fighting"), "team": g.teams[paid[0]].short if paid.size() == 1 else ""})


## With a replay of an offside or a hand pass: who it was, and how far over the line (feet) or who got the pass.
func seen(sim: Sim, kind: String, who: int, looks: Array, n: int) -> void:
	var team := sim.runners[who].team
	var line: String = ""
	if kind == "offside":
		line = (text.offside_by as String).format({"n": n})
	elif n >= 0:
		line = (text.pass_to as String).format({"who": _name(sim, n)})
	_banner.show_it(text[kind], _name(sim, who), sim.m.teams[team], looks[team][0], func() -> String: return line, 99.0)


## What a penalty means, under what it was for.
func penalty_words(g: Match, kind: String, team: int, shot: bool) -> String:
	var line: String = text.penalty_shot_line if shot else text.penalty_line
	if kind == "ref_hit":
		var left := int(g.r.ref_limit) - g.ref_hits[team]
		line = text.ref_line if left > 1 else (text.ref_last_line if left == 1 else text.forfeit)
	return line.format({"why": text.penalty_why.get(kind, ""), "n": g.minutes(kind), "team": g.teams[team].short})


func lineup() -> void:
	_banner.clear()
	_coming = false
	_tag_t = minf(_tag_t, 0.4)


func game_over(sim: Sim, my_team: int, carries_on := "") -> void:
	var g := sim.m
	for_season = carries_on
	_again_bt.text = text.go_on if carries_on != "" else text.again
	_fill_sheet(sim)
	_show_goals(false)
	_goals_bt.visible = not main.best.listed().is_empty()
	_end_title.text = text.tied if g.won_by < 0 else (text.you_win if g.won_by == my_team else text.you_lose)
	if g.won_by >= 0 and main.beside():
		_end_title.text = (text.one_wins as String).format({"n": sim.human_team.find(g.won_by) + 1}) if sim.human_team.count(g.won_by) == 1 else (text.side_wins as String).format({"n": g.won_by + 1})
	_end_text.text = "%s  %d  -  %d  %s" % [g.teams[0].name, g.result()[0], g.result()[1], g.teams[1].name]
	if g.forfeit() >= 0:
		_end_text.text += "      " + (text.forfeit as String).format({"team": g.teams[g.forfeit()].short})
	pause.visible = false
	_banner.clear()
	get_tree().paused = false
	_end.visible = true
	(_end.get_meta("first") as Button).grab_focus()


func _cell(into: Container, what: String, px: int, wide: float, c := Style.PAPER, face := "medium", al := HORIZONTAL_ALIGNMENT_RIGHT) -> void:
	var l := Label.new()
	l.text = what
	l.custom_minimum_size.x = wide
	l.horizontal_alignment = al
	l.add_theme_font_override("font", Style.font(face))
	l.add_theme_font_size_override("font_size", Style.fit(Style.font(face), what, px, wide) if wide > 100.0 else px)
	l.add_theme_color_override("font_color", c)
	into.add_child(l)


## The best five from each team, the goalie, the team totals and the three stars.
func _fill_sheet(sim: Sim) -> void:
	for c in _sheet.get_children():
		_sheet.remove_child(c)
		c.queue_free()
	var g := sim.m
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 56)
	_sheet.add_child(both)
	for team in 2:
		var side := VBoxContainer.new()
		both.add_child(side)
		var grid := GridContainer.new()
		grid.columns = 5
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 1)
		side.add_child(grid)
		_cell(grid, (g.teams[team].name as String).to_upper(), 19, 226, Style.HOT, "bold", HORIZONTAL_ALIGNMENT_LEFT)
		for k: String in ["g", "a", "s", "h"]:
			_cell(grid, text.sheet[k], 16, 52, Style.DIM)
		for who: int in _tally.best(team).slice(0, 5):
			var r := _tally.of(team, who)
			_cell(grid, "%d   %s" % [int(g.teams[team].players[who].number), g.teams[team].players[who].name], 19, 226, Style.PAPER, "medium", HORIZONTAL_ALIGNMENT_LEFT)
			for k: String in ["g", "a", "s", "h"]:
				_cell(grid, str(r[k]) if r[k] > 0 else "-", 19, 52, Style.PAPER if r[k] > 0 else Style.DIM)
		var faced := g.shots[1 - team]
		_cell(side, (text.sheet.saves as String).format({"who": g.teams[team].goalie.name, "n": maxi(faced - g.score[1 - team], 0), "all": faced}), 17, 0, Style.DIM, "medium", HORIZONTAL_ALIGNMENT_LEFT)
		_cell(side, (text.sheet.team as String).format({"s": g.shots[team], "h": g.hits[team], "f": _tally.total(team, "f"), "p": _tally.total(team, "p")}), 17, 0, Style.DIM, "medium", HORIZONTAL_ALIGNMENT_LEFT)
	var stars: Array = _tally.stars(g).map(func(x: Array) -> String: return "%s, %s" % [(g.teams[x[0]].players[x[1]] if x[1] >= 0 else g.teams[x[0]].goalie).name, g.teams[x[0]].short])
	if stars.size() == 3:
		_cell(_sheet, (text.sheet.stars as String).format({"a": stars[0], "b": stars[1], "c": stars[2]}), 20, 0, Style.PAPER, "bold", HORIZONTAL_ALIGNMENT_CENTER)


func again_note(line: String) -> void:
	_end_text.text += "\n" + line


func update(_from: Node3D, dt: float) -> void:
	var sim: Sim = main.sim
	var game: bool = main.mode == "game" and not _replaying
	var practice: bool = main.mode == "practice"
	_board.visible = game
	_map.visible = game and not (touch.on and main.lab.on != "")      # on a phone "again" sits there
	_plate.visible = game
	_lines.visible = game
	var two: bool = game and not main.others.is_empty()
	for k in _plates.size():
		_plates[k].visible = game and k < main.others.size()
	_edges.visible = two
	_sign.visible = game and not touch.on
	if _sign.visible:
		_sign.show_draw(main)
	_ring_side.show_fight(main)
	_tags.visible = game and (main.net != null and main.net.names.size() > 2 or main.others.size() > 1)
	if _tags.visible:
		_tags.show_names(main)
	_lines2.visible = two and main.beside()
	_score.visible = practice
	_shot.visible = practice
	_who.visible = practice
	_choice_row.visible = practice
	_hint.visible = practice
	if practice:
		_score.text = (text.score as String).format({"goals": sim.goals, "shots": sim.shots})
		_shot.text = (text.shot_speed as String).format({"kmh": roundi(sim.last_shot_kmh)}) if sim.last_shot_kmh > 0.0 else ""
	var pad: bool = main.controls.using_pad
	if practice:
		_hint.text = _still_works(text.hint_pad if pad else text.hint_keys, pad)
	_hint.visible = practice and not touch.on
	_lab_line.text = main.lab.showing.capitalize()
	_skip.visible = main.replay_on() and Filming.filming() == "" and not main.film.on_phone() and not main.scene and not main.menu.visible and not pause.visible
	if _skip.visible:
		_skip.size = Vector2(150, touch.set_up.row_height) if touch.on or main.phone else Vector2(130, 46)
		_skip.position = Vector2(get_viewport().get_visible_rect().size.x - _skip.size.x - 28.0 - touch.inset.z, 24.0 + touch.inset.y)
	_thumbs(touch.on)
	show_controls(main.pad_last)
	if game:
		var at: int = main.my_ctrl()
		_plate.show_player(sim, at, main.shirts(sim.m.teams[0], sim.m.teams[1]), text.creator)
		_lines.show_lines(sim, main._my_team(), text, pad, touch.on)
		_plate.mark = main.RING[0] if two else Color.TRANSPARENT
		_plate.scale = Vector2.ONE
		if two:
			var apart: bool = main.beside()
			if apart:
				var their: int = 1 - sim.human_team[0]
				_lines2.show_lines(sim, their, text, main.everyone()[sim.human_team.find(their)].using_pad)
			var all := get_viewport().get_visible_rect().size
			var left := all.y - 108.0 - _lines.tall()                  # your side's go up from the lines, the others' from the little map
			var right := all.y - 170.0
			var small := 0.72 if main.others.size() > 1 else 1.0        # three or four people: smaller ones, or there's no ice left to see
			_plate.scale = Vector2.ONE * small
			right += 53.0 * (1.0 - small)
			for k in main.others.size():
				var plate := _plates[k]
				plate.scale = Vector2.ONE * small
				plate.mark = main.RING[k + 1]
				plate.show_player(sim, sim.ctrl_of(k + 1), main.shirts(sim.m.teams[0], sim.m.teams[1]), text.creator)
				if (sim.human_team[k + 1] == sim.human_team[0]) if apart else k % 2 == 1:
					left -= 60.0 * small
					plate.position = Vector2(28.0, left)
				else:
					plate.position = Vector2(all.x - 20.0 - plate.wide() * small, right)
					if apart and right > all.y - 180.0:
						right = all.y - 182.0 - _lines2.tall()
					right -= 60.0 * small
			_edges.show_edges(main)
		_board.show_game(sim, text, main.net, main.shirts(sim.m.teams[0], sim.m.teams[1]), _under_score(sim, dt))
		_map.show_game(main)
	_tag_t -= dt
	if panel.visible:
		_fps.text = "%d frames a second" % Engine.get_frames_per_second()


## What hangs over people, once more after the camera has moved, or it trails behind them.
func over_heads() -> void:
	if _tags.visible:
		_tags.show_names(main)
	if _edges.visible:
		_edges.show_edges(main)


## A call on its way matters more than which line came on.
func _under_score(sim: Sim, dt: float) -> String:
	var arm := _arm_up(sim, dt)
	return arm if arm != "" and (_tag_t <= 0.0 or Officials.waiting(sim) != "") else (_tag if _tag_t > 0.0 else "")


## What the referee has their arm up for. It stays a moment, or a short one would only be a flash.
var _up_for := ""
var _up_left := 0.0

func _arm_up(sim: Sim, dt: float) -> String:
	var now := Officials.waiting(sim)
	if now == "" and _coming:
		now = "penalty"
	_up_left = 0.7 if now != "" else (_up_left - dt if sim.m.live() else 0.0)
	if now != "":
		_up_for = now
	return text.arm_up[_up_for] if _up_left > 0.0 else ""


## Under the thumbs is no place for a name or a map: on a touch screen they move to the top.
var _up_top := false

func _thumbs(up: bool) -> void:
	if up == _up_top and not up:
		return
	_up_top = up
	var all := get_viewport().get_visible_rect().size
	_banner.position.x = all.x * 0.5 - (maxf(1500.0 - all.x, 0.0) * 0.4 if up else 0.0)      # clear of the buttons on a short, wide phone
	if up:
		_plate.position = Vector2(touch.inset.x + 20.0, touch.inset.y + 14.0)
		_lines.position = Vector2(touch.inset.x + 26.0, touch.inset.y + 136.0)
		_map.position = Vector2(all.x - touch.inset.z - MiniMap.SIZE.x - 86.0, touch.inset.y + 14.0)
		_live.position = Vector2(touch.inset.x + 28.0, touch.inset.y + 24.0)
	else:
		_plate.position = Vector2(28.0, all.y - 98.0)
		_lines.position = Vector2(34.0, all.y - 108.0)
		_map.position = all - MiniMap.SIZE - Vector2(20, 18)


# ---------------------------------------------------------------- the scoreboard, like on TV
## Slanted plates: team, score, clock, score, team. Penalties and notes hang underneath.
class Scoreboard extends Control:
	var d := {}
	var _was := ""

	func show_game(sim: Sim, text: Dictionary, net: Variant, looks: Array, call: String) -> void:
		var g := sim.m
		var pens: Array = [[], []]
		var waits := [0, 0]                      # in the box, but their time hasn't started
		for n in g.pens.size():
			var p := g.pens[n]
			var k: int = sim.runners[p.who].team
			if g._serving(n):
				pens[k].append("%s  %d:%02d" % [text.penalty, int(p.t) / 60, int(p.t) % 60])
			else:
				waits[k] += 1
		for k in 2:
			if waits[k] > 0:
				pens[k][-1] += "  +%d" % waits[k]
		var c := ceili(g.clock)
		d = {"names": [g.teams[0].short, g.teams[1].short], "colours": [looks[0][0], looks[1][0]], "score": g.score.duplicate(), "clock": "%d:%02d" % [c / 60, c % 60],
			"half": (text.halves[mini(g.half, 3) - 1] as String).to_upper(), "pens": pens, "late": g.clock < 60.0, "shots": g.shots.duplicate(),
			"mid": call, "ping": "" if net == null else (text.ping as String).format({"ms": net.ping_ms})}
		var now := str(d)
		if now != _was:
			_was = now
			queue_redraw()

	func _slab(x: float, y: float, w: float, h: float, c: Color, lean := 9.0) -> void:
		draw_colored_polygon(PackedVector2Array([Vector2(x + lean, y), Vector2(x + w + lean, y), Vector2(x + w, y + h), Vector2(x, y + h)]), c)

	func _word(what: String, x: float, y: float, w: float, px: int, c: Color, face := "bold", al := HORIZONTAL_ALIGNMENT_CENTER) -> void:
		draw_string(Style.font(face), Vector2(x, y), what, al, w, px, c)

	func _draw() -> void:
		if d.is_empty():
			return
		_slab(-262, 14, 520, 52, Color(0, 0, 0, 0.35))                     # a soft edge underneath
		_slab(-260, 12, 520, 50, Style.INK)
		for k in 2:
			var x := -260.0 if k == 0 else 142.0
			var c: Color = d.colours[k]
			_slab(x, 12, 118, 50, c)
			_slab(x, 57, 118, 5, c.darkened(0.35), 1.0)
			_word(d.names[k], x + 5, 49, 118, 36, Style.on(c), "big")
			_word(str(d.score[k]), -138.0 if k == 0 else 82.0, 51, 60, 44, Color.WHITE)
		_slab(-76, 12, 154, 50, Color(0.10, 0.13, 0.20))
		_word(d.clock, -71, 42, 148, 34, Style.HOT if d.late else Color.WHITE)
		_word(d.half, -74, 57, 148, 14, Style.DIM, "bold")
		for k in 2:
			for n in d.pens[k].size():
				var x := -258.0 if k == 0 else 128.0
				_slab(x, 68 + n * 26, 126, 23, Color(0.75, 0.10, 0.08, 0.95), 4.0)
				_word(d.pens[k][n], x + 2, 86 + n * 26, 126, 18, Color.WHITE)
		if d.mid != "":
			var w := maxf(Style.font("bold").get_string_size(d.mid, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 34.0, 120.0)
			_slab(-w * 0.5, 68, w, 24, Style.HOT, 4.0)
			_word(d.mid, -w * 0.5 + 2, 86, w, 17, Style.INK)
		if d.ping != "":
			_word(d.ping, 280, 44, 120, 16, Style.DIM, "medium", HORIZONTAL_ALIGNMENT_LEFT)


## "REPLAY", top left, with a blinking dot.
class LiveTag extends Control:
	var word := ""

	func _process(_dt: float) -> void:
		if visible:
			queue_redraw()

	func _draw() -> void:
		var w := Style.font("bold").get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 54.0
		draw_colored_polygon(PackedVector2Array([Vector2(6, 0), Vector2(w + 6, 0), Vector2(w, 32), Vector2(0, 32)]), Style.PANEL)
		draw_circle(Vector2(20, 16), 6.0, Color(0.95, 0.12, 0.08, 1.0 if Time.get_ticks_msec() % 1000 < 600 else 0.25))
		draw_string(Style.font("bold"), Vector2(36, 23), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)


## Who you are, bottom left: number, name and how much sprint is left.
class Plate extends Control:
	var _n := ""
	var _who := ""
	var _c := Color.WHITE
	var _breath := 1.0
	var _size := ""
	var _px := 24                             # smaller for a long name
	var mark := Color.TRANSPARENT             # two people on this PC: the colour of the ring under this one

	func wide() -> float:
		return 0.0 if _n == "" else 118.0 + Style.font("bold").get_string_size(_who, HORIZONTAL_ALIGNMENT_LEFT, -1, _px).x + Style.font("medium").get_string_size(_size, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x

	func show_player(sim: Sim, at: int, looks: Array, words: Dictionary) -> void:
		_n = ""
		if at >= 0 and not sim.runners[at].out:
			var p := sim.runners[at]
			var info: Dictionary = sim.m.teams[p.team].players[p.who]
			_n = str(int(info.number))
			_who = (info.name as String).to_upper()
			_px = Style.fit(Style.font("bold"), _who, 24, 210.0)
			_c = looks[p.team][0]
			_breath = p.stamina
			_size = Teams.size_words(info, words)
		queue_redraw()

	func _draw() -> void:
		if _n == "":
			return
		var f := Style.font("bold")
		var small := Style.font("medium")
		var name_w := f.get_string_size(_who, HORIZONTAL_ALIGNMENT_LEFT, -1, _px).x
		var size_w := small.get_string_size(_size, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		var w := name_w + size_w + 52.0
		draw_colored_polygon(PackedVector2Array([Vector2(8, 0), Vector2(66 + w, 0), Vector2(58 + w, 46), Vector2(0, 46)]), Style.PANEL)
		draw_colored_polygon(PackedVector2Array([Vector2(8, 0), Vector2(66, 0), Vector2(58, 46), Vector2(0, 46)]), _c)
		draw_rect(Rect2(0, 48, wide(), 5), mark)
		draw_string(Style.font("big"), Vector2(4, 34), _n, HORIZONTAL_ALIGNMENT_CENTER, 58, 32, Style.on(_c))
		draw_string(f, Vector2(76, 27), _who, HORIZONTAL_ALIGNMENT_LEFT, -1, _px, Color.WHITE)
		draw_string(small, Vector2(94 + name_w, 26), _size, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Style.DIM)
		draw_rect(Rect2(74, 34, w - 26, 6), Color(1, 1, 1, 0.16))
		draw_rect(Rect2(74, 34, (w - 26) * _breath, 6), Color(0.32, 0.86, 0.45) if _breath > 0.25 else Style.HOT)


# ---------------------------------------------------------------- your lines and how much is left in their legs
class Lines extends Control:
	const ROW := 25.0
	const WIDE := 118.0
	var _rows: Array[Dictionary] = []
	var _key := ""

	var _how := ""                                 # the way they're defending, over the lines
	var _how_key := ""

	func show_lines(sim: Sim, team: int, words: Dictionary, pad: bool, touch := false) -> void:
		_rows.clear()
		var g := sim.m
		var n: int = (g.teams[team].players as Array).size() / 5
		if n > 1 and g.half < 3:
			for k in n:
				var legs := 0.0
				var hurt := false
				for who in g.five(team, sim, k):
					legs += float(g.fresh[team][who]) * 0.2
				for job in 5:
					hurt = hurt or g.hurt[team][k * 5 + job] > 0.0 and not g.gone(team, k * 5 + job)
				_rows.append({"name": (words.line as String).format({"n": k + 1}), "legs": legs, "on": g.line[team] == k, "hurt": hurt})
		_key = Controls.name_of("change", pad).to_upper()
		_how = "" if touch else (words.defence_row as String).format({"how": (words.defences["house" if g.shorthanded(sim, team) else g.defence(team)] as String).to_upper()})
		_how_key = Controls.name_of("tactic", pad).to_upper()
		queue_redraw()

	func tall() -> float:
		return (_rows.size() + (1 if _how != "" else 0)) * ROW + 3.0

	func _draw() -> void:
		var f := Style.font("bold")
		if _how != "":
			var y := -(_rows.size() + 1) * ROW - 3.0
			var w := f.get_string_size(_how_key, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 8.0
			draw_rect(Rect2(0, y, WIDE + 74, ROW - 3), Color(Style.PANEL, 0.6))
			draw_string(f, Vector2(12, y + 17), _how, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Style.PAPER)
			draw_rect(Rect2(WIDE + 71 - w, y + 3, w, 16), Color(Style.PAPER, 0.75))
			draw_string(f, Vector2(WIDE + 71 - w, y + 16), _how_key, HORIZONTAL_ALIGNMENT_CENTER, w, 14, Style.INK)
		for k in _rows.size():
			var d := _rows[k]
			var y := (k - _rows.size()) * ROW
			var c := Style.PAPER if d.on else Style.DIM
			draw_rect(Rect2(0, y, WIDE + 74, ROW - 3), Style.PANEL if d.on else Color(Style.PANEL, 0.6))
			if d.on:
				draw_rect(Rect2(0, y, 4, ROW - 3), Style.HOT)
			draw_string(f, Vector2(12, y + 17), d.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, c)
			draw_rect(Rect2(62, y + 8, WIDE - 8, 6), Color(1, 1, 1, 0.16))
			var tired: bool = d.legs < 0.68
			draw_rect(Rect2(62, y + 8, (WIDE - 8) * d.legs, 6), Style.HOT if tired else Color(0.32, 0.86, 0.45, 1.0 if d.on else 0.6))
			if d.hurt:                                     # one of them is hurt: a small red cross
				draw_rect(Rect2(WIDE + 60, y + 9, 10, 4), Color(0.95, 0.2, 0.2))
				draw_rect(Rect2(WIDE + 63, y + 6, 4, 10), Color(0.95, 0.2, 0.2))
			elif d.on and tired:                           # time to change: this is the button
				draw_rect(Rect2(WIDE + 57, y + 2, 15, 18), Style.PAPER)
				draw_string(f, Vector2(WIDE + 57, y + 17), _key, HORIZONTAL_ALIGNMENT_CENTER, 15, 15, Style.INK)


# ---------------------------------------------------------------- where you are when you're out of the picture
class Edges extends Control:
	const IN := 46.0
	var _at: Array = []

	func show_edges(main: Node3D) -> void:
		_at.clear()
		var cam: Camera3D = main.cam
		for h in main.sim.human_team.size():
			var k: int = main.ctrl_of(h)
			if k < 0 or main.sim.runners[k].out or main._replay >= 0.0:
				continue
			var at: Vector3 = main.actors[k].fig.global_position + Vector3(0, 0.9, 0)
			var p := cam.unproject_position(at)
			if cam.is_position_behind(at):
				p = Vector2(size.x - p.x, size.y + 200.0)
			if not Rect2(Vector2.ZERO, size).grow(10.0).has_point(p):
				var to := Vector2(clampf(p.x, IN, size.x - IN), clampf(p.y, IN + 60.0, size.y - (IN if p.x > 500.0 and p.x < size.x - 500.0 else 240.0)))
				_at.append([to, (p - to).normalized(), main.ring_of(h)])
		queue_redraw()

	func _draw() -> void:
		for d: Array in _at:
			var way: Vector2 = d[1]
			var out := Vector2(-way.y, way.x)
			for g: float in [1.35, 1.0]:                # a dark edge round it
				var c: Color = Style.INK if g > 1.0 else Color(d[2], 1.0)
				draw_colored_polygon(PackedVector2Array([d[0] + way * 20.0 * g, d[0] - way * 12.0 * g + out * 16.0 * g, d[0] - way * 12.0 * g - out * 16.0 * g]), c)


# ---------------------------------------------------------------- a face-off: which button, and when. A picture beside your player.
class DrawSign extends Control:
	var _at: Array = []                      # [where, wait/now/early, gamepad]

	func show_draw(main: Node3D) -> void:
		_at.clear()
		for h in 1 + main.others.size():
			var k: int = main.ctrl_of(h) if main.others else main.my_ctrl()
			var how: String = main.draw_state(k)
			if main.fights(k) and main.sim.m.fight.ko < 0 and main.sim.m.fight.t < 4.0 and not (main.controls as Controls).by_touch():      # any button: that's a punch
				how = "wait" if not main.sim.m.fight.ready(main.sim.m.r) or fmod(main.sim.m.fight.t, 0.4) < 0.2 else "now"
			if how == "":
				continue
			var feet: Vector3 = main.actors[k].fig.global_position
			if not main.cam.is_position_behind(feet):
				_at.append([main.cam.unproject_position(feet) + Vector2(-150, -30), how, main.everyone()[h].using_pad])
		queue_redraw()

	func _draw() -> void:
		for d: Array in _at:
			var c: Vector2 = d[0]
			var lit: Color = {"wait": Color(1, 1, 1, 0.16), "now": Color(0.15, 0.85, 0.35), "early": Color(0.9, 0.12, 0.08)}[d[1]]
			var now: bool = d[1] == "now"
			if now:
				draw_circle(c, 54.0, Color(lit, 0.30))
			if d[2]:                                 # a gamepad's four buttons: any of them
				draw_circle(c, 40.0, Style.PANEL)
				for w: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
					draw_circle(c + w * 20.0, 10.5, lit)
					draw_arc(c + w * 20.0, 10.5, 0, TAU, 24, Style.PAPER, 2.0, true)
				continue
			var body := StyleBoxFlat.new()           # a mouse: either button
			body.bg_color = Style.PANEL
			body.border_color = Style.PAPER
			body.set_border_width_all(3)
			body.set_corner_radius_all(24)
			draw_style_box(body, Rect2(c - Vector2(25, 38), Vector2(50, 76)))
			for s: float in [-1.0, 1.0]:
				var b := StyleBoxFlat.new()
				b.bg_color = lit
				b.corner_radius_top_left = 20 if s < 0.0 else 2
				b.corner_radius_top_right = 20 if s > 0.0 else 2
				draw_style_box(b, Rect2(c + Vector2(-20.0 if s < 0.0 else 1.5, -33.0 + (3.0 if now else 0.0)), Vector2(18.5, 28)))
			draw_line(c + Vector2(-23, -2), c + Vector2(23, -2), Style.PAPER, 2.0)


# ---------------------------------------------------------------- a fight: how much each of them has left, over their heads
class FightBars extends Control:
	var _at: Array = []                      # [where, how much, colour, name]

	func show_fight(main: Node3D) -> void:
		var was := _at.size()
		_at.clear()
		if main.sim and main.sim.m and main.sim.m.fight.on and main.sim.m.fight.ko_t < 0.8 and main._replay < 0.0 and main.scene == null:
			var f: Fight = main.sim.m.fight
			for k in 2:
				var idx := f.a if k == 0 else f.b
				var p: Runner = main.sim.runners[idx]
				var team: Dictionary = main.sim.m.teams[p.team]
				var top: Vector3 = main.actors[idx].fig.global_position + Vector3(0, 2.0 * p.tall, 0)
				_at.append([main.cam.unproject_position(top), f.sides[k].left, Color(team.shirt as String), team.players[p.who].name, idx == main.my_ctrl()])
		if _at.size() == 2:                      # side by side, however close they stand
			var gap := 196.0 - absf(_at[0][0].x - _at[1][0].x)
			if gap > 0.0:
				var s := signf(_at[0][0].x - _at[1][0].x + 0.01)
				_at[0][0].x += s * gap * 0.5
				_at[1][0].x -= s * gap * 0.5
			_at[0][0].y = minf(_at[0][0].y, _at[1][0].y)
			_at[1][0].y = _at[0][0].y
		if was > 0 or not _at.is_empty():
			queue_redraw()

	func _draw() -> void:
		var f := Style.font("bold")
		for d: Array in _at:
			var c: Vector2 = d[0]
			var box := Rect2(c + Vector2(-85, -14), Vector2(170, 14))
			draw_rect(box.grow(3), Style.HOT if d[4] else Color(Style.INK, 0.8))
			draw_rect(box, Style.INK)
			draw_rect(Rect2(box.position, Vector2(170 * float(d[1]), 14)), Color(0.32, 0.86, 0.45) if d[1] > 0.3 else Color(0.95, 0.2, 0.15))
			var px := Style.fit(f, d[3], 20, 200.0)
			draw_string_outline(f, c + Vector2(-100, -24), d[3], HORIZONTAL_ALIGNMENT_CENTER, 200, px, 6, Color(Style.INK, 0.8))
			draw_string(f, c + Vector2(-100, -24), d[3], HORIZONTAL_ALIGNMENT_CENTER, 200, px, Color.WHITE)


# ---------------------------------------------------------------- three or more people: who's who. Online over everybody's head but yours, on one PC over everybody's
class Tags extends Control:
	var _at: Array = []

	func show_names(main: Node3D) -> void:
		_at.clear()
		var cam: Camera3D = main.cam
		if main.sim.m.phase in [Match.Ph.DRAW, Match.Ph.PLAY, Match.Ph.STOP] and main._replay < 0.0:
			var here: bool = main.net == null
			for h: int in (main.sim.human_team.size() if here else main.net.names.size()):
				var k: int = main.ctrl_of(h)
				if h == main.me and not here or k < 0 or main.sim.runners[k].out:
					continue
				var at: Vector3 = main.actors[k].fig.global_position + Vector3(0, 2.05, 0)
				if not cam.is_position_behind(at):
					_at.append([cam.unproject_position(at), "P%d" % (h + 1) if here else main.net.names[h], Color(main.ring_of(h), 1.0) if here else Style.PAPER])
		queue_redraw()

	func _draw() -> void:
		var f := Style.font("bold")
		for d: Array in _at:
			var w := f.get_string_size(d[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			var to: Vector2 = d[0] - Vector2(w * 0.5, 0)
			draw_string_outline(f, to, d[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 6, Color(Style.INK, 0.8))
			draw_string(f, to, d[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, d[2])


# ---------------------------------------------------------------- the little map
class MiniMap extends Control:
	const SIZE := Vector2(210, 92)
	var main: Node3D

	func show_game(m: Node3D) -> void:
		main = m
		queue_redraw()

	func _at(p: Vector2) -> Vector2:        # up the rink is to the right, whichever way you're going
		return Vector2(SIZE.x * 0.5 + p.x * main.flip * SIZE.x / (Rink.HALF_LEN * 2.0 + 2.0), SIZE.y * 0.5 + p.y * main.flip * SIZE.y / (Rink.HALF_WID * 2.0 + 2.0))

	func _draw() -> void:
		if main == null or main.sim == null or main.sim.m == null:
			return
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.80, 0.86, 0.94, 0.42)
		box.border_color = Color(0.035, 0.05, 0.085, 0.85)
		box.set_border_width_all(2)
		box.set_corner_radius_all(26)
		draw_style_box(box, Rect2(Vector2.ZERO, SIZE))
		draw_line(Vector2(SIZE.x * 0.5, 2), Vector2(SIZE.x * 0.5, SIZE.y - 2), Color(0.8, 0.1, 0.1, 0.7), 2.0)
		for s: float in [-1.0, 1.0]:
			var g := _at(Vector2(s * Rink.GOAL_X, 0))
			draw_rect(Rect2(g - Vector2(2, 5), Vector2(4, 10)), Color(0.8, 0.1, 0.1))
		var looks: Array = main.shirts(main.sim.m.teams[0], main.sim.m.teams[1])
		for p: Runner in main.sim.runners:
			if p.out:
				continue
			var at := _at(p.pos)
			for h in main.sim.human_team.size():
				if p.idx == main.ctrl_of(h):
					draw_circle(at, 7.5, main.ring_of(h))
			draw_circle(at, 5.5, Color(0.05, 0.07, 0.12))
			draw_circle(at, 4.3, looks[p.team][0])
		draw_circle(_at(main.sim.ball2()), 3.6, main.ball_dot)

