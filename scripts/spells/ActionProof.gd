extends RefCounted
## Match observed episodes against the request, before presentation. Never
## infer intent from the player's words, art, palette, name or total damage.
## Each proof follows one actual lineage. Two siblings cannot lend their
## receipts to each other. Different conditions can have separate witnesses.
const Plan := preload("res://scripts/spells/ActionPlan.gd")
const SOURCES := {"replace_after_pause":"expire","replace_on_touch":"contact","split_on_touch":"contact","also_on_cast":"cast","when_parent_appears":"spawn","first_touch":"contact","each_paid_hit":"hit",
	"chance_per_hit":"hit","second_hit":"hit","third_hit":"hit","last_hit":"hit","on_kill":"death","raise_kill_as_ally":"death",
	"nearby_death":"arena_death","when_enemy_closes":"alarm","when_three_close":"surrounded","nearby_spawn":"arena_birth","after_half_second":"timer","three_times_along_path":"timer",
	"five_times_along_path":"timer","on_timeout":"expire","on_destroyed":"destroyed","on_return":"return","on_release":"release","two_parts_meet":"meet","on_miss":"miss",
	"on_landing":"land","on_arriving":"visited","on_pickup":"reclaim","after_full_turn":"lap","after_full_turn_at_body":"lap","on_wall":"wall","on_enemy_slam":"slam","on_blocked_dash":"blocked"}
const PATH_PROOF := {"fly":["forward"],"place_ahead":["world_frame","ahead"],"seek":["homing","travel"],"seek_and_return":["homing","turn","return"],
	"boomerang":["turn","return"],"fly_pause_return":["still_phase","return"],"arc_to_target":["lob","land"],
	"drop_from_above":["fall","land"],"rise_from_below":["rise","land"],"arena_center":["world_frame","stationary","midpoint"],"place_at_target":["world_frame","placed","stationary"],"bounce_between_foes":["rebound","distinct"],
	"pass_between_foes":["attach","handoff"],"bounce_off_walls":["reflection"],"spiral_out":["spiral"],
	"figure_eight":["left_lobe","right_lobe","cross_center"],"ellipse":["long_axis","short_axis"],"orbit_hero":["hero_frame","orbit_arc"],"orbit_parent":["parent_frame","orbit_arc"],"orbit_foe":["foe_frame","orbit_arc"],"fly_into_orbit":["foe_frame","approached_orbit","orbit_arc"],
	"ride_parent":["parent_frame","follow_motion"],"wear_on_hero":["hero_frame","follow_motion"],
	"widen_when_running":["widen_running"],"tighten_when_running":["narrow_running"],"follow_behind":["follow_motion"],
	"fetch_nearby_loot":["fetched"],"visit_defeat_sites":["remember","visited"],"stick_to_foe":["foe_frame"],"leave_until_recovered":["world_frame","reclaim"],"stay_here":["world_frame"]}
const TRAIT_PROOF := {"inside_circle":"inside_hit","outside_circle":"outside_hit","turn_on_hit":"hit_turn","return_to_launch":"returned_launch","cross_only":"link_crossed","pierce":"pierce","repeat_on_contact":"repeat","destructible":"wound","grow_as_it_flies":"distance_gain",
	"grow_after_hit":"grow_on_hit","grow_when_blocking":"grow_on_absorb","grow_after_collecting":"grow_on_retrieve",
	"extend_until_miss":"hit_streak","gain_speed_on_wall":"wall_gain","parallel_row":"row","single_file":"column",
	"clockwise":"clockwise","counterclockwise":"counterclockwise",
	"three_contacts":"targets_three","delay_briefly":"delay_18","delay_one_second":"delay_60","delay_half_second":"delay_30"}
const GAPS := {"appearance_only":"shape","custom_audio":"effect","terrain":"effect","world_time":"timing","new_controls":"timing",
	"persistent_inventory":"history","unlimited_duration":"timing","outside_actor":"target","unsupported_condition":"timing",
	"unsupported_action":"effect","reduced_count":"scale","approximate_motion":"motion","slower_recharge":"timing"}

static func _required(contract: Dictionary, a: Dictionary, i: int) -> Array:
	var required := ["form_"+a.actor]
	var when: String = "also_on_cast" if i==0 else contract.then[i-1].when
	if when=="on_block":
		var emitter: Dictionary = Plan.steps(contract)[Plan.parent(contract,i)]
		required.append("absorb_source" if emitter.hero in Plan.BARRIERS else "phase_source")
	else: required.append(SOURCES[when]+"_source")
	if when=="on_landing" and a.motion=="stay_here" and a.copies==1 and "in_front" not in a.traits:
		required.append_array(["at_landing_site","stationary"])
	if when=="after_full_turn": required.append("lap_at_center")
	if when=="after_full_turn_at_body": required.append("lap_at_body")
	if when in Plan.REPLACE: required.append_array(["after_parent","replaced_in_place","new_outline"])
	if when=="split_on_touch": required.append("fragmented")
	if when=="raise_kill_as_ally": required.append("ally")
	if when=="second_hit": required.append("hit_2")
	if when=="third_hit": required.append("hit_3")
	if when=="three_times_along_path": required.append("sites_3")
	if when=="five_times_along_path": required.append("sites_5")
	if a.copies>1: required.append("copies_"+str(a.copies))
	if a.actor=="closing_pair": required.append("close")
	if a.actor=="retrace": required.append("playback")
	if a.actor=="trail": required.append("strip_motion")
	if a.actor=="expanding_ring": required.append("ring_expanded")
	if a.actor=="surrounding_ring": required.append("holds_radius")
	required.append_array(PATH_PROOF.get(a.motion,[]))
	var start := required.size()
	for name in a.foes:
		match name:
			"soak": required.append("wet")
			"shock": required.append("shock")
			"poison": required.append("venom_tick")
			"ignite": required.append("fire_tick")
			"steal_life_on_return": required.append_array(["damage","return","heal"])
			"carry_enemy": required.append("hold")
			"fear_this_object": required.append_array(["fear","fled_object"])
			"catch_shots": required.append("catch")
			"knock_away": required.append("outward")
			"push_along_aim": required.append("along_aim")
			"fling_randomly": required.append("scatter")
			"push_away_from_me": required.append("away_from_hero")
			"pull_here": required.append("inward")
			"fight_for_me": required.append_array(["charm","ally_hit"])
			_: required.append(Plan.CONTACTS[name])
	if a.actor=="linked_pair":
		for k in range(start,required.size()): required[k] = "link_"+required[k]
		required.append_array(["connected_pair","link_paid"])
	if a.hero!="nothing":
		var u: String = Plan.HERO[a.hero]
		if u=="guard_helper": required.append_array(["helper_absorb",a.hero])
		elif u=="refill_barrier": required.append_array(["retrieve","refill","hero_absorb"])
		else: required.append({"veil":"divert","restore":"heal","barrier":"hero_absorb"}.get(u,u))
	match a.toward:
		"closing_enemy","only_struck_enemy":
			required.append("has_subject")
			if not a.foes.is_empty():
				required.append("same_foe")
				if a.motion in ["seek","seek_and_return"]: required.append("pursue")
		"different_enemy": required.append("another_foe")
		"between_hero_and_nearest","beyond_nearest": required.append(a.toward)
		"two_enemies_together":
			if "pull_here" in a.foes: required.append("converge")
			else: required.append("distinct")
		"largest_in_size": required.append("largest_hit")
		"smallest_in_size": required.append("smallest_hit")
		"most_hp": required.append("ranked_hit")
		"up","down","right","left": required.append(a.toward)
		"movement","facing","against_movement","away_from_enemy": required.append(a.toward)
		"along_parent": required.append("parent_direction")
		"cursor":
			if a.motion not in ["arc_to_target","drop_from_above","rise_from_below","place_at_target"]: required.append("cursor")
	if a.motion in ["seek_and_return","boomerang","fly_pause_return"] and "return_to_launch" not in a.traits:
		required.append("returned_hero")
	for key in a.traits:
		if key=="grow_when_blocking" and a.hero not in ["protect","repair_shield_with_loot"]:
			required.append("grow_on_catch")
			continue
		if TRAIT_PROOF.has(key): required.append(TRAIT_PROOF[key])
		# An earned speed increase belongs to a subsequent return cast.
		if key=="faster_after_return": required.append_array(["return","accelerate"])
		if key in ["faster_on_hero_damage","slower_on_hero_damage"]: required.append(key)
	return required

static func _issues(missing: Array, part: int, name: String) -> void:
	var item := [part,name]
	if item not in missing: missing.append(item)

static func assess(contract: Dictionary, witness: Dictionary) -> Dictionary:
	if contract.is_empty(): return {}
	var all := Plan.steps(contract)
	var missing := []
	var needs := []
	var closest := []
	var tested := []
	var reverse: Array = witness.get("reversed",[])
	var together := []
	var coeffects := {}
	for i in all.size():
		var a: Dictionary = all[i]
		var req := _required(contract,a,i)
		needs.append(req)
		closest.append(["spawned"]+req)
		var cast_part: bool = i==0 or contract.then[i-1].when=="also_on_cast"
		if cast_part and a.only_when=="always" and contract.cast_parts=="together": together.append(i+1)
		if not cast_part and a.only_when=="always":
			var cause: String = contract.then[i-1].when
			# Stochastic rolls are independent. Timers belonging to separate
			# authored rules each have their own clock.
			if cause not in ["chance_per_hit","after_half_second","three_times_along_path","five_times_along_path"]:
				var key := str(Plan.parent(contract,i))+"."+cause
				if not coeffects.has(key): coeffects[key] = []
				coeffects[key].append(i+1)
		if a.only_when!="always":
			var covered: int = witness.get("gates",{}).get(str(i+1)+"."+a.only_when,0)
			if covered!=3: _issues(missing,i+1,"condition_on_and_off")
		for note in reverse:
			if note.begins_with(str(i+1)+"."): _issues(missing,i+1,"direction_reversed")
	var simultaneous := together.size()<2
	var paired := {}
	for episode in witness.get("episodes",[]):
		var eligible := []
		var matched := []
		var by_occurrence := {}
		for row in episode:
			var id: int = row[0]
			var i := id-1
			if i<0 or i>=all.size():
				eligible.append(false)
				continue
			var absent: Array = needs[i].filter(func(k):return k not in row[2])
			if i>0 and contract.then[i-1].when!="also_on_cast":
				var p: int = row[1]
				if p<0 or p>=eligible.size() or not eligible[p] or episode[p][0]!=Plan.parent(contract,i)+1:
					absent.append("same_lineage")
				if contract.then[i-1].when=="two_parts_meet":
					var peer: int = row[3] if row.size()>3 else -1
					var expected := i if Plan.parent(contract,i)==0 else 1
					if peer<0 or peer>=eligible.size() or not eligible[peer] or episode[peer][0]!=expected:
						absent.append("missing_partner")
			eligible.append(absent.is_empty())
			if absent.size()<closest[i].size() or "spawned" in closest[i]: closest[i] = absent
			if absent.is_empty() and id not in matched: matched.append(id)
			if absent.is_empty() and row.size()>4:
				var event: int = row[4]
				if not by_occurrence.has(event): by_occurrence[event] = []
				by_occurrence[event].append(id)
		if not simultaneous and together.all(func(id):return id in matched): simultaneous = true
		for key in coeffects:
			if coeffects[key].size()<2 or paired.has(key): continue
			for group in by_occurrence.values():
				if coeffects[key].all(func(id):return id in group):
					paired[key] = true
					break
	for i in all.size():
		if closest[i].is_empty(): tested.append(i+1)
		for feature in closest[i]: _issues(missing,i+1,feature)
	if not simultaneous: _issues(missing,1,"same_cast")
	for key in coeffects:
		if coeffects[key].size()>1 and not paired.has(key): _issues(missing,coeffects[key][0],"same_event")
	for item in missing: tested.erase(item[0])
	return {"verified_parts":tested,"unverified":missing,"limitations":contract.cannot_do.duplicate()}

static func advice(issues: Array) -> String:
	var messages := []
	for item in issues:
		var hint := ""
		match item[1]:
			"spawned","same_lineage": hint = "The cause and consequence must occur on one chain. Check the parent, lifetime and trigger."
			"same_cast": hint = "These actions did not pay together in a single cast."
			"same_event": hint = "Separate occurrences triggered these reactions. Neither caused all their payoffs together."
			"direction_reversed","outward","inward": hint = "Check the center of force. Put an area on the hero to push away from the player."
			"follow_motion","orbit_arc","return","pursue","travel","burn","repeat","reclaim": hint = "Allow more time to complete the motion or effect."
			"condition_on_and_off": hint = "The condition was not tested in both states."
			_: hint = "Try a longer or wider profile if it can help this action."
		if hint not in messages: messages.append(hint)
		if messages.size()>=2: break
	return " ".join(messages)
