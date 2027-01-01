class_name Arena
extends Node3D
## The rink building (made in Blender, see tools/blender/arena.py) with its light already worked out, plus the ice, nets, scoreboards and crowd.
## There are five: the big arena, an old rink, a rink on a lake, and two real ones, St. Claude and Minnedosa. `place` says which.

const HOME := "res://assets/arena/"
const LOOK := "res://assets/look/"
## Part: [light picture, picture, colour, metres per picture, roughness, shine, bumps, bump size]
const PARTS := {
	"floor": ["hall", "concrete_c.jpg", Color(0.60, 0.63, 0.68), 3.0, 0.6, 0.4, "", 1.0], "block": ["hall", "blocks.jpg", Color(1.12, 1.12, 1.10), 3.2, 0.55, 0.4, "", 1.0],
	"block_blue": ["hall", "blocks.jpg", Color(0.08, 0.17, 0.40), 3.2, 0.45, 0.5, "", 1.0], "band": ["hall", "blocks.jpg", Color(0.86, 0.60, 0.08), 3.2, 0.5, 0.5, "", 1.0],
	"gable": ["hall", "ribs.jpg", Color(1.05, 1.05, 1.05), 2.0, 0.6, 0.4, "", 1.0], "roof": ["hall", "ribs.jpg", Color(0.88, 0.89, 0.90), 2.0, 0.6, 0.4, "", 1.0],
	"garage": ["hall", "ribs.jpg", Color(0.62, 0.64, 0.66), 2.0, 0.5, 0.5, "", 1.0], "door": ["hall", "", Color(0.14, 0.24, 0.46), 1.0, 0.45, 0.5, "", 1.0],
	"canteen": ["hall", "canteen.jpg", Color(1.3, 1.3, 1.3), 0.0, 0.5, 0.4, "", 1.0], "banner": ["hall", "banners.jpg", Color(1.05, 1.05, 1.05), -1.0, 0.95, 0.1, "", 1.0],
	"flag": ["hall", "flag.jpg", Color(1.0, 1.0, 1.0), -1.0, 0.95, 0.1, "", 1.0], "steel": ["hall", "", Color(1.2, 1.21, 1.23), 1.0, 0.5, 0.5, "", 1.0],
	"duct": ["hall", "", Color(0.60, 0.63, 0.66), 1.0, 0.35, 0.8, "", 1.0], "dark": ["hall", "", Color(0.03, 0.03, 0.04), 1.0, 0.4, 0.5, "", 1.0],
	"concrete": ["stands", "concrete_c.jpg", Color(0.92, 0.92, 0.93), 2.5, 0.8, 0.3, "concrete_n.jpg", 0.5], "seat": ["stands", "", Color(0.06, 0.15, 0.40), 1.0, 0.4, 0.5, "", 1.0],
	"edge": ["stands", "", Color(0.86, 0.60, 0.05), 1.0, 0.7, 0.3, "", 1.0], "steel_dark": ["stands", "", Color(0.08, 0.08, 0.09), 1.0, 0.5, 0.5, "", 1.0],
	"rail": ["stands", "", Color(0.06, 0.14, 0.34), 1.0, 0.35, 0.6, "", 1.0], "mat": ["stands", "rubber_floor.jpg", Color(0.8, 0.8, 0.8), 1.5, 0.85, 0.2, "", 1.0],
	"wood": ["stands", "wood_c.jpg", Color(1.0, 0.95, 0.9), 1.2, 0.5, 0.4, "", 1.0], "bottle": ["stands", "", Color(0.86, 0.88, 0.90), 1.0, 0.3, 0.6, "", 1.0],
	"frame": ["stands", "", Color(0.40, 0.42, 0.45), 1.0, 0.4, 0.7, "", 1.0], "alu": ["stands", "", Color(0.70, 0.72, 0.75), 1.0, 0.28, 0.9, "", 1.0],
	"goal_red": ["stands", "", Color(0.62, 0.05, 0.05), 1.0, 0.35, 0.6, "", 1.0],
	"heater": ["stands", "", Color(0.34, 0.22, 0.16), 1.0, 0.5, 0.5, "", 1.0], "lamp_case": ["stands", "", Color(0.75, 0.75, 0.75), 1.0, 0.5, 0.5, "", 1.0],
	"board": ["rink", "", Color(0.88, 0.89, 0.90), 1.0, 0.22, 0.5, "plastic_n.jpg", 0.4], "kick": ["rink", "", Color(0.90, 0.62, 0.05), 1.0, 0.3, 0.5, "", 1.0],
	"cap": ["rink", "", Color(0.05, 0.14, 0.42), 1.0, 0.25, 0.6, "", 1.0], "boardback": ["rink", "", Color(0.50, 0.51, 0.53), 1.0, 0.6, 0.4, "", 1.0], "ads": ["rink", "signs.jpg", Color(0.92, 0.92, 0.92), 0.0, 0.25, 0.5, "", 1.0]}

## The other two rinks. A tiling number can also be two: along and up.
const OLD := {
	"ofloor": ["hall", "concrete.jpg", Color(0.62, 0.62, 0.60), 3.0, 0.75, 0.35, "", 1.0], "planks": ["hall", "planks.jpg", Color(0.90, 0.87, 0.77), 2.4, 0.8, 0.2, "", 1.0],
	"wains": ["hall", "planks.jpg", Color(0.15, 0.29, 0.22), 2.4, 0.7, 0.3, "", 1.0], "tin": ["hall", "tin.jpg", Color(1.12, 1.12, 1.08), 5.0, 0.6, 0.4, "", 1.0],
	"arch": ["hall", "wood.jpg", Color(0.60, 0.42, 0.27), 1.2, 0.6, 0.3, "", 1.0], "purlin": ["hall", "wood.jpg", Color(0.56, 0.42, 0.29), 1.2, 0.7, 0.3, "", 1.0],
	"barn": ["hall", "planks.jpg", Color(0.42, 0.16, 0.11), 2.4, 0.8, 0.2, "", 1.0], "obanner": ["hall", "banners.jpg", Color(0.74, 0.70, 0.62), -1.0, 0.95, 0.1, "", 1.0],
	"oflag": ["hall", "flag.jpg", Color(0.90, 0.86, 0.80), -1.0, 0.95, 0.1, "", 1.0], "ocanteen": ["hall", "canteen.jpg", Color(1.05, 1.0, 0.9), -1.0, 0.6, 0.3, "", 1.0],
	"olddark": ["hall", "", Color(0.04, 0.04, 0.04), 1.0, 0.6, 0.3, "", 1.0], "bleach": ["stands", "wood.jpg", Color(0.62, 0.52, 0.40), 1.2, 0.8, 0.2, "", 1.0],
	"oseat": ["stands", "wood.jpg", Color(0.20, 0.36, 0.27), 1.2, 0.6, 0.3, "", 1.0], "orail": ["stands", "wood.jpg", Color(0.52, 0.48, 0.41), 1.2, 0.6, 0.3, "", 1.0],
	"post": ["stands", "", Color(0.50, 0.51, 0.52), 1.0, 0.4, 0.6, "", 1.0], "oslush": ["stands", "", Color(0.84, 0.87, 0.90), 1.0, 0.7, 0.3, "", 1.0],
	"tractor": ["stands", "", Color(0.44, 0.07, 0.05), 1.0, 0.5, 0.4, "", 1.0], "rubber": ["stands", "", Color(0.04, 0.04, 0.04), 1.0, 0.8, 0.2, "", 1.0], "drum": ["stands", "", Color(0.12, 0.19, 0.29), 1.0, 0.5, 0.5, "", 1.0],
	"board": ["rink", "boards.jpg", Color(0.96, 0.95, 0.90), Vector2(4.0, 1.0), 0.45, 0.3, "", 1.0], "kick": ["rink", "", Color(0.66, 0.46, 0.10), 1.0, 0.6, 0.3, "", 1.0],
	"cap": ["rink", "", Color(0.36, 0.07, 0.05), 1.0, 0.5, 0.4, "", 1.0], "boardback": ["rink", "boards.jpg", Color(0.62, 0.55, 0.44), Vector2(4.0, 1.0), 0.8, 0.2, "", 1.0]}
const LAKE := {
	"snow": ["hall", "snow.jpg", Color(0.97, 0.98, 1.0), 4.0, 0.9, 0.15, "", 1.0], "snowfar": ["hall", "snow.jpg", Color(0.97, 0.98, 1.0), 4.0, 0.9, 0.15, "", 1.0], "rink2": ["hall", "ice.jpg", Color(0.94, 0.97, 1.0), Vector2(60.0, 25.0), 0.35, 0.5, "", 1.0],
	"ply": ["stands", "boards.jpg", Color(0.94, 0.88, 0.78), Vector2(4.0, 1.0), 0.8, 0.2, "", 1.0], "logs": ["stands", "planks.jpg", Color(0.46, 0.31, 0.19), 2.4, 0.8, 0.2, "", 1.0], "post": ["stands", "wood.jpg", Color(0.48, 0.37, 0.26), 1.2, 0.8, 0.2, "", 1.0],
	"shack_a": ["stands", "planks.jpg", Color(0.56, 0.13, 0.10), 2.4, 0.8, 0.2, "", 1.0], "shack_b": ["stands", "planks.jpg", Color(0.14, 0.29, 0.46), 2.4, 0.8, 0.2, "", 1.0], "shack_c": ["stands", "planks.jpg", Color(0.18, 0.35, 0.24), 2.4, 0.8, 0.2, "", 1.0],
	"shack_d": ["stands", "planks.jpg", Color(0.80, 0.77, 0.70), 2.4, 0.8, 0.2, "", 1.0], "hay": ["stands", "wood.jpg", Color(0.80, 0.63, 0.32), 0.5, 0.95, 0.1, "", 1.0], "truck_a": ["stands", "", Color(0.46, 0.05, 0.05), 1.0, 0.25, 0.6, "", 1.0],
	"truck_b": ["stands", "", Color(0.84, 0.85, 0.86), 1.0, 0.25, 0.6, "", 1.0], "truck_c": ["stands", "", Color(0.08, 0.13, 0.25), 1.0, 0.25, 0.6, "", 1.0], "rubber": ["stands", "", Color(0.04, 0.04, 0.04), 1.0, 0.8, 0.2, "", 1.0],
	"pane": ["stands", "", Color(0.05, 0.07, 0.09), 1.0, 0.1, 0.8, "", 1.0], "drum": ["stands", "", Color(0.26, 0.17, 0.12), 1.0, 0.7, 0.4, "", 1.0], "bulb": ["stands", "", Color(1.0, 0.92, 0.72), 1.0, 0.2, 0.7, "", 1.0],
	"pipe": ["stands", "", Color(0.42, 0.43, 0.45), 1.0, 0.4, 0.6, "", 1.0], "tlight": ["stands", "", Color(0.60, 0.06, 0.04), 1.0, 0.2, 0.6, "", 1.0], "lflag": ["stands", "flag.jpg", Color(1, 1, 1), -1.0, 0.9, 0.1, "", 1.0],
	"board": ["rink", "boards.jpg", Color(1.0, 0.96, 0.88), Vector2(4.0, 1.0), 0.7, 0.2, "", 1.0], "kick": ["rink", "boards.jpg", Color(0.72, 0.60, 0.46), Vector2(4.0, 1.0), 0.8, 0.2, "", 1.0],
	"cap": ["rink", "", Color(0.72, 0.56, 0.38), 1.0, 0.8, 0.2, "", 1.0], "boardback": ["rink", "boards.jpg", Color(0.84, 0.74, 0.60), Vector2(4.0, 1.0), 0.8, 0.2, "", 1.0]}

## St. Claude and Minnedosa, after photos of the real ones (research/LOCAL_TEAMS.md).
const STCLAUDE := {
	"ofloor": ["hall", "concrete.jpg", Color(0.52, 0.51, 0.49), 3.0, 0.75, 0.35, "", 1.0], "deck": ["hall", "planks.jpg", Color(0.86, 0.80, 0.70), 2.4, 0.85, 0.15, "", 1.0], "arch": ["hall", "wood.jpg", Color(0.52, 0.36, 0.25), 1.2, 0.6, 0.3, "", 1.0],
	"purlin": ["hall", "wood.jpg", Color(0.72, 0.58, 0.44), 1.2, 0.7, 0.3, "", 1.0], "gplank": ["hall", "planks.jpg", Color(0.50, 0.38, 0.27), 2.4, 0.8, 0.2, "", 1.0], "gtin": ["hall", "ribs.jpg", Color(0.62, 0.62, 0.60), 2.0, 0.6, 0.4, "", 1.0],
	"white": ["hall", "", Color(0.84, 0.84, 0.80), 1.0, 0.6, 0.3, "", 1.0], "room": ["hall", "", Color(0.80, 0.76, 0.68), 1.0, 0.7, 0.2, "", 1.0], "stick": ["hall", "stick.jpg", Color(1, 1, 1), -1.0, 0.6, 0.3, "", 1.0],
	"oflag": ["hall", "flag.jpg", Color(1, 1, 1), -1.0, 0.95, 0.1, "", 1.0], "olddark": ["hall", "", Color(0.04, 0.04, 0.04), 1.0, 0.6, 0.3, "", 1.0], "bleach": ["stands", "wood.jpg", Color(0.62, 0.52, 0.40), 1.2, 0.8, 0.2, "", 1.0],
	"orail": ["stands", "", Color(0.72, 0.72, 0.70), 1.0, 0.5, 0.4, "", 1.0], "post": ["stands", "", Color(0.50, 0.51, 0.52), 1.0, 0.4, 0.6, "", 1.0], "rubber": ["stands", "", Color(0.04, 0.04, 0.04), 1.0, 0.8, 0.2, "", 1.0],
	"cap": ["rink", "", Color(0.88, 0.58, 0.06), 1.0, 0.35, 0.5, "", 1.0]}
const MINNEDOSA := {
	"mfloor": ["hall", "concrete_c.jpg", Color(0.78, 0.78, 0.78), 3.0, 0.6, 0.4, "", 1.0], "mroof": ["hall", "ribs.jpg", Color(0.96, 0.97, 0.97), 2.0, 0.6, 0.4, "", 1.0], "mwall": ["hall", "ribs.jpg", Color(1.05, 1.06, 1.07), 2.0, 0.6, 0.4, "", 1.0],
	"mblock": ["hall", "", Color(0.88, 0.89, 0.90), 1.0, 0.6, 0.3, "", 1.0], "mbaffle": ["hall", "", Color(0.92, 0.92, 0.92), 1.0, 0.8, 0.2, "", 1.0], "mline": ["hall", "", Color(0.05, 0.05, 0.055), 1.0, 0.5, 0.4, "", 1.0],
	"mdeck": ["hall", "concrete_c.jpg", Color(0.60, 0.60, 0.62), 2.5, 0.8, 0.3, "", 1.0], "mwords": ["hall", "words.jpg", Color(1, 1, 1), 0.0, 0.5, 0.3, "", 1.0], "room": ["hall", "", Color(0.55, 0.55, 0.56), 1.0, 0.7, 0.2, "", 1.0],
	"olddark": ["hall", "", Color(0.03, 0.03, 0.035), 1.0, 0.5, 0.4, "", 1.0], "mseat": ["stands", "", Color(0.03, 0.13, 0.72), 1.0, 0.75, 0.15, "", 1.0], "mrail": ["stands", "", Color(0.04, 0.04, 0.045), 1.0, 0.4, 0.5, "", 1.0],
	"mblue": ["stands", "", Color(0.04, 0.12, 0.50), 1.0, 0.4, 0.5, "", 1.0], "mred": ["stands", "", Color(0.62, 0.05, 0.06), 1.0, 0.4, 0.5, "", 1.0], "post": ["stands", "", Color(0.50, 0.51, 0.52), 1.0, 0.4, 0.6, "", 1.0],
	"cap": ["rink", "", Color(0.86, 0.87, 0.88), 1.0, 0.3, 0.5, "", 1.0]}

## The curved stands in the corners: rows, how far the first one is from the middle of the corner, and from which angle to which. Same as in arena.py.
const CORNER_ROWS := 4
const CORNER_AT := 12.0
const CORNER_FROM := 29.0
const CORNER_TO := 53.0
## The old rink's bleachers, on the side of the penalty boxes. Same as in tools/blender/hall_old.py.
const OLD_ROWS := 4
const OLD_AT := 14.9
var place := "arena"                     # set before it's added
var dome := 0.0                          # a glass one over the ice, this high (silly.json). Also set before
var small := Rink.small()                # Mini: the same building, pulled in round a rink a third the size
var look: Dictionary                     # data/looks.json, "places"
var ice: ShaderMaterial
var crowd: Array[MultiMeshInstance3D] = []
var light := false                       # for phones: people in the stands with half the detail, set before it's added
var board: BigBoard
var _crowd_mat: ShaderMaterial
var _cheer := 0.0
var _cheer_for := 0.0
var held := false                             # a replay is moving the nets and the lamps
var _nets: Array[Netting] = []                # left, right
var _lamps: Array[GoalLamp] = []
var _lit := []                           # the parts with baked light: [material, which light picture]
var gates: Array[BoxGate] = []                # the doors of the penalty boxes: left, right
var _see: Array[ShaderMaterial] = []           # everything that turns see-through
var _see_at := Vector4.ZERO
var _seen := 0.0
var _seen_pane := 0.0
var _was_seen := 0.0
var _glass: ShaderMaterial
var _rattly: Array[ShaderMaterial] = []       # boards and glass
var _rattle_t := 9.0
var _rattle_power := 0.0
var _rattle_way := Vector2.ZERO


## Where this one's own pictures are.
func home() -> String:
	return HOME if place == "arena" else "res://assets/arena_%s/" % place


func _ready() -> void:
	look = Figure.looks().places[place]
	var parts := PARTS.duplicate()
	parts.merge({"old": OLD, "lake": LAKE, "stclaude": STCLAUDE, "minnedosa": MINNEDOSA}.get(place, {}), true)
	var whole := (load("res://assets/models/arena%s.glb" % ("" if place == "arena" else "_" + place)) as PackedScene).instantiate()
	add_child(whole)
	for s: float in [-1.0, 1.0]:
		gates.append(BoxGate.new(s))
		add_child(gates[-1])
	for mi: MeshInstance3D in whole.find_children("*", "MeshInstance3D", true, false):
		if small and mi.name != &"ice":
			mi.mesh = _pulled_in(mi.mesh)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var nm := str(mi.name)
		if "_gate_" in nm:                                   # part of a door: the same stuff as the rest
			gates[int(nm.ends_with("r"))].add_part(mi)
			nm = nm.get_slice("_gate_", 0)
		if parts.has(nm):
			mi.material_override = _part(parts[nm])
			_lit.append([mi.material_override, parts[nm][0]])
			if parts[nm][0] == "rink":
				_clear_too(mi.material_override, parts[nm])
			if nm in ["board", "kick", "cap"]:
				_rattly += [mi.material_override, mi.material_override.next_pass]
		elif nm == "ice":
			ice = Figure.shader_mat("ice", {"closer": Rink.cut(), "light_map": load(home() + "light_ice.png"), "soft_map": load(home() + "soft_ice.png"), "paint": load(HOME + "ice_mini.jpg") if small else load(home() + "ice.jpg"), "detail": load(HOME + "ice_detail.png"), "around": load(home() + "around.hdr"),
				"hall": Vector3(look.hall[0], look.hall[1], look.hall[2]), "slope": look.slope})
			if look.has("ice_share"):                        # one sun instead of two rows of lamps
				ice.set_shader_parameter("share", look.ice_share)
				ice.set_shader_parameter("shadows", 1.0)
			mi.material_override = ice
			mi.mesh = _cut_ice(mi.mesh)
		elif nm == "glass":
			mi.material_override = Figure.shader_mat("glass", {"detail": load(HOME + "ice_detail.png"), "around": load(home() + "around.hdr")})
			_rattly.append(mi.material_override)
			_glass = mi.material_override
			_see.append(_glass)
		elif nm == "fence":                                  # wire or netting round the ends
			mi.material_override = _wire()
			mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		elif nm == "lamp":
			mi.material_override = _glow(Color(look.get("lamp_tint", "#fffbf3") as String), look.lamp)
		elif nm == "daylight":                               # small dirty windows up high
			mi.material_override = _glow(Color(0.80, 0.90, 1.0), 1.6)
		elif nm == "glow":                                   # the heaters over the bleachers
			mi.material_override = _glow(Color(look.get("glow_tint", "#ff541a") as String), 2.2)
		elif nm == "lit":                                    # the fronts of the drinks machines
			mi.material_override = _glow(Color(0.78, 0.88, 1.0), 1.1)
		elif nm == "lobby":
			var m := _glow(Color.WHITE, 1.15)
			m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			m.emission_texture = load(HOME + "lobby.jpg")
			m.uv1_scale = Vector3(1.0 / 6.0, 1.0 / 2.6, 1.0)
			m.uv1_offset = Vector3(0, 0.52, 0)
			mi.material_override = m
		elif nm == "score":
			board = BigBoard.new()
			add_child(board)
			var m := _glow(Color.WHITE, 1.25)
			m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			m.emission_texture = board.get_texture()
			mi.material_override = m
		elif nm == "goal_light":                             # view/goal_lamp.gd makes a better one
			mi.visible = false
	for s: float in [-1.0, 1.0]:
		_nets.append(Netting.new(s))
		_lamps.append(GoalLamp.new(s))
		add_child(_nets[-1])
		add_child(_lamps[-1])
	if dome > 0.0:
		add_child(Dome.new(dome))
	if look.has("sky"):
		_sky()
	_fans()


## Mini: where something in the full-size building goes. On the ice everything moves closer together, and whatever is round it stays as far from the boards
## as it was. The middle six metres either way keep their size, so the doors of the penalty boxes still fit somebody.
static func pull(p: Vector3) -> Vector3:
	var full := Rink.FULL
	var mid := Vector2(full.half_len - full.corner, full.half_wid - full.corner)
	var q := Vector2(absf(p.x), absf(p.z)) - mid
	var over := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - float(full.corner)
	var at := Vector2(absf(p.x), absf(p.z))
	var n := Vector2.ZERO
	if over > 0.0:
		n = q.normalized() if q.x > 0.0 and q.y > 0.0 else (Vector2(1, 0) if q.x > q.y else Vector2(0, 1))
		at -= n * over
	at = Vector2(along(at.x), at.y * Rink.HALF_WID / float(full.half_wid)) + n * over
	return Vector3(at.x * signf(p.x), p.y, at.y * signf(p.z))


static func along(x: float) -> float:
	var straight: float = Rink.FULL.half_len - Rink.FULL.corner
	if x <= 6.0:
		return x
	if x <= straight:
		return 6.0 + (x - 6.0) * (Rink.HALF_LEN - Rink.CORNER - 6.0) / (straight - 6.0)
	return Rink.HALF_LEN - Rink.CORNER + (x - straight) * Rink.CORNER / float(Rink.FULL.corner)


func _pulled_in(m: Mesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	for k in m.get_surface_count():
		var a := m.surface_get_arrays(k)
		var pts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for i in pts.size():
			pts[i] = pull(pts[i])
		a[Mesh.ARRAY_VERTEX] = pts
		out.add_surface_from_arrays((m as ArrayMesh).surface_get_primitive_type(k), a)
	return out


## The model's ice is a plain rectangle: its corners stuck out past the round boards, at the same height as the floor there, and the two
## flickered. This is the same ice in the shape of the rink, ending under the boards.
func _cut_ice(m: Mesh) -> ArrayMesh:
	var was := m.surface_get_arrays(0)
	var pts: PackedVector3Array = was[Mesh.ARRAY_VERTEX]
	var size := m.get_aabb().size
	var a := 0                                                     # the corner everything's measured from, and the ones beside it
	var b := 0
	var c := 0
	for k in pts.size():
		if absf(pts[k].x - pts[a].x) > size.x * 0.5 and absf(pts[k].z - pts[a].z) < 0.01: b = k
		if absf(pts[k].z - pts[a].z) > size.z * 0.5 and absf(pts[k].x - pts[a].x) < 0.01: c = k
	var at := PackedVector3Array([Vector3(0, pts[a].y, 0)])
	for q in 4:
		var mid := Vector2(1 if q in [0, 3] else -1, 1 if q < 2 else -1) * Vector2(Rink.HALF_LEN - Rink.CORNER, Rink.HALF_WID - Rink.CORNER)
		for s in 17:
			var p := mid + Vector2.from_angle(PI * 0.5 * (q + s / 16.0)) * (Rink.CORNER + 0.06)
			at.append(Vector3(p.x, pts[a].y, p.y))
	var big := Vector2(Rink.FULL.half_len / Rink.HALF_LEN, Rink.FULL.half_wid / Rink.HALF_WID)      # the whole picture, whatever the size
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = at
	var up := PackedVector3Array()
	up.resize(at.size())
	up.fill(Vector3.UP)
	out[Mesh.ARRAY_NORMAL] = up
	for uv: int in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		var old: PackedVector2Array = was[uv]
		var new := PackedVector2Array()
		for p in at:
			new.append(old[a] + (old[b] - old[a]) * (p.x * big.x - pts[a].x) / (pts[b].x - pts[a].x) + (old[c] - old[a]) * (p.z * big.y - pts[a].z) / (pts[c].z - pts[a].z))
		out[uv] = new
	var tris := PackedInt32Array()
	for k in range(1, at.size()):
		tris.append_array([0, k, k % (at.size() - 1) + 1])
	out[Mesh.ARRAY_INDEX] = tris
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return am


## Which folder a picture is in: this place's own, the big arena's, or one of the others'.
func _find(what: String) -> String:
	for d: String in [home(), HOME, "res://assets/arena_old/"]:
		if ResourceLoader.exists(d + what):
			return d + what
	return LOOK + what


func _wire() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(home() + "wire.png")
	m.albedo_color = Color(0.40, 0.42, 0.43, 0.8) if place == "old" else Color(0.05, 0.12, 0.08)
	m.uv1_scale = Vector3(4, 4, 1)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


## The far shore and the sky: one picture, all the way round.
func _sky() -> void:
	var ball := SphereMesh.new()
	ball.radius = 420.0
	ball.height = 840.0
	ball.radial_segments = 48
	ball.rings = 24
	var mi := MeshInstance3D.new()
	mi.mesh = ball
	mi.material_override = Figure.shader_mat("sky", {"view": load(home() + "view.jpg"), "level": look.sky})
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## What the ice is like today: wet and shiny, or with snow left lying on it.
func today(kind: String) -> void:
	ice.set_shader_parameter("wet", 1.0 if kind == "humid" else 0.0)
	ice.set_shader_parameter("snow", 1.0 if kind == "snowy" else 0.0)


func _part(p: Array) -> ShaderMaterial:
	var vals := {"light_map": load(home() + "light_%s.png" % p[0]), "tint": p[2], "rough": p[4], "spec": p[5]}
	if p[1] != "":
		vals.tex = load(_find(p[1]))
		if p[3] is Vector2:
			vals.scale = Vector2.ONE / (p[3] as Vector2)
		elif p[3] > 0.0:                                       # 0 and below: the picture fits the part exactly
			vals.scale = Vector2.ONE / float(p[3])
	if p[6] != "":
		vals.grain = load(LOOK + p[6])
		vals.bump = 0.6
		vals.grain_scale = p[7]
	return Figure.shader_mat("baked", vals)


## The thin layer that's left where the boards are see-through.
func _clear_too(m: ShaderMaterial, p: Array) -> void:
	var vals := {}
	for k: String in ["light_map", "tint", "tex", "scale", "rough", "spec"]:
		if m.get_shader_parameter(k) != null:
			vals[k] = m.get_shader_parameter(k)
	m.shader = load("res://view/shaders/boards_plain.gdshader")
	m.next_pass = Figure.shader_mat("boards_clear", vals)
	_see += [m, m.next_pass]


## The ball is right behind the boards, seen from the camera: they turn see-through there, and so do the lamps on the glass if they're in the way (playtest, R46).
func see_through(ball: Vector3, eye: Vector3, dt: float) -> void:
	var at := Vector2(ball.x, ball.z)
	var to := Vector2(eye.x, eye.z) - at
	var far := maxf(to.length(), 0.1)
	var gone := 0.0                                    # how far from the ball that look goes over the boards
	while gone < minf(far, 12.0) and Rink.edge(at + to / far * gone) < 0.0:
		gone += 0.1
	var over := lerpf(ball.y, eye.y, gone / far)       # and how high up
	var near := 1.0 - smoothstep(Rink.BOARD_H + 0.05, Rink.BOARD_H + 0.5, over) if gone < minf(far, 12.0) else 0.0
	var pane := 1.0 if gone < minf(far, 12.0) and over < Rink.GLASS_TOP + 0.3 else 0.0      # the glass only loses its shine
	_seen = move_toward(_seen, near, dt * 5.0)
	_seen_pane = move_toward(_seen_pane, pane, dt * 5.0)
	if near > 0.0 or pane > 0.0:
		var on := at + to / far * gone
		_see_at = Vector4(at.x, at.y, on.x, on.y)
	if _seen_pane <= 0.0 and _was_seen <= 0.0:
		return
	_was_seen = _seen_pane
	for m in _see:
		m.set_shader_parameter("see", _see_at)
		m.set_shader_parameter("see_on", _seen_pane if m == _glass else _seen)
	for k in 2:
		_lamps[k].fade(_seen_pane * (1.0 - smoothstep(1.6, 3.0, absf(_see_at.w))) if _see_at.z * (-1.0 if k == 0 else 1.0) > Rink.HALF_LEN - 2.0 else 0.0)


func _glow(c: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.BLACK
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	m.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
	m.roughness = 0.3
	return m


# ---------------------------------------------------------------- the crowd
func _fans() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var L := Figure.looks()
	var coats: Array = L.coats
	var spots: Array = []
	for k in 8:
		spots.append([])
	if place != "arena":
		_few(rng, spots, float(L.crowd_full))
	for s: float in ([-1.0, 1.0] if place == "arena" else []):
		for row in 5:
			for part: Array in [[-27.4, -15.4], [-13.4, -1.0], [1.0, 13.4], [15.4, 27.4]]:
				var x: float = part[0] + rng.randf() * 0.4
				while x < part[1]:
					if rng.randf() < float(L.crowd_full) * (1.0 - row * 0.05):
						spots[rng.randi() % 8].append(Transform3D(Basis(Vector3.UP, (PI if s > 0.0 else 0.0) + rng.randf_range(-0.2, 0.2)).scaled(Vector3.ONE * rng.randf_range(0.95, 1.06)), Vector3(x, 0.15 + row * 0.6, s * (14.1 + row * 1.4 + 0.86))))
					x += rng.randf_range(0.56, 0.7)
		for row in 3:
			for part: Array in [[-8.5, -0.9], [0.9, 8.5]]:
				var z: float = part[0] + rng.randf() * 0.4
				while z < part[1]:
					if rng.randf() < float(L.crowd_full) * 0.8:
						spots[rng.randi() % 8].append(Transform3D(Basis(Vector3.UP, (-PI * 0.5 if s > 0.0 else PI * 0.5) + rng.randf_range(-0.2, 0.2)), Vector3(s * (32.4 + row * 1.3 + 0.82), 0.15 + row * 0.5, z)))
					z += rng.randf_range(0.56, 0.7)
		for t: float in [-1.0, 1.0]:                          # round the corners
			for row in CORNER_ROWS:
				var r := CORNER_AT + row * 1.4 + 0.86
				var a := deg_to_rad(CORNER_FROM) + 0.5 / r
				while a < deg_to_rad(CORNER_TO) - 0.35 / r:
					if rng.randf() < float(L.crowd_full) * 0.9:
						var out := Vector2(s * cos(a), t * sin(a))
						var at := Vector2(s * (Rink.FULL.half_len - Rink.FULL.corner), t * (Rink.FULL.half_wid - Rink.FULL.corner)) + out * r
						spots[rng.randi() % 8].append(Transform3D(Basis(Vector3.UP, atan2(-out.x, -out.y) + rng.randf_range(-0.2, 0.2)).scaled(Vector3.ONE * rng.randf_range(0.95, 1.06)), Vector3(at.x, 0.15 + row * 0.6, at.y)))
					a += rng.randf_range(0.56, 0.7) / r
	if small:
		_closer(spots)
	_crowd_mat = Figure.shader_mat("crowd", {})
	var all := (load("res://assets/models/crowd.glb") as PackedScene).instantiate()
	for k in 8:
		var src: MeshInstance3D = all.find_child("fan%d" % k, true, false)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true                      # OpenGL paints them black without it
		mm.use_custom_data = true
		mm.mesh = _with_cheer(src.mesh)
		mm.instance_count = spots[k].size()
		for i in range(spots[k].size() - 1, 0, -1):       # mixed up, so a thinner crowd is thin everywhere
			var j := rng.randi() % (i + 1)
			var other: Transform3D = spots[k][j]
			spots[k][j] = spots[k][i]
			spots[k][i] = other
		for i in spots[k].size():
			mm.set_instance_transform(i, spots[k][i])
			mm.set_instance_color(i, Color.WHITE)
			var c := Color(coats[rng.randi() % coats.size()] as String).srgb_to_linear()
			c.a = rng.randf()
			mm.set_instance_custom_data(i, c)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = _crowd_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-40, 0, -24), Vector3(80, 8, 48))
		add_child(mi)
		crowd.append(mi)
	all.free()


## Mini: everybody moves in with the stands, and whoever would be on somebody's lap stays home.
func _closer(spots: Array) -> void:
	var had := {}
	for list: Array in spots:
		for k in range(list.size() - 1, -1, -1):
			var t: Transform3D = list[k]
			t.origin = pull(t.origin)
			var near := Vector3i((t.origin / Vector3(0.55, 0.3, 0.55)).round())
			if had.has(near):
				list.remove_at(k)
			else:
				had[near] = true
				list[k] = t


## Where people are in the other two: on the bleachers and a bench, or standing along the boards on the lake.
func _few(rng: RandomNumberGenerator, spots: Array, full: float) -> void:
	var put := func(at: Vector3, turn: float) -> void:
		spots[rng.randi() % 8].append(Transform3D(Basis(Vector3.UP, turn + rng.randf_range(-0.25, 0.25)).scaled(Vector3.ONE * rng.randf_range(0.95, 1.06)), at))
	if place == "old":
		for row in OLD_ROWS:
			for part: Array in [[-20.6, -1.4], [1.4, 20.6]]:
				var x: float = part[0] + rng.randf() * 0.4
				while x < part[1]:
					if rng.randf() < full * 1.25:
						put.call(Vector3(x, 0.30 + row * 0.45, -(OLD_AT + row * 1.25 + 0.86)), 0.0)
					x += rng.randf_range(0.56, 0.7)
		for part: Array in [[-12.6, -3.4], [3.4, 12.6]]:
			var x: float = part[0] + rng.randf()
			while x < part[1]:
				if rng.randf() < 0.5:
					put.call(Vector3(x, 0.04, 21.5), PI)
				x += rng.randf_range(0.6, 1.4)
		return
	if place == "stclaude":                            # benches along the ice, and most people warm behind the windows. Same numbers as hall_stclaude.py
		for s: float in [-1.0, 1.0]:
			for part: Array in [[-26.6, -16.9], [16.9, 26.6]]:
				_row(rng, put, part, full * 0.8, func(x: float) -> Vector3: return Vector3(x, 0.03, s * 15.55), PI if s > 0.0 else 0.0)
		for up: Array in [[0.24, -8.2, 8.0], [2.88, -6.2, 6.3]]:
			for back in 2:
				_row(rng, put, [up[1], up[2]], full * (1.2 - back * 0.4), func(y: float) -> Vector3: return Vector3(-34.7 - back * 1.1, up[0] + back * 0.2, -y), PI * 0.5)
		return
	if place == "minnedosa":                           # the blue seats. Same numbers as hall_minnedosa.py
		for row in 3:
			for part: Array in [[-28.7, -18.7], [-16.7, -6.7], [-4.7, 4.7], [6.7, 16.7], [18.7, 28.7]]:
				_row(rng, put, part, full, func(x: float) -> Vector3: return Vector3(x, 3.62 + row * 0.42, 17.85 + row * 1.15), PI)
		return
	var ring := Vector2(Rink.HALF_LEN - Rink.CORNER, Rink.HALF_WID - Rink.CORNER)
	for line in 2:
		var off := 0.95 + line * 0.75
		for s: float in [-1.0, 1.0]:
			var x := -21.0
			while x < 21.0:
				if absf(x) > (14.6 if s > 0.0 else 6.8) and rng.randf() < 0.8 - line * 0.35:
					put.call(Vector3(x, 0.03, s * (Rink.HALF_WID + off + rng.randf_range(-0.15, 0.15))), PI if s > 0.0 else 0.0)
				x += rng.randf_range(0.6, 1.5)
			for t: float in [-1.0, 1.0]:
				var a := 0.1
				while a < PI * 0.5:
					if rng.randf() < 0.5 - line * 0.3:
						var out := Vector2(s * cos(a), t * sin(a))
						var at := Vector2(s * ring.x, t * ring.y) + out * (Rink.CORNER + off)
						put.call(Vector3(at.x, 0.03, at.y), atan2(-out.x, -out.y))
					a += rng.randf_range(0.08, 0.2)


## People next to each other from part[0] to part[1], each place taken as often as `share` says.
func _row(rng: RandomNumberGenerator, put: Callable, part: Array, share: float, where: Callable, turn: float) -> void:
	var x: float = part[0] + rng.randf() * 0.4
	while x < part[1]:
		if rng.randf() < share:
			put.call(where.call(x), turn)
		x += rng.randf_range(0.56, 0.7)


## MultiMeshes can't use blend shapes, so the standing shape rides along as extra data on each point.
func _with_cheer(m: Mesh) -> ArrayMesh:
	var am := m as ArrayMesh
	var a := am.surface_get_arrays(0)
	var b: Array = am.surface_get_blend_shape_arrays(0)[0]
	var sit: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var std: PackedVector3Array = b[Mesh.ARRAY_VERTEX]
	var full := am.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED
	if place == "lake":                                # nowhere to sit: standing is how they are, the rest stays the same
		var idle: Array = am.surface_get_blend_shape_arrays(0)[1]
		var at: PackedVector3Array = idle[Mesh.ARRAY_VERTEX]
		for i in sit.size():
			var now := at[i] if full else sit[i] + at[i]
			std[i] = std[i] if full else sit[i] + std[i] - now
			sit[i] = now
		a[Mesh.ARRAY_VERTEX] = sit
	var far := PackedFloat32Array()
	for i in sit.size():
		var d := std[i] - sit[i] if full else std[i]
		far.append_array([d.x, d.y, d.z])
	a[Mesh.ARRAY_CUSTOM0] = far
	a[Mesh.ARRAY_BONES] = null
	a[Mesh.ARRAY_WEIGHTS] = null
	if light:                                         # the importer made simpler versions of everybody. A MultiMesh never picks one by itself
		var had := RenderingServer.mesh_get_surface(am.get_rid(), 0)
		var lods: Array = had.get("lods", [])
		if not lods.is_empty():
			var raw: PackedByteArray = lods[0].index_data
			var fewer := PackedInt32Array()
			var wide := 2 if int(had.vertex_count) <= 65536 else 4
			for k in raw.size() / wide:
				fewer.append(raw.decode_u16(k * 2) if wide == 2 else raw.decode_u32(k * 4))
			a[Mesh.ARRAY_INDEX] = fewer
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return out


func celebrate(seconds: float) -> void:
	_cheer_for = seconds


## Somebody went into the boards here: they and the glass shake.
func rattle(at: Vector2, power: float) -> void:
	_rattle_t = 0.0
	_rattle_power = power
	_rattle_way = Rink.edge_normal(at)
	var on := at - _rattle_way * Rink.edge(at)
	for m: ShaderMaterial in _rattly:
		m.set_shader_parameter("knock", Vector3(on.x, 0, on.y))


func _shake_boards(dt: float) -> void:
	if _rattle_power <= 0.0:
		return
	_rattle_t += dt
	var far := _rattle_power * 0.075 * exp(-_rattle_t * 4.5) * cos(_rattle_t * 46.0)
	if _rattle_t > 1.2:
		_rattle_power = 0.0
		far = 0.0
	for m: ShaderMaterial in _rattly:
		var by := far if m.shader.resource_path.ends_with("glass.gdshader") else maxf(far, 0.0) * 0.6      # boards only give outward, so the signs on them stay in front
		m.set_shader_parameter("shove", Vector3(_rattle_way.x, 0, _rattle_way.y) * by)


## The red lamps behind the net the ball went into.
func goal_light(x: float) -> void:
	_lamps[int(x > 0.0)].start()


## One of them may be off its pegs.
func nets_stand(m: Match) -> void:
	for k in 2:
		_nets[k].stand(Vector3(m.net_x, m.net_y, m.net_turn) if m and m.net_off == [-1.0, 1.0][k] else Vector3.ZERO)


func net_hit(ball: Vector3, going: Vector3) -> void:
	_nets[int(ball.x > 0.0)].hit(ball, going)


## The ball goes along with the netting it's in.
func net_give(ball: Vector3) -> Vector3:
	var net := _nets[int(ball.x > 0.0)]
	return net.clear(ball + net.give(ball) + Vector3(0, 0.0146, 0), ball) - ball - Vector3(0, 0.0146, 0)      # it's drawn that much higher


## How the nets and lamps are right now, for a replay. And back to that, `more` seconds later.
func goals_now() -> Array:
	return [_nets[0].state(), _nets[1].state(), _lamps[0].state(), _lamps[1].state()]


func goals_as(was: Array, more: float) -> void:
	for k in 2:
		_nets[k].put(was[k], more)
		_lamps[k].put(maxf(float(was[k + 2]) - more, 0.0))


func calm_goals() -> void:
	goals_as([[Vector3.ZERO, Vector3.ZERO, 9.0], [Vector3.ZERO, Vector3.ZERO, 9.0], 0.0, 0.0], 0.0)


## Fewer people for slower PCs. 1 is everyone.
func fill(share: float) -> void:
	for c in crowd:
		c.multimesh.visible_instance_count = int(c.multimesh.instance_count * share)


## Where somebody is sitting or standing right now.
func taken() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for c in crowd:
		for i in (c.multimesh.visible_instance_count if c.multimesh.visible_instance_count >= 0 else c.multimesh.instance_count):
			out.append(c.multimesh.get_instance_transform(i).origin)
	return out


## The OpenGL fallback draws the crowd darker.
func plain(on: bool, quality := "high", shadows := true) -> void:
	var l: Dictionary = Figure.looks().light
	var m: Dictionary = l.mood[quality]
	var much: float = look.get("mood_share", 1.0)            # outdoors it's the sun, not lamps
	_crowd_mat.set_shader_parameter("level", float(look.crowd) * (2.0 if on else 1.0) * lerpf(1.0, m.crowd, much))
	ice.set_shader_parameter("mood", float(m.ice) * much)
	ice.set_shader_parameter("mid", look.get("ice_mid", l.mid.ice))
	if not look.has("ice_share"):
		ice.set_shader_parameter("share", m.shade)
	var catch: bool = shadows and float(m.boards) > 0.0
	for p: Array in _lit:
		var mat: ShaderMaterial = p[0]
		if p[1] == "rink":
			mat.shader = load("res://view/shaders/%s.gdshader" % ("boards" if catch else "boards_plain"))
			mat.set_shader_parameter("share", float(m.boards) if look.has("ice_share") == false else float(m.boards) * 1.6)
			mat.set_shader_parameter("shadows", 1.0 if look.has("ice_share") else 2.0)
		else:
			mat.set_shader_parameter("level", lerpf(1.0, m.dim, much))
		mat.set_shader_parameter("mood", float(m[p[1]]) * much)
		mat.set_shader_parameter("mid", l.mid[p[1]])
		if mat.next_pass:
			(mat.next_pass as ShaderMaterial).set_shader_parameter("mood", float(m[p[1]]) * much)
			(mat.next_pass as ShaderMaterial).set_shader_parameter("mid", l.mid[p[1]])
	ice.set_shader_parameter("net_shade", float(m.net) * (0.5 if look.has("ice_share") else 1.0))
	for n in _nets:                                       # one sun throws a sharp shadow of the pipes, a roof full of lamps doesn't
		n.frame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if look.has("ice_share") or quality == "low" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(dt: float) -> void:
	_shake_boards(dt)
	_cheer_for -= dt
	_cheer = move_toward(_cheer, 1.0 if _cheer_for > 0.0 else 0.0, dt * 1.6)
	_crowd_mat.set_shader_parameter("cheer", _cheer)
	if not held:
		for k in 2:
			_nets[k].show_it(Engine.get_physics_interpolation_fraction() * Sim.DT)
			_lamps[k].show_it()


func _physics_process(dt: float) -> void:             # in step with the game, so a replay has it exactly
	if not held:
		for k in 2:
			_nets[k].step(dt)
			_lamps[k].step(dt)


## The big scoreboards at each end. Drawn once, shown on both, and only redrawn when something changes.
class BigBoard extends SubViewport:
	var _face: Face
	var _was := ""
	var _fresh := 4

	func _ready() -> void:
		size = Vector2i(1024, 392)
		render_target_update_mode = SubViewport.UPDATE_ONCE
		_face = Face.new()
		add_child(_face)

	func show_game(d: Dictionary) -> void:
		var now := str(d)
		if now != _was:
			_was = now
			_face.d = d
			_face.queue_redraw()
			_fresh = 4

	func _process(_dt: float) -> void:           # a few frames, not one: new letters aren't ready on the first
		_fresh -= 1
		render_target_update_mode = SubViewport.UPDATE_ALWAYS if _fresh > 0 else SubViewport.UPDATE_DISABLED

	class Face extends Node2D:
		var d := {}
		func _word(f: Font, what: String, at: Vector2, w: float, px: int, c: Color) -> void:
			draw_string(f, at, what, HORIZONTAL_ALIGNMENT_CENTER, w, px, c)

		func _draw() -> void:
			draw_rect(Rect2(0, 0, 1024, 392), Color(0.012, 0.014, 0.02))
			if d.is_empty():
				return
			var f: Font = load("res://assets/fonts/BarlowCondensed-Bold.ttf")
			var amber := Color(1.0, 0.62, 0.08)
			var red := Color(1.0, 0.16, 0.08)
			for k in 2:
				var x := 0.0 if k == 0 else 704.0
				draw_rect(Rect2(x + 14, 14, 292, 74), d.colours[k])
				_word(f, d.names[k], Vector2(x + 14, 70), 292, 58, Color.WHITE if (d.colours[k] as Color).get_luminance() < 0.55 else Color(0.05, 0.05, 0.08))
				_word(f, str(d.score[k]), Vector2(x + 14, 262), 292, 190, amber)
				_word(f, d.lines[k], Vector2(x + 14, 350), 292, 44, red)
			_word(f, d.clock, Vector2(312, 176), 400, 158, amber)
			_word(f, d.half, Vector2(312, 262), 400, 60, Color(0.4, 1.0, 0.45))
			_word(f, d.shots, Vector2(312, 350), 400, 44, Color(0.85, 0.88, 0.95))
			for y in range(0, 392, 4):                       # the gaps between the lights
				draw_line(Vector2(0, y), Vector2(1024, y), Color(0, 0, 0, 0.35), 1.0)
