extends SceneTree
## The player and team creators. With a window: pictures of every page (tests/g.sh creator.gd pics). Without: checks them.
var main: Node3D
var bad := 0


func _initialize() -> void:
	seed(3)
	main = (load("res://view/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_go.call_deferred()


func check(what: String, ok: bool) -> void:
	print("ok    " if ok else "FAIL  ", what)
	if not ok: bad += 1


func wait(n: int) -> void:
	for i in n: await process_frame


func snap(nm: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await wait(45)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://shots/m_%s.png" % nm)


func press(words: String) -> bool:
	for b: Button in main.menu._col.find_children("*", "Button", true, false):
		if b.text == words:
			b.pressed.emit()
			return true
	return false


func _go() -> void:
	var file: String = main.folder() + "/created.json"
	var before := FileAccess.get_file_as_string(file) if FileAccess.file_exists(file) else ""
	var menu: Menu = main.menu
	var t: Dictionary = main.text.creator
	await wait(30)
	menu.open("create"); await snap("create")
	check("create page opens the player list", press(t.players) and menu.page == "my_players")
	check("new player opens the editor", press(t.new_player) and menu.page == "player")
	var p: Dictionary = main.made.players[0]
	check("a new player keeps to the points", Teams.total(p) <= menu.maker.rule.budget + 0.01)
	p.name = "Josie Friesen"; p.number = 27; p.weight = 82; p.body = "f"; p.skin = 0
	p.gear = {"head": "angled", "shaft": "carbon", "shoes": "hightop", "face": "none", "head_c": "#2456b8", "shoe_c": "#f4f4f0", "trim_c": "#c3202a", "sole_c": "#e8cf9a"}
	for tab: String in ["who", "body", "broom", "shoes", "helmet", "ratings"]:
		menu.maker.tab = tab
		menu.open("player"); await snap("player_" + tab)
	p.height = 180                  # new players come in any height, and a slider that's already there doesn't move
	menu.maker.tab = "body"; menu.open("player"); await wait(3)
	var bars := menu._col.find_children("*", "HSlider", true, false)
	(bars[0] as HSlider).value = 63.0
	var says := menu._col.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	check("height is picked in feet and kept in cm", bars.size() == 2 and p.height == 160 and "5' 3\"" in says)
	p.shoots = "L"
	menu.maker.tab = "ratings"; menu.open("player"); await wait(3)
	for s: HSlider in menu.maker._sliders.values(): s.value = 5.0
	check("ratings stop when the points run out (%.1f)" % Teams.total(p), Teams.total(p) <= menu.maker.rule.budget + 0.01 and Teams.total(p) > menu.maker.rule.budget - 0.5)
	p.job = "LD"
	check("done goes back to the list", press(t.done) and menu.page == "my_players")
	await snap("my_players")
	menu.open("my_teams")
	check("new team opens the editor", press(t.new_team) and menu.page == "team")
	var x: Dictionary = main.made.teams[0]
	menu.maker._rename("Souris Swingers"); x.short = "SOU"; x.shirt = "#1d6b3a"; x.trim = "#f3c623"; x.look.stripes = 4; x.look.helmet = "#f3c623"; x.look.pants = "#0f1014"
	x.look.logo = {"badge": 1, "sign": 14, "letters": false, "a": "#f4f4f0", "b": "#0f2b18", "c": "#f08a1a"}
	for tab: String in ["name", "jersey", "logo", "roster"]:
		menu.maker.team_tab = tab
		menu.open("team"); await snap("team_" + tab)
	var goalie: String = "%s   #%d  %s    %s" % [t.goalie, int(x.goalie.number), x.goalie.name, Teams.size_words(x.goalie, t)]
	check("the goalie can be opened from the team", press(goalie) and menu.page == "player" and menu.maker.is_goalie())
	await snap("goalie")
	menu.maker.tab = "helmet"; menu.open("player"); await snap("goalie_helmet")
	var names: Array = menu.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.is_visible_in_tree()).map(func(l: Label) -> String: return l.text)
	check("a goalie picks a mask", names.any(func(n: String) -> bool: return str(t.mask) in n))
	check("and done goes back to the team", press(t.done) and menu.page == "team")
	press(t.done)
	check("the new team is in the list", main.teams.size() == main.built_in + 1)
	# every logo picture and every stripe
	if DisplayServer.get_name() != "headless":
		var sheet := ColorRect.new(); sheet.color = Color(0.25, 0.3, 0.36); sheet.size = Vector2(1280, 720); menu.add_child(sheet)
		for k in 16:
			var l := Logo.new(); l.size = Vector2(150, 150); l.position = Vector2(8 + (k % 8) * 158, 20 + (k / 8) * 170); sheet.add_child(l)
			l.show_logo({"badge": k % 8, "sign": k, "letters": false, "a": "#f4f4f0", "b": "#16233c", "c": "#f08a1a"}, "SOU")
			var m := Logo.new(); m.size = Vector2(150, 150); m.position = Vector2(8 + (k % 8) * 158, 370 + (k / 8) * 170); sheet.add_child(m)
			m.show_logo({"badge": (k + 3) % 8, "sign": k, "letters": k % 2 == 0, "a": "#f3c623", "b": "#7c1626", "c": "#f4f4f0"}, "SOU")
		await snap("logos"); sheet.queue_free()
	# playing with them
	menu.open("host"); await snap("host"); menu._go_home()
	main.opt.team = main.built_in; main.opt.foe = 2
	menu.open("quick"); await snap("quick_own")
	main.start_game()
	await wait(20)
	var mine: Dictionary = main.sim.m.teams[0]
	check("my player is on my team, first pair of defence", mine.players[3].name == "Josie Friesen" and mine.name == "Souris Swingers")
	check("she shoots left and has a shorter reach", main.sim.runners[3].hand == -1.0 and mine.players[3].does.reach < 0.97)
	var nums := {}
	for q: Dictionary in mine.players + [mine.goalie]: nums[int(q.number)] = true
	check("nobody shares a number", nums.size() == 11)
	check("my player isn't on the other team", not (main.sim.m.teams[1].players as Array).any(func(q: Dictionary) -> bool: return q.name == "Josie Friesen"))
	check("her broom and shoes count", mine.players[3].does.has("solid") and is_equal_approx(mine.players[3].does.solid, Teams.gear().shoes.hightop.does.solid))
	await wait(120); await snap("game_own")
	main.show_menu()
	# signed to a team, then the team is deleted
	p.team = "Souris Swingers"
	check("signed players only play for their team", (main.side(0, true).players as Array).all(func(q: Dictionary) -> bool: return q.name != p.name))
	menu.maker.edit_team(x); press(t.delete)
	check("delete asks first", main.made.teams.size() == 1)
	press(t.sure)
	check("then deletes, and the player is free again", main.made.teams.is_empty() and p.team == "any" and main.opt.team < main.teams.size())
	# rubbish in the file or from the internet
	var junk := {"players": [5, null, {"name": 7, "number": "x", "speed": 900, "shot": NAN, "control": INF, "gear": {"head": "../../x", "head_c": "zzz", "shoes": 4}, "job": [], "skin": -4}, {"name": "A".repeat(4000), "speed": 5, "shot": 5, "control": 5, "aim": 5, "defend": 5, "check": 5}],
		"teams": ["no", {"name": "", "short": "TOOLONG", "shirt": 12, "look": {"stripes": 99, "logo": {"sign": -3, "badge": "x", "a": "red;"}}, "players": "none", "goalie": 3}]}
	var ok: Dictionary = main.clean_made(junk, 10, 8)
	check("rubbish is tidied up", ok.players.size() == 2 and ok.teams.size() == 1 and ok.teams[0].players.size() == 10 and ok.players[1].name.length() == Teams.NAME_MOST and ok.teams[0].look.stripes <= 19)
	check("nobody can cheat on ratings", ok.players.all(func(q: Dictionary) -> bool: return Teams.total(q) <= 21.01))
	check("a list that's far too long is cut", main.clean_made({"players": range(5000).map(func(_i: int) -> Dictionary: return {"name": "x"})}, 10, 8).players.size() == 10)
	var kinds := ["steady", "launcher", "puller", "grounder", "wild", "medium", "_was", "cats", 3].map(func(x: Variant) -> String: return Teams.clean_player({"shooter": x}).shooter)
	check("players from before keep a tendency like the one they had", kinds == ["steady", "hard", "hard", "medium", "wild", "medium", "steady", "steady", "steady"])
	var again: Dictionary = Teams.clean_team(bytes_to_var(var_to_bytes(Wardrobe.full(main.teams[3]))))
	check("a team survives the trip to a friend", again.players[2].speed == main.teams[3].players[2].speed and again.players[2].does == main.teams[3].players[2].does and again.players[2].shoots == main.teams[3].players[2].shoots and again.players[2].height == main.teams[3].players[2].height and again.goalie.name == main.teams[3].goalie.name)
	# every page fits on the screen
	main.made.players.append(Teams.random_player(menu.maker.rule, menu.maker._names(), "C", 0)); main.made.teams.append(Teams.random_team(menu.maker.rule, menu.maker._names(), "Tall Test"))
	var over := []
	for at: Array in [["player", "who"], ["player", "body"], ["player", "broom"], ["player", "shoes"], ["player", "helmet"], ["player", "ratings"], ["team", "name"], ["team", "jersey"], ["team", "logo"], ["team", "roster"], ["quick", ""], ["settings", ""]]:
		menu.maker.player = main.made.players[-1]; menu.maker.player.body = "f"; menu.maker.roster = -1; menu.maker.team = main.made.teams[-1]
		if at[0] == "player": menu.maker.tab = at[1]
		else: menu.maker.team_tab = at[1]
		menu.open(at[0]); await wait(4)
		for b: Control in menu._col.get_children():
			if b.visible and b.get_global_rect().end.y > menu.get_viewport().get_visible_rect().size.y + 1.0: over.append("%s %s" % at); break
	check("every page fits on the screen %s" % [over], over.is_empty())
	# no more brackets in the menus
	var brackets := []
	for page: String in ["home", "quick", "settings", "controls", "create", "my_players", "my_teams"]:
		menu.open(page); await wait(2)
		for l: Node in menu._col.find_children("*", "", true, false):
			if (l is Button or l is Label) and "(" in str(l.text): brackets.append(l.text)
	check("no extra words in brackets %s" % [brackets], brackets.is_empty())
	var after := FileAccess.get_file_as_string(file) if FileAccess.file_exists(file) else ""
	check("tests leave the real file alone", before == after)
	print("CREATOR: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad)
	quit(1 if bad else 0)
