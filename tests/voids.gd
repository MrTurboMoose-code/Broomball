extends SceneTree
## The view from every corner and end of the rink, and after a ball over the glass: is there anything black out there? tests/g.sh voids.gd
var main: Node3D
var n := 0
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main)
	await process_frame
	main.opt.replay = false
	main.begin(main.rules.duplicate(), main.teams[4], main.teams[6], [0], "medium", 5)
	for k in 30: await physics_frame
	var g: Sim = main.sim
	var all: Array[Image] = []
	for at: Array in [[-28, -11, 1], [-28, 11, 1], [-28, 0, 1], [28, -11, 1], [28, 11, 1], [28, 0, 1], [-20, -11.8, 1], [-33.5, 9, 0], [-20, 16, 0], [20, -16, 0], [34, 9, 0], [-24, -11.5, 1]]:
		main.set_physics_process(false)
		g.m.phase = Match.Ph.PLAY; g.dead_t = 0.0; main._goal_who = -1; main._play_t = 9.0
		var p: Runner = g.runners[g.ctrl0]
		p.pos = Vector2(clampf(at[0], -29.3, 29.3), clampf(at[1], -11.9, 11.9)); g.bpos = Vector3(at[0], 0.1 if at[2] else 1.5, at[1])
		main._remember()
		main._look = Vector3(p.pos.x, 0, p.pos.y)
		for k in 25: main._camera(0.1, true); await process_frame
		await RenderingServer.frame_post_draw
		var i := root.get_texture().get_image(); i.convert(Image.FORMAT_RGB8); i.resize(640, 360); all.append(i)
	var o := Image.create_empty(1920, 1440, false, Image.FORMAT_RGB8)
	for k in all.size(): o.blit_rect(all[k], Rect2i(0, 0, 640, 360), Vector2i(k % 3 * 640, k / 3 * 360))
	o.save_png("res://shots/voids.png")
	# how much of the picture is black where the building should be?
	var worst := 0.0
	for im in all:
		var dark := 0
		for y in range(40, 290, 3):
			for x in range(0, 640, 3):
				var c := im.get_pixel(x, y)
				if maxf(c.r, maxf(c.g, c.b)) < 0.012: dark += 1
		worst = maxf(worst, dark / float(84 * 214))
	print("%s    nothing black out there: at most %.1f%% of a picture" % ["ok" if worst < (0.02 if RenderingServer.get_current_rendering_method() != "gl_compatibility" else 0.09) else "FAIL", worst * 100])
	# a few good looks: from the corner, over the glass, down the near end
	main.set_process(false)
	for v: Array in [["a", Vector3(-12, 3.4, 9), Vector3(-30, 1.5, -12)], ["b", Vector3(-24, 6, -4), Vector3(-36, 1.0, 14)], ["c", Vector3(20, 2.2, 0), Vector3(34, 2.0, 12)]]:
		main.cam.fov = 60; main.cam.look_at_from_position(v[1], v[2])
		for k in 6: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://shots/voids_%s.png" % v[0])
	quit()
