extends RefCounted
## Small JSON subset for provider packets. Godot JSON.parse would turn all
## numbers into floats and silently overwrite duplicate decoded keys.

const BODY_BYTES := 65536
# The outer Responses object can echo the tools and opaque reasoning.
# Bound that overhead separately. Budget 64 KiB for the indented tool
# echo, 96 KiB for opaque output and 32 KiB for framing and metadata.
# Only this aggregate is transport data. Commands still use CALL_BYTES.
const RESPONSE_BYTES := 192 * 1024
const CALL_BYTES := 8192
const MAX_DEPTH := 12
const MAX_ITEMS := 1024
var _envelope := false

var _source: String
var _cursor := 0
var _count := 0
var _error := ""

static func decode(bytes: PackedByteArray, limit := BODY_BYTES, envelope := false) -> Dictionary:
	if bytes.is_empty() or bytes.size() > limit:
		return {"ok": false, "code": "SIZE"}
	if not _unicode_valid(bytes):
		return {"ok": false, "code": "UTF8"}
	var parser = new()
	parser._envelope = envelope
	parser._source = bytes.get_string_from_utf8()
	var value = parser._value(1)
	parser._space()
	if not parser._error.is_empty():
		return {"ok": false, "code": parser._error}
	if parser._cursor != parser._source.length():
		return {"ok": false, "code": "TRAILING"}
	return {"ok": true, "value": value}

# Check before handing bytes to the engine: invalid sequences must neither
# log untrusted contents nor be repaired into another, valid, command.
static func _unicode_valid(bytes: PackedByteArray) -> bool:
	var i := 0
	while i < bytes.size():
		var b := bytes[i]
		i += 1
		if b == 0:
			return false
		if b < 128:
			continue
		if b < 0xc2 or b > 0xf4:
			return false
		var n := 1 if b < 0xe0 else (2 if b < 0xf0 else 3)
		if i + n > bytes.size():
			return false
		if (b == 0xe0 and bytes[i] < 0xa0) or (b == 0xed and bytes[i] >= 0xa0):
			return false
		if (b == 0xf0 and bytes[i] < 0x90) or (b == 0xf4 and bytes[i] >= 0x90):
			return false
		for j in n:
			if (bytes[i+j] & 0xc0) != 0x80:
				return false
		i += n
	return true

func _fail(code := "JSON") -> Variant:
	if _error.is_empty():
		_error = code
	return null

func _space() -> void:
	while _cursor < _source.length() and _source.unicode_at(_cursor) in [9, 10, 13, 32]:
		_cursor += 1

func _take(token: String) -> bool:
	if _source.substr(_cursor, token.length()) != token:
		return false
	_cursor += token.length()
	return true

func _value(depth: int) -> Variant:
	_count += 1
	# Responses echoes the supplied schemas. Its metadata can be deeper
	# and contain decimals. Function arguments are parsed again separately.
	if depth > (32 if _envelope else MAX_DEPTH) or _count > (16384 if _envelope else MAX_ITEMS):
		return _fail("COMPLEXITY")
	_space()
	if _cursor == _source.length():
		return _fail()
	match _source[_cursor]:
		"{":
			var obj := {}
			_cursor += 1
			_space()
			if _take("}"):
				return obj
			while _error.is_empty():
				_space()
				var key := _string()
				if obj.has(key):
					return _fail("DUPLICATE")
				_space()
				if not _take(":"):
					return _fail()
				obj[key] = _value(depth + 1)
				_space()
				if _take("}"):
					return obj
				if not _take(","):
					return _fail()
		"[":
			var items := []
			_cursor += 1
			_space()
			if _take("]"):
				return items
			while _error.is_empty():
				items.append(_value(depth + 1))
				_space()
				if _take("]"):
					return items
				if not _take(","):
					return _fail()
		'"':
			return _string()
		"t":
			if _take("true"): return true
		"f":
			if _take("false"): return false
		"n":
			if _take("null"): return null
		_:
			var negative := _take("-")
			var start := _cursor
			var number := 0
			while _cursor < _source.length():
				var digit := _source.unicode_at(_cursor) - 48
				if digit < 0 or digit > 9:
					break
				if _cursor - start >= 15:
					return _fail("INTEGER")
				number = number * 10 + digit
				_cursor += 1
			if _cursor == start or (_source[start] == "0" and ((not _envelope and negative) or _cursor > start + 1)):
				return _fail("INTEGER")
			# Sampling and billing metadata can use JSON decimal or exponent
			# notation. Never coerce one of these into a tool integer.
			var fractional := _take(".")
			if fractional and not _digits(): return _fail("NUMBER")
			var exponent := _take("e") or _take("E")
			if exponent:
				if not _take("-"): _take("+")
				if not _digits(): return _fail("NUMBER")
			if fractional or exponent:
				if not _envelope: return _fail("INTEGER")
				var value := _source.substr(start, _cursor - start).to_float()
				if not is_finite(value): return _fail("NUMBER")
				return -value if negative else value
			return -number if negative else number
	return _fail()

func _digits() -> bool:
	var start := _cursor
	while _cursor < _source.length() and _source.unicode_at(_cursor) >= 48 and _source.unicode_at(_cursor) <= 57:
		_cursor += 1
	return _cursor>start

func _hex4() -> int:
	if _cursor + 4 > _source.length():
		return -1
	var value := 0
	for i in 4:
		var digit := "0123456789abcdef".find(_source[_cursor].to_lower())
		if digit == -1:
			return -1
		_cursor += 1
		value = value * 16 + digit
	return value

func _string() -> String:
	if not _take('"'):
		_fail()
		return ""
	var result := ""
	var start := _cursor
	while _cursor < _source.length():
		var c := _source.unicode_at(_cursor)
		_cursor += 1
		if c == 34:
			return result + _source.substr(start, _cursor - start - 1)
		if c < 32:
			break
		if c != 92:
			continue
		result += _source.substr(start, _cursor - start - 1)
		if _cursor == _source.length():
			break
		var esc := _source[_cursor]
		_cursor += 1
		if esc == "u":
			var code := _hex4()
			if code >= 0xd800 and code <= 0xdbff:
				if not _take("\\u"):
					break
				var low := _hex4()
				if low < 0xdc00 or low > 0xdfff:
					break
				code = 0x10000 + (code - 0xd800) * 1024 + low - 0xdc00
			if code <= 0 or (code >= 0xdc00 and code <= 0xdfff):
				break
			result += String.chr(code)
		else:
			var index := '"\\/bfnrt'.find(esc)
			if index < 0:
				break
			result += '"\\/\b\f\n\r\t'[index]
		start = _cursor
	_fail("STRING")
	return ""
