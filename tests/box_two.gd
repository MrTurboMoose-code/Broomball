extends SceneTree
## Two from one team in the penalty box: does anybody go through anybody, sitting, coming in or going out? (playtest, R37)
## godot --headless --fixed-fps 60 --path . -s tests/box_two.gd -- --no-settings [order=0|1|2|3]      R=480x300 X="--fixed-fps 60" tests/g.sh box_two.gd order=0  -> shots/box_two.png
## order: who goes in and out when. 0 the first one leaves first, 1 the second one first, 2 one comes in while the other is on the way out, 3 one sits near the door already
var main: Node3D
var bad := 0
var pics: Array[Image] = []
const LIMBS := [["pelvis", "spine_03", 0.13], ["spine_03", "head", 0.09], ["thigh_l", "calf_l", 0.07], ["thigh_r", "calf_r", 0.07], ["calf_l", "foot_l", 0.05], ["calf_r", "foot_r", 0.05], ["upperarm_l", "lowerarm_l", 0.04], ["upperarm_r", "lowerarm_r", 0.04], ["lowerarm_l", "hand_l", 0.035], ["lowerarm_r", "hand_r", 0.035]]
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func at(f: Figure, b: String) -> Vector3: return f.global_transform * f._now[f._id[b]].origin
## How deep one is in the other (m), and which parts.
func deep(a: Figure, b: Figure) -> Array:
	var worst := -9.0; var what := ""
	for x: Array in LIMBS:
		for y: Array in LIMBS:
			var p := Geometry3D.get_closest_points_between_segments(at(a, x[0]), at(a, x[1]), at(b, y[0]), at(b, y[1]))
			var d: float = x[2] + y[2] - p[0].distance_to(p[1])
			if d > worst: worst = d; what = "%s in %s" % [x[0], y[0]]
	return [worst, what]
func _go() -> void:
	for k in 5: await process_frame
	var order := 0; var show := DisplayServer.get_name() != "headless"
	for a in OS.get_cmdline_user_args(): if a.begins_with("order="): order = int(a.substr(6))
	main.save_settings = false; main.opt.scenes = false; main.opt.replay = false; main.scripted = func(_g: Sim) -> SimInput: return SimInput.new()
	var r: Dictionary = main.rules.duplicate(); r.injuries = false; r.penalty_shots = false; r.fights = false
	for team in 2:
		seed(3); main.begin(r, main.teams[1], main.teams[2], [0], "medium", 8); var g: Sim = main.sim; var side := -1.0 if team == 0 else 1.0
		while not g.m.live(): await physics_frame
		var who := [team * 5 + 2, team * 5 + 4]; var box: Array = main.benches._box[team]; var worst := -9.0; var part := ""; var through := 0; var limb := ""; var seen := {}; var fast := 0.0; var was := [Vector3.ZERO, Vector3.ZERO]
		g.m.clock_rate = 1.0; g.m.clock = 800.0
		# seconds left when they go in, and when: [who, at, seconds]
		var plan: Array = [[[0, 5, 17.0], [1, 420, 16.0]], [[0, 5, 26.0], [1, 420, 9.0]], [[0, 5, 9.5], [1, 280, 14.0]], [[0, 5, 9.0], [1, 200, 20.0], [0, 760, 14.0]]][order]
		for k in 1800:
			for e: Array in plan:
				if e[1] == k:
					var p: Runner = g.runners[who[e[0]]]; if p.has_ball: g.free_ball(null)
					p.out = true; g.m.pens.append({"who": who[e[0]], "t": e[2]}); main.benches.go_in(g, p.idx, Vector2(side * 3.1, -10.9))
			g.bpos = Vector3(-side * 5.0, 0.073, 6.0); g.bvel = Vector3.ZERO; g.m.foul_who = -1; g.m.ice = -1; g.m.offs = [false, false] as Array[bool]
			for p: Runner in g.runners: if not p.out: p.lost_t = 1.0; if absf(p.pos.y) > 9.0 and p.pos.y < 0.0 and k % 60 > 30 and not p.idx in who: p.pos.y = -7.0
			await physics_frame; await process_frame
			for n in 2:
				var s: Dictionary = box[n]
				if s.idx < 0 or not s.hold.visible: was[n] = Vector3.ZERO; continue
				seen["%s%d" % [s.doing, n]] = true
				var h := at(s.fig, "head"); if was[n] != Vector3.ZERO: fast = maxf(fast, h.distance_to(was[n]))
				was[n] = h
				for b: String in ["head", "spine_03", "hand_l", "hand_r", "calf_l", "calf_r", "foot_l", "foot_r"]:
					var z := at(s.fig, b); if z.z < -12.48 and z.z > -12.62 and (side * z.x < Rink.BOX_GATE.x or side * z.x > Rink.BOX_GATE.y): through += 1; limb = "%s z %.2f x %.2f %s%d" % [b, z.z, z.x, s.doing, n]
			if box[0].idx >= 0 and box[1].idx >= 0 and box[0].hold.visible and box[1].hold.visible:
				var d := deep(box[0].fig, box[1].fig)
				if d[0] > worst: worst = d[0]; part = "%s, %s and %s at %d" % [d[1], box[0].doing, box[1].doing, k]
				if show and team == 1 and k % 9 == 0 and (box[0].doing != "sit" or box[1].doing != "sit") and pics.size() < 48:
					main.set_process(false); main.cam.fov = 46.0; main.cam.look_at_from_position(Vector3(side * 2.6, 2.6, -9.6), Vector3(side * 4.2, 0.8, -12.9)); await RenderingServer.frame_post_draw
					var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); pics.append(im); main.set_process(true)
			if k > 800 and box[0].idx < 0 and box[1].idx < 0: break
		check("order %d, team %d: nobody goes through anybody" % [order, team], worst < 0.03, "%.0f cm, %s" % [worst * 100, part])
		check("  nor through the boards, and no jumping", through == 0 and fast < 0.09, "%d %s, %.1f cm in a frame" % [through, limb, fast * 100])
		check("  both sat down and came out again", seen.has("sit0") and seen.has("sit1") and box[0].idx < 0 and box[1].idx < 0, str(seen.keys()))
	if pics.size() > 0:
		var w := pics[0].get_width(); var hh := pics[0].get_height(); var sheet := Image.create(w * 6, hh * ceili(pics.size() / 6.0), false, Image.FORMAT_RGB8)
		for i in pics.size(): sheet.blit_rect(pics[i], Rect2i(0, 0, w, hh), Vector2i(i % 6 * w, i / 6 * hh))
		sheet.save_png("res://shots/box_two.png")
	print("BOX TWO: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
