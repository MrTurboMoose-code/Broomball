class_name Rink
extends RefCounted
## Rink shape from the Canadian rulebook (Art. 3-9). x along the ice, y across it.

static var HALF_LEN := 30.0                # these six are smaller in Mini (fit)
static var HALF_WID := 12.5
static var CORNER := 8.5
const BOARD_H := 1.1
const GLASS_TOP := 3.2
static var GOAL_X := 27.0
static var BLUE := 9.0                         # the blue lines
const GOAL_HALF := 1.05
const GOAL_H := 1.5
const GOAL_DEPTH := 1.0
const GOAL_DEPTH_TOP := 0.75
const POST_R := 0.032
const CREASE_R := 1.8
const BOX_GATE := Vector2(2.64, 3.56)      # the door of each penalty box, from and to along the boards. Same as in tools/blender/arena.py
const BOX_DOOR := 3.10                     # where they walk through it: the open door takes up some room
static var BOX_OUT := 11.75                     # and where they're on the ice again


const FULL := {"half_len": 30.0, "half_wid": 12.5, "corner": 8.5, "goal_x": 27.0, "blue": 9.0}
static var size: Dictionary = FULL         # the one in use now


## How big the rink is from here on: FULL, or a small one from data/silly.json. Every game and every practice starts with this.
static func fit(to: Dictionary) -> void:
	size = to
	HALF_LEN = to.half_len
	HALF_WID = to.half_wid
	CORNER = to.corner
	GOAL_X = to.goal_x
	BLUE = to.blue
	BOX_OUT = HALF_WID - 0.75


static func small() -> bool:
	return HALF_LEN < 30.0


## How much closer to the middle the goal lines are than on a full rink.
static func cut() -> float:
	return 27.0 - GOAL_X


## Just inside the boards at a team's penalty box.
static func box_door(team: int) -> Vector2:
	return Vector2(-BOX_DOOR if team == 0 else BOX_DOOR, -BOX_OUT)


## How far back the netting is at this height: it slopes in toward the top. Same shape as in tools/blender/gear.py.
static func net_depth(y: float) -> float:
	return lerpf(GOAL_DEPTH, GOAL_DEPTH_TOP, clampf(y / (GOAL_H + POST_R), 0.0, 1.0))


## Distance to the boards: negative inside the rink.
static func edge(p: Vector2) -> float:
	var q := p.abs() - Vector2(HALF_LEN - CORNER, HALF_WID - CORNER)
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - CORNER


## Round the corners or behind a goal: where some rinks have wire or netting instead of glass.
static func at_end(p: Vector2) -> bool:
	return absf(p.x) > HALF_LEN - CORNER


## Direction pointing out through the nearest boards.
static func edge_normal(p: Vector2) -> Vector2:
	var q := p.abs() - Vector2(HALF_LEN - CORNER, HALF_WID - CORNER)
	var n := Vector2.ZERO
	if q.x > 0.0 and q.y > 0.0:
		n = q.normalized()
	elif q.x > q.y:
		n = Vector2(1, 0)
	else:
		n = Vector2(0, 1)
	return Vector2(n.x * (1.0 if p.x >= 0.0 else -1.0), n.y * (1.0 if p.y >= 0.0 else -1.0))


## Would the ball have to go through the netting to get from one of these to the other? In and out by the front is fine.
static func through_net(a: Vector3, b: Vector3) -> bool:
	var one := _in_goal(a)
	if one == _in_goal(b):
		return false
	var ax := absf(a.x) - GOAL_X
	var bx := absf(b.x) - GOAL_X
	if minf(ax, bx) > 0.0:
		return true
	var at := a.lerp(b, clampf(ax / (ax - bx), 0.0, 1.0)) if ax != bx else a      # where it crosses the goal line
	return absf(at.z) > GOAL_HALF + POST_R or at.y > GOAL_H + POST_R


static func _in_goal(p: Vector3) -> bool:
	var x := absf(p.x) - GOAL_X
	return x > 0.0 and x < net_depth(p.y) and absf(p.z) < GOAL_HALF + POST_R and p.y < GOAL_H + POST_R


static func in_crease(p: Vector2) -> bool:
	var x := absf(p.x)
	return x <= GOAL_X and Vector2(x - GOAL_X, p.y).length_squared() < CREASE_R * CREASE_R
