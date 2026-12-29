extends RefCounted
## Versioned campaign ConfigFile codec. Historical v1 clear arrays remain
## sole authority for unlocks; Chronicle never grants an extra clear.
## Version 2 has a monotonic revision and full-config checksum for corruption
## detection, not a security signature. Other valid config keys are retained.
const Atomic:=preload("res://scripts/campaign/AtomicConfigStore.gd")
const Chronicle:=preload("res://scripts/campaign/PilgrimChronicle.gd")
const VERSION:=2
const SECTION:="campaign"
const CHECKSUM:="checksum"

static func _clear_list(value:Variant,strict:=true)->Dictionary:
	if not value is Array:return {"valid":false,"ids":[]}
	var ids:=[]
	for id in value:
		if not id is String or id not in Chronicle.REALMS:
			if strict:return {"valid":false,"ids":[]}
			continue
		if id not in ids:ids.append(id)
	return {"valid":true,"ids":ids}

static func _known_chronicle(value:Variant)->bool:
	return value is Dictionary and (value.is_empty() or (value.get("version") is int and value.get("version")==Chronicle.VERSION))

static func validate(cfg:ConfigFile)->Dictionary:
	var version=cfg.get_value(SECTION,"version",1)
	if not version is int:return {"status":"corrupt"}
	if version>VERSION:return {"status":"unsupported"}
	if version not in [1,VERSION]:return {"status":"corrupt"}
	var saved_chronicle=cfg.get_value(SECTION,"chronicle",{})
	if saved_chronicle is Dictionary and saved_chronicle.get("version") is int and saved_chronicle.version>Chronicle.VERSION:
		return {"status":"unsupported"}
	if not _known_chronicle(saved_chronicle) or not cfg.has_section_key(SECTION,"completed"):return {"status":"corrupt"}
	var normal:=_clear_list(cfg.get_value(SECTION,"completed"),version==VERSION)
	var hard:=_clear_list(cfg.get_value(SECTION,"hard_completed",[]),version==VERSION)
	if not normal.valid or not hard.valid:return {"status":"corrupt"}
	var legitimate_hard:Array=hard.ids.filter(func(id):return id in normal.ids)
	var revision:=0
	if version==VERSION:
		if not cfg.has_section_key(SECTION,"hard_completed") or not cfg.has_section_key(SECTION,"chronicle"):return {"status":"corrupt"}
		var number=cfg.get_value(SECTION,"revision",0)
		var checksum=cfg.get_value(SECTION,CHECKSUM,"")
		if not number is int or number<1 or not checksum is String or checksum!=Atomic.digest_config(cfg,SECTION,CHECKSUM):return {"status":"corrupt"}
		if normal.ids!=cfg.get_value(SECTION,"completed") or legitimate_hard!=cfg.get_value(SECTION,"hard_completed"):return {"status":"corrupt"}
		revision=number
	var chronicle:=Chronicle.migrate_clears(saved_chronicle,normal.ids,legitimate_hard)
	if version==VERSION and chronicle!=saved_chronicle:return {"status":"corrupt"}
	return {"status":"ok","revision":revision,"payload":{"normal":normal.ids,"hard":legitimate_hard,"chronicle":chronicle}}

static func _flatten(result:Dictionary)->Dictionary:
	var payload:Dictionary=result.get("payload",{})
	return {"ok":result.ok,"writable":result.writable,"status":result.status,"revision":result.revision,
		"normal":payload.get("normal",[]),"hard":payload.get("hard",[]),
		"chronicle":payload.get("chronicle",Chronicle.empty()),"warning":result.warning}

static func load_progress(path:String,restore_missing:=true)->Dictionary:
	return _flatten(Atomic.load_config(path,validate,restore_missing))

static func save_progress(path:String,normal:Array,hard:Array,chronicle:Dictionary,expected_revision:int,fault:String="")->Dictionary:
	var current:=Atomic.load_config(path,validate)
	if not current.ok or not current.writable or current.revision!=expected_revision:
		current.ok=false
		if current.warning=="":current.warning="Progress changed since loading. Reload before saving."
		return _flatten(current)
	var n:=_clear_list(normal)
	var h:=_clear_list(hard)
	if not n.valid or not h.valid or normal!=n.ids or hard!=h.ids or h.ids.any(func(id):return id not in n.ids) or not _known_chronicle(chronicle):
		current.ok=false
		current.warning="Invalid campaign progress; nothing was saved."
		return _flatten(current)
	# Valid existing config is the source of unrelated keys; never load corrupt
	# or unsupported files into a writable replacement. The backup remains.
	var cfg:ConfigFile=current.config
	cfg.set_value(SECTION,"version",VERSION)
	cfg.set_value(SECTION,"revision",expected_revision+1)
	cfg.set_value(SECTION,"completed",n.ids)
	cfg.set_value(SECTION,"hard_completed",h.ids)
	cfg.set_value(SECTION,"chronicle",Chronicle.migrate_clears(chronicle,n.ids,h.ids))
	cfg.set_value(SECTION,CHECKSUM,Atomic.digest_config(cfg,SECTION,CHECKSUM))
	return _flatten(Atomic.save_config(path,cfg,validate,expected_revision,fault))
