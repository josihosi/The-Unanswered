extends RefCounted
## Pixel art is independent of every gameplay radius and damage calculation.
## Frames store ink indices 1..4. Zero is transparent.
const Contract := preload("res://scripts/spells/SpellContract.gd")
const VERSION := "joint-9"
const Tiles := preload("res://scripts/spells/ShapeInk.gd")
const X := [1024, 946, 724, 392, 0, -392, -724, -946, -1024, -946, -724, -392, 0, 392, 724, 946]
const WAVE := [0, 1, 0, -1]
const PALETTES := {
	"prism": [Color("291f49"),Color("f95886"),Color("36d9ff"),Color("ffdb5f")],
	"linen": [Color("50333a"),Color("cf8047"),Color("f8d08d"),Color("fff8d8")],
	"copper": [Color("442c39"),Color("975041"),Color("dc8f58"),Color("ffe3a6")],
	"ice": [Color("31569f"), Color("48aad6"), Color("8bebff"), Color("f5ffff")],
	"amber": [Color("983248"), Color("f36b36"), Color("ffbc58"), Color("fff5be")],
	"violet": [Color("573783"), Color("9b72e9"), Color("eea2ff"), Color("fff2fa")],
	"jade": [Color("286557"), Color("47b68a"), Color("b0fb74"), Color("f7ffd1")],
	"rose": [Color("82315c"), Color("dd4c93"), Color("ff90c5"), Color("fff0f6")],
	"gold": [Color("835718"), Color("da991d"), Color("ffe358"), Color("ffffe6")],
	"ash": [Color("292538"), Color("8f849f"), Color("d9d6e2"), Color("fbf9ff")],
	"scarlet": [Color("711934"), Color("cc2931"), Color("ff6853"), Color("ffede0")],
}
static var _cache := {}


static func _rotate(v: Vector2, angle: int) -> Vector2:
	var a: int = X[posmod(angle, 16)]
	var b: int = X[posmod(angle - 4, 16)]
	return Vector2(v.x * a - v.y * b, v.x * b + v.y * a) / 1024.0

static func _socket(n: int, span: Vector2) -> Vector2:
	return span * Vector2(n % 3 - 1, floori(n / 3.0) - 1) * 0.5

static func _pose(p: Dictionary, track: String, frame: int, motion: String) -> Vector3i:
	var wave: int = WAVE[(frame + p.phase) % 4]
	var movement: int = p.travel * wave
	var angle: int = p.swing * wave
	if track == "action" and p.pose == "extend": return Vector3i(movement, 0, angle)
	if track == "impact" and p.role == "body": return Vector3i(-movement, 0, -angle)
	if track == "idle" and p.pose == "breathe": return Vector3i(0, -movement, angle)
	if track == "idle" and p.pose == "blink": return Vector3i(0, 0, 0)
	if track=="idle" and p.pose in ["sway","flap","rotate"] and p.role!="body":
		return Vector3i(0,0,clampi(angle,-1,1))
	if track == motion:
		match p.pose:
			"stride": return Vector3i(movement, -absi(movement), angle)
			"flap": return Vector3i(0, movement, angle)
			"sway": return Vector3i(0, -movement, -angle)
			"rotate": return Vector3i(0, 0, angle)
		if p.role == "body" and motion == "crawl": return Vector3i(0, 1, 0)
		if p.role == "body" and motion == "bank": return Vector3i(0, 0, angle)
	return Vector3i.ZERO

# Opt in on the root, which is included in the drawing fingerprint.
# Already equipped drawings use their original poses and inks verbatim.
# Action frames follow the committed event, independent of gait phase.
static func _perform(p: Dictionary, track: String, frame: int, motion: String) -> Vector3i:
	if p.pose=="perform":
		if track=="idle": return Vector3i(0,-p.travel*WAVE[frame],0)
		return _pose(p,track,frame,motion)
	if track=="idle" or track==motion: return _pose(p,track,frame,motion)
	var beat: int = [0,1,1,0][frame] if track=="action" else [0,-1,0,0][frame]
	if not beat: return Vector3i.ZERO
	var travel: int = p.travel*beat
	var swing: int = mini(1,p.swing)*beat
	match p.pose:
		"extend":
			# The socket may be above or behind the body. Move outward
			# along that joint instead of translating every pose right.
			var axis := Vector2(p.x,p.y).normalized()
			if axis==Vector2.ZERO or p.socket==5: axis = Vector2.RIGHT
			return Vector3i(roundi(axis.x*travel),roundi(axis.y*travel),0)
		"stride": return Vector3i(travel,-travel,swing)
		"flap": return Vector3i(0,-travel,-swing)
		"sway": return Vector3i(0,travel,swing)
		"rotate": return Vector3i(0,0,swing)
		"breathe":
			# Heads nod; a child face remains in its local coordinates.
			if p.role=="head": return Vector3i(travel,0,0)
			return Vector3i(0,clampi(travel,-1,1),0)
	return Vector3i.ZERO

static func _joint(p: Dictionary, parent: Dictionary, shift: Vector3i, mirrored: bool, id: int) -> Dictionary:
	var hand := -1 if mirrored else 1
	var attach := _socket(p.socket, parent.span) + Vector2(p.x + shift.x, p.y + shift.y)
	attach.x *= hand
	var angle: int = parent.angle + (p.turn + shift.z) * hand
	var span := Vector2(p.w, p.h)
	var pivot := _socket(p.pivot, span)
	pivot.x *= hand
	var center: Vector2 = parent.pos + _rotate(attach, parent.angle) - _rotate(pivot, angle)
	return {"id": id, "pos": center.snapped(Vector2.ONE * 0.5), "angle": angle,
		"span": span, "hand": hand, "part": p, "z": p.z}

static func _inside(shape: String, u: float, v: float, w: int, h: int) -> bool:
	if absf(u) >= 1.0 or absf(v) >= 1.0: return false
	var r := u*u + v*v
	match shape:
		"wave":
			# Keep one continuous S stroke at half-pixel offsets. Its ends
			# are steeper than the middle, so sample a wider vertical band.
			var band := 0.16+0.5/h+2.5*absf(1.0-3*u*u)/w
			return absf(v-1.74*u*(1.0-u*u))<=band
		"curl":
			var ink := maxf(0.15,1.32/mini(w,h))
			if v<=0: return absf(sqrt(r)-0.84)<=ink or absf(sqrt(r)-0.28)<=ink
			return absf(sqrt((u+0.28)*(u+0.28)+v*v)-0.56)<=ink
		"cross": return absf(u)<maxf(0.27,1.5/w) or absf(v)<maxf(0.27,1.5/h)
		"frame": return absf(u)>=1.0-maxf(0.20,2.2/w) or absf(v)>=1.0-maxf(0.20,2.2/h)
		"fringe":
			# A widening fan with separated teeth. Local coordinates keep
			# the silhouette stable when mirrored or rotated on a joint.
			var half := 0.33+0.33*(u+1.0)
			var t := absf(v)/half
			return t<1.0 and (u<0.03 or t<0.18 or (t>0.36 and t<0.59) or (t>0.76 and u<0.84))
		"plume":
			# Uneven pointed ridges rising from a broad rounded base.
			var spine := v-0.12*u
			var ridge := maxf(0.94-2.5*absf(spine),maxf(0.67-2.6*absf(spine-0.51),0.42-2.1*absf(spine+0.53)))
			return (u+0.46)*(u+0.46)/0.32+v*v<0.95 or (u> -0.51 and u<ridge)
		"rectangle": return true
		"line":
			# Keep a thin stroke along the longer axis. Tiny accents still
			# need a complete row of pixels on a half-pixel center.
			if mini(w,h) <= 2: return true
			return absf(v if w>=h else u) <= 0.45
		"diamond": return absf(u) + absf(v) <= 1.01
		"ring": return r<=1.0 and r>=0.34
		"fork": return (u < -0.15 and absf(v)<0.25) or (u>=-0.25 and (u<=0.15 or absf(v)>0.5))
		"star": return r<=1.0 and (absf(u)+absf(v)<=0.77 or minf(absf(u),absf(v))<=0.21)
		"trapezoid": return absf(u)<=0.72+0.28*v
		"chevron": return absf(u-(0.52-1.30*absf(v)))<=0.46
		"drop": return (u-0.28)*(u-0.28)/0.52+v*v<=1.0 or (u<=0.28 and absf(v)<(u+1.0)*0.90)
		"wedge": return absf(v) * 2.0 <= 1.0 - u
		"triangle": return absf(u) * 2.0 <= 1.0 + v
		"taper": return absf(v) <= 0.65 - u * 0.35
		"ellipse": return r <= 1.0
		"crescent": return r <= 1.0 and (u - 0.5) * (u - 0.5) + v*v > 0.58
		"arc": return v <= 0 and r <= 1.0 and r >= 0.30
		"capsule":
			if w < h: return u*u + pow(maxf(0, (absf(v) - 1) * h / w + 1), 2) <= 1
			return v*v + pow(maxf(0, (absf(u) - 1) * w / h + 1), 2) <= 1
	return false

static func _pixels(art: Dictionary, track: String, frame: int) -> Dictionary:
	var size_px: int = art.size
	var joints := [{"pos": Vector2.ONE * (size_px * 0.5), "span": Vector2.ZERO, "angle": 0}]
	var reflected := {}
	var layers := []
	var perform: bool = art.parts[0].pose=="perform"
	for i in art.parts.size():
		var p: Dictionary = art.parts[i]
		if p.pose=="unfold" and (track!="action" or frame not in [1,2]):
			# The authored span is the open pose. Fold across the limb,
			# including both reflected joints and their attached children.
			# Never enlarge a paid drawing or mutate the shared base part.
			p = p.duplicate()
			var axis := "w" if p.shape in ["flared","splayed","triangle","arc"] else "h"
			var minimum := 5 if p.shape in Tiles.PARTS else 2
			p[axis] = mini(p[axis],maxi(minimum,roundi(0.42*p[axis])))
		var pose := _perform(p,track,frame,art.motion) if perform else _pose(p,track,frame,art.motion)
		# Mirrored legs take turns bearing weight. They do not
		# both leave the floor on the same stride.
		var opposite := pose
		if perform and p.pose=="stride" and track==art.motion and p.mirror!="none":
			if pose.x<0: pose.y = 0
			else: opposite.y = 0
		var joint := _joint(p, joints[p.parent], pose, false, i + 1)
		joints.append(joint)
		layers.append(joint)
		if p.mirror != "none" or reflected.has(p.parent):
			var mirror := _joint(p, reflected.get(p.parent, joints[p.parent]), opposite, true, i + 1)
			if p.mirror == "tree" or reflected.has(p.parent): reflected[i + 1] = mirror
			layers.append(mirror)
	if layers.size() > 24:
		return {"code": "PART_LIMIT", "used": layers.size(), "allowed": 24}
	layers.sort_custom(func(a, b): return a.z < b.z or (a.z == b.z and a.id < b.id))
	var pixels := PackedByteArray()
	var visible := PackedByteArray()
	pixels.resize(size_px * size_px)
	visible.resize(size_px * size_px)
	var off := 0
	var clipped_part := 0
	for layer in layers:
		var p: Dictionary = layer.part
		var panel: bool = p.shape in Tiles.PARTS and mini(p.w,p.h)>=5
		var shape: String = "ellipse" if not panel and p.shape in Tiles.PARTS else p.shape
		var pos: Vector2 = layer.pos
		var radius := ceili(Vector2(p.w, p.h).length() / 2.0) + 1
		var a: int = X[posmod(layer.angle, 16)]
		var b: int = X[posmod(layer.angle - 4, 16)]
		var h: float = 1.0 if track == "idle" and p.pose == "blink" and frame == 2 else p.h
		for y in range(floori(pos.y) - radius, ceili(pos.y) + radius):
			for x in range(floori(pos.x) - radius, ceili(pos.x) + radius):
				var dx := x + 0.5 - pos.x
				var dy := y + 0.5 - pos.y
				# Resolve half-pixel ties toward the lower index.
				var u: float = ((dx*a + dy*b) / 512.0 + 0.0001) * layer.hand / p.w
				var v: float = ((dy*a - dx*b) / 512.0 + 0.0001) / h
				var pigment: int = p.ink+1
				if panel:
					pigment = Tiles.paint(shape,u,v,pigment)
					if not pigment: continue
				elif not _inside(shape,u,v,p.w,p.h): continue
				elif shape=="diamond" and mini(p.w,p.h)>=7 and art.size==32:
					# Planes meet at an off-centre highlight. Follow the cut
					# instead of banding the whole stone with parallel stripes.
					if v< -0.25 and u<0: pigment = 4
					elif v< -0.25: pigment = 3
					elif absf(u+0.06)<0.43*(1.0-v): pigment = 2
					elif v<0.04: pigment = 2 if u<0 else 4
					else: pigment = 3
				elif shape=="taper" and mini(p.w,p.h)>=5 and art.palette!="prism":
					if v< -0.12: pigment = mini(4,pigment+1)
					elif v>0.45: pigment = maxi(1,pigment-1)
				elif art.palette=="prism" and p.ink>0 and (not perform or p.role=="body"):
					# Split light on the object, so each part keeps its
					# pattern when the joint rotates or animation advances.
					pigment = 2+posmod(floori((u-v)*1.55),3)
				if x < 0 or x >= size_px or y < 0 or y >= size_px:
					off += 1
					clipped_part = layer.id
					continue
				pixels[y*size_px+x] = pigment
				visible[y*size_px+x] = layer.id
	if off > 0:
		return {"code": "CLIPPED", "part": clipped_part, "track": track, "frame": frame, "pixels": off,
			"hint":"Move this part closer to its parent or reduce size, travel or swing. Check every pose."}
	var sockets := {}
	for socket in art.sockets:
		var joint: Dictionary = joints[socket.part]
		var point: Vector2 = (joint.pos + _rotate(Vector2(socket.x, socket.y), joint.angle)).round()
		if not Rect2(Vector2.ZERO, Vector2.ONE * size_px).has_point(point):
			return {"code": "SOCKET_OUTSIDE", "field": socket.name}
		sockets[socket.name] = [int(point.x), int(point.y)]
	var bounds := [size_px, size_px, -1, -1]
	var ink := [0, 0, 0, 0]
	var coverage := 0
	var outline := pixels.duplicate()
	for y in size_px:
		for x in size_px:
			var index := y * size_px + x
			if pixels[index]:
				ink[pixels[index]-1] += 1
				coverage += 1
				bounds[0] = mini(bounds[0], x)
				bounds[1] = mini(bounds[1], y)
				bounds[2] = maxi(bounds[2], x)
				bounds[3] = maxi(bounds[3], y)
				# Define each overlapping part with a light-facing rim and
				# a shadow. Keep thin strokes legible and all four inks local.
				if size_px==32 and x>0 and y>0 and x+1<size_px and y+1<size_px:
					var part_id := visible[index]
					var top: bool = visible[index-size_px]!=part_id
					var bottom: bool = visible[index+size_px]!=part_id
					var left: bool = visible[index-1]!=part_id
					var right: bool = visible[index+1]!=part_id
					var layer: Dictionary = art.parts[part_id-1]
					if layer.role=="eye" and layer.pose=="blink" and frame==2 and track=="idle": pass
					elif layer.role=="eye":
						if perform and layer.ink==3: outline[index] = 4 if not (bottom or right) else 1
						elif top and left: outline[index] = 4
						elif bottom or right: outline[index] = 1
						elif top or left: outline[index] = 3
						else: outline[index] = 1
					elif perform and layer.role in ["ornament","head","shell","appendage","limb","wing"] and ((bottom and visible[index+size_px]) or (right and visible[index+1])):
						# A moving landmark needs an ink boundary against
						# the torso, even on a multicolored surface.
						outline[index] = 1
					elif layer.ink==0 and (top or left) and not (bottom and right):
						# Isolate dark joints from their own dark outer stroke.
						outline[index] = 3 if top else 2
					elif layer.shape in ["splayed","flared","segments"] and top and not bottom:
						outline[index] = maxi(3,pixels[index])
					elif layer.shape=="diamond" and mini(layer.w,layer.h)>=7: pass
					elif layer.shape in Tiles.PARTS or art.palette=="prism": pass
					elif top and left: outline[index] = mini(4,pixels[index]+2)
					elif (top and not bottom) or (left and not right): outline[index] = mini(4,pixels[index]+1)
					elif (bottom and not top) or (right and not left): outline[index] = maxi(1,pixels[index]-1)
					elif not (top or bottom or left or right) and pixels[index]==1: outline[index] = 2
					# The atlas only plays these poses on an actual action or
					# impact. Keep the edge dark and the landmark readable.
					if frame==1 and layer.role!="eye":
						if track=="impact" and (top or right) and not bottom:
							outline[index] = 4
						elif track=="action" and (top or left) and layer.role!="body":
							outline[index] = mini(4,outline[index]+1)
			elif (x > 0 and pixels[index-1]) or (x+1 < size_px and pixels[index+1]) \
					or (y > 0 and pixels[index-size_px]) or (y+1 < size_px and pixels[index+size_px]):
				outline[index] = 1
	if coverage < 6 or ink[1] + ink[2] + ink[3] < 3:
		return {"code": "UNREADABLE", "coverage": coverage, "track": track, "frame":frame,
			"hint":"Show at least 6 pixels, including 3 in ink 1..3."}
	if track == "idle" and frame == 0:
		for i in art.parts.size():
			var p: Dictionary = art.parts[i]
			if not visible.has(i+1) and p.role not in ["effect", "ornament"]:
				return {"code": "HIDDEN_PART", "part": i + 1, "hint":"Expose part of this layer at idle. Adjust offset, size or z."}
			if p.parent and p.role not in ["effect", "ornament"]:
				var parent: Dictionary = joints[p.parent]
				if joints[i+1].pos.distance_to(parent.pos) > (joints[i+1].span.length() + parent.span.length()) / 2 + 2:
					return {"code": "DETACHED_PART", "part": i + 1, "parent":p.parent, "hint":"Move closer to the parent. Socket and pivot 4 are center."}
	return {"pixels": outline, "sockets": sockets, "metrics": {"bounds": bounds,
		"coverage": coverage, "inks": ink, "parts": layers.size(), "sockets": sockets, "clipped": 0}}

static func _joint_error(code: String, i: int, field: String, actual: Variant, allowed: Variant) -> Dictionary:
	return {"code":code, "part":i+1, "field":"parts[%d].%s"%[i,field],
		"actual":actual, "allowed":allowed,
		"hint":"Part 1 is the only root (parent 0, role body, mirror none). Each later part must attach to an earlier ID starting at 1. Resend the whole corrected drawing."}

static func raster(art: Dictionary) -> Dictionary:
	var error := Contract.validate("draw_sprite", art)
	if not error.is_empty(): return error
	if art.size * art.scale > 4800:
		return {"code":"WORLD_SIZE","field":"scale","actual":art.scale,"allowed":[100,150],"hint":"size * scale must be <=4800."}
	var depths := [0]
	var mirrored := [false]
	for i in art.parts.size():
		var p: Dictionary = art.parts[i]
		if i==0:
			if p.parent!=0: return _joint_error("ROOT_PARENT",i,"parent",p.parent,0)
			if p.role!="body": return _joint_error("ROOT_ROLE",i,"role",p.role,"body")
			if p.mirror!="none": return _joint_error("ROOT_MIRROR",i,"mirror",p.mirror,"none")
		elif p.pose=="perform":
			return _joint_error("JOINT_POSE",i,"pose","perform","root only")
		elif p.parent==0 or p.parent>i:
			var cause := "EXTRA_ROOT" if p.parent==0 else ("SELF_PARENT" if p.parent==i+1 else "FORWARD_PARENT")
			return _joint_error(cause,i,"parent",p.parent,{"min":1,"max":i})
		if p.w > art.size or p.h > art.size: return {"code": "CANVAS", "part": i + 1}
		if depths[p.parent] >= 5:
			return _joint_error("JOINT_DEPTH",i,"parent",p.parent,{"max_parent_depth":4})
		if mirrored[p.parent] and p.mirror != "none":
			return _joint_error("DOUBLE_MIRROR",i,"mirror",p.mirror,"none")
		depths.append(depths[p.parent] + 1)
		mirrored.append(mirrored[p.parent] or p.mirror == "tree")
	var names := {}
	for socket in art.sockets:
		if socket.part > art.parts.size() or names.has(socket.name): return {"code": "SOCKET"}
		names[socket.name] = true
	var tracks := ["idle", "action", "impact"]
	if art.motion != "still": tracks.append(art.motion)
	var atlas_data := {}
	for track in tracks:
		var frames := []
		for frame in 4:
			var result := _pixels(art, track, frame)
			if result.has("code"): return result
			frames.append(result)
		atlas_data[track] = frames
	return {"tracks": atlas_data, "metrics": atlas_data.idle[0].metrics, "bytes": tracks.size() * 16 * art.size * art.size}

static func image(art: Dictionary, pixels: PackedByteArray) -> Image:
	var img := Image.create_empty(art.size, art.size, false, Image.FORMAT_RGBA8)
	for y in art.size:
		for x in art.size:
			var ink := pixels[y * art.size + x]
			if ink:
				# Light from the upper left, quantized to the selected four
				# inks. Keep the silhouette, sockets and alpha mask exact.
				if ink==2 and art.size<32 and x>0 and y>0 and x+1<art.size and y+1<art.size:
					var index: int = y*art.size+x
					if pixels[index-art.size]<=1 or pixels[index-1]<=1: ink = 3
					elif pixels[index+art.size]<=1 or pixels[index+1]<=1: ink = 1
				img.set_pixel(x, y, PALETTES[art.palette][ink - 1])
	return img

static func atlas(art: Dictionary) -> Dictionary:
	var key := Contract.fingerprint([VERSION, art])
	if not _cache.has(key):
		var rasterized := raster(art)
		var baked := {}
		for track in rasterized.tracks:
			baked[track] = []
			for frame in rasterized.tracks[track]:
				baked[track].append({"texture": ImageTexture.create_from_image(image(art, frame.pixels)),
					"sockets": frame.sockets})
		if _cache.size() >= 16: _cache.erase(_cache.keys()[0])
		_cache[key] = baked
	return _cache[key]
