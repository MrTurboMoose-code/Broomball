class_name Loose
extends Node3D
## Helmets and brooms that came off somebody: they fly, bounce, slide and lie there until the next face-off. Only for the picture.

const BROOM := 0.62                    # half of how long one is, from the middle of the handle to the end
var sound := Callable()                # what to call when one lands: how hard
var _all: Array[Dictionary] = []       # {n, fig, lid, v, spin, along, id}
var _next := 0
var _real = null                       # during a replay: where they really are


func has_lid(f: Figure) -> bool:
	return _all.any(func(o: Dictionary) -> bool: return o.lid and o.fig == f)


## The helmet off that head, or the broom out of those hands. v = how it flies (m/s), spin = how it turns.
func throw(f: Figure, lid: bool, v: Vector3, spin: Vector3) -> void:
	var n := f.loose_lid() if lid else f.dropped_broom()
	if n == null:
		return
	add_child(n)
	_next += 1
	_all.append({"n": n, "fig": f, "lid": lid, "v": v, "spin": spin, "along": n.get_meta("along", Vector3.ZERO), "id": _next})


func clear() -> void:
	for o in _all:
		o.n.queue_free()
		if o.lid and is_instance_valid(o.fig):
			o.fig.lid_on()
	_all.clear()
	_real = null


func step(dt: float) -> void:
	for o in _all:
		_move(o, dt)


func _move(o: Dictionary, dt: float) -> void:
	var n: Node3D = o.n
	var v: Vector3 = o.v
	var spin: Vector3 = o.spin
	v.y -= 9.8 * dt
	n.position += v * dt
	if spin.length() > 0.05:
		n.basis = Basis(spin.normalized(), spin.length() * dt) * n.basis
	var along := Vector3.ZERO if o.lid else (n.basis * (o.along as Vector3)).normalized()
	var low := 0.13 if o.lid else 0.05 + absf(along.y) * BROOM
	if n.position.y < low:
		n.position.y = low
		var hard := -v.y
		if hard > 0.8 and sound.is_valid():
			sound.call(clampf(hard * 0.25, 0.2, 0.9))
		v = Vector3(v.x * 0.72, hard * 0.42 if hard > 0.8 else 0.0, v.z * 0.72)
		spin *= 0.6
	if v.y == 0.0:                                      # sliding to a stop
		v = v.move_toward(Vector3.ZERO, dt * 1.5)
		spin = spin.move_toward(Vector3.ZERO, dt * 6.0)
	if not o.lid and n.position.y < low + 0.04 and absf(along.y) > 0.01:      # it doesn't stand on its end
		var flat := Vector3(along.x, 0, along.z).normalized() if absf(along.y) < 0.98 else Vector3.RIGHT
		n.basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(along, flat), clampf(dt * 9.0, 0.0, 1.0))) * n.basis
	var reach := 0.16 if o.lid else 0.10 + Vector2(along.x, along.z).length() * BROOM * 0.8
	var at := Vector2(n.position.x, n.position.z)
	var over := Rink.edge(at) + reach
	if over > 0.0 and n.position.y < 3.0:                  # off the boards
		var wall := Rink.edge_normal(at)
		n.position -= Vector3(wall.x, 0, wall.y) * over
		var into := v.x * wall.x + v.z * wall.y
		if into > 0.0:
			v -= Vector3(wall.x, 0, wall.y) * into * 1.4
	o.v = v
	o.spin = spin


## For the replay tape: [id, where] for each.
func where() -> Array:
	return _all.map(func(o: Dictionary) -> Array: return [o.id, (o.n as Node3D).transform])


## A replay is starting: remember where they really are. let_go puts them back there.
func hold() -> void:
	if _real == null:
		_real = where()


func let_go() -> void:
	if _real != null:
		put(_real, [], 0.0)
	_real = null


## In a replay: each where it was then. One that hadn't come off yet is still on them.
func put(one: Array, two: Array, a: float) -> void:
	for o in _all:
		var at := one.filter(func(x: Array) -> bool: return x[0] == o.id)
		var then := two.filter(func(x: Array) -> bool: return x[0] == o.id)
		o.n.visible = not at.is_empty()
		if o.lid and is_instance_valid(o.fig):          # another figure may have come for that player since
			o.fig.lid_shows(at.is_empty())
		if not at.is_empty():
			o.n.transform = (at[0][1] as Transform3D).interpolate_with(then[0][1], a) if not then.is_empty() else at[0][1]
