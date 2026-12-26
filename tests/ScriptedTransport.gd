extends "res://scripts/prayer/ModelAdapter.gd"
## OFFLINE ONLY. Explicit test vectors delivered in native Responses envelopes.
## No inference, network, phrase matching, provider token or fixture in exports.
const Wire := preload("res://scripts/prayer/LunaWire.gd")
const Adapter := preload("res://scripts/prayer/LunaAdapter.gd")
const F := preload("res://tests/Fixtures.gd")
var script_calls := []
var issued := []
var cancelled := 0
var delayed := false
var valid_request := true
var context := {}
var last_feedback := {}
var outcome := ""
var malformed := false
var pretty_echo := false
var largest_echo := 0
var transmitted := 0
var handled := false
var rejected := []
var shapes := []
var failure_at := 0
var oversized_at := 0
var last_tools := []

func accepted_offer(history: Array, terminal: Dictionary) -> void:
	# Check the same correlation predicate without marking this route live.
	handled = handled or Wire.used_handles(history,terminal)

func starts_direct() -> bool:
	# Fixtures starting inside the detailed editor omit its navigation call.
	return not script_calls.is_empty() and script_calls.front()[0]!="read_wish"

func needs_reading() -> bool:
	# Tests starting at a downstream protocol stage can supply just those
	# calls. Complete end-to-end fixtures start with the production read.
	return not script_calls.is_empty() and script_calls.front()[0] in ["read_wish","expert","weave"]

func capabilities() -> Dictionary:
	return {"configured":true,"enabled":enabled,"verified":false,"test_double":true}

static func precision(request: Dictionary) -> Array:
	var steps := F.edits(request)
	steps[0][0] = "precision_cast"
	return steps

func plan(request: Dictionary) -> void:
	script_calls = precision(request)
	script_calls.insert(script_calls.size()-1,["quote",{}])

func cancel(ticket: Dictionary) -> void:
	if not ticket.is_empty(): cancelled += 1

func submit(ticket: Dictionary, snapshot: Dictionary, legal_tools: Array) -> void:
	if remaining(1)==0:
		completed.emit.call_deferred(ticket,{"status":"ALLOWANCE","cause":"REQUEST_LIMIT"})
		return
	requests += 1
	last_tools = legal_tools.duplicate()
	var native := Wire.request(snapshot,legal_tools)
	transmitted += JSON.stringify(native,"",false).to_utf8_buffer().size()
	# Validate serial correlation, legal schemas and storage options at the
	# last point before HTTPRequest would otherwise handle these bytes.
	valid_request = valid_request and enabled and native.tool_choice=="required" and not native.parallel_tool_calls \
		and not native.store and not native.stream and native.input.size()==1+2*snapshot.history.size()
	for tool in native.tools:
		valid_request = valid_request and tool.strict and tool.type=="function" and tool.name in legal_tools
	for i in snapshot.history.size():
		var call: Dictionary = native.input[1+2*i]
		var output: Dictionary = native.input[2+2*i]
		valid_request = valid_request and call.type=="function_call" and call.call_id==output.call_id \
			and output.type=="function_call_output" and output.call_id==snapshot.history[i].id
	context = snapshot.context.duplicate(true)
	if not snapshot.history.is_empty():
		last_feedback = snapshot.history.back().feedback
		if not last_feedback.ok: rejected.append(last_feedback)
	var reply := {"status":"UNAVAILABLE"}
	if requests==oversized_at: reply = Adapter.classify(HTTPRequest.RESULT_BODY_SIZE_LIMIT_EXCEEDED,200,PackedByteArray(),legal_tools)
	elif outcome!="": reply.status = outcome
	elif not script_calls.is_empty():
		var edit: Array = script_calls.pop_front()
		var call := {"type":"function_call","id":"fc_test","status":"completed","name":edit[0],
			"call_id":"test_%d"%requests,"arguments":JSON.stringify(edit[1])}
		var envelope := {"object":"response","id":"resp_test","model":Wire.MODEL,"status":"completed",
			"output":[call],"usage":{"input_tokens":100,"output_tokens":12}}
		if pretty_echo:
			envelope.tools = native.tools
			envelope.instructions = native.instructions
			envelope.output.push_front({"type":"reasoning","id":"rs_test","content":null,"summary":[]})
			envelope.metadata = {"padding":"x".repeat(2000)}
		if requests==failure_at: call.arguments = '{"a":1,"a":2}'
		if malformed: envelope.output.append({"type":"message","content":[{"text":"untrusted_reply"}]})
		var packet := JSON.stringify(envelope,"  " if pretty_echo else "",false).to_utf8_buffer()
		largest_echo = maxi(largest_echo,packet.size())
		if pretty_echo: shapes.append([ticket.turn,ticket.round,edit[0],packet.size()])
		reply = Adapter.classify(HTTPRequest.RESULT_SUCCESS,200,packet,legal_tools)
	if issued.size()>=32: issued.pop_front()
	issued.append([ticket,reply])
	if not delayed: completed.emit.call_deferred(ticket,reply)

func replay() -> void:
	completed.emit(issued.back()[0],issued.back()[1])

static func until(tree: SceneTree, session, phases: Array, seconds := 45) -> bool:
	var limit := Time.get_ticks_msec()+seconds*1000
	while session.phase in phases and Time.get_ticks_msec()<limit:
		if DisplayServer.get_name()=="headless" and session.phase in ["checking","upgrading"]:
			OS.delay_msec(8)
		await tree.process_frame
	await tree.process_frame
	return session.phase not in phases
