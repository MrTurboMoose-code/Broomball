extends SceneTree
## The local clubs: their crests large, then somebody from each from the front, half round, the side and behind. tests/g.sh local.gd crests, tests/g.sh local.gd shirts from=0 (four clubs at a time, side by side)      Saves shots/local_crests.png and shots/local_shirts_0.png
const STILL := {"vel": Vector2.ZERO, "st": 0, "ball": null, "windup": 0.0, "golf": false, "swing": "", "age": 9.0, "delay": 0.1, "push": 0.0, "has": false, "side": 1.0, "rise": false, "hop": 0.0, "hit": false, "high": null, "limb": Vector2.ZERO, "look": Vector3(5, 1.0, 0)}
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	var main: Node3D = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main)
	for k in 5: await process_frame
	main.menu.close(); main.set_process(false); main.set_physics_process(false); main.hud.visible = false; main.officials.visible = false; main.ball.visible = false
	for a: Actor in main.actors + main.keepers: a.visible = false
	var teams: Array = main.teams.filter(func(t: Dictionary) -> bool: return t.get("local", false))
	var over := CanvasLayer.new(); over.layer = 50; root.add_child(over); var back := ColorRect.new(); back.size = root.get_visible_rect().size; over.add_child(back)
	var args := OS.get_cmdline_user_args(); back.visible = not "shirts" in args
	var from := 0; var many := 4
	for x in args: if x.begins_with("from="): from = int(x.substr(5))
	for x in args: if x.begins_with("many="): many = int(x.substr(5))
	if "shirts" in args: teams = teams.slice(from, from + many)
	back.scale = Vector2.ONE * minf(1.0, root.get_visible_rect().size.x / 2400.0); back.size = root.get_visible_rect().size / back.scale
	for k in teams.size():
		var spot := Vector2(k % 6 * 400, k / 6 * 600)
		var bg := ColorRect.new(); bg.color = Color(teams[k].shirt as String); bg.position = spot + Vector2(5, 5); bg.size = Vector2(390, 390); back.add_child(bg)
		var l := Logo.new(); l.size = Vector2(370, 370); l.position = spot + Vector2(15, 15); back.add_child(l); l.show_logo(Wardrobe.team(teams[k]).logo, teams[k].short)
		for s in 3:
			var m := Logo.new(); var z: float = [150, 80, 36][s]; m.size = Vector2(z, z); m.position = spot + Vector2([20, 190, 290][s], 420); bg = ColorRect.new(); bg.color = Color(0.09, 0.11, 0.15); bg.position = m.position - Vector2(4, 4); bg.size = m.size + Vector2(8, 8); back.add_child(bg)
			back.add_child(m); m.show_logo(Wardrobe.team(teams[k]).logo, teams[k].short)
	for k in 4: await process_frame
	if back.visible: await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("res://shots/local_crests.png"); over.visible = false
	if "crests" in args: quit(); return
	var s := 400 if many > 1 else 800; var sheet := Image.create_empty(s * 5, s * teams.size(), false, Image.FORMAT_RGB8); var figs: Array[Figure] = []
	for t: Dictionary in teams:
		for who: Dictionary in [Teams.of_kind(t, "men").players[1], Teams.of_kind(t, "men").goalie]:
			var f := Figure.new(); f.is_goalie = who == Teams.of_kind(t, "men").goalie; f.wear(t, who, [Color(t.shirt as String), Color(t.trim as String)]); main.add_child(f); f.visible = false; figs.append(f)
	for n in 6: await process_frame
	for row in teams.size():
		for v in 5:
			var f := figs[row * 2 + int(v == 4)]
			for g in figs: g.visible = g == f
			var d := STILL.duplicate(); d.pos = Vector2(-6, 2); d.face = 0.0
			for n in 40: f.pose(d, 1.0 / 60.0)
			var way := Vector3(1, 0, 0).rotated(Vector3.UP, [0.15, 0.9, 1.57, 3.0, 0.2][v]); var at := Vector3(-6, 1.0, 2); main.cam.fov = 32; main.cam.look_at_from_position(at + way * 3.1 + Vector3(0, 0.3, 0), at)
			for n in 3: await process_frame
			await RenderingServer.frame_post_draw; var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); var h := im.get_height()
			im = im.get_region(Rect2i((im.get_width() - h) / 2, 0, h, h)); im.resize(s, s, Image.INTERPOLATE_LANCZOS); sheet.blit_rect(im, Rect2i(0, 0, s, s), Vector2i(v * s, row * s))
	sheet.save_png("res://shots/local_shirts_%d.png" % from); quit()
