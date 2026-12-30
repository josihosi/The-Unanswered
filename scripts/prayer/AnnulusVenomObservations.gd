extends RefCounted
## Bounded no-target, late entrant and annulus-hole controls.
const Arena := preload("res://scripts/spells/Battlefield.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const Dynamics := preload("res://scripts/spells/SpellDynamics.gd")
const EVENTS := ["cast","spawn","hit","payment"]

static func profile(g:Dictionary,a:Array)->Dictionary:
	if a!=[1] or g.bodies.size()!=1 or g.rules.size()!=2 or g.payloads.size()!=1 or g.channels.size()!=1:return {}
	var cast:Dictionary=g.cast
	var body:Dictionary=g.bodies[0]
	if cast.requires_target or cast.trigger not in ["auto","stop_walking"] or cast.cooldown<85 or cast.cooldown>110:return {}
	if body.kind!="zone" or body.path.kind!="fixed" or body.has("at_site") or body.shape.kind!="annulus" or body.life<32 or body.life>60:return {}
	var shape:Dictionary=body.shape
	if shape.end<64 or shape.end>170 or shape.start>shape.end or shape.width<8 or shape.width>16:return {}
	if shape.start==shape.end and not body.get("band",false):return {}
	for rule in g.rules:
		if rule.quota!=1 or rule.each!=1 or rule.repeat!=1 or rule.delay!=0 or not rule.tests.is_empty() or rule.actions.size()!=1:return {}
	var start:Dictionary=g.rules[0]
	var hit:Dictionary=g.rules[1]
	var create:Dictionary=start.actions[0]
	if start.source!=0 or start.event!="cast" or create.kind!="create" or create.body!=1 or create.count!=1 or create.at!="owner" or create.frame!="owner" or create.heading!="radial" or create.offset!=0:return {}
	if hit.source!=1 or hit.event!="contact" or hit.policy!="once" or hit.select.kind!="subject" or hit.actions[0].kind!="apply" or hit.actions[0].payload!=1:return {}
	var payload:Dictionary=g.payloads[0]
	if payload.recipient!="enemy" or payload.element!="venom" or payload.effects.size()!=1 or payload.bank!=0 or payload.leech!=0 or payload.neighbors!=0 or payload.extra!=0:return {}
	var effect:Dictionary=payload.effects[0]
	var channel:Dictionary=g.channels[0]
	if effect.kind!="burn" or effect.channel!=1 or effect.amount<=0 or effect.interval<1 or effect.ticks<1 or effect.ticks>4 or effect.interval*effect.ticks>65:return {}
	if channel.type!="status" or channel.scope!="victim" or channel.stack!="target" or channel.loss!="time" or channel.cap!=1:return {}
	return {"trigger":cast.trigger,"fixed":shape.start==shape.end,"interval":effect.interval,"payments":effect.ticks}

static func observe(spell,scope:Dictionary,deadline:int)->Dictionary:
	var mode:=profile(spell.data.effective,scope.assignment)
	if mode.is_empty():return {}
	var lanes:=["empty","late_pair","off_band","moving_owner"]
	if mode.trigger=="stop_walking":lanes.append("no_edge")
	var cases:Array=[]
	var trials:Array=[]
	for lane in lanes:
		var raw:=capture(spell,mode,lane,deadline)
		if raw.is_empty():return {}
		var result:=project(raw,mode,lane)
		if result.is_empty():return {}
		cases.append(raw)
		trials.append(result)
	return {"public":{"version":1,"proposal":scope.proposal,"assignment":scope.assignment.duplicate(),"trials":trials},"cases":cases}

static func capture(spell,mode:Dictionary,lane:String,deadline:int)->Dictionary:
	var w:=Arena.new()
	w.run_seed=91136
	var rt:=Runtime.new(spell,w)
	var expected_birth:=12 if mode.trigger=="stop_walking" else 0
	var entry:=expected_birth+18
	var facts:Array=[]
	var samples:Array=[]
	var id:=0
	var center:=Vector2.INF
	var inserted:Array=[]
	var failed:=false
	for t in (85 if mode.trigger=="auto" else 116):
		if t%8==0 and Time.get_ticks_msec()>deadline:failed=true;break
		if t==entry and lane in ["late_pair","off_band"] and rt.bodies.has(id):
			var radius:=Dynamics._radius(rt.bodies[id],t)
			# The fixed field already has a hole. The expanding field has
			# passed the center before this simultaneous insertion.
			if radius<26:failed=true;break
			if lane=="late_pair":
				w.add(1,center+Vector2(radius,0),1200.0)
				inserted.append(1)
			w.add(2,center+Vector2(4,0),1200.0)
			w.add(3,center+Vector2(210,0),1200.0)
			inserted.append_array([2,3])
		rt.before_movement()
		w.before=w.caster
		if mode.trigger=="stop_walking" and lane!="no_edge" and t>=4 and t<12:w.move_owner(w.caster+Vector2(0,2))
		if lane=="moving_owner" and t>expected_birth and t<expected_birth+16:w.move_owner(w.caster+Vector2(0,2))
		rt.move_player()
		rt.resolve_practice([])
		if rt.stopped or rt.fault!="" or w.dense:failed=true;break
		for e in rt.events:
			if e.kind in EVENTS:facts.append(e.duplicate(true))
			if e.kind=="spawn" and id==0:
				id=e.id
				center=e.pos
		if rt.bodies.has(id) and t in [expected_birth,expected_birth+12,entry,entry+10]:
			var body:Dictionary=rt.bodies[id]
			samples.append({"tick":t,"px":Dynamics._radius(body,t),"pos":body.pos,"owner":w.caster})
	var moved:=center.distance_to(w.caster) if id!=0 else 0.0
	rt.stop()
	return {} if failed else {"events":facts,"samples":samples,"entry":entry,"center":center,
		"hero_travel":moved,"inserted":inserted,"expected_birth":expected_birth}

static func project(raw:Dictionary,mode:Dictionary,lane:String)->Dictionary:
	var casts:Array=raw.events.filter(func(e):return e.kind=="cast")
	var births:Array=raw.events.filter(func(e):return e.kind=="spawn")
	var hits:Array=raw.events.filter(func(e):return e.kind=="hit")
	var payments:Array=raw.events.filter(func(e):return e.kind=="payment")
	if lane=="no_edge":
		return {"fixture":lane,"cast_ticks":[]} if raw.events.is_empty() else {}
	if casts.is_empty() or births.is_empty() or casts[0].tick!=raw.expected_birth or births[0].tick!=raw.expected_birth:return {}
	if mode.trigger=="stop_walking" and (casts.size()!=1 or births.size()!=1 or casts[0].get("stride_before",0)<=0 or casts[0].get("stride_now",1)!=0):return {}
	if raw.samples.size()!=4:return {}
	if lane=="moving_owner":
		if raw.hero_travel<=0 or raw.samples.any(func(s):return s.pos.distance_to(s.owner)>0.02):return {}
	elif raw.samples.any(func(s):return s.pos.distance_to(raw.center)>0.02):return {}
	var radii:Array=raw.samples.map(func(s):return [s.tick,roundi(s.px*100)/100.0])
	var initial:float=raw.samples[0].px
	var final:float=raw.samples[-1].px
	if mode.fixed and not is_equal_approx(initial,final):return {}
	if not mode.fixed and final<=initial:return {}
	var fact:={"fixture":lane,"trigger":mode.trigger,"cast_tick":casts[0].tick,"center_follows_owner":true if lane=="moving_owner" else null,"radius_samples":radii}
	if lane!="late_pair":
		if not hits.is_empty() or not payments.is_empty():return {}
		if lane=="off_band" and raw.inserted!=[2,3]:return {}
		return fact.merged({"foes":raw.inserted,"payments":[]})
	if raw.inserted!=[1,2,3] or hits.size()!=1 or payments.size()!=mode.payments:return {}
	var hit:Dictionary=hits[0]
	if hit.target!=1 or hit.id!=births[0].id or hit.tick<raw.entry or hit.element!="venom" or "burn" not in hit.applied:return {}
	var paid:Array=[]
	for i in payments.size():
		var e:Dictionary=payments[i]
		if e.id!=hit.id or e.target!=1 or not e.periodic or e.amount<=0 or e.tick!=hit.tick+(i+1)*mode.interval:return {}
		paid.append([e.tick,e.amount])
	return fact.merged({"entry_tick":raw.entry,"contact_tick":hit.tick,"recipient":1,"off_band":[2,3],"payments":paid})
