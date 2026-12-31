extends SceneTree
## Does any bit of the ball, as big as it's drawn, stick out through the netting as it's drawn, bulge and all? (playtest, R42)
## godot --headless --fixed-fps 60 --path . -s tests/net_poke.gd -- --no-settings [shots=60] [seed=1]
const BIG := 0.0876                     # how big it's drawn
var main: Node3D
var bad := 0
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
## The same as netting.gdshader.
func bulge(n: Netting, p: Vector3, up: float) -> Vector3:
	var m := n._mat; var at: Vector3 = m.get_shader_parameter(&"at"); var push: Vector3 = m.get_shader_parameter(&"push"); var tight := float(Netting.num.tight)
	var wall := smoothstep(0.0, 0.28, p.x) * smoothstep(0.0, 0.22, p.y) * smoothstep(0.0, 0.25, 1.53 - p.y) * smoothstep(0.0, 0.25, Vector2(1.0 - 0.163 * p.y - p.x, 1.082 - absf(p.z)).length())
	var roof := smoothstep(0.0, 0.16, p.x) * smoothstep(0.0, 0.16, 0.75 - p.x) * smoothstep(0.0, 0.20, 1.0 - absf(p.z))
	var d := p.distance_squared_to(at)
	return p + push * (roof if up > 0.6 else wall) * (0.72 * exp(-d * tight) + 0.28 * exp(-d * tight * 0.18))
func _go() -> void:
	var shots := 60; var sd := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="): shots = int(a.substr(6))
		if a.begins_with("seed="): sd = int(a.substr(5))
	for k in 5: await process_frame
	main.save_settings = false; main.opt.replay = false; main.opt.scenes = false; seed(sd)
	main.begin(main.rules.duplicate(), main.teams[1], main.teams[2], [], "medium", sd); main.mode = "demo"; main.menu.close()
	var g: Sim = main.sim; var rng := RandomNumberGenerator.new(); rng.seed = sd; var worst := 0.0; var at := ""; var poked := 0; var hits := 0; var frames := 0
	for n in shots:
		var s := 1.0 if n % 2 == 0 else -1.0; var net: Netting = main.arena._nets[int(s > 0.0)]
		var mi: MeshInstance3D = null
		for c: Node in net.get_children(): if c is MeshInstance3D and c.material_override == net._mat: mi = c
		var arr := mi.mesh.surface_get_arrays(0); var pts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]; var tris: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var from := Vector3(s * 26.6, rng.randf_range(0.1, 1.2), rng.randf_range(-0.8, 0.8)); var to := Vector3(s * 27.9, rng.randf_range(0.1, 1.5), rng.randf_range(-1.2, 1.2))
		if n % 3 == 2: from = Vector3(s * rng.randf_range(27.2, 29.2), rng.randf_range(0.1, 1.9), (1.0 if rng.randf() > 0.5 else -1.0) * rng.randf_range(1.5, 2.2)); to = Vector3(s * 27.5, rng.randf_range(0.2, 1.2), 0.0)      # and from outside
		for r: Runner in g.runners: r.pos = Vector2(0, r.idx - 6.0); r.vel = Vector2.ZERO
		for k in 2: g.goalies[k].pos = Vector2(g.goalies[k].side * 20.0, 9.0)
		g.free_ball(null); g.dead_t = 9.0; g.bpos = from; g.bvel = (to - from).normalized() * rng.randf_range(4.0, 28.0); main._ball_was = from; var once := false
		for t in 50:
			g.dead_t = 9.0; g.m.phase = Match.Ph.STOP; for k in 2: g.goalies[k].pos = Vector2(g.goalies[k].side * 20.0, 9.0)
			await process_frame; frames += 1
			var c := net.to_local(main.ball.position); if c.x < -0.3 or c.x > 1.6: continue
			var near := 9.0
			for k in range(0, tris.size(), 3):
				if absf(pts[tris[k]].x - c.x) > 0.5 or absf(pts[tris[k]].y - c.y) > 0.5 or absf(pts[tris[k]].z - c.z) > 0.5: continue
				var a := bulge(net, mi.transform * pts[tris[k]], absf(nrm[tris[k]].y)); var b := bulge(net, mi.transform * pts[tris[k + 1]], absf(nrm[tris[k + 1]].y)); var d := bulge(net, mi.transform * pts[tris[k + 2]], absf(nrm[tris[k + 2]].y))
				var up := (b - a).cross(d - a).normalized(); var off := (c - a).dot(up); var on := c - up * off
				if absf(off) < near:
					if Geometry3D.ray_intersects_triangle(on + up * 0.5, -up, a, b, d) != null: near = absf(off)
					else: near = minf(near, minf(c.distance_to(Geometry3D.get_closest_point_to_segment(c, a, b)), minf(c.distance_to(Geometry3D.get_closest_point_to_segment(c, b, d)), c.distance_to(Geometry3D.get_closest_point_to_segment(c, a, d)))))
			if near < BIG + 0.02 and not once: hits += 1; once = true
			if BIG - near > 0.012: poked += 1; if "say" in OS.get_cmdline_user_args(): print("   %.1f cm shot %d frame %d ball %s game %s push %s swing %.2f" % [(BIG - near) * 100, n, t, c.snappedf(0.01), net.to_local(g.bpos).snappedf(0.01), net._push.snappedf(0.01), net.swing()])
			if BIG - near > worst: worst = BIG - near; at = "shot %d frame %d, ball %s, push %s swing %.2f" % [n, t, c.snappedf(0.01), net._push.snappedf(0.01), net.swing()]
	check("they do reach the netting", hits > shots / 2, "%d of %d" % [hits, shots])
	check("no bit of the ball sticks through it", worst < 0.02, "%.1f cm at worst, %d of %d pictures; %s" % [worst * 100, poked, frames, at])
	print("NET POKE: ", "ALL PASSED" if bad == 0 else "FAILED"); quit(int(bad > 0))
