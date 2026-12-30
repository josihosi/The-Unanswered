extends RefCounted
## Opt-in, bounded native observation family for target-gated, stationary,
## nearest-placed disks that apply a push away from the caster on contact.
## Uses shipped pure Battlefield/SpellRuntime exactly as balance and practice.
## Never reads player words, model IO, provenance IDs, provider or replay tools.
const OwnerZone := preload("res://scripts/prayer/OwnerZoneObservations.gd")
const DelayedRecipient := preload("res://scripts/prayer/DelayedRecipientObservations.gd")
const Stationary := preload("res://scripts/prayer/StationaryContactObservations.gd")
const CrowdControl := preload("res://scripts/prayer/ContactControlObservations.gd")
const Elemental := preload("res://scripts/prayer/ElementalObservations.gd")
const FollowingAura := preload("res://scripts/prayer/FollowingAuraObservations.gd")
const Arena:=preload("res://scripts/spells/Battlefield.gd")
const Runtime:=preload("res://scripts/spells/SpellRuntime.gd")
const C:=preload("res://scripts/spells/SpellContract.gd")
const MAX_TICKS:=180
const MAX_MS:=100
var _private:Dictionary={}
static func eligible(g:Dictionary)->bool:
	var cast:Dictionary=g.get("cast",{})
	if cast.get("trigger")!="auto" or not cast.get("requires_target",false) or (cast.get("cooldown",0)<12 or cast.get("cooldown",0)>=MAX_TICKS):return false
	if g.get("bodies",[]).size()!=1 or g.get("payloads",[]).size()!=1 or g.get("rules",[]).size()!=2 or not g.get("channels",[]).is_empty():return false
	var body:Dictionary=g.bodies[0]
	var rule:Dictionary=g.rules[0]
	var hit:Dictionary=g.rules[1]
	var payload:Dictionary=g.payloads[0]
	if body.kind!="zone" or not body.get("at_site",false) or body.path.get("kind")!="fixed" or body.shape.get("kind")!="disk" or body.get("push_direction")!="away_from_owner" or body.life<4:return false
	if body.shape.get("radius",0)<20 or body.shape.radius>140:return false
	if rule.source!=0 or rule.event!="cast" or rule.actions.size()!=1 or rule.delay!=0 or rule.repeat!=1 or not rule.tests.is_empty():return false
	var create:Dictionary=rule.actions[0]
	if create.kind!="create" or create.body!=1 or create.count!=1 or create.heading!="nearest" or create.frame!="world" or create.offset!=0:return false
	if hit.source!=1 or hit.event!="contact" or hit.select.get("kind")!="subject" or hit.actions.size()!=1 or hit.actions[0].get("payload")!=1 or hit.delay!=0 or hit.repeat!=1 or not hit.tests.is_empty():return false
	return payload.get("recipient")=="enemy" and payload.effects.size()==1 and payload.effects[0].get("kind")=="push" and payload.effects[0].get("amount",0)>0

func observe(scope:Dictionary,spell,feedback:Dictionary)->Dictionary:
	_private={}
	if not scope.get("trial_verified",false) or not scope.get("clauses_observed",false) or scope.get("proposal",0)<=0:return {}
	if spell==null or not feedback.get("simulation",{}).get("ok",false) or feedback.simulation.get("samples",0)!=12:return {}
	if not feedback.get("coverage",{}).get("unseen",[]).is_empty():return {}
	var started:=Time.get_ticks_usec()
	var deadline:=Time.get_ticks_msec()+MAX_MS
	if scope.get("assignment",[])==[1,2]:
		var aura := FollowingAura.observe(spell,scope,deadline)
		if not aura.is_empty():
			return _publish(scope,spell,aura.public,aura.cases,started,deadline)
	var utility := OwnerZone.observe(spell,scope,deadline)
	if not utility.is_empty():return _publish(scope,spell,utility.public,utility.cases,started,deadline)
	if scope.get("assignment",[])!=[1] or not eligible(spell.data.effective):
		var elemental := Elemental.observe(spell,scope,deadline)
		if not elemental.is_empty(): return _publish(scope,spell,elemental.public,elemental.cases,started,deadline)
		var stationary := Stationary.observe(spell,scope,deadline)
		if not stationary.is_empty():return _publish(scope,spell,stationary.public,stationary.cases,started,deadline)
		var control := CrowdControl.observe(spell,scope,deadline)
		if not control.is_empty(): return _publish(scope,spell,control.public,control.cases,started,deadline)
		var delayed := DelayedRecipient.observe(spell,scope,deadline)
		if delayed.is_empty(): return {}
		return _publish(scope,spell,delayed.public,delayed.cases,started,deadline)
	var cases:Array=[]
	var private_cases:Array=[]
	for name in ["no_target","nearest","nearest_swapped","vacated","crowd"]:
		var result:=trial(spell,name,deadline)
		if result.is_empty():return {}
		cases.append(result.public)
		private_cases.append(result)
	var public:={"version":1,"proposal":scope.proposal,"assignment":scope.assignment.duplicate(),"trials":cases}
	return _publish(scope,spell,public,private_cases,started,deadline)

func _publish(scope:Dictionary,spell,public:Dictionary,private_cases:Array,started:int,deadline:int)->Dictionary:
	if JSON.stringify(public).to_utf8_buffer().size()>2048 or Time.get_ticks_msec()>deadline:return {}
	_private={"scope":scope.duplicate(true),"mechanics":spell.data.mechanics,"identity":spell.data.id,"quote":spell.data.bounds,"source_sha":C.fingerprint(spell.data.source),"effective_sha":C.fingerprint(spell.data.effective),"started_us":started,"finished_us":Time.get_ticks_usec(),"cases":private_cases,"projection_sha":_projection_sha(public)}
	return public

func current(public:Dictionary, scope:Dictionary)->bool:
	if _private.is_empty() or _private.projection_sha!=_projection_sha(public): return false
	var captured:Dictionary = _private.scope
	for key in ["session","opening_sha","call_id","proposal","draft_sha","assignment"]:
		if typeof(scope.get(key))!=typeof(captured.get(key)) or scope[key]!=captured[key]: return false
	var origin:Dictionary = captured.ticket
	var ticket:Dictionary = scope.ticket
	for key in ["run","visit","turn","attempt","provider"]:
		if typeof(ticket.get(key))!=typeof(origin.get(key)) or ticket[key]!=origin[key]: return false
	return captured.get("revision") is int and origin.get("round") is int and \
		ticket.revision==captured.revision+1 and ticket.round==origin.round+1

static func _projection_sha(public:Dictionary)->String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(public)),"",true).sha256_text()

static func coords(p:Vector2)->Array:return [roundi(p.x*100)/100.0,roundi(p.y*100)/100.0]
static func trial(spell,name:String,deadline:int)->Dictionary:
	var world:=Arena.new()
	world.run_seed=91136
	var origin:=world.caster
	var radius:int=spell.data.effective.bodies[0].shape.radius
	var offset:=Vector2(mini(52,maxi(10,radius/2)),12)
	var first:=origin+Vector2(100,0)
	var second:=first+offset
	world.aim=Vector2.LEFT
	world.focus=origin+Vector2(-190,0)
	if name!="no_target":
		world.add(1,second if name=="nearest_swapped" else first,1200.0)
		world.add(2,first if name=="nearest_swapped" else second,1200.0)
		if name=="crowd":world.add(3,first+Vector2(12,-10),1200.0)
	var initial:Dictionary={}
	for id in world.foes:initial[id]=coords(world.foes[id].pos)
	var rt:=Runtime.new(spell,world)
	var events:Array=[]
	var placements:Array=[]
	var contacts:Array=[]
	var centers:Array=[]
	var born_id:=0
	var ticks:=mini(MAX_TICKS,spell.data.cooldown+1) if name=="no_target" else mini(32,mini(spell.data.cooldown,spell.data.effective.bodies[0].life))
	var manual_inputs:=0
	var point:=Vector2.INF
	var eligible_first:Array=[]
	var first_positions:Array=[]
	var failed:=false
	for tick in ticks:
		if tick%8==0 and Time.get_ticks_msec()>deadline:failed=true;break
		if name=="vacated" and tick==1:
			world.foes[1].pos=origin+Vector2(100,400)
			world.foes[1].previous=world.foes[1].pos
		if tick>=2 and name!="no_target":
			world.move_owner(origin-Vector2(mini(tick,10)*2,0))
		if tick==1 and born_id!=0:
			for id in world.foes:
				first_positions.append(coords(world.foes[id].pos))
				if world.targetable(id) and world.foes[id].pos.distance_to(point)<radius:eligible_first.append(id)
		rt.step()
		if rt.stopped or rt.fault!="" or world.dense:failed=true;break
		for e in rt.events:
			if e.kind in ["cast","spawn","placed","hit","push","payment"]:events.append(e.duplicate(true))
			if e.kind=="placed":
				placements.append({"target":e.target,"point":coords(e.pos),"tick":e.tick})
				point=e.pos
				born_id=e.id
			if e.kind=="push":
				var matching:=rt.events.filter(func(h):return h.kind=="hit" and h.id==e.id and h.target==e.target and h.tick==e.tick and "push" in h.applied)
				if e.id!=born_id or matching.size()!=1 or not world.foes.has(e.target):failed=true;break
				var before:Vector2=e.origin
				var after:Vector2=e.pos
				var hero:Vector2=e.at
				if hero.distance_to(e.from)>0.02 or after.distance_to(before)<=0 or (after-before).dot(before-hero)<=0:failed=true;break
				if before.distance_to(point)>radius+world.foes[e.target].radius:failed=true;break
				contacts.append({"foe":e.target,"tick":e.tick,"outward_px":roundi((after.distance_to(hero)-before.distance_to(hero))*100)/100.0})
		if born_id!=0 and rt.bodies.has(born_id):centers.append(coords(rt.bodies[born_id].pos))
		if failed:break
	var casts:int=rt.stats.casts
	var damage:float=rt.stats.damage
	rt.stop()
	if failed:return {}
	# Record only local numbered foes, relative timing/positions and actual
	# measurements. No compiled fingerprints or internal IDs on the wire.
	var fixed_frames:=centers.filter(func(p):return p==centers[0]).size() if not centers.is_empty() else 0
	var result:={"fixture":name,"ticks":ticks,"manual_inputs":manual_inputs,"casts":casts}
	if name=="no_target":
		result.foes=0
		result.births=events.filter(func(e):return e.kind=="spawn").size()
		result.cooldown_ticks=spell.data.cooldown
	else:
		result.merge({"part":1,"initial":initial.values(),"first_contact_positions":first_positions,"placement":placements,"eligible_at_contact":eligible_first,"contacts":contacts,"fixed_frames":fixed_frames,"frames":centers.size(),"hero_travel_px":roundi(origin.distance_to(world.caster)),"hero_at_cast":coords(origin),"aim_axis":coords(world.aim),"radius_px":radius,"hp_payments":events.filter(func(e):return e.kind=="payment").size()})
		if placements.size()!=1 or casts!=1 or fixed_frames!=centers.size() or centers.size()<3 or damage!=0:return {}
	return {"public":result,"events":events,"centers":centers,"radius":radius,"initial":initial,"aim":world.aim,"final_hero":world.caster}
