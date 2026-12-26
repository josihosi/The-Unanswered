extends RefCounted
const Wire := preload("res://scripts/prayer/LunaWire.gd")
const F := preload("res://tests/Fixtures.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
const C := preload("res://scripts/spells/SpellContract.gd")
const Strict := preload("res://scripts/spells/StrictJson.gd")
const Adapter := preload("res://scripts/prayer/LunaAdapter.gd")

func run(t):
	for text in ['{"a":1,"\\u0061":2}', '{"x":true,}', '[1,]', '{"a":1.0}', '1e2',
			'0z', '-0', '01', '999999999999999999999', '"\\udf00"', '"\\u0000"', '"\\uD800"',
			'['.repeat(13) + '1' + ']'.repeat(13)]:
		t.check(not Strict.decode(text.to_utf8_buffer()).ok, "strict JSON")
	t.check(not Strict.decode(PackedByteArray([0xc1, 128])).ok, "invalid utf8")
	t.check(Strict.decode('"\\uD83D\\uDC3E"'.to_utf8_buffer()).value == "🐾", "surrogates")
	var call := {"type": "function_call", "status": "completed", "call_id": "call_123",
		"name": "ask", "arguments": '{"axis":"timing"}'}
	var body := {"object": "response", "id": "resp_123", "status": "completed", "model": Wire.MODEL, "output": [call]}
	t.check(_decode(body).status == "CALL", "completed native Responses call")
	for output in [[call, call], [{"type": "message"}, call], [{"type": "function_call_output"}],
			[call.merged({"name": "bind"}, true)], [call.merged({"status": "in_progress"}, true)],
			[call.merged({"arguments": '{"n":2.0}'}, true)], [call.merged({"role": "assistant"})]]:
		t.check(_decode(body.merged({"output": output}, true)).status != "CALL", "reject mixed/forged tools")
	t.check(_decode(body.merged({"model":Wire.MODEL+"-2026-01-02"},true)).status=="CALL","dated Luna alias")
	t.check(_decode(body.merged({"model":Wire.MODEL+"-other"},true)).status=="INCOMPATIBLE","no substitute model")
	var complete := body.duplicate(true)
	complete.tools = C.tools(C.DESCRIPTIONS.keys())
	complete.instructions = Wire.INSTRUCTIONS
	complete.usage = {"input_tokens":13000,"output_tokens":54}
	t.check(_decode(complete).status=="CALL","provider echo with every native schema fits in 64 KiB")
	_transport(t,body,call)
	_response_size(t,body,call)
	_reasoning(t)
	_surfaces(t,body)
	var history := []
	var draft := Compiler.blank()
	var terminal := {}
	for op in F.edits(F.mesh()):
		var result := Compiler.edit(draft,op[0],op[1])
		if not result.ok: return false
		var item := {"name":op[0],"args":op[1],"id":"call_"+str(history.size()),"feedback":result.feedback}
		draft = result.draft
		if op[0]=="present": terminal = item
		else: history.append(item)
	t.check(Wire.used_handles(history,terminal),"a completed chain uses the host drawing ID and body ID")
	t.check(not Wire.used_handles(history.slice(0,4),terminal),"early shape alone cannot verify Luna")
	var invalid := history.duplicate(true)
	invalid[3].feedback.bodies = [10,11,12]
	t.check(not Wire.used_handles(invalid,terminal),"unreferenced returned handles cannot verify Luna")
	invalid = history.duplicate(true)
	invalid[3].id = invalid[2].id
	t.check(not Wire.used_handles(invalid,terminal),"duplicate native correlation")
	t.check(not Wire.used_handles(history,terminal.merged({"model":Wire.MODEL})),"cannot stitch proof across model changes")
	return true

func _reasoning(t) -> void:
	var state := {"context":{"prayer":"test","reasoning":{"effort":"none"}},"history":[],"handle":1,
		"design":true,"direct":true,"term_count":2,"children":[2],"parts":2}
	for tools in [["weave","decline"],["illustrate","change_part","change_link"],["offer"],["ask"]]:
		var native := Wire.request(state,tools,"")
		t.check(native.reasoning=={"effort":"medium"} and native.max_output_tokens==4096,
			"every authoring and review decision has room for reasoning")
		for effort in ["none","low","medium","high","invalid"]:
			var expected := native.duplicate(true)
			if effort in ["none","low"]: expected.reasoning.effort=effort
			t.check(Wire.request(state,tools,effort)==expected,"only the closed effort setting can change")

func _decode(body: Dictionary) -> Dictionary:
	return Wire.decode(JSON.stringify(body).to_utf8_buffer(), ["ask"])

func _transport(t, body: Dictionary, call: Dictionary) -> void:
	var usage := {"input_tokens":300,"output_tokens":23}
	var opaque := {"type":"reasoning","content":null,"summary":[],"encrypted_content":"untrusted_trace"}
	var b := body.merged({"usage":usage,"output_text":null,"output":[opaque,call]},true)
	var ok := _decode(b)
	t.check(ok.status=="CALL" and ok.usage==usage and "untrusted_trace" not in str(ok),"ignore empty opaque metadata")
	var encoded := JSON.stringify(b).trim_suffix("}") + ',"metadata":{"x":-0.13E-4,"y":1e+2}}'
	t.check(Wire.decode(encoded.to_utf8_buffer(),["ask"]).status=="CALL","exponents in metadata only")
	for pair in [
			[{"status":"incomplete","incomplete_details":{"reason":"max_output_tokens"}},"OUTPUT_LIMIT"],
			[{"error":{"message":"untrusted_trace"}},"RESPONSE_ERROR"],
			[{"output":[call,call]},"MULTIPLE_CALLS"],
			[{"output":[{"type":"message","content":[{"type":"output_text","text":"untrusted_trace"}]}]},"ASSISTANT_MESSAGE"],
			[{"output":[{"type":"message","content":[{"type":"refusal","refusal":"untrusted_trace"}]}]},"REFUSAL"],
			[{"output":[opaque.merged({"summary":[{"text":"untrusted_trace"}]},true),call]},"REASONING_SHAPE"],
			[{"output":[call.merged({"name":"untrusted_trace"},true)]},"ILLEGAL_TOOL"],
			[{"output":[call.merged({"status":"incomplete"},true)]},"CALL_INCOMPLETE"],
			[{"output":[call.merged({"arguments":'{"x":1e2}'},true)]},"ARGUMENT_INTEGER"],
			[{"output":[call.merged({"arguments":'{"x":1,"x":2}'},true)]},"ARGUMENT_DUPLICATE"],
			[{"output":[call.merged({"arguments":" ".repeat(8193)},true)]},"ARGUMENT_SIZE"],
			[{"output":[call.merged({"namespace":"untrusted_trace"})]},"CALL_NAMESPACE"]]:
		var rejected := _decode(b.merged(pair[0],true))
		t.check(rejected.get("cause")==pair[1] and rejected.usage==usage and not rejected.has("args")
			and "untrusted_trace" not in str(rejected),"metered redacted error "+pair[1])
	for triple in [[HTTPRequest.RESULT_BODY_SIZE_LIMIT_EXCEEDED,200,"BODY_LIMIT"],
			[HTTPRequest.RESULT_TIMEOUT,0,"TRANSPORT_TIMEOUT"],[HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR,0,"TLS"],
			[HTTPRequest.RESULT_SUCCESS,200,"ENVELOPE_INTEGER"],[HTTPRequest.RESULT_SUCCESS,429,"HTTP_RATE"],
			[HTTPRequest.RESULT_SUCCESS,401,"HTTP_AUTH"],[HTTPRequest.RESULT_SUCCESS,400,"HTTP_REQUEST"]]:
		var error := Adapter.classify(triple[0],triple[1],"untrusted_trace".to_utf8_buffer(),["ask"])
		t.check(error.get("cause")==triple[2] and not str(error).contains("untrusted_trace"),"safe transport "+triple[2])
	t.check(Wire.decode("x".repeat(Wire.RESPONSE_BYTES+1).to_utf8_buffer(),["ask"]).cause=="ENVELOPE_SIZE","cap the entire envelope")

func _response_size(t,body: Dictionary,call: Dictionary) -> void:
	var names := ["compose","ask","decline"]
	var menus := Wire.request({"context":{},"history":[],"handle":1,"design":true,"term_count":3},names)
	var large := body.duplicate(true)
	large.tools = menus.tools
	large.instructions = menus.instructions
	large.usage = {"input_tokens":100,"output_tokens":9}
	large.output.push_front({"type":"reasoning","content":null,"summary":[],"encrypted_content":"private"})
	# Exercise an ordinary echo with a large opaque field. Its contents
	# never enter the transcript and cannot increase the command allowance.
	large.output[0].encrypted_content = "private".repeat(12288)
	var echo := JSON.stringify(large,"    ",false).to_utf8_buffer()
	var r := Adapter.classify(HTTPRequest.RESULT_SUCCESS,200,echo,names)
	t.check(echo.size()>128*1024 and echo.size()<Wire.RESPONSE_BYTES and not Strict.decode(echo).ok,
		"only the Responses envelope has the larger allowance")
	t.check(r.status=="CALL" and r.args=={"axis":"timing"} and r.usage==large.usage and "private" not in str(r),
		"a valid call and usage survive a large schema echo")
	var client := HTTPRequest.new()
	Adapter.configure_client(client,1.0)
	t.check(client.body_size_limit==Wire.RESPONSE_BYTES and not client.accept_gzip and client.max_redirects==0,
		"transport and decoder share one bounded allowance")
	client.free()
	t.check(not Strict.decode(echo,128*1024,true).ok and Wire.RESPONSE_BYTES==192*1024 and
		Strict.CALL_BYTES==8192 and Strict.BODY_BYTES==65536,"larger envelope, unchanged payload and file limits")
	var padded := echo.get_string_from_utf8()+" ".repeat(Wire.RESPONSE_BYTES-echo.size())
	t.check(Wire.decode(padded.to_utf8_buffer(),names).status=="CALL" and
		Wire.decode((padded+" ").to_utf8_buffer(),names).cause=="ENVELOPE_SIZE","honor the exact outer byte limit")
	for bad in [[call.arguments+" ".repeat(Strict.CALL_BYTES),"ARGUMENT_SIZE"],
			['{"n":1.25}',"ARGUMENT_INTEGER"],['{"x":0,"x":1}',"ARGUMENT_DUPLICATE"],
			["[".repeat(13)+"0"+"]".repeat(13),"ARGUMENT_COMPLEXITY"]]:
		large.output[1] = call.merged({"arguments":bad[0]},true)
		var rejected := Wire.decode(JSON.stringify(large,"    ",false).to_utf8_buffer(),names)
		t.check(rejected.get("cause","")==bad[1] and not rejected.has("args") and rejected.usage==large.usage,
			"no inner contract relaxation "+bad[1])
	large.output[1] = call
	large.output.append(call)
	t.check(Wire.decode(JSON.stringify(large,"    ",false).to_utf8_buffer(),names).cause=="MULTIPLE_CALLS",
		"a large reply cannot sneak in a second decision")
	print("ENVELOPE detailed echo=",echo.size()," limit=",Wire.RESPONSE_BYTES," arguments=",Strict.CALL_BYTES)

func _surfaces(t,body: Dictionary) -> void:
	var all := C.DESCRIPTIONS.keys()
	all.erase("browse")
	var largest := 0
	for page in C.PAGES:
		var shown := C.surface(all,page,8)
		var packet := body.duplicate(true)
		packet.tools = C.tools(shown.names,shown.sections)
		packet.instructions = Wire.INSTRUCTIONS
		packet.metadata = {"padding":"x".repeat(3500)}
		var pretty := JSON.stringify(packet,"  ",false).to_utf8_buffer()
		largest = maxi(largest,pretty.size())
		t.check(Wire.decode(pretty,shown.names).status=="CALL","indented Responses echo fits "+page)
		var reachable: Array = shown.names.duplicate()
		for other in shown.sections: reachable.append_array(C.surface(all,other,7).names)
		t.check(all.all(func(tool):return tool in reachable),"no operation lost on "+page)
		t.check("browse" not in C.surface(all,page,2).names,"no navigation on last edit")
	print("WIRE maximum padded echo bytes=",largest," cap=",Wire.RESPONSE_BYTES)
