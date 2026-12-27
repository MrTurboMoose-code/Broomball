extends SceneTree
## Pictures for the information page: plays a real game by itself and saves one every few seconds to shots/page_*.png. Needs a window:
## godot --path . --windowed --resolution 1600x900 -s tests/brochure.gd -- --no-settings [n=14] [every=5] [place=lake] [menu]
var main: Node3D
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func _go() -> void:
	var n := 14; var every := 5.0; var tag := "a"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("n="): n = int(a.substr(2))
		if a.begins_with("every="): every = float(a.substr(6))
		if a.begins_with("--place="): tag = a.substr(8)
	main.save_settings = false; main.opt.contact = "big"; seed(4)
	if "menu" in OS.get_cmdline_user_args():
		await create_timer(4.0).timeout; await snap("page_menu"); quit(); return
	main.scripted = func(g: Sim) -> SimInput: return main.brain.think(g)[g.ctrl0]
	main.begin(main.rules.duplicate(), main.teams[2], main.teams[6], [0], "hard", 11); main.brain.everyone = true
	for k in n:
		await create_timer(every).timeout; await snap("page_%s_%02d" % [tag, k])
	quit()
func snap(nm: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://shots/%s.png" % nm)
