extends SceneTree
## Every menu page fits on the screen, in several screen shapes. -s tests/fits.gd -- --no-settings --no-helper [--phone]
## With a window it also saves shots/fit_*.png
var main: Node3D
var bad := 0


func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_go.call_deferred()


func _go() -> void:
	var menu: Menu = main.menu
	var p := {}
	for shape: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1200), Vector2i(1024, 768), Vector2i(2560, 1080), Vector2i(2340, 1080)]:
		root.size = shape
		for k in 3: await process_frame
		var screen := root.get_visible_rect().size
		var pages := ["home", "quick", "silly", "couch", "season", "cup", "online", "host", "practice", "create", "settings", "controls", "kept", "my_players", "my_teams", "season_people", "season_rules"]
		for pg: String in pages:
			if not menu.has_method("_" + pg): continue
			if pg == "controls" and main.phone: continue
			if pg == "practice" or pg == "season_people" and main.season == null: continue
			menu.open(pg)
			if pg == "host":
				menu.host_info("dFlmIBweDEzCFNT5WHQxs", ["192.168.100.100", "100.101.102.103"], false)
			await _look(pg, shape, screen)
			if main.phone:                                        # no gray bar across the screen, and it still scrolls when it's too long
				var roll: ScrollContainer = menu._col.get_parent(); var long := menu._col.size.y > roll.size.y + 2.0
				roll.scroll_vertical = 9999; await process_frame
				if roll.get_v_scroll_bar().is_visible_in_tree() or long and roll.scroll_vertical == 0: print("FAIL  ", pg, " ", shape, ": a scroll bar, or no scrolling"); bad += 1
				roll.scroll_vertical = 0
			if pg == "quick":                                     # Start is all there without scrolling
				for b: Button in menu._col.find_children("*", "Button", true, false):
					if b.text == main.text.menu.start and b.get_global_rect().end.y > screen.y - 8.0: print("FAIL  Start is off the bottom ", shape, " ", b.get_global_rect(), " of ", screen); bad += 1
			menu._go_home()
		if main.made.players.is_empty():
			menu.open("my_players")
			for b: Button in menu._col.find_children("*", "Button", true, false):
				if b.text == main.text.creator.new_player: b.pressed.emit(); break
			menu.open("my_teams")
			for b: Button in menu._col.find_children("*", "Button", true, false):
				if b.text == main.text.creator.get("new_team", "?"): b.pressed.emit(); break
		for tab: String in ["who", "body", "broom", "shoes", "helmet", "ratings"]:
			menu.maker.tab = tab
			if menu.maker.player.is_empty(): break
			menu.open("player")
			await _look("player " + tab, shape, screen)
			if tab == "body":
				var c: Creator = menu.maker; c._photo = Image.create(300, 400, false, Image.FORMAT_RGB8); c._dots = PhotoFace.start(Vector2(300, 400)); c._moved = []; c._fit_photo(true)
				menu.open("player"); await _look("player with a photo", shape, screen)
				menu.open("photo"); await _look("photo", shape, screen)
				c.player.erase("photo"); menu.open("player")
		menu._go_home()
	for pg: String in ["quick", "host", "couch"]:                # a team never ends up against itself
		for key: String in ["team", "foe"]:
			for by: int in [0, 2]:
				main.opt.team = 2; main.opt.foe = 2
				menu.open(pg)
				await process_frame
				var pick: Dictionary = menu._team_picks.filter(func(c: Dictionary) -> bool: return c.key == key)[0]
				var row: Array = menu._col.find_children("*", "HBoxContainer", true, false).filter(func(r: Node) -> bool: return r.get_child(0) is Label and r.get_child(0).text in [main.text.menu.your_team, main.text.menu.one_team] if key == "team" else r.get_child(0) is Label and r.get_child(0).text in [main.text.menu.foe, main.text.menu.two_team])
				var arrows: Array = row[0].get_children().filter(func(b: Node) -> bool: return b is Button)
				for k in 20:
					arrows[by].pressed.emit()
					var shown: String = arrows[1].text
					if main.opt.team == main.opt.foe or shown != main.teams[main.opt[key]].name or pick.now[0] != main.opt[key]:
						bad += 1; print("FAIL  %s: %s %d is %d against %d, showing %s" % [pg, key, by, main.opt.team, main.opt.foe, shown]); break
				menu._go_home()
	print("FITS: %s" % ("ALL PASSED" if bad == 0 else "%d FAILED" % bad))
	quit(mini(bad, 1))


func _look(pg: String, shape: Vector2i, screen: Vector2) -> void:
	for k in 3: await process_frame
	var out := ""
	var roll := main.menu._col.get_parent() is ScrollContainer
	for c: Control in main.menu._col.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree() or not (c is Label or c is Button or c is LineEdit): continue
		var wide := c.get_theme_font("font").get_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")).x if not c is LineEdit else 0.0
		if c is Button and wide > c.size.x - 8.0: out += " [%s is cut off: %d in %d]" % [c.text, wide, c.size.x]
		if c is Label and c.custom_minimum_size.x == Menu.LABEL and wide > Menu.LABEL: out += " [%s is wider than its column: %d]" % [c.text, wide]
		var r := c.get_global_rect()
		if r.position.x < 0.0 or r.end.x > screen.x or not roll and (r.position.y < 0.0 or r.end.y > screen.y):
			var what: String = c.text
			out += " [%s at %d-%d, %d-%d]" % [what.left(20), r.position.x, r.end.x, r.position.y, r.end.y]
	if DisplayServer.get_name() != "headless" and shape == Vector2i(1280, 720):      # with a window: a picture of each page too
		for k in 25: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://shots/fit_%s%s.png" % ["ph_" if main.phone else "", pg.replace(" ", "_")])
	if out != "":
		bad += 1
		print("FAIL  %s on %s (%s):%s" % [pg, shape, screen, out.left(260)])
