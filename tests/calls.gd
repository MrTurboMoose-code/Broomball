extends SceneTree
## Penalties, injuries and the referee's arm. Without a window: tests. With one, pictures of every shot and every hand signal: tests/g.sh calls.gd --scenes
## godot --headless --fixed-fps 60 --path . -s tests/calls.gd -- --no-settings --scenes
var main: Node3D
var bad := 0
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func live() -> Sim:
	var k := 0
	while (not main.sim.m.live() or main.scene or main._replay >= 0.0) and k < 2500: k += 1; await physics_frame
	for n in 100: await physics_frame                        # something on the tape
	while (not main.sim.m.live() or main.officials._let_go < 0.7) and k < 5000: k += 1; await physics_frame
	return main.sim
func begin() -> void:
	main.save_settings = false; main.opt.scenes = true; main.opt.replay = true; main.scripted = func(_g: Sim) -> SimInput: return SimInput.new()
	var r: Dictionary = main.rules.duplicate(); r.injuries = true; r.penalty_shots = false
	main.begin(r, main.teams[1], main.teams[2], [0], "medium", 8); main.sim.m.r.hurt_chance = 0.0
func scene_named(what: String, most := 1200) -> bool:
	var k := 0
	while k < most and not (main.scene and main.scene.shots[main.scene.shot][0] == what): k += 1; await process_frame
	return main.scene != null and main.scene.shots[main.scene.shot][0] == what
func hurt(g: Sim, who: int, by: int) -> void:
	g.m.r.hurt_chance = 9.0; g.runners[who].knock(g, true, Vector2(2, 0), 1.0)
	for k in 60:
		if g.m.hurt_who < 0: g.m.may_hurt(g, g.runners[who], 30.0, by)
	g.m.r.hurt_chance = 0.0
## What was done by hand between two steps: tell the picture, or the next step forgets it.
func told(g: Sim) -> void:
	var ev := g.events.duplicate(); g.events.clear(); main.after_step(ev)
func _go() -> void:
	for k in 5: await process_frame
	seed(3); begin()
	if DisplayServer.get_name() == "headless": await _test()
	else: await _pictures()
	quit(int(bad > 0))
func _test() -> void:
	var all_of := not "part=a" in OS.get_cmdline_user_args() and not "part=b" in OS.get_cmdline_user_args()
	if all_of or "part=a" in OS.get_cmdline_user_args(): await _calls()
	if all_of or "part=b" in OS.get_cmdline_user_args(): await _hurts()
	print("CALLS: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad)
func _calls() -> void:
	# --- a penalty: replay, the signal, the walk, the box
	var g := await live(); var o: Officials = main.officials
	g.events.clear(); g.touch(g.runners[6], "broom"); g.m.foul(g, g.runners[6], "tripping", g.runners[1]); told(g)
	check("a penalty on the team with the ball: whistle", g.m.phase == Match.Ph.STOP)
	var k := 0
	while main._replay < 0.0 and k < 400: k += 1; await physics_frame
	check("the replay comes first", main._replay >= 0.0 and main._replay_cam == 3 and main.scene == null)
	check("then the ref shows what it was for", await scene_named("signal") and main._replay < 0.0)
	for n in 60: await process_frame
	var right: Vector3 = o.people[o._caller].last.hands[1]
	check("tripping: a hand at the side of the leg", right.y < 0.8, str(right))
	var tick := g.tick; check("they walk to the box", await scene_named("to_box")); var from: float = main.scene._spot[main.actors[6]].pos.y
	check("and sit down in it", await scene_named("sit") and main.scene._spot[main.actors[6]].pos.y < from - 2.5 and main.benches._box[1][1].hold.visible)
	check("the game waits", g.tick == tick)
	k = 0
	while main.scene and k < 400: k += 1; await process_frame
	check("it ends by itself", main.scene == null)
	await live(); check("and they really are off", g.runners[6].out and g.m.pens.size() == 1)
	for q: String in ["low", "medium", "high"]:                # Low used to leave out the crowd and the box (playtest, R20)
		main.set_quality(q)
		for n in 5: await process_frame
		var fans := 0
		for c: MultiMeshInstance3D in main.arena.crowd: fans += c.multimesh.visible_instance_count if c.is_visible_in_tree() else 0
		check("on %s you see them in the box, and a crowd" % q, main.benches._box[1][1].hold.is_visible_in_tree() and main.benches._box[1][1].fig.called == g.m.teams[1].players[g.runners[6].who].name and fans > 150, "%d people" % fans)
		check("  the bench only if the PC can take it", main.benches._seats[0].hold.is_visible_in_tree() == (q != "low"))
	# --- the quality only goes down if it stays slow
	main._timed = 0; main._slow = 0.0; main._slow_times = 0; var down := 0
	for n in 60 * 30: down += int(main.too_slow(2.0 if n % 600 == 300 else 1.0 / 60.0, 48.0))
	check("a hitch now and then doesn't lower the quality", down == 0)
	for n in 30 * 8: down += int(main.too_slow(1.0 / 30.0, 48.0))
	check("a PC that's really too slow does", down == 1)
	# --- the arm stays up until the other side loses it
	g.m.pens.clear(); g.m._fill(g); g.free_ball(null); var away := Vector3(-g.bpos.x * 0.5, 0.1, -signf(g.bpos.z + 0.01) * 11.0); g.bpos = away; g.touch(g.runners[0], "broom"); g.m.foul(g, g.runners[7], "roughing", g.runners[1]); told(g)
	var up := 0; var all := 0
	for n in 90:
		g.bpos = away; g.bvel = Vector3.ZERO                     # nobody can take it
		for q: Runner in g.runners: q.lost_t = 0.5
		await physics_frame; await process_frame
		if g.m.phase != Match.Ph.PLAY or g.m.foul_who < 0: break
		g.last_team = 0; all += 1
		for p in o.people: up += int((p.last.hands[0] as Vector3).y > 2.0)
	check("a penalty coming: one arm stays up", all > 10 and up >= all - 2, "%d of %d frames" % [up, all])
	if g.m.phase == Match.Ph.PLAY: g.touch(g.runners[7], "broom")
	check("until the whistle", g.m.phase == Match.Ph.STOP or g.m.foul_who < 0)
	k = 0
	while main.scene == null and k < 900: k += 1; await process_frame
	for n in 40: await process_frame
	main.skip_scene(); await physics_frame; await physics_frame; await process_frame; check("a press skips the rest", main.scene == null and g.m.phase != Match.Ph.STOP)
	# --- offside and a long one down the ice
	await live(); g.m.pens.clear(); g.m._fill(g); g.free_ball(null)
	var a: float = g.m.att[0]; g.bpos = Vector3(3.0 * a, 0.1, 9.0); g.bvel = Vector3.ZERO; g.runners[1].pos = Vector2(9.0 * a, -3.0); g.m.off_from[0] = g.touches; g.m.offs[0] = true; up = 0; all = 0
	for n in 25:
		g.bpos = Vector3(3.0 * a, 0.1, 9.0); g.bvel = Vector3.ZERO; g.runners[1].pos.x = 9.0 * a
		await physics_frame; await process_frame
		if g.m.offs[0]: all += 1; up += int(o.people.any(func(p: Actor) -> bool: return (p.last.hands[1] as Vector3).y > 2.0))
	check("a delayed offside: arm up", all > 10 and up >= all - 2, "%d of %d" % [up, all])
	if g.m.phase == Match.Ph.PLAY:
		for q: Runner in g.runners:
			if q.team == 0: q.pos.x = -absf(q.pos.x) * a - a
		var flat := false
		for n in 50:
			await physics_frame; await process_frame
			for p in o.people: flat = flat or (p.last.hands[0] as Vector3).z < -0.5 and (p.last.hands[1] as Vector3).z > 0.5
		check("everyone out: it's waved off", flat and Officials.waiting(g) != "offside")
	await live(); g.free_ball(null); g.touch(g.runners[0], "broom"); g.m.ice = 0; g.bpos = Vector3(8.0 * a, 0.1, 9.0); g.bvel = Vector3(14.0 * a, 0, 0); up = 0
	for q: Runner in g.runners: q.pos = Vector2(-absf(q.pos.x) * a, q.pos.y)      # nobody near enough to get to it
	for n in 18: await physics_frame; await process_frame; up += int(o.people.any(func(p: Actor) -> bool: return (p.last.hands[1] as Vector3).y > 2.0))
	check("maybe icing: arm up", up >= 9, "%d of 18" % up)
func _hurts() -> void:
	# --- hurt, nobody's fault
	var g := await live(); var k := 0; g.m.ice = -1; g.m.foul_who = -1; g.events.clear(); hurt(g, 3, 8); told(g); check("somebody's down", g.m.hurt_who == 3)
	while main._replay < 0.0 and k < 600: k += 1; await physics_frame
	check("a replay of the hit", main._replay >= 0.0 and main._replay_cam == 5 and main._foul_at == 3 and main._foul_on == 8)
	check("then they're helped off", await scene_named("helped") and main.scene.shots.size() == 1)
	var s: Dictionary = main.scene._spot[main.actors[3]]; var z: float = s.pos.y; var apart := 0.0; var fast := 0.0
	while main.scene:
		var t: float = main.scene.t; if t > 4.9: break
		for h: Actor in main.scene._help: apart = maxf(apart, (main.scene._spot[h].pos as Vector2).distance_to(s.pos))
		fast = maxf(fast, (s.vel as Vector2).length()); await process_frame
	check("slowly, by two people, to the bench", s.pos.y > z + 2.0 and apart < 0.7 and fast < 1.3 and s.pos.y > 9.8, "z %.1f to %.1f" % [z, s.pos.y])
	# --- hurt by a penalty: both, in order
	await live(); g.touch(g.runners[8], "broom"); g.m.foul_who = -1; hurt(g, 4, 8); g.m.foul(g, g.runners[8], "boarding", g.runners[4]); told(g)
	check("hurt by a foul: help first, then the call", await scene_named("helped", 1500) and main.scene.shots.size() == 4 and await scene_named("sit", 900))
	main.opt.scenes = false; await live(); g.touch(g.runners[9], "broom"); g.m.foul(g, g.runners[9], "roughing", g.runners[1]); told(g); var seen := false
	for n in 900:
		await process_frame; seen = seen or main.scene != null
		if g.m.live(): break
	check("switched off: no scene", not seen and g.m.live())
func _shoot(name: String, list: Array) -> void:                  # list of [scene info, shots to look at, times]
	var pics: Array[Image] = []
	for one: Array in list:
		main.open_scene("call", one[0]); var s: Cutscene = main.scene
		for want: Array in one[1]:
			while main.scene and (s.shots[s.shot][0] != want[0] or s.t < want[1]):
				await process_frame; main._look_round(); s.step(1.0 / 60.0); main.hud.update(main, 1.0 / 60.0)
			await RenderingServer.frame_post_draw; var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(640, 360, Image.INTERPOLATE_LANCZOS); pics.append(im)
		main.drop_scene()
	var sheet := Image.create(1920, 360 * ceili(pics.size() / 3.0), false, Image.FORMAT_RGB8)
	for k in pics.size(): sheet.blit_rect(pics[k], Rect2i(0, 0, 640, 360), Vector2i(k % 3 * 640, k / 3 * 360))
	sheet.save_png("res://shots/calls_%s.png" % name)
func _pictures() -> void:
	await live(); main.set_process(false); main.set_physics_process(false)
	var sg := []
	for n in Officials.SIGNS.slice(0, 6): sg.append([{"kind": n, "who": 6, "hurt": -1, "shot": true}, [["signal", 1.55]]])
	await _shoot("signs", sg)
	if "one" in OS.get_cmdline_user_args(): await _shoot("one", [[{"kind": "", "who": -1, "hurt": 3, "shot": false}, [["helped", 2.6]]]]); return
	await _shoot("scenes", [[{"kind": "boarding", "who": 7, "hurt": 3, "shot": false}, [["helped", 0.8], ["helped", 2.6], ["helped", 4.8], ["to_box", 0.4], ["to_box", 1.6], ["to_box", 2.8], ["sit", 0.3], ["sit", 1.6]]], [{"kind": "", "who": -1, "hurt": 8, "shot": false}, [["helped", 3.0]]]])
