extends RefCounted
## One local alternative to an incompatible, schema-valid action plan.
## Never sees player text. No guessing damage, no search over subsets, no
## mutation of the original or of an accepted plan. The caller must price
## and revalidate this entire sketch before exposing its short-lived handle.
const Plan := preload("res://scripts/spells/ActionPlan.gd")

static func _where(problem: Dictionary, count: int) -> int:
	var field: String = problem.get("field","")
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
			if i<0 or i>=args.then.size() or args.cast_parts!="together": return {}
			var next: Dictionary = args.then[i]
			if next.when!="also_on_cast": return {}
			_amend(edits,i+1,next,"when","when_parent_appears")
			_amend(edits,i+1,next,"parent","previous")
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
