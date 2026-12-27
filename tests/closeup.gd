extends SceneTree
## People close up in the real arena light, one sheet of twelve pictures: tests/g.sh closeup.gd [who=player|goalie|mask|ref|women|coach] [run]. Saves shots/close_<who>.png
var main: Node3D
const STILL := {"vel": Vector2.ZERO, "st": 0, "ball": null, "windup": 0.0, "golf": false, "swing": "", "age": 9.0, "delay": 0.1, "push": 0.0, "has": false, "side": 1.0, "rise": false, "hop": 0.0, "hit": false, "high": null, "limb": Vector2.ZERO, "look": Vector3(5, 1.5, 0)}
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func _go() -> void:
	for k in 5: await process_frame
	main.menu.close(); main.set_process(false); main.set_physics_process(false); main.hud.visible = false
	for a: Actor in main.actors + main.keepers: a.visible = false
	main.officials.visible = false; main.ball.visible = false
	var who := "player"; var arg := OS.get_cmdline_user_args(); var run := "run" in arg
	for a in arg: if a.begins_with("who="): who = a.get_slice("=", 1)
	var pick: PackedStringArray = ["2", "1", "5", "6"]; var paint: PackedStringArray = []
	for a in arg:
		if a.begins_with("teams="): pick = a.get_slice("=", 1).split(",")
		if a.begins_with("paint="): paint = a.get_slice("=", 1).split(",")      # masks: these designs instead of their own
	var figs: Array[Figure] = []
	for k in 4:                                               # four teams, so four patterns and colours
		var t: Dictionary = main.teams[int(pick[k])]; var f := Figure.new(); var p: Dictionary = t.goalie if who in ["goalie", "mask"] else t.players[[0, 3, 5, 6][k]]
		if k < paint.size(): p = p.duplicate(true); p.gear = {"mask": paint[k]}
		if who == "women": p = p.duplicate(true); p.body = "f"; p.height = 168; p.weight = 62
		if who in ["ref", "coach"]: f.role = who; f.shirt = Color(t.shirt as String).darkened(0.35); f.trim = Color(t.trim as String); f.called = "Ref One" if who == "ref" else "Coach"; f.number = k + 1
		else: f.is_goalie = who in ["goalie", "mask"]; f.wear(t, p, [Color(t.shirt as String), Color(t.trim as String)])
		main.add_child(f); figs.append(f)
	var sheet := Image.create(1920, 1440, false, Image.FORMAT_RGB8); var n := 0
	#            who, camera from, looking at, zoom
	var heads := []
	for k in 12: heads.append([k % 4, Vector3([1.2, 1.15, 0.1][k / 4], [-0.22, 0.12, 0.12][k / 4], [0.1, 0.5, 1.2][k / 4]), Vector3(0, -0.03, 0), 21])
	for v: Array in heads if who == "mask" else [[0, Vector3(2.6, 1.5, 0.7), Vector3(0, 1.05, 0), 40], [0, Vector3(-2.6, 1.6, -0.7), Vector3(0, 1.05, 0), 40], [1, Vector3(2.3, 1.7, -1.3), Vector3(0, 1.05, 0), 40], [2, Vector3(0.2, 1.4, 2.6), Vector3(0, 1.05, 0), 40],
			[3, Vector3(2.6, 1.5, 0.3), Vector3(0, 0.95, 0), 48], [3, Vector3(-2.4, 1.9, 0.9), Vector3(0, 1.1, 0), 40], [2, Vector3(1.25, 1.75, 0.5), Vector3(0.1, 1.62, 0), 24], [2, Vector3(0.1, 1.85, 1.3), Vector3(0.08, 1.66, 0), 24],
			[0, Vector3(-1.1, 2.0, 0.7), Vector3(0.05, 1.66, 0), 24], [1, Vector3(1.2, 1.55, -0.1), Vector3(0.1, 1.35, 0), 30], [0, Vector3(1.4, 1.1, 0.5), Vector3(0.3, 0.95, 0.05), 26], [1, Vector3(1.5, 0.5, 1.0), Vector3(0, 0.12, 0), 24]]:
		for k in 4: figs[k].visible = k == v[0]
		for k in (40 if n == 0 or run else 14):
			for f in figs:
				var d := STILL.duplicate(); d.pos = Vector2(-6, 2); d.face = 0.4; d.vel = Vector2.from_angle(0.4) * (5.5 if run else 0.0); f.pose(d, 1.0 / 60.0)
			await process_frame
		var g := Basis(Vector3.UP, -0.4); var at := Vector3(-6, 0, 2) if who != "mask" else figs[v[0]]._sk.global_transform * (figs[v[0]]._ci * (figs[v[0]]._now[figs[v[0]]._id.head] as Transform3D).origin) + Vector3(0, 0.08, 0); main.cam.fov = v[3]; main.cam.look_at_from_position(at + g * (v[1] as Vector3), at + g * (v[2] as Vector3))
		await process_frame; await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); var s := mini(im.get_width(), im.get_height()); im = im.get_region(Rect2i((im.get_width() - s) / 2, (im.get_height() - s) / 2, s, s)); im.resize(480, 480, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(im, Rect2i(0, 0, 480, 480), Vector2i(n % 4 * 480, n / 4 * 480)); n += 1
	sheet.save_png("res://shots/close_%s%s%s.png" % [who, "_run" if run else "", "_" + "".join(pick) + "".join(paint) if who == "mask" else ""]); quit()
