extends RefCounted
## Fixed enemy-contact disks. Anchor, eligibility, lifetime and payoff are
## projected from one typed native ledger under the ordinary proposal gate.
const Contact := preload("res://scripts/prayer/ContactControlObservations.gd")
const EPS := 0.025
const EFFECTS := ["push","pull","slow","fear","panic","stun","charm"]
const BODY_FIELDS := ["art","at_site","kind","life","loss","path","push_direction","shape","track"]
const RULE_FIELDS := ["actions","at","delay","each","event","gap","policy","quota","rehit","repeat","select","source","tests"]

static func profile(g:Dictionary, assignment:Array)->Dictionary:
	if assignment!=[1] or g.bodies.size()!=1 or g.payloads.size()!=1 or g.rules.size()!=2 or not g.channels.is_empty() or not g.copy.is_empty():return {}
	var cast:Dictionary=g.cast
	var b:Dictionary=g.bodies[0]
	var p:Dictionary=g.payloads[0]
	if not _only(cast,["trigger","cooldown","requires_target"]) or not _only(b,BODY_FIELDS):return {}
	if b.kind!="zone" or b.path!={"kind":"fixed"} or b.shape.kind!="disk" or b.shape.size()!=2 or b.loss!="expire" or b.track!=0:return {}
	if b.life<30 or b.life>60 or b.shape.radius<48 or b.shape.radius>105:return {}
	if p.recipient!="enemy" or p.element!="neutral" or p.effects.size()!=1 or p.bank!=0 or p.extra!=0 or p.leech!=0 or p.neighbors!=0 or p.share!=0 or p.scale!=100:return {}
	var kind:String=p.effects[0].kind
	if kind not in EFFECTS or (kind=="push" and b.get("push_direction","")!="away_from_owner") or (kind!="push" and b.has("push_direction")):return {}
	var placed:bool=b.get("at_site",false)
	if cast.requires_target!=placed or cast.trigger not in ["auto","start_walking","stop_walking","hurt"]:return {}
	if cast.cooldown<=maxi(b.life,p.effects[0].get("duration",0))+16:return {}
	var launch:Dictionary=g.rules[0]
	var touch:Dictionary=g.rules[1]
	if not Contact._rule(launch,0,"cast") or not Contact._rule(touch,1,"contact"):return {}
	if launch.select.kind!="self" or launch.policy!="event" or launch.quota!=1 or launch.each!=1:return {}
	if touch.select.kind!="subject" or touch.policy!="once" or touch.quota!=1 or touch.each!=1:return {}
	if not _only(launch,RULE_FIELDS) or not _only(touch,RULE_FIELDS):return {}
	if launch.at!=0 or launch.gap!=0 or launch.rehit!=0 or touch.at!=0 or touch.gap!=0 or touch.rehit!=0:return {}
	if launch.select.size()!=1 or touch.select.size()!=1:return {}
	var spawn:Dictionary=launch.actions[0]
	if not _only(spawn,["at","kind","body","count","heading","frame","offset","angle","spread","exclude"]):return {}
	if spawn.kind!="create" or spawn.body!=1 or spawn.count!=1 or spawn.heading!=("nearest" if placed else "radial"):return {}
	if spawn.frame!="world" or spawn.at!="impact" or spawn.offset!=0 or spawn.angle!=0 or spawn.spread!=0 or spawn.exclude:return {}
	if touch.actions[0]!={"kind":"apply","payload":1,"origin":"source"}:return {}
	return {"stationary":true,"bridge":true,"extended":true,"landed":false,"path":"fixed","trigger":cast.trigger,
		"placed":placed,"radius":b.shape.radius,"life":b.life,"effects":[kind],"push_direction":b.get("push_direction",""),
		"duration":p.effects[0].get("duration",0)}

static func _only(row:Dictionary,keys:Array)->bool:
	return row.keys().all(func(key):return key in keys)

static func observe(spell,scope:Dictionary,deadline:int)->Dictionary:
	var mode:=profile(spell.data.effective,scope.assignment)
	if mode.is_empty():return {}
	var lanes:=["near","swap","no_target","miss","crowd"]
	if mode.trigger!="auto":lanes.append("no_edge")
	var rows:Array=[]
	var cases:Array=[]
	for lane in lanes:
		var tape:=Contact.trial(spell,mode,lane,deadline)
		var row:=project(tape,mode,lane)
		if row.is_empty():return {}
		rows.append(row)
		cases.append(tape)
	if rows[0].contacts[0].target==rows[1].contacts[0].target:return {}
	return {"public":{"version":1,"proposal":scope.proposal,"assignment":scope.assignment.duplicate(),"trials":rows},"cases":cases}

static func cast_tick(trigger:String)->int:
	return {"auto":0,"start_walking":4,"hurt":8,"stop_walking":12}[trigger]

static func _at(t:Dictionary,tick:int)->Dictionary:
	return t.stationary_frames.get(tick,{})

static func project(t:Dictionary,m:Dictionary,lane:String)->Dictionary:
	if t.is_empty():return {}
	var expected:=cast_tick(m.trigger)
	if m.trigger=="hurt":
		if lane=="no_edge":
			if not t.injury.is_empty() or t.hp_before!=t.hp_after:return {}
		elif t.injury.size()!=1 or t.injury[0][0]!=expected or t.injury[0][1]<=0 or not is_equal_approx(t.hp_before-t.hp_after,t.injury[0][1]):return {}
	if m.trigger in ["start_walking","stop_walking"]:
		if lane=="no_edge":
			if not t.edges.is_empty():return {}
		elif [expected,m.trigger] not in t.edges:return {}
	var initial:Dictionary=_at(t,expected).get("foes",{})
	if (lane=="no_target")!=initial.is_empty():return {}
	var quiet:bool=lane=="no_edge" or (lane=="no_target" and m.placed)
	var row:={"fixture":lane,"trigger":m.trigger,"foes":initial.size(),"cast_ticks":[],"contacts":[]}
	if quiet:return row if t.events.is_empty() else {}
	var casts:=Contact._events(t,"cast")
	var roots:=Contact._events(t,"spawn")
	if casts.size()!=1 or roots.size()!=1:return {}
	var cast:Dictionary=casts[0]
	var root:Dictionary=roots[0]
	var actor:int=root.id
	if cast.tick!=expected or root.tick!=expected or actor<=0 or cast.cast<=0 or actor==cast.cast or root.cast_token!=cast.cast:return {}
	if root.parent!=0 or root.type!=1 or root.gen!=0 or root.credit!="spell" or root.ordinal!=1:return {}
	var birth_frame:=_at(t,expected)
	if cast.origin.distance_to(birth_frame.hero)>EPS:return {}
	row.cast_ticks=[expected]
	row.anchor="nearest_site" if m.placed else "caster_at_cast"
	var placed:=Contact._events(t,"placed")
	var anchor:Vector2=cast.origin
	if m.placed:
		var eligible:Array=initial.keys().filter(func(id):return initial[id].eligible)
		if eligible.is_empty() or placed.size()!=1:return {}
		eligible.sort_custom(func(a,b):return initial[a].pos.distance_squared_to(cast.origin)<initial[b].pos.distance_squared_to(cast.origin))
		var selected:int=eligible[0]
		if eligible.size()>1 and is_equal_approx(initial[eligible[0]].pos.distance_squared_to(cast.origin),initial[eligible[1]].pos.distance_squared_to(cast.origin)):return {}
		var event:Dictionary=placed[0]
		anchor=initial[selected].pos
		if event.id!=actor or event.target!=selected or event.tick!=expected or event.from.distance_to(cast.origin)>EPS or event.pos.distance_to(anchor)>EPS:return {}
		row.selected_at_cast=selected
	elif not placed.is_empty():return {}
	if root.pos.distance_to(anchor)>EPS or root.body_origin.distance_to(anchor)>EPS:return {}
	var active:Array=t.frames.filter(func(f):return f.id==actor)
	if active.size()!=m.life or t.frames.size()!=active.size():return {}
	var caster_left:=false
	for i in active.size():
		var tick:=expected+i
		if active[i].tick!=tick or active[i].pos.distance_to(anchor)>EPS:return {}
		if _at(t,tick).hero.distance_to(cast.origin)>2.0:caster_left=true
	if not caster_left:return {}
	row.fixed_ticks=active.size()
	var hits:=Contact._events(t,"hit")
	var kind:String=m.effects[0]
	var marks:=Contact._events(t,kind)
	if t.events.any(func(e):return e.kind in EFFECTS and e.kind!=kind):return {}
	var pays:=Contact._events(t,"payment")
	if lane in ["no_target","miss"]:
		if not hits.is_empty() or not marks.is_empty() or not pays.is_empty() or not Contact._events(t,"ally_hit").is_empty() or not Contact._events(t,"release").is_empty() or not Contact._events(t,"fled").is_empty():return {}
		for f in active:
			for foe in _at(t,f.tick).foes.values():
				# Native first contact starts after the root's birth tick.
				if f.tick>expected and foe.eligible and foe.pos.distance_to(anchor)<=m.radius+foe.radius:return {}
		return row
	if hits.size()!=1 or marks.size()!=1:return {}
	var hit:Dictionary=hits[0]
	var mark:Dictionary=marks[0]
	if hit.id!=actor or hit.tick<=expected or hit.tick>=expected+m.life or hit.applied!=m.effects or hit.payload!=1 or hit.packet<=0 or hit.element!="neutral" or hit.amount!=0:return {}
	if mark.id!=actor or mark.tick!=hit.tick or mark.target!=hit.target:return {}
	var candidates:Dictionary=_at(t,hit.tick).foes
	var victim:Dictionary=candidates.get(hit.target,{})
	if victim.is_empty() or not victim.eligible or hit.actor_at.distance_to(anchor)>EPS:return {}
	if victim.pos.distance_to(hit.recipient_at)>EPS or hit.recipient_at.distance_to(anchor)>m.radius+victim.radius+EPS:return {}
	if lane=="crowd":
		var in_range:=0
		for f in candidates.values():
			if f.eligible and f.pos.distance_to(anchor)<=m.radius+f.radius:in_range+=1
		if in_range<3:return {}
		row.eligible_at_contact=in_range
	if kind!="charm" and not Contact._events(t,"ally_hit").is_empty():return {}
	if kind!="fear" and not Contact._events(t,"fled").is_empty():return {}
	if kind=="pull" and mark.from.distance_to(anchor)>EPS:return {}
	if kind=="push" and mark.from.distance_to(_at(t,hit.tick).hero)>EPS:return {}
	var proof:=Contact._effect(t,m,actor,hit)
	if proof.is_empty():return {}
	if kind=="slow":
		if not is_equal_approx(_at(t,hit.tick+1).foes.get(hit.target,{}).get("slow",0),mark.amount):return {}
	if kind=="charm":
		var allies:=Contact._events(t,"ally_hit")
		var releases:=Contact._events(t,"release",actor)
		if allies.size()!=1 or pays.size()!=1 or releases.size()!=1 or releases[0].tick!=mark.end:return {}
		var ally:Dictionary=allies[0]
		var paid:Dictionary=pays[0]
		if ally.ally!=hit.target or ally.tick<=hit.tick or ally.tick>=mark.end:return {}
		if paid.id!=actor or paid.tick!=ally.tick or paid.target!=ally.target or paid.payload!=1 or not paid.secondary or paid.periodic or paid.amount!=ally.amount:return {}
		var armed:Dictionary=_at(t,hit.tick+1).foes.get(hit.target,{})
		var restored:Dictionary=_at(t,mark.end+1).foes.get(hit.target,{})
		if armed.get("eligible",true) or armed.get("order","")!="charm" or not restored.get("eligible",false) or restored.get("order","")!="":return {}
	elif not pays.is_empty():return {}
	row.contacts=[proof]
	return row
