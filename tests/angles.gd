extends "res://tests/best.gd"
## A kept highlight looks the same every time, and a goal can be seen from six angles or all three sets in a row. With a window also pictures (shots/angle_*.png).
## LOCALAPPDATA=.../throwaway godot --headless --fixed-fps 60 --path . -s tests/angles.gd -- --no-settings --best
func seen(file: String, angle: int, nm := "") -> Array:
	main.watch_kept(file, angle)
	var out := []; var was := -1; var frames := 0
	while main._reel_kind == "kept" and frames < 3000:
		frames += 1
		await process_frame
		if main._reel_kind != "kept": break
		out.append(main.cam.position)
		if main._replay >= main._mark - 8.0 and main._angle != was: was = main._angle; if nm != "": await snap("%s_%d" % [nm, was])
	await process_frame
	return out
## The most the camera was somewhere else, in metres, give or take two frames: it can start a frame later, and one that chases the ball does half a metre in that.
func apart_by(a: Array, b: Array) -> float:
	var most := 0.0 if absi(a.size() - b.size()) < 4 else 99.0
	for k in a.size():
		var near := 99.0
		for j in range(maxi(k - 2, 0), mini(k + 3, b.size())): near = minf(near, (a[k] as Vector3).distance_to(b[j]))
		most = maxf(most, near)
	return most
func _go() -> void:
	if not "throwaway" in OS.get_environment("LOCALAPPDATA"): print("not into a real folder"); quit(1); return
	main.save_settings = false; main.opt.replay = false; main.opt.scenes = false; seed(7)
	for k in 5: await process_frame
	main.start_game(); main.menu.close()
	for k in 60: await physics_frame
	await score(0)
	for k in 400:
		await physics_frame
		if not main.best.clips.is_empty(): break
	var goal: Dictionary = main.best.clips.filter(func(c: Dictionary) -> bool: return c.kind == "goal")[0]
	main.save_settings = true; main.best.keep(goal)
	var other := goal.duplicate(); other.erase("words"); other.kind = "save"; other.tick += 1; main.best.keep(other)      # the same tape, shown as a save
	main.save_settings = false
	var all: Array = main.best.kept(); check("two kept, one of them a goal", all.size() == 2 and all.filter(func(k: Dictionary) -> bool: return k.goal).size() == 1)
	var file: String = all.filter(func(k: Dictionary) -> bool: return k.goal)[0].file; var save: String = all.filter(func(k: Dictionary) -> bool: return not k.goal)[0].file
	for nm: String in [file, save]:                     # as if an older version had kept them: nothing says what kind it is
		var f := FileAccess.open(main.best.folder() + "/" + nm, FileAccess.READ); f.get_32(); var head: Dictionary = f.get_var(); var rest: Variant = f.get_var(); f.close()
		head.erase("goal"); f = FileAccess.open(main.best.folder() + "/" + nm, FileAccess.WRITE); f.store_32(Highlights.MARK); f.store_var(head); f.store_var(rest); f.close()
	var old: Array = main.best.kept(); check("older ones: a goal is still a goal", old.size() == 2 and old.all(func(k: Dictionary) -> bool: return k.goal == (k.file == file)))
	main.show_menu()
	var one := []
	for n in 7:
		var a := await seen(file, n, "angle%d" % n); one.append(a)
		check("angle %d" % (n + 1), a.size() > 50, "%d places, first %s" % [a.size(), a[0] if not a.is_empty() else "none"])
	for n in [0, 0, 4, 6]:
		var again := await seen(file, n); var far := apart_by(again, one[n]); check("angle %d again is the same" % (n + 1), far < 0.3, "%.3f m off at most" % far)
	var apart := true
	for i in 6: for j in i: if one[i][0].distance_to(one[j][0]) < 1.0: apart = false
	check("six different ones", apart); check("all angles is longer", one[6].size() > one[0].size() * 2)
	var s := await seen(save, 0); var same := true
	for k in 4: if apart_by(await seen(save, 0), s) > 0.3: same = false
	check("a save is the same every time", same and s.size() > 30)
	# the button in the menu, and it's remembered
	main.save_settings = true; main.menu.open("kept"); await process_frame
	var b := button(main.menu, "Angle 1"); check("one Angle button, for the goal", b != null and main.menu.find_children("*", "Button", true, false).filter(func(x: Button) -> bool: return x.text.begins_with("Angle")).size() == 1)
	await snap("angle_menu")
	for k in 4: b.pressed.emit()
	check("it goes on", b.text == "Angle 5", b.text)
	main.best = Highlights.new(main); check("still there next time", main.best.angle_of(file) == 4)
	main.film.done = {Filming.name_of(file, 4): "x.mp4"}; main.menu._video_words()
	if Filming.can():
		check("this angle has its video", button(main.menu, main.text.best.video_show) != null)
		b.pressed.emit(); check("the next one hasn't", button(main.menu, main.text.best.video_show) == null and b.text == "Angle 6")
	b.pressed.emit(); b.pressed.emit() if b.text != main.text.best.angles else null
	check("then all of them", b.text == main.text.best.angles, b.text); b.pressed.emit(); check("and round again", b.text == "Angle 1", b.text)
	main.best.next_angle(file); main.best.forget(file); main.best = Highlights.new(main); check("gone with the highlight", main.best.angle_of(file) == 0)
	print("ANGLES: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
