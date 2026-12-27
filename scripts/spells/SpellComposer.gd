extends RefCounted
## Translate one closed, relative composition into the same bodies, rules and
## effect ledger used by precision edits. No player words, RNG or run state.
## Each instance is one transaction. Never expose a partially built definition.
const C := preload("res://scripts/spells/SpellContract.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
const Layout := preload("res://scripts/spells/SpriteLayout.gd")
const Options := preload("res://scripts/spells/SpellOptions.gd")
const Choices := preload("res://scripts/spells/SpellChoices.gd")
const Utility := preload("res://scripts/spells/SpellUtility.gd")
const SELF := {"kind":"self"}
const SUBJECT := {"kind":"subject"}
const TEMP_STYLE := {"trail":"none","sound":"quiet","emphasis":"motion","fit":"direct","omissions":[]}
const LENGTH := {"brief":48,"medium":90,"lasting":150}
const RADII := {"small":48,"medium":76,"large":108}
const SPEED := {"slow":210,"normal":390,"fast":600}
const ROTATION := {"slow":120,"normal":210,"fast":330}
const TYPES := {"projectile":"shot","companion":"actor","field":"zone","ring":"zone","band":"zone",
	"trail":"zone","sweep":"blade","closing_sweep":"blade","thrust":"blade","pin":"point","span":"point","retrace":"shot"}
var _d := Compiler.blank()
var _nodes := []
var _problem := {}
var _part := "main"
var _used := {}
var _origins := {}
var _tracks := 0
var _mode := ""
var _slots := 0
var _slot := 0

func _fail(code: String, field: String, hint: String) -> void:
	if _problem.is_empty(): _problem = {"code":code,"field":_part+"."+field,"hint":hint}

static func cooldown(cadence: String) -> int:
	return 360 if cadence=="adaptive" else int(cadence.trim_suffix("s"))*60

static func _path(form: Dictionary, size: String, life: int, hits: int) -> Dictionary:
	var speed: int = SPEED[form.speed]
	var angular: int = ROTATION[form.speed]
	match form.path:
		"fixed","follow_owner","target_site","midpoint": return {"kind":"fixed"}
		"follow_behind","survey","fetch": return {"kind":"follow","speed":speed,"distance":RADII[size]}
		"straight","lob","fall","rise": return {"kind":"line","speed":speed}
		"homing": return {"kind":"seek","speed":speed,"turn":540,"reach":480}
		"bounce","homing_bounce","relay":
			return {"kind":"rebound","speed":speed,"turn":0 if form.path=="bounce" else 540,
				"reach":360,"legs":maxi(1,hits)}
		"return": return {"kind":"return","speed":speed,"age":floori(life*0.36)}
		"seek_return": return {"kind":"sortie","speed":speed,"turn":540,"reach":360,
			"out":floori(life*0.35),"back":floori(life*0.55)}
		"orbit","reverse_orbit","figure_eight","ellipse","widen_on_move","tighten_on_move","approach_orbit":
			return {"kind":"orbit","radius":RADII[size],"angular":-angular if form.path=="reverse_orbit" else angular,"approach":720 if form.path=="approach_orbit" else 0}
		"spiral": return {"kind":"spiral","radius":6,"angular":angular,
			"growth":{"slow":72,"normal":120,"fast":174}[form.speed]}
	return {}

func _body(part: Dictionary, art: int) -> Dictionary:
	var form: Dictionary = part.form
	var type: String = TYPES[form.kind]
	var tier: String = part.size
	var life: int = LENGTH[part.duration]
	if type=="point": return {"kind":type,"life":life,"art":art}
	var motion := {}
	var shape := {}
	if type=="blade":
		var active: int = {"brief":8,"medium":14,"lasting":22}[part.duration]
		life = active+10
		shape = {"kind":"sector","reach":{"small":64,"medium":96,"large":136}[tier],
			"angle":120 if form.kind=="sweep" else 15,"active":active,"windup":4,"recovery":6}
		motion = {"kind":"swing" if form.kind=="sweep" else "thrust"}
	else:
		motion = {"kind":"playback","track":_tracks} if form.kind=="retrace" else _path(form,tier,life,part.contact.get("hits",1))
		match form.kind:
			"band": shape = {"kind":"annulus","start":RADII[tier],"end":RADII[tier],"width":12}
			"ring": shape = {"kind":"annulus","start":6,"end":{"small":80,"medium":128,"large":168}[tier],"width":12}
			"trail": shape = {"kind":"strip","points":8,"width":{"small":6,"medium":12,"large":20}[tier]}
			"field": shape = {"kind":"disk","radius":RADII[tier]}
			"projectile","retrace": shape = {"kind":"disk","radius":C.SHOT_RADII[tier]}
			"companion": shape = {"kind":"disk","radius":{"small":9,"medium":15,"large":22}[tier]}
	return {"kind":type,"life":life,"art":art,"shape":shape,"path":motion,"loss":"expire","track":0}

func _rule(source: int, event: String, select: Dictionary, actions: Array, quota: int, opts := {}) -> void:
	var r := {"source":source,"event":event,"at":0,"tests":[],"select":select,"delay":0,
		"repeat":1,"gap":0,"each":1,"quota":quota,"policy":"event","rehit":0,"actions":actions}
	if _slot: r.branch = {"mode":_mode,"slot":_slot}
	_d.rules.append(r.merged(opts,true))
	_origins[_d.rules.size()] = _part

# Both the authoring comparison and the actual payload use this timing.
# Per-dose strength is determined solely by copies and paid hits, which
# are also compared on every parent and descendant.
static func doses(element: String) -> Dictionary:
	return {"ticks":4,"interval":15} if element=="venom" else {"ticks":3,"interval":12}

static func _strength(effect: Dictionary, uses: int) -> void:
	match effect.kind:
		"damage": effect.amount = clampi(floori(14.0/uses),1,12)
		"push","pull": effect.amount = 15 if uses<=3 else 10
		"slow": effect.amount = 25 if uses<=4 else 15
		"stun": effect.duration = 12 if uses<=3 else 6
		"fear","panic","charm","shrink","transfigure":
			effect.duration = Options.INFLUENCE[effect.kind][clampi(uses-2,0,2)]
		"burn": effect.amount = 2 if uses<=3 else 1

# Amounts are derived from the paid multiplicity, never parsed from prose.
# No selected effect or target is removed to balance an expensive combination.
func _payload(effects: Array, element: String, uses: int, locked_for := 0, groups := 0) -> int:
	var list := []
	var seen := {}
	for name in effects:
		if seen.has(name):
			_fail("DUPLICATE_EFFECT","effects","Choose each effect once. Increase hits for more applications.")
			return 0
		seen[name] = true
		match name:
			"damage","push","pull","stun","fear","panic","charm","shrink","transfigure":
				list.append({"kind":name})
			"slow": list.append({"kind":"slow","duration":24})
			"hold": list.append({"kind":"hold","duration":30})
			"burn":
				# Identical copies bound to one foe refresh the same clock.
				# Keep it through the last possible contact so it cannot
				# expire and restart. Other recipients remain independent.
				var schedule := doses(element)
				var life := 1+maxi(locked_for,schedule.ticks*schedule.interval)
				_d.channels.append({"scope":"victim","type":"status","cap":1,"life":life,"stack":"target","loss":"time"})
				list.append(schedule.merged({"kind":"burn","channel":_d.channels.size()}))
	for effect in list: _strength(effect,groups if effect.kind=="burn" and locked_for else uses)
	if seen.has("push") and seen.has("pull"):
		_fail("IMPULSE_CONFLICT","effects","Choose push or pull on one contact. Put an opposite force on a later reaction.")
		return 0
	_d.payloads.append({"recipient":"enemy","element":element,"scale":100,"extra":0,"share":0,
		"neighbors":0,"group":0,"leech":0,"bank":0,"effects":list})
	return _d.payloads.size()

static func _apply(id: int) -> Dictionary:
	return {"kind":"apply","origin":"source","payload":id}

func _contact(node: Dictionary, spec: Dictionary) -> void:
	var b: Dictionary = _d.bodies[node.id-1]
	if spec.kind=="passive": return
	if b.kind=="point":
		_fail("PIN_SENSOR","contact","Pins are anchors. Choose passive and connect them, or use a field to contact enemies.")
		return
	_used[node.id] = true
	if spec.kind=="intercept":
		if b.kind not in ["actor","zone"] or b.shape.kind!="disk":
			_fail("INTERCEPT_SHAPE","contact","Use intercept on a companion or a disk field.")
			return
		_rule(node.id,"catch",SELF,[{"kind":"phase","ref":"source","value":1}],spec.shots*node.count,
			{"each":spec.shots,"tests":[{"kind":"shot","max_hp":16}]})
		return
	if spec.kind=="capture" and b.kind!="actor":
		_fail("HOLD_CARRIER","contact","Capture needs a companion to carry the foe.")
		return
	var hits: int = spec.get("hits",1)
	var uses: int = node.count*hits
	var packet := _payload(spec.get("effects",["damage"] if spec.kind=="drain" else ["hold"]),
		spec.get("element","neutral"),uses,b.life if b.get("only_victim",false) else 0,node.get("groups",node.count))
	if not _problem.is_empty(): return
	node.packet = packet
	node.hits = hits
	if node.has("force"):
		for effect in _d.payloads[packet-1].effects:
			if effect.kind in ["push","pull"]: effect.amount = node.force
	var opts := {"each":hits,"policy":"once"}
	if node.has("condition"): opts.condition = node.condition
	if spec.kind=="repeat":
		opts.policy = "interval"
		opts.rehit = 12
	if spec.kind=="capture": opts.tests = [{"kind":"ordinary"}]
	if spec.kind=="drain":
		if not Options.returns(b):
			_fail("NO_RETURN","contact","Drain requires a return or seek_return path to bring healing back.")
			return
		_d.channels.append({"scope":"instance","type":"bank","cap":40,"life":b.life,"stack":"target","loss":"time"})
		_d.payloads[packet-1].bank = _d.channels.size()
		_d.payloads[packet-1].leech = 25
		_rule(node.id,"return",SELF,[{"kind":"settle","channel":_d.channels.size()}],node.count)
		opts.tests = [{"kind":"leg","value":"out"}]
	if b.get("path",{}).get("kind")=="rebound" and hits<2:
		_fail("BOUNCE_COUNT","contact.hits","Choose at least two hits for a bounce, or choose homing for one target.")
		return
	_rule(node.id,"cross" if node.get("cross_only",false) else "contact",SUBJECT,[_apply(packet)],uses,opts)
	node.payment_rule = _d.rules.size()

# Nominal copies and hit limits are execution reservations. A locked
# ancestor can cap the number of payments without removing a single
# contact trigger. Reuse the price analysis before assigning final doses.
# Raw precision packets and explicit force distances never enter this pass.
func _settle_strengths() -> void:
	if not _d.bodies.any(func(b):return b.get("only_victim",false) or b.get("recipient")=="same_foe"): return
	if not Compiler._validate(_d,true).is_empty(): return
	var graph := Compiler.Graph.check(_d,true,false)
	if graph.has("code"): return
	var ledger := Compiler.Budget.new()
	if not ledger.analyze(_d,graph,true).is_empty(): return
	for node in _nodes:
		if not node.has("payment_rule"): continue
		var id: int = node.payment_rule
		var path: Vector2i = ledger.reachable.get(id,Vector2i.ZERO)
		if not path.x: continue
		for e in _d.payloads[node.packet-1].effects:
			if e.kind in ["push","pull"] and node.has("force"): continue
			var uses := path.x
			if e.kind=="burn": uses = ledger.delivery.streams(id,node.packet,path.x)
			elif e.kind=="slow": uses = C.ceil_div(ledger.delivery.slow_ticks(id,e.duration,path.x),e.duration)
			elif e.has("duration"): uses = ledger.delivery.controls(id,e,path.x)
			_strength(e,maxi(1,uses))

# One appearance decision per reaction. The sketch always owns the main
# drawing. Parts cannot carry contradictory extra tints or figures.
func _drawing(look: Dictionary) -> int:
	if look.kind=="reuse": return 1
	var drawing: Dictionary
	if look.kind=="figure":
		var fitted := Layout.layout(look)
		if fitted.has("code"):
			_problem = fitted
			return 1
		drawing = fitted.drawing
	elif look.kind=="accent":
		var palette: String = _d.drawings[0].palette if look.palette=="inherit" else look.palette
		drawing = Layout.accent(look.shape,palette)
	else:
		drawing = _d.drawings[0].duplicate(true)
		drawing.palette = look.palette
	var previous: int = _d.drawings.find(drawing)
	if previous>=0: return previous+1
	_d.drawings.append(drawing)
	return _d.drawings.size()

func _emit(part: Dictionary, look: Dictionary, parent: Dictionary, when: String) -> void:
	var form: Dictionary = part.form
	if form.kind in ["closing_sweep","span"]:
		part = part.duplicate(true)
		part.copies = 2
	var extra := Options.group(part.options)
	if extra.has("code"):
		_fail(extra.code,"options",extra.hint)
		return
	if extra.has("cross_only") and form.kind!="span":
		_fail("CROSSING","options","Use cross_only on a line between two posts.")
		return
	if form.kind=="span":
		# An on-cast span is already fixed to the world at its launch.
		# Accept that redundant setting only where the frame is identical.
		if when=="on_cast" and not extra.has("axis_site") and extra.get("attach",{}).get("to")=="ground":
			extra.erase("attach")
		if part.contact.kind!="touch":
			_fail("PAIR_ACTION","contact","Span joins two grounded posts. Choose touch with actual effects on the line. For passive posts use pin and connections. Each on_spawn reaction fires from BOTH posts.")
			return
		var unsupported := extra.keys().filter(func(k):return k not in ["delay","only_if","art_extent","choice","push_direction","force","cue","placement","axis_site","cross_only"])
		if not unsupported.is_empty() or extra.get("push_direction",{}).get("basis","away_from_owner")!="away_from_owner":
			if unsupported.is_empty(): unsupported.append("push_direction")
			_fail("PAIR_ACTION","options","Remove "+", ".join(unsupported)+" from the fixed pair. Only an outward push from the hero works on a span. Preserve the line’s touch effects.")
			return
	if extra.has("choice"):
		if not parent.is_empty():
			_fail("CHOICE_ROOT","options","Put choice on main only. Each other on_cast part becomes an alternative.")
			return
		_mode = extra.choice.mode
	if _mode!="":
		if when=="on_cast":
			_slots += 1
			_slot = _slots
		else: _slot = parent.slot
	if form.kind=="retrace":
		if when!="on_expiry" or parent.is_empty() or parent.count!=1 or part.copies!=1 or _tracks>=2:
			_fail("RETRACE_SOURCE","form","Retrace one body at its expiry with one copy. At most two tracks.")
			return
		var writer: Dictionary = _d.bodies[parent.id-1]
		if writer.get("track",-1)!=0 or writer.path.kind=="playback" or writer.life>120:
			_fail("RETRACE_LENGTH","form","Choose one brief or medium moving source without another recording.")
			return
		_tracks += 1
		writer.track = _tracks
	var body := _body(part,_drawing(look))
	if not _problem.is_empty(): return
	if extra.has("region"):
		if form.kind!="field" or part.contact.kind=="intercept":
			_fail("REGION","options","Use inside or outside on a disk field with foe contact.")
			return
		body.region = extra.region.side
		if body.region=="outside": body.shape.radius += Options.BELT
	if extra.has("home"):
		if extra.home.turn=="paid_hit" and part.contact.kind in ["passive","intercept"]:
			_fail("RETURN_HIT","contact","This turn needs its own effect on an enemy. Use a timed return for a passive emitter.")
			return
		if extra.home.destination=="launch" and part.contact.kind=="drain":
			_fail("RETURN_BANK","contact","Drain delivers life to the hero. Return to the hero or choose a different contact effect.")
			return
		body.home = extra.home
	if extra.has("then"): body.steps = extra.then
	if extra.has("guidance"): body.guidance = extra.guidance
	elif Options.seeks(body) and part.aim in ["strongest","largest","smallest"] and extra.get("attach",{}).get("to")!="victim_only":
		body.guidance = {"order":part.aim,"contact":"any"}
	if extra.has("axis_site"):
		if when!="on_cast" or part.aim!="nearest" or extra.has("delay") or extra.has("attach") or extra.has("placement") or not (
			form.kind=="span" or (form.kind in ["field","ring","band","companion","projectile"] and form.path=="fixed" and part.copies==1)):
			_fail("SITE_FRAME","options","Choose one fixed disk, ring or pair on cast. Aim at nearest, without delay or offset.")
			return
		body.axis_site = extra.axis_site.where
	if extra.has("winding"):
		if body.get("path",{}).get("kind") not in ["orbit","spiral"] or form.path=="figure_eight":
			_fail("WINDING","options","Use one direction on a circular, elliptical or spiral path.")
			return
		var rate := absi(body.path.angular)
		body.path.angular = rate if extra.winding.turn=="clockwise" else -rate
	if extra.has("walls"): body.walls = extra.walls
	if extra.has("ramp"):
		body.ramp = extra.ramp.duplicate()
		if body.kind=="blade" and body.ramp.stat=="radius": body.ramp.stat = "reach"
		if body.ramp.stat=="reach" and (when!="on_cast" or part.copies!=1 or extra.has("delay")):
			_fail("STREAK_SINGLE","options","Use one sweep or thrust at cast, without a delay. Its next attack inherits the earned reach.")
			return
	if extra.has("vitality"): body.vitality = extra.vitality.hp
	if extra.has("cue"): body.cue = extra.cue
	if extra.has("fear_center"):
		if "fear" not in part.contact.get("effects",[]):
			_fail("FEAR_ORIGIN","contact","Object-centered fear requires a fear contact effect on this part.")
			return
		body.fear_center = extra.fear_center.reference
	if extra.has("art_extent"): body.art_extent = extra.art_extent.percent
	_d.bodies.append(body)
	var id: int = _d.bodies.size()
	var utility := Utility.assign(body,extra)
	if utility.has("code"):
		_fail(utility.code,"options",utility.hint)
		return
	if body.has("utility"): _used[id] = true
	if body.has("vitality"): _used[id] = true
	var path: String = form.get("path","")
	if path in Options.Geometry.FLIGHTS: body.flight = path
	if path=="target_site": body.at_site = true
	if path=="midpoint": body.at_center = true
	if path=="survey": body.visits = 2
	if path=="fetch": body.fetch = true
	if path in ["ellipse","figure_eight"]: body.curve = path
	if form.kind=="band": body.band = true
	if path in ["widen_on_move","tighten_on_move"]:
		body.orbit_shift = "out" if path=="widen_on_move" else "in"
	if path=="relay":
		if form.kind not in ["projectile","companion"] or part.contact.kind not in ["touch","repeat"] or part.contact.hits<2:
			_fail("RELAY","contact","Relay between foes using a projectile or companion with touch and 2-4 hits. It pauses on each recipient.")
			return
		body.handoff = 12
		body.guidance = {"order":body.get("guidance",{}).get("order","nearest"),"contact":"locked"}
	var action := {"kind":"create","body":id,"at":"impact","frame":"world",
		"heading":{"cursor":"aim","movement":"move","backward":"move","away":"nearest","forward":"tangent"}.get(part.aim,part.aim),
		"angle":8 if part.aim in ["away","backward"] else 0,"offset":0,"count":part.copies,"spread":0,"exclude":false}
	if part.copies>1 and part.aim!="radial": action.spread = 40
	if part.aim in ["up","right","down","left"]:
		action.heading = "radial"
		action.angle = {"up":12,"right":0,"down":4,"left":8}[part.aim]
	if part.copies>1 and (path in ["fixed","follow_owner","follow_behind"] or body.kind=="point"): action.offset = 36
	if extra.has("placement"):
		if when=="convert_defeat" or form.kind=="retrace":
			_fail("FIXED_ORIGIN","options","A conversion and a retrace already have a fixed starting point. Remove placement.")
			return
		action.offset = extra.placement.offset
		if extra.placement.spacing in ["row","column"]:
			if part.copies<2:
				_fail("FORMATION","copies","Rows and columns need two or three copies.")
				return
			body.layout = extra.placement.spacing
			action.spread = 0
		elif part.copies>1:
			action.spread = {"circle":0,"wide":120,"normal":action.spread}[extra.placement.spacing]
	if form.kind=="span":
		# The layer between these two anchors owns the contact. Its
		# separate body is appended after the actor index space is sealed.
		body.layout = "span"
		action.offset = 88 if extra.has("placement") else 0
		action.spread = 0
	if form.kind=="closing_sweep":
		body.hinge = true
		body.path.kind = "swing"
		body.shape.angle = 60
		action.spread = 0
	if part.aim=="between_foes":
		if form.kind!="field" or path!="fixed" or part.copies!=1 or extra.has("attach") or action.offset:
			_fail("PAIR_CENTER","aim","Use one fixed field with no offset or attachment. Touch 2 foes for a joint effect.")
			return
		body.pair_center = true
		action.heading = "nearest"
	if path in ["follow_owner","follow_behind","survey","fetch","orbit","reverse_orbit","figure_eight","ellipse","widen_on_move","tighten_on_move","spiral"] or body.kind=="blade":
		action.frame = "owner"
	if path in ["follow_owner","follow_behind","survey","fetch"]: action.at = "owner"
	var source := 0
	var event := "cast"
	var opts := {}
	var calls := 1
	var last := 0
	var origin_end := 0
	if when=="on_cast":
		if action.heading in ["nearest","strongest","largest","smallest"]: _d.cast.requires_target = true
	else:
		_used[parent.id] = true
		source = parent.id
		calls = parent.count
		last = parent.last
		var owner: Dictionary = _d.bodies[parent.id-1]
		origin_end = parent.last+owner.life
		match when:
			"on_spawn":
				# Unlike another on_cast, inherit this instance, position,
				# condition and mode. Each actual parent emits exactly once.
				event = "spawn"
			"enemy_closing","group_closing":
				if owner.kind not in ["zone","actor"] or owner.shape.kind!="disk":
					_fail("ALARM_SENSOR","when","Detect approaching enemies with a disk area or familiar. Use first_touch to detect a collision.")
					return
				event = "alarm" if when=="enemy_closing" else "surrounded"
				last += owner.life
			"on_meeting":
				if _nodes.size()<2:
					_fail("NO_PEER","when","Create two disk forms before reacting to a meeting. One must travel to the other.")
					return
				var other: Dictionary = _nodes.front() if parent.id==_nodes.back().id else _nodes.back()
				if other.slot!=parent.slot:
					_fail("CROSS_CHOICE","when","Both meeting parts must exist on the same cast. Use together.")
					return
				_used[other.id] = true
				event = "meet"
				opts.peer = other.id
				last += owner.life
			"on_miss":
				if not parent.get("packet",0):
					_fail("NO_STRIKE","when","Only an actor with a real enemy effect can miss. Use on_expiry for a timer.")
					return
				event = "miss"
				last += owner.life
			"on_touch":
				if owner.kind=="point":
					_fail("NO_CONTACT","when","A pin cannot touch a foe. Choose a moving body or another event.")
					return
				event = "contact"
				last += owner.life
				if form.kind=="trail" and path=="fixed":
					action.at = "subject"
					action.frame = "subject"
					action.exclude = true
				elif form.kind=="projectile": action.exclude = true
			"on_slam":
				if not parent.get("impulse",false):
					_fail("NO_FORCE","when","A slam needs a push or pull on the parent. Use on_wall when the body itself touches the boundary.")
					return
				event = "slam"
				source = -parent.packet
				opts.each = parent.hits
				calls *= parent.hits
				last += owner.life
			"on_hit","sometimes_on_hit":
				if not parent.get("packet",0) or not parent.get("hits",0):
					_fail("NEED_HITS","when","A paid hit needs a touch, repeat, capture or drain on its parent. Use on_touch for a passive sensor.")
					return
				event = "hit"
				source = -parent.packet
				opts.each = parent.hits
				calls *= parent.hits
				last += owner.life
				if when=="sometimes_on_hit": opts.one_in = 2
				if form.kind=="projectile": action.exclude = true
			"on_second_hit","on_third_hit","on_fourth_hit","on_last_hit":
				var index: int = {"on_second_hit":2,"on_third_hit":3,"on_fourth_hit":4,"on_last_hit":maxi(parent.get("hits",0),1)}[when]
				if parent.get("hits",0)<index or not parent.get("packet",0):
					_fail("NEED_HITS","when","Allow at least %d paid hits on the parent. Repeat can hit the same foe."%index)
					return
				event = "hit"
				source = -parent.packet
				if index>1: opts.hit_number = index
				last += owner.life
			"nearby_defeat","nearby_birth":
				if owner.kind in ["point","blade"] or owner.shape.kind!="disk":
					_fail("LOCAL_SENSOR","when","Use a disk field, companion or projectile. Only ordinary foes within the parent's reach count.")
					return
				# A local receipt can come from another weapon. It supplies a
				# position, never a second kill reward or a live death target.
				event = "arena_death" if when=="nearby_defeat" else "arena_birth"
				last += owner.life
			"on_defeat","convert_defeat":
				if not parent.get("packet",0) or not parent.damaging:
					_fail("NO_DAMAGE","when","A defeat needs damage or burn on the parent. Use on_touch for contact alone.")
					return
				event = "death"
				source = -parent.packet
				calls *= parent.hits
				opts.each = parent.hits
				last += owner.life+parent.tail
				if when=="convert_defeat":
					if body.kind!="actor" or part.copies!=1:
						_fail("CONVERSION","form","Convert a defeat into one companion per defeated foe.")
						return
					action = {"kind":"convert","body":id}
			"on_expiry":
				event = "expire"
				last += owner.life
				if form.kind=="retrace":
					body.life = owner.life
					action.heading = "tangent"
					opts.delay = 6
					last += opts.delay
			"on_destroyed":
				if not owner.has("vitality"):
					_fail("NO_HEALTH","when","Give the parent companion vitality for lethal damage, or use on_expiry for timeout.")
					return
				event = "destroyed"
				last += owner.life
			"on_blocked":
				if owner.get("utility",{}).get("kind") not in Utility.DRIVES:
					_fail("NO_DASH","when","Use on_blocked after dash, glide or recoil. For a projectile hitting the arena wall use on_wall.")
					return
				event = "blocked"
				last += Utility.duration(owner.utility)
			"on_visit":
				if not owner.has("visits"):
					_fail("VISIT_PARENT","when","on_arriving needs a visit_defeat_sites parent. For an immediate reaction choose nearby_death.")
					return
				event = "visited"
				opts.each = owner.visits
				calls *= owner.visits
				last += owner.life
			"on_lap","on_lap_body":
				if owner.get("path",{}).get("kind")!="orbit" or owner.has("curve") or owner.life*absi(owner.path.angular)<360*60:
					_fail("NO_LAP","when","Use orbit_hero, orbit_foe or orbit_parent for a full turn. Choose lasting, no contact to spend it prematurely.")
					return
				event = "lap"
				last += owner.life
			"on_reclaim":
				if extra.has("delay") or extra.get("attach",{}).get("to")=="source":
					_fail("RECLAIM_TIME","options","A recovered form is removed. React immediately and do not attach to that parent.")
					return
				event = "reclaim"
				owner.recoverable = true
				last += owner.life
			"on_land":
				if not owner.has("flight"):
					_fail("NO_FLIGHT","when","Choose lob or fall on the parent for on_land. on_touch reacts to an enemy.")
					return
				event = "land"
				last += 42
			"on_wall":
				if not owner.has("walls"):
					_fail("NO_WALL","when","Give the parent walls on a straight path. Enemy bounce does not reflect off walls.")
					return
				event = "wall"
				opts.each = 1+owner.walls.bounces
				calls *= opts.each
				last += owner.life
			"on_first_block":
				if owner.get("utility",{}).get("kind") in ["barrier","refill_barrier","guard_helper"]: event = "absorb"
				elif parent.contact=="intercept": event = "phase"
				else:
					_fail("NO_BLOCK","when","Use a barrier to absorb an incoming hit or intercept to catch a shot.")
					return
				last += owner.life
			"on_release":
				if parent.contact!="capture":
					_fail("NO_CAPTURE","when","Only a companion with capture releases a foe.")
					return
				event = "release"
				last += owner.life
			"on_return":
				if not Options.returns(owner):
					_fail("NO_RETURN","when","Use return or seek_return on the parent, or choose another event.")
					return
				event = "return"
				last += owner.life
			"after_half_second","drop_three","drop_five":
				event = "timer"
				var times: int = {"after_half_second":1,"drop_three":3,"drop_five":5}[when]
				var gap := 30 if times==1 else floori(owner.life/float(times+1))
				if gap<6 or times*gap>owner.life:
					_fail("TIMER_LIFE","when","The parent must last long enough for this sequence. Choose a longer duration or fewer drops.")
					return
				opts = {"at":gap,"gap":gap if times>1 else 0,"repeat":times}
				calls *= times
				last += times*gap
	var select := SELF
	if extra.has("delay"):
		var ticks: int = extra.delay.ticks
		last += ticks-opts.get("delay",0)
		opts.delay = ticks
	if extra.has("attach"):
		var to: String = extra.attach.to
		if body.kind=="point" or form.kind=="retrace" or action.kind!="create":
			_fail("ATTACH_FORM","options","Use attach on moving bodies, fields or blades, not pins, conversions or retraces.")
			return
		if to=="source" and (source<=0 or event in ["expire","destroyed","return","release","miss"]):
			_fail("ATTACH_SOURCE","options","Choose a living parent such as on_touch or drop_three, or attach to ground.")
			return
		if to=="until_pickup":
			body.recoverable = true
			action.frame = "world"
			action.at = "impact"
		elif to=="launch_from_owner":
			action.frame = "world"
			action.at = "owner"
		elif to in ["victim","victim_only"]:
			if when=="on_cast":
				select = {"kind":"near","body":0,"order":part.aim if part.aim in ["strongest","largest","smallest"] else "nearest","radius":480,"limit":1}
				action.frame = "target"
				_d.cast.requires_target = true
			elif event in ["contact","hit","slam","release","alarm","surrounded","lap"]:
				action.frame = "subject"
			else:
				_fail("ATTACH_VICTIM","options","Attach to a victim on_cast or on_touch, while the target is alive.")
				return
			action.at = action.frame
			action.exclude = false
			if to=="victim_only": body.only_victim = true
		else:
			action.frame = "world" if to=="ground" else to
			action.at = "impact" if to=="ground" else to
			if form.kind=="trail": action.exclude = false
	if when=="on_lap_body":
		# The lap event position is the pivot. An immediate launch may
		# instead use the orbiting body. A delay or alternate anchor would
		# silently move that site, so never admit either as this option.
		if action.get("at")!="impact" or action.frame!="world" or opts.get("delay",0) or action.offset or body.has("layout") or \
				body.has("at_site") or body.has("at_center") or body.has("pair_center") or body.has("axis_site"):
			_fail("LAP_SITE","options","Launch immediately from the moving body with no offset or attachment. Use a free shot, seeker or fixed disk.")
			return
		action.at = "source"
	if path=="approach_orbit":
		if when!="on_cast" or action.frame!="target" or action.offset!=0 or body.has("layout"):
			_fail("APPROACH_ORBIT","aim","Use orbit on cast, attached to one victim without an offset or row.")
			return
		if part.copies>1: action.spread = 0
		action.at = "owner"
	if part.aim in ["same_foe","another_foe"]:
		if event not in ["contact","hit","slam","release","alarm","surrounded","lap"] or action.kind!="create" or body.kind not in ["zone","actor","shot","blade"]:
			_fail("FOLLOWUP_TARGET","aim","Use same_foe or another_foe on a hit or touch reaction. At cast choose nearest or strongest.")
			return
		if part.aim=="same_foe" and body.path.kind=="rebound":
			_fail("FOLLOWUP_TARGET","aim","A rebound changes targets. Choose homing for the same foe.")
			return
		if part.aim=="another_foe" and action.frame=="subject":
			_fail("FOLLOWUP_FRAME","options","Remove the victim attachment to leave the original foe.")
			return
		body.recipient = part.aim
		action.heading = "tangent" if part.aim=="same_foe" else "nearest"
		action.exclude = part.aim=="another_foe"
		if Options.seeks(body): body.guidance = {"order":body.get("guidance",{}).get("order","nearest"),"contact":"locked"}
	if body.has("flight"):
		if Options.Geometry.action(body,action)!="":
			_fail("FLIGHT_AIM","aim","Aim lob or fall at cursor, nearest, strongest or an impact victim. Remove placement and attachment.")
			return
		action.spread = 0
	if body.has("walls") and action.get("frame")!="world":
		_fail("WALL_FRAME","options","A wall collision requires free motion. Remove the moving attachment.")
		return
	if extra.has("cue"):
		var marker: String = extra.cue.when
		var applies := {"absorb":"barrier","blocked":"dash","retrieve":"retrieve"}
		if body.get("utility",{}).get("kind") in ["refill_barrier","guard_helper"]: applies = {"blocked":"dash"}
		if body.get("utility",{}).get("kind") in Utility.DRIVES: applies.erase("blocked")
		if applies.has(marker) and body.get("utility",{}).get("kind")!=applies[marker]:
			_fail("CUE_EVENT","options","Choose "+applies[marker]+" to use this cue, or react to spawn instead.")
			return
		if (marker in ["turn","return"] and not Options.returns(body)) or \
				(marker=="wall" and not body.has("walls")) or \
				(marker in ["destroyed","wound"] and not body.has("vitality")) or \
				(marker=="acquire" and not Options.seeks(body)) or \
				(marker=="catch" and part.contact.kind!="intercept") or \
				(marker=="crossing" and not extra.has("cross_only")) or \
				(marker=="land" and not body.has("flight")) or \
				(marker=="visited" and not body.has("visits")) or \
				(marker in ["hit","crossing"] and part.contact.kind in ["passive","intercept"]):
			_fail("CUE_EVENT","options","Choose an event this body can produce. Spawn and retire work for any body.")
			return
	if calls>64 or calls*part.copies>C.ROOT.live:
		_fail("MULTIPLICITY","copies","Too many descendants. Reduce copies or use a single reaction.")
		return
	var effects: Array = part.contact.get("effects",[])
	var periodic := doses(part.contact.get("element","neutral"))
	var node := {"id":id,"slot":_slot,"last":last,"origin_end":origin_end,"count":calls*part.copies,"groups":calls,"field":_part,
		"impulse":"push" in effects or "pull" in effects,
		"contact":part.contact.kind,"damaging":"damage" in effects or "burn" in effects or part.contact.kind=="drain",
		"tail":periodic.ticks*periodic.interval if "burn" in effects else 0}
	if extra.has("push_direction"):
		if "push" not in effects:
			_fail("FORCE_AXIS","options","Select push for this direction. Pull always pulls toward the actor.")
			return
		if form.kind=="span": node.axis = extra.push_direction.basis
		else: body.push_direction = extra.push_direction.basis
	if extra.has("force"):
		if not node.impulse:
			_fail("NO_FORCE","options","Force tunes an existing push or pull. Add one to the contact effects or remove force.")
			return
		node.force = extra.force.distance
	if extra.has("only_if"):
		var guard: Dictionary = extra.only_if
		if guard.on=="hit":
			if part.contact.kind in ["passive","intercept"]:
				_fail("NEED_CONTACT","options","For a passive or intercept body, use a creation condition.")
				return
			node.condition = guard.test
		else:
			if guard.test in Choices.FOE and event not in ["contact","hit","slam","alarm","surrounded"] and select.kind!="near":
				_fail("NEED_VICTIM","options","A foe condition needs a hit, on_touch or an attached victim. Player and area conditions can guard any creation.")
				return
			opts.condition = guard.test
	var creation := [action]
	# A retired emitter cannot start another sibling on this contact.
	# Keep the legal ordering (emissions, then one retirement) available.
	if event=="contact":
		for earlier in _d.rules:
			if earlier.source!=source or earlier.event!="contact": continue
			if earlier.has("condition") and earlier.condition!=opts.get("condition",""): continue
			if earlier.actions.any(func(op):return op.kind=="retire" and op.ref=="source"):
				_fail("COMPETING_RETIREMENTS","when","Emit siblings before the final replacement, or use one split_source.")
				return
	if extra.has("split_source"):
		# Reuse the normal atomic create and retire actions. Descendant
		# count, work, payload uses and quota are priced for every copy.
		if when!="on_touch" or extra.has("replace_source") or action.kind!="create" or action.count not in [2,3] or \
				action.offset or opts.get("delay",0) or action.at!="impact" or action.frame!="world" or \
				body.kind!="shot" or path!="straight" or part.aim!="radial" or action.spread or body.has("layout"):
			_fail("SPLIT_SOURCE","options","Split on touch into two or three radial straight projectiles at impact. No layout, delay or second replacement.")
			return
		action.exclude = true
		creation.append({"kind":"retire","ref":"source"})
	elif extra.has("replace_source"):
		# A replacement is one simultaneous transaction. Keep the old
		# instance if no legal successor could be made at contact. Expiry
		# already removes a parent at the end of its normal lifetime.
		if when not in ["on_expiry","on_touch"] or action.kind!="create" or action.count!=1 or action.offset or opts.get("delay",0) or \
				action.at!="impact" or action.frame!="world" or body.kind not in ["shot","actor","zone"] or \
				body.has("at_site") or body.has("flight") or body.has("at_center") or body.has("pair_center") or body.has("axis_site"):
			_fail("REPLACEMENT","when","Replace one parent in place after a pause or on contact. No offset or delay.")
			return
		action.exclude = false
		if when=="on_touch": creation.append({"kind":"retire","ref":"source"})
	_rule(source,event,select,creation,calls,opts)
	_nodes.append(node)
	if form.kind=="span":
		if node.count!=2:
			_fail("PAIR_REPEATED","copies","Place one pair per cast. Repeated emissions would mix endpoints.")
			return
		node.span = part.contact
		node.cross_only = extra.has("cross_only")
		return
	_contact(node,part.contact)

func _span(node: Dictionary) -> void:
	_part = node.field
	_slot = node.slot
	_used[node.id] = true
	var pin: Dictionary = _d.bodies[node.id-1]
	var id: int = _d.bodies.size()+1
	var link := {"kind":"link","art":pin.art,"life":pin.life,"group":1,
		"width":10,"span":164,"degree":1,"relation":"both","sense_until":0}
	if node.has("axis"): link.push_direction = node.axis
	# A crossing is a payment by the segment, never a hit by either post.
	if pin.has("cue") and pin.cue.when in ["hit","crossing"]:
		link.cue = pin.cue
		pin.erase("cue")
	_d.bodies.append(link)
	_rule(node.id,"spawn",{"kind":"near","body":node.id,"order":"nonadjacent","radius":164,"limit":1},
		[{"kind":"link","body":id,"a":"source","b":"target"}],1)
	var segment := {"id":id,"count":1,"cross_only":node.cross_only}
	for field in ["force","condition"]:
		if node.has(field): segment[field] = node[field]
	_contact(segment,node.span)

# Join existing instances of any chosen type. A connection is independent of
# how its endpoints were created. A pulse requires live edges at every hop.
func _join(spec: Dictionary) -> void:
	var node: Dictionary = _nodes[0] if spec.among=="main" else _nodes.back()
	_slot = node.slot
	if node.count<2:
		_fail("NEED_INSTANCES","among","Join at least two copies. Emit several bodies or use drop_three or drop_five.")
		return
	if spec.crossing.is_empty() and spec.pulse.is_empty():
		_fail("NO_LINK_EFFECT","crossing","Choose a crossing effect or a pulse, or omit the connection.")
		return
	var b: Dictionary = _d.bodies[node.id-1]
	var limit: int = spec.neighbors
	var edges: int = (node.count-1)*limit
	if edges>C.ROOT.links:
		_fail("OVER_LINKS","neighbors","Reduce neighbors or the number of emitted bodies.")
		return
	_used[node.id] = true
	var link: int = _d.bodies.size()+1
	_d.bodies.append({"kind":"link","art":b.art,"life":b.life,"group":1,"width":4,"span":240,
		"degree":4,"relation":"both","sense_until":0})
	_rule(node.id,"spawn",{"kind":"near","body":node.id,"order":"nonadjacent","radius":240,"limit":limit},
		[{"kind":"link","body":link,"a":"source","b":"target"}],edges)
	if not spec.crossing.is_empty():
		var payload := _payload(spec.crossing,spec.element,edges)
		if not _problem.is_empty(): return
		_rule(link,"cross",SUBJECT,[_apply(payload)],edges,{"policy":"once"})
	if spec.pulse.is_empty(): return
	var p: Dictionary = spec.pulse[0]
	var delay: int = {"slow":18,"normal":12,"fast":6}[p.speed]
	var order := "first" if p.start=="oldest" else "last"
	var start: int = maxi(node.last,node.origin_end if p.after=="source_expires" else 0)+6
	# If all possible endpoints have expired there is no honest seed.
	if start>360 or start>=node.last+b.life:
		_fail("PULSE_TIME","pulse","Choose longer lived nodes or an earlier emission.")
		return
	_rule(0,"timer",{"kind":"members","body":link,"order":order,"limit":1},
		[{"kind":"travel","group":1,"hops":clampi(edges-1,1,8),"delay":delay,"visits":edges,"fan":4}],1,{"at":start})
	var packet := _payload(p.effects,spec.element,edges)
	if not _problem.is_empty(): return
	_rule(link,"arrival",{"kind":"near","body":0,"order":"nearest","radius":60,"limit":1},[_apply(packet)],edges)

func build(behavior: Dictionary, root: Dictionary, trigger: String, cadence: String, preview := false, fit_amounts := false, default_travel := false) -> Dictionary:
	_d.cast = {"trigger":trigger,"cooldown":cooldown(cadence),"requires_target":false}
	_d.drawings = [root]
	_d.style = TEMP_STYLE.duplicate(true)
	_emit(behavior.main,{"kind":"reuse"},{},"on_cast")
	if not _problem.is_empty(): return _problem
	for i in behavior.reactions.size():
		var r: Dictionary = behavior.reactions[i]
		_part = "reactions[%d]"%i
		_emit(r.part,r.appearance,_nodes[0] if r.from=="main" else _nodes.back(),r.when)
		if not _problem.is_empty(): return _problem
	for n in _nodes:
		if n.has("span"):
			_span(n)
			if not _problem.is_empty(): return _problem
	for spec in behavior.connections:
		_part = "connections"
		_join(spec)
		if not _problem.is_empty(): return _problem
	for node in _nodes:
		if not _used.has(node.id):
			_part = node.field
			_fail("UNUSED_BODY","contact","This passive part does nothing. on_cast is independent. Use on_spawn, on_touch or drop_three FROM this part, give it contact or utility, or remove it.")
			return _problem
	if _mode!="":
		var choice := Choices.inspect(_d)
		if choice.has("code"): return choice
		_d.cast.requires_target = choice.needs.values().all(func(v):return v)
	_settle_strengths()
	var result := Compiler.price_preview(_d) if preview or cadence=="adaptive" else Compiler.compile(_d,true)
	var fitted := {}
	if fit_amounts and result.get("code","") in ["OVER_POWER","OVER_HEAL10","OVER_BARRIER","OVER_TRAVEL"]:
		fitted = Compiler.fit(_d,{},true,default_travel)
		if not fitted.is_empty():
			Compiler.Allocation.apply(_d,fitted)
			result = Compiler.price_preview(_d) if preview or cadence=="adaptive" else Compiler.compile(_d,true)
	if result.has("code"):
		if _origins.has(result.get("rule",0)): result.stage = _origins[result.rule]
		return result
	if cadence=="adaptive":
		_d.cast.cooldown = maxi(90,result.bounds.min_cooldown)
		if result.bounds.heal10:
			var recovery := Utility.recovery_plan(_d,_d.cast.cooldown)
			if recovery.get("only",false) and recovery.has("wait_ticks"):
				_d.cast.cooldown = recovery.wait_ticks
		if _d.cast.cooldown<360 or not preview:
			result = Compiler.price_preview(_d) if preview else Compiler.compile(_d,true)
			if result.has("code"): return result
	if not fitted.is_empty():
		fitted.budget = result.bounds.budget
		result.reduction = fitted
	result.draft = _d
	return result
