extends SceneTree
## Best plays: at half time, after the game, the list to watch and keep them, and the kept ones from the menu. With a window also pictures (shots/best_*.png).
## LOCALAPPDATA=<somewhere empty> godot --headless --fixed-fps 60 --path . -s tests/best.gd -- --no-settings --best
var main: Node3D
var bad := 0
var shot := 0


func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()


func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)


func snap(nm: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await process_frame; await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://shots/best_%s.png" % nm)


func until(what: Callable, most: int) -> int:
	for t in most:
		if what.call(): return t
		await physics_frame
	return -1


## One in for this team, by one of theirs.
func score(team: int) -> void:
	var g: Sim = main.sim
	await until(func() -> bool: return g.m.live() and main._replay < 0.0, 2500)
	for k in 70: await physics_frame
	await until(func() -> bool: return g.m.live() and main._replay < 0.0, 2500)
	var s: float = g.m.att[team]; var p: Runner = g.runners[1 + team * 5]; var was: int = g.m.score[team]
	for tries in 6:
		g.free_ball(null); g.m.offs[team] = false; g.m.foul_who = -1
		for q: Runner in g.runners: q.crease_early = false
		p.pos = Vector2(s * 17.0, 1.0); p.vel = Vector2.ZERO; g.goalies[1 - team].pos.y = 1.5
		g.m._zone = s
		g.bpos = Vector3(s * 20.0, 0.1, 0.0); g.touch(p, "broom"); g.shot_away(p); g.shot_read = Vector2(1.6, 0)
		g.bvel = Vector3(s * 24.0, 1.2, -2.2)
		if await until(func() -> bool: return g.m.score[team] > was, 60) >= 0: return
		await until(func() -> bool: return g.m.live() and main._replay < 0.0, 2500)


## Watch what's on until it's over: which plays, and is the ball where the tape says at the big moment?
func watch(nm: String) -> Dictionary:
	var out := {"plays": [], "frames": 0, "in_net": 0, "whole": true}; var n := -1
	while main._reel_kind in ["half", "game", "one", "kept"] and out.frames < 4000:
		if main._reel_n != n:
			n = main._reel_n; var c: Dictionary = main._reel[n]; out.plays.append(c.kind)
			if c.kind == "goal": out.in_net += int(absf(main._tape[c.at].b.x) > 26.9 and absf(main._tape[maxi(c.at - 5, 0)].b.x) < 27.1)
			for p: Runner in main.sim.runners:
				if main.actors[p.idx].fig.number != int(main.sim.m.teams[p.team].players[c.whos[p.idx]].number): out.whole = false
		out.frames += 1
		if main._replay >= 0.0 and absf(main._replay - main._mark) < 0.4 and shot <= n: shot = n + 1; await snap("%s_%d" % [nm, n])
		await process_frame
	shot = 0
	return out


func press(at := Vector2(5, 5)) -> void:
	at = root.get_final_transform() * at                    # the window can be another size than the picture
	var to := InputEventMouseMotion.new(); to.position = at; to.global_position = at; Input.parse_input_event(to); await process_frame
	for on: bool in [true, false]:
		var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = on; e.position = at; e.global_position = at; Input.parse_input_event(e); await process_frame


## Everything somebody might be hitting: the mouse in a few places, keys, a gamepad. None of it may stop the best plays.
func mash() -> void:
	for at: Vector2 in [Vector2(5, 5), Vector2(800, 450), Vector2(300, 60), Vector2(900, 800)]: await press(at)
	for k: int in [KEY_SPACE, KEY_ENTER, KEY_E, KEY_Q, KEY_F, KEY_SHIFT, KEY_TAB]:
		for on: bool in [true, false]:
			var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = on; Input.parse_input_event(e); await process_frame; await physics_frame
	for k: int in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y]:
		for on: bool in [true, false]:
			var e := InputEventJoypadButton.new(); e.button_index = k; e.pressed = on; Input.parse_input_event(e); await process_frame; await physics_frame


func tap(at: Vector2) -> void:
	at = root.get_final_transform() * at
	for on: bool in [true, false]:
		var e := InputEventScreenTouch.new(); e.index = 0; e.pressed = on; e.position = at; Input.parse_input_event(e); await process_frame; await process_frame


func skip_button() -> void:
	await press(main.hud._skip.get_global_rect().get_center())


func button(under: Node, what: String) -> Button:
	for b: Button in under.find_children("*", "Button", true, false):
		if b.text == what and b.is_visible_in_tree(): return b
	return null


func _go() -> void:
	main.save_settings = false; main.opt.replay = false; main.opt.scenes = false; seed(5)
	main.scripted = func(_g: Sim) -> SimInput: return SimInput.new()
	var r: Dictionary = main.rules.duplicate(); r.injuries = false; r.break_chance = 0.0; r.penalties = false
	main.begin(r, main.teams[5], main.teams[6], [0], "medium", 11); main.menu.close()
	var g: Sim = main.sim
	await score(0); await score(1); await score(0); await score(0)
	for k in 80: await physics_frame
	check("a clip of every goal", main.best.clips.filter(func(c: Dictionary) -> bool: return c.kind == "goal").size() == 4, "%d clips, score %s" % [main.best.clips.size(), g.m.score])
	await until(func() -> bool: return g.m.live(), 2500)
	g.m.clock = 0.2
	check("half time brings the best of the half", await until(func() -> bool: return main._reel_kind == "half", 1500) >= 0)
	var w := await watch("half")
	check("three of them, the goals in them, everyone wearing the right number", w.plays.size() == 3 and w.in_net == w.plays.count("goal") and w.whole, "%s, %.0f s" % [w.plays, w.frames / 60.0])
	check("then the second half starts", await until(func() -> bool: return g.m.half == 2 and g.m.live(), 1500) >= 0)
	var right := true
	for p: Runner in g.runners: right = right and main.actors[p.idx].fig.number == int(g.m.teams[p.team].players[p.who].number)
	check("with the right numbers on", right)
	# the replay of a goal has the same button
	main.opt.replay = true; await score(1)
	check("a goal gets its replay", await until(func() -> bool: return main._replay >= 0.0, 900) >= 0 and main._reel_kind == "")
	for k in 20: await process_frame
	await mash()
	check("pressing anything else doesn't stop that either", main._replay >= 0.0 and not main.hud.pause.visible)
	await snap("goal_skip")
	await skip_button()
	check("Skip does", main._replay < 0.0, "at %.0f" % main._replay)
	await process_frame; await process_frame
	check("and the button goes away", not main.hud._skip.visible)
	var on := await until(func() -> bool: return g.m.live(), 1500)
	check("and the game goes on", on >= 0, "%d ticks, phase %d, %s" % [on, g.m.phase, g.m.why])
	main.opt.replay = false; await score(0)
	await until(func() -> bool: return g.m.live(), 2500)
	g.m.clock = 0.2
	check("the end of the game brings the best five", await until(func() -> bool: return main._reel_kind == "game", 1500) >= 0)
	check("not the score sheet yet", not main.hud._end.visible)
	w = await watch("game")
	check("five of them, one of them the winner, the best last", w.plays.size() == 5 and w.plays[-1] == "goal" and w.in_net == w.plays.count("goal") and w.whole, "%s, %.0f s" % [w.plays, w.frames / 60.0])
	check("then the score sheet", main.hud._end.visible and main._reel_kind == "")
	await snap("sheet")
	button(main.hud._end, main.text.best.list).pressed.emit(); await process_frame
	var rows: int = main.hud._goals_col.get_child_count()
	check("a list with every goal", rows >= 6, "%d" % rows)
	await snap("list")
	button(main.hud._goals_col, main.text.best.watch).pressed.emit(); await process_frame
	check("watch one", main._reel_kind == "one" and not main.hud._end.visible)
	for k in 40: await process_frame
	await mash()
	check("pressing anything else doesn't stop it", main._reel_kind == "one" and not main.hud.pause.visible)
	check("there's a button in the top right", main.hud._skip.visible and main.hud._skip.get_global_rect().get_center().x > root.get_visible_rect().size.x * 0.85 and main.hud._skip.get_global_rect().end.y < 120.0, str(main.hud._skip.get_global_rect()))
	await snap("skip")
	await skip_button()
	check("that goes back to the list", main._reel_kind == "" and main.hud._end.visible and main.hud._goals.visible)
	for how: String in ["finger", "escape", "back"]:
		button(main.hud._goals_col, main.text.best.watch).pressed.emit()
		for k in 40: await process_frame
		if how == "finger":
			await tap(Vector2(700, 400)); check("a tap somewhere else doesn't stop it", main._reel_kind == "one")
			await tap(main.hud._skip.get_global_rect().get_center())
		elif how == "escape":
			var e := InputEventKey.new(); e.physical_keycode = KEY_ESCAPE; e.keycode = KEY_ESCAPE; e.pressed = true; Input.parse_input_event(e); await process_frame
		else: main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		await process_frame
		check("%s on the way out works" % how, main._reel_kind == "" and main.hud._goals.visible and not main.hud.pause.visible)
	# keeping one: only where nothing real is
	var kb := button(main.hud._goals_col, main.text.best.keep)
	kb.pressed.emit()
	check("tests can't write to the real place", not DirAccess.dir_exists_absolute(main.best.folder()) or main.best.kept().is_empty())
	if "throwaway" in OS.get_environment("LOCALAPPDATA"):
		main.save_settings = true; kb.pressed.emit(); main.save_settings = false
		check("keep one", main.best.kept().size() == 1 and kb.disabled)
		main.show_menu(); main.menu.open("kept"); await process_frame
		await snap("menu")
		button(main.menu, main.text.best.watch).pressed.emit(); await process_frame
		check("and watch it from the menu", main._reel_kind == "kept" and not main.menu.visible)
		w = await watch("kept")
		check("the same goal", w.plays == ["goal"] and w.in_net == 1 and w.whole)
		await process_frame
		check("back in the menu", main.menu.visible and main.menu.page == "kept" and main.mode == "demo")
		var f := FileAccess.open(main.best.folder() + "/1_1.clip", FileAccess.WRITE); f.store_string("not a clip at all, just some words"); f.close()
		check("a broken file is left out", main.best.kept().size() == 1)
		var b := button(main.menu, main.text.creator.delete); b.pressed.emit(); check("delete asks first", main.best.kept().size() == 1); b.pressed.emit(); await process_frame
		check("and then it's gone", main.best.kept().is_empty())
	print("BEST: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
