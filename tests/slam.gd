extends SceneTree
## People hit into the boards from every side, all round the rink, then lying there and getting up: does any part of them go through, and does anything jump?
## godot --headless --fixed-fps 60 --path . -s tests/slam.gd
const PARTS := {"head": 0.10, "spine_03": 0.13, "pelvis": 0.12, "upperarm_l": 0.06, "upperarm_r": 0.06, "lowerarm_l": 0.04, "lowerarm_r": 0.04, "hand_l": 0.04, "hand_r": 0.04, "calf_l": 0.05, "calf_r": 0.05, "foot_l": 0.05, "foot_r": 0.05}
var bad := 0
func _initialize() -> void: _go.call_deferred()
func check(what: String, ok: bool, more := "") -> void:
	print("ok    " if ok else "FAIL  ", what, "  ", more); bad += int(not ok)


func _go() -> void:
	await process_frame
	var bump := -9.0; var worst := -9.0; var worst_at := ""; var jump := 0.0; var jump_at := ""; var hits := 0; var hard := 0; var first := 0; var touch := 0; var broom := -9.0; var broom_at := ""
	for n in 72:
		seed(n + 1 + int(OS.get_environment("SEED")) * 100)          # which way they fall is picked at random
		var g := Sim.new(Sim.load_balance(), n + 1); g.bpos = Vector3(0, 0.073, 0)
		var p: Runner = g.runners[0]; var left := n % 5 == 0
		var spot: Vector2 = [Vector2(4, -11.6), Vector2(-16, 11.7), Vector2(27.4, -9.6), Vector2(-29.1, 4.5), Vector2(28.9, 5.5), Vector2(-26.4, -10.0)][n % 6]
		var nrm := Rink.edge_normal(spot); spot -= nrm * (Rink.edge(spot) + [0.36, 0.8, 1.4][n % 3])
		p.pos = spot; p.face = nrm.angle() + n * 0.7; p.hand = -1.0 if left else 1.0; p.side = 0.6 * p.hand
		var h := Runner.new(); h.idx = 1; h.team = 1; h.att = -1.0; var dir := nrm.rotated(((n / 6) % 5 - 2) * 0.35); h.pos = spot - dir * 1.0; h.face = dir.angle(); g.runners.append(h)
		var a := Actor.new(Color.BLUE, Color.WHITE, 8); a.fig.person = {"name": "A B", "number": 8, "shoots": "L" if left else "R", "height": 168 + n % 4 * 9, "weight": 70 + n % 3 * 18, "body": "f" if n % 4 == 1 else "m"}; a.fig.called = "A B"; a.fig.team_short = "THR"; root.add_child(a)
		var was := {}; var thrown := false; var banged := false
		for k in range(-25, 170):
			if k < 0: p.pos = spot; p.vel = Vector2.ZERO; h.pos = spot - dir * 1.0; h.vel = Vector2.ZERO
			if k == 0: h.vel = dir * 6.6; h.hit_dir = dir; h.hit_t = 0.3
			a.remember(p); g.step(SimInput.new())
			for e: Dictionary in g.events:
				if e.type == "boards_hit" and e.who == 0: banged = true
			if p.st == Sim.St.THROWN: thrown = true
			a.tick(g, p, Sim.DT); a.show_runner(g, p, g.bpos, 1.0, Sim.DT)
			if k < 0: continue
			var f := a.fig; var flip := f.transform; var near := -9.0
			for b: String in PARTS:
				var at: Vector3 = flip * (f._now[f._id[b]] as Transform3D).origin
				var e := Rink.edge(Vector2(at.x, at.z)) + float(PARTS[b]); near = maxf(near, e)
				if p.flung(): bump = maxf(bump, e)
				elif e > worst: worst = e; worst_at = "%s, hit %d frame %d st %d" % [b, n, k, p.st]
				if was.has(b) and k > 0:
					var go := f._shift.distance_to(was.get("shift", f._shift))
					if b == "pelvis" and go > jump: jump = go; jump_at = "%s, hit %d frame %d st %d" % [b, n, k, p.st]
				was[b] = at
			was.shift = f._shift
			var t: Vector3 = flip * f._head.transform.origin; var be := Rink.edge(Vector2(t.x, t.z))
			if be > broom: broom = be; broom_at = "hit %d frame %d st %d" % [n, k, p.st]
			if p.st == Sim.St.PINNED and near > -0.12: touch += 1; was.touched = Vector3.ZERO
		hits += int(thrown); hard += int(banged); first += int(was.has("touched"))
		a.queue_free()
		if n % 12 == 0: await process_frame
	check("most of them fly into the boards", hits >= 50, "%d of 72 thrown, %d banged into them" % [hits, hard])
	check("everybody who's thrown really touches them", first >= hits - 5, "%d" % first)
	check("no part of anybody goes into the boards", worst < 0.02, "furthest %.1f cm, %s" % [worst * 100, worst_at])
	check("and as they bang into them it's a glove or an elbow at most, for a moment", bump < 0.12, "%.1f cm" % (bump * 100))
	check("nor does the broom", broom < 0.05, "%.1f cm, %s" % [broom * 100, broom_at])
	check("the boards never move anybody in a jump", jump < 0.12, "%.1f cm in a frame, %s" % [jump * 100, jump_at])
	print("SLAM: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
