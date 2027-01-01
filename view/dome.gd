class_name Dome
extends MeshInstance3D
## The glass over the rink in some of the silly modes. The same shape as Sim.dome_top, so the ball comes off what you see.

const AROUND := 24                       # points to a corner
const UP := 14


func _init(high: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var many := 0
	for row in UP + 2:
		var t := maxi(row - 1, 0) / float(UP) * PI * 0.5
		var y := Rink.BOARD_H if row == 0 else Rink.GLASS_TOP + high * sin(t)
		var d := Rink.HALF_WID * (1.0 - cos(t)) - 0.04
		many = 0
		for p in _ring(d):
			st.set_uv(Vector2(float(many), t / (PI * 0.5)))
			st.add_vertex(Vector3(p.x, y, p.y))
			many += 1
	for row in UP + 1:
		for k in many - 1:
			var i := row * many + k
			for v: int in [i, i + many, i + 1, i + 1, i + many, i + many + 1]:
				st.add_index(v)
	st.generate_normals()
	mesh = st.commit()
	material_override = Figure.shader_mat("dome", {"around": load("res://assets/arena/around.hdr"), "top": Rink.GLASS_TOP})
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The boards' outline this far in from them, the same number of points every time.
func _ring(d: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var r := maxf(Rink.CORNER - d, 0.0)
	var mid := Vector2(Rink.HALF_LEN - d - r, Rink.HALF_WID - d - r)
	var signs: Array[Vector2] = [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	for q in 4:
		for s in AROUND + 1:
			out.append(mid * signs[q] + Vector2.from_angle(PI * 0.5 * (q + float(s) / AROUND)) * r)
		var to := mid * signs[(q + 1) % 4] + Vector2.from_angle(PI * 0.5 * (q + 1)) * r
		var from := out[out.size() - 1]
		for s in range(1, 12):                           # the straight bits in pieces too, for the seams
			out.append(from.lerp(to, s / 12.0))
	out.append(out[0])
	return out
