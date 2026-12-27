extends SceneTree
## Faces close up, eight people. Needs a window: tests/g.sh faces.gd [name=now] [mood=smile|effort|pant|upset|blink]. Saves shots/faces_<name>_<k>.png, a few moments apart.
var n := 0
var pics := 0
var them: Array[Duel] = []
var cams := {}
var nm := "now"
var mood := ""
const WHO := [["m", 0, "none"], ["m", 1, "visor"], ["m", 2, "none"], ["m", 3, "none"], ["f", 0, "none"], ["f", 1, "visor"], ["f", 2, "none"], ["m", 0, "cage"]]


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("name="): nm = a.get_slice("=", 1)
		if a.begins_with("mood="): mood = a.get_slice("=", 1)
	_start.call_deferred()


func _start() -> void:
	var hold := Control.new()
	hold.size = Vector2(1600, 900)
	root.add_child(hold)
	await process_frame
	var team: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/teams.json")).teams[0]
	team.look = Wardrobe.team(team)
	for k in WHO.size():
		var d := Duel.new()
		var box := Control.new()                 # Duel moves its own edges about, so it gets a box of its own
		var cell := root.get_visible_rect().size / Vector2(4, 2)
		box.size = cell
		box.position = Vector2(k % 4, k / 4) * cell
		hold.add_child(box)
		box.add_child(d)
		d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		them.append(d)
		var p: Dictionary = (team.players[k] as Dictionary).duplicate(true)
		p.body = WHO[k][0]
		p.skin = WHO[k][1]
		p.gear = {"face": WHO[k][2]}
		p.number = 10 + k
		d.show_one(team, p, [Color(0.1, 0.25, 0.6), Color.WHITE], "head", false)
	process_frame.connect(_go)


func _go() -> void:
	n += 1
	for d in them:
		d._spin = 0.45
		if d._them.is_empty() or d._them[0]._sk == null: continue
		if mood != "":                                # hold one look, whatever they'd do by themselves
			d._them[0]._mimic._n = d._them[0]._mimic._n.duplicate()
			d._them[0]._mimic._now[mood] = 1.0
			d._them[0]._mimic._shape(mood, 1.0)
		var head: Vector3 = d._them[0]._sk.global_transform * d._them[0]._sk.get_bone_global_pose(d._them[0]._sk.find_bone("head")).origin
		if not cams.has(d):                          # its own camera, since Duel keeps moving the other one
			cams[d] = Camera3D.new()
			d._view.add_child(cams[d])
			cams[d].fov = 9.5
			cams[d].make_current()
		cams[d].look_at_from_position(head + Vector3(0, 0.10, 1.9), head + Vector3(0, 0.075, 0))
	if n in [100, 150, 200]:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://shots/faces_%s_%d.png" % [nm, pics])
		pics += 1
	if n > 210: quit()
