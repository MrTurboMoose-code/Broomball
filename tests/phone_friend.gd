extends SceneTree
## A PC for a phone (or the emulator) to play against. host: waits for the phone. join=ADDRESS: goes to it.
## -s tests/phone_friend.gd -- --no-settings --no-helper --port=24800 host
var main: Node3D


func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_go.call_deferred()


func _go() -> void:
	var a := OS.get_cmdline_user_args()[-1]
	main.scripted = func(_g: Sim) -> SimInput:
		var i := SimInput.new()
		var now := Time.get_ticks_msec() / 1000.0
		i.move = Vector2(sin(now), cos(now * 0.7)); i.aim = i.move
		return i
	if a == "host":
		main.menu.open("host")
		print("waiting")
		var said := false
		for k in 5400:
			if main.net and main.net._friend: break
			if main.net and main.net.code != "" and not said:
				said = true; print("CODE ", main.net.code)
			await physics_frame
		if not main.net or not main.net._friend: print("FAIL  nobody came"); quit(1); return
		print("ok    the phone is here")
		for k in 60: await physics_frame
		main.net.start_match()
	else:
		main.menu.open("online")
		main.net = Net.new()
		main.net.start_join(main, a.get_slice("=", 1))
	for k in 3600:
		if main.mode == "game" and main.net: break
		await physics_frame
	var moved := 0.0
	var was := Vector2.ZERO
	for k in 1500:
		await physics_frame
		if main.net == null: print("gone after %d ticks" % k); break
		var r: Runner = main.sim.runners[main.sim.ctrl1 if a == "host" else main.sim.ctrl0]
		if k > 0: moved += minf(r.pos.distance_to(was), 0.3)
		was = r.pos
		if k % 250 == 0: print("%d: clock %.0f, %s, the phone's player has run %.0f m, paused %s" % [k, main.sim.m.clock, main.sim.m.phase, moved, paused])
	print("FRIEND: done, still connected: %s" % (main.net != null))
	quit()
