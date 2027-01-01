extends SceneTree
## Online plays like a game on your own: switching, replays, skipping, pausing, line changes and the count of who did what.
## Two copies: ... -s tests/like_solo.gd -- --no-settings --no-helper --port=24811 to=127.0.0.1:24811 [side=together] [part=a] host  (and the same with join)
var main: Node3D
var mode := ""
var side := "against"
var to := ""
var port := ""
var began := int(Time.get_unix_time_from_system()) - 20
var part := ""                          # a or b does half of it
var bad := 0
var press := {}                          # what to press on the next tick


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("side="): side = a.get_slice("=", 1)
		if a.begins_with("part="): part = a.get_slice("=", 1)
		if a.begins_with("to="): to = a.get_slice("=", 1)
		if a.begins_with("--port="): port = a.get_slice("=", 1)
	mode = OS.get_cmdline_user_args()[-1]
	DirAccess.make_dir_absolute("res://shots")
	main = (load("res://view/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_go.call_deferred()


func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s: %s  %s" % ["ok  " if ok else "FAIL", mode, what, more])
	bad += int(not ok)


func ticks(n: int) -> void:
	for k in n: await physics_frame


## Wait for something, but not for ever. Says how many ticks it took, or -1.
func until(what: Callable, most := 900) -> int:
	for k in most:
		if what.call(): return k
		await physics_frame
	return -1


func _go() -> void:
	main.opt.replay = true
	main.scripted = func(_g: Sim) -> SimInput:
		var i := SimInput.new()
		for k: String in press: i.set(k, press[k])
		press = {}
		return i
	if mode == "host":
		main.opt.side = side; main.opt.minutes = 5
		main.menu.open("host")
		await until(func() -> bool: return main.net and main.net._friend, 1200)
		main.net.start_match()
	else:
		main.menu.open("online")
		for k in 12:
			if main.net == null:
				main.menu._code.text = to; main.menu._join()
			await ticks(60)
			if main.net and main.net.playing: break
	if await until(func() -> bool: return main.net and main.net.playing and main.mode == "game") < 0:
		check("the game started", false); quit(1); return
	var g: Sim = main.sim
	g.m.r.injuries = false
	await until(func() -> bool: return g.m.live())
	var steps: Array[Callable] = []
	if part == "c": steps.append_array([_half])
	if part in ["", "a"]: steps.append_array([_switching, _goal.bind(true), _goal.bind(false), _count])
	if part in ["", "b"]: steps.append_array([_penalty, _save, _pause.bind("join", "host"), _pause.bind("host", "join"), _lines, _count])
	for k in steps.size():
		await _together(k)
		await steps[k].call(g)
	await _together(steps.size())
	print("LIKE SOLO, %s: %s" % [mode, "ALL PASSED" if bad == 0 else "%d FAILED" % bad])
	await ticks(60 if mode == "host" else 5)
	quit(int(bad > 0))


## Both copies start each step at the same time, however busy the PC is. A little file says how far each one is.
func _together(k: int) -> void:
	var file := "res://shots/step%s_%s.txt"
	FileAccess.open(file % [port, mode], FileAccess.WRITE).store_string("%d %d" % [k, Time.get_unix_time_from_system()])
	var them := file % [port, "join" if mode == "host" else "host"]
	for n in 2400:
		var says := FileAccess.get_file_as_string(them).split(" ") if FileAccess.file_exists(them) else PackedStringArray()
		if says.size() == 2 and int(says[0]) >= k and int(says[1]) >= began: return
		await ticks(2)
	print("      %s waited too long for the other one" % mode)


## With a window: a picture of what this copy shows.
func snap(nm: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://shots/on_%s_%s.png" % [nm, mode])


func ready(g: Sim) -> void:
	await until(func() -> bool: return g.m.live() and main._replay < 0.0 and not main.net.watching)


## Both keep pressing the button at the same time. It has to work every time you don't have the ball.
func _switching(g: Sim) -> void:
	var tries := 0; var worked := 0; var shared := 0
	for k in 40:
		if tries >= 10: break
		await ready(g)
		var was: int = main.my_ctrl()
		if g.m.taking_draw(g, was) or g.m.early.max() > 0.0: await ticks(5); continue      # a face-off: presses are for that
		if g.carrier == was: press = {"pass_power": 0.6}; await ticks(30); continue      # get rid of it first
		tries += 1
		press = {"swap": true}
		var n := 0
		while n < 14 and main.my_ctrl() == was: n += 1; await physics_frame
		var fine: bool = main.my_ctrl() != was or g.carrier == was or not g.m.live()
		if not fine: print("      stayed: phase %d drawn %s early %s since %.2f carrier %d was %d ball %s" % [g.m.phase, g.m.drawn, g.m.early, g.m.since_drop, g.carrier, was, g.ball2()], " at ", g.runners[was].pos)
		worked += int(fine)
		for j in 24:
			shared += int(g.ctrl0 == g.ctrl1)
			await physics_frame
	check("changing players works every time", tries >= 6 and worked == tries, "%d of %d" % [worked, tries])
	check("you are never both the same player", shared == 0)


func _goal(g: Sim, skip: bool) -> void:
	g.m.r.break_chance = 0.0
	var before: int = g.m.score[0] + g.m.score[1]            # before waiting: on a busy PC the goal can be in by the time we're ready
	await ready(g)
	if mode == "host":
		await ticks(140)
		await ready(g)
		g.m.offs[0] = false; g.m.offs[1] = false
		g.m.foul_who = -1; main._foul = {}                      # a real foul may be waiting for its whistle
		g.touch(g.runners[1], "broom"); g.free_ball(null)
		g.goalies[1].pos.y = 1.6
		g.goalies[1].hold = 0.0                              # he may have the ball in his hands: then it stays there
		g.m._zone = g.m.att[0]
		g.bpos = Vector3(26.3 * g.m.att[0], 0.3, -0.3); g.bvel = Vector3(20 * g.m.att[0], 0, 0)
	var t := await until(func() -> bool: return main._replay >= 0.0 and main._replay_cam < 3, 2000)      # (a real penalty before it has one too)
	check("a goal gets a replay", t >= 0 and g.m.score[0] + g.m.score[1] == before + 1 and main._replay_cam < 3, "%d ticks of tape, camera %d, score %d to %d, why %s" % [main._tape.size(), main._replay_cam, before, g.m.score[0] + g.m.score[1], g.m.why])
	var jump := 0.0
	for k in range(1, main._tape.size()): 
		var d := (main._tape[k].b as Vector3).distance_to(main._tape[k - 1].b)
		if d < 4.0: jump = maxf(jump, d)                      # further: this test putting the ball in front of the net
	if main._tape.size() < 60: check("  with enough on it", false)
	print("      %s: the ball's biggest step on the tape is %.2f m" % [mode, jump])
	if not skip: await ticks(200); await snap("goal")
	if skip and mode == "join":
		await ticks(30)
		press = {"wrist": true}
		await ticks(20)
		check("  shooting doesn't stop it", main._replay >= 0.0)
		main.hud._skip.pressed.emit()
	t = await until(func() -> bool: return main._replay < 0.0 and not main.net.watching, 900)
	check("  the friend skips it for both" if skip else "  it runs to the end for both", t >= 0 and (t < 100) == skip, "%.1f s" % (t / 60.0))
	t = await until(func() -> bool: return g.m.live(), 700)
	check("  and play goes on", t >= 0)


## The host's goalie makes a save, and the next whistle shows it to both.
func _save(g: Sim) -> void:
	await ready(g)
	if mode == "host":
		await ticks(150)
		await ready(g)
		g.m.foul_who = -1; main._foul = {}
		main._save = {}
		g.say("big_save", 2.5, g.runners[7])
		var said := [["big_save", 2.5, 7]]
		g.events.clear()
		main._react("big_save", 2.5, 7)
		main.net._tell(Net.Msg.EVENTS, [g.tick, said, [], []])
		await ticks(75)
		g.m.foul_who = -1; main._foul = {}
		if g.m.live(): g.m._whistle(g, "out", Vector2(7, 6))
	var t := await until(func() -> bool: return main._replay >= 0.0, 1500)
	check("a save gets a replay at the next whistle", t >= 0 and main._replay_cam == 8 and main._angles.size() == 1, "camera %d, angle %d, save at %d of %d" % [main._replay_cam, main._save_way, main._mark, main._tape.size()])
	t = await until(func() -> bool: return main._replay < 0.0 and not main.net.watching, 600)
	check("  and it ends for both", t >= 0, "%.1f s" % (t / 60.0))


## Half time (with --best): the best plays, the same ones for both. The friend presses to skip them.
func _half(g: Sim) -> void:
	for n in 2:
		await ready(g)
		if mode == "host":
			await ticks(150); await ready(g)
			g.events.clear(); main._react("big_save", 1.5 + n, 7)
			main.net._tell(Net.Msg.EVENTS, [g.tick, [["big_save", 1.5 + n, 7]], [], []])
		await ticks(90)
	await _together(50)
	await ready(g)
	if mode == "host": g.m.foul_who = -1; main._foul = {}; g.m.clock = 0.3
	var t := await until(func() -> bool: return main._reel_kind == "half", 1500)
	check("half time shows the best plays", t >= 0 and main._replay >= 0.0, "clips %d" % main.best.clips.size())
	var seen: Array[String] = []; var title: String = main.hud._banner.d.get("title", "")
	for k in 160:
		var now: String = main.hud._banner.d.get("title", "") + " " + main.hud._banner.d.get("name", "")
		if main._reel_kind == "half" and now not in seen: seen.append(now)
		await physics_frame
	print("      %s saw: %s" % [mode, seen])
	check("  numbered, with who it was", title.begins_with(main.text.best.half) and seen[0].contains("#"), title)
	press = {"wrist": true}
	await ticks(12)
	check("  shooting doesn't stop them", main.reel_on())
	if mode == "join": main.hud._skip.pressed.emit()
	t = await until(func() -> bool: return main._replay < 0.0 and not main.net.watching and main._reel_kind == "", 1500)
	check("  the friend can skip them for both", t >= 0 and t < 120, "%.1f s" % (t / 60.0))
	t = await until(func() -> bool: return g.m.half == 2 and g.m.live(), 900)
	check("  and the second half starts", t >= 0)


func _penalty(g: Sim) -> void:
	await ready(g)
	if mode == "host":
		await ticks(150)
		await ready(g)
		var p := g.runners[7]; var q := g.runners[1]
		p.pos = q.pos + Vector2(1, 0); g.last_team = 0; g.m.foul_who = -1
		g.events.clear()
		g.m.foul(g, p, "tripping", q)
		var said: Array = g.events.map(func(e: Dictionary) -> Array: return [e.type, e.power, e.who])
		g.events.clear()
		for e: Array in said: main._react(e[0], e[1], e[2])
		main.net._tell(Net.Msg.EVENTS, [g.tick, said, [], []])
		for k in 25: g.last_team = 0; await physics_frame
		if g.m.live(): g.m._whistle(g, "tripping", Vector2(7, 6))
	var t := await until(func() -> bool: return main._replay >= 0.0 and main._replay_cam == 3, 1500)      # not one of an offside that came just before it
	check("a penalty gets a replay of who did it", t >= 0 and main._replay_cam == 3 and main._foul_at == 7, "foul at %d of %d, by %d, camera %d, after %d ticks, %s" % [main._mark, main._tape.size(), main._foul_at, main._replay_cam, t, g.m.why])
	await ticks(70); await snap("penalty")
	await until(func() -> bool: return main._replay < 0.0 and not main.net.watching)


func _pause(g: Sim, who: String, back: String) -> void:
	await ready(g)
	await ticks(90)
	if mode == who: main.pause_game()
	var t := await until(func() -> bool: return main.hud.pause.visible, 300)
	check("%s pauses it for both" % who, t >= 0 and paused, main.hud._pause_title.text)
	if main.hud._pause_title.text != (main.text.paused if mode == who else main.text.friend_paused.format({"who": main.net.name_of(1 - main.me)})): check("  and it says who", false)
	await ticks(20)
	var at := g.tick
	await snap("pause_" + who)
	await ticks(90)
	check("  and it really stands still", g.tick == at and main.net != null)
	if mode == back: await ticks(30); main.pause_game()
	t = await until(func() -> bool: return not main.hud.pause.visible and not paused, 300)
	await ticks(60)
	check("  %s carries on for both" % back, t >= 0 and g.tick > at + 30, "%d ticks later" % (g.tick - at))


func _lines(g: Sim) -> void:
	await ready(g)
	var team: int = g.human_team[1]
	var was: int = g.m.line[team]
	var t := -1
	for k in 16:                                         # not while the last change is still going on
		if mode == "join" and g.m.line[team] == was: press = {"change": true}
		t = await until(func() -> bool: return g.m.line[team] != was, 60)
		if t >= 0: break
	check("the friend sends the next line on", t >= 0)
	for k in 5:
		if mode == "host" and g.m.live():                # the ball's far away: a good time to change
			g.free_ball(null); g.bpos = Vector3(18.0 * g.m.att[team], 0.2, -9.0); g.bvel = Vector3.ZERO
		t = await until(func() -> bool: return main.actors.any(func(a: Actor) -> bool: return a.over_t > 0.0), 400)
		if t >= 0: break
		if mode == "join": press = {"change": true}
	await ticks(22); await snap("climb")
	check("  and they are seen climbing over the boards", t >= 0)
	if mode == "host": await ticks(100); return
	var right := true
	await ticks(60)
	for p: Runner in g.runners:
		right = right and (p.out or main.actors[p.idx].fig.number == int(g.m.teams[p.team].players[p.who].number))
	check("  with the right numbers on", right)


func _count(g: Sim) -> void:
	var file := "res://shots/count%s.json" % port
	if mode == "host":
		main.pause_game()
		await ticks(20)
		FileAccess.open(file, FileAccess.WRITE).store_string(str(main.tally.rows))
		await until(func() -> bool: return not paused, 600)
		return
	await until(func() -> bool: return main.hud.pause.visible, 600)
	await ticks(70)
	main.pause_game()
	var theirs := FileAccess.get_file_as_string(file)
	var a := 0
	for r: Dictionary in main.tally.rows:
		for k: int in r: for c: String in r[k]: a += r[k][c]
	var same := true
	var h: Array = str_to_var(theirs)
	for team in 2:
		for k: int in h[team]: same = same and main.tally.rows[team].get(k, {}) == h[team][k]
	check("both have the same count of who did what", same and (a > 0 or part == "b"), "%d things" % a)
