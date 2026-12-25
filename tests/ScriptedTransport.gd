extends "res://scripts/prayer/ModelAdapter.gd"
## OFFLINE ONLY. Explicit test vectors delivered in native Responses envelopes.
## No inference, network, phrase matching, provider token or fixture in exports.
const Wire := preload("res://scripts/prayer/LunaWire.gd")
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

func capabilities() -> Dictionary:
	return {"configured":true,"enabled":enabled,"verified":false,"test_double":true}

func plan(request: Dictionary) -> void:
	script_calls = F.edits(request)
	script_calls.insert(script_calls.size()-1,["quote",{}])

func cancel(ticket: Dictionary) -> void:
	if not ticket.is_empty(): cancelled += 1

func submit(ticket: Dictionary, snapshot: Dictionary, legal_tools: Array) -> void:
	requests += 1
	var native := Wire.request(snapshot,legal_tools)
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
	if not snapshot.history.is_empty(): last_feedback = snapshot.history.back().feedback
	var reply := {"status":"UNAVAILABLE"}
	if outcome!="": reply.status = outcome
	elif not script_calls.is_empty():
		var edit: Array = script_calls.pop_front()
		var call := {"type":"function_call","id":"fc_test","status":"completed","name":edit[0],
			"call_id":"test_%d"%requests,"arguments":JSON.stringify(edit[1])}
		var envelope := {"object":"response","id":"resp_test","model":Wire.MODEL,"status":"completed",
			"output":[call],"usage":{"input_tokens":100,"output_tokens":12}}
		if malformed: envelope.output.append({"type":"message","content":[{"text":"untrusted_reply"}]})
		reply = Wire.decode(JSON.stringify(envelope).to_utf8_buffer(),legal_tools)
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
