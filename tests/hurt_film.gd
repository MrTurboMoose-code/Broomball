extends SceneTree
## Somebody hurt by a big hit, picture by picture: X="--fixed-fps 60" tests/g.sh hurt_film.gd [way=0..5] [soft] [replay]      Saves shots/hurt_film_<way>.png
var main: Node3D
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func _go() -> void:
	var way := 0; var args := OS.get_cmdline_user_args(); var soft := "soft" in args; var tape := "replay" in args
	for a in args: if a.begins_with("way="): way = int(a.substr(4))
	for k in 5: await process_frame
	main.save_settings = false; main.opt.scenes = false; main.opt.replay = tape; main.scripted = func(_g: Sim) -> SimInput: return SimInput.new(); seed(way + 1)
	var r: Dictionary = main.rules.duplicate(); r.injuries = true; r.hurt_most = 6.0; r.penalties = false
	main.begin(r, main.teams[way % 6], main.teams[(way + 2) % 6], [0], "medium", 8); var g: Sim = main.sim
	var t := 0
	while (not g.m.live() or t < 90) and t < 1500: t += 1; await physics_frame
	printerr("live ", g.m.live(), " after ", t)
	var p: Runner = g.runners[6]; var q: Runner = g.runners[2]; var s: float = g.m.att[0]
	var sheet := Image.create(5 * 384, 5 * 270, false, Image.FORMAT_RGB8); var n := 0
	for o: Runner in g.runners: if not o.out and o != p and o != q: o.pos = Vector2(-18.0 * s, o.idx * 1.5 - 7.0)
	p.pos = Vector2(15.0 * s, 4.0); p.vel = Vector2(1.5 * s, 0); q.pos = p.pos - Vector2(1.0, 0.4); p.face = [0.0, PI, PI / 2, 0.6, 2.6, -PI / 2][way]
	g.free_ball(null); g.bpos = Vector3(14.0 * s, 0.073, -8.0); g.last_team = 0
	await physics_frame; await process_frame
	g.m.r.hurt_chance = 99.0; p.knock(g, true, Vector2(4.5, 1.4), g.n("hit_down_time"), Runner.Fell.BIG)
	for k in 30: if g.m.hurt_who < 0: g.m.may_hurt(g, p, 8.0 if soft else 12.0, q.idx)
	for e: Dictionary in g.events.duplicate(): if e.type == "hurt_seen": main._react(e.type, e.power, e.who)
	printerr("hurt ", g.m.hurt_who, "  way ", way)
	var before := []; var held := []; var was := -1.0
	for k in 460 if not tape else 1100:
		if g.m.live(): g.bpos = Vector3(14.0 * s, 0.073, -8.0); g.bvel = Vector3.ZERO; for o: Runner in g.runners: o.lost_t = 1.0
		if main._replay < 0.0: before = main.loose.where()
		await physics_frame; await process_frame
		if tape and was >= 0.0 and main._replay < 0.0:
			var now: Array = main.loose.where(); var off := 0.0
			for m in now.size(): off = maxf(off, (now[m][1].origin as Vector3).distance_to(held[m][1].origin))
			printerr("ok    after the replay the gear lies where it was" if off < 0.3 and now.size() == 2 else "FAIL  the gear moved", "  %.2f m, %d things" % [off, now.size()]); break
		if main._replay >= 0.0 and was < 0.0: held = before
		was = main._replay
		if tape and main._replay < 0.0: continue
		if k % ((6 if n < 15 else 16) if not tape else 9) == 0 and n < 25:
			if not tape:
				var at := Vector3(p.pos.x, 0.35, p.pos.y); main.set_process(false); main.cam.fov = 60.0; main.cam.look_at_from_position(at + Vector3(1.2 * s, 2.4, -4.4), at + Vector3(1.4 * s, 0.4, 0.4))
			await RenderingServer.frame_post_draw
			var i := root.get_texture().get_image(); i.convert(Image.FORMAT_RGB8); i.resize(480, 270, Image.INTERPOLATE_LANCZOS); i = i.get_region(Rect2i(48, 0, 384, 270))
			sheet.blit_rect(i, Rect2i(0, 0, 384, 270), Vector2i(n % 5 * 384, n / 5 * 270)); n += 1; main.set_process(true)
		if n >= 25 and not tape: break
	printerr(n, " pictures, why ", g.m.why); sheet.save_png("res://shots/hurt_film_%d%s.png" % [way, "_replay" if tape else ""]); quit()
