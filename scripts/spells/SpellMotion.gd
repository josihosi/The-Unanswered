extends RefCounted
const Arena := preload("res://scripts/spells/Battlefield.gd")
const C := preload("res://scripts/spells/SpellContract.gd")

static func direction(delta: Vector2, fallback := Vector2.RIGHT) -> Vector2:
	return fallback if delta.is_zero_approx() else delta.normalized()

static func steer(current: Vector2, desired: Vector2, rate: int) -> Vector2:
	if rate == 0: return desired
	var step := deg_to_rad(float(rate) / C.HZ)
	return current.rotated(clampf(current.angle_to(desired), -step, step))

static func curve(at: Vector2, initial: float, motion: Dictionary, age: float, variant := "") -> Vector2:
	var angle := initial + deg_to_rad(motion.angular) * age / C.HZ
	var radius: float = motion.radius + motion.get("growth", 0) * age / C.HZ
	# Quantize the phase once per sample. No integrated velocity drift.
	var unit := Vector2.from_angle(roundf(angle * 65536.0 / TAU) * TAU / 65536.0)
	if variant=="figure_eight": unit.y *= unit.x
	elif variant=="ellipse": unit.y *= 0.5
	return at + unit * radius

static func substeps(motion: Dictionary, life: int, variant := "") -> int:
	var radius: float = motion.radius + motion.get("growth", 0) * life / C.HZ
	# sin(t)cos(t) has second derivative bounded by two. sqrt(5)
	# bounds acceleration of the two-dimensional parameterization.
	if variant=="figure_eight": radius *= 2.25
	for count in range(1, 5):
		if radius * (1.0 - cos(deg_to_rad(absf(motion.angular) / (2.0 * count * C.HZ)))) <= 0.5:
			return count
	return 4

static func pose(center: Vector2, base: float, motion: String, c: Dictionary, t: float) -> Vector2:
	var angle := base - deg_to_rad(c.angle) * 0.5
	if motion == "thrust":
		return center + Vector2.from_angle(base) * c.reach * t
	var span := TAU if motion == "spin" else deg_to_rad(c.angle)
	return center + Vector2.from_angle(angle + span * t) * c.reach

# The same phase that determines the drawn tip determines the swept collider.
# For rotation, test circle vs start/end rays and the sector between them.
static func melee(world: Arena, old: Vector2, center: Vector2, body: Dictionary,
		c: Dictionary, motion: String, first: float, last: float) -> Array:
	var result := []
	var angle0: float = body.base - deg_to_rad(c.angle) * 0.5
	var span := TAU if motion == "spin" else deg_to_rad(c.angle)
	var sign := -1.0 if body.get("reverse",false) else 1.0
	var start: float = angle0 + span * (first if sign>0 else 1.0-first)
	var arc := span * (last - first)
	var tip := pose(center, body.base, motion, c, last)
	for id in world.foes:
		world.considered += 1
		var f: Dictionary = world.foes[id]
		if f.held: continue
		var t := INF
		if motion == "thrust":
			t = Arena.Grid.impact(body.pos - f.previous, tip - f.pos, f.radius + 3.0)
			if t == INF and Geometry2D.get_closest_point_to_segment(f.pos, center, tip).distance_to(f.pos) <= f.radius + 3:
				t = 1.0
		else:
			var to: Vector2 = f.pos - old
			var distance := to.length()
			var radius: float = f.radius + 3.0
			if distance <= radius:
				t = 0.0
			elif distance <= c.reach + radius + old.distance_to(center):
				var extra := asin(minf(1.0, radius / distance))
				var angle := fposmod(sign*(to.angle() - start), TAU)
				if angle > TAU - extra: angle -= TAU
				var sample := clampf((angle - extra) / arc, 0.0, 1.0)
				var pivot := old.lerp(center, sample)
				var end: Vector2 = pivot + Vector2.from_angle(start + sign * arc * sample) * c.reach
				if Geometry2D.get_closest_point_to_segment(f.pos, pivot, end).distance_to(f.pos) <= radius + 0.01:
					t = sample
				elif angle <= arc + extra:
					# A finite ray may touch with its tip after the
					# infinite-ray tangent, especially near max reach.
					var closest := clampf(angle / arc, 0.0, 1.0)
					var axis := old.lerp(center, closest)
					var edge: Vector2 = axis + Vector2.from_angle(start + sign * arc * closest) * c.reach
					if Geometry2D.get_closest_point_to_segment(f.pos, axis, edge).distance_to(f.pos) <= radius:
						t = closest
		if t < INF: result.append({"t": t, "id": id})
	result.sort_custom(func(a, b): return a.t < b.t or a.t == b.t and a.id < b.id)
	return result

static func quantize(p: Vector2) -> Vector2:
	return p.snapped(Vector2.ONE / 256.0)

# Roots strictly within the interval. Tangencies do not change occupancy.
static func roots(a: float, b: float, c: float) -> Array:
	var result := []
	if absf(a) < 0.000001:
		if absf(b) > 0.000001 and -c / b > 0.0 and -c / b < 1.0: result.append(-c / b)
		return result
	var disc := b*b - 4*a*c
	if disc <= 0.000001: return result
	var amount := sqrt(disc)
	for t in [(-b-amount)/(2*a), (-b+amount)/(2*a)]:
		if t > 0 and t < 1: result.append(t)
	result.sort()
	return result

static func boundaries(p: Vector2, v: Vector2, r: float, dr: float) -> Array:
	return roots(v.length_squared()-dr*dr, 2.0*(p.dot(v)-r*dr), p.length_squared()-r*r)

static func intervals(old: Vector2, now: Vector2, radius0: float, radius1: float, width: float) -> Array:
	# Disk = negative width. For a band, include its outer and inner boundary.
	var v := now - old
	var d := radius1 - radius0
	var times := [0.0, 1.0]
	times.append_array(boundaries(old, v, radius0 + maxf(0, width), d))
	if width >= 0: times.append_array(boundaries(old, v, radius0-width, d))
	times.sort()
	var spans := []
	for i in range(1, times.size()):
		var a: float = times[i-1]
		var b: float = times[i]
		if b-a < 0.000001: continue
		var t := (a+b)*0.5
		var r := radius0 + t*d
		var dist := (old + v*t).length()
		if (dist <= r if width < 0 else absf(dist-r) <= width):
			if not spans.is_empty() and is_equal_approx(spans.back().y, a): spans.back().y = b
			else: spans.append(Vector2(a, b))
	return spans

static func _inside(axis: Vector2, offset: Vector2) -> bool:
	if axis.length_squared()<0.0001: return false
	var along := offset.dot(axis)/axis.length_squared()
	return along>0.0001 and along<0.9999

# An exact endpoint root at a physics tick needs a side from each
# adjacent step. Return the first crossing time and the side to hold
# only while the target is on the open interior of this same line.
static func cross_boundary(old_a: Vector2, a: Vector2, old_b: Vector2, b: Vector2,
		before: Vector2, now: Vector2, prior: int) -> Vector2:
	var axis := old_b-old_a
	var start := before-old_a
	var finish := now-a
	var da := b-a-axis
	var dp := finish-start
	var d0 := axis.cross(start)
	var d1 := (b-a).cross(finish)
	var k := da.cross(dp)
	var keep := 0
	var t := INF
	# Signed area along this step is (1-t)*d0 + t*d1 - k*t*(1-t).
	# At a known zero the remaining linear factor gives the side just
	# inside the step, even when a moving line crosses twice.
	if d1==0 and _inside(b-a,finish):
		keep = int(signf(d0-k))
		if not keep: keep = int(signf(d0))
		if not keep and prior and _inside(axis,start):
			# Collinear travel through an endpoint ends the approach.
			if Geometry2D.get_closest_point_to_segment(Vector2.ZERO,start,finish).length_squared()>0.0001 and \
					Geometry2D.get_closest_point_to_segment(Vector2.ZERO,before-old_b,now-b).length_squared()>0.0001:
				keep = prior
	if d0==0 and prior and _inside(axis,start):
		var leaving := int(signf(d1-k)) if d1!=k else int(signf(d1))
		if prior*leaving<0: return Vector2(0,keep)
	if k!=0 and (d0==0)!=(d1==0):
		var other := d0/k if d1==0 else 1.0-d1/k
		if other>0 and other<1 and _inside(axis+da*other,start+dp*other): t = other
	return Vector2(t,keep)

# Both endpoints can move in a tick. Solve the quadratic oriented-area
# equation, then reject extension, tip, tangent and zero-length contacts.
static func cross_time(old_a: Vector2, a: Vector2, old_b: Vector2, b: Vector2,
		before: Vector2, now: Vector2) -> float:
	var ab := old_b - old_a
	var ap := before - old_a
	var v := b - a - ab
	var u := now - a - ap
	for t in roots(v.cross(u), ab.cross(u) + v.cross(ap), ab.cross(ap)):
		var axis: Vector2 = ab + v * t
		var offset: Vector2 = ap + u * t
		if _inside(axis,offset): return t
	return INF

static func overlap(spans: Array, count: int) -> Vector2:
	var transitions := []
	for s in spans:
		transitions.append([s.a, 1, s.emitter])
		transitions.append([s.b, -1, s.emitter])
	transitions.sort_custom(func(x, y): return x[0] < y[0] or x[0] == y[0] and x[1] < y[1])
	var active := {}
	var start := -1.0
	for step in transitions:
		var id = step[2]
		active[id] = active.get(id, 0) + step[1]
		if active[id] <= 0: active.erase(id)
		if active.size() >= count and start < 0: start = step[0]
		if active.size() < count and start >= 0:
			if step[0] - start > 0.000001: return Vector2(start, step[0])
			start = -1
	return Vector2(-1, -1)
