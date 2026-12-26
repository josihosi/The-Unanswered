extends RefCounted
## Relate the requested interaction to the compiled dependency graph. A
## companion and a separately cast damaging pulse do not prove an attack
## from that companion. No player text enters this code.
const C := preload("res://scripts/spells/SpellContract.gd")
const Options := preload("res://scripts/spells/SpellOptions.gd")
const CARRIERS := ["any","player","companion","projectile","field","melee"]
const TRIGGERS := ["any","cast","hurt","weapon_hit","contact","hit","chance_hit","delay","periodic","return","expiry","defeat","destroyed",
	"block","enemy_wall","body_wall","approaching","retreating","still","moving","distance","hit_streak","landing","pickup","source_near","source_clear"]
const ACTIONS := ["move_player","backtrack","exchange","barrier","veil","heal","retrieve","intercept","damage",
	"burn","slow","stun","capture","push","pull","panic","fear","charm","shrink","transfigure","spawn_companion","create_field",
	"leave_trail","fire_projectile","melee","orbit","home","return","grow","accelerate","link",
	"same_foe","another_foe","handoff","refill"]
const KINDS := {"actor":"companion","zone":"field","shot":"projectile","blade":"melee"}
const CAUSES := {"contact":"contact","hit":"contact","timer":"delay","return":"return","expire":"expiry",
	"death":"defeat","destroyed":"destroyed","phase":"block","absorb":"block","catch":"block",
	"slam":"enemy_wall","wall":"body_wall","land":"landing","reclaim":"pickup","cast":"cast"}
const TIPS := {
	"melee":"Use a sweep, thrust or closing_sweep. For a blade swung by a moving emitter, react from it and attach to source.",
	"orbit":"To stay in orbit as movement changes, use a single form. To adjust the orbit continuously use widen_on_move or tighten_on_move.",
	"veil":"Give a fixed disk at your feet or a follow_owner disk the veil utility. A few ordinary foes pursue your last visible position while you stay inside. Contact and shots still hurt.",
	"shrink":"For a temporary size change use shrink on a paid hit. It halves an ordinary foe’s size and speed and suppresses attacks. Highest HP is not a boss restriction.",
	"transfigure":"Choose transfigure on touch. The changed foe temporarily takes the hitting form's drawing, cannot move or attack and keeps its HP. Use a separate figure for the transforming part.",
	"same_foe":"For a follow-up that can hit only the original victim use a reaction on_hit, aim same_foe, homing or fixed, and a real contact effect. Lost targets are not replaced.",
	"another_foe":"For a secondary form which must hit a different enemy use on_hit, aim another_foe and homing. Each transfer excludes previous recipients.",
	"handoff":"To pass a single object between distinct enemies, choose projectile or companion path relay, touch with 2-4 hits. The same object pauses on each. on_last_hit can emit a finishing field.",
	"move_player":"Utility on a body: dash (aim away, movement or cursor), glide (48 ticks along aim), recoil (opposite aim), exchange or backtrack. A moving body alone never transports its owner.",
	"backtrack":"Use the backtrack utility for player movement. Retrace is for an object's path.",
	"exchange":"Exchange utility swaps the player with an ordinary enemy.",
	"barrier":"Barrier is finite protection for the player, even on a passive body.",
	"refill":"Use refill_barrier alone. Each real pickup replenishes a depleted shield by up to 4 HP while it lasts. No separate retrieval needed.",
	"heal":"Restore heals the owner. Drain must physically return after a paid hit.",
	"retrieve":"Retrieve collects materials. Pull moves enemies only.",
	"intercept":"Intercept catches shots with a disk field or companion.",
	"damage":"Choose damage explicitly in effects. Element and visuals alone do nothing.",
	"burn":"Choose burn in effects for real continuing damage. Ember is only an affinity.",
	"slow":"Choose slow in effects. Frost alone does not affect speed.",
	"charm":"Charm changes sides briefly. It includes a possible allied hit.",
	"capture":"A companion with capture holds a foe until release.",
	"spawn_companion":"Choose companion, with its own contact or a reaction it triggers.",
	"create_field":"Create a disk field or ring with a contact or utility. Fixed stays where created.",
	"leave_trail":"A moving trail senses along its path. To leave separate pools use timed drops of fixed fields.",
	"fire_projectile":"Use a projectile with contact effects and an appropriate launch direction.",
	"grow":"Ramp radius on a disk field, moving projectile or companion. Use reach for a sweep or thrust. Pick the event which enlarges it.",
	"distance_gain":"For gradual growth while travelling, choose moving projectile or companion and ramp on distance. It gains one level per 72 px of actual flight.",
	"hit_streak":"Use a single sweep or thrust with ramp on hit_streak, stat reach. It extends on success and resets on miss.",
	"moving_orbit":"Choose widen_on_move or tighten_on_move to change the same orbit as the player moves and stops. Avoid separate conditional casts.",
	"accelerate":"Ramp speed on a moving form for gains across casts. Wall gain is per flight.",
	"home":"Homing pursues foes. Follow_owner never pursues them.",
	"homing":"Homing pursues a foe. Use guidance for highest or lowest HP or a locked target.",
	"return":"For a changing path use straight, then dwell at a chosen age, then return before expiry. For a simple trip choose return.",
	"repeat_victim":"Choose repeat with 2+ hits. Attach a fixed form to victim_only for repeated hits that stay with one foe.",
	"enemy_bounce":"Bounce redirects from an enemy after a successful hit. Give it at least two hits.",
	"wall_bounce":"Use walls on a straight disk with at least one reflection. Enemy bounce cannot bounce off a wall.",
	"world_change":"The world cannot be edited or sensed for lighting. Use actual positions, motion, wall distance, temporary fields, links or companions, and disclose the substitution.",
	"inventory_change":"Inventory cannot be created or rewound. Retrieve moves existing pickups to the player. Backtrack moves only the player.",
	"permanent":"Use lasting forms with timed reactions or auto recast. All effects are temporary.",
	"custom_audio":"Only quiet, chime or crack. Use a cue for the visible action and disclose missing sound.",
	"link":"Connect at least two live copies. A passive node must participate in the connection."
}
const HOW := {
	"pickup":"Use on_reclaim for a child granted when you recover a fixed or landed object. The parent disappears.",
	"source_near":"Use only_if source_near on create to test for any foe within 96px of the emitter.",
	"source_clear":"Use only_if source_clear on create to require no foes within 96px of the emitter, not the hero.",
	"landing":"Use path lob or fall with an on_land reaction, independent of touching a foe.",
	"periodic":"drop_three or drop_five emits at intervals along the parent's path. Repeat is repeated contact, not repeated creation.",
	"delay":"Delay in ticks before launch, or after_half_second to let the parent appear first.",
	"contact":"Use on_touch for a body triggered by contact. A direct contact also qualifies.",
	"hit":"on_hit reacts once per successful hit of its parent. A passive sensor only supports on_touch.",
	"chance_hit":"Use sometimes_on_hit after an actual payment. A seeded cast choice instead changes the whole attack.",
	"return":"Use on_return with real return motion, or ramp on return for future launches.",
	"defeat":"Use on_defeat after damage. A kill is not an ordinary contact.",
	"destroyed":"Use vitality and on_destroyed for actual loss of companion HP.",
	"block":"Use on_first_block on a barrier or interceptor, or ramp on absorb or catch.",
	"enemy_wall":"Use push or pull and then on_slam, when a displaced foe reaches the boundary.",
	"body_wall":"Use walls on a straight path and then on_wall.",
	"approaching":"Use only_if approaching on create or hit.",
	"retreating":"Use only_if retreating on create or hit."
}

static func schema() -> Dictionary:
	return C._list(C._object({"via":C._enum(CARRIERS),"when":C._enum(TRIGGERS),"outcome":C._enum(ACTIONS)}),2,0)

static func hints(plan: Dictionary) -> Array:
	var advice := []
	if "damage" in plan.get("avoid",[]):
		advice.append("No damage includes burn, drain and attacks by charmed foes. Use movement, control, shielding or collection. Do not retry excluded effects.")
	for need in plan.get("interactions",[]):
		var verb: String = need.outcome
		if need.via in ["companion","melee","projectile","field"]:
			var link := ""
			if verb in ["fire_projectile","create_field","leave_trail","melee","spawn_companion"]:
				link = "For "+need.via+" → "+verb+", give each its own form. Emit the child from its parent on the requested trigger. Independent on_cast forms do not prove this link."
			elif _contact_result(verb):
				link = "Make the "+need.via+" itself apply "+verb+" on contact, or emit the hitting form from it."
			if link!="" and link not in advice: advice.append(link)
		var text: String = TIPS.get(verb,"")
		if text=="" and verb in ["stun","push","pull","panic","fear"]: text = "Select "+verb+" in contact effects."
		if text!="" and text not in advice: advice.append(text)
		if HOW.has(need.when) and HOW[need.when] not in advice: advice.append(HOW[need.when])
	for key in plan.get("essentials",[]):
		if TIPS.has(key) and TIPS[key] not in advice: advice.append(TIPS[key])
	return advice.slice(0,6)

static func limits(d: Dictionary, missing: Array) -> Array:
	# Only concise, mechanically provable facts for an explicit compromise.
	var facts := []
	if "world_change" in missing and d.rules.any(func(r):return r.get("condition")=="near_wall"):
		facts.append("near_wall")
	if "inventory_change" in missing and d.bodies.any(func(b):return b.get("utility",{}).get("kind")=="backtrack"):
		facts.append("path_only")
	return facts

static func _triggers(r: Dictionary, out: Array) -> void:
	if CAUSES.has(r.event): out.append(CAUSES[r.event])
	if r.event=="hit": out.append("chance_hit" if r.has("one_in") else "hit")
	if r.get("condition","") in TRIGGERS: out.append(r.condition)
	if r.delay>0 or r.event=="timer": out.append("delay")
	if r.repeat>1 or (r.policy=="interval" and r.each>1): out.append("periodic")

static func _origins(d: Dictionary) -> Dictionary:
	var created := {}
	var sources := {}
	for rule in d.rules:
		for a in rule.actions:
			if a.kind in ["create","convert","link"]: created[a.body] = rule
			if a.kind=="apply": sources[-a.payload] = rule.source
	return {"made":created,"effects":sources}

static func _contact_result(verb: String) -> bool:
	return verb in ["burn","stun","push","pull","damage","slow","charm","fear","panic","capture","shrink","transfigure"]

static func _supports(d: Dictionary, id: int, need: Dictionary, proof: Dictionary, lineage: Dictionary) -> bool:
	var b: Dictionary = d.bodies[id-1]
	if not proof.is_empty() and not proof.seen.has(id): return false
	var verb: String = need.outcome
	var triggers := ["any"]
	var carriers := ["any",KINDS.get(b.kind,"")]
	var current := id
	var immediate := true
	# Compact forms have a single creator. Follow its actual ancestry, even
	# across a paid hit or death receipt. A sibling cannot lend its tags.
	for depth in 5:
		if current<=0 or not lineage.made.has(current): break
		var creation: Dictionary = lineage.made[current]
		if immediate:
			_triggers(creation,triggers)
			# A primary form can be launched by the player. A child of a
			# field or familiar is launched by that form, not by the hero.
			if current==id and creation.source==0 and creation.event=="cast":
				carriers.append("player")
			if creation.event=="cast" and d.cast.trigger in ["hurt","weapon_hit"]: triggers.append(d.cast.trigger)
			immediate = creation.event=="spawn" and creation.delay==0
		current = lineage.effects.get(creation.source,creation.source)
		if current>0 and current<=d.bodies.size(): carriers.append(KINDS.get(d.bodies[current-1].kind,""))
	var u: String = b.get("utility",{}).get("kind","")
	if b.has("flight") and _contact_result(verb): triggers.append("landing")
	var path: String = b.get("path",{}).get("kind","")
	var observed: Dictionary = proof.get("evidence",{})
	var applies := false
	var witness := ""
	match verb:
		"same_foe","another_foe","handoff":
			applies = b.has("handoff") if verb=="handoff" else b.get("recipient")==verb
			if applies: triggers.append("hit")
			witness = verb
		"spawn_companion": applies = b.kind=="actor"
		"create_field": applies = b.kind=="zone" and b.shape.kind in ["disk","annulus"]
		"leave_trail": applies = b.get("shape",{}).get("kind")=="strip"
		"fire_projectile": applies = b.kind=="shot"
		"melee": applies = b.kind=="blade"
		"orbit":
			applies = path=="orbit"
			if b.has("orbit_shift") and need.when in ["still","moving"]:
				triggers.append(need.when)
				witness = "moving_orbit"
		"home":
			applies = Options.seeks(b)
			witness = "homing"
		"return":
			applies = Options.returns(b)
			witness = "return"
		"link": applies = b.kind=="link"
		"grow","accelerate":
			applies = b.has("ramp") and (b.ramp.stat in ["radius","reach"] if verb=="grow" else b.ramp.stat=="speed")
			if applies:
				triggers.append(CAUSES.get(b.ramp.on,b.ramp.on))
				if b.ramp.on=="distance": triggers.append("moving")
				if b.ramp.on=="hit_streak": triggers.append("hit")
				witness = verb
		"barrier","veil","move_player","exchange","backtrack","retrieve","heal","refill":
			applies = (u in Options.Utility.DRIVES or u in ["exchange","backtrack"]) if verb=="move_player" else (u==("restore" if verb=="heal" else verb))
			if u=="refill_barrier" and verb in ["barrier","refill","retrieve"]: applies = true
			if applies:
				carriers.append("player")
				witness = {"barrier":"absorb","restore":"heal"}.get(u,u)
				if u=="refill_barrier":
					witness = "absorb" if verb=="barrier" else verb
					if verb=="refill": triggers.append("block")
	if applies and need.via in carriers and need.when in triggers:
		if witness=="" or proof.is_empty() or observed.has(str(id)+"."+witness): return true
	for rule in d.rules:
		if rule.source!=id: continue
		var active := triggers.duplicate()
		_triggers(rule,active)
		# The contact's own paid payload constitutes a hit. A sensor which
		# merely creates another form still only witnesses contact.
		if rule.event=="contact" and rule.actions.any(func(a):return a.kind=="apply"):
			active.append("hit")
		if need.when not in active: continue
		if verb=="intercept" and rule.event=="catch" and need.via in carriers:
			if proof.is_empty() or observed.has(str(id)+".catch"): return true
		for a in rule.actions:
			if verb=="heal" and a.kind=="settle" and (need.via in carriers or need.via=="player"):
				if proof.is_empty() or observed.has(str(id)+".settle_"+str(a.channel)): return true
			if a.kind!="apply" or need.via not in carriers: continue
			for effect in d.payloads[a.payload-1].effects:
				var name: String = "capture" if effect.kind=="hold" else effect.kind
				if need.when=="landing" and b.has("flight") and not proof.is_empty() and not observed.has(str(-a.payload)+".landing_hit"): continue
				if name==verb and (proof.is_empty() or observed.has(str(-a.payload)+"."+effect.kind)): return true
	return false

static func missing(d: Dictionary, intent: Dictionary, proof := {}) -> Array:
	var wanted: Array = intent.get("interactions",[])
	if wanted.is_empty(): return []
	var lineage := _origins(d)
	var out := []
	for need in wanted:
		var matched := false
		for i in d.bodies.size():
			if _supports(d,i+1,need,proof,lineage):
				matched = true
				break
		if not matched: out.append(need)
	return out
