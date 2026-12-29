extends RefCounted
## Pure, closed presentation classifier. It receives game-accepted priced
## action facts or the actual canonical graph, never wish text, raw provider
## calls, prose reasoning, identifiers, arguments, or private transcripts.
const CARRIERS:={"projectile":"projectile","shot":"projectile","familiar":"familiar","actor":"familiar","area":"field","zone":"field","expanding_ring":"field","surrounding_ring":"field","trail":"field","sweep":"blade","thrust":"blade","closing_pair":"blade","blade":"blade","linked_pair":"other","link":"other","point":"other","retrace":"other"}
const MOTIONS:={"fly":"straight","line":"straight","straight":"straight","fly_pause_return":"straight","place_ahead":"fixed","seek":"seek","homing":"seek","seek_and_return":"seek","sortie":"seek","pass_between_foes":"seek","bounce_between_foes":"seek","rebound":"seek","orbit_hero":"orbit","orbit_foe":"orbit","orbit_parent":"orbit","fly_into_orbit":"orbit","orbit":"orbit","reverse_orbit":"orbit","figure_eight":"orbit","ellipse":"orbit","spiral_out":"orbit","spiral":"orbit","widen_when_running":"orbit","tighten_when_running":"orbit","follow_behind":"follow","follow":"follow","follow_owner":"follow","wear_on_hero":"follow","ride_parent":"follow","stick_to_foe":"follow","stay_here":"fixed","fixed":"fixed","arena_center":"fixed","place_at_target":"fixed","leave_until_recovered":"fixed","sweep":"other","thrust":"other","closing_pair":"other","swing":"other"}
const TRIGGERS:=["auto","invoke","hurt","weapon_hit","start_walking","stop_walking"]
const EFFECT_ORDER:=["damage","venom","fire","shock","control","heal","guard","other"]

static func empty()->Dictionary:
	return {"stage":"unknown","carrier":"","motion":"","effect":"","trigger":"","cooldown":0}

static func _add(values:Array,value:String)->void:
	if value!="" and value not in values:values.append(value)

static func _effect(name:String,element:String="")->String:
	if name=="shock" or (name=="damage" and element=="storm"):return "shock"
	if name=="poison" or (name=="burn" and element=="venom"):return "venom"
	if name in ["ignite","burn"]:return "fire"
	if name in ["hurt","damage"]:return "damage"
	if name in ["heal","heal_inside","heal_helper","restore","sanctuary","mend","steal_life_on_return","drain"]:return "heal"
	if name in ["protect","repair_shield_with_loot","shield_nearest","shield_farthest","barrier","refill_barrier","guard_helper","catch_shots","intercept","hide","veil"]:return "guard"
	if name in ["soak","slow","stun","fear","panic","charm","shrink","transfigure","hold","capture","push","pull","push_along_aim","push_away_from_me","fling_randomly","knock_away","pull_here","scare_away","fear_this_object","fight_for_me","transform","carry_enemy","chase_this_actor","lure"]:return "control"
	if name in ["collect_loot","retrieve","dash_toward","move_opposite","glide_toward","move_to_safety","steer_with_input","pull_me_to_hit_enemy","retrace_my_steps","swap_positions","dash","recoil","glide","steer","grapple","evade","backtrack","exchange","mark","threshold","convert"]:return "other"
	return ""

static func _finish(result:Dictionary,carriers:Array,motions:Array,effects:Array,stage:String)->Dictionary:
	result.carrier="multi" if carriers.size()>1 else (carriers[0] if not carriers.is_empty() else "")
	if not carriers.is_empty():result.carriers=carriers.duplicate()
	# Primary movement is a readable anchor. A reactive trigger remains
	# separately explicit; it does not erase the actual movement category.
	result.motion=motions[0] if not motions.is_empty() else ""
	if result.motion=="" and result.trigger in ["hurt","weapon_hit","start_walking","stop_walking"]:result.motion="reactive"
	result.effect="mixed" if effects.size()>1 else (effects[0] if not effects.is_empty() else "")
	if not effects.is_empty():
		# Additional semantic labels are a fixed ordered subset of closed
		# categories; this is not a displayed model-generated string.
		result.effects=EFFECT_ORDER.filter(func(k):return k in effects)
	if result.carrier!="" or result.motion!="" or result.effect!="" or result.trigger!="":
		result.stage=stage
	return result

static func proposed(rows:Array,trigger:String)->Dictionary:
	var result:=empty()
	if trigger in TRIGGERS:result.trigger=trigger
	var carriers:Array=[]
	var motions:Array=[]
	var effects:Array=[]
	for row in rows:
		if not row is Dictionary:continue
		_add(carriers,CARRIERS.get(row.get("actor",""),""))
		var path:String=row.get("motion","")
		_add(motions,MOTIONS.get(path,"other" if not path.is_empty() else ""))
		for effect in row.get("foes",[]):_add(effects,_effect(effect))
		_add(effects,_effect(row.get("hero","")))
	return _finish(result,carriers,motions,effects,"proposed")

static func from_graph(graph:Dictionary,stage:String)->Dictionary:
	var result:=empty()
	var cast:Dictionary=graph.get("cast",{})
	if cast.get("trigger","") in TRIGGERS:result.trigger=cast.trigger
	# Uncompiled definitions may have a tentative timing or quote.
	if stage in ["checking","tested","offered"]:result.cooldown=clampi(int(cast.get("cooldown",0)),0,3600)
	var carriers:Array=[]
	var motions:Array=[]
	var effects:Array=[]
	var bodies:Array=graph.get("bodies",[])
	for i in bodies.size():
		var body:Dictionary=bodies[i]
		_add(carriers,CARRIERS.get(body.get("kind",""),""))
		var path:String=body.get("path",{}).get("kind","")
		# A fixed local path may move with its attached frame. Do not
		# tell players that a following ward is a stationary field.
		if path=="fixed":
			var frames:Dictionary={}
			for rule in graph.get("rules",[]):
				for action in rule.get("actions",[]):
					if (action.get("kind")=="create" and action.get("body")==i+1) or (action.get("kind")=="anchor" and rule.get("source")==i+1):
						frames[action.get("frame","world")]=true
			if frames.size()>1:path="other"
			elif frames.has("owner") or frames.has("subject") or frames.has("target") or frames.has("source"):path="follow"
			elif frames.is_empty() and stage=="proposed":path=""
		elif body.has("flight") or (path=="rebound" and body.path.get("turn",0)==0):path="other"
		_add(motions,MOTIONS.get(path,"other" if not path.is_empty() else ""))
		_add(effects,_effect(body.get("utility",{}).get("kind","")))
	for payload in graph.get("payloads",[]):
		for effect in payload.get("effects",[]):_add(effects,_effect(effect.get("kind",""),payload.get("element","")))
		if payload.get("leech",0)>0:_add(effects,"heal")
	for rule in graph.get("rules",[]):
		if rule.get("event")=="catch":_add(effects,"guard")
		for action in rule.get("actions",[]):
			if action.get("kind")=="convert":_add(effects,"other")
	return _finish(result,carriers,motions,effects,stage)
