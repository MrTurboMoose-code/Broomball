extends SceneTree
## Replays of an offside and a hand pass: do they show it? (playtest, R37)      godot --headless --fixed-fps 60 --path . -s tests/seen_show.gd -- --no-settings
## Pictures: R=960x540 X="--fixed-fps 60" tests/g.sh seen_show.gd  -> shots/seen_show.png, a row each
var main: Node3D
var bad := 0
var show := DisplayServer.get_name() != "headless"
var sheet := Image.create(6 * 384, 3 * 216, false, Image.FORMAT_RGB8)
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func check(what: String, ok: bool, more := "") -> void:
	printerr("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)

func one(kind: String, row: int) -> void:
	main.begin(main.rules.duplicate(), main.teams[row], main.teams[row + 2], [0], "medium", 40 + row); var g: Sim = main.sim; var t := 0
	while (not g.m.live() or t < 260) and t < 1500: t += 1; await physics_frame
	for k in 60: if not g.m.live(): await physics_frame
	var a: float = g.m.att[0]; var p: Runner = g.runners[1]; var q: Runner = g.runners[2]
	g.m.foul_who = -1; g.m.ice = -1; g.m.offs = [false, false] as Array[bool]; g.shot_live = false
	var put := func(k: int) -> void:
		g.dead_t = 0.0
		for o: Runner in g.runners:
			if o.out: continue
			o.lost_t = 1.0
			if o != p and o != q: o.pos = Vector2(-12.0 * a, -8.0 + o.idx * 1.6); o.vel = Vector2.ZERO
		if kind != "hand pass": q.pos = Vector2(1.9 * a, -3.0); q.vel = Vector2.ZERO; p.pos = Vector2((-3.4 + k * 0.05) * a, 3.0); p.vel = Vector2(3.0 * a, 0)
		else: p.pos = Vector2(12.0 * a, 3.0); q.pos = Vector2(15.0 * a, -2.0)
	g.free_ball(null); main._foul = {}; g.m._zone = -a if kind != "hand pass" else a
	var mark_x := 0.0
	for k in 100:
		put.call(k)
		if kind == "hand pass":
			if k < 40: g.free_ball(null); g.bpos = Vector3(p.pos.x + 0.5 * a, 1.1 - k * 0.005, p.pos.y); g.bvel = Vector3.ZERO; g.last_team = 1
			elif k == 40: g.touch(p, "hand"); main._react("hand", 0.6, p.idx); g.bvel = Vector3((q.pos.x - g.bpos.x) * 1.6, 0.5, (q.pos.y - g.bpos.z) * 1.6)
			elif g.ball2().distance_to(q.pos) < 0.9 and g.m.live():
				g.events.clear(); g.touch(q, "broom")
				for e: Dictionary in g.events.duplicate(): main._react(e.type, e.power, e.who)
		elif g.m.live():
			g.free_ball(null); g.last_team = 0; g.last_by = p.idx; g.last_touch = "broom"; g.bpos = Vector3(p.pos.x + 0.8 * a, 0.073, p.pos.y); g.bvel = Vector3.ZERO
			if g.m.offs[0] and mark_x == 0.0: mark_x = absf(q.pos.x)
			if kind == "delayed offside" and g.m.offs[0] and k > 85: g.touch(p, "broom")
			if kind == "offside" and g.m.offs[0]: g.touch(p, "broom")
		await physics_frame
		if not g.m.live(): break
	check(kind + ": the whistle goes", not g.m.live() and g.m.why == ("hand_pass" if kind == "hand pass" else "offside"), g.m.why)
	t = 0
	while main._replay < 0.0 and t < 200: t += 1; await physics_frame
	var view := 11 if kind == "hand pass" else 10
	check("  there's a replay of it", main._replay >= 0.0 and main._replay_cam == view, "after %d ticks, view %d" % [t, main._replay_cam])
	if main._replay < 0.0: return
	check("  about the right one", main._foul_at == (p.idx if view == 11 else q.idx) and (view == 10 or main._foul_on == q.idx), "%d %d" % [main._foul_at, main._foul_on])
	var f: Dictionary = main._tape[main._mark]; var line: String = main.hud._banner.d.get("line", "")
	if view == 10: check("  stopped as the ball crosses", absf(f.b.x) < 0.6 and absf(f.a[q.idx].pos.x) > 1.4, "ball %.2f, player %.2f past" % [absf(f.b.x), absf(f.a[q.idx].pos.x)])
	else: check("  with the hand on the ball", Vector2(f.b.x, f.b.z).distance_to(f.a[p.idx].pos) < 1.2 and f.b.y > 0.5, "%.2f m away, %.1f up" % [Vector2(f.b.x, f.b.z).distance_to(f.a[p.idx].pos), f.b.y])
	check("  and it says who", main.hud._banner.showing(), str(main.hud._banner.d))
	var n := 0; var out := 0; var all := 0; t = 0; var next := 0.0; var from: float = main._replay; var span: float = main._replay_end - from
	while main._replay >= 0.0 and t < 900:
		t += 1; await process_frame
		if main._replay < 0.0: break
		all += 1
		# from 28 ticks before: at 40 this test puts the player down 13 m from where they were, and the camera needs a moment
		if main._replay > main._mark - 28.0 and not main.cam.is_position_in_frustum(main.actors[main._foul_at].fig.position + Vector3(0, 1, 0)) and (view == 10 or main._replay < main._mark + 10): out += 1
		if show and n < 6 and main._replay >= from + span * [0.1, 0.35, 0.5, 0.62, 0.8, 0.95][n]:
			await RenderingServer.frame_post_draw
			var i := root.get_texture().get_image(); i.convert(Image.FORMAT_RGB8); i.resize(384, 216, Image.INTERPOLATE_LANCZOS); sheet.blit_rect(i, Rect2i(0, 0, 384, 216), Vector2i(n * 384, row * 216)); n += 1
	check("  they're in the picture all along", out <= 2 and all > 60, "%d of %d out, %.1f seconds long" % [out, all, all / 60.0])
	for k in 10: await process_frame
	check("  then the game goes on", main._replay < 0.0 and not main.hud._banner.showing())

func _go() -> void:
	for k in 5: await process_frame
	main.save_settings = false; main.opt.scenes = false; main.opt.replay = true; main.scripted = func(_g: Sim) -> SimInput: return SimInput.new()
	await one("offside", 0); await one("delayed offside", 1); await one("hand pass", 2)
	if show: sheet.save_png("res://shots/seen_show.png")
	printerr("SEEN SHOW: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
