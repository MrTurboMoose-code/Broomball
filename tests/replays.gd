extends SceneTree
## Does every penalty get a replay that shows the foul? No window needed:
## godot --headless --fixed-fps 60 --path . -s tests/replays.gd -- --no-settings
var main: Node3D
var bad := 0


func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_go.call_deferred()


func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more])
	bad += int(not ok)


## late: how long the ref waits for the whistle. early: straight after the face-off. ends: the half runs out first.
func one(kind: String, wait_for: int, early := false, ends := false) -> void:
	main.opt.replay = true
	main.scripted = func(_g: Sim) -> SimInput: return SimInput.new()
	main.begin(main.rules.duplicate(), main.teams[1], main.teams[2], [0], "medium", 40 + wait_for)
	var g: Sim = main.sim
	while not g.m.live(): await physics_frame
	for k in (3 if early else 150): await physics_frame
	var tries := 0
	while not g.m.live() and tries < 900: tries += 1; await physics_frame
	var p: Runner = g.runners[6]; var q: Runner = g.runners[1]
	p.pos = q.pos + Vector2(1.0, 0); g.last_team = 0
	g.m.foul_who = -1
	g.events.clear()
	if kind == "high_broom": g.m.high_broom(g, p)
	else: g.m.foul(g, p, kind, q)
	for e: Dictionary in g.events.duplicate(): main._react(e.type, e.power, e.who)
	g.events.clear()
	if ends: g.m.clock = 0.05
	elif kind != "high_broom":
		for k in wait_for:
			g.last_team = 0
			if g.m.live(): await physics_frame
		if g.m.live(): g.m._whistle(g, kind, Vector2(7, 6))
	var n := 0
	while main._replay < 0.0 and n < 400: n += 1; await physics_frame
	var name_it := "%s%s%s" % [kind, ", right after the face-off" if early else "", ", and the half ran out" if ends else ", whistle after %.1f s" % (wait_for / 60.0)]
	check(name_it, main._replay >= 0.0 and main._foul_at == 6, "tape %d, foul at %d" % [main._tape.size(), main._mark])
	if main._replay >= 0.0:
		var at: Vector2 = main._tape[mini(main._mark, main._tape.size() - 1)].a[6].pos
		check("  and the foul is in it", main._mark < main._tape.size() and at.distance_to(p.pos) < 40.0)
	var frames := 0; var still := 0                       # everyone in the picture moves every frame, even if the game's own camera didn't have them
	while main._replay >= 0.0 and frames < 90:
		for a: Actor in main.actors: a.seen = false
		await process_frame
		if main._replay < 0.0: break
		frames += 1
		for a: Actor in main.actors:
			if frames > 1 and a.visible and main.cam.is_position_in_frustum(a.fig.position + Vector3(0, 1, 0)) and not a.seen: still += 1      # the first one is looked at before it is drawn
	if frames > 10: check("  and nobody in it is choppy", still == 0, "%d frames, %d skipped" % [frames, still])
	main._stop_replay()


## A goal that doesn't count shows who was in the crease.
func crease() -> void:
	main.opt.replay = true
	main.begin(main.rules.duplicate(), main.teams[1], main.teams[2], [0], "medium", 77)
	var g: Sim = main.sim
	while not g.m.live(): await physics_frame
	for k in 150: await physics_frame
	while not g.m.live(): await physics_frame
	var p: Runner = g.runners[1]; var s: float = g.m.att[0]
	g.m.foul_who = -1; g.m.offs[0] = false; p.crease_early = true; p.was_in_crease = true
	g.last_team = 0; g.last_touch = "broom"; g.bpos = Vector3(s * 27.3, 0.3, 0.2); g.events.clear(); g.m.in_net(g, s)
	for e: Dictionary in g.events.duplicate(): main._react(e.type, e.power, e.who)
	g.events.clear()
	check("no goal: the banner says who", g.m.score[0] == 0 and main.hud._banner.showing() and main.hud._banner.d.title == main.text.no_goal, str(main.hud._banner.d.get("name", "")))
	var n := 0
	while main._replay < 0.0 and n < 400: n += 1; await physics_frame
	check("  and the replay follows them", main._replay >= 0.0 and main._replay_cam == 3 and main._foul_at == 1)
	main._stop_replay()


func _go() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()                 # part=a or part=b does half
	if not "part=b" in args:
		await crease()
		for kind: String in ["tripping", "interference", "from_behind"]: await one(kind, 20)
		await one("interference", 10, true)
	if not "part=a" in args:
		for kind: String in ["boarding", "roughing", "high_broom"]: await one(kind, 20)
		await one("tripping", 400)
		await one("tripping", 0, false, true)
	print("REPLAYS: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad)
	quit(int(bad > 0))
