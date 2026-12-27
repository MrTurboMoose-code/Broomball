extends SceneTree
## Is whoever got a penalty really in the picture: in the replay, in the scene and in the box? Counts the dots that change when they're taken away.
## tests/g.sh box.gd [q=low|medium|high] [who=6]  -> shots/box_<q>.png
var main: Node3D
var pics: Array[Image] = []
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func snap() -> void:
	await RenderingServer.frame_post_draw; var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(640, 360, Image.INTERPOLATE_LANCZOS); pics.append(im)
func _go() -> void:
	var q := "high"; var who := 6
	for a in OS.get_cmdline_user_args():
		if a.begins_with("q="): q = a.substr(2)
		if a.begins_with("who="): who = int(a.substr(4))
	for k in 5: await process_frame
	main.save_settings = false; main.opt.scenes = true; main.opt.replay = true; main.opt.auto = false; main.set_quality(q); main.scripted = func(_g: Sim) -> SimInput: return SimInput.new()
	var r: Dictionary = main.rules.duplicate(); r.penalty_shots = false; r.injuries = false; seed(3)
	main.begin(r, main.teams[1], main.teams[2], [0], "medium", 8)
	var g: Sim = main.sim
	if "woman" in OS.get_cmdline_user_args():
		for p: Runner in g.runners: if p.job < 5 and p.team == 1 and g.m.teams[1].players[p.who].get("body", "m") == "f": who = p.idx
	while not g.m.live() or main.scene or main._replay >= 0.0: await physics_frame
	for k in 100: await physics_frame
	while not g.m.live(): await physics_frame
	await snap()
	g.touch(g.runners[who], "broom"); g.events.clear(); g.m.foul(g, g.runners[who], "tripping", g.runners[1]); var ev := g.events.duplicate(); g.events.clear(); main.after_step(ev)
	print("who ", main.actors[who].fig.called, " body ", main.actors[who].fig.person.get("body", "m"), " out ", g.runners[who].out)
	var k := 0; var f := 0; var last := ""
	while k < 1500 and pics.size() < 8:
		k += 1; await process_frame
		var now: String = "replay" if main._replay >= 0.0 else (str(main.scene.shots[main.scene.shot][0]) if main.scene else "")
		if now != last: last = now; f = 0; print(now, " ", main.actors[who].visible)
		f += 1
		if now != "" and f in [50, 130]: await snap()
	k = 0
	while (not g.m.live() or main.scene) and k < 1500: k += 1; await physics_frame
	for n in 200: await physics_frame
	var b: Dictionary = main.benches._box[g.runners[who].team][0]
	print("in play: out ", g.runners[who].out, " box on ", b.hold.visible, " seen ", b.hold.is_visible_in_tree(), " is ", b.fig.called)
	main.set_process(false); main.set_physics_process(false); main.cam.position = Vector3(b.home.x, 2.0, b.home.y + 3.0); main.cam.look_at(Vector3(b.home.x, 0.9, b.home.y)); await process_frame; await snap()
	var sheet := Image.create(1920, 1080, false, Image.FORMAT_RGB8)
	for n in mini(pics.size(), 9): sheet.blit_rect(pics[n], Rect2i(0, 0, 640, 360), Vector2i(n % 3 * 640, n / 3 * 360))
	sheet.save_png("res://shots/box_%s.png" % q); quit()
