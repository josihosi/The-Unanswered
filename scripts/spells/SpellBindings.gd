extends RefCounted
## A signature is a typed constraint on one part. The sketch fixes a small
## number of physical relationships before any incidental choices. Compose
## fills in the rest. No words, spell names or player input are used here.
const C := preload("res://scripts/spells/SpellContract.gd")
const Options := preload("res://scripts/spells/SpellOptions.gd")
const Utility := preload("res://scripts/spells/SpellUtility.gd")

# Entries describe single physical operations, not whole weapons.
const PATHS := {
	"handoff":"relay","return":"return","orbit":"orbit","follow_owner":"follow_behind",
	"expand_moving":"widen_on_move","contract_moving":"tighten_on_move"
}
const RAMPS := {
	"grow_in_flight":["distance","radius"],"reach_until_miss":["hit_streak","reach"],
	"faster_on_return":["return","speed"],"grow_on_block":["absorb","radius"]
}
const AFTER := {
	"on_pickup":"on_reclaim","from_emitter":"on_spawn",
	"after_landing":"on_land","after_touch":"on_touch","after_hit":"on_hit","after_final_hit":"on_last_hit",
	"after_kill":"on_defeat","after_block":"on_first_block","after_break":"on_destroyed",
	"emitted_along_path":"drop_three","after_return":"on_return"
}
const EXTRA := ["same_foe","another_foe","highest_hp","refill","switch_with_movement","row_ahead","column","fall_from_above","arc_to_aim","close_inward","pull_pair","recoil","glide"]
const HINTS := {
	"on_pickup":"Reaction to the player recovering a fixed or landed parent. Leave and walk back to it. No delay.",
	"from_emitter":"Reaction. The parent is a visible emitter that produces this part on appearing. Give the two distinct artwork.",
	"recoil":"Push the player opposite the attack. Pick the attack's real aim, not the recoil direction. Do not add backtrack.",
	"glide":"Carry the player along aim for 48 ticks. Use a non-melee part. No damage immunity.",
	"close_inward":"Two blades sweep inward to meet at the end. Use closing_sweep, touch, and no placement offset.",
	"pull_pair":"Use one fixed field, aim between_foes, with pull. It draws two nearby ordinary foes toward their shared midpoint.",
	"after_landing":"Reaction. Give the parent lob or fall. Child appears once at the landing point, even on empty ground.",
	"row_ahead":"2–3 copies shoulder to shoulder 60 px along aim. Try follow_owner, fixed or straight.",
	"column":"2–3 copies 44 px apart along aim. Choose follow_owner with backward aim to trail behind you.",
	"fall_from_above":"Disk projectile, field or companion descends above a foe or cursor. Contact on landing. No attachment.",
	"arc_to_aim":"Disk projectile, field or companion rises then lands at cursor or chosen target. Contact on landing. No attachment.",
	"handoff":"Projectile or companion. Choose touch with 2–4 hits. Pauses, then passes to an unvisited enemy. No repeated victim.",
	"return":"Projectile, companion or field. Travels outward then physically returns to you.",
	"orbit":"Orbit the player. Multiple copies stay in the same orbit.",
	"follow_owner":"A mobile form follows you from behind.",
	"expand_moving":"The same orbit expands as you run and closes as you stop. No condition needed.",
	"contract_moving":"The same orbit closes as you run and widens as you stop. No condition needed.",
	"grow_in_flight":"A moving projectile, companion or disk gains radius every 72 px it travels. Use touch.",
	"reach_until_miss":"A single sweep or thrust. Successful strikes extend the next attack until a miss.",
	"faster_on_return":"A mobile form. Every successful return makes the next flight faster.",
	"grow_on_block":"A disk field. Give it a barrier or intercept, and real contact or shot interception for the larger area.",
	"same_foe":"Reaction only. After a paid hit, only that victim can receive this part's contact. Choose homing or fixed.",
	"another_foe":"Reaction only. After a paid hit, exclude that victim. Use a homing projectile or companion.",
	"highest_hp":"A homing, lob or fall part aims for the foe with most HP, including ordinary foes. No boss condition needed.",
	"refill":"Protection shrinks with damage and refills on real pickups. Leave utility empty. Prefer lasting.",
	"switch_with_movement":"Two separate on_cast parts. One requires moving, the other standing still.",
	"after_touch":"Contact sensor fires even without effects. Choose a passive or active parent.",
	"after_hit":"Parent needs a contact effect. Fires once for each successful hit.",
	"after_final_hit":"Parent needs a contact effect. Fires only after the declared number of hits.",
	"after_kill":"Parent must deal damage or burn. Activates only on its own kill.",
	"after_block":"Parent needs barrier, refill_barrier or intercept. Fires after first real block.",
	"after_break":"Use vitality on the parent familiar. Fires after it loses its last HP.",
	"emitted_along_path":"Choose a moving parent. Part is emitted three times along that path. Fixed fields stay behind.",
	"after_return":"Parent needs a return path. Fires only when it reaches the player."
}

static func schema() -> Dictionary:
	return C._list(C._object({"part":C._enum([1,2,3,4]),"rule":C._enum(PATHS.keys()+RAMPS.keys()+AFTER.keys()+EXTRA)}),4,0)

static func instructions(locks: Array) -> Array:
	var result := []
	for lock in locks:
		result.append("Part %d · %s. "%[lock.part,lock.rule]+HINTS[lock.rule])
	return result

static func _option(p: Dictionary, item: Dictionary, family := []) -> bool:
	for i in p.options.size():
		if p.options[i].kind==item.kind or p.options[i].kind in family:
			p.options[i] = item
			return true
	if p.options.size()>=6: return false
	p.options.append(item)
	return true

static func _motion(p: Dictionary, path: String) -> void:
	if not p.form.has("path"): return
	p.form.path = path

static func _ramp(p: Dictionary, rule: String) -> void:
	var pair: Array = RAMPS[rule]
	if rule=="grow_in_flight":
		if p.form.kind not in ["projectile","companion","field"]: return
		if p.form.path not in ["straight","homing","bounce","homing_bounce","return","seek_return","relay"]: p.form.path = "straight"
	if rule=="reach_until_miss" and p.form.kind not in ["thrust","sweep"]: return
	if rule=="faster_on_return":
		if not p.form.has("path"): return
		if p.form.path not in ["return","seek_return"]: p.form.path = "return"
	if rule=="grow_on_block":
		if p.form.kind!="field": return
		if p.contact.kind=="intercept" and p.options.any(func(o):return o.kind in ["barrier","refill_barrier","guard_helper"]):
			pair = ["block","radius"]
		elif p.contact.kind=="intercept": pair = ["catch","radius"]
		elif not p.options.any(func(o):return o.kind in ["barrier","refill_barrier","guard_helper"]):
			if not _option(p,{"kind":"barrier","hp":8},Utility.ACTIONS): return
	var levels := 3
	for o in p.options:
		if o.kind=="ramp": levels = o.levels
	_option(p,{"kind":"ramp","on":pair[0],"stat":pair[1],"levels":levels})

const CARRIERS := {"projectile":["projectile","retrace"],"field":["field","ring","trail"],
	"melee":["sweep","closing_sweep","thrust"],"companion":["companion"]}
const OUTPUTS := {"fire_projectile":["projectile"],"melee":["sweep","closing_sweep","thrust"],
	"leave_trail":["trail"],"create_field":["field","ring"],"spawn_companion":["companion"]}
const CAUSAL := {"any":"on_spawn","cast":"on_spawn","hit":"on_hit","contact":"on_touch",
	"periodic":"drop_three","expiry":"on_expiry","defeat":"on_defeat","return":"on_return",
	"destroyed":"on_destroyed","block":"on_first_block","landing":"on_land","pickup":"on_reclaim"}
const IMPACT := ["damage","slow","burn","stun","fear","charm","panic","shrink","transfigure","push","pull"]
const HARD := ["stun","fear","charm","panic","shrink","transfigure"]

# Materialize a typed contact on its sole matching carrier. Do not guess
# between bodies, replace another effect, change an alternative, or infer a
# physical behavior from a name, color or text.
static func enact(behavior: Dictionary, plan: Dictionary) -> Array:
	var parts := [behavior.main]
	for r in behavior.reactions: parts.append(r.part)
	if behavior.main.options.any(func(o):return o.kind=="choice"): return []
	var applied := []
	var avoid: Array = plan.get("avoid",[])
	for need in plan.get("interactions",[]):
		if not CARRIERS.has(need.via): continue
		var candidates := []
		for i in parts.size():
			if parts[i].form.kind in CARRIERS[need.via]: candidates.append(i)
		if candidates.size()!=1: continue
		var parent: int = candidates[0]
		var p: Dictionary = parts[parent]
		var verb: String = need.outcome
		if verb in IMPACT and need.when in ["contact","hit"]:
			if "damage" in avoid and verb in ["damage","burn","charm"]: continue
			if parts.any(func(part):return verb in part.contact.get("effects",[])): continue
			if p.contact.kind=="passive":
				p.contact = {"kind":"touch","hits":1,"effects":[verb],"element":"neutral"}
			elif p.contact.kind in ["touch","repeat"] and p.contact.effects.size()<3:
				if verb in HARD and p.contact.effects.any(func(k):return k in HARD): continue
				if verb in ["push","pull"] and p.contact.effects.any(func(k):return k in ["push","pull"]): continue
				p.contact.effects.append(verb)
			else: continue
			applied.append({"part":parent+1,"effect":verb,"via":need.via})
		elif OUTPUTS.has(verb) and CAUSAL.has(need.when) and p.form.kind not in OUTPUTS[verb]:
			# A stated emitter plus one independent child referencing it
			# has one legal edge. Preserve all selected parts.
			var matches := []
			for i in behavior.reactions.size():
				var r: Dictionary = behavior.reactions[i]
				if r.part.form.kind not in OUTPUTS[verb] or (0 if r.from=="main" else i)!=parent: continue
				if r.when=="on_cast" and not r.part.options.any(func(o):return o.kind=="only_if"):
					matches.append(i)
			if matches.size()!=1: continue
			var index: int = matches[0]
			if plan.get("signature",[]).any(func(lock):return lock.part==index+2 and AFTER.has(lock.rule)): continue
			var r: Dictionary = behavior.reactions[index]
			r.when = CAUSAL[need.when]
			applied.append({"part":index+2,"trigger":r.when,"via":need.via})
	return applied

# Bind only the named part and operation. Incompatibilities remain visible as
# missing requirements. No unnamed parts, damage, cooldowns or targets added.
static func bind(behavior: Dictionary, locks: Array) -> Array:
	var parts := [behavior.main]
	for r in behavior.reactions: parts.append(r.part)
	var applied := []
	for lock in locks:
		var i: int = lock.part-1
		if i>=parts.size(): continue
		var p: Dictionary = parts[i]
		var k: String = lock.rule
		var r: Dictionary = {} if i==0 else behavior.reactions[i-1]
		var was := p.duplicate(true)
		var trigger: String = r.get("when","")
		if PATHS.has(k):
			if k=="handoff":
				if p.form.kind not in ["projectile","companion"] or p.contact.kind not in ["touch","repeat"]: continue
				p.contact.hits = maxi(2,p.contact.hits)
			if k=="return" and p.form.get("path")=="seek_return": continue
			if k=="orbit" and p.form.get("path") in ["reverse_orbit","widen_on_move","tighten_on_move"]: continue
			_motion(p,PATHS[k])
		elif RAMPS.has(k): _ramp(p,k)
		elif AFTER.has(k):
			if i==0: continue
			if k=="emitted_along_path" and trigger=="drop_five": continue
			r.when = AFTER[k]
		elif k in ["same_foe","another_foe"]:
			if i==0: continue
			if trigger not in ["on_hit","on_last_hit","on_touch","on_second_hit","on_third_hit","on_fourth_hit","on_slam","sometimes_on_hit"]:
				r.when = "on_hit"
			p.aim = k
		elif k=="close_inward" and p.form.kind in ["sweep","thrust","closing_sweep"]:
			p.form.kind = "closing_sweep"
			p.copies = 2
		elif k=="pull_pair" and p.form.kind=="field" and p.contact.kind in ["touch","repeat"] and "pull" in p.contact.effects:
			p.aim = "between_foes"
			p.copies = 1
			p.form.path = "fixed"
			p.contact.kind = "touch"
			p.contact.hits = 2
		elif k in ["row_ahead","column"]:
			if p.form.get("path","fixed") not in ["straight","fixed","follow_owner","homing"]: continue
			if _option(p,{"kind":"placement","offset":60,"spacing":"row" if k=="row_ahead" else "column"}):
				p.copies = maxi(2,p.copies)
		elif k in ["fall_from_above","arc_to_aim"]:
			if p.form.kind not in ["field","projectile","companion"]: continue
			p.form.path = "fall" if k=="fall_from_above" else "lob"
			if p.aim not in ["nearest","cursor","strongest","same_foe","another_foe"]: p.aim = "cursor"
			p.options = p.options.filter(func(o):return o.kind!="guidance")
		elif k=="highest_hp":
			p.aim = "strongest"
			if p.form.get("path") in ["homing","seek_return","homing_bounce","relay"]:
				_option(p,{"kind":"guidance","order":"strongest","contact":"locked"})
		elif k in ["glide","recoil"]:
			var distance := 120
			for o in p.options:
				if o.kind in Utility.DRIVES or o.kind=="backtrack": distance = o.distance
			_option(p,{"kind":k,"distance":distance},Utility.ACTIONS)
		elif k=="refill":
			if not p.options.any(func(o):return o.kind=="refill_barrier"):
				_option(p,{"kind":"refill_barrier","hp":8,"radius":160,"limit":2},Utility.ACTIONS)
		elif k=="switch_with_movement" and i+1<parts.size() and behavior.reactions[i].when=="on_cast":
			_option(p,{"kind":"only_if","on":"create","test":"moving"})
			_option(parts[i+1],{"kind":"only_if","on":"create","test":"still"})
		if was!=p or r.get("when","")!=trigger: applied.append(lock)
	return applied

static func _creator(d: Dictionary, part: int) -> Dictionary:
	for r in d.rules:
		for a in r.actions:
			if a.get("body")==part and a.kind in ["create","convert"]: return r
	return {}

static func _matches(d: Dictionary, lock: Dictionary, proof: Dictionary) -> bool:
	var id: int = lock.part
	if id>d.bodies.size() or (not proof.is_empty() and not proof.seen.has(id)): return false
	var b: Dictionary = d.bodies[id-1]
	var r := _creator(d,id)
	if r.is_empty(): return false
	var k: String = lock.rule
	var path: String = b.get("path",{}).get("kind","")
	var witness := ""
	if AFTER.has(k):
		var event: String = {"on_pickup":"reclaim","from_emitter":"spawn","after_landing":"land","after_touch":"contact","after_hit":"hit","after_final_hit":"hit",
			"after_kill":"death","after_block":"absorb","after_break":"destroyed",
			"emitted_along_path":"timer","after_return":"return"}[k]
		if k=="after_block" and r.event=="phase": event = "phase"
		if r.source==0 or r.event!=event: return false
		if k=="after_final_hit":
			if r.source>=0: return false
			for parent in d.rules:
				if parent.actions.any(func(a):return a.get("payload")==-r.source):
					if r.get("hit_number",1)!=parent.each: return false
		if k=="emitted_along_path":
			if r.repeat<2: return false
			witness = "moving_emission"
	elif RAMPS.has(k):
		var ramp: Dictionary = b.get("ramp",{})
		var pair: Array = RAMPS[k]
		if ramp.get("stat")!=pair[1]: return false
		if ramp.on!=pair[0] and not (k=="grow_on_block" and (ramp.on=="block" or
				(ramp.on=="catch" and b.get("utility",{}).get("kind") not in ["barrier","refill_barrier","guard_helper"]))): return false
		witness = {"grow_in_flight":"distance_gain","reach_until_miss":"hit_streak",
			"grow_on_block":"grow_on_"+("absorb" if ramp.on=="block" else str(ramp.on)),"faster_on_return":"accelerate"}[k]
	else:
		match k:
			"glide","recoil":
				if b.get("utility",{}).get("kind")!=k: return false
				witness = k
			"refill":
				if b.get("utility",{}).get("kind")!="refill_barrier": return false
				witness = "refill"
			"handoff":
				if not b.has("handoff"): return false
				witness = "handoff"
			"same_foe","another_foe":
				if b.get("recipient")!=k: return false
				witness = k
			"close_inward":
				if not b.has("hinge"): return false
				witness = "hinge"
			"pull_pair":
				if not b.has("pair_center"): return false
				var paired := false
				for rule in d.rules:
					if rule.source!=id or rule.event!="contact" or rule.each<2: continue
					for a in rule.actions:
						if a.kind=="apply" and d.payloads[a.payload-1].effects.any(func(f):return f.kind=="pull"): paired = true
				if not paired: return false
				witness = "converged"
			"row_ahead","column":
				witness = "row" if k=="row_ahead" else "column"
				if b.get("layout")!=witness or (k=="row_ahead" and r.actions[0].get("offset",0)<36): return false
			"fall_from_above","arc_to_aim":
				witness = "fall" if k=="fall_from_above" else "lob"
				if b.get("flight")!=witness: return false
			"highest_hp":
				if b.has("flight"):
					if r.actions[0].get("heading")!="strongest": return false
				elif b.get("guidance",{}).get("order")!="strongest" or b.guidance.contact!="locked": return false
				witness = "ranked_hit"
			"expand_moving","contract_moving":
				if b.get("orbit_shift")!=("out" if k=="expand_moving" else "in"): return false
				witness = "widen_running" if k=="expand_moving" else "narrow_running"
			"return":
				if not Options.returns(b): return false
				witness = "return"
			"orbit":
				if path!="orbit": return false
				witness = "orbit_arc"
			"follow_owner":
				if path!="follow" and not (path=="fixed" and r.actions[0].get("frame")=="owner"): return false
				witness = "follow_motion"
			"switch_with_movement":
				var other := _creator(d,id+1)
				if r.event!="cast" or other.get("event")!="cast": return false
				if r.get("condition")!="moving" or other.get("condition")!="still": return false
				# Opposite dynamic orbits do not implement one consistent
				# change. Both respond to later starts/stops in their lifetime.
				if b.has("orbit_shift") and d.bodies[id].get("orbit_shift",b.orbit_shift)!=b.orbit_shift: return false
				if not proof.is_empty() and not proof.seen.has(id+1): return false
			_: return false
	return witness=="" or proof.is_empty() or proof.evidence.has(str(id)+"."+witness)

static func missing(d: Dictionary, intent: Dictionary, proof := {}) -> Array:
	var result := []
	for lock in intent.get("signature",[]):
		if not _matches(d,lock,proof): result.append(lock)
	return result
