extends RefCounted
## Bounded same-proposal trials for connected elemental delivery. The world
## and all events come from the ordinary native runtime. Only the compact
## observation leaves the session.
const Arena := preload("res://scripts/spells/Battlefield.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const Vertical := preload("res://scripts/prayer/VerticalVenomObservations.gd")
const Annulus := preload("res://scripts/prayer/AnnulusVenomObservations.gd")
const TimedField := preload("res://scripts/prayer/TimedFieldObservations.gd")
const EVENTS := ["cast","spawn","acquire","land","hit","payment","shock","turn","return"]

static func observe(spell, scope:Dictionary, deadline:int)->Dictionary:
	if not Vertical.profile(spell.data.effective,scope.assignment).is_empty():
		return Vertical.observe(spell,scope,deadline)
	if not Annulus.profile(spell.data.effective,scope.assignment).is_empty():
		return Annulus.observe(spell,scope,deadline)
	if not TimedField.profile(spell.data.effective,scope.assignment).is_empty():
		return TimedField.observe(spell,scope,deadline)
	var mode := profile(spell.data.effective,scope.assignment)
	if mode=="": return {}
	var captured:Array = []
	var shown:Array = []
	var lanes := ["empty","rank","swap","miss"]
	if mode=="ranked_burn": lanes.append("out_of_range")
	if (mode=="landed_burn" or mode.begins_with("landed/")): lanes = ["empty","land","vacate","crowd"]
	for lane in lanes:
		var capture := _trial(spell,mode,lane,deadline)
		if capture.is_empty(): return {}
		var result := project(capture,mode,lane,spell.data.cooldown)
		if result.is_empty(): return {}
		captured.append(capture)
		shown.append(result)
	if mode.begins_with("return/") or mode=="ranked_burn":
		if shown[1].target==shown[2].target: return {}
		if mode.begins_with("return/timer/") and shown[1].turn_after_cast!=shown[3].turn_after_cast: return {}
	return {"public":{"version":1,"proposal":scope.proposal,"assignment":scope.assignment.duplicate(),"trials":shown},"cases":captured}

static func profile(graph:Dictionary, assignment:Array)->String:
	var cast:Dictionary = graph.cast
	if cast.trigger!="auto" or not cast.requires_target or cast.cooldown<85 or cast.cooldown>110:
		return ""
	if graph.payloads.size()!=1: return ""
	var payload:Dictionary = graph.payloads[0]
	if payload.recipient!="enemy" or payload.effects.size()!=1 or payload.bank!=0 or payload.leech!=0 or payload.neighbors!=0 or payload.extra!=0:
		return ""
	if payload.effects[0].kind=="burn":
		if graph.channels.size()!=1: return ""
		var channel:Dictionary = graph.channels[0]
		if channel.type!="status" or channel.scope!="victim" or channel.stack!="target" or channel.loss!="time" or channel.cap!=1:
			return ""
	elif not graph.channels.is_empty(): return ""
	var mode := ""
	if assignment==[1] and graph.bodies.size()==1 and graph.rules.size()==2:
		var shot:Dictionary = graph.bodies[0]
		if shot.kind!="shot" or shot.shape.kind!="disk" or shot.life<70 or shot.life>150:
			return ""
		var heading:String = graph.rules[0].actions[0].get("heading","") if graph.rules[0].actions.size()==1 else ""
		if not _create(graph.rules[0],0,"cast",1,heading) or not _contact(graph.rules[1],1,1):
			return ""
		if heading=="largest" and shot.path.kind=="seek" and shot.get("guidance",{}).get("order")=="largest" and shot.guidance.get("contact")=="locked" and payload.element=="ember" and payload.effects[0].kind=="burn":
			mode="ranked_burn"
		if heading=="nearest" and shot.path.kind=="sortie":
			var home:Dictionary = shot.get("home",{})
			var turn:String = home.get("turn","timed")
			if turn=="timed": turn="timer"
			var anchor:String = home.get("destination","hero")
			var supported:bool = (payload.element in ["ember","venom"] and payload.effects[0].kind=="burn") or (payload.element=="storm" and payload.effects[0].kind=="damage")
			if supported and (turn=="timer" or (turn=="paid_hit" and payload.effects[0].kind=="damage")) and anchor in ["hero","launch"]:
				mode="return/%s/%s/%s"%[turn,anchor,payload.element]

	if assignment==[1,2] and graph.bodies.size()==2 and graph.rules.size()==3:
		var shot:Dictionary = graph.bodies[0]
		var field:Dictionary = graph.bodies[1]
		if (shot.kind=="shot" and shot.get("flight") in ["lob","fall"] and field.kind=="zone" and field.path.kind=="fixed"
			and field.shape.kind=="disk" and field.shape.radius>=40 and field.shape.radius<=140
			and _create(graph.rules[0],0,"cast",1,"nearest") and _create(graph.rules[1],1,"land",2,"radial")
			and graph.rules[2].quota>=1 and graph.rules[2].quota<=3
			and _contact(graph.rules[2],2,graph.rules[2].quota) and payload.element=="ember" and payload.effects[0].kind=="burn"):
			mode="landed_burn" if shot.flight=="lob" and graph.rules[2].quota==3 else "landed/%s/%d"%[shot.flight,graph.rules[2].quota]
	return mode

static func _one_action(rule:Dictionary, source:int, event:String)->bool:
	return (rule.source==source and rule.event==event and rule.delay==0 and rule.repeat==1
		and rule.tests.is_empty() and rule.actions.size()==1)

static func _create(rule:Dictionary, source:int, event:String, body:int, heading:String)->bool:
	if not _one_action(rule,source,event) or rule.quota!=1: return false
	var action:Dictionary = rule.actions[0]
	return (action.kind=="create" and action.body==body and action.count==1
		and action.heading==heading and action.frame=="world" and action.offset==0)

static func _contact(rule:Dictionary, source:int, quota:int)->bool:
	if not _one_action(rule,source,"contact"): return false
	return (rule.policy=="once" and rule.quota==quota and rule.each==quota and rule.select.kind=="subject"
		and rule.actions[0].kind=="apply" and rule.actions[0].payload==1)

static func _trial(spell, mode:String, lane:String, deadline:int)->Dictionary:
	var world := Arena.new()
	world.run_seed=91136
	var origin := world.caster
	world.aim=Vector2.LEFT
	world.focus=origin+Vector2(-190,0)
	var seeds:Array = []
	if lane=="out_of_range":
		seeds=[[1,0,720,500,1400,29]]
	elif lane!="empty":
		if mode=="ranked_burn":
			seeds=[[1,64,0,500,1400,12],[2,0,180,350,600,29]]
			if lane=="swap":
				seeds[0][5]=29
				seeds[1][5]=12
		else:
			seeds=[[1,110,0,900,1000,15],[2,210,60,900,1000,15]]
			if lane=="swap":
				seeds=[[1,210,60,900,1000,15],[2,110,0,900,1000,15]]
			if lane=="crowd":
				seeds=[[1,110,0,900,1000,15],[2,145,-20,900,1000,15],[3,150,15,900,1000,15],[4,170,24,900,1000,15]]
		for foe in seeds:
			world.add(foe[0],origin+Vector2(foe[1],foe[2]),foe[3])
			world.foes[foe[0]].max_hp=foe[4]
			world.foes[foe[0]].radius=foe[5]
	var runtime := Runtime.new(spell,world)
	var facts:Array = []
	var positions:Array = []
	var eligible:Dictionary = {}
	var completed:=true
	var vacate_tick:=3 if lane=="miss" else 8 if lane=="vacate" else -1
	var ticks:int = spell.data.cooldown+2
	for frame in ticks:
		if frame%8==0 and Time.get_ticks_msec()>deadline:
			completed=false
			break
		if frame==vacate_tick:
			for foe in world.foes.values():
				foe.pos+=Vector2(0,850)
				foe.previous=foe.pos
		world.before=world.caster
		if (mode.begins_with("return/") or (mode=="landed_burn" or mode.begins_with("landed/"))) and frame>=4 and frame<31:
			world.move_owner(world.caster+Vector2(0,2))
		runtime.step()
		if runtime.stopped or runtime.fault!="" or world.dense:
			completed=false
			break
		for event in runtime.events:
			if event.kind not in EVENTS: continue
			var fact:Dictionary = event.duplicate(true)
			if event.kind=="return": fact.hero_at_arrival=world.caster
			facts.append(fact)
		if (mode=="landed_burn" or mode.begins_with("landed/")):
			for body in runtime.bodies.values():
				if body.type!=2: continue
				positions.append({"id":body.id,"pos":body.pos})
				if not eligible.has(body.id):
					var ids:Array=[]
					for foe in world.foes:
						if world.targetable(foe) and world.foes[foe].pos.distance_to(body.pos)<body.def.shape.radius:
							ids.append(foe)
					eligible[body.id]=ids
	runtime.stop()
	if not completed: return {}
	return {"fixture":lane,"ticks":ticks,"manual_inputs":0,"foes":seeds,"events":facts,"origin":origin,"field_frames":positions,"field_eligible":eligible}

static func _events(trial:Dictionary, kind:String, actor:int=-1)->Array:
	return trial.events.filter(func(e):return e.kind==kind and (actor<0 or e.get("id")==actor))

static func _vec(point:Vector2)->Array:
	return [roundi(point.x*100)/100.0,roundi(point.y*100)/100.0]

static func project(trial:Dictionary, mode:String, lane:String, cooldown:int)->Dictionary:
	var casts := _events(trial,"cast").map(func(e):return e.tick)
	var fact := {"fixture":lane,"cast_ticks":casts,"manual_inputs":trial.manual_inputs}
	if lane in ["empty","out_of_range"]:
		if not trial.events.is_empty(): return {}
		return fact.merged({"ticks":trial.ticks,"foes":trial.foes.size()})
	if casts.is_empty() or casts[0]!=0: return {}
	var children := _events(trial,"spawn").filter(func(e):return e.parent==0 and e.tick==0)
	if children.size()!=1: return {}
	var actor:int = children[0].id
	var returns_home := mode.begins_with("return/")
	var turn_mode:String = mode.get_slice("/",1) if returns_home else ""
	var anchor:String = mode.get_slice("/",2) if returns_home else ""
	var element:String = mode.get_slice("/",3) if returns_home else "ember"
	if (mode=="landed_burn" or mode.begins_with("landed/")):
		if lane!="vacate" and (casts.size()!=2 or casts[1]-casts[0]!=cooldown): return {}
		var quota:int=3 if mode=="landed_burn" else int(mode.get_slice("/",2))
		return _field(trial,lane,actor,fact,quota,"" if mode=="landed_burn" else mode.get_slice("/",1))
	if lane=="miss":
		if not _events(trial,"hit").is_empty() or not _events(trial,"payment").is_empty(): return {}
		if mode=="ranked_burn" and _events(trial,"acquire",actor).is_empty(): return {}
		fact.merge({"contacts":0,"payments":0})
	else:
		if casts.size()!=2 or casts[1]-casts[0]!=cooldown: return {}
		var hits := _events(trial,"hit",actor)
		if hits.size()!=1 or hits[0].leg!="out": return {}
		var hit:Dictionary = hits[0]
		var contact := _contact_payment(trial,actor,hit,element!="storm",element)
		if contact.is_empty() or _events(trial,"payment",actor).size()!=contact.payments.size(): return {}
		fact.merge(contact)
		if mode=="ranked_burn":
			var acquisition := _events(trial,"acquire",actor)
			if acquisition.size()!=1 or acquisition[0].target!=hit.target or acquisition[0].selected_radius<=acquisition[0].other_radius: return {}
			var ranked:Array=[]
			for entry in trial.foes:
				ranked.append({"foe":entry[0],"offset_px":[entry[1],entry[2]],"hp":entry[3],"max_hp":entry[4],"radius_px":entry[5]})
			var selected := ranked.filter(func(entry):return entry.foe==hit.target)
			if selected.size()!=1 or selected[0].radius_px!=acquisition[0].selected_radius: return {}
			fact.merge({"selected_radius":acquisition[0].selected_radius,"other_radius":acquisition[0].other_radius,"rank_inputs":ranked})
		else:
			var candidates:Array=[]
			for foe in trial.foes:
				var offset := Vector2(foe[1],foe[2])
				candidates.append({"foe":foe[0],"offset":offset,"distance":offset.length()})
			candidates.sort_custom(func(a,b):return a.distance<b.distance)
			var nearest:Dictionary=candidates.front()
			if hit.target!=nearest.foe or children[0].dir.dot(nearest.offset.normalized())<0.999: return {}
			fact.merge({"nearest_at_cast":nearest.foe,"spawn_heading":_vec(children[0].dir),
				"candidate_distances_px":candidates.map(func(c):return [c.foe,roundi(c.distance*100)/100.0])})
	if returns_home:
		var turns := _events(trial,"turn",actor)
		var returns := _events(trial,"return",actor)
		if turn_mode=="paid_hit" and lane=="miss":
			if not turns.is_empty() or not returns.is_empty(): return {}
			fact.returned=false
		else:
			if turns.size()!=1 or returns.size()!=1 or returns[0].tick<=turns[0].tick: return {}
			var arrival:Dictionary = returns[0]
			var home:Vector2 = trial.origin if anchor=="launch" else arrival.hero_at_arrival
			if arrival.pos.distance_to(home)>0.02 or arrival.hero_at_arrival.distance_to(trial.origin)<2.0: return {}
			if anchor=="launch" and arrival.pos.distance_to(arrival.hero_at_arrival)<2.0: return {}
			if turn_mode=="paid_hit" and turns[0].tick!=fact.contact_tick: return {}
			if anchor=="launch": fact.launch_px=_vec(trial.origin)
			fact.merge({"turn_after_cast":turns[0].tick,"return_tick":returns[0].tick,
				"returned":true,"home_px":_vec(returns[0].pos),"hero_px":_vec(returns[0].hero_at_arrival)})
	return fact

static func _contact_payment(trial:Dictionary, actor:int, hit:Dictionary, periodic:bool, element:String)->Dictionary:
	if hit.element!=element or (periodic and "burn" not in hit.applied): return {}
	var payments:Array = []
	for event in _events(trial,"payment",actor):
		if event.target!=hit.target: continue
		if event.periodic!=periodic or event.amount<=0: return {}
		if (periodic and event.tick<=hit.tick) or (not periodic and event.tick!=hit.tick): return {}
		payments.append([event.tick,event.amount])
	if payments.is_empty(): return {}
	if not periodic and _events(trial,"shock",actor).filter(func(e):return e.target==hit.target and e.tick==hit.tick).is_empty():
		return {}
	return {"target":hit.target,"contact_tick":hit.tick,"element":element,"payments":payments}

static func _field(trial:Dictionary, lane:String, parent:int, fact:Dictionary, quota:int, flight:String)->Dictionary:
	var land := _events(trial,"land",parent)
	if land.size()!=1 or not _events(trial,"payment",parent).is_empty() or not _events(trial,"hit",parent).is_empty(): return {}
	var child := _events(trial,"spawn").filter(func(e):return e.parent==parent and e.tick==land[0].tick and e.type==2)
	if child.size()!=1 or child[0].pos.distance_to(land[0].pos)>0.02: return {}
	if flight=="fall" and land[0].pos.y<=land[0].origin.y+20: return {}
	var id:int = child[0].id
	var frames := trial.field_frames.filter(func(e):return e.id==id) as Array
	if frames.size()<16 or frames.any(func(e):return e.pos.distance_to(land[0].pos)>0.02): return {}
	var contacts:Array = []
	var payments:=0
	for hit in _events(trial,"hit",id):
		if hit.tick<=land[0].tick or contacts.any(func(e):return e.target==hit.target): return {}
		var paid := _contact_payment(trial,id,hit,true,"ember")
		if paid.is_empty(): return {}
		payments+=paid.payments.size()
		contacts.append(paid)
	var eligible:Array = trial.field_eligible.get(id,[])
	if lane=="crowd" and (eligible.size()!=4 or contacts.size()!=quota or contacts.any(func(e):return e.target not in eligible)): return {}
	if contacts.size()>quota: return {}
	if flight!="":
		fact.merge({"arrival":flight,"contact_cap":quota})
	if payments!=_events(trial,"payment",id).size() or (lane=="land" and contacts.is_empty()) or (lane=="vacate" and not contacts.is_empty()): return {}
	return fact.merged({"land_tick":land[0].tick,"field_birth_tick":child[0].tick,"land_px":_vec(land[0].pos),
		"field_px":_vec(child[0].pos),"stationary_frames":frames.size(),"eligible_at_birth":eligible,"contacts":contacts,"payments":payments})
