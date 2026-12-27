extends RefCounted
## Relational authoring. Keep the actor, impulse reference, recipient, cause
## and constraints together from the first decision. This module only knows
## closed function arguments. It cannot inspect a prayer or choose a spell.
const C := preload("res://scripts/spells/SpellContract.gd")
const Composer := preload("res://scripts/spells/SpellComposer.gd")
const Choices := preload("res://scripts/spells/SpellChoices.gd")
const Evidence := preload("res://scripts/spells/SpellEvidence.gd")
const Layout := preload("res://scripts/spells/SpriteLayout.gd")
const FORMS := {"projectile":"projectile","familiar":"companion","area":"field","expanding_ring":"ring","surrounding_ring":"band",
	"trail":"trail","sweep":"sweep","thrust":"thrust","closing_pair":"closing_sweep","retrace":"retrace","linked_pair":"span"}
const STATIONARY := ["sweep","thrust","closing_pair","retrace","linked_pair"]
const PATHS := {"fly":"straight","place_ahead":"fixed","seek":"homing","seek_and_return":"seek_return","boomerang":"return",
	"arc_to_target":"lob","drop_from_above":"fall","rise_from_below":"rise","place_at_target":"target_site","arena_center":"midpoint","bounce_between_foes":"homing_bounce","pass_between_foes":"relay",
	"orbit_hero":"orbit","figure_eight":"figure_eight","ellipse":"ellipse","widen_when_running":"widen_on_move","tighten_when_running":"tighten_on_move",
	"spiral_out":"spiral","stay_here":"fixed","wear_on_hero":"follow_owner","follow_behind":"follow_behind","visit_defeat_sites":"survey","fetch_nearby_loot":"fetch",
	"ride_parent":"fixed","orbit_parent":"orbit","stick_to_foe":"fixed","orbit_foe":"orbit","fly_into_orbit":"approach_orbit",
	"leave_until_recovered":"fixed","fly_pause_return":"straight","bounce_off_walls":"straight"}
const TARGETS := {"nearest":"nearest","largest_in_size":"largest","smallest_in_size":"smallest","most_hp":"strongest","up":"up","down":"down",
	"left":"left","right":"right","cursor":"cursor","facing":"movement","movement":"movement","against_movement":"backward",
	"away_from_enemy":"away","all_sides":"radial","along_parent":"forward","two_enemies_together":"between_foes",
	"between_hero_and_nearest":"nearest","beyond_nearest":"nearest",
	"closing_enemy":"same_foe","only_struck_enemy":"same_foe","different_enemy":"another_foe"}
const DIRECTIONS := {"push_along_aim":"along_aim","push_away_from_me":"away_from_owner","fling_randomly":"scatter"}
const CONTACTS := {"soak":"slow","shock":"damage","push_along_aim":"push","push_away_from_me":"push","fling_randomly":"push","hurt":"damage","knock_away":"push","pull_here":"pull","ignite":"burn","poison":"burn","slow":"slow",
	"stun":"stun","scare_away":"fear","fear_this_object":"fear","panic":"panic","fight_for_me":"charm","shrink":"shrink",
	"transform":"transfigure","carry_enemy":"capture","chase_this_actor":"lure","catch_shots":"intercept","steal_life_on_return":"drain"}
const GUARDS := ["shield_nearest","shield_farthest"]
const BARRIERS := ["protect","repair_shield_with_loot"]+GUARDS
const SCALABLE := ["heal","heal_inside","heal_helper"]+BARRIERS
const HERO := {"nothing":"","protect":"barrier","repair_shield_with_loot":"refill_barrier","heal":"restore","heal_inside":"sanctuary","heal_helper":"mend",
	"shield_nearest":"guard_helper","shield_farthest":"guard_helper",
	"hide":"veil","collect_loot":"retrieve","dash_toward":"dash","move_opposite":"recoil","glide_toward":"glide",
	"move_to_safety":"evade","steer_with_input":"steer","pull_me_to_hit_enemy":"grapple","retrace_my_steps":"backtrack","swap_positions":"exchange"}
const REPLACE := ["replace_after_pause","replace_on_touch"]
const WHEN := {"replace_after_pause":"on_expiry","replace_on_touch":"on_touch","split_on_touch":"on_touch","also_on_cast":"on_cast","when_parent_appears":"on_spawn","first_touch":"on_touch","each_paid_hit":"on_hit",
	"chance_per_hit":"sometimes_on_hit","second_hit":"on_second_hit","third_hit":"on_third_hit",
	"last_hit":"on_last_hit","on_kill":"on_defeat","raise_kill_as_ally":"convert_defeat","nearby_death":"nearby_defeat",
	"when_enemy_closes":"enemy_closing","when_three_close":"group_closing","nearby_spawn":"nearby_birth","after_half_second":"after_half_second","three_times_along_path":"drop_three",
	"five_times_along_path":"drop_five","on_timeout":"on_expiry","on_destroyed":"on_destroyed","on_return":"on_return",
	"on_release":"on_release","on_miss":"on_miss","two_parts_meet":"on_meeting","on_block":"on_first_block","on_landing":"on_land","on_pickup":"on_reclaim","on_arriving":"on_visit","after_full_turn":"on_lap","after_full_turn_at_body":"on_lap_body",
	"on_wall":"on_wall","on_enemy_slam":"on_slam","on_blocked_dash":"on_blocked"}
const MODES := {"together":"","cycle_between_casts":"sequence","switch_A_B":"manual","random_per_cast":"seeded"}
const TRAITS := ["pierce","repeat_on_contact","destructible","grow_as_it_flies","grow_after_hit","grow_when_blocking",
	"grow_after_collecting","extend_until_miss","faster_after_return","faster_on_hero_damage","slower_on_hero_damage","gain_speed_on_wall","in_front","parallel_row",
	"single_file","smaller","larger","divide_power","delay_briefly","delay_half_second","delay_one_second","three_contacts","clockwise","counterclockwise","cross_only","turn_on_hit","return_to_launch","inside_circle","outside_circle"]
const LIMITS := ["appearance_only","custom_audio","terrain","world_time","new_controls","persistent_inventory",
	"unlimited_duration","outside_actor","unsupported_condition","unsupported_action","reduced_count","approximate_motion","slower_recharge"]
const TIMINGS := ["quick","far","lasting","wide"]
const AUTOMATIC := "natural"

static func step_schema(avoid := []) -> Dictionary:
	var contacts := CONTACTS.keys().filter(func(k):return ("damage" not in avoid or k not in ["hurt","shock","ignite","poison","fight_for_me","steal_life_on_return"]) and ("heal" not in avoid or k!="steal_life_on_return") and ("random" not in avoid or k!="fling_randomly"))
	var hero := HERO.keys().filter(func(k):return ("movement" not in avoid or HERO[k] not in ["dash","recoil","glide","steer","grapple","evade","backtrack","exchange"]) and ("heal" not in avoid or k not in ["heal","heal_inside","heal_helper"]) and ("companion" not in avoid or (k!="heal_helper" and k not in GUARDS)))
	return C._object({"actor":C._enum(FORMS.keys().filter(func(k):return k!="familiar" or "companion" not in avoid)),
		"motion":C._enum([AUTOMATIC]+PATHS.keys()),"toward":C._enum([AUTOMATIC]+TARGETS.keys()),
		"foes":C._list(C._enum(contacts),2,0),"hero":C._enum(hero),
		"only_when":C._enum(["always"]+Choices.GENERAL+Choices.FOE),
		"traits":C._list(C._enum(TRAITS),3,0),"copies":C._enum([1,2,3])})

static func schema(timing: Dictionary, motif: Dictionary, wire: bool, avoid := []) -> Dictionary:
	var modes := MODES.keys().filter(func(k):return k!="random_per_cast" or "random" not in avoid)
	var step := step_schema(avoid)
	var ref := {"$ref":"#/$defs/action"} if wire else step
	var reaction := C._object({"parent":C._enum(["first","previous"]),
		"when":C._enum(WHEN.keys().filter(func(k):return k!="chance_per_hit" or "random" not in avoid)),"action":ref})
	var result := C._object({"first":ref,"then":C._list(reaction,3,0),"cast_parts":C._enum(modes),
		"avoid":C._list(C._enum(Evidence.AVOID),3,0),"cannot_do":C._list(C._enum(LIMITS),4,0)}.merged(timing).merged({"figure":motif}))
	if wire: result["$defs"] = {"action":step}
	return result

static func change_schema(handle: int,count: int,wire: bool,avoid := []) -> Dictionary:
	var next := step_schema(avoid)
	var edge := {"when":C._enum(WHEN.keys().filter(func(k):return k!="chance_per_hit" or "random" not in avoid)),
		"parent":C._enum(["first","previous"])}
	var targets := {"first":{}}
	if count>1: targets.then = edge.merged({"number":C._enum(range(2,count+1))})
	if count<4: targets.append_after = edge
	return C._object({"drawing":C._enum([handle]),"replace":C._kind(targets),"action":next})

static func change(plan: Dictionary, edit: Dictionary, defer_equality := false) -> Dictionary:
	# Replace exactly one actor and its incoming edge. The game retains
	# every other actor, drawing, trigger, exclusion and declared limitation.
	var next: Dictionary = {}
	for key in ["first","then","cast_parts","cannot_do"]:
		next[key] = plan.actions[key]
	next = next.duplicate(true)
	var edge: Dictionary = edit.replace
	if edge.kind=="first":
		next.first = edit.action.duplicate(true)
	else:
		var r := {"parent":edge.parent,"when":edge.when,"action":edit.action.duplicate(true)}
		if edge.kind=="then": next.then[edge.number-2] = r
		else: next.then.append(r)
	if not defer_equality and next.first==plan.actions.first and next.then==plan.actions.then:
		return {"code":"UNCHANGED","hint":"The action is identical. Choose compose_action with the existing drawing."}
	# The original plan supplies the cumulative exclusions separately.
	return next.merged({"figure":plan.figure,"cadence":plan.cadence,"trigger":plan.trigger,"avoid":[]})

static func compose_schema(handle: int, motif: Dictionary, profiles: Array, count: int, wire: bool) -> Dictionary:
	var fields := {"drawing":C._enum([handle]),"profile":C._enum(TIMINGS if profiles.is_empty() else profiles),
		"element":C._enum(["neutral","ember","frost","venom","storm"]),
		"flourishes":C._list(C._enum(["none","rain","rays","confetti","ripples"]),count+1,count+1)}
	if count!=0:
		var look := C._kind({"reuse":{},"tint":{"palette":C._enum(C.PALETTES)},
			"accent":{"shape":C._enum(Layout.SHAPES),"palette":C._enum(["inherit"]+C.PALETTES)},
			"figure":motif.properties})
		if wire:
			var defs := {}
			look = C._compact(look,defs)
			# The appearance itself contains no unbounded properties.
			fields.appearances = C._list(look,count if count>0 else 3,maxi(count,0))
			var full := C._object(fields)
			if not defs.is_empty(): full["$defs"] = defs
			return full
		fields.appearances = C._list(look,count if count>0 else 3,maxi(count,0))
	return C._object(fields)

static func request(args: Dictionary) -> Dictionary:
	return {"first":args.first.duplicate(true),"then":args.then.duplicate(true),
		"cast_parts":args.cast_parts,"cannot_do":args.cannot_do.duplicate()}

static func steps(plan: Dictionary) -> Array:
	var all: Array = [plan.first]
	for r in plan.then: all.append(r.action)
	return all

static func parent(plan: Dictionary, index: int) -> int:
	return 0 if index==0 or plan.then[index-1].parent=="first" else index-1

static func _triggers(plan: Dictionary, index: int) -> Array:
	var events := []
	for i in range(1,1+plan.then.size()):
		if parent(plan,i)==index: events.append(WHEN[plan.then[i-1].when])
	return events

static func _problem(index: int, code: String, hint: String) -> Dictionary:
	return {"code":code,"field":"first" if not index else "then[%d].action"%(index-1),"hint":hint}

static func _resolve(a: Dictionary, timing: String, events: Array, i: int) -> Dictionary:
	# Natural is an explicit delegation. Only fill fields left to the game.
	# Incompatible explicit requests are returned to the author for repair.
	var path: String = a.motion
	var target: String = a.toward
	if target=="closing_enemy":
		if timing not in ["enemy_closing","group_closing"]:
			return _problem(i,"NO_ALARM","Use closing_enemy with when_enemy_closes or when_three_close. For ordinary aim use nearest.")
		target = "only_struck_enemy"
	var motions := []
	if "on_lap" in events or "on_lap_body" in events: motions.append("orbit_hero")
	if "on_land" in events: motions.append("arc_to_target")
	if "on_return" in events or "steal_life_on_return" in a.foes or "faster_after_return" in a.traits: motions.append("seek_and_return")
	if "gain_speed_on_wall" in a.traits or "on_wall" in events: motions.append("bounce_off_walls")
	if "on_reclaim" in events: motions.append("leave_until_recovered")
	if path==AUTOMATIC:
		if a.actor in STATIONARY: path = ""
		elif target in Composer.Options.Geometry.AXIAL: path = "stay_here"
		elif not motions.is_empty(): path = motions.front()
		elif "enemy_closing" in events or "group_closing" in events: path = "wear_on_hero"
		elif target=="two_enemies_together" or "chase_this_actor" in a.foes: path = "stay_here"
		elif "grow_as_it_flies" in a.traits: path = "fly"
		elif a.actor=="projectile": path = "seek" if target in [AUTOMATIC,"nearest","only_struck_enemy","different_enemy","largest_in_size","smallest_in_size","most_hp"] else "fly"
		elif a.actor=="familiar":
			path = "seek" if not a.foes.is_empty() and "catch_shots" not in a.foes else "follow_behind"
		elif a.hero in ["protect","repair_shield_with_loot","steer_with_input","glide_toward","dash_toward","move_opposite"] or "catch_shots" in a.foes: path = "wear_on_hero"
		elif a.actor in ["trail","surrounding_ring","expanding_ring"] and timing=="on_cast": path = "wear_on_hero"
		else: path = "stay_here"
	elif a.actor in STATIONARY:
		return _problem(i,"FIXED_GESTURE","The gesture already defines its path. Use motion natural for sweeps, thrusts, closing pairs and retrace. For sustained flight use a projectile.")
	if target==AUTOMATIC:
		if a.actor=="linked_pair": target = "facing"
		elif a.hero=="pull_me_to_hit_enemy": target = "only_struck_enemy"
		elif path=="arena_center": target = "all_sides"
		elif path in ["seek","boomerang","seek_and_return","fly","fly_pause_return","arc_to_target","drop_from_above","rise_from_below","place_at_target","stick_to_foe","orbit_foe","fly_into_orbit","bounce_off_walls","place_ahead","pass_between_foes","bounce_between_foes"] or a.actor in ["sweep","thrust","closing_pair"] or "in_front" in a.traits:
			target = "nearest"
		elif a.hero in ["dash_toward","glide_toward","move_opposite"]: target = "cursor"
		else: target = "all_sides"
	if target in ["only_struck_enemy","different_enemy"] and timing not in ["enemy_closing","group_closing","on_touch","on_hit","on_last_hit","on_second_hit","on_third_hit","sometimes_on_hit","on_slam","on_release","on_lap","on_lap_body"]:
		return _problem(i,"NO_TRIGGER_FOE","Use first_touch or each_paid_hit FROM the striking part to identify an enemy. For a target at cast use nearest.")
	if a.hero=="pull_me_to_hit_enemy" and target!="only_struck_enemy":
		return _problem(i,"NO_LATCH","Use a reaction on first_touch, toward only_struck_enemy to pull the hero to the foe.")
	if target in ["up","down","left","right","cursor","movement","facing","against_movement","away_from_enemy","along_parent"] and path in ["seek","seek_and_return","pass_between_foes","bounce_between_foes"]:
		return _problem(i,"TURN_CONFLICT","Homing turns toward a foe. For a fixed bearing choose fly, for pursuit choose nearest.")
	if path in ["arc_to_target","drop_from_above","rise_from_below","place_at_target"] and target not in ["cursor","nearest","largest_in_size","smallest_in_size","most_hp","only_struck_enemy","different_enemy"]:
		return _problem(i,"SITE_AIM","Choose cursor or a foe as the destination. For a fixed heading choose fly or place_ahead.")
	if path=="fly_into_orbit" and (timing!="on_cast" or target not in ["nearest","largest_in_size","smallest_in_size","most_hp"] or a.traits.any(func(v):return v in ["in_front","single_file","parallel_row"])):
		return _problem(i,"APPROACH_ORBIT","Launch from the player toward one enemy. Copies spread around that enemy. For a satellite created directly on the target use orbit_foe.")
	if path=="fetch_nearby_loot" and (a.actor!="familiar" or a.hero!="collect_loot"):
		return _problem(i,"PHYSICAL_COLLECTOR","Use a familiar with hero collect_loot for physical gathering. For an area pickup, choose a different motion.")
	if path=="visit_defeat_sites" and a.actor not in ["area","familiar","projectile"]:
		return _problem(i,"WAYPOINT","Use a moving disk or companion to reach the sites of nearby defeats.")
	if path=="arena_center" and (a.actor not in ["area","expanding_ring","familiar","projectile","surrounding_ring"] or a.copies!=1 or target!="all_sides" or "in_front" in a.traits):
		return _problem(i,"MIDPOINT","Use one disk or ring at arena_center with natural aim. The arena center never follows the player.")
	if path=="place_at_target" and (a.copies!=1 or "in_front" in a.traits):
		return _problem(i,"SITE_LAYOUT","One stationary object goes at the actual aim point. To spread several use an arc or another action.")
	if path in ["ride_parent","orbit_parent"] and timing=="on_cast":
		return _problem(i,"NO_PARENT","Use when_parent_appears with the parent actor as emitter. A separate cast has no parent.")
	return {"path":path,"target":target}

static func _hero(which: String, shared := false) -> Dictionary:
	var k: String = HERO[which]
	match k:
		"veil": return {"kind":k,"ticks":36,"limit":3}
		"guard_helper": return {"kind":k,"hp":4 if shared else 8,"order":which.trim_prefix("shield_")}
		"barrier": return {"kind":k,"hp":4 if shared else 8}
		"refill_barrier": return {"kind":k,"hp":4 if shared else 8,"radius":160,"limit":1 if shared else 2}
		"restore","sanctuary","mend": return {"kind":k,"hp":2 if shared else 4}
		"retrieve": return {"kind":k,"radius":160,"limit":2}
		"exchange": return {"kind":k,"reach":240}
	return {"kind":k,"distance":120}

static func _contact(a: Dictionary, r: Dictionary, events: Array, i: int, impact: int, element: String) -> Dictionary:
	if "poison" in a.foes and "ignite" in a.foes:
		return _problem(i,"TWO_STATUSES","Choose one timed damage source per contact. Put another on a separate reaction.")
	var flavors: Array = a.foes.filter(func(effect):return effect in ["poison","ignite","soak","shock"])
	if flavors.size()>1:
		return _problem(i,"CONTACT_ELEMENT","Use one element per action. For a sequence, use each_paid_hit and only_struck_enemy.")
	if not flavors.is_empty(): element = {"soak":"water","shock":"storm","poison":"venom","ignite":"ember"}[flavors.front()]
	if a.foes.is_empty() or a.foes.all(func(k):return k=="chase_this_actor"):
		if "pierce" in a.traits or "repeat_on_contact" in a.traits:
			return _problem(i,"CONTACT_NEEDED","Specify the actual effect under foes to repeat it. A sensor can instead trigger first_touch once.")
		if "grow_when_blocking" in a.traits and a.hero in BARRIERS:
			# A shield with no enemy payload needs a physical use for its
			# expanded disk. The proposed reach is shown before acceptance.
			return {"kind":"intercept","shots":2}
		return {"kind":"passive"}
	var effects := []
	for e in a.foes:
		if e!="chase_this_actor" and CONTACTS[e] not in effects: effects.append(CONTACTS[e])
	for effect in ["intercept","capture","drain"]:
		if effect not in effects: continue
		if effects.size()!=1:
			return _problem(i,"EXCLUSIVE_CONTACT","Catching a shot, carrying, or stealing life uses the whole contact. Put the other effect on a reaction, e.g. on_release.")
		if effect=="intercept": return {"kind":"intercept","shots":2}
		if effect=="capture": return {"kind":"capture"}
		return {"kind":"drain","hits":1,"element":element}
	var repeat: bool = "repeat_on_contact" in a.traits
	var minimum := 1
	if r.path in ["pass_between_foes","bounce_between_foes"] or r.target=="two_enemies_together" or "pierce" in a.traits or repeat or "on_second_hit" in events:
		minimum = 2
	if "on_third_hit" in events or "three_contacts" in a.traits: minimum = 3
	if minimum>1 and r.target=="only_struck_enemy" and not repeat:
		return _problem(i,"SINGLE_TARGET","Use repeat_on_contact to affect the same target again, or remove only_struck_enemy.")
	if repeat and "pierce" in a.traits:
		return _problem(i,"HIT_POLICY","Choose either distinct piercing hits or repeating contact on the same actor.")
	if "pierce" in a.traits and (a.actor!="projectile" or r.path in ["pass_between_foes","bounce_between_foes","arc_to_target","drop_from_above","rise_from_below","place_at_target"]):
		return _problem(i,"PIERCE_PATH","Piercing needs a travelling projectile. Bouncing already hits multiple enemies.")
	var hits := minimum
	if r.target=="two_enemies_together": hits = 2
	elif repeat or minimum>1: hits = maxi(hits,impact)
	elif a.copies==1 and r.target!="only_struck_enemy" and a.actor in ["area","expanding_ring","surrounding_ring","sweep","trail","thrust","linked_pair"] and not "on_hit" in events: hits = impact
	return {"kind":"repeat" if repeat else "touch","element":element,"effects":effects,"hits":hits}

# Target identity is independent of launch position. A physical touch
# records the emitter's position at swept contact, a warning records its
# sensing position. Keep those event points even if the emitter moves or
# expires. The paid-hit follow-up is a separate shot from the hero.
static func pursuit_origin(when: String) -> String:
	match when:
		"on_touch": return "parent_at_contact"
		"on_lap_body": return "orbiting_body"
		"on_lap": return "orbit_center"
		"enemy_closing","group_closing": return "parent_at_detection"
	return "hero"

static func _part(plan: Dictionary, a: Dictionary, i: int, profile: String, element: String) -> Dictionary:
	var events := _triggers(plan,i)
	var when: String = "on_cast" if i==0 else WHEN[plan.then[i-1].when]
	var r := _resolve(a,when,events,i)
	if r.has("code"): return r
	if "three_contacts" in a.traits and r.path not in ["bounce_between_foes","pass_between_foes"]:
		return _problem(i,"CHAIN_PATH","Use three_contacts only with pass_between_foes or bounce_between_foes.")
	var contact := _contact(a,r,events,i,{"quick":1,"wide":3,"far":2,"lasting":2}[profile],element)
	if contact.has("code"): return contact
	var form := {"kind":FORMS[a.actor]}
	if r.path!="":
		form.path = PATHS[r.path]
		form.speed = "fast" if profile=="far" else "normal"
	var size := "large" if profile=="wide" else "medium"
	if "larger" in a.traits: size = "large"
	if "smaller" in a.traits: size = "small"
	if "larger" in a.traits and "smaller" in a.traits: return _problem(i,"SIZE","Choose one relative scale.")
	var duration: String = {"quick":"brief","wide":"medium","far":"medium","lasting":"lasting"}[profile]
	if r.path in ["fly_pause_return","figure_eight","ellipse","visit_defeat_sites","fetch_nearby_loot","fly_into_orbit"] or "on_lap" in events or "on_lap_body" in events or "on_reclaim" in events or "leave_until_recovered"==r.path: duration = "lasting"
	for j in range(1,plan.then.size()+1):
		if parent(plan,j)==i and plan.then[j-1].when=="replace_after_pause": duration = "brief"
	var options := []
	if i>0 and plan.then[i-1].when in REPLACE: options.append({"kind":"replace_source"})
	if i>0 and plan.then[i-1].when=="split_on_touch": options.append({"kind":"split_source"})
	for test in ["inside_circle","outside_circle"]:
		if test in a.traits:
			options.append({"kind":"region","side":"inside" if test=="inside_circle" else "outside"})
	if "turn_on_hit" in a.traits or "return_to_launch" in a.traits:
		if r.path not in ["seek_and_return","boomerang"]:
			return _problem(i,"RETURN_PATH","Turn on hit needs a return path. Choose the hero or the launch point as destination.")
		options.append({"kind":"home","destination":"launch" if "return_to_launch" in a.traits else "hero",
			"turn":"paid_hit" if "turn_on_hit" in a.traits else "timed"})
	if "cross_only" in a.traits: options.append({"kind":"cross_only"})
	if r.target in Composer.Options.Geometry.AXIAL:
		options.append({"kind":"axis_site","where":r.target})
	if "clockwise" in a.traits and "counterclockwise" in a.traits:
		return _problem(i,"WINDING","Choose a single direction per actor.")
	for turn in ["clockwise","counterclockwise"]:
		if turn in a.traits: options.append({"kind":"winding","turn":turn})
	if "smaller" in a.traits or "larger" in a.traits:
		options.append({"kind":"art_extent","percent":70 if "smaller" in a.traits else 135})
	if i==0 and plan.cast_parts!="together":
		options.append({"kind":"choice","mode":MODES[plan.cast_parts]})
	if "divide_power" in a.traits and a.hero not in SCALABLE:
		return _problem(i,"DIVIDE_POWER","Split barrier or healing only. For other actions reduce copies or repeats.")
	if a.hero!="nothing":
		var power := _hero(a.hero,"divide_power" in a.traits)
		if r.path=="fetch_nearby_loot": power.radius = 240
		options.append(power)
	if "fear_this_object" in a.foes:
		if "scare_away" in a.foes: return _problem(i,"FEAR_ORIGIN","Use one fear source, the actor or the hero.")
		options.append({"kind":"fear_center","reference":"object"})
	if "chase_this_actor" in a.foes: options.append({"kind":"lure","limit":3,"ticks":48})
	if a.only_when!="always":
		options.append({"kind":"only_if","test":a.only_when,"on":"hit" if a.only_when in Choices.FOE and contact.kind not in ["passive","intercept"] else "create"})
	var axes: Array = a.foes.filter(func(k):return k in DIRECTIONS)
	if axes.size()>1 or (not axes.is_empty() and "knock_away" in a.foes):
		return _problem(i,"FORCE_AXIS","Select one push direction. Choose away from hero, away from the object, along the aim, or seeded scatter.")
	if not axes.is_empty(): options.append({"kind":"push_direction","basis":DIRECTIONS[axes.front()]})
	if "knock_away" in a.foes or "pull_here" in a.foes or not axes.is_empty():
		options.append({"kind":"force","distance":30 if profile!="quick" or r.target=="two_enemies_together" else 20})
	if "destructible" in a.traits or "on_destroyed" in events:
		# A ranked pair shares the ordinary 16 HP allocation. Each body
		# still pays its full separate interception cost.
		var ranked := steps(plan).any(func(part):return part.hero in GUARDS)
		options.append({"kind":"vitality","hp":8 if ranked else 16})
	if "delay_briefly" in a.traits: options.append({"kind":"delay","ticks":18})
	if "delay_half_second" in a.traits: options.append({"kind":"delay","ticks":30})
	if "delay_one_second" in a.traits: options.append({"kind":"delay","ticks":60})
	if r.path=="place_ahead" or "parallel_row" in a.traits or "single_file" in a.traits or "in_front" in a.traits:
		if "parallel_row" in a.traits and "single_file" in a.traits: return _problem(i,"FORMATION","Choose one formation.")
		var spacing := "row" if "parallel_row" in a.traits else ("column" if "single_file" in a.traits else "normal")
		options.append({"kind":"placement","offset":144 if r.path=="place_ahead" else (60 if "in_front" in a.traits else 0),"spacing":spacing})
	for trait_id in a.traits:
		if trait_id in ["faster_on_hero_damage","slower_on_hero_damage"]:
			options.append({"kind":"ramp","on":"hero_hurt","stat":"speed" if trait_id=="faster_on_hero_damage" else "slowdown","levels":3})
		if trait_id in ["grow_as_it_flies","grow_after_hit","grow_when_blocking","grow_after_collecting","extend_until_miss","faster_after_return"]:
			var growth := "absorb"
			if contact.kind=="intercept": growth = "block" if a.hero in BARRIERS else "catch"
			var on: String = {"grow_as_it_flies":"distance","grow_after_hit":"hit","grow_when_blocking":growth,
				"grow_after_collecting":"retrieve","extend_until_miss":"hit_streak","faster_after_return":"return"}[trait_id]
			var stat := "reach" if on=="hit_streak" else ("speed" if on=="return" else "radius")
			options.append({"kind":"ramp","on":on,"stat":stat,"levels":3})
	match r.path:
		"bounce_off_walls": options.append({"kind":"walls","bounces":2,"gain":15 if "gain_speed_on_wall" in a.traits else 0,"reset":"cast"})
		"fly_pause_return":
			options.append({"kind":"then","age":30,"motion":"dwell"})
			options.append({"kind":"then","age":60,"motion":"return"})
		"orbit_parent","ride_parent": options.append({"kind":"attach","to":"source"})
		"leave_until_recovered": options.append({"kind":"attach","to":"until_pickup"})
		"stick_to_foe","orbit_foe","fly_into_orbit":
			var locked: bool = r.target=="only_struck_enemy" and "repeat_on_contact" in a.traits
			# A single attached strike belongs to its anchor even when a
			# bystander overlaps it. Area and piercing contacts stay broad.
			if r.path=="stick_to_foe" and a.actor in ["projectile","familiar"] and a.copies==1 and \
					contact.kind=="touch" and contact.hits==1: locked = true
			options.append({"kind":"attach","to":"victim_only" if locked else "victim"})
		"seek","seek_and_return":
			if r.target=="only_struck_enemy" and pursuit_origin(when)=="hero": options.append({"kind":"attach","to":"launch_from_owner"})
			elif r.target in ["largest_in_size","smallest_in_size","most_hp"]: options.append({"kind":"guidance","order":TARGETS[r.target],"contact":"locked"})
	if r.path!="bounce_off_walls" and ("on_wall" in events or "gain_speed_on_wall" in a.traits):
		if r.path!="fly" or "gain_speed_on_wall" in a.traits:
			return _problem(i,"WALL_MOTION","Use bounce_off_walls to keep going after a wall, or fly with on_wall to stop there.")
		options.append({"kind":"walls","bounces":0,"gain":0,"reset":"cast"})
	if a.actor=="linked_pair":
		if a.hero!="nothing" or contact.kind!="touch" or a.copies>2 or "chase_this_actor" in a.foes or "fear_this_object" in a.foes or "push_along_aim" in a.foes or "fling_randomly" in a.foes:
			return _problem(i,"PAIR_ACTION","A linked_pair is two stationary anchors. Use ordinary foe contact on the line, not a hero utility or shot interception. Choose natural motion.")
		if a.traits.any(func(v):return v not in ["cross_only","in_front","delay_briefly","delay_half_second","delay_one_second","larger","smaller"]):
			return _problem(i,"PAIR_TRAIT","The pair arranges itself. Use cross_only for real crossings, in_front, one size or a delay. Each contact can affect a different enemy.")
		contact.hits = {"quick":1,"wide":3,"far":2,"lasting":2}[profile]
	if a.actor=="closing_pair" and a.copies==3:
		return _problem(i,"PAIR_COUNT","A closing pair is always two blades.")
	return {"form":form,"aim":TARGETS[r.target],"copies":2 if a.actor in ["closing_pair","linked_pair"] else a.copies,
		"size":size,"duration":duration,"contact":contact,"options":options}

# A visual accent is tied to an engine event, never an invented hit.
static func _flourish(part: Dictionary, input: Dictionary, pattern: String) -> Dictionary:
	var at := "spawn"
	if input.hero in BARRIERS: at = "absorb"
	elif input.hero=="collect_loot": at = "retrieve"
	elif part.contact.kind=="intercept": at = "catch"
	elif part.contact.kind!="passive": at = "hit"
	return {"kind":"cue","when":at,"pose":"impact" if at in ["hit","catch","absorb"] else "action","pattern":pattern}

static func translate(plan: Dictionary, profile: String, element: String, art := [], flourishes := []) -> Dictionary:
	var all := steps(plan)
	var result := {"reactions":[],"connections":[]}
	for i in all.size():
		var part := _part(plan,all[i],i,profile,element)
		if part.has("code"): return part
		if part.options.size()>6:
			return _problem(i,"PART_OVERLOAD","This action needs too many modifiers. Move one effect to a separate reaction, or use fewer traits.")
		if not flourishes.is_empty() and flourishes[i]!="none":
			if part.options.size()==6:
				return _problem(i,"FLOURISH_LIMIT","This part is full. Set its flourish to none, keeping its appearance and actions.")
			var cue := _flourish(part,all[i],flourishes[i])
			if all[i].actor=="linked_pair": cue.when = "spawn"
			part.options.append(cue)
		if i==0: result.main = part
		else:
			var r: Dictionary = plan.then[i-1]
			var look: Dictionary = art[i-1] if not art.is_empty() else {"kind":"reuse"}
			result.reactions.append({"when":WHEN[r.when],"from":"main" if r.parent=="first" else "previous","part":part,"appearance":look})
	var issue := contrast(result)
	return result if issue.is_empty() else issue

static func _consequences(items: Array) -> String:
	var result := PackedStringArray()
	for item in items:
		if item is Array:
			result.append(_consequences(item[1]))
			continue
		var contact: Dictionary = item.contact
		for effect in contact.get("effects",[]):
			if effect=="burn":
				result.append("%d doses every %d ticks"%[contact.periodic.ticks,contact.periodic.interval])
			else: result.append(effect)
		for option in item.options:
			if option.kind in Composer.Utility.ACTIONS: result.append(option.kind)
	return ", ".join(result) if not result.is_empty() else "same movement and contact"

static func contrast(behavior: Dictionary) -> Dictionary:
	# Alternatives and mutually exclusive guards must differ mechanically.
	# Include descendants so two identical carriers may still emit different
	# actions. Pose, palette and element alone cannot distinguish outcomes.
	var parts: Array = [behavior.main]+behavior.reactions.map(func(r):return r.part)
	var branches := []
	var mode: bool = behavior.main.options.any(func(o):return o.kind=="choice")
	var looks: bool = behavior.main.options.any(func(o):return o.kind=="choice" and o.mode=="cycle_looks")
	var signs := {}
	for i in parts.size():
		var p: Dictionary = parts[i].duplicate(true)
		var when: String = "on_cast" if i==0 else behavior.reactions[i-1].when
		var guard := ""
		for o in p.options:
			if o.kind=="only_if" and o.on=="create": guard = o.test
		if when=="on_cast" and guard in ["moving","still"] and p.form.get("path","") in ["widen_on_move","tighten_on_move"]:
			signs[p.form.path] = true
		if when=="on_cast":
			p.options = p.options.filter(func(o):return o.kind not in ["only_if","choice","cue","art_extent"] or (o.kind=="only_if" and o.on=="hit"))
		else: p.options = p.options.filter(func(o):return o.kind not in ["cue","art_extent"])
		if "burn" in p.contact.get("effects",[]): p.contact.periodic = Composer.doses(p.contact.element)
		p.contact.erase("element")
		branches.append({"when":when,"guard":guard,"mechanics":[p]})
	if signs.size()>1:
		return {"code":"MIXED_ORBITS","hint":"The same form already changes radius when you start and stop. Use ONE variable orbit, always, with several copies if wanted. Two opposing guarded orbits reverse the direction on some casts."}
	for i in range(parts.size()-1,0,-1):
		if branches[i].when=="on_cast": continue
		var parent_id: int = 0 if behavior.reactions[i-1].from=="main" else i-1
		branches[parent_id].mechanics.append([branches[i].when,branches[i].mechanics])
	for i in branches.size():
		if branches[i].when!="on_cast": continue
		for j in i:
			if branches[j].when!="on_cast": continue
			if not mode and (branches[i].guard=="" or branches[j].guard=="" or branches[i].guard==branches[j].guard): continue
			if looks:
				if branches[i].mechanics!=branches[j].mechanics:
					return {"code":"LOOKS_DIFFER","hint":"These change gameplay. Use sequence instead."}
				continue
			if branches[i].mechanics==branches[j].mechanics:
				var hint := "Parts %d and %d both give %s. Change the effect, target or path. Color and sparks alone do not change gameplay."%[j+1,i+1,_consequences(branches[i].mechanics)]
				return {"code":"SAME_BRANCH","parts":[j+1,i+1],"hint":hint}
	return {}

static func preview(plan: Dictionary, drawing: Dictionary, trigger: String, cadence: String, avoid: Array, fit_amounts := false) -> Dictionary:
	# One price pass per preset, never over subsets of the player's actions.
	# Only parameters not named in the contract vary. A later action still
	# needs a real drawing handle and an explicit execution choice.
	var profiles := {}
	var resolved := []
	var problem := {}
	var known := []
	for profile in TIMINGS:
		var parts := translate(plan,profile,"neutral")
		if parts.has("code"):
			problem = parts
			continue
		if parts in known: continue
		known.append(parts)
		var maker := Composer.new()
		var built := maker.build(parts,drawing,trigger,cadence,true,fit_amounts,true)
		# Magnitudes cannot remove an exclusion. Report a forbidden effect
		# before a price hint or a compact alternative can hide its cause.
		var priced: bool = not built.has("code")
		if not priced and built.code not in ["OVER_POWER","OVER_HEAL10","OVER_BARRIER","OVER_TRAVEL"]:
			if problem.is_empty(): problem = built
			continue
		var conflicts: Array = Evidence.difference(maker._d,{"avoid":avoid}).conflicts
		if not conflicts.is_empty():
			return {"code":"FORBIDDEN_EFFECT","conflicts":conflicts,"hint":"Respect every explicit exclusion. Damage includes burning, stealing life and charmed enemies. Movement means moving the hero."}
		if not priced:
			if problem.is_empty(): problem = built
			continue
		var bodies := []
		var actors := steps(plan)
		for i in actors.size():
			var p: Dictionary = parts.main if not i else parts.reactions[i-1].part
			var b: Dictionary = built.draft.bodies[i]
			var geometry: Dictionary = b.get("shape",{})
			var reach: int = geometry.get("radius",geometry.get("reach",geometry.get("end",geometry.get("width",0))))
			if actors[i].actor=="linked_pair": reach = 160
			bodies.append([reach,b.life,b.get("path",{}).get("speed",b.get("path",{}).get("angular",0)),p.contact.get("hits",p.contact.get("shots",0))])
			if profiles.is_empty():
				var from := 0 if i==0 or plan.then[i-1].when=="also_on_cast" else parent(plan,i)+1
				var start: String = "cast" if i==0 else plan.then[i-1].when
				var action: Dictionary = actors[i]
				var resolved_step := _resolve(action,WHEN[start] if i else "on_cast",_triggers(plan,i),i)
				resolved.append({"part":i+1,"from":from,"when":start,"if":action.only_when,"actor":action.actor,
					"motion":resolved_step.path if resolved_step.path!="" else action.actor,"toward":resolved_step.target,
					"foes":action.foes,"hero":action.hero,"copies":p.copies,"traits":action.traits})
		profiles[profile] = {"recharge_ticks":built.draft.cast.cooldown,"parts":bodies}
		if built.has("reduction"): profiles[profile].amounts = built.reduction
	if profiles.is_empty(): return problem
	return {"profiles":profiles,"resolved":resolved}
