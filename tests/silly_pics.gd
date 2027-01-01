extends SceneTree
## Pictures of the secret button's modes, into shots/silly_*.png. Needs a window: tests/g.sh silly_pics.gd [mode] [menu]
var main: Node3D
var ids: Array = []
var only := ""
var k := 0
var at := -1


func _initialize() -> void:
	var args := Array(OS.get_cmdline_user_args()).filter(func(x: String) -> bool: return not x.begins_with("--"))
	only = args[0] if not args.is_empty() else ""
	DirAccess.make_dir_absolute("res://shots")
	main = (load("res://view/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_go.call_deferred()


func snap(nm: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://shots/silly_%s.png" % nm)


func _go() -> void:
	for n in 20:
		await process_frame
	if only in ["", "menu"]:
		main.show_menu()
		for n in 20:
			await process_frame
		for n in 5:                                          # five presses on the name of the game
			for down: bool in [true, false]:
				var e := InputEventMouseButton.new()
				e.button_index = MOUSE_BUTTON_LEFT
				e.pressed = down
				var l: Label = main.menu._col.get_child(0)
				e.position = l.get_global_rect().position + Vector2(60, 30)
				e.global_position = e.position
				root.push_input(e, true)
				await process_frame
		for n in 10:
			await process_frame
		print("secret button out: ", main.opt.silly)
		await snap("home")
		main.menu.open("silly")
		for n in 60:
			await process_frame
		await snap("page")
	for m: Dictionary in Silly.modes:
		if only != "" and m.id != only:
			continue
		main.start_silly(m.id)
		main.brain.everyone = true
		var w: Sim = main.sim
		for n in 30:
			await physics_frame
		await snap(m.id + "_draw")
		for part in 4:
			for n in 200:
				await physics_frame
				if part == 2 and w.bpos.y > 2.5:
					break
			await snap("%s_%d" % [m.id, part + 1])
		var who: Runner = w.runners[0]                           # somebody up close, for the broom and the ball
		for p: Runner in w.runners:
			if p.has_ball or not p.out and w.carrier < 0 and p.pos.distance_to(w.ball2()) < who.pos.distance_to(w.ball2()):
				who = p
		main.set_process(false)
		main.cam.fov = 40.0
		main.cam.position = Vector3(who.pos.x + 2.6, 1.3, who.pos.y + 1.8)
		main.cam.look_at(Vector3(who.pos.x, 0.7, who.pos.y))
		await process_frame
		await snap(m.id + "_close")
		main.cam.position = Vector3(-Rink.HALF_LEN * 0.9, 7.5, Rink.HALF_WID * 1.2)      # from up in a corner
		main.set_process(false)
		main.cam.fov = 70.0
		main.cam.look_at(Vector3(2, 0, 0))
		await process_frame
		await snap(m.id + "_wide")
		main.set_process(true)
	main.show_menu()
	for n in 30:
		await physics_frame
	await snap("after")
	print("rink after: ", Rink.HALF_LEN, " dome ", main.arena.dome, " brooms '", Figure.brooms, "'")
	quit()
