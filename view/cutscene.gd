class_name Cutscene
extends Node3D
## Before the first face-off, after the last buzzer, and after a penalty or an injury. Only the picture: the game stands still while one is on, the way it does for a replay.
## People are posed by the same code as in play. Shots and seconds are in data/cutscenes.json, words in data/text.json under "scenes".

static var num: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/cutscenes.json"))
var main: Node3D
var kind := ""                           # start, end or call
var over := false                        # done, only waiting for the line-up
var over_t := 0.0
var info := {}                           # call: kind, who, hurt (places in sim.runners, or -1), shot = it's a penalty shot, so nobody sits
var title := ""                          # what game this is
var final := false                       # is there a cup to win?
var shots: Array = []
var shot := -1
var t := 0.0                             # seconds into this shot
var all_t := 0.0
var card: TitleCard
var _spot := {}                          # actor -> {pos, face, vel}
var _team: Array = [[], []]              # who's on each side, goalie last
var _cup: Node3D
var _won := -1
var _own := [-1.0, 1.0]                  # which end is theirs
var _eye := Vector3.ZERO
var _to := Vector3.ZERO


func open(m: Node3D, what: String, called: String, for_the_cup: bool, call := {}) -> void:
	main = m
	kind = what
	title = called
	final = for_the_cup
	var g: Match = main.sim.m
	_won = g.won_by if kind == "end" else -1
	info = call
	_mood = Match.MOODS[int(call.get("mood", 0))]
	shots = num.start if kind == "start" else (num.tied if _won < 0 else (num.end if g.forfeit() < 0 else num.forfeit))
	if kind == "call":
		shots = (num.hurt if int(info.hurt) >= 0 else []) + ([] if int(info.who) < 0 else (num.tossed if info.kind == "ref_hit" else (num.penalty_shot if info.shot or int(info.who) >= 10 else (num.smack if _mood == "smack" else num.penalty))))
	for p: Runner in main.sim.runners:
		if p.job < 5:
			_team[p.team].append(main.actors[p.idx])
		else:                                     # the one who only comes on for a goalie
			main.actors[p.idx].visible = false
	for k: int in main.sim.goalies.size():
		_team[main.sim.goalies[k].team].append(main.keepers[k])
	for k in 2:
		_own[k] = -float(main.sim.att(k))
	card = TitleCard.new()
	main.hud.add_child(card)
	card.set_up(main, title)
	for a: Actor in main.actors + main.keepers:
		a.ring.visible = false
		a.calm()
	for x: Node3D in [main.land_ring, main.aim_mark] + main.aim_marks:
		x.visible = false
	main.broken.visible = false
	if kind != "call":
		main.sounds.cheer(0.8)
	if kind == "start":
		main.sounds.music("break")
	elif _won >= 0:
		main.sounds.music("goal")
	main._big_board()
	_next()


func close() -> void:
	card.queue_free()
	for team: Array in _team:
		for a: Actor in team:
			a.calm()
	main.ball.visible = true
	main.ball_shadow.visible = true
	queue_free()


## One frame. True when it's all over.
func step(dt: float) -> bool:
	t += dt
	all_t += dt
	while t >= float(shots[shot][1]):
		if shot + 1 >= shots.size():
			t = float(shots[shot][1])
			return true
		_next()
	var k := t / float(shots[shot][1])
	call("_" + str(shots[shot][0]), dt, k)
	main.benches.update(main.sim, main.sim.bpos, dt, main.on_screen, true)
	return false


func _next() -> void:
	shot += 1
	t = 0.0
	var what: String = shots[shot][0]
	main.ball.visible = what == "dot"
	main.ball_shadow.visible = what == "dot"
	call("_set_" + what)


func _cam(eye: Vector3, to: Vector3, fov: float) -> void:
	main.cam.fov = fov
	main.cam.position = main._under_roof(eye)
	main.cam.look_at(to, Vector3.UP)
	main.focus(main.cam.position.distance_to(to))


# ---------------------------------------------------------------- moving people about
func _stand(a: Actor, pos: Vector2, face: float) -> void:
	_spot[a] = {"pos": pos, "face": face, "vel": Vector2.ZERO}
	a.visible = true


## Runs or walks to a place, slows down as they get there, and turns to face `face`. Gives how far there's still to go.
func _go(a: Actor, to: Vector2, face: float, fast: float, dt: float, more := {}) -> float:
	var s: Dictionary = _spot[a]
	var gap := to - (s.pos as Vector2)
	var want := (gap * 2.6).limit_length(fast) if gap.length() > 0.03 else Vector2.ZERO
	s.vel = (s.vel as Vector2).move_toward(want, dt * 14.0)
	s.pos += s.vel * dt
	var heading: float = (s.vel as Vector2).angle() if (s.vel as Vector2).length() > 1.4 else face
	s.face = lerp_angle(s.face, heading, 1.0 - exp(-dt * 8.0))
	_show(a, s, dt, more)
	return gap.length()


func _show(a: Actor, s: Dictionary, dt: float, more := {}) -> void:
	var d := {"pos": s.pos, "face": s.face, "vel": s.vel, "st": 0, "ball": null, "windup": 0.0, "golf": false, "swing": "", "age": 9.0, "delay": 0.1, "push": 0.0, "has": false, "side": 1.0, "rise": false,
		"hop": 0.0, "hit": false, "high": null, "limb": Vector2.ZERO, "look": Vector3(6.0, 1.5, 0.0)}
	if a.fig.is_goalie:
		d.keep = {"st": 0, "way": 0.0, "grab": null, "throw": 9.0, "slump": 0.0}
		d.bare = kind == "end" and shot >= 1                 # the blocker comes off for the handshake, and stays off
	if a.fig.role == "ref":
		d.hands = [Vector3(0.21, 0.93, -0.28), Vector3(0.21, 0.93, 0.28)]
	d.merge(more, true)
	if more.has("watch"):                                    # a place in the arena to look at
		d.look = _from(s, more.watch)
	if more.has("reach"):                                    # and one to put a hand on
		d.high = _from(s, more.reach)
	a.visible = true
	a.replay(d, dt)


static func _from(s: Dictionary, at: Vector3) -> Vector3:
	var f := Vector2.from_angle(s.face)
	var rel := Vector2(at.x, at.z) - (s.pos as Vector2)
	return Vector3(rel.dot(f), at.y, rel.dot(Vector2(-f.y, f.x)))


## Already standing there when a shot starts. Walking over from the last one took them right through the handshake (playtest, R35).
func _put_refs(at: Array, face: float) -> void:
	for k in 2:
		_stand(main.officials.people[k], at[k], face)


func _refs(at: Array, face: float, dt: float, watch: Vector3) -> void:
	for k in 2:
		var a: Actor = main.officials.people[k]
		if not _spot.has(a):
			_stand(a, at[k], face)
		_go(a, at[k], face, 3.0, dt, {"watch": watch})


# ---------------------------------------------------------------- before the game
func _row(k: int, n: int) -> Vector2:                        # where they line up: goalie at the near end
	return Vector2(_own[k] * 4.4, (n - 2.5) * 1.35 * _own[k])


func _inward(k: int) -> float:
	return 0.0 if _own[k] < 0.0 else PI


func _set_arena() -> void:
	card.show_match()
	for k in 2:
		for n in 6:
			_stand(_team[k][n], Vector2(_own[k] * (3.2 + n * 1.25), 11.55 - (n % 2) * 0.5), -PI * 0.5)


func _arena(dt: float, k: float) -> void:
	for side in 2:
		for n in 6:
			var a: Actor = _team[side][n]
			var late := 0.22 * (5 - n) + 0.12 * side
			_go(a, _row(side, n) if t > late else _spot[a].pos, _inward(side) if t > late else -PI * 0.5, num.run, dt)
	_refs([Vector2(-0.8, -2.6), Vector2(0.8, -2.6)], PI * 0.5, dt, Vector3(0, 1.4, 4))
	var e := smoothstep(0.0, 1.0, k)
	_cam(Vector3(lerpf(-11.0, -3.0, e), lerpf(7.2, 3.6, e), lerpf(-11.2, -9.8, e)), Vector3(lerpf(1.5, 0.0, e), 1.1, lerpf(3.5, 1.0, e)), lerpf(52.0, 44.0, e))


func _set_home() -> void: _set_line(0)
func _set_away() -> void: _set_line(1)
func _home(dt: float, k: float) -> void: _line(0, dt, k)
func _away(dt: float, k: float) -> void: _line(1, dt, k)


func _set_line(k: int) -> void:
	card.show_team(k)
	main.sounds.cheer(0.8 if k == 0 else 0.4)
	main.sounds.stands("clap", 0.7)
	main.sounds.play("rap", 0.3)
	main.benches.cheer(k, 2.0)
	for side in 2:
		for n in 6:
			_stand(_team[side][n], _row(side, n), _inward(side))


## Along the faces, close. Everyone's a little different: one hops to keep warm, one's eyes are on the camera.
func _line(side: int, dt: float, k: float) -> void:
	var z: float = lerpf(-2.9, 2.6, smoothstep(-0.1, 1.1, k)) * -_own[side]
	var eye := Vector3(_own[side] * 0.75, 1.62, z - _own[side] * 1.0)
	for team in 2:
		for n in 6:
			var a: Actor = _team[team][n]
			var bounce := absf(sin(all_t * 5.2 + n)) * 0.07 if (n + team) % 3 == 1 else 0.0
			var watch := eye if (n + team) % 2 == 0 else Vector3(-_own[team] * 6.0, 1.5, sin(all_t * 0.7 + n * 2.0) * 3.0)
			_go(a, _row(team, n), _inward(team), 2.0, dt, {"hop": bounce, "watch": watch})
	_refs([Vector2(-0.8, -4.6), Vector2(0.8, -4.6)], PI * 0.5, dt, Vector3(0, 1.4, 4))
	_cam(eye, Vector3(_own[side] * 4.4, 1.12, z + _own[side] * 0.2), 43.0)


func _set_dot() -> void:
	card.clear()
	main.officials.snap(main.sim, main.flip)


## The real face-off, seen from low down beside it, and then back to where the game is played from.
func _dot(dt: float, k: float) -> void:
	var bp: Vector3 = main.sim.bpos
	for p: Runner in main.sim.runners:
		main.actors[p.idx].show_runner(main.sim, p, bp, 1.0, dt)
	for n in main.keepers.size():
		main.keepers[n].show_goalie(main.sim.goalies[n], bp, 1.0, dt)
	main.officials.update(main.sim, bp, main.flip, dt)
	main._show_ball(main.officials.held_ball(main.sim, bp, dt))
	main._camera(1.0, true)
	var home: Transform3D = main.cam.global_transform
	var fov: float = main.cam.fov
	var a := lerpf(0.75, 0.35, k) * PI
	var spot := Vector3(main.sim.m.spot.x, 0, main.sim.m.spot.y)
	_cam(spot + Vector3(cos(a) * 3.3 * main.flip, 1.05, sin(a) * 3.3 * main.flip), spot + Vector3(0, 0.85, 0), 42.0)
	var e := smoothstep(0.60, 1.0, k)
	main.cam.global_transform = main.cam.global_transform.interpolate_with(home, e)
	main.cam.fov = lerpf(main.cam.fov, fov, e)
	main.focus(main.cam.position.distance_to(spot), 1.0 - e)


# ---------------------------------------------------------------- after it
var _mid := Vector2.ZERO

func _set_party() -> void:
	card.show_score()
	main.sounds.cheer(1.0)
	_mid = Vector2(_own[_won] * 15.0, 0.0)
	_put_refs(REFS_SIDE, PI * 0.5)
	main.benches.cheer(_won, 12.0)
	for n in 6:
		var a: Actor = _team[_won][n]
		var way := Vector2.from_angle(TAU * n / 5.0 + 0.5)
		_stand(a, _mid + (way * (4.2 + n * 0.9) if n < 5 else Vector2(_own[_won] * 2.6, 0)), way.angle() + PI)
		a.start_party(["arms", "jump", "arms", "arms", "jump", "arms"][n])
		_stand(_team[1 - _won][n], Vector2(-_own[_won] * (3.0 + n * 1.7), (n * 5 % 6 - 2.5) * 2.4), _inward(_won) + n)


func _party(dt: float, k: float) -> void:
	for n in 6:
		var a: Actor = _team[_won][n]
		var way := Vector2.from_angle(TAU * n / 5.0 + 0.5)
		var to := _mid + way * 1.12 if n < 5 else _mid
		var face := way.angle() + PI if n < 5 else _inward(_won)
		var left: float = (to - (_spot[a].pos as Vector2)).length()
		_go(a, to, face, 5.4, dt, {"cheer": 1.0, "party": a.party, "party_t": t, "hop": absf(sin(t * 6.2 + n * 1.3)) * 0.20 * (1.0 - smoothstep(0.3, 1.2, left)), "watch": Vector3(_mid.x, 1.75, _mid.y) if n < 5 else Vector3(_mid.x + way.x * 3.0, 1.7, way.y * 3.0)})
	_losers(dt)
	_refs(REFS_SIDE, PI * 0.5, dt, Vector3(0, 1.4, 0))
	var turn := lerpf(-0.55, 0.45, k)
	var out := lerpf(6.6, 4.4, smoothstep(0.0, 0.8, k))
	_cam(Vector3(_mid.x - _own[_won] * cos(turn) * out, 1.55, sin(turn) * out), Vector3(_mid.x, 1.12, 0), 46.0)


func _losers(dt: float) -> void:
	if _won < 0:
		return
	for n in 6:
		var a: Actor = _team[1 - _won][n]
		_go(a, _spot[a].pos, _spot[a].face, 1.0, dt, {"glum": true, "look": Vector3(1.2, 0.0, 0.2)})


const APART := 1.45                      # between people in a line
const REFS_HANDS := [Vector2(-1.1, 2.9), Vector2(1.1, 2.9)]      # behind the two lines
const REFS_SIDE := [Vector2(-1.5, -9.8), Vector2(1.5, -9.8)]     # out of the way by the boards
func _set_hands() -> void:
	card.show_score()
	for k in 2:
		for n in 6:                          # goalies lead
			var way: float = -_own[k]
			_stand(_team[k][(n + 5) % 6], Vector2(-way * (0.5 + n * APART), way * 0.40), _inward(k))
	_put_refs(REFS_HANDS, -PI * 0.5)


## Two lines walk past each other, left hands out.
func _hands(dt: float, k: float) -> void:
	for side in 2:
		var way: float = -_own[side]
		for n in 6:
			var a: Actor = _team[side][(n + 5) % 6]
			var s: Dictionary = _spot[a]
			s.vel = Vector2(way * float(num.walk), 0.0)
			s.pos += s.vel * dt
			s.face = _inward(side)
			var near: Dictionary = {}
			var best := 9.0
			for o: Actor in _team[1 - side]:               # whoever's coming up next
				var ahead: float = ((_spot[o].pos as Vector2).x - (s.pos as Vector2).x) * way
				if ahead > -0.25 and ahead < best:
					best = ahead
					near = _spot[o]
			var more := {"glum": side != _won and _won >= 0, "cheer": 0.0}
			if not near.is_empty():
				var mid: Vector2 = ((s.pos as Vector2) + near.pos) * 0.5
				more.watch = Vector3(near.pos.x, 1.62, near.pos.y)
				if best < 2.0:
					more.reach = Vector3((s.pos as Vector2).x + way * clampf(best * 0.5, 0.18, 0.46), 1.14 + 0.03 * sin(all_t * 9.0 + n), mid.y)
			_show(a, s, dt, more)
			if side == 0 and best < 0.12 and best > -0.05:
				main.sounds.play("pat", 0.25, 240)
	_refs(REFS_HANDS, -PI * 0.5, dt, Vector3(0, 1.4, 0))
	var e := smoothstep(0.0, 1.0, k)              # from the end of the lines, over the shoulders, so both rows and their hands show
	_cam(Vector3(lerpf(-4.6, -3.1, e), lerpf(2.25, 1.95, e), lerpf(-1.9, -1.25, e)), Vector3(lerpf(0.0, 0.6, e), 0.80, 0.05), 40.0)


func _set_hero() -> void:
	card.show_winner(_won, final)
	main.sounds.cheer(1.0)
	_mid = Vector2(_own[_won] * 9.0, 0.0)
	_put_refs(REFS_SIDE, PI * 0.5)
	var lead := _captain()
	for n in 6:
		var a: Actor = _team[_won][n]
		_stand(a, _mid + _pile(n) * Vector2(_own[_won], 1.0), _inward(_won))
		a.start_party(["arms", "jump", "arms", "arms", "jump", "arms"][n])
	for n in 6:
		_stand(_team[1 - _won][n], Vector2(-_own[_won] * (12.0 + n), (n - 2.5) * 2.0), _inward(1 - _won))
	if final:
		_cup = _make_cup()
		add_child(_cup)
		(_team[_won][lead] as Actor).calm()


## Whoever wears the C goes in front. If they're on the bench they come out for it.
func _captain() -> int:
	var row: Array = _team[_won]
	for n in 5:
		if (row[n] as Actor).fig.letter == "C":
			var them: Actor = row[n]
			row.remove_at(n)
			row.push_front(them)
			return 0
	var f: Figure = (row[0] as Actor).fig
	f.wear(main.sim.m.teams[_won], main.sim.m.teams[_won].players[0], [f.shirt, f.trim])
	return 0


func _pile(n: int) -> Vector2:                               # x: how far back, y: to the side
	return [Vector2(0, 0), Vector2(0.45, -1.15), Vector2(0.45, 1.15), Vector2(1.35, -0.75), Vector2(1.35, 0.75), Vector2(0.9, 2.15)][n]


func _hero(dt: float, k: float) -> void:
	for n in 6:
		var a: Actor = _team[_won][n]
		var more := {"cheer": 1.0, "party": a.party, "party_t": t, "hop": absf(sin(t * 5.6 + n * 1.3)) * 0.13, "watch": Vector3(_mid.x - _own[_won] * 6.0, 2.2, sin(t + n) * 3.0)}
		if final and n == 0:
			var up := 1.98 + 0.07 * sin(t * 5.0)
			more.merge({"cheer": 0.0, "party": "", "hop": 0.0, "joy": 1.0, "hands": [Vector3(0.14, up, -0.13), Vector3(0.14, up, 0.13)]}, true)
		_go(a, _mid + _pile(n) * Vector2(_own[_won], 1.0), _inward(_won), 2.0, dt, more)
		if final and n == 0:
			var l := a.fig.palm("l")
			var r := a.fig.palm("r")
			_cup.position = (l + r) * 0.5 + Vector3(0, 0.05, 0)
			_cup.rotation.y = -float(_spot[a].face)
	_losers(dt)
	_refs(REFS_SIDE, PI * 0.5, dt, Vector3(0, 1.4, 0))
	var out := lerpf(6.4, 4.7, smoothstep(0.0, 1.0, k))
	var turn := lerpf(0.42, -0.12, smoothstep(0.0, 1.0, k))
	_cam(Vector3(_mid.x - _own[_won] * cos(turn) * out, 1.35, sin(turn) * out), Vector3(_mid.x, 1.28, 0.15), 44.0)


# ---------------------------------------------------------------- a penalty, or somebody hurt
## Everybody who isn't in the shot, out of the way in two loose groups, watching.
func _aside(at: Vector2, but: Array) -> void:
	for k: int in main.sim.goalies.size():                 # goalies stay in their nets (playtest, R42)
		var g: Goalie = main.sim.goalies[k]
		if g.off == Goalie.IN:
			_stand(main.keepers[k], Vector2((Rink.GOAL_X - 0.9) * g.side, 0.0), PI if g.side > 0.0 else 0.0)
		else:
			_spot.erase(main.keepers[k])
			main.keepers[k].visible = false
	for side in 2:
		var n := 0
		for a: Actor in _team[side]:
			if not a in but and not a.fig.is_goalie:
				var x := at.x + (4.4 + (n % 3) * 1.7) * (-1.0 if side == 0 else 1.0)
				var spot := Vector2(clampf(x, -26.0, 26.0), clampf(at.y - 2.2 + (n / 3) * 2.0 + (n % 2) * 0.7, -10.5, 9.5))
				_stand(a, spot, (at - spot).angle())
				n += 1


func _watch(but: Array, at: Vector3, dt: float) -> void:
	for side in 2:
		for a: Actor in _team[side]:
			if not a in but and _spot.has(a):
				_go(a, _spot[a].pos, _spot[a].face, 1.0, dt, {"watch": at})


var _hurt: Actor
var _help: Array[Actor] = []
var _way := Vector2(0, 1)

## Off with an arm over each of two teammates, slowly.
func _set_helped() -> void:
	var p: Runner = main.sim.runners[int(info.hurt)]
	_hurt = main.actors[p.idx]
	card.show_call(p.team, main.text.hurt, main.text.scenes.helped, _who(p))
	var mates: Array = main.sim.runners.filter(func(q: Runner) -> bool: return q.team == p.team and q != p and q.job < 5 and not q.out)
	mates.sort_custom(func(x: Runner, y: Runner) -> bool: return x.pos.distance_squared_to(p.pos) < y.pos.distance_squared_to(p.pos))
	_help.clear()
	for q: Runner in mates.slice(0, 2):
		_help.append(main.actors[q.idx])
	var door := Match.door(p.team) - Vector2(0, 0.7)
	var far: float = float(num.limp) * float(shots[shot][1]) + 0.4
	_way = door - p.pos
	_way = Vector2(clampf(_way.x, -absf(_way.y) - 1.0, absf(_way.y) + 1.0), maxf(_way.y, 1.0)).normalized()
	var from := door - _way * far
	_stand(_hurt, from, _way.angle())
	for n in _help.size():
		_stand(_help[n], from, _way.angle())
	_aside(from, [_hurt] + _help)
	main.sounds.stands("clap", 0.8)
	main.sounds.play("rap", 0.25)


func _helped(dt: float, k: float) -> void:
	var s: Dictionary = _spot[_hurt]
	var pace: float = float(num.limp) * (0.75 + 0.45 * absf(sin(t * 3.0)))        # a step, then a drag
	s.vel = _way * pace
	s.pos += s.vel * dt
	s.face = _way.angle()
	var across := Vector2(-_way.y, _way.x)
	var sag := 0.05 * absf(sin(t * 3.0))
	_show(_hurt, s, dt, {"glum": true, "bend": 0.30 + sag, "look": Vector3(1.0, 0.1, 0.12 * sin(t * 0.9)), "hands": [Vector3(0.17, 1.20, -0.60), Vector3(0.17, 1.20, 0.60)]})
	for n in _help.size():
		var side := -1.0 if n == 0 else 1.0                                      # one on the left, one on the right
		var h: Dictionary = _spot[_help[n]]
		h.pos = (s.pos as Vector2) + across * side * 0.54 - _way * 0.03
		h.vel = s.vel
		h.face = _way.angle()
		var near := Vector3(-0.06, 1.02, -side * 0.40)                           # round their back
		var other := Vector3(0.27, 1.10, -side * 0.06)                           # and holding on to the arm over the shoulder
		_show(_help[n], h, dt, {"bend": 0.12, "look": Vector3(1.6, 1.0, -side * 0.7 * maxf(sin(t * 1.1 + n), 0.0)), "hands": [other, near] if side < 0.0 else [near, other]})
	var at: Vector2 = s.pos
	_watch([_hurt] + _help, Vector3(at.x, 1.2, at.y), dt)
	_refs([at - _way * 3.4 + across * 1.6, at - _way * 4.4 - across * 1.8], _way.angle(), dt, Vector3(at.x, 1.2, at.y))
	var e := smoothstep(0.0, 1.0, k)
	var turn := lerpf(0.62, 0.95, e)
	var eye := at + _way.rotated(turn * (-1.0 if at.x > 0.0 else 1.0)) * lerpf(4.3, 3.7, e)
	_cam(Vector3(eye.x, 1.55, minf(eye.y, 12.0)), Vector3(at.x, 0.82, at.y), 43.0)


func _who(p: Runner) -> String:
	var them: Dictionary = main.sim.m.teams[p.team].players[p.who]
	return "#%d %s" % [int(them.number), them.name]


var _bad: Actor
var _ref: Actor

## The referee shows what it was for, with whoever did it standing beside them.
func _set_signal() -> void:
	var p: Runner = main.sim.runners[int(info.who)]
	_bad = main.actors[p.idx]
	_ref = main.officials.people[main.officials._caller]
	card.show_call(p.team, main.text[info.kind], main.hud.penalty_words(main.sim.m, info.kind, p.team, info.shot), _who(p))
	_mid = Vector2(clampf(p.pos.x, -14.0, 14.0), -2.0)
	_spot.erase(_ref)
	_stand(_ref, _mid, PI * 0.5)
	_stand(_bad, _mid + Vector2(-1.25, -0.75), 0.35)
	_aside(_mid + Vector2(0, -2.5), [_bad])
	main.sounds.play("whistle", 0.5)
	main.sounds.stands("groan" if p.team == 0 else "clap", 0.5)


func _signal(dt: float, k: float) -> void:
	var hands := [Vector3(0.02, 2.12, -0.24), Vector3(0.19, 1.50, 0.04)]          # an arm up first, then the sign
	if t > 0.7:
		hands = Officials.sign_for(info.kind, t)
	_go(_ref, _mid, PI * 0.5, 1.0, dt, {"hands": hands, "watch": Vector3(_mid.x + 0.6, 1.5, 6.0), "bend": 0.30 if t > 0.7 and info.kind == "tripping" else 0.06})
	_go(_bad, _spot[_bad].pos, 0.35, 1.0, dt, {"glum": true, "watch": Vector3(_mid.x + sin(t * 1.3) * 1.5, 1.2, _mid.y + 1.0)})
	var other: Actor = main.officials.people[1 - main.officials._caller]
	if not _spot.has(other):
		_stand(other, _mid + Vector2(6.0, -4.5), 2.2)
	_go(other, _mid + Vector2(6.0, -4.5), 2.2, 2.0, dt, {"watch": Vector3(_mid.x, 1.3, _mid.y)})
	_watch([_bad], Vector3(_mid.x, 1.3, _mid.y), dt)
	var e := smoothstep(0.0, 1.0, k)
	_cam(Vector3(_mid.x + lerpf(1.1, 0.55, e), 1.5, _mid.y + lerpf(4.4, 3.7, e)), Vector3(_mid.x - 0.25, 0.92, _mid.y), 44.0)


## Then the long walk across to the box, and in through the door.
func _set_to_box() -> void:
	var p: Runner = main.sim.runners[int(info.who)]
	_mid = Rink.box_door(p.team)
	_inside = false
	var from := Vector2(_mid.x + signf(_mid.x) * 1.8, _mid.y + float(num.walk_off) * float(num.mood_walk[_mood]) * float(shots[shot][1]) * 0.60)
	_stand(_bad, from, (_mid - from).angle())
	_aside(Vector2(_mid.x, 2.5), [_bad])
	_stand(_ref, from + Vector2(-signf(_mid.x) * 1.7, 0.9), -PI * 0.5)
	_stand(main.officials.people[1 - main.officials._caller], Vector2(signf(_mid.x) * -7.0, 3.5), -PI * 0.5)      # the other one well out of the picture

var _inside := false
var _mood := "calm"                      # how they take it: Match.MOODS

## What the free hand, the head and the face do on the way. at = seconds into the walk.
func _takes_it(at: float, s: Dictionary) -> Dictionary:
	var them := Vector2(_mid.x * 0.2, 2.0)                                        # the other team, watching
	match _mood:
		"mad", "smack":                                                           # head shaking, and every other second a look back at the ref with an arm thrown up
			var beat := fposmod(at - 0.35, 1.7)
			var up := smoothstep(0.0, 0.16, beat) * (1.0 - smoothstep(0.62, 0.95, beat))
			var ref: Vector2 = _spot[_ref].pos
			var back := _from(s, Vector3(ref.x, 1.6, ref.y))
			var more := {"slack": true, "strain": 0.55 + 0.45 * up, "look": Vector3(1.3, -0.1, 0.55 * sin(at * 9.0)).lerp(back.normalized() * 2.0, up)}
			if up > 0.05:
				more.high = Vector3(0.10, 1.02, -0.36).lerp(Vector3(0.34, 1.62 + 0.05 * sin(at * 16.0), -0.44), up)
			return more
		"chirp":                                                                  # turned to them all the way: the hand goes yap, yap, yap, then waves
			var more := {"slack": true, "joy": 0.55 + 0.45 * absf(sin(at * 4.0)), "watch": Vector3(them.x, 1.5, them.y)}
			var up := smoothstep(0.15, 0.5, at)
			var yap := absf(sin(at * 9.0))
			more.high = Vector3(0.10, 0.95, -0.36).lerp(Vector3(0.22, 1.42 + 0.07 * yap, -0.50) if at < 1.7 else Vector3(0.12, 1.78, -0.42 + 0.16 * sin(at * 11.0)), up)
			return more
	return {"glum": true, "slack": true, "look": Vector3(1.3, 0.2, 0.3 * sin(at * 1.4))}


func _to_box(dt: float, k: float) -> void:
	var at: Vector2 = _spot[_bad].pos
	_inside = _inside or at.distance_to(_mid) < 0.45
	if at.distance_to(_mid) < 1.9:
		main.arena.gates[int(_mid.x > 0.0)].hold()
	var more := _takes_it(t, _spot[_bad])
	if _inside:
		more.merge({"gate": true, "floor": Benches.step_up(at.y)})
	_go(_bad, Vector2(_mid.x, Benches.LANE - 0.3) if _inside else Vector2(_mid.x, at.y - 1.1), -PI * 0.5, float(num.walk_off) * float(num.mood_walk[_mood]), dt, more)
	var point := Vector3(0.58, 1.34, 0.16)                                        # that way
	_go(_ref, _spot[_ref].pos, (_mid - (_spot[_ref].pos as Vector2)).angle(), 1.0, dt, {"hands": [Vector3(0.21, 0.93, -0.28), point if t < 1.6 else Vector3(0.21, 0.93, 0.28)], "watch": Vector3(at.x, 1.3, at.y)})
	_watch([_bad], Vector3(at.x, 1.2, at.y), dt)
	var out := signf(_mid.x)
	var e := smoothstep(0.0, 1.0, k)
	_cam(Vector3(_mid.x - out * lerpf(4.6, 3.6, e), lerpf(2.3, 2.0, e), lerpf(-5.0, -6.6, e)), Vector3(lerpf(at.x, _mid.x, 0.4), 1.05, minf(at.y, -7.0) - 0.6), 46.0)


const BANGS := [1.70, 2.55]              # when the broom meets the boards
var _banged := 0

## Up to the boards beside the door, two good whacks with the broom, and the ref's arm goes up again.
func _set_smack() -> void:
	shots = shots.duplicate(true)
	_banged = 0
	_set_to_box()
	_spot[_bad].pos = Vector2(_mid.x + signf(_mid.x) * 2.6, _mid.y + 3.6)


func _smack(dt: float, k: float) -> void:
	var s: Dictionary = _spot[_bad]
	var stand := Vector2(_mid.x + signf(_mid.x) * 1.35, _mid.y + 1.28)
	var p: Runner = main.sim.runners[int(info.who)]
	if t < 1.15:
		_go(_bad, stand, -PI * 0.5, float(num.walk_off) * 1.7, dt, _takes_it(t, s))
	elif t < 3.15:
		var more := {"strain": 1.0, "look": Vector3(1.2, 0.5, 0.0)}
		for n in 2:
			var at := t - float(BANGS[n])
			if at < -0.09 and at > -0.60:
				more.windup = at + 0.60
			elif at >= -0.09 and at < 0.30:
				more.merge({"swing": "full", "age": at + 0.09, "delay": 0.09})
		_go(_bad, stand, -PI * 0.5, 1.0, dt, more)
		if _banged < 2 and t >= float(BANGS[_banged]):
			_banged += 1
			main.sounds.play("board", 1.0)
			main.sounds.play("crack", 0.35)
			if _banged == 2:
				main.sounds.play("whistle", 0.6)
				main.sounds.stands("ooh", 0.9)
				main.announcer.smacks(p.idx)
				card.show_call(p.team, main.text.scenes.smack, (main.text.scenes.smack_line as String).format({"n": int(main.sim.m.r.smack_minutes)}), _who(p))
	else:
		var at: Vector2 = s.pos
		_inside = _inside or at.distance_to(_mid + Vector2(0, 0.25)) < 0.45
		main.arena.gates[int(_mid.x > 0.0)].hold()
		var more := _takes_it(t, s)
		if _inside:
			more.merge({"gate": true, "floor": Benches.step_up(at.y)})
		_go(_bad, Vector2(_mid.x, Benches.LANE - 0.3) if _inside else _mid + Vector2(0, 0.25), -PI * 0.5, float(num.walk_off) * 1.25, dt, more)
	var at: Vector2 = s.pos
	var up := smoothstep(float(BANGS[1]) + 0.15, float(BANGS[1]) + 0.45, t)      # an arm straight up: another one
	_go(_ref, _spot[_ref].pos, (_mid - (_spot[_ref].pos as Vector2)).angle(), 1.0, dt, {"hands": [Vector3(0.21, 0.93, -0.28), Vector3(0.21, 0.93, 0.28).lerp(Vector3(0.02, 2.12, 0.24), up)], "watch": Vector3(at.x, 1.3, at.y)})
	_watch([_bad], Vector3(at.x, 1.2, at.y), dt)
	var out := signf(_mid.x)
	var e := smoothstep(0.0, 1.0, k)
	_cam(Vector3(_mid.x - out * lerpf(3.4, 2.9, e), lerpf(1.9, 1.75, e), lerpf(-7.4, -8.0, e)), Vector3(_mid.x + out * lerpf(1.0, 0.4, e), 0.95, _mid.y + 0.8), 48.0)


## Thrown out: off by themselves through the gate by the bench, and not coming back.
func _set_off() -> void:
	var p: Runner = main.sim.runners[int(info.who)]
	var door := Match.door(p.team) - Vector2(0, 0.6)
	_way = Vector2(signf(door.x) * -0.45, 1.0).normalized()
	_mid = door - _way * float(num.walk_off) * float(shots[shot][1])
	_stand(_bad, _mid, _way.angle())
	_aside(_mid + Vector2(0, 1.0), [_bad])
	_stand(_ref, _mid + Vector2(-signf(door.x) * -1.9, 0.6), PI * 0.5)
	_stand(main.officials.people[1 - main.officials._caller], Vector2(signf(door.x) * -9.0, -3.5), PI * 0.5)


func _off(dt: float, k: float) -> void:
	var p: Runner = main.sim.runners[int(info.who)]
	var door := Match.door(p.team) - Vector2(0, 0.6)
	_go(_bad, door + _way * 0.8, _way.angle(), float(num.walk_off), dt, {"glum": true, "slack": true, "look": Vector3(1.3, 0.2, 0.3 * sin(t * 1.4))})
	var at: Vector2 = _spot[_bad].pos
	var point := Vector3(0.58, 1.34, 0.16)
	_go(_ref, _spot[_ref].pos, (door - (_spot[_ref].pos as Vector2)).angle(), 1.0, dt, {"hands": [Vector3(0.21, 0.93, -0.28), point if t < 2.0 else Vector3(0.21, 0.93, 0.28)], "watch": Vector3(at.x, 1.3, at.y)})
	_watch([_bad], Vector3(at.x, 1.2, at.y), dt)
	var out := signf(door.x)
	var e := smoothstep(0.0, 1.0, k)
	_cam(Vector3(door.x - out * lerpf(4.6, 3.6, e), lerpf(2.3, 2.0, e), lerpf(3.2, 5.6, e)), Vector3(lerpf(at.x, door.x, 0.4), 1.05, at.y + 0.6), 46.0)


## And there they sit.
func _set_sit() -> void:
	var p: Runner = main.sim.runners[int(info.who)]
	_bad.visible = false
	_seat = main.benches.box_seat(main.benches.free_seat(p.team), p.team)
	main.benches.go_in(main.sim, p.idx, _spot[_bad].pos, _spot[_bad].vel)

var _seat := Vector2.ZERO


func _sit(dt: float, k: float) -> void:
	var seat := _seat
	_go(_ref, _spot[_ref].pos, PI * 0.5, 1.0, dt)
	_watch([_bad], Vector3(seat.x, 1.2, seat.y), dt)
	var e := smoothstep(0.0, 1.0, k)
	_cam(Vector3(seat.x - signf(seat.x) * lerpf(1.7, 1.2, e), 1.95, lerpf(-10.6, -11.3, e)), Vector3(seat.x, 0.98, seat.y), 42.0)


## A silver cup with two handles on a dark base. Its hands go where the handles are.
static func _make_cup() -> Node3D:
	var n := Node3D.new()
	var steel := Color(0.60, 0.62, 0.66)
	var wood := Color(0.10, 0.05, 0.03)
	var base := Shapes.add(n, Shapes.loft([[0.0, 0.0, 0.0, wood], [0.0, 0.105, 0.105, wood], [0.07, 0.100, 0.100, wood], [0.075, 0.088, 0.088, wood], [0.075, 0.0, 0.0, wood]], 28), Shapes.painted(0.4))
	base.position.y = -0.10
	var silver := Shapes.painted(0.17)
	silver.metallic = 1.0
	silver.metallic_specular = 0.7
	var cup := Shapes.add(n, Shapes.loft([[0.075, 0.082, 0.082, steel], [0.095, 0.070, 0.070, steel], [0.12, 0.030, 0.030, steel], [0.17, 0.022, 0.022, steel], [0.19, 0.036, 0.036, steel], [0.21, 0.026, 0.026, steel],
		[0.24, 0.060, 0.060, steel], [0.29, 0.098, 0.098, steel], [0.36, 0.122, 0.122, steel], [0.46, 0.130, 0.130, steel], [0.475, 0.140, 0.140, steel], [0.482, 0.134, 0.134, steel], [0.46, 0.122, 0.122, steel.darkened(0.5)], [0.30, 0.085, 0.085, steel.darkened(0.6)]], 32), silver)
	cup.position.y = -0.10
	var ears := []
	for s: float in [-1.0, 1.0]:
		var was := Vector3(0, 0.43, 0.125 * s)
		for k in 7:
			var a := PI * (k + 1) / 7.0
			var now := Vector3(0, 0.355 + 0.075 * cos(a), (0.120 + 0.075 * sin(a)) * s)
			ears.append([was, now])
			was = now
	var handles := Shapes.add(n, Shapes.bars(ears, 0.011), silver)
	handles.position.y = -0.10
	return n
