extends SceneTree
## Does the picture get brighter during a game? Prints how bright the ice and the whole picture are, every second or so,
## and through hits into the boards, goals, replays and penalties. tests/g.sh bright.gd [secs=40]
var main: Node3D


func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_go.call_deferred()


func measure(what: String) -> void:
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image(); im.resize(320, 180, Image.INTERPOLATE_BILINEAR)
	var all := 0.0; var hot := 0; var v: Array[float] = []
	for x in 320:
		for y in 180:
			var c := im.get_pixel(x, y); var l := (c.r + c.g + c.b) / 3.0
			all += l; v.append(l); hot += int(minf(c.r, minf(c.g, c.b)) > 0.97)
	v.sort()
	print("BRIGHT %-26s mean %3.0f  middle %3.0f  p95 %3.0f  blown %.1f%%" % [what, all / v.size() * 255.0, v[v.size() / 2] * 255.0, v[int(v.size() * 0.95)] * 255.0, hot * 100.0 / v.size()])


func _go() -> void:
	seed(5); main.set_quality("high")
	for k in 60: await process_frame
	await measure("menu")
	var r: Dictionary = main.rules.duplicate()
	main.begin(r, main.teams[6], main.teams[1], [0], "easy", 5)
	main.mode = "game"
	var t := 0
	var said := {}
	while t < 60 * 42:
		await physics_frame; t += 1
		var now := "replay" if main._replay >= 0.0 else str(Match.Ph.keys()[main.sim.m.phase])
		if t % 180 == 0 or (now != "PLAY" and not said.has(now)):
			said[now] = true
			await measure("%2d s %s" % [t / 60, now])
		if t == 700: main.arena.rattle(Vector2(5, 12.6), 1.0)
		if t == 900: main.arena.goal_light(1.0); main.arena.celebrate(3.0)
		if t in [710, 930]: await measure("after the event")
	quit()
