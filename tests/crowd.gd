extends SceneTree
## busy = the PC is doing a lot at once, so presses may come later. A whole crowd online: one copy hosts, the others join, and they play a game. tests/crowd.sh [people] starts them all.
##   ... -s tests/crowd.gd -- --no-settings --no-helper --port=24851 to=127.0.0.1:24851 people=5 n=0        (n=0 hosts, 1 and up join)
var main: Node3D
var n := 0
var people := 5
var to := ""
var bad := 0
var press := {}
var bot: Brain


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("people="): people = int(a.get_slice("=", 1))
		if a.begins_with("n="): n = int(a.get_slice("=", 1))
		if a.begins_with("to="): to = a.get_slice("=", 1)
	main = (load("res://view/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_go.call_deferred()


func check(what: String, ok: bool, more := "") -> void:
	print("%s  %d: %s  %s" % ["ok  " if ok else "FAIL", n, what, more]); bad += int(not ok)


func ticks(k: int) -> void:
	for j in k: await physics_frame


func until(what: Callable, most := 900) -> int:
	for k in most:
		if what.call(): return k
		await physics_frame
	return -1


func snap(nm: String) -> void:
	if DisplayServer.get_name() == "headless": return
	for k in 15: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://shots/crowd_%s_%d.png" % [nm, n])


func done() -> void:
	print("CROWD %d: %s" % [n, "ALL PASSED" if bad == 0 else "%d FAILED" % bad])
	await ticks(200 if n == 0 else 5)
	quit(int(bad > 0))


func _go() -> void:
	main.opt.name = ["Jo", "Ann", "Ben", "Ann", "Dee", "Eli", "Fay", "Gus", "Hal", "Ivy"][n]
	bot = Brain.new(main.skills.hard, main.skills.hard, 5 + n); bot.everyone = true
	main.scripted = func(g: Sim) -> SimInput:
		var i := SimInput.new(); var at: int = main.my_ctrl()
		if g.m and at >= 0: i = bot.think(g)[at].copy()
		for k: String in press: i.set(k, press[k])
		press = {}
		return i
	main.opt.replay = false; main.opt.scenes = false; main.opt.injuries = false
	if n in [1, 2]:                                              # the first two in bring people they made. The first one's team is used
		main.made = {"players": [Teams.clean_player({"name": "Star %d" % n, "job": "C", "number": 40 + n, "team": "Ann's Crew" if n == 1 else "any"})], "teams": [Teams.clean_team({"name": "Ann's Crew" if n == 1 else "Not Picked", "shirt": "#123456"})]}
		main.save_made()
	if n == 0:
		main.opt.side = "against"; main.opt.minutes = 5; main.opt.team = 1; main.opt.foe = 6
		main.menu.open("host")
		check("everybody gets in", await until(func() -> bool: return main.net.guests.size() == people - 1, 2400) >= 0, str(main.net.people()))
		check("shared out over both teams", absi(main.net._count(0) - main.net._count(1)) <= 1)
		check("still open for more" if people < 10 else "full", main.net.is_open() == (people < 10))
		var told: Array = []
		for k: int in main.net.splits():
			main.net.split(k)
			told.append(main.menu._sides.opts.filter(func(o: Array) -> bool: return o[0] == main.menu._sides.now[0])[0][1])
			check("  %d on the host's team" % k, main.net._count(0) == k and main.net._count(1) == people - k)
		check("every way to share them out", told.size() == (5 if people < 6 else 11 - people) if people >= 5 else told.size() == people, str(told))
		main.net.split(3 if people == 5 else people / 2)
		var called: Array = main.net.people().map(func(p: Array) -> String: return p[0])
		check("two with one name can be told apart", people < 4 or "Ann" in called and "Ann 2" in called)
		check("their own teams are in the list", main.teams.any(func(x: Dictionary) -> bool: return Teams.called(x) == "Ann's Crew (Ann)"))
		check("the first one in picks the other team", await until(func() -> bool: return main.teams[main.opt.foe].name == "Ann's Crew", 900) >= 0, main.teams[main.opt.foe].name)
		await ticks(90)                                          # one of them changes sides meanwhile
		await snap("host")
		main.net.start_match()
	else:
		main.menu.open("online")
		await ticks(20 * n)
		var here := "res://shots/crowd_in_%s" % to.get_slice(":", 1)      # person 1 has to be the first one in, however busy this PC is
		if n > 1:
			await until(func() -> bool: return FileAccess.file_exists(here) and FileAccess.get_modified_time(here) > Time.get_unix_time_from_system() - 40.0, 2400)
		for k in 20:
			if main.net == null: main.menu._code.text = to; main.menu._join()
			if await until(func() -> bool: return main.net != null and not main.net.lobby.is_empty(), 60) >= 0: break
		check("in the lobby", main.net != null and main.menu.page == "lobby")
		if n == 1: FileAccess.open(here, FileAccess.WRITE).store_string("in")
		if main.net == null: done(); return
		await until(func() -> bool: return main.net.people().size() == people, 1500)
		check("only the first one in may pick", main.net.lobby.pick == (n == 1))
		if n == 1:
			var go: Button = main.menu._mine.row.get_children().filter(func(c: Node) -> bool: return c is Button)[1]
			for k in 40:
				if main.net.lobby.away.name == "Ann's Crew": break
				if go.text != "Ann's Crew (Ann)": go.pressed.emit()
				await ticks(4)
		check("everybody sees it", await until(func() -> bool: return main.net.lobby.away.name == "Ann's Crew", 900) >= 0, main.net.lobby.away.name)
		if n == people - 1 and people < 10:                                   # (with ten there's no room on the other side)
			var was: int = main.net.people()[main.net.lobby.you][1]
			main.net.change_side(0)
			check("can change sides", await until(func() -> bool: return main.net.people()[main.net.lobby.you][1] != was, 80) >= 0)
		await snap("lobby")
	check("the game starts", await until(func() -> bool: return main.net and main.net.playing and main.mode == "game", 1500) >= 0)
	if bad > 0: done(); return
	var g: Sim = main.sim
	g.m.r.injuries = false
	check("everybody has a place", main.net.names.size() == people and g.human_team.size() == people and main.net.name_of(main.me).begins_with(main.opt.name), "%s, I'm %d on team %d" % [main.net.names, main.me, main._my_team()])
	var on := func(side: int, who: String) -> bool: return g.m.teams[side].players.any(func(p: Dictionary) -> bool: return p.name == who)
	check("the picked team plays, with everybody's own players", g.m.teams[1].name == "Ann's Crew" and on.call(1, "Star 1") and (people < 3 or on.call(g.human_team[main.net.names.find("Ben")], "Star 2")), "%s %s" % [g.m.teams.map(func(x: Dictionary) -> Array: return x.players.map(func(p: Dictionary) -> String: return p.name)), g.human_team])
	await until(func() -> bool: return g.m.live())
	var twice := 0; var wrong := 0; var mine := 0
	for k in 60 * 12:
		await physics_frame
		if main.net == null: check("still connected", false); done(); return
		for h in people:
			var at := g.ctrl_of(h)
			if at >= 0 and g.ctrl.count(at) > 1: twice += 1
			if at >= 0 and g.runners[at].team != g.human_team[h]: wrong += 1
		mine += int(main.my_ctrl() >= 0)
		if k == 300: await snap("play")
	check("nobody shares a player", twice == 0 and wrong == 0, "%d %d" % [twice, wrong])
	check("I had somebody to play with", mine > 600, "%d of 720" % mine)
	if n > 0: check("my own player isn't jumping about", main.net.fix_sum / maxi(main.net.fixes, 1) < 0.08, "%.3f m on average, %.2f at worst, %d corrections, slowest %.1f ms" % [main.net.fix_sum / maxi(main.net.fixes, 1), main.net.fix_max, main.net.fixes, main.net.resim_us / 1000.0])
	else: check("their presses get here", main.net.late * 100.0 / (g.tick * (people - 1)) < (20.0 if "busy" in OS.get_cmdline_user_args() else 8.0), "%.1f%% late, sending %.0f KB/s" % [main.net.late * 100.0 / (g.tick * (people - 1)), main.net.bytes_out / 1024.0 / (g.tick / 60.0)])
	if people < 3:                                            # a fight with the guest in it: they see it, and their punches count
		var foe := -1
		if n == 0:
			await until(func() -> bool: return g.m.live() and g.m.let_go >= 1.0 and g.ctrl_of(1) >= 0 and not g.runners[g.ctrl_of(1)].has_ball)
			var them := g.runners[g.ctrl_of(1)]
			for p: Runner in g.runners:
				if p.team != them.team and not p.out and not g.person(p.idx): foe = p.idx
			them.pos = Vector2(3, 3); them.st = Sim.St.RUN; them.on_t = 0.0; g.runners[foe].pos = Vector2(4, 3); g.runners[foe].st = Sim.St.RUN; g.free_ball(null); g.m._anger(g, them, 1.0)
		check("a fight starts", await until(func() -> bool: return g.m.fight.on, 600) >= 0)
		var tap := [0]; var least := 1.0
		main.scripted = func(_g: Sim) -> SimInput: var i := SimInput.new(); tap[0] += 1; i.wrist = main.me == 1 and tap[0] % 10 == 0; return i
		while g.m.fight.on and tap[0] < 1500: least = minf(least, g.m.fight.sides[1].left); await physics_frame
		check("  the guest's punches land", least < 0.6 and tap[0] < 1500, "%.2f left after %.1f seconds" % [least, tap[0] / 60.0])
		check("  five minutes each", await until(func() -> bool: return g.m.pens.size() == 2, 900) >= 0, str(g.m.pens))
	if people < 3:                                            # the rest needs a third one. tests/play.gd and like_solo.gd do it for two
		await ticks(60 if n == 0 else 1); done(); return
	# number 2 pauses, number 1 carries on
	if main.me == 2: await ticks(60); main.pause_game()
	check("one pauses it for all", await until(func() -> bool: return main.hud.pause.visible, 900) >= 0, main.hud._pause_title.text)
	if main.me != 2: check("  and it says who", main.hud._pause_title.text == main.text.friend_paused.format({"who": main.net.name_of(2)}))
	if main.me == 1: await ticks(200); main.pause_game()
	check("another carries on for all", await until(func() -> bool: return not main.hud.pause.visible, 900) >= 0)
	await ticks(120)
	# number 1 leaves
	if main.me == 1:
		await ticks(300); main.show_menu(); done(); return
	check("one leaves, the rest play on", await until(func() -> bool: return g.human_team[1] == -1, 1200) >= 0 and main.net != null and main.net.playing, main.hud._tag)
	var t0 := g.tick
	await ticks(200)
	check("  and the game goes on", main.net != null and g.tick > t0 + 60 and g.ctrl_of(1) == -1, "%d ticks" % (g.tick - t0))
	# to the end, and again
	if n == 0: g.m.score[0] += 3; g.m.half = 2; g.m.phase = Match.Ph.PLAY; g.m.drawn = true; g.m.clock = 0.2
	check("it ends for all", await until(func() -> bool: return main.hud.over(), 1800) >= 0)
	await ticks(60); await snap("over")
	if n == 0:
		check("open again once it's over", main.net.is_open())
		await until(func() -> bool: return main.net.guests.any(func(x: Net.Guest) -> bool: return x.asked), 900)
		await ticks(60)
		main.net.start_match()
	elif main.me == 2: main._again()
	check("another game, without the one who left", await until(func() -> bool: return main.sim != g and main.mode == "game" and not main.hud.over(), 1500) >= 0 and main.net.names.size() == people - 1, str(main.net.names))
	await ticks(200)
	done()
