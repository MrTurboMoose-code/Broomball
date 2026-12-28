extends SceneTree
## You have the ball in their end and look for somebody at the back: is a defender in your picture, and can you reach them (playtest, R35)? With the real camera.
## godot --headless --fixed-fps 60 --path . -s tests/deep_view.gd -- --no-settings      In a window: tests/g.sh deep_view.gd  -> shots/deep_view.png
const SPOTS := [[20.0, 8.5], [23.0, -8.0], [17.0, 6.0], [25.5, 9.0], [21.0, 0.5]]
var main: Node3D
var bad := 0
var pics: Array[Image] = []
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func _go() -> void:
	for k in 5: await process_frame
	var me := SimInput.new(); main.save_settings = false; main.opt.scenes = false; main.opt.replay = false; main.opt.auto = false; main.scripted = func(_g: Sim) -> SimInput: return me
	var rules: Dictionary = main.rules.duplicate(); rules.injuries = false; rules.penalties = false; rules.hit_others = false; seed(3)
	var some := 0; var open := 0; var all := 0; var goal := 0; var deep := [0.0, 0.0]
	for n in SPOTS.size() * 2:      # twice, with other luck: once was too few to say anything (R44)
		main.begin(rules, main.teams[1], main.teams[2], [0], "medium", 8 + n)
		var g: Sim = main.sim; var a: float = g.m.att[0]; var spot := Vector2(SPOTS[n % SPOTS.size()][0] * a, SPOTS[n % SPOTS.size()][1] * a)
		while not g.m.live() or main.scene: await physics_frame
		for k in 5:
			g.runners[k].pos = Vector2([12.0, 15.0, 14.0, 2.0, 1.5][k] * a, [0.0, -6.0, 6.0, -5.0, 5.0][k] * a); g.runners[5 + k].pos = Vector2([17.0, 13.0, 13.0, 22.0, 22.0][k] * a, [1.0, 5.0, -5.0, 3.0, -3.0][k] * a)
		g.m._zone = signf(a); var p: Runner = g.runners[2]; p.pos = spot; g.set_ctrl(0, 2)
		for s: String in ["poke", "hit", "press", "fore", "dive"]: main.brain.skill[1][s] = 0.0      # they mark, but leave you to look round
		for k in 260:
			if not g.m.live(): break
			if p.pos.distance_to(spot) > 0.3: p.pos = p.pos.move_toward(spot, 0.1)
			if g.carrier != 2: g.free_ball(null); g.bpos = Vector3(p.pos.x + 0.5 * a, 0.073, p.pos.y); g.bvel = Vector3.ZERO
			if g.ctrl0 != 2: g.set_ctrl(0, 2)
			me.aim = Vector2(-a, -signf(p.pos.y)).normalized(); me.shield = true
			await physics_frame
			if k > 150 and k % 5 == 0:
				all += 1; var here := false; var free := false; var xs := []
				for q: Runner in g.runners:
					if q.team == 0 and q.idx != 2 and not q.out and main.brain._as[q.idx] in [3, 4]:
						xs.append(q.pos.x * a); var seen: bool = main.cam.is_position_in_frustum(Vector3(q.pos.x, 0.9, q.pos.y))
						here = here or seen; free = free or seen and main.brain._pass_room(g, p, g.ball2(), q.pos) > 0.2
				some += int(here); open += int(free); goal += int(main.cam.is_position_in_frustum(Vector3(27.0 * a, 0.6, 0.0)))
				if xs.size() == 2: deep[0] += maxf(xs[0], xs[1]); deep[1] += minf(xs[0], xs[1])
			if DisplayServer.get_name() != "headless" and n < SPOTS.size() and k in [160, 250]:
				await RenderingServer.frame_post_draw; var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(800, 450, Image.INTERPOLATE_LANCZOS); pics.append(im)
	print("      defence at %.1f and %.1f m" % [deep[0] / all, deep[1] / all])
	check("a defender is in the picture while you look round", some > all * 0.6, "%d%%" % (100 * some / all)); check("  and a pass would get there", open > all * 0.2, "%d%%" % (100 * open / all)); check("  and you still see their net", goal > all * 0.9, "%d%%" % (100 * goal / all))
	if pics.size() > 0:
		var sheet := Image.create(1600, 450 * SPOTS.size(), false, Image.FORMAT_RGB8)
		for n in pics.size(): sheet.blit_rect(pics[n], Rect2i(0, 0, 800, 450), Vector2i(n % 2 * 800, n / 2 * 450))
		sheet.save_png("res://shots/deep_view.png")
	print("DEEP VIEW: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
