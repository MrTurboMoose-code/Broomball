extends SceneTree
## The three rinks and the ice: what the ball does at the edges, how far people slide, who gets which rink, how many fans.
## godot --headless --fixed-fps 60 --path . -s tests/rinks.gd -- --no-settings
var main: Node3D
var bad := 0
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func game(place: String, ice: String) -> Sim:
	var r := Match.load_rules(); r.place = place; r.rink = ice; r.injuries = false
	var w := Match.create(Sim.load_balance(), r, main.teams[0], main.teams[1], 5); w.human_team = []; w.ctrl0 = -1; w.m.phase = Match.Ph.PLAY; w.m.drawn = true
	for p in w.runners: p.out = true; p.pos = Vector2(0, -8)
	return w
## Fires the ball and says what happened: [events, where it went, highest]
func fire(w: Sim, from: Vector3, vel: Vector3, ticks := 90) -> Array:
	var seen := {}; w.bpos = from; w.bvel = vel; w.dead_t = 0.0
	for k in ticks:
		w.step([])
		for e in w.events: seen[e.type] = true
		if seen.has("out"): break
	return [seen, w.bpos, w.bvel]
## How far somebody at a full sprint goes on after they let go of everything and pull back.
func slide(ice: String) -> float:
	var w := game("arena", ice); var p: Runner = w.runners[1]; p.out = false; p.pos = Vector2(-15, 0); w.bpos = Vector3(25, 0.07, 9); w.human_team = [0]; w.ctrl = [1]; w.ctrl0 = 1
	var i := SimInput.new(); i.move = Vector2(1, 0); i.sprint = true
	for k in 150: w.step([i])
	var from := p.pos.x; var top := p.vel.length(); i = SimInput.new(); i.move = Vector2(-1, 0)
	for k in 200:
		w.step([i])
		if p.vel.x <= 0.05: break
	print("      %s: %.1f m/s, stops in %.2f m" % [ice, top, p.pos.x - from]); return p.pos.x - from
func _go() -> void:
	main.save_settings = false; main.opt.scenes = false; main.opt.replay = false
	for k in 3: await process_frame
	var over := [Vector3(0, 1.0, 8), Vector3(0, 5.0, 14)]; var low := [Vector3(2, 0.4, 8), Vector3(0, 0.5, 14)]; var end := [Vector3(24, 1.2, 6), Vector3(15, 4.5, 0.5)]
	var a := fire(game("arena", "cold"), over[0], over[1]); check("in the arena the glass keeps it in", a[0].has("glass") and not a[0].has("out"), str(a[0].keys()))
	a = fire(game("old", "cold"), over[0], over[1]); check("in the old rink too", a[0].has("glass") and not a[0].has("out"), str(a[0].keys()))
	a = fire(game("lake", "cold"), over[0], over[1]); check("on the lake it's over the boards and out", a[0].has("out"), str(a[0].keys()))
	a = fire(game("lake", "cold"), low[0], low[1]); check("  a low one comes back off them", a[0].has("board") and not a[0].has("out") and Rink.edge(Vector2(a[1].x, a[1].z)) < 0.0, str(a[0].keys()))
	a = fire(game("lake", "cold"), end[0], end[1], 45); check("  and behind the goal the netting stops it", a[0].has("net") and not a[0].has("out"), "%s %s" % [a[0].keys(), a[1]])
	a = fire(game("lake", "cold"), Vector3(-10, 1, 0), Vector3(3, 17, 0), 60); check("  no roof out there", not a[0].has("beam") and a[1].y > 9.0, "%.1f m up" % a[1].y)
	var cold := slide("cold"); var humid := slide("humid"); var snowy := slide("snowy")
	check("humid and snowy ice are a lot more slippery", humid > cold * 1.5 and snowy > cold * 1.4 and humid < cold * 3.5, "%.2f %.2f %.2f" % [cold, humid, snowy])
	check("and the numbers for a normal game stay as they were", game("arena", "cold").n("brake") == Sim.load_balance().brake)
	var fans := {}; var first: Node = main.arena
	for p: String in ["old", "lake", "stclaude", "minnedosa", "arena"]:
		main.opt.place = p; main.opt.ice = "snowy"; main.start_game(); main.menu.close(); fans[p] = main.arena.taken().size()
		check("a game in: " + p, main.arena.place == p and main.sim.m.r.place == p and main.sim.open_air == (p == "lake") and main.hats.seats.size() == fans[p] and main._event.ends_with(main.text.scenes.ice.snowy), "%s, %d fans" % [main._event, fans[p]])
		for k in 40: await physics_frame
	check("there's only ever one building", main.find_children("*", "Arena", false, false).size() == 1 or main.get_children().filter(func(n: Node) -> bool: return n is Arena).size() == 1)
	main._night = "final"; main._fill_stands(); check("a final is a lot busier than a normal game", main.arena.taken().size() > fans.arena * 2.5, "%d against %d" % [main.arena.taken().size(), fans.arena])
	# different every time
	main.save_settings = true; main.opt.place = "mix"; main.opt.ice = "mix"; var places := {}; var ices := {}
	for k in 400: var r := {"mix_place": main.rules.mix_place, "mix_ice": main.rules.mix_ice}; main.where_to(r); places[r.place] = places.get(r.place, 0) + 1; ices[r.rink] = ices.get(r.rink, 0) + 1
	check("all of them turn up", places.size() == 5 and ices.size() == 5 and places.old > places.lake, "%s %s" % [places, ices])
	var same := {}
	for k in 20: var r := {"mix_place": main.rules.mix_place, "mix_ice": main.rules.mix_ice}; main.where_to(r, "Elevator City Crew"); same[r.place] = 1
	check("a home team always has the same rink", same.size() == 1, str(same.keys())); var homes := {}
	for t: Dictionary in main.teams.slice(0, 8): var r := {"mix_place": main.rules.mix_place, "mix_ice": main.rules.mix_ice}; main.where_to(r, t.name); homes[t.short] = r.place
	var barn := {"mix_place": main.rules.mix_place, "mix_ice": main.rules.mix_ice}; main.where_to(barn, "St. Claude Stallions"); check("St. Claude plays at home in St. Claude", barn.place == "stclaude", str(barn.place))
	check("and not all teams the same one", homes.values().has("old") and homes.values().has("arena") and homes.values().has("lake"), str(homes)); main.save_settings = false
	for m: String in ["quick"]:
		main.opt.place = "mix"; main.show_menu(); check("the menu still works after", main.menu.visible)
	print("RINKS: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
