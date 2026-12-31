class_name Netting
extends Node3D
## One goal. The frame stands still, the netting bulges where the ball hits it, swings back and settles.
## Only for the picture: the game itself (Sim._ball_net) just stops the ball there.

const SQUARES := 11.0                    # squares of netting per picture unit
static var num: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/goals.json")).netting
static var _string: ImageTexture
var _mat: ShaderMaterial
var frame: MeshInstance3D
var _at := Vector3.ZERO                  # here: x behind the goal line, y up, z across
var _push := Vector3.ZERO                # how far out it goes at most
var _t := 9.0                            # since it was hit
var off := Vector3.ZERO                  # see stand()
var _side := 1.0
var _top := 1.0                          # what makes the first swing go exactly that far


func _init(s: float) -> void:
	_side = s
	stand(Vector3.ZERO)
	var w: float = TAU / num.swing
	var peak := atan(w / float(num.calm)) / w
	_top = 1.0 / (sin(w * peak) * exp(-peak * float(num.calm)))
	var gear := (load("res://assets/models/gear.glb") as PackedScene).instantiate()
	for nm: String in ["NetFrame", "Netting"]:
		var mi: MeshInstance3D = gear.find_child(nm, true, false)
		mi.get_parent().remove_child(mi)
		mi.owner = null
		add_child(mi)
		if nm == "NetFrame":
			var red := Shapes.mat(_paint("frame"), 0.35)
			red.clearcoat_enabled = true
			mi.material_override = red
			frame = mi
		else:
			_mat = Figure.shader_mat("netting", {"string_tex": _mesh_picture(), "squares": SQUARES, "tight": num.tight, "paint": _paint("string")})
			mi.material_override = _mat
			mi.extra_cull_margin = 0.5
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gear.free()



static func _paint(what: String) -> Color:
	return Color(num[what][0], num[what][1], num[what][2])


## The ball has hit it here, going this fast (both in the rink).
func hit(ball: Vector3, going: Vector3) -> void:
	var p := to_local(ball)
	var v := basis.inverse() * going
	var wide := Rink.GOAL_HALF + Rink.POST_R
	var top := Rink.GOAL_H + Rink.POST_R
	var deep := Rink.net_depth(p.y)
	var gaps := [absf(p.x - deep), absf(absf(p.z) - wide), absf(p.y - top)]      # which side of the net is it
	var out := Vector3.RIGHT
	var at := Vector3(deep, p.y, p.z)
	if gaps[1] < gaps[0] and gaps[1] <= gaps[2]:
		out = Vector3(0, 0, signf(p.z))
		at = Vector3(p.x, p.y, signf(p.z) * wide)
	elif gaps[2] < gaps[0]:
		out = Vector3.UP
		at = Vector3(p.x, top, p.z)
	var hard := v.dot(out)
	var far := clampf(absf(hard) * float(num.give), num.least, num.most)
	if _t < 0.6 and _push.length() * exp(-_t * float(num.calm)) > far:       # still swinging from a harder one
		return
	_at = at
	_push = (out * signf(hard) + (v - out * hard).limit_length(absf(hard) * 0.5) / maxf(absf(hard), 0.1) * 0.5).normalized() * far
	_t = 0.0


func swing() -> float:
	return 0.0 if _t > 1.6 else sin(TAU * _t / float(num.swing)) * exp(-_t * float(num.calm)) * _top


## How far the ball there is carried along with the netting.
func give(ball: Vector3) -> Vector3:
	if _t > 1.0:
		return Vector3.ZERO
	var near := maxf(to_local(ball).distance_to(_at) - 0.1, 0.0)
	var on := smoothstep(0.0, 0.22, _at.y) * smoothstep(0.0, 0.28, _at.x) if _at.y < 1.5 else 1.0      # tied to the ice and the posts
	return basis * _push * maxf(swing(), 0.0) * exp(-near * near * 22.0) * on


# ---------------------------------------------------------------- where the string really is
## The game takes the net for a simple box. The one on screen sags and bulges, and the ball is drawn a bit big: it stuck out through the
## string (playtest, R42). So it's drawn just clear of it. Same shape as sheet(), wall() and roof() in tools/blender/gear.py, same bulge as netting.gdshader.
const BIG := 0.0876 + 0.012              # the ball as it's drawn, and the string
const ROWS := 16
const COLS := 48
static var _wall: Array[PackedVector3Array] = []      # from the ice up, each one round the back from post to post


static func _hang() -> void:
	var w := Rink.GOAL_HALF + Rink.POST_R
	var top := Rink.GOAL_H + Rink.POST_R
	var deep := Rink.GOAL_DEPTH
	for j in ROWS + 1:
		var v := float(j) / ROWS
		var row := PackedVector3Array()
		for i in COLS + 1:
			var s := float(i) / COLS * 2.0 - 1.0
			var a := absf(s)
			var here := lerpf(deep, Rink.GOAL_DEPTH_TOP, v)
			var q := Vector2(here * (1.0 - a) * 3.0, signf(s) * w)
			if a <= 0.6667:
				q = Vector2(here + 0.04 * sin(PI * v) * (1.0 - pow(minf(a * 1.5, 1.0), 4.0)), signf(s) * w * minf(a * 1.5, 1.0))
			row.append(Vector3(q.x, v * (top - 0.01), q.y))
		_wall.append(row)


func _bulged(p: Vector3, push: Vector3, on_top: bool) -> Vector3:
	var loose := smoothstep(0.0, 0.28, p.x) * smoothstep(0.0, 0.22, p.y) * smoothstep(0.0, 0.25, 1.53 - p.y) * smoothstep(0.0, 0.25, Vector2(1.0 - 0.163 * p.y - p.x, 1.082 - absf(p.z)).length())
	if on_top:
		loose = smoothstep(0.0, 0.16, p.x) * smoothstep(0.0, 0.16, 0.75 - p.x) * smoothstep(0.0, 0.20, 1.0 - absf(p.z))
	var d := p.distance_squared_to(_at)
	return p + push * loose * (0.72 * exp(-d * float(num.tight)) + 0.28 * exp(-d * float(num.tight) * 0.18))


## Where to draw a ball that's here (in the rink), so no bit of it sticks through. `real` = where it is in the game: that says which side of the net it's on.
func clear(drawn: Vector3, real: Vector3) -> Vector3:
	var p := to_local(drawn)
	var top := Rink.GOAL_H + Rink.POST_R
	if p.x < 0.02 or p.x > 1.7 or absf(p.z) > 1.6 or p.y > top + 0.5:
		return drawn
	if _wall.is_empty():
		_hang()
	var g := to_local(real)
	var in_it := g.x > 0.0 and g.x < Rink.net_depth(g.y) and absf(g.z) < Rink.GOAL_HALF + Rink.POST_R and g.y < top
	var way := -1.0 if in_it else 1.0
	var push := _push * swing()
	for _n in 3:
		var was := p
		if p.x < Rink.GOAL_DEPTH_TOP + (0.0 if in_it else 0.05) and absf(p.z) < Rink.GOAL_HALF and (in_it or g.y > top):      # the roof
			var v := clampf(p.x / (Rink.GOAL_DEPTH_TOP), 0.0, 1.0)
			var u := clampf(p.z / (Rink.GOAL_HALF + Rink.POST_R) * 0.5 + 0.5, 0.0, 1.0)
			var roof := _bulged(Vector3(p.x, top - 0.015 - 0.05 * sin(PI * v) * sin(PI * u), p.z), push, true).y
			p.y = minf(p.y, roof - BIG) if in_it else maxf(p.y, roof + BIG)
		if in_it or g.y < top:                       # and all the way round
			var h := clampf(p.y / (top - 0.01), 0.0, 1.0) * ROWS
			var j := mini(int(h), ROWS - 1)
			var here := Vector2(p.x, p.z)
			var best := 9.0
			var from := Vector2.ZERO
			var out := Vector2.RIGHT
			var at_i := 1
			var last := Vector2.ZERO
			for i in COLS + 1:
				var low := _wall[j][i]
				var high := _wall[j + 1][i]
				var q3 := _bulged(low.lerp(high, h - j), push, false)
				var q := Vector2(q3.x, q3.z)
				if i > 0:
					var on := Geometry2D.get_closest_point_to_segment(here, last, q)
					var d := on.distance_squared_to(here)
					if d < best and q != last:
						best = d
						from = on
						out = Vector2((q - last).y, -(q - last).x).normalized()
						at_i = i
				last = q
			var low2 := _bulged(_wall[j][at_i], push, false)
			var high2 := _bulged(_wall[j + 1][at_i], push, false)
			var lean := Vector2(high2.x - low2.x, high2.z - low2.z).dot(out) / (high2.y - low2.y)      # it slopes
			var gap := (here - from).dot(out) * way - BIG * sqrt(1.0 + lean * lean)
			if gap < 0.0 and best < 0.36:
				p.x -= out.x * gap * way
				p.z -= out.y * gap * way
		p.y = maxf(p.y, minf(was.y, 0.0876))
		if p.distance_squared_to(was) < 0.000001:
			break
	return to_global(p)


## For a replay: how it was, and back to it.
func state() -> Array:
	return [_at, _push, _t, off]


func put(was: Array, more := 0.0) -> void:
	_at = was[0]
	_push = was[1]
	_t = was[2] + more
	stand(was[3] if was.size() > 3 else Vector3.ZERO)      # goals saved before 0.47 don't have it
	show_it()


## Off its pegs: how far it has slid along and across the rink, and turned.
func stand(at: Vector3) -> void:
	off = at
	position = Vector3(_side * Rink.GOAL_X + at.x, 0, at.y)
	rotation.y = (0.0 if _side > 0.0 else PI) - at.z


func step(dt: float) -> void:
	_t = minf(_t + dt, 9.0)


func show_it(more := 0.0) -> void:
	var t := _t
	_t += more
	_mat.set_shader_parameter(&"at", _at)
	_mat.set_shader_parameter(&"push", _push * swing())
	_mat.set_shader_parameter(&"since", _t)
	_mat.set_shader_parameter(&"tremble", 0.0 if _t > 1.6 else float(num.tremble) * _push.length() / float(num.most) * exp(-_t * 4.0) * minf(_t * 12.0, 1.0))
	_t = t


## One square of netting, with see-through middle.
static func _mesh_picture() -> ImageTexture:
	if _string == null:
		var im := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var d := minf(minf(x, 63 - x), minf(y, 63 - y))
				im.set_pixel(x, y, Color(1, 1, 1, clampf(5.0 - d, 0.0, 1.0)))
		im.generate_mipmaps()
		_string = ImageTexture.create_from_image(im)
	return _string
