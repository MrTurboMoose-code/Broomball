extends SceneTree
## The referee: is the ball in the hand at a face-off, and do the feet stop when they do? Pictures with a window: tests/g.sh ref.gd -- --no-settings
var main: Node3D
var fails := 0
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func check(what: String, ok: bool, info := "") -> void:
	fails += int(not ok); print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, info])
func snap(nm: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("res://shots/r_%s.png" % nm)
func near(who: int, from: Vector3, up := 1.1) -> void:
	var p: Vector3 = main.officials.people[who].fig.position; main.set_process(false)
	main.cam.fov = 42; main.cam.look_at_from_position(p + from, p + Vector3(0, up, 0)); await process_frame
func _go() -> void:
	main.save_settings = false; seed(4)
	for k in 5: await process_frame
	main.begin(main.rules.duplicate(), main.teams[0], main.teams[2], [0], "medium", 12); main.brain.everyone = true
	main.scripted = func(g: Sim) -> SimInput: return main.brain.out[g.ctrl0].copy() if main.brain.out.size() > g.ctrl0 and g.ctrl0 >= 0 else SimInput.new()
	var g: Sim = main.sim; var o: Officials = main.officials; var worst := 0.0; var n := 0; var draws := 0; var stuck := 0; var seen := 0; var gap := 0.0; var idle := 0
	var was: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]; var in_draw := 0; var jump := 0.0; var ball_was := Vector3.ZERO; var headless := DisplayServer.get_name() == "headless"
	for t in (5400 if headless else 100):
		await physics_frame
		if g.m.phase == Match.Ph.OVER: break
		if main._replay >= 0.0: continue
		if g.m.phase == Match.Ph.DRAW:
			in_draw += 1
			if in_draw == 1: draws += 1
			if in_draw > 40 and o._dropper >= 0:
				gap = main.ball.position.distance_to(o.people[o._dropper].fig.palm()); worst = maxf(worst, gap); n += 1
			if in_draw == 45 and draws == 1 and not headless:
				await snap("draw"); await near(o._dropper, Vector3(1.9, 1.5, -0.5 * main.flip)); await snap("draw_near"); await near(o._dropper, Vector3(-1.4, 2.0, -0.9 * main.flip), 1.2); await snap("draw_side"); main.set_process(true)
		else:
			if in_draw > 0 and ball_was != Vector3.ZERO: jump = maxf(jump, main.ball.position.distance_to(ball_was))
			in_draw = 0
		if g.m.phase == Match.Ph.PLAY and o._let_go > 0.7 and o._dropper >= 0: idle += 1
		ball_was = main.ball.position
		for k in 2:
			var at: Vector3 = o.people[k].fig.position
			var went := at.distance_to(was[k]) * 60.0
			if o._vel[k].length() > 0.8 and went < o._vel[k].length() * 0.4 and went < 4.0 and headless: stuck += 1
			was[k] = at; seen += 1
	if headless:
		check("the ball is in the ref's hand at every face-off", n > 0 and worst < 0.13, "%d face-offs, furthest from the palm %.2f m" % [draws, worst])
		check("it doesn't jump when it's let go", jump < 0.30, "%.2f m" % jump)
		check("back to work after dropping it", idle < 5, "%d frames" % idle)
		check("legs never run on the spot", stuck < seen * 0.002, "%d of %d frames" % [stuck, seen])
	print("REF: ", "ALL PASSED" if fails == 0 else "%d FAILED" % fails); quit(int(fails > 0))
