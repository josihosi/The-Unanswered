extends RefCounted
## One delayed contact reaction restricted to the original recipient.
const Arena := preload("res://scripts/spells/Battlefield.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const EFFECTS := ["damage","push","pull","slow","fear","panic","stun","charm","burn"]
const EVENTS := ["cast","spawn","bind_target","hit","payment","push","pull","slow","fear","panic","stun","charm","fled","ally_hit","release"]
const EPS := 0.025

static func _known(row:Dictionary,keys:Array)->bool:
	return row.keys().all(func(key):return key in keys)

static func _rule(r:Dictionary,source:int,event:String,selector:String,policy:String,delay:int)->bool:
	return r.size()==13 and r.source==source and r.event==event and r.select=={"kind":selector} and r.policy==policy and r.delay==delay and r.at==0 and r.repeat==1 and r.gap==0 and r.rehit==0 and r.quota==1 and r.each==1 and r.tests.is_empty() and r.actions.size()==1

static func _create(body:int,at:String,frame:String,heading:String)->Dictionary:
	return {"kind":"create","body":body,"count":1,"at":at,"frame":frame,"heading":heading,
		"offset":0,"angle":0,"spread":0,"exclude":false}

static func profile(g:Dictionary,assignment:Array)->Dictionary:
	if assignment!=[1,2] or g.bodies.size()!=2 or g.rules.size()!=4 or g.payloads.size()!=2 or not g.copy.is_empty():return {}
	var cast:Dictionary=g.cast
	if cast.size()!=3 or not cast.requires_target or cast.trigger not in ["auto","start_walking","stop_walking","hurt"] or cast.cooldown<85:return {}
	var parent:Dictionary=g.bodies[0]
	var child:Dictionary=g.bodies[1]
	var fields:=["kind","path","shape","life","art","loss","track","push_direction"]
	if not _known(parent,fields+["vitality"]) or not _known(child,fields+["recipient"]):return {}
	if parent.loss!="expire" or child.loss!="expire" or parent.track!=0 or child.track!=0:return {}
	if child.kind!="zone" or child.path!={"kind":"fixed"} or child.get("recipient","")!="same_foe" or child.shape.kind!="disk" or child.shape.size()!=2:return {}
	if child.shape.radius<30 or child.shape.radius>100 or child.life<30 or child.life>60:return {}
	var path:String=parent.path.kind
	match parent.kind:
		"blade":
			if path not in ["thrust","swing"] or parent.path.size()!=1 or parent.shape.kind!="sector" or parent.shape.size()!=6 or parent.has("vitality"):return {}
			if parent.shape.reach<80 or parent.shape.reach>125 or parent.shape.windup<1 or parent.shape.active<2:return {}
		"actor":
			if path!="seek" or parent.path.size()!=4 or parent.get("vitality",0)<=0 or parent.shape.kind!="disk" or parent.shape.size()!=2:return {}
			if not _known(parent.path,["kind","reach","speed","turn"]) or parent.path.reach<150 or parent.path.speed<180:return {}
		"shot":
			if path!="line" or parent.path.size()!=2 or parent.path.get("speed",0)<180 or parent.shape.kind!="disk" or parent.shape.size()!=2 or parent.has("vitality"):return {}
		_:return {}
	if parent.life<16 or parent.life>60:return {}
	var delay:int=g.rules[2].delay
	if delay<12 or delay>24:return {}
	if not _rule(g.rules[0],0,"cast","self","event",0) or g.rules[0].actions[0]!=_create(1,"impact","owner" if parent.kind=="blade" else "world","nearest"):return {}
	if not _rule(g.rules[2],-1,"hit","self","event",delay) or g.rules[2].actions[0]!=_create(2,"subject","subject","tangent"):return {}
	var effects:Array=[]
	var poison_channels:Array=[]
	for i in 2:
		var rule:Dictionary=g.rules[1+2*i]
		if not _rule(rule,i+1,"contact","subject","once",0) or rule.actions[0]!={"kind":"apply","payload":i+1,"origin":"source"}:return {}
		var packet:Dictionary=g.payloads[i]
		var body:Dictionary=g.bodies[i]
		if packet.size()!=10 or packet.recipient!="enemy" or packet.effects.size()!=1 or packet.bank!=0 or packet.leech!=0 or packet.extra!=0 or packet.neighbors!=0 or packet.group!=0 or packet.share!=0 or packet.scale!=100:return {}
		var effect:Dictionary=packet.effects[0]
		var kind:String=effect.kind
		if kind not in EFFECTS or (kind=="push" and body.get("push_direction","")!="away_from_owner") or (kind!="push" and body.has("push_direction")):return {}
		if kind=="burn":
			if packet.element!="venom" or effect.size()!=5 or effect.ticks<1 or effect.ticks>4 or effect.interval<1 or effect.interval*effect.ticks>60:return {}
			if effect.channel<1 or effect.channel>g.channels.size() or effect.channel in poison_channels:return {}
			var channel:Dictionary=g.channels[effect.channel-1]
			if channel.type!="status" or channel.scope!="victim" or channel.stack!="target" or channel.loss!="time" or channel.cap!=1:return {}
			poison_channels.append(effect.channel)
		elif packet.element!="neutral":return {}
		effects.append(effect.duplicate(true))
	if g.channels.size()!=poison_channels.size():return {}
	return {"trigger":cast.trigger,"path":path,"reach":parent.shape.get("reach",0),"delay":delay,
		"child_radius":child.shape.radius,"effects":effects,"cooldown":cast.cooldown}

static func _edge(trigger:String)->int:
	return {"auto":0,"start_walking":4,"stop_walking":12,"hurt":8}[trigger]

static func events(t:Dictionary,kind:String,actor:int=-1)->Array:
	return t.events.filter(func(e):return e.kind==kind and (actor<0 or e.get("id")==actor))

static func capture(spell,mode:Dictionary,lane:String,deadline:int)->Dictionary:
	var w:=Arena.new()
	w.run_seed=91136
	var origin:=w.caster
	w.aim=Vector2.LEFT
	w.focus=origin-Vector2(190,0)
	var offsets:Array=[Vector2(66,0),Vector2(92,19),Vector2(228,-24)]
	if lane=="swap":offsets.reverse()
	if lane=="no_target":offsets=[]
	for i in offsets.size():w.add(i+1,origin+offsets[i],900.0)
	var rt:=Runtime.new(spell,w)
	var expected:=_edge(mode.trigger)
	var max_ticks:int=expected+5 if lane in ["no_target","no_edge"] else (mini(mode.cooldown,133) if mode.trigger=="auto" else 133)
	var capture_events:Array=[]
	var edges:Array=[]
	var injuries:Array=[]
	var frames:Dictionary={}
	var movements:Dictionary={}
	var removed:Dictionary={}
	var first_contact:Dictionary={}
	var ally_positions:Array=[]
	var hp_before:=w.hp
	var moving_before:=false
	var second_tick:=-1
	var required_until:=-1
	var root_count:=0
	var finished:=-1
	for frame in max_ticks:
		if frame%4==0 and Time.get_ticks_msec()>deadline:
			rt.stop()
			return {}
		if lane=="miss" and frame==expected+1:
			for f in w.foes.values():
				f.pos+=Vector2(0,725)
				f.previous=f.pos
		if lane=="retired" and not first_contact.is_empty() and removed.is_empty():
			var target:int=first_contact.target
			if not w.foes.has(target):return {}
			var old:Vector2=w.foes[target].pos
			w.foes.erase(target)
			# Put a different, still eligible foe in the old victim's place.
			var spare:=2 if target==1 else 1
			if not w.targetable(spare):return {}
			w.foes[spare].pos=old
			w.foes[spare].previous=old
			removed={"tick":frame,"target":target,"replacement":spare,"pos":old}
		if mode.trigger=="hurt" and frame==expected and lane!="no_edge":
			var prior:=w.hp
			w.hp=maxf(0.0,w.hp-rt.absorb(5.0))
			if w.hp>0.0 and w.hp<prior:rt.hurt()
			if w.hp<prior:injuries.append([frame,prior,w.hp])
		rt.before_movement()
		w.before=w.caster
		var moving:bool=lane!="no_edge" and mode.trigger in ["start_walking","stop_walking"] and frame>=4 and frame<12
		if moving:w.move_owner(w.caster+Vector2(0,2))
		if moving!=moving_before:edges.append([frame,"start_walking" if moving else "stop_walking"])
		moving_before=moving
		rt.move_player()
		for id in w.foes:
			var f:Dictionary=w.foes[id]
			f.previous=f.pos
			if f.order not in ["fear","panic","charm"] or f.held or f.stagger:continue
			var before:Vector2=f.pos
			f.pos=(before+f.direction*0.85*(1.0-f.slow/100.0)).snapped(Vector2.ONE/256)
			if f.order=="panic" and before!=f.pos:
				var hold:Dictionary=rt.holds.get(id,{})
				var prior:Array=movements.get(id,[])
				var dir:Vector2=(f.pos-before).normalized()
				if prior.is_empty() or prior.back().dir.dot(dir)<0.3:
					prior.append({"id":hold.get("id",-1),"tick":frame,"from":before,"to":f.pos,"dir":dir})
					movements[id]=prior
		if second_tick>=0 and frame==second_tick+2 and mode.effects[1].kind=="charm":
			var victim:int=first_contact.target
			var spare:=2 if victim==1 else 1
			if w.targetable(spare) and w.foes.has(victim) and w.foes[victim].order=="charm":
				w.foes[spare].pos=w.foes[victim].pos+Vector2(21,4)
				w.foes[spare].previous=w.foes[spare].pos
				ally_positions.append([frame,victim,spare])
		var candidates:Dictionary={}
		for id in w.foes:
			var f:Dictionary=w.foes[id]
			candidates[id]={"pos":f.pos,"eligible":w.targetable(id),"slow":f.slow,"stagger":f.stagger,"order":f.order,"radius":f.radius}
		frames[frame]={"hero":w.caster,"foes":candidates}
		rt.resolve_practice([])
		if rt.stopped or not rt.fault.is_empty() or w.dense:
			rt.stop()
			return {}
		for e in rt.events:
			if e.kind not in EVENTS:continue
			var row:Dictionary=e.duplicate(true)
			if e.kind=="spawn":
				var b:Dictionary=rt.bodies.get(e.id,{})
				row.cast_token=b.get("root",-1)
				row.frame=b.get("frame",0)
				row.origin=b.get("origin",Vector2.INF)
				if row.type==1:root_count+=1
			if e.kind=="hit" and e.payload==1 and first_contact.is_empty():first_contact=row
			if e.kind=="hit" and e.payload==2 and second_tick<0:
				second_tick=e.tick
				var first_due:int=first_contact.get("tick",e.tick)+_follow_duration(mode.effects[0])
				required_until=maxi(first_due,e.tick+_follow_duration(mode.effects[1]))+2
			capture_events.append(row)
		finished=frame
		if lane in ["near","swap"] and required_until>=0 and frame>=required_until:break
		if lane=="retired" and not removed.is_empty() and frame>=first_contact.tick+mode.delay+4:break
		if lane=="miss" and frame>=expected+65:break
	rt.stop()
	return {"events":capture_events,"edges":edges,"injury":injuries,"frames":frames,"motions":movements,"removed":removed,
		"last":finished,"hp_before":hp_before,"hp_after":w.hp,"ally_positions":ally_positions,"roots":root_count}

static func _follow_duration(effect:Dictionary)->int:
	match effect.kind:
		"burn":return effect.interval*effect.ticks
		"charm":return effect.duration+2
		"panic":return 15
		"fear":return 4
	return 2

static func observe(spell,scope:Dictionary,deadline:int)->Dictionary:
	var mode:=profile(spell.data.effective,scope.assignment)
	if mode.is_empty():return {}
	var lanes:=["near","swap","no_target","miss","retired"]
	if mode.trigger!="auto":lanes.append("no_edge")
	var cases:Array=[]
	var rows:Array=[]
	for lane in lanes:
		var tape:=capture(spell,mode,lane,deadline)
		var row:=project(tape,mode,lane)
		if row.is_empty():return {}
		cases.append(tape)
		rows.append(row)
	if rows[0].target==rows[1].target:return {}
	return {"public":{"version":1,"proposal":scope.proposal,"assignment":scope.assignment.duplicate(),"trials":rows},"cases":cases}

static func _foes(t:Dictionary,tick:int)->Dictionary:
	return t.frames.get(tick,{}).get("foes",{})

static func _bound_hit(t:Dictionary,hit:Dictionary,birth:Dictionary,slot:int,effect:Dictionary)->bool:
	if hit.id!=birth.id or hit.payload!=slot or hit.packet<=0 or hit.tick<=birth.tick or hit.tick>t.last or hit.applied!=[effect.kind]:return false
	if hit.element!=("venom" if effect.kind=="burn" else "neutral"):return false
	var victim:Dictionary=_foes(t,hit.tick).get(hit.target,{})
	if victim.is_empty() or not victim.eligible or victim.pos.distance_to(hit.recipient_at)>EPS:return false
	return hit.amount>0 if effect.kind=="damage" else hit.amount==0

static func project(t:Dictionary,m:Dictionary,lane:String)->Dictionary:
	if t.is_empty():return {}
	var expected:=_edge(m.trigger)
	var initial:=_foes(t,expected)
	if (lane=="no_target")!=initial.is_empty():return {}
	if m.trigger=="hurt":
		if lane=="no_edge":
			if not t.injury.is_empty() or t.hp_before!=t.hp_after:return {}
		elif t.injury.size()!=1 or t.injury[0][0]!=expected or t.injury[0][1]!=t.hp_before or t.injury[0][2]!=t.hp_after or t.hp_after>=t.hp_before:return {}
	if m.trigger in ["start_walking","stop_walking"]:
		if lane=="no_edge":
			if not t.edges.is_empty():return {}
		elif [expected,m.trigger] not in t.edges:return {}
	var row:={"fixture":lane,"trigger":m.trigger,"cast_ticks":[],"foes":initial.size(),"tested_ticks":t.last+1}
	if lane in ["no_target","no_edge"]:
		return row if t.events.is_empty() and t.last>=expected+4 else {}
	var casts:=events(t,"cast")
	var births:=events(t,"spawn")
	if casts.size()!=1 or births.is_empty():return {}
	var launch:Dictionary=casts[0]
	var source:Dictionary=births[0]
	if launch.tick!=expected or launch.cast<=0 or launch.origin.distance_to(t.frames[expected].hero)>EPS:return {}
	if not _valid_birth(source,launch.cast,1,expected,0,Runtime.OWNER if m.path in ["thrust","swing"] else 0) or source.origin.distance_to(launch.origin)>EPS:return {}
	var reach:float=m.reach if m.path=="swing" else 0.0
	if absf(source.pos.distance_to(launch.origin)-reach)>EPS:return {}
	var closest:=_nearest(initial,launch.origin)
	if closest<=0 or source.dir.dot(launch.origin.direction_to(initial[closest].pos))<0.985:return {}
	row.cast_ticks=[expected]
	var hits:=events(t,"hit")
	var binds:=events(t,"bind_target")
	if lane=="miss":
		if t.last<expected+65 or births.size()!=1 or not hits.is_empty() or not binds.is_empty():return {}
		if t.events.size()!=2:return {}
		return row.merged({"parent_contact":false,"followup_emitted":false})
	if hits.is_empty():return {}
	var first:Dictionary=hits[0]
	if not _bound_hit(t,first,source,1,m.effects[0]) or first.target!=closest:return {}
	if lane=="retired":
		var r:Dictionary=t.removed
		if r.is_empty() or r.tick!=first.tick+1 or r.target!=first.target or r.replacement==first.target:return {}
		if t.last<first.tick+m.delay+4 or births.size()!=1 or hits.size()!=1 or not binds.is_empty():return {}
		var due:=_foes(t,first.tick+m.delay)
		if due.has(first.target) or not due.get(r.replacement,{}).get("eligible",false) or due[r.replacement].pos.distance_to(r.pos)>EPS:return {}
		if t.events.any(func(e):return e.kind not in ["cast","spawn","release"] and e.get("target",first.target)!=first.target):return {}
		return row.merged({"target":first.target,"first_contact_tick":first.tick,"retired_tick":r.tick,
			"replacement":r.replacement,"followup_emitted":false})
	if births.size()!=2 or hits.size()!=2 or binds.size()!=1:return {}
	var child:Dictionary=births[1]
	var bound:Dictionary=binds[0]
	var second:Dictionary=hits[1]
	if not _valid_birth(child,launch.cast,2,first.tick+m.delay,source.id,-first.target) or child.id==source.id:return {}
	if bound.id!=child.id or bound.parent!=source.id or bound.target!=first.target or bound.tick!=child.tick:return {}
	var anchor:Dictionary=_foes(t,child.tick).get(first.target,{})
	if anchor.is_empty() or not anchor.eligible or child.origin.distance_to(anchor.pos)>EPS or child.pos.distance_to(anchor.pos)>EPS or bound.pos.distance_to(anchor.pos)>EPS:return {}
	if not _bound_hit(t,second,child,2,m.effects[1]) or second.target!=first.target or second.packet<=first.packet:return {}
	if second.actor_at.distance_to(second.recipient_at)>m.child_radius+_foes(t,second.tick)[first.target].radius+EPS:return {}
	if t.last<maxi(first.tick+_follow_duration(m.effects[0]),second.tick+_follow_duration(m.effects[1])):return {}
	var a:=_effect(t,m,first,1,launch.cast)
	var b:=_effect(t,m,second,2,launch.cast)
	if a.is_empty() or b.is_empty():return {}
	if t.events.any(func(e):return e.kind not in ["cast","spawn","bind_target"] and e.get("id",source.id) not in [source.id,child.id]):return {}
	return row.merged({"target":first.target,"followup_born_tick":child.tick,"delay_ticks":child.tick-first.tick,"first":a,"followup":b})

static func _valid_birth(b:Dictionary,token:int,slot:int,tick:int,parent:int,frame:int)->bool:
	return b.id>0 and b.id!=token and b.type==slot and b.cast_token==token and b.tick==tick and b.parent==parent and b.frame==frame and b.ordinal==1 and b.gen==0 and b.credit=="spell"

static func _nearest(foes:Dictionary,origin:Vector2)->int:
	var which:=0
	var distance:=INF
	for id in foes:
		var foe:Dictionary=foes[id]
		if not foe.eligible:continue
		var candidate:=origin.distance_squared_to(foe.pos)
		if is_equal_approx(candidate,distance):return 0
		if candidate<distance:
			distance=candidate
			which=id
	return which

static func _effect(t:Dictionary,m:Dictionary,hit:Dictionary,slot:int,token:int)->Dictionary:
	var effect:Dictionary=m.effects[slot-1]
	var kind:String=effect.kind
	var row:={"tick":hit.tick,"effect":kind}
	var payments:=events(t,"payment",hit.id)
	var marks:=events(t,kind,hit.id)
	if kind=="damage":
		if payments.size()!=1:return {}
		var p:Dictionary=payments[0]
		if p.tick!=hit.tick or p.target!=hit.target or p.payload!=slot or p.packet!=hit.packet or p.periodic or p.secondary or p.amount!=hit.amount:return {}
		return row.merged({"paid_hp":p.amount})
	if kind=="burn":
		if payments.size()!=effect.ticks:return {}
		var paid:Array=[]
		var packet:int=hit.packet
		for i in payments.size():
			var p:Dictionary=payments[i]
			if p.tick!=hit.tick+(i+1)*effect.interval or p.target!=hit.target or p.payload!=slot or p.packet<=packet or not p.periodic or p.secondary or p.amount<=0:return {}
			paid.append([p.tick,p.amount])
			packet=p.packet
		return row.merged({"venom_payments":paid})
	if marks.size()!=1 or marks[0].target!=hit.target or marks[0].tick!=hit.tick:return {}
	if kind!="charm" and not payments.is_empty():return {}
	var mark:Dictionary=marks[0]
	var next:Dictionary=_foes(t,hit.tick+1).get(hit.target,{})
	match kind:
		"push","pull":
			var travel:Vector2=mark.pos-mark.origin
			if mark.payload!=slot or mark.amount<=0 or absf(mark.amount-travel.length())>EPS or mark.origin.distance_to(hit.recipient_at)>EPS:return {}
			var owner_basis:bool=kind=="push" or (slot==1 and m.path in ["thrust","swing"])
			var reference:Vector2=t.frames[hit.tick].hero if owner_basis else hit.actor_at
			if owner_basis and mark.from.distance_to(reference)>EPS:return {}
			# Pull is authored from the action's impact origin. Its native
			# force receipt records the actual reference and displacement.
			if not owner_basis and mark.from.distance_to(hit.pos)>EPS and mark.from.distance_to(reference)>EPS:return {}
			if (mark.pos.distance_to(mark.from)-mark.origin.distance_to(mark.from))*(1 if kind=="push" else -1)<=EPS:return {}
			row.merge({"displacement_px":roundi(travel.length()*100)/100.0,"reference":"caster" if owner_basis else "impact"})
		"slow":
			if mark.amount!=effect.amount or mark.duration!=effect.duration or next.get("slow",0)<mark.amount:return {}
			row.slow_percent=mark.amount
		"stun","fear","panic","charm":
			if mark.root!=token or mark.start!=hit.tick or mark.end!=hit.tick+effect.duration+1:return {}
			match kind:
				"stun":
					if not next.get("stagger",false):return {}
					row.stun_ticks=effect.duration
				"fear":
					var fled:=events(t,"fled",hit.id)
					if fled.size()!=1 or fled[0].target!=hit.target or fled[0].tick<=hit.tick or fled[0].tick>=mark.end or fled[0].object:return {}
					var step:float=fled[0].pos.distance_to(fled[0].at)-fled[0].origin.distance_to(fled[0].at)
					if step<=EPS:return {}
					row.fled_px=roundi(step*100)/100.0
				"panic":
					var samples:Array=t.motions.get(hit.target,[]).filter(func(s):return s.id==hit.id and s.tick>hit.tick and s.tick<mark.end)
					if samples.size()<2:return {}
					for i in samples.size():
						var s:Dictionary=samples[i]
						var v:Vector2=s.to-s.from
						if v.length()<=EPS or v.normalized().dot(s.dir)<0.99:return {}
						if i>0 and (s.tick<=samples[i-1].tick or s.dir.dot(samples[i-1].dir)>=0.3):return {}
					row.panic_change_ticks=[samples[0].tick,samples[1].tick]
				"charm":
					var allies:=events(t,"ally_hit",hit.id)
					var releases:=events(t,"release",hit.id)
					if next.get("eligible",true) or next.get("order","")!="charm" or allies.size()!=1 or releases.size()!=1 or payments.size()!=1:return {}
					var ally:Dictionary=allies[0]
					var p:Dictionary=payments[0]
					var release:Dictionary=releases[0]
					if ally.ally!=hit.target or ally.target==hit.target or ally.tick<=hit.tick or ally.tick>=mark.end:return {}
					if p.target!=ally.target or p.tick!=ally.tick or p.payload!=slot or p.periodic or not p.secondary or p.amount!=ally.amount or p.amount<=0:return {}
					if release.target!=hit.target or not release.normal or release.tick!=mark.end or not _foes(t,release.tick+1).get(hit.target,{}).get("eligible",false):return {}
					row.merge({"paid_ally_hp":p.amount,"released_tick":release.tick})
	return row
