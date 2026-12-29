extends RefCounted
## Campaign-only player UI preferences. Fixed allowlist, no service/provider
## state, no account configuration, no gameplay or progression authority.
## Caller applies only in fidelity mode, after E/R defaults exist and before
## building the title/options UI. Legacy never loads or writes this profile.
const Store:=preload("res://scripts/campaign/AtomicConfigStore.gd")
const PATH:="user://player-settings-v1.cfg"
const VERSION:=1
const DISPLAY_MODES:=["borderless","windowed"]
const SECTION:="settings"
const BINDINGS:="bindings"
const ACTIONS:=["move_up","move_left","move_down","move_right","cast_spell","switch_spell","interact_world"]
const PRIMARY:={"move_up":KEY_W,"move_left":KEY_A,"move_down":KEY_S,"move_right":KEY_D,"cast_spell":KEY_Q,"switch_spell":KEY_R,"interact_world":KEY_E}
const ALTERNATE:={"move_up":KEY_UP,"move_left":KEY_LEFT,"move_down":KEY_DOWN,"move_right":KEY_RIGHT}
# Unshifted punctuation, as physical keyboard keycodes. Enter/Space/Tab,
# Escape, F1–F4, 1–6, modifier keys and scrolling/navigation remain reserved.
const SAFE_PUNCTUATION:=[39,44,45,46,47,59,61,91,92,93,96]

var path:String
var values:Dictionary=defaults()
var revision:=0
var writable:=true
var last_result:Dictionary={}

func _init(profile_path:=PATH)->void:
	path=profile_path

static func defaults()->Dictionary:
	return {"version":VERSION,"muted":false,"large_text":false,"reduced_motion":false,"language":"en","display_mode":"borderless","bindings":PRIMARY.duplicate()}

static func valid_code(action:String,code:Variant)->bool:
	if action not in ACTIONS or not code is int:return false
	if ALTERNATE.has(action) and code==ALTERNATE[action]:return true
	return (code>=KEY_A and code<=KEY_Z) or (code>=KEY_F5 and code<=KEY_F12) or code in [KEY_0,KEY_7,KEY_8,KEY_9] or code in SAFE_PUNCTUATION

static func valid_bindings(keys:Dictionary)->bool:
	var seen:Dictionary={}
	for action in ACTIONS:
		var code:Variant=keys.get(action,0)
		if not valid_code(action,code) or seen.has(code):return false
		seen[code]=action
		# Native movement arrows remain usable and cannot be stolen by
		# another action, even if its own primary has been remapped.
		for other in ALTERNATE:
			if other!=action and code==ALTERNATE[other]:return false
	return true

static func sanitize(raw:Variant)->Dictionary:
	var clean:=defaults()
	if not raw is Dictionary:return clean
	for field in ["muted","large_text","reduced_motion"]:
		if raw.get(field) is bool:clean[field]=raw[field]
	if raw.get("language") is String and raw.language in ["en","ru"]:clean.language=raw.language
	# Older v1 files omit this optional preference; default borderless.
	if raw.get("display_mode") is String and raw.display_mode in DISPLAY_MODES:clean.display_mode=raw.display_mode
	var keys:Variant=raw.get("bindings")
	if keys is Dictionary:
		for action in ACTIONS:
			if keys.has(action) and valid_code(action,keys[action]):clean.bindings[action]=keys[action]
	# A broken or duplicate map must never strand a control. Valid
	# individual fields can survive; ambiguous conflicts restore the
	# complete known-good primary map, not an arbitrary winner.
	if not valid_bindings(clean.bindings):clean.bindings=PRIMARY.duplicate()
	return clean

func set_flags(muted:bool,large_text:bool,reduced_motion:bool)->void:
	values.muted=muted
	values.large_text=large_text
	values.reduced_motion=reduced_motion

func set_language(language:String)->bool:
	if language not in ["en","ru"]:return false
	values.language=language
	return true

func set_display_mode(mode:String)->bool:
	if mode not in DISPLAY_MODES:return false
	values.display_mode=mode
	return true

func set_binding(action:String,code:int)->bool:
	if not valid_code(action,code):return false
	var next:Dictionary=values.bindings.duplicate()
	next[action]=code
	if not valid_bindings(next):return false
	values.bindings=next
	return true

func bind_event(action:String,event:InputEventKey)->bool:
	if event==null or not event.pressed or event.echo or event.alt_pressed or event.ctrl_pressed or event.shift_pressed or event.meta_pressed:return false
	var code:=int(event.physical_keycode if event.physical_keycode else event.keycode)
	return set_binding(action,code)

func binding_codes(action:String)->Array:
	if action not in ACTIONS:return []
	var clean:=sanitize(values)
	var events:=[clean.bindings[action]]
	if ALTERNATE.has(action) and ALTERNATE[action] not in events:events.append(ALTERNATE[action])
	return events

func apply_bindings()->void:
	# The integration must call this only for fidelity mode. Recreate
	# known physical events instead of retaining arbitrary stale events.
	for action in ACTIONS:
		if not InputMap.has_action(action):InputMap.add_action(action)
		InputMap.action_erase_events(action)
		for code in binding_codes(action):
			var event:=InputEventKey.new()
			event.physical_keycode=code
			InputMap.action_add_event(action,event)

func _validate_config(cfg:ConfigFile)->Dictionary:
	var version:Variant=cfg.get_value(SECTION,"version",null)
	if not version is int:return {"status":"corrupt"}
	if version>VERSION:return {"status":"unsupported"}
	if version!=VERSION:return {"status":"corrupt"}
	var rev:Variant=cfg.get_value(SECTION,"revision",null)
	var checksum:Variant=cfg.get_value(SECTION,"checksum",null)
	if not rev is int or rev<=0 or rev>2147483647 or not checksum is String:return {"status":"corrupt"}
	if checksum!=Store.digest_config(cfg,SECTION,"checksum"):return {"status":"corrupt"}
	var raw:Dictionary={"bindings":{}}
	for field in ["muted","large_text","reduced_motion"]:
		raw[field]=cfg.get_value(SECTION,field,null)
	raw.language=cfg.get_value(SECTION,"language",null)
	raw.display_mode=cfg.get_value(SECTION,"display_mode","borderless")
	for action in ACTIONS:
		raw.bindings[action]=cfg.get_value(BINDINGS,action,null)
	return {"status":"ok","revision":rev,"payload":sanitize(raw)}

func load_profile()->Dictionary:
	var result:=Store.load_config(path,_validate_config)
	last_result=result
	values=sanitize(result.get("payload",{}))
	revision=int(result.get("revision",0))
	writable=bool(result.get("writable",false))
	return result

func save_profile(fault:="")->Dictionary:
	if not writable or revision<0 or revision>=2147483647:
		last_result={"ok":false,"writable":false,"status":"blocked","revision":revision,"warning":"Player settings are read-only."}
		return last_result
	values=sanitize(values)
	# Intentionally construct only these fields. Even a checksum-valid
	# foreign section cannot be copied into the saved player profile.
	var cfg:=ConfigFile.new()
	cfg.set_value(SECTION,"version",VERSION)
	cfg.set_value(SECTION,"revision",revision+1)
	for field in ["muted","large_text","reduced_motion"]:cfg.set_value(SECTION,field,values[field])
	cfg.set_value(SECTION,"language",values.language)
	cfg.set_value(SECTION,"display_mode",values.display_mode)
	for action in ACTIONS:cfg.set_value(BINDINGS,action,values.bindings[action])
	cfg.set_value(SECTION,"checksum",Store.digest_config(cfg,SECTION,"checksum"))
	var result:=Store.save_config(path,cfg,_validate_config,revision,fault)
	last_result=result
	if result.get("ok",false):revision=int(result.get("revision",revision+1))
	writable=bool(result.get("writable",false))
	return result
