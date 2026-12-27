extends SceneTree
## While the referee's arm is up, does it say why under the score? (playtest, R37)
## godot --headless --fixed-fps 60 --path . -s tests/arm_text.gd -- --no-settings [part=offside|icing|penalty] [pics]      pics needs a window
var main: Node3D
var bad := 0

func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()

func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)

func _go() -> void:
	await process_frame
	var pics := "pics" in OS.get_cmdline_user_args(); DirAccess.make_dir_absolute("res://shots")
	main.scripted = func(_g: Sim) -> SimInput: return SimInput.new()
	main.begin(main.rules.duplicate(), main.teams[1], main.teams[2], [0], "medium", 5); var g: Sim = main.sim
	var only: PackedStringArray = OS.get_cmdline_user_args()
	for kind: String in ["offside", "icing", "penalty"].filter(func(k: String) -> bool: return "part=" + k in only or not " ".join(only).contains("part=")):
		var t := 0
		var on := 0      # this long of play in a row. Not since_drop: that only counts while a face-off is fought over
		while (on < 60 or g.m.foul_who >= 0) and t < 3000: t += 1; on = on + 1 if g.m.live() else 0; await physics_frame
		var a: float = g.m.att[0]; var shown := 0; var all := 0; var word := ""
		g.free_ball(null); g.m.offs = [false, false] as Array[bool]; g.m.ice = -1; g.m.foul_who = -1
		for n in 40:
			g.free_ball(null); g.bvel = Vector3.ZERO; g.last_team = 0; g.last_by = 0; g.last_touch = "broom"
			for q: Runner in g.runners: q.lost_t = 0.5
			match kind:
				"offside": g.bpos = Vector3(3.0 * a, 0.1, 9.0); g.m._zone = a; g.runners[1].pos = Vector2(9.0 * a, -3.0); g.m.offs[0] = true; g.m.off_from[0] = g.touches
				"icing": g.bpos = Vector3((5.0 + n * 0.3) * a, 0.1, 9.0); g.m._zone = a; g.m.ice = 0; for q: Runner in g.runners: if not q.out: q.pos.x = -6.0 * a; g.bvel.x = 20.0 * a
				"penalty": g.bpos = Vector3(5.0 * a, 0.1, 9.0); if n == 0: g.runners[1].pos = Vector2(-9.0 * a, 0); g.runners[6].pos = Vector2(-9.0 * a, 2.0); g.last_team = 0; g.m.foul(g, g.runners[6], "tripping", g.runners[1]); main._react("delayed_penalty", 1.0, 6)
			await physics_frame; await process_frame
			if n > 2 and g.m.live() and Officials.waiting(g) != "": all += 1; shown += int(main.hud._board.d.get("mid", "") != ""); word = main.hud._board.d.get("mid", "")
			if n == 25 and pics:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("res://shots/arm_%s.png" % kind)
		check(kind + ": says so for as long as the arm is up", all > 8 and shown >= all - 1 and word != "", "%d of %d, \"%s\"" % [shown, all, word])
		g.m.offs[0] = false; g.m.ice = -1; g.m.foul_who = -1; g.m.off_up = -1; main.hud._coming = false; g.bpos = Vector3(-3.0 * a, 0.1, 0); g.m._zone = -a
		for n in 60: await process_frame
		check("  and it's gone after", main.hud._board.d.get("mid", "") != main.text.arm_up[kind] or not g.m.live(), str(main.hud._board.d.get("mid", "")))
	print("ARM TEXT: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
