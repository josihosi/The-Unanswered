extends RefCounted
const Wire := preload("res://scripts/prayer/LunaWire.gd")
const F := preload("res://tests/Fixtures.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
const C := preload("res://scripts/spells/SpellContract.gd")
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
	t.check(_decode(body.merged({"model":Wire.MODEL+"-2026-01-02"},true)).status=="CALL","dated Luna alias")
	t.check(_decode(body.merged({"model":Wire.MODEL+"-other"},true)).status=="INCOMPATIBLE","no substitute model")
	var complete := body.duplicate(true)
	complete.tools = C.tools(C.DESCRIPTIONS.keys())
	complete.instructions = Wire.INSTRUCTIONS
	complete.usage = {"input_tokens":13000,"output_tokens":54}
	t.check(_decode(complete).status=="CALL","provider echo with every native schema fits in 64 KiB")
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
	return true

func _decode(body: Dictionary) -> Dictionary:
	return Wire.decode(JSON.stringify(body).to_utf8_buffer(), ["ask"])
