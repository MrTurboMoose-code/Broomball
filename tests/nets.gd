extends SceneTree
## The netting: bulges where the ball hits it, settles again, and the ball never pokes through. With a window: a film strip (tests/g.sh nets.gd), shots/nets.png
## godot --headless --fixed-fps 60 --path . -s tests/nets.gd -- --no-settings
var main: Node3D
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
## Thousands of balls at the net from everywhere: they only ever get in or out through the front.
func _through() -> bool:
	var rng := RandomNumberGenerator.new(); rng.seed = 3; var through := 0; var in_it := 0; var out_of := 0; var r := 0.073
	var g := Sim.new(Sim.load_balance()); g.runners = []; g.goalies = []; g.dead_t = 1.0
	var inside := func(p: Vector3) -> bool: return absf(p.x) - 27.0 > 0.0 and absf(p.x) - 27.0 < Rink.net_depth(p.y) and absf(p.z) < 1.082 and p.y < 1.532
	for n in 6000:
		var s := 1.0 if n % 2 == 0 else -1.0
		g.bpos = Vector3(s * rng.randf_range(25.0, 29.4), rng.randf_range(0.1, 2.4), rng.randf_range(-2.2, 2.2))
		if n % 3 == 0: g.bpos = Vector3(s * rng.randf_range(27.1, 27.4), rng.randf_range(0.1, 1.3), rng.randf_range(-0.9, 0.9))
		var lx := absf(g.bpos.x) - 27.0; var near := absf(lx - Rink.net_depth(g.bpos.y)) < r * 1.5 or absf(absf(g.bpos.z) - 1.082) < r * 1.5 or absf(g.bpos.y - 1.532) < r * 1.5
		if near and lx > -0.1 and lx < 1.2: continue                                # would start in the string itself
		var aim := Vector3(s * rng.randf_range(27.0, 28.0), rng.randf_range(0.1, 1.5), rng.randf_range(-1.0, 1.0)); g.bvel = (aim - g.bpos).normalized() * rng.randf_range(3.0, 32.0)
		var was: bool = inside.call(g.bpos)
		for k in 160:
			var from := g.bpos; g.dead_t = 1.0; g._step_ball(Sim.DT / Sim.SUB)
			var now: bool = inside.call(g.bpos)
			if now != was:
				if minf(absf(from.x), absf(g.bpos.x)) - 27.0 > 0.15:
					through += 1
					if through < 6: print("   through: ", from, " to ", g.bpos)
				elif now: in_it += 1
				else: out_of += 1
			was = now
	print("%s  the ball never goes through the netting  %d times in, %d out, %d through" % ["ok  " if through == 0 else "FAIL", in_it, out_of, through]); return through == 0 and in_it > 1000
func _go() -> void:
	if DisplayServer.get_name() == "headless": quit(int(not _through())); return
	for k in 90: await physics_frame
	main.menu.close(); main.hud.visible = false
	main.begin(main.rules.duplicate(), main.teams[5], main.teams[6], [0], "medium", 11)
	var g: Sim = main.sim
	while not g.m.live(): await physics_frame
	var sheet := Image.create(1920, 1440, false, Image.FORMAT_RGB8); var n := 0
	for shot: Array in [[Vector3(26.4, 0.5, 0.1), Vector3(22, 3.4, 1.5)], [Vector3(26.4, 0.4, -0.2), Vector3(17, 1.0, -9.0)]]:
		g.dead_t = 9.0; g.free_ball(null); g.bpos = shot[0]; g.bvel = shot[1]
		for t in 34:
			await physics_frame; await process_frame
			if t in [2, 4, 6, 9, 14, 30]:
				main.set_process(false); main.cam.fov = 42; main.cam.look_at_from_position(Vector3(25.2, 1.9, 3.4), Vector3(27.5, 0.7, 0.0))
				if DisplayServer.get_name() != "headless":
					await RenderingServer.frame_post_draw; var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(640, 360); sheet.blit_rect(im, Rect2i(0, 0, 640, 360), Vector2i(n % 3 * 640, n / 3 * 360))
				n += 1; main.set_process(true)
	sheet.save_png("res://shots/nets.png"); quit()
