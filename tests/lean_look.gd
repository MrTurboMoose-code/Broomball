extends SceneTree
## How far somebody leans over and how smoothly the loose arm goes, running with and without the ball (playtest, R48: "too hunched over", "glitching arm"). Pictures from the side and the front: R=1280x720 tests/g.sh lean_look.gd
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	await process_frame; var fl := Node3D.new(); root.add_child(fl)
	var pic := DisplayServer.get_name() != "headless"; var c := Camera3D.new(); root.add_child(c); c.fov = 26
	if pic:
		var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(0.45, 0.52, 0.62); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(0.85, 0.9, 1); e.environment.ambient_light_energy = 0.6; root.add_child(e)
		var s := DirectionalLight3D.new(); s.rotation_degrees = Vector3(-60, 30, 0); s.shadow_enabled = true; root.add_child(s)
		Shapes.add(fl, Shapes.box(Vector3(90, 0.02, 25.0)), Shapes.mat(Color(0.75, 0.8, 0.86), 0.4), Vector3(0, -0.01, 0))
	var o := {"lead": "0", "height": "180", "only": ""}
	for q in OS.get_cmdline_user_args(): if q.get_slice("=", 0) in o: o[q.get_slice("=", 0)] = q.get_slice("=", 1)
	for what: Array in [["sprint, ball", 1.0, true, true], ["run, ball", 1.0, false, true], ["walk, ball", 0.35, false, true], ["sprint, no ball", 1.0, true, false], ["run, no ball", 1.0, false, false]]:
		if o.only != "" and not (what[0] as String).begins_with(o.only): continue
		var bal := Sim.load_balance()
		if float(o.lead) > 0.0: bal.tap_lead_sprint = float(o.lead)
		var g := Sim.new(bal, 3); g.goalies.clear(); var p: Runner = g.runners[0]; p.pos = Vector2(-24, 0); p.face = 0.0; p.vel = Vector2(3, 0)
		g.bpos = Vector3(-23.2, 0.073, 0.4) if what[3] else Vector3(-20, 0.073, 11)
		if what[3]: p._gain(g, "broom")
		var a := Actor.new(Color("1f5fbf"), Color.WHITE, 8); a.fig.person = {"name": "A B", "number": 8, "shoots": "R", "height": int(o.height), "weight": 84, "body": "m"}; a.fig.called = "A B"; a.fig.team_short = "THR"; root.add_child(a)
		var ball := Shapes.add(fl, Shapes.ball(0.09), Shapes.mat(Color(1, 0.35, 0.05), 0.4)); var lean := []; var gaps := []; var was := {}; var v := {}; var jerk := {"elbow": [], "hand": []}; var hand_x := []; var ey := []
		for n in 230:
			var i := SimInput.new(); i.move = Vector2(what[1], 0); i.sprint = what[2]; i.side = p.hand
			if not what[3]: g.bpos = Vector3(-20, 0.073, 11)
			a.remember(p); g.step(i); a.tick(g, p, Sim.DT); a.show_runner(g, p, g.bpos, 1.0, Sim.DT); ball.position = g.bpos
			var f := a.fig; var hip: Vector3 = f._now[f._id["pelvis"]].origin; var neck: Vector3 = f._now[f._id["neck_01"]].origin
			if n < 90: continue
			lean.append(rad_to_deg(atan2(neck.x - hip.x, neck.y - hip.y)))
			if p.has_ball: gaps.append(f.touch_gap)
			for k: String in ["elbow", "hand"]:
				var at: Vector3 = f._now[f._id["lowerarm_l" if k == "elbow" else "hand_l"]].origin - f._now[f._id["upperarm_l"]].origin
				if was.has(k):
					var vv: Vector3 = (at - was[k]) * 60.0
					if v.has(k): jerk[k].append((vv - v[k]).length())
					if v.has(k) and k == "elbow" and "trace" in OS.get_cmdline_user_args(): print("TR %s %d jump %.2f elbow %s hand %s pole %s on %.2f way %d phase %.2f aside %s" % [what[0], n, (vv - v[k]).length(), at, f._now[f._id["hand_l"]].origin - f._now[f._id["upperarm_l"]].origin, f._pole[0], f._on[0], f._way, fposmod(f._phase, 1.0), f._aside[0]])
					v[k] = vv
				was[k] = at
				if k == "hand": hand_x.append(at.x)
				else: ey.append(at)
			if pic and n in [150, 158, 166]:
				for side in 2:
					c.look_at_from_position(Vector3(p.pos.x, 0, p.pos.y) + (Vector3(0.4, 1.0, 5.5) if side == 0 else Vector3(5.5, 1.2, 0.3)), Vector3(p.pos.x + 0.4, 0.85, p.pos.y)); c.make_current(); await process_frame; await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png("res://shots/ll_%s_%d_%d.png" % [(what[0] as String).replace(", ", "_").replace(" ", "_"), n, side])
		var line := "%-16s %.1f m/s  leans %.0f degrees (%.0f to %.0f)" % [what[0], p.vel.length(), lean.reduce(func(x: float, y: float) -> float: return x + y) / lean.size(), lean.min(), lean.max()]
		gaps.sort()
		if gaps.size() > 0: line += "  gap %.0f, %.0f, %.0f cm" % [gaps[0] * 100, gaps[gaps.size() / 2] * 100, gaps[-1] * 100]
		for k: String in ["elbow", "hand"]: var j: Array = jerk[k]; j.sort(); line += "   %s changes speed by %.2f m/s in a frame as a rule, %.2f at most" % [k, j[j.size() / 2], j[-1]]
		print(line, "   hand from %.2f to %.2f m ahead of the shoulder, elbow out %.2f to %.2f" % [hand_x.min(), hand_x.max(), ey.map(func(q: Vector3) -> float: return q.z).min(), ey.map(func(q: Vector3) -> float: return q.z).max()])
		a.queue_free(); ball.queue_free()
	quit()
