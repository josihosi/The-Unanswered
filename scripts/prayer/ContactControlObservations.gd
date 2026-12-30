extends RefCounted
## Same-proposal contact controls. A move-script supplies ordinary footsteps;
## hit, status, allegiance, release and payment come from the native runtime.
const Arena := preload("res://scripts/spells/Battlefield.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const EVENTS := ["cast","spawn","destination","land","hit","fear","slow","charm","ally_hit","release","rebound","return","fled","push","pull","payment","turn","panic"]

static func observe(spell, scope:Dictionary, deadline:int)->Dictionary:
	var mode := profile(spell.data.effective,scope.assignment)
	if mode.is_empty(): return {}
	var lanes := ["near","swap","no_target","miss"]
	if mode.trigger!="auto": lanes.append("no_edge")
	if mode.landed: lanes.append("crowd")
	if mode.get("blade",false) or mode.get("periodic",false) and mode.path=="seek":lanes.append("outside")
	var cases:Array=[]
	var trials:Array=[]
	for lane in lanes:
		var capture := trial(spell,mode,lane,deadline)
		if capture.is_empty(): return {}
		var row := project(capture,mode,lane,spell.data.cooldown)
		if row.is_empty(): return {}
		cases.append(capture)
		trials.append(row)
	if trials[0].selected_at_cast==trials[1].selected_at_cast: return {}
	if mode.get("return_path",false) and mode.turn=="timer" and trials[0].turn_tick!=trials[3].turn_tick:return {}
	var report:={"version":1,"proposal":scope.proposal,"assignment":scope.assignment.duplicate(),"trials":trials}
	# Limit the contrast to one straight shot with one direct damage/fear
	# packet. The regular contact witness still stands if the contrast
	# cannot be demonstrated in the remaining observation budget.
	if mode.trigger=="auto" and mode.path=="line" and not mode.landed and mode.effects==["damage","fear"] and Time.get_ticks_msec()+12<deadline:
		var lethal := trial(spell,mode,"lethal",deadline-5)
		var contrast := _survival_contrast(cases[0],lethal)
		if not contrast.is_empty() and Time.get_ticks_msec()<=deadline:
			trials[0].survival_contrast=contrast
			if JSON.stringify(report).to_utf8_buffer().size()<=2048:
				cases.append(lethal)
			else:
				trials[0].erase("survival_contrast")
	return {"public":report,"cases":cases}

static func profile(graph:Dictionary, assignment:Array)->Dictionary:
	if graph.payloads.size()==1 and graph.payloads[0].element=="neutral":
		return _neutral_contact(graph,assignment)
	var cast:Dictionary=graph.cast
	if not cast.requires_target or cast.trigger not in ["auto","start_walking","stop_walking"] or cast.cooldown<85 or cast.cooldown>230: return {}
	if graph.payloads.size()!=1: return {}
	var payload:Dictionary=graph.payloads[0]
	if payload.recipient!="enemy" or payload.element not in ["frost","ember","venom"] or payload.bank!=0 or payload.leech!=0 or payload.neighbors!=0 or payload.extra!=0: return {}
	var effects:Array=payload.effects.map(func(e):return e.kind)
	var periodic:bool = effects==["burn"] and payload.element in ["ember","venom"]
	if periodic:
		if graph.channels.size()!=1:return {}
		var channel:Dictionary=graph.channels[0]
		var burn:Dictionary=payload.effects[0]
		if channel.type!="status" or channel.scope!="victim" or channel.stack!="target" or channel.loss!="time" or channel.cap!=1:return {}
		if burn.channel!=1 or burn.interval<1 or burn.ticks<1 or burn.ticks>4 or burn.interval*burn.ticks>65 or burn.amount<=0:return {}
	elif not graph.channels.is_empty() or payload.element!="frost":return {}
	var legacy_effects:bool = not periodic and effects in [["slow","fear"],["fear"],["charm"]]
	if effects.is_empty() or effects.size()>2: return {}
	var ordered := ["damage","slow","push","pull","fear","panic","charm","burn"].filter(func(k):return k in effects)
	if ordered.size()!=effects.size(): return {}
	var landed:bool=assignment==[1,2] and graph.bodies.size()==2 and graph.rules.size()==3
	if not landed and (assignment!=[1] or graph.bodies.size()!=1 or graph.rules.size()!=2):return {}
	var body:Dictionary=graph.bodies[0]
	var path:String=body.path.kind
	var blade:bool=body.kind=="blade" and path in ["swing","thrust"] and body.shape.kind=="sector"
	var twin:bool=blade and body.get("hinge",false)
	if twin and (not periodic or path!="swing"):return {}
	if not blade and (body.kind not in ["shot","actor"] or body.shape.kind!="disk" or body.life<32 or body.life>120): return {}
	if blade and (body.shape.reach<64 or body.shape.reach>144 or body.shape.windup<1 or body.shape.active<2):return {}
	var home:Dictionary=body.get("home",{})
	if path=="sortie":
		if home.get("destination") not in ["hero","launch"] or home.get("turn") not in ["timed","paid_hit"]:return {}
		if home.turn=="timed" and effects!=["damage"]:return {}
		if body.kind!="shot" or body.path.out<1 or body.path.out>=body.life or body.path.back<1:return {}
	if path!="sortie" and not home.is_empty():return {}
	if blade:
		var blade_cast:Dictionary=graph.rules[0]
		if not _rule(blade_cast,0,"cast") or blade_cast.quota!=1:return {}
		var birth:Dictionary=blade_cast.actions[0]
		if birth.kind!="create" or birth.body!=1 or birth.count!=(2 if twin else 1) or birth.frame!="owner" or birth.heading!="nearest" or birth.offset!=0:return {}
	elif not _create(graph.rules[0],0,"cast",1,"nearest"): return {}
	if landed:
		var field:Dictionary=graph.bodies[1]
		if body.kind!="shot" or body.get("flight")!="lob" or field.kind!="zone" or field.path.kind!="fixed" or field.shape.kind!="disk" or field.shape.radius<48 or field.shape.radius>90: return {}
		if not _create(graph.rules[1],1,"land",2,"radial"): return {}
	elif body.has("flight") or path not in ["line","seek","return","rebound","sortie","swing","thrust"]:
		return {}
	var legacy:bool = path!="sortie" and legacy_effects and (cast.trigger=="auto")== (path=="rebound") and (path not in ["return","rebound"] or effects==["charm"])
	if legacy:
		ordered=effects
	elif landed or (body.kind!="shot" and not blade):
		return {}
	var contact:Dictionary=graph.rules[-1]
	var quota:=2 if path=="rebound" else 1
	if periodic and path=="seek":quota=contact.quota
	if periodic and blade:quota=2 if twin else 1
	if quota<1 or quota>2:return {}
	if not _rule(contact,2 if landed else 1,"contact") or contact.select.kind!="subject" or contact.policy!="once" or contact.quota!=quota or contact.each!=(1 if blade else quota): return {}
	if contact.actions[0].kind!="apply" or contact.actions[0].payload!=1: return {}
	var mode := {"trigger":cast.trigger,"path":path,"effects":ordered,"landed":landed,"quota":quota}
	if not legacy:
		if contact.actions[0].origin!="source": return {}
		if "push" in effects and body.get("push_direction","") not in ["","away_from_owner","along_aim"]: return {}
		mode.extended=true
		mode.blade=blade
		mode.twin=twin
		mode.return_path=path in ["return","sortie"]
		mode.turn="contact_applied" if path=="sortie" and home.turn=="paid_hit" else "timer"
		mode.anchor=home.get("destination","hero")
		mode.return_age=body.path.out if path=="sortie" else body.path.get("age",0)
		mode.periodic=periodic
		mode.element=payload.element
		if periodic:
			mode.interval=payload.effects[0].interval
			mode.doses=payload.effects[0].ticks
		mode.push_direction=body.get("push_direction","")
	return mode

# Neutral contact packets share one ledger contract across delivery kinds.
# Other packet, link and utility shapes remain outside this profile.
static func _neutral_contact(graph:Dictionary,assignment:Array)->Dictionary:
	if assignment!=[1] or graph.bodies.size()!=1 or graph.rules.size()!=2 or not graph.channels.is_empty():return {}
	var cast:Dictionary=graph.cast
	if not cast.requires_target or cast.trigger not in ["auto","start_walking","stop_walking","hurt"] or cast.cooldown<85 or cast.cooldown>230:return {}
	var payload:Dictionary=graph.payloads[0]
	if payload.recipient!="enemy" or payload.effects.size()!=1 or payload.bank!=0 or payload.leech!=0 or payload.neighbors!=0 or payload.extra!=0 or payload.share!=0:return {}
	var effect:String=payload.effects[0].kind
	if effect not in ["damage","pull","push","slow","fear","panic","stun"]:return {}
	var body:Dictionary=graph.bodies[0]
	var path:String=body.path.kind
	var blade:bool=body.kind=="blade" and path in ["swing","thrust"] and body.shape.kind=="sector"
	var lob:bool=body.kind=="shot" and path=="line" and body.get("flight")=="lob" and body.shape.kind=="disk"
	var helper:bool=body.kind=="actor" and path=="seek" and body.shape.kind=="disk" and body.get("vitality",0)>0
	if not (blade or lob or helper) or body.has("utility") or body.has("home") or body.has("hinge"):return {}
	if blade and (body.shape.reach<64 or body.shape.reach>144 or body.shape.windup<1 or body.shape.active<2):return {}
	if not blade and (body.life<42 or body.life>75):return {}
	var launch:Dictionary=graph.rules[0]
	if not _rule(launch,0,"cast") or launch.quota!=1 or launch.select.kind!="self" or launch.policy!="event":return {}
	var birth:Dictionary=launch.actions[0]
	if birth.kind!="create" or birth.body!=1 or birth.count!=1 or birth.heading!="nearest" or birth.offset!=0:return {}
	if birth.frame!=("owner" if blade else "world"):return {}
	var rule:Dictionary=graph.rules[1]
	if not _rule(rule,1,"contact") or rule.select.kind!="subject" or rule.policy!="once" or rule.quota!=1 or rule.each!=1:return {}
	var action:Dictionary=rule.actions[0]
	if action.kind!="apply" or action.payload!=1 or action.origin!="source":return {}
	if effect=="push" and body.get("push_direction","") not in ["","away_from_owner","along_aim"]:return {}
	return {"bridge":true,"trigger":cast.trigger,"path":path,"effects":[effect],"landed":false,"quota":1,
		"extended":true,"blade":blade,"lob":lob,"helper":helper,"blade_reach":body.shape.get("reach",0),"push_direction":body.get("push_direction","")}

static func _rule(rule:Dictionary,source:int,event:String)->bool:
	return rule.source==source and rule.event==event and rule.delay==0 and rule.repeat==1 and rule.tests.is_empty() and rule.actions.size()==1

static func _create(rule:Dictionary,source:int,event:String,body:int,heading:String)->bool:
	if not _rule(rule,source,event) or rule.quota!=1: return false
	var action:Dictionary=rule.actions[0]
	return action.kind=="create" and action.body==body and action.count==1 and action.frame=="world" and action.heading==heading and action.offset==0

static func trial(spell, mode:Dictionary, lane:String, deadline:int)->Dictionary:
	var world:=Arena.new()
	world.run_seed=91136
	var origin:=world.caster
	world.aim=Vector2.LEFT
	world.focus=origin+Vector2(-190,0)
	var stationary:bool=mode.get("stationary",false)
	var cast_at:int={"auto":0,"start_walking":4,"hurt":8,"stop_walking":12}.get(mode.trigger,-1)
	var offsets:Array=[Vector2(76,0),Vector2(102,12),Vector2(122,-14)] if "charm" in mode.effects else [Vector2(100,0),Vector2(150,12)]
	if mode.get("return_path",false):offsets=[Vector2(66,8),Vector2(156,23)]
	if mode.get("blade",false):offsets=[Vector2(62,0),Vector2(-64,0),Vector2(205,0)]
	if mode.get("periodic",false) and mode.path=="seek":offsets=[Vector2(66,0),Vector2(120,10),Vector2(186,-10)]
	if lane=="outside":offsets=[Vector2(184,0),Vector2(218,30)] if mode.get("blade",false) else [Vector2(670,0),Vector2(700,30)]
	if mode.path=="rebound": offsets=[Vector2(75,0),Vector2(99,25),Vector2(118,-12),Vector2(125,28)]
	if lane=="swap":
		var first:Vector2=offsets[0]
		offsets[0]=offsets[1]
		offsets[1]=first
	if lane=="no_target": offsets=[]
	if lane=="crowd": offsets=[Vector2(100,0),Vector2(138,11),Vector2(151,-13)]
	if stationary and lane!="no_target":
		var near:float=100.0 if mode.placed else mode.radius-5.0
		var beyond:float=near+mode.radius+25.0 if mode.placed else mode.radius+24.0
		offsets=[Vector2(near,0),Vector2(beyond,0)]
		if lane=="swap":offsets.reverse()
		if lane=="crowd":offsets=[Vector2(near,0),Vector2(near+12,5),Vector2(near+14,-6)]
		if lane=="miss" and not mode.placed:offsets=[Vector2(near+185,0),Vector2(near+220,0)]
	for i in offsets.size(): world.add(i+1,origin+offsets[i],1.0 if lane=="lethal" and i==0 else 900.0)
	var runtime:=Runtime.new(spell,world)
	var ticks:int=spell.data.cooldown+14 if lane=="near" else 27 if lane in ["no_edge","no_target"] else 82
	if mode.get("bridge",false):ticks=17 if lane in ["no_edge","no_target"] else 68
	if lane=="lethal":ticks=mini(spell.data.cooldown,spell.data.effective.bodies[0].life)
	if mode.get("extended",false) and lane not in ["no_edge","no_target"]:
		if mode.get("periodic",false) or mode.path=="rebound":ticks=mini(ticks,spell.data.cooldown) if mode.trigger=="auto" else ticks
		# A rebound is checked to the end of its body's lifetime, with
		# enough observation after the last allowed hit for fear movement.
		if mode.path=="rebound" and mode.trigger=="auto":
			ticks=mini(ticks,spell.data.effective.bodies[0].life+18)
	if stationary:ticks=cast_at+maxi(mode.life,mode.duration)+4
	var stationary_frames:Dictionary={}
	var hp_before:float=world.hp
	var facts:Array=[]
	var movement_edges:Array=[]
	var previous_walk:=false
	var frame_points:Array=[]
	var eligible:Dictionary={}
	var panic_motion:Dictionary={}
	var injury:Array=[]
	var motion:Dictionary={}
	var stun_state:Dictionary={}
	var miss_frame:int=10 if mode.trigger=="hurt" else 14 if mode.trigger=="stop_walking" else 6 if mode.trigger=="start_walking" else 3
	if stationary:miss_frame=cast_at+1 if mode.placed else -1
	var failed:=false
	for frame in ticks:
		if frame%8==0 and Time.get_ticks_msec()>deadline:
			failed=true
			break
		if lane=="miss" and frame==miss_frame:
			for f in world.foes.values():
				f.pos+=Vector2(0,850)
				f.previous=f.pos
		if mode.trigger=="hurt" and frame==8 and lane!="no_edge":
			var before_hp:float=world.hp
			world.hp=maxf(0.0,world.hp-runtime.absorb(5.0))
			if world.hp>0.0 and world.hp<before_hp:
				runtime.hurt()
				injury.append([frame,before_hp-world.hp])
		runtime.before_movement()
		world.before=world.caster
		var phase:int=frame%spell.data.cooldown
		if mode.trigger!="auto" and (lane!="no_edge" or mode.trigger=="hurt") and ((phase>=4 and phase<12) or (phase>=22 and phase<25)):
			world.move_owner(world.caster+Vector2(0,2))
		if mode.get("return_path",false):
			var first_edge:int=0 if mode.trigger=="auto" else 4 if mode.trigger=="start_walking" else 12
			if lane not in ["no_edge","no_target"] and frame>first_edge and frame<first_edge+23:world.move_owner(world.caster+Vector2(0,2))
		if stationary and lane!="no_edge" and frame>cast_at+2 and frame<cast_at+8:
			world.move_owner(world.caster+Vector2(0,3))
		var walked:=world.caster.distance_to(world.before)>0.01
		if walked!=previous_walk: movement_edges.append([frame,"start_walking" if walked else "stop_walking"])
		previous_walk=walked
		runtime.move_player()
		# Apply only the runtime's active orders using Practice's normal foe
		# step length. Keep the other foes stationary as a negative control.
		for id in world.foes:
			var foe:Dictionary=world.foes[id]
			if foe.order not in ["fear","charm","panic"] or foe.held or foe.stagger: continue
			var step:Vector2=foe.direction*0.85*(1.0-foe.slow/100.0)
			var prior:Vector2=foe.pos
			var pad:=Vector2.ONE*float(foe.radius)
			foe.pos=(prior+step).clamp(Arena.ARENA.position+pad,Arena.ARENA.end-pad).snapped(Vector2.ONE/256)
			if foe.order=="panic" and "panic" in mode.effects:
				var moved:Vector2=foe.pos-prior
				if not panic_motion.has(id):panic_motion[id]=[]
				var directions:Array=panic_motion[id]
				if not moved.is_zero_approx() and (directions.is_empty() or directions.back().dir.dot(moved.normalized())<0.3):
					var sample:Dictionary={"tick":frame,"dir":moved.normalized()}
					if mode.get("bridge",false):
						sample.merge({"from":prior,"to":foe.pos,"body":runtime.holds.get(id,{}).get("id",-1)})
					directions.append(sample)
		if stationary:
			# After direct contact, put a separate foe in reach of a recruited
			# ally. The native ally alone pays the resulting secondary hit.
			if mode.effects==["charm"] and frame==cast_at+5 and lane in ["near","swap"]:
				var recruited:int=1 if lane=="near" else 2
				if world.foes[recruited].order=="charm":
					world.foes[3-recruited].pos=world.foes[recruited].pos+Vector2(22,2)
					world.foes[3-recruited].previous=world.foes[3-recruited].pos
			var sample:Dictionary={}
			for id in world.foes:
				var f:Dictionary=world.foes[id]
				sample[id]={"pos":f.pos,"radius":f.radius,"eligible":world.targetable(id),"order":f.order,"slow":f.slow}
			stationary_frames[frame]={"hero":world.caster,"foes":sample}
		runtime.resolve_practice([])
		if runtime.stopped or runtime.fault!="" or world.dense:
			failed=true
			break
		if mode.get("bridge",false):
			if mode.get("helper",false):
				for actor in runtime.bodies.values():
					if actor.type==1 and not actor.gone:
						if not motion.has(actor.id):motion[actor.id]=[]
						motion[actor.id].append({"tick":runtime.tick,"point":actor.pos})
			if "stun" in mode.effects:
				for id in world.foes:
					if world.foes[id].stagger and runtime.holds.get(id,{}).get("kind","")=="stun":
						stun_state[id]=runtime.holds[id].duplicate(true)
		for event in runtime.events:
			if event.kind not in EVENTS and not (mode.get("bridge",false) and (event.kind=="stun" or stationary and event.kind=="placed")): continue
			if not mode.get("extended",false) and event.kind in ["push","pull","payment","turn","panic"]: continue
			var row:Dictionary=event.duplicate(true)
			if event.kind=="return": row.hero=world.caster
			if mode.get("bridge",false) and event.kind=="spawn":
				var born:Dictionary=runtime.bodies.get(event.id,{})
				row.cast_token=born.get("root",-1)
				row.body_origin=born.get("origin",Vector2.INF)
			facts.append(row)
		if stationary:
			for field in runtime.bodies.values():
				if field.type==1 and not field.gone:
					frame_points.append({"id":field.id,"pos":field.pos,"tick":runtime.tick})
		if mode.landed:
			for field in runtime.bodies.values():
				if field.type!=2: continue
				frame_points.append({"id":field.id,"pos":field.pos})
				if eligible.has(field.id): continue
				var nearby:Array=[]
				for id in world.foes:
					if world.targetable(id) and world.foes[id].pos.distance_to(field.pos)<field.def.shape.radius: nearby.append(id)
				eligible[field.id]=nearby
	runtime.stop()
	return {} if failed else {"events":facts,"edges":movement_edges,"offsets":offsets,"frames":frame_points,"eligible":eligible,"ticks":ticks,"origin":origin,"panic_motion":panic_motion,"injury":injury,"motion":motion,"stun_state":stun_state,"stationary_frames":stationary_frames,"hp_before":hp_before,"hp_after":world.hp}

static func _events(trial:Dictionary, kind:String, body:int=-1)->Array:
	return trial.events.filter(func(e):return e.kind==kind and (body<0 or e.get("id")==body))

static func _survival_contrast(survivor:Dictionary, lethal:Dictionary)->Dictionary:
	if survivor.is_empty() or lethal.is_empty() or survivor.offsets!=lethal.offsets:return {}
	var survived_hits:=_events(survivor,"hit")
	var lethal_hits:=_events(lethal,"hit")
	if survived_hits.is_empty() or lethal_hits.size()!=1:return {}
	var hit:Dictionary=survived_hits[0]
	var killed:Dictionary=lethal_hits[0]
	if hit.id!=killed.id or hit.tick!=killed.tick or hit.target!=killed.target:return {}
	if hit.target!=1 or hit.applied!=["damage","fear"] or killed.applied!=["damage"]:return {}
	var survived_pay:=_events(survivor,"payment",hit.id).filter(func(e):return e.tick==hit.tick)
	var lethal_pay:=_events(lethal,"payment")
	if survived_pay.size()!=1 or lethal_pay.size()!=1:return {}
	var damage:Dictionary=survived_pay[0]
	var final_damage:Dictionary=lethal_pay[0]
	if damage.target!=hit.target or final_damage.target!=hit.target or final_damage.id!=hit.id or final_damage.tick!=hit.tick:return {}
	if damage.payload!=1 or final_damage.payload!=1 or damage.secondary or final_damage.secondary or damage.periodic or final_damage.periodic:return {}
	if damage.killed or not final_damage.killed or damage.amount<=0 or final_damage.amount!=1 or damage.attempt!=final_damage.attempt:return {}
	var fears:=_events(survivor,"fear",hit.id).filter(func(e):return e.target==hit.target and e.tick==hit.tick)
	if fears.size()!=1 or not _events(lethal,"fear").is_empty() or not _events(lethal,"fled").is_empty():return {}
	return {"target":hit.target,"contact_tick":hit.tick,"survivor":{"damage_paid":damage.amount,"killed":false,"fear_applied":true},"lethal":{"damage_paid":final_damage.amount,"killed":true,"fear_applied":false}}

static func project(trial:Dictionary, mode:Dictionary, lane:String, cooldown:int)->Dictionary:
	var casts:=_events(trial,"cast").map(func(e):return e.tick)
	var edges:Array=trial.edges.filter(func(e):return e[1]==mode.trigger).map(func(e):return e[0])
	var expected:int=0 if mode.trigger=="auto" else 4 if mode.trigger=="start_walking" else 8 if mode.trigger=="hurt" else 12
	var row:={"fixture":lane,"trigger":mode.trigger,"tested_ticks":trial.ticks,"walk_edges":edges,"cast_ticks":casts}
	if mode.trigger=="hurt":
		if lane=="no_edge" and not trial.injury.is_empty():return {}
		if lane!="no_edge" and (trial.injury.size()!=1 or trial.injury[0][0]!=expected or trial.injury[0][1]<=0):return {}
		row.injury=trial.injury
	if lane in ["no_target","no_edge"]:
		if not trial.events.is_empty(): return {}
		if mode.get("bridge",false) and ((lane=="no_target")!=trial.offsets.is_empty()):return {}
		if lane=="no_target" and mode.trigger in ["start_walking","stop_walking"] and edges.is_empty(): return {}
		if lane=="no_edge" and mode.trigger!="hurt" and not trial.edges.is_empty(): return {}
		return row.merged({"foes":trial.offsets.size(),"contacts":[]})
	if lane=="outside" and casts.is_empty() and mode.get("periodic",false) and mode.path=="seek":
		return row.merged({"contacts":[],"foes":trial.offsets.size()}) if trial.events.is_empty() else {}
	if casts.is_empty() or casts[0]!=expected: return {}
	if mode.get("bridge",false):
		if casts!=[expected]:return {}
		if mode.trigger in ["start_walking","stop_walking"] and expected not in edges:return {}
	if lane=="near" and not mode.get("bridge",false):
		if mode.get("periodic",false) and mode.trigger=="auto" or mode.path=="rebound" and mode.get("extended",false):
			if casts!=[expected]:return {}
		else:
			if casts!=[expected,expected+cooldown]: return {}
			row.cooldown_ticks=casts[1]-casts[0]
	var roots:=_events(trial,"spawn").filter(func(e):return e.parent==0 and e.tick==expected)
	if roots.size()!=(2 if mode.get("twin",false) else 1): return {}
	var body:int=roots[0].id
	if mode.get("bridge",false):
		var launch:Dictionary=_events(trial,"cast")[0]
		var root:Dictionary=roots[0]
		if _events(trial,"spawn").size()!=1 or root.type!=1 or root.gen!=0 or root.ordinal!=1 or root.credit!="spell":return {}
		if body<=0 or launch.cast<=0 or root.get("cast_token",-1)!=launch.cast or body==launch.cast:return {}
		if not root.get("body_origin",Vector2.INF).is_equal_approx(launch.origin):return {}
		# A sweep spawns at its blade tip. The native anchor still
		# belongs to the cast, and the tip starts exactly one reach out.
		var radius:float=mode.blade_reach if mode.path=="swing" else 0.0
		if absf(root.pos.distance_to(launch.origin)-radius)>0.02:return {}
	var hero:Vector2=_events(trial,"cast")[0].origin if mode.get("blade",false) else roots[0].pos
	var near:int=0
	var closest:=INF
	for i in trial.offsets.size():
		var distance:float=(trial.origin+trial.offsets[i]).distance_to(hero)
		if distance<closest:
			near=i+1
			closest=distance
	if near<=0: return {}
	if not mode.landed and not mode.get("lob",false) and roots[0].dir.dot(hero.direction_to(trial.origin+trial.offsets[near-1]))<0.98: return {}
	row.selected_at_cast=near
	if mode.get("twin",false):return _closing_pair(trial,mode,lane,roots,near,hero,row)
	if mode.landed:
		var land:=_events(trial,"land",body)
		if land.size()!=1 or land[0].target!=near or not _events(trial,"hit",body).is_empty(): return {}
		var field:=_events(trial,"spawn").filter(func(e):return e.parent==body and e.type==2 and e.tick==land[0].tick)
		if field.size()!=1 or field[0].pos.distance_to(land[0].pos)>0.02: return {}
		body=field[0].id
		var frames:Array=trial.frames.filter(func(e):return e.id==body)
		if frames.size()<12 or frames.any(func(e):return e.pos.distance_to(land[0].pos)>0.02): return {}
		row.merge({"land_tick":land[0].tick,"field_birth":field[0].tick,"field_still_ticks":frames.size(),"eligible":trial.eligible.get(body,[])})
	var hits:=_events(trial,"hit",body)
	if mode.get("bridge",false):
		if _events(trial,"hit").size()!=hits.size():return {}
		if hits.any(func(e):return e.tick<roots[0].tick or e.tick>=trial.ticks or e.payload!=1 or e.packet<=0 or e.element!="neutral"):return {}
	if mode.get("lob",false):
		var destination:=_events(trial,"destination",body)
		var land:=_events(trial,"land",body)
		if destination.size()!=1 or land.size()!=1 or destination[0].target!=near or land[0].target!=near:return {}
		if land[0].tick<=expected or land[0].tick-expected!=destination[0].duration:return {}
		if hits.any(func(e):return e.tick<land[0].tick):return {}
		row.land_tick=land[0].tick
	if mode.get("helper",false) and lane not in ["miss","outside"] and not hits.is_empty():
		var samples:Array=trial.motion.get(body,[])
		var goal:Vector2=trial.origin+trial.offsets[near-1]
		var prior_tick:int=roots[0].tick-1
		var approached:=false
		for sample in samples:
			if sample.tick<=prior_tick or sample.tick>=trial.ticks:return {}
			prior_tick=sample.tick
			if sample.tick<hits[0].tick and sample.point.distance_to(goal)<roots[0].pos.distance_to(goal)-4.0:
				approached=true
		if not approached:return {}
		row.helper_moved_before_contact=true
	if lane in ["miss","outside"]:
		if not hits.is_empty() or mode.effects.any(func(k):return not _events(trial,"payment" if k in ["damage","burn"] else k).is_empty()): return {}
		if not _return_evidence(trial,mode,lane,body,expected,-1,row):return {}
		return row.merged({"contacts":[]})
	if hits.size()!=mode.quota or (not mode.landed and hits[0].target!=near): return {}
	if mode.get("extended",false) and (mode.path=="rebound" or mode.get("periodic",false) and mode.path=="seek"):
		if trial.offsets.size()<=hits.size() or hits.map(func(e):return e.target).count(hits[0].target)!=1:return {}
		row.merge({"contact_cap_witness":hits.size(),"foes_in_fixture":trial.offsets.size()})
	var contacts:Array=[]
	for hit in hits:
		var contact:=_effect(trial,mode,body,hit)
		if contact.is_empty(): return {}
		contacts.append(contact)
	if mode.path=="rebound":
		var rebound:=_events(trial,"rebound",body)
		if rebound.is_empty() or hits[0].target==hits[1].target or rebound[0].target!=hits[1].target or rebound[0].tick!=hits[0].tick:return {}
		row.rebound_target=hits[1].target
	if not _return_evidence(trial,mode,lane,body,expected,hits[0].tick,row):return {}
	if mode.path=="return" and not mode.get("return_path",false):
		var arrivals:=_events(trial,"return",body)
		if arrivals.size()!=1 or arrivals[0].tick<=hits[0].tick or arrivals[0].pos.distance_to(arrivals[0].hero)>0.02:return {}
		row.return_to_hero_tick=arrivals[0].tick
	if lane=="crowd" and (row.eligible.size()!=3 or contacts.size()!=1): return {}
	return row.merged({"contacts":contacts})

static func _effect(trial:Dictionary, mode:Dictionary, body:int, hit:Dictionary)->Dictionary:
	var result:={"target":hit.target,"tick":hit.tick,"effects":mode.effects}
	if hit.applied!=mode.effects: return {}
	if mode.get("periodic",false):
		if hit.element!=mode.element:return {}
		var periodic:=_events(trial,"payment",body).filter(func(e):return e.target==hit.target)
		if periodic.size()!=mode.doses:return {}
		var doses:Array=[]
		for i in periodic.size():
			var paid:Dictionary=periodic[i]
			if not paid.periodic or paid.amount<=0 or paid.tick!=hit.tick+(i+1)*mode.interval:return {}
			doses.append([paid.tick,paid.amount])
		return result.merged({"element":mode.element,"periodic_payments":doses})
	for kind in mode.effects:
		var marks:=_events(trial,"payment" if kind=="damage" else kind,body).filter(func(e):return e.target==hit.target and e.tick==hit.tick)
		if marks.size()!=1:return {}
		match kind:
			"damage":
				var payment:Dictionary=marks[0]
				if payment.amount<=0 or payment.secondary or payment.periodic or payment.payload!=1:return {}
				if mode.get("bridge",false) and (payment.packet!=hit.packet or not is_equal_approx(payment.amount,hit.amount)):return {}
				result.damage_paid=payment.amount
			"push", "pull":
				var force:Dictionary=marks[0]
				var basis:String=mode.push_direction if kind=="push" else ""
				if force.amount<=0 or force.payload!=1:return {}
				if mode.get("bridge",false):
					if not is_equal_approx(force.amount,force.pos.distance_to(force.origin)):return {}
					if not force.origin.is_equal_approx(hit.recipient_at):return {}
				if basis=="along_aim":
					if force.get("basis","")!=basis or (force.pos-force.origin).dot(force.axis)<=0.02:return {}
				else:
					var distance_change:float=force.pos.distance_to(force.from)-force.origin.distance_to(force.from)
					if distance_change*(1 if kind=="push" else -1)<=0.02:return {}
					if basis=="away_from_owner" and force.from.distance_to(force.at)>0.02:return {}
				result.displacement={"kind":kind,"px":roundi(force.amount*100)/100.0,"reference":basis if basis!="" else "source"}
			"fear":
				var moved:=_events(trial,"fled",body).filter(func(e):return e.target==hit.target and not e.object and e.pos.distance_to(e.at)>e.origin.distance_to(e.at))
				if moved.is_empty():return {}
				var event:Dictionary=moved[0]
				if mode.get("bridge",false) and (event.tick<=hit.tick or event.tick>=marks[0].end):return {}
				result.fled_px=roundi((event.pos.distance_to(event.at)-event.origin.distance_to(event.at))*100)/100.0
			"panic":
				var sample:Array=trial.panic_motion.get(hit.target,[]).filter(func(e):return e.tick>hit.tick and e.tick<marks[0].end)
				if sample.size()<2 or not _events(trial,"fear",body).is_empty():return {}
				if mode.get("bridge",false):
					var prior_tick:int=hit.tick
					var prior_dir:=Vector2.ZERO
					for step in sample:
						var travel:Vector2=step.to-step.from
						if step.body!=body or step.tick<=prior_tick or travel.is_zero_approx() or not travel.normalized().is_equal_approx(step.dir):return {}
						if prior_dir.dot(step.dir)>=0.3:return {}
						prior_tick=step.tick
						prior_dir=step.dir
				result.panic_direction_change_ticks=[sample[0].tick,sample[1].tick]
			"stun":
				var hold:Dictionary=trial.stun_state.get(hit.target,{})
				if hold.get("id",-1)!=body or hold.get("start",-1)!=hit.tick or hold.get("kind","")!="stun":return {}
				if marks[0].end<=hit.tick+1:return {}
				result.stun_ticks=marks[0].end-hit.tick-1
			"slow":
				if marks[0].amount<=0 or marks[0].duration<=0:return {}
				result.slow_percent=marks[0].amount
				result.slow_ticks=marks[0].duration
			"charm":
				var pays:=_events(trial,"ally_hit",body).filter(func(e):return e.ally==hit.target and e.target!=hit.target and e.amount>0)
				var released:=_events(trial,"release",body).filter(func(e):return e.target==hit.target and e.normal and e.tick>hit.tick)
				if pays.is_empty() or released.size()!=1 or pays[0].tick<hit.tick or pays[0].tick>=released[0].tick:return {}
				result.ally_hit=[pays[0].target,pays[0].tick,pays[0].amount]
				result.released_tick=released[0].tick
	return result

static func _return_evidence(trial:Dictionary,mode:Dictionary,lane:String,body:int,cast:int,hit:int,row:Dictionary)->bool:
	if not mode.get("return_path",false):return true
	var turns:=_events(trial,"turn",body)
	var arrivals:=_events(trial,"return",body)
	if mode.turn=="contact_applied" and lane=="miss":
		if not turns.is_empty() or not arrivals.is_empty():return false
		row.returned=false
		return true
	if turns.size()!=1 or arrivals.size()!=1 or arrivals[0].tick<=turns[0].tick:return false
	if mode.turn=="timer" and turns[0].tick-cast!=mode.return_age:return false
	if mode.turn=="contact_applied" and turns[0].tick!=hit:return false
	var arrived:Dictionary=arrivals[0]
	var spawned:=_events(trial,"spawn",body)
	if spawned.size()!=1:return false
	var launch:Vector2=spawned[0].pos
	var hero:Vector2=arrived.hero
	if hero.distance_to(launch)<2.0:return false
	if arrived.pos.distance_to(launch if mode.anchor=="launch" else hero)>0.02:return false
	row.merge({"turn_cause":mode.turn,"turn_tick":turns[0].tick,"arrived_tick":arrived.tick,"anchor":mode.anchor,
		"anchor_px":[arrived.pos.x,arrived.pos.y],"hero_px":[hero.x,hero.y],"launch_px":[launch.x,launch.y]})
	return true


static func _closing_pair(trial:Dictionary,mode:Dictionary,lane:String,roots:Array,near:int,hero:Vector2,row:Dictionary)->Dictionary:
	var ids:Array=roots.map(func(e):return e.id)
	var first:Dictionary=roots[0]
	var second:Dictionary=roots[1]
	if first.type!=second.type or first.id==second.id or first.dir.dot(second.dir)<0.98:return {}
	var sides:float=first.dir.cross(first.pos-hero)*second.dir.cross(second.pos-hero)
	if sides>=-1.0:return {}
	var hits:=_events(trial,"hit").filter(func(e):return e.id in ids)
	var payments:=_events(trial,"payment").filter(func(e):return e.id in ids)
	if lane in ["miss","outside"]:
		return row.merged({"posed_copies":2,"contacts":[]}) if hits.is_empty() and payments.is_empty() else {}
	if hits.size()!=2 or payments.size()!=mode.doses:return {}
	var copies:Array=[]
	for hit in hits:
		var ord:int=ids.find(hit.id)+1
		if ord in copies or hit.target!=near or hit.applied!=["burn"] or hit.element!=mode.element:return {}
		var born:Dictionary=roots[ord-1]
		# Compare each copy's transverse motion to the common launch axis.
		if absf(born.dir.cross(hit.actor_at-hero))>=absf(born.dir.cross(born.pos-hero)):return {}
		copies.append(ord)
	var stream:Array=[]
	for i in payments.size():
		var paid:Dictionary=payments[i]
		if paid.id!=hits[0].id or paid.target!=near or not paid.periodic or paid.amount<=0:return {}
		if paid.tick!=hits[0].tick+(i+1)*mode.interval:return {}
		stream.append([paid.tick,paid.amount])
	return row.merged({"posed_copies":2,"contacts":[{"target":near,"fixture_copy_indices":copies,
		"contact_ticks":hits.map(func(e):return e.tick),"element":mode.element,"shared_recipient_stream":stream}]})
