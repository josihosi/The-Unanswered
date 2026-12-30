extends RefCounted
## Proposal-local observations for nearest-aimed vertical venom delivery.
const Arena := preload("res://scripts/spells/Battlefield.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const TRACKED := ["cast","spawn","land","hit","payment"]

static func profile(g:Dictionary, assignment:Array)->Dictionary:
	if assignment!=[1] or g.bodies.size()!=1 or g.rules.size()!=2 or g.payloads.size()!=1 or g.channels.size()!=1:return {}
	var cast:Dictionary=g.cast
	if cast.trigger not in ["start_walking","stop_walking"] or not cast.requires_target or cast.cooldown<85 or cast.cooldown>110:return {}
	var b:Dictionary=g.bodies[0]
	if b.kind!="shot" or b.path.kind!="line" or b.shape.kind!="disk" or b.get("flight","") not in ["fall","rise"]:return {}
	var create:Dictionary=g.rules[0]
	var hit:Dictionary=g.rules[1]
	for rule in [create,hit]:
		if rule.quota!=1 or rule.each!=1 or rule.delay!=0 or rule.repeat!=1 or not rule.tests.is_empty() or rule.actions.size()!=1:return {}
	var birth:Dictionary=create.actions[0]
	if create.source!=0 or create.event!="cast" or birth.kind!="create" or birth.body!=1 or birth.count!=1 or birth.heading!="nearest" or birth.frame!="world" or birth.offset!=0:return {}
	if hit.source!=1 or hit.event!="contact" or hit.policy!="once" or hit.select.kind!="subject" or hit.actions[0].kind!="apply" or hit.actions[0].payload!=1:return {}
	var payload:Dictionary=g.payloads[0]
	if payload.recipient!="enemy" or payload.element!="venom" or payload.effects.size()!=1 or payload.bank!=0 or payload.leech!=0 or payload.neighbors!=0 or payload.extra!=0:return {}
	var burn:Dictionary=payload.effects[0]
	var channel:Dictionary=g.channels[0]
	if burn.kind!="burn" or burn.channel!=1 or burn.amount<=0 or burn.interval<1 or burn.ticks<1 or burn.ticks>4 or burn.ticks*burn.interval>65:return {}
	if channel.type!="status" or channel.scope!="victim" or channel.stack!="target" or channel.loss!="time" or channel.cap!=1:return {}
	return {"trigger":cast.trigger,"vertical":b.flight,"ticks":burn.ticks,"interval":burn.interval}

static func observe(spell,scope:Dictionary,deadline:int)->Dictionary:
	var mode:=profile(spell.data.effective,scope.assignment)
	if mode.is_empty():return {}
	var cases:Array=[]
	var trials:Array=[]
	for lane in ["no_target","no_edge","near","swap","miss"]:
		var recorded:=capture(spell,mode,lane,deadline)
		if recorded.is_empty():return {}
		var fact:=project(recorded,mode,lane)
		if fact.is_empty():return {}
		cases.append(recorded)
		trials.append(fact)
	if trials[2].foe==trials[3].foe or trials[2].arrival!=trials[4].arrival:return {}
	return {"public":{"version":1,"proposal":scope.proposal,"assignment":scope.assignment.duplicate(),"trials":trials},"cases":cases}

static func capture(spell,mode:Dictionary,lane:String,deadline:int)->Dictionary:
	var w:=Arena.new()
	w.run_seed=91136
	var origin:=w.caster
	w.aim=Vector2.LEFT
	w.focus=origin+Vector2(-175,0)
	var closest:=2 if lane=="swap" else 1
	if lane!="no_target":
		w.add(closest,origin+Vector2(66,8),1200.0)
		w.add(3-closest,origin+Vector2(156,23),1200.0)
	var rt:=Runtime.new(spell,w)
	var facts:Array=[]
	var edge:=4 if mode.trigger=="start_walking" else 12
	var ticks:=124 if lane in ["near","swap","miss"] else 26
	var failed:=false
	for t in ticks:
		if t%8==0 and Time.get_ticks_msec()>deadline:failed=true;break
		if lane=="miss" and t==edge+2:
			for foe in w.foes.values():
				foe.pos+=Vector2(0,820)
				foe.previous=foe.pos
		rt.before_movement()
		w.before=w.caster
		if lane!="no_edge" and t>=4 and t<12:w.move_owner(w.caster+Vector2(0,2))
		rt.move_player()
		rt.resolve_practice([])
		if rt.stopped or rt.fault!="" or w.dense:failed=true;break
		for event in rt.events:
			if event.kind in TRACKED:facts.append(event.duplicate(true))
	rt.stop()
	return {} if failed else {"events":facts,"closest":closest,"edge":edge,"ticks":ticks}

static func project(tape:Dictionary,mode:Dictionary,lane:String)->Dictionary:
	var facts:Array=tape.events
	var casts:=facts.filter(func(e):return e.kind=="cast")
	if lane in ["no_target","no_edge"]:
		if not facts.is_empty():return {}
		return {"fixture":lane,"cast_ticks":[],"ticks":tape.ticks,"movement_edge":lane=="no_target"}
	var born:=facts.filter(func(e):return e.kind=="spawn")
	var land:=facts.filter(func(e):return e.kind=="land")
	if casts.size()!=1 or born.size()!=1 or land.size()!=1:return {}
	var cast:Dictionary=casts[0]
	if cast.tick!=tape.edge or not cast.has_all(["stride_before","stride_now"]):return {}
	if mode.trigger=="start_walking" and (cast.stride_before!=0 or cast.stride_now<=0):return {}
	if mode.trigger=="stop_walking" and (cast.stride_before<=0 or cast.stride_now!=0):return {}
	var l:Dictionary=land[0]
	if l.id!=born[0].id or l.target!=tape.closest or l.tick<=cast.tick or born[0].tick!=cast.tick:return {}
	if mode.vertical=="fall" and l.pos.y<=l.origin.y:return {}
	if mode.vertical=="rise" and l.pos.y>=l.origin.y:return {}
	var hits:=facts.filter(func(e):return e.kind=="hit")
	var payments:=facts.filter(func(e):return e.kind=="payment")
	var public:={"fixture":lane,"trigger":mode.trigger,"cast_tick":cast.tick,"flight":mode.vertical,"arrival":l.tick,"foe":l.target}
	if lane=="miss":
		if not hits.is_empty() or not payments.is_empty():return {}
		return public.merged({"contact":false,"payments":[]})
	if hits.size()!=1 or payments.size()!=mode.ticks:return {}
	var hit:Dictionary=hits[0]
	if hit.target!=l.target or hit.id!=l.id or hit.tick!=l.tick or hit.element!="venom" or "burn" not in hit.applied:return {}
	var paid:Array=[]
	for i in payments.size():
		var e:Dictionary=payments[i]
		if e.id!=l.id or not e.periodic or e.target!=l.target or e.amount<=0 or e.tick!=l.tick+(i+1)*mode.interval:return {}
		paid.append([e.tick,e.amount])
	return public.merged({"contact":true,"payments":paid})
