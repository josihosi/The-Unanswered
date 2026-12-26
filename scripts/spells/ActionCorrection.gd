extends RefCounted
## One local alternative to an incompatible, schema-valid action plan.
## Never sees player text. No guessing damage, no search over subsets, no
## mutation of the original or of an accepted plan. The caller must price
## and revalidate this entire sketch before exposing its short-lived handle.
const Plan := preload("res://scripts/spells/ActionPlan.gd")

static func _where(problem: Dictionary, count: int) -> int:
	var field: String = problem.get("field",problem.get("stage",""))
	if field.begins_with("first") or field.begins_with("main"): return 0
	for i in count:
		if field.begins_with("then[%d]"%i) or field.begins_with("reactions[%d]"%i): return i+1
	return -1

static func _amend(steps: Array, part: int, obj: Dictionary, field: String, value: Variant) -> void:
	if obj[field]==value: return
	steps.append({"part":part+1,"field":field,"before":obj[field],"after":value})
	obj[field] = value

static func suggest(original: Dictionary, problem: Dictionary) -> Dictionary:
	var args: Dictionary = original.duplicate(true)
	var parts := Plan.steps(args)
	var i := _where(problem,args.then.size())
	var edits := []
	var cost := "unsupported_condition"
	var reason: String = problem.code
	match reason:
		"UNUSED_BODY":
			# Make an independent object originate from its intended emitter.
			# Never convert alternatives into simultaneous attacks.
			if i<0: return {}
			if i<args.then.size() and args.cast_parts=="together" and args.then[i].when=="also_on_cast":
				var next: Dictionary = args.then[i]
				_amend(edits,i+1,next,"when","when_parent_appears")
				_amend(edits,i+1,next,"parent","previous")
			# Do this even if the emitter needed a correction. Otherwise a
			# purely decorative chain fails at the next leaf and cannot be
			# presented for consent. Preserve all meaningful actions.
			for k in parts.size():
				var a: Dictionary = parts[k]
				if not a.foes.is_empty() or a.hero!="nothing" or "destructible" in a.traits: continue
				if Plan._triggers(args,k).any(func(e):return e!="on_cast"): continue
				if a.actor in ["familiar","area"] and a.motion in ["follow_behind","orbit_hero","wear_on_hero","stay_here"]:
					_amend(edits,k,a,"hero","protect")
					if a.traits.size()<3: _amend(edits,k,a,"traits",a.traits+["divide_power"])
				else: _amend(edits,k,a,"foes",["slow"])
				cost = "unsupported_action"
				reason = "ACTIVE_ROLE"
		"OVER_VEILS":
			for k in parts.size():
				var a: Dictionary = parts[k]
				if "chase_this_actor" not in a.foes and a.hero!="hide": continue
				# The budget counts activations along the whole causal path.
				# Reducing just the leaf cannot fix a repeated emitter.
				var ancestor: int = k
				while true:
					var node: Dictionary = parts[ancestor]
					_amend(edits,ancestor,node,"copies",1)
					_amend(edits,ancestor,node,"traits",node.traits.filter(func(key):return key not in ["parallel_row","single_file"]))
					if ancestor==0: break
					var edge: Dictionary = args.then[ancestor-1]
					if edge.when=="also_on_cast": break
					if edge.when in ["five_times_along_path","three_times_along_path"]:
						_amend(edits,ancestor,edge,"when","after_half_second")
					elif edge.when=="each_paid_hit": _amend(edits,ancestor,edge,"when","first_touch")
					ancestor = Plan.parent(args,ancestor)
			cost = "reduced_count"
		"OVER_HEAL10","OVER_BARRIER","OVER_COLLECTORS","OVER_RETRIEVALS":
			var targets := ["heal","heal_inside","heal_helper"] if reason=="OVER_HEAL10" else Plan.BARRIERS if reason=="OVER_BARRIER" else ["collect_loot","repair_shield_with_loot"]
			var collectors: bool = reason in ["OVER_COLLECTORS","OVER_RETRIEVALS"]
			for k in parts.size():
				var a: Dictionary = parts[k]
				if a.hero not in targets: continue
				if a.hero!="collect_loot" and "divide_power" not in a.traits and a.traits.size()<3:
					_amend(edits,k,a,"traits",a.traits+["divide_power"])
				if collectors and a.copies>1: _amend(edits,k,a,"copies",1)
				var ancestor: int = k
				while ancestor>0:
					var edge: Dictionary = args.then[ancestor-1]
					if edge.when=="also_on_cast": break
					if edge.when=="five_times_along_path" and not collectors:
						_amend(edits,ancestor,edge,"when","three_times_along_path")
					elif edge.when in ["three_times_along_path","five_times_along_path"] and collectors:
						_amend(edits,ancestor,edge,"when","after_half_second")
					ancestor = Plan.parent(args,ancestor)
					if parts[ancestor].copies>1: _amend(edits,ancestor,parts[ancestor],"copies",1)
			cost = "reduced_count"
		"CAST_INTERVAL":
			# A root gated on its own third cast could never reach cast
			# one. Preserve the periodic gate on a real independent child.
			if i<=0 or args.then[i-1].when!="also_on_cast": return {}
			_amend(edits,i,args.then[i-1],"when","when_parent_appears")
			_amend(edits,i,args.then[i-1],"parent","first")
		"RELAY":
			# Transfer among foes requires a carrier with a real contact
			# effect. A non-damaging slowdown is priced and disclosed.
			if i<0 or parts[i].motion!="pass_between_foes": return {}
			if parts[i].actor not in ["projectile","familiar"]: _amend(edits,i,parts[i],"actor","projectile")
			if parts[i].foes.is_empty(): _amend(edits,i,parts[i],"foes",["slow"])
			cost = "unsupported_action"
		"VITALITY_FORM":
			if i<0 or "companion" in args.avoid: return {}
			_amend(edits,i,parts[i],"actor","familiar")
			cost = "unsupported_action"
		"NO_FLIGHT":
			if i<=0 or args.then[i-1].when!="on_landing": return {}
			i = Plan.parent(args,i)
			if parts[i].actor not in ["projectile","area","familiar"]: return {}
			_amend(edits,i,parts[i],"motion","arc_to_target")
			cost = "approximate_motion"
		"RECLAIM_SITE":
			var sites := []
			for k in range(1,parts.size()):
				if args.then[k-1].when=="on_pickup": sites.append(Plan.parent(args,k))
			if sites.size()!=1: return {}
			i = sites.front()
			_amend(edits,i,parts[i],"motion","leave_until_recovered")
			cost = "approximate_motion"
		"PAIR_CENTER":
			var centers := []
			for k in parts.size():
				if parts[k].toward=="two_enemies_together": centers.append(k)
			if centers.size()!=1: return {}
			i = centers.front()
			if parts[i].copies!=1 or parts[i].actor!="area": return {}
			_amend(edits,i,parts[i],"motion","stay_here")
			_amend(edits,i,parts[i],"traits",parts[i].traits.filter(func(key):return key!="in_front"))
			cost = "approximate_motion"
		"NO_DAMAGE":
			if i<=0 or args.then[i-1].when!="on_kill": return {}
			# A defeat can originate elsewhere. Never add damage just to
			# force a defeat, especially under an explicit exclusion.
			_amend(edits,i,args.then[i-1],"when","nearby_death")
		"NO_TRIGGER_FOE","FOLLOWUP_TARGET","NEED_HITS":
			if i<=0 or args.then[i-1].when not in ["when_parent_appears","each_paid_hit","on_timeout","also_on_cast"]: return {}
			_amend(edits,i,args.then[i-1],"when","first_touch")
		"NO_PARENT":
			if i<=0 or args.then[i-1].when!="also_on_cast": return {}
			_amend(edits,i,args.then[i-1],"when","when_parent_appears")
		"STREAK_SINGLE":
			# A fixed melee gesture cannot earn growth from travel. If a
			# landing should start growth, offer an actual expanding field
			# at that same point. Keep condition, recipient and payload.
			if i<=0 or args.then[i-1].when!="on_landing": return {}
			var follow: Dictionary = parts[i]
			if follow.actor not in ["sweep","thrust"] or follow.copies!=1 or "grow_as_it_flies" not in follow.traits: return {}
			if follow.toward not in ["natural","all_sides"] or follow.traits.any(func(k):return k not in ["grow_as_it_flies","smaller","larger"]): return {}
			_amend(edits,i,follow,"actor","expanding_ring")
			_amend(edits,i,follow,"motion","stay_here")
			_amend(edits,i,follow,"toward","all_sides")
			_amend(edits,i,follow,"traits",follow.traits.filter(func(k):return k!="grow_as_it_flies"))
			reason = "PLANTED_GROWTH"
			cost = "approximate_motion"
		"FIXED_GESTURE":
			if i<0: return {}
			_amend(edits,i,parts[i],"motion","natural")
			cost = "approximate_motion"
		"TURN_CONFLICT":
			if i<0 or parts[i].motion!="seek": return {}
			_amend(edits,i,parts[i],"motion","fly")
			cost = "approximate_motion"
		"CHOICE_COUNT":
			if args.then.any(func(r):return r.when=="also_on_cast"): return {}
			_amend(edits,0,args,"cast_parts","together")
		"OVER_POWER","OVER_OVERLAP":
			_amend(edits,0,args,"cadence","adaptive")
			cost = "slower_recharge"
		_: return {}
	if edits.is_empty(): return {}
	if not cost in args.cannot_do: args.cannot_do.append(cost)
	return {"args":args,"changes":edits,"limitation":cost,"reason":reason}

static func compact(original: Dictionary, problem: Dictionary, protected: Array) -> Dictionary:
	# Repeatedly unpriceable compositions get one small counterproposal.
	# Preserve a usable requested action and its direction, not the invalid
	# dependency graph. The loss is explicit and checked against all terms.
	if problem.code in ["FORBIDDEN_EFFECT","NO_DAMAGE","TYPE","UNKNOWN_FIELD","SKETCH"]: return {}
	var args: Dictionary = original.duplicate(true)
	var parts := Plan.steps(args)
	var choice := -1
	var best := -1
	for i in parts.size():
		var item: Dictionary = parts[i]
		if item.actor=="familiar" and "companion" in protected: continue
		if item.only_when in Plan.Choices.PERIOD: continue
		if item.hero=="pull_me_to_hit_enemy" or item.toward in ["only_struck_enemy","different_enemy","closing_enemy"]: continue
		if item.foes.is_empty() and item.hero=="nothing": continue
		if "damage" in protected and item.foes.any(func(k):return k in ["ignite","poison","hurt","shock","fight_for_me","steal_life_on_return"]): continue
		var score: int = 3*problem.get("assigned",[]).count(i+1)+int(i==0)+int(item.hero!="nothing" or item.foes!=["hurt"])
		if score>best:
			best = score
			choice = i
	var edits := []
	var role := "SINGLE_ACTION"
	if choice<0:
		# A decorative sketch can still have an expressive, moving form.
		# Offer one of those forms with explicit, non-damaging contact.
		# Do not silently drop a prohibition or substitute a plain attack.
		if problem.code not in ["UNUSED_BODY","VITALITY_FORM","NO_PAYOFF","NO_STRIKE","RELAY","NEED_HITS","NO_FLIGHT"]: return {}
		for i in parts.size():
			var form: Dictionary = parts[i]
			if not form.foes.is_empty() or form.hero!="nothing" or form.only_when!="always": continue
			if form.actor=="familiar" and "companion" in protected: continue
			if form.actor in ["retrace","linked_pair"] or form.toward in ["only_struck_enemy","different_enemy","closing_enemy"]: continue
			if form.motion in ["ride_parent","orbit_parent","stick_to_foe"]: continue
			var score: int = 3*problem.get("assigned",[]).count(i+1)+form.copies
			if score>best:
				choice = i
				best = score
		if choice<0: return {}
		role = "SLOW_CONTACT"
		_amend(edits,choice,parts[choice],"foes",["slow"])
		_amend(edits,choice,parts[choice],"traits",parts[choice].traits.filter(func(k):return k in ["smaller","larger","in_front","parallel_row","single_file"]))
	var survivor: Dictionary = parts[choice]
	if role!="SLOW_CONTACT" and survivor.actor not in ["closing_pair","linked_pair"]: _amend(edits,choice,survivor,"copies",1)
	if survivor.motion in ["orbit_parent","ride_parent"]: _amend(edits,choice,survivor,"motion","natural")
	if survivor.motion in ["seek","seek_and_return"] and survivor.toward in ["up","down","left","right","cursor","movement","against_movement"]:
		_amend(edits,choice,survivor,"motion","fly")
	var keep: Array = survivor.traits.filter(func(k):return k not in ["single_file","parallel_row","repeat_on_contact","pierce"])
	_amend(edits,choice,survivor,"traits",keep)
	args.first = survivor
	args.then = []
	args.cadence = "adaptive"
	args.cast_parts = "together"
	if args.trigger=="auto" and "automatic" in protected: args.trigger = "invoke"
	if "unsupported_action" not in args.cannot_do: args.cannot_do.append("unsupported_action")
	edits.append({"kept_only":choice+1,"resolved_single_action":survivor})
	var mapping: Array = problem.get("assigned",[]).map(func(id):return 1 if id==choice+1 else 0)
	return {"args":args,"changes":edits,"limitation":"unsupported_action","reason":role,"assigned":mapping}
