extends SceneTree
## What's on the screen during a game, in several window shapes. tests/g.sh hud_shapes.gd [--phone]
var main: Node3D
func snap(nm: String) -> void:
	for k in 6: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://shots/hud_%s%s.png" % ["ph_" if main.phone else "", nm])
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main)
	await process_frame
	root.mode = Window.MODE_WINDOWED
	main.opt.replay = false
	for shape: Vector2i in ([Vector2i(1280, 720), Vector2i(1024, 768), Vector2i(1720, 720)] if not main.phone else [Vector2i(1280, 720), Vector2i(1560, 720)]):
		root.size = shape
		if main.phone: main.hud.touch.on = true
		var w := "%d" % shape.x
		main.begin(main.rules.duplicate(), main.teams[4], main.teams[6], [0], "medium", 5)
		for k in 200: await physics_frame
		main.sim.m.pens.append({"who": 7, "t": 95.0}); main.sim.m.pens.append({"who": 2, "t": 60.0})
		main.hud.tag(main.text.offside)
		await snap(w + "_play")
		main.hud.whistle(main.sim, "tripping", 7, main._shirts_on())
		for k in 30: await physics_frame
		await snap(w + "_foul")
		main.sim.m.pens.clear()
		main.hud.goal(main.sim, 1, main._shirts_on())
		for k in 30: await physics_frame
		await snap(w + "_goal")
		main.hud.game_over(main.sim, 0)
		await snap(w + "_over")
		main.show_menu()
	quit()
