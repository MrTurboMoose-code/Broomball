extends SceneTree
## Walking to the penalty box, off duty: do elbows only ever bend the right way (playtest, R46: "like they're breaking their arm")?
## tests/h.sh walk_arm.gd          In a window, tests/g.sh walk_arm.gd  -> shots/walk_arm.png: two people from the side, one picture every tenth of a second
var main: Node3D
const STILL := {"st": 0, "ball": null, "windup": 0.0, "golf": false, "swing": "", "age": 9.0, "delay": 0.1, "push": 0.0, "has": false, "side": 1.0, "rise": false, "hop": 0.0, "hit": false, "high": null, "limb": Vector2.ZERO, "look": Vector3(1.3, 0.2, 0), "slack": true, "glum": true}
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func joint(f: Figure, b: String) -> Vector3: return f._sk.get_bone_global_pose(f._sk.find_bone(b)).origin
func _go() -> void:
	for k in 5: await process_frame
	main.menu.close(); main.set_process(false); main.set_physics_process(false); main.hud.visible = false
	for a: Actor in main.actors + main.keepers: a.visible = false
	main.officials.visible = false; main.ball.visible = false
	var worst := 0.0; var jump := 0.0; var bad := 0; var who := ""
	for t: Dictionary in main.teams.slice(0, 4):
		for n in t.players.size():
			var f := Figure.new(); f.wear(t, t.players[n], [Color(t.shirt as String), Color(t.trim as String)]); main.add_child(f); var x := 0.0; var was := {}
			for k in 200:
				x += 1.7 / 60.0; var d := STILL.duplicate(); d.pos = Vector2(x, 0); d.face = 0.0; d.vel = Vector2(1.7, 0); f.pose(d, 1.0 / 60.0)
				if k < 60: continue
				for s: String in ["l", "r"]:
					var sh := joint(f, "upperarm_" + s); var el := joint(f, "lowerarm_" + s); var wr := joint(f, "hand_" + s); var way := (wr - sh).normalized(); var out := (el - sh) - way * (el - sh).dot(way)
					var ahead: float = (Figure.C * out).x                       # + = the elbow sticks out to the front
					if ahead > worst: worst = ahead; who = "%s %s" % [f.called, s]
					bad += int(ahead > 0.03)
					var at := (Figure.C * out)
					if was.has(s): jump = maxf(jump, at.distance_to(was[s]) * 60.0)
					was[s] = at
			f.queue_free()
	print("elbow to the front: %.0f mm at most (%s), %d moments over 30 mm; moves %.1f m/s at most" % [worst * 1000.0, who, bad, jump])
	if DisplayServer.get_name() != "headless":
		var sheet := Image.create(1920, 1080, false, Image.FORMAT_RGB8); var t: Dictionary = main.teams[2]
		for row in 2:
			var f := Figure.new(); f.wear(t, t.players[1 + row * 2], [Color(t.shirt as String), Color(t.trim as String)]); main.add_child(f); var x := 0.0; var c := 0
			for k in 108:
				x += 1.7 / 60.0; var d := STILL.duplicate(); d.pos = Vector2(x, 0); d.face = 0.0; d.vel = Vector2(1.7, 0); f.pose(d, 1.0 / 60.0)
				if k >= 60 and k % 6 == 0:
					main.cam.fov = 26; main.cam.look_at_from_position(Vector3(x + 0.6, 1.3, -4.3), Vector3(x, 0.9, 0)); await process_frame; await RenderingServer.frame_post_draw
					var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); var h := im.get_height(); im = im.get_region(Rect2i(im.get_width() / 2 - h * 2 / 9, 0, h * 4 / 9, h)); im.resize(240, 540, Image.INTERPOLATE_LANCZOS); sheet.blit_rect(im, Rect2i(0, 0, 240, 540), Vector2i(c * 240, row * 540)); c += 1
			f.queue_free()
		sheet.save_png("res://shots/walk_arm.png")
	print("WALK ARM: ", "ALL PASSED" if bad == 0 else "FAILED"); quit(int(bad > 0))
