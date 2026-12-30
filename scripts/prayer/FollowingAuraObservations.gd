extends RefCounted
## Bounded observations for an automatic following actor that carries an
## enemy-only water/slow disk. Observations use the tested compiled spell.
const Arena := preload("res://scripts/spells/Battlefield.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")

static func observe(spell, scope:Dictionary, deadline:int)->Dictionary:
	if scope.assignment!=[1,2] or not _bound_graph(spell.data.effective): return {}
	var empty := fixture(spell,"empty",deadline)
	var crowd := fixture(spell,"crowd",deadline)
	if empty.is_empty() or crowd.is_empty() or not _follow_control(empty) or not _crowd_control(crowd): return {}
	var public := project(empty,crowd,scope)
	return {"public":public,"cases":[empty,crowd]} if not public.is_empty() else {}

static func vec(v:Vector2)->Array:return [v.x,v.y]
static func pos(v:Array)->Vector2:return Vector2(float(v[0]),float(v[1]))
static func events(t:Dictionary,k:String)->Array:return t.events.filter(func(e):return e.kind==k)

static func fixture(spell, kind:String, deadline:int)->Dictionary:
	var world := Arena.new()
	world.run_seed = 0
	world.heading = Vector2.RIGHT
	world.aim = Vector2.RIGHT
	var origin := world.caster
	var ticks := 185 if kind=="empty" else 84
	var setup := {"foes":[]}
	if kind=="crowd":
		for id in range(1,4):
			world.add(id,origin+Vector2(8+(id-1)*7,9),300.0)
			setup.foes.append({"id":id,"pos":vec(world.foes[id].pos),"hp":world.foes[id].hp})
	var runtime := Runtime.new(spell,world)
	var events_log:Array = []
	var frames:Array = []
	for i in ticks:
		if i%8==0 and Time.get_ticks_msec()>deadline: break
		world.before=world.caster
		world.move_owner(origin+Vector2(maxi(i-6,0)*2,0))
		runtime.step()
		if runtime.stopped or runtime.fault!="" or world.dense: break
		for event in runtime.events:
			if event.kind not in ["cast","spawn","hit","payment","wet","slow"]: continue
			var entry:Dictionary = event.duplicate(true)
			if entry.kind=="spawn":
				var definition:Dictionary = runtime.d.bodies[entry.type-1]
				entry.merge({"body":definition.kind,"path":definition.path.kind,"shape":definition.shape.kind})
			events_log.append(entry)
		var bodies:Array = []
		for id in runtime.bodies:
			bodies.append({"id":id,"pos":vec(runtime.bodies[id].pos)})
		var foes:Array = []
		for id in world.foes:
			var foe:Dictionary = world.foes[id]
			foes.append({"id":id,"pos":vec(foe.pos),"hp":foe.hp})
		frames.append({"tick":runtime.tick,"hero":vec(world.caster),"bodies":bodies,"foes":foes})
	var damage:float = runtime.stats.damage
	runtime.stop()
	if frames.size()!=ticks: return {}
	return {"setup":setup,"frames":frames,"tape":{"events":events_log,"inputs":[],"stats":{"damage":damage}}}

static func _bound_graph(g:Dictionary)->bool:
	var cast:Dictionary=g.get("cast",{})
	if cast.get("trigger","")!="auto" or cast.get("requires_target",true) or cast.get("cooldown",0)!=90:return false
	var bodies:Array=g.get("bodies",[])
	var payloads:Array=g.get("payloads",[])
	var rules:Array=g.get("rules",[])
	if bodies.size()!=2 or payloads.size()!=1 or rules.size()!=3 or not g.get("channels",[]).is_empty():return false
	if bodies[0].get("kind","")!="actor" or bodies[0].get("path",{}).get("kind","")!="follow":return false
	if bodies[1].get("kind","")!="zone" or bodies[1].get("shape",{})!={"kind":"disk","radius":48}:return false
	if payloads[0].get("element","")!="water" or payloads[0].get("effects",[])!=[{"kind":"slow","amount":25,"duration":24}] or payloads[0].get("recipient","")!="enemy":return false
	if rules[0].source!=0 or rules[0].event!="cast" or rules[0].quota!=1 or rules[0].actions.size()!=1 or rules[0].actions[0].get("body",0)!=1:return false
	if rules[1].source!=1 or rules[1].event!="spawn" or rules[1].quota!=1 or rules[1].actions.size()!=1 or rules[1].actions[0].get("body",0)!=2:return false
	if rules[2].source!=2 or rules[2].event!="contact" or rules[2].quota!=2 or rules[2].each!=2 or rules[2].policy!="once" or rules[2].select!={"kind":"subject"} or rules[2].actions.size()!=1 or rules[2].actions[0].get("payload",0)!=1:return false
	return true

static func _positions(fr:Dictionary,id:int)->Dictionary:
	for x in fr.bodies:
		if x.id==id:return x
	return {}

static func _follow_control(empty:Dictionary)->bool:
	if empty.setup.foes!=[]:return false
	var t:Dictionary=empty.tape
	var casts:=events(t,"cast")
	if casts.map(func(e):return e.tick)!=[0,90,180] or not events(t,"hit").is_empty() or not events(t,"payment").is_empty():return false
	var spawns:=events(t,"spawn")
	var parents:=spawns.filter(func(e):return e.type==1)
	var child:=spawns.filter(func(e):return e.type==2)
	if parents.size()!=3 or child.size()!=3:return false
	for i in 3:
		if parents[i].tick!=casts[i].tick or parents[i].parent!=0 or parents[i].body!="actor" or parents[i].path!="follow":return false
		if child[i].parent!=parents[i].id or child[i].tick!=parents[i].tick or child[i].body!="zone":return false
	var first:int=parents[0].id
	var ring:int=child[0].id
	var matched:=0
	var separated:=0
	var move:=0.0
	for fr in empty.frames:
		if fr.tick>=85:break
		if not fr.foes.is_empty():return false
		var b:=_positions(fr,first)
		var a:=_positions(fr,ring)
		if b.is_empty() or a.is_empty():continue
		if pos(a.pos).distance_to(pos(b.pos))>=0.02:return false
		matched+=1
		var hero:=pos(fr.hero)
		var p:=pos(b.pos)
		if p.x<hero.x-40 and absf(p.y-hero.y)<0.02:separated+=1
		move=maxf(move,p.distance_to(Vector2(640,390)))
	return matched>=70 and separated>=30 and move>45

static func _crowd_control(crowd:Dictionary)->bool:
	var setup:Array=crowd.setup.foes
	if setup.size()!=3:return false
	for i in 3:
		if setup[i].id!=i+1 or pos(setup[i].pos)!=Vector2(648+i*7,399) or setup[i].hp!=300:return false
	var t:Dictionary=crowd.tape
	var casts:=events(t,"cast")
	var spawns:=events(t,"spawn")
	if casts.size()!=1 or casts[0].tick!=0 or spawns.size()!=2:return false
	var parents:=spawns.filter(func(e):return e.type==1)
	var rings:=spawns.filter(func(e):return e.type==2)
	if parents.size()!=1 or rings.size()!=1:return false
	var helper:Dictionary=parents[0]
	var ring:Dictionary=rings[0]
	if ring.parent!=helper.id or ring.tick!=helper.tick or ring.body!="zone" or ring.shape!="disk":return false
	var hits:=events(t,"hit")
	var wet:=events(t,"wet")
	var slow:=events(t,"slow")
	if hits.size()!=2 or wet.size()!=2 or slow.size()!=2 or not events(t,"payment").is_empty() or t.stats.damage!=0 :return false
	var hids:Array=[]
	for h in hits:
		if h.id!=ring.id or h.tick!=1 or h.amount!=0 or h.applied!=["slow"] or h.element!="water":return false
		if h.target in hids:return false
		hids.append(h.target)
		for family in [wet,slow]:
			var match_hit:Array=family.filter(func(e):return e.id==h.id and e.target==h.target and e.tick==h.tick and e.duration==24 and e.amount>0)
			if match_hit.size()!=1:return false
	if hids.size()!=2:return false
	var first_contact:Dictionary=crowd.frames[1]
	var at:=_positions(first_contact,ring.id)
	if at.is_empty():return false
	var eligible:Array=[]
	for f in first_contact.foes:
		if pos(f.pos).distance_to(pos(at.pos))<48:eligible.append(f.id)
	eligible.sort()
	if eligible!=[1,2,3] or not hids.all(func(id):return id in eligible):return false
	var matched:=0
	var moved:=0.0
	for fr in crowd.frames:
		for f in fr.foes:
			if f.hp!=300:return false
		var p:=_positions(fr,helper.id)
		var a:=_positions(fr,ring.id)
		if p.is_empty() or a.is_empty():continue
		if pos(p.pos).distance_to(pos(a.pos))>=0.02:return false
		moved=maxf(moved,pos(p.pos).distance_to(Vector2(640,390)))
		matched+=1
	return matched>=70 and moved>45

static func project(empty:Dictionary,crowd:Dictionary,binding:Dictionary)->Dictionary:
	var parents:=events(empty.tape,"spawn").filter(func(e):return e.type==1)
	if parents.is_empty(): return {}
	var parent:int=parents[0].id
	var follow_frames:=empty.frames.filter(func(f):return not _positions(f,parent).is_empty()) as Array
	if follow_frames.is_empty(): return {}
	var samples:Array=[]
	for f in [follow_frames.front(),follow_frames.back()]:
		samples.append([f.tick,int(f.hero[0]),int(_positions(f,parent).pos[0])])
	var births:=events(crowd.tape,"spawn")
	if births.size()!=2 or crowd.frames.size()<2: return {}
	var helper:Dictionary=births[0]
	var ring:Dictionary=births[1]
	var shared:=0
	for frame in crowd.frames:
		var helper_position:=_positions(frame,helper.id)
		var ring_position:=_positions(frame,ring.id)
		# A full-window witness requires both bodies to be present throughout.
		if helper_position.is_empty() or ring_position.is_empty(): return {}
		if helper_position.pos==ring_position.pos:shared+=1
	var eligible:Array=[]
	var f:Dictionary=crowd.frames[1]
	var at:=pos(_positions(f,ring.id).pos)
	for foe in f.foes:
		if pos(foe.pos).distance_to(at)<48:eligible.append(foe.id)
	var contacts:Array=[]
	for h in events(crowd.tape,"hit"):
		var effects:Array=[]
		for kind in ["wet","slow"]:
			var matches:=events(crowd.tape,kind).filter(func(e):return e.id==ring.id and e.tick==h.tick and e.target==h.target)
			if matches.size()!=1:return {}
			effects.append({"kind":kind,"ticks":matches[0].duration})
		contacts.append({"foe":h.target,"tick":h.tick,"effects":effects})
	return {"version":1,"proposal":binding.proposal,"assignment":binding.assignment,"trials":[{"part":1,"fixture":"empty","foes":empty.setup.foes.size(),"manual_inputs":empty.tape.inputs.size(),"cast_ticks":events(empty.tape,"cast").map(func(e):return e.tick),"follow_x":samples},{"part":2,"fixture":"crowd","parent_part":helper.type,"shared_frames":shared,"total_frames":crowd.frames.size(),"eligible_at_first_contact":eligible,"contacts":contacts,"hp_payments":events(crowd.tape,"payment").size()}]}
