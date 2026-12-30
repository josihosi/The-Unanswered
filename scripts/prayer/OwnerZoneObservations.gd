extends RefCounted
## Recipient controls for a single owner-site utility with no secondary rules.
const Arena:=preload("res://scripts/spells/Battlefield.gd")
const Runtime:=preload("res://scripts/spells/SpellRuntime.gd")

static func profile(g:Dictionary, assignment:Array)->Dictionary:
	if assignment!=[1] or g.bodies.size()!=1 or g.rules.size()!=1 or not g.payloads.is_empty() or not g.channels.is_empty():return {}
	var body:Dictionary=g.bodies[0]
	if g.cast.requires_target or g.cast.cooldown<=body.life+10 or body.life<16 or body.life>60:return {}
	if body.kind!="zone" or body.path.kind!="fixed" or body.shape.kind!="disk":return {}
	var utility:Dictionary=body.get("utility",{})
	var kind:String=utility.get("kind","")
	if kind not in ["restore","barrier","dash"]:return {}
	if g.cast.trigger!=("stop_walking" if kind=="dash" else "auto"):return {}
	var rule:Dictionary=g.rules[0]
	if rule.source!=0 or rule.event!="cast" or rule.select.kind!="self" or rule.delay!=0 or rule.repeat!=1 or rule.quota!=1 or rule.policy!="event" or not rule.tests.is_empty() or rule.actions.size()!=1:return {}
	var a:Dictionary=rule.actions[0]
	if a.kind!="create" or a.body!=1 or a.count!=1 or a.at!="owner" or a.frame!="owner" or a.offset!=0:return {}
	if a.heading!=("aim" if kind=="dash" else "radial"):return {}
	return {"kind":kind,"life":body.life,"hp":utility.get("hp",0),"distance":utility.get("distance",0)}

static func observe(spell, scope:Dictionary,deadline:int)->Dictionary:
	var mode:=profile(spell.data.effective,scope.assignment)
	if mode.is_empty():return {}
	var lanes:Array=["wounded","full"] if mode.kind=="restore" else ["pressure"] if mode.kind=="barrier" else ["stop","no_edge"]
	var rows:Array=[]
	var cases:Array=[]
	for lane in lanes:
		var trial:=capture(spell,mode,lane,deadline)
		var row:=project(trial,mode,lane)
		if row.is_empty():return {}
		rows.append(row)
		cases.append(trial)
	return {"public":{"version":1,"proposal":scope.proposal,"assignment":scope.assignment.duplicate(),"trials":rows},"cases":cases}

static func capture(spell,mode:Dictionary,lane:String,deadline:int)->Dictionary:
	var w:=Arena.new()
	w.run_seed=91136
	w.aim=Vector2.RIGHT
	w.heading=w.aim
	w.hp=60.0 if lane=="wounded" else w.max_hp
	var hp_before:=w.hp
	var rt:=Runtime.new(spell,w)
	var events:Array=[]
	var pressure:Array=[]
	var walked:=false
	var edges:Array=[]
	var failed:=false
	for tick in mode.life+10:
		if tick%8==0 and Time.get_ticks_msec()>deadline:
			failed=true
			break
		rt.before_movement()
		w.before=w.caster
		var moving:bool=lane=="stop" and tick>=4 and tick<12
		if moving:w.move_owner(w.caster+Vector2(0,2))
		if moving!=walked:edges.append([tick,"start_walking" if moving else "stop_walking"])
		walked=moving
		rt.move_player()
		rt.resolve_practice([])
		if lane=="pressure" and tick in [2,3,mode.life+4]:
			var incoming:=3.0 if tick!=3 else 15.0
			var hp_at:=w.hp
			var remaining:=rt.absorb(incoming)
			w.hp-=remaining
			pressure.append({"tick":tick,"incoming":incoming,"paid_hp":hp_at-w.hp})
		if rt.fault!="" or rt.stopped or w.dense:
			failed=true
			break
		for e in rt.events:
			if e.kind not in ["cast","spawn","recovery","barrier","absorb","dash","blocked"]:continue
			var entry:Dictionary=e.duplicate(true)
			if e.kind=="spawn":entry.cast_token=rt.bodies.get(e.id,{}).get("root",-1)
			events.append(entry)
	rt.stop()
	return {} if failed else {"events":events,"edges":edges,"pressure":pressure,"hp_before":hp_before,"hp_after":w.hp,"max_hp":w.max_hp}

static func project(t:Dictionary,m:Dictionary,lane:String)->Dictionary:
	if t.is_empty():return {}
	var casts:Array=t.events.filter(func(e):return e.kind=="cast")
	var roots:Array=t.events.filter(func(e):return e.kind=="spawn")
	if lane=="no_edge":return {"fixture":lane,"cast_ticks":[],"dash_px":0} if t.events.is_empty() and t.edges.is_empty() else {}
	var row:={"fixture":lane,"cast_ticks":casts.map(func(e):return e.tick)}
	if casts.size()!=1 or roots.size()!=1:return {}
	var root:Dictionary=roots[0]
	var cast:Dictionary=casts[0]
	if root.type!=1 or root.parent!=0 or root.gen!=0 or root.ordinal!=1 or root.credit!="spell":return {}
	if root.id<=0 or cast.cast<=0 or root.get("cast_token",-1)!=cast.cast or root.id==cast.cast:return {}
	if root.tick!=cast.tick or root.tick!=(12 if lane=="stop" else 0):return {}
	if not cast.origin.is_equal_approx(root.pos):return {}
	var payoff:Array=t.events.filter(func(e):return e.kind in ["recovery","barrier","dash","absorb"])
	if payoff.any(func(e):return e.id!=root.id or e.tick<root.tick):return {}
	match lane:
		"full":
			if t.max_hp<=0 or t.hp_before!=t.max_hp or t.hp_after!=t.max_hp:return {}
			if payoff.size()!=1 or payoff[0].kind!="recovery" or payoff[0].tick!=root.tick or payoff[0].amount!=0:return {}
			return row.merged({"hp_before":t.hp_before,"hp_after":t.hp_after,"actual_recovery":0})
		"wounded":
			if payoff.size()!=1 or payoff[0].kind!="recovery" or payoff[0].tick!=root.tick:return {}
			if t.hp_before<=0 or t.hp_before>=t.max_hp or t.hp_after>t.max_hp or payoff[0].amount!=m.hp or t.hp_after-t.hp_before!=payoff[0].amount:return {}
			return row.merged({"hp_before":t.hp_before,"hp_after":t.hp_after,"actual_recovery":payoff[0].amount,"recipient":"caster"})
		"pressure":
			if payoff.size()!=3 or payoff[0].kind!="barrier" or payoff[0].hp!=m.hp or payoff[0].tick!=root.tick:return {}
			var pressure:Array=t.pressure
			if pressure.size()!=3 or pressure[2].tick<=root.tick+m.life or pressure[2].paid_hp!=pressure[2].incoming:return {}
			if payoff[1].kind!="absorb" or payoff[2].kind!="absorb" or payoff[2].left!=0 or payoff[2].amount<=0:return {}
			for i in 2:
				if payoff[i+1].tick!=pressure[i].tick or payoff[i+1].amount!=pressure[i].incoming-pressure[i].paid_hp:return {}
			if payoff[1].amount<=0 or payoff[1].amount+payoff[2].amount!=m.hp:return {}
			return row.merged({"recipient":"caster","capacity":m.hp,"pressure":pressure})
		"stop":
			if t.edges!=[[4,"start_walking"],[12,"stop_walking"]] or root.tick!=12 or payoff.is_empty():return {}
			if t.events.any(func(e):return e.kind=="blocked"):return {}
			var moved:=0.0
			var prior_pos:Vector2=root.pos
			var prior_tick:int=root.tick
			var remaining:int=payoff.size()
			for e in payoff:
				remaining-=1
				if e.kind!="dash" or e.tick!=prior_tick+1 or e.left!=remaining:return {}
				if not e.from.is_equal_approx(prior_pos) or not is_zero_approx(e.pos.y-e.from.y) or e.pos.x<=e.from.x:return {}
				moved+=e.pos.x-e.from.x
				prior_pos=e.pos
				prior_tick=e.tick
			if not is_equal_approx(moved,float(m.distance)) or payoff[-1].left!=0:return {}
			return row.merged({"walk_edges":t.edges,"dash_px":roundi(moved*100)/100.0,"heading":"aim","recipient":"caster"})
	return {}
