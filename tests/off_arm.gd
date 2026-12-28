extends SceneTree
## Offside is always shown (playtest, R44): the arm and the words are there while your ball is still in your own half and somebody of yours is over the line, they stay when it goes in,
## a broom of theirs on the way doesn't save you, and it isn't offside when they bring it back in themselves.
## X="--fixed-fps 60" tests/h.sh off_arm.gd [part=ahead|stays|broom|theirs]      In a window (tests/g.sh) the first one saves shots/off_arm.png
var main: Node3D
var bad := 0
var only := ""
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)

func _go() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("part="): only = a.substr(5)
	for k in 5: await process_frame
	main.save_settings = false; main.opt.scenes = false; main.opt.replay = false; main.scripted = func(_g: Sim) -> SimInput: return SimInput.new()
	main.begin(main.rules.duplicate(), main.teams[1], main.teams[2], [0], "medium", 5); var g: Sim = main.sim
	for part: String in (["ahead", "stays", "broom", "theirs"] if only == "" else [only]):
		var t := 0; var on := 0
		while on < 60 and t < 4000: t += 1; on = on + 1 if g.m.live() else 0; await physics_frame
		var a: float = g.m.att[0]; g.free_ball(null); g.m.offs = [false, false] as Array[bool]; g.m._zone = -a; g.m.ahead_t = [0.0, 0.0] as Array[float]
		var ours := part != "theirs"; g.m.kept = 0 if ours else 1; g.last_team = g.m.kept; g.last_by = 1 if ours else 6; g.last_touch = "broom"
		var before := 0; var after := 0; var n0 := 0; var n1 := 0; var word := ""
		for k in 80:
			var x := -2.0 if k < 40 else minf(-2.0 + (k - 40) * 0.12, 2.0)
			for q: Runner in g.runners: if not q.out: q.pos = Vector2(-9.0 * a if ours or q.team == 0 else 9.0 * a, -8.0 + q.idx * 1.5); q.vel = Vector2.ZERO; q.lost_t = 2.0      # nobody of theirs left behind: that would be theirs
			g.runners[2].pos = Vector2(4.0 * a, 3.0)
			if part == "broom" and k == 44: g.last_team = 1; g.last_by = 6; g.touches += 1       # their broom gets a piece of it
			g.bpos = Vector3(x * a, 0.1, 6.0); g.bvel = Vector3.ZERO; g.carrier = -1
			await physics_frame; await process_frame
			var up := Officials.waiting(g) == "offside"; word = main.hud._board.d.get("mid", "")
			if k > 20 and k < 40: n0 += 1; before += int(up and word == main.text.arm_up.offside)
			if k > 62: n1 += 1; after += int(up and word == main.text.arm_up.offside)
			if part == "ahead" and k == 38 and DisplayServer.get_name() != "headless":
				await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("res://shots/off_arm.png")
			if part == "ahead" and k == 39: break
		match part:
			"ahead": check("your ball at home, one of yours over the line: arm and words", before == n0, "%d of %d, \"%s\"" % [before, n0, word])
			"stays": check("and still when it goes in", after == n1 and g.m.offs[0], "%d of %d" % [after, n1])
			"broom": check("their broom on the way in doesn't save you", after == n1 and g.m.offs[0], "%d of %d" % [after, n1])
			"theirs": check("they bring it in themselves: nothing", before + after == 0, "%d and %d" % [before, after])
	print("OFF ARM: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
