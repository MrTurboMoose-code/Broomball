extends SceneTree
## The same moments with different graphics, to compare. X="--rendering-method mobile" R=1560x720 tests/g.sh phone_look.gd name
var main: Node3D


func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_go.call_deferred()


func _go() -> void:
	var nm := OS.get_cmdline_user_args()[-1]
	seed(4)
	main.opt.auto = false
	for q: String in ["high", "medium", "low"]:
		seed(4)
		main.set_quality(q)
		main.opt.team = 2; main.opt.foe = 5
		main.start_game()
		main.scripted = func(_g: Sim) -> SimInput: return SimInput.new()
		for k in 400: await physics_frame
		var t := Time.get_ticks_usec(); var n := 0
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		while Time.get_ticks_usec() - t < 2500000:
			await process_frame; n += 1
		print("%s %s: %d frames a second, %d things drawn, %d thousand triangles" % [nm, q, n / 2.5, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://shots/phone_%s_%s.png" % [nm, q])
	quit()
