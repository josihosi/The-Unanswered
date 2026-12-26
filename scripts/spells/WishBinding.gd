extends RefCounted
## Bind a physical relationship only to the part named by the author.
## Uses the closed interpretation, never prayer words or a hidden library.
## No branch invents an actor, damage, trigger subject or achievement.
## A change is a proposed edit. It must be priced and accepted separately.
const Actions := preload("res://scripts/spells/ActionPlan.gd")
const C := preload("res://scripts/spells/SpellContract.gd")
const SOURCE := ["first_touch","each_paid_hit","last_hit","second_hit","third_hit","on_release","after_full_turn","on_enemy_slam","when_enemy_closes","when_three_close"]
const PERIODS := ["every_second_cast","every_third_cast","every_fourth_cast"]
const ORBITS := ["orbit_hero","orbit_foe","orbit_parent","tighten_when_running","widen_when_running"]
const DIRECTIONS := {"up":"up","left":"left","right":"right","down":"down","along_motion":"movement","against_motion":"against_movement","aim_point":"cursor"}
const SWITCH := {"on_wall":"on_wall","on_expiry":"on_timeout","on_return":"on_return","after_landing":"on_landing","on_release":"on_release",
	"on_collect":"on_pickup","after_full_turn":"after_full_turn","after_handoffs":"last_hit","when_destroyed":"on_destroyed"}
const TIMES := {"automatic":"auto","on_command":"invoke","when_hurt":"hurt"}
const COUNTS := {"one":1,"two":2,"three":3}
const MOVERS := ["projectile","familiar","area"]
const SHAREABLE := ["protect","heal","heal_inside","repair_shield_with_loot"]
const RELAY := ["pass_between_foes","bounce_between_foes","seek","fly","natural"]
var edits := []
var parts := []
var facts := []
var assignment := []
var sketch := {}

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

func _pose(i: int, c: Dictionary) -> void:
	var a: Dictionary = parts[i]
	var mobile: bool = a.actor in MOVERS
	if c.action=="flee" and c.subject=="foe":
		if c.reference=="created_object": _foe(i,"scare_away","fear_this_object")
		if c.reference=="hero": _foe(i,"fear_this_object","scare_away")
	if c.subject=="foe" and c.action=="be_pushed":
		if c.reference=="hero": _foe(i,"knock_away","push_away_from_me")
		if c.reference=="created_object": _foe(i,"push_away_from_me","knock_away")
	if c.reference=="arena_middle" and mobile and a.motion in ["stay_here","natural","wear_on_hero","place_at_target","place_ahead"] and a.copies==1:
		_assign(i,a,"motion","arena_center")
		_assign(i,a,"toward","all_sides")
		_trait(i,"",["in_front"])
	if c.reference in DIRECTIONS and c.subject in ["creation","offspring"] and c.action in ["fly","move","appear"] and a.motion in ["natural","fly","place_ahead","bounce_off_walls"]:
		_assign(i,a,"toward",DIRECTIONS[c.reference])
	if c.when=="inside" and c.action=="heal" and a.actor=="area" and a.hero=="heal" and a.motion not in ["arc_to_target","drop_from_above","rise_from_below"]:
		_assign(i,a,"hero","heal_inside")
	if c.subject in ["creation","offspring"]:
		if c.extent in COUNTS and mobile and a.motion not in ["arena_center","place_at_target"]:
			_assign(i,a,"copies",COUNTS[c.extent])
		if c.extent in ["bigger","smaller"] and c.action not in ["grow","shrink"]:
			_trait(i,"larger" if c.extent=="bigger" else "smaller",["larger","smaller"])
		if c.action=="circle" and mobile and a.motion in ORBITS+["natural","seek","follow_behind"]:
			if c.reference=="nearest_foe":
				_assign(i,a,"motion","orbit_foe")
				_assign(i,a,"toward","nearest")
			elif c.reference=="parent" and i>0:
				_assign(i,a,"motion","orbit_parent")
			elif c.reference=="hero" and a.motion not in ["tighten_when_running","widen_when_running"]:
				_assign(i,a,"motion","orbit_hero")
		if c.action=="pass_on" and a.actor in ["projectile","familiar"] and a.motion in RELAY and not a.foes.is_empty():
			_assign(i,a,"motion","pass_between_foes")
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
		if previous.action=="circle": trigger = "after_full_turn"
		if previous.action=="pass_on": trigger = "after_handoffs"
	if trigger=="after_full_turn" and parent.motion in ORBITS:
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
	if c.reference in ["original_victim","new_victim"] and incoming.when in SOURCE:
		if c.reference=="original_victim" and a.toward in ["natural","nearest","all_sides","different_enemy"]:
			_assign(i,a,"toward","only_struck_enemy")
		if c.reference=="new_victim" and a.motion in ["seek","seek_and_return"]: _assign(i,a,"toward","different_enemy")

func propose(original: Dictionary,wish: Dictionary, assigned: Array) -> Dictionary:
	sketch = original.duplicate(true)
	parts = Actions.steps(sketch)
	facts = wish.essential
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
	return {"args":sketch,"bound":edits,"parts":assignment}
