# AudioBus.gd — Autoload. Звуки из assets/sfx/*.mp3, фолбэк — процедурные тоны.
extends Node

const POOL_SIZE := 10
const SAMPLE_RATE := 22050
const SFX_DIR := "res://assets/sfx/"
const FIDELITY_DIR:="res://assets/sfx/fidelity/"
const Mix:=preload("res://scripts/campaign/FidelitySoundMix.gd")
const FIDELITY_ALIASES:={"chime":"crystal_pickup","crack":"cast_neutral","prayer_cast_chime":"cast_neutral","prayer_cast_crack":"cast_neutral","enemy_hit":"impact_neutral","enemy_die":"enemy_fall","player_hurt":"player_hurt","boss_die":"guardian_fall","level_up":"level_rise","combine":"menu_confirm","buy":"menu_confirm","resonance_ferry":"resonance_ferry","resonance_address":"resonance_address"}


const SFX_IDS := [
	"pistol_fire", "shotgun_fire", "sniper_fire", "smg_fire", "flamer_fire", "minigun_fire",
	"chime", "crack", "prayer_cast_chime", "prayer_cast_crack", "resonance_ferry", "resonance_address", "enemy_hit", "enemy_die", "player_hurt", "boss_die", "level_up", "combine", "buy",
]

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0
var _feedback_run:=-1
var _feedback_ticks:={}
var _mix:=Mix.new()
var _fidelity_streams:Dictionary={}
var _ambient:AudioStreamPlayer
var _ritual_bed:AudioStreamPlayer
var _realm:=""
var _room:="title"
var _ambient_gain:=0.0
var _ritual_gain:=0.0
var _ritual_target:=0.0
var _duck_until:=0
var _ritual_visit:Array=[]
var _ritual_turn:=-1
var _ritual_active:=false
var _ritual_stages:Dictionary={}
var _ritual_offers:Dictionary={}
# Explicit native fixtures may inspect a bounded, process-local sound ID
# log; ordinary play never records events or writes audio telemetry.
var _fixture_events:Array=[]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if DisplayServer.get_name() == "headless":
		return
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_players.append(p)
	for id in SFX_IDS:
		_streams[id] = _load_sfx(id)
	_ambient=AudioStreamPlayer.new()
	_ritual_bed=AudioStreamPlayer.new()
	for layer in [_ambient,_ritual_bed]:
		layer.process_mode=Node.PROCESS_MODE_ALWAYS
		layer.volume_db=-80.0
		add_child(layer)

func play(id: String) -> void:
	if GameManager.fidelity_mode:
		if Mix.EFFECTS.has(id):
			play_campaign(id)
			return
		if FIDELITY_ALIASES.has(id):
			play_campaign(FIDELITY_ALIASES[id])
			return
	if not _streams.has(id):
		return
	var p := _players[_next_player]
	_next_player = (_next_player + 1) % POOL_SIZE
	p.stream = _streams[id]
	p.volume_db=0.0
	p.play()

func _fixture(id:String,accepted:bool)->void:
	if not GameManager.explicit_fidelity_test() or DisplayServer.get_name()!="headless":return
	if _fixture_events.size()>=256:_fixture_events.pop_front()
	_fixture_events.append({"id":id,"accepted":accepted})

func fixture_reset()->void:
	if not GameManager.explicit_fidelity_test() or DisplayServer.get_name()!="headless":return
	_fixture_events.clear()
	_mix.clear()
	_feedback_ticks.clear()
	_ritual_visit.clear()
	_ritual_stages.clear()
	_ritual_offers.clear()
	_ritual_turn=-1
	_ritual_active=false
	_ritual_target=0.0

func _fidelity_stream(id:String)->AudioStream:
	if _fidelity_streams.has(id):return _fidelity_streams[id]
	var path:=FIDELITY_DIR+id+".wav"
	var stream:AudioStream=null
	if ResourceLoader.exists(path):
		var loaded=load(path)
		if loaded is AudioStream:stream=loaded
	if stream==null:
		if id.begins_with("amb_") or id=="ritual_bed":return null
		# Original resonance accents are retained; all other missing
		# imports use a quiet original fallback, never downloaded audio.
		stream=_make_procedural(id) if id.begins_with("resonance_") else _make_prayer_cast(false)
	_fidelity_streams[id]=stream
	return stream

func _apply_mix()->void:
	var gains:Dictionary=_mix.normalized_gains()
	for slot in gains:
		if slot<_players.size():_players[slot].volume_db=linear_to_db(maxf(0.0001,float(gains[slot])))

func play_campaign(id:String)->bool:
	if not GameManager.fidelity_mode or not Mix.EFFECTS.has(id):return false
	if AudioServer.is_bus_mute(0):
		_fixture(id,false)
		return false
	var now:=Time.get_ticks_msec()
	var stream:AudioStream=null
	var duration:=350
	if not _players.is_empty():
		stream=_fidelity_stream(id)
		if stream==null:return false
		duration=maxi(1,ceili(stream.get_length()*1000.0))
	var choice:=_mix.request(id,now,duration)
	_fixture(id,not choice.is_empty())
	if choice.is_empty():return false
	if choice.priority>=70:_duck_until=maxi(_duck_until,now+duration+180)
	if not _players.is_empty():
		var p:=_players[choice.slot]
		if choice.stolen:p.stop()
		p.stream=stream
		_apply_mix()
		p.play()
	return true

func _stop_group(group:String)->void:
	for slot in _mix.clear(group):
		if slot<_players.size():_players[slot].stop()

func _loop(id:String,layer:AudioStreamPlayer)->void:
	if not is_instance_valid(layer) or AudioServer.is_bus_mute(0):return
	var original:=_fidelity_stream(id)
	if not original is AudioStreamWAV:return
	var stream:=original.duplicate() as AudioStreamWAV
	stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin=0
	stream.loop_end=maxi(1,roundi(stream.get_length()*stream.mix_rate))
	layer.stream=stream
	layer.volume_db=-80.0
	layer.play()

func realm_ambience(realm:String)->void:
	if not GameManager.fidelity_mode:return
	var next:=realm if realm in ["cloister","foundry","observatory"] else ""
	if next==_realm:return
	_realm=next
	_ambient_gain=0.0
	if is_instance_valid(_ambient):
		_ambient.stop()
		if _realm!="":_loop("amb_"+_realm,_ambient)

func room(kind:String)->void:
	if not GameManager.fidelity_mode:return
	if kind not in ["title","fight","interlude","prayer","market","pause","result"]:return
	var old:=_room
	_room=kind
	if kind!="fight":
		for group in ["cast","impact","fall","loot"]:_stop_group(group)
		if kind!="result":_stop_group("hurt")
	if old=="prayer" and kind!="prayer":
		ritual_end(false)
		_stop_group("ritual")
	if kind in ["title","result"]:
		realm_ambience("")
		ritual_end(false)
		# Keep a single genuine guardian victory cue through result
		# entry, but never let gameplay voices continue on title.
		if kind=="title":_stop_group("")

func set_muted(value:bool)->void:
	AudioServer.set_bus_mute(0,value)
	if value:
		for p in _players:p.stop()
		_mix.clear()
		if is_instance_valid(_ambient):_ambient.stop()
		if is_instance_valid(_ritual_bed):_ritual_bed.stop()
		_ambient_gain=0.0
		_ritual_gain=0.0
	else:
		if _realm!="":_loop("amb_"+_realm,_ambient)
		if _ritual_active:_loop("ritual_bed",_ritual_bed)

func ritual_end(cancelled:bool=false)->void:
	var was_active:=_ritual_active
	_ritual_active=false
	_ritual_target=0.0
	if is_instance_valid(_ritual_bed):_ritual_bed.stop()
	_ritual_gain=0.0
	if was_active:
		_stop_group("ritual")
		if cancelled:play_campaign("ritual_cancel")

# Only actual normal prayer-session phase transitions can create sound
# beats. Offer identity is compared in memory, never logged or exported.
func ritual_state(run:int,visit:int,turn:int,phase:String,stage:String,token:String="",cancelled:bool=false)->void:
	if not GameManager.fidelity_mode:return
	var key:Array=[run,visit]
	if key!=_ritual_visit:
		ritual_end(false)
		_ritual_visit=key
		_ritual_turn=-1
		_ritual_offers.clear()
		_ritual_stages.clear()
	if phase in ["composing","checking"]:
		if turn!=_ritual_turn or not _ritual_active:
			ritual_end(false)
			_ritual_turn=turn
			_ritual_stages.clear()
			_ritual_active=true
			_ritual_target=0.35
			play_campaign("ritual_open")
			_loop("ritual_bed",_ritual_bed)
		if stage in ["proposed","checking","tested"] and not _ritual_stages.has(stage):
			_ritual_stages[stage]=true
			play_campaign({"proposed":"ritual_proposal","checking":"ritual_check","tested":"ritual_tested"}[stage])
		_ritual_target={"unknown":0.35,"proposed":0.46,"checking":0.56,"tested":0.65}.get(stage,0.35)
		return
	if phase=="offered" and not token.is_empty():
		ritual_end(cancelled)
		if not _ritual_offers.has(token) and not cancelled:
			_ritual_offers[token]=true
			play_campaign("ritual_release")
		return
	ritual_end(cancelled or phase in ["failed","declined"])

func _process(delta:float)->void:
	if _ambient==null and _ritual_bed==null:return
	var now:=Time.get_ticks_msec()
	_mix.retire(now)
	_apply_mix()
	var muted:=AudioServer.is_bus_mute(0)
	var goal:float=0.0 if muted or _realm=="" else {"fight":0.75,"interlude":0.65,"prayer":0.28,"market":0.45,"pause":0.25}.get(_room,0.0)
	if now<_duck_until:goal*=0.45
	_ambient_gain=move_toward(_ambient_gain,goal,delta*1.6)
	_ritual_gain=move_toward(_ritual_gain,0.0 if muted else _ritual_target,delta*1.5)
	if is_instance_valid(_ambient):_ambient.volume_db=linear_to_db(maxf(0.0001,_ambient_gain))
	if is_instance_valid(_ritual_bed):_ritual_bed.volume_db=linear_to_db(maxf(0.0001,_ritual_gain))

# Only actual committed campaign feedback, limited by the native tick clock
# so several simultaneous hits or pickups cannot drown out a guardian cue.
func play_feedback(id:String,spacing:int)->void:
	if not GameManager.fidelity_mode:return
	if _feedback_run!=GameManager.run_id:
		_feedback_run=GameManager.run_id
		_feedback_ticks.clear()
	var tick:int=GameManager.active_tick
	if tick-int(_feedback_ticks.get(id,-10000))<spacing:return
	_feedback_ticks[id]=tick
	play(id)

# Берём mp3 из assets/sfx/, если файла нет — генерируем процедурный тон как раньше
func _load_sfx(id: String) -> AudioStream:
	var path := SFX_DIR + id + ".mp3"
	if ResourceLoader.exists(path):
		var s := load(path)
		if s is AudioStream:
			return s
	return _make_procedural(id)

func _make_procedural(id: String) -> AudioStream:
	match id:
		"chime": return _make_tone(938.0, 0.16, 0.10)
		"crack": return _make_noise(0.095, 0.16)
		"prayer_cast_chime": return _make_prayer_cast(false)
		"prayer_cast_crack": return _make_prayer_cast(true)
		"resonance_ferry": return _make_tone(610.0,0.12,0.11)
		"resonance_address": return _make_tone(390.0,0.10,0.12)
		"pistol_fire":  return _make_tone(820.0, 0.06, 0.18)
		"shotgun_fire": return _make_noise(0.14, 0.45)
		"sniper_fire":  return _make_tone(240.0, 0.22, 0.30)
		"smg_fire":     return _make_tone(1200.0, 0.04, 0.12)
		"flamer_fire":  return _make_noise(0.08, 0.22)
		"minigun_fire": return _make_tone(1000.0, 0.04, 0.13)
		"enemy_hit":    return _make_tone(440.0, 0.05, 0.10)
		"enemy_die":    return _make_noise(0.18, 0.32)
		"player_hurt":  return _make_tone(180.0, 0.18, 0.45)
		"boss_die":     return _make_noise(0.55, 0.60)
		"level_up":     return _make_tone(660.0, 0.20, 0.30)
		"combine":      return _make_tone(880.0, 0.16, 0.28)
		"buy":          return _make_tone(520.0, 0.08, 0.20)
	return _make_tone(440.0, 0.08, 0.15)

func _make_tone(freq: float, duration: float, volume: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 14.0)
		var s: float = sin(t * freq * TAU) * env * volume
		var v: int = int(clampf(s, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.data = data
	return stream

func _make_noise(duration: float, volume: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 8.0)
		var s: float = GameManager.visual_rng.randf_range(-1.0, 1.0) * env * volume
		var v: int = int(clampf(s, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.data = data
	return stream


# Original brief non-musical spell accents, distinct from the pickup chime.
# No external assets or simulation RNG; this is a single one-shot sound effect.
func _make_prayer_cast(crack:bool)->AudioStreamWAV:
	var duration:=0.105 if crack else 0.13
	var n:=int(SAMPLE_RATE*duration)
	var data:=PackedByteArray()
	data.resize(n*2)
	for i in n:
		var t:=float(i)/float(SAMPLE_RATE)
		var pitch:=480.0 if crack else 720.0
		var glide:=(-1150.0 if crack else 420.0)
		var phase:=TAU*(pitch*t+0.5*glide*t*t)
		var envelope:=minf(1.0,t*240.0)*exp(-t*28.0)
		var sample:float=(sin(phase)*0.68+sin(phase*2.03)*0.22+sin(phase*3.13)*0.10)*envelope*0.12
		data.encode_s16(i*2,int(clampf(sample,-1.0,1.0)*32767.0))
	var stream:=AudioStreamWAV.new()
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate=SAMPLE_RATE
	stream.data=data
	return stream
