extends SceneTree
## The phone version with made-up fingers. With a window it saves pictures: X="--rendering-method mobile" R=1560x720 tests/g.sh phone.gd --phone
## -s tests/phone.gd -- --no-settings --phone
var main: Node3D
var bad := 0
var look := DisplayServer.get_name() != "headless"
var t: Touch


func _initialize() -> void:
	DirAccess.make_dir_absolute("res://shots")
	main = (load("res://view/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_go.call_deferred()


func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more])
	bad += int(not ok)


func ticks(n: int) -> void:
	for k in n: await physics_frame


func until(what: Callable, most := 900) -> int:
	for k in most:
		if what.call(): return k
		await physics_frame
	return -1


func snap(nm: String) -> void:
	if look:
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://shots/phone_%s.png" % nm)


func finger(f: int, at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = f; e.position = root.get_final_transform() * at; e.pressed = down
	Input.parse_input_event(e)


func slide(f: int, at: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = f; e.position = root.get_final_transform() * at
	Input.parse_input_event(e)


func at(id: String) -> Vector2:
	return t._spots[id][0]


func tap(id: String, n := 3) -> void:
	finger(3, at(id), true)
	await ticks(n)
	finger(3, at(id), false)


## The ball on your player's broom, everybody else far away.
func give(h_ball := true) -> Runner:
	var g: Sim = main.sim
	await until(func() -> bool: return g.m.live() and g.m.phase == Match.Ph.PLAY, 1500)
	g.free_ball(null)
	var p := g.runners[g.ctrl0]
	for q: Runner in g.runners:
		if not q.out and q != p: q.pos = Vector2(-24.0 + q.idx, 11.0 if q.idx % 2 else -11.0); q.vel = Vector2.ZERO
	p.pos = Vector2(8.0 * p.att, 0); p.vel = Vector2.ZERO; p.face = 0.0 if p.att > 0 else PI; p.st = Sim.St.RUN; p.lost_t = 0.0
	g.bvel = Vector3.ZERO
	g.bpos = Vector3(p.pos.x + 0.8 * p.att, 0.073, 0.3) if h_ball else Vector3(-20.0 * p.att, 0.073, 0)
	await ticks(12)
	return p


func saw(kind: String, n := 60) -> bool:
	return await until(func() -> bool: return main.sim.events.any(func(e: Dictionary) -> bool: return e.type == kind), n) >= 0


func _go() -> void:
	if not look:
		root.mode = Window.MODE_WINDOWED; root.size = Vector2i(1560, 720)
	await ticks(5)
	t = main.hud.touch
	check("it's the phone version", main.phone and main.opt.quality == "medium")
	check("simple controls are on to start with", main.opt.easy)
	main.opt.easy = false                                    # this is about all the buttons; tests/easy.gd is about the simple ones
	for p: String in ["home", "quick", "online", "season", "cup", "settings", "create", "my_teams"]:
		main.menu.open(p)
		await ticks(3)
		var small := 0
		for b: Control in main.menu._col.find_children("*", "BaseButton", true, false):
			small += int(b.size.y < 36.0)
		var roll: ScrollContainer = main.menu._col.get_parent()
		check("page %s: rows big enough, and the rest can be scrolled to" % p, small == 0 and (main.menu._col.size.y <= roll.size.y + 1.0 or roll.get_v_scroll_bar().max_value > roll.size.y), "%d small, %d of %d high" % [small, main.menu._col.size.y, roll.size.y])
		await snap("page_" + p)
	main.menu.open("home")
	main._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await ticks(3)
	var l: Label = main.menu._col.find_child("Version", true, false)
	check("back on the main menu asks first", main.menu.page == "home" and l.text == main.text.menu.back_again and l.get_global_rect().end.y < 720.0)
	main._back_until = 0
	await ticks(200)
	check("  and forgets it again", l.text != main.text.menu.back_again)
	main.opt.contact = "none"
	main.opt.replay = true
	main.start_game()
	var g: Sim = main.sim
	g.m.r.injuries = false; g.m.r.break_chance = 0.0
	finger(9, Vector2(700, 300), true); await ticks(2); finger(9, Vector2(700, 300), false)
	await ticks(30)
	check("the stick and buttons are there", t.visible and main.controls.by_touch())
	await snap("draw")
	# ---- the stick
	var p: Runner = await give(false)
	finger(0, Vector2(200, 500), true); slide(0, Vector2(200, 440))
	await ticks(30)
	check("thumb up: runs up the rink", p.vel.x * p.att > 1.5 and absf(p.vel.y) < 0.7, "%.1f m/s" % p.vel.length())
	var jog := p.vel.length()
	slide(0, Vector2(200, 330))
	await ticks(60)
	check("past the ring: sprints", t.sprint and p.stamina < 1.0 and p.vel.length() > jog, "%.1f m/s" % p.vel.length())
	await snap("sprint")
	g.free_ball(null); g.bpos = Vector3(-20.0 * p.att, 0.073, 0)      # nobody may get to it now: you'd be them, and this one the computer's
	for q: Runner in g.runners:
		if not q.out and q != p: q.pos = Vector2(-24.0 + q.idx, 11.0 if q.idx % 2 else -11.0); q.vel = Vector2.ZERO
	slide(0, Vector2(330, 420)); await ticks(5)
	finger(0, Vector2(330, 420), false)
	await ticks(60)
	check("let go: stops", p.vel.length() < 0.6 and t.stick == Vector2.ZERO)
	# ---- with the ball
	p = await give()
	check("the buttons know you have the ball", t._state == "have")
	finger(0, Vector2(200, 500), true); slide(0, Vector2(200, 455))
	tap("shoot"); check("tap shoot: a wrist shot, while the other thumb runs", await saw("strike"))
	finger(0, Vector2(200, 455), false)
	var wound := false; var hit := false; var side := 0.0
	for go in 4:                                             # now and then anyone mis-hits one: that's the game, so shoot again
		p = await give()
		finger(3, at("shoot"), true); await ticks(4); slide(3, at("shoot") + Vector2(80, -60)); await ticks(26)
		await snap("aim")
		wound = p.windup_t > 0.0
		finger(3, at("shoot"), false)
		hit = await saw("strike")
		var off := g.events.any(func(e: Dictionary) -> bool: return (e.type as String).begins_with("mishit"))
		await ticks(2)
		var when := (27.0 * p.att - g.bpos.x) / g.bvel.x if absf(g.bvel.x) > 1.0 else 0.0
		side = (g.bpos.z + g.bvel.z * when) * main.flip
		if not off: break
	check("hold, slide right and let go: a big swing to the right side", wound and hit and side > 0.1, "%.0f km/h, %.1f m to the right" % [g.bvel.length() * 3.6, side])
	p = await give()
	finger(3, at("pass"), true); await ticks(12); finger(3, at("pass"), false)
	check("pass", await saw("strike") and g.bvel.length() > 5.0)
	p = await give()
	finger(3, at("flip"), true); await ticks(25); finger(3, at("flip"), false)
	check("scoop goes up", await saw("strike") and g.bvel.y > 2.0, "%.1f m/s up" % g.bvel.y)
	p = await give()
	tap("kick"); check("kick", await saw("kick"))
	p = await give()
	finger(3, at("kick"), true); await ticks(14)
	check("hold kick: down on the knees", await until(func() -> bool: return p.st == Sim.St.KNEES, 30) >= 0)
	await ticks(22); finger(3, at("kick"), false)
	check("  and letting go sweeps the ball", await saw("strike") and g.bvel.length() > 8.0, "%.1f m/s" % g.bvel.length())
	p = await give()
	var was: float = main.controls.side_pref
	await tap("side"); await ticks(2)
	check("side: the ball changes sides", main.controls.side_pref == -was)
	p = await give()
	finger(3, at("low"), true); await ticks(10)
	check("shield, for as long as it's held", main.controls._finger("shield") and p.has_ball)
	finger(3, at("low"), false)
	# ---- without it
	p = await give(false)
	check("the buttons know you don't have it", t._state == "none")
	tap("kick"); check("jump with no ball anywhere near: they jump", await until(func() -> bool: return p.hop_y() > 0.4, 40) >= 0)
	await snap("jump"); await until(func() -> bool: return p.hop_t <= 0.0, 60)
	was = g.ctrl0
	await tap("pass"); await ticks(3)
	check("switch", g.ctrl0 != was)
	p = await give(false)
	await tap("low"); check("dive", await until(func() -> bool: return g.runners[g.ctrl0].st == Sim.St.DIVE, 20) >= 0)
	await give(false)
	was = g.m.line[0]
	await tap("change"); await ticks(5)
	check("tap your lines: the next one goes on", g.m.line[0] != was)
	var how: String = g.m.defence(0)
	await tap("defence"); await ticks(5)
	check("tap beside them: another way of defending", g.m.defence(0) != how)
	g.m.half = 2; g.m.clock = 60.0; g.m.score = [0, 1]
	await give(false)
	check("behind near the end: the goalie button comes up", t._shown("pull"))
	await snap("late")
	await tap("pull"); await ticks(5)
	check("and it calls the goalie off", g.goalies[0].off != Goalie.IN)
	# ---- pausing and the back button
	finger(3, at("pause"), true); await process_frame; await process_frame; finger(3, at("pause"), false); await process_frame
	check("pause", paused and main.hud.pause.visible and not t.playing())
	await snap("paused")
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST); await process_frame; await process_frame; await process_frame
	check("the back button carries on", not paused)
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST); await process_frame; await process_frame
	check("and pauses", paused)
	main.pause_game(); await process_frame
	finger(0, Vector2(200, 500), true); slide(0, Vector2(200, 420)); await ticks(3)
	main.notification(Node.NOTIFICATION_APPLICATION_PAUSED); await process_frame; await process_frame
	check("leaving the game pauses it and lets go of everything", paused and t.stick == Vector2.ZERO and t._stick_f < 0)
	main.pause_game(); await process_frame
	# ---- a goal, and the button that skips the replay
	await until(func() -> bool: return g.m.live(), 1500)
	g.touch(g.runners[g.ctrl0], "broom"); g.free_ball(null)
	g.goalies[1].pos.y = 1.6
	g.bpos = Vector3(26.3 * g.m.att[0], 0.3, -0.3); g.bvel = Vector3(20 * g.m.att[0], 0, 0)
	check("a goal gets a replay", await until(func() -> bool: return main._replay >= 0.0, 900) >= 0)
	await ticks(40)
	await snap("replay")
	finger(5, Vector2(800, 400), true); await ticks(2); finger(5, Vector2(800, 400), false); await ticks(10)
	check("a tap on the picture doesn't stop it", main._replay >= 0.0 and not main.hud.pause.visible)
	var sk: Rect2 = main.hud._skip.get_global_rect()
	check("Skip is on the screen, big enough for a thumb", main.hud._skip.visible and root.get_visible_rect().encloses(sk) and sk.size.y >= 44.0, str(sk))
	finger(5, sk.get_center(), true); await ticks(2); finger(5, sk.get_center(), false)
	check("Skip does", await until(func() -> bool: return main._replay < 0.0, 20) >= 0)
	# ---- a gamepad takes over
	await until(func() -> bool: return g.m.live(), 1500)
	var e := InputEventJoypadButton.new(); e.button_index = JOY_BUTTON_DPAD_LEFT; e.pressed = true
	Input.parse_input_event(e); await ticks(3)
	check("a gamepad puts the buttons away", not t.visible and not main.controls.by_touch())
	finger(5, Vector2(800, 400), true); await ticks(2); finger(5, Vector2(800, 400), false); await ticks(2)
	check("touching brings them back", t.visible)
	main.start_practice(); await ticks(20)
	var shots := g
	g = main.sim
	g.bpos = Vector3(20, 0.07, 9)
	await tap("new"); await ticks(3)
	check("practice: new ball", g.bpos.distance_to(Vector3(20, 0.07, 9)) > 3.0)
	await snap("practice")
	print("PHONE: %s" % ("ALL PASSED" if bad == 0 else "%d FAILED" % bad))
	quit(int(bad > 0))
