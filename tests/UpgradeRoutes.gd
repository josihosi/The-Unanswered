extends RefCounted
const V := preload("res://tests/UpgradeSamples.gd")
const C := preload("res://scripts/spells/SpellCompiler.gd")
## Pay one cast in a fresh ordinary runtime and measure the outcome independently
## of UpgradeTrace and the balance simulator. Locations and pressure only.
const World=preload("res://scripts/spells/Battlefield.gd")
const Runtime=preload("res://scripts/spells/SpellRuntime.gd")
const Bal=preload("res://scripts/spells/SpellBalancer.gd")
static func observe(spell,plan):
	var w=World.new()
	w.run_seed=19
	w.caster=plan.get("origin",Vector2(640,390))
	w.focus=w.caster+Vector2(180,0)
	w.hp=20.0
	w.max_hp=100.0
	for i in plan.foes.size():
		w.add(i+1,w.caster+plan.foes[i],1000,plan.get("boss",false))
	for i in plan.get("loot",[]).size():
		w.materials[i+1]=w.caster+plan.loot[i]
	var rt=Runtime.new(spell,w)
	var shots=[]
	var ledger=[]
	var counts={}
	var first={}
	var block_hero=0
	var at=-1
	var maxq=0
	var impact_agent=0
	var denied=0
	var distance=0
	var peak={}
	var peak_per_second=0
	for tick in spell.data.bounds.last+4:
		if plan.has("cross") and tick==plan.cross:
			w.foes[1].pos.y+=8
		if plan.has("move_owner") and tick>0 and tick<=48:
			w.caster+=Vector2(0,plan.move_owner)
		if plan.has("pursuit"):
			for f in w.foes.values():
				if f.order in ["lure","veil"]:f.pos+=f.direction
		if plan.has("juke") and tick>=1 and tick<=12:
			w.foes[1].pos+=plan.juke
		if plan.has("shots") and tick in plan.shots:
			var shot=Bal.Volley.new()
			shot.serial=tick+1
			shot.damage=plan.get("force",8)
			shot.after=w.caster+Vector2(210,0)
			shot.velocity=Vector2(-10,0)
			shots.append(shot)
		for shot in shots:
			shot.before=shot.after
			shot.after+=shot.velocity
		var prior=w.caster
		rt.step(tick==0,false,shots)
		distance+=prior.distance_to(w.caster)
		if rt.stopped:break
		for item in rt.events:
			counts[item.kind]=counts.get(item.kind,0)+1
			if not first.has(item.kind):first[item.kind]=tick
			if item.kind in ["payment","catch","acquire","arrival","transfer","turn","depart","charge","wound","threshold","retrieve","recovery","release","wall","exchange","pursuit","divert","destroyed","shield"]:
				var val=item.get("amount",item.get("value",item.get("depth",0)))
				ledger.append([tick,item.kind,item.get("target",0),val])
				if item.kind=="payment":
					peak[tick]=peak.get(tick,0)+val
				if item.kind=="wound" and item.cause=="strike": impact_agent+=val
		if tick in plan.get("harm",[]):
			var hurt=plan.get("loss",8)
			block_hero+=hurt-rt.absorb(hurt)
		if not w.foes.is_empty() and w.foes[1].order!="":denied+=1
		maxq=max(maxq,w.queries)
		shots=shots.filter(func(x):return not x.done and x.after.x>w.caster.x-48)
		if rt.stats.casts and rt.roots.is_empty(): at=tick;break
	for k in peak:
		var amount=0
		for t in peak:
			if t>=k and t<k+60:amount+=peak[t]
		peak_per_second=max(peak_per_second,amount)
	var hp=[]
	for i in plan.foes.size():hp.append(1000-w.foes.get(i+1,{"hp":0}).hp)
	var out={"damage":rt.stats.damage,"avoided":block_hero,"retrieved":rt.stats.get("retrieved",0),"control":rt.stats.control,"denied":denied,
		"blocked":rt.stats.get("blocked",0),"shield":impact_agent,"healed":rt.stats.healing,"travel":rt.stats.get("travel",0),"counts":counts,"first":first,
		"queries":maxq,"life":at,"fault":rt.fault,"casts":rt.stats.casts,"peak":peak_per_second,"events":ledger,"loss":hp,"hero":w.hp,"transit":distance}
	rt.stop()
	return out

static func pair(row,stimuli):
	var base=C.compile(C.blank().merged(row[0],true).merged({"style":V.F.STYLE},true))
	if not base.has("spell"): return base
	var op={"field":row[1],"id":row[2]}
	var q=C.evolve(base.spell,{},op)
	if not q.has("spell"):return q
	var runs=[]
	for stimulus in stimuli:
		var plan=stimulus if stimulus is Dictionary else {"foes":stimulus}
		runs.append([observe(base.spell,plan),observe(q.spell,plan)])
	return {"operation":op,"costs":[base.bounds.power,q.bounds.power],"caps":[base.bounds.damage,q.bounds.damage],"runs":runs}

static func plan(k,examples):
	return examples.get(k,[[Vector2(20,0)],{"foes":[Vector2(20,0)],"boss":true}])

func run(t):
	# A single differentiating change and a second trial outside its useful
	# region. These are actual contacts, payments and transfers, not the
	# balance worker's usefulness classification.
	var expected={
		"lock":["damage",0,2],"flights":["damage",4,6],"fresh_turn":["damage",0,6],
		"network":["damage",5,8],"link":["damage",2,5],"transfer":["damage",0,4],
		"radio":["damage",4,6],"late":["damage",0,2],"gate":["damage",0,2],
		"crossing":["damage",0,2],"charges":["damage",0,4],"block":["blocked",8,16],
		"notes":["damage",1,7],"carry":["retrieved",1,2],"range":["retrieved",0,1],
		"exchange":["transit",0,150],"tank":["damage",2,6],"lure":["control",12,24],
		"crowd":["control",16,27],"smoke":["control",24,36],"ward":["avoided",8,12],
		"panic":["control",24,33],"fear":["control",24,30],"charm":["control",30,42],
		"shrink":["control",24,36],"transfigure":["control",30,42],
		"hold":["control",12,18],"stun":["control",6,12]}
	var examples=V.encounters()
	var options=V.options()
	t.check(options.keys().size()==expected.size(),"one negative for each new opportunity")
	for k in options:
		var observation=pair(options[k],plan(k,examples))
		if not observation.has("runs"):
			t.check(false,k+" compile "+str(observation.get("code")))
			continue
		var key=expected[k][0]
		for i in 2:
			for j in 2:
				var w=observation.runs[i][j]
				var idle=k=="flights" and i==1
				t.check(w.fault=="" and w.casts==int(not idle) and (idle or w.life>=0) and
					w.damage<=observation.caps[j],"one clean activation or deliberately missing launch target "+k)
		var hit=observation.runs[0]
		var miss=observation.runs[1]
		t.check(hit[0][key]==expected[k][1] and hit[1][key]==expected[k][2],"paid marginal gain "+k+" "+key)
		t.check(miss[0][key]==miss[1][key],"no gain in negative context "+k)
		if k=="radio":
			t.check(hit[0].counts.arrival==2 and hit[1].counts.arrival==3 and observation.costs==[9,11],
				"arrival budget and reachable payments increase together")
		if k=="charges":
			t.check(hit[0].blocked==8 and hit[1].blocked==8 and hit[1].counts.charge==1 and hit[1].first.payment>hit[1].first.charge,
				"the armed successor, not a cheaper display threshold")
		if k=="transfer":
			t.check(not hit[0].counts.has("transfer") and hit[1].counts.transfer==1,"real gate crossing")
		if k=="flights":
			t.check(hit[0].counts.depart==1 and hit[1].counts.depart==2 and hit[1].healed>hit[0].healed,"return and settle again")
	return true
