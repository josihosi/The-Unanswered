extends RefCounted
## Bind a physical relationship only to the part named by the author.
## Uses the closed interpretation, never prayer words or a hidden library.
## No branch invents an actor, damage, trigger subject or achievement.
## A change is a proposed edit. It must be priced and accepted separately.
const Actions := preload("res://scripts/spells/ActionPlan.gd")
const C := preload("res://scripts/spells/SpellContract.gd")
const SOURCE := ["first_touch","each_paid_hit","last_hit","second_hit","third_hit","on_release","after_full_turn","on_enemy_slam","when_enemy_closes","when_three_close"]
const PERIODS := ["every_second_cast","every_third_cast","every_fourth_cast"]
const ORBITS := ["orbit_hero","orbit_foe","fly_into_orbit","orbit_parent","tighten_when_running","widen_when_running"]
const DIRECTIONS := {"up":"up","left":"left","right":"right","down":"down","along_motion":"movement","against_motion":"against_movement","aim_point":"cursor"}
const SWITCH := {"on_wall":"on_wall","on_expiry":"on_timeout","on_return":"on_return","after_landing":"on_landing","on_release":"on_release",
	"on_collect":"on_pickup","after_full_turn":"after_full_turn","after_handoffs":"last_hit","when_destroyed":"on_destroyed"}
const TIMES := {"automatic":"auto","on_command":"invoke","when_hurt":"hurt","when_my_weapon_hits":"weapon_hit","when_movement_starts":"start_walking","when_movement_stops":"stop_walking"}
const COUNTS := {"one":1,"two":2,"three":3}
const MOVERS := ["projectile","familiar","area"]
const SHAREABLE := ["protect","heal","heal_inside","heal_helper","repair_shield_with_loot"]
const RELAY := ["pass_between_foes","bounce_between_foes","seek","fly","natural"]
var edits := []
var parts := []
var facts := []
var assignment := []
var sketch := {}
var forbidden := []

static func indices(count: int) -> Dictionary:
	return C._list(C._integer(0,4),count,count)

func _assign(i: int, item: Dictionary, key: String, value: Variant) -> void:
	if item.get(key)==value: return
	edits.append({"part":i+1,"property":key,"from":item.get(key),"to":value})
	item[key] = value

func _foe(i: int,old: String,new_value: String) -> void:
	var effects: Array = parts[i].foes.duplicate()
	if old not in effects or new_value in effects: return
	effects[effects.find(old)] = new_value
	_assign(i,parts[i],"foes",effects)

func _trait(i: int, modifier: String, remove := []) -> void:
	var list: Array = parts[i].traits.filter(func(k):return k not in remove)
	if modifier!="" and modifier not in list: list.append(modifier)
	if list.size()<=3: _assign(i,parts[i],"traits",list)

# The interpretation and the sketch describe the same events. When the
# author binds an event to a part, lower the event to its physical operation.
# A binding to zero leaves it unavailable. Keep independent effects, never
# turn a cosmetic request into damage and never read a player's words here.
const IMPULSES := ["push_away_from_me","push_along_aim","knock_away","fling_randomly","pull_here"]
const BEHAVIOURS := ["fear_this_object","scare_away","chase_this_actor","panic","fight_for_me"]
const RAMPS := ["grow_as_it_flies","grow_after_hit","grow_when_blocking","grow_after_collecting","extend_until_miss"]
const AXIAL := ["fly","seek","natural","place_at_target","stay_here","wear_on_hero","follow_behind"]

func _requires(i: int, source: String, effect: String) -> bool:
	for n in facts.size():
		if assignment[n]==i+1 and facts[n].subject==source and facts[n].action==effect: return true
	return false

func _apply_foe(i: int, effect: String, replace: Array) -> void:
	var a: Dictionary = parts[i]
	var selected: Array = a.foes.filter(func(v):return v not in replace or v==effect)
	if effect not in selected: selected.push_front(effect)
	if selected.size()>2: return
	_assign(i,a,"foes",selected)

func _medium(i: int, via: String) -> void:
	var a: Dictionary = parts[i]
	match via:
		"flying_shot":
			_assign(i,a,"actor","projectile")
			if a.motion in ["stay_here","wear_on_hero","place_ahead","leave_until_recovered"]: _assign(i,a,"motion","natural")
		"melee_weapon":
			if a.actor not in ["sweep","thrust","closing_pair"]:
				_assign(i,a,"actor","thrust" if _requires(i,"creation","extend") else "sweep")
			_assign(i,a,"motion","natural")
		"helper","mobile_helper":
			if "companion" in forbidden: return
			_assign(i,a,"actor","familiar")
			if via=="mobile_helper" and a.motion in ["stay_here","wear_on_hero","place_ahead","leave_until_recovered"]:
				_assign(i,a,"motion","follow_behind")
		"planted_object","ground_field":
			if via=="ground_field" or a.actor not in ["area","familiar","linked_pair"]: _assign(i,a,"actor","area")
			if a.actor!="linked_pair" and a.motion not in ["leave_until_recovered","place_ahead","place_at_target","arena_center","drop_from_above","arc_to_target","rise_from_below"]:
				_assign(i,a,"motion","stay_here")
		"moving_area":
			if a.actor not in ["expanding_ring","surrounding_ring","trail"]: _assign(i,a,"actor","area")
			if a.motion in ["natural","stay_here"]: _assign(i,a,"motion","wear_on_hero")
		"attached_to_hero":
			if a.actor in MOVERS and a.motion in AXIAL: _assign(i,a,"motion","wear_on_hero")
		"trailing_path":
			_assign(i,a,"actor","trail")
			if a.motion in ["natural","stay_here"]: _assign(i,a,"motion","follow_behind")

func _lower_event(i: int, c: Dictionary) -> void:
	var a: Dictionary = parts[i]
	_medium(i,c.get("via","any"))
	if c.action=="multicolor":
		_assign(i,sketch.figure,"palette","prism")
	if c.action=="shatter" and i>0:
		_assign(i,a,"actor","projectile")
		_assign(i,a,"copies",2 if c.extent=="two" else 3)
		_assign(i,a,"motion","fly")
		_assign(i,a,"toward","all_sides")
		_trait(i,"",["pierce","parallel_row","single_file","destructible","in_front"])
	# The recipient's movement being stopped is not a statement about
	# topology. Only an explicit line or wall needs a pair of anchors.
	if c.action in ["bridge","wall"] or c.get("via")=="connecting_line":
		_assign(i,a,"actor","linked_pair")
		_assign(i,a,"copies",2)
		_assign(i,a,"motion","natural")
		_assign(i,a,"hero","nothing")
		_trait(i,"",["parallel_row","single_file","pierce","repeat_on_contact","destructible"])
		if c.action in ["wall","blocked"]:
			_apply_foe(i,"push_away_from_me",IMPULSES+BEHAVIOURS)
			if a.foes==["push_away_from_me"]: _apply_foe(i,"stun",[])
		if c.reference=="placed_in_front" or c.action=="wall":
			_assign(i,a,"toward","facing")
			_trait(i,"in_front")
		if a.foes.is_empty(): _assign(i,a,"foes",["slow"])
	if c.action=="collect" and c.subject in ["creation","player"] and c.get("via")=="mobile_helper" and a.actor=="familiar":
		_assign(i,a,"hero","collect_loot")
		_assign(i,a,"motion","fetch_nearby_loot")
		_assign(i,a,"toward","natural")
	if (c.subject=="foe" and c.action=="captured" or c.subject in ["creation","offspring"] and c.action=="carry") and "companion" not in forbidden:
		_assign(i,a,"actor","familiar")
		_assign(i,a,"foes",["carry_enemy"])
		_assign(i,a,"copies",1)
		_trait(i,"",["pierce","repeat_on_contact","single_file","parallel_row"])
		# Trapping in one place cannot transport the captive. Preserve
		# authored paths and any explicit stationary restriction.
		if a.motion in ["stay_here","wear_on_hero","natural"] and not _requires(i,"creation","stay") and c.get("via")!="planted_object":
			_assign(i,a,"motion","orbit_hero")
			_assign(i,a,"toward","all_sides")
	if c.subject=="foe":
		match c.action:
			"be_pushed":
				var axis := "push_away_from_me"
				if c.reference=="created_object": axis = "knock_away"
				if c.reference in DIRECTIONS:
					axis = "push_along_aim"
					_assign(i,a,"toward",DIRECTIONS[c.reference])
				if c.extent=="random" and "random" not in forbidden: axis = "fling_randomly"
				_apply_foe(i,axis,IMPULSES+([] if _requires(i,"foe","flee") else BEHAVIOURS))
			"flee":
				var source := "fear_this_object" if c.reference=="created_object" else "scare_away"
				_apply_foe(i,source,BEHAVIOURS+([] if _requires(i,"foe","be_pushed") else IMPULSES))
			"pursue":
				if c.reference in ["created_object","any"]:
					if a.actor not in ["familiar","area"]: _assign(i,a,"actor","area")
					if a.motion=="natural": _assign(i,a,"motion","stay_here")
					_apply_foe(i,"chase_this_actor",BEHAVIOURS+IMPULSES)
					if a.foes==["chase_this_actor"]: _trait(i,"",["pierce","repeat_on_contact"])
			"stop","blocked":
				if c.get("via")!="connecting_line" and a.actor!="linked_pair":
					_apply_foe(i,"stun",["slow","shrink","transform"]+BEHAVIOURS)
					if c.extent in ["two","three","several"] and a.actor=="projectile" and a.motion in ["natural","fly","seek"] and "repeat_on_contact" not in a.traits:
						_trait(i,"pierce")
			"soak": _apply_foe(i,"soak",["slow"])
			"shock":
				if "damage" not in forbidden: _apply_foe(i,"shock",["hurt"])
			"poison","burn":
				if "damage" not in forbidden:
					_apply_foe(i,"poison" if c.action=="poison" else "ignite",["poison","ignite"]+([] if _requires(i,"foe","take_damage") else ["hurt"]))
	elif c.subject=="player":
		if c.action=="evade" and "movement" not in forbidden:
			_assign(i,a,"hero","move_to_safety")
		if c.action=="heal" and c.when=="inside" and "heal" not in forbidden:
			_assign(i,a,"actor","area")
			_assign(i,a,"hero","heal_inside")
		if c.action=="guard" and a.actor in ["area","familiar"] and a.hero=="nothing" and "catch_shots" not in a.foes:
			_assign(i,a,"hero","protect")
	elif c.subject in ["creation","offspring"]:
		if c.action=="collect" and not a.hero in ["collect_loot","repair_shield_with_loot"]:
			_assign(i,a,"hero","collect_loot")
		if c.action in ["swing","thrust","extend"] or c.when=="hit_streak_until_miss":
			if a.actor not in ["sweep","thrust"] or c.action in ["swing","thrust"]:
				_assign(i,a,"actor","sweep" if c.action=="swing" else "thrust")
			_assign(i,a,"motion","natural")
			_trait(i,"",["pierce","repeat_on_contact","single_file","parallel_row"])
			if c.action=="extend" or c.when=="hit_streak_until_miss":
				_assign(i,a,"copies",1)
				_trait(i,"extend_until_miss" if c.when=="hit_streak_until_miss" else "grow_after_hit",RAMPS)
		if c.action=="pursue" and c.reference=="nearest_foe" and a.actor in MOVERS and a.motion in AXIAL:
			_assign(i,a,"motion","seek")
			_assign(i,a,"toward","nearest")
		if c.action=="follow" and c.reference=="hero" and a.actor=="familiar" and a.motion in AXIAL:
			_assign(i,a,"motion","follow_behind")
			_assign(i,a,"toward","all_sides")
		if c.action=="visit" and a.actor in MOVERS:
			_assign(i,a,"motion","visit_defeat_sites")
			_assign(i,a,"toward","natural")
		if c.action=="wave":
			_assign(i,a,"actor","expanding_ring")
			if a.motion in AXIAL or (Actions.Choices.STEPS.has(c.when) and a.motion in ORBITS and not _requires(i,c.subject,"circle")):
				_assign(i,a,"motion","stay_here")
				_assign(i,a,"toward","all_sides")
		if c.action in ["land","rise"]:
			if a.actor not in MOVERS: _assign(i,a,"actor","projectile")
			if c.action=="rise": _assign(i,a,"motion","rise_from_below")
			elif a.motion not in ["arc_to_target","drop_from_above"]: _assign(i,a,"motion","arc_to_target")
			if a.toward not in ["cursor","nearest","largest_in_size","smallest_in_size","most_hp"]: _assign(i,a,"toward","nearest")
			_trait(i,"",["in_front","pierce"])
		if c.action=="vulnerable" and "companion" not in forbidden:
			_assign(i,a,"actor","familiar")
			_trait(i,"destructible")
		if c.action in ["appear","stay","pursue"] and c.reference in ["placed_in_front","placed_behind"] and a.actor in MOVERS and a.motion in AXIAL:
			if c.reference=="placed_in_front":
				_assign(i,a,"motion","place_ahead")
				_assign(i,a,"toward","facing")
			else:
				_assign(i,a,"motion","stay_here")
				_assign(i,a,"toward","against_movement")
				_trait(i,"in_front")
		if c.action not in ["grow","shrink","extend"] and c.extent in ["bigger","smaller"] and not _requires(i,c.subject,"grow"):
			_trait(i,"",["grow_as_it_flies","grow_after_hit"])

func _pose(i: int, c: Dictionary) -> void:
	_lower_event(i,c)
	var a: Dictionary = parts[i]
	var mobile: bool = a.actor in MOVERS
	if c.action=="flee" and c.subject=="foe":
		if c.reference=="created_object": _foe(i,"scare_away","fear_this_object")
		if c.reference=="hero": _foe(i,"fear_this_object","scare_away")
	if c.subject=="foe" and c.action=="be_pushed":
		if c.reference=="hero": _foe(i,"knock_away","push_away_from_me")
		if c.reference=="created_object": _foe(i,"push_away_from_me","knock_away")
	if c.reference in ["between_hero_and_nearest","beyond_nearest"] and (mobile or a.actor=="linked_pair"):
		_assign(i,a,"motion","natural" if a.actor=="linked_pair" else "stay_here")
		_assign(i,a,"toward",c.reference)
		_assign(i,a,"copies",2 if a.actor=="linked_pair" else 1)
		_trait(i,"",["in_front","parallel_row","single_file"])
	if c.reference=="arena_middle" and mobile and a.motion in ["stay_here","natural","wear_on_hero","place_at_target","place_ahead"] and a.copies==1:
		_assign(i,a,"motion","arena_center")
		_assign(i,a,"toward","all_sides")
		_trait(i,"",["in_front"])
	if c.reference in DIRECTIONS and c.subject in ["creation","offspring"] and c.action in ["fly","move","appear"] and a.motion in ["natural","fly","place_ahead","bounce_off_walls"]:
		_assign(i,a,"toward",DIRECTIONS[c.reference])
	if c.when=="inside" and c.action=="heal" and a.actor=="area" and a.hero=="heal" and a.motion not in ["arc_to_target","drop_from_above","rise_from_below"]:
		_assign(i,a,"hero","heal_inside")
	if c.subject in ["creation","offspring"]:
		if c.extent in COUNTS and c.action not in ["pass_on","collect","visit"] and mobile and a.motion not in ["arena_center","place_at_target"] and a.toward not in ["between_hero_and_nearest","beyond_nearest"]:
			_assign(i,a,"copies",COUNTS[c.extent])
		if c.extent in ["bigger","smaller"] and c.action not in ["grow","shrink"]:
			_trait(i,"larger" if c.extent=="bigger" else "smaller",["larger","smaller"])
		if c.action=="circle" and mobile and a.motion in ORBITS+["natural","seek","follow_behind","fly"]:
			if c.has("turn"): _trait(i,c.turn,["clockwise","counterclockwise"])
			if c.reference=="nearest_foe":
				var approach: bool = i==0 and a.copies==1 and (c.get("via")=="flying_shot" or _requires(i,"creation","fly") or a.motion=="fly_into_orbit")
				_assign(i,a,"motion","fly_into_orbit" if approach else "orbit_foe")
				_assign(i,a,"toward","nearest")
			elif c.reference=="parent" and i>0:
				_assign(i,a,"motion","orbit_parent")
			elif c.reference=="hero" and a.motion not in ["tighten_when_running","widen_when_running"]:
				_assign(i,a,"motion","orbit_hero")
		if c.action=="pass_on" and a.actor in ["projectile","familiar"] and a.motion in RELAY and not a.foes.is_empty():
			_assign(i,a,"motion","pass_between_foes")
			if c.extent in ["three","repeated"]: _trait(i,"three_contacts")
			_assign(i,a,"toward","nearest")
			_trait(i,"",["repeat_on_contact","pierce"])
		if c.action in ["grow","shrink"] and c.when in ["while_running","while_still"] and a.motion in ["orbit_hero","widen_when_running","tighten_when_running"]:
			var wider: bool = (c.action=="grow")==(c.when=="while_running")
			_assign(i,a,"motion","widen_when_running" if wider else "tighten_when_running")
			if a.only_when in ["still","moving"]: _assign(i,a,"only_when","always")
		if c.when=="hit_streak_until_miss" and a.actor in ["sweep","thrust"] and not a.foes.is_empty():
			_trait(i,"extend_until_miss",["grow_after_hit"])
		if c.action=="grow" and c.when=="on_block" and a.actor=="area" and a.hero in ["protect","repair_shield_with_loot"]:
			_trait(i,"grow_when_blocking",["grow_after_hit"])
		if c.action=="grow" and c.when=="in_flight" and a.actor in ["projectile","familiar"] and a.motion in RELAY:
			_trait(i,"grow_as_it_flies",["grow_after_hit"])
	if Actions.Choices.STEPS.has(c.when):
		var j := i
		while j>0 and sketch.then[j-1].when!="also_on_cast": j = Actions.parent(sketch,j)
		var origin: Dictionary = parts[j]
		if origin.only_when in ["always","moving","still"]+PERIODS or Actions.Choices.STEPS.has(origin.only_when):
			_assign(j,origin,"only_when",c.when)
			if i!=j and Actions.Choices.STEPS.has(a.only_when): _assign(i,a,"only_when","always")
			if "automatic" not in forbidden: _assign(0,sketch,"trigger","auto")
	if c.when in PERIODS and i>0 and sketch.then[i-1].when!="also_on_cast" and a.only_when=="always":
		_assign(i,a,"only_when",c.when)
	# Prefer a nearby live threat when no danger signal was chosen.
	# An authored injury or low-health threshold is a different choice.
	# Never tighten it silently or add a second guard to an alarm.
	if c.when=="in_danger" and a.only_when=="always" and sketch.trigger!="hurt":
		if i==0 or sketch.then[i-1].when not in ["when_enemy_closes","when_three_close"]:
			_assign(i,a,"only_when","foe_near")
	if a.hero in SHAREABLE and a.copies>=3: _trait(i,"divide_power")

func _edge(i: int, n: int, c: Dictionary) -> void:
	if i<=0: return
	var incoming: Dictionary = sketch.then[i-1]
	var p := Actions.parent(sketch,i)
	var parent: Dictionary = parts[p]
	var a: Dictionary = parts[i]
	var trigger: String = c.when
	if trigger=="after_previous" and n>0 and assignment[n-1]==p+1:
		var previous: Dictionary = facts[n-1]
		if previous.action=="visit": trigger = "after_arrival"
		if previous.action in ["land","rise"]: trigger = "after_landing"
		if previous.action=="circle": trigger = "after_full_turn"
		if previous.action=="pass_on": trigger = "after_handoffs"
	if c.action=="shatter" and trigger in ["any","after_previous","on_expiry"] and incoming.when in ["when_parent_appears","after_half_second","also_on_cast"]:
		_assign(i,incoming,"when","on_timeout")
		if parent.actor in MOVERS and parent.motion in ["fly","seek","fly_pause_return"] and parent.foes.is_empty() and not _requires(p,"creation","fly"):
			_assign(p,parent,"motion","stay_here")
	# If the action is tied to a step the walking root is already the
	# clock. A superfluous alarm would swallow every step out of combat.
	if Actions.Choices.STEPS.has(trigger) and incoming.when in ["when_enemy_closes","when_three_close"]:
		if not facts.any(func(term):return term.when=="in_danger"):
			_assign(i,incoming,"when","when_parent_appears")
	if trigger=="after_arrival" and parent.motion=="visit_defeat_sites":
		_assign(i,incoming,"when","on_arriving")
	elif trigger=="if_survives" and "companion" not in forbidden:
		_assign(p,parent,"actor","familiar")
		_trait(p,"destructible")
		_assign(i,incoming,"when","on_timeout")
		if a.motion in ["ride_parent","orbit_parent"]: _assign(i,a,"motion","natural")
		if c.action=="change_form" and c.subject in ["creation","offspring"] and a.actor=="familiar" and c.get("via")=="mobile_helper" and parent.motion==a.motion:
			# A new life cannot just replay the same locomotion. Visible
			# shape change is checked separately after drawing.
			_assign(i,a,"motion","follow_behind" if parent.motion=="orbit_hero" else "orbit_hero")
	elif trigger=="after_landing" and parent.motion in ["arc_to_target","drop_from_above","rise_from_below"]:
		_assign(i,incoming,"when","on_landing")
	elif trigger=="after_full_turn" and parent.motion in ORBITS:
		_assign(i,incoming,"when","after_full_turn")
		# Delay a duplicated contact on the satellite until its payload.
		# Keep any separately requested action on the orbiting object.
		var explicit_hit := false
		for index in assignment.size():
			if assignment[index]==p+1 and facts[index].subject=="foe": explicit_hit = true
		if not explicit_hit and not parent.foes.is_empty() and parent.foes.all(func(k):return k in a.foes):
			_assign(p,parent,"foes",[])
			_trait(p,"",["repeat_on_contact","pierce"])
	elif trigger=="after_handoffs" and parent.motion=="pass_between_foes":
		_assign(i,incoming,"when","last_hit")
		if a.actor=="area" and a.motion in ["natural","place_at_target","stay_here","stick_to_foe"]:
			_assign(i,a,"motion","stay_here")
			_assign(i,a,"toward","only_struck_enemy")
	elif trigger in SWITCH and trigger not in ["after_full_turn","after_handoffs"] and incoming.when in ["when_parent_appears","on_timeout","after_half_second","first_touch"]:
		var supports := {"on_expiry":true,"when_destroyed":parent.actor=="familiar","on_return":parent.motion in ["fly_pause_return","boomerang","seek_and_return"],
			"on_release":"carry_enemy" in parent.foes,"on_collect":parent.motion=="leave_until_recovered","after_landing":parent.motion in ["arc_to_target","drop_from_above","rise_from_below"],
			"on_wall":parent.motion in ["fly","bounce_off_walls"]}
		if supports.get(trigger,false): _assign(i,incoming,"when",SWITCH[trigger])
	if c.subject=="foe" and c.when=="after_previous" and c.reference in ["original_victim","new_victim"] and n>0 and assignment[n-1]==p+1 and facts[n-1].subject=="foe" and not parent.foes.is_empty():
		if incoming.when in ["first_touch","when_parent_appears","after_half_second"]: _assign(i,incoming,"when","each_paid_hit")
		if incoming.when=="each_paid_hit" and not a.traits.any(func(k):return k.begins_with("delay_")):
			_trait(i,"delay_briefly")
	if c.reference in ["original_victim","new_victim"] and incoming.when in SOURCE:
		if c.reference=="original_victim" and a.toward in ["natural","nearest","all_sides","different_enemy"]:
			_assign(i,a,"toward","only_struck_enemy")
		if c.reference=="new_victim" and a.motion in ["seek","seek_and_return"]: _assign(i,a,"toward","different_enemy")

# An interval applies to bonus children. Its parent remains usable on every
# cast. Lower two sibling alternatives to the existing exclusive choice
# graph, before pricing. Neither the copy nor the same trigger can pay twice.
func _bonus_choices() -> void:
	if parts.size()!=3 or sketch.cast_parts!="random_per_cast" or "random" in forbidden: return
	if parts[0].only_when in PERIODS or parts[0].copies!=1: return
	var interval := ""
	for n in facts.size():
		var c: Dictionary = facts[n]
		if c.when not in PERIODS or assignment[n]<2: continue
		if interval!="" and interval!=c.when: return
		interval = c.when
	if interval=="": return
	# Preserve a separately ordered chain. Only co-created alternatives
	# with the same or unspecified cast counter share a parent.
	for edge in sketch.then:
		if edge.when not in ["when_parent_appears","also_on_cast"] or edge.action.only_when not in ["always",interval]: return
	var second: Dictionary = sketch.then[1]
	for edge in sketch.then:
		edge.when = "when_parent_appears"
		edge.action.only_when = interval
	sketch.then[0].parent = "first"
	second.parent = "previous"
	sketch.then.insert(1,{"when":"also_on_cast","parent":"first","action":parts[0].duplicate(true)})
	for k in assignment.size():
		if assignment[k]==3: assignment[k] = 4
	edits.append({"part":3,"property":"exclusive_alternative","from":"two children","to":"1 or its twin 3 on every cast. Only "+interval+" adds 2 or 4, respectively. Reuse the main drawing for 3."})

func propose(original: Dictionary,wish: Dictionary, assigned: Array) -> Dictionary:
	sketch = original.duplicate(true)
	parts = Actions.steps(sketch)
	facts = wish.essential
	forbidden = wish.avoid+original.avoid
	assignment = assigned.duplicate()
	var gates := []
	var times := []
	for n in facts.size():
		var c: Dictionary = facts[n]
		if assignment[n]>parts.size(): assignment[n] = 0
		if c.reference in ["only_behind_player","only_in_front"] and c.reference not in gates: gates.append(c.reference)
		if c.when in TIMES and TIMES[c.when] not in times: times.append(TIMES[c.when])
		if assignment[n]>0: _pose(assignment[n]-1,c)
	if times.size()==1 and not (times[0]=="auto" and "automatic" in wish.avoid): _assign(0,sketch,"trigger",times[0])
	for n in facts.size():
		if assignment[n]>1: _edge(assignment[n]-1,n,facts[n])
	if gates.size()==1:
		for i in parts.size():
			var a: Dictionary = parts[i]
			if a.only_when in ["always","ahead","behind"] and not a.foes.is_empty() and not a.foes.has("catch_shots") and not a.foes.has("chase_this_actor"):
				_assign(i,a,"only_when","behind" if gates[0]=="only_behind_player" else "ahead")
	_bonus_choices()
	return {"args":sketch,"bound":edits,"parts":assignment}
