extends SceneTree
## A kept highlight becomes a video file, start to finish. Windows, needs a graphics card. Use tests/film_clip.sh
var main: Node3D
var bad := 0
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func _go() -> void:
	for k in 5: await process_frame
	if not "film" in main: print("FAIL  the game's scripts don't load"); quit(1); return
	main.opt.scenes = false; main.opt.replay = false; main.scripted = func(_g: Sim) -> SimInput: return SimInput.new()
	if main.best.kept().is_empty():
		main.begin(main.rules.duplicate(), main.teams[1], main.teams[2], [0], "medium", 5); var g: Sim = main.sim; var t := 0
		var on := 0      # this long of play in a row. Not since_drop: that only counts while a face-off is fought over
		while (on < 150) and t < 3000: t += 1; on = on + 1 if g.m.live() else 0; await physics_frame
		var p: Runner = g.runners[1]; var s: float = g.m.att[0]
		for tries in 8:
			if g.m.score[0] > 0: break
			g.free_ball(null); g.m.offs[0] = false; p.pos = Vector2(s * 17.0, 1.0); p.vel = Vector2.ZERO; g.goalies[1].pos.y = 1.5; g.bpos = Vector3(s * 20.0, 0.1, 0); g.touch(p, "broom"); g.shot_away(p); g.shot_read = Vector2(1.6, 0); g.bvel = Vector3(s * 24.0, 1.2, -2.2)
			for k in 60: await physics_frame
		for k in 200: await physics_frame
		var c: Array = main.best.listed(); print("clips ", c.size(), " score ", g.m.score)
		if not c.is_empty(): main.best.keep(c[0])
		main.show_menu()
	var all: Array = main.best.kept(); check("there's a highlight kept", all.size() > 0)
	if all.is_empty(): quit(1); return
	main.menu.open("kept"); await process_frame
	if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("res://shots/kept_video.png")
	var angle := 0
	for a in OS.get_cmdline_user_args(): if a.begins_with("angle="): angle = int(a.substr(6))
	var one := Filming.name_of(all[0].file, angle); main.film.start(all[0], angle); check("it starts", main.film.busy != ""); var t0 := Time.get_ticks_msec()
	while main.film.busy != "" and Time.get_ticks_msec() - t0 < 200000: await create_timer(0.3).timeout
	var at: String = main.film.done.get(one, ""); check("there's a video", at.ends_with(".mp4") and FileAccess.file_exists(at), "%s after %.0f s" % [at, (Time.get_ticks_msec() - t0) / 1000.0]); check("nothing left lying about", DirAccess.get_files_at(main.folder() + "/film").is_empty())
	print("FILE ", at); print("FILM CLIP: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
