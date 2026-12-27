class_name Netting
extends Node3D
## One goal. The frame stands still, the netting bulges where the ball hits it, swings back and settles.
## Only for the picture: the game itself (Sim._ball_net) just stops the ball there.

const SQUARES := 11.0                    # squares of netting per picture unit
static var num: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/goals.json")).netting
static var _string: ImageTexture
var _mat: ShaderMaterial
var _at := Vector3.ZERO                  # here: x behind the goal line, y up, z across
var _push := Vector3.ZERO                # how far out it goes at most
var _t := 9.0                            # since it was hit
var _top := 1.0                          # what makes the first swing go exactly that far


func _init(s: float) -> void:
	position = Vector3(s * Rink.GOAL_X, 0, 0)
	rotation.y = 0.0 if s > 0.0 else PI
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
			var red := Shapes.mat(Color(0.72, 0.03, 0.04), 0.28)
			red.clearcoat_enabled = true
			mi.material_override = red
		else:
			_mat = Figure.shader_mat("netting", {"string_tex": _mesh_picture(), "squares": SQUARES, "tight": num.tight})
			mi.material_override = _mat
			mi.extra_cull_margin = 0.5
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gear.free()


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


## For a replay: how it was, and back to it.
func state() -> Array:
	return [_at, _push, _t]


func put(was: Array, more := 0.0) -> void:
	_at = was[0]
	_push = was[1]
	_t = was[2] + more
	show_it()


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
