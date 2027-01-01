extends SceneTree
## How a phone picks its graphics by itself, and that nobody gets stuck on Low. godot --headless --path . -s tests/phone_auto.gd -- --no-settings --phone
var main: Node3D
var bad := 0
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
## Runs at this many pictures a second for that long, the way _find_quality would see it.
func run(fps: float, secs: float) -> void:
	main._slow = 0.0; main._slow_times = 0; main._timed = -60
	for k in int(fps * secs): if (main.opt.quality != "low" or main.can_even()) and main.too_slow(1.0 / fps, main.enough(120.0)): main.step_down()
func settings(d: Dictionary) -> Dictionary:
	var dir := "user://phone_auto_test"; DirAccess.make_dir_recursive_absolute(dir); var f := FileAccess.open(dir + "/settings.json", FileAccess.WRITE); f.store_string(JSON.stringify(d)); f.close()
	var o: Dictionary = main.opt; var was := o.duplicate(true); o.quality = "medium"; o.auto = true; o.fair = false; o.again = false; o.evened = false; o.saver = false
	main._use_options(JSON.parse_string(FileAccess.get_file_as_string(dir + "/settings.json"))); var got := o.duplicate(true); o.merge(was, true); DirAccess.remove_absolute(dir + "/settings.json"); DirAccess.remove_absolute(dir); return got
func _go() -> void:
	for k in 3: await process_frame
	main.save_settings = false; var p: Dictionary = main.hud.touch.set_up; var o: Dictionary = main.opt
	check("3 GB starts on Low", main.phone_start(p, 2_900_000_000) == "low"); check("4 GB starts on Low", main.phone_start(p, 3_900_000_000) == "low")
	check("6 GB starts on Medium", main.phone_start(p, 5_600_000_000) == "medium"); check("no idea how much: Medium", main.phone_start(p, -1) == "medium")
	o.auto = true; o.quality = "medium"; o.saver = false; o.evened = false; Engine.max_fps = 60
	run(58.0, 30.0); check("58 a second stays on Medium", o.quality == "medium")
	run(40.0, 9.0); check("40 a second goes to Low", o.quality == "low"); check("and no further yet", not o.saver)
	run(44.0, 30.0); check("44 on Low is left alone", not o.saver)
	Engine.max_fps = 30; run(30.0, 30.0); check("30 in the menu isn't too slow", not o.saver); Engine.max_fps = 60
	run(33.0, 9.0); check("33 on Low turns Battery Saver on", o.saver and o.evened)
	o.saver = false; run(33.0, 30.0); check("turned off by hand it stays off", not o.saver)
	o.quality = "medium"; o.evened = false; Engine.max_fps = 30; run(30.0, 30.0); check("30 in the menu keeps Medium", o.quality == "medium"); Engine.max_fps = 60
	var g := settings({"quality": "low", "auto": true, "fair": true}); check("Low from an older version: once more from Medium", g.quality == "medium" and g.again)
	g = settings({"quality": "low", "auto": true, "fair": true, "again": true}); check("Low since then stays Low", g.quality == "low")
	g = settings({"quality": "low", "auto": false, "fair": true}); check("Low picked by hand stays Low", g.quality == "low")
	g = settings({"quality": "high", "auto": false, "fair": true}); check("High picked by hand stays High", g.quality == "high")
	print("PHONE AUTO: ", "ALL PASSED" if bad == 0 else "FAILED"); quit(int(bad > 0))
