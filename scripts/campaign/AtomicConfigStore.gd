extends RefCounted
## Recoverable same-directory publication. Godot 4.8 Windows overwrite rename
## may remove an existing destination before moving. Therefore every rename
## here targets an absent sibling, never replacing a good primary in place.
## A crash between moving primary to backup and publishing temp is recovered
## from a known-good backup. This is application-atomic recovery, not a
## power-loss/fsync guarantee or concurrent multi-process locking mechanism.
## Validator(ConfigFile) -> {status:"ok",revision:int,payload:Dictionary}
## or status "corrupt"/"unsupported". No user data is printed.
const MAX_BYTES:=262144

static func digest_config(cfg:ConfigFile,checksum_section:String="",checksum_key:String="")->String:
	var entries:=[]
	var sections:=cfg.get_sections()
	sections.sort()
	for section in sections:
		var keys:=cfg.get_section_keys(section)
		keys.sort()
		for key in keys:
			if section==checksum_section and key==checksum_key:continue
			entries.append([section,key,var_to_str(cfg.get_value(section,key))])
	return JSON.stringify(entries).sha256_text()

static func _paths(path:String)->Array:
	return [path,path+".bak",path+".bak.1"]

static func _exists(path:String)->bool:
	return FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path)

static func _fresh_sibling(path:String,tag:String)->String:
	var prefix:=path+"."+tag+"."+str(OS.get_process_id())+"."+str(Time.get_ticks_usec())
	var candidate:=prefix
	var index:=0
	while _exists(candidate):
		index+=1
		candidate=prefix+"."+str(index)
	return candidate

static func _probe(path:String,validator:Callable)->Dictionary:
	if not _exists(path):return {"status":"missing","source":path}
	var file:=FileAccess.open(path,FileAccess.READ)
	if file==null:return {"status":"corrupt","source":path}
	if file.get_length()<=0 or file.get_length()>MAX_BYTES:
		file.close()
		return {"status":"corrupt","source":path}
	var source:=file.get_as_text()
	file.close()
	# Generated saves end with a complete value. A file cut immediately
	# after an opening container cannot parse; reject without logging its text.
	var stripped:=source.strip_edges()
	if stripped.is_empty() or stripped.ends_with("[") or stripped.ends_with("{") or stripped.ends_with("("):return {"status":"corrupt","source":path}
	var cfg:=ConfigFile.new()
	if cfg.parse(source)!=OK:return {"status":"corrupt","source":path}
	var inspected=validator.call(cfg)
	if not inspected is Dictionary:return {"status":"corrupt","source":path}
	if inspected.get("status")=="unsupported":return {"status":"unsupported","source":path}
	if inspected.get("status")!="ok" or not inspected.get("revision") is int or inspected.revision<0 or not inspected.get("payload") is Dictionary:
		return {"status":"corrupt","source":path}
	return {"status":"ok","source":path,"config":cfg,"revision":inspected.revision,"payload":inspected.payload,"digest":digest_config(cfg)}

static func _result(probe:Dictionary,ok:bool,writable:bool,status:String,warning:String)->Dictionary:
	return {"ok":ok,"writable":writable,"status":status,"revision":probe.get("revision",0),
		"payload":probe.get("payload",{}),"config":probe.get("config",ConfigFile.new()),
		"source":probe.get("source",""),"warning":warning}

static func load_config(path:String,validator:Callable,restore_missing:=true)->Dictionary:
	var primary:=_probe(path,validator)
	var best:Dictionary={}
	var unsupported:=false
	var present:=false
	var conflict:=false
	for sibling in _paths(path):
		var inspected:=primary if sibling==path else _probe(sibling,validator)
		if inspected.status!="missing":present=true
		if inspected.status=="unsupported":unsupported=true
		if inspected.status=="ok":
			if best.is_empty() or inspected.revision>best.revision:
				best=inspected
				conflict=false
			elif inspected.revision==best.revision and inspected.digest!=best.digest:
				conflict=true
	if primary.status=="unsupported":
		return _result({},false,false,"blocked","Save uses a newer unsupported version. Files were preserved.")
	if unsupported:
		# A downgraded executable must not erase a future backup either.
		return _result(best,not best.is_empty(),false,"blocked","A newer save backup exists. Saving is disabled; files were preserved.")
	if conflict:
		return _result(best,not best.is_empty(),false,"blocked","Conflicting progress copies have the same revision. Saving is disabled; files were preserved.")
	if not best.is_empty():
		if best.source==path:return _result(best,true,true,"ok","")
		if primary.status=="missing" and restore_missing and _restore(path,best.source,validator):
			return _result(_probe(path,validator),true,true,"recovered","Restored a validated progress backup. Backup was preserved.")
		return _result(best,true,true,"recovered","Recovered a validated progress backup. Existing files were preserved.")
	if present:return _result({},false,false,"blocked","Progress could not be read. Existing files were preserved; saving is disabled.")
	return _result({},true,true,"new","")

static func _write_text(path:String,content:String)->bool:
	if _exists(path) or content.to_utf8_buffer().size()>MAX_BYTES:return false
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if file==null:return false
	file.store_string(content)
	file.flush()
	var error:=file.get_error()
	file.close()
	return error==OK

static func _rename_absent(from:String,to:String)->bool:
	if not _exists(from) or _exists(to):return false
	return DirAccess.rename_absolute(from,to)==OK

static func _archive(path:String,tag:String)->bool:
	if not _exists(path):return true
	return _rename_absent(path,_fresh_sibling(path,tag))

static func _remove_temp(path:String)->void:
	# Only our uniquely generated uncommitted temp is removable here.
	if FileAccess.file_exists(path):DirAccess.remove_absolute(path)

static func _same(probe:Dictionary,expected:Dictionary,digest:String)->bool:
	return probe.status=="ok" and probe.revision==expected.revision and probe.payload==expected.payload and probe.digest==digest

static func _backup_slot(path:String,validator:Callable,retain_source:String="")->String:
	var backups:=[path+".bak",path+".bak.1"]
	for slot in backups:
		if not _exists(slot):return slot
	var first:=_probe(backups[0],validator)
	var second:=_probe(backups[1],validator)
	# Never clobber corrupt bytes; preserve them alongside the store.
	for item in [first,second]:
		if item.status=="corrupt":
			return item.source if _archive(item.source,"corrupt") else ""
	if first.status!="ok" or second.status!="ok":return ""
	# Both valid and primary is still untouched: only the older redundant
	# backup may be retired to free a destination. Other copies remain valid.
	var oldest:String=first.source if first.revision<=second.revision else second.source
	# A validated backup can be newer than the existing primary. Keep the
	# actual selected source (including equal-revision duplicate backups),
	# so rollback can always restore the newest prior generation.
	if oldest==retain_source:oldest=second.source if oldest==first.source else first.source
	return oldest if DirAccess.remove_absolute(oldest)==OK else ""

static func _restore(path:String,backup:String,validator:Callable)->bool:
	if _exists(path) or backup.is_empty():return false
	var source:=_probe(backup,validator)
	if source.status!="ok":return false
	var temp:=_fresh_sibling(path,"restore")
	if not _write_text(temp,source.config.encode_to_text()):
		_remove_temp(temp)
		return false
	if not _same(_probe(temp,validator),source,source.digest) or not _rename_absent(temp,path):
		_remove_temp(temp)
		return false
	return _same(_probe(path,validator),source,source.digest)

static func _failure(path:String,validator:Callable,message:String)->Dictionary:
	var current:=load_config(path,validator,false)
	current.ok=false
	current.warning=message+((" "+current.warning) if current.warning!="" else "")
	return current

static func _rollback(path:String,backup:String,validator:Callable)->void:
	# Preserve bytes even if a candidate failed its post-publish validation.
	if _exists(path) and not _archive(path,"failed"):return
	_restore(path,backup,validator)

static func save_config(path:String,cfg:ConfigFile,validator:Callable,expected_revision:int,fault:String="")->Dictionary:
	# Fault injection is only for the native fixture; never fill a real disk.
	var current:=load_config(path,validator)
	if not current.writable or not current.ok:return _failure(path,validator,"Progress was not saved.")
	if expected_revision!=current.revision:return _failure(path,validator,"Progress changed since it was loaded. Reload before saving.")
	var intended=validator.call(cfg)
	if not intended is Dictionary or intended.get("status")!="ok" or intended.get("revision")!=expected_revision+1:
		return _failure(path,validator,"Invalid next progress revision; not saved.")
	var digest:=digest_config(cfg)
	var temp:=_fresh_sibling(path,"pending")
	if fault=="temp_write" or not _write_text(temp,cfg.encode_to_text()):
		_remove_temp(temp)
		return _failure(path,validator,"Could not write progress temporary file.")
	if fault=="temp_verify" or not _same(_probe(temp,validator),intended,digest):
		_remove_temp(temp)
		return _failure(path,validator,"Temporary progress failed validation.")
	# Revalidate revision and source immediately before moving any file.
	var latest:=load_config(path,validator)
	if not latest.ok or not latest.writable or latest.revision!=expected_revision or latest.source!=current.source or latest.payload!=current.payload or digest_config(latest.config)!=digest_config(current.config):
		_remove_temp(temp)
		return _failure(path,validator,"Progress changed before publication; not saved.")
	var backup:String=current.source if current.source!=path else ""
	var primary:=_probe(path,validator)
	var archived_corrupt:=false
	if fault in ["backup_rename","backup_rotate"]:
		_remove_temp(temp)
		return _failure(path,validator,"Could not preserve previous progress.")
	if primary.status=="ok":
		var slot:=_backup_slot(path,validator,backup)
		if slot.is_empty() or not _rename_absent(path,slot):
			_remove_temp(temp)
			return _failure(path,validator,"Could not preserve previous progress.")
		# Prefer the newest previously validated source; if it was primary,
		# that exact prior generation now lives in the selected backup slot.
		if current.source==path or backup.is_empty():backup=slot
	elif primary.status=="corrupt":
		if not _archive(path,"corrupt"):
			_remove_temp(temp)
			return _failure(path,validator,"Could not preserve unreadable primary progress.")
		archived_corrupt=true
	elif primary.status!="missing":
		_remove_temp(temp)
		return _failure(path,validator,"Primary progress changed or is unsupported.")
	if fault in ["publish_rename","restore"] or not _rename_absent(temp,path):
		_remove_temp(temp)
		if fault!="restore":_restore(path,backup,validator)
		return _failure(path,validator,"Could not publish new progress; previous data retained.")
	var published:=_probe(path,validator)
	if fault=="publish_verify" or not _same(published,intended,digest):
		_rollback(path,backup,validator)
		return _failure(path,validator,"Published progress failed validation; previous data retained.")
	var warning:="" if not archived_corrupt else "Saved recovered progress; unreadable primary archived."
	return _result(published,true,true,"ok",warning)
