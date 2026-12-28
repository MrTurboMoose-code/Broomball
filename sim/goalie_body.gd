class_name GoalieBody
extends RefCounted
## Where a goalie's body is, so the ball hits the goalie you see. The poses are measured from the figure by tools/goalie_shapes.gd into
## data/goalie_body.json; run that again after changing how goalies look. The hands go by hands(), which the picture uses too.
## Everything here is in the figure's own space: x ahead, y up, z toward the broom hand. Metres for somebody 1.86 m tall.
## k: st, t (seconds in it). knees, cover 0..1. kick, dive, post -1..1 (+ = toward the broom hand). wide, alert 0..1. limb: across, and up from the chest. see: where the ball is.

const JOINTS: Array[String] = ["hips", "mid", "head", "sho_l", "sho_r", "hip_l", "hip_r", "knee_l", "knee_r", "foot_l", "foot_r"]
const CHEST := 0.9                      # the height limb.y is measured from
const ARM := 0.60                       # shoulder to the middle of the glove
const SWING_HITS := 0.40                # how far into a swing of the broom it gets to the ball
const TALL := 185.7                     # centimetres, the size of the model

static var _poses := {}


static func poses() -> Dictionary:
	if _poses.is_empty():
		var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/goalie_body.json"))
		for p: String in raw:
			if p.begins_with("_"):
				continue
			var list: Array[Vector3] = []
			for j: Array in raw[p]:
				list.append(Vector3(j[0], j[1], j[2]))
			_poses[p] = list
	return _poses


## Off the ice in the middle of a dive, and a hop for a high one (metres).
static func leap(k: Dictionary) -> float:
	var flies := sin(minf(absf(k.dive), 1.0) * PI) * 0.26 * (1.0 - stack(k)) if k.st == Goalie.DIVE else 0.0
	return maxf(flies + 0.15 * smoothstep(0.22, 0.55, k.limb.y) * (1.0 - float(k.knees)) * (1.0 - absf(k.dive)), float(k.get("air", 0.0)))


## 1 = feet first with the legs on top of each other, 0 = a dive.
static func stack(k: Dictionary) -> float:
	return absf(k.kick) * (1.0 - float(k.knees)) if k.dive != 0.0 else 0.0


## How high the heels fly up as the chest lands in a dive (metres, for the top leg; the other one goes half as far).
static func heels(k: Dictionary) -> float:
	if k.st != Goalie.DIVE:
		return 0.0
	return 0.50 * smoothstep(0.08, 0.24, k.t) * (1.0 - smoothstep(0.26, 0.62, k.t)) * absf(k.dive)


## Arms thrown out on the way down, and how they swing back after (0 to 1, a bit under 0).
static func fling(k: Dictionary) -> float:
	if k.st != Goalie.DOWN:
		return 0.0
	return smoothstep(0.0, 0.11, k.t) * exp(-maxf(k.t - 0.14, 0.0) * 5.5) * cos(maxf(k.t - 0.14, 0.0) * 9.0)


## All the joints, in the order of JOINTS.
static func joints(k: Dictionary) -> Array[Vector3]:
	var all := poses()
	var out: Array[Vector3] = []
	var set: Array[Vector3] = all.set
	var far: Array[Vector3] = all.stand
	var knees: Array[Vector3] = all.knees
	var kick: Array[Vector3] = all.kick_r if k.kick > 0.0 else all.kick_l
	var post: Array[Vector3] = all.post_r if k.post > 0.0 else all.post_l
	var dive: Array[Vector3] = all.dive_r if k.dive > 0.0 else all.dive_l
	var feet: Array[Vector3] = all.stack_r if k.dive > 0.0 else all.stack_l
	var dive2: Array[Vector3] = all.dive_half_r if k.dive > 0.0 else all.dive_half_l      # they turn over, so halfway isn't in the middle of the straight line
	var feet2: Array[Vector3] = all.stack_half_r if k.dive > 0.0 else all.stack_half_l
	var d := absf(k.dive)
	var st := stack(k)
	var fly := leap(k)
	var heel := heels(k)
	var top := 0 if k.dive > 0.0 else 1              # which leg is on top in a dive
	var lean: Array[Vector3] = all.reach_r if k.limb.x > 0.0 else all.reach_l
	var by := minf(absf(k.limb.x) / 0.5, 1.4) * (1.0 - absf(k.dive)) * (1.0 - float(k.cover))
	for n in JOINTS.size():
		var at := far[n].lerp(set[n], k.alert)
		at = at.lerp(knees[n] + (kick[n] - knees[n]) * absf(k.kick), k.knees)
		at = at.lerp(post[n], absf(k.post))
		at = at.lerp((all.cover as Array[Vector3])[n], k.cover)
		at += (lean[n] - set[n]) * by * (1.0 if n < 7 else 1.0 - float(k.knees))
		if d > 0.0:
			var half := dive2[n].lerp(feet2[n], st)
			at = at.lerp(half, d * 2.0) if d < 0.5 else half.lerp(dive[n].lerp(feet[n], st), d * 2.0 - 1.0)
		at.y += fly
		if heel > 0.0 and n >= 7:
			at.y += heel * (1.0 if (n - 7) % 2 == top else 0.5) * (1.0 if n >= 9 else 0.4)
		out.append(at)
	return out


## Glove hand, broom hand (with the blocker), and the broom's head. mid: between the shoulders.
static func hands(mid: Vector3, k: Dictionary) -> Array[Vector3]:
	var a: float = k.alert
	var see: Vector3 = k.see
	var side := clampf(see.z / maxf(Vector2(see.x, see.z).length(), 1.0), -0.8, 0.8) * a       # which side the ball is on: the near hand goes out to meet it
	var up := clampf((see.y - 0.1) * 0.16, 0.0, 0.24) * a
	var near := 1.0 - smoothstep(2.0, 6.0, Vector2(see.x, see.z).length()) if a > 0.0 else 0.0      # close by it stays out in front, pointing at the ball
	var glove := mid + Vector3(0.34 + 0.05 * a, -0.34 + up + 0.06 * a, -0.34 - 0.05 * a + side * 0.20)
	var hand := mid + Vector3(0.27 + 0.06 * near, -0.36 + up * 0.4, 0.43 + side * 0.13)
	var tip := Vector3(0.44 + 0.05 * a + 0.12 * near, 0.09, -0.07 + side * (0.30 + 0.10 * near))      # across the body: the broom covers the gap between the legs and follows the ball
	var w: float = k.wide
	if w > 0.0:                                       # making themselves big
		glove = glove.lerp(mid + Vector3(0.22, -0.20 + up, -0.63 + side * 0.06), w)
		hand = hand.lerp(mid + Vector3(0.24, -0.34 + up * 0.5, 0.46 + side * 0.08), w)
		tip = tip.lerp(Vector3(0.52, 0.09, -0.04 + side * 0.16), w)
	var kn: float = k.knees
	if kn > 0.0:                                      # gloves out over the pads, the broom flat across the gap
		glove = glove.lerp(mid + Vector3(0.26, -0.26 + up, lerpf(-0.50, -0.64, w)), kn)
		hand = hand.lerp(mid + Vector3(0.28, -0.40, lerpf(0.26, 0.40, w)), kn)
		tip = tip.lerp(Vector3(0.66, 0.08, 0.05 + 0.75 * maxf(k.kick, 0.0)), kn)
	var po: float = k.post
	if po != 0.0:                                     # shoulder on the post: that side's hand up along it, the other one across the front
		var s := signf(po)
		glove = glove.lerp(mid + (Vector3(0.26, -0.10, -0.40) if s < 0.0 else Vector3(0.36, -0.34, -0.30)), absf(po))
		hand = hand.lerp(mid + Vector3(0.28, -0.40, 0.30), absf(po))
		tip = tip.lerp(Vector3(0.54, 0.08, -0.04 if s > 0.0 else 0.04), absf(po))
	var limb: Vector2 = k.limb
	var go := clampf(limb.length() * 3.2, 0.0, 1.0)
	if go > 0.0:
		var y := clampf(CHEST + limb.y, 0.16, 1.85 + float(k.get("air", 0.0)))
		var low := (1.0 - smoothstep(0.22, 0.5, y)) * go
		if low > 0.0 and limb.x < 0.45:               # along the ice: the broom goes down in front of it, from one knee to the other
			hand = hand.lerp(Vector3(mid.x + 0.24, maxf(mid.y - 0.46, 0.34), clampf(limb.x + 0.34, 0.02, 0.5)), low)
			tip = tip.lerp(Vector3(0.70, 0.085, clampf(limb.x, -0.42, 0.45)), low)
			glove = glove.lerp(Vector3(mid.x + 0.26, maxf(mid.y - 0.44, 0.34), minf(limb.x, 0.0) - 0.26), low)
		elif limb.x < 0.10:
			glove = glove.lerp(Vector3(mid.x + 0.24, y + 0.04, limb.x - 0.06), go)
			var out := go * smoothstep(0.10, 0.40, -limb.x)      # and the other arm flies out for balance, broom and all
			hand = hand.lerp(mid + Vector3(0.08, 0.02 + 0.16 * smoothstep(0.5, 1.2, y), 0.56), out)
			tip = tip.lerp(mid + Vector3(0.40, 0.30, 1.38), out)
		else:
			var high := smoothstep(0.35, 0.75, y)
			hand = hand.lerp(Vector3(mid.x + 0.24, lerpf(0.50, y, high), limb.x - lerpf(0.18, 0.04, high)), go)
			tip = tip.lerp(Vector3(mid.x + 0.52, lerpf(0.10, y + 0.12, high), limb.x + lerpf(0.10, 0.95, high)), go)
			glove = glove.lerp(mid + Vector3(0.06, 0.06 + 0.20 * high, -0.60), go * smoothstep(0.10, 0.40, limb.x))
	var fl := fling(k) * (1.0 - float(k.cover))
	if fl != 0.0:                                     # arms fly up and out as they drop
		glove += Vector3(-0.12, 0.50, -0.20) * fl
		var needed := clampf(limb.length() * 3.2, 0.0, 1.0) * (1.0 - smoothstep(0.22, 0.5, CHEST + limb.y))      # the broom stays down if that's where the ball is going
		hand += Vector3(-0.06, 0.24, 0.20) * fl * (1.0 - needed)
		tip += Vector3(-0.05, 0.10, 0.30) * maxf(fl, 0.0) * (1.0 - needed)
	var sw: float = k.get("swing", 0.0)
	if sw > 0.0:
		var on := smoothstep(0.0, 0.30, sw) * (1.0 - smoothstep(0.66, 1.0, sw))
		var to := _swing(mid, k, sw)
		hand = hand.lerp(to[0], on)
		tip = tip.lerp(to[1], on)
		glove = glove.lerp(mid + Vector3(0.10, -0.06, -0.56), on * 0.7)      # the other arm goes out for balance
	var c: float = k.cover
	if c > 0.0:                                       # on top of the ball, the broom dropped beside them
		hand = hand.lerp(Vector3(0.45, 0.12, 0.34), c)
		tip = tip.lerp(Vector3(0.95, 0.07, 1.0), c)
		glove = glove.lerp(Vector3(0.40, 0.13, -0.10), c)
	var d: float = k.dive
	if d != 0.0:
		var s := signf(d)
		var slap := 1.0 - smoothstep(0.16, 0.42, k.t) if k.st == Goalie.DIVE else 0.0      # the upper arm comes over the top and slaps down
		var over := Vector3(-0.06, 0.40, -0.16 * s) * slap
		var g2 := mid + Vector3(0.30, 0.10, 0.52 * s) + (over if s > 0.0 else Vector3.ZERO)
		var h2 := mid + Vector3(0.24, -0.02, 0.42 * s) + (over if s < 0.0 else Vector3.ZERO)
		var t2 := Vector3(0.42, 0.08 + 0.9 * slap * float(s < 0.0), 2.05 * s)
		var st := stack(k)
		if st > 0.0:                                  # feet first: propped up on the low arm, the other one up over the legs
			g2 = g2.lerp(mid + (Vector3(0.22, 0.38, -0.34) if s < 0.0 else Vector3(0.30, -0.34, -0.16)), st)
			h2 = h2.lerp(mid + (Vector3(0.22, 0.30, 0.36) if s > 0.0 else Vector3(0.34, -0.32, 0.12)), st)
			t2 = t2.lerp(mid + (Vector3(0.46, 0.42, 1.25) if s > 0.0 else Vector3(0.75, -0.36, 0.80)), st)
		glove = glove.lerp(g2, absf(d))
		hand = hand.lerp(h2, absf(d))
		tip = tip.lerp(t2, absf(d))
	return [glove, hand, tip]


## The broom in the middle of a swing: [hand, tip]. It comes round from one side, low along the ice where the ball is, and up on the other side.
## Straight at the ball (swing_way 0) it's a jab: back, then out as far as it goes.
static func _swing(mid: Vector3, k: Dictionary, sw: float) -> Array[Vector3]:
	var at: Vector2 = k.swing_at
	var way: float = k.swing_way
	var from := Vector2(mid.x + 0.12, mid.z + 0.20)       # the arm that holds it
	var out := (at - from).normalized() if at.distance_to(from) > 0.05 else Vector2.RIGHT
	var hit := smoothstep(0.05, SWING_HITS, sw)
	var past := smoothstep(SWING_HITS, 0.80, sw)
	var reach := clampf(at.distance_to(from) - 0.80, 0.10, 0.52)
	if way == 0.0:
		reach *= lerpf(-0.2, 1.0, hit) * (1.0 - 0.6 * past)
	var h := from + out * reach
	var hand := Vector3(h.x, maxf(mid.y - 0.46, 0.42) + 0.5 * float(k.get("swing_up", 0.0)), h.y)
	var turn := way * (lerpf(-1.05, 0.0, hit) + 1.0 * past)
	var long := clampf(h.distance_to(at), 0.45, 0.86)
	var t := h + (at - h).normalized().rotated(turn) * long
	return [hand, Vector3(t.x, 0.085 + float(k.get("swing_up", 0.0)) + 0.30 * absf(turn) * absf(turn), t.y)]


## The blocker, a board on the back of the broom hand: its middle, the way it faces, and the way it's long (up the arm).
static func blocker(hand: Vector3, tip: Vector3, elbow: Vector3) -> Array[Vector3]:
	var broom := (tip - hand).normalized()
	var face := Vector3(1.0, 0.12, 0.0)
	face = (face - broom * face.dot(broom)).normalized() if absf(broom.x) < 0.97 else Vector3.UP      # flat along the broom, so that goes behind it
	var up := elbow - hand
	up = (up - face * up.dot(face)).normalized()
	return [hand + face * 0.075 + up * 0.07, face, up]


## [from, to, radius, what] for everything the ball can hit.
static func shapes(k: Dictionary) -> Array:
	var j := joints(k)
	var h := hands(j[1], k)
	var fat: float = k.get("fat", 0.0)                # a big goalie fills more of the net
	var fast := absf(k.kick) * (1.0 - absf(k.kick)) * 0.16 + float(k.knees) * (1.0 - float(k.knees)) * 0.08      # a leg on its way somewhere is a bit of both
	var out := [[j[0], j[1].lerp(j[0], 0.12), 0.175 + fat, "body"], [j[3], j[4], 0.115 + fat * 0.5, "body"], [j[2], j[2] + Vector3(0.02, 0.09, 0), 0.115, "body"],
		[j[5], j[7], 0.10 + fast + fat * 0.4, "leg"], [j[6], j[8], 0.10 + fast + fat * 0.4, "leg"], [j[7], j[9], 0.10 + fast + fat * 0.4, "leg"], [j[8], j[10], 0.10 + fast + fat * 0.4, "leg"],
		[j[9], j[9] + Vector3(0.15, -0.02, 0), 0.055, "leg"], [j[10], j[10] + Vector3(0.15, -0.02, 0), 0.055, "leg"]]
	for n in 2:
		var from := j[3 + n]
		var to: Vector3 = from + (h[n] - from).limit_length(ARM)
		var out_way := -1.0 if n == 0 else 1.0
		var slack := maxf(ARM - from.distance_to(to), 0.0)
		var elbow := from.lerp(to, 0.5) + Vector3(-0.35, -0.75, out_way * 0.55) * minf(slack * 0.8, 0.16)
		out.append([from, elbow, 0.075 + fat * 0.35, "arm"])
		out.append([elbow, to, 0.075 + fat * 0.35, "arm"])
		h[n] = to
	out.append([h[0], h[0] + Vector3(0.05, 0.05, 0.0), 0.08, "glove"])
	var board := blocker(h[1], h[2], out[-2][0])
	out.append([board[0] - board[2] * 0.12, board[0] + board[2] * 0.12, 0.09, "blocker"])
	var long := (h[2] - h[1]).limit_length(0.98)
	out.append([h[1], h[1] + long, 0.035, "broom"])
	out.append([h[1] + long * 0.92, h[1] + long * 1.05, 0.085, "broom"])
	return out
