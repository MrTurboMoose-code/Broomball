extends SceneTree
## The player in the start, up close, picture by picture. R=1280x720 X="--fixed-fps 60" tests/g.sh intro_film.gd --intro [every=2] [from=0.3] [to=3.3] [seed=7] [view=game]
var main: Node3D
func _initialize() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("seed="): seed(int(a.substr(5)))      # the same team every time
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func _go() -> void:
	var o := {"every": "3", "from": "0.3", "to": "3.4", "view": "close"}
	for a in OS.get_cmdline_user_args(): if a.get_slice("=", 0) in o: o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var n := 0; var k := 0; var cam := Camera3D.new(); root.add_child(cam); cam.fov = 5.2; cam.near = 0.05
	while main.scene and main.scene.all_t < float(o.to):
		await process_frame
		if main.scene == null: break
		var p: Runner = main.scene._g.runners[0]; var b: Vector3 = main.scene._g.bpos
		cam.global_position = Vector3(maxf(p.pos.x + 9.0, 5.0), 1.35, p.pos.y + 0.1); cam.fov = 14.0; cam.look_at(Vector3(p.pos.x, 0.98, p.pos.y + 0.1)); 
		if o.view == "close": cam.make_current(); main.scene._page.visible = false
		n += 1
		if main.scene.all_t < float(o.from) or n % int(o.every): continue
		await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("res://shots/if_%03d.png" % k)
		if k == 0: print("SHOOTS ", main.scene._him.fig.person.get("shoots"), " sim hand ", p.hand)
		print("IF %03d t %.3f x %.2f face %.2f side %.1f hand %.0f ball %+.2f %+.2f swing '%s' windup %.2f has %s" % [k, main.scene.all_t, p.pos.x, p.face, p.side, p.hand, b.x - p.pos.x, b.z - p.pos.y, p.swing_kind, p.windup_t, p.has_ball]); k += 1
	quit()
