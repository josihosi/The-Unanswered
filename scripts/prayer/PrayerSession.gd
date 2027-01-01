extends Node
## Visit-local state machine. Provider traffic exists only between submit() or retry_delivery()
## and a terminal reply, explicit cancellation, visit exit or deadline.
signal changed
signal focus_requested(place: String)
signal trials_completed(count: int)
# The optional integration runner observes only closed status codes. No text,
# function arguments, correlation IDs or raw envelopes enter this signal.
signal decision_complete(operation: String, outcome: String)
signal constraints_checked(facts: Dictionary)
signal action_preview(facts: Dictionary)
signal wish_read(facts: Dictionary)

const Weave := preload("res://scripts/prayer/Weave.gd")
const Reading := preload("res://scripts/spells/WishTerms.gd")
const Measure := preload("res://scripts/spells/WishMeasure.gd")

const Waves := preload("res://scripts/WaveManager.gd")
const Adapter := preload("res://scripts/prayer/ModelAdapter.gd")
const Luna := preload("res://scripts/prayer/LunaAdapter.gd")
const C := preload("res://scripts/spells/SpellContract.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
const Worker := preload("res://scripts/spells/BalanceWorker.gd")
const Book := preload("res://scripts/spells/Grimoire.gd")
const Upgrades := preload("res://scripts/spells/UpgradeDraft.gd")
const Automatic := preload("res://scripts/prayer/CampaignAutomatic.gd")
const RitualFacts:=preload("res://scripts/prayer/PrayerRitualFacts.gd")
var _campaign_omissions:Array=[]

func _automatic_campaign()->bool:
	return book!=null and book.loadout_mode and not book.authored_enabled

const Design := preload("res://scripts/prayer/DesignTools.gd")
const Evidence := preload("res://scripts/spells/SpellEvidence.gd")
const TURN_MSEC := 240000
const CALL_MSEC := 42000
const FIRST := 1000
const REPLY := 240
const WAIT := ["composing","checking"]
var provider: Adapter
var book: Book
var phase := "closed"
var mode := "new"
var notice := ""
var axis := ""
var initial := ""
var latest := ""
var draft := {}
var offers := []
var _offer_origins := []
var _offer_plans := []
var _offer_bindings := []
var _active_binding := {}
var _plan := {}
var _adjustment := {}
var _limitation := ""
var selected := -1
var reviewing := false
var attempt := 0
var turn := 0
var round_index := 0
var revision := 0
var decisions := 0
var accepted := 0
var repairs := 0
var totals := {"input_tokens":0,"output_tokens":0}
var metered_requests := 0
var turn_limit := C.MAX_DECISIONS
var cause := ""
var last_edit := ""
var _run := -1
var _visit := -1
var _next_wave := 0
var _ticket := {}
var _dispatch_queued := false
var _used := {}
var _transcript := []
var _context := {}
var _legal := []
var _page := "parts"
var _sections := []
var _worker := Worker.new()
var _reported_trials := 0
var _verdict := {}
var _ritual_facts:Dictionary={}
var _ritual_tested_art:Dictionary={}
var _start_draft := {}
var _deadline := 0
var _turn_deadline := 0
var _previous_phase := ""
var _previous_mode := "new"
var _previous_axis := ""
var _resume := {}
var _evidence := []
var _pending_change := ""
var _answered := []
var _answers := {}
var _requirements := {}
var _checked_gaps := {}
var _read_before_design := false
var _advanced := ""
var _reading := {}
var _source := ""
var _attempted_fix := false
var _rejected_edit := false
var _retained := {}
var _wish_calls := 0
var _last_input := ""
var _balance_only := false
var _language := "en"

func _ready() -> void:
	if provider == null: configure(Luna.new())
	set_process(false)

func provider_access_allowed() -> bool:
	if provider==null:return false
	if book==null or not book.loadout_mode:return true
	# No real provider requests from authored practice. An explicitly
	# flagged deterministic test transport remains available to native
	# proof fixtures, never to the ordinary campaign UI.
	if provider.capabilities().get("test_double",false):return GameManager.explicit_fidelity_test()
	return not book.authored_enabled

# A null service keeps the legacy wire unchanged.
var _observation_service: RefCounted

func configure(next: Adapter) -> void:
	_observation_service = null
	if ProjectSettings.get_setting("prayer/observed_trials_enabled",false)==true:
		_observation_service=load("res://scripts/prayer/ContactObservations.gd").new()
	if provider != null:
		if phase in WAIT: cancel()
		provider.completed.disconnect(_complete)
		provider.cancel({})
		provider.queue_free()
	provider = next
	if not provider_access_allowed() and provider.enabled:provider.set_enabled(false)
	if _resume.get("delivery",false):
		# A different transport cannot issue an earlier provider's draft.
		_new_intent()
		mode = "new"
		notice = "CANCELLED"
	_resume.erase("evidence")
	totals = {"input_tokens":0,"output_tokens":0}
	metered_requests = 0
	add_child(provider)
	provider.completed.connect(_complete)
	changed.emit()

func enable(value: bool) -> void:
	if value and not provider_access_allowed():return
	if provider.enabled==value: return
	if phase in WAIT: cancel()
	provider.set_enabled(value)
	if not _resume.get("delivery",false): _resume.erase("evidence")
	changed.emit()

func enter(authority: Book, wave: int, language: String) -> void:
	if phase!="closed": close()
	book = authority
	if not provider_access_allowed() and provider.enabled:provider.set_enabled(false)
	_run = book.run
	_visit = book.visit
	_next_wave = wave
	phase = "ready"
	mode = "new"
	_language = language
	turn = 0
	revision = 0
	notice = ""
	axis = ""
	changed.emit()

func _current() -> bool:
	return book != null and book.open and book.run==_run and book.visit==_visit and phase!="closed"

func prepare_upgrade(authority: Book) -> void:
	if phase!="closed": return
	var context := authority.prepare_context()
	if context.is_empty(): return
	_worker.submit({},{"prepare":context})
	set_process(true)

func _invalidate(preserve_checks := false) -> void:
	var active := _ticket
	_ticket = {}
	_dispatch_queued = false
	attempt += 1
	_deadline = 0
	if not preserve_checks: _worker.cancel()
	if provider != null and not active.is_empty(): provider.cancel(active)
	_verdict = {}

func close() -> void:
	phase = "closed"
	_invalidate()
	_run = -1
	_visit = -1
	_clear_turn()
	_new_intent()
	draft = {}
	offers.clear()
	_offer_origins.clear()
	_offer_plans.clear()
	_offer_bindings.clear()
	_active_binding={}
	selected = -1
	reviewing = false
	notice = ""
	axis = ""
	changed.emit()

func _exit_tree() -> void:
	close()
	_worker.shutdown()

func _new_intent(plan := {}) -> void:
	_campaign_omissions=plan.get("campaign_omissions",[]).duplicate()
	_reading = {}
	_source = ""
	_read_before_design = false
	_wish_calls = 0
	_requirements = {}
	_last_input = ""
	_resume = {}
	initial = ""
	latest = ""
	if not plan.is_empty(): _lock_intent(plan)

func _lock_intent(plan: Dictionary) -> void:
	# An editing turn may add exclusions. Only a fresh wish or choosing a
	# different card resets them. Do not derive them from the latest words.
	var avoid: Array = _requirements.get("avoid",[]).duplicate()
	for key in plan.get("avoid",[]):
		if key not in avoid: avoid.append(key)
	_requirements = {"essentials":plan.get("essentials",[]).duplicate(),"avoid":avoid}
	_protect()
	if plan.has("actions"): _requirements.actions = plan.actions.duplicate(true)
	if not plan.get("interactions",[]).is_empty(): _requirements.interactions = plan.interactions.duplicate(true)
	if not plan.get("signature",[]).is_empty(): _requirements.signature = plan.signature.duplicate(true)

func _protect() -> void:
	if _reading.is_empty(): return
	var protected: Array = _requirements.get("avoid",[]).duplicate()
	for key in _reading.facts.avoid:
		if key not in protected: protected.append(key)
	_requirements.avoid = protected
	_requirements.emphasis = _reading.facts.outline

func _clear_turn() -> void:
	# Presentation state belongs only to this turn, never to an old wish.
	_ritual_facts={}
	_ritual_tested_art={}
	_retained = {}
	_attempted_fix = false
	_rejected_edit = false
	_advanced = ""
	_plan = {}
	_adjustment = {}
	_checked_gaps = {}
	_limitation = ""
	_context = {}
	_transcript = []
	_legal = []
	_sections = []
	_used = {}
	_start_draft = {}
	_evidence = []
	_pending_change = ""
	_answered = []
	_answers = {}

func _save_draft() -> void:
	# The next player submission is a new Responses conversation. Carry only
	# the accepted graph, edit origin and a bounded local proof of handle use.
	_resume = {"draft":draft.duplicate(true),"base":_start_draft,"evidence":_evidence,
		"page":_page,"plan":_plan,"change":_pending_change,"answered":_answered,"answers":_answers}

static func filter_controls(value: String) -> String:
	var out := ""
	for i in mini(value.length(),4096):
		var cp := value.unicode_at(i)
		if cp in [9,10,13]:
			out += " "
			continue
		if cp<32 or cp in [127,0x061c,0xfeff] or (cp>=128 and cp<=159) or (cp>=0x200b and cp<=0x200f) \
			or (cp>=0x202a and cp<=0x202e) or (cp>=0x2060 and cp<=0x206f): continue
		out += value[i]
	return out

static func clean(value: String) -> String:
	return filter_controls(value).strip_edges()

func retry_text() -> String:
	return _last_input if phase=="failed" else ""

func limit() -> int:
	return REPLY if mode in ["counter","reply","continue"] else FIRST

func pick_mode(value: String) -> bool:
	if not _current() or book.settled or phase in WAIT: return false
	if value=="reshape" and book.equipped==null: return false
	if value=="counter" and selected<0: return false
	if book.loadout_mode and value=="counter" and not _binding_valid(_selected_binding()): return false
	if not value in ["new","reshape","counter"]: return false
	mode = value
	_new_intent(_offer_plans[selected] if value=="counter" else (book.design if value=="reshape" else {}))
	notice = ""
	axis = ""
	reviewing = value=="counter"
	phase = "offered" if reviewing else "ready"
	changed.emit()
	return true

func select(index: int) -> bool:
	if not _current() or phase in WAIT or book.settled or index<0 or index>=offers.size(): return false
	if book.loadout_mode and (index>=_offer_bindings.size() or not _binding_valid(_offer_bindings[index])): return false
	selected = index
	reviewing = true
	_new_intent(_offer_plans[index])
	axis = ""
	mode = "counter"
	phase = "offered"
	notice = ""
	changed.emit()
	return true

# The comparison history outlives a refusal or a new request. A saved
# selection becomes actionable only after deliberately opening it again.
func showing_offer() -> bool:
	return phase=="offered" and selected>=0 and selected<offers.size()

func previous_wish() -> String:
	return _offer_origins[selected] if reviewing and showing_offer() else ""

func current_offer() -> Dictionary:
	return offers[selected] if selected>=0 and selected<offers.size() else {}

# Presentation-only: show categories known from actual accepted game
# decisions, an actual pending compiled candidate, or an issued offer.
# A tested candidate can persist during the final comparison in THIS turn.
# No raw arguments, wish words, provider reasoning or stale prior artwork.
func _cinematic_spell():
	if phase=="checking" and not _ticket.is_empty():
		var edit:Dictionary=_verdict.get("edit",{})
		return edit.get("review") if _balance_only else edit.get("spell")
	if showing_offer():return current_offer().get("spell")
	return null

func cinematic_facts()->Dictionary:
	if not _current() or not _automatic_campaign():return RitualFacts.empty()
	var spell=_cinematic_spell()
	if spell!=null:return RitualFacts.from_graph(spell.data.effective,"offered" if showing_offer() else "checking")
	if phase=="composing" and not _ritual_facts.is_empty():return _ritual_facts.duplicate(true)
	return RitualFacts.empty()

func cinematic_art() -> Dictionary:
	if not _current():return {}
	var spell=_cinematic_spell()
	if spell==null:
		if phase=="composing" and _ritual_facts.get("stage","")=="tested":return _ritual_tested_art
		return {}
	var art:Array=spell.data.get("art",[])
	return art[0] if not art.is_empty() else {}

func _remember_ritual(name:String,result:Dictionary,feedback:Dictionary)->void:
	if not _automatic_campaign():return
	if not result.ok:
		# A rejected or superseded candidate cannot remain represented as a
		# current proposal. Wait for fresh accepted evidence.
		_ritual_facts={}
		_ritual_tested_art={}
		return
	if name in Design.REVIEW and result.has("review") and feedback.get("simulation",{}).get("ok",false) and feedback.simulation.samples==12:
		var candidate=result.review
		_ritual_facts=RitualFacts.from_graph(candidate.data.effective,"tested")
		var art:Array=candidate.data.get("art",[])
		_ritual_tested_art=art[0] if not art.is_empty() else {}
	elif not feedback.get("resolved",[]).is_empty():
		_ritual_facts=RitualFacts.proposed(feedback.resolved,_plan.get("trigger",""))
		_ritual_tested_art={}
	elif name in ["set_cast","precision_cast","define_bodies","define_payloads","add_rules","copy_ability","replace_node"]:
		_ritual_facts=RitualFacts.from_graph(result.get("draft",{}),"proposed")
		_ritual_tested_art={}

# A provider's editing mode is not the player's binding transaction.
# Snapshot the intended action and selected slot before a wish is dispatched;
# comparisons, clarifications and delivery retries keep that exact intent.
func _selected_binding() -> Dictionary:
	return _offer_bindings[selected] if selected>=0 and selected<_offer_bindings.size() else {}

func _binding_valid(intent:Dictionary) -> bool:
	return not intent.is_empty() and intent.get("stamp",[])==book._stamp() and intent.get("slot",-1)==book.selected_slot and intent.get("price",-1)==book.binding_price()

# The exact current wallet and binding quote are checked before spending
# provider calls, not merely when the eventual offer is accepted. A pending
# wish keeps its captured quote across clarifications/revisions/retries.
# Independent authored purchases and free earned blessings use other paths.
func request_affordability() -> Dictionary:
	var available:=int(GameManager.player_stats.get("materials",0))
	if book==null or not book.loadout_mode:
		return {"status":"ready","price":0,"available":available,"shortfall":0}
	var price:int=book.binding_price()
	var intent:Dictionary={}
	var needs_intent:=false
	if phase in WAIT or mode in ["reply","continue"]:
		intent=_active_binding
		needs_intent=true
	elif mode=="counter":
		intent=_selected_binding()
		needs_intent=true
	var shortfall:=maxi(0,price-available)
	var state:="ready"
	if needs_intent and not _binding_valid(intent):state="stale"
	elif shortfall>0:state="unaffordable"
	return {"status":state,"price":price,"available":available,"shortfall":shortfall}

func can_afford_request() -> bool:
	return request_affordability().status=="ready"

func _affordability_failure() -> String:
	var status:String=request_affordability().status
	if status=="stale":return "STALE"
	if status=="unaffordable":return "UNAFFORDABLE"
	return ""

func _capture_binding() -> bool:
	if not book.loadout_mode: return true
	match mode:
		"new","reshape":
			_active_binding={"stamp":book._stamp(),"slot":book.selected_slot,
				"replace":mode=="reshape" or book.needs_replacement(),"price":book.binding_price()}
		"counter": _active_binding=_selected_binding()
		"reply","continue": pass
		_: return false
	return _binding_valid(_active_binding)

func _remember_binding() -> void:
	_offer_bindings.append(_active_binding.duplicate(true))

func can_commit_offer() -> bool:
	if not book.loadout_mode:return true
	if not _binding_valid(_selected_binding()):return false
	if not book.authored_enabled and showing_offer():return book.can_bind_attack(current_offer().id,requires_replacement())
	return true

func requires_replacement() -> bool:
	if not book.loadout_mode: return book.equipped!=null
	return _selected_binding().get("replace",false)

func replacement_slot() -> int:
	return int(_selected_binding().get("slot",-1))

func can_select_loadout() -> bool:
	if not _current() or phase in WAIT or showing_offer(): return false
	if book.settled: return phase in ["upgrading","choosing"]
	return mode not in ["reply","continue"]

func _base() -> Dictionary:
	if mode=="reshape" and book.equipped!=null: return book.equipped.data.source.duplicate(true)
	if mode=="counter" and selected>=0: return offers[selected].spell.data.source.duplicate(true)
	if mode in ["continue","reply"] and not _resume.is_empty(): return _resume.draft.duplicate(true)
	return Compiler.blank()

func _previous_launch(compact: bool) -> Dictionary:
	if book.history.is_empty(): return {}
	var previous: Dictionary = book.history.spell.data
	var info := {"handle":1,"eligible":previous.copy_id=="" and previous.get("choice",{}).is_empty(),"art_count":previous.art.size()}
	# A new composition needs the prior result, not a second graph with
	# overlapping IDs. Only a precision edit can transform that graph.
	if compact:
		info.forms = previous.effective.bodies.map(func(b):return [b.kind,b.get("path",{}).get("kind","fixed")])
		info.effects = previous.effective.payloads.map(func(p):return [p.element,p.effects.map(func(e):return e.kind)])
		info.trigger = previous.trigger
		info.cooldown = previous.cooldown
	else:
		for key in ["bodies","payloads","rules","channels"]: info[key] = previous.effective[key]
	return info

# Read the same roster that spawns enemies. A useful specialist may be
# dormant next wave even if its condition did work in the test arena.
static func wave_limits(d: Dictionary, wave: int) -> Array:
	var limits := []
	var boss := Waves._find_boss_def(wave)
	if boss.is_empty() and d.rules.any(func(r):return r.get("condition")=="boss"):
		limits.append("no_boss")
	if boss.get("ability")!="shoot" and d.rules.any(func(r):return r.event=="catch"):
		limits.append("no_shots")
	return limits

func _snapshot() -> Dictionary:
	var current := {}
	var editing: Dictionary = _plan.duplicate(true) if _page=="design" else draft
	if _page=="design":
		for k in ["execution","profiles","retune","trial","observations","reading"]:
			editing.erase(k)
	if book.equipped!=null:
		var equipped := book.equipped.data
		current = {"trigger":equipped.trigger,"cooldown":equipped.cooldown,"upgrades":equipped.upgrades,
			"power":equipped.bounds.power,"budget":equipped.bounds.budget}
	return {"wish":initial,"latest":latest,"mode":mode,"clarification_axis":axis,"language":_language,
		"editing":editing,"equipped":current,"previous_launch":_previous_launch(_page=="design"),
		"last_wave":book.last_wave,
		"next_wave":_next_wave,"boss":_next_wave in Waves.BOSS_WAVES,
		"incoming_enemy_shots":Waves._find_boss_def(_next_wave).get("ability")=="shoot","rules":C.RULES,"decision_limit":turn_limit,
		"pending_change":_pending_change if mode in ["reply","continue"] else "",
		"answered_axes":_answered.duplicate(),"previous_answers":_answers.duplicate()}

func calls_left() -> int:
	var new_edit := mode=="counter" and phase=="offered" and selected>=0
	return provider.remaining(C.MAX_DECISIONS if new_edit else maxi(0,C.MAX_DECISIONS-_wish_calls))

func awaiting_delivery() -> bool:
	return mode=="continue" and phase=="failed" and _resume.get("delivery",false)

func submit(raw: String) -> bool:
	# A request for a change is never interpreted as consent to resend
	# an earlier proposal. The panel presents a separate New wish action.
	if awaiting_delivery(): return false
	return _begin(raw,false)

func retry_delivery() -> bool:
	if not awaiting_delivery(): return false
	return _begin("",true)

func _begin(raw: String, delivery: bool) -> bool:
	if not _current() or phase in WAIT or book.settled or not provider_access_allowed(): return false
	var affordability:=_affordability_failure()
	if affordability!="":
		notice=affordability
		changed.emit()
		return false
	var text := clean(raw)
	if not delivery and (text=="" or text.length()>limit() or raw.length()>4096):
		notice = "LENGTH"
		changed.emit()
		return false
	if not provider.enabled or not provider.capabilities().configured:
		notice = "UNAVAILABLE"
		changed.emit()
		return false
	var counter := mode=="counter" and selected>=0 and phase=="offered"
	turn_limit = calls_left()
	if turn_limit==0:
		notice = "ALLOWANCE"
		cause = "REQUEST_LIMIT"
		changed.emit()
		return false
	if Time.get_ticks_msec()<provider.capabilities().get("retry_at",0):
		notice = "BUSY"
		changed.emit()
		return false
	# Prevent a pasted credential or private key block from becoming a wish.
	if text.contains("-----BEGIN ") or text.contains("sk-proj-") or text.contains("Bearer "):
		notice = "PRIVATE"
		changed.emit()
		return false
	var base := _base()
	if mode=="counter" and selected<0 or mode=="reshape" and book.equipped==null: return false
	if not _capture_binding():
		notice="STALE"
		changed.emit()
		return false
	if counter: _new_intent(_offer_plans[selected])
	_previous_phase = phase
	_previous_mode = mode
	_previous_axis = axis
	_invalidate()
	_clear_turn()
	turn += 1
	round_index = 0
	decisions = 0
	accepted = 0
	repairs = 0
	cause = ""
	last_edit = ""
	if mode=="counter" and selected>=0: initial = _offer_origins[selected]
	if mode in ["new","reshape"] or initial=="":
		initial = text
		latest = ""
	elif not delivery: latest = text
	if not delivery: _last_input = text
	draft = base
	_start_draft = base.duplicate(true)
	if mode=="counter" and selected>=0: _plan = _offer_plans[selected].duplicate(true)
	elif mode=="reshape": _plan = book.design.duplicate(true)
	if mode in ["counter","reshape"]:
		# Keep the accepted behavior and player constraints. A correction
		# belongs to the old reading and its part map, never the next edit.
		for key in ["assigned","observations","reading","direct","weave","transfers","alternative","editable",
				"relation","addition","regroup","trial","amended","retune","repair_once","retry_fit"]:
			_plan.erase(key)
	# A precision card can carry restrictions without a compact action plan.
	_page = "design" if _plan.has("figure") or draft.cast.is_empty() else "edit"
	if mode=="counter": _pending_change = text
	if mode in ["reply","continue"] and not _resume.is_empty():
		_page = _resume.page
		_plan = _resume.get("plan",{}).duplicate(true)
		_start_draft = _resume.base
		_pending_change = _resume.change
		_answered = _resume.answered.duplicate()
		_answers = _resume.answers.duplicate()
		_evidence = _resume.get("evidence",[]).duplicate()
		if delivery:
			_requirements = _resume.requirements.duplicate(true)
			_checked_gaps = _resume.outstanding.duplicate(true)
		for item in _evidence: _used[item.id] = true
		if axis!="" and axis not in _answered: _answered.append(axis)
	if mode in ["new","reshape","counter"] or _source=="":
		_source = initial+(" "+latest if latest!="" else "")
		_reading = {}
		_read_before_design = provider.needs_reading()
	_context = _snapshot()
	if not _reading.is_empty(): _context.locked = _reading
	if not _requirements.is_empty(): _context.requirements = _requirements.duplicate(true)
	# Keep at most one short answer per closed axis, only while a draft is
	# being edited. A follow-up cannot erase an earlier design choice.
	if mode=="reply" and axis!="": _answers[axis] = text
	phase = "composing"
	notice = ""
	axis = ""
	_turn_deadline = Time.get_ticks_msec()+TURN_MSEC
	set_process(true)
	_next()
	return true

func _make_ticket() -> Dictionary:
	return {"run":_run,"visit":_visit,"turn":turn,"attempt":attempt,"round":round_index,
		"revision":revision,"provider":provider.generation}

func _resuming_trial() -> bool:
	return mode=="continue" and _resume.get("delivery",false) and _plan.has("observations") and draft!=_start_draft

func _surface(left: int) -> Dictionary:
	if _resuming_trial():
		# A delivery retry only compares and presents the already tested
		# version. Further creative changes belong to a player revision.
		return {"names":["offer","decline"],"sections":[]}
	if _adjustment.get("direct",false) and left>=3:
		var names := ["accept_adjustment","decline"]
		if not _adjustment.get("repeated",false): names.insert(1,"weave")
		return {"names":names,"sections":[]}
	if _read_before_design and _reading.is_empty():
		if _advanced=="" and _plan.is_empty() and _page=="design" and mode in ["new","reply","continue"] and provider.starts_direct():
			if left<3: return {"names":["ask","decline"],"sections":[]}
			return {"names":["weave","expert","decline"],"sections":[]}
		return {"names":["read_wish","decline"],"sections":[]}
	if _page=="design":
		if _plan.get("direct",false):
			var options := []
			if _plan.has("trial") and _plan.has("behavior"):
				options.append("offer")
			elif left>=2 and not _plan.profiles.is_empty():
				options.append("illustrate")
			if not _attempted_fix and not _plan.get("amended",false) and left>=3:
				if not _plan.has("editable") or not _plan.editable.is_empty(): options.append("change_part")
				if _plan.has("alternative"): options.append("replace_parts")
				# Before illustration leave room to re-test the original
				# drawing if the proposed sequence cannot be demonstrated.
				if (left>=4 or "offer" in options) and not Weave.links(_plan).is_empty():
					options.append("change_link")
				if (left>=4 or "offer" in options) and not Weave.group_options(_plan).is_empty():
					options.append("change_group")
			if options.is_empty() and not _plan.profiles.is_empty() and left>=3: options.append("ask")
			options.append("decline")
			return {"names":options,"sections":[]}
		if not _adjustment.is_empty() and left>=3 and _plan.is_empty():
			# Only the very next decision can adopt an uncommitted suggestion.
			if _adjustment.get("connections",false) and left>=4:
				return {"names":["advanced_tools","accept_adjustment","decline"],"sections":[]}
			if not _reading.is_empty() and (repairs>=3 or left==3 or _adjustment.get("repeated",false)):
				return {"names":["accept_adjustment","decline"],"sections":[]}
			return {"names":["accept_adjustment","sketch_action","decline"],"sections":[]}
		var revising := mode in ["reply","continue"] and accepted==0
		# A no-op repair cannot invalidate a previously tested composition
		# in the same wish. An unchanged prior card is still not an edit.
		var tested_actions := _plan.has("actions") and _plan.has("behavior") and _plan.has("trial")
		var edited: bool = _start_draft!=draft and (tested_actions or _limitation!="UNCHANGED" or _plan.get("repair_once",false) or _plan.get("retry_fit",false))
		var surface := Design.surface(_plan,edited,left,_limitation,revising)
		# Once priced, an unsatisfactory profile still leaves a valid
		# drawing. Keep a compact correction beside the remaining profiles.
		if not _reading.is_empty() and _plan.has("actions") and not revising and "compose_action" in surface.names and "sketch_action" in surface.names:
			surface.names.erase("sketch_action")
			if not _plan.get("amended",false) and left>=3: surface.names.push_front("amend_action")
		# Keep unrelated, high-detail grammars off the familiar action path.
		# One explicit navigation choice opens either advanced editor.
		if not _reading.is_empty() and _plan.is_empty() and "sketch_action" in surface.names:
			if _advanced=="graph": return {"names":["sketch","ask","decline"],"sections":[]}
			if _advanced=="precision": return {"names":["precision_cast","ask","decline"],"sections":[]}
			surface.names.erase("precision_cast")
			surface.names.erase("sketch")
			if left>=4: surface.names.insert(1,"advanced_tools")
		if not _reading.is_empty() and not _attempted_fix and left>=3 and "offer" in surface.names and _plan.has("actions"):
			surface.names.push_front("amend_action")
		return surface
	var legal := Compiler.legal(draft,book.history)
	if "copy_ability" in legal and not Evidence.difference(book.history.spell.data.effective,
			{"avoid":_requirements.get("avoid",[])}).conflicts.is_empty(): legal.erase("copy_ability")
	if not _start_draft.cast.is_empty() and _start_draft==draft: legal.erase("present")
	if "present" in legal:
		var preview := Compiler.compile(draft,false,book.history,[],false)
		if not preview.get("open",[]).is_empty(): legal.erase("present")
	if left<=1: legal = legal.filter(func(tool):return tool in ["ask","decline","present"])
	var surface := C.surface(legal,_page,left)
	if "draw_sprite" in surface.names: surface.names.push_front("draw_figure")
	return surface

func _history() -> Array:
	# The protocol is stateless. Never replay stale invalid edits as
	# exemplars. Keep the latest error with its call, plus the complete
	# accepted chain. Handles and request accounting remain visit-local.
	var history := []
	for i in _transcript.size():
		var item: Dictionary = _transcript[i]
		if item.feedback.ok or i==_transcript.size()-1 or (_reading.is_empty() and item.name!="weave"):
			var copy: Dictionary = item.duplicate(true)
			if (copy.name in Weave.NAMES or copy.name=="accept_adjustment" and copy.feedback.has("actors")) and copy.feedback.ok:
				var conversion:Array=copy.feedback.get("campaign_substitution",[])
				copy.feedback = Weave.compact(copy.name,copy.feedback)
				# Measurements belong to the currently retained tested proposal.
				if copy.feedback.has("observed_trials") and not _current_observation(copy.id,copy.feedback.observed_trials):
					copy.feedback.erase("observed_trials")
				if not conversion.is_empty(): copy.feedback.campaign_substitution=conversion
			history.append(copy)
	return history

func _current_observation(call_id:String, public:Dictionary)->bool:
	return _observation_service!=null and _observation_service.current(public,{
		"session":get_instance_id(),"ticket":_make_ticket(),"opening_sha":_source.sha256_text(),
		"call_id":call_id,"proposal":_plan.get("handle",0),"draft_sha":C.fingerprint(draft),
		"assignment":_plan.get("assigned",[])})

# Campaign context is host-owned, not a way to expand any spell's native
# grammar. Other equipped spells are independent; their internal handles
# remain private to those spells. Legacy/evaluator requests stay exact.
func _campaign_party() -> Dictionary:
	var equipped_slots:=book.all_spells()
	var summaries:=[]
	for i in equipped_slots.size():
		var spell:Compiler.Compiled=equipped_slots[i]
		summaries.append({"slot":i+1,"trigger":spell.data.trigger,"cooldown_ticks":spell.data.cooldown,
			"independent_attack":Book.attacking(spell)})
	return {"party":"One hero, no ordinary weapons. Each equipped prayer is an independent spell, not one shared cooldown. Design only one spell; its helpers and handles belong to that spell.",
		"slot_capacity":Book.SLOT_LIMIT,"equipped_slots":summaries,"selected_slot":book.selected_slot+1 if not equipped_slots.is_empty() else 0,
		"operation":mode,"binding_action":"replace_selected" if _active_binding.get("replace",false) else "append",
		"binding":"New prayers fill an open slot; replacing a full slot or reshaping a selected slot requires player confirmation.",
		"weapon_hit":"Only actual positive enemy HP loss from another non-weapon_hit prayer may activate this trigger; self-hits and reaction chains do not trigger it."}

func _next() -> void:
	_dispatch_queued = false
	if not _current() or phase!="composing" or not _ticket.is_empty(): return
	if not provider_access_allowed():
		_fail("CANCELLED")
		return
	var affordability:=_affordability_failure()
	if affordability!="":
		_fail(affordability)
		return
	if Time.get_ticks_msec()>=_turn_deadline:
		_fail("TIMEOUT")
		return
	if decisions>=turn_limit:
		_save_draft()
		mode = "continue"
		cause = "DECISION_LIMIT"
		_fail("ALLOWANCE")
		return
	var available := _surface(turn_limit-decisions)
	if turn_limit-decisions<2 or _answered.size()>=C.schema("ask").properties.axis.enum.size() or \
			("offer" in available.names and turn_limit-decisions<=2):
		available.names.erase("ask")
	round_index += 1
	decisions += 1
	_wish_calls += 1
	_ticket = _make_ticket()
	_deadline = mini(_turn_deadline,Time.get_ticks_msec()+CALL_MSEC)
	_legal = available.names
	_sections = available.sections
	var request := {"context":_context,"history":_history(),"sections":_sections,
		"design":_page=="design","handle":_plan.get("handle",0),"avoid":_requirements.get("avoid",[]),
		"parts":1+_plan.get("behavior",{}).get("reactions",[]).size()}
	if _resuming_trial() and not _plan.get("direct",false):
		request.context.tested_proposal = _plan.handle
		request.context.checked = _plan.observations
		request.context.outstanding = _resume.get("outstanding",{})
	if _adjustment.get("direct",false): request.direct_quote = true
	if "weave" in _legal or request.get("direct_quote",false):
		request.context = {"prayer":_source,"numbered_words":Reading.numbered(_source),"language":_language,
			"enemy_shots_this_wave":_context.incoming_enemy_shots}
		request.word_count = Reading.words(_source).size()
		if not _answers.is_empty(): request.context.previous_answers = _answers.duplicate()
		if not request.avoid.is_empty(): request.context.excluded = request.avoid
	elif "read_wish" in _legal:
		request.context = {"prayer":_source,"indexed_words":Reading.numbered(_source),"mode":mode,"language":_language}
		if not request.avoid.is_empty(): request.context.excluded = request.avoid
		request.word_count = Reading.words(_source).size()
	elif not _reading.is_empty():
		request.term_count = _reading.facts.essential.size()
	if _plan.get("direct",false):
		request.direct = true
		request.context = {"prayer":_source,"in_order":_reading.quotes,"language":_language,
			"enemy_shots_this_wave":_context.incoming_enemy_shots}
		if not _answers.is_empty(): request.context.previous_answers = _answers.duplicate()
		if _reading.has("uncited"): request.context.uncited = _reading.uncited
		if "change_link" in _legal:
			request.context.links = Weave.links(_plan)
			request.children = request.context.links.map(func(pair):return pair.child)
		if "change_group" in _legal:
			var menu := Weave.group_options(_plan)
			request.context.cast_starts = menu.cast_starts
			if not menu.detach_from_parent.is_empty(): request.context.detach_from_parent = menu.detach_from_parent
			request.groups = menu.groups
		if _plan.has("alternative"):
			request.context.substitute = {"changes":_plan.alternative.changes,"original_failure":_plan.alternative.original_failure,
				"original_to_current":_plan.assigned,"zero":"omitted"}
			if "change_part" in _legal: request.context.substitute.current_first = _plan.editable.first
		if _plan.has("trial"):
			request.context.tested_proposal = _plan.handle
			if mode=="continue":
				request.context.checked = _plan.observations
				request.context.actors = _plan.get("editable",_plan.weave)
	if "weave" in _legal or request.get("direct",false) or request.get("direct_quote",false):
		request.context.arena = {"wave":_context.next_wave,"boss":_context.boss,
			"party":"One hero, ordinary weapons, one spell slot. Bring other helpers in this same spell.",
			"time":"60 ticks/s. Automatic or triggered casts share a cooldown."}
	if book.loadout_mode:
		var campaign:=_campaign_party()
		request.context.campaign_loadout = campaign
		if _automatic_campaign(): request.context.campaign_loadout.activation_policy = Automatic.HINT
		if request.context.has("arena"):
			request.context.arena.party = campaign.party
			request.context.arena.time = "60 ticks/s. Each prayer has its own cooldown; its automatic or triggered casts share only that prayer's cooldown."
	if _plan.get("direct",false) or "compose_action" in _legal or "retune_action" in _legal or "amend_action" in _legal:
		request.parts = 1+_plan.actions.then.size()
		request.profiles = _plan.profiles.duplicate()
	if "accept_adjustment" in _legal: request.handle = _adjustment.number
	provider.submit(_ticket.duplicate(),request,_legal.duplicate())
	changed.emit()

func _complete(ticket: Dictionary, reply: Dictionary) -> void:
	if not _current() or phase!="composing" or _ticket.is_empty() or _ticket!=ticket: return
	if _ticket!=_make_ticket() or Time.get_ticks_msec()>=_deadline:
		_fail("TIMEOUT" if ticket.provider==provider.generation else "CANCELLED")
		return
	_ticket = {}
	var usage: Dictionary = reply.get("usage",{})
	for key in totals:
		totals[key] += usage.get(key,0)
	if usage.has("input_tokens") and usage.has("output_tokens"): metered_requests += 1
	# A reply already received may have incurred a call; preserve its
	# metering but do not process or dispatch another unaffordable wish.
	var affordability:=_affordability_failure()
	if affordability!="":
		_fail(affordability)
		return
	if reply.get("status")!="CALL":
		cause = reply.get("cause","PROVIDER")
		decision_complete.emit("",cause)
		_fail(reply.get("status","BAD_RESPONSE"))
		return
	if typeof(reply.get("id"))!=TYPE_STRING or reply.id=="" or _used.has(reply.id) or \
			not reply.get("name") in _legal or not reply.has("args"):
		cause = "REUSED_CALL" if _used.has(reply.get("id")) else "CALL_CONTRACT"
		decision_complete.emit("",cause)
		_fail("BAD_RESPONSE")
		return
	_used[reply.id] = true
	if _automatic_campaign():
		var normalized:=Automatic.normalize(reply.args)
		if normalized.has("code"):
			_feedback(reply,{"ok":false,"feedback":normalized.merged({"ok":false})})
			return
		reply=reply.duplicate(true)
		if not normalized.omissions.is_empty():reply.campaign_original=reply.args.duplicate(true)
		reply.args=normalized.args
		reply.campaign_normalized=normalized.omissions
	if reply.name=="read_wish":
		var reading := Reading.accept(reply.args,_source)
		if reading.has("code"):
			_feedback(reply,{"ok":false,"feedback":reading.merged({"ok":false})})
			return
		_reading = reading
		# A new edit may cite a different number of phrases. An unbound
		# clause searches the whole graph until explicitly assigned by an edit.
		if _plan.has("behavior"):
			_plan.assigned = reading.facts.essential.map(func(_term):return -1)
		_protect()
		if not _requirements.avoid.is_empty():
			_context.requirements = _requirements.duplicate(true)
			if _plan.has("behavior"): _plan.avoid = _requirements.avoid.duplicate()
		_context.locked = _reading
		wish_read.emit(reading.facts.duplicate(true))
		_feedback(reply,{"ok":true,"draft":draft,"feedback":{"ok":true,
			"notes":Reading.hints(reading.facts),"next":"Design now. The reading is locked. Preserve the exact requested relationships, even if a smaller substitute is necessary."}})
		return
	var comparison := []
	var args: Variant = reply.args
	if reply.name in ["offer","present"] and not _reading.is_empty():
		var count: int = _reading.facts.essential.size()
		if not args is Dictionary or not C._check(C._list(C._enum(Reading.ASSESSMENTS),count,count),args.get("comparison"),"comparison").is_empty():
			_feedback(reply,{"ok":false,"feedback":{"ok":false,"code":"COMPARISON","hint":"Compare once per original phrase. Use reading order."}})
			return
		comparison = args.comparison.duplicate()
		args = args.duplicate(true)
		args.erase("comparison")
	var pending := _adjustment
	_adjustment = {}
	if reply.name=="accept_adjustment":
		if pending.is_empty() or not Design.check(reply.name,pending.number,reply.args).is_empty():
			_feedback(reply,{"ok":false,"feedback":{"ok":false,"code":"STALE_ADJUSTMENT",
				"hint":"That change was not accepted. Start a corrected sketch_action."}})
			return
		if pending.get("direct",false):
			_reading = pending.staged.reading
			_protect()
			_context.locked = _reading
			wish_read.emit(_reading.facts.duplicate(true))
		_feedback(reply,pending.staged)
		return
	if reply.name in ["advanced_tools","expert"]:
		var error := C._check(Weave.schema("expert",{}),reply.args,"") if reply.name=="expert" else Design.check(reply.name,0,reply.args)
		if not error.is_empty():
			_feedback(reply,{"ok":false,"feedback":error.merged({"ok":false})})
			return
		_advanced = reply.args.editor
		_feedback(reply,{"ok":true,"draft":draft,"feedback":{"ok":true,"editor":_advanced}})
		return
	if reply.name=="browse":
		var err := C.validate("browse",reply.args)
		if err.is_empty() and reply.args.section not in _sections: err = {"code":"SECTION","allowed":_sections}
		if not err.is_empty():
			_feedback(reply,{"ok":false,"feedback":err.merged({"ok":false})})
			return
		_page = reply.args.section
		_feedback(reply,{"ok":true,"draft":draft,"feedback":{"ok":true,"section":_page}})
		return
	var prior_plan := _plan.merged(_requirements,true) if reply.name in ["sketch","sketch_action"] else _plan
	var direct_edit: bool = reply.name in ["change_part","change_link","change_group","replace_parts"]
	var correcting: bool = (direct_edit or reply.name=="amend_action") and _plan.has("behavior") and not _reading.is_empty() and _start_draft!=draft
	if correcting and not direct_edit: _attempted_fix = true
	var result: Dictionary
	if reply.name=="weave":
		result = Weave.start(args,_source,draft,_requirements,revision,book.history)
		if result.ok:
			_reading = result.reading
			_protect()
			_context.locked = _reading
			wish_read.emit(_reading.facts.duplicate(true))
	elif reply.name=="replace_parts":
		result = Weave.replace_parts(args,_plan,_reading,draft,_requirements,revision,book.history)
	elif reply.name=="change_part":
		result = Weave.change(args,_plan,_reading,draft,_requirements,revision,book.history)
	elif reply.name=="change_link":
		result = Weave.change_link(args,_plan,_reading,draft,_requirements,revision,book.history)
	elif reply.name=="change_group":
		result = Weave.change_group(args,_plan,_reading,draft,_requirements,revision,book.history)
	elif reply.name=="illustrate":
		result = Weave.illustrate(args,_plan,draft,revision,book.history)
	elif reply.name in ["sketch_action","amend_action"] and not _reading.is_empty():
		var consent := _wish_calls if _plan.is_empty() and turn_limit-decisions>=3 else 0
		result = Design.interpreted(draft,prior_plan,revision,reply.name,args,book.history,_reading.facts,consent)
	elif Design.DESCRIPTIONS.has(reply.name): result = Design.edit(draft,prior_plan,revision,reply.name,args,book.history)
	else: result = Compiler.edit(draft,reply.name,args,book.history)
	if direct_edit:
		# One accepted correction. A rejected transaction can be retried
		# once if the existing turn still covers a trial and an offer.
		_attempted_fix = result.ok or _rejected_edit or result.feedback.get("code")=="UNCHANGED"
		if not result.ok: _rejected_edit = true
	if result.ok and (correcting or reply.name in ["change_link","change_group","replace_parts"]):
		_retained = {"draft":draft,"plan":_plan,"requirements":_requirements.duplicate(true),"gaps":_checked_gaps,
			"evidence":_evidence.duplicate(true),"history_size":_transcript.size()}
	if not comparison.is_empty(): result.comparison = comparison
	if result.ok and result.has("terminal"):
		if result.terminal=="ask" and result.fact.axis in _answered:
			_feedback(reply,{"ok":false,"feedback":{"ok":false,"code":"ANSWERED_AXIS",
				"hint":"Already answered. Use the latest reply and saved answers. Offer the closest playable version."}})
			return
		decision_complete.emit(reply.name,"OK")
		var trade: bool = result.terminal=="decline" and result.fact.reason in ["unsupported","unaffordable"]
		var exhausted: bool = _resuming_trial() or (_plan.get("direct",false) and not _plan.has("behavior") and _plan.profiles.is_empty())
		if result.terminal=="ask" or (trade and not exhausted and "trade" not in _answered and decisions<turn_limit):
			_save_draft()
			axis = "trade" if trade else result.fact.axis
			phase = "clarify"
			mode = "reply"
		else:
			notice = "limited" if trade else result.fact.reason
			phase = "declined"
			mode = "new"
			_new_intent()
		_clear_turn()
		changed.emit()
		focus_requested.emit("editor")
		return
	if result.ok and reply.name in ["present","offer"] and not _start_draft.cast.is_empty():
		var previous := _start_draft.duplicate(true)
		if previous == result.draft:
			result = {"ok":false,"feedback":{"ok":false,"code":"UNCHANGED"}}
	if _automatic_campaign() and result.ok and (not Automatic.allowed_source(result.get("draft",{})) or (result.has("spell") and not Automatic.allowed_spell(result.spell)) or (result.has("review") and not Automatic.allowed_spell(result.review))):
		result={"ok":false,"feedback":{"ok":false,"code":"CAMPAIGN_AUTOMATIC","hint":Automatic.HINT}}
	if result.ok and (result.has("spell") or result.has("review")):
		phase = "checking"
		_balance_only = result.has("review")
		_verdict = {"call":reply,"edit":result}
		_ticket = _make_ticket()
		_deadline = _turn_deadline
		_worker.submit(_ticket,{"spell":result.review if _balance_only else result.spell,"prior":book.history})
		changed.emit()
		return
	_feedback(reply,result)

func _restore_checked() -> void:
	if _retained.is_empty(): return
	_plan = _retained.plan
	draft = _retained.draft
	_requirements = _retained.requirements
	_checked_gaps = _retained.gaps
	_evidence = _retained.evidence
	# Do not show an abandoned edit as another accepted graph. The caller
	# appends the failed trial and the restored handle. Costs stay charged.
	_transcript.resize(_retained.history_size)
	_retained = {}

func _feedback(reply: Dictionary, result: Dictionary) -> void:
	# A priced fallback can also be returned directly, without the common
	# trial dispatch. It may never silently restore a manual cast.
	if _automatic_campaign() and result.ok and not Automatic.allowed_source(result.get("draft",{})):
		result={"ok":false,"feedback":{"ok":false,"code":"CAMPAIGN_AUTOMATIC","hint":Automatic.HINT}}
	if _automatic_campaign() and result.ok:
		for item in reply.get("campaign_normalized",[]):
			if item not in _campaign_omissions: _campaign_omissions.append(item)
	var feedback: Dictionary = result.feedback.duplicate(true)
	if _automatic_campaign() and result.ok and not reply.get("campaign_normalized",[]).is_empty():
		feedback.campaign_substitution=reply.campaign_normalized
	if not result.ok and not _retained.is_empty() and reply.name in ["compose_action","illustrate"]:
		# A failed amendment cannot delete a previously priced, tested
		# alternative. Restore its original handles and reference chain.
		_restore_checked()
		var difference := feedback.get("difference",{}) as Dictionary
		if _plan.has("trial"):
			feedback = {"ok":false,"code":"KEPT_PROPOSAL","reason":feedback.get("code",""),
				"proposal":_plan.handle,"wish_check":_plan.get("observations",{}),
				"hint":"Use this retained proposal number. Offer the verified alternative with its original gaps."}
		else:
			feedback = {"ok":false,"code":"KEPT_DRAWING","reason":feedback.get("code",""),"drawing":_plan.handle,
				"hint":"The linked revision failed. Illustrate the original drawing with its original event and disclose the difference."}
		if not difference.is_empty(): feedback.difference = difference
	if result.ok:
		draft = result.draft
		_limitation = ""
		last_edit = reply.name
		if reply.name=="open_composer": _plan = result.plan
		elif reply.name not in ["quote","browse","read_wish","advanced_tools","expert"]:
			revision += 1
			accepted += 1
			_page = "logic" if not draft.bodies.is_empty() else "parts"
			# A group that filled the four-record limit may have a tail.
			# Keep the next declaration and payload tools in reach without
			# spending a decision on navigation between each full group.
			if reply.name=="define_bodies" and reply.args.bodies.size()==4 and draft.bodies.size()<C.LIMITS.bodies:
				_page = "parts"
			if reply.name=="replace_node": _page = "edit"
			if reply.name=="precision_cast": _context.previous_launch = _previous_launch(false)
			if result.has("plan"):
				_plan = result.plan
				if reply.name in ["sketch","sketch_action","accept_adjustment","amend_action","weave","change_part","change_link","change_group","replace_parts"]: _lock_intent(_plan)
				_page = "design"
			_record_evidence(reply,feedback)
	else:
		repairs += 1
		_limitation = feedback.get("code","")
		var priced: Variant = result.get("costed",reply.args)
		if reply.name=="sketch_action" and _plan.is_empty() and Design.check(reply.name,0,priced).is_empty():
			# A rejected sketch cannot grant mechanics, change the drawing
			# or lift a ban. Explicit exclusions survive corrections.
			var protected: Array = _requirements.get("avoid",[]).duplicate()
			for key in priced.avoid:
				if key not in protected: protected.append(key)
			if not protected.is_empty():
				_requirements.avoid = protected
				feedback.keep_excluded = protected.duplicate()
			if turn_limit-decisions>=3:
				_adjustment = result.get("priced_alternative",{})
				if _adjustment.is_empty():
					_adjustment = Design.adjustment(draft,_requirements,revision,_wish_calls,priced,feedback,book.history,not _reading.is_empty() and repairs>=2)
				if not _adjustment.is_empty():
					feedback.proposed = _adjustment.public_info
					feedback.hint = "Use accept_adjustment if these changes preserve the main action. Otherwise revise sketch_action."
			if not _reading.is_empty() and turn_limit-decisions>=3:
				var last: Dictionary = _transcript.back() if not _transcript.is_empty() else {}
				var repeated: bool = last.get("name","")==reply.name and not last.feedback.ok and last.args==reply.args
				if not _adjustment.is_empty():
					var connection: bool = _reading.facts.essential.any(func(c):return c.action in ["bridge","wall","blocked"] or c.via=="connecting_line")
					_adjustment.connections = _adjustment.public_info.reason=="SINGLE_ACTION" and connection
					_adjustment.repeated = repeated
					if _adjustment.connections and turn_limit-decisions>=4:
						feedback.hint = "A single form loses the link. Prefer advanced_tools graph and compose connections. Disclose any reduction."
					elif repeated:
						feedback.hint = "The identical sketch failed twice. Consider the priced changes and disclose any loss."
				elif repeated:
					# An unchanged rejected program has no state to edit and no
					# priced alternative. Give the graph editor the remaining
					# opportunity instead of buying the same failed call again.
					_advanced = "graph"
					feedback.hint = "The identical sketch failed twice. Use sketch then compose with these locked requirements."
		if reply.name=="weave":
			if result.has("excluded"):
				var excluded: Array = _requirements.get("avoid",[]).duplicate()
				for key in result.excluded:
					if key not in excluded: excluded.append(key)
				_requirements.avoid = excluded
			var previous: Dictionary = _transcript.back() if not _transcript.is_empty() else {}
			var stuck: bool = repairs>=3 or previous.get("name","")=="weave" and previous.args==reply.args
			if turn_limit-decisions>=3:
				_adjustment = Weave.adjustment(reply.args,_source,draft,_requirements,revision,_wish_calls,book.history,feedback)
			if not _adjustment.is_empty():
				_adjustment.repeated = stuck
				feedback.proposed = _adjustment.public_info
				feedback.hint = "This single checked change fits the limit. Use accept_adjustment with its number to preserve all other choices. You still need to illustrate, test and disclose the change."
			elif stuck:
				_advanced = "graph"
				feedback.hint = feedback.get("hint","")+" The plan failed again. Use the detailed editor to preserve those relationships."
		if reply.name in ["change_part","change_link","change_group","replace_parts"] and not _attempted_fix and turn_limit-decisions>=3:
			feedback.drawing = _plan.handle
			if _plan.has("trial"): feedback.proposal = _plan.handle
			var advice := " One retry. Keep the declared attack. Correct the linked paths and event together." if feedback.get("code")=="IMPACT_SOURCE" and "change_link" in _surface(turn_limit-decisions).names else " One retry. Change the invalid selection or keep the current drawing."
			feedback.hint = feedback.get("hint","")+advice
		elif reply.name in ["amend_action","change_part","change_link","change_group","replace_parts"] and _plan.has("trial") and draft!=_start_draft:
			feedback.proposal = _plan.handle
			feedback.hint = "The tested proposal is intact. Offer that proposal now with honest limitations."
		if reply.name=="compose" and _limitation in ["PAIR_ACTION","FORCE_AXIS","NO_FORCE"] and not _plan.has("behavior"):
			var advice := Design.modifier_advice(draft,_plan,revision,reply.args,book.history)
			if not advice.is_empty(): feedback.modifiers = advice
		if reply.name=="compose" and _plan.has("observations") and draft!=_start_draft:
			feedback.proposal = _plan.handle
			feedback.hint = "The edit failed. The tested proposal is intact. Offer that proposal with its original limitations."
		if reply.name in ["compose_action","illustrate"] and _limitation in ["NO_PAYOFF","OUTLIER","UNPAID_BANK"] and _plan.has("profiles"):
			_plan.profiles.erase(reply.args.profile)
			feedback.other_profiles = _plan.profiles.duplicate()
			feedback.hint = "Trial found no payoff. Preserve the main action. Try a different reach or lifetime, or change the unreachable actor or trigger."
		if not feedback.has("hint") and C.HINTS.has(feedback.get("code","")):
			feedback.hint = C.HINTS[feedback.code]
		if reply.name=="present" and feedback.get("code")!="INCOMPLETE": _page = "edit"
	_remember_ritual(reply.name,result,feedback)
	decision_complete.emit(reply.name,feedback.get("code","OK"))
	if result.ok and reply.name in ["sketch_action","accept_adjustment","amend_action","weave","change_part","change_link","change_group","replace_parts"]:
		# Only the game's normalized, closed action facts. Never include
		# raw model arguments, drawings, supplied identifiers or player text.
		action_preview.emit({"revision":revision,"trigger":_plan.trigger,"choices":_plan.actions.cast_parts,
			"steps":feedback.resolved.duplicate(true),"cannot_do":_plan.actions.cannot_do.duplicate(),
			"excluded":_plan.avoid.duplicate(),"profiles":_plan.profiles.duplicate(),
			"assigned":_plan.get("assigned",[]).duplicate(),"relations":feedback.get("relationships",[]).duplicate(true),
			"transfers":_plan.get("transfers",[]).duplicate(true),"adjusted_by":_plan.actions.get("adjusted_by","")})
	if result.ok and reply.name in Design.REVIEW:
		# Expose only closed, game-generated operations. Keep the raw
		# request, provider output, user text and credentials private.
		constraints_checked.emit({"proposal":revision,"applied":feedback.get("bound",[]).duplicate(true),
			"coverage":feedback.get("coverage",{}).duplicate(true),
			"profile":_plan.get("profile",""),"trigger":_plan.get("trigger",""),
			"conflict":feedback.get("binding_conflict",{}).get("reason",""),
			"missing":_checked_gaps.get("missing",[]).duplicate(),"unmatched":_checked_gaps.get("unmatched",[]).duplicate(true),
			"actions":feedback.get("action_check",{}).duplicate(true),"wish":feedback.get("wish_check",{}).duplicate(true),
			"cues":feedback.get("cues",[]).duplicate(true),"not_shown":feedback.get("not_shown",[]).duplicate(true),
			"outline_fit":feedback.get("outline_fit","")})
	feedback.revision = revision
	feedback.decisions_left = turn_limit-decisions
	feedback.next_tools = _surface(feedback.decisions_left).names
	# Redirects that change the available tools are useful (e.g. an
	# advanced editor). Otherwise a second identical failure with the
	# same state and correction is a stopping point, not a reason to
	# spend all remaining calls. No provider output is auto-accepted.
	if not result.ok and not _transcript.is_empty() and reply.name in feedback.next_tools:
		var last: Dictionary = _transcript.back()
		if not last.feedback.ok and last.name==reply.name and last.args==reply.args and \
				last.feedback.get("revision")==revision and last.feedback.get("code")==feedback.get("code") and \
				last.feedback.get("next_tools",[])==feedback.next_tools:
			cause = "REPEATED_REJECTION"
			_fail("NO_PROGRESS")
			return
	if reply.name=="quote" and feedback.get("bounds") is Dictionary:
		var b: Dictionary = feedback.bounds
		feedback.bounds = {"power":b.power,"remaining":b.remaining,"budget":b.budget,"last":b.last,
			"peak":b.live,"arrivals":b.arrivals,"damage":b.damage,"applications":b.applications,"top":b.costs.slice(0,3)}
	_transcript.append({"id":reply.id,"name":reply.name,"args":reply.get("campaign_original",reply.args),"feedback":feedback})
	phase = "composing"
	_dispatch_queued = true
	changed.emit()
	# Defer even for the in-memory adapter. Never re-enter a tool callback.
	_next.call_deferred()

func _record_evidence(reply: Dictionary, feedback: Dictionary) -> void:
	# Keep only accepted reference edges. A new sketch starts a fresh proof.
	var item := {"id":reply.id,"name":reply.name,"model":reply.get("model",""),"args":{},"feedback":{"ok":true}}
	match reply.name:
		"amend_action","change_part","change_link","change_group","replace_parts":
			item.args.drawing = reply.args.drawing
			item.feedback.drawing = feedback.drawing
			item.feedback.silhouette = feedback.silhouette
		"sketch","sketch_action","accept_adjustment","weave":
			_evidence = []
			item.feedback.drawing = feedback.drawing
			item.feedback.silhouette = feedback.silhouette
			if reply.name=="accept_adjustment":
				item.args.adjustment = reply.args.adjustment
				item.feedback.adjustment = feedback.adjustment
		"compose","compose_action","illustrate","adjust_cast","refine","retune_action":
			var ref := "drawing" if reply.name in ["compose","compose_action","illustrate"] else "proposal"
			item.args[ref] = reply.args[ref]
			for key in ["drawing","rules","proposal"]: item.feedback[key] = feedback[key]
		"set_cast","precision_cast":
			if not _evidence.is_empty(): return
		"draw_sprite","draw_figure":
			item.feedback.drawing = feedback.drawing
			item.feedback.silhouette = feedback.silhouette
		"define_bodies":
			item.feedback.bodies = feedback.bodies
			item.args.bodies = reply.args.bodies.map(func(b):return {"art":b.art})
		"add_rules":
			item.args.rules = reply.args.rules.map(func(r):return {"actions":r.actions.map(func(a):return {"body":a.get("body",0)})})
		_: return
	_evidence.append(item)

# A revision test and the indices it refers to are one transaction.
# Reject an incomplete handoff before reading a single clause by index.
func _consistent_edit(plan: Dictionary) -> bool:
	var count: int = _reading.get("facts",{}).get("essential",[]).size()
	var assigned: Array = plan.get("assigned",[])
	if not assigned.is_empty() and assigned.size()!=count: return false
	for key in ["relation","addition","regroup"]:
		if not plan.has(key): continue
		var change: Dictionary = plan[key]
		if count==0 or assigned.size()!=count or not plan.has("actions") or \
				change.get("tests",{}).get("essential",[]).size()!=count: return false
		var ids: Array = change.get("starts",[]) if key=="regroup" else [change.get("part",0)]
		if key=="relation": ids = [change.get("source",0),change.get("child",0)]
		if ids.is_empty() or ids.any(func(id):return id<1 or id>count or assigned[id-1]!=id): return false
	return true

func _balanced(proof: Dictionary, completed_ticket:Dictionary) -> void:
	var call: Dictionary = _verdict.call
	var edit: Dictionary = _verdict.edit
	_verdict = {}
	if proof.get("ok",false):
		var artifact = edit.review if _balance_only else edit.spell
		if proof.get("id")!=artifact.data.mechanics or proof.get("samples")!=12 or \
				not proof.get("witness") is Dictionary or not _consistent_edit(edit.get("plan",_plan)):
			_fail("STALE")
			return
	if proof.get("ok",false) and (call.name in Design.REVIEW or not _balance_only):
		var checked_spell = edit.review if _balance_only else edit.spell
		var conflict := Evidence.difference(checked_spell.data.effective,_requirements)
		if not conflict.conflicts.is_empty():
			_feedback(call,{"ok":false,"feedback":{"ok":false,"code":"FORBIDDEN_EFFECT",
				"conflicts":conflict.conflicts,"hint":"Keep the accepted exclusions. Remove the conflicting behavior."}})
			return
		if not Evidence.payoff(proof):
			_feedback(call,{"ok":false,"feedback":{"ok":false,"code":"NO_PAYOFF",
				"hint":"No effect in twelve combat checks. Try longer reach, nearest aim, wider contact or an earlier reaction. Preserve the closest playable interaction and disclose changes."}})
			return
		var data: Dictionary = checked_spell.data.effective
		var absent := Evidence.unobserved(data,proof)
		if data.payloads.any(func(p):return p.leech>0) and absent.any(func(m):return m[0]>0 and m[1]=="heal"):
			_feedback(call,{"ok":false,"feedback":{"ok":false,"code":"UNPAID_BANK",
				"hint":"No healing was paid from a promised return. Check the matching channel, return time, lifetime and a successful hit before return."}})
			return
	if not proof.get("ok",false):
		_feedback(call,{"ok":false,"feedback":{"ok":false,"code":proof.get("code","SIMULATION"),
			"weaker":proof.get("weaker",{})}})
		return
	if _balance_only:
		edit.feedback.simulation = {"ok":true,"samples":proof.samples,"peak":proof.peak,"review":proof.review,
			"damage":proof.damage,"avoided":proof.avoided,"heal":proof.healing}
		if call.name in Design.REVIEW:
			edit.feedback.simulation.observed_events = proof.cues.keys()
			var inactive := wave_limits(edit.draft,_next_wave)
			if not inactive.is_empty():
				edit.feedback.inactive_next_wave = inactive
				edit.feedback.advice = "These conditions cannot fire next wave. Keep explicitly requested specialties. For a general wish, add an independent payoff on ordinary enemies or a barrier. A strong enemy does not need to be a boss."
				if not _plan.has("behavior"): edit.plan.retry_fit = true
			var uncertain := Evidence.unobserved(edit.draft,proof)
			if not uncertain.is_empty():
				edit.feedback.simulation.not_confirmed = uncertain
				edit.feedback.next = "These outcomes were not observed. Positive numbers identify forms, negative numbers identify effect groups. Check fit and disclose limitations."
			for key in ["control","displacement","slow","blocked","hero_absorbed","helper_absorbed","travel","swaps","retrieved"]:
				if proof[key]>0: edit.feedback.simulation[key] = proof[key]
			var graph := Evidence.coverage(edit.review.data.effective,proof.seen,proof.witness)
			edit.feedback.coverage = graph
			var unseen: Array = graph.unseen
			if not unseen.is_empty():
				edit.feedback.simulation.unobserved_conditional_forms = unseen
				edit.feedback.next = "Some conditional forms did not appear in testing. Disclose the limitation and offer only the verified capability."
			var unmet := Design.Intent.missing(edit.draft,edit.plan,proof)
			var absent_goals: Array = edit.feedback.get("missing_essentials",[])
			var gaps := Design.Bindings.missing(edit.draft,edit.plan,proof)
			for item in gaps:
				if item.rule not in absent_goals: absent_goals.append(item.rule)
			if call.name=="compose" and _plan.get("repair_once",false) and not _checked_gaps.is_empty():
				# An automatic correction is an attempt to add what was
				# missing. Never discard an already verified interaction.
				# A fresh player turn is a separate, deliberate revision.
				var dropped := unmet.filter(func(item):return item not in _checked_gaps.unmatched)
				var lost := absent_goals.filter(func(key):return key not in _checked_gaps.missing)
				if not dropped.is_empty() or not lost.is_empty():
					_feedback(call,{"ok":false,"feedback":{"ok":false,"code":"KEPT_PROPOSAL",
						"proposal":_plan.handle,"dropped_interactions":dropped,"lost_features":lost,
						"unmatched":_checked_gaps.unmatched,"missing_essentials":_checked_gaps.missing,
						"hint":"The correction lost an already tested requirement. Offer the retained proposal and disclose its remaining gaps."}})
					return
			_checked_gaps = {"unmatched":unmet,"missing":absent_goals}
			if not gaps.is_empty():
				edit.feedback.signature_gaps = Design.Bindings.instructions(gaps)
				edit.feedback.next = "A part failed to demonstrate its binding rule. Repair that part if possible. Otherwise offer the verified alternative and disclose this loss."
				edit.plan.repair_once = not _plan.has("behavior")
			if not unmet.is_empty():
				edit.feedback.unmatched = unmet
				edit.feedback.hints = Design.Intent.hints({"interactions":unmet})
				edit.feedback.next = "The trials could not verify these interactions. Repair the missing part once if compose is available. Otherwise offer the tested version and disclose each limitation."
				edit.plan.repair_once = not _plan.has("behavior")
			if edit.plan.has("actions"):
				var check := Design.Proof.assess(edit.plan.actions,proof.witness)
				if call.name=="retune_action":
					var old: Array = _plan.trial.unverified
					if check.unverified.size()>=old.size() or check.unverified.any(func(m):return m not in old):
						_feedback(call,{"ok":false,"feedback":{"ok":false,"code":"KEPT_PROPOSAL","proposal":_plan.handle,
							"action_check":_plan.trial,"hint":"No improvement without a loss. Offer the retained proposal and disclose its limits."}})
						return
				edit.plan.trial = check
				edit.feedback.action_check = check
				if not check.unverified.is_empty():
					edit.feedback.next = Design.Proof.advice(check.unverified)+" Disclose all remaining gaps."
					edit.plan.retune = call.name=="compose_action" and not edit.plan.profiles.is_empty()
				else:
					edit.feedback.next = "Offer the measured action chain. Compare with the original wish and disclose differences."
			if not _reading.is_empty():
				var link: Dictionary = edit.plan.get("relation",{})
				var addition: Dictionary = edit.plan.get("addition",{})
				var selection: Dictionary = edit.plan.get("regroup",{})
				var tests: Dictionary = link.get("tests",addition.get("tests",selection.get("tests",_reading.facts)))
				var measured := Measure.assess(tests,proof.get("witness",{}),edit.plan.get("assigned",[]))
				if not addition.is_empty() and not Measure.added(addition,measured,edit.plan.trial):
					_feedback(call,{"ok":false,"feedback":{"ok":false,"code":"ADDITION_UNSEEN",
						"difference":{"part":addition.part,"requires":addition.requires}}})
					return
				var revised := []
				if not selection.is_empty():
					if not Measure.regrouped(selection,measured,edit.plan.trial,proof.witness):
						_feedback(call,{"ok":false,"feedback":{"ok":false,"code":"GROUP_UNSEEN",
							"difference":{"cast_starts":selection.starts,"unverified":edit.plan.trial.unverified}}})
						return
					# The edit can only replace timing at launch, and the
					# trial above had to prove all other original properties.
					revised = range(1,1+measured.items.size())
				if not link.is_empty():
					if not Measure.linked(link,measured,edit.plan.trial,proof.witness):
						_feedback(call,{"ok":false,"feedback":{"ok":false,"code":"LINK_UNSEEN",
							"difference":{"source":link.source,"child":link.child,"unverified":edit.plan.trial.unverified}}})
						return
					revised = [link.source,link.child]
					edit.feedback.link = {"source":link.source,"child":link.child,"same_chain":true}
				var prior: Dictionary = (_retained.get("plan",_plan) as Dictionary).get("observations",{})
				if not prior.is_empty() and (not _retained.is_empty() or call.name=="retune_action"):
					# A retune already had to prove an additional action above.
					# For a same-turn amendment demand a gain on the locked
					# reading. A player's deliberate new turn is not a repair.
					var delta := Measure.amendment(prior,measured,revised,addition)
					var gained: bool = call.name=="retune_action" or selection.get("mode","")=="together"
					if not delta.is_empty() and (not gained or delta.code!="NO_GAIN"):
						_feedback(call,{"ok":false,"feedback":{"ok":false,"code":delta.code,
							"proposal":_plan.handle,"difference":delta,"hint":"Keep the earlier measured result. Disclose its remaining limits."}})
						return
				_retained = {}
				edit.plan.observations = measured
				edit.feedback.wish_check = measured
				edit.feedback.example_cast = Measure.sample(proof.get("witness",{}))
				var preview: Dictionary = proof.get("witness",{}).get("preview",{})
				if edit.plan.get("direct",false) and not preview.is_empty() and (measured.items.size()>1 or preview.has("paid_heal")):
					edit.feedback.one_trial = preview
				if not measured.unconfirmed.is_empty():
					var advice := Reading.correction(_reading.facts,measured,1+edit.plan.actions.then.size() if edit.plan.has("actions") else 4)
					if edit.plan.get("direct",false) and not _attempted_fix and turn_limit-decisions>=3:
						edit.feedback.next = "Compare the measured effects to the original request. Repair a reachable mismatch or disclose the limitation."
					elif advice!="" and edit.plan.has("actions") and not _attempted_fix and turn_limit-decisions>=3:
						edit.feedback.next = advice+" Amend only a reachable mismatch. Preserve proven effects. Disclose all remaining gaps."
					else:
						edit.feedback.next = "Offer the tested version and declare remaining gaps. Mark visual recognition not_testable. Missing capabilities cannot be granted by comparison."
			if not unseen.is_empty():
				edit.feedback.next = "Some final forms never appeared. Check coverage.unseen, their triggers and targets. Disclose every unproven follow-up."
				if unseen.any(func(id):return id in graph.get("missed_search",[])):
					edit.feedback.next += " A search for another eligible enemy within %d px failed. Consider a direction independent of a target."%C.TARGET_RADIUS
		if call.name=="illustrate" and _observation_service!=null and completed_ticket==_make_ticket() and _current():
			var evidence_context := {"session":get_instance_id(),"ticket":completed_ticket.duplicate(true),
				"revision":revision,"opening_sha":_source.sha256_text(),"call_id":call.id,"proposal":edit.plan.get("handle",0),
				"draft_sha":C.fingerprint(edit.draft),"assignment":edit.plan.get("assigned",[]).duplicate(),
				"trial_verified":edit.plan.has("trial") and edit.plan.trial.get("unverified",[0]).is_empty(),
				"clauses_observed":edit.plan.has("observations") and edit.plan.observations.get("unconfirmed",[0]).is_empty()}
			var observed: Variant = _observation_service.observe(evidence_context,edit.review,edit.feedback.duplicate(true))
			if observed is Dictionary and observed.get("version")==1 and observed.get("proposal")==evidence_context.proposal \
					and observed.get("assignment")==evidence_context.assignment and observed.get("trials") is Array \
					and observed.size()==4 and JSON.stringify(observed).to_utf8_buffer().size()<=2048 \
					and completed_ticket==_make_ticket() and _current() and Time.get_ticks_msec()<_turn_deadline:
				edit.feedback.observed_trials = observed.duplicate(true)
		_feedback(call,edit)
		return
	var checked := proof.duplicate(true)
	if not _requirements.get("avoid",[]).is_empty(): checked.excluded = _requirements.avoid.duplicate()
	checked.coverage = Evidence.coverage(edit.spell.data.effective,proof.seen,proof.witness)
	checked.erase("witness")
	checked.not_confirmed = Evidence.unobserved(edit.spell.data.effective,proof)
	checked.missing = Evidence.difference(edit.spell.data.effective,_requirements).missing
	var gaps := Design.Bindings.missing(edit.spell.data.effective,_requirements,proof)
	for lock in gaps:
		if lock.rule not in checked.missing and [lock.part,lock.rule] not in checked.not_confirmed:
			checked.not_confirmed.append([lock.part,lock.rule])
	checked.limits = Design.Intent.limits(edit.spell.data.effective,checked.missing)+wave_limits(edit.spell.data.effective,_next_wave)
	checked.unmatched = Design.Intent.missing(edit.spell.data.effective,_requirements,proof)
	var unverified: Array = checked.not_confirmed.filter(func(m):return m[1] in _requirements.get("essentials",[]))
	var caveats: Array = checked.missing + unverified.map(func(m):return m[1])
	var comparison_uncertainties: Array[int] = []
	if not checked.coverage.unseen.is_empty(): caveats.append("effect")
	if not _reading.is_empty():
		var link: Dictionary = _plan.get("relation",{})
		var addition: Dictionary = _plan.get("addition",{})
		var selection: Dictionary = _plan.get("regroup",{})
		var tests: Dictionary = link.get("tests",addition.get("tests",selection.get("tests",_reading.facts)))
		var reading_check := Measure.assess(tests,proof.get("witness",{}),_plan.get("assigned",[]))
		if not link.is_empty() or not addition.is_empty() or not selection.is_empty():
			checked.original_check = Measure.assess(_reading.facts,proof.get("witness",{}),_plan.assigned)
		if not selection.is_empty(): checked.revised_group = {"mode":selection.mode,"cast_starts":selection.starts}
		if not link.is_empty(): checked.revised_link = [link.source,link.child]
		if not addition.is_empty():
			var change := {"part":addition.part,"requires":addition.requires}
			if addition.has("replaces"):
				checked.revised_anchor = change
				caveats.append("follow_victim")
			else: checked.added_effect = change
		checked.wish_check = reading_check
		checked.comparison = edit.get("comparison",[])
		checked.tradeoffs = []
		for i in reading_check.items.size():
			var judgment: String = checked.comparison[i] if i<checked.comparison.size() else "not_testable"
			var item: Dictionary = reading_check.items[i]
			if item.state=="seen" and judgment=="met": continue
			var clause: Dictionary = tests.essential[i]
			checked.tradeoffs.append({"acted":clause.has("observations"),"subject":clause.subject,"action":clause.action,"when":clause.when,
				"reference":clause.reference,"extent":clause.extent,"state":item.state,"judgment":judgment,
				"via":clause.get("via","any"),"missing":item.missing})
			if _comparison_is_uncertain(item,judgment):
				comparison_uncertainties.append(caveats.size())
			caveats.append(Measure.category(clause))
	if not _plan.get("not_shown",[]).is_empty():
		checked.not_shown = _plan.not_shown.duplicate(true)
		if "appearance_only" not in checked.missing: checked.missing.append("appearance_only")
		caveats.append("appearance_only")
	if _plan.has("reduction"):
		checked.reduction = _plan.reduction.duplicate(true)
		checked.reduction.poison = []
		for change in checked.reduction.changes:
			if change[1]=="burn" and edit.draft.payloads[change[0]-1].element=="venom":
				checked.reduction.poison.append(change[0])
	if _requirements.has("actions"):
		var check := Design.Proof.assess(_requirements.actions,proof.witness)
		if checked.has("revised_group") and not Measure.regrouped(_plan.regroup,checked.wish_check,check,proof.witness):
			_feedback(call,{"ok":false,"feedback":{"ok":false,"code":"GROUP_UNSEEN",
				"hint":"The final trial could not verify the edited alternatives. Do not claim them."}})
			return
		if (checked.has("added_effect") or checked.has("revised_anchor")) and not Measure.added(_plan.addition,checked.wish_check,check):
			_feedback(call,{"ok":false,"feedback":{"ok":false,"code":"ADDITION_UNSEEN",
				"hint":"The revised interaction was not confirmed on its original actor. Do not claim it."}})
			return
		checked.action_check = check
		if checked.has("revised_link") and not Measure.linked(_plan.relation,checked.wish_check,check,proof.witness):
			_feedback(call,{"ok":false,"feedback":{"ok":false,"code":"LINK_UNSEEN",
				"hint":"The final test could not confirm both actions on the same chain. Do not claim this sequence."}})
			return
		if _requirements.actions.has("adjusted_by"): checked.adjusted_by = _requirements.actions.adjusted_by
		for lack in check.unverified:
			if lack not in checked.not_confirmed: checked.not_confirmed.append(lack)
			caveats.append(lack[1])
		for item in check.limitations:
			if item not in checked.missing: checked.missing.append(item)
	for lock in gaps:
		if lock.rule not in caveats: caveats.append(lock.rule)
	if not checked.unmatched.is_empty(): caveats.append("effect")
	if _automatic_campaign():
		for item in _campaign_omissions+call.get("campaign_normalized",[]):
			if item not in caveats: caveats.append(item)
	var display_omissions := _display_omissions(edit.draft.style.omissions,caveats,
		comparison_uncertainties,_automatic_campaign())
	if not caveats.is_empty():
		var style: Dictionary = edit.draft.style.duplicate(true)
		style.fit = "approximate"
		for key in caveats:
			var category:String = key if _automatic_campaign() and key in ["timing","target"] else Evidence.category(key)
			if category not in style.omissions: style.omissions.append(category)
		if style!=edit.draft.style:
			var partial := Compiler.edit(edit.draft,"present",style,book.history)
			if not partial.ok or partial.spell.data.mechanics!=proof.id:
				_fail("STALE")
				return
			edit = partial
	revision += 1
	var offer := book.issue(edit.spell,revision,checked)
	if offer.is_empty():
		_fail("STALE")
		return
	accepted += 1
	draft = edit.draft
	_resume = {}
	provider.accepted_offer(_evidence,call)
	decision_complete.emit(call.name,"OK")
	# Keep presentation separate from the signed offer and the retained tool report.
	offers.append(C.freeze(offer.merged({"display_omissions":display_omissions,
		"comparison_uncertain":not comparison_uncertainties.is_empty()})))
	_remember_binding()
	_offer_origins.append(initial)
	var saved := _plan.duplicate(true)
	if _automatic_campaign(): saved.campaign_omissions=_campaign_omissions.duplicate()
	if checked.has("excluded"): saved.avoid = checked.excluded.duplicate()
	if not _reading.is_empty(): saved.reading = _reading.facts.duplicate(true)
	if call.name=="offer":
		saved.carry = saved.get("carry",[]).duplicate()
		for key in call.args.omissions:
			if key not in saved.carry: saved.carry.append(key)
	_offer_plans.append(saved)
	if offers.size()>2:
		offers.pop_front()
		_offer_origins.pop_front()
		_offer_plans.pop_front()
		_offer_bindings.pop_front()
	selected = offers.size()-1
	reviewing = false
	phase = "offered"
	mode = "counter"
	last_edit = call.name
	notice = ""
	_clear_turn()
	changed.emit()
	focus_requested.emit("offer")

static func _comparison_is_uncertain(item: Dictionary, judgment: String) -> bool:
	if judgment!="not_testable": return false
	if item.state=="seen": return item.missing.is_empty()
	if item.state!="unseen": return false
	# A contrary direction is an observed mismatch, not just an absent witness.
	return "reversed_direction" not in item.missing and "direction_reversed" not in item.missing

static func _display_omissions(declared: Array, caveats: Array, uncertainty_indices: Array[int],
		automatic: bool) -> Array:
	var result := declared.duplicate()
	for i in caveats.size():
		if i in uncertainty_indices: continue
		var key: String = caveats[i]
		var label: String = key if automatic and key in ["timing","target"] else Evidence.category(key)
		if label not in result: result.append(label)
	return result

func _process(_delta: float) -> void:
	# Market purchases may spend the same wallet while a wish is active.
	# Cancel the outstanding transport/proof if the player can no longer
	# bind it; do not cancel the separate free blessing worker.
	if phase in WAIT and _current():
		var affordability:=_affordability_failure()
		if affordability!="":
			_fail(affordability)
			return
	if phase in WAIT and _ticket.is_empty() and (phase=="checking" or not _dispatch_queued):
		_fail("STALE")
		return
	if phase in WAIT and not _ticket.is_empty():
		if not _current() or _ticket.provider!=provider.generation: _fail("CANCELLED")
		elif Time.get_ticks_msec()>=_deadline: _fail("TIMEOUT")
	if phase=="upgrading":
		var count := _worker.completed_trials()
		if count>_reported_trials:
			_reported_trials = count
			trials_completed.emit(count)
	var task := _worker.poll()
	if task.is_empty(): return
	if not _current() or task.ticket!=_ticket or _ticket.is_empty(): return
	if phase=="checking":
		if _ticket!=_make_ticket() or Time.get_ticks_msec()>=_deadline:
			_fail("TIMEOUT")
			return
		_ticket = {}
		_balanced(task.result,task.ticket)
	elif phase=="upgrading":
		_ticket = {}
		if not book.accept_choices(task.result): book.accept_choices(Upgrades.ordinary(book.upgrade_context()))
		phase = "choosing"
		changed.emit()
		focus_requested.emit("upgrade")

func _checked_handle() -> bool:
	# A failed redraw leaves the accepted proposal number lower than
	# the visit revision. Match the draft to its actual accepted proof.
	# Neither a newer revision nor an untested sketch is that proof.
	var id: int = _plan.get("handle",0)
	if id<=0 or id>revision or draft==_start_draft or _reading.is_empty() or _evidence.is_empty(): return false
	var accepted_step: Dictionary = _evidence.back()
	return _plan.has_all(["observations","behavior"]) and accepted_step.name in Design.REVIEW and \
		accepted_step.feedback.get("proposal",0)==id and accepted_step.feedback.get("rules",0)>0

func _fail(reason: String) -> void:
	_invalidate()
	phase = "failed"
	if reason=="REFUSED":
		mode = "new"
		axis = ""
		_new_intent()
	if mode=="reply": axis = _previous_axis
	notice = reason if reason in ["UNAVAILABLE","BUSY","TIMEOUT","BAD_RESPONSE","INCOMPATIBLE","REFUSED",
		"ALLOWANCE","CANCELLED","UNAUTHORIZED","STALE","NO_PROGRESS","UNAFFORDABLE"] else "BAD_RESPONSE"
	# A checked draft is not an offer. If delivery failed late, keep
	# only its accepted handle chain for an explicit player follow-up.
	# No automatic request, reissued allowance or inferred model verdict.
	if reason in ["BAD_RESPONSE","TIMEOUT","UNAVAILABLE","BUSY","NO_PROGRESS"] and decisions<turn_limit:
		_restore_checked()
		if _checked_handle():
			_save_draft()
			_resume.delivery = true
			_resume.requirements = _requirements
			_resume.outstanding = _checked_gaps
			_resume = _resume.duplicate(true)
			notice = "RETRY_UNCHANGED" if reason=="NO_PROGRESS" else "DRAFT_SAVED"
			mode = "continue"
			axis = ""
	if reason=="ALLOWANCE" and _limitation!="":
		notice = "CANNOT_COMPLETE"
		if _limitation.begins_with("OVER_"): notice = "TOO_EXPENSIVE"
		if _limitation=="NO_PAYOFF": notice = "UNPROVEN"
	_clear_turn()
	changed.emit()
	focus_requested.emit("editor")

func cancel() -> void:
	if phase not in WAIT: return
	_invalidate()
	_clear_turn()
	phase = _previous_phase
	if showing_offer(): reviewing = true
	mode = _previous_mode
	axis = _previous_axis
	notice = "CANCELLED"
	changed.emit()
	focus_requested.emit("editor")

func select_loadout(index:int) -> bool:
	if not can_select_loadout() or index==book.selected_slot: return false
	if not book.select_slot(index): return false
	if book.settled:
		# Cancel or discard old worker results via a new ticket; all new
		# choices carry the revised Grimoire stamp for the selected slot.
		_upgrades()
	else:
		# Old comparison receipts were issued for the old slot revision.
		# Do not leave an actionable-looking card or resumable draft behind.
		offers.clear()
		_offer_origins.clear()
		_offer_plans.clear()
		_offer_bindings.clear()
		_active_binding={}
		selected=-1
		reviewing=false
		phase="ready"
		mode="new"
		_new_intent()
		notice=""
		axis=""
		changed.emit()
	return true

func another_prayer() -> bool:
	if not _current() or phase!="settled" or not book.restart_visit(): return false
	var authority:=book
	var wave:=_next_wave
	var lang:=_language
	enter(authority,wave,lang)
	return true

func authored_starter(id:="sunshard",quoted:Dictionary={}) -> bool:
	if not _current() or phase!="ready" or mode!="new" or not book.take_starter(id,GameManager.player_stats,quoted): return false
	_upgrades()
	return true

func authored_companion(id:String,quoted:Dictionary) -> bool:
	if not _current() or phase!="ready" or mode!="new" or not book.take_companion(id,GameManager.player_stats,quoted): return false
	_upgrades()
	return true

func bind(confirm: bool) -> bool:
	if not _current() or not showing_offer() or book.settled: return false
	var offer := current_offer()
	if book.loadout_mode:
		if not can_commit_offer() or not book.bind_slot(offer.id,offer.edit,confirm,GameManager.player_stats,requires_replacement()): return false
	elif not book.bind(offer.id,offer.edit,confirm): return false
	book.design = C.freeze(_offer_plans[selected].duplicate(true))
	book._save_slot()
	_upgrades()
	return true

func keep() -> bool:
	if not _current() or book.settled: return false
	if phase in WAIT: cancel()
	if not book.keep(): return false
	_upgrades()
	return true

func _upgrades() -> void:
	var context := book.upgrade_context()
	_invalidate(_worker.preparing(context))
	_reported_trials = 0
	_clear_turn()
	_new_intent()
	notice = ""
	if context.is_empty():
		phase = "settled"
		changed.emit()
		focus_requested.emit("next")
		return
	if book.equipped==null:
		book.accept_choices(Upgrades.ordinary(context))
		phase = "choosing"
	else:
		phase = "upgrading"
		_ticket = _make_ticket()
		_worker.submit(_ticket,{"upgrade":context})
		set_process(true)
	changed.emit()
	focus_requested.emit("upgrade")

func choose(id: String, stats: Dictionary) -> bool:
	if not _current() or phase!="choosing" or not book.choose(id,stats): return false
	_upgrades()
	return true

func skip(ticket := {}) -> bool:
	if not _current() or phase not in ["upgrading","choosing"]: return false
	if not ticket.is_empty() and ticket!=_make_ticket(): return false
	if not book.skip(book.next_level()): return false
	_upgrades()
	return true
