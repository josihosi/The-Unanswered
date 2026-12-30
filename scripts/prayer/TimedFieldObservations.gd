extends RefCounted
## The carrier emits stationary disk children on elapsed time, even without contact.
const Arena := preload("res://scripts/spells/Battlefield.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const EVENTS := ["cast","spawn","hit","payment"]

static func profile(g:Dictionary,a:Array)->Dictionary:
	if a!=[1,2] or g.bodies.size()!=2 or g.rules.size()!=3 or g.payloads.size()!=1 or g.channels.size()!=1:return {}
	if g.cast.trigger!="auto" or not g.cast.requires_target or g.cast.cooldown<85 or g.cast.cooldown>110:return {}
	var shot:Dictionary=g.bodies[0]
	var disk:Dictionary=g.bodies[1]
	if shot.kind!="shot" or shot.path.kind!="line" or shot.has("flight") or disk.kind!="zone" or disk.path.kind!="fixed" or disk.shape.kind!="disk":return {}
	var first:Dictionary=g.rules[0]
	var timer:Dictionary=g.rules[1]
	var contact:Dictionary=g.rules[2]
	for rule in g.rules:
		if rule.delay!=0 or not rule.tests.is_empty() or rule.actions.size()!=1:return {}
	if first.source!=0 or first.event!="cast" or first.quota!=1 or first.repeat!=1:return {}
	if not creation(first.actions[0],1,"nearest"):return {}
	if timer.source!=1 or timer.event!="timer" or timer.at<4 or timer.gap<4 or timer.repeat<2 or timer.repeat>3 or timer.quota!=timer.repeat:return {}
	if timer.at+(timer.repeat-1)*timer.gap>=mini(shot.life,56) or not creation(timer.actions[0],2,"radial"):return {}
	if contact.source!=2 or contact.event!="contact" or contact.policy!="once" or contact.select.kind!="subject" or contact.repeat!=1 or contact.actions[0].kind!="apply" or contact.actions[0].payload!=1:return {}
	var payload:Dictionary=g.payloads[0]
	var channel:Dictionary=g.channels[0]
	if payload.recipient!="enemy" or payload.element!="ember" or payload.effects.size()!=1 or payload.bank!=0 or payload.leech!=0 or payload.neighbors!=0 or payload.extra!=0:return {}
	var burn:Dictionary=payload.effects[0]
	if burn.kind!="burn" or burn.channel!=1 or burn.amount<=0 or burn.interval<1 or burn.ticks<1 or burn.ticks>4:return {}
	if channel.type!="status" or channel.scope!="victim" or channel.stack!="target" or channel.loss!="time" or channel.cap!=1:return {}
	var times:Array=[]
	for i in timer.repeat:times.append(timer.at+i*timer.gap)
	return {"times":times,"quota":contact.quota,"interval":burn.interval,"payments":burn.ticks}

static func creation(action:Dictionary,body:int,heading:String)->bool:
	return action.kind=="create" and action.body==body and action.count==1 and action.at=="impact" and action.heading==heading and action.frame=="world" and action.offset==0

static func observe(spell,scope:Dictionary,deadline:int)->Dictionary:
	var mode:=profile(spell.data.effective,scope.assignment)
	if mode.is_empty():return {}
	var cases:Array=[]
	var trials:Array=[]
	for lane in ["no_target","near","swap","miss"]:
		var raw:=capture(spell,lane,deadline)
		if raw.is_empty():return {}
		var result:=project(raw,mode,lane)
		if result.is_empty():return {}
		cases.append(raw)
		trials.append(result)
	if trials[1].hits[0][1]==trials[2].hits[0][1]:return {}
	return {"public":{"version":1,"proposal":scope.proposal,"assignment":scope.assignment.duplicate(),"trials":trials},"cases":cases}

static func capture(spell,lane:String,deadline:int)->Dictionary:
	var w:=Arena.new()
	w.run_seed=91136
	w.aim=Vector2.LEFT
	var origin:=w.caster
	w.focus=origin+Vector2(-175,0)
	if lane!="no_target":
		var near:=2 if lane=="swap" else 1
		w.add(near,origin+Vector2(66,8),1200.0)
		w.add(3-near,origin+Vector2(156,23),1200.0)
	var rt:=Runtime.new(spell,w)
	var facts:Array=[]
	var positions:Dictionary={}
	var failed:=false
	for t in mini(spell.data.cooldown,90):
		if t%8==0 and Time.get_ticks_msec()>deadline:failed=true;break
		if t==2 and lane=="miss":
			for foe in w.foes.values():
				foe.pos+=Vector2(0,820)
				foe.previous=foe.pos
		rt.before_movement()
		w.before=w.caster
		if t>=3 and t<30:w.move_owner(w.caster+Vector2(0,2))
		rt.move_player()
		rt.resolve_practice([])
		if rt.stopped or rt.fault!="" or w.dense:failed=true;break
		for e in rt.events:
			if e.kind in EVENTS:facts.append(e.duplicate(true))
		for body in rt.bodies.values():
			if body.type==2:
				if not positions.has(body.id):positions[body.id]=[]
				positions[body.id].append(body.pos)
	rt.stop()
	return {} if failed else {"events":facts,"positions":positions}

static func project(raw:Dictionary,mode:Dictionary,lane:String)->Dictionary:
	var facts:Array=raw.events
	if lane=="no_target":
		return {"fixture":lane,"cast_ticks":[]} if facts.is_empty() else {}
	var casts:=facts.filter(func(e):return e.kind=="cast")
	var carrier:=facts.filter(func(e):return e.kind=="spawn" and e.type==1)
	var disks:=facts.filter(func(e):return e.kind=="spawn" and e.type==2)
	if casts.size()!=1 or carrier.size()!=1 or casts[0].tick!=0 or carrier[0].tick!=0 or disks.size()!=mode.times.size():return {}
	if disks.map(func(e):return e.tick)!=mode.times:return {}
	var disk_ids:Array=[]
	var centers:Array=[]
	for disk in disks:
		if disk.parent!=carrier[0].id or not raw.positions.has(disk.id):return {}
		var samples:Array=raw.positions[disk.id]
		if samples.size()<3 or samples.any(func(p):return p.distance_to(disk.pos)>0.02) or disk.pos in centers:return {}
		centers.append(disk.pos)
		disk_ids.append(disk.id)
	var hits:=facts.filter(func(e):return e.kind=="hit")
	var payments:=facts.filter(func(e):return e.kind=="payment")
	var public:={"fixture":lane,"cast_tick":0,"child_birth_ticks":mode.times,"stationary_fields":disks.size()}
	if lane=="miss":
		if not hits.is_empty() or not payments.is_empty():return {}
		return public.merged({"hits":[],"payments":[]})
	if hits.is_empty() or hits.size()>6 or payments.size()!=hits.size()*mode.payments:return {}
	var linked:Array=[]
	var used:=0
	var counts:Dictionary={}
	for hit in hits:
		if hit.id not in disk_ids or hit.element!="ember" or "burn" not in hit.applied:return {}
		var index:=disk_ids.find(hit.id)
		if hit.tick<=disks[index].tick:return {}
		counts[hit.id]=counts.get(hit.id,0)+1
		if counts[hit.id]>mode.quota:return {}
		var paid:=payments.filter(func(e):return e.id==hit.id and e.target==hit.target)
		if paid.size()!=mode.payments:return {}
		for i in paid.size():
			if not paid[i].periodic or paid[i].amount<=0 or paid[i].tick!=hit.tick+(i+1)*mode.interval:return {}
		used+=paid.size()
		linked.append([index+1,hit.target,hit.tick,paid.map(func(e):return [e.tick,e.amount])])
	if used!=payments.size():return {}
	return public.merged({"hits":linked})
