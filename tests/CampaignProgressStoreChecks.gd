extends Node
## Native isolated real config I/O and simulated failure injection.
## Never fills a disk, alters the actual player file, or claims OS-level fsync.
const Store:=preload("res://scripts/campaign/CampaignProgressStore.gd")
const Atomic:=preload("res://scripts/campaign/AtomicConfigStore.gd")
const Journal:=preload("res://scripts/campaign/PilgrimChronicle.gd")
var checks:=0
var failures:=0
var folder:=""
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",what)
func _text(path:String)->String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
func _put(path:String,text:String)->void:
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if file==null:
		check(false,"controlled test fixture write")
		return
	file.store_string(text)
	file.close()
func _known_backup(path:String,revision:int)->bool:
	for p in [path+".bak",path+".bak.1"]:
		if not FileAccess.file_exists(p):continue
		var cfg:=ConfigFile.new()
		if cfg.load(p)!=OK:continue
		var inspected:=Store.validate(cfg)
		if inspected.status=="ok" and inspected.revision==revision:return true
	return false
func _contains_archive(path:String,bytes:String)->bool:
	for file in DirAccess.get_files_at(folder):
		if file.begins_with(path.get_file()+".corrupt.") and _text(folder.path_join(file))==bytes:return true
	return false

func _ready()->void:
	folder="user://progress-store-fixture-"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec())
	check(DirAccess.make_dir_absolute(folder)==OK,"unique isolated I/O fixture directory")
	var path:=folder.path_join("progress.cfg")
	var blank:=Store.load_progress(path)
	check(blank.ok and blank.writable and blank.revision==0 and blank.status=="new" and blank.normal.is_empty(),"absent save is clean new profile")
	# Legacy v1 ConfigFile fixture, including unrelated legitimate settings.
	var old:=ConfigFile.new()
	old.set_value("campaign","completed",["cloister"])
	old.set_value("campaign","hard_completed",["cloister"])
	old.set_value("display","illustrative_setting","keep me exactly")
	check(old.save(path)==OK,"legacy controlled config fixture")
	var old_bytes:=_text(path)
	var mixed_legacy:=folder.path_join("legacy-filter.cfg")
	var legacy:=ConfigFile.new()
	legacy.set_value("campaign","completed",["cloister","cloister","bogus",19])
	legacy.set_value("campaign","hard_completed",["cloister","foundry","bogus",8])
	legacy.save(mixed_legacy)
	var filtered:=Store.load_progress(mixed_legacy)
	check(filtered.ok and filtered.normal==["cloister"] and filtered.hard==["cloister"],"v1 preserves prior known-only duplicate-filter migration")
	var migrated:=Store.load_progress(path)
	check(migrated.ok and migrated.revision==0 and migrated.normal==["cloister"] and migrated.hard==["cloister"],"legacy lists load without change")
	check(migrated.chronicle.realms.cloister.normal.cleared and migrated.chronicle.realms.cloister.normal.clear_roles.is_empty(),"legacy Chronicle migration does not invent role")
	var observed:Dictionary=Journal.record_terminal(migrated.chronicle,"foundry","normal",3,false,"pilgrim",true,["moon_ferry"]).state
	var saved:=Store.save_progress(path,migrated.normal,migrated.hard,observed,migrated.revision)
	check(saved.ok and saved.revision==1 and saved.chronicle==observed,"validated version2 write and actual observed record")
	check(_text(path+".bak")==old_bytes and _known_backup(path,0),"exact old v1 bytes retained as known-good backup")
	var parsed:=ConfigFile.new()
	check(parsed.load(path)==OK and parsed.get_value("display","illustrative_setting","")=="keep me exactly","unrelated valid config retained")
	check(parsed.get_value("campaign","version")==2 and parsed.get_value("campaign","checksum")==Atomic.digest_config(parsed,"campaign","checksum"),"version/hash covers actual published config")
	var second:=Store.save_progress(path,["cloister","foundry"],["cloister"],observed,1)
	check(second.ok and second.revision==2 and second.normal==["cloister","foundry"],"second revision publishes")
	check(_known_backup(path,1),"prior valid revision retained")
	var stable_bytes:=_text(path)
	var stable:=Store.load_progress(path)
	check(not Store.save_progress(path,["cloister"],[],Journal.empty(),1).ok and _text(path)==stable_bytes,"stale revision refuses without altering good primary")
	check(not Store.save_progress(path,["cloister"],["foundry"],Journal.empty(),2).ok and _text(path)==stable_bytes,"invalid Hard prerequisite cannot be saved")
	# Simulated write, validation, rotate, publish and post-publish failures.
	# Each stage operates in the unique fixture; no real out-of-space attempt.
	for fault in ["temp_write","temp_verify","backup_rotate","backup_rename","publish_rename","publish_verify"]:
		var failed:=Store.save_progress(path,["cloister","foundry","observatory"],["cloister"],stable.chronicle,2,fault)
		check(not failed.ok and not failed.warning.is_empty(),"injected failure reported: "+fault)
		var loaded:=Store.load_progress(path)
		check(loaded.ok and loaded.revision==2 and loaded.normal==stable.normal and loaded.chronicle==stable.chronicle,"previous validated state survives "+fault)
		check(_text(path)==stable_bytes,"old primary bytes unchanged/restored "+fault)
	# Simulate publish failure plus failed immediate restoration. A later
	# ordinary load must restore the latest validated backup, not pending data.
	var stranded:=Store.save_progress(path,["cloister","foundry","observatory"],["cloister"],stable.chronicle,2,"restore")
	check(not stranded.ok and not FileAccess.file_exists(path) and _known_backup(path,2),"injected immediate restore failure retains known-good latest backup")
	var readonly:=Store.load_progress(path,false)
	check(readonly.ok and readonly.revision==2 and readonly.status=="recovered" and not FileAccess.file_exists(path),"read-only startup may recover validated payload without modifying files")
	var restored:=Store.load_progress(path)
	check(restored.ok and restored.revision==2 and FileAccess.file_exists(path) and _text(path)==stable_bytes,"next read restores missing primary from backup")
	check(_known_backup(path,2),"restoration retains backup")
	# A stale primary plus two byte-identical newer validated backups can
	# occur after an interrupted/manual recovery. Never retire the selected
	# newest source while rotating a backup for the older primary.
	var dual:=folder.path_join("dual.cfg")
	_put(dual,_text(path+".bak"))
	var dual_old:=Store.load_progress(dual)
	# If the rotating slot above holds rev2 already, use the known legacy
	# fixture to make the lower primary explicit (valid revision0).
	if not dual_old.ok or dual_old.revision>=2:_put(dual,old_bytes)
	_put(dual+".bak",stable_bytes)
	_put(dual+".bak.1",stable_bytes)
	var dual_before:=Store.load_progress(dual)
	check(dual_before.ok and dual_before.revision==2 and dual_before.status=="recovered","newest identical backup selected over stale primary")
	var dual_failed:=Store.save_progress(dual,["cloister","foundry","observatory"],stable.hard,stable.chronicle,2,"publish_rename")
	check(not dual_failed.ok and _text(dual)==stable_bytes,"failed publish restores exact newest generation, not stale primary")
	check(_known_backup(dual,2) and Store.load_progress(dual).revision==2,"newest backup retained after duplicate-slot rotation")
	# Successful rotation after faults.
	var third:=Store.save_progress(path,stable.normal,stable.hard,stable.chronicle,2)
	check(third.ok and third.revision==3 and _known_backup(path,2),"successful later save retains prior revision")
	# Parseable corruption: modify one progression field without checksum.
	# Fallback must not accept misleading partial/modified data.
	var changed:=ConfigFile.new()
	changed.load(path)
	changed.set_value("campaign","completed",["cloister","foundry","observatory"])
	changed.save(path)
	var corrupt_bytes:=_text(path)
	var recovered:=Store.load_progress(path)
	check(recovered.ok and recovered.status=="recovered" and recovered.revision==2 and recovered.normal==stable.normal,"checksum corruption recovers only validated backup")
	check(_text(path)==corrupt_bytes,"read preserves corrupt primary bytes")
	var repaired:=Store.save_progress(path,recovered.normal,recovered.hard,recovered.chronicle,recovered.revision)
	check(repaired.ok and repaired.revision==3 and _contains_archive(path,corrupt_bytes),"recovery save archives corrupt bytes rather than deleting")
	check(_known_backup(path,2),"recovery keeps validated backup")
	# Valid-looking future file must block fallback write, even if an old
	# known-good backup exists and the future schema lacks legacy fields.
	var future:=ConfigFile.new()
	future.set_value("campaign","version",99)
	future.set_value("campaign","new_format","opaque future")
	future.save(path)
	var future_bytes:=_text(path)
	var blocked:=Store.load_progress(path)
	check(not blocked.writable and blocked.status=="blocked","future primary version blocks writes")
	check(not Store.save_progress(path,[],[],Journal.empty(),2).ok and _text(path)==future_bytes,"future primary bytes never overwritten")
	# Corrupt-only save cannot silently reset player progress.
	var bad:=folder.path_join("bad.cfg")
	var bad_bytes:="[campaign]\ncompleted=["
	_put(bad,bad_bytes)
	var unavailable:=Store.load_progress(bad)
	check(not unavailable.ok and not unavailable.writable and not unavailable.warning.is_empty(),"truncated only copy blocks saving")
	check(not Store.save_progress(bad,[],[],Journal.empty(),0).ok and _text(bad)==bad_bytes,"truncated only copy is preserved")
	# Unknown future backup blocks migration of an otherwise valid primary.
	var mixed:=folder.path_join("mixed.cfg")
	var first:=Store.save_progress(mixed,[],[],Journal.empty(),0)
	check(first.ok,"new profile gets initial real revision")
	var first_bytes:=_text(mixed)
	future.save(mixed+".bak")
	var mixed_load:=Store.load_progress(mixed)
	check(mixed_load.ok and not mixed_load.writable and mixed_load.status=="blocked","future backup is not silently discarded")
	check(not Store.save_progress(mixed,["cloister"],[],Journal.empty(),1).ok and _text(mixed)==first_bytes,"read-only valid primary preserved beside future backup")
	# Cleanup only the unique fixture's generated regular files.
	for file in DirAccess.get_files_at(folder):DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	print("RESULT campaign progress store checks=",checks," failures=",failures)
	get_tree().quit(0 if failures==0 else 1)
