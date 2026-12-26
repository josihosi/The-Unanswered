extends RefCounted
## The other side of ActionProof. No draft, plan, prayer words or tool
## choices enter this check. Only the earlier locked reading and observations
## from the actual combat resolver. Never use total damage as a proxy.
const FOE := {
	"soak":"wet","shock":"shock","take_damage":"damage","burn":"fire_tick","poison":"venom_tick","panic":"panic","mark":"mark","captured":"hold","blocked":"stun|link_stun|link_owner_push","slow":"slow","stop":"stun","flee":"fled_object|fled_hero",
	"be_pushed":"outward|along_aim|scatter","be_pulled":"inward|converge",
	"shrink":"shrink","become_ally":"charm","change_form":"transfigure","move":"outward|inward|fled_object|fled_hero|panic|lure",
	"follow":"lure","pursue":"lure","swap":"exchange","release":"release"}
const PLAYER := {"heal":"heal","guard":"hero_absorb","collect":"retrieve|reclaim","swap":"exchange","hide":"divert",
	"evade":"evade","move":"glide|dash|recoil|steer|grapple|backtrack|evade","be_pulled":"grapple","be_pushed":"recoil","return":"backtrack"}
const OBJECT := {"appear":"present","wall":"link_stun|link_owner_push","bridge":"link_paid","fly":"travel","move":"travel","stay":"stationary","extend":"reach_on_hit|hit_streak","land":"land","rise":"rise","wave":"ring_expanded","visit":"visited",
	"rebound":"rebound|reflection","vulnerable":"has_hp","helper":"form_familiar","circle":"orbit_arc",
	"follow":"follow_motion","pursue":"pursue|homing","return":"return","pass_on":"handoff","carry":"hold",
	"release":"release","emit":"emitted","burst":"paid","swing":"form_sweep|form_closing_pair","thrust":"form_thrust","shatter":"fragmented",
	"guard":"hero_absorb","catch":"catch","collect":"retrieve","take_damage":"wound","become_ally":"ally",
	"grow":"grow|ring_expanded|widen_running|narrow_running","shrink":"widen_running|narrow_running",
	"change_form":"replacement","vanish":"destroyed|expired","swap":"exchange","heal":"heal"}
const CAUSES := {"automatic":"auto_cast","on_command":"invoke_cast","when_hurt":"hurt_cast","inside":"sanctuary","on_collect":"reclaim_source|grow_on_retrieve|refill",
	"when_movement_starts":"start_walking_cast","when_movement_stops":"stop_walking_cast","when_my_weapon_hits":"weapon_hit_cast","on_contact":"contact_source|paid","on_hit":"hit_source|grow_on_hit|reach_on_hit|hit_streak","hit_streak_until_miss":"hit_streak",
	"on_block":"absorb_source|phase_source|grow_on_absorb|grow_on_catch","on_kill":"death_source",
	"in_flight":"travel","after_landing":"land_source|landing_hit","after_full_turn":"lap_source",
	"after_handoffs":"hit_source","after_delay":"timer_source|delay_18|delay_30|delay_60","on_release":"release_source",
	"on_expiry":"expire_source","if_survives":"survived_source","nearby_death":"arena_death_source|remember","after_arrival":"visited_source","on_return":"return_source|return_heal","when_destroyed":"destroyed_source",
	"on_wall":"wall_source|wall_gain|reflection","on_miss":"miss_source|miss_reset","every_third_step":"stride_3","every_fifth_step":"stride_5"}
const UNSUPPORTED := ["other","gain_energy","warn","after_drop","every_few_kills","permanent"]
const PATH := {"arena_middle":"midpoint","cast_site":"cast_site","aim_point":"cursor|aim_site|aim_landing","away_from_nearest_foe":"away_from_enemy","along_motion":"movement",
	"against_motion":"against_movement","up":"up","down":"down","left":"left","right":"right",
	"only_behind_player":"rear_contact","only_in_front":"front_contact","new_victim":"another_foe|handoff",
	"original_victim":"same_foe|original_frame"}
const PERIODS := ["every_second_cast","every_third_cast","every_fourth_cast"]
const CENSUS := {"one":"copies_1","two":"copies_2","three":"copies_3","several":"copies_2|copies_3|sites_3|sites_5"}
const DIRECTIONAL := ["be_pushed","be_pulled","flee"]
const CONTROLS := ["only_behind_player","only_in_front"]
const MOTION := ["move","fly","circle","pursue","follow","return"]
const CARRIERS := {"flying_shot":["form_projectile","travel"],"melee_weapon":["form_thrust|form_sweep|form_closing_pair"],
	"helper":["form_familiar"],"mobile_helper":["form_familiar","travel"],"planted_object":["stationary"],
	"ground_field":["form_area","stationary"],"moving_area":["form_area|form_surrounding_ring|form_expanding_ring|form_trail","travel"],
	"attached_to_hero":["hero_frame"],"trailing_path":["form_trail","strip_motion"],"connecting_line":["connected_pair"]}
const BODY := ["creation","offspring"]
const OPPOSITE := {"right":"left","left":"right","down":"up","up":"down",
	"against_movement":"movement","movement":"against_movement"}

static func _action(c: Dictionary) -> String:
	var variants: Dictionary = FOE if c.subject=="foe" else PLAYER if c.subject=="player" else OBJECT if c.subject in BODY else {}
	var action: String = variants.get(c.action,"")
	if c.action=="flee" and c.subject=="foe":
		if c.reference=="created_object": return "fled_object"
		if c.reference=="hero": return "fled_hero"
	if c.action=="be_pushed" and c.subject=="foe":
		if c.reference=="hero": return "owner_push"
		if c.reference=="created_object": return "object_push"
	if c.action=="be_pulled" and c.subject=="foe" and c.reference=="hero": return "toward_hero"
	if c.action=="grow" and c.subject in BODY:
		match c.when:
			"while_running": return "widen_running"
			"while_still": return "narrow_running"
			"in_flight": return "distance_gain"
			"on_block": return "grow_on_absorb"
			"on_collect": return "grow_on_retrieve"
			"on_hit": return "grow_on_hit|hit_streak|reach_on_hit"
	if c.action=="shrink" and c.subject in BODY:
		if c.when=="while_running": return "narrow_running"
		if c.when=="while_still": return "widen_running"
	return action

static func _tests(c: Dictionary,action: String) -> Array:
	if c.has("observations"): return c.observations.duplicate()
	var tests := [action]
	if c.has("turn"): tests.append(c.turn)
	for check in CARRIERS.get(c.get("via","any"),[]):
		if check not in tests: tests.append(check)
	if c.when=="after_previous" and c.reference=="original_victim" and c.subject=="foe": tests.append("same_recipient_later")
	if c.get("via")=="mobile_helper" and c.action=="collect": tests.append("fetched")
	if c.subject=="offspring": tests.append("child")
	if c.action in ["wall","bridge"] or c.get("via")=="connecting_line": tests.append("connected_pair")
	if c.action=="pass_on": tests.append("attach")
	if c.action in ["captured","carry"]: tests.append("carried_live")
	if c.action=="visit": tests.append("traveled_to_site")
	if c.action=="pursue" and c.subject in BODY: tests.append("travel")
	if c.action=="burst": tests.append("form_area|form_expanding_ring|form_surrounding_ring|copies_2|copies_3")
	if c.action=="fly": tests.append("form_projectile|form_familiar")
	if c.action=="circle" and c.reference=="nearest_foe":
		tests.append("nearest_frame")
		if c.get("via")=="flying_shot": tests.append("approached_orbit")
	elif c.reference=="nearest_foe":
		tests.append("nearest_hit" if c.subject=="foe" else "nearest_pick|nearest_frame|nearest_hit")
	if c.reference in ["placed_in_front","placed_behind","between_hero_and_nearest","beyond_nearest"]: tests.append(c.reference)
	if c.reference=="parent": tests.append("parent_frame" if c.action in MOTION else "child")
	if c.reference=="hero" and c.subject in BODY:
		if c.action in ["follow","circle","stay"]: tests.append("hero_frame|follows_hero")
		if c.action=="appear": tests.append("hero_frame|cast_site")
		if c.action=="return": tests.append("returned_hero")
	if c.reference=="created_object" and c.subject in BODY and c.action in MOTION: tests.append("parent_frame")
	if c.reference=="created_object" and c.subject=="player" and c.action=="heal": tests.append("sanctuary|reclaim_source")
	if c.reference=="created_object" and c.action=="be_pulled" and c.subject=="foe": tests.append("inward")
	if c.reference=="original_victim" and c.action=="pursue": tests.append("pursue")
	if PATH.has(c.reference):
		var axis: String = PATH[c.reference]
		if c.subject in ["foe","player"] and axis in OPPOSITE and (c.action in DIRECTIONAL or c.action in MOTION):
			axis = c.subject+"_"+axis
		tests.append(axis)
	if c.when=="inside" and c.subject=="foe": tests.append("disk_contact")
	elif c.action=="collect" and c.when=="on_collect": tests.append("retrieve")
	elif c.when=="on_hit" and c.subject=="foe" and c.reference!="original_victim": tests.append("hit_source|paid")
	elif CAUSES.has(c.when): tests.append(CAUSES[c.when])
	if c.when=="in_danger": tests.append("alarm_source|surrounded_source|guard_injured|guard_half_hp|guard_crowded|guard_foe_near|hurt_cast")
	if c.when in PERIODS: tests.append("guard_"+c.when)
	if c.when in ["while_running","while_still"] and c.action not in ["grow","shrink"]:
		tests.append("guard_moving" if c.when=="while_running" else "guard_still")
	if c.when=="inside" and c.subject=="player": tests.append("guard_inside")
	if c.when=="hit_streak_until_miss": tests.append_array(["miss_reset","next_swing_reset"])
	if c.reference in CONTROLS: tests.append("guard_behind" if c.reference==CONTROLS[0] else "guard_ahead")
	if c.extent in CENSUS:
		if c.action=="visit" and c.extent in ["two","several"]: tests.append("several_visits")
		elif c.action=="pass_on" and c.extent!="one": tests.append("targets_"+c.extent)
		elif c.action=="collect": tests.append("materials_"+c.extent)
		elif c.subject in BODY: tests.append(CENSUS[c.extent])
		elif c.subject=="foe": tests.append("targets_"+c.extent)
		else: tests.append("once" if c.extent=="one" else "multiple_payments")
	match c.extent:
		"bigger": tests.append("oversize|grow|widen_running|narrow_running" if c.action in ["grow","shrink"] else "oversize")
		"smaller": tests.append("undersize|shrink|widen_running|narrow_running" if c.action in ["grow","shrink"] else "undersize")
		"full_circle": tests.append("full_turn")
		"random": tests.append("seeded_selection|roll_source|scatter")
		"one_second": tests.append("delay_60" if c.when=="after_delay" else "lived_second" if c.subject in BODY else "effect_second")
		"repeated":
			if c.action=="pass_on": tests.append("many_handoffs")
			elif c.action=="extend": tests.append("stacked_reach")
			else: tests.append("repeat|several_ticks|sites_3|sites_5|multiple_payments")
	return tests

static func _find(test: String, row: Array, witness: Dictionary) -> String:
	for variant in test.split("|"):
		if variant.begins_with("guard_"):
			# Testing the allowed side alone cannot prove an exclusion.
			if witness.get("gates",{}).get(str(row[0])+"."+variant.trim_prefix("guard_"),0)==3: return variant
		elif variant in row[2]: return variant
		elif "link_"+variant in row[2]: return "link_"+variant
	return ""

static func _order(row: Array, index: int, episode: Array, prior: Dictionary, key: String) -> bool:
	if row.size()<6: return false
	var time: int = row[5].get(key,-1)
	var cursor := index
	while cursor>=0:
		if prior.has(cursor):
			var earlier: int = prior[cursor]
			if earlier>=0 and (time>earlier or (time==earlier and cursor!=index and "child" in row[2] and "spawn_source" not in row[2])):
				return true
		cursor = episode[cursor][1]
	return false

static func _rejects(c: Dictionary,witness: Dictionary) -> Dictionary:
	var wrong := {}
	var tests: Array = c.get("observations",[])
	# In a direct request a single actor carries movement and effects.
	# A reversed impulse on that actor still contradicts its instruction.
	var impulse := tests.any(func(key):return key.trim_prefix("link_") in ["outward","inward","along_aim","owner_push","away_from_hero","object_push","scatter","dash","glide","recoil","evade","grapple"])
	for entry in witness.get("reversed",[]):
		if impulse or c.action in DIRECTIONAL or (c.subject=="player" and c.action=="move"):
			wrong[int(entry.get_slice(".",0))] = "reversed_direction"
	var axis: String = PATH.get(c.reference,"")
	var counter := ""
	if c.reference in ["between_hero_and_nearest","beyond_nearest"]:
		counter = "between_hero_and_nearest" if c.reference=="beyond_nearest" else "beyond_nearest"
	elif c.has("turn"):
		counter = "clockwise" if c.turn=="counterclockwise" else "counterclockwise"
	elif c.when in ["when_movement_starts","when_movement_stops"]:
		counter = "stop_walking_cast" if c.when=="when_movement_starts" else "start_walking_cast"
	elif c.when in ["when_hurt","when_my_weapon_hits"]:
		counter = "hurt_cast" if c.when=="when_my_weapon_hits" else "weapon_hit_cast"
	elif c.subject in ["foe","player"] and axis in OPPOSITE and (c.action in DIRECTIONAL or c.action in MOTION):
		counter = c.subject+"_"+OPPOSITE[axis]
	elif c.subject=="foe" and c.reference=="hero" and c.action in ["be_pushed","be_pulled"]:
		counter = "toward_hero" if c.action=="be_pushed" else "away_from_hero"
	var size := "lost_oversize" if c.extent=="bigger" else "lost_undersize" if c.extent=="smaller" else ""
	var same: bool = (c.when=="after_previous" and c.subject=="foe" and c.reference=="original_victim") or "same_recipient_later" in c.get("observations",[])
	var wrong_side := "front_contact" if "guard_behind" in tests else "rear_contact" if "guard_ahead" in tests else ""
	if same or counter!="" or wrong_side!="" or c.reference in CONTROLS or c.when=="after_full_turn" or size!="":
		for episode in witness.get("episodes",[]):
			for row in episode:
				if same and "foreign_followup" in row[2]: wrong[row[0]] = "foreign_followup"
				if size!="" and size in row[2] and c.action not in ["grow","shrink"]: wrong[row[0]] = "size_at_contact"
				if counter!="" and counter in row[2]: wrong[row[0]] = "opposite_trigger" if counter.ends_with("_cast") else "reversed_direction"
				if wrong_side!="" and wrong_side in row[2]: wrong[row[0]] = "recipient_on_wrong_side"
				if c.reference in CONTROLS and ("front_contact" if c.reference==CONTROLS[0] else "rear_contact") in row[2]:
					# A global direction prohibition must hold on every recipient.
					wrong[0] = "recipient_on_wrong_side"
				if c.when=="after_full_turn" and "paid" in row[2] and "orbit_arc" in row[2] and "lap_source" not in row[2]:
					wrong[row[0]] = "premature_contact"
	return wrong

# An interval and a random selection are different promises. Seeing
# the same branch several times cannot prove that two alternatives
# actually produce the requested kind of actor on that interval.
static func _variety(witness: Dictionary, needs: Array) -> Dictionary:
	var forms := {}
	for episode in witness.get("episodes",[]):
		for row in episode:
			if "seeded_selection" not in row[2] or not needs.all(func(k):return _find(k,row,witness)!=""): continue
			var form := ""
			var slot := ""
			for key in row[2]:
				if key.begins_with("form_"): form = key
				if key.begins_with("branch_"): slot = key
			if form=="" or slot=="": continue
			if not forms.has(form): forms[form] = {}
			forms[form][slot] = true
	return forms

static func _one(c: Dictionary, witness: Dictionary, previous: Dictionary, hits: Dictionary, part: int, linked := false) -> Dictionary:
	var verb: String = c.observations[0] if c.has("observations") else _action(c)
	if c.action in ["appearance_only","multicolor"]: return {"state":"visual","observed":[],"missing":["recognition"]}
	if verb=="" or c.action in UNSUPPORTED or c.when in UNSUPPORTED or c.extent in UNSUPPORTED:
		return {"state":"unavailable","observed":[],"missing":[c.when if c.when in UNSUPPORTED else c.extent if c.extent in UNSUPPORTED else c.action]}
	if part==0: return {"state":"unassigned","observed":[],"missing":["unassigned"]}
	var needs := _tests(c,verb)
	var require_variety: bool = c.when in PERIODS and c.extent=="random" and c.subject in BODY
	var alternatives := _variety(witness,needs) if require_variety else {}
	var best := {"state":"unseen","observed":[],"missing":needs if "present" in needs else ["present"]+needs}
	var wrong := _rejects(c,witness)
	var best_score := -100
	var episodes: Array = witness.get("episodes",[])
	for n in episodes.size():
		var episode: Array = episodes[n]
		for i in episode.size():
			var row: Array = episode[i]
			if part>0 and row[0]!=part: continue
			var missing := []
			var observed := []
			if c.get("parent_part",0)>0 and (row[1]<0 or episode[row[1]][0]!=c.parent_part): missing.append("previous_actor")
			var fact := _find(verb,row,witness)
			for test in needs:
				var got := _find(test,row,witness)
				if got=="": missing.append(test)
				elif got not in observed: observed.append(got)
			if require_variety:
				if alternatives.keys().any(func(k):return k in row[2] and alternatives[k].size()>=2): observed.append("distinct_periodic_branches")
				else: missing.append("distinct_periodic_branches")
			if c.when=="after_previous" and not _order(row,i,episode,previous.get(n,{}),fact): missing.append("later_in_same_lineage")
			if c.when=="after_landing" and linked and not previous.get(n,{}).has(row[1]): missing.append("previous_actor")
			if c.when in ["after_full_turn","after_handoffs"] and not c.has("observations"):
				var cause := "full_turn" if c.when=="after_full_turn" else "handoff"
				if linked and not previous.get(n,{}).has(row[1]): missing.append("previous_actor")
				if row[1]<0 or cause not in episode[row[1]][2]: missing.append("parent_"+cause)
				elif c.when=="after_handoffs" and "last_holder_hit" not in row[2]: missing.append("last_holder_hit")
			if wrong.has(0) or wrong.has(row[0]): missing.append(wrong.get(0,wrong.get(row[0])))
			if missing.is_empty():
				if not hits.has(n): hits[n] = {}
				hits[n][i] = row[5].get(fact,-1) if row.size()>=6 else -1
			var score: int = (100 if missing.is_empty() else 0)+(10 if fact!="" else 0)+observed.size()-missing.size()
			if score>best_score:
				best = {"state":"seen" if missing.is_empty() else "unseen","part":row[0],"observed":observed,"missing":missing}
				best_score = score
	return best

# An author needs a short concrete account of what actually moved, when
# and to whom. Do not stitch together unrelated casts or serialize the
# full balance trial, positions, unit IDs or the player's conversation.
const EFFECTS := ["damage","wet","shock","same_recipient_later","foreign_followup","stun","slow","fire_tick","venom_tick","owner_push","object_push","along_aim","inward","toward_hero",
	"fled_object","fled_hero","panic","lure","charm","ally_hit","transfigure","shrink","hold","carried_live","release","catch","hero_absorb","helper_absorb","heal","mend","sanctuary",
	"evade","dash","glide","steer","grapple","recoil","exchange","backtrack","retrieve","fetched","refill","divert","link_paid"]
const PHASES := ["travel","hit_turn","returned_launch","returned_hero","replaced_in_place","new_outline","inside_hit","outside_hit","smallest_hit","largest_hit","hit_streak","miss_reset","next_swing_reset","distance_gain","grow","trigger_foe","attach","handoff","many_handoffs","rebound",
	"orbit_arc","clockwise","counterclockwise","between_hero_and_nearest","beyond_nearest","weapon_hit_cast","hurt_cast","approached_orbit","full_turn","land","rise","reclaim","reflection","replacement","destroyed","emitted","remember",
	"visited","ring_expanded","placed_behind","placed_in_front","connected_pair","stride_3","stride_5","widen_running","narrow_running","fragmented"]

static func sample(witness: Dictionary) -> Array:
	var best := []
	var weight := -1
	for episode in witness.get("episodes",[]):
		var brief := {}
		var score := 0
		for row in episode:
			if row.size()<6 or row[0]>5 or brief.has(row[0]): continue
			var facts: Array = row[2]
			var actor := ""
			for fact in facts:
				if fact.begins_with("form_"): actor = fact.trim_prefix("form_")
			var moments := {}
			for key in EFFECTS+PHASES:
				if moments.size()==7: break
				if row[5].has(key):
					score += 4 if key in EFFECTS else 1
					moments[key] = row[5][key]
			var parent_id: int = episode[row[1]][0] if row[1]>=0 and row[1]<episode.size() else 0
			brief[row[0]] = {"part":row[0],"actor":actor,"from":parent_id,"born":row[5].get("present",0),"first_ticks":moments}
			score += 5
		if score>weight:
			weight = score
			best = brief.values()
	return best

static func category(c: Dictionary) -> String:
	# Match the existing host omission vocabulary.
	if c.action in ["appearance_only","multicolor"]: return "freehand"
	if c.reference in CONTROLS or c.reference in ["original_victim","nearest_foe","new_victim"]: return "victim_only"
	if c.when!="any" or c.extent=="permanent": return "delay"
	if c.action in MOTION: return "movement"
	return "effect"

# Compare concrete observations within each clause, including a clause
# that failed one of several checks. Do not trade a real observation for
# another way to satisfy a disjunction (e.g. size at birth vs later growth).
static func amendment(before: Dictionary, after: Dictionary, revised := [], change := {}) -> Dictionary:
	if before.items.size()!=after.items.size(): return {"code":"READING_CHANGED"}
	var gain := false
	for i in before.items.size():
		var prior: Dictionary = before.items[i]
		var next: Dictionary = after.items[i]
		if prior.state=="seen" and next.state!="seen":
			return {"code":"LOST_OBSERVATION","clause":i+1}
		for fact in prior.observed:
			if fact=="homing" and change.get("replaces")=="homing" and change.get("part")==i+1 and \
					"attached_after_hit" in next.observed and "nearest_hit" in next.observed and "nearest_frame" in next.observed:
				continue
			if fact not in next.observed and i+1 not in revised:
				return {"code":"LOST_OBSERVATION","clause":i+1,"property":fact}
		if next.state=="seen" and prior.state!="seen": gain = true
		for fact in next.observed:
			if fact!="present" and fact not in prior.observed: gain = true
	return {} if gain else {"code":"NO_GAIN"}

# A link edit is narrower than a new interpretation. The editor preserves
# roles, contacts, quantities and prohibitions. Demand positive evidence of
# BOTH revised actions in one actual emitter -> child pair, including the
# original per-actor conditions. Other observations still pass amendment().
static func linked(pair: Dictionary, measured: Dictionary, trial: Dictionary, witness: Dictionary) -> bool:
	for part in [pair.source,pair.child]:
		if part not in trial.verified_parts or measured.items[part-1].state!="seen": return false
	var parent: Array = pair.tests.essential[pair.source-1].observations
	var child: Array = pair.tests.essential[pair.child-1].observations
	for episode in witness.get("episodes",[]):
		for row in episode:
			if row[0]!=pair.child or row[1]<0 or row[1]>=episode.size(): continue
			var source: Array = episode[row[1]]
			if source[0]==pair.source and parent.all(func(k):return _find(k,source,witness)!="") and \
					child.all(func(k):return _find(k,row,witness)!=""):
				return true
	return false

static func regrouped(change: Dictionary, measured: Dictionary, trial: Dictionary, witness: Dictionary) -> bool:
	# Selection is the only mutable dimension. Every effect and its
	# dependencies still need evidence, with the right branch boundaries.
	if not trial.unverified.is_empty() or not measured.unconfirmed.is_empty(): return false
	var found := []
	for episode in witness.get("episodes",[]):
		var starts := []
		for row in episode:
			if row[0] in change.starts and row[1]<0 and row[0] not in starts: starts.append(row[0])
		if change.mode=="together":
			if starts.size()==change.starts.size(): return true
		elif starts.size()>1: return false
		elif starts.size()==1 and starts[0] not in found: found.append(starts[0])
	return change.mode!="together" and found.size()==change.starts.size()

static func added(addition: Dictionary, measured: Dictionary, trial: Dictionary) -> bool:
	if addition.part not in trial.verified_parts: return false
	var row: Dictionary = measured.items[addition.part-1]
	return row.state=="seen" and row.part==addition.part and addition.requires.all(func(k):return k in row.observed)

static func assess(wish: Dictionary,witness: Dictionary, assigned := []) -> Dictionary:
	if wish.is_empty(): return {}
	var previous := {}
	var result := {"items":[],"unconfirmed":[]}
	for c in wish.essential:
		var hits := {}
		var i: int = result.items.size()
		var requirement: Dictionary = c
		# Ordering an effect after a circuit or a transfer implies the
		# predecessor finished. Seeing it start is insufficient.
		if i>0 and c.when=="after_previous" and not c.has("observations"):
			var earlier: Dictionary = wish.essential[i-1]
			if earlier.action in ["land","rise"]: requirement = c.merged({"when":"after_landing"},true)
			elif earlier.action=="circle": requirement = c.merged({"when":"after_full_turn"},true)
			elif earlier.action=="pass_on": requirement = c.merged({"when":"after_handoffs"},true)
		var item := _one(requirement,witness,previous,hits,assigned[i] if i<assigned.size() else -1,requirement.when!=c.when)
		result.items.append(item)
		if item.state!="seen": result.unconfirmed.append(result.items.size())
		previous = hits
	return result
