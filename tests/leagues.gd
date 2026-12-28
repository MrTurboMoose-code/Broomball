extends SceneTree
## Men's, women's and mixed (playtest, R36): who plays, and no hitting in mixed. tests/h.sh leagues.gd      pictures: tests/g.sh leagues.gd [league=women|mixed|men]
var main: Node3D
var bad := 0


func check(what: String, ok: bool, more := "") -> void:
	if not ok: bad += 1
	print("%s  %s%s" % ["ok  " if ok else "FAIL", what, "" if more == "" else "   (" + more + ")"])


func arg(key: String, other: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with(key + "="): return a.get_slice("=", 1)
	return other


func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main)
	if DisplayServer.get_name() == "headless": _go.call_deferred()
	else: _pictures.call_deferred()


func bodies(t: Dictionary) -> String:
	return "".join(t.players.map(func(p: Dictionary) -> String: return Teams.body(p)))


func hits_row() -> String:
	for r: Node in main.menu._col.find_children("*", "HBoxContainer", true, false):
		if r.get_child(0) is Label and r.get_child(0).text == main.text.menu.contact: return (r.get_child(3) as Button).text
	return "no row"


func press(label: String, which := 4) -> void:
	for r: Node in main.menu._col.find_children("*", "HBoxContainer", true, false):
		if r.get_child(0) is Label and r.get_child(0).text == label: (r.get_child(which) as Button).pressed.emit(); return
	check("there's a row called " + label, false)


func _go() -> void:
	var o: Dictionary = main.opt; var words: Dictionary = main.text.menu
	for k: String in Teams.KINDS:                                     # a quick game of each
		o.league = k; o.contact = "book"; o.team = 3; o.foe = 6; main.start_game()
		var w: Sim = main.sim; var both := bodies(w.m.teams[0]) + bodies(w.m.teams[1])
		check(k + ": the right people", {"men": both.count("f") == 0, "women": both.count("m") == 0, "mixed": both.count("f") > 3 and both.count("m") > 3}[k], both)
		check(k + ": hitting", w.contact == ("none" if k == "mixed" else "book") and o.contact == "book", w.contact)
		check(k + ": what it's called", main._event.begins_with(main.text.scenes.quick[k]), main._event)
		for t in 2:
			var nums := {}
			for p: Dictionary in w.m.teams[t].players + [w.m.teams[t].goalie]: nums[int(p.number)] = 1
			check(k + ": nobody shares a number", nums.size() == 11)
		main.show_menu()
	# the menu
	o.contact = "big"; o.league = "men"; main.menu.open("quick"); check("men's: you pick the hitting", hits_row() == words.contact_big)
	press(words.league); press(words.league); check("mixed: no hitting", o.league == "mixed" and hits_row() == words.contact_mixed, hits_row())
	press(words.contact); check("and it can't be turned on", o.contact == "big" and hits_row() == words.contact_mixed and main.contact_now() == "none")
	press(words.league); check("back to men's, back to your choice", hits_row() == words.contact_big); press(words.contact); check("which you can change", o.contact == "book", o.contact)
	# teams of your own
	var c: Creator = main.menu.maker
	for k: String in Teams.KINDS: main.made.teams.append(Teams.random_team(c.rule, c._names(), "Own " + k, k))
	main.list_teams(); var own := {}
	for k in main.teams.size(): own[main.teams[k].name] = k
	for k: String in Teams.KINDS: check("a new %s team is one" % k, Teams.kind(main.teams[own["Own " + k]]) == k, bodies(main.teams[own["Own " + k]]))
	var first := func(p: Dictionary) -> String: return (p.name as String).get_slice(" ", 0)
	check("with names that fit", main.teams[own["Own men"]].players.all(func(p: Dictionary) -> bool: return first.call(p) in c._names().m) and main.teams[own["Own women"]].players.all(func(p: Dictionary) -> bool: return first.call(p) in c._names().f))
	for x: Array in [["men", "Own men"], ["women", "Own women"], ["women", "Own men"], ["men", "Own mixed"], ["mixed", "Own men"]]:      # the division decides, not the team (playtest, R42)
		o.league = x[0]; o.team = own[x[1]]; o.foe = 2; main.start_game(); check("%s in a %s game" % [x[1], x[0]], main.sim.contact == ("none" if x[0] == "mixed" else "book") and main.sim.m.r.league == x[0], main.sim.contact); main.show_menu()
	o.league = "men"
	main.menu.open("quick"); o.team = 0; main.menu.open("quick"); var row := hits_row()
	while o.team != own["Own mixed"]: press(words.your_team)
	check("picking your mixed team leaves the hitting alone", row == words.contact_book and hits_row() == words.contact_book, row + " > " + hits_row())
	# a team that says which division it's for (playtest, R42)
	var mixed_one: Dictionary = main.teams[own["Own mixed"]]
	for only: String in ["men", "women", "mixed", ""]:
		mixed_one.only = only; var seen := []
		for d: String in Teams.KINDS:
			o.league = d
			if main.plays(own["Own mixed"]): seen.append(d)
		check("a team for '%s' is only there" % only, seen == (Teams.KINDS as Array if only == "" else [only]), str(seen))
		var back: Dictionary = Teams.clean_team(JSON.parse_string(JSON.stringify(Wardrobe.full(mixed_one)))); check("  and still after saving", str(back.get("only", "")) == only)
	mixed_one.only = "women"; o.league = "men"; o.team = own["Own mixed"]; main.menu.open("quick"); check("switching to a division it isn't in picks another team", o.team != own["Own mixed"] and main.plays(o.team)); mixed_one.erase("only")
	check("a broken file can't make up a division", not Teams.clean_team({"only": "cats"}).has("only"))
	# one player of your own on a club's team
	var she := Teams.random_player(c.rule, c._names(), "C", 0, "f"); she.team = "any"; main.made.players.append(she); o.team = 0; o.foe = 1; main.start_game()
	check("a woman of your own on a men's team: still hitting", main.sim.contact == "book" and bodies(main.sim.m.teams[0]).count("f") == 1); main.made.players.clear(); main.show_menu()
	# seasons
	for which: String in ["season", "cup"]:
		for k: String in Teams.KINDS:
			o.league = k; o.team = 4; main.new_season(which); var s: Season = main.get(which); o.league = "men"
			s = Season.from(JSON.parse_string(JSON.stringify(s.d)), main.teams.slice(0, main.built_in)); main.set(which, s)
			var all := "".join(s.d.teams.map(func(n: String) -> String: return bodies(s.book[n])))
			main.start_season_game(which); var w: Sim = main.sim
			check("%s, %s: stays that way after loading" % [which, k], s.league() == k and Teams.together(w.m.teams[0], w.m.teams[1]) == k and w.contact == ("none" if k == "mixed" else "book") and all.length() == 80, "%s %s" % [w.contact, all.count("f")])
			main.show_menu()
	# the local clubs: they only turn up in a season if you pick one, and then it's only them
	var near := func(s: Season) -> int: return main.teams.slice(0, main.built_in).filter(func(t: Dictionary) -> bool: return t.get("local", false) and t.name in s.d.teams).size()
	for k in main.built_in:
		o.league = main.teams[k].get("only", "men")
		o.team = k; main.new_season("season"); main.new_season("cup"); var at_home: bool = main.teams[k].get("local", false)
		if main.season.d.teams.size() != 8 or main.cup.d.teams.size() != 8 or near.call(main.season) != (8 if at_home else 0) or not main.teams[k].name in main.season.d.teams or not main.teams[k].name in main.cup.d.teams: check("a season with " + main.teams[k].name, false, str(main.season.d.teams))
	check("a season has the local clubs in it only when you pick one", true)
	var gold := range(main.built_in).filter(func(k: int) -> bool: return main.teams[k].has("only")); check("one club only has a women's team", gold.size() == 1 and Teams.kind(Teams.of_kind(main.teams[gold[0]], "men")) == "women")
	var turned_up := 0
	for n in 12:
		for kind: String in Teams.KINDS:
			o.league = kind; o.team = 8; main.new_season("season"); main.new_season("cup")
			if kind != "women" and (main.teams[gold[0]].name in main.season.d.teams or main.teams[gold[0]].name in main.cup.d.teams): check("only in women's seasons", false, kind)
			turned_up += int(kind == "women" and main.teams[gold[0]].name in main.season.d.teams)
	check("it's in some women's seasons", turned_up > 0, str(turned_up))
	o.league = "women"; o.team = gold[0]; o.foe = 0; main.menu.open("quick"); check("you can pick it for a women's game", o.team == gold[0] and o.league == "women")
	press(words.league); check("not for a mixed one: the next club is picked", o.league == "mixed" and o.team != gold[0] and o.team != o.foe, "%s %d %d" % [o.league, o.team, o.foe])
	var been := []; for n in main.teams.size(): been.append(o.team); press(words.your_team)
	check("and it's not in the list then", not gold[0] in been and been.size() > 15)
	o.league = "women"; main.menu.open("quick"); o.foe = gold[0] - 1; o.team = 0; main.menu.open("quick"); press(words.foe); check("back in the list for women's games", o.foe == gold[0], str(o.foe)); main.menu.open("home")
	var white: Array = main.shirts(main.teams[19], main.teams[18])
	check("two teams in white: the visitors wear their other colour", absf((white[0][0] as Color).get_luminance() - (white[1][0] as Color).get_luminance()) > 0.3, str(white))
	o.team = own["Own mixed"]; o.league = "men"; main.new_season("season"); check("with your own team: the eight and yours", main.season.d.teams.size() == 9 and near.call(main.season) == 0, str(main.season.d.teams.size())); main.season.league(); check("your mixed team in a men's season: the division decides, so there is hitting", main.season.league() == "men")
	while main.season.foe() == "": main.season.play_round()
	main.start_season_game("season"); check("really", main.sim.contact == "book"); main.show_menu()
	o.team = 0; main.new_season("season"); main.season.d.erase("league"); main.season = Season.from(JSON.parse_string(JSON.stringify(main.season.d)), main.teams.slice(0, main.built_in)); main.start_season_game("season")
	check("a season from before goes on as it was", main.sim.contact == "book" and Teams.kind(main.sim.m.teams[0]) == "mixed"); main.show_menu()
	# pressing Hit in a mixed game goes for the ball
	for how: String in ["none", "big"]:
		var took := 0; var hits := 0
		for n in 30:
			var r := Match.load_rules(); r.contact = how; r.injuries = false; var all := Teams.load_all(); var w := Match.create(Sim.load_balance(), r, all[0], all[1], n + 3); w.human_team.assign([0]); w.m.phase = Match.Ph.PLAY; w.m.drawn = true; w.dead_t = 0.0
			var me := w.runners[0]; var he := w.runners[5]; me.pos = Vector2(0, 0); he.pos = Vector2(1.5, 0.3); me.face = 0.0; he.face = PI; w.ctrl0 = 0
			for k in range(1, 5): w.runners[k].pos = Vector2(-15, k * 2 - 5); w.runners[5 + k].pos = Vector2(15, k * 2 - 5)
			w.bpos = Vector3(1.0, 0.1, 0.2); w.bvel = Vector3.ZERO; he._gain(w, "broom"); var ai := range(w.runners.size()).map(func(_n: int) -> SimInput: return SimInput.new())
			for k in 70:
				var i := SimInput.new(); i.move = Vector2(0.5, 0.1); i.aim = Vector2(1, 0.1); i.wrist = k == 6 or k == 40
				w.step([i], ai)
				for e in w.events: hits += int(e.type == "hit"); took += int(e.type == "poked")
		check("the hit button with hitting %s" % how, hits == 0 and took > 5 if how == "none" else hits > 5, "%d hits, %d pokes in 30 tries" % [hits, took])
	print("LEAGUES: %s" % ("ALL PASSED" if bad == 0 else "%d FAILED" % bad)); quit(mini(bad, 1))


func _pictures() -> void:
	var k := arg("league", "women"); main.opt.league = k; main.opt.team = 1; main.opt.foe = 2; main.opt.contact = "big"
	for pg: String in ["quick", "season", "couch", "host"]:
		main.menu.open(pg); for n in 40: await process_frame
		await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("res://shots/league_%s_%s.png" % [k, pg]); main.menu._go_home()
	main.start_game(); main.menu.close(); main.brain.everyone = true
	for n in 3:
		for x in 260: await physics_frame
		await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("res://shots/league_%s_game%d.png" % [k, n])
	quit()
