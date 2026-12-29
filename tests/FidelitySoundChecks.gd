extends Node
## Actual imported original PCM and pure voice budget; no user data or
## graphical audio device required. Real event wiring checked in separate
## native campaign fixtures.
const Mix:=preload("res://scripts/campaign/FidelitySoundMix.gd")
var checks:=0
var failures:=0
func check(ok:bool,what:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+what)
	if not ok:failures+=1
func _ready()->void:_run.call_deferred()
func _run()->void:
	GameManager.fidelity_mode=true
	AudioBus.set_muted(false)
	AudioBus.fixture_reset()
	var dir:="res://assets/sfx/fidelity/"
	var manifest:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(dir+"manifest.json"))
	check(manifest.files.size()==34 and manifest.sample_rate==22050 and manifest.original,"original deterministic audio inventory")
	for id in manifest.files:
		var stream:=load(dir+id+".wav") as AudioStreamWAV
		check(stream!=null and stream.format==AudioStreamWAV.FORMAT_16_BITS and not stream.stereo and stream.mix_rate==22050,"actual imported PCM16 original "+id)
		if stream==null:continue
		var bytes:PackedByteArray=stream.data
		var frames:=bytes.size()/2
		var peak:=0.0
		for i in frames:peak=maxf(peak,absf(float(bytes.decode_s16(i*2))/32767.0))
		check(frames==manifest.files[id].frames and peak<=0.401 and is_equal_approx(stream.get_length(),float(frames)/22050.0),"actual sample and peak bound "+id)
		if id.begins_with("amb_") or id=="ritual_bed":
			var seam:=absf(float(bytes.decode_s16(0)-bytes.decode_s16(bytes.size()-2))/32767.0)
			check(seam<0.015 and peak<0.07,"actual quiet seamless loop "+id)
		else:
			check(bytes.decode_s16(0)==0 and bytes.decode_s16(bytes.size()-2)==0 and stream.get_length()<1.25,"soft one-shot edges "+id)
	for id in Mix.EFFECTS:
		var mapped:bool=id.begins_with("resonance_") or manifest.files.has(id)
		check(mapped,"bounded mix asset or retained original resonance "+id)
	var m:=Mix.new()
	var first:=m.request("cast_venom",0,250)
	check(not first.is_empty() and m.normalized_gains()[first.slot]>0.4,"expressive solo pronunciation-free poison cast")
	check(m.request("cast_storm",8,250).is_empty(),"shared cast group rate limit across different auto prayers")
	var impact:=m.request("impact_venom",9,250)
	check(not impact.is_empty(),"distinct real impact can accompany cast")
	var original_gain:float=m.normalized_gains()[first.slot]
	var warning:=m.request("surge_warning",10,650)
	check(not warning.is_empty() and m.normalized_gains()[first.slot]<original_gain and m.normalized_gains()[warning.slot]>m.normalized_gains()[first.slot],"critical surge ducks combat instead of drowning in horde")
	m.clear()
	var accepted:=0
	for tick in 600:
		var id:String=["cast_venom","cast_storm","impact_ember","impact_venom","enemy_fall","crystal_pickup","menu_confirm","ritual_open","level_rise","surge_warning","guardian_arrive"][tick%11]
		if not m.request(id,tick*2,500).is_empty():accepted+=1
		if m.voices.size()>Mix.VOICES or m.peak_bound()>Mix.MAX_SUM+0.001:check(false,"voice budget overflow");break
	check(accepted<180 and m.voices.size()<=Mix.VOICES and m.peak_bound()<=Mix.MAX_SUM+0.001,"600 dense competing effects bounded by shared gain, rate and voice cap")
	var held:Dictionary={}
	for slot in m.voices:
		if m.voices[slot].priority>=90:held[slot]=m.voices[slot].serial
	for i in 12:m.request("cast_neutral",1200+i,300)
	check(held.keys().all(func(k):return m.voices.has(k) and m.voices[k].serial==held[k]),"rapid low priority cannot evict active critical cues")
	m.clear("cast")
	check(not m.voices.values().any(func(v):return v.group=="cast"),"actual mixer group retirement on room exit")
	m.clear()
	check(m.voices.is_empty() and m.peak_bound()==0.0,"clearing mix retires all prior scene voices")
	check(Mix.impact_family({"element":"venom","effects":[{"kind":"burn"}]})=="venom" and Mix.impact_family({"element":"storm","effects":[{"kind":"damage"}]})=="storm","actual compiled element selects contrasting impact")
	check(Mix.impact_family({"element":"storm","effects":[{"kind":"damage"},{"kind":"burn"}]},true)=="ember","periodic burn is not mislabeled as electrical hit")
	check(Mix.cast_family({"payloads":[{"element":"venom","effects":[{"kind":"burn"}]},{"element":"storm","effects":[{"kind":"damage"}]}]})=="neutral","mixed graph does not claim pure venom or storm casting")
	AudioBus.room("fight");AudioBus.realm_ambience("cloister")
	check(AudioBus._realm=="cloister" and AudioBus.play_campaign("altar_open"),"actual campaign root selects quiet realm and one-shot cue")
	AudioBus.set_muted(true)
	check(AudioServer.is_bus_mute(0) and AudioBus._mix.voices.is_empty() and not AudioBus.play_campaign("guardian_arrive"),"existing mute bus prevents even pending priority cue and clears voices")
	AudioBus.set_muted(false)
	check(not AudioServer.is_bus_mute(0) and AudioBus.play_campaign("guardian_arrive"),"unmute permits new effect, no stale request replay")
	AudioBus.room("title")
	check(AudioBus._realm=="" and AudioBus._mix.voices.is_empty() and not AudioBus._ritual_active and AudioBus._ritual_target==0,"scene cleanup retires realm, one-shots and ritual bed")
	print("RESULT fidelity sound checks=",checks," failures=",failures)
	get_tree().quit(1 if failures else 0)
