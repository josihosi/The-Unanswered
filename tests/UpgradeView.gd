extends RefCounted
## Capture actual pre-contact frame geometry and settled effects from the
## player view, including reduced motion. No framebuffer is required.
const G := preload("res://tests/UpgradeGraph.gd")
const F := G.F
const C := G.C
const A := G.A
const Lines := preload("res://scripts/prayer/DeityLines.gd")
const Ui := preload("res://scripts/ui/Ui.gd")
const Clock := preload("res://tests/UpgradeClock.gd")
const Runtime := G.Runtime

func _observe(t,s,quiet: bool,points: Array,dodge := false,visible := true) -> Dictionary:
	var w := Runtime.World.new()
	for i in points.size(): w.add(i+1,w.caster+points[i],1000)
	w.focus = w.caster+Vector2(140,0)
	var rt := Runtime.new(s,w)
	var v = load("res://scripts/spells/SpellView.gd").new()
	t.root.add_child(v)
	if visible: v.setup(rt,quiet)
	var edges := []
	var bursts := []
	var searches := []
	var payments := []
	var poses := []
	var arrivals := []
	var log := []
	for tick in s.data.bounds.last+2:
		if dodge: w.foes[1].pos = w.focus+Vector2(0,minf(26,tick*3))
		rt.step(tick==0)
		log.append(rt.events.duplicate(true))
		if visible: v.consume()
		for e in rt.events:
			if e.kind=="payment": payments.append([tick,e.target,e.amount])
			if e.kind=="arrival": arrivals.append(tick)
		if not visible: continue
		for cue in v.cues:
			if cue.until-cue.length!=tick: continue
			if cue.kind=="burst": bursts.append([tick,cue.radius,cue.pos-w.caster])
			if cue.kind=="search": searches.append([tick,cue.radius,cue.pos-w.caster])
		for b in rt.bodies.values():
			if b.type!=1 or not v.frames.has(b.id): continue
			var frame: Dictionary = v.frames[b.id]
			edges.append([tick,frame.at-w.caster,frame.get("contact_radius",0),frame.extent,
				frame.get("orbit_radius",0),frame.get("utility_radius",0)])
			if frame.track=="action": poses.append(tick)
	t.check(rt.fault=="" and not rt.stopped and rt.roots.is_empty() and rt.stats.casts==1,"one observed spell drained")
	rt.stop()
	v.free()
	return {"frames":edges,"bursts":bursts,"search":searches,"paid":payments,"action":poses,"arrival":arrivals,"log":log}

func _edges(t) -> void:
	var bolt := F.SHOT.merged({"shape":F.disk(5),"life":48,"path":{"kind":"line","speed":390}},true)
	var d := F.definition([bolt],[F.packet([F.damage(12)])],[F.cast([F.launch()]),F.rule(1,"contact",F.SUBJECT,[F.apply(),F.RETIRE])])
	var samples := []
	for color in ["ice","amber"]:
		d.drawings[0].palette = color
		samples.append(A.compile(d).spell)
	samples.append(C.evolve(samples[0],{},{"field":"radius","id":1}).spell)
	t.check(samples[0].data.draw_key==samples[1].data.draw_key and samples[0].data.bounds==samples[1].data.bounds,"cosmetic control")
	for quiet in [true,false]:
		var seen := []
		for s in samples:
			seen.append(_observe(t,s,quiet,[Vector2(140,0)],true))
		var at: Array = seen.map(func(v):return v.frames[8])
		t.check(at[0]==at[1] and at[0][1]==at[2][1] and at[0][3]==at[2][3],"same position and artwork size on approach")
		t.check(at[0][2]==5 and at[2][2]==13 and seen[0].paid.is_empty() and seen[1].paid.is_empty() and
			seen[2].paid.size()==1 and seen[2].paid[0][2]==12,"edge present before a new sidestep hit")
		t.check(seen[2].log==_observe(t,samples[2],quiet,[Vector2(140,0)],true,false).log,"renderer cannot affect a launch")
	var actor := F.mobile(F.ACTOR,120,{"kind":"orbit","radius":72,"angular":180,"approach":0},{"shape":F.disk(8)})
	var companion = A.compile(F.definition([actor],[F.packet([F.damage(3)])],[F.cast([F.launch(1,{"frame":"owner"})]),
		F.rule(1,"contact",F.SUBJECT,[F.apply()],3,{"each":3,"policy":"once"})],{"cooldown":150})).spell
	for quiet in [true,false]:
		var prior := []
		var current = companion
		for radius in [8,16,24,32]:
			if radius>8: current = C.evolve(current,{},{"id":1,"field":"radius"}).spell
			var view := _observe(t,current,quiet,[])
			t.check(view.frames.size()==120 and view.frames.all(func(f):return f[2]==radius),"static edge for every pre-contact state")
			var places: Array = view.frames.map(func(f):return [f[0],f[1],f[3]])
			t.check(prior.is_empty() or places==prior,"collision growth cannot change orbit or art")
			prior = places
		var wide = C.evolve(companion,{},{"field":"orbit","id":1}).spell
		var orbit := _observe(t,wide,quiet,[])
		t.check(orbit.frames.all(func(f):return f[2]==8 and f[4]==88 and absf(f[1].length()-88)<0.01),"orbit is not contact")

func _paid(t) -> void:
	var struck = A.compile(G.burst()).spell
	var wide = C.evolve(struck,{},{"field":"burst","id":3}).spell
	var helper = A.compile(G.companion()).spell
	var firing = C.evolve(helper,{},{"field":"pulse","id":2}).spell
	for quiet in [false,true]:
		var missed := _observe(t,wide,quiet,[Vector2(100,0)])
		t.check(missed.paid.size()==1 and missed.bursts.is_empty(),"no secondary effect when alone")
		var pair := _observe(t,wide,quiet,[Vector2(100,0),Vector2(100,33),Vector2(100,-76)])
		t.check(pair.bursts.size()==1 and pair.bursts[0][1]==96 and pair.bursts[0][0]==pair.paid[0][0] and
			pair.bursts[0][2].distance_to(Vector2(100,0))<=20 and pair.paid.size()==5,"one search at hit site for two paid recipients")
		var child := _observe(t,firing,quiet,[Vector2(40,0)])
		t.check(child.frames.all(func(f):return f[2]==0) and child.search.size()==3 and child.bursts.is_empty(),"emitter without a contact listener")
		t.check(child.search.map(func(s):return [s[0],s[1]])==[[20,112],[50,112],[80,112]] and
			[20,50,80].all(func(time):return time in child.action) and child.paid.size()==3,"aim, fire, impact")
		var no_activation := _observe(t,A.compile(Clock.relay(18)).spell,quiet,[])
		t.check(no_activation.arrival.size()>=1 and no_activation.paid.is_empty() and no_activation.bursts.is_empty(),"transit is not a hit")

func _names(t) -> void:
	var old: String = Ui.language
	for lang in ["en","ru"]:
		Ui.language = lang
		for f in C.Edits.BODIES+C.Edits.PAYLOADS+C.Edits.RULES:
			t.check(Ui.word(f)!="—","translated "+f)
		var spell = A.compile(G.companion()).spell
		var a := {"field":"pulse","id":2}
		var b := {"field":"acquire","id":2}
		var c := {"field":"radius","id":2}
		t.check(Lines.upgrade_name(a,spell)==Ui.lang("Firing pulses","Залпы") and
			Lines.term("actor") in Lines.scope(b,spell) and Lines.term("shot") in Lines.scope(c,spell),"distinct operations")
		t.check(Lines.upgrade_name(c,spell)!=Ui.word("orbit") and Lines.upgrade_name(b,spell)!=Ui.word("burst"),"distinct distances")
	Ui.language=old

func run(t):
	_edges(t)
	_paid(t)
	_names(t)
	return true
