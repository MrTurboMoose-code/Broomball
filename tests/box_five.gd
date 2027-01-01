extends SceneTree
## Five from one team in the penalty box (playtest, R47): does everybody get in, sit or stand there, and get out again, without going through anybody or the boards?
## X="--fixed-fps 60" tests/h.sh box_five.gd [team=0|1]      R=960x540 X="--fixed-fps 60" T=110 tests/g.sh box_five.gd team=1  -> shots/box_five.png
var main: Node3D
var bad := 0
var pics: Array[Image] = []
const LIMBS := [["pelvis", "spine_03", 0.13], ["spine_03", "head", 0.09], ["thigh_l", "calf_l", 0.07], ["thigh_r", "calf_r", 0.07], ["calf_l", "foot_l", 0.05], ["calf_r", "foot_r", 0.05], ["upperarm_l", "lowerarm_l", 0.04], ["upperarm_r", "lowerarm_r", 0.04], ["lowerarm_l", "hand_l", 0.035], ["lowerarm_r", "hand_r", 0.035]]
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func at(f: Figure, b: String) -> Vector3: return f.global_transform * f._now[f._id[b]].origin
func deep(a: Figure, b: Figure) -> Array:
	var worst := -9.0; var what := ""
	for x: Array in LIMBS:
		for y: Array in LIMBS:
			var p := Geometry3D.get_closest_points_between_segments(at(a, x[0]), at(a, x[1]), at(b, y[0]), at(b, y[1])); var d: float = x[2] + y[2] - p[0].distance_to(p[1])
			if d > worst: worst = d; what = "%s in %s" % [x[0], y[0]]
	return [worst, what]
func _go() -> void:
	for k in 5: await process_frame
	var team := 1; var show := DisplayServer.get_name() != "headless"
	for a in OS.get_cmdline_user_args(): if a.begins_with("team="): team = int(a.substr(5))
	main.save_settings = false; main.opt.scenes = false; main.opt.replay = false; main.scripted = func(_g: Sim) -> SimInput: return SimInput.new()
	var r: Dictionary = main.rules.duplicate(); r.injuries = false; r.penalty_shots = false; r.fights = false; seed(3)
	main.begin(r, main.teams[1], main.teams[2], [0], "medium", 8); var g: Sim = main.sim; var side := -1.0 if team == 0 else 1.0; var box: Array = main.benches._box[team]
	while not g.m.live(): await physics_frame
	g.m.clock_rate = 1.0; g.m.clock = 1100.0; var worst := -9.0; var part := ""; var through := 0; var limb := ""; var fast := 0.0; var jump := ""; var was := {}; var full := 0; var first := 0; var most := 0; var twice := 0; var line := 0.0; var seen := {}
	for n in 5: g.m.pens.append({"who": team * 5 + n, "man": team * 0 + n, "t": 17.0 + n * 4.0 if n < 2 else 7.0})
	g.m._fill(g); g.m._dress(g)
	for k in 5400:
		g.bpos = Vector3(-side * 5.0, 0.073, 6.0); g.bvel = Vector3.ZERO; g.m.foul_who = -1; g.m.ice = -1; g.m.offs = [false, false] as Array[bool]; g.m.clock = 1100.0
		for p: Runner in g.runners: if not p.out: p.has_ball = false; p.lost_t = 1.0; if p.on_t <= 0.0: p.pos = Vector2(-20.0 + p.idx * 4.0, 7.0); p.st = Sim.St.RUN
		await physics_frame; await process_frame
		var here := box.filter(func(s: Dictionary) -> bool: return s.idx >= 0 and s.hold.visible); most = maxi(most, here.size()); first = k if full == 0 else first; full += int(here.size() == 5 and here.all(func(s: Dictionary) -> bool: return s.doing == "sit"))
		for s: Dictionary in here:
			var h := at(s.fig, "head"); var id: int = s.k; seen["%s%d" % [s.doing, id]] = true
			if was.has(id) and was[id][1] == s.who and h.distance_to(was[id][0]) > fast: fast = h.distance_to(was[id][0]); jump = "%s%d at %d" % [s.doing, id, k]
			was[id] = [h, s.who]
			for p: Runner in g.runners: if p.team == team and not p.out and p.who == s.who and main.actors[p.idx].visible: twice += 1
			for b: String in ["head", "spine_03", "hand_l", "hand_r", "calf_l", "calf_r", "foot_l", "foot_r"]:
				var z := at(s.fig, b); if z.z < -12.48 and z.z > -12.62 and (side * z.x < Rink.BOX_GATE.x or side * z.x > Rink.BOX_GATE.y): through += 1; limb = "%s z %.2f x %.2f %s%d" % [b, z.z, z.x, s.doing, id]
				if s.k > 2 and side * z.x > 2.60 and side * z.x < 3.5 and main.arena.gates[team].open > 0.3 and not s.doing in ["in", "aside", "wait"]: line = maxf(line, main.arena.gates[team].open); limb = "%s x %.2f z %.2f %s%d at %d" % [b, z.x, z.z, s.doing, id, k]
		for a in here.size():
			for b in a:
				var d := deep(here[a].fig, here[b].fig); if here[a].k < 3 and here[b].k < 3 and here[a].down > 0.0 and here[b].down > 0.0: d[0] -= 0.05      # shoulder to shoulder on the bench
				if d[0] > worst: worst = d[0]; part = "%s, %s%d and %s%d at %d" % [d[1], here[a].doing, here[a].k, here[b].doing, here[b].k, k]
		if show and (k < 1200 and k % 60 == 30 or k % 240 == 0) and pics.size() < 30:
			main.set_process(false); main.cam.fov = 50.0; main.cam.look_at_from_position(Vector3(side * 3.0, 2.7, -9.0), Vector3(side * 3.6, 0.8, -13.0)); await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(384, 216, Image.INTERPOLATE_LANCZOS); pics.append(im); main.set_process(true)
		if g.m.pens.is_empty() and here.size() <= 2: break
	check("team %d: all five are in there" % team, most == 5 and full > 60, "%d at most, all settled after %.0f s, for %d pictures" % [most, first / 60.0, full]); check("  nobody goes through anybody", worst < 0.04, "%.0f cm, %s" % [worst * 100, part])
	check("  nor through the boards or the door", through == 0 and line == 0.0, "%d %s, %.1f" % [through, limb, line]); check("  no jumping", fast < 0.09, "%.1f cm in a frame, %s" % [fast * 100, jump]); check("  nobody is in there and on the ice too", twice == 0, str(twice))
	check("  every penalty ends", g.m.pens.is_empty(), str(g.m.pens)); print("      ", seen.keys())
	if pics.size() > 0:
		var sheet := Image.create(384 * 5, 216 * ceili(pics.size() / 5.0), false, Image.FORMAT_RGB8)
		for i in pics.size(): sheet.blit_rect(pics[i], Rect2i(0, 0, 384, 216), Vector2i(i % 5 * 384, i / 5 * 216))
		sheet.save_png("res://shots/box_five.png")
	print("BOX FIVE: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
