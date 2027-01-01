extends SceneTree
## The ball on the broom, low over the ice, for the loading picture: R=1600x900 X="--fixed-fps 60" tests/g.sh ../tools/splash_shot.gd --intro. Then python tools/gen_splash.py
var main: Node3D
func _initialize() -> void:
	seed(7); main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func _go() -> void:
	var v := SubViewport.new(); v.size = Vector2i(2340, 1080); v.msaa_3d = Viewport.MSAA_4X; v.render_target_update_mode = SubViewport.UPDATE_ALWAYS; v.world_3d = root.world_3d; root.add_child(v)
	var cam := Camera3D.new(); v.add_child(cam); cam.fov = 24.0; cam.near = 0.05; cam.current = true
	var k := 0
	while main.scene and main.scene.all_t < 1.5:
		await process_frame
		if main.scene == null: break
		var b: Vector3 = main.ball.position
		cam.global_position = b + Vector3(1.9, 0.16, 0.55); cam.look_at(b + Vector3(0.0, 0.14, 0.0))
		if main.scene.all_t < 0.5: continue
		await RenderingServer.frame_post_draw
		if k % 4 == 0: v.get_texture().get_image().save_png("res://shots/splash_%02d.png" % (k / 4))
		k += 1
	quit()
