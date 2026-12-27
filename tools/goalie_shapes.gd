extends SceneTree
## Measures the goalie figure in each pose and writes data/goalie_body.json, so the ball hits what you see.
## godot --headless --path . -s tools/goalie_shapes.gd      Run it after changing how goalies stand, then tests/leaks.gd.
const POSES := {"stand": {"alert": 0.0}, "set": {}, "knees": {"knees": 1.0}, "kick_r": {"knees": 1.0, "kick": 1.0}, "kick_l": {"knees": 1.0, "kick": -1.0}, "post_r": {"post": 1.0}, "post_l": {"post": -1.0},
	"cover": {"knees": 1.0, "cover": 1.0}, "dive_r": {"dive": 1.0}, "dive_l": {"dive": -1.0}, "dive_half_r": {"dive": 0.5}, "dive_half_l": {"dive": -0.5}, "stack_half_r": {"dive": 0.5, "kick": 1.0, "st": 6}, "stack_half_l": {"dive": -0.5, "kick": -1.0, "st": 6},
	"stack_r": {"dive": 1.0, "kick": 1.0, "st": 6}, "stack_l": {"dive": -1.0, "kick": -1.0, "st": 6}, "reach_r": {"limb": Vector2(0.5, 0.0)}, "reach_l": {"limb": Vector2(-0.5, 0.0)}}


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	await process_frame
	var lines: Array[String] = ["  \"_about\": \"Made by tools/goalie_shapes.gd. Where a goalie's joints are in each pose: %s\"" % ", ".join(GoalieBody.JOINTS)]
	for p: String in POSES:
		var f := Figure.new(); f.is_goalie = true; f.person = {"height": GoalieBody.TALL}; root.add_child(f)
		var keep := {"st": 0, "t": 9.0, "way": 0.0, "grab": null, "throw": 9.0, "knees": 0.0, "kick": 0.0, "dive": 0.0, "cover": 0.0, "post": 0.0, "wide": 0.0, "alert": 1.0, "still": true}
		var limb: Vector2 = POSES[p].get("limb", Vector2.ZERO)
		for k: String in POSES[p]:
			if k != "limb": keep[k] = POSES[p][k]
		var sum := PackedVector3Array(); sum.resize(GoalieBody.JOINTS.size()); var n := 0
		for t in 420:
			f.pose({"pos": Vector2.ZERO, "face": 0.0, "vel": Vector2.ZERO, "st": 0, "ball": null, "windup": 0.0, "golf": false, "swing": "", "age": 9.0, "delay": 0.0, "push": 0.0, "has": false, "side": 1.0,
				"rise": false, "hop": 0.0, "hit": false, "high": null, "look": Vector3(6, 0.1, 0), "cheer": 0.0, "limb": limb, "keep": keep}, 1.0 / 60.0)
			if t < 60: continue
			n += 1
			var at := func(b: String) -> Vector3: return f._now[f._id[b]].origin
			var all: Array[Vector3] = [at.call("pelvis"), (at.call("upperarm_l") + at.call("upperarm_r")) * 0.5, at.call("head"), at.call("upperarm_l"), at.call("upperarm_r"), at.call("thigh_l"), at.call("thigh_r"), at.call("calf_l"), at.call("calf_r"), at.call("foot_l"), at.call("foot_r")]
			for j in all.size(): sum[j] += all[j]
		var list: Array[String] = []
		for v in sum: list.append("[%.3f, %.3f, %.3f]" % [v.x / n, v.y / n, v.z / n])
		lines.append("  \"%s\": [%s]" % [p, ", ".join(list)])
	var file := FileAccess.open("res://data/goalie_body.json", FileAccess.WRITE)
	file.store_string("{\n" + ",\n".join(lines) + "\n}\n"); file.close()
	print("GOALIE SHAPES written, ", POSES.size(), " poses"); quit()
