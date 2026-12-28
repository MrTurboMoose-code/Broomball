class_name Creator
extends RefCounted
## Making your own players and teams. Builds its pages into the menu's column; the figure beside it shows every change.

var menu: Menu
var main: Node3D
var t: Dictionary                        # words
var rule: Dictionary                     # data/creator.json
var player := {}                         # being worked on
var team := {}
var tab := "who"
var team_tab := "name"
var _fresh_kind := ""                    # men, women or mixed: who a whole new team would be
var roster := -1                         # which of the team's players is open: 0-9, 10 = goalie, -1 = one of your own
var _left: Label
var _notes := {}                         # the words under each kind of gear
var _sliders := {}
var _pic_note: Label
var _photo: Image                        # the one being lined up; only its result is kept
var _dots := {}
var _moved: Array = []
var _eyes_set := false
var _ask: Button
var camera := PhoneCamera.new()
var has_camera := PhoneCamera.there()


func _init(m: Menu) -> void:
	menu = m
	main = m.main
	main.get_window().files_dropped.connect(func(files: PackedStringArray) -> void:
		if menu.visible and menu.page == "team" and team_tab == "logo":
			use_picture(files[0])
		elif menu.visible and (menu.page == "player" and tab == "body" or menu.page == "photo"):
			use_photo(files[0]))
	t = main.text.creator
	rule = load_rules()


static func load_rules() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/creator.json"))


# ---------------------------------------------------------------- the front page and the two lists
func home() -> void:
	menu._title(t.title)
	menu._button(t.players, menu.open.bind("my_players"))
	menu._button(t.teams, menu.open.bind("my_teams"))
	menu._button(menu.t.back, menu.open.bind("home"))


func players() -> void:
	menu._title(t.players)
	var list := menu._scroll(330)
	for p: Dictionary in main.made.players:
		menu._button("%s   #%d  %s" % [t.jobs[p.job], int(p.number), p.name], edit_player.bind(p, -1), list)
	if (main.made.players as Array).is_empty():
		menu._text(t.no_players, 17)
	if main.made.players.size() < int(rule.most_players):
		menu._button(t.new_player, func() -> void:
			var p := Teams.random_player(rule, _names(), "C", 0)
			p.team = "any"
			main.made.players.append(p)
			edit_player(p, -1))
	menu._button(menu.t.back, menu.open.bind("create"))


func teams() -> void:
	menu._title(t.teams)
	var list := menu._scroll(330)
	for x: Dictionary in main.made.teams:
		menu._button(x.name, edit_team.bind(x), list)
	if (main.made.teams as Array).is_empty():
		menu._text(t.no_teams, 17)
	if main.made.teams.size() < int(rule.most_teams):
		menu._button(t.new_team, func() -> void:
			var x := Teams.random_team(rule, _names(), t.new_name, main.opt.league)
			x.only = main.opt.league
			main.made.teams.append(x)
			edit_team(x))
	menu._button(menu.t.back, menu.open.bind("create"))


func edit_player(p: Dictionary, at: int) -> void:
	player = p
	roster = at
	tab = "who"
	menu.open("player")


func edit_team(x: Dictionary) -> void:
	team = x
	_fresh_kind = ""
	team_tab = "name"
	menu.open("team")


func _names() -> Dictionary:             # men's and women's first names, and last names, from the made-up teams
	var out := {"m": [], "f": [], "last": []}
	for x: Dictionary in main.teams.slice(0, main.built_in):
		for k: String in ["men", "women"]:
			if not x.has(k):                 # a club with only the one team
				continue
			for p: Dictionary in x[k].players:
				out["m" if k == "men" else "f"].append((p.name as String).get_slice(" ", 0))
				out.last.append((p.name as String).get_slice(" ", 1))
	return out


## Keep it: tidy the numbers up and write the file.
func keep() -> void:
	main.save_made()


func leave_player() -> void:
	keep()
	if roster >= 0:
		team_tab = "roster"
		menu.open("team")
	else:
		menu.open("my_players")


func leave_team() -> void:
	keep()
	menu.open("my_teams")


# ---------------------------------------------------------------- one player
func player_page() -> void:
	menu._title("#%d  %s" % [int(player.number), player.name], 25)
	_tabs(["who", "body", "broom", "shoes", "helmet", "ratings"], tab, func(x: String) -> void:
		tab = x
		menu.open("player"))
	match tab:
		"who": _who()
		"body": _build()
		"broom": _broom()
		"shoes": _shoes()
		"helmet": _helmet()
		"ratings": _ratings()
	menu._gap(6)
	menu._button(t.done, leave_player)
	if roster < 0:
		menu._sure(t.delete, t.sure, func() -> void:
			main.made.players.erase(player)
			keep()
			menu.open("my_players"))


func _who() -> void:
	menu._entry(t.name, player.name, Teams.NAME_MOST, func(x: String) -> void:
		if x.strip_edges() != "":
			player.name = x.strip_edges()
			changed())
	menu._entry(t.number, str(int(player.number)), 2, func(x: String) -> void:
		if x.is_valid_int():
			player.number = clampi(x.to_int(), 1, 99)
			changed())
	if roster < 0:
		var jobs := []
		for j: String in Teams.JOBS:
			jobs.append([j, t.jobs[j]])
		menu._choose(t.job, jobs, player.job, _put.bind(player, "job"))
		var sides := [["any", t.any_team]]
		for x: Dictionary in main.teams:
			sides.append([x.name, x.name, Color(x.shirt as String)])
		sides.append(["none", t.no_team])
		menu._choose(t.plays_for, sides, player.get("team", "any"), _put.bind(player, "team"))


func _build() -> void:
	var body: String = player.get("body", "m") if not is_goalie() else "m"
	if not is_goalie():
		menu._choose(t.body, [["m", t.body_m], ["f", t.body_f]], body, func(v: Variant) -> void:
			player.body = v
			player.skin = 0
			menu.open("player"))
	menu._choose(t.shoots, [["L", t.left], ["R", t.right]], player.get("shoots", "R"), _put.bind(player, "shoots"))
	var z: Dictionary = Teams.gear().size            # kept in cm and kg, shown in feet and pounds
	menu._slider(t.height, roundf(float(player.get("height", z.height)) / 2.54), ceilf(float(z.shortest) / 2.54), floorf(float(z.tallest) / 2.54), 1.0,
		func(v: float) -> void: _put(roundi(v * 2.54), player, "height"), func(v: float) -> String: return (t.feet as String).format({"ft": int(v) / 12, "in": int(v) % 12}))
	menu._slider(t.weight, snappedf(float(player.get("weight", z.weight)) / 0.4536, 5.0), ceilf(float(z.lightest) / 0.4536 / 5.0) * 5.0, floorf(float(z.heaviest) / 0.4536 / 5.0) * 5.0, 5.0,
		func(v: float) -> void: _put(roundi(v * 0.4536), player, "weight"), func(v: float) -> String: return (t.pounds as String).format({"n": int(v)}))
	var skins := _numbered(int(rule.skins[body]))
	if not player.has("photo"):                      # a photo brings its own face and hair colour
		menu._choose(t.face, skins, int(player.get("skin", 0)) % skins.size(), _put.bind(player, "skin"))
	if body == "f" and not player.has("photo"):
		var hair := []
		for k in int(rule.hairs):
			hair.append([k, t.hairs[k]])
		menu._choose(t.hair, hair, int(player.get("hair", 0)) % hair.size(), _put.bind(player, "hair"))
	if has_camera:
		menu._button(t.photo_take, take_photo)
	_ask = menu._button(t.photo if not player.has("photo") else t.photo_again, pick_photo)
	if player.has("photo"):
		menu._button(t.photo_off, func() -> void:
			player.erase("photo")
			changed()
			menu.open("player"))


# ---------------------------------------------------------------- a face from a photo
func _head() -> String:
	return "g" if is_goalie() else player.get("body", "m")


func pick_photo() -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		return
	DisplayServer.file_dialog_show(t.photo, OS.get_system_dir(OS.SYSTEM_DIR_PICTURES), "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE, PackedStringArray(["*.png,*.jpg,*.jpeg,*.webp,*.bmp;" + t.pic_files + ";image/png,image/jpeg,image/webp,image/bmp"]),
		func(ok: bool, files: PackedStringArray, _kind: int) -> void:
			if ok and not files.is_empty() and menu.page in ["player", "photo"]:
				use_photo(files[0]))


func take_photo() -> void:
	if not camera.ask() and is_instance_valid(_ask):
		_ask.text = t.photo_no_camera


## Every frame: back from the camera with a photo?
func poll(dt: float) -> void:
	if camera.came(dt):
		if menu.page == "player" and tab == "body":
			use_photo(PhoneCamera.FILE)
		PhoneCamera.tidy()


func use_photo(path: String) -> void:
	var im := PhotoFace.open(path)
	if im == null:
		if is_instance_valid(_ask):              # no room for a line of its own on a small screen
			_ask.text = t.photo_bad
		return
	_photo = im
	_dots = PhotoFace.start(im.get_size())
	_moved = []
	_eyes_set = false
	_fit_photo(true)
	menu.open("photo")


func _fit_photo(first := false) -> void:
	var was: Dictionary = player.get("photo", {})
	player.photo = PhotoFace.make(_photo, _dots, _head())
	if first:
		player.skin = PhotoFace.nearest_skin(player.photo, _head())
	else:
		player.photo.square = was.get("square", player.photo.square)
		player.photo.eyes = was.get("eyes", player.photo.eyes) if _eyes_set else player.photo.eyes
	changed()


func photo_page() -> void:
	menu._title(t.photo_title, 25)
	menu._text(t.photo_how, 17)
	var d := PhotoDots.new()
	d.names = t.photo_dots
	d.head = _head()
	d.touched = _moved
	d.custom_minimum_size = Vector2(440, 350)
	menu._col.add_child(d)
	d.show_photo(_photo, _dots)
	var long: HSlider = menu._slider(t.photo_long, float(player.photo.long), -0.6, 1.0, 0.05, func(v: float) -> void:
		player.photo.long = v
		changed(), func(_v: float) -> String: return "")
	menu._slider(t.photo_square, float(player.photo.square), -0.6, 1.2, 0.05, func(v: float) -> void:
		player.photo.square = v
		changed(), func(_v: float) -> String: return "")
	var eyes := [null]
	var again: Callable = menu._choose(t.photo_eyes, [["brown", t.photo_brown], ["blue", t.photo_blue]], player.photo.eyes, func(v: Variant) -> void:
		player.photo.eyes = v
		_eyes_set = true
		changed(), eyes)
	d.moved.connect(func() -> void:
		_dots = d.dots
		_fit_photo()
		long.set_value_no_signal(float(player.photo.long))
		eyes[0] = player.photo.eyes
		again.call())
	menu._button(t.done, menu.open.bind("player"))


func is_goalie() -> bool:
	return roster == 10


func _gear_pick(label: String, kind: String) -> void:
	var all := []
	for id: String in Teams.gear()[kind]:
		all.append([id, Teams.gear()[kind][id].name])
	menu._choose(label, all, player.gear[kind], func(v: Variant) -> void:
		player.gear[kind] = v
		_tell_about(kind)
		changed())
	var l := menu._text("", 16)
	l.custom_minimum_size = Vector2(530, 44)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.modulate.a = 0.85
	_notes[kind] = l
	_tell_about(kind)


## What a broom or shoe is like, in words, and what it does in numbers.
func _tell_about(kind: String) -> void:
	var g: Dictionary = Teams.gear()[kind][player.gear[kind]]
	var bits: Array[String] = []
	var does: Dictionary = g.get("does", {})
	for k: String in does:
		bits.append("%s %+.1f%%" % [t.does[k], (float(does[k]) - 1.0) * 100.0])
	(_notes[kind] as Label).text = str(g.get("about", "")) + ("\n" + "    ".join(bits) if not bits.is_empty() else "")


func _paint(label: String, key: String) -> void:
	var worn := Wardrobe.gear(player, _colours()[0], _colours()[1], Color(Wardrobe.team(_shown_team()).helmet as String))
	menu._swatch(label, rule.colours, player.gear.get(key, "#" + (worn[key] as Color).to_html(false)), func(c: String) -> void:
		player.gear[key] = c
		changed())


func _broom() -> void:
	_notes.clear()
	_gear_pick(t.head, "head")
	_paint(t.colour, "head_c")
	_gear_pick(t.shaft, "shaft")
	_paint(t.colour, "shaft_c")
	_paint(t.tape, "tape_c")


func _shoes() -> void:
	_notes.clear()
	_gear_pick(t.shoes, "shoes")
	_paint(t.upper, "shoe_c")
	_paint(t.panels, "trim_c")
	_paint(t.sole, "sole_c")


func _helmet() -> void:
	if not is_goalie():
		var all := []
		for id: String in Teams.gear().face:
			all.append([id, Teams.gear().face[id].name])
		menu._choose(t.face_guard, all, player.gear.face, func(v: Variant) -> void:
			player.gear.face = v
			changed())
	else:
		var all := []
		for id: String in Teams.masks():
			all.append([id, t.masks[id]])
		menu._choose(t.mask, all, Teams.masks()[Wardrobe.mask(player, _shown_team().get("short", ""))], func(v: Variant) -> void:
			player.gear.mask = v
			changed())
	_paint(t.helmet_colour, "lid_c")


func _ratings() -> void:
	_sliders.clear()
	if is_goalie():
		menu._text(t.goalie_same, 17)
		return
	for k: String in Teams.RATINGS:
		_sliders[k] = menu._slider(t.rates[k], float(player[k]), 1.0, 5.0, 0.1, _rate.bind(k))
	_left = menu._text("", 19)
	_points()
	menu._choose(t.swing, [["drive", t.swing_drive], ["golf", t.swing_golf]], player.get("swing", "drive"), _put.bind(player, "swing"))
	var kinds := []
	for id: String in Teams.shooters():
		if not id.begins_with("_"):
			kinds.append([id, Teams.shooters()[id].name])
	menu._choose(t.shooter, kinds, player.get("shooter", "steady"), _put.bind(player, "shooter"))


## A slider moved. If there aren't enough points left it only goes as far as it can.
func _rate(v: float, key: String) -> void:
	var others := Teams.total(player) - float(player[key])
	player[key] = snappedf(clampf(minf(v, float(rule.budget) - others), 1.0, 5.0), 0.1)
	if not is_equal_approx(player[key], v):
		(_sliders[key] as HSlider).set_value_no_signal(player[key])
		(_sliders[key] as HSlider).get_meta("say").call(player[key])
	_points()
	changed()


func _points() -> void:
	_left.text = (t.points as String).format({"n": "%.1f" % maxf(float(rule.budget) - Teams.total(player), 0.0)})


# ---------------------------------------------------------------- one team
func team_page() -> void:
	menu._title(team.name, 25)
	_tabs(["name", "jersey", "logo", "roster"], team_tab, func(x: String) -> void:
		team_tab = x
		menu.open("team"))
	var g: Dictionary = team.look.logo
	match team_tab:
		"name":
			menu._entry(t.name, team.name, 26, _rename)
			menu._entry(t.short, team.short, 3, func(x: String) -> void:
				if x.strip_edges() != "":
					team.short = x.strip_edges().to_upper()
					changed())
			menu._choose(menu.t.league, Teams.KINDS.map(func(k: String) -> Array: return [k, menu.t.leagues[k]]) + [["", menu.t.league_any]], str(team.get("only", "")), _put.bind(team, "only"))
			menu._swatch(t.main_colour, rule.colours, team.shirt, _put.bind(team, "shirt"))
			menu._swatch(t.second_colour, rule.colours, team.trim, _put.bind(team, "trim"))
			menu._text(t.clash, 15)
		"jersey":
			menu._choose(t.stripes, _numbered(int(rule.stripes)), int(team.look.stripes), _put.bind(team.look, "stripes"))
			menu._swatch(t.main_colour, rule.colours, team.shirt, _put.bind(team, "shirt"))
			menu._swatch(t.second_colour, rule.colours, team.trim, _put.bind(team, "trim"))
			menu._swatch(t.helmets, rule.colours, team.look.helmet, _put.bind(team.look, "helmet"))
			menu._swatch(t.pants, rule.colours, team.look.pants, _put.bind(team.look, "pants"))
		"logo" when g.get("pic", "") != "":
			menu._button(t.pic_other, pick_picture)
			menu._choose(t.pic_cut, [[0, t.pic_cuts[0]], [1, t.pic_cuts[1]], [2, t.pic_cuts[2]]], int(g.get("cut", 0)), _put.bind(g, "cut"))
			menu._choose(t.badge, _shapes(), int(g.badge), func(v: Variant) -> void:
				g.badge = v
				menu.open("team"))
			if int(g.badge) != Logo.BADGES - 1:
				menu._swatch(t.line_colour, rule.colours, g.a, _put.bind(g, "a"))
				menu._swatch(t.back_colour, rule.colours, g.b, _put.bind(g, "b"))
			menu._gap(6)
			menu._button(t.pic_off, func() -> void:
				g.erase("pic")
				g.erase("cut")
				g.badge = mini(int(g.badge), Logo.BADGES - 2)
				menu.open("team"))
		"logo":
			menu._button(t.pic_use, pick_picture)
			_pic_note = menu._text(t.pic_drop if not main.phone else " ", 15)
			menu._choose(t.badge, _numbered(int(rule.badges)), int(g.badge), _put.bind(g, "badge"))
			var signs := []
			for k in int(rule.signs):
				signs.append([k, t.signs[k]])
			menu._choose(t.sign, signs, int(g.sign), _put.bind(g, "sign"))
			menu._choose(t.letters, [[true, menu.t.yes], [false, menu.t.no]], g.letters, _put.bind(g, "letters"))
			menu._swatch(t.sign_colour, rule.colours, g.c, _put.bind(g, "c"))
			menu._swatch(t.line_colour, rule.colours, g.a, _put.bind(g, "a"))
			menu._swatch(t.back_colour, rule.colours, g.b, _put.bind(g, "b"))
		"roster":
			var list := menu._scroll(300)
			for k in 11:
				var p: Dictionary = team.players[k] if k < 10 else team.goalie
				var row := menu._button("%s   #%d  %s    %s" % [t.jobs[p.job] if k < 10 else t.goalie, int(p.number), p.name, Teams.size_words(p, t)], edit_player.bind(p, k), list)
				row.add_theme_font_size_override("font_size", 19)
				row.custom_minimum_size.y = 36
			menu._choose(t.new_kind, Teams.KINDS.map(func(k: String) -> Array: return [k, menu.t.leagues_short[k]]), _fresh_kind if _fresh_kind != "" else Teams.kind(team), func(k: String) -> void: _fresh_kind = k)
			menu._sure(t.new_roster, t.sure, func() -> void:
				var fresh := Teams.random_team(rule, _names(), "x", _fresh_kind if _fresh_kind != "" else Teams.kind(team))
				_fresh_kind = ""
				team.players = fresh.players
				team.goalie = fresh.goalie
				menu.open("team"))
	menu._gap(6)
	menu._button(t.done, leave_team)
	if team_tab == "name":
		menu._sure(t.delete, t.sure, func() -> void:
			main.made.teams.erase(team)
			for p: Dictionary in main.made.players:
				if p.get("team", "") == team.name:
					p.team = "any"
			keep()
			menu.open("my_teams"))


## The same shapes, but the last one is called what it is.
func _shapes() -> Array:
	var out := _numbered(int(rule.badges))
	out[-1][1] = t.pic_no_shape
	return out


func pick_picture() -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		return
	DisplayServer.file_dialog_show(t.pic_use, OS.get_system_dir(OS.SYSTEM_DIR_PICTURES), "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE, PackedStringArray(["*.png,*.jpg,*.jpeg,*.webp,*.bmp;" + t.pic_files + ";image/png,image/jpeg,image/webp,image/bmp"]),
		func(ok: bool, files: PackedStringArray, _kind: int) -> void:
			if ok and not files.is_empty() and menu.page == "team":
				use_picture(files[0]))


## Straight onto the jerseys. A plain background is taken out to start with, and there's no shape behind it.
func use_picture(path: String) -> void:
	var pic := Picture.from_file(path)
	if pic == "":
		if is_instance_valid(_pic_note):
			_pic_note.text = t.pic_bad
		return
	var g: Dictionary = team.look.logo
	var fresh: bool = g.get("pic", "") == ""
	g.pic = pic
	if fresh:
		g.cut = 1
		g.badge = Logo.BADGES - 1
	changed()
	menu.open("team")


func _rename(x: String) -> void:
	x = x.strip_edges()
	if x == "":
		return
	for p: Dictionary in main.made.players:               # players signed to this team stay with it
		if p.get("team", "") == team.name:
			p.team = x
	team.name = x
	changed()


func _numbered(n: int) -> Array:
	var out := []
	for k in n:
		out.append([k, (t.of as String).format({"n": k + 1, "all": n})])
	return out


# ---------------------------------------------------------------- shared
func _put(v: Variant, on: Dictionary, key: String) -> void:
	on[key] = v
	changed()


func _tabs(all: Array, at: String, go: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	menu._col.add_child(row)
	for k: String in all:
		var b := Button.new()
		b.text = t.tabs[k]
		b.toggle_mode = true
		b.button_pressed = k == at
		b.set_meta("small", true)
		b.add_theme_font_size_override("font_size", 20)
		b.custom_minimum_size = Vector2(0, 38)
		b.pressed.connect(go.bind(k))
		row.add_child(b)
	menu._gap(2)


func changed() -> void:
	menu.redraw_soon()


## The team whose uniform the player is seen in.
func _shown_team() -> Dictionary:
	if roster >= 0:
		return team
	for x: Dictionary in main.teams:
		if x.name == player.get("team", ""):
			return x
	return main.teams[main.opt.team]


func _colours() -> Array:
	var x := _shown_team()
	return [Color(x.shirt as String), Color(x.trim as String)]


## Put the right thing beside the page.
func show_on(d: Duel, page: String) -> void:
	if page == "photo" or page == "player" and tab == "body" and player.has("photo"):      # nothing in front of it
		var bare := player.duplicate(true)
		bare.gear.face = "none"
		d.show_one(_shown_team(), bare, _colours(), "face", is_goalie())
	elif page == "player":
		d.show_one(_shown_team(), player, _colours(), {"broom": "broom", "shoes": "feet", "helmet": "head"}.get(tab, "whole"), is_goalie())
	elif page == "team":
		d.show_kit(team, [Color(team.shirt as String), Color(team.trim as String)], team_tab == "logo")
