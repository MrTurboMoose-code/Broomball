extends SceneTree
## The Highlights page on a phone with kept highlights, one picture. Uses the folder tests/angles.gd or film_clip.sh left. LOCALAPPDATA=<that folder> tests/g.sh angles_menu.gd --phone
func _initialize() -> void:
	var main: Node3D = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main)
	for k in 10: await process_frame
	main.menu.open("kept")
	for k in 10: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://shots/angles_phone.png")
	for b: Button in main.menu.find_children("*", "Button", true, false): if b.is_visible_in_tree(): print(b.text, " ", b.get_global_rect())
	print("screen ", root.get_visible_rect()); quit()
