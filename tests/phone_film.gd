extends SceneTree
## The pictures and sound a phone's video maker would get, tried on the PC: tests/g.sh phone_film.gd      X="--rendering-method gl_compatibility" for the other way. Saves shots/film_seen.png and shots/film_<way>.nv12
var bad := 0
func check(what: String, ok: bool, more := "") -> void:
	if not ok: bad += 1
	print("%s  %s   %s" % ["ok  " if ok else "FAIL", what, more])
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	var main: Node3D = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main)
	main.save_settings = false; main.opt.scenes = false; main.opt.replay = false; seed(5)
	for k in 5: await process_frame
	main.opt.place = "minnedosa"; main.start_game(); main.menu.close()
	for k in 90: await process_frame
	var f := PhoneFilm.new(); f.process_mode = Node.PROCESS_MODE_ALWAYS; main.add_child(f); var got: Array = []; var before := AudioServer.get_bus_effect_count(0)
	f.on_picture = func(data: PackedByteArray, at: int) -> void: got.append([data, at])
	check("it starts", f.start()); var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 3000: await process_frame
	paused = true
	for k in 12: await process_frame
	await RenderingServer.frame_post_draw
	var seen := root.get_texture().get_image(); var data: PackedByteArray = got.back()[0]; var w := f.size.x; var h := f.size.y
	var way := "vulkan" if RenderingServer.get_rendering_device() else "opengl"
	var rate: float = got.size() / (got.back()[1] / 1000000.0); check("about 30 pictures a second", rate > 20.0 and rate < 32.0, "%.1f" % rate)
	check("in order", range(1, got.size()).all(func(k: int) -> bool: return got[k][1] > got[k - 1][1]))
	check("whole pictures", data.size() == w * h * 3 / 2, "%d x %d" % [w, h])
	check("three seconds of sound", absf(f._heard / AudioServer.get_mix_rate() - 3.0) < 0.35, "%.2f s" % (f._heard / AudioServer.get_mix_rate()))
	# back to colours again, and the same as what's on the screen?
	seen.convert(Image.FORMAT_RGB8); seen.resize(w, h, Image.INTERPOLATE_BILINEAR); var off := 0.0; var n := 0
	for y in range(8, h, 24):
		for x in range(8, w, 24):
			var l := (data[y * w + x] - 16) / 219.0; var at := w * h + (y / 2) * w + x / 2 * 2; var u := (data[at] - 128) / 224.0; var v := (data[at + 1] - 128) / 224.0
			var r := l + 1.5748 * v; var b := l + 1.8556 * u; var g := (l - 0.2126 * r - 0.0722 * b) / 0.7152; var s := seen.get_pixel(x, y)
			off += absf(r - s.r) + absf(g - s.g) + absf(b - s.b); n += 3
	check("the colours come out right, the right way up", off / n < 0.03, "%.3f off" % (off / n))
	seen.save_png("res://shots/film_seen.png"); var o := FileAccess.open("res://shots/film_%s.nv12" % way, FileAccess.WRITE); o.store_buffer(data); o.close()
	f.stop_all(); check("nothing left behind", AudioServer.get_bus_effect_count(0) == before and not f.rolling)
	paused = false; print("PHONE FILM (%s): " % way, "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
