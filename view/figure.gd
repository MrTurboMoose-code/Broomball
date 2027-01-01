class_name Figure
extends Node3D
## A person: a real body with bones (built in Blender, see tools/blender), posed by code from what the game says.
## Feet plant and push off, hands hold the shaft, the head follows the ball. The broom part decides where the broom goes; the body follows it.

const BALL_R := 0.08       # as drawn
const HEAD_T := 0.04       # half the broom head's thickness
const BELOW := 0.07        # how much of the broom head is past its middle
const END := 0.05          # the top hand sits this far from the end of the handle
const ONE_HAND := [0.26, 0.04]      # carrying the ball with one hand: this far down from the end of the handle, for a ball close by and one far ahead
const SLANT_ONE := 0.95     # and the handle lies more along the palm
const BODIES := {"m": "res://assets/models/player_m.glb", "f": "res://assets/models/player_f.glb", "g": "res://assets/models/player_g.glb"}

var shirt := Color(0.1, 0.35, 0.75)
var trim := Color(0.93, 0.94, 0.96)
var number := 0
var is_goalie := false
var role := "player"       # player, ref, coach, bench (a player without a broom)
var team_short := ""
var look := {}               # the team's stripes, helmet, pants and logo (Wardrobe.team)
var person := {}             # who they are: gear, body, skin
var called := ""
var letter := ""            # C for the captain, A for the assistants
var stepped := false       # true on frames where a shoe lands
const HINGE := 0.65         # how much of a bend is at the hips; the rest is the back rounding
const HANDS_FAST := 6.5    # metres a second, seen from the chest
const HANDS_SWING := 13.0
const ELBOW_FAST := 4.2
const HEAD_FAST := 7.0     # the broom head, on its way to somewhere
const TURN_FALL := 24.0    # tumbling
const KNEE_TURN := 9.0      # getting up: how fast a knee swings round (radians a second)
const KNEE_FAST := 5.0      # and how fast it goes (m/s)
const HEAD_GET_UP := 16.0  # getting up off the ice
const HEAD_ON_BALL := 13.0 # and while it's playing the ball
const HEAD_JAB := 24.0     # and poking at it
const TURN_FAST := 9.0     # how fast the handle turns, radians a second
const TURN_ON_BALL := 16.0
const HEAD_SWING := 48.0
var touch_gap := 9.0       # how far the broom head is from the ball's surface, for the tests

var _sk: Skeleton3D
var _model: Node3D
var _body := ""
static var brooms := ""                 # "corn" in Classic: everybody but the goalies has one of those
var _shaft: MeshInstance3D
var _head: MeshInstance3D
var _blocker: MeshInstance3D
var _broom := ""             # which head and shaft are loaded
var _long := 1.17            # the broom, from the end of the handle to the middle of its head: a real length, whoever holds it
var _wide := 0.34            # how far apart this person holds their hands
var _apart := 0.34           # and right now: together for a big swing
var low_down := 0.0          # and how far down the handle the low hand really is, 0 to 1
var butt_out := 0.0          # how much of the handle sticks out past where the top hand belongs, for the tests
var _reach_l := 0.95         # from between the hands to the broom head
enum Hold { BOTH, CARRY, REACH }      # both hands, one hand beside the hip, or one hand at the very end to reach far
var _way := Hold.BOTH
var _way_t := 9.0            # how long already
var _slack := 0.0            # 1 = off duty: upright, the broom hanging from one hand
var _gait := {"pace": 1.0, "bob": 1.0, "hips": 1.0, "arms": 1.0, "roll": 0.0, "stoop": 0.0, "drag": false}      # how this person walks and runs, a bit different for everybody
var _easy := 0.5             # how readily this person runs with one hand on it, 0 to 1
var _on: Array[float] = [1.0, 1.0]      # how much each hand is on the broom
var _near: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]      # where each hand is, from its shoulder
var _thumb_way := -1.0       # the top thumb points up the handle, or toward the broom head (big swings)
var _aside: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]      # how far each loose hand is steering round the hips and legs
var _hand_was: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY]      # how each hand was turned, seen from the chest
const THUMB_SURE := 0.15
var _ball_was := Vector3.INF
var _step_was: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _lifts := false          # scooping
var _one_knee := 0.0         # a hand pass: that much on one knee, the other foot stays flat (playtest, R47)
var _knee_bend := 0.0        # and bent over the broom while they are
var _knee_up := 0.0          # a golf swing: the front knee comes up, and they step into it
var _scoops := 0.0           # bent right over to get the broom under the ball
var _sweeps := 0.0           # bent down to a wrist shot or a pass, and staying down as the broom goes after it (playtest, R47)
var _low_grip := 0.5         # how far down the handle this person takes hold for those
var _draws := 0.0            # over the dot for a face-off: feet wide, low hand well down the handle
var _thumb_t := 0.0          # how long the other way has been better
var _thumb_at := Vector3.UP  # and where it points now, seen from the chest
var _plant := 0.0            # feet set for a big swing: one ahead, one behind
var _phase := 0.0
var _fall_way := 0.0            # falling: which way, 0 = on their face, half a turn = on their back
var _fall_no := 0             # and which version of it
var _fall_t := 0.0
var _diving := false           # that's a dive, not a fall
var _up_from := Vector3.ZERO   # where the hips were when they started getting up from one
var _up_x := 0.0
var _up_at := Vector2.ZERO     # the same after a fall, and where on the ice that was
var _rises := 0.0              # getting up off the ice, 0 to 1
var _on_back := false
var _knee_at: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _knee_way: Array[Vector3] = [Vector3.RIGHT, Vector3.RIGHT]      # which way each knee points, so it can swing round and not jump
var landed := false            # true on the frame a dive hits the ice
## Six ways to dive. lift: how high the hips get, roll: how far over they end up, apart: how wide the legs are, tuck: one knee drawn up, heel: how much the feet
## whip up as the chest lands, arch: chest held up, nose: chest lands that much before the hips, drive: how high the front knee comes at the push-off, leg: which one pushes.
const DIVES: Array[Dictionary] = [
	{"lift": 0.34, "roll": 0.10, "apart": 0.16, "tuck": 0.0, "heel": 0.9, "arch": 0.34, "nose": 0.16, "drive": 0.30, "leg": 0},
	{"lift": 0.20, "roll": 0.62, "apart": 0.10, "tuck": 0.8, "heel": 0.3, "arch": 0.12, "nose": 0.04, "drive": 0.40, "leg": 1},
	{"lift": 0.44, "roll": -0.12, "apart": 0.42, "tuck": 0.0, "heel": 0.6, "arch": 0.42, "nose": 0.22, "drive": 0.22, "leg": 1},
	{"lift": 0.24, "roll": -0.58, "apart": 0.14, "tuck": 0.5, "heel": 0.5, "arch": 0.16, "nose": 0.08, "drive": 0.36, "leg": 0},
	{"lift": 0.12, "roll": 0.24, "apart": 0.22, "tuck": 1.0, "heel": 0.2, "arch": 0.24, "nose": -0.06, "drive": 0.16, "leg": 1},
	{"lift": 0.38, "roll": -0.28, "apart": 0.30, "tuck": 0.25, "heel": 1.0, "arch": 0.28, "nose": 0.18, "drive": 0.44, "leg": 0}]
static var falls: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/falls.json"))
var _tumble := {}              # which way of falling this is, from data/falls.json. Empty = straight over
var _spin_to := 0.0            # and how far round it turns them (radians)
var _spun := 0.0               # so far
var _landed_t := 0.0           # since they hit the ice
var _lid_off: Array[MeshInstance3D] = []
const LAND := 0.30             # seconds from the push-off to the ice
var limp: Limp                # knocked out: from here on the body falls by itself
var _limp_was := Vector2.ZERO
var _limp_at := Transform3D.IDENTITY      # where this figure was when that began
var _flat := 0.0           # how much of the body is lying down (sitting on the ice is not)
var _crouch := 0.3
var _tip := Vector3(0.8, 0.1, 0.4)
var _lean := Vector2.ZERO
var _last_v := Vector2.ZERO
var _fall := 0.0
var _down := 0.0           # 0 standing, 1 on the knees
var _press := 0.0          # up against the boards after a hit
var _pushed := 0.0         # hand pass: 0 = the ball is out by the free hand, 1 = over by the broom
var _low := 0.0            # and bent right down to it
var _ext := [Vector3.ZERO, Vector3.ZERO]      # how far the hands and the broom went out for the ball, on top of the swing
var _around := 0.0         # how far round a golf swing has gone, degrees
var _charge := 0.0
var placed := 0            # how often that happened
var _skid := 0.0           # sliding to a stop: feet planted, leaning back against it
var _go := 0.0             # 0 standing, 1 running
var _look := Vector2.ZERO  # head turn and nod
var _stretch := 0.0        # extra bend when the hands can't reach
var _turn := 0.0
var _cheer := 0.0
var _breath := 0.0
var _beat := 0.0            # their own time, so slow motion slows everything
var _size := 1.0           # how tall next to the model
var _m := 1.0              # -1 for people who shoot left: the whole body is worked out right-handed, then mirrored
var beside: Array[Figure] = []      # people close enough for the broom to bump into
var _shove := Vector3.ZERO  # how far the hands had to go to keep the handle out of somebody
var _fat := 0.0            # how much further out the clothes sit
var _elbow: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _head_at := Vector3.ZERO      # where the broom head was drawn last time
var _handle := Vector3.DOWN       # which way the handle pointed
var _head_go := 0.0               # and how fast it was moving
var _held := Vector3.ZERO   # where the hands ended up last frame, seen from the chest
var _grip := Vector3(0.34, -0.36, 0.1)      # where the hands are, seen from the chest
var _pole: Array[Vector3] = [Vector3(-0.25, -1.0, -0.5), Vector3(-0.25, -1.0, 0.5)]      # which way each elbow points, seen from the chest
var _free: Array[Vector3] = [Vector3(0.1, -0.5, 0.0), Vector3(0.1, -0.5, 0.0)]            # hands that aren't on a broom, seen from their shoulder
var _first := true
# goalies
var _knees := 0.0          # down on both knees
var _dive := 0.0           # stretched out along the ice, - or + for the side
var _cover := 0.0          # curled over the ball
var _kick := 0.0           # a leg thrown out to the side
var _post := 0.0           # one knee down, against that post
var _big := 0.0            # arms spread to fill the net
var _body_of := {}          # what GoalieBody needs to know, so the leap and the legs are the same as the ones the ball hits
var _stack := 0.0          # how much of a dive is feet first
var _saved := 9.0          # seconds since a save, for what they do after it
var _save_at := Vector2.ZERO      # which side it was on (+ = the broom hand) and how high
var _save_no := 0
var _save_w := 0.0         # and how much of that is showing
var _still := false        # no swaying: tools/goalie_shapes.gd is measuring
# goalies are never quite still
var _clock := 0.0          # their own time, for swaying and tapping
var _alert := 0.0          # 0 = the ball is far away, 1 = it's right here
var _reach := Vector2.ZERO # where the save is, with a bit of spring in it
var _reach_v := Vector2.ZERO
var _sway := 0.0           # weight on one foot or the other
var _step := 0.0           # sidestepping: which part of the step
var _slide := 0.0          # and how fast, + is to their right
var _first_up := 1.0       # which knee comes up first
var _mimic: Mimic
var _sad := 0.0
var _slump := 0.0          # just let one in
var _throw := 9.0          # since they threw it out
var _set: Array = []       # where their hands go this frame

# the skeleton at rest, in this figure's directions (x ahead, y up, z right)
var _id := {}
var _up := PackedInt32Array()
var _rest: Array[Transform3D] = []
var _now: Array[Transform3D] = []
var _hold := {}            # finger curl
var _rest_in: Array[Transform3D] = []      # the rest pose turned inside out, worked out once
var _turn_in: Array[Basis] = []
var _sent := PackedInt32Array()            # the bones that move
const C := Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0))     # skeleton directions to figure directions
var _ci := C.inverse()
var _hip_h := 0.95
var _thigh := 0.45
var _shin := 0.45
var _uarm := 0.27
var _farm := 0.27
var _ankle := 0.08

static var _looks := {}
static var _mats := {}


static func looks() -> Dictionary:
	if _looks.is_empty():
		_looks = JSON.parse_string(FileAccess.get_file_as_string("res://data/looks.json"))
	return _looks


func _ready() -> void:
	_dress()


func _kind() -> String:
	if is_goalie:
		return "g"
	return person.body if person.has("body") else Teams.body_by_name(called)


## Load the right body and put the uniform on it.
func _dress() -> void:
	var k := _kind()
	if k != _body:
		if _model:
			_model.queue_free()
		_body = k
		_model = _bare(k).instantiate()
		_model.transform = Transform3D(C, Vector3.ZERO)
		add_child(_model)
		_sk = _model.find_child("Skeleton3D", true, false)
		(_model.find_child("Jersey", true, false) as MeshInstance3D).mesh = load("res://assets/models/jersey_%s.res" % k)
		_bones()
	var own: Dictionary = person.get("gear", {})
	var broom := "%s %s" % [own.get("head", "teardrop"), own.get("shaft", "aluminum")]
	if brooms == "corn" and not is_goalie:
		broom = "corn wood"
	if role == "player" and broom != _broom:
		_broom = broom
		for old: MeshInstance3D in [_shaft, _head, _blocker]:
			if old:
				old.queue_free()
		var gear := (load("res://assets/models/gear.glb") as PackedScene).instantiate()
		_shaft = _take(gear, "Shaft_" + broom.get_slice(" ", 1))
		if broom.begins_with("corn"):
			_head = Corn.head()
			add_child(_head)
		else:
			_head = _take(gear, "Head_" + broom.get_slice(" ", 0))
		if is_goalie:
			_blocker = _take(gear, "Blocker")
		gear.free()
	_m = -1.0 if person.get("shoots", "R") == "L" and role == "player" else 1.0
	_size = 1.0
	if person.has("height"):
		_size = float(person.height) / 100.0 / (_at0("head").y + 0.215)
	scale = Vector3.ONE * _size
	var b: Dictionary = Teams.gear().broom
	_long = lerpf(b.short, b.long, smoothstep(float(b.from), float(b.to), float(person.get("height", 178)))) / _size - BELOW
	var way := fposmod(number * 0.37 + called.length() * 0.21, 1.0)      # everybody has their own way of holding it
	_wide = lerpf(b.hands[0], b.hands[1], way)
	_low_grip = lerpf(b.sweep[0], b.sweep[1], way) * _long
	_easy = fposmod(number * 0.61 + called.length() * 0.17, 1.0)
	var own_way := func(k: int) -> float: return fposmod(sin(number * 12.9898 + called.length() * 7.13 + k * 78.233) * 43758.5453, 1.0) * 2.0 - 1.0
	_gait = {"pace": 1.0 + 0.09 * own_way.call(1), "bob": 1.0 + 0.45 * own_way.call(2), "hips": 1.0 + 0.55 * own_way.call(3), "arms": 1.0 + 0.30 * own_way.call(4),
		"roll": 0.030 + 0.030 * own_way.call(5), "stoop": 0.05 * own_way.call(6), "drag": own_way.call(7) > 0.1}
	_fat = _bulk()
	_paint()


static var _bodies := {}

## The body without shoes and face guards on. Every body comes with all kinds, and even hidden ones take graphics memory for each person (D322): _wear puts on what they wear.
static func _bare(k: String) -> PackedScene:
	if not _bodies.has(k):
		var all := (load(BODIES[k]) as PackedScene).instantiate()
		for mi: MeshInstance3D in all.find_children("*", "MeshInstance3D", true, false):
			if str(mi.name).begins_with("Shoes_") or str(mi.name) in ["Visor", "VisorRim", "Shield", "ShieldRim", "Cage"]:
				mi.set_meta("shape", mi.mesh)
				mi.mesh = null
		all.scene_file_path = ""
		_bodies[k] = PackedScene.new()
		(_bodies[k] as PackedScene).pack(all)
		all.free()
	return _bodies[k]


## How much bigger or smaller round than usual for their height, in metres.
func _bulk() -> float:
	return Teams.roundness(person, 23.8 if _body == "f" else 26.0)


func _take(from: Node, nm: String) -> MeshInstance3D:
	var mi: MeshInstance3D = from.find_child(nm, true, false)
	mi.get_parent().remove_child(mi)
	mi.owner = null
	add_child(mi)
	return mi


## Where the head is now, in the world.
func head_at() -> Vector3:
	return _sk.global_transform * _sk.get_bone_global_pose(_sk.find_bone("head")).origin


static func shader_mat(path: String, vals: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://view/shaders/%s.gdshader" % path)
	for k: String in vals:
		m.set_shader_parameter(k, vals[k])
	return m


static func skin_mat(which: String) -> StandardMaterial3D:
	if not _mats.has(which):
		var m := StandardMaterial3D.new()
		m.roughness = 0.5
		m.vertex_color_use_as_albedo = true                    # shade from the lids and lips
		if which.begins_with("eye"):
			m.albedo_texture = load("res://assets/look/%s" % which)
			m.roughness = 0.16
			m.albedo_color = Color(0.88, 0.85, 0.83)
		elif which == "teeth":
			m.roughness = 0.35
			m.albedo_color = Color(0.86, 0.83, 0.77)
		_mats[which] = m
	return _mats[which]


const CLOTH_PULL := 150.0                # how hard loose cloth is pulled back into place, and how fast it stops swinging
const CLOTH_CALM := 9.0
const CLOTH_MOST := 0.12                 # metres
var _jersey: ShaderMaterial
var _drape := Vector3.ZERO
var _drape_v := Vector3.ZERO
var _air := randf() * 20.0


## The loose parts of the jersey lag behind, swing past and settle. Bent over or lying down, they hang toward the ice.
func _hang(vel: Vector2, dt: float) -> void:
	if _jersey == null or dt <= 0.0:
		return
	var speed := vel.length()
	var spine := _spin("spine_02").y
	var low := (Vector3.DOWN + spine * spine.y) * 0.075                    # the part of "down" that isn't along the back
	var stride := Vector3(0.0, 0.0, cos(_phase * TAU)) * minf(speed / 7.0, 1.0) * 0.028 * _go
	low.z *= _m
	_air = fmod(_air + dt, 600.0)
	var here := global_transform.basis.orthonormalized()
	var want := here * (low + stride) - Vector3(vel.x, 0, vel.y) * 0.0115
	var left := minf(dt, 0.05)
	while left > 0.0:                                                     # small steps, so it can't blow up on a slow PC
		var h := minf(left, 0.012)
		_drape_v += ((want - _drape) * CLOTH_PULL - _drape_v * CLOTH_CALM) * h
		_drape += _drape_v * h
		left -= h
	_drape = _drape.limit_length(CLOTH_MOST)
	_jersey.set_shader_parameter(&"spine_a", _ci * (_now[_id.pelvis] as Transform3D).origin)
	_jersey.set_shader_parameter(&"spine_b", _ci * (_now[_id.neck_01] as Transform3D).origin)
	_jersey.set_shader_parameter(&"drape", _sk.global_transform.basis.orthonormalized().inverse() * _drape)
	_jersey.set_shader_parameter(&"bent", clampf(_spin("spine_03").y.angle_to(_spin("pelvis").y) * 0.13 / 0.45, 0.0, 0.3))
	_jersey.set_shader_parameter(&"flap", Vector2(_air, clampf(speed * 0.0015 + _drape_v.length() * 0.007, 0.0, 0.014)))


func _paint() -> void:
	var ref := role == "ref"
	var cloth := load("res://assets/look/cloth_n.jpg")
	var wrinkle := load("res://assets/look/wrinkle_n.jpg")
	var nylon := load("res://assets/look/nylon_n.jpg")
	var plastic := load("res://assets/look/plastic_n.jpg")
	var rubber := load("res://assets/look/rubber_n.jpg")
	var dark := Color(0.035, 0.04, 0.055)
	if look.is_empty():
		look = Wardrobe.team({"short": team_short, "shirt": "#" + shirt.to_html(false), "trim": "#" + trim.to_html(false)})
	var who := person if not person.is_empty() else {"name": called, "number": number}
	var g := Wardrobe.gear(who, shirt, trim, Color(look.helmet as String))
	if ref:
		g.merge({"lid_c": Color(0.03, 0.032, 0.038), "face": "visor", "shoe_c": Color(0.03, 0.03, 0.035), "trim_c": Color(0.08, 0.08, 0.09), "sole_c": Color(0.04, 0.04, 0.045)}, true)
	elif is_goalie:
		g.face = "cage"
	var jersey := shader_mat("jersey", {"crest_up": float(look.get("crest_up", 0.03)) + ((0.035 if look.has("crest_up") else 0.045) if is_goalie else 0.0), "crest_size": float(look.get("crest_size", 1.0)), "hem": 0.95 if is_goalie else 0.42, "shirt": shirt, "trim": trim, "dark": Color(look.third as String) if look.has("third") and not ref else dark, "neck": Color(look.neck as String) if look.has("neck") and not ref else trim, "style": int(look.stripes), "referee": ref, "plain": role == "coach", "folds": load("res://assets/look/folds.png"), "knit": load("res://assets/look/knit.png"), "turned": 1.0 if (number + called.length()) % 2 else -1.0, "creased": 0.85 + 0.3 * fposmod(number * 0.37, 1.0), "bulk": _bulk(),
		"base_z": _hip_h - 0.14, "shoulder_z": _rest[_id.upperarm_l].origin.y - 0.02, "arm_line": Vector4(absf(_rest[_id.upperarm_l].origin.z), _rest[_id.upperarm_l].origin.y, absf(_rest[_id.lowerarm_l].origin.z), _rest[_id.lowerarm_l].origin.y)})
	_jersey = jersey
	if look.has("hem") and not ref:
		jersey.set_shader_parameter("hem_words", load("res://assets/crests/%s.png" % look.hem))
	var skins: Array = ["skin_f0.jpg", "skin_f1.jpg", "skin_f0.jpg", "skin_f2.jpg", "skin_f0.jpg"] if _body == "f" else ["skin_m0.jpg", "skin_m1.jpg", "skin_m2.jpg", "skin_m0.jpg", "skin_m1.jpg", "skin_m3.jpg"]
	var hair: Array[Color] = [Color(0.12, 0.07, 0.04), Color(0.45, 0.3, 0.14), Color(0.03, 0.025, 0.02), Color(0.32, 0.13, 0.05), Color(0.6, 0.45, 0.25)]
	var own_hair: Color = hair[int(person.get("hair", number)) % 5]
	var skin_file := _skin_file(skins)
	var photo: Dictionary = person.photo if role != "ref" and role != "coach" and person.get("photo") is Dictionary else {}
	var kind := "g" if is_goalie else _body
	var near := PhotoFace.nearest_skin(photo, kind) if not photo.is_empty() else 0
	if not photo.is_empty():                     # the usual skin closest to the photo, for the neck and ears
		skin_file = "skin_%s%d.jpg" % ["f" if _body == "f" else "m", near]
	var kin: String = {"skin_m2.jpg": "kin_a", "skin_f1.jpg": "kin_a", "skin_m3.jpg": "kin_b", "skin_f2.jpg": "kin_b"}.get(skin_file, "")
	if not photo.is_empty():                     # the photo was measured on the plain head
		kin = ""
	if kin != "" and not person.has("hair"):
		own_hair = hair[2]
	var skin := {"skin": load("res://assets/look/" + skin_file), "grain": wrinkle, "hair": own_hair.darkened(0.3)}
	if not photo.is_empty():
		var on := PhotoFace.wear(photo, kind, near, _m < 0.0)
		if on.is_empty():
			photo = {}
		else:
			own_hair = Color(photo.hair as String)
			skin.hair = own_hair
			skin.merge(on)
	var wire := Color(0.75, 0.77, 0.8) if number % 3 else Color(0.06, 0.06, 0.07)
	var lid := shader_mat("helmet", {"paint": g.lid_c, "grain": plastic, "mark": Color(0.05, 0.05, 0.06) if (g.lid_c as Color).get_luminance() > 0.3 else Color(0.8, 0.82, 0.85), "numbered": role == "player" or role == "bench"})
	if is_goalie:
		var c: Color = g.lid_c
		lid = shader_mat("mask", {"paint": c, "shirt": shirt if absf(shirt.get_luminance() - c.get_luminance()) > 0.12 or shirt.s > 0.4 and c.s < 0.3 else trim, "trim": trim, "kind": Wardrobe.mask(who, team_short), "grain": plastic, "mark": Color(0.05, 0.05, 0.06) if c.get_luminance() > 0.3 else Color(0.8, 0.82, 0.85)})
	var look_of := {
		"Jersey": jersey,
		"Pants": shader_mat("pants", {"cloth": Color(look.pants as String) if not ref else dark, "stripe": trim if trim.get_luminance() > 0.3 else shirt, "plain": ref, "weave": nylon, "wrinkle": wrinkle, "bulk": _bulk() * 0.7, "hip_z": _hip_h}),
		"Gloves": shader_mat("tint", {"base": Color(0.03, 0.03, 0.036), "a": shirt if not ref else dark, "c": Color(0.09, 0.085, 0.08), "rough": 0.7, "grain": nylon, "bump_scale": 14.0, "crisp": 6.0 if is_goalie else 2.5}),
		"Shoes": shader_mat("tint", {"crisp": 3.0, "base": g.shoe_c, "a": g.trim_c, "b": Color(0.72, 0.73, 0.75) if (g.shoe_c as Color).get_luminance() < 0.3 else Color(0.06, 0.06, 0.07), "c": Color(0.022, 0.023, 0.026), "paint": g.sole_c, "rough": 0.6, "grain": rubber}),
		"Helmet": lid,
		"Cage": shader_mat("tint", {"paint": wire, "rough": 0.3, "metal": 0.75, "bump": 0.0}),
		"Strap": shader_mat("tint", {"paint": Color(1, 1, 1), "rough": 0.8, "bump": 0.0}),
		"Tail": shader_mat("tint", {"paint": own_hair, "rough": 0.5, "bump": 1.0, "grain": wrinkle, "bump_scale": 9.0}),
		"Hat": shader_mat("tint", {"paint": shirt, "a": trim, "rough": 0.95, "grain": cloth, "bump_scale": 14.0}),
		"Head": shader_mat("skin", skin), "Eyes": skin_mat("eye_blue.png" if (photo.eyes == "blue" if not photo.is_empty() else number % 3 == 0 and kin == "") else "eye_brown.png"),
		"Brows": hair_mat("brow.png", own_hair.darkened(0.5)), "Lashes": hair_mat("lash.png", Color(0.02, 0.015, 0.012)), "Teeth": skin_mat("teeth")}
	for mi: MeshInstance3D in _sk.find_children("*", "MeshInstance3D", true, false):
		var nm := str(mi.name)
		if is_goalie and nm in ["Strap", "ChinStrap"]:              # what holds the plate at the back on
			_wear(mi, nm == "Strap")
			mi.material_override = shader_mat("tint", {"paint": Color(0.80, 0.77, 0.68), "a": Color(0.93, 0.93, 0.92), "rough": 0.85, "grain": nylon, "bump_scale": 9.0, "crisp": 4.0})
			continue
		if role == "coach" and nm in ["Helmet", "Cage", "Strap", "ChinStrap", "Visor", "VisorRim", "Shield", "ShieldRim"] or nm == "Hat" and role != "coach":
			_wear(mi, false)
			continue
		if nm == "NeckGuard":
			mi.material_override = shader_mat("tint", {"paint": Color(0.035, 0.036, 0.042), "rough": 0.95, "grain": nylon, "bump_scale": 16.0})
			mi.extra_cull_margin = 1.0
			continue
		if nm == "Brows":                                           # a photo brings its own
			mi.visible = photo.is_empty()
		if nm == "Strap" or nm == "ChinStrap":                      # the chin cup goes with a cage
			_wear(mi, (nm == "Strap") == (g.face == "cage"))
			mi.material_override = look_of.Strap
			continue
		if nm.begins_with("Shoes_"):
			_wear(mi, nm == "Shoes_" + str(g.shoes))
			mi.material_override = look_of.Shoes
			continue
		if nm in ["Visor", "VisorRim", "Shield", "ShieldRim", "Cage"]:
			_wear(mi, nm.trim_suffix("Rim").to_lower() == g.face)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if nm != "Cage":
				mi.material_override = _lens() if nm in ["Visor", "Shield"] else look_of.Strap
				mi.extra_cull_margin = 1.0
				continue
		if nm in ["Lashes", "Teeth"]:
			mi.visibility_range_end = looks().faces.far_lashes
		if nm in ["Brows", "Eyes", "Cage", "Lashes", "Teeth"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if look_of.has(nm):
			mi.material_override = look_of[nm]
		mi.extra_cull_margin = 1.0
	_mimic = Mimic.new(_sk, "%s %d" % [called, number], kin, _mimic, _bulk() / (0.045 if _bulk() > 0.0 else 0.024), photo)
	if role != "ref" and role != "coach":
		PrintShop.order(jersey, self)
		PrintShop.order(lid, self)
	if _shaft:
		var metal: float = {"wood": 0.0, "aluminum": 0.35, "carbon": 0.1}[g.shaft]
		_shaft.material_override = shader_mat("tint", {"base": g.shaft_c, "a": g.tape_c, "b": g.band, "rough": 0.5 if g.shaft == "wood" else 0.34, "metal": metal, "coat": 0.6 if g.shaft == "carbon" else 0.0, "bump": 0.0})
		_head.material_override = shader_mat("tint", {"paint": g.head_c, "rough": 0.5, "grain": rubber, "bump": 0.35, "bump_scale": 9.0})
	if _shaft and _broom.begins_with("corn"):
		_shaft.material_override = shader_mat("tint", {"base": Color(0.62, 0.44, 0.24), "a": Color(0.62, 0.44, 0.24), "b": Color(0.50, 0.33, 0.16), "rough": 0.6, "metal": 0.0, "coat": 0.0, "bump": 0.0})
		_head.material_override = Corn.look()
	if _blocker:
		_blocker.material_override = shader_mat("tint", {"paint": Color(0.92, 0.93, 0.95), "a": shirt if shirt.get_luminance() < 0.7 else trim, "crisp": 6.0, "rough": 0.5, "grain": nylon, "bump_scale": 5.0})


## On or off. Off also lets go of the shape, see _bare.
static func _wear(mi: MeshInstance3D, on: bool) -> void:
	if not mi.has_meta("shape"):
		mi.set_meta("shape", mi.mesh)
	mi.visible = on
	mi.mesh = mi.get_meta("shape") if on else null


func _skin_file(usual: Array) -> String:
	if not person.has("skin"):
		return usual[number % usual.size()]
	return "skin_f%d.jpg" % (int(person.skin) % 3) if _body == "f" else "skin_m%d.jpg" % (int(person.skin) % 4)


static func hair_mat(which: String, c: Color) -> StandardMaterial3D:          # brows and lashes
	var key := "%s %s" % [which, c.to_html()]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://assets/look/%s" % which)
		m.albedo_color = c
		m.roughness = 0.9
		m.metallic_specular = 0.1
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[key] = m
	return _mats[key]


static func _lens() -> Material:                      # clear plastic: you see it by its shine
	if not _mats.has("lens"):
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.78, 0.87, 0.95, 0.13)
		m.roughness = 0.04
		m.metallic_specular = 0.9
		m.rim_enabled = true
		m.rim = 0.6
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.render_priority = 1                               # in front of brows and lashes
		_mats["lens"] = m
	return _mats["lens"]


## Put on someone's uniform and gear. `colours` is [shirt, trim] as worn today.
func wear(team: Dictionary, who: Dictionary, colours: Array, again := false) -> void:
	var key := "%s %s %s" % [who, colours, team.get("name", "")]
	if key == _wearing and not again:
		return
	_wearing = key
	shirt = colours[0]
	trim = colours[1]
	team_short = team.get("short", "")
	look = Wardrobe.team(team)
	person = who
	number = int(who.get("number", 0))
	called = who.get("name", "")
	letter = _letter(team.get("players", []))
	if _model:
		_dress()


## The first one on the list is the captain, and two others are assistants: a defender and the second line's centre.
func _letter(all: Array) -> String:
	if not is_goalie:
		for k: Array in [[0, "C"], [3, "A"], [5, "A"]]:
			if all.size() > k[0] and all[k[0]].get("name", "") == called and int(all[k[0]].get("number", -1)) == number:
				return k[1]
	return ""


var _wearing := ""


func set_number(n: int, who := "") -> void:
	if n == number and who == called:
		return
	number = n
	called = who
	if _model:
		_dress()


# ---------------------------------------------------------------- the skeleton
func _bones() -> void:
	_id.clear()
	_up.resize(0)
	_rest.clear()
	_now.clear()
	_rest_in.clear()
	_turn_in.clear()
	_sent.clear()
	for b in _sk.get_bone_count():
		_id[_sk.get_bone_name(b)] = b
		_up.append(_sk.get_bone_parent(b))
		var g := _sk.get_bone_global_rest(b)
		_rest.append(Transform3D(C * g.basis, C * g.origin))
		_now.append(_rest[b])
		_rest_in.append(_rest[b].affine_inverse())
		_turn_in.append(_rest[b].basis.inverse())
		if str(_sk.get_bone_name(b)) in SENT:
			_sent.append(b)
	_hip_h = _at0("thigh_l").y
	_thigh = _at0("thigh_l").distance_to(_at0("calf_l"))
	_shin = _at0("calf_l").distance_to(_at0("foot_l"))
	_ankle = _at0("foot_l").y
	_uarm = _at0("upperarm_l").distance_to(_at0("lowerarm_l"))
	_farm = _at0("lowerarm_l").distance_to(_at0("hand_l"))
	_hold.clear()
	for s: String in ["l", "r"]:                          # how each finger folds: about the line across the knuckles, toward the palm
		var w := _at0("hand_" + s)
		var along := (_at0("middle_01_" + s) - w).normalized()
		var across := _at0("index_01_" + s) - _at0("pinky_01_" + s)
		across = (across - along * across.dot(along)).normalized()
		var drop := _at0("middle_03_" + s) - _at0("middle_01_" + s)
		var palm := (drop - along * drop.dot(along) - across * drop.dot(across)).normalized()
		_hold[s] = {"along": along, "across": across, "palm": palm, "grip": _at0("middle_01_" + s).distance_to(w)}
	_fingers("l", 1.0)
	_fingers("r", 1.0)


func _at0(b: String) -> Vector3:
	return _rest[_id[b]].origin


func _fingers(s: String, curl: float) -> void:
	var h: Dictionary = _hold[s]
	var axis := (h.along as Vector3).cross(h.palm)
	for f: String in ["index", "middle", "ring", "pinky", "thumb"]:
		for j in 3:
			var b: int = _id["%s_0%d_%s" % [f, j + 1, s]]
			var ax: Vector3 = axis
			var a: float = ([1.15, 1.45, 0.95] as Array)[j] * curl
			if f == "thumb":
				ax = (h.along as Vector3) * -1.0 if j == 0 else (h.palm as Vector3).cross(h.across)
				ax = (h.across as Vector3).cross(h.palm) if j > 0 else ax
				a = ([0.5, -0.35, -0.5] as Array)[j] * curl * (1.0 if s == "r" or j > 0 else -1.0)
			var g := _rest[b]
			var pg := _rest[_up[b]]
			var turned := Basis(ax.normalized(), a) * g.basis                 # turned in place, then written as a local pose
			_sk.set_bone_pose_rotation(b, (pg.basis.inverse() * turned).get_rotation_quaternion())


## Turn a bone's rest pose by `r` (in figure directions) and put its joint at `at`.
func _put(b: String, r: Basis, at: Vector3) -> void:
	var i: int = _id[b]
	_now[i] = Transform3D(r * _rest[i].basis, at)


## Where a point that is `b`'s child at rest ends up now.
func _carry(b: String, child: String) -> Vector3:
	var i: int = _id[b]
	return _now[i] * (_rest_in[i] * _rest[_id[child]].origin)


func _spin(b: String) -> Basis:                    # how far a bone has turned from rest
	var i: int = _id[b]
	return _now[i].basis * _turn_in[i]


static func _frame(dir: Vector3, side: Vector3) -> Basis:
	var x := dir.normalized()
	var z := (side - x * side.dot(x))
	z = z.normalized() if z.length() > 0.001 else x.cross(Vector3.UP).normalized()
	return Basis(x, z.cross(x), z)


## Two bones reaching from a to b, bending toward `pole`. Returns the middle joint. Stretches a little if it's too far.
static func _bend(a: Vector3, b: Vector3, l1: float, l2: float, pole: Vector3) -> Vector3:
	var d := b - a
	var l := maxf(d.length(), 0.02)
	var n := d / l
	if l >= (l1 + l2) * 0.9995:
		return a + d * (l1 / (l1 + l2))
	l = maxf(l, absf(l1 - l2) + 0.01)
	var x := (l1 * l1 - l2 * l2 + l * l) / (2.0 * l)
	var y := sqrt(maxf(l1 * l1 - x * x, 0.0))
	var p := pole - n * pole.dot(n)
	return a + n * x + (p.normalized() if p.length() > 0.001 else Vector3.UP) * y


func _limb(up_bone: String, low_bone: String, end: String, a: Vector3, m: Vector3, b: Vector3, side0: Vector3, side: Vector3) -> void:
	var f0 := _frame(_at0(low_bone) - _at0(up_bone), side0)
	_put(up_bone, _frame(m - a, side) * f0.inverse(), a)
	f0 = _frame(_at0(end) - _at0(low_bone), side0)
	_put(low_bone, _frame(b - m, side) * f0.inverse(), m)


const MIRROR := Basis(Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1))

static func _flip(t: Transform3D) -> Transform3D:
	return Transform3D(MIRROR * t.basis * MIRROR, MIRROR * t.origin)


## Left-handers: every bone takes its opposite number's pose, mirrored.
func _mirror() -> void:
	var was := _now.duplicate()
	for i in _now.size():
		var nm := _sk.get_bone_name(i)
		if nm in SENT:
			var o: int = _id[nm.left(-1) + ("r" if nm.ends_with("_l") else "l")] if nm.ends_with("_l") or nm.ends_with("_r") else i
			var turn: Basis = was[o].basis * _rest[o].basis.inverse()
			_now[i] = Transform3D(MIRROR * turn * MIRROR * _rest[i].basis, MIRROR * was[o].origin)
	for part: Node3D in [_shaft, _head, _blocker]:
		if part:
			part.transform = _flip(part.transform)


func _send() -> void:
	if _m < 0.0:
		_mirror()
	for i in _sent:
		var u := _up[i]
		var local := _now[u].affine_inverse() * _now[i] if u >= 0 else Transform3D(_ci * _now[i].basis, _ci * _now[i].origin)
		_sk.set_bone_pose_position(i, local.origin)
		_sk.set_bone_pose_rotation(i, local.basis.get_rotation_quaternion())

const NECK := 1.30                      # how far a head turns or tips on a body (radians), and how quickly (a second)
const NECK_QUICK := 14.0
var _neck := Quaternion.IDENTITY
const PALM_UNDER := Vector3(0.45, 0.85, 0.25)      # and the low hand on a scoop
const PALM_BACK := Vector3(-0.72, -0.62, 0.30)      # where the top hand's palm faces, seen from the chest: back at the body and down
const SLANT := 0.60                    # how far the handle may lie slantwise across a palm
const LEAN_FEEL := 14.0
const PALM := 0.105                     # middle of the ball from the middle of the hand: the ball and half a glove
const SENT := ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "head", "clavicle_l", "clavicle_r", "upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r", "hand_l", "hand_r",
	"thigh_l", "thigh_r", "calf_l", "calf_r", "foot_l", "foot_r", "ball_l", "ball_r"]


# ---------------------------------------------------------------- posing
## Forgets what they were in the middle of: they stand there as if they'd been there all along.
func start_over() -> void:
	_first = true
	placed += 1
	for k: String in ["_flat", "_fall", "_down", "_around", "_charge", "_skid", "_go", "_stretch", "_knees", "_dive", "_cover", "_kick", "_head_go", "_plant", "_press", "_pushed", "_low", "_draws", "_one_knee", "_knee_bend", "_knee_up", "_scoops", "_sweeps"]:
		set(k, 0.0)
	_tumble = {}
	limp = null
	_lean = Vector2.ZERO
	_last_v = Vector2.ZERO
	_shove = Vector3.ZERO


## d: pos, face, vel, st, ball (local or null), has, windup seconds, golf, swing (kind), age, delay, push, rise, side, limb, hop, hit, high,
## and if they're there: look (local spot to watch), cheer (0 to 1), sit (0 to 1), floor (how high what they stand on is), gate (walking through a door), hands ([left, right] spots for people without a broom),
## keep (goalies: st, way, grab, throw), vault (climbing the boards: k 0 to 1, rail = how far ahead the boards are, turn = how far they've turned side-on)
## A copy of the broom, falling out of their hands onto the ice beside them.
func dropped_broom() -> Node3D:
	if _shaft == null or not _shaft.is_inside_tree():
		return null
	var n := Node3D.new()
	var from := _shaft.global_position
	var to := _head.global_position
	for part: Node3D in [_shaft, _head]:
		var c := part.duplicate() as Node3D
		n.add_child(c)
		c.visible = true
		c.transform = Transform3D(Basis.IDENTITY, -from) * part.global_transform
	n.position = from
	n.set_meta("along", (to - from).normalized())
	return n


## The helmet, coming off: what they had on goes into a loose one, until lid_on().
func loose_lid() -> Node3D:
	if _sk == null or not _sk.is_inside_tree() or not _lid_off.is_empty():
		return null
	var head: int = _sk.find_bone("head")
	var n := Node3D.new()
	for nm: String in ["Helmet", "Visor", "VisorRim", "Shield", "ShieldRim", "Cage"]:
		var mi := _sk.find_child(nm, true, false) as MeshInstance3D
		if mi == null or not mi.visible:
			continue
		var c := MeshInstance3D.new()
		c.mesh = mi.mesh
		c.material_override = mi.material_override
		c.transform = _sk.get_bone_global_rest(head).affine_inverse()
		n.add_child(c)
		mi.visible = false
		_lid_off.append(mi)
	for nm: String in ["Strap", "ChinStrap"]:
		var mi := _sk.find_child(nm, true, false) as MeshInstance3D
		if mi and mi.visible:
			mi.visible = false
			_lid_off.append(mi)
	n.transform = _sk.global_transform * _sk.get_bone_global_pose(head)
	return n


func lid_on() -> void:
	for mi in _lid_off:
		if is_instance_valid(mi):
			mi.visible = true
	_lid_off.clear()


## In a replay, before it came off and after.
func lid_shows(on: bool) -> void:
	for mi in _lid_off:
		if is_instance_valid(mi):
			mi.visible = on


func pose(raw: Dictionary, dt: float) -> void:
	var d := _own(raw)
	var p: Vector2 = d.pos
	var face: float = d.face
	var vel: Vector2 = d.vel / _size
	if not _first and (Vector2(position.x, position.z).distance_to(p) > 2.5 + 10.0 * dt or _fall > 0.5 and d.st == 0 and not d.rise):
		start_over()                                # put somewhere else or stood up at once, for a face-off or a replay
	position = Vector3(p.x, float(d.get("floor", 0.0)), p.y)
	_shifted = Vector2.ZERO
	rotation.y = -face
	var f := Vector2(cos(face), sin(face))
	var r := Vector2(-f.y, f.x)
	var speed := vel.length()
	var ahead := vel.dot(f)
	var across := vel.dot(r) * _m
	var up: bool = d.st <= 1
	var keep: Dictionary = d.get("keep", {})
	if is_goalie:
		_keeper(keep, dt)
		_keep_moving(d, dt, across, ahead)
		_body_of = {"st": keep.get("st", 0), "t": float(keep.get("t", 9.0)), "knees": _knees, "kick": _kick, "dive": _dive, "limb": d.limb, "air": float(keep.get("air", 0.0))}
		_stack = GoalieBody.stack(_body_of)
	_sat = float(d.get("sit", 0.0)) if _first else move_toward(_sat, float(d.get("sit", 0.0)), dt * 4.0)      # down onto a bench or up from it
	var sit := _sat > 0.0
	var vault: Dictionary = d.get("vault", {})
	_breath += dt * (1.5 + speed * 0.4)
	_beat += dt
	# how they carry themselves
	var ready := 0.36 if speed < 1.0 else 0.26
	if is_goalie:
		ready = lerpf(0.42, 0.14, _alert_lost())      # relaxed while it's at the other end
		ready += 0.16 * _alert                                           # and right down in it when it's close
	if d.windup > 0.0 or (d.has and speed < 2.0):                    # bent over the ball
		ready = 0.54
	elif d.has and role == "player":
		ready = 0.36 - 0.08 * smoothstep(3.0, 6.0, speed)
	if role != "player":
		ready = float(d.get("bend", 0.06))
	if d.has("box"):
		ready = d.box
	_skid = lerpf(_skid, float(d.get("skid", 0.0)) if up else 0.0, 1.0 - exp(-dt * (40.0 if not up else 16.0 if d.get("skid", 0.0) > _skid else 9.0)))
	ready += 0.22 * _skid
	if d.st == 6:                                            # the knees go
		ready = 0.75
	_slack = move_toward(_slack, 1.0 if d.get("slack", false) and up else 0.0, dt * 2.5) if not _first else float(d.get("slack", false))
	ready = lerpf(ready, 0.05, _slack)
	if role == "player" and not is_goalie and d.ball == null:
		ready += float(_gait.stoop)
	var trips: String = d.get("trips", "") if d.st == 1 else ""      # staying on their feet, only just
	var trip_k: float = d.get("trip_k", 0.0)
	if trips == "round":
		ready += 0.35
	_one_knee = 1.0 if d.st == 4 and d.get("party", "") != "knees" else 0.0 if _down <= 0.0 else _one_knee
	_knee_bend = move_toward(_knee_bend, _one_knee * smoothstep(0.35, 1.0, _down) * (1.0 - _low), dt * 3.5)
	_scoops = move_toward(_scoops, 1.0 if d.swing == "flip" and d.age < d.delay + 0.10 and up and not is_goalie else 0.0, dt * (12.0 if d.swing == "flip" and d.age < d.delay else 4.0))
	var knee_to := 0.0
	if d.golf and d.windup > 0.0 and up and not is_goalie:      # up while the broom goes over, and only the toes on the ice if they wait long
		knee_to = smoothstep(60.0, 190.0, _around) * lerpf(1.0, 0.3, smoothstep(1.0, 1.5, d.windup))
	_knee_up = move_toward(_knee_up, knee_to * (1.0 - _go), dt * (4.5 if d.windup > 0.0 else 11.0))
	_draws = move_toward(_draws, 1.0 if d.has("draw") or d.has("legs") else 0.0, dt * (9.0 if d.has("legs") else 4.0)) if not _first else float(d.has("draw"))
	_sweeps = move_toward(_sweeps, 1.0 if d.swing in ["wrist", "pass"] and d.age < d.delay + 0.26 and up and not is_goalie else 0.0, dt * (11.0 if d.swing in ["wrist", "pass"] and d.age < d.delay + 0.26 else 3.2))
	ready = lerpf(ready, 0.85, _draws) + 0.10 * _sweeps * (1.0 - _go) + 0.25 * _scoops * (1.0 - _go)
	_crouch = lerpf(_crouch, ready, 1.0 - exp(-dt * (8.0 if not d.has("box") else 20.0)))
	_go = lerpf(_go, smoothstep(0.25, 1.3, speed) * (1.0 - _skid) if up else 0.0, 1.0 - exp(-dt * 12.0))
	if d.st == 4 and d.rise and d.has("up"):                 # off their knees in their own time
		_down = minf(_down, 1.0 - float(d.up))
	else:
		_down = move_toward(_down, 1.0 if d.st == 4 and not d.rise else 0.0, dt * 7.0)
	if trips == "knee":                                       # one knee touches the ice
		_down = 0.52 * smoothstep(0.0, 0.28, trip_k) * (1.0 - smoothstep(0.55, 1.0, trip_k))
	var flung: bool = d.st == 5 or d.st == 6                  # hit into the boards: on the way there, or up against them
	_press = move_toward(_press, 1.0 if d.st == 6 else 0.0, dt * (14.0 if d.st == 6 else 4.0))
	if d.st == 4 and not d.rise and d.ball != null:
		_pushed = smoothstep(-0.6, 0.9, float(d.ball.z) * signf(d.side))
	elif d.st == 4:
		_pushed = move_toward(_pushed, 1.0, dt * 8.0) if _down > 0.1 else 1.0
	elif _down <= 0.0:
		_pushed = 0.0
	_low = move_toward(_low, 1.0 - smoothstep(0.75, 1.0, _pushed) if d.st == 4 and not d.rise and d.ball != null else 0.0, dt * 6.0)
	_charge = move_toward(_charge, 1.0 if d.hit else 0.6 * d.get("nudge", 0.0), dt * 9.0)
	_cheer = move_toward(_cheer, float(d.get("cheer", 0.0)), dt * 3.5)
	var big: bool = d.windup > 0.0 or d.swing in ["half", "full", "golf"]
	var after_shot := smoothstep(d.delay + 0.10, d.delay + 0.34, d.age) if d.swing in ["full", "golf"] and d.windup <= 0.0 else 0.0      # they stand up out of it and the back foot comes along
	if big:
		_other_way = d.get("back", false)
	_plant = move_toward(_plant, 1.0 - 0.8 * after_shot if big and up else 0.0, dt * (6.0 if big else 3.0))
	if _first:
		_last_v = vel
	_last_v = _last_v.lerp(vel, 1.0 - exp(-dt * LEAN_FEEL))      # how fast they went a moment ago: a twitch in the speed isn't something to lean into
	var acc := (vel - _last_v) * LEAN_FEEL * smoothstep(0.08, 0.35, (vel - _last_v).length())      # nor is brushing past somebody
	var want := Vector2(acc.dot(f), acc.dot(r) * _m).limit_length(18.0) * (0.03 if not is_goalie else 0.008) + Vector2(ahead * (0.03 if is_goalie else 0.018), 0)
	if is_goalie:                                               # into the save, and over the foot they're pushing off
		want += Vector2(0.05 + 0.05 * _alert, _reach.x * (0.60 - 0.18 * _knees) + _sway * 0.13 + clampf(_slide * 0.09, -0.24, 0.24) + _post * 0.20) * (1.0 - absf(_dive))
		want += Vector2(-0.16, _save_at.x * 0.14) * _save_w * (1.0 - absf(_dive))      # rocked back by the ball
	if _skid > 0.01:
		want -= Vector2(ahead, across) / maxf(speed, 0.5) * 0.19 * _skid
	want += Vector2(0.42, -0.18) * _charge                      # shoulder down into a hit
	if d.st == 1:
		var off_way := float(d.get("fall", 0.0)) * _m
		var wob := sin(_beat * 1000.0 * (0.011 + 0.002 * (int(d.get("kind", 0)) % 3)) + int(d.get("kind", 0)))
		want += Vector2(cos(off_way), sin(off_way)) * (0.36 if trips != "windmill" else 0.46) + Vector2(-sin(off_way), cos(off_way)) * wob * 0.28
	if d.has("sway"):                                            # in a fight
		want += Vector2(d.sway.x, d.sway.y * _m)
	if flung:
		var off_way := float(d.get("fall", 0.0)) * _m
		want = Vector2(cos(off_way), sin(off_way)) * (0.26 if d.st == 5 else 0.30)
	_lean = _lean.lerp(want, 1.0 - exp(-dt * (24.0 if d.has("sway") else 11.0 if not flung else 15.0)))
	var target := 1.0 if (d.st == 2 or d.st == 3) and not d.rise else 0.0
	if target > 0.0 and _fall < 0.05:
		_fall_way = wrapf(float(d.get("fall", 0.0)) * _m, -PI, PI)
		_fall_no = int(d.get("kind", 0))
		_fall_t = 0.0
		_diving = d.get("dive", false)
		_tumble = falls.ways.get(d.get("tumble", ""), {}) if not _diving else {}
		_spin_to = deg_to_rad(float(_tumble.get("turn", 0.0))) * float(d.get("spin", 1.0))
		_fall_way = wrapf(_fall_way + (deg_to_rad(float(_tumble.get("aside", 0.0))) * float(d.get("spin", 1.0)) - _spin_to) * _m, -PI, PI)
		_landed_t = 0.0
	var was_down := _fall
	landed = _diving and _fall_t < LAND and _fall_t + dt >= LAND
	_fall_t += dt
	if d.rise and d.has("up") and d.st in [2, 3]:            # the game says how far up they are
		_fall = minf(_fall, 1.0 - float(d.up))
	else:
		_fall = move_toward(_fall, target, dt * ((5.0 + _fall_no % 3 if not _diving else 1.0 / LAND) if _tumble.is_empty() and target > _fall else 1.0 / float(_tumble.time) if target > _fall else 1.3 if d.rise else 3.2))
	if _fall <= 0.0:
		_diving = false
		_tumble = {}
	if not _tumble.is_empty() and _fall >= 1.0:
		landed = was_down < 1.0
		_landed_t += dt
	var dv: Dictionary = DIVES[_fall_no % 6] if _diving else {}
	var rises := 1.0 - _fall if _fall > 0.0 and target < 0.5 else 0.0      # getting up, 0 to 1: onto one knee by the middle, then up on both feet
	_rises = rises
	var since := _fall_t - LAND                                        # since the chest hit the ice
	var aloft := sin(PI * smoothstep(0.05, LAND, _fall_t)) if _diving and rises <= 0.0 else 0.0
	var rock := sin(since * 15.0) * exp(-since * 4.5) if _diving and since > 0.0 else 0.0      # it takes a moment to settle
	_open_up(d, dt)
	var lead_to := LEAD_MOST * _go * smoothstep(1.12, 1.38, float(d.ball.x)) if d.ball != null and d.has and _way == Hold.CARRY and d.st == 0 and d.windup <= 0.0 and d.swing == "" else 0.0
	_lead_with = lead_to if _first else move_toward(_lead_with, lead_to, dt * (3.0 if d.has and d.windup <= 0.0 and d.swing == "" else 12.0))
	_turn = lerpf(_turn, _twist(d), 1.0 - exp(-dt * 40.0))
	_look_for_walls(p)
	if not vault.is_empty() or d.has("gate"):
		_walls = false                                          # they're meant to be on top of them
	if d.has("over"):
		_walls = false
	var room := _room_ahead() if up and not is_goalie else 1.0      # no leaning into whoever or whatever is right in front
	_room = room if _first else lerpf(_room, room, 1.0 - exp(-dt * 14.0))
	if not flung:
		_lean.x = minf(_lean.x, lerpf(0.02, 0.8, _room))
	var stoop := _crouch * 0.62 * (1.0 - 0.6 * after_shot) * (1.0 - _down) * (1.0 - _fall) * lerpf(0.15, 1.0, _room)
	stoop += 0.24 * _sweeps * (1.0 - 0.6 * _go) * lerpf(0.15, 1.0, _room)
	stoop += 0.34 * _scoops * (1.0 - _go) * lerpf(0.15, 1.0, _room)
	stoop *= 1.0 - 0.8 * _press                              # flat up against them
	var flat := smoothstep(0.0, 1.0, _fall)
	var air := 0.0                                            # how far off the ice
	var kicks := 0.0                                          # how much the legs fly up
	var sink := 0.0                                           # down on the knees first
	var turned := 0.0                                         # how much of the spin is still to come
	if not _tumble.is_empty():
		var kn: float = _tumble.get("knees", 0.0)
		if rises <= 0.0:                                      # slowly at first and faster and faster, like anything that falls
			flat = pow(clampf((_fall - 0.55 * kn) / (1.0 - 0.55 * kn), 0.0, 1.0), float(_tumble.get("ease", 1.5)))
			air = float(_tumble.get("lift", 0.0)) * sin(PI * pow(_fall, 0.8))
			kicks = float(_tumble.get("feet", 0.0)) * sin(PI * pow(_fall, 0.75))
			var up_again: float = _tumble.get("bounce", 0.0)
			if _landed_t > 0.0 and _landed_t < 0.20:
				air = up_again * sin(PI * _landed_t / 0.20)
			elif _landed_t >= 0.20 and _landed_t < 0.32:
				air = up_again * 0.3 * sin(PI * (_landed_t - 0.20) / 0.12)
			sink = kn * smoothstep(0.0, 0.42, _fall)
			if kn > 0.0:
				_down = sink * (1.0 - flat)
			_spun = _spin_to * smoothstep(0.0, 1.0, pow(_fall, 0.8))
		else:                                                 # they come round again as they get up
			_spun = 0.0 if absf(_spin_to) > 6.0 else _spin_to * (1.0 - smoothstep(0.25, 1.0, rises))
		turned = (_spin_to - _spun) * _m if absf(_spin_to) < 6.0 or rises <= 0.0 else 0.0
	elif trips == "round":                                    # once right round, on their feet
		_spun = TAU * float(d.get("spin", 1.0)) * smoothstep(0.0, 0.95, trip_k)
	else:
		_spun = 0.0
	if _spun != 0.0:
		face += _spun
		rotation.y = -face
		f = Vector2(cos(face), sin(face))
		r = Vector2(-f.y, f.x)
	var on_back := cos(_fall_way) < -0.5
	var on_side := absf(cos(_fall_way)) <= 0.5
	_on_back = on_back
	var ache := float(d.get("ache", 0.0))                    # hurt: seconds since they went down
	_ache = smoothstep(0.35, 1.0, ache) * flat * (1.0 - smoothstep(0.0, 0.3, rises))
	_ache_t = ache
	var sits := on_back and _fall_no % 3 == 1 and ache <= 0.0                # lands on the seat of their pants
	_flat = flat if not sits else 0.0
	var spun := _fall_way + turned + (0.3 if _fall_no >= 3 else -0.3) * flat * (0.0 if d.get("dive", false) else 1.0)
	var down_way := Vector3(cos(spun), 0, sin(spun))      # from the feet toward the head, along the ice
	var over := 0.42 if sits else (1.36 if _fall_no % 3 == 2 and not on_back else 1.5)
	var roll := 0.0 if sits else ((0.28 if _fall_no >= 3 else -0.28) if _fall_no % 3 != 0 else 0.0)
	if _ache > 0.0:                                          # rolling from side to side. Off their front, onto that shoulder
		var turns := 0.50 * sin(ache * 1.9) + 0.18 * sin(ache * 4.3 + 1.0)
		var side := 1.0 if _fall_no >= 3 else -1.0
		roll = lerpf(roll, turns if on_back else side * (0.15 if on_side else 1.15) + turns * 0.35, _ache)
		over = lerpf(over, 1.5, _ache)
	if _diving:
		over = 1.5 + float(dv.nose) * aloft + 0.05 * rock
		roll = float(dv.roll) * smoothstep(-0.10, 0.22, since) + 0.10 * rock * signf(float(dv.roll))
		if rises > 0.0:                                      # hips come up first, the chest stays down over the hands
			flat = 1.0 - smoothstep(0.12, 0.95, rises)
			roll *= 1.0 - smoothstep(0.0, 0.5, rises)
	elif rises > 0.0:                                        # on their back they sit up first; on their front the hips come up first
		flat = 1.0 - (smoothstep(0.0, 0.45, rises) if on_back else smoothstep(0.10, 0.62, rises))
		roll *= 1.0 - smoothstep(0.0, 0.35, rises)
	var topple := Basis(Vector3.UP.cross(down_way).normalized(), flat * over) * Basis(Vector3.UP, roll * flat)

	# running: each foot lands ahead, stays put on the ice while the body passes over it, then swings through
	var stride := (0.75 + speed * 0.3) * float(_gait.pace)
	var amp := clampf(speed / 7.0, 0.0, 1.0)
	var was := _phase
	if speed > 0.3 and up:
		_phase += dt * speed / stride
	stepped = speed > 1.0 and up and (floorf(_phase) != floorf(was) or floorf(_phase + 0.5) != floorf(was + 0.5))
	var grounded := lerpf(0.62, 0.32, amp)
	var way := Vector2(ahead, across * 0.7) / maxf(speed, 0.3)
	var bob := (absf(sin(_phase * TAU + 0.6)) - 0.5) * (0.045 * amp + 0.012 * _slack) * _go * float(_gait.bob)

	# hips
	var side_on := absf(_dive)
	var tilt := Transform3D(Basis(Vector3.RIGHT, _dive * lerpf(1.36, -0.95, _stack)) * topple * Basis(Vector3.BACK, -_lean.x * (1.0 - flat) - _cover * 0.5) * Basis(Vector3.RIGHT, _lean.y * (1.0 - flat)), Vector3(0, float(d.hop), 0))
	var hip_y := _hip_h - 0.02 - _crouch * 0.24 - amp * 0.03 + bob + sin(_breath) * 0.002
	hip_y -= 0.055 * _plant * (1.0 - _go)
	hip_y = lerpf(hip_y, _thigh + 0.07 - 0.10 * _low, smoothstep(0.0, 0.7, maxf(_down, sink)))
	hip_y = lerpf(hip_y, 0.50 - _cover * 0.05 - 0.13 * absf(_kick), _knees)      # lower with a leg out, so there's no room under it
	if is_goalie:
		hip_y += (sin(_clock * 5.2) * 0.020 * _alert - absf(sin(_step * PI)) * 0.045 * clampf(absf(_slide), 0.0, 1.0)) * (1.0 - _knees)
	stoop *= 1.0 - side_on
	var hips := tilt * Vector3(-0.06 - _crouch * 0.3 * (1.0 - flat) - _down * 0.02 - _low * 0.10, hip_y, sin(_phase * TAU) * 0.02 * _go * float(_gait.hips))
	if side_on > 0.0:                                     # on their side: hips just off the ice, with a push off the ice on the way
		hips = hips.lerp(Vector3(-0.02, 0.21, _dive * 0.12).lerp(Vector3(-0.04, 0.20, _dive * 0.30), _stack), side_on)
	var fly := GoalieBody.leap(_body_of) if is_goalie else 0.0
	hips.y += fly
	hips.z += _kick * 0.10 * (1.0 - side_on) + (_sway * 0.045 + _reach.x * 0.10) * (1.0 - side_on)
	if _post != 0.0:                                      # one knee down, that shoulder on the post
		hips = hips.lerp(Vector3(-0.10, 0.56, 0.10 * signf(_post)), absf(_post) * (1.0 - side_on))
	if _diving:
		if rises <= 0.0:                                     # push off, up and out, down
			hips.y += float(dv.lift) * aloft
			_up_from = hips
			_up_x = position.x * f.x + position.z * f.y
		else:                                                # the hips stay over the same bit of ice while the feet come in under them
			var slid := position.x * f.x + position.z * f.y - _up_x
			hips = Vector3(lerpf(_up_from.x - slid, -0.06, smoothstep(0.35, 1.0, rises)), lerpf(_up_from.y, hip_y, smoothstep(0.05, 0.95, rises)), lerpf(_up_from.z, hips.z, rises))
	if sits:                                              # the seat goes down behind the feet
		hips = hips.lerp(down_way * 0.42 + Vector3(0, 0.2, 0), flat)
	hips.y += air * (1.0 - flat)
	if rises > 0.0 and not _diving:                       # from where they lay, over one knee, to standing
		var slid := Vector2(position.x, position.z) - _up_at
		var from := _up_from.rotated(Vector3.UP, -turned) - Vector3(slid.dot(f), 0, slid.dot(r) * _m) / _size
		var across_by := smoothstep(0.16, 0.56, rises) if on_back else smoothstep(0.08, 0.50, rises)
		var kneel := Vector3(lerpf(from.x, -0.02, across_by), lerpf(from.y, _thigh + 0.06, smoothstep(0.24, 0.54, rises) if on_back else smoothstep(0.04, 0.42, rises)), lerpf(from.z, 0.0, across_by))
		hips = kneel.lerp(hips, smoothstep(0.55, 1.0, rises))
	if sit:
		hips = hips.lerp(Vector3(-0.05, 0.53 / _size, 0.0), _sat) + Vector3(0.10 * sin(PI * _sat), 0, 0)
	if not vault.is_empty():                              # seat just clears the top of the boards
		hips.y = lerpf(hips.y, (Rink.BOARD_H + 0.17) / _size, _vault_up(vault.k))
	var swing_y := sin(_phase * TAU) * 0.16 * maxf(amp, 0.45 * _slack) * _go * signf(ahead + 0.01) * lerpf(1.0, float(_gait.hips), 0.6)
	var hip_turn := tilt.basis * Basis(Vector3.UP, _turn * 0.4 + swing_y) * Basis(Vector3.BACK, -stoop * HINGE - _stretch * 0.55 - _low * 0.55)      # bending is mostly at the hips, with a straight back
	if sit:
		hip_turn = Basis(hip_turn.get_rotation_quaternion().slerp(Quaternion(Vector3.BACK, 0.12), _sat)) * Basis(Vector3.BACK, -0.35 * sin(PI * _sat))      # leans in on the way
	var mid0 := (_at0("thigh_l") + _at0("thigh_r")) * 0.5
	_put("pelvis", hip_turn, hips + hip_turn * (_at0("pelvis") - mid0))

	# back: bends and turns a little at each joint; the shoulders turn against the hips
	var party: String = d.get("party", "")
	var bow := stoop * (1.1 - HINGE) + _stretch * 0.45 - _cheer * (PARTY_BEND.get(party, 0.18) as float) + 0.22 * _sat + sin(_breath) * 0.006
	var yaw := _turn * 0.6 - swing_y * 1.5
	var reach_side: float = float(d.side) * lerpf(-0.62, 0.92, _pushed) * _down * (1.0 if _tumble.is_empty() and trips != "knee" else 0.0)          # on the knees: over to the free hand's side with the ball, then across to the broom's
	bow += _slump * 0.42
	if not vault.is_empty():                              # bent over the hand on the rail
		bow += 0.62 * smoothstep(0.0, 0.25, vault.k) * (1.0 - smoothstep(0.65, 0.95, vault.k))
	if _diving:                                           # back arched, chest and eyes up, then it sinks down
		bow -= float(dv.arch) * smoothstep(0.05, 0.2, _fall_t) * (1.0 - 0.45 * smoothstep(0.0, 0.45, since)) * (1.0 - smoothstep(0.0, 0.4, rises)) - 0.08 * rock
		bow += 0.35 * sin(PI * clampf(rises * 1.4 - 0.4, 0.0, 1.0))
	elif rises > 0.0:                                     # curls up to sit, then leans in over the front foot
		bow += 0.62 * sin(PI * smoothstep(0.15, 1.0, rises)) + (0.45 * sin(PI * clampf(rises * 2.2, 0.0, 1.0)) if on_back else 0.0)
	bow += _ache * (0.34 + 0.16 * sin(_ache_t * 2.7))          # curls up and lets go again
	bow += 0.45 * _down + 0.60 * _low + 0.55 * _knee_bend + _knees * (0.18 + 0.75 * _cover) * (1.0 - side_on)
	var shoulders := sin(_phase * TAU) * float(_gait.roll) * (1.0 + _slack) * _go * _m * float(d.ball == null)      # they rock from side to side a little
	var last := "pelvis"
	for k in 3:
		var b := "spine_0%d" % (k + 1)
		var t := (k + 1) / 3.0
		_put(b, hip_turn * Basis(Vector3.RIGHT, (reach_side + shoulders) * t) * Basis(Vector3.UP, yaw * t) * Basis(Vector3.BACK, -bow * t), _carry(last, b))
		last = b
	var chest := _spin("spine_03")

	# head: eyes on the ball
	var eye := Vector3(6, 0.6, 0)
	if d.get("look") != null:
		eye = d.look
	var neck := _carry("spine_03", "neck_01")
	var to := eye - (neck + Vector3(0, 0.15, 0))
	var front := chest.x * chest.y.y - chest.y * chest.x.y       # which way the body faces, even folded right over: there the chest itself points back at the feet
	var body_yaw := atan2(-front.z, front.x)
	var see := Vector2(clampf(wrapf(atan2(-to.z, to.x) - body_yaw, -PI, PI), -1.15, 1.15), clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.75, 0.5))
	if absf(atan2(-to.z, to.x)) > 2.5:
		see.x *= 0.3
	if _slump > 0.0:
		see = see.lerp(Vector2(0.0, -0.75), _slump)
	_look = _look.lerp(see, 1.0 - exp(-dt * (9.0 if not is_goalie else 14.0)))
	if _mimic:
		var cam := get_viewport().get_camera_3d()
		var ahead_of := Vector2(wrapf(atan2(-to.z, to.x) - body_yaw - _look.x, -PI, PI), atan2(to.y, Vector2(to.x, to.z).length()) - _look.y - 0.05) * (1.0 - flat)
		if absf(ahead_of.x) > 1.2:                                      # it's behind them: eyes front
			ahead_of = Vector2.ZERO
		ahead_of.x *= _m
		_sad = move_toward(_sad, 1.0 if d.get("glum", false) else 0.0, dt * 1.5)
		_mimic.step(d, dt, speed, ahead_of, maxf(_cheer, float(d.get("joy", 0.0))), maxf(_sad, _slump), cam != null and cam.global_position.distance_to(global_position) < float(looks().faces.far))
	var snap: Vector2 = d.get("snap", Vector2.ZERO)              # a punch turns their head
	var facing := Basis(Vector3.UP, body_yaw + _look.x + snap.x * _m) * Basis(Vector3.BACK, _look.y + 0.05 + snap.y)
	if _ache > 0.0:                                       # the head goes from side to side
		chest = chest * Basis(Vector3.UP, 0.55 * sin(_ache_t * 3.1) * _ache) * Basis(Vector3.BACK, 0.22 * sin(_ache_t * 2.2) * _ache)
	if flat > 0.01:
		facing = Basis(facing.get_rotation_quaternion().slerp((chest * Basis(Vector3.BACK, 1.0)).get_rotation_quaternion(), flat))
	chest = _spin("spine_03")
	var twist := chest.get_rotation_quaternion().inverse() * facing.get_rotation_quaternion()
	twist = twist if twist.w >= 0.0 else -twist
	if twist.get_angle() > NECK:                          # no further than a neck goes, and never there in one jump
		twist = Quaternion.IDENTITY.slerp(twist, NECK / twist.get_angle())
	var off_by := _neck.angle_to(twist)
	_neck = twist if _first or off_by < NECK_QUICK * dt else _neck.slerp(twist, NECK_QUICK * dt / off_by).normalized()
	facing = Basis(chest.get_rotation_quaternion() * _neck)
	_put("neck_01", Basis(chest.get_rotation_quaternion().slerp(facing.get_rotation_quaternion(), 0.45)), neck)
	_put("head", facing, _carry("neck_01", "head"))

	# nothing sinks into the ice, and somebody lying down really lies on it
	var under := 0.0
	if flat > 0.0 or _fall > 0.0 or _down > 0.0 or _knees > 0.0 or _post != 0.0 or side_on > 0.0:      # standing up, nothing's anywhere near it
		var floor_y := lowest()
		under = minf(minf(floor_y.hips, floor_y.chest), floor_y.head)
		under = minf(under, minf(_carry("spine_03", "upperarm_l").y, _carry("spine_03", "upperarm_r").y) - 0.075)
	var up_by := maxf(-under, 0.0) if under < 0.0 else -under * flat * (1.0 if (d.st == 2 or d.st == 3) and rises <= 0.0 else 0.0) * (smoothstep(-0.05, 0.02, since) if _diving else 1.0)
	if air > 0.0 and flat > 0.0:                          # up in the air: nothing lower than that
		up_by = maxf(air * minf(flat * 2.0, 1.0) - under, 0.0) if under < air * minf(flat * 2.0, 1.0) else (air - under) * flat
	if absf(up_by) > 0.0005 and not sit:
		hips.y += up_by
		for b: String in ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "head"]:
			_now[_id[b]].origin.y += up_by
	if _fall > 0.0 and rises <= 0.0 and not _diving:
		_up_from = hips
		_up_at = Vector2(position.x, position.z)

	# legs
	# running sideways is a shuffle: each foot stays on its own side of the middle, or the legs go through each other
	_shuffle = lerpf(_shuffle, 1.0 - smoothstep(0.65, 0.92, absf(way.normalized().x)) if up and not is_goalie else 0.0, 1.0 - exp(-dt * 14.0))
	var kick := -1.0
	if d.swing == "kick":
		kick = clampf(d.age / 0.3, 0.0, 1.0)
	for k in 2:
		var s := "l" if k == 0 else "r"
		var sg := -1.0 if k == 0 else 1.0
		var hip := hips + hip_turn * (_at0("thigh_" + s) - mid0)
		var wide := (0.16 + _crouch * 0.12 + 0.13 * _draws) if not is_goalie else 0.26
		var foot := Vector3((0.10 if k == 0 else -0.10) * (0.0 if is_goalie or role != "player" else 1.0) - 0.02, _ankle, sg * (wide if role == "player" else 0.13))
		var pitch := 0.0                                      # heel up is negative
		if _go > 0.01:
			var ph := fposmod(_phase + (0.0 if k == 0 else 0.5), 1.0)
			var half := grounded * stride * 0.5
			var along: float
			var lift := 0.0
			if ph < grounded:
				var t := ph / grounded
				along = lerpf(half, -half, t)
				pitch = -0.55 * smoothstep(0.6, 1.0, t) * (0.4 + amp * 0.6)
				lift = 0.07 * smoothstep(0.6, 1.0, t) * (0.4 + amp * 0.6)
			else:
				var t := (ph - grounded) / (1.0 - grounded)
				along = lerpf(-half, half, smoothstep(0.0, 1.0, t))
				lift = 0.07 * (1.0 - t) * (0.4 + amp * 0.6) + sin(PI * pow(t, 0.75)) * (0.05 + 0.30 * amp)
				pitch = lerpf(-0.55 * (0.4 + amp * 0.6) - 0.5 * amp * sin(PI * minf(t * 1.6, 1.0)), 0.0, smoothstep(0.35, 0.95, t))
			var runs := Vector3(way.x * along - 0.02, _ankle + lift, sg * lerpf(0.13, 0.085, amp) + way.y * along)
			runs.z = sg * lerpf(runs.z * sg, maxf(runs.z * sg, OWN_SIDE), _shuffle)
			foot = foot.lerp(runs, _go)
			pitch *= _go * signf(ahead + 0.3)
		if d.has("box") and _fall <= 0.0:                     # one foot ahead, never quite still, and off the back one into a punch
			var hop := maxf(sin(_beat * 7.5 + (0.0 if k == 0 else 2.4)), 0.0)
			foot += Vector3(0.20 if k == 0 else -0.24, 0.035 * hop, 0.0)
			pitch -= (0.12 if k == 0 else 0.38) * hop + (0.55 * float(d.get("drive", 0.0)) if k == 1 else 0.0)
		if _plant > 0.0 and not is_goalie:                    # side-on for a big swing, and onto the front foot as it comes through
			var set_by := smoothstep(0.0, 1.0, _plant) * (1.0 - _go)
			var went := 0.0 if d.windup > 0.0 else 1.0
			if (k == 0) != _other_way:
				foot += Vector3(0.12 + 0.18 * went + (0.20 if k == 1 else 0.0), 0, 0) * set_by
			else:
				foot += Vector3(-0.18 - 0.06 * went - (0.20 if k == 0 else 0.0), 0.05 * went, 0) * set_by
				pitch -= 0.55 * went * set_by
			if k == 0 and _knee_up > 0.0:
				foot += Vector3(-0.30, 0.20, 0.03) * smoothstep(0.0, 1.0, _knee_up)      # the foot hangs under them, toes down
				pitch -= 0.55 * _knee_up
		if _skid > 0.01:                                      # both feet dug in ahead of them, one further than the other
			var along := Vector2(ahead, across) / maxf(speed, 0.5)
			var first := sg * along.y > 0.15 or absf(along.y) <= 0.15 and k == _fall_no % 2
			var slides := Vector3(along.x, 0, along.y) * (0.40 if first else 0.12) + Vector3(-0.04, _ankle, sg * 0.23)
			foot = foot.lerp(slides, _skid)
			pitch = lerpf(pitch, 0.22 * signf(along.x + 0.01) if first else 0.0, _skid)
		if is_goalie:                                         # sidesteps: push off one foot, then bring the other one in
			var s_on := clampf(absf(_slide), 0.0, 1.0) * (1.0 - _knees) * (1.0 - side_on) * (1.0 - _run_off(ahead))
			if s_on > 0.01:
				var lead := sg * _slide > 0.0
				var ph := fposmod(_step + (0.0 if lead else 0.5), 1.0)
				var in_air := 1.6 * sin(ph * TAU) if ph < 0.5 else 0.0
				var out_by := lerpf(-0.07, 0.10, ph * 2.0) if ph < 0.5 else lerpf(0.10, -0.07, ph * 2.0 - 1.0)
				foot = foot.lerp(Vector3(-0.02, _ankle + in_air * 0.05, sg * 0.25 + signf(_slide) * out_by), s_on)
				pitch = lerpf(pitch, -0.35 * in_air, s_on)
			var still := (1.0 - s_on) * (1.0 - _knees) * (1.0 - side_on) * (1.0 - _go) * _alert
			if still > 0.01:                                  # weight on one foot: the other comes up and resets, a bit wider when it's close
				var light := clampf(-_sway * sg * 1.6 - 0.25, 0.0, 1.0) * still
				foot += Vector3(0.05 * light, 0.075 * light, sg * (0.03 * _alert - 0.05 * light))
				pitch -= 0.42 * light
		if kick >= 0.0 and k == 1:
			var kx := smoothstep(0.0, 0.45, kick)
			var kw := 1.0 - smoothstep(0.6, 1.0, kick)
			foot = foot.lerp(Vector3(lerpf(-0.45, 0.62, kx), lerpf(0.28, 0.24, kx), 0.1), kw)
			pitch = lerpf(pitch, lerpf(-0.7, 0.25, kx), kw)
		if d.push > 0.0 and k == 0:
			foot = foot.lerp(Vector3(-0.62, 0.24, -0.1), clampf(float(d.push) * 5.0, 0.0, 1.0))
			pitch = -0.6
		if d.hop > 0.02:
			var h := clampf(float(d.hop) * 6.0, 0.0, 1.0)
			foot = foot.lerp(Vector3(-0.22 if k == 0 else 0.02, _ankle + float(d.hop) + (0.24 if k == 0 else 0.1), foot.z), h)
			pitch = lerpf(pitch, -0.6, h)
		if air > 0.0 or kicks > 0.0:                          # off the ice, legs going where they like
			foot += (Vector3(-down_way.x, 0, -down_way.z) * 0.55 + Vector3.UP * (0.55 if (k == 0) == (_fall_no < 3) else 0.30)) * kicks + Vector3.UP * air * (1.0 - flat)
		if _down > 0.0:
			var kd := smoothstep(0.5, 1.0, _down) * (1.0 - _one_knee) if k == 0 else smoothstep(0.0, 0.5, _down)      # one foot is planted first on the way up
			if k == 0:
				foot = foot.lerp(Vector3(0.17, _ankle, -0.20), smoothstep(0.2, 0.8, _down) * _one_knee)
			foot = foot.lerp(Vector3(-0.42, 0.10, sg * 0.17), kd)
			foot.x += 0.24 * sin(PI * _down) * (1.0 - k) * (1.0 - _one_knee)
			pitch = lerpf(pitch, -1.35, kd)
		var lie := {}
		var lies := flat                                      # how much this leg is lying down
		var kneels := 0.0
		if _diving:
			var pushes := k == int(dv.leg)
			lies = smoothstep(0.32 if pushes else 0.0, 1.0, _fall)
			if rises > 0.0:                                   # one foot is planted under them, then the other knee comes up
				lies = 1.0 - (smoothstep(0.10, 0.62, rises) if not pushes else smoothstep(0.48, 1.0, rises))
				foot.y += sin(PI * (1.0 - lies)) * 0.10
				foot.x += 0.16 * (1.0 - rises) * (0.0 if pushes else 1.0)
			else:
				var go := clampf(_fall_t / 0.17, 0.0, 1.0)
				foot += Vector3(-0.42 * smoothstep(0.0, 0.6, go), 0.0, 0.0) if pushes else Vector3(0.24, float(dv.drive), 0.0) * sin(PI * go)
				pitch = lerpf(pitch, -0.9 if pushes else -0.3, go)
			lie = _legs_dive(dv, pushes, sg, hip, hip_turn, -down_way, aloft, since)
			if rises > 0.0 and pushes:                        # and this one goes by way of the knee
				var kneel := smoothstep(0.0, 0.4, rises)
				lie.foot = (lie.foot as Vector3).lerp(Vector3(hip.x - 0.40, 0.10, hip.z + sg * 0.04), kneel)
				lie.knee = (lie.knee as Vector3).lerp(Vector3(hip.x + 0.06, 0.09, hip.z + sg * 0.04), kneel)
				pitch = lerpf(pitch, -1.2, kneel * lies)
			foot = foot.lerp(lie.foot, lies)
		elif _fall > 0.0:
			lie = _legs_down(k, hip, hip_turn, -down_way, on_back, on_side, sits)
			if _ache > 0.0:
				var hurts := _legs_ache(k, hip, hip_turn, on_back)
				lie = {"knee": (lie.knee as Vector3).lerp(hurts.knee, _ache), "foot": (lie.foot as Vector3).lerp(hurts.foot, _ache)}
			if rises > 0.0:                                   # the left foot is planted out in front, the right leg goes by way of the knee
				if k == 0:
					lies = 1.0 - smoothstep(0.06, 0.50, rises)
					foot.x += 0.24 * (1.0 - smoothstep(0.62, 1.0, rises))
				else:
					lies = 1.0 - smoothstep(0.56, 1.0, rises)
					kneels = smoothstep(0.10, 0.48, rises)
					lie.foot = (lie.foot as Vector3).lerp(Vector3(hip.x - 0.40, 0.10, hip.z + 0.04), kneels)
					lie.knee = (lie.knee as Vector3).lerp(Vector3(hip.x + 0.06, 0.09, hip.z + 0.04), kneels)
					if on_back:                               # folded out to the side, not straight through under them
						lie.foot += Vector3(0, 0, 0.26 * sin(PI * kneels))
						lie.knee += Vector3(0, 0, 0.42 * sin(PI * kneels))
					pitch = lerpf(pitch, -1.2, kneels * lies)
				foot.y += sin(PI * lies) * 0.08
			foot = foot.lerp(lie.foot, lies)
		if lies > 0.0:
			foot.y = maxf(foot.y, 0.075)
		if _knees > 0.0:                                      # shins flat, feet out to the sides
			var kn := _knees
			if keep.get("st", 0) in [Goalie.RISE, Goalie.UP]:     # getting up: one foot first, then the other
				kn = clampf(_knees * 2.2 - 1.2, 0.0, 1.0) if sg == _first_up else clampf(_knees * 1.5, 0.0, 1.0)
			foot = foot.lerp(Vector3(-0.10, 0.09, sg * 0.53), kn)
			if sg == _first_up:                               # that foot is planted out in front on the way
				foot.x += 0.24 * sin(clampf((_knees - kn) * 1.6, 0.0, 1.0) * PI)
			pitch = lerpf(pitch, -1.45, kn)
			var out_k := clampf(_kick * sg, 0.0, 1.0)
			foot = foot.lerp(Vector3(0.12, _ankle + 0.02, sg * 0.92), out_k)
			pitch = lerpf(pitch, 0.0, out_k)
		if _post != 0.0:                                      # the foot by the post is planted, the other leg lies along the goal line
			var by := absf(_post) * (1.0 - side_on)
			var there := sg * _post > 0.0
			foot = foot.lerp(Vector3(0.10, _ankle, sg * 0.34) if there else Vector3(-0.12, 0.09, sg * 0.66), by)
			pitch = lerpf(pitch, 0.0 if there else -1.45, by)
		if side_on > 0.0:                                     # legs trailing: the bottom one long, the top one bent
			var low := sg * _dive > 0.0
			var trail := Vector3(-0.12 if low else 0.10, 0.12 if low else 0.24, -signf(_dive) * (0.66 if low else 0.44))
			var first := Vector3(0.16 if low else 0.10, 0.30 if low else 0.10, signf(_dive) * (1.00 if low else 1.08))      # feet first: that leg is the upper one
			foot = foot.lerp(trail.lerp(first, _stack), side_on)
			foot.y += GoalieBody.heels(_body_of) * (0.5 if low else 1.0)
			pitch = lerpf(pitch, lerpf(-0.6, 0.0, _stack), side_on)
		if is_goalie:
			var off_ice := clampf(-_reach.x * sg / 0.5, 0.0, 1.4) * (1.0 - _knees) * (1.0 - side_on)      # stretching for one: the other leg comes up and out
			foot += Vector3(-0.10, 0.17, sg * 0.10) * off_ice
			pitch -= 0.45 * off_ice
			foot.y += fly * (1.0 - side_on)
			var jumps := smoothstep(0.03, 0.22, float(_body_of.air)) * (1.0 - _knees) * (1.0 - side_on)      # off both feet: heels up behind, toes down
			foot += Vector3(-0.16 - 0.10 * k, 0.07 + 0.05 * k, sg * 0.04) * jumps
			pitch -= 0.75 * jumps
		if sit:
			foot = foot.lerp(Vector3(0.40 + (0.05 if k == 0 else -0.04), _ankle, sg * 0.17), _sat)
			pitch *= 1.0 - _sat
		if not vault.is_empty():
			var st := _vault_foot(vault, k)
			foot = st[0]
			pitch = st[1]
		elif up and not sit and not is_goalie:
			foot = _feet_clear(foot)
			if k == 1 and d.hop <= 0.02 and kick < 0.0:       # and out of the way of the other one: past it, not through it
				var other: Vector3 = _now[_id["foot_l"]].origin
				var dx := foot.x - other.x
				foot.z = maxf(foot.z, other.z + sqrt(maxf(FEET_APART * FEET_APART - dx * dx, 0.0)))
		if (foot - hip).length() > (_thigh + _shin) * 0.995 and flat < 0.5:   # leg nearly straight: come up on the toes
			foot = hip + (foot - hip).normalized() * (_thigh + _shin) * 0.995
		var toes := Vector3(1, 0, sg * (0.22 if role != "ref" else 0.3))
		var pole := (toes + Vector3(0, 0.15, 0)).lerp((lie.knee - hip).normalized() if lies > 0.0 else Vector3.ZERO, lies) if not sit else toes.lerp(Vector3(0.5, 1, 0), _sat)
		if _down > (0.75 if k == 0 else 0.4):
			pole = Vector3(1, -0.4, sg * 0.1) if k == 1 or _one_knee <= 0.0 else Vector3(1, 0.6, -0.25)
		if not vault.is_empty():                              # knees up in front, the second one out to the side as it comes across
			pole = pole.lerp(Vector3(1.0, 0.7, sg * (0.1 if k == 0 else 0.9)), _vault_up(vault.k))
		if _knees > 0.0:
			pole = pole.lerp(Vector3(1.0, -0.7, -sg * 0.45).lerp(Vector3(0.6, 0.8, 0.0), clampf(_kick * sg * 1.4, 0.0, 1.0)), _knees)
		if _post != 0.0:
			pole = pole.lerp(Vector3(1.0, 0.9, sg * 0.35) if sg * _post > 0.0 else Vector3(1.0, -0.7, -sg * 0.15), absf(_post))
		if side_on > 0.0:
			pole = pole.lerp(Vector3(1.0, 0.25, 0.0).lerp(Vector3(1.0, 0.5, 0.0), _stack), side_on)
		if rises > 0.0:
			var line := (foot - hip).normalized()
			var now := pole - line * pole.dot(line)
			var was_way := _knee_way[k] - line * _knee_way[k].dot(line)
			if now.length() > 0.01 and was_way.length() > 0.01:
				var gap := was_way.signed_angle_to(now, line)
				pole = was_way.normalized().rotated(line, clampf(gap, -KNEE_TURN * dt, KNEE_TURN * dt))
		var knee := _bend(hip, foot, _thigh, _shin, pole)
		for _n in 5:                                          # knees stay on top of the ice
			if knee.y > 0.075: break
			pole = pole.normalized() + Vector3(0, 0.45, 0)
			knee = _bend(hip, foot, _thigh, _shin, pole)
		if _fall > 0.0:
			if rises > 0.0 and knee.distance_to(_knee_at[k]) > KNEE_FAST * dt:
				knee = _bend(hip, foot, _thigh, _shin, _knee_at[k].move_toward(knee, KNEE_FAST * dt) - hip)
				for _n in 6:
					if knee.y > 0.075: break
					knee = _bend(hip, foot, _thigh, _shin, knee - hip + Vector3(0, 0.12, 0))
			_knee_at[k] = knee
			var bent := knee - hip - (foot - hip).normalized() * (knee - hip).dot((foot - hip).normalized())
			if bent.length() > 0.02:
				_knee_way[k] = bent.normalized()
		var bend_side := (knee - hip).cross(foot - knee)
		var out := bend_side.normalized() if bend_side.length() > 0.004 else Vector3(0, 0, -1)
		if out.dot(Vector3(0, 0, -1)) < 0.0 and flat < 0.3 and _down < 0.3 and _knees < 0.3 and _post == 0.0 and side_on < 0.3 and not sit:
			out = -out
		_limb("thigh_" + s, "calf_" + s, "foot_" + s, hip, knee, foot, Vector3(0, 0, -1), out)
		var heading := Basis(Vector3.UP, -sg * (0.16 if role == "player" else 0.28) * (1.0 - _go * 0.7) + hip_turn.get_euler().y * 0.4)
		var step := heading * Basis(Vector3.BACK, pitch)
		if side_on > 0.0:                                     # soles away from the body
			step = Basis(Vector3.RIGHT, _dive * lerpf(1.1, -1.35, _stack)) * step
		var along_shin := flat if rises <= 0.0 or _diving else lies * (1.0 - kneels)
		if along_shin > 0.0:                                  # the shoe follows the shin
			var shin := (foot - knee).normalized()
			var toe: Vector3 = (hip_turn.x * (0.8 if on_back else 0.3) + shin * (0.5 if on_back else 0.9)).normalized()
			toe.y = maxf(toe.y, (0.05 - foot.y) / 0.2)
			toe = toe.normalized()
			var sole := (-shin - toe * (-shin).dot(toe))
			if sole.length() > 0.05:
				sole = sole.normalized()
				step = Basis(step.get_rotation_quaternion().slerp(Basis(toe, sole, toe.cross(sole)).get_rotation_quaternion(), along_shin))
		var ankle := step.y.angle_to(knee - foot)
		var ease_by := Basis.IDENTITY
		if ankle > ANKLE and ankle < 3.0:                     # the shoe gives, not the ankle
			ease_by = Basis(step.y.cross(knee - foot).normalized(), ankle - ANKLE)
			step = ease_by * step
		_put("foot_" + s, step, foot)
		var toes_up := clampf(-pitch, 0.0, 0.6) * (1.0 - flat) * (1.0 - _down)       # toes stay flat as the heel comes up
		_put("ball_" + s, ease_by * heading * Basis(Vector3.BACK, pitch + toes_up) if flat <= 0.0 and side_on <= 0.0 else step, _carry("foot_" + s, "ball_" + s))
	_was_shift = _shift
	_hits = flung
	_shift = _shift.lerp(Vector2.ZERO, 1.0 - exp(-dt * 12.0)) if not _first else Vector2.ZERO
	if _walls and not is_goalie:
		_stay_in(["head", "spine_03", "pelvis", "upperarm_l", "upperarm_r", "calf_l", "calf_r", "foot_l", "foot_r"])
	_pose_broom(d, dt)
	if _walls and not is_goalie and (_fall > 0.0 or flung):
		_stay_in(["lowerarm_l", "lowerarm_r", "hand_l", "hand_r"])
	if limp or _fall > 0.0 and (falls.limp as Dictionary).has(d.get("tumble", "")) and not d.rise and _fall_t < 0.2:
		_go_limp(d, dt)
	_send()
	_hang(d.vel, dt)


# ---------------------------------------------------------------- knocked out
const JOINTS := {Limp.HIP_L: "thigh_l", Limp.HIP_R: "thigh_r", Limp.KN_L: "calf_l", Limp.KN_R: "calf_r", Limp.FT_L: "foot_l", Limp.FT_R: "foot_r", Limp.EL_L: "lowerarm_l", Limp.EL_R: "lowerarm_r", Limp.HA_L: "hand_l", Limp.HA_R: "hand_r", Limp.NECK: "neck_01"}

## The pose worked out above is where it starts, and what they get up into. In between the body does what it likes.
func _go_limp(d: Dictionary, dt: float) -> void:
	_to_ice = transform if _m > 0.0 else transform * Transform3D(MIRROR, Vector3.ZERO)
	if limp == null:
		_limp_at = _to_ice
		_limp_was = Vector2(position.x, position.z)
		var p := PackedVector3Array()
		p.resize(Limp.COUNT)
		for k: int in JOINTS:
			p[k] = (_now[_id[JOINTS[k]]] as Transform3D).origin
		p[Limp.SH_L] = _carry("spine_03", "upperarm_l")
		p[Limp.SH_R] = _carry("spine_03", "upperarm_r")
		p[Limp.WAIST] = _carry("spine_01", "spine_02")
		var head := _spin("head")
		p[Limp.HEAD] = (_now[_id.head] as Transform3D).origin + head * Vector3(0.02, 0.09, 0)
		p[Limp.NOSE] = p[Limp.HEAD] + head * Vector3(0.13, 0, 0)
		_limp_turn.clear()
		for b: String in LIMP_ORDER:
			var q := (_now[_id[b]] as Transform3D).basis.get_rotation_quaternion()
			_limp_turn[b] = [q, q]
		var seat := (_now[_id.pelvis] as Transform3D).origin
		_limp_seat = [seat, seat]
		limp = Limp.new()
		limp.start(p, falls.limp[d.tumble], falls.limp.all, float(d.get("spin", 1.0)) * _m, _fat)
	_limp_at.origin += Vector3(position.x - _limp_was.x, 0, position.z - _limp_was.y)      # the game says how far they slide
	_limp_was = Vector2(position.x, position.z)
	limp.step(dt, _in_rink if Rink.edge(Vector2(position.x, position.z)) > -2.6 else Callable())
	var by := 1.0 - smoothstep(0.05, 0.45, _rises)
	if by <= 0.0 or _fall <= 0.0:
		limp = null
		return
	var own := _now.duplicate() if by < 1.0 else []
	var to := _to_ice.affine_inverse() * _limp_at
	var p := PackedVector3Array()
	for v in limp.shown():
		p.append(to * v)
	_wear_limp(p)
	_ease_limp(to, dt)
	if by < 1.0:                                              # getting up out of it
		for i in _sent:
			var a: Transform3D = own[i]
			var b: Transform3D = _now[i]
			_now[i] = Transform3D(Basis(a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), by)).scaled_local(b.basis.get_scale()), a.origin.lerp(b.origin, by))


const LIMP_ORDER := ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "head", "clavicle_l", "upperarm_l", "lowerarm_l", "hand_l", "clavicle_r", "upperarm_r", "lowerarm_r", "hand_r",
	"thigh_l", "calf_l", "foot_l", "ball_l", "thigh_r", "calf_r", "foot_r", "ball_r"]
const LIMP_NEXT := {"upperarm_l": "lowerarm_l", "upperarm_r": "lowerarm_r", "lowerarm_l": "hand_l", "lowerarm_r": "hand_r"}
const LIMP_LOW := 0.04
var _limp_turn := {}                     # bone -> how it's turned, and how it's turned a moment later: the picture follows the one that follows the body
var _limp_seat: Array = []

## Nothing twitches: every joint turns toward where it should be, and never in one jump (playtest, R46). Kept in the frame the fall began in.
func _ease_limp(to: Transform3D, dt: float) -> void:
	var by := 1.0 - exp(-dt * float(falls.limp.follow))
	var back := to.affine_inverse()
	var spin := to.basis.get_rotation_quaternion()
	var seat := back * (_now[_id.pelvis] as Transform3D).origin
	_limp_seat[0] = (_limp_seat[0] as Vector3).lerp(seat, by)
	_limp_seat[1] = (_limp_seat[1] as Vector3).lerp(_limp_seat[0], by)
	for b: String in LIMP_ORDER:
		var i: int = _id[b]
		var q := (spin.inverse() * (_now[i] as Transform3D).basis.get_rotation_quaternion()).normalized()
		var s: Array = _limp_turn[b]
		s[0] = (s[0] as Quaternion).slerp(q, by).normalized()
		s[1] = (s[1] as Quaternion).slerp(s[0], by).normalized()
		var at: Vector3 = to * (_limp_seat[1] as Vector3) if b == "pelvis" else _now[_up[i]] * (_rest_in[_up[i]] * _rest[i].origin)
		_now[i] = Transform3D(Basis((spin * (s[1] as Quaternion)).normalized()), at)
		if LIMP_NEXT.has(b):                                  # lagging behind is no reason to go through the ice
			var c: int = _id[LIMP_NEXT[b]]
			var arm := (_now[i] as Transform3D) * (_rest_in[i] * _rest[c].origin) - at
			var flat := Vector2(arm.x, arm.z).length()
			if at.y + arm.y < LIMP_LOW and flat > 0.01:
				var up_by := asin(clampf((LIMP_LOW - at.y) / arm.length(), -1.0, 1.0)) - asin(clampf(arm.y / arm.length(), -1.0, 1.0))
				_now[i] = Transform3D(Basis(arm.cross(Vector3.UP).normalized(), up_by) * (_now[i] as Transform3D).basis, at)


func _in_rink(at: Vector3, r: float) -> Vector3:
	var w := _limp_at * at
	var e := Rink.edge(Vector2(w.x, w.z)) + r
	if e <= 0.0:
		return at
	var n := Rink.edge_normal(Vector2(w.x, w.z)) * e
	return _limp_at.affine_inverse() * (w - Vector3(n.x, 0, n.y))


## b, but turned no further than that from a.
static func _within(a: Quaternion, b: Quaternion, most: float) -> Quaternion:
	var off := a.angle_to(b)
	return b if off <= most else a.slerp(b, most / off)


static func _upright(up: Vector3, side: Vector3) -> Basis:      # y along the back, z to their right
	var y := up.normalized()
	var z := (side - y * side.dot(y)).normalized()
	return Basis(y.cross(z), y, z)


## The bones, laid along those points.
func _wear_limp(p: PackedVector3Array) -> void:
	var hips := (p[Limp.HIP_L] + p[Limp.HIP_R]) * 0.5
	var chest_at := (p[Limp.SH_L] + p[Limp.SH_R]) * 0.5
	var low := _upright(p[Limp.WAIST] - hips, p[Limp.HIP_R] - p[Limp.HIP_L])
	var high := _upright(chest_at - p[Limp.WAIST], p[Limp.SH_R] - p[Limp.SH_L])
	_put("pelvis", low, hips + low * (_at0("pelvis") - (_at0("thigh_l") + _at0("thigh_r")) * 0.5))
	var q0 := low.get_rotation_quaternion()
	var q1 := _within(q0, high.get_rotation_quaternion(), 0.70)
	high = Basis(q1)
	var last := "pelvis"
	for k in 3:
		var b := "spine_0%d" % (k + 1)
		_put(b, Basis(q0.slerp(q1, [0.25, 0.7, 1.0][k])), _carry(last, b))
		last = b
	var into := 0.0                                           # the chest is deeper than its joints: up until it lies on the ice
	for o: Array in [["spine_03", Vector3(0, 0.09, 0)], ["pelvis", Vector3(0, -0.01, 0)]]:
		var turn := _spin(o[0])
		var a := 0.15 + _fat
		into = maxf(into, Vector3(a * turn.x.y, a * turn.y.y, (a + 0.045) * turn.z.y).length() - ((_now[_id[o[0]]] as Transform3D).origin + turn * (o[1] as Vector3)).y)
	for b: String in ["pelvis", "spine_01", "spine_02", "spine_03"]:
		_now[_id[b]].origin.y += clampf(into, 0.0, 0.20)
	var neck := _carry("spine_03", "neck_01")
	var nose := p[Limp.NOSE] - p[Limp.HEAD]
	var up := (p[Limp.HEAD] - p[Limp.NECK]).normalized()
	var x := (nose - up * nose.dot(up)).normalized()
	var skull := Basis(_within(q1, Basis(x, up, x.cross(up)).get_rotation_quaternion(), 0.75))
	_put("neck_01", Basis(q1.slerp(skull.get_rotation_quaternion(), 0.45)), neck)
	_put("head", skull, _carry("neck_01", "head"))
	var mid := (_now[_id.head] as Transform3D).origin + skull * Vector3(0.02, 0.09, 0) - neck
	var least := Limp.THICK[Limp.HEAD] - neck.y               # the head rests on the ice, not in it
	if mid.y < least:
		var up_by := asin(clampf(least / mid.length(), -1.0, 1.0)) - asin(clampf(mid.y / mid.length(), -1.0, 1.0))
		var lift := Basis(mid.cross(Vector3.UP).normalized(), up_by)
		skull = Basis(_within(q1, (lift * skull).get_rotation_quaternion(), lerpf(1.3, 0.95, smoothstep(1.0, 2.0, limp.t))))
		_put("neck_01", Basis(q1.slerp(skull.get_rotation_quaternion(), 0.45)), neck)
		_put("head", skull, _carry("neck_01", "head"))
		var still := Limp.THICK[Limp.HEAD] - ((_now[_id.head] as Transform3D).origin + skull * Vector3(0.02, 0.09, 0)).y
		if still > 0.0:                                       # the neck can't do all of it: the head holds the shoulders up
			for b: String in ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "head"]:
				_now[_id[b]].origin.y += still
	for k in 2:
		var s := "l" if k == 0 else "r"
		var hip := _carry("pelvis", "thigh_" + s)
		var knee := hip + (p[Limp.KN_L + k] - p[Limp.HIP_L + k]).normalized() * _thigh
		var foot := knee + (p[Limp.FT_L + k] - p[Limp.KN_L + k]).normalized() * _shin
		var out := (knee - hip).cross(foot - knee)
		out = (-low.z * 0.02 + out).normalized()              # nearly straight: the way the hips face
		_limb("thigh_" + s, "calf_" + s, "foot_" + s, hip, knee, foot, Vector3(0, 0, -1), out)
		var shin := (foot - knee).normalized()
		var toe := (low.x * 0.45 + shin * 0.75)               # hanging, and flat on the ice if that's in the way
		toe.y = maxf(toe.y, (0.05 - foot.y) / 0.2)
		toe = toe.normalized()
		var sole := (-shin - toe * (-shin).dot(toe))
		sole = sole.normalized() if sole.length() > 0.05 else low.y
		_put("foot_" + s, Basis(toe, sole, toe.cross(sole)), foot)
		_put("ball_" + s, Basis(toe, sole, toe.cross(sole)), _carry("foot_" + s, "ball_" + s))
		_put("clavicle_" + s, high, _carry("spine_03", "clavicle_" + s))
		var sh := _carry("clavicle_" + s, "upperarm_" + s)
		var elbow := sh + (p[Limp.EL_L + k] - p[Limp.SH_L + k]).normalized() * _uarm
		var wrist := elbow + (p[Limp.HA_L + k] - p[Limp.EL_L + k]).normalized() * _farm
		var side0 := (_at0("lowerarm_" + s) - _at0("upperarm_" + s)).cross(_at0("hand_" + s) - _at0("lowerarm_" + s)).normalized()
		var bent := (elbow - sh).cross(wrist - elbow)
		bent = (high.z * 0.004 + bent).normalized() if bent.length() < 0.02 else bent.normalized()
		_limb("upperarm_" + s, "lowerarm_" + s, "hand_" + s, sh, elbow, wrist, side0, bent)
		var fore := (wrist - elbow).normalized()
		var thumb := high.y * 0.5 + high.x * 0.7
		var drop := Vector3(0, -0.35, 0) if wrist.y > 0.14 else Vector3.ZERO      # the hand hangs off the wrist
		_put("hand_" + s, _hand_turn(_hold[s], (fore + drop).normalized(), thumb), wrist)


# ---------------------------------------------------------------- climbing the boards
## Hand on the rail, the near leg over, seat across, then the other leg.
func _vault_up(k: float) -> float:
	return smoothstep(0.08, 0.40, k) * (1.0 - smoothstep(0.66, 0.94, k))


## A spot measured from the boards (ahead = past them), as the figure sees it.
func _by_rail(v: Dictionary, ahead: float, y: float, across: float) -> Vector3:
	var x: float = (ahead + float(v.rail)) / _size
	var t: float = v.turn
	return Vector3(x * cos(t) + across * sin(t), y / _size, -x * sin(t) + across * cos(t))


## When, how far past the boards, how high above the ice, toe down.
const LEAD: Array[Vector4] = [Vector4(0.0, -0.44, 0.09, 0.0), Vector4(0.10, -0.44, 0.09, -0.3), Vector4(0.24, -0.20, 0.95, -0.7), Vector4(0.34, 0.02, 1.32, -0.3), Vector4(0.50, 0.30, 0.80, -0.5), Vector4(0.74, 0.44, 0.09, -0.1), Vector4(1.0, 0.44, 0.09, 0.0)]
const TRAIL: Array[Vector4] = [Vector4(0.0, -0.44, 0.09, 0.0), Vector4(0.26, -0.44, 0.09, -0.5), Vector4(0.46, -0.34, 0.72, -1.0), Vector4(0.60, -0.10, 1.30, -0.9), Vector4(0.70, 0.14, 1.28, -0.6), Vector4(0.88, 0.48, 0.45, -0.4), Vector4(1.0, 0.56, 0.09, 0.0)]


func _vault_foot(v: Dictionary, leg: int) -> Array:
	var keys := LEAD if leg == 0 else TRAIL
	var k: float = v.k
	var n := 0
	while n < keys.size() - 2 and k > keys[n + 1].x:
		n += 1
	var a := keys[n]
	var b := keys[n + 1]
	var before := keys[maxi(n - 1, 0)]
	var after := keys[mini(n + 2, keys.size() - 1)]
	var t := clampf((k - a.x) / (b.x - a.x), 0.0, 1.0)
	var at := a.cubic_interpolate_in_time(b, before, after, t, b.x - a.x, before.x - a.x, after.x - a.x)
	var y := maxf(at.z, 0.09)
	if absf(at.y) < 0.14:                                     # never through the top of the boards
		y = maxf(y, Rink.BOARD_H + 0.10)
	var over := 1.0 - smoothstep(0.1, 0.4, absf(at.y))         # the second leg comes round in front, once the hand is out of the way
	return [_by_rail(v, at.y, y, -0.13 if leg == 0 else lerpf(0.13, 0.32, over)), at.w]


## Where a leg ends up on somebody who has gone down. back_way: along the ice from the head toward the feet.
func _legs_down(k: int, hip: Vector3, turn: Basis, back_way: Vector3, on_back: bool, on_side: bool, sits: bool) -> Dictionary:
	var sg := -1.0 if k == 0 else 1.0
	var v := _fall_no % 3
	var first := (k == 0) == (_fall_no < 3)                 # the same fall, the other leg
	var across := Vector3(turn.z.x, 0, turn.z.z) * sg     # out to this leg's side, along the ice
	var front := Vector3(turn.x.x, 0, turn.x.z)
	var t: Vector3
	var s: Vector3
	if sits:
		t = back_way * 0.85 + Vector3.UP * (0.40 if first else 0.15) + across * 0.25
		s = back_way * 0.9 - Vector3.UP * 0.5 + across * 0.1
	elif on_back:
		var air := exp(-maxf(_fall_t - 0.15, 0.0) * 3.0)      # feet fly up, then drop
		if v == 2:
			t = back_way.lerp(back_way * 0.5 + Vector3.UP * 0.85, air) + across * 0.2
			s = back_way.lerp(back_way * 0.7 + Vector3.UP * 0.5, air) + across * 0.1
		else:
			t = back_way + across * 0.18 + Vector3.UP * (0.75 if first else 0.12)
			s = back_way * (0.45 if first else 1.0) - Vector3.UP * (0.9 if first else 0.2)
	elif on_side:
		if turn.z.y * sg < 0.0:                          # the one underneath
			t = back_way + front * 0.15
			s = back_way - front * (0.1 + 0.25 * v)
		else:
			t = back_way * (0.55 + 0.2 * v) + front * 0.7
			s = back_way * 0.9 - front * 0.35 - Vector3.UP * 0.3
	elif v == 0 and first:                               # on their front, one heel up
		var calm := exp(-maxf(_fall_t - 0.2, 0.0) * 2.2)     # and it comes down again
		t = back_way + across * 0.12 + Vector3.DOWN * 0.4
		s = back_way * lerpf(1.0, 0.55, calm) + Vector3.UP * lerpf(-0.1, 0.8, calm)
	elif v == 2 and first:                               # one knee drawn up beside them
		t = back_way * 0.45 + across * 0.85
		s = back_way * 0.95 - across * 0.35
	else:
		t = back_way + across * (0.12 if v != 1 else 0.28) + Vector3.DOWN * 0.4
		s = back_way + across * (0.05 if v != 1 else 0.2) + Vector3.DOWN * 0.2
	var knee := _along(hip, t, _thigh, 0.095)
	return {"knee": knee, "foot": _along(knee, s, _shin, 0.085)}


var _ache := 0.0                       # writhing on the ice, 0 to 1
var _ache_t := 0.0

## Hurt: one knee pulled up to the chest, the other heel digging at the ice.
func _legs_ache(k: int, hip: Vector3, turn: Basis, on_back: bool) -> Dictionary:
	var sg := -1.0 if k == 0 else 1.0
	var sore := (k == 0) == (_fall_no < 3)
	var dig := 0.5 + 0.5 * sin(_ache_t * 3.3 + (0.0 if sore else 1.4))
	var up := turn.x                                       # the way their front faces
	var head := turn.y
	var t: Vector3
	var s: Vector3
	if sore:
		t = up * 0.95 + head * (0.30 + 0.12 * dig)
		s = -head * 0.75 - up * (0.62 - 0.25 * dig)
	else:
		var bent := lerpf(0.10, 0.62, dig * dig) if on_back else lerpf(0.35, 0.80, dig)
		t = up * bent - head * 0.85 + turn.z * sg * 0.12
		s = -head - up * bent * 0.8
	var knee := _along(hip, t, _thigh, 0.095)
	return {"knee": knee, "foot": _along(knee, s, _shin, 0.085)}


## And where the hands are: round that knee if they're on their back, or on their ribs with the other fist beating the ice.
func _hands_ache(k: int, chest: Basis) -> Vector3:
	var sore := "l" if _fall_no < 3 else "r"
	var sg := -1.0 if k == 0 else 1.0
	if _on_back:
		var knee: Vector3 = _now[_id["calf_" + sore]].origin
		var hip: Vector3 = _now[_id["thigh_" + sore]].origin
		return knee + (knee - hip).normalized() * 0.03 + chest.z * sg * 0.085 - chest.y * 0.02 + chest.x * 0.03
	if (k == 0) == (sore == "l"):
		return _now[_id["spine_03"]].origin + chest * Vector3(0.20 + maxf(_fat, 0.0), -0.16 + 0.03 * sin(_ache_t * 5.0), sg * 0.02)
	var beat := pow(maxf(sin(_ache_t * 7.5), 0.0), 2.0) * smoothstep(-0.2, 0.4, sin(_ache_t * 1.3))
	var at := _carry("spine_03", "upperarm_l" if k == 0 else "upperarm_r") + chest * Vector3(0.42, 0.16, 0.0)
	return Vector3(at.x, 0.07 + 0.24 * beat, at.z)


## The same for a dive: trailing in the air, whipping up as the chest lands, then settling on the ice.
func _legs_dive(dv: Dictionary, pushes: bool, sg: float, hip: Vector3, turn: Basis, back_way: Vector3, in_air: float, since: float) -> Dictionary:
	var across := Vector3(turn.z.x, 0, turn.z.z) * sg
	var calm := exp(-maxf(since, 0.0) * 4.0)
	var whip := float(dv.heel) * smoothstep(-0.12, 0.08, since) * calm * (1.0 if pushes else 0.65)
	var kick := sin(maxf(since, 0.0) * 11.0 + (0.0 if pushes else 2.2)) * 0.16 * calm                  # they don't settle together
	var tuck := float(dv.tuck) * smoothstep(-0.05, 0.3, since) if not pushes else 0.0
	var t := back_way + across * (float(dv.apart) + 0.10 * in_air + 0.8 * tuck) + Vector3.UP * (0.10 * in_air + 0.25 * whip) - back_way * 0.5 * tuck
	var s := back_way + across * (float(dv.apart) * 0.6 - 0.5 * tuck + kick) + Vector3.UP * (whip * 1.3 + (0.25 if pushes else -0.05) * in_air)
	var rest := Vector3.DOWN * 0.6 * smoothstep(-0.02, 0.30, since)                                    # their weight's on the ice
	var knee := _along(hip, t + rest * (1.0 - 0.3 * whip), _thigh, 0.095)
	return {"knee": knee, "foot": _along(knee, s + rest * 0.5, _shin, 0.085)}


## Where the body is over the ice, for its shadow: [middle, which way it lies, how long it is].
func ground() -> Array:
	var a := global_transform * _now[_id["head"]].origin
	var b := global_transform * ((_now[_id["foot_l"]].origin + _now[_id["foot_r"]].origin) * 0.5)
	var way := Vector2(a.x - b.x, a.z - b.z)
	return [Vector2(a.x + b.x, a.z + b.z) * 0.5, way.angle(), way.length()]


## A bone's length from here that way, but never below this height.
func _along(from: Vector3, way: Vector3, far: float, least: float) -> Vector3:
	var to := from + way.normalized() * far
	if to.y >= least:
		return to
	var drop := clampf(from.y - least, -far * 0.9, far * 0.9)
	var level := Vector2(way.x, way.z).normalized() * sqrt(far * far - drop * drop)
	return Vector3(from.x + level.x, from.y - drop, from.z + level.y)


## Hands and broom of somebody lying down: [hands, tip].
func _broom_down(mid: Vector3, chest: Basis) -> Array:
	var v := _fall_no % 3
	var head := Vector3(chest.y.x, 0, chest.y.z).normalized()
	var across := Vector3(chest.z.x, 0, chest.z.z)
	across = across.normalized() if across.length() > 0.4 else Vector3(-head.z, 0, head.x)
	if _fall_no >= 3 and v != 0:
		across = across.rotated(Vector3.UP, 0.5)
	if chest.x.y > 0.5:                                  # on their back
		across = across if _fall_no < 3 else -across
		if v == 2:                                       # broom up over the head
			return [mid + head * 0.36 + Vector3(0, 0.16, 0), mid + head * 0.95 + across * 0.85 + Vector3(0, -0.05, 0)]
		return [mid + Vector3(0, 0.36, 0) - head * 0.12, mid - head * 0.45 + across * 0.95 + Vector3(0, 0.10, 0)]
	if chest.x.y > -0.5:                                 # on their side
		var front := Vector3(chest.x.x, 0, chest.x.z).normalized()
		return [mid + front * 0.42 + head * 0.1, mid + front * (1.0 - 0.2 * v) + head * (0.9 - 0.8 * v)]
	if v == 1:                                           # on their front, broom out to the side
		return [mid + head * 0.40, mid + head * 0.75 + across * 1.0]
	return [mid + head * 0.45 + across * 0.05, mid + head * 1.5 + across * (0.15 + 0.2 * v)]


## The same moment, seen as a right-hander of the model's own height would.
func _own(raw: Dictionary) -> Dictionary:
	if _m > 0.0 and is_equal_approx(_size, 1.0):
		return raw
	var d := raw.duplicate()
	for k: String in ["ball", "look", "high", "draw_at", "draw_way"]:
		if raw.get(k) != null:
			d[k] = _to_own(raw[k])
	d.side = float(raw.side) * _m
	if raw.has("weave"):
		d.weave_to = float(raw.weave_to) * _m / _size
		d.weave_mid = float(raw.weave_mid) * _m / _size
	d.hop = float(raw.hop) / _size
	if raw.has("vault"):
		d.vault = (raw.vault as Dictionary).duplicate()
		d.vault.turn = float(raw.vault.turn) * _m
	d.limb = Vector2(raw.limb.x * _m, raw.limb.y) / _size
	if raw.has("hands"):
		var h: Array = raw.hands
		d.hands = [_to_own(h[0]), _to_own(h[1])] if _m > 0.0 else [_to_own(h[1]), _to_own(h[0])]
	if raw.has("keep"):
		d.keep = (raw.keep as Dictionary).duplicate()
		d.keep.way = float(raw.keep.way) * _m
		for k: String in ["kick", "dive", "post"]:
			if raw.keep.has(k):
				d.keep[k] = float(raw.keep[k]) * _m
		if raw.keep.has("swing_at"):
			d.keep.swing_at = Vector2(raw.keep.swing_at.x, raw.keep.swing_at.y * _m) / _size
			d.keep.swing_way = float(raw.keep.swing_way) * _m
		if raw.keep.has("save_at"):
			d.keep.save_at = Vector2(raw.keep.save_at.x * _m, raw.keep.save_at.y / _size)
		if raw.keep.get("grab") != null:
			d.keep.grab = _to_own(raw.keep.grab)
	return d


func _to_own(v: Vector3) -> Vector3:
	return Vector3(v.x, v.y, v.z * _m) / _size


## Goalies: ease between standing, knees, a dive and curling up on the ball.
func _keeper(k: Dictionary, dt: float) -> void:
	var st: int = k.get("st", 0)
	var way: float = k.get("way", 0.0)
	_still = k.get("still", false)
	if k.has("knees"):                               # the game says how far into each they are, so the ball hits what you see
		var fast := dt * (14.0 if not _first else 999.0)
		_knees = move_toward(_knees, k.knees, fast)
		_cover = move_toward(_cover, k.cover, fast)
		_dive = move_toward(_dive, k.dive, fast)
		_kick = move_toward(_kick, k.kick, fast)
		_post = move_toward(_post, k.post, fast)
		_big = move_toward(_big, k.wide, fast)
	else:
		var down := st == Goalie.DOWN or st == Goalie.COVER
		_knees = move_toward(_knees, 1.0 if down else 0.0, dt * (9.0 if down else 2.6))
		_cover = move_toward(_cover, 1.0 if st == Goalie.COVER else 0.0, dt * (6.0 if st == Goalie.COVER else 2.8))
		_dive = move_toward(_dive, way if st in [Goalie.DIVE, Goalie.STACK] else 0.0, dt * (6.5 if st in [Goalie.DIVE, Goalie.STACK] else 2.4))
		_kick = move_toward(_kick, way if st in [Goalie.DOWN, Goalie.STACK] else 0.0, dt * (8.0 if st == Goalie.DOWN else 3.0))
		_post = move_toward(_post, 0.0, dt * 4.0)
		_big = move_toward(_big, 0.0, dt * 4.0)
	_throw = float(k.get("throw", 9.0))
	_saved = float(k.get("saved", 9.0))
	_save_at = k.get("save_at", Vector2.ZERO)
	_save_no = int(k.get("save_no", 0))
	_save_w = smoothstep(0.0, 0.07, _saved) * (1.0 - smoothstep(0.55, 0.95, _saved)) * (1.0 - _cover) if k.get("grab") == null else 0.0
	if way != 0.0 and st in [Goalie.DOWN, Goalie.DIVE, Goalie.STACK]:
		_first_up = signf(way)
	_slump = move_toward(_slump, float(k.get("slump", 0.0)), dt * 1.8)


## How far away the ball feels, 0 to 1.
func _alert_lost() -> float:
	return 1.0 - clampf(_alert * 2.0, 0.0, 1.0)


## Properly running, not sidestepping.
func _run_off(ahead: float) -> float:
	return smoothstep(1.4, 2.6, absf(ahead))


## Goalies: shifting their weight, sidestepping, and a save that overshoots a touch and settles.
func _keep_moving(d: Dictionary, dt: float, across: float, ahead: float) -> void:
	_clock += dt
	var far: float = (d.look as Vector3).length() if d.get("look") != null else 5.0
	var alert := 1.0 - smoothstep(9.0, 24.0, far)
	var keep: Dictionary = d.get("keep", {})
	_alert = lerpf(_alert, alert, 1.0 - exp(-dt * 4.0)) if not keep.has("alert") else float(keep.alert)
	var beat := sin(_clock * (1.3 + 1.5 * _alert)) * 0.7 + sin(_clock * 0.83 + 1.0) * 0.3
	var busy := maxf(maxf(_knees, absf(_post)), clampf((d.limb as Vector2).length() * 4.0, 0.0, 1.0))      # no swaying in the middle of a save
	_sway = lerpf(_sway, beat * (0.55 + 0.45 * _alert) * (1.0 - busy) if not _still else 0.0, 1.0 - exp(-dt * (6.0 + 10.0 * busy)))
	_slide = lerpf(_slide, across if absf(across) > 0.15 else 0.0, 1.0 - exp(-dt * 14.0))
	_step = fposmod(_step + dt * clampf(absf(_slide) * 1.9, 0.0, 5.5), 1.0) if absf(_slide) > 0.12 else 0.0
	var pull: Vector2                                                          # a spring, a little loose
	var steps := maxi(ceili(dt / 0.008), 1)
	for _n in steps:
		pull = ((d.limb as Vector2) - _reach) * 900.0 - _reach_v * 44.0
		_reach_v += pull * dt / steps
		_reach += _reach_v * dt / steps
	d.limb = _reach
	if absf(_slide) > 0.12 and _run_off(ahead) < 0.5:                          # the running legs stay out of it
		_go *= 1.0 - clampf(absf(_slide), 0.0, 1.0) * 0.6


## The body turns with a big swing.
func _twist(d: Dictionary) -> float:
	var a := float(d.get("twist", 0.0)) * _m
	if d.windup > 0.0:
		a = -clampf(d.windup / 0.5, 0.0, 1.0) * 0.95
		if d.golf:                                   # opens up as the broom goes over the top
			a = -clampf((_around - 90.0) / 120.0, 0.0, 1.0) * 1.0
	elif d.swing in ["half", "full", "golf"]:
		a = lerpf(-0.95, 0.8, clampf(d.age / (d.delay + 0.1), 0.0, 1.0)) * (clampf(2.2 - d.age * 5.0, 0.0, 1.0) if d.swing == "half" else clampf(3.0 - d.age * 5.0, 0.0, 1.0))
	if d.get("back", false):                         # on the backhand it's the other shoulder that goes back
		a = -a
	if float(d.get("draw", -1.0)) >= 0.0:            # a won face-off: the shoulders go after the ball
		var u := (d.draw_way as Vector3).normalized()
		a -= u.z * (0.45 if u.z > 0.0 else 0.75) * smoothstep(0.03, 0.18, d.draw) * (1.0 - smoothstep(0.38, 0.6, d.draw))
	return a + _open + _lead_with


const RUN_BEND := 0.16                  # reaching for the ball at a run: no further down than this (R48: "too hunched over")
const LEAD_MOST := 0.50                 # and the shoulder on the broom's side goes in front (radians)
var _lead_with := 0.0
var _pumps := [0.0, 0.0]

## Round to a ball that's beside them or behind: the shoulders go first, and the broom comes with them.
const OPEN_FROM := 0.80                 # radians off straight ahead
const OPEN_MOST := 1.30
const OPEN_FAST := 7.0
var _open := 0.0

func _open_up(d: Dictionary, dt: float) -> void:
	var to := 0.0
	if d.ball != null and not d.has("legs") and d.st == 0 and d.windup <= 0.0 and not d.swing in ["half", "full", "golf"] and _fall <= 0.0 and not is_goalie:
		var at := Vector2(d.ball.x, d.ball.z)
		to = -signf(at.y) * clampf((absf(at.angle()) - OPEN_FROM) * 0.9, 0.0, OPEN_MOST) * smoothstep(0.35, 0.7, at.length())
		if absf(at.angle()) > 2.7 and absf(_open) > 0.2:      # right behind them: not from one side to the other
			to = signf(_open) * OPEN_MOST
	_open = to if _first else move_toward(_open, to, dt * OPEN_FAST)


## Where the broom goes back to and follows through to, in degrees. 0 is straight down, + is forward and up.
const ARCS := {"wrist": [-28.0, 74.0], "half": [-82.0, 80.0], "full": [-150.0, 168.0], "golf": [215.0, 500.0],
	"pass": [-35.0, 64.0], "flip": [-14.0, 82.0], "air": [-60.0, 80.0]}


## How far up over the shoulder the broom is: 0 up to level with the hands, 1 pointing straight up or past it.
func _over(deg: float) -> float:
	return smoothstep(-0.1, 0.8, -cos(deg_to_rad(deg)))


## out: how far the swing is tipped over (radians), so the bottom of it is out by the ball and not beside the feet.
func _arc(hands: Vector3, deg: float, z: float, out := 0.0) -> Vector3:
	var a := deg_to_rad(deg)
	return hands + Vector3(sin(a), -cos(a) * cos(out), z + sin(out) * maxf(cos(a), 0.0)).normalized() * _reach_l * 0.98


## Where the head is with the broom held out that way, this far from the hands. Not into the ice: flatter then, instead of shorter.
func _swung(hands: Vector3, way: Vector3, far: float) -> Vector3:
	var at := hands + way * far
	if at.y >= 0.1:
		return at
	var flat := Vector2(way.x, way.z + 0.05).normalized() * sqrt(maxf(far * far - pow(hands.y - 0.1, 2.0), 0.0))
	return Vector3(hands.x + flat.x, 0.1, hands.z + flat.y)


## One hand or two? Two to play the ball. Running without it, most people let one hand go; and one long arm reaches a ball that two can't.
func _pick_hold(d: Dictionary, dt: float, mid: Vector3) -> void:
	var b: Dictionary = Teams.gear().broom
	var want := Hold.BOTH
	var busy: bool = d.windup > 0.0 or d.swing != "" or d.hit or d.high != null or d.st != 0 or _fall > 0.05 or _cheer > 0.0 or d.has("vault") or d.push > 0.0
	if role == "player" and not is_goalie and not busy and not (_walls and Rink.edge(Vector2(position.x, position.z)) > -0.9):      # no room to swing an arm beside the boards
		var v: float = (d.vel as Vector2).length()
		var away: float = (d.look as Vector3).length() if d.get("look") != null else 3.0
		if d.has("legs"):
			want = Hold.BOTH
		elif d.has("weave"):                           # both hands. Running, the low one lets go while the broom is over on the far side (playtest, R47)
			want = Hold.REACH if v > float(b.weave_one) and (d.weave_to < d.weave_mid) == (d.weave > 0.4) else Hold.BOTH
		elif d.ball != null:
			var far := Vector2(d.ball.x - mid.x, d.ball.z - mid.z).length()
			var from := lerpf(b.reach_from, b.reach_run, smoothstep(2.5, 5.0, v))      # running, one long arm pushes it along and they stay upright
			if d.get("alone", false):                # all the time in the world: the hand on the ball's side has the broom, the other arm swings
				from = lerpf(from, b.reach_alone, smoothstep(2.0, 3.5, v))
			if far > from - (0.18 if _way != Hold.BOTH else 0.0) and d.ball.x > 0.3:
				want = Hold.CARRY if d.get("alone", false) and d.ball.z > (0.0 if _way == Hold.CARRY else 0.12) else Hold.REACH
		elif away > (2.8 if _way == Hold.CARRY else 3.8):
			var fast := lerpf(b.one_hand_from[0], b.one_hand_from[1], _easy)
			if v > fast - (1.4 if _way == Hold.CARRY else 0.0) or v < 0.9 and away > 13.0 and _easy < float(b.rest_on_one):
				want = Hold.CARRY
	if d.get("slack", false) and role == "player" and not is_goalie and not busy:
		want = Hold.CARRY
		if _first or _way_t > 0.7:
			_way_t = 9.0
	_way_t += dt
	if want != _way and (busy or _first or _way_t > (1.8 if want == Hold.CARRY and d.ball == null else 0.12 if d.get("meets", false) or d.has("weave") else 0.6 if Hold.REACH in [want, _way] and d.ball != null else 0.7 if _way == Hold.CARRY and d.ball == null else 0.3)):      # nobody keeps changing their mind
		_way = want
		_way_t = 0.0


## How high the hands are when the broom is held at its end and its head is that far off along the ice.
func _hands_up(across: float, tip_y: float, most: float) -> float:
	return minf(tip_y + sqrt(maxf(_reach_l * _reach_l - across * across, 0.0)), most)


## Where the hands go to put the broom head there. Out after a ball that's further away, up for one that's close.
func _hands_to(hands: Vector3, tip: Vector3, mid: Vector3) -> Vector3:
	var out := Vector2(tip.x - hands.x, tip.z - hands.z)
	var flat := sqrt(maxf(_reach_l * _reach_l - (hands.y - tip.y) * (hands.y - tip.y), 0.0))
	if out.length() > flat:
		var ex := out.normalized() * minf(out.length() - flat, 0.45)
		return hands + Vector3(ex.x, -ex.length() * 0.30, ex.y)
	return Vector3(hands.x, maxf(hands.y, _hands_up(out.length(), tip.y, mid.y - 0.27)), hands.z)


const DRAW_LOW := 0.46                 # a face-off: how far apart the hands are, as a share of the broom
const DRAW_OVER := 0.045               # seconds for the broom to get over the ball
const WEAVE_OVER := Vector2(0.12, 0.66)   # stickhandling: from when to when in the time between two taps the broom is on its way over the ball
const WEAVE_UP := 0.24                    # and how high it goes (m)
const WEAVE_HANDS := 2.6                  # as fast as the hands go while they do that (m/s)
var _hands_were := Vector3.ZERO
var _weave_way := 1.0
var _other_way := false                # the last big swing was on the backhand: the other foot is in front
const SLANT_OUT := 0.52                # how far big swings, wrist shots and passes are tipped out (radians)

## How much of a move to make in one frame: all of a big one, a bit of a tiny one.
static func _gently(far: float) -> float:
	return lerpf(0.15, 1.0, smoothstep(0.004, 0.045, far))


## And if it's back the way it just came from, only a bit, however big: that's two ways round something taking turns.
func _calmly(k: int, step: Vector3) -> Vector3:
	var back := step.dot(_step_was[k]) < 0.0
	_step_was[k] = step
	return step * (0.15 if back else _gently(step.length()))


func _pose_broom(d: Dictionary, dt: float) -> void:
	var flung: bool = d.st == 5 or d.st == 6
	var chest := _spin("spine_03")
	var mid := (_carry("spine_03", "upperarm_l") + _carry("spine_03", "upperarm_r")) * 0.5
	var fat := maxf(_fat, 0.0)
	_pick_hold(d, dt, mid)
	var big: bool = d.windup > 0.0 or d.swing in ["half", "full", "golf"]
	var one_low: bool = d.st == 4 and not d.rise or _fall > 0.35 and (d.st == 3 or d.get("dive", false))      # the other hand's busy: this one takes the end
	var lifts: bool = d.swing == "flip"              # a scoop: the low hand half way down, to lift with
	_lifts = lifts and not is_goalie
	var sweeps: bool = d.swing in ["wrist", "pass"] and not is_goalie      # these too: about half way
	var want_apart: float = 0.11 if big else _low_grip if sweeps else float(Teams.gear().broom.scoop) * _long if lifts else 0.0 if one_low or _way == Hold.REACH else DRAW_LOW * _long if d.has("draw") else lerpf(ONE_HAND[0], ONE_HAND[1], smoothstep(0.85, 1.15, Vector2(d.ball.x, d.ball.z).length())) if _way == Hold.CARRY and d.ball != null else _wide if is_goalie else lerpf(_wide, 0.25, maxf(minf(_stretch * 1.6, 1.0), 0.8 * _go if d.ball == null else 0.15))
	_apart = want_apart if _first else move_toward(_apart, want_apart, dt * (2.4 if big else 3.4 if lifts or sweeps else 1.4))
	_reach_l = _long - END - _apart * 0.5
	var hands := mid + chest * Vector3(0.32 + fat * 1.8, -0.47 + fat * 0.5, 0.08)      # low, in front of the belt
	var tip := Vector3(0.72, 0.1, 0.38)
	var amp := clampf((d.vel as Vector2).length() / 7.0, 0.0, 1.0)
	var blade := Vector3(1, 0, 0)                    # which way the flat of the broom faces
	var quick := 14.0
	var on_ball := false
	var after: bool = d.has or d.get("meets", false)      # theirs, or it's about to be
	var bl := Vector3.ZERO
	var br := BALL_R / _size
	touch_gap = 9.0
	if d.ball != null:
		bl = d.ball
	var brace: Variant = null                        # a hand that is off the broom, holding them up
	var wind: float = d.windup
	var kind: String = d.swing
	var bk := -1.0 if d.get("back", false) else 1.0  # a backhand: the same swing on the other side, with the same hands
	var gets := _rises > 0.0 and not _diving         # getting up after a fall
	if _fall > (0.15 if gets else 0.35) and (_flat > 0.0 or _diving or gets):                 # stretched out on the ice
		var laid := _broom_down((_carry("spine_03", "upperarm_l") + _carry("spine_03", "upperarm_r")) * 0.5, _spin("spine_03"))
		if d.st == 3 or d.get("dive", false):        # diving: the broom reaches out in one hand, the other one lands first
			var from := (_carry("spine_03", "upperarm_l") + _carry("spine_03", "upperarm_r")) * 0.5
			laid = [from + Vector3(0.42, 0, 0.16), from + Vector3(1.5, 0, 0.22)]
			if d.ball != null:                       # the ball's closer than that: the hand stays back beside the shoulder
				laid[0] = from + Vector3(clampf(bl.x - _reach_l - 0.05 - from.x, -0.12, 0.42), 0, 0.33)
			laid[1].y = 0.10                         # the head skims the ice
			brace = from + Vector3(0.40, -0.12, -0.30)
			if _diving and d.rise:                   # pushing up off that hand
				var rose := 1.0 - _fall
				brace = Vector3(from.x + 0.10, 0.06, from.z - 0.26)
				laid = [from + Vector3(0.34, -0.42, 0.22), Vector3(from.x + 0.34 + lerpf(0.95, 0.6, rose), 0.10, from.z + 0.4)]
		elif gets:                                   # a hand on the ice, then on the front knee; the other one has the broom
			var from := (_carry("spine_03", "upperarm_l") + _carry("spine_03", "upperarm_r")) * 0.5
			var seat: Vector3 = _now[_id["pelvis"]].origin
			var ice := Vector3(seat.x - 0.24, 0.06, seat.z - 0.30) if _on_back else Vector3(from.x + 0.10, 0.06, from.z - 0.28)
			brace = ice.lerp(_carry("thigh_l", "calf_l") + Vector3(0.0, 0.09, 0.0), smoothstep(0.40, 0.58, _rises))
			laid = [from + Vector3(0.34, -0.38, 0.32), Vector3(from.x + 0.80, 0.10, from.z + 0.60)]
		hands = laid[0]
		tip = laid[1]
		if d.ball != null:
			on_ball = true
		quick = 26.0
	elif _down > 0.05 and d.st == 4 and (not d.rise or _down > 0.3 or kind == "knee"):                 # on the knees, broom flat on the ice out to the side
		var s: float = d.side
		hands = Vector3(0.38, 0.14, lerpf(0.52, 0.74, _pushed) * s)
		blade = Vector3(1, 0, 0)
		if d.rise:
			tip = Vector3(lerpf(0.4, 1.1, clampf(d.age * 9.0, 0.0, 1.0)), 0.09, 1.60 * s)
			quick = 40.0
		else:
			tip = Vector3((bl.x if d.ball != null else 0.5) - br - HEAD_T - 0.01, 0.09, (clampf(bl.z * s, 1.52, 1.84) if d.ball != null else 1.60) * s)      # waits out there for the ball
			quick = 30.0
	elif kind != "" and kind != "kick":
		var arc: Array = ARCS[kind]
		var hit := 26.0
		var out := SLANT_OUT if kind != "air" else 0.0
		var deg: float
		var back: float = arc[0]
		var through: float = arc[1]
		if d.golf and kind in ["half", "full", "golf"]:   # carries on round from wherever it got to
			back = _around
			hit = 386.0
			through = {"half": 445.0, "full": 520.0, "golf": 530.0}[kind]
		var meet := Vector3.ZERO                     # where the broom touches the back of the ball
		var w := 0.0
		if d.ball != null:
			var from := Vector3(bl.x - 0.1, 0, bl.z - 0.14).normalized()
			meet = bl - Vector3(1, 0, clampf(from.z, -0.5, 0.5)).normalized() * (br + HEAD_T)
			meet.y = maxf(meet.y, 0.1)
			w = smoothstep(d.delay * 0.2, maxf(d.delay - 0.025, 0.02), d.age)
			if kind == "flip":                       # under the ball already, no swing at it
				w = 1.0
				meet.x -= 0.05 * sin(PI * clampf(d.age / maxf(d.delay - 0.02, 0.01), 0.0, 1.0))
			if kind in ["wrist", "pass"]:            # these start with the broom already on the ball: drawn back a hand's width, and whipped through
				w = 1.0
				meet.x -= 0.13 * sin(PI * clampf(d.age / maxf(d.delay - 0.02, 0.01), 0.0, 1.0))
		if d.age < d.delay:
			deg = lerpf(back, hit, pow(d.age / d.delay, 1.4))
		else:
			deg = lerpf(hit, through, 1.0 - exp(-(d.age - d.delay) * (13.0 if not kind in ["full", "golf"] else 9.0)))
		var top := 0.5 - 0.5 * cos(deg_to_rad(deg))      # hands beside the head at the top, and up by the front shoulder at the end
		hands = mid + chest * Vector3(0.36 + fat * 1.8 - (0.10 if d.age <= d.delay else 0.24) * _over(deg), lerpf(-0.47, 0.04, top) + 0.22 * _over(deg), (0.08 - (0.22 * _over(deg) if d.age > d.delay else 0.0)) * bk)
		if sweeps:                                   # both arms go out after it (playtest, R47)
			hands += chest * Vector3(0.17, 0.20, 0.02 * bk) * smoothstep(hit, hit + 40.0, deg)
		tip = _arc(hands, deg, lerpf(0.1 if out > 0.0 else 0.3, -0.35, clampf((deg - hit + 6.0) / 100.0, 0.0, 1.0)) * bk, out * bk)
		if w > 0.0 and d.age < d.delay + 0.03:       # step the hands out so the head lands on the ball
			var was := [hands, tip]
			hands = hands.lerp(_hands_to(hands, meet, mid), w)
			tip = _swung(hands, (tip - was[0]).normalized().slerp((meet - hands).normalized(), w), lerpf(_reach_l * 0.98, minf((meet - hands).length(), _reach_l), w))      # round the hands, not straight at it: that would push the handle back through them
			_ext = [hands - was[0], tip - was[1]]
		elif d.age > d.delay:                        # and follow it out there, instead of snapping back in
			var left := exp(-(d.age - d.delay) * 7.0)
			hands += _ext[0] * left
			tip += _ext[1] * left
			tip.y = maxf(tip.y, 0.1)
		quick = 200.0
	elif wind > 0.0:
		var deg := lerpf(0.0, -82.0, clampf(wind / 0.25, 0.0, 1.0)) + lerpf(0.0, -68.0, clampf((wind - 0.25) / 0.22, 0.0, 1.0))
		quick = 22.0
		if d.golf:                                   # forward, up over the head and down behind, ready to come through
			deg = lerpf(16.0, 215.0, smoothstep(0.0, 1.0, clampf(wind / 0.78, 0.0, 1.0)))
			_around = deg
			quick = 60.0
		hands = mid + chest * Vector3(0.36 + fat * 1.8, lerpf(-0.45, 0.13, 0.5 - 0.5 * cos(deg_to_rad(deg))) + 0.15 * _over(deg), 0.12 * bk)      # back over the shoulder, both hands at the end
		tip = _arc(hands, deg, lerpf(0.3, 0.5, clampf((deg - 60.0) / 100.0, 0.0, 1.0)) if d.golf else 0.2 * bk, SLANT_OUT * bk if not d.golf else 0.0)
	elif d.has("pull"):                              # too early on a face-off: over the dot, and hauled back past the feet with nothing on it
		var k: float = d.pull
		var s: float = d.pull_to
		var there := Vector3(1.02, 0.1, -0.06 * s)
		var back := Vector3(0.42, 0.1, 0.72 * s)
		var drag := smoothstep(0.22, 0.58, k)
		tip = there.lerp(back, drag) + Vector3(0, 0.10 * sin(PI * clampf(k / 0.22, 0.0, 1.0)), 0)
		tip = tip.lerp(Vector3(0.86, 0.1, 0.42), smoothstep(0.72, 1.0, k))
		hands = _hands_to(hands - Vector3(0.10 * drag * (1.0 - smoothstep(0.72, 1.0, k)), 0, 0), tip, mid)
		quick = 34.0
	elif d.has("draw"):                              # over the dot: waiting beside the ball, or taking it away
		var at := Vector3(d.draw_at.x, 0.1, d.draw_at.z)
		var wait := at + Vector3(-0.05, 0.0, 0.21)
		var t: float = d.draw
		tip = wait
		if t >= 0.0:                                 # over the ball to the far side of it, and along with it
			var u := (d.draw_way as Vector3).normalized()
			var from := at - u * (br + HEAD_T)
			var over := clampf(t / DRAW_OVER, 0.0, 1.0)
			var along := smoothstep(-0.4, 1.0, (t - DRAW_OVER) / 0.09) if t > DRAW_OVER else 0.0
			var end := at + u * 0.62
			if end.x < 0.40:                         # back: up to their own feet, and no further
				end = at + u * ((at.x - 0.40) / maxf(-u.x, 0.01))
			tip = wait.lerp(from, over).lerp(end, along) + Vector3(0, 0.17 * sin(PI * clampf(t / DRAW_OVER, 0.0, 1.0)), 0)
			tip = tip.lerp(Vector3(0.80, 0.1, 0.40), smoothstep(0.40, 0.62, t))
			blade = u
		hands = _hands_to(hands + Vector3(0.05, -0.16, 0.0), tip, mid)
		quick = 200.0 if t >= 0.0 else 20.0
	elif d.has("legs"):                              # over the ball, back between their feet with it, and up out of the way to where it comes out again
		var goes := smoothstep(0.0, 1.0, clampf(d.legs / float(d.legs_go), 0.0, 1.0))
		var away := Vector3(maxf(bl.x, 0.05), 0.0, bl.z).normalized()
		var rest := Vector3(0.62, 0.1, 0.46)
		var gone := smoothstep(0.20, 0.55, d.legs)
		tip = Vector3(bl.x, 0.1, bl.z) + away * (br + HEAD_T + 0.01) * lerpf(-1.0, 1.0, goes)
		tip.y += 0.20 * sin(PI * goes)
		tip = tip.lerp(rest, gone)
		tip.y += 0.22 * sin(PI * gone)
		blade = -away if goes > 0.5 else away
		hands = _hands_to(hands - chest.z * 0.10, Vector3(tip.x, 0.1, tip.z), mid)
		quick = 60.0
	elif d.has("weave"):                             # tapping it from side to side: along with the ball for a moment, over it, and waiting for it on the other side
		var u := signf(d.weave_to - bl.z) if d.weave < 0.8 else _weave_way
		_weave_way = u
		var gap := br + HEAD_T
		var k := smoothstep(WEAVE_OVER.x, WEAVE_OVER.y, d.weave)
		blade = Vector3(0.0, 0.0, u if d.weave < WEAVE_OVER.y else -u)
		tip = Vector3(bl.x, 0.1, lerpf(bl.z - u * gap, d.weave_to + u * gap, k))
		tip.y += WEAVE_UP * pow(sin(PI * clampf((d.weave - 0.03) / (WEAVE_OVER.y - 0.03), 0.0, 1.0)), 0.7)      # up first, then across
		if _way == Hold.BOTH:                        # the top hand by the other hip, not up under the chin
			hands -= chest.z * 0.20 + chest.x * 0.05
		else:
			hands -= chest.z * 0.12
		hands = _hands_to(hands, Vector3(tip.x, 0.1, tip.z), mid)
		quick = 60.0
	elif d.ball != null:
		on_ball = true
		quick = 55.0 if d.has else 45.0 if d.get("meets", false) else 20.0
	elif _way == Hold.CARRY:                         # one hand beside the hip, the head just off the ice
		var pump := cos(_phase * TAU) * _go
		var grip := mid + chest * Vector3(0.15 + 0.04 * _go + 0.15 * pump, -0.50 + 0.07 * _go + 0.05 * pump, 0.33 + 0.03 * _go + fat)
		var skim := 0.10 + (0.30 - 0.06 * pump) * _go          # carried out in front, clear of the feet
		var rest_l := _reach_l - _apart * 0.5
		var flat := sqrt(maxf(rest_l * rest_l - (grip.y - skim) * (grip.y - skim), 0.0))
		tip = Vector3(grip.x, maxf(skim, grip.y - rest_l), grip.z) + Vector3(0.82, 0.0, 0.57).lerp(Vector3(0.93, 0.0, 0.37), _go) * maxf(flat, 0.12)
		if _slack > 0.0:                             # hanging from the hand: the head just off the ice out in front, or dragged along behind
			var by := smoothstep(0.0, 1.0, _slack)
			var hang := mid + chest * Vector3((0.05 if _gait.drag else 0.08) + 0.05 * pump * float(_gait.arms), -0.60, 0.34 + fat)
			var low := 0.09 if _gait.drag else 0.16 + 0.03 * pump
			var out := sqrt(maxf(rest_l * rest_l - (hang.y - low) * (hang.y - low), 0.02))
			tip = tip.lerp(Vector3(hang.x, low, hang.z) + (Vector3(-0.90, 0.0, 0.43) if _gait.drag else Vector3(0.94, 0.0, 0.34)).normalized() * out, by)
			grip = grip.lerp(hang, by)
		hands = grip - (tip - grip).normalized() * _apart * 0.5
	else:                                            # ready: both hands low, the head on the ice out in front
		var sway := sin(_phase * TAU) * 0.10 * _go                # it swings across with every stride, and rocks a little
		hands = mid + chest * Vector3(0.37 - 0.03 * _go + fat * 1.8, -0.47 + 0.02 * _go + 0.025 * cos(_phase * TAU * 2.0) * _go + fat * 0.6, 0.01 + 0.05 * _go + sway)
		var skim := 0.10 + (0.20 + 0.10 * amp - sway * 0.6) * _go
		var flat := sqrt(maxf(_reach_l * _reach_l - (hands.y - skim) * (hands.y - skim), 0.04))
		tip = Vector3(hands.x, skim, hands.z) + Vector3(0.72 + 0.16 * _go, 0.0, 0.69 - 0.21 * _go + sway * 1.5).normalized() * flat
	if on_ball:
		# sit the broom head right behind the ball, on the side nearest the hands
		var away := Vector3(bl.x - hands.x * 0.4, 0, bl.z - hands.z * 0.5)
		away = away.normalized() if away.length() > 0.05 else Vector3(1, 0, 0)
		blade = away
		tip = bl - away * (br + HEAD_T)
		tip.y = clampf(bl.y + 0.02, 0.1, 1.3)
		# the hands go out after a ball that's further away, and come up for one that's close: the broom doesn't get longer or shorter
		if brace == null:
			if _way == Hold.CARRY:
				hands = mid + chest * Vector3(0.20 + fat, -0.46, 0.32 + fat)
			if d.has and _way == Hold.BOTH:          # a close ball: the top hand goes back by the other hip, not up to the chin
				hands -= chest.z * 0.15 * (1.0 - smoothstep(0.75, 1.15, Vector2(bl.x, bl.z).length()))
			hands = _hands_to(hands, tip, mid)
	if _cheer > 0.01 and _fall < 0.1 and (d.st != 4 or d.get("party", "") == "knees"):      # celebrating a goal
		on_ball = false
		var up_to := _party(d, d.get("party", ""))
		hands = hands.lerp(up_to[0], _cheer)
		tip = tip.lerp(up_to[1], _cheer)
	if d.has("vault"):                               # broom up out of the way in the other hand
		hands = (_carry("spine_03", "upperarm_l") + _carry("spine_03", "upperarm_r")) * 0.5 + _spin("spine_03") * Vector3(0.36, -0.18, 0.30)
		tip = hands + Vector3(0.45, 0.70, 0.55).normalized() * _reach_l * 0.98
		quick = 45.0
	if d.ball == null and kind == "" and wind <= 0.0 and _fall < 0.35 and _down < 0.05 and _way == Hold.BOTH:      # leaning into a hit or stumbling: the hands come along
		var over := clampf(_lean.x - 0.22, 0.0, 0.6)
		hands += Vector3(over * 1.0, -over * 0.45, 0)
		tip += Vector3(over * 0.8, 0, 0)
	var inv := chest.inverse()
	var arm := _uarm + _farm
	var busy := kind != "" and kind != "kick"
	if is_goalie:
		_set = _goalie_hands(d, mid)
		hands = _set[1]
		tip = _set[2]
		quick = 34.0
	# the hands glide, seen from the chest, and always stay in front of it
	var lying := _flat > 0.3
	var want := _ahead(inv * (hands - mid), arm) if not lying else (inv * (hands - mid)).limit_length(arm * 0.97)
	_grip = want if _first else _grip.lerp(want, 1.0 - exp(-dt * (48.0 if busy or is_goalie else (30.0 if on_ball or d.has("vault") else 7.0 if _way_t < 0.6 else 15.0))))
	hands = mid + chest * _grip
	_tip = tip if _first else _tip.lerp(tip, 1.0 - exp(-dt * quick))
	if on_ball and d.has:                            # never trail behind and slice through it
		var gap := (bl - _tip).dot(blade)
		if gap < br + HEAD_T:
			_tip -= blade * (br + HEAD_T - gap)
	elif d.has("weave") and not busy and _tip.y < br * 2.0 + 0.05:      # and round it from behind to beside it
		var off := Vector2(_tip.x - bl.x, _tip.z - bl.z)
		if off.length() < br + HEAD_T + 0.01 and off.length() > 0.01:
			off = off.normalized() * (br + HEAD_T + 0.01)
			_tip.x = bl.x + off.x
			_tip.z = bl.z + off.y
	var lap: float = d.get("lap", 0.0)
	var free := role != "player" or d.has("hands")      # nothing in their hands: refs, the bench, and whoever lifts the cup
	var none: bool = free or d.get("no_broom", false)
	if _shaft and _shaft.visible == none:
		_shaft.visible = not none
		_head.visible = not none
	var far := -1.0                                  # how much further than the arms go: below 0 they straighten up again
	# further than the broom is long: hands go out after it, then the back bends (next frame)
	var gap2 := (_tip - hands).length() - _reach_l
	if gap2 > 0.0 and not free:
		var out_to := inv * (hands + (_tip - hands).normalized() * gap2 - mid)
		if _way == Hold.CARRY and on_ball and not lying:      # one arm, so what counts is how far it is from that shoulder
			var from := inv * (_carry("spine_03", "upperarm_r") - mid)
			hands = mid + chest * (from + (Vector3(maxf(out_to.x, -0.05), clampf(out_to.y, -0.60, 0.42), out_to.z) - from).limit_length(arm * 0.99))
		else:
			hands = mid + chest * (_ahead(out_to, arm) if not lying else out_to.limit_length(arm * 0.97))
		if on_ball or busy:
			far = (_tip - hands).length() - _reach_l
	var top := _apart * 0.5                          # top hand and bottom hand, along the handle
	var low := _apart * 0.5
	var body := solids()
	# both grips have to be somewhere the arms can go: shift the broom a little if one isn't
	var ax := (_tip - hands).normalized()
	for _n in 3:
		if free:
			break
		var push := Vector3.ZERO
		for k in 2:
			if k == 0 and (is_goalie or brace != null or d.high != null or _way == Hold.CARRY or (d.st == 4 and not d.rise)) or k == 1 and _way == Hold.REACH:
				continue
			var g := hands - ax * top if k == 0 else hands + ax * low
			var from := _carry("spine_03", "upperarm_l" if k == 0 else "upperarm_r")
			var c := inv * (g - from)
			var least := 0.23 + fat * 1.7 if _way != Hold.CARRY else -0.05
			if c.x < least and not lying:
				push += chest.x * (least - c.x)
			for t: String in ["l", "r"]:              # knees come up when running: hands stay ahead of them
				var ta: Vector3 = _now[_id["thigh_" + t]].origin
				var tb: Vector3 = _now[_id["calf_" + t]].origin
				var off := g - Geometry3D.get_closest_point_to_segment(g, ta, tb)
				if off.length() < 0.17 + _fat * 0.7:
					push += (Vector3(1.0, 0.7, 0.0).normalized() + off).normalized() * (0.17 + _fat * 0.7 - off.length())
			var over := c.length() - arm * 1.03
			if over > 0.0:
				push -= (chest * c).normalized() * over
		if push.length() < 0.004:
			break
		hands += push * 0.7
		ax = (_tip - hands).normalized()
	if d.has("weave") and not _first and not busy:   # one hand lets go or comes back: the other one goes along with it, it doesn't jump (R48)
		hands = mid + chest * (_hands_were + (inv * (hands - mid) - _hands_were).limit_length(dt * WEAVE_HANDS))
		ax = (_tip - hands).normalized()
	_hands_were = inv * (hands - mid)
	var len := clampf((_tip - hands).length(), 0.35, _reach_l)
	var pinned: bool = on_ball or (busy and d.ball != null and d.age < d.delay + 0.03)
	var all := body
	if not free:
		for f: Figure in beside:
			all = all + _theirs(f)
	var clean := hands
	if not free:
		hands += chest * _shove
		ax = (_tip - hands).normalized()
		len = clampf((_tip - hands).length(), 0.35, _reach_l)
	for _n in 7:                                     # the handle goes past the body, never through it
		if free:
			break
		var hit := through(all, hands - ax * (_long - len), hands + ax * (len - 0.1), 0.02)
		if hit[0] < 0.002:
			break
		var out: Vector3 = hit[1]
		if all.size() == body.size() and _way == Hold.BOTH and not lying and not busy and _down < 0.05:      # round their own belly, not off to the side behind the other arm
			var side := out.dot(chest.z)
			out += (chest.x * absf(side) - chest.z * side) * 0.8
		if pinned:                                   # the head stays on the ball, so the hands swing round it
			hands += out / clampf(1.0 - hit[2], 0.4, 1.0)
		else:
			hands += out * (1.0 - 0.6 * hit[2])
			_tip += out * (0.3 + 0.7 * hit[2])
			if not busy and wind <= 0.0 and d.st == 0 and _fall < 0.01:       # goes round somebody low, not up in their face
				_tip.y = minf(_tip.y, tip.y + 0.25)
		var from := inv * (hands - mid)
		hands = mid + chest * from.limit_length(arm * 0.98)
		ax = (_tip - hands).normalized()
		len = clampf((_tip - hands).length(), 0.35, _reach_l)
	if not free and all.size() > body.size():        # the gloves stay out of other people
		var them := all.slice(body.size())
		for _n in 3:
			var hit := through(them, hands - ax * top, hands + ax * low, 0.09)
			if hit[0] < 0.004: break
			hands += (hit[1] as Vector3).limit_length(0.25)
			ax = (_tip - hands).normalized()
			len = clampf((_tip - hands).length(), 0.35, _reach_l)
	if not free and _walls:
		hands = _off_walls(hands, ax, len, mid)
		ax = (_tip - hands).normalized()
		len = clampf((_tip - hands).length(), 0.35, _reach_l)
	if _flat > 0.0 or _down > 0.0 or _knees > 0.0 or absf(_dive) > 0.0 or _fall > 0.0:      # not into the ice
		hands.y = maxf(hands.y, 0.075)
		_tip.y = maxf(_tip.y, 0.075)
		ax = (_tip - hands).normalized()
		len = clampf((_tip - hands).length(), 0.35, _reach_l)
		if (hands - ax * (_long - len)).y < 0.03:
			hands.y += 0.03 - (hands - ax * (_long - len)).y
			ax = (_tip - hands).normalized()
	_shove = (inv * (hands - clean)).limit_length(0.5) * exp(-dt * 7.0)      # eases back when there is room again
	var at_rest: bool = d.ball == null or (d.ball as Vector3).distance_to(_ball_was) < dt * 0.4      # nothing to follow: no ball, or one lying still
	_ball_was = d.ball if d.ball != null else Vector3.INF
	var calm: bool = not free and not _first and not busy and wind <= 0.0 and at_rest and d.st == 0 and _fall <= 0.0
	if not free:                                     # hands only move so fast: reaching for the ball is quick, not a jump
		var at := inv * (hands - mid)
		if calm:                                     # keeping the broom off their own legs must not have them trembling: small moves go gently
			at = _held + _calmly(0, at - _held)
		_held = at if _first or lying else _held + (at - _held).limit_length(dt * (HANDS_SWING if (busy or wind > 0.0 or d.get("jab", false) or (float(d.get("draw", -1.0)) >= 0.0 or d.has("legs"))) and not (d.rise and kind == "") else HANDS_FAST))
		hands = mid + chest * _held
		ax = (_tip - hands).normalized()
		len = clampf((_tip - hands).length(), 0.35, _reach_l)
		if _walls:
			hands = _off_walls(hands, ax, len, mid)
			ax = (_tip - hands).normalized()
			len = clampf((_tip - hands).length(), 0.35, _reach_l)
	var tip2 := hands + ax * len
	if calm:
		tip2 = _head_at + _calmly(1, tip2 - _head_at)
		ax = (tip2 - hands).normalized()
		len = clampf((tip2 - hands).length(), 0.35, _reach_l)
		tip2 = hands + ax * len
	if not free and not is_goalie and not _first:    # the broom head only moves so fast too, and it takes a moment to get going
		var most := HEAD_JAB if d.get("jab", false) and d.st == 0 else HEAD_GET_UP if d.rise and not busy and d.st != 4 else HEAD_SWING if busy or wind > 0.0 or _fall > 0.0 or d.st == 4 or (float(d.get("draw", -1.0)) >= 0.0 or d.has("legs")) else (HEAD_ON_BALL if on_ball and after else HEAD_FAST)
		_head_go = most if busy or d.get("jab", false) or (float(d.get("draw", -1.0)) >= 0.0 or d.has("legs")) else minf(_head_go + most * dt * (30.0 if d.get("meets", false) else 14.0), most)
		var to_go := tip2.distance_to(_head_at)
		if busy and d.ball != null and d.age < d.delay + 0.03 and d.st == 0:      # whatever happens it's at the ball when that is hit
			_head_go = maxf(_head_go, to_go / maxf(d.delay - d.age, dt))
		if to_go > _head_go * dt:
			tip2 = _head_at.move_toward(tip2, _head_go * dt)
			if kind != "" and kind != "kick" and d.st == 0:      # in a swing they keep hold of the end of it
				tip2 = _swung(hands, (tip2 - hands).normalized(), len)
			if _walls:
				tip2 += _wall_push(tip2, SOFT)
			ax = (tip2 - hands).normalized()
			len = clampf((tip2 - hands).length(), 0.35, _reach_l)
			var before := hands
			for _n in 3:                                 # and it goes round their own body on the way
				var hit := through(body, hands - ax * (_long - len), hands + ax * (len - 0.1), 0.01)
				if hit[0] < 0.004:
					break
				hands += ((hit[1] as Vector3) * 0.6).limit_length(0.05 if d.rise and d.st != 4 else 1.0 if _fall > 0.0 else 0.03)
				tip2 += (hit[1] as Vector3) * (0.4 + 0.7 * float(hit[2]))
				ax = (tip2 - hands).normalized()
				len = clampf((tip2 - hands).length(), 0.35, _reach_l)
			hands = mid + (hands - mid).limit_length(arm * 1.3)      # whatever happens, the broom stays with them
			ax = (tip2 - hands).normalized()
			len = clampf((tip2 - hands).length(), 0.35, _reach_l)
			_shove = (_shove + inv * (hands - before)).limit_length(0.5)      # remembered, so it doesn't go in and out
			tip2 = hands + ax * len
		else:
			_head_go = to_go / dt
		if not busy and wind <= 0.0 and d.st != 4:      # nor does it spin round in their hands
			var turn := _handle.angle_to(ax)
			var turns := (TURN_FALL if _fall > 0.0 else TURN_ON_BALL if on_ball and after else TURN_FAST) * dt
			if turn > turns and turn < 3.1:
				ax = _handle.slerp(ax, turns / turn).normalized()
				tip2 = hands + ax * len
				for _n in 0 if d.has("vault") else 4:     # the short way round can be through them: the whole broom moves over
					var hit := through(body, hands - ax * (_long - len), hands + ax * (len - 0.1), 0.01)
					if hit[0] < 0.004:
						break
					hands += (hit[1] as Vector3).limit_length(0.12 if _fall > 0.0 else 0.03)
					tip2 = hands + ax * len
	if _walls and not free and (_fall > 0.0 or flung):      # falling, the broom goes along the boards too
		for _n in 2:
			tip2 += _wall_push(tip2, SOFT)
			ax = (tip2 - hands).normalized()
			len = clampf((tip2 - hands).length(), 0.35, _reach_l)
			tip2 = hands + ax * len
		var more := _wall_push(tip2, SOFT)              # held too short for that: the hands go along
		hands += more
		tip2 += more
	var rising := smoothstep(d.delay, d.delay + 0.07, d.age) if lifts and kind == "flip" else 0.0      # lifting it: the same
	if (wind > 0.0 and kind == "" or rising > 0.0) and d.st == 0 and not free and not is_goalie and not _walls:      # drawing back: hands to the end of the handle
		tip2 = _swung(hands, ax, lerpf(len, maxf(len, _reach_l * 0.98), maxf(smoothstep(0.0, 0.1, wind), rising)))
		ax = (tip2 - hands).normalized()
		len = clampf((tip2 - hands).length(), 0.35, _reach_l)
	_head_at = tip2
	_handle = ax
	var face := blade - ax * blade.dot(ax)
	face = face.normalized() if face.length() > 0.08 else ax.cross(Vector3.BACK).normalized()
	if d.ball != null:
		touch_gap = (tip2.distance_to(bl) - br - HEAD_T) * _size
	if not free:
		_head.transform = Transform3D(Basis((-ax).cross(face), -ax, face), tip2 - ax * 0.05)
		var butt := tip2 - ax * _long
		Shapes.span(_shaft, butt, tip2 - ax * 0.13)
	var h1 := hands - ax * top
	var h2 := hands + ax * low
	var loose := [free, free]                        # which hands aren't on the broom
	if d.st == 4 and not d.rise:                     # the free hand is behind the ball and pushes it across, then lets it roll on
		var s := signf(d.side)
		var z: float = (bl.z * s if d.ball != null else 1.5) - br - 0.05
		h1 = Vector3((bl.x if d.ball != null else 0.55) - 0.02, 0.10, minf(z, 0.34) * s).lerp(Vector3(0.48, 0.34, 0.10 * s), smoothstep(0.34, 0.80, z))
		loose[0] = true
	var pushes: bool = d.st == 4 and not d.rise
	if flung:                                        # arms go up and out, or flat on the boards in front of them
		var off_way := float(d.get("fall", 0.0)) * _m
		var way := Vector3(cos(off_way), 0, sin(off_way))
		h1 = _carry("spine_03", "upperarm_l") + chest * Vector3(0.22, 0.10, -0.46)
		if d.st == 6 and way.x > 0.3:
			h1 = _carry("spine_03", "upperarm_l") + way * 0.42 + Vector3(0, 0.12, -0.10)
		loose[0] = true
	if d.st == 4 and d.rise and kind == "":          # off their knees: a hand on the front one
		brace = _carry("thigh_l", "calf_l") + Vector3(0.0, 0.09, 0.0)
	if brace != null:
		h1 = brace.lerp(h1, smoothstep(0.64, 0.84, _rises) if gets else 0.0 if d.st != 4 else smoothstep(0.6, 0.95, 1.0 - _down))      # and back onto the broom
		loose[0] = true
	if not free and not _diving and _rises <= 0.0 and (d.st == 2 and _fall > 0.0 and float(_tumble.get("arms", 0.0)) > 0.3 or d.st == 1 and d.get("trips", "") in ["windmill", "round", "knee"]):
		loose[0] = true                              # that hand lets go
		var trips: String = d.get("trips", "") if d.st == 1 else ""
		h1 = _arm_out(0, chest)
		if trips == "windmill":
			var a := float(d.get("trip_k", 0.0)) * TAU * 1.6
			h1 = _carry("spine_03", "upperarm_l") + chest * Vector3(cos(a) * 0.42, sin(a) * 0.42, -0.24)
		elif trips == "knee":                         # and down onto the ice
			h1 = h1.lerp(Vector3(0.42, 0.06, -0.30), smoothstep(0.05, 0.45, _down))
	if d.high != null:                               # a hand up for a high ball
		h1 = d.high
		loose[0] = true
	var vault: Dictionary = d.get("vault", {})
	var leans: bool = not vault.is_empty() and vault.k < 0.55
	if leans:                                        # a hand on top of the boards
		h1 = _by_rail(vault, 0.0, Rink.BOARD_H + 0.06 + 0.10 * (1.0 - smoothstep(0.12, 0.22, vault.k)), 0.36)      # comes down on it from above
		loose[0] = true
	if is_goalie:
		h1 = _set[0]
		loose[0] = true
	if not free and _way == Hold.CARRY and not loose[0]:       # it swings with the run, the other way from the leg on its side
		var pump := -cos(_phase * TAU) * _go
		h1 = _carry("spine_03", "upperarm_l") + chest * Vector3(0.20 + 0.21 * pump, -0.34 + 0.15 * pump, -0.08 + 0.08 * pump - fat).lerp(Vector3(0.06 + 0.17 * pump * float(_gait.arms), -0.50 + 0.03 * absf(pump), -0.02 - fat), _slack)
		loose[0] = true
	if not free and _way == Hold.REACH and not loose[1]:       # out to the side for balance, pumping along with the run
		var pump := cos(_phase * TAU) * _go
		h2 = _carry("spine_03", "upperarm_r") + chest * Vector3(0.10, -0.22, 0.40).lerp(Vector3(0.18 + 0.21 * pump, -0.30 + 0.15 * pump, 0.16 - 0.08 * pump + fat), _go)
		loose[1] = true
	if free:
		var hs: Array = d.get("hands", [Vector3(0.12, 0.88, -0.27), Vector3(0.12, 0.88, 0.27)])
		h1 = hs[0]
		h2 = hs[1]
		if lap > 0.0:                                # sitting: the gloves rest on their legs, just short of the knees
			h1 = h1.lerp(_on_leg("l", -1.0), lap)
			h2 = h2.lerp(_on_leg("r", 1.0), lap)
		if _fall > 0.0 and not _diving:              # empty hands: thrown out on the way down, and there they stay
			var out := smoothstep(0.0, 0.35, _fall) * (1.0 - smoothstep(0.05, 0.6, _rises))
			h1 = h1.lerp(_arm_out(0, chest), out)
			h2 = h2.lerp(_arm_out(1, chest), out)
			if _ache > 0.0:
				h1 = h1.lerp(_hands_ache(0, chest), _ache)
				h2 = h2.lerp(_hands_ache(1, chest), _ache)
	if not free and not is_goalie and vault.is_empty():      # an arm that's too short for its place on the handle holds it a bit further along
		if not loose[1]:
			h2 = _slide_grip(h2, ax, _carry("spine_03", "upperarm_r"), arm, -maxf(low + top - 0.12, 0.0), maxf(len - low - 0.25, 0.0))
		if not loose[0]:
			h1 = _slide_grip(h1, ax, _carry("spine_03", "upperarm_l"), arm, -maxf(_long - len - top - 0.04, 0.0), maxf((h2 - h1).dot(ax) - 0.12, 0.0) if not loose[1] else 0.4)
	low_down = (h2 - (_head_at - ax * _long)).dot(ax) / _long if not free and not loose[1] else 0.0
	butt_out = ((h1 - (_head_at - ax * _long)).dot(ax) - END) * _size if not free and not loose[0] else 0.0
	for k in 2:
		var s := "l" if k == 0 else "r"
		var hold: Dictionary = _hold[s]
		var grip := h1 if k == 0 else h2
		var sg := -1.0 if k == 0 else 1.0
		var sh0 := _carry("spine_03", "clavicle_" + s)
		var from := _carry("spine_03", "upperarm_" + s)
		var near := inv * (grip - from)
		if loose[k]:                                 # glides to where it's wanted, round the front of the body
			_on[k] = 0.0 if _first else move_toward(_on[k], 0.0, dt * 4.5)
			if not lying and _way == Hold.BOTH and not pushes:
				near.x = maxf(near.x, ((0.16 if near.y > -0.38 else 0.04) if not leans else -0.02) + maxf(_fat, 0.0))
			near = near.limit_length(arm * 1.08)
			if _walls and not leans:
				near += inv * _wall_push(from + chest * near, 0.10)
			_free[k] = near if _first else _free[k].lerp(near, 1.0 - exp(-dt * (60.0 if leans or pushes or d.has("box") else 40.0 if is_goalie or flung else 18.0 if d.high != null else 11.0)))
			near = _free[k]
		else:                                        # coming off the broom starts from where the hand is, and it takes a moment to get back on
			_on[k] = 1.0 if _first else move_toward(_on[k], 1.0, dt * (14.0 if busy else 7.0 if on_ball or wind > 0.0 else 3.6))
			if _on[k] < 1.0:
				near = _free[k].lerp(near, smoothstep(0.0, 1.0, _on[k]))
			else:
				_free[k] = near
		if not free and not is_goalie and not lying and not _first and _on[k] < 1.0 and d.high == null and not leans:      # letting go and taking hold are quick, not a jump
			near = _near[k] + (near - _near[k]).limit_length(dt * (HANDS_SWING if pushes else HANDS_FAST if flung or d.rise and kind == "" else HANDS_SWING if busy else 3.8 if on_ball else 2.0))
			if not loose[k] and near.distance_to(inv * (grip - from)) > 0.05:
				_on[k] = minf(_on[k], 0.95)
		if not _tumble.is_empty() and not _first:    # arms fly about, they don't jump
			near = _near[k] + (near - _near[k]).limit_length(dt * 10.0)
			_free[k] = near if loose[k] else _free[k]
		_near[k] = near
		grip = from + chest * near
		if not free and not is_goalie and _on[k] < 1.0 and not lying:      # a loose hand goes past the hips and knees
			var hit := through(body, grip, grip - ax * 0.02, 0.075)
			var by := inv * (hit[1] as Vector3).limit_length(0.12)
			_aside[k] = _aside[k].lerp(by, 1.0 - exp(-dt * 16.0)) if not _first else by      # remembered, so it doesn't go left of a leg now and right of it the next moment
			grip += chest * _aside[k]
		else:
			_aside[k] = Vector3.ZERO
		grip.y = maxf(grip.y, 0.055)
		# the collarbone gives a little toward the hand
		var raise := clampf(near.y * 0.5, -0.05, 0.45)
		var fwd := clampf(near.x * 0.5, 0.0, 0.4)
		_put("clavicle_" + s, chest * Basis(Vector3.UP, fwd * sg) * Basis(Vector3.RIGHT, -raise * sg), sh0)
		var sh := _carry("clavicle_" + s, "upperarm_" + s)
		var held: bool = not loose[k]
		var thumb := (chest * Vector3(0.35, 0.9, -sg * 0.25).lerp(Vector3(0.45, 0.25, -sg), lap)).normalized()      # on a leg the palm faces down
		var thumb0 := thumb
		# elbows hang down and a little out, and lift to the side when the hand goes up. Always seen from the chest, so they can't end up behind it
		var lift := smoothstep(-0.15, 0.3, near.y)
		var aim := (Vector3(-0.30, -0.95, -0.80 + 0.45 * _go) if k == 0 and _on[0] > 0.5 and not is_goalie else Vector3(-0.22 if held else -0.02, -1.0, sg * 0.55)).lerp(Vector3(0.15, -0.45, sg * 1.0), lift)
		if _slack > 0.0 and role == "player" and not free:       # an arm hanging down: the elbow points back. "Down" is no direction for it there, and it bent to the front with every stride (playtest, R46)
			aim = aim.lerp(Vector3(-1.4, -0.5, sg * 0.45), smoothstep(-0.22, -0.40, near.y) * smoothstep(0.0, 0.6, _slack))
		# an arm that swings with the run: the elbow goes back, close by. Pointing it down as well as the hand made it flip out and in with every stride (R48)
		var pumps := float(loose[k] and _slack <= 0.0 and role == "player" and not free and not is_goalie and _way != Hold.BOTH and d.high == null and not leans and vault.is_empty() and d.st == 0) * _go * (1.0 - _on[k])
		_pumps[k] = pumps if _first else move_toward(_pumps[k], pumps, dt * 4.0)      # bit by bit, or it jumps when they let go or take hold
		aim = aim.lerp(Vector3(-1.4, -0.55, sg * 0.35), _pumps[k])
		# swing the elbow out until the arm goes round the body, not through it
		var aim0 := aim
		for n in 7:
			aim = aim0.lerp(Vector3(0.25 + maxf(_fat, 0.0) * 5.0, 0.1, sg * 1.5), n / 6.0)
			var wr := grip - chest.x * 0.09                   # the wrist sits behind the grip
			var el0 := _bend(sh, wr, _uarm, _farm, chest * aim)
			if through(all, el0.lerp(wr, 0.3), wr, -0.012)[0] <= 0.0:
				break
		_pole[k] = aim if _first else _pole[k].lerp(aim, 1.0 - exp(-dt * 13.0))
		var pole := chest * _pole[k]
		var wrist := grip
		var turned := Basis.IDENTITY
		var eases: bool = not free and not is_goalie and not _first and not lying and _on[k] < 1.0
		var dir := (grip - sh).normalized()
		for _n in 3:
			var el := _bend(sh, wrist, _uarm, _farm, pole)
			dir = (wrist - el).normalized() if (wrist - el).length() > 0.01 else dir
			var sq := dir
			if _on[k] > 0.0:
				var g := _grasp(k, dir, ax, chest, 0.0 if _n > 0 else 9.0 if busy or lying else dt)
				var o := smoothstep(0.0, 1.0, _on[k])
				sq = (dir * (1.0 - o) + (g[0] as Vector3) * o).normalized()
				thumb = (thumb0 * (1.0 - o) + (g[1] as Vector3) * o).normalized()
				if k == 0:                           # turning the hand round takes a moment
					var to := inv * thumb
					if _n == 0 and not _first and _thumb_at.angle_to(to) > 0.02:
						var part := 1.0 - exp(-dt * 30.0)
						_thumb_at = _thumb_at.slerp(to, part).normalized() if _thumb_at.angle_to(to) < 3.0 else (_thumb_at + chest.inverse() * sq * 0.2).normalized()
					elif _n == 0:
						_thumb_at = to
					thumb = chest * _thumb_at
			var bend := dir.angle_to(sq)
			if bend > WRIST and bend < 3.1 and vault.is_empty():              # the handle lies more slantwise in the hand instead
				sq = dir.slerp(sq, WRIST / bend).normalized()
			turned = _hand_turn(hold, sq, thumb)
			if eases:                                    # coming off the broom or getting back on, the wrist turns, it doesn't flip back and forth
				turned = chest * Basis(_hand_was[k].slerp((inv * turned).get_rotation_quaternion(), 1.0 - exp(-dt * (14.0 + 40.0 * _on[k]))))
			wrist = grip - turned * (hold.along as Vector3) * (float(hold.grip) * 0.86) - turned * (hold.palm as Vector3) * (0.028 * _on[k])
		_hand_was[k] = (inv * turned).get_rotation_quaternion()
		var reach := wrist - sh
		if held:
			far = maxf(far, reach.length() - arm * 0.99)
		if reach.length() > arm * 0.995:             # arms don't stretch
			wrist = sh + reach.normalized() * arm * 0.995
		wrist.y = maxf(wrist.y, 0.045)
		var elbow := _bend(sh, wrist, _uarm, _farm, pole)
		var seen := inv * (elbow - from)             # an elbow swings round, it doesn't flip
		if not _first and (seen - _elbow[k]).length() > ELBOW_FAST * dt:
			var part := _elbow[k] + (seen - _elbow[k]).limit_length(ELBOW_FAST * dt)
			pole = (from + chest * part - sh).normalized()
			# with the hand close to the shoulder that isn't enough: limit how far it turns round the arm as well
			var along := (wrist - sh).normalized()
			var was := from + chest * _elbow[k] - sh
			was -= along * was.dot(along)
			var to := pole - along * pole.dot(along)
			if was.length() > 0.03 and to.length() > 0.001:
				var most := ELBOW_FAST * dt / maxf(was.length(), 0.1)
				var turn := was.signed_angle_to(to, along)
				if absf(turn) > most:
					pole = was.normalized().rotated(along, clampf(turn, -most, most))
			elbow = _bend(sh, wrist, _uarm, _farm, pole)
			seen = inv * (elbow - from)
		if elbow.y < 0.05:                           # elbows stay on top of the ice too: turned up round the arm, no further than it takes
			var along := (wrist - sh).normalized()
			var out := (pole - along * pole.dot(along)).normalized()
			var up := signf(out.signed_angle_to(Vector3.UP - along * along.y, along))
			for n in 24:
				pole = out.rotated(along, up * 0.13 * (n + 1))
				elbow = _bend(sh, wrist, _uarm, _farm, pole)
				if elbow.y >= 0.05: break
			seen = inv * (elbow - from)
		var fore := (wrist - elbow).normalized()     # and the hand follows wherever that left the forearm
		var points := turned * (hold.along as Vector3)
		var too_far := fore.angle_to(points) - WRIST - 0.12
		if too_far > 0.0 and too_far < 1.7 and not lying and vault.is_empty():
			turned = Basis(points.cross(fore).normalized(), too_far) * turned
			wrist = grip - turned * (hold.along as Vector3) * (float(hold.grip) * 0.86) - turned * (hold.palm as Vector3) * (0.028 * _on[k])
			reach = wrist - sh
			wrist = sh + reach.limit_length(arm * 0.995)
			wrist.y = maxf(wrist.y, 0.045)
			elbow = _bend(sh, wrist, _uarm, _farm, pole)
			seen = inv * (elbow - from)
		_elbow[k] = seen
		var side0 := (_at0("lowerarm_" + s) - _at0("upperarm_" + s)).cross(_at0("hand_" + s) - _at0("lowerarm_" + s)).normalized()
		var n := (wrist - sh).normalized()
		var side := (pole - n * pole.dot(n)).cross(n).normalized()       # from the way the elbow points, so a straight arm doesn't spin
		_limb("upperarm_" + s, "lowerarm_" + s, "hand_" + s, sh, elbow, wrist, side0, side)
		_put("hand_" + s, turned, wrist)
		if k == 1 and _blocker:                      # on the back of the broom hand
			var fist := wrist + turned * (hold.along as Vector3) * 0.07
			var board := GoalieBody.blocker(fist, _tip, elbow)
			_blocker.visible = not d.get("bare", false) and not free
			_blocker.transform = Transform3D(Basis(board[1], board[2], board[1].cross(board[2])), board[0])
	if lifts and d.age < d.delay + 0.02:             # down to it: with a hand that far down the handle it doesn't reach the ice otherwise
		_stretch = minf(_stretch + dt * 8.0 * maxf(smoothstep(0.0, 0.08, touch_gap), smoothstep(0.0, 0.08, float(Teams.gear().broom.scoop) + 0.03 - low_down) * (1.0 - _go)), maxf(_stretch, lerpf(0.55, 0.46, _go)))
	else:
		var most := lerpf(0.8, RUN_BEND, _go) if d.has and d.st == 0 and kind == "" and _way != Hold.BOTH else 0.8      # at a run they stay up, and it rolls on a bit between two taps
		_stretch = lerpf(_stretch, clampf(_stretch + far * 2.5, 0.0, most) if far > -0.04 and not lifts else maxf(_stretch - 0.1, 0.0), 1.0 - exp(-dt * 14.0))
	_first = false


## The nearest place on the handle this arm can reach, no further back or on than that.
func _slide_grip(grip: Vector3, ax: Vector3, from: Vector3, arm: float, back: float, on: float) -> Vector3:
	var far := arm + 0.05                            # and part of the hand
	var off := grip - from
	if off.length() <= far:
		return grip
	var along := off.dot(ax)
	var side := (off - ax * along).length()
	var most := sqrt(maxf(far * far - side * side, 0.0))
	return grip + ax * clampf(signf(along) * most - along, back, on)


## On top of that thigh, near the knee: where a glove rests when they sit.
func _on_leg(s: String, sg: float) -> Vector3:
	var hip: Vector3 = _now[_id["thigh_" + s]].origin
	var knee: Vector3 = _now[_id["calf_" + s]].origin
	return hip.lerp(knee, 0.80) + Vector3(0.0, 0.115 + _fat * 0.5, sg * 0.012)


## Falling: an arm thrown out to the side, that ends up lying on the ice.
func _arm_out(k: int, chest: Basis) -> Vector3:
	var sg := -1.0 if k == 0 else 1.0
	var far: float = _tumble.get("arms", 0.6)
	var lies := smoothstep(0.5, 1.0, _fall)
	var wave := sin(_fall_t * 13.0 + k * 2.1) * exp(-_fall_t * 2.0) * 0.22 * far
	var up := (0.10 + 0.34 * far if (k == 0) == (_fall_no < 3) else -0.12 + 0.22 * far) + wave
	var under := smoothstep(0.1, 0.6, -chest.z.y * sg)      # that side is the one they land on: the arm goes out in front, not down through the ice
	var at := _carry("spine_03", "upperarm_l" if k == 0 else "upperarm_r") + chest * Vector3(lerpf(0.26, 0.04, lies), up, sg * lerpf(0.30, 0.42, lies)).lerp(Vector3(0.44, 0.12, 0.0), under)
	return Vector3(at.x, lerpf(at.y, minf(at.y, 0.07 + maxf(_carry("spine_03", "upperarm_l").y - 0.30, 0.0)), lies), at.z)


## Where a ball sits in the open hand, in the world. Which = "l" or "r".
func palm(which := "r") -> Vector3:
	var hold: Dictionary = _hold[which]
	var h: Transform3D = _now[_id["hand_" + which]]
	var turned := h.basis * _rest[_id["hand_" + which]].basis.inverse()
	var at := h.origin + turned * ((hold.along as Vector3) * (float(hold.grip) * 0.95) + (hold.palm as Vector3) * PALM)
	return _sk.global_transform * (_ci * at)


## The dressed body as solid shapes, measured from the model: [name, into its own space, from, to, radius, back out]. Chest and hips are ovals.
func solids() -> Array:
	var out := []
	for o: Array in [["chest", "spine_03", 0.05, -0.02, 0.20, 0.15, 0.195], ["hips", "pelvis", 0.015, -0.04, 0.10, 0.16, 0.21], ["head", "head", 0.013, 0.09, 0.09, 0.125, 0.115]]:
		var turn := _spin(o[1])
		var a: float = o[5] + (_fat if o[0] != "head" else 0.0)
		var b: float = o[6] + (_fat if o[0] != "head" else 0.0)
		var into := Basis.from_scale(Vector3(1.0 / a, 1.0 / a, 1.0 / b)) * turn.inverse()
		out.append([o[0], Transform3D(into, -(into * (_now[_id[o[1]]] as Transform3D).origin)), Vector3(o[2], o[3], 0) / a, Vector3(o[2], o[4], 0) / a, 1.0, turn * Basis.from_scale(Vector3(a, a, b))])
	for t: String in ["_l", "_r"]:
		out.append(["thigh", Transform3D.IDENTITY, _now[_id["thigh" + t]].origin, _now[_id["calf" + t]].origin, 0.095 + _fat * 0.7, Basis.IDENTITY])
		out.append(["shin", Transform3D.IDENTITY, _now[_id["calf" + t]].origin, _now[_id["foot" + t]].origin, 0.08 + _fat * 0.7, Basis.IDENTITY])
	return out


const FEET_APART := 0.16
const ANKLE := 1.25                     # how far an ankle and a wrist bend (radians)
const WRIST := 1.25
const OWN_SIDE := 0.085                 # how near the middle a foot comes when shuffling sideways
const SOFT := 0.05                      # half a glove, or the broom head: how far things stay from the boards
var _walls := false                     # close enough to the boards or a net to matter
var _to_ice := Transform3D.IDENTITY
var _off_ice := Transform3D.IDENTITY
var _room := 1.0
var _shuffle := 0.0


func _look_for_walls(p: Vector2) -> void:
	var e := Rink.edge(p)
	_walls = e < 0.0 and (e > -2.2 or (absf(p.x) > Rink.GOAL_X - 2.2 and absf(p.y) < Rink.GOAL_HALF + 2.2))
	if _walls or not beside.is_empty():
		_to_ice = transform if _m > 0.0 else transform * Transform3D(MIRROR, Vector3.ZERO)
		_off_ice = _to_ice.affine_inverse()


## Nobody's body goes into the boards: the whole figure moves in as far as its furthest part needs.
const THICK := {"head": 0.15, "spine_03": 0.20, "pelvis": 0.18, "upperarm_l": 0.10, "upperarm_r": 0.10, "calf_l": 0.09, "calf_r": 0.09, "foot_l": 0.09, "foot_r": 0.09,
	"lowerarm_l": 0.07, "lowerarm_r": 0.07, "hand_l": 0.08, "hand_r": 0.08}
var _shift := Vector2.ZERO
var _sat := 0.0
var _was_shift := Vector2.ZERO
var _hits := false

func _stay_in(parts: Array) -> void:
	position.x += _shift.x - _shifted.x
	position.z += _shift.y - _shifted.y
	for n in 3:
		_to_ice = transform if _m > 0.0 else transform * Transform3D(MIRROR, Vector3.ZERO)
		var worst := 0.002
		var back := Vector2.ZERO
		for b: String in parts:
			var at := _to_ice * (_carry("spine_03", b) if b.begins_with("upperarm") else (_now[_id[b]] as Transform3D).origin)      # the arms come later
			var e := Rink.edge(Vector2(at.x, at.z)) + (THICK[b] as float) + maxf(_fat, 0.0)
			if e > worst:
				worst = e
				back = -Rink.edge_normal(Vector2(at.x, at.z)) * e
		if back == Vector2.ZERO:
			break
		if _hits:              # the moment they get there: not in one jump
			var to := (_shift + back - _was_shift).limit_length(0.11) + _was_shift
			back = to - _shift
		_shift += back
		position += Vector3(back.x, 0, back.y)
	_shifted = _shift
	_to_ice = transform if _m > 0.0 else transform * Transform3D(MIRROR, Vector3.ZERO)
	_off_ice = _to_ice.affine_inverse()

var _shifted := Vector2.ZERO            # how much of that is in the position already this frame


## A picture without a new pose: along with where they are, and still held off the boards. Without that last bit they went into the boards and out again
## every other picture (playtest, R42).
func go_along(d: Dictionary) -> void:
	position = Vector3(d.pos.x + _shift.x, float(d.get("floor", 0.0)), d.pos.y + _shift.y)


## The way back, if a spot is inside the boards or a net. In figure directions.
func _wall_push(at: Vector3, r: float) -> Vector3:
	var p := _to_ice * at
	var out := Vector3.ZERO
	var e := Rink.edge(Vector2(p.x, p.z)) + r
	if e > 0.0 and p.y < Rink.GLASS_TOP:
		var nn := Rink.edge_normal(Vector2(p.x, p.z)) * e
		out -= Vector3(nn.x, 0, nn.y)
	var s := signf(p.x)
	var x := p.x * s - Rink.GOAL_X                     # 0 on the goal line, + behind it
	var wide := Rink.GOAL_HALF + r
	if x > -r and x < Rink.GOAL_DEPTH + r and absf(p.z) < wide and p.y < Rink.GOAL_H + r:
		var bx := position.x * s - Rink.GOAL_X
		var bz := position.z
		if bx > 0.0 and bx - Rink.GOAL_DEPTH > absf(bz) - Rink.GOAL_HALF:       # standing behind it
			out.x += (Rink.GOAL_DEPTH + r - x) * s
		elif bx > 0.0:                                                       # beside it
			out.z += signf(bz) * wide - p.z
		elif x > 0.0:                                                        # out front: in through the mouth, or round the post
			var in_at := bz + (p.z - bz) * clampf(-bx / maxf(x - bx, 0.001), 0.0, 1.0)
			if absf(in_at) < Rink.GOAL_HALF:
				out += Vector3(minf(Rink.GOAL_DEPTH - r - x, 0.0) * s, 0, clampf(p.z, r - Rink.GOAL_HALF, Rink.GOAL_HALF - r) - p.z)
			else:
				out.z += signf(in_at) * wide - p.z
	return _off_ice.basis * out if out != Vector3.ZERO else out


## Broom and gloves stay on this side of the boards and the netting. Moves _tip, and gives back where the hands go.
func _off_walls(hands: Vector3, ax: Vector3, len: float, mid: Vector3) -> Vector3:
	for _n in 3:
		var moved := 0.0
		var by := _wall_push(hands, SOFT + 0.03)
		hands += by
		moved += by.length()
		by = _wall_push(hands - ax * (_long - len), 0.02)
		hands += by
		moved += by.length()
		for t: float in [1.0, 0.75, 0.5]:
			by = _wall_push(hands.lerp(_tip, t), SOFT)
			_tip += by / t
			moved += by.length()
		if moved < 0.003:
			break
		if _way == Hold.BOTH and _fall < 0.05 and _down < 0.05:      # no room in front: the broom stands up, instead of its end going into their belly
			hands.y = maxf(hands.y, _hands_up(Vector2(_tip.x - hands.x, _tip.z - hands.z).length(), _tip.y, mid.y - 0.10))
		ax = (_tip - hands).normalized()
		len = clampf((_tip - hands).length(), 0.35, _reach_l)
	return hands


## 1 with nothing in front, 0 right up against somebody or something.
func _room_ahead() -> float:
	var room := 1.0
	for f: Figure in beside:
		var to := _off_ice * f.position
		if to.x > 0.0 and absf(to.z) < 0.7 and f._flat < 0.3:
			room = minf(room, smoothstep(0.6, 1.2, to.x + absf(to.z) * 0.3))
	if _walls:
		room = minf(room, 1.0 - smoothstep(0.0, 0.5, _wall_push(Vector3(0.95, 1.0, 0.0), 0.0).length()))
	return room


func _feet_clear(foot: Vector3) -> Vector3:
	for f: Figure in beside:
		if f._flat > 0.3:
			continue
		var to := _off_ice * f.position
		var off := Vector2(foot.x - to.x, foot.z - to.z)
		if off.length() < 0.30:
			off = off.normalized() * (0.30 - off.length()) if off.length() > 0.01 else Vector2(-0.3, 0)
			foot += Vector3(off.x, 0, off.y)
	return foot + _wall_push(foot, 0.10) if _walls else foot


## Someone else's shapes, seen from here.
func _theirs(f: Figure) -> Array:
	var over := f.global_transform.affine_inverse() * global_transform
	if _m < 0.0:
		over = over * Transform3D(MIRROR, Vector3.ZERO)
	var back := over.basis.inverse()
	var out := f.solids()
	for o: Array in out:
		o[1] = (o[1] as Transform3D) * over
		o[5] = back * (o[5] as Basis)
	return out


## The lowest point of each part, in metres. Below 0 it's in the ice.
func lowest() -> Dictionary:
	var out := {}
	for o: Array in solids():
		if o[4] == 1.0:                              # chest, hips and head: lowest point of an oval
			var b: Basis = o[5]
			var at: Vector3 = (_now[_id[{"chest": "spine_03", "hips": "pelvis", "head": "head"}[o[0]]]] as Transform3D).origin
			out[o[0]] = at.y + minf((b * (o[2] as Vector3)).y, (b * (o[3] as Vector3)).y) - (b.transposed() * Vector3.UP).length()
	for j: Array in [["hand", 0.03], ["lowerarm", 0.045], ["calf", 0.07], ["foot", 0.045]]:
		for s: String in ["_l", "_r"]:
			var y: float = _now[_id[j[0] + s]].origin.y - j[1]
			out[j[0]] = minf(out.get(j[0], 9.0), y)
	return out


## Does something straight, from a to b, go through one of those shapes? [how deep, the push that gets it out, how far along it is (0 to 1), which part]
static func through(shapes: Array, a: Vector3, b: Vector3, grow := 0.0, skip := "") -> Array:
	var worst := [0.0, Vector3.ZERO, 0.0, ""]
	for o: Array in shapes:
		if o[0] == skip:
			continue
		var a2: Vector3 = o[1] * a
		var b2: Vector3 = o[1] * b
		var near := Geometry3D.get_closest_points_between_segments(a2, b2, o[2], o[3])
		var d := near[0] - near[1]
		var l := d.length()
		var r: float = o[4] + (grow if o[4] < 1.0 else grow / 0.16)
		if l >= r:
			continue
		var out: Vector3 = (o[5] as Basis) * ((d / l if l > 0.001 else Vector3.RIGHT) * (r - l))
		if out.length() > worst[0]:
			worst = [out.length(), out, clampf((near[0] - a2).length() / maxf((b2 - a2).length(), 0.001), 0.0, 1.0), o[0]]
	return worst


## Where hands holding a broom can be, seen from between the shoulders: in front of the chest and within reach.
func _ahead(h: Vector3, arm: float) -> Vector3:
	h.x = maxf(h.x, 0.24 + maxf(_fat, 0.0) * 1.9 if _way != Hold.CARRY else -0.05)
	h.y = clampf(h.y, -0.60, 0.42)
	h.z = clampf(h.z, -0.34, 0.38 if not is_goalie else 0.66)
	return h.limit_length(arm * (1.04 if not is_goalie else 1.35))


## Celebrations: where the hands and the broom head go. d.party_t = seconds since the goal.
const PARTY_BEND := {"knees": 0.75, "guitar": 0.34, "sweep": -0.18, "point": 0.10}       # leaning back, or down into it
func _party(d: Dictionary, how: String) -> Array:
	var t := float(d.get("party_t", 0.0)) + number * 0.13
	var up := (_carry("spine_03", "upperarm_l") + _carry("spine_03", "upperarm_r")) * 0.5
	var beat := sin(t * 11.0)
	match how:
		"knees":                                     # on both knees, leaning back, pumping it overhead
			var at := up + Vector3(0.16, 0.34 + beat * 0.10, 0.10)
			return [at, at + Vector3(0.12, 0.62, 0.86)]
		"guitar":                                    # head by the hip, handle up past the shoulder, strumming
			var at := up + Vector3(0.36, -0.36 + sin(t * 17.0) * 0.045, 0.10 + beat * 0.02)
			return [at, at + Vector3(0.06, -0.34, 0.92)]
		"sweep":                                     # sweeping up after themselves
			var side := sin(t * 7.5)
			return [up + Vector3(0.36, -0.42, 0.14 + side * 0.08), Vector3(0.80, 0.07, 0.25 + side * 0.55)]
		"point":                                     # broom out at the crowd, turning slowly along the stands
			var at := up + Vector3(0.40, 0.02, 0.16)
			return [at, at + Vector3(0.90, 0.42, sin(t * 1.7) * 0.7)]
	var at := Vector3(0.14, 1.72 + beat * 0.06, 0.12)
	return [at, at + Vector3(0.10, 0.80, 0.70)]


## Both of a goalie's hands and the broom's head. The game works out its own from the same rules, so the ball hits the arm you see.
func _goalie_hands(d: Dictionary, mid: Vector3) -> Array:
	var see: Vector3 = d.look if d.get("look") != null else Vector3(5, 0, 0)
	var keep: Dictionary = d.get("keep", {})
	var h := GoalieBody.hands(mid, {"st": _body_of.st, "t": _body_of.t, "alert": _alert, "see": see, "wide": _big, "knees": _knees, "kick": _kick, "post": _post, "limb": d.limb, "cover": _cover, "dive": _dive,
		"swing": keep.get("swing", 0.0), "swing_at": keep.get("swing_at", Vector2.ZERO), "swing_way": keep.get("swing_way", 0.0), "swing_up": keep.get("swing_up", 0.0), "air": keep.get("air", 0.0)})
	if not _still:                                   # never quite still: the arms ride along with the weight, and tap the ice when it's quiet
		var calm := (1.0 - _knees) * (1.0 - absf(_dive))
		h[0] += Vector3(0.0, sin(_clock * 3.1) * 0.014 + sin(_clock * 5.2) * 0.012 * _alert, _sway * 0.03) * calm
		h[1] += Vector3(0.0, sin(_clock * 5.2 + 0.6) * 0.010 * _alert, _sway * 0.02) * calm
		var tap := fposmod(_clock, 7.0)
		if _alert < 0.45 and tap < 0.9:
			h[2].y += absf(sin(tap / 0.45 * PI)) * 0.13
	if _cheer > 0.01:
		h[1] = h[1].lerp(mid + Vector3(0.1, 0.45, 0.25), _cheer)
		h[2] = h[2].lerp(mid + Vector3(0.2, 1.3, 0.7), _cheer)
		h[0] = h[0].lerp(mid + Vector3(0.12, 0.50, -0.30), _cheer)
	if _save_w > 0.0 or _saved > 0.9 and _saved < 2.2:
		_after_save(h, mid, see.length())
	var grab: Variant = (d.get("keep", {}) as Dictionary).get("grab")
	if grab != null:                                 # on the ball
		h[0] = (grab as Vector3) + Vector3(0.03, 0.06, -0.05)
	elif _throw < 0.45:                              # throwing it out
		var k := _throw / 0.45
		h[0] = mid + Vector3(lerpf(0.25, 0.52, smoothstep(0.0, 0.5, k)), lerpf(0.10, -0.18, k), lerpf(-0.45, -0.05, k))
	return h


## What the hands do once the ball has hit them. Only the picture: the ball is on its way out by then, and a new shot ends it.
func _after_save(h: Array[Vector3], mid: Vector3, ball_off: float) -> void:
	var s := signf(_save_at.x) if _save_at.x != 0.0 else 1.0
	var on := _saved / 0.62
	var round := smoothstep(0.0, 1.0, on)
	var to: Array[Vector3] = [h[0], h[1], h[2]]
	if absf(_dive) > 0.3:                            # on the ice: whichever arm is on top goes up in the air
		var up := sin(clampf(on, 0.0, 1.0) * PI)
		if (_dive > 0.0) == (_stack < 0.5):
			to[0] = h[0].lerp(mid + Vector3(0.12, 0.54, -0.10), up)
		else:
			to[1] = h[1].lerp(mid + Vector3(0.12, 0.44, 0.10), up)
			to[2] = h[2].lerp(mid + Vector3(0.30, 1.30, 0.50), up)
	elif _save_at.y > 0.70 and s < 0.0:              # a high one on the glove: the arm carries on right round
		var a := 1.9 + round * TAU * (1.0 if _save_no % 2 == 0 else 0.55)
		to[0] = mid + Vector3(0.26, -0.02 - cos(a) * 0.46, -0.24 - sin(a) * 0.40)
		to[1] = h[1].lerp(mid + Vector3(0.12, -0.10, 0.54), sin(clampf(on, 0.0, 1.0) * PI))
		to[2] = h[2].lerp(mid + Vector3(0.42, -0.30, 1.35), sin(clampf(on, 0.0, 1.0) * PI))
	elif _save_at.y > 0.70:                          # on the broom side: the broom swings up and over
		var a := 1.5 + round * (2.6 if _save_no % 2 == 0 else TAU - 0.9)
		to[1] = mid + Vector3(0.30, 0.04 + 0.26 * sin(clampf(on, 0.0, 1.0) * PI), 0.36)
		to[2] = to[1] + Vector3(0.25, -cos(a), sin(a)).normalized() * 0.98
		to[0] = h[0].lerp(mid + Vector3(0.10, 0.10, -0.58), sin(clampf(on, 0.0, 1.0) * PI))
	else:                                            # a low one: both arms fly up and flap for balance
		var flap := sin(_saved * 14.0) * 0.26
		to[0] = mid + Vector3(0.12, 0.26 + flap, -0.46 - absf(flap) * 0.3)
		to[1] = mid + Vector3(0.12, 0.10 - flap, 0.50)
		to[2] = to[1] + Vector3(0.35, 0.45 - flap * 1.5, 0.80).normalized() * 0.98
	for n in 3:
		h[n] = h[n].lerp(to[n], _save_w)
	if _saved > 0.95 and _knees < 0.2 and _dive == 0.0 and ball_off > 5.0 and _save_no % 3 != 1:      # and the ball's gone: a fist
		var pump := sin(clampf((_saved - 0.95) / 1.1, 0.0, 1.0) * PI)
		h[0] = h[0].lerp(mid + Vector3(0.34, 0.04 + 0.12 * sin(_saved * 13.0), -0.26), smoothstep(0.0, 0.5, pump))


## How a hand closes on the handle: [the way the hand points, the way its thumb side points].
## The top hand comes over the front with its palm toward the body, the low hand from underneath. The hand follows the forearm,
## and the handle may lie slantwise across the palm, so wrists stay close to straight.
## since: how long since it was last asked (0 = again in the same frame). The thumb only goes to the other end if that stays the better way for a moment.
func _grasp(k: int, dir: Vector3, ax: Vector3, chest: Basis, since := 0.0) -> Array:
	var f := dir - ax * dir.dot(ax)
	var t := ax
	if k == 0:
		var p := chest * PALM_BACK * (-1.0 if _lifts else 1.0)      # a scoop: from underneath, like the low hand (playtest)
		if f.length() > 0.05:
			var across := ax.dot(p.cross(f.normalized()))      # which end of the broom that thumb is nearer to
			if _first or since > 0.0:
				_thumb_t = _thumb_t + since if across * _thumb_way < -0.25 else 0.0
				if _first or _thumb_t > THUMB_SURE:
					_thumb_way = signf(across)
					_thumb_t = 0.0
		t = ax * _thumb_way
		var other := t.cross(p)                      # arm nearly in line with the broom: the palm decides
		f = f.lerp(other.normalized() * 0.5, 1.0 - smoothstep(0.25, 0.6, f.length()))
	elif _lifts:                                     # stays underneath all the way up
		f = f.lerp((chest * PALM_UNDER).cross(t).normalized() * 0.5, 1.0 - smoothstep(0.25, 0.9, f.length()))
	f = f.normalized() if f.length() > 0.1 else (chest.x - ax * chest.x.dot(ax)).normalized()
	var most := SLANT_ONE if k == 1 and (_way == Hold.CARRY or _lifts) else SLANT
	var slant := clampf(atan2(dir.dot(t), dir.dot(f)), -most, most)
	return [f * cos(slant) + t * sin(slant), t * cos(slant) - f * sin(slant)]


## The turn that takes a resting hand to one pointing along `dir` with its thumb side toward `thumb`.
func _hand_turn(hold: Dictionary, dir: Vector3, thumb: Vector3) -> Basis:
	return _frame(dir, thumb) * _frame(hold.along, hold.across).inverse()
