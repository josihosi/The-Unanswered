extends RefCounted
## An applied effect is a receipt from the resolver. The matching animation
## is a read-only consumer of that receipt, never a trigger for more power.
const W := preload("res://tests/Weaving.gd")
const A := preload("res://tests/ArenaCase.gd")
const M := preload("res://scripts/spells/WishMeasure.gd")
const Witness := preload("res://scripts/spells/ActionWitness.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
const Weave := preload("res://scripts/prayer/Weave.gd")
const V := preload("res://tests/CompositionSamples.gd")
var t

static func fx(when: String,kind: String,at := "actor") -> Dictionary:
	return {"when":when,"pattern":kind,"anchor":at}

static func measured(plan: Dictionary, signals: Array, profile := "far") -> Dictionary:
	var calls := W.calls(plan,profile)
	calls[1][1].signals = signals
	return {"compact":calls}

static func checked(plan: Dictionary, signals: Array, profile := "far") -> Dictionary:
	var p := Weave.start(plan,"typed",Compiler.blank(),{},0,{})
	if not p.ok: return p
	var art: Dictionary = W.art(signals.size(),profile)
	art.signals = signals
	return Weave.illustrate(art,p.plan,p.draft,1,{})

static func active(arena, stamp: int) -> Array:
	return arena.wm.spell_view.cues.filter(func(c):return c.get("tick",-1)==stamp)

func _limits() -> void:
	var plan := W.idea(W.part("shot","straight_at_enemy",["damage","panic"]))
	var checked_fx := checked(plan,[fx("second_enemy_effect","flash")])
	var plain := checked(plan,[fx("effect","none")])
	t.check(checked_fx.ok and plain.ok,"priced signal "+str(checked_fx.feedback.get("code","")))
	if not checked_fx.ok or not plain.ok: return
	var changed: Dictionary = checked_fx.review.data
	var base: Dictionary = plain.review.data
	t.check(changed.mechanics==base.mechanics and changed.bounds==base.bounds and changed.draw_key==base.draw_key and changed.id!=base.id,"cosmetic timing keeps budget, branch rolls and mechanics")
	var cue: Dictionary = changed.effective.bodies[0].cue
	t.check(cue.when=="hit" and cue.requires=="panic" and cue.anchor=="actor","require the selected successful status")
	for patch in [{"when":"script"},{"requires":"infinite"},{"anchor":"anywhere"},{"pattern":"file"},{"arbitrary":"unsafe"}]:
		var forged: Dictionary = checked_fx.draft.duplicate(true)
		forged.bodies[0].cue.merge(patch,true)
		t.check(not Compiler.compile(forged,true).has("spell"),"recompiled cue rejects "+str(patch))
	var unsupported := checked(plan,[fx("hurt","shatter")])
	t.check(unsupported.ok and unsupported.feedback.not_shown.size()==1 and unsupported.plan.not_shown==unsupported.feedback.not_shown and
		unsupported.plan.actions.cannot_do==plain.plan.actions.cannot_do and
		not unsupported.draft.bodies[0].has("cue"),"no invented wounds or silent visual substitution")
	if unsupported.ok:
		var offer: Dictionary = Weave.D.edit(unsupported.draft,unsupported.plan,2,"offer",W.V.V.offer(2),{})
		t.check(offer.ok and offer.draft.style.omissions.has("shape") and offer.draft.style.fit=="approximate","unavailable art disclosed independently on the offered card")
	var altered := plan.duplicate(true)
	altered.first.traits = ["cross_only"]
	var result := Weave.start(altered,"typed",Compiler.blank(),{},0,{})
	t.check(not result.ok or result.plan.has("alternative"),"non-links cannot quietly grant a crossing")
	var plain_child := W.part("shot","straight_at_enemy",["damage"])
	var parent := W.part("living_helper","stay_here",["damage"])
	var shared := W.part("shot","straight_at_enemy",["copy_parent_attack"])
	var moved := W.part("shot","straight_at_enemy",["carry_parent_attack"])
	var free := [fx("effect","none"),fx("effect","none")]
	var a := checked(W.idea(parent,[W.after("half_second_later",shared)]),free)
	var b := checked(W.idea(parent,[W.after("half_second_later",moved)]),free)
	var c := checked(W.idea(parent,[W.after("half_second_later",plain_child)]),free)
	t.check(a.ok and b.ok and c.ok,"three equivalent attack expressions compile")
	if a.ok and b.ok and c.ok:
		var copy: Dictionary = a.review.data
		var transfer: Dictionary = b.review.data
		t.check(copy.mechanics==c.review.data.mechanics and copy.bounds==c.review.data.bounds,"copy pays same maximum as two explicit attacks")
		t.check(transfer.bounds.damage>0 and copy.bounds.damage>transfer.bounds.damage and
			copy.bounds.power>transfer.bounds.power,"carrying moves the payment instead of duplicating it")
		print("CHARGES duplicate=",copy.bounds.power," move=",transfer.bounds.power," damage=",copy.bounds.damage,"/",transfer.bounds.damage)

func _hit(arena) -> bool:
	for boss in [false,true]:
		var first := W.part("shot","straight_at_enemy",["damage","panic"])
		if not await arena.begin("effect/payment-"+str(boss),measured(W.idea(first),[fx("second_enemy_effect","flash")])): return false
		var enemy = arena.unit(1,Vector2(155,0),180.0,boss)
		var flashes := []
		for tick in 31:
			await arena.step()
			for item in active(arena,tick):
				if item.kind!="flash": continue
				flashes.append(tick)
				var hit: Dictionary = arena.events("hit").back()
				t.check(item.source==hit.id and item.target==enemy.serial and item.payment=="panic" and item.pos==hit.actor_at,
					"flash at actual carrier on successful panic")
				var frame: Dictionary = arena.wm.spell_view.frames.get(item.source,{})
				t.check(not frame.is_empty() and frame.track=="impact" and frame.tint.r>1.0,"live actor highlights its pixels in the hit pose")
		t.check(arena.ticks("hit").size()==1 and enemy.hp<180 and flashes==arena.ticks("panic") and
			flashes.size()==(0 if boss else 1),"a damage receipt alone cannot fake panic "+str(flashes))
		print("EFFECT immune=",boss," paid=",arena.ticks("hit")," panic=",arena.ticks("panic")," flash=",flashes)
		await arena.finish()
		t.check(arena.wm.spell_view.highlights.is_empty(),"highlight lifetime ends")
	return true

func _transfer(arena) -> bool:
	for transfer in [true,false]:
		var first := W.part("living_helper","stay_here",["slow"])
		var child := W.part("shot","straight_at_enemy",["carry_parent_attack" if transfer else "copy_parent_attack"])
		var offer := W.idea(first,[W.after("half_second_later",child)])
		var request := measured(offer,[fx("emit","pulse"),fx("effect","shatter","recipient")])
		var rig: Dictionary = request.compact[1][1].first_actor_art
		rig.silhouette = "rectangle"
		rig.details = [V.detail("limb","capsule","side_pair","extend","accent","normal","out"),
			V.detail("appendage","fork","previous_tip","still","glow","small","right")]
		if not await arena.begin("effect/dispatch-"+str(transfer),request): return false
		var near = arena.unit(1,Vector2(15,0))
		var far = arena.unit(2,Vector2(180,0))
		arena.rt.monitor = Witness.new()
		var effects := []
		var origin := 0.0
		var extension := 0.0
		for tick in 57:
			if tick==20: arena.place(1,Vector2(-315,0),false)
			await arena.step()
			for item in active(arena,tick):
				effects.append([tick,item.kind])
				if item.kind=="pulse":
					var launch: Dictionary = arena.events("spawn").back()
					var view = arena.wm.spell_view
					var emitter: Dictionary = view.frames[item.source]
					var arrows: Array = view.cues.filter(func(e):return e.get("child")==launch.id)
					t.check(arrows.size()==1 and arrows[0].parent==launch.parent and arrows[0].pos==launch.pos and
						arrows[0].direction==launch.dir and arrows[0].until-arrows[0].length==tick,
						"one birth marker begins at the real muzzle with the child's actual heading")
					origin = emitter.sockets.emit.distance_to(emitter.at)
					t.check(launch.type==2 and launch.parent==item.source and launch.tick==tick and emitter.track=="action",
						"source animation on the child's actual birth")
					t.check(emitter.at==launch.pos and item.pos==launch.pos and launch.pos==arena.origin,
						"an overlapping familiar must emit from its displayed position")
					t.check(emitter.over_owner and view.close_frames.size()==1 and is_instance_valid(view.contact_layer) and
						view.contact_layer.z_index+view.z_index>arena.main.player.z_index and emitter.tint.a>0.4 and emitter.tint.a<0.65,
						"transparent actor over its owner keeps both silhouettes visible")
				if item.kind=="shatter":
					var hit: Dictionary = arena.events("hit").back()
					t.check(item.source==hit.id and item.target==far.serial and item.pos==hit.recipient_at and item.tick==hit.tick,
						"child's receipt owns the target animation")
			if tick in [34,35,36]:
				var parent_id: int = arena.events("spawn").front().id
				var frame: Dictionary = arena.wm.spell_view.frames.get(parent_id,{})
				if frame.get("track")=="action": extension = maxf(extension,frame.sockets.emit.distance_to(frame.at))
		t.check(extension>origin and origin>1.0,"actual action frames move the emitter while the projectile travels")
		var ids: Array = arena.events("slow").map(func(e):return e.target)
		t.check(ids==([far.serial] if transfer else [near.serial,far.serial]),"carrier identity, original and remote targets "+str(ids))
		t.check(effects.size()==2 and effects[0]==[30,"pulse"] and effects[1][0]>30 and effects[1][1]=="shatter","deferred attack and recipient feedback "+str(effects))
		print("DISPATCH moved=",transfer," slow=",arena.ticks("slow")," cues=",effects)
		t.check(not arena.wm.spell_view.cues.any(func(e):return e.has("child")),"launch markers expire")
		await arena.finish()
	return true

func _opening(arena) -> bool:
	var controls := ["unfold","still","no_launch"]
	var compared := []
	for label in controls:
		var helper := W.part("living_helper","stay_here",["slow"])
		var reactions := []
		if label!="no_launch":
			reactions.append(W.after("parent_touches_foe",W.part("shot","up",["damage"])))
		var request := W.calls(W.idea(helper,reactions))
		var art: Dictionary = request[1][1].first_actor_art
		art.silhouette = "capsule"
		var pose := "still" if label=="still" else "unfold"
		art.details = [V.detail("wing","fringe","side_pair",pose,"glow","wide_panel","out")]
		if not await arena.begin("effect/opening-"+label,{"compact":request}): return false
		arena.unit(1,Vector2(8,0))
		var seen := []
		var launch := -1
		var flash := false
		for tick in 20:
			await arena.step()
			var view = arena.wm.spell_view
			for e in arena.rt.events:
				if e.kind=="spawn" and e.type==2: launch = tick
			var id: int = arena.events("spawn").front().id
			if not view.frames.has(id): continue
			var frame: Dictionary = view.frames[id]
			seen.append([frame.track,frame.frame])
			if view.cues.any(func(c):return c.kind=="flash"): flash = true
		var contacts := []
		for e in arena.events("hit"):
			if e.id==arena.events("spawn").front().id: contacts.append(e.tick)
		if contacts.is_empty() or seen.size()<15:
			t.check(false,"fixture must contact the foe and remain visible")
			return false
		t.check(flash and (launch==-1 if label=="no_launch" else launch==contacts[0]),
			"contact cue remains even with an opening child emission "+label)
		if label=="unfold":
			t.check(seen[launch]==["action",0] and seen[launch+3]==["action",1] and
				seen[launch+6]==["action",2] and seen[launch+9]==["action",3] and
				seen[launch+12][0]!="action","open, hold and settle on the exact release event")
		else:
			t.check(seen[contacts[0]][0]=="impact" and not seen.any(func(p):return p[0]=="action"),
				"no gesture on contact without both an unfolding part and an emission "+label)
		await arena.finish()
		if label!="no_launch":
			compared.append([arena.rt.spell.mechanics,arena.ticks("spawn"),arena.ticks("hit"),arena.rt.stats.damage])
	t.check(compared[0]==compared[1],"unfold is visual only, including contact and paid launches")
	return true

func _boundary(arena) -> bool:
	var pair := W.part("line_between_posts","between_hero_and_closest_enemy",["slow"],{"traits":["cross_only"]})
	var request := measured(W.idea(pair),[fx("crossing","ripples","recipient")],"lasting")
	if not await arena.begin("effect/boundary",request): return false
	var foe = arena.unit(1,Vector2(240,0))
	await arena.step()
	var placed: Array = arena.events("placed")
	if placed.size()!=2: return false
	var mid: Vector2 = placed[0].pos.lerp(placed[1].pos,0.5)-arena.origin
	var tip: Vector2 = placed[0].pos-arena.origin
	var unit: Vector2 = (tip-mid).normalized()
	var off := unit.orthogonal()*2.0
	# Approach and return, touch a tip, pass beyond it, and change
	# position without sweeping. None can spend the one crossing.
	for site in [mid,tip,tip+unit*4,mid]:
		arena.place(1,site+off,false)
		await arena.step()
		arena.place(1,site)
		await arena.step()
		arena.place(1,site+off if site==mid else site-off)
		await arena.step()
	arena.place(1,mid)
	await arena.step()
	arena.place(1,mid+unit*6,false)
	await arena.step()
	arena.place(1,mid+unit*6-off)
	await arena.step()
	t.check(arena.events("hit").is_empty(),"no tangency, tip, extension or teleport crossing")
	arena.place(1,mid-off,false)
	await arena.step()
	arena.place(1,mid)
	await arena.step()
	arena.place(1,mid+unit*4)
	for tick in 5: await arena.step()
	t.check(arena.events("hit").is_empty(),"an interior dwell is still undecided")
	arena.place(1,mid+unit*4+off)
	await arena.step()
	var signals := active(arena,arena.rt.tick)
	t.check(arena.ticks("slow")==[arena.rt.tick] and signals.size()==1 and signals[0].target==foe.serial and
		arena.events("hit").front().crossed,"leaving across after a long dwell pays once")
	for tick in 5: await arena.step()
	t.check(arena.events("hit").size()==1,"no repeat receipt")
	await arena.finish()
	return true

func _thread(arena) -> bool:
	for crosses in [false,true]:
		var pair := W.part("line_between_posts","between_hero_and_closest_enemy",["slow"],{"traits":["cross_only"]})
		var plan := W.idea(pair)
		var request := measured(plan,[fx("crossing","ripples","recipient")],"lasting")
		if not await arena.begin("effect/cross-"+str(crosses),request): return false
		arena.rt.monitor = Witness.new()
		var target = arena.unit(1,Vector2(250,0))
		await arena.step()
		var placed: Array = arena.events("placed")
		if placed.size()!=2: return false
		var x: float = (placed[0].pos.x+placed[1].pos.x)*0.5-arena.origin.x
		arena.place(1,Vector2(x+15,0),false)
		for i in 4: await arena.step()
		t.check(arena.events("hit").is_empty(),"touching the edge does not cross")
		arena.place(1,Vector2(x+(-16 if crosses else 3),0))
		await arena.step()
		var signals := active(arena,arena.rt.tick)
		t.check(signals.size()==int(crosses) and arena.ticks("slow").size()==int(crosses),"only crossing pays or signals "+str(signals))
		if crosses and not signals.is_empty():
			t.check(signals.front().target==target.serial and signals.front().source==arena.events("hit").front().id and
				signals.front().kind=="ripples" and arena.events("hit").front().crossed,"the live segment owns the crossing")
		await arena.finish()
		var compared := M.assess(arena.game.book.design.reading,arena.rt.monitor.result(),[1])
		t.check(compared.unconfirmed.is_empty()==crosses,"physical transition measured "+str(compared))
	return true

func run(runner):
	t = runner
	_limits()
	var arena := A.new(t)
	if not await _glow(arena): return false
	if not await _distinct(arena): return false
	if not await _volley(arena): return false
	if not await _hit(arena): return false
	if not await _transfer(arena): return false
	if not await _opening(arena): return false
	if not await _thread(arena): return false
	if not await _boundary(arena): return false
	if not await _center(arena): return false
	if not await _lifecycle(arena): return false
	return await _travel(arena)

func _glow(arena) -> bool:
	# Two foes inside the same disk. One is moving laterally, the other
	# is stationary while the hero walks. Both changes occur in range.
	for gate in ["foe_moving","foe_still"]:
		var plan := W.idea(W.part("disk","on_hero",["slow"],{"only_when":gate}))
		var request := measured(plan,[fx("effect","glow","recipient")],"quick")
		if not await arena.begin("effect/"+gate,request): return false
		var first = arena.unit(1,Vector2(25,0))
		var other = arena.unit(2,Vector2(-25,0))
		var moving: bool = gate=="foe_moving"
		var recipient = first if moving else other
		var wrong = other if moving else first
		var trail := []
		var view = arena.wm.spell_view
		for tick in 32:
			if tick>5 and tick<18: arena.main.player.global_position.x += 0.45
			for k in [1,2]:
				var changing: bool = (k==1)==(tick<26)
				var pos := Vector2(25 if k==1 else -25,tick*0.5 if k==1 else 0.0)
				arena.place(k,pos-Vector2(0,0.5 if changing else 0.0),false)
				arena.place(k,pos)
			await arena.step()
			var lit: Array = view.cues.filter(func(c):return c.kind=="glow")
			if tick>0 and tick<26:
				t.check(lit.size()==1 and lit[0].target==recipient.serial and lit[0].pos.distance_to(recipient.global_position)<0.01,
					"glow follows one affected foe regardless of hero motion "+str([gate,tick,lit]))
				if not lit.is_empty(): trail.append(lit[0].pos)
			if tick>=26: t.check(lit.is_empty(),"recipient changed motion, stop without a stale flash")
		t.check(arena.events("hit").size()==1 and arena.events("hit")[0].target==recipient.serial and wrong.hp==100 and
			trail.size()==25 and (trail.front().distance_to(trail.back())>8)==moving,"real paid recipient and measured motion "+gate)
		print("MOTION MARK ",gate," target=",recipient.serial," marked_ticks=",trail.size()," changes_at=26")
		await arena.finish()
		t.check(view.cues.is_empty(),"clear target-bound glows on teardown")
	return true

func _volley(arena) -> bool:
	var plan := W.idea(W.part("shot","straight_at_enemy",["damage"]))
	for effect in ["slow","poison","electric_hit"]:
		plan.then.append(W.after("independent_cast",W.part("shot","straight_at_enemy",[effect])))
	var calls := W.calls(plan,"quick")
	for i in 3: calls[1][1].later_actors_art[i].palette = ["rose","jade","amber"][i]
	if not await arena.begin("effect/root-volley",{"compact":calls}): return false
	arena.unit(1,Vector2(218,0))
	var text := preload("res://scripts/prayer/DeityLines.gd").brief(arena.rt.spell)
	t.check("+1 more" in text and "shock foes" not in text,"the fourth verb is disclosed "+text)
	var shown := 0
	var view = arena.wm.spell_view
	for tick in 38:
		view.reduced = tick%2==0
		await arena.step()
		var bodies: Array = arena.rt.bodies.values()
		if bodies.size()!=4: continue
		var centers := []
		for b in bodies:
			var image: Dictionary = view.frames[b.id]
			t.check(image.at==b.pos and b.pos==bodies[0].pos and image.angle==b.dir.angle() and image.has("portrait"),
				"one real flight, one aim and a separate tab")
			var at: Vector2 = image.get("portrait",image.at)
			for center in centers: t.check(center.distance_to(at)>20,"grouped tabs do not occlude one another")
			centers.append(at)
			var native: Dictionary = view.frame_for(b)
			t.check(image.sockets==native.sockets and image.at==native.at,"sockets stay with the collider")
		if tick==0:
			for field in ["born","parent","root","origin","dir","type","def"]:
				var alternate: Dictionary = bodies[1].duplicate()
				match field:
					"type","def": alternate[field] = bodies[0][field]
					"dir": alternate.dir = alternate.dir.rotated(0.5)
					"origin": alternate.origin += Vector2.ONE
					_: alternate[field] += 1
				t.check(not view._coincident([bodies[0],alternate]),"separate copies and crossing trajectories "+field)
		shown += 1
	var hits: Array = arena.events("hit")
	t.check(shown>8 and hits.size()==4 and hits.all(func(e):return e.tick==hits[0].tick and e.target==hits[0].target)
		and arena.events("shock").size()==1 and arena.events("stun").is_empty(),"four payments keep timing, no invented stun")
	print("SHARED roots=4 normal_and_reduced_frames=",shown," hits=",hits.size())
	await arena.finish()
	return true

func _distinct(arena) -> bool:
	# Two different functions can share a world path. Keep their original
	# contact point, arrow direction and healing radius.
	var companion := W.part("living_helper","follow_behind_hero",[],{"traits":["destructible"]})
	var source := W.part("living_helper","follow_behind_hero",["heal_nearby_other_helper"])
	var offer := W.idea(source,[W.after("parent_born",companion)])
	if not await arena.begin("effect/paired-care",{"compact":W.calls(offer,"lasting")}): return false
	var enemy = arena.unit(1,Vector2(300,0))
	var icons := 0
	var doses := 0
	for i in 32:
		await arena.step()
		var view = arena.wm.spell_view
		if view.frames.size()!=2: continue
		var pair: Array = view.frames.values()
		if pair[0].at!=pair[1].at: continue
		if i==0:
			enemy.damage_timer = 0
			enemy.damage = 4
			arena.place(1,pair[0].at-arena.origin,false)
		if i==2: arena.place(1,Vector2(360,0),false)
		if pair[0].has("portrait") and pair[1].has("portrait") and pair[0].portrait.distance_to(pair[1].portrait)>=36:
			icons += 1
		for e in arena.rt.events:
			if e.kind!="recovery" or e.amount<=0: continue
			doses += 1
			var cue: Array = view.cues.filter(func(c):return c.kind=="heal" and c.patient==e.helper and c.healer==e.id)
			t.check(cue.size()==1 and cue[0].pos==e.recipient_at and e.after-e.before==e.amount and
				view.frames[e.helper].at==e.recipient_at and view.frames[e.id].at==e.actor_at,
				"real HP recovery at one unshifted shared point")
	t.check(icons==32 and doses==1,"distinguish both participants through a real dose "+str([icons,doses]))
	print("SHARED helpers=",icons," doses=",doses)
	await arena.finish()
	for separate in [false,true]:
		var caster := W.part("living_helper","stay_here")
		var bolts := [W.after("parent_born",W.part("shot","straight_at_enemy",["damage"]),"first"),
			W.after("parent_born",W.part("shot","up" if separate else "straight_at_enemy",["slow"]),"first")]
		var design := W.calls(W.idea(caster,bolts))
		design[1][1].later_actors_art[1].palette = "rose"
		if not await arena.begin("effect/coincident-"+str(separate),{"compact":design}): return false
		var target = arena.unit(1,Vector2(220,0))
		var pts := 0
		var shown := 0
		for tick in 45:
			await arena.step()
			var view = arena.wm.spell_view
			if view.frames.size()!=3: continue
			var a: Dictionary = view.frames[arena.targets(2)[0].id]
			var b: Dictionary = view.frames[arena.targets(3)[0].id]
			pts += 1
			if a.has("portrait") and b.has("portrait") and a.at==b.at and a.portrait.distance_to(b.portrait)>20:
				shown += 1
		t.check(pts>8 and shown==(0 if separate else pts) and target.hp<100 and
			arena.events("slow").size()==(0 if separate else 1),"a single combined volley keeps its actual direction and effects "+str([pts,shown]))
		print("SHARED separate=",separate," frames=",pts," shown=",shown," slows=",arena.events("slow").size())
		await arena.finish()
	return true

static func strike() -> Dictionary:
	var plan := W.idea(W.part("living_helper","chase_nearest_enemy",["repel_from_object"]))
	var cast := measured(plan,[fx("effect","pulse")])
	cast.compact[1][1].first_actor_art = {"silhouette":"capsule","aspect":"tall","palette":"rose","motion":"walk","emphasis":"long_neck","details":[
		V.detail("head","ellipse","front_top","breathe","accent"),
		V.detail("limb","capsule","front_bottom","extend","glow"),
		V.detail("eye","ellipse","face","blink","dark","small"),
		V.detail("tail","fork","back","sway","accent","small")]}
	return cast

func _center(arena) -> bool:
	if not await arena.begin("effect/actor-gesture",strike()): return false
	var enemy = arena.unit(1,Vector2(225,-65))
	var triggered := -1
	var observed := []
	var moving := false
	var limb_moved := false
	for i in 58:
		await arena.step()
		var view = arena.wm.spell_view
		if arena.targets(1).is_empty(): continue
		var body: Dictionary = arena.targets(1)[0]
		if body.def.kind!="actor": continue
		var frame: Dictionary = view.frames[body.id]
		if frame.track=="walk": moving = true
		for e in arena.rt.events:
			if e.kind!="push": continue
			triggered = i
			t.check(e.id==body.id and e.from.distance_to(body.pos)<12 and e.from.distance_to(arena.origin)>120 and e.target==enemy.serial,
				"impulse source is the real moving companion at contact")
			t.check(active(arena,i).size()==1 and active(arena,i)[0].pos==frame.at and frame.at==body.pos and frame.track=="action","striking joint and event agree")
			t.check(not frame.over_owner and frame.tint.a==1.0 and view.close_frames.is_empty(),"clear the overlap pass when the actor moves away")
		if triggered!=-1 and i-triggered<15:
			if frame.frame not in observed: observed.append(frame.frame)
			var art: Dictionary = arena.rt.spell.art[0]
			var layers: Dictionary = Weave.D.Layout.Raster.raster(art).tracks
			if layers.action[frame.frame].pixels!=layers.action[0].pixels: limb_moved = true
	t.check(moving and triggered>0 and observed.size()==4 and limb_moved and enemy.global_position.distance_to(arena.origin)>249,
		"walking body, moving pixels on actual impact and real knockback "+str([moving,triggered,observed,limb_moved]))
	print("CONTACT tick=",triggered," frames=",observed," impulse_px=",arena.rt.stats.displacement)
	await arena.finish()
	# The same contact animation can be authored on a weapon or a trap.
	for shape in ["swing","disk"]:
		var first := W.part(shape,"own_gesture" if shape=="swing" else "stay_here",["repel_from_object"])
		var request := measured(W.idea(first),[fx("first_enemy_effect","recolor","actor")])
		if not await arena.begin("effect/"+shape,request): return false
		arena.unit(1,Vector2(48,0))
		var frames := []
		for i in 45:
			await arena.step()
			for item in active(arena,i):
				t.check(item.kind=="recolor" and item.payment=="push" and item.source==arena.events("push").back().id,
					"same paid effect "+shape)
				frames.append(i)
		t.check(frames==arena.ticks("push") and frames.size()==1 and arena.rt.stats.displacement>0,
			"same reaction on "+shape+" "+str(frames))
		await arena.finish()
	return true

func _lifecycle(arena) -> bool:
	for branch in ["hurt","destroyed","expiry"]:
		var plan := W.idea(W.part("living_helper","stay_here",["slow"],{"traits":["destructible"]}))
		if not await arena.begin("effect/life-"+branch,measured(plan,[fx(branch,"shatter")],"quick")): return false
		var enemy = arena.unit(1,Vector2(19,0))
		enemy.damage_timer = 0
		enemy.damage = 0 if branch=="expiry" else 8
		var markers := []
		for i in 55:
			await arena.step()
			for item in active(arena,i): markers.append(item.tick)
		var expected := [1,31] if branch=="hurt" else [31] if branch=="destroyed" else [48]
		t.check(markers==expected and arena.ticks("destroyed").size()==(0 if branch=="expiry" else 1),"finite lifetime and early death differ "+str([branch,markers]))
		await arena.finish()
	return true

func _travel(arena) -> bool:
	for marker in ["launch","arrival","touch"]:
		var plan := W.idea(W.part("shot","arc_then_land",["slow"]))
		var signal_fx := fx(marker,"trail" if marker=="launch" else "swell")
		if not await arena.begin("effect/flight-"+marker,measured(plan,[signal_fx])): return false
		arena.unit(1,Vector2(240,0))
		var markers := []
		var length := 0
		for tick in 88:
			await arena.step()
			for item in active(arena,tick): markers.append(item.tick)
			for item in arena.wm.spell_view.cues:
				if item.kind=="trail": length = maxi(length,item.path.size())
		t.check(markers==([0] if marker=="launch" else arena.ticks("land")) and markers.size()==1,"flight cue clock "+str([marker,markers,arena.ticks("land")]))
		if marker=="launch": t.check(length==9,"bounded recent trail "+str(length))
		await arena.finish()
	return true
