extends Node2D
## Read-only consumer of committed facts. Animation time is combat time.
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const Art := preload("res://scripts/spells/SpriteCompiler.gd")
const Dynamics := preload("res://scripts/spells/SpellDynamics.gd")
const Links := preload("res://scripts/spells/InstanceLinks.gd")
const StatusArt := preload("res://scripts/spells/StatusCueArt.gd")
const INK := Color("171b35")
const FRIEND := Color("83f8e9")
const WARM := Color("ffcf75")
const VENOM := Color("a6dd68")
const SoundMix:=preload("res://scripts/campaign/FidelitySoundMix.gd")
const ALLIES := {"fast":preload("res://assets/sprites/enemy_fast.png"),
	"tank":preload("res://assets/sprites/enemy_tank.png"),
	"elite":preload("res://assets/sprites/enemy_elite.png"),
	"light":preload("res://assets/sprites/enemy_light.png")}

var game: Runtime
var reduced := false
var peak_usec := 0
var last_usec := 0
var sheets := []
var unfolding_art := {}
var poses := {}
var accents := {}
var highlights := {}
var cues := []
var frames := {}
var arrivals := 0
var contact_layer: Node2D
var close_frames := []
var _contact := {}
var _trajectory := {}
var _range := {}
var _body_elements:Dictionary={}
var _sound_tick:=-10000
var _cast_sound:="neutral"
var _campaign_fx:Node2D
const LiveArena:=preload("res://scripts/spells/ArenaBridge.gd")

# Presentation derives from the compiled payload, not a guessed wish,
# illustrator palette or a nearby actor's effect. A mixed carrier retains
# its original visual language, with a supplemental truthful venom mark.
static func contact_elements(source:Dictionary,body:int)->Array:
	var result:Array=[]
	for rule in source.rules:
		if rule.source!=body:continue
		for action in rule.actions:
			if action.kind!="apply":continue
			var packet:Dictionary=source.payloads[action.payload-1]
			if packet.element=="venom" and not packet.effects.any(func(e):return e.kind=="burn"):continue
			if packet.element not in result:result.append(packet.element)
	return result

func setup(runtime: Runtime, quiet := false) -> void:
	game = runtime
	game.show_ranges = true
	_cast_sound=SoundMix.cast_family(game.d)
	_sound_tick=-10000
	_body_elements.clear()
	if GameManager.fidelity_mode and not GameManager.is_offline_practice():
		for i in game.d.bodies.size():
			_body_elements[i+1]=contact_elements(game.d,i+1)
	for i in game.d.bodies.size():
		var b: Dictionary = game.d.bodies[i]
		if b.kind not in ["actor","shot"] or b.shape.kind!="disk": continue
		if game.spell.children.get(i+1,{}).keys().any(func(k):return k in Dynamics.SENSE or k in ["catch","meet"]):
			_contact[i+1] = true
	for edit in game.spell.upgrades:
		var target: Dictionary = Runtime.Compiler.Edits.binding(game.spell,edit)
		if edit.field in ["orbit","angular"]: _trajectory[target.body] = true
		if edit.field in ["utility_range","seek_range"]: _range[target.body] = edit.field
	reduced = quiet
	z_index = 1
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for art in game.spell.art:
		sheets.append(Art.atlas(art))
		if art.parts.any(func(p):return p.pose=="unfold"): unfolding_art[sheets.size()] = true

func _campaign_sound(id:String,spacing:int)->void:
	if GameManager.game_state=="fight":AudioBus.play_feedback(id,spacing)
	else:AudioBus.play_campaign(id) # Disposable Try spell has its own clock.

func consume() -> void:
	if contact_layer!=null:
		if not close_frames.is_empty(): contact_layer.queue_redraw()
		close_frames.clear()
	if game.stopped:
		cues.clear()
		accents.clear()
		highlights.clear()
		poses.clear()
		frames.clear()
		queue_redraw()
		return
	var start := Time.get_ticks_usec()
	var audible:=GameManager.fidelity_mode and _sound_tick!=game.tick
	_sound_tick=game.tick
	cues = cues.filter(_still_visible)
	for h in poses.keys():
		if not game.bodies.has(h): poses.erase(h)
	for id in highlights.keys():
		if not game.bodies.has(id) or highlights[id].until<=game.tick: highlights.erase(id)
	for ring in game.ranges.values():
		_cue(ring.kind,ring,10,{"radius":ring.radius})
	for e in game.events:
		var h: int = e.get("id",0)
		if e.kind=="spawn":
			var body: Dictionary = game.d.bodies[e.type-1]
			if body.has("cue"): accents[h] = body.cue.merged({"parent":e.parent,"art":body.art})
			if e.parent and accents.has(e.parent) and accents[e.parent].when=="emit":
				_react(e.parent,e,accents[e.parent])
		if accents.has(h):
			var selected: Dictionary = accents[h]
			if selected.when==e.kind or (selected.when=="crossing" and e.kind=="hit" and e.get("crossed",false)):
				_react(h,e,selected)
		if e.kind=="retire":
			accents.erase(h)
			highlights.erase(h)
		match e.kind:
			"cast":
				# Only committed launches are audible. The generated family's
				# actual graph chooses a contrasting texture, respecting its
				# explicit quiet cast option. Legacy sound styles remain.
				if GameManager.fidelity_mode:
					if GameManager.game_state=="fight" and e.has("origin"):_cue("prayer_cast",{"pos":e.origin},12)
					if audible and game.spell.style.sound!="none":_campaign_sound("cast_"+_cast_sound,8)
				else:
					match game.spell.style.sound:
						"chime":AudioBus.play("chime")
						"crack":AudioBus.play("crack")
			"payment":
				if audible and e.get("amount",0)>0 and e.get("payload",0)>0:
					var family:=SoundMix.impact_family(game.d.payloads[e.payload-1],e.get("periodic",false))
					_campaign_sound("impact_"+family,10 if e.get("periodic",false) else 5)
					if game.world is LiveArena and game.world.valid():
						if not is_instance_valid(_campaign_fx):_campaign_fx=get_tree().get_first_node_in_group("campaign_combat_fx")
						if is_instance_valid(_campaign_fx):_campaign_fx.payment(game.world._generation,e,family)
			"spawn":
				_animate(e.parent,"action",12,true)
				if audible and e.parent and game.spell.style.sound!="none":_campaign_sound("emitter_wisp",10)
				if e.parent and game.exists(e.parent):
					var connection := {"parent":e.parent}
					if game.d.bodies[e.type-1].kind=="shot":
						# Keep the actual birth point and heading. The parent
						# and child can move away (or die) in the next tick.
						connection.child = e.id
						connection.direction = e.dir
					_cue("thread",e,10,connection)
			"swap":
				for partner in [e.a,e.b]:
					_animate(partner,"action",12)
					if game.exists(partner): _cue("rim",{"pos":game.pos(partner)},12)
			"catch","hit","phase","charge","turn","depart","rebound","copy","wall":
				if accents.has(h) and (e.kind==accents[h].when or e.get("crossed",false) and accents[h].when=="crossing"): continue
				if e.kind=="hit" and game.exists(h) and game.bodies[h].def.kind=="actor" and e.get("applied",[]).any(func(k):return k in ["push","pull","stun","hold"]):
					_animate(h,"action",12)
					_cue("flash",e,9)
					continue
				_animate(h,"impact" if e.kind in ["catch","hit"] else "action",9)
				_cue("flash",e,9)
			"wet": _cue("rain",e,16)
			"shock": _cue("shock",e,14)
			"arrival":
				arrivals += 1
				# Transit alone makes a small point, never a damage area.
				_cue("rim",e,9)
			"transfer","jump":
				_cue("rim",e,10)
				_cue("rim",{"pos":e.from},10)
			"visited","remember","overlap","threshold","release","grow","accelerate","decelerate","slam": _cue("rim",e,15)
			"recovery":
				if e.amount > 0:
					_cue("heal",e,32,{"amount":e.amount,"healer":e.get("id",0),"patient":e.get("helper",0)})
					if audible:_campaign_sound("impact_guard",12)
			"alarm","surrounded":
				_animate(h,"action",18)
				_cue("warning",e,28,{"bearing":e.pos.direction_to(e.at),"count":e.count})
			"pull","push":
				if e.get("amount",0)>0 and e.origin.distance_squared_to(e.pos)>0.01:
					# One short direction mark per actual recipient/kind.
					# Rapid attacks may refresh, never flood repeated arrows.
					cues=cues.filter(func(c):return c.kind!=e.kind or c.get("force_target",0)!=e.target)
					_cue(e.kind,e,16,{"from":e.origin,"force_target":e.target})
			"absorb","blocked":
				if audible and (e.kind=="blocked" or e.get("amount",0)>0):_campaign_sound("impact_guard",10)
				if e.has("helper"):
					_animate(h,"action",14)
					_cue("beam",e,10,{"from":e.actor_at})
				if not accents.has(h) or e.kind!=accents[h].when: _cue("rim",e,12)
			"dash":
				if e.from.distance_squared_to(e.pos)>0.01:
					var start_at:Vector2=e.from
					for last in cues:
						if last.kind=="dash_motion" and last.get("source",0)==h and last.get("tick",-1)==game.tick-1 and last.pos.distance_to(e.from)<0.02:
							start_at=last.from
					cues=cues.filter(func(c):return c.kind!="dash_motion")
					_cue("dash_motion",e,6,{"from":start_at,"source":h,"tick":game.tick})
			"exchange","recoil","glide","steer","evade","backtrack","retrieve": _cue("beam",e,10,{"from":e.from})
			"grapple": _cue("beam",e,8,{"from":e.at})
			"wound": _animate(h,"impact",10)
			"destroyed":
				if not accents.has(h) or e.kind!=accents[h].when: _cue("rays",e,15)
			"ally_hit":
				_cue("flash",e,9)
				if audible and e.get("amount",0)>0:_campaign_sound("impact_neutral",8)
			"acquire":
				if not reduced: _cue("beam",{"pos":e.at},7,{"from":e.pos})
				_cue("rim",{"pos":e.at},12)
	frames.clear()
	for b in game.bodies.values():
		if b.def.kind=="link": continue
		var image := frame_for(b)
		frames[b.id] = image
		if image.over_owner: close_frames.append(image)
	if frames.size()>1: _shared_points()
	if not close_frames.is_empty():
		# The player draws at Z 2. One shared pass at Z 3 keeps companions
		# visible at the same coordinates as their contacts and launches.
		if contact_layer==null:
			contact_layer = Node2D.new()
			contact_layer.z_index = 2
			add_child(contact_layer)
			contact_layer.draw.connect(_draw_contacts)
		# Stacking several helpers must not paint over the player.
		var opacity := 1.0-pow(0.44,1.0/close_frames.size())
		for image in close_frames:
			image.tint.a = 0.68 if image.has("portrait") and close_frames.size()==2 else opacity
		contact_layer.queue_redraw()
	for cue in cues:
		if not cue.has("follow"): continue
		var carrier: int = cue.follow
		if frames.has(carrier): cue.pos = frames[carrier].at
		elif game.exists(carrier): cue.pos = game.pos(carrier)
		if cue.kind=="trail" and not reduced and (cue.path.is_empty() or cue.path.back()!=cue.pos):
			cue.path.append(cue.pos)
			if cue.path.size()>9: cue.path.pop_front()
	queue_redraw()
	last_usec = Time.get_ticks_usec()-start

func _still_visible(cue: Dictionary) -> bool:
	if cue.until<=game.tick: return false
	if cue.kind!="glow": return true
	if not game.world.targetable(cue.target): return false
	var foe: Dictionary = game.world.foes[cue.target]
	if cue.guard!="" and foe.get("moving_this_tick",false)!=(cue.guard=="foe_moving"): return false
	cue.pos = foe.pos
	return true

func _animate(h: int, track: String, length: int, emits := false) -> void:
	if h <= 0 or not game.exists(h): return
	var prev: Dictionary = poses.get(h,{})
	# A hit can launch several children in the very same tick. Keep the
	# flash, but let an explicitly hinged emitter finish opening once.
	# A hit without a launch and older drawings retain impact priority.
	var opens := emits and unfolding_art.has(game.bodies[h].def.get("art",0))
	if prev.get("until",-1)>game.tick:
		if prev.get("opening",false): return
		if not opens and track=="action" and prev.track=="impact": return
	poses[h] = {"track":track,"start":game.tick,"until":game.tick+length,"length":length}
	if opens: poses[h].opening = true

func _cue(kind: String, e: Dictionary, length: int, extra := {}) -> void:
	if not e.has("pos"): return
	if cues.size() >= 128:
		if kind == "flash" and not extra.has("trigger"): return
		cues.pop_front()
	cues.append({"kind":kind,"pos":e.pos,"until":game.tick+length,"length":length}.merged(extra))

func frame_for(b: Dictionary) -> Dictionary:
	var art: Dictionary = game.spell.art[b.def.art-1]
	var track := "idle"
	var age: int = game.tick-b.born
	var frame := floori(age * 4.0/art.period) % 4
	var pose: Dictionary = poses.get(b.id,{})
	if pose.get("until",-1) > game.tick:
		track = pose.track
		frame = floori((game.tick-pose.start)*4.0/pose.length)
	elif art.motion != "still" and b.get("speed",0.0)>0.01:
		track = art.motion
		if track in ["walk","crawl"]: frame = floori(b.travelled*4.0/art.stride)%4
	if reduced: frame = 1 if track in ["action","impact"] else 0
	var tile: Dictionary = sheets[b.def.art-1][track][frame]
	var angle := 0.0
	var flip := 1.0
	if b.def.kind in ["shot","blade"] or art.motion == "bank":
		angle = b.dir.angle() if b.def.kind != "blade" else (b.pos-b.center).angle()
	elif b.dir.x < -0.01: flip = -1.0
	var scale_factor: float = art.scale/100.0*b.def.get("art_extent",100)/100.0
	if b.has("barrier") and b.def.utility.kind=="refill_barrier":
		scale_factor *= 0.6+0.4*(b.barrier/b.def.utility.hp)
	if b.has("earned_radius") and b.def.kind in ["actor","shot"]:
		scale_factor *= clampf(b.earned_radius/float(b.def.shape.radius),1,3)
	var tint := Color.WHITE
	if highlights.has(b.id):
		var glow: Dictionary = highlights[b.id]
		var p := clampf((glow.until-game.tick)/12.0,0.0,1.0)
		if reduced: p = 0.32
		match glow.pattern:
			"flash": tint = Color.WHITE.lerp(Color(2.0,1.9,1.55,1),p)
			"recolor": tint = Color.WHITE.lerp(Color(0.65,2.0,1.9,1),p)
			"pulse","swell":
				if not reduced: scale_factor *= 1.0+(0.38 if glow.pattern=="swell" else 0.19)*sin(p*PI)
	var at: Vector2 = b.pos
	var over_owner: bool = b.def.kind=="actor" and game.world.caster.distance_to(at)<22.0+art.size*scale_factor*0.5
	var sockets := {}
	for key in tile.sockets:
		var xy: Array = tile.sockets[key]
		var local: Vector2 = (Vector2(xy[0],xy[1])-Vector2.ONE*art.size*0.5)*Vector2(flip,1)*scale_factor
		sockets[key] = at+local.rotated(angle)
	var image := {"at":at,"over_owner":over_owner,"texture":tile.texture,"track":track,"frame":frame,"flip":flip,"angle":angle,
		"sockets":sockets,"extent":art.size*scale_factor,"tint":tint,"color":Art.PALETTES[art.palette][2]}
	var elements:Array=_body_elements.get(b.type,[])
	if "venom" in elements:
		image.venom=true
		image.venom_only=elements==["venom"]
		if image.venom_only:image.color=VENOM

	if _contact.has(b.type) and (not b.has("goal") or b.landed):
		image.contact_radius = Dynamics._radius(b,game.tick)
	if _trajectory.has(b.type) and b.def.path.kind=="orbit" and b.def.get("curve","")=="" and not b.approach:
		image.orbit_center = b.center
		image.orbit_radius = b.get("orbit_radius",b.def.path.radius)
	if _range.has(b.type):
		if _range[b.type]=="utility_range":
			var u: Dictionary = b.def.utility
			if not b.has("capacity") or b.capacity>0: image.utility_radius = u.get("reach",u.get("radius",0))
		elif b.def.path.has("reach"): image.seek_radius = b.def.path.reach
	return image

# Four short, static edge marks sit on the actual collider, including
# when a companion portrait has been offset. Do not scale the artwork.
static func _contact_edge(layer: Node2D, image: Dictionary) -> void:
	if not image.has("contact_radius"): return
	var r: float = image.contact_radius
	if r<=0: return
	var angle := clampf(4.0/r,0.16,0.43)
	for i in 4:
		var mid := 0.25*PI+i*0.5*PI
		layer.draw_arc(image.at,r,mid-angle,mid+angle,6,Color(INK,0.76),3.0)
		layer.draw_arc(image.at,r,mid-angle,mid+angle,6,Color(WARM,0.95),1.3)

func _draw_contacts() -> void:
	for image in close_frames:
		_pixels(contact_layer,image,image.tint)
		_contact_edge(contact_layer,image)
		if image.get("venom",false):_venom_carrier(contact_layer,image)

# A small tethered portrait distinguishes different active roles that
# occupy one point. Never write to a body or offset a collider, socket,
# trail, impact, healing radius, or the authoritative frame position.
func _shared_points() -> void:
	var groups := {}
	for b in game.bodies.values():
		var path: String = b.def.get("path",{}).get("kind","")
		var helper: bool = b.def.kind=="actor" and path=="follow"
		var bolt: bool = b.def.kind=="shot" and path=="line" and not game.rules(b.type,"contact").is_empty()
		if not helper and not bolt: continue
		# Same cast and creation instant. Independent shots must also
		# share the launcher and direction, not just cross in flight.
		var key := Vector3i(b.root,b.born,-1 if helper else b.parent)
		if not groups.has(key): groups[key] = []
		groups[key].append(b)
	for members in groups.values():
		if members.size()<2 or members.size()>4: continue
		var first: Dictionary = members.front()
		var helpers: bool = first.def.kind=="actor"
		if helpers:
			if members.size()!=2: continue
			var healer: int = members.find_custom(func(b):return b.def.get("utility",{}).get("kind")=="mend")
			if healer<0 or not members[1-healer].has("hp"): continue
			if healer==1: members.reverse()
		if not _coincident(members): continue
		for i in members.size():
			var image: Dictionary = frames[members[i].id]
			if helpers:
				image.portrait = image.at+Vector2(-19 if i==0 else 19,0)
				image.side = minf(36,image.extent)
			else:
				# Show a combined volley as a centre shot and attached
				# tabs, never as a fan of independent trajectories.
				var offset: Vector2 = -first.dir if i==3 else first.dir.orthogonal()*[0,-1,1][i]
				image.portrait = image.at+offset*24.0
				image.side = minf(28 if not i else 19,image.extent)
				image.tether = image.at+offset*minf(12.0,frames[first.id].side*0.42)

static func _coincident(members: Array) -> bool:
	var first: Dictionary = members.front()
	var types := []
	var designs := []
	for b in members:
		if b.type in types or b.def.art in designs or b.def.path!=first.def.path: return false
		if not b.pos.is_equal_approx(first.pos) or not b.dir.is_equal_approx(first.dir): return false
		if b.def.kind=="shot" and (b.born!=first.born or b.parent!=first.parent or b.root!=first.root or not b.origin.is_equal_approx(first.origin)): return false
		types.append(b.type)
		designs.append(b.def.art)
	return true

func _pixels(layer: Node2D, image: Dictionary, tint: Color) -> void:
	var side: float = image.get("side",image.extent)
	var center: Vector2 = image.get("portrait",image.at)
	if center!=image.at:
		var tether: Vector2 = image.get("tether",image.at)
		layer.draw_line(tether,center,Color(INK,tint.a),4)
		layer.draw_line(tether,center,Color(image.color,tint.a),2)
		if tether==image.at: layer.draw_circle(image.at,2.0,Color(FRIEND,tint.a))
	layer.draw_set_transform(center.round(),image.angle,Vector2(image.flip,1))
	layer.draw_texture_rect(image.texture, Rect2(Vector2.ONE*(-side/2),Vector2.ONE*side),false,tint)
	layer.draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	if game == null or game.stopped: return
	var start := Time.get_ticks_usec()
	for b in game.bodies.values():
		var axes: Dictionary = frames.get(b.id,{})
		if axes.has("orbit_radius"):
			var bearing: float = (axes.at-axes.orbit_center).angle()
			draw_arc(axes.orbit_center,axes.orbit_radius,bearing-0.7,bearing+0.7,24,Color(FRIEND,0.48),1.5)
		if axes.has("utility_radius"): _guides(axes.at,axes.utility_radius,FRIEND)
		if axes.has("seek_radius"): _guides(axes.at,axes.seek_radius,Color("cabaff"))
		if b.has("armed") and b.def.has("recoverable"):
			draw_arc(b.pos,24,0,TAU,30,WARM,2)
			draw_polyline(PackedVector2Array([b.pos+Vector2(-6,-34),b.pos+Vector2(0,-28),b.pos+Vector2(6,-34)]),WARM,2)
		if b.has("goal") and not b.landed:
			var t: float = float(game.tick-b.born)/b.airtime
			var radius := clampf(float(b.def.shape.radius),9.0,64.0)
			draw_circle(b.goal,radius,Color(FRIEND,0.09))
			draw_arc(b.goal,radius,-PI/2,-PI/2+TAU*t,44,Color(FRIEND,0.8),2.0)
			draw_circle(b.goal,2,Color(FRIEND,0.8))
			_trail(b)
		elif b.def.kind == "link": _link(b)
		elif b.def.kind in ["zone","blade","actor"]: _shape(b)
		elif b.def.kind == "shot": _trail(b)
	for job in game.queue:
		if job.kind == "hop" and job.from: _hop(job)
	for b in game.bodies.values():
		if frames.has(b.id): _sprite(b,frames[b.id])
		if b.has("hp") and frames.has(b.id):
			var corner: Vector2 = frames[b.id].get("portrait",frames[b.id].at)-Vector2(15,24)
			draw_rect(Rect2(corner,Vector2(30,5)),INK)
			draw_rect(Rect2(corner+Vector2.ONE,Vector2(28.0*b.hp/b.def.vitality,3)),FRIEND)
		if b.get("guard_hp",0.0)>0:
			var selected := Dynamics.Utility.protected_helper(game,b)
			if frames.has(selected.get("helper",0)):
				var safe: Vector2 = frames[selected.helper].get("portrait",frames[selected.helper].at)
				var ratio: float = b.guard_hp/b.def.utility.hp
				draw_arc(safe,23,-PI/2,TAU*ratio-PI/2,32,Color(FRIEND,0.92),2.5)
				_label(safe+Vector2(17,-20),str(ceili(b.guard_hp)),FRIEND)
		if b.get("barrier",0.0)>0:
			var ratio: float = b.barrier/b.def.utility.hp
			draw_arc(game.world.caster,28,-PI/2,TAU*ratio-PI/2,38,Color(FRIEND,0.84),3)
			_label(game.world.caster+Vector2(22,-22),str(ceili(b.barrier)),FRIEND)
	for cue in cues: _draw_cue(cue)
	_state()
	last_usec += Time.get_ticks_usec()-start
	peak_usec = maxi(peak_usec,last_usec)

func _sprite(b: Dictionary, frame: Dictionary) -> void:
	var at: Vector2 = frame.at
	if b.def.kind=="zone" and game.exists(b.parent) and game.pos(b.parent).distance_to(at)<6:
		# A ring is already represented by the visible, moving boundary.
		if b.def.shape.kind=="annulus": return
	var side: float = frame.extent
	var tint: Color = frame.tint
	if b.def.get("path",{}).get("kind") == "playback": tint *= Color(0.72,0.93,1,0.78)
	if b.def.kind == "actor":
		var foot: Vector2 = frame.get("portrait",at) + Vector2(0,frame.get("side",side)*0.42)
		draw_line(foot+Vector2(-10,0),foot+Vector2(10,0),INK,5)
		draw_line(foot+Vector2(-9,0),foot+Vector2(9,0),FRIEND,2)
		draw_colored_polygon(PackedVector2Array([foot+Vector2(-4,3),foot+Vector2(4,3),foot+Vector2(0,7)]),FRIEND)
		if b.credit == "ally":
			draw_texture_rect(ALLIES.get(b.silhouette,ALLIES.fast),Rect2(at-Vector2(22,24),Vector2(44,44)),false,Color(FRIEND,0.48))
	if not frame.over_owner:
		_pixels(self,frame,tint)
		_contact_edge(self,frame)
		if frame.get("venom",false):_venom_carrier(self,frame)
	if b.role or game.d.rules.any(func(r): return r.tests.any(func(test): return test.kind == "role")):
		if b.def.kind == "actor": _label(at+Vector2(-4,-side*0.5-4),str(b.role+1),WARM)
	if b.carried:
		var anchor := at+Vector2(0,-side*0.5-9)
		draw_circle(anchor,9,INK)
		var victim: Dictionary = game.world.foes.get(-b.carried,{})
		draw_texture_rect(ALLIES.get(victim.get("silhouette","fast"),ALLIES.fast),
			Rect2(anchor-Vector2(7,7),Vector2(14,14)),false,Color.WHITE)
		var hold: Dictionary = game.holds[-b.carried]
		var left: float = (hold.end-game.tick)/float(hold.end-hold.start)
		draw_arc(anchor,9,-PI/2,-PI/2+TAU*left,20,WARM,2)
		if hold.end-game.tick <= 6: draw_arc(anchor,12,0,TAU,20,Color.WHITE,1)
	if b.pips: _pips(at+Vector2(0,-side*0.5-8),b.pips,WARM)
	for entry in b.banks.values():
		if entry.amount > 0: _label(at+Vector2(-6,-side*0.5),"+%.1f" % (entry.amount/10.0),FRIEND)

# Small local moving vapor marks depict a poisoned carrier, not a
# lingering damage region. The actual field boundary stays unchanged.
func _venom_carrier(layer:Node2D,frame:Dictionary)->void:
	var radius:=clampf(frame.extent*0.36,5.0,17.0)
	var pos:Vector2=frame.at
	var turn:=0.0 if reduced else float(game.tick%120)*TAU/120.0
	for i in 3:
		var direction:=Vector2.from_angle(turn+TAU*i/3.0)
		var point:=pos+direction*radius
		layer.draw_circle(point,3.8,INK)
		layer.draw_arc(point,2.7,0,TAU,12,VENOM,1.5)
		layer.draw_circle(point+Vector2(-1,-1),0.9,Color("d9f6a9"))

func _trail(b: Dictionary) -> void:
	var mode: String = game.spell.style.trail
	var playback: bool = b.def.path.kind == "playback"
	# A pure venom shot has a local gas mark instead of an electric-looking
	# decorative ribbon. Keep an actual compiled route replay visible.
	if not playback and frames.get(b.id,{}).get("venom_only",false):return
	if reduced or b.trail.size() < 2 or mode == "none" and not playback: return
	var color: Color = frames[b.id].color
	if frames[b.id].sockets.has("trail"):
		draw_line(b.trail[-2],frames[b.id].sockets.trail,Color(color,0.55),2)
	for i in range(1,b.trail.size()):
		var alpha: float = 0.7*i/b.trail.size()
		if playback or mode == "dots": draw_circle(b.trail[i-1],2,Color(color,alpha))
		else: draw_line(b.trail[i-1],b.trail[i],Color(color,alpha),1+alpha*4)

func _shape(b: Dictionary) -> void:
	var s: Dictionary = b.def.shape
	var color: Color = frames[b.id].color
	var r := Dynamics._radius(b,game.tick)
	var remaining: float = (b.end-game.tick)/float(b.def.life)
	match s.kind:
		"disk":
			if b.def.get("region")=="outside":
				var inner := float(Dynamics.Graph.Options.boundary(b.def))
				draw_arc(b.pos,(inner+r)*0.5,0,TAU,72,Color(color,0.18),r-inner)
				draw_arc(b.pos,inner,0,TAU,72,color,2.5)
				draw_arc(b.pos,r,-PI/2,-PI/2+TAU*remaining,72,Color(color,0.6),1.5)
				return
			if b.def.kind=="actor" and b.def.get("utility",{}).get("kind") in ["mend","sanctuary"] and not b.has("dose_used"):
				var reach := Dynamics.Utility.halo(b)
				draw_arc(b.pos,reach,0,TAU,56,Color(FRIEND,0.48),1.5)
				if b.get("stay_ticks",0)>0:
					draw_arc(b.pos,reach,-PI/2,-PI/2+TAU*minf(1,b.stay_ticks/float(Dynamics.Utility.STAY)),56,FRIEND,2.5)
			if b.def.kind != "zone" and game.rules(b.type,"catch").is_empty() and not b.has("earned_radius"): return
			var pair := false
			for edge in game.roots[b.root].incident.get(b.id,[]):
				var link: Dictionary = game.bodies[edge]
				if link.def.relation != "pair": continue
				pair = true
				if link.a == b.id: draw_rect(Rect2(b.pos-Vector2.ONE*r,Vector2.ONE*2*r),color,false,2)
				else: draw_arc(b.pos,r+4,0,TAU,32,color,2)
			draw_circle(b.pos,r,Color(color,0.13))
			draw_arc(b.pos,r,0,TAU,64,Color(color,0.78 if pair else 0.5),2)
			draw_arc(b.pos,r,-PI/2,-PI/2+TAU*remaining,48,color,2)
		"annulus":
			var outer: float = r+s.width
			var inner := maxf(0,r-s.width)
			draw_arc(b.pos,(outer+inner)*0.5,0,TAU,72,Color(color,0.19),outer-inner)
			draw_arc(b.pos,outer,0,TAU,72,color,1.5)
			draw_arc(b.pos,outer,-PI/2,-PI/2+TAU*remaining,72,Color.WHITE,1)
			if inner>0: draw_arc(b.pos,inner,0,TAU,72,Color(color,0.7),1)
		"strip":
			for i in range(1,b.trail.size()):
				draw_line(b.trail[i-1],b.trail[i],Color(color,0.2),2*s.width)
				draw_line(b.trail[i-1],b.trail[i],color,2)
				if i%2 and b.trail[i-1]!=b.trail[i]:
					draw_circle(b.trail[i-1],minf(3,s.width),Color.WHITE)
		"sector":
			s = b.get("blade",s)
			var active: bool = game.tick-b.born > s.windup and game.tick-b.born <= s.windup+s.active
			var angle := TAU if b.def.path.kind=="spin" else deg_to_rad(s.angle)
			if b.def.path.kind=="thrust":
				draw_line(b.center,b.center+Vector2.from_angle(b.base)*s.reach,Color(color,0.35),3)
			else: draw_arc(b.center,s.reach,b.base-angle/2,b.base+angle/2,32,Color(color,0.35),2)
			var grip: Vector2 = frames[b.id].sockets.get("grip",b.pos)
			draw_line(b.center,grip,INK,9 if active else 4)
			draw_line(b.center,grip,color if active else Color(color,0.45),5 if active else 2)
			if active: draw_line(b.center,grip,Color.WHITE,1)

func _link(b: Dictionary) -> void:
	if b.pa == b.pb: return
	var cold: bool = b.lit == "cold"
	var color: Color = WARM if b.lit == "pending" else (FRIEND if cold else Color("7393a3"))
	if b.def.relation == "pair":
		draw_dashed_line(b.pa,b.pb,Color(color,0.6),1,6)
		return
	if b.def.width>=8 and b.def.degree==1:
		var edge: Vector2 = (b.pb-b.pa).orthogonal().normalized()*b.def.width
		draw_line(b.pa,b.pb,Color(color,0.18),b.def.width*2.0)
		for side in [-1,1]:
			draw_line(b.pa+edge*side,b.pb+edge*side,Color(color,0.65),1.5)
	draw_line(b.pa,b.pb,Color(INK,0.6),minf(8,2*b.def.width))
	draw_line(b.pa,b.pb,color,2 if cold else 1)
	if b.lit != "spent": draw_dashed_line(b.pa,b.pb,Color.WHITE,1,4)
	for p in [b.pa,b.pb]:
		draw_circle(p,4,INK)
		draw_circle(p,2,color)

func _hop(job: Dictionary) -> void:
	if not game.exists(job.dest) or not game.exists(job.from) or not game.exists(job.via): return
	var progress: float = (game.tick-job.start)/float(job.due-job.start)
	var a := game.pos(job.from)
	var k := game.pos(job.dest)
	var at: Vector2
	if job.via > 0 and game.bodies[job.via].def.kind != "link":
		var joint := game.pos(job.via)
		at = a.lerp(joint,progress*2) if progress<0.5 else joint.lerp(k,progress*2-1)
		a = joint if progress>=0.5 else a
	else: at = a.lerp(k,progress)
	var dir := a.direction_to(at)
	if dir.is_zero_approx(): dir = a.direction_to(k)
	draw_line(at-dir*12,at,INK,8)
	draw_line(at-dir*12,at,WARM,5)
	draw_circle(at,3,Color.WHITE)
	if not dir.is_zero_approx():
		var edge := dir.orthogonal()*5
		draw_colored_polygon(PackedVector2Array([at+dir*7,at-dir*2+edge,at-dir*2-edge]),WARM)
	for i in ceili((1.0-progress)*3):
		var pip := k+Vector2((i-1)*6,-8)
		draw_circle(pip,3.4,INK)
		draw_circle(pip,2.2,WARM)

func _guides(at: Vector2,r: float,color: Color) -> void:
	for i in 8:
		var a := i*PI/4.0
		draw_arc(at,r,a-0.11,a+0.11,8,Color(color,0.60),1.5)

func _draw_cue(cue: Dictionary) -> void:
	var at: Vector2 = cue.pos
	var life: float = (cue.until-game.tick)/float(cue.length)
	if cue.has("ghost") and not reduced and not frames.has(cue.follow) and life>0.55:
		# Fast one-hit projectiles may retire in the same simulation tick.
		# A fading last pose marks their true impact without a live collider.
		var art: Dictionary = game.spell.art[cue.ghost-1]
		var size: float = art.size*art.scale/100.0
		var image: Texture2D = sheets[cue.ghost-1].impact[1].texture
		draw_texture_rect(image,Rect2(at-Vector2.ONE*size*0.5,Vector2.ONE*size),false,Color(1.45,1.38,1.24,(life-0.55)*1.7))
	match cue.kind:
		"prayer_cast":
			# Four short gold brackets at the caster, not a closed circle or
			# supposed hit radius. Motionless for reduced-motion players.
			var r:=23.0 if reduced else 21.0+9.0*(1.0-life)
			for i in 4:
				var axis:=Vector2.from_angle(PI/4.0+TAU*i/4.0)
				var across:=axis.orthogonal()
				var tip:=at+axis*r
				var mark:=PackedVector2Array([tip-across*5-axis*3,tip,tip+across*5-axis*3])
				draw_polyline(mark,Color(INK,life),4,true)
				draw_polyline(mark,Color(WARM,maxf(life,0.35)),2,true)
		"glow":
			var radius: float = game.world.foes.get(cue.target,{}).get("radius",12.0)+4.0
			var strength := minf(1.0,life*5.0)
			draw_circle(at,radius+3,Color(WARM,0.18*strength))
			draw_arc(at,radius,0,TAU,28,Color(WARM,strength),2.5)
			draw_arc(at,radius+3,0,TAU,28,Color(FRIEND,0.75*strength),1.5)
		"pulse","recolor","swell":
			var t := 0.5 if reduced else 1.0-life
			var color := Color(FRIEND if cue.kind=="recolor" else WARM,0.95*life)
			var radius := 10.0+(33.0 if cue.kind=="swell" else 19.0)*t
			draw_arc(at,radius,0,TAU,32,color,3)
			if cue.kind=="pulse": draw_arc(at,radius*0.64,0,TAU,32,Color(FRIEND,life),1.5)
		"shatter":
			var t := 0.4 if reduced else 1.0-life
			for i in (4 if reduced else 9):
				var d := Vector2.from_angle(i*TAU/(4 if reduced else 9)+0.17)
				var m := at+d*(10.0+t*(21.0+(i%3)*8.0))+Vector2.DOWN*(t*t*18.0)
				var n := d.rotated(t*(2 if i%2 else -3))
				draw_colored_polygon(PackedVector2Array([m+n*7,m-n*4+n.orthogonal()*3,m-n*3-n.orthogonal()*2]),Color(FRIEND if i%3 else WARM,life))
		"trail":
			var path: Array = cue.get("path",[])
			if path.size()<2 or reduced: draw_arc(at,10,0,TAU,16,Color(FRIEND,life),2)
			else:
				for i in range(1,path.size()):
					var weight := float(i)/path.size()
					draw_line(path[i-1],path[i],Color(FRIEND,weight*life),2+weight*4)
		"warning":
			var bearing: Vector2 = cue.bearing
			var across := bearing.orthogonal()
			for i in cue.count:
				var tip: Vector2 = at+bearing*(44+8*i+(0 if reduced else 8*(1-life)))
				var edge := PackedVector2Array([tip-bearing*8-across*7,tip,tip-bearing*8+across*7])
				draw_polyline(edge,Color(INK,life),6)
				draw_polyline(edge,Color(WARM,life),3)
		"shock":
			var bolt := PackedVector2Array([at+Vector2(8,-34),at+Vector2(-7,-12),at+Vector2(6,-14),at+Vector2(-6,9)])
			draw_polyline(bolt,Color("735fe9",life),7)
			draw_polyline(bolt,Color("fff0ac",life),3)
		"dash_motion":
			StatusArt.paint(self,StatusArt.sprint(cue.from,at,life,reduced))
		"beam":
			draw_line(cue.from,at,Color(FRIEND,0.65*life),2)
			draw_circle(at,5,Color(WARM,life))
		"rain","rays","confetti","ripples":
			var age := 0.42 if reduced else 1.0-life
			if cue.kind=="ripples":
				for j in (1 if reduced else 3):
					draw_arc(at,7.0+age*34+j*6,0,TAU,32,Color(FRIEND,life*0.8),2)
				return
			for j in (4 if reduced else 10):
				var direction := Vector2.from_angle(TAU*j/(4 if reduced else 10))
				var color := Color(WARM if j%2 else FRIEND,life)
				match cue.kind:
					"rain":
						var start := at+Vector2((j*23)%63-31,-48+((j*17)%24)+age*48)
						draw_line(start,start+Vector2(-2,8),color,2)
					"rays":
						draw_line(at+direction*(7+age*14),at+direction*(16+age*26),color,2)
					"confetti":
						var pt := at+direction*(8+age*(30+j%3*5))+Vector2(0,age*age*40-age*32)
						draw_line(pt,pt+direction.rotated(age*TAU)*5,color,3)
		"thread":
			if cue.has("child"):
				# An emitter can trigger a remote launch. Never draw a
				# projectile path back to it when the shot started elsewhere.
				if reduced:
					draw_circle(at,2,Color(WARM,life))
					return
				var heading: Vector2 = cue.direction
				var offset := heading.orthogonal()
				var front := at+heading*(5.0+5.0*(1.0-life))
				var tint := Color(WARM,life)
				for side in [-1,1]:
					var base: Vector2 = at+offset*side*5.0
					draw_line(base,front,Color(INK,life),4)
					draw_line(base,front,tint,2)
				draw_circle(at,2.0,Color(FRIEND,life))
				return
			if not frames.has(cue.parent): return
			var socket: Vector2 = frames[cue.parent].sockets.get("emit",game.pos(cue.parent))
			draw_line(socket,at,Color(FRIEND,life),2)
			draw_circle(socket,2,WARM)
		"search": _guides(at,cue.radius,Color("cabaff"))
		"burst":
			var opacity := 0.55 if reduced else life
			if cue.radius<=160: draw_circle(at,cue.radius,Color(WARM,0.08*opacity))
			draw_arc(at,cue.radius,0,TAU,60,Color(WARM,0.27+0.50*opacity),1.5)
		"heal":
			# A moving ally has an identity, even when several helpers
			# share the same position. A zero dose never creates this cue.
			if frames.has(cue.patient):
				var recipient: Dictionary = frames[cue.patient]
				at = recipient.get("portrait",recipient.at)
				if frames.has(cue.healer) and life>0.4:
					var source: Dictionary = frames[cue.healer]
					var start: Vector2 = source.get("portrait",source.at)
					draw_line(start,at,Color(FRIEND,life*0.65),2.0)
					var mark: Vector2 = at if reduced else start.lerp(at,minf(1.0,(1-life)*3))
					for axis in [Vector2.UP,Vector2.RIGHT]:
						draw_line(mark-axis*5,mark+axis*5,Color(INK,life),5)
						draw_line(mark-axis*4,mark+axis*4,Color(FRIEND,life),3)
			_label(at+Vector2(-12,-30-(0 if reduced else 18*(1.0-life))),"+%.1f" % cue.amount,FRIEND)
		"flash","rim":
			var radius := 14.0 if reduced else 6.0+(1-life)*14
			draw_arc(at,radius,0,TAU,16,Color(Color.WHITE,life),2)
			if cue.kind=="flash" and cue.get("trigger")=="hit" and not reduced:
				for i in 6:
					var axis := Vector2.from_angle(TAU*i/6+0.22)
					var tip := at+axis*(radius+life*(11 if i%2 else 17))
					var edge := at+axis*radius
					draw_line(edge,tip,Color(INK,life),4)
					draw_line(edge,tip,Color(WARM,life),2)
		"pull","push":
			StatusArt.paint(self,StatusArt.force(cue.kind,cue.from,at,life,reduced))

func _pips(point: Vector2, count: int, color: Color) -> void:
	for i in mini(count,5):
		var center := point + Vector2(5*i-10,0)
		draw_circle(center,3,INK)
		draw_circle(center,2,color)
	_label(point+Vector2(15,4),str(count),color)

func _label(at: Vector2, content: String, color: Color) -> void:
	var font := ThemeDB.fallback_font
	draw_string_outline(font,at,content,HORIZONTAL_ALIGNMENT_LEFT,-1,14,4,INK)
	draw_string(font,at,content,HORIZONTAL_ALIGNMENT_LEFT,-1,14,color)

func transformed_frame(state: Dictionary) -> Texture2D:
	var idx: int = state.art-1
	var elapsed: int = game.tick-state.start
	var frame := 0 if reduced else floori(elapsed*4.0/game.spell.art[idx].period)%4
	return sheets[idx].idle[frame].texture

# Shared and inspectable draw inputs: one mark per actual fulfilled state
# and recipient; reduced motion uses the same recognizable silhouette.
func status_mark_rows() -> Array:
	var result:Array=[]
	if game==null or game.stopped:return result
	var slow_seen:Dictionary={}
	for state in game.statuses.values():
		if state.kind!="slow" or state.target in slow_seen or not game.world.targetable(state.target):continue
		slow_seen[state.target]=true
		var foe:Dictionary=game.world.foes[state.target]
		result.append({"kind":"slow","target":state.target,"at":foe.pos,"radius":foe.radius,
			"geometry":StatusArt.persistent("slow",foe.pos,foe.radius,Vector2.ZERO,game.tick,reduced)})
	for state in game.holds.values():
		if state.kind not in ["charm","fear","panic","stun"] or not game.world.foes.has(state.target):continue
		var foe:Dictionary=game.world.foes[state.target]
		if foe.get("held",false) or foe.hp<=0:continue
		if state.kind=="stun":
			if not foe.get("stagger",false):continue
		elif foe.get("order","")!=state.kind:continue
		result.append({"kind":state.kind,"target":state.target,"at":foe.pos,"radius":foe.radius,"bearing":foe.direction,
			"geometry":StatusArt.persistent(state.kind,foe.pos,foe.radius,foe.direction,game.tick,reduced)})
	return result

func _state() -> void:
	var rows := {}
	for state in game.statuses.values():
		if not game.world.targetable(state.target): continue
		var at := game.pos(-state.target)
		match state.kind:
			"mark","streak","burn":
				if state.value:
					var offset: int = rows.get(state.target,0)
					_pips(at+Vector2(0,-24-offset*13),state.value,Color("99e562") if state.get("venom",false) else WARM if state.kind=="burn" else FRIEND)
					rows[state.target] = offset+1
			"slow":
				if state.get("wet",false):
					for j in 3:
						var drop := at+Vector2(-10+j*10,12+(4 if reduced else (game.tick+5*j)%12))
						draw_line(drop-Vector2(0,5),drop,Color("58e0ff"),2)
						draw_circle(drop,2.3,Color("58e0ff"))
					continue
	for state in game.holds.values():
		if state.kind in ["veil","lure"] and game.world.foes.has(state.target):
			draw_arc(state.last,10,0,TAU,18,Color(FRIEND,0.55),1.5)
			draw_dashed_line(game.world.foes[state.target].pos,state.last,Color(FRIEND,0.3),1.5,8.0)
		if state.kind in ["shrink","transfigure"] and game.world.foes.has(state.target):
			var point: Vector2 = game.world.foes[state.target].pos
			var time: float = (state.end-game.tick)/float(state.end-state.start)
			if state.kind=="transfigure":
				draw_texture_rect(transformed_frame(state),Rect2(point-Vector2.ONE*16,Vector2.ONE*32),false)
			var radius := 12 if state.kind=="shrink" else 21
			draw_arc(point,radius,-PI/2,-PI/2+TAU*time,24,WARM,1.5)
	for mark in status_mark_rows():StatusArt.paint(self,mark.geometry)
	for id in game.immunity:
		if game.exists(-id): draw_arc(game.pos(-id),19,0,PI,12,WARM,2)

func _react(owner_id: int,e: Dictionary,config: Dictionary) -> void:
	var payment: String = config.get("requires","any")
	if payment!="any" and payment not in e.get("applied",[]): return
	if e.kind=="recovery" and e.get("amount",0)<=0: return
	# Old and hand-built diagrams can also carry an emit cue. Do not
	# render the surviving source as shattered, even for those diagrams.
	if config.pattern=="shatter" and config.when=="emit" and config.get("anchor")=="actor" and game.exists(owner_id):
		config = config.merged({"pattern":"pulse"},true)
	var anchor: String = config.get("anchor","impact")
	var attach := 0
	var at: Vector2 = e.get("pos",Vector2.ZERO)
	if anchor=="actor":
		attach = owner_id
		at = game.pos(attach) if game.exists(attach) else e.get("actor_at",at)
	elif anchor=="parent":
		attach = config.parent
		if not attach or not game.exists(attach): return
		at = game.pos(attach)
	elif anchor=="recipient":
		if not e.has("recipient_at"): return
		at = e.recipient_at
	elif not e.has("pos"): return
	var length := 12 if config.pattern=="flash" else 20
	if not config.has("anchor"): length = 20
	var info := {"trigger":config.when,"source":owner_id,"target":e.get("target",0),
		"tick":game.tick,"anchor":anchor,"payment":payment}
	if attach:
		info.follow = attach
		if attach==owner_id and config.pattern in ["flash","recolor","swell","pulse"]: info.ghost = config.art
		if game.exists(attach) and config.pattern in ["flash","recolor","swell","pulse"]:
			highlights[attach] = {"pattern":config.pattern,"until":game.tick+12}
	if config.pattern=="glow":
		if not game.world.targetable(info.target): return
		info.guard = e.get("motion_guard","")
		at = game.world.foes[info.target].pos
		length = 60
		cues = cues.filter(func(c):return c.kind!="glow" or c.target!=info.target or c.source!=owner_id)
	if config.pattern=="trail": info.path = [at]
	_animate(owner_id,config.pose,15)
	_cue(config.pattern,{"pos":at},length,info)
