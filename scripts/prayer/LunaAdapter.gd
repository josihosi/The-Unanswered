extends "res://scripts/prayer/ModelAdapter.gd"
## Authorized game requests go to one TLS destination. No redirects, retries,
## background probes, recorded bodies, fallback providers or secrets in assets.
const Wire := preload("res://scripts/prayer/LunaWire.gd")
const Json := preload("res://scripts/spells/StrictJson.gd")
const API := "https://api.openai.com/v1/responses"
# Override the environment variable *name* for a user-selected Vault binding.
# Its value never enters a configuration file or model input.
var _variable := OS.get_environment("LUNA_KEY_VARIABLE") if OS.has_environment("LUNA_KEY_VARIABLE") else "OPENAI_API_KEY"

var _active: HTTPRequest
var _ticket := {}
var _verified := false
var _retry_at := 0
var request_seconds := 40.0
var used_proxy := false
var observed_model := ""
var last_http := 0
var received_bytes := 0
var sent_bytes := 0

func set_enabled(value: bool) -> void:
	if enabled!=value:
		_verified = false
		observed_model = ""
	super.set_enabled(value)

func accepted_offer(history: Array, terminal: Dictionary) -> void:
	if enabled and observed_model!="" and Wire.used_handles(history,terminal):
		_verified = true

func capabilities() -> Dictionary:
	return {"configured": OS.has_environment(_variable),
		"enabled": enabled, "verified": _verified, "retry_at": _retry_at}

# Godot's HTTPRequest needs explicit CONNECT proxy configuration. Fail closed
# for a malformed proxy instead of silently attempting a direct connection.
static func configure_client(client: HTTPRequest, seconds: float) -> Dictionary:
	client.accept_gzip = false
	client.max_redirects = 0
	client.body_size_limit = Json.RESPONSE_BYTES
	client.timeout = seconds
	var proxy := OS.get_environment("HTTPS_PROXY")
	if proxy.is_empty(): proxy = OS.get_environment("https_proxy")
	if proxy.is_empty(): return {"ok": true, "proxy": false}
	if not proxy.begins_with("http://") or "@" in proxy:
		return {"ok": false}
	var host_port := proxy.trim_prefix("http://").trim_suffix("/").split(":")
	if host_port.size() != 2 or host_port[0].is_empty() or not host_port[1].is_valid_int():
		return {"ok": false}
	var port := int(host_port[1])
	if port < 1 or port > 65535: return {"ok": false}
	client.set_https_proxy(host_port[0], port)
	return {"ok": true, "proxy": true}

func submit(ticket: Dictionary, snapshot: Dictionary, legal_tools: Array) -> void:
	last_http = 0
	received_bytes = 0
	sent_bytes = 0
	if request_limit>0 and requests>=request_limit:
		completed.emit.call_deferred(ticket, {"status":"ALLOWANCE","cause":"REQUEST_LIMIT"})
		return
	if _active != null or Time.get_ticks_msec() < _retry_at:
		completed.emit.call_deferred(ticket, {"status": "BUSY", "cause":"IN_FLIGHT_OR_BACKOFF", "retry_at": _retry_at})
		return
	if not enabled or not capabilities().configured or ticket.provider != generation:
		completed.emit.call_deferred(ticket, {"status": "UNAVAILABLE","cause":"NOT_ENABLED"})
		return
	var client := HTTPRequest.new()
	add_child(client)
	var route := configure_client(client, request_seconds)
	if not route.ok:
		client.queue_free()
		completed.emit.call_deferred(ticket, {"status": "UNAVAILABLE","cause":"PROXY_CONFIGURATION"})
		return
	used_proxy = route.proxy
	_ticket = ticket.duplicate()
	_active = client
	client.request_completed.connect(_receive.bind(client, ticket, legal_tools), CONNECT_ONE_SHOT)
	var payload := JSON.stringify(Wire.request(snapshot, legal_tools),"",false)
	var headers := PackedStringArray(["Content-Type: application/json", "Accept: application/json",
		"Accept-Encoding: identity", "Authorization: Bearer " + OS.get_environment(_variable)])
	var err := client.request(API, headers, HTTPClient.METHOD_POST, payload)
	if err != OK:
		cancel(ticket)
		completed.emit.call_deferred(ticket, {"status": "UNAVAILABLE","cause":"REQUEST_START"})
		return
	sent_bytes = payload.to_utf8_buffer().size()
	requests += 1

# Keep HTTP, protocol and tool validation failures distinct. Never inspect a
# provider's error body or pass its text, headers or request ID to a logger.
static func classify(result: int, code: int, body: PackedByteArray, legal_tools: Array) -> Dictionary:
	match result:
		HTTPRequest.RESULT_SUCCESS: pass
		HTTPRequest.RESULT_TIMEOUT: return {"status":"TIMEOUT","cause":"TRANSPORT_TIMEOUT"}
		HTTPRequest.RESULT_BODY_SIZE_LIMIT_EXCEEDED: return {"status":"BAD_RESPONSE","cause":"BODY_LIMIT"}
		HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR: return {"status":"UNAVAILABLE","cause":"TLS"}
		HTTPRequest.RESULT_CANT_RESOLVE: return {"status":"UNAVAILABLE","cause":"DNS"}
		HTTPRequest.RESULT_CANT_CONNECT: return {"status":"UNAVAILABLE","cause":"CONNECT"}
		HTTPRequest.RESULT_REDIRECT_LIMIT_REACHED: return {"status":"UNAVAILABLE","cause":"REDIRECT"}
		HTTPRequest.RESULT_CHUNKED_BODY_SIZE_MISMATCH: return {"status":"BAD_RESPONSE","cause":"BODY_TRUNCATED"}
		HTTPRequest.RESULT_BODY_DECOMPRESS_FAILED: return {"status":"BAD_RESPONSE","cause":"CONTENT_ENCODING"}
		_: return {"status":"UNAVAILABLE","cause":"TRANSPORT"}
	match code:
		200: return Wire.decode(body,legal_tools)
		429: return {"status":"BUSY","cause":"HTTP_RATE"}
		400,404,422: return {"status":"INCOMPATIBLE","cause":"HTTP_REQUEST"}
		401,403: return {"status":"UNAUTHORIZED","cause":"HTTP_AUTH"}
		_: return {"status":"UNAVAILABLE","cause":"HTTP_STATUS"}

func _receive(result: int, code: int, headers: PackedStringArray, body: PackedByteArray,
		client: HTTPRequest, ticket: Dictionary, legal_tools: Array) -> void:
	if client != _active or ticket != _ticket: return
	_active = null
	_ticket = {}
	client.queue_free()
	last_http = code
	received_bytes = body.size()
	var reply := classify(result,code,body,legal_tools)
	if reply.status=="BUSY":
		var wait_seconds := 60
		for header in headers:
			if header.to_lower().begins_with("retry-after:"):
				var value := header.get_slice(":", 1).strip_edges()
				if value.is_valid_int(): wait_seconds = clampi(int(value), 1, 86400)
		_retry_at = Time.get_ticks_msec() + wait_seconds * 1000
		reply.retry_at = _retry_at
	if reply.status=="CALL":
		if reply.model!=observed_model: _verified = false
		observed_model = reply.model
	else:
		_verified = false
	completed.emit(ticket, reply)

func cancel(ticket: Dictionary) -> void:
	if not ticket.is_empty() and ticket != _ticket: return
	var old := _active
	_active = null
	_ticket = {}
	if is_instance_valid(old):
		old.cancel_request()
		old.queue_free()

func _exit_tree() -> void:
	cancel({})
