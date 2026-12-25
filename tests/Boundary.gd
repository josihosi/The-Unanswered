extends RefCounted
const Wire := preload("res://scripts/prayer/LunaWire.gd")
const Strict := preload("res://scripts/spells/StrictJson.gd")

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
	return true

func _decode(body: Dictionary) -> Dictionary:
	return Wire.decode(JSON.stringify(body).to_utf8_buffer(), ["ask"])
