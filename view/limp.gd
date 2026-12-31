class_name Limp
extends RefCounted
## A body with nobody in charge of it: points for the joints, held together by the bones between them, falling onto the ice and staying how they land.
## Only the picture, and only for somebody who's knocked out (playtest, R46: "their body should just crumple/ragdoll"). Everything here is in the figure's own
## frame at the moment it began (x = ahead, y = up, z = to the right). Numbers: "limp" in data/falls.json.

enum { HIP_L, HIP_R, SH_L, SH_R, WAIST, NECK, HEAD, NOSE, EL_L, EL_R, HA_L, HA_R, KN_L, KN_R, FT_L, FT_R }
const COUNT := 16
const STEP := 1.0 / 240.0
const ROUNDS := 7
const THICK: Array[float] = [0.115, 0.115, 0.135, 0.135, 0.145, 0.10, 0.115, 0.03, 0.055, 0.055, 0.05, 0.05, 0.085, 0.085, 0.075, 0.075]      # how far each stays off the ice
const HEAVY: Array[float] = [5.0, 5.0, 4.0, 4.0, 5.0, 2.0, 2.2, 0.6, 1.2, 1.2, 0.8, 0.8, 2.4, 2.4, 1.3, 1.3]

var at := PackedVector3Array()
var was := PackedVector3Array()
var t := 0.0
var still := 0.0                         # how long nothing has moved
var fat := 0.0
var num := {}
var thud := false                        # the back or the chest has just landed
var _landed := false
var _bones: Array = []                   # [a, b, how long]: always that long
var _loose: Array = []                   # [a, b, least, most]: anywhere between
var _held: Array = []                    # [a, b, how long]: only while there's still some tension in them
var _left := 0.0
var _before := PackedVector3Array()
var _over := Vector3.ZERO
var _aside := 0.0
var _soft := 1.0                         # at first a joint that starts out past its limit is eased back, without throwing the body about
var _sits := 0.0                         # upright on their seat there is more under the hips than flat on their back


func start(points: PackedVector3Array, how: Dictionary, numbers: Dictionary, side: float, bulk: float) -> void:
	at = points.duplicate()
	was = points.duplicate()
	_before = points.duplicate()
	num = numbers.duplicate()
	num.merge(how, true)
	fat = maxf(bulk, 0.0)
	for b: Array in [[HIP_L, HIP_R], [SH_L, SH_R], [WAIST, HIP_L], [WAIST, HIP_R], [WAIST, SH_L], [WAIST, SH_R], [NECK, SH_L], [NECK, SH_R], [NECK, HEAD], [HEAD, NOSE],
			[SH_L, EL_L], [SH_R, EL_R], [EL_L, HA_L], [EL_R, HA_R], [HIP_L, KN_L], [HIP_R, KN_R], [KN_L, FT_L], [KN_R, FT_R]]:
		_bones.append([b[0], b[1], at[b[0]].distance_to(at[b[1]])])
	for b: Array in [[HIP_L, SH_L, 0.88, 1.04], [HIP_R, SH_R, 0.88, 1.04], [HIP_L, SH_R, 0.91, 1.03], [HIP_R, SH_L, 0.91, 1.03], [NECK, WAIST, 0.95, 1.02],      # the back bends and twists, only so far
			[HEAD, SH_L, 0.86, 1.12], [HEAD, SH_R, 0.86, 1.12], [NOSE, SH_L, 0.76, 1.22], [NOSE, SH_R, 0.76, 1.22], [NOSE, NECK, 0.92, 1.12], [HEAD, WAIST, 0.94, 1.03]]:
		var l := at[b[0]].distance_to(at[b[1]])
		_loose.append([b[0], b[1], l * float(b[2]), l * float(b[3])])
	var leg := at[HIP_L].distance_to(at[KN_L]) + at[KN_L].distance_to(at[FT_L])
	var arm := at[SH_L].distance_to(at[EL_L]) + at[EL_L].distance_to(at[HA_L])
	for b: Array in [[HIP_L, FT_L, leg * 0.58, leg], [HIP_R, FT_R, leg * 0.58, leg], [SH_L, HA_L, arm * 0.42, arm], [SH_R, HA_R, arm * 0.42, arm],
			[KN_L, KN_R, 0.17, 0.52], [FT_L, FT_R, 0.15, 0.85], [KN_L, FT_R, 0.15, 9.0], [KN_R, FT_L, 0.15, 9.0], [KN_L, SH_L, 0.50, 9.0], [KN_R, SH_R, 0.50, 9.0], [KN_L, SH_R, 0.52, 9.0], [KN_R, SH_L, 0.52, 9.0],
			[EL_L, EL_R, 0.34, 9.0], [HA_L, HA_R, 0.11, 9.0], [HA_L, HEAD, 0.20, 9.0], [HA_R, HEAD, 0.20, 9.0], [EL_L, HEAD, 0.22, 9.0], [EL_R, HEAD, 0.22, 9.0]]:
		_loose.append(b)
	for b: Array in [[HIP_L, FT_L], [HIP_R, FT_R], [FT_L, SH_L], [FT_R, SH_R], [FT_L, SH_R], [FT_R, SH_L], [HIP_L, SH_L], [HIP_R, SH_R], [HIP_L, SH_R], [HIP_R, SH_L], [SH_L, HA_L], [SH_R, HA_R], [HA_L, HIP_L], [HA_R, HIP_R], [HEAD, HIP_L], [HEAD, HIP_R]]:
		_held.append([b[0], b[1], at[b[0]].distance_to(at[b[1]])])
	# the punch: a push for all of them, more the higher up, a turn, and most of it for the head
	var mid := (at[HIP_L] + at[HIP_R]) * 0.5
	var go := _v(num.go) * Vector3(1, 1, side)
	var lean: float = num.lean
	var turn := float(num.turn) * side
	var bent := maxf(at[NECK].x - mid.x - 0.03, 0.0) * float(num.straightens)         # bent forward: the punch straightens them up first
	for k in COUNT:
		var up := at[k].y / maxf(at[HEAD].y, 0.5)
		var v := go * lerpf(1.0, up, float(num.top)) + Vector3(-lean * up, 0, 0) + Vector3(0, turn, 0).cross(at[k] - mid) * (0.5 + 0.5 * up)
		if k in [SH_L, SH_R, NECK, HEAD, NOSE, EL_L, EL_R, HA_L, HA_R]:
			v.x -= bent
		if k in [HEAD, NOSE]:
			v += _v(num.head) * Vector3(1, 1, side)
		if k in [KN_L, KN_R]:                                                 # knees give: one before the other
			v += Vector3(float(num.knees), 0, 0) * (1.0 if (k == KN_L) == (side > 0.0) else 0.55)
		if k in [HA_L, HA_R, EL_L, EL_R]:                                     # arms fly out and up
			v += Vector3(0.3, 0.7, -0.8 if k in [HA_L, EL_L] else 0.8) * float(num.arms) * (1.0 if k in [HA_L, HA_R] else 0.5)
		was[k] = at[k] - v * STEP


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


## wall: where a point has to go to be inside the boards again (or Callable() for nowhere near them).
func step(dt: float, wall := Callable()) -> void:
	thud = false
	if still > 0.6 or t > 2.8:
		return
	_left = minf(_left + dt, 0.06)
	while _left >= STEP:
		_left -= STEP
		_before = at.duplicate()
		_once(wall)


## Where everything is right now, in between two steps: in slow motion there isn't a step for every picture.
func shown() -> PackedVector3Array:
	if still > 0.6 or t > 2.8:
		return at
	var out := PackedVector3Array()
	var a := _left / STEP
	for k in COUNT:
		out.append(_before[k].lerp(at[k], a))
	return out


func _once(wall: Callable) -> void:
	t += STEP
	var mean := Vector3.ZERO
	var all := 0.0
	for k in COUNT:
		mean += (at[k] - was[k]) * HEAVY[k]
		all += HEAVY[k]
	mean /= all
	var calm := 1.0 - float(num.calm) * STEP                                     # joints aren't springs: what they do against each other dies down
	var slip := 1.0 - float(num.grip) * STEP
	var ends := smoothstep(1.5, 2.4, t) * 22.0 * STEP                             # and after a while it all comes to rest
	var most := 0.0
	var down := 0
	for k in COUNT:
		var v := at[k] - was[k]
		v = (mean + (v - mean) * calm) * (1.0 - ends)
		v.y = minf(v.y, lerpf(7.0, 0.4, smoothstep(0.3, 0.6, t)) * STEP)              # down is down: nobody bounces up again
		if v.length() > 7.0 * STEP:
			v = v.normalized() * 7.0 * STEP
		if at[k].y <= _off(k) + 0.004:
			v *= Vector3(slip, 1.0, slip) if k < EL_L else Vector3.ONE
			down += 1
		was[k] = at[k]
		at[k] += v + (Vector3(0, -9.81, 0) + _tips(k)) * STEP * STEP
	var tight := float(num.tight) * (1.0 - smoothstep(float(num.tight_for) * 0.6, float(num.tight_for), t))
	_sits = 0.055 * absf((at[WAIST] - (at[HIP_L] + at[HIP_R]) * 0.5).normalized().y)
	_soft = 0.97 - 0.87 * smoothstep(0.35, 1.5, t)
	for n in ROUNDS:
		if tight > 0.0:
			for b: Array in _held:
				_pull(b[0], b[1], b[2], tight)
		for b: Array in _loose:
			var l := at[b[0]].distance_to(at[b[1]])
			if l < b[2]:
				_pull(b[0], b[1], b[2], 0.5 - 0.42 * _soft, _soft)
			elif l > b[3]:
				_pull(b[0], b[1], b[3], 0.8 - 0.6 * _soft, _soft)
		_joints()
		for b: Array in _bones:
			_pull(b[0], b[1], b[2], 1.0)
		for k in COUNT:
			if at[k].y < _off(k):
				at[k].y = _off(k)
	if wall.is_valid():
		for k in COUNT:
			at[k] = wall.call(at[k], THICK[k] + 0.03)
	for k in COUNT:
		if at[k].y <= _off(k) + 0.002 and was[k].y < at[k].y + 0.05:             # no bouncing about like a ball
			was[k].y = maxf(was[k].y, at[k].y - 0.0004)
		most = maxf(most, (at[k] - was[k]).length())
	if not _landed and minf(at[SH_L].y, at[SH_R].y) < _off(SH_L) + 0.03:
		_landed = true
		thud = true
	still = still + STEP if most < 0.05 * STEP and down > 5 else 0.0


## Nothing stays balanced: a foot, a hand or the hips up in the air go over to one side.
func _tips(k: int) -> Vector3:
	if t < 0.4 or t > 2.2:
		return Vector3.ZERO
	if k in [EL_L, EL_R, HA_L, HA_R] and minf(at[SH_L].y, at[SH_R].y) > 0.24:       # and arms don't hold anybody up: they slide out from under
		var out := at[k] - (at[SH_L] + at[SH_R]) * 0.5
		return Vector3(out.x, 0, out.z).normalized() * 14.0
	if k >= KN_L and minf(at[HIP_L].y, at[HIP_R].y) > 0.32:                        # and legs slide out straight
		var away := at[k] - at[HIP_L + (k - KN_L) % 2]
		return Vector3(away.x, 0, away.z).normalized() * 12.0
	if at[k].y < 0.30:
		return Vector3.ZERO
	if k <= HIP_R or k in [SH_L, SH_R, NECK, HEAD]:                               # nobody stays sitting or kneeling: over the way they were already going
		if _over == Vector3.ZERO:
			var to := at[NECK] - (at[HIP_L] + at[HIP_R] + at[KN_L] + at[KN_R]) * 0.25 + (at[SH_R] - at[SH_L]) * 0.5
			_over = Vector3(to.x, 0, to.z).normalized()
		var back := at[NECK] - at[WAIST]
		if minf(at[HIP_L].y, at[HIP_R].y) > at[NECK].y + 0.04:                    # hips up, head down: over sideways, not head over heels
			var side := Vector3(-back.z, 0, back.x).normalized()
			if _aside == 0.0:
				_aside = 1.0 if side.dot(at[SH_R] - at[SH_L]) * (at[SH_L].y - at[SH_R].y) >= 0.0 else -1.0
			return side * (16.0 if k <= HIP_R else -3.0) * _aside
		return _over * (16.0 if k > HIP_R else 7.0)
	if k >= HA_L and (k <= HA_R or k >= FT_L):
		var from := at[k] - at[EL_L + k - HA_L if k <= HA_R else HIP_L + k - FT_L]
		return Vector3(from.x, 0, from.z).normalized() * 3.5
	return Vector3.ZERO


func _off(k: int) -> float:
	return THICK[k] + (fat if k <= WAIST else 0.0) + (_sits if k <= HIP_R else 0.0)


func _pull(a: int, b: int, want: float, how: float, quiet := 0.0) -> void:
	var d := at[b] - at[a]
	var l := d.length()
	if l < 0.0001:
		return
	d *= (l - want) / l * how / (HEAVY[a] + HEAVY[b])
	at[a] += d * HEAVY[b]
	at[b] -= d * HEAVY[a]
	if quiet > 0.0:
		was[a] += d * HEAVY[b] * quiet
		was[b] -= d * HEAVY[a] * quiet


## Which way the hips and the chest face.
func front(hips: bool) -> Vector3:
	var side := at[HIP_R] - at[HIP_L] if hips else at[SH_R] - at[SH_L]
	var up := at[WAIST] - (at[HIP_L] + at[HIP_R]) * 0.5 if hips else (at[SH_L] + at[SH_R]) * 0.5 - at[WAIST]
	return up.cross(side).normalized()


## Knees bend one way and elbows the other, the back doesn't fold over backwards, and arms stay outside the body.
func _joints() -> void:
	var fh := front(true)
	var fc := front(false)
	var across := (at[HIP_R] - at[HIP_L]).normalized()
	var broad := (at[SH_R] - at[SH_L]).normalized()
	for k in 2:
		var out := -1.0 if k == 0 else 1.0
		var thigh := at[KN_L + k] - at[HIP_L + k]
		_least(KN_L + k, HIP_L + k, fh, thigh, -0.07)                          # a thigh doesn't go far behind them,
		_least(KN_L + k, HIP_L + k, across * out, thigh, -0.05)                # nor across the other one,
		_least(KN_L + k, HIP_L + k, -across * out, thigh, -0.22)               # nor far out to the side
		var shin := at[FT_L + k] - at[KN_L + k]                                # and knees are hinges
		_least(FT_L + k, KN_L + k, across, shin, -0.10)
		_least(FT_L + k, KN_L + k, -across, shin, -0.10)
		var arm := at[EL_L + k] - at[SH_L + k]
		_least(EL_L + k, SH_L + k, fc, arm, -0.10)                             # elbows no further behind than that, nor across the back
		_least(EL_L + k, SH_L + k, broad * out, arm, -0.12)
		_only(HIP_L + k, KN_L + k, FT_L + k, fh, 0.012)
		_only(SH_L + k, EL_L + k, HA_L + k, -fc, 0.012)
	var looks := 0.085 - (at[NOSE] - at[HEAD]).dot(fc)                             # a head turns to the side, not to the back
	if looks > 0.0:
		_shove([[NOSE, 1.0], [HEAD, -0.3], [SH_L, -0.1], [SH_R, -0.1]], fc * looks * 0.5)
	var hips := (at[HIP_L] + at[HIP_R]) * 0.5
	var chest := (at[SH_L] + at[SH_R]) * 0.5
	var arch := (at[WAIST] - (hips + chest) * 0.5).dot(fh) - 0.045
	if arch > 0.0:
		_shove([[WAIST, -1.0], [HIP_L, 0.25], [HIP_R, 0.25], [SH_L, 0.25], [SH_R, 0.25]], fh * arch * 0.5)
	for k: int in [EL_L, EL_R, HA_L, HA_R]:
		var on := Geometry3D.get_closest_point_to_segment(at[k], hips, chest)
		var d := at[k] - on
		var least := (0.19 if k in [HA_L, HA_R] else 0.17) + fat
		if d.length() < least and d.length() > 0.001:
			_shove([[k, 1.0], [HIP_L, -0.25], [HIP_R, -0.25], [SH_L, -0.25], [SH_R, -0.25]], d.normalized() * (least - d.length()) * 0.5)


## Some one way, others the other way, so that together they stay where they are: a body can't push itself along.
func _shove(who: Array, by: Vector3) -> void:
	by *= 1.0 - 0.8 * _soft
	var to := Vector3.ZERO
	var all := 0.0
	for o: Array in who:
		at[o[0]] += by * float(o[1])
		was[o[0]] += by * float(o[1]) * _soft
		to += by * float(o[1]) * HEAVY[o[0]]
		all += HEAVY[o[0]]
	to /= all
	for o: Array in who:
		at[o[0]] -= to
		was[o[0]] -= to * _soft


## `off` = from b to a. At least that much of it goes that way.
func _least(a: int, b: int, way: Vector3, off: Vector3, least: float) -> void:
	var short := least - off.dot(way)
	if short > 0.0:
		_shove([[a, 1.0], [b, -0.5]], way * minf(short, 0.05) * 0.5)


func _only(a: int, m: int, b: int, way: Vector3, least: float) -> void:
	var line := at[b] - at[a]
	var l := line.length()
	if l < 0.01:
		return
	line /= l
	var side := way - line * way.dot(line)
	if side.length() < 0.15:
		return
	side = side.normalized()
	var short := least - (at[m] - at[a]).dot(side)
	if short > 0.0:
		_shove([[m, 1.0], [a, -0.5], [b, -0.5]], side * short * 0.5)
