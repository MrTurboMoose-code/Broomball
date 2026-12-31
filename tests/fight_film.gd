extends SceneTree
## A fight in the real rink, picture by picture: tests/g.sh fight_film.gd ko=0|1|2|3 [half=2]. half=2: attacking the other way, where the camera once went to the wrong end. Saves shots/fight_film_<ko>_<half>.png
## Without a window it checks that the camera keeps both of them in the picture, from squaring up to the whistle: tests/h.sh fight_film.gd half=2 (with X="--fixed-fps 60")
var main: Node3D
var bad := 0
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func _go() -> void:
	var ko := 0; var stance := 0; var half := 1; var spot := Vector2(9, 3)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("ko="): ko = int(a.get_slice("=", 1))
		if a.begins_with("half="): half = int(a.get_slice("=", 1))
		if a == "stance": stance = 1          # as bent over as they were
		if a == "boards": spot = Vector2(-16, 11.6)
	var pics := DisplayServer.get_name() != "headless"
	for k in 5: await process_frame
	main.save_settings = false; main.opt.replay = false; main.opt.scenes = false
	main.begin(main.rules.duplicate(), main.teams[0], main.teams[2], [0], "medium", 12); main.menu.close()
	var g: Sim = main.sim
	if half == 2: g.m.att = [-g.m.att[0], -g.m.att[1]] as Array[float]; g.m._sides(g); g.m._setup_draw(g, Vector2.ZERO); main._look_from()
	var punch := [false]; var beat := [0]
	main.scripted = func(_g: Sim) -> SimInput: var i := SimInput.new(); beat[0] += 1; i.wrist = punch[0] and beat[0] % 11 == 0; return i
	while not g.m.live() or g.m.let_go < 1.0: await physics_frame
	g.ctrl0 = 1; g.free_ball(null); g.runners[1].pos = spot; g.runners[6].pos = spot + Vector2(1, 0.3); g.bpos = Vector3(-10, 0.07, 0); g.m._anger(g, g.runners[1], 1.0)
	await physics_frame; await physics_frame
	print("camera looks ", main.flip, ", fight on: ", g.m.fight.on); if main.flip != (-1.0 if half == 2 else 1.0): bad += 1; print("FAIL  not the way this was meant to look")
	punch[0] = true
	var sheet := Image.create(1920, 850, false, Image.FORMAT_RGB8); var n := 0; var shot := 0; var out := 0; var far := 0.0; var worst := 0
	var rate := 7 if pics else 1; var set_ko := false; var lying := 0; var blocked := 0
	for k in 60 * 24:
		await physics_frame
		if not g.m.fight.on and g.m.phase != Match.Ph.STOP: break
		if g.m.fight.on and g.m.fight.t > 4.0 and g.m.fight.ko < 0: g.m.fight.sides[1].left = minf(g.m.fight.sides[1].left, 0.02)
		if g.m.fight.ko >= 0 and not set_ko:
			g.m.fight.ko = ko; set_ko = true
			if stance == 0: main.actors[g.m.fight.b].fig.start_over()
			else: main.actors[g.m.fight.b].fig.limp = null; main.actors[g.m.fight.b].fig._fall = 0.0
		await process_frame
		if not g.m.fight.on and g.m.phase != Match.Ph.STOP: break
		if k > 75:
			for idx: int in [g.m.fight.a, g.m.fight.b]:
				var at: Vector3 = main.actors[idx].fig.global_position + Vector3(0, 0.8, 0)
				var p: Vector3 = main.cam.global_transform.affine_inverse() * at; var tall := -p.z * tan(deg_to_rad(main.cam.fov) * 0.5)      # a screen of 16 by 9
				if p.z > -0.5 or absf(p.y) > tall or absf(p.x) > tall * 16.0 / 9.0: out += 1
				far = maxf(far, main.cam.global_position.distance_to(at))
			for q: Runner in g.runners:
				if q.out or q.idx in [g.m.fight.a, g.m.fight.b]: continue
				var to := q.pos - Vector2(main.cam.global_position.x, main.cam.global_position.z); var mid := g.m.fight.mid - Vector2(main.cam.global_position.x, main.cam.global_position.z)
				if g.m.fight.on and g.m.fight.t > 2.0 and to.length() < mid.length() - 1.0 and absf(mid.angle_to(to)) < 0.3: blocked += 1
			lying += int(g.runners[g.m.fight.b].st == Sim.St.DOWN); worst += 2
		if pics and n < 25 and (k > 20 and k < 60 and k % 16 == 0 or g.m.fight.ko < 0 and g.m.fight.on and k >= 60 and k < 130 and k % 6 == 0 or set_ko and shot % 14 == 0):
			await RenderingServer.frame_post_draw
			var i := root.get_texture().get_image(); i.convert(Image.FORMAT_RGB8); i.resize(960, 540, Image.INTERPOLATE_LANCZOS); i = i.get_region(Rect2i(0, 200, 768, 340) if set_ko else Rect2i(96, 0, 768, 340)); i.resize(384, 170)
			sheet.blit_rect(i, Rect2i(0, 0, 384, 170), Vector2i(n % 5 * 384, n / 5 * 170)); n += 1
		if set_ko: shot += 1
	if pics: sheet.save_png("res://shots/fight_film_%d_%d.png" % [ko, half])
	for c: Array in [["the camera is with them the whole time", out == 0 and far < 9.0, "%d of %d out of the picture, furthest %.1f m" % [out, worst, far]], ["nobody stands in front of it", blocked < 20, "%d ticks" % blocked], ["the loser is down for long enough to see it", lying > 60 * 4, "%.1f seconds" % (lying / 60.0)]]:
		print("%s  %s  %s" % ["ok  " if c[1] else "FAIL", c[0], c[2]]); bad += int(not c[1])
	print("FIGHT FILM: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
