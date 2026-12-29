extends Node2D
const Rules := preload("res://scripts/campaign/MapRules.gd")
const Layouts:=preload("res://scripts/campaign/RealmLayouts.gd")
const Daring:=preload("res://scripts/campaign/DaringVigil.gd")
const Pacing:=preload("res://scripts/campaign/EncounterPacing.gd")
const Ui := preload("res://scripts/ui/Ui.gd")
const FLOOR := preload("res://scripts/campaign/MapFloor.gd")
const CENTER := Vector2(640,390)
const MARKERS := {
	"altar":preload("res://assets/sprites/world_altar.png"),
	"moonwell":preload("res://assets/sprites/world_moonwell.png"),
	"moonwell_dormant":preload("res://assets/sprites/world_moonwell_dormant.png"),
	"furnace":preload("res://assets/sprites/world_furnace.png"),
	"furnace_dormant":preload("res://assets/sprites/world_furnace_dormant.png"),
	"beacon":preload("res://assets/sprites/world_beacon.png"),
	"beacon_dormant":preload("res://assets/sprites/world_beacon_dormant.png"),
	"valve":preload("res://assets/sprites/world_valve.png"),
	"valve_quenched":preload("res://assets/sprites/world_valve_quenched.png"),
	"relic":preload("res://assets/sprites/world_relic.png"),
	"inlay":preload("res://assets/sprites/world_inlay.png")
}
const SHRINE_RADIUS := 72.0
const INTERACT_RADIUS := 92.0
var map: Dictionary
var daring:=Daring.new()
var host
var floor_view
var clock := 0.0
var altar := Vector2.ZERO
var captured := []
var captured_chapters := []
var dwell := 0.0
var active_shrine := -1
var beacon := 0
var last_shift := 0.0
var secret_revealed := false
var secret_claimed := false
var suppression := 0.0
var heat_cooldown := 0.0
var status := ""
var status_until := 0.0
var valve_ready_at := 0.0
var valve_chapters := []
var panel: PanelContainer
var label: Label
var chapter_label:Label
var encounter_label:Label
var hint: Label
var valve_label: Label
var guardian_label: Label
var star_label: Label
var minimap: Control
var _map_details:Control
var _mini_enabled:=false
var _large_layout:=false
var _tutorial:=false
var _first_hit_wave:=-1
var _first_hit_until:=0.0
var _first_pick_wave:=-1
var _first_pick_until:=0.0

class MiniMap extends Control:
	var director
	static func project(local:Vector2,map_side:float,margin:=6.0)->Vector2:
		return (Vector2.ONE*map_side*(local+Vector2(650,650))/1300.0).clamp(Vector2.ONE*margin,Vector2.ONE*(map_side-margin))
	func _draw() -> void:
		if director==null or director.map.is_empty(): return
		var map_side:=minf(size.x,size.y)
		var map_size:=Vector2.ONE*map_side
		var at_origin:=(size-map_size)*0.5
		draw_set_transform(at_origin)
		draw_rect(Rect2(Vector2.ZERO,map_size),Color("10182a"))
		draw_rect(Rect2(Vector2.ONE,map_size-Vector2(2,2)),Ui.EDGE,false,1)
		var d=director
		for i in d.map.shrines.size():
			var p:Vector2=project(d.map.shrines[i],map_side)
			var available:bool=d.shrine_available(i)
			if available:draw_rect(Rect2(p-Vector2(3,3),Vector2(6,6)),Ui.MINT)
			else:draw_rect(Rect2(p-Vector2(3,3),Vector2(6,6)),Ui.DIM,false,1.5)
			if d.star_searching() and i==d.next_beacon() and i not in d.captured:
				draw_rect(Rect2(p-Vector2(6,6),Vector2(12,12)),Ui.LAVENDER,false,1)
		if GameManager.game_state=="interlude":
			for marker in d.interlude_markers():
				var p:Vector2=project(marker.pos,map_side)
				match String(marker.id):
					"altar":draw_colored_polygon(PackedVector2Array([p+Vector2.UP*5,p+Vector2(4,4),p+Vector2(-4,4)]),Ui.GOLD)
					"next":draw_polyline(PackedVector2Array([p+Vector2(-4,3),p+Vector2(0,-4),p+Vector2(4,3)]),Ui.MINT,2,true)
					"market":draw_colored_polygon(PackedVector2Array([p+Vector2.UP*4,p+Vector2.RIGHT*3,p+Vector2.DOWN*4,p+Vector2.LEFT*3]),Ui.GOLD)
		if d.secret_revealed and not d.secret_claimed:
			var p:Vector2=project(d.map.secret,map_side)
			draw_colored_polygon(PackedVector2Array([p+Vector2.UP*5,p+Vector2.RIGHT*4,p+Vector2.DOWN*5,p+Vector2.LEFT*4]),Ui.LAVENDER)
		if d.map.id=="foundry":
			var p:Vector2=project(d.map.valve,map_side)
			draw_line(p-Vector2(4,0),p+Vector2(4,0),Ui.WARN,2)
			draw_line(p-Vector2(0,4),p+Vector2(0,4),Ui.WARN,2)
		# A hollow double diamond marks the actual live guardian, distinct
		# from the filled violet relic, square shrines, and triangular altar.
		var boss=d.live_guardian()
		if is_instance_valid(boss):
			var bp:Vector2=project(boss.global_position-CENTER,map_side,8.0)
			var outline:=PackedVector2Array([bp+Vector2.UP*7,bp+Vector2.RIGHT*6,bp+Vector2.DOWN*7,bp+Vector2.LEFT*6,bp+Vector2.UP*7])
			draw_polyline(outline,Color("ffb28e"),2,true)
			draw_circle(bp,2,Color("ffb28e"))
		var at:Vector2=project(d.host.player.global_position-CENTER,map_side,3.0)
		draw_circle(at,3,Color.WHITE)
		draw_set_transform(Vector2.ZERO)

func setup(main) -> void:
	host=main
	z_index=-1
	position=CENTER
	floor_view=FLOOR.new()
	floor_view.z_index=-2
	add_child(floor_view)
	panel=PanelContainer.new()
	panel.name="CampaignStatus"
	host.hud.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left=-92
	panel.offset_right=-12
	panel.offset_top=64
	Ui.surface(panel,Color(Ui.BG,0.72),4)
	panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var row:=Ui.row(panel,10)
	minimap=MiniMap.new()
	minimap.director=self
	minimap.custom_minimum_size=Vector2(68,68)
	minimap.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	minimap.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	row.add_child(minimap)
	var column:=Ui.column(row,3)
	_map_details=column
	_map_details.hide()
	label=Ui.label(column,"",14,Ui.GOLD,true)
	label.custom_minimum_size.x=144
	chapter_label=Ui.label(column,"",12,Ui.GOLD,true)
	encounter_label=Ui.label(column,"",12,Ui.MUTED,true)
	hint=Ui.label(column,"",12,Ui.PALE,true)
	hint.custom_minimum_size.x=144
	valve_label=Ui.label(column,"",12,Ui.GOLD,true)
	valve_label.hide()
	guardian_label=Ui.label(column,"",12,Color("ffb28e"),true)
	guardian_label.hide()
	star_label=Ui.label(column,"",12,Ui.LAVENDER,true)
	star_label.hide()
	panel.hide()

func start_run() -> void:
	map=Layouts.resolve(Rules.get_map(GameManager.run_map),GameManager.run_seed)
	daring.reset(GameManager.run_id)
	floor_view.setup(map)
	clock=0.0
	captured.clear()
	captured_chapters.clear()
	dwell=0.0
	active_shrine=-1
	beacon=0
	last_shift=0.0
	secret_claimed=false
	secret_revealed=false
	suppression=0.0
	heat_cooldown=0.0
	status=""
	status_until=0.0
	valve_ready_at=0.0
	valve_chapters.clear()
	_tutorial=GameManager.completed_maps.is_empty()
	_first_hit_wave=-1
	_first_hit_until=0.0
	_first_pick_wave=-1
	_first_pick_until=0.0
	interlude()
	show()
	panel.visible=_mini_enabled

func toggle_minimap()->void:
	_mini_enabled=not _mini_enabled
	panel.visible=_mini_enabled and GameManager.game_state in ["fight","interlude"]

func next_gate()->Vector2:
	return (altar+Vector2(0,220 if altar.y<0 else -220)).clamp(Vector2(-520,-520),Vector2(520,520))

func market_gate()->Vector2:
	return (altar+Vector2(220 if altar.x<0 else -220,0)).clamp(Vector2(-520,-520),Vector2(520,520))

func interlude_markers()->Array:
	# One availability rule for actual world rendering and the optional map.
	if GameManager.game_state!="interlude":return []
	var result:Array=[]
	if GameManager.campaign_prayer_available():result.append({"id":"altar","pos":altar})
	if not GameManager.is_offline_practice() and GameManager.book.has_attack():
		result.append({"id":"next","pos":next_gate()})
		if GameManager.campaign_market_available():result.append({"id":"market","pos":market_gate()})
	return result

func interlude() -> void:
	if map.is_empty(): return
	cancel_vigil("transition")
	altar=map.altars[posmod(GameManager.wave,map.altars.size())]
	active_shrine=-1
	dwell=0.0
	status="The next trial is ready." if not GameManager.is_offline_practice() and GameManager.book.has_attack() else "Approach the marked altar."
	_refresh()

func begin_wave() -> void:
	clock=0.0
	last_shift=0.0
	dwell=0.0
	active_shrine=-1
	beacon=posmod(GameManager.wave-1,3)
	status=""
	status_until=0.0
	valve_ready_at=0.0
	_refresh()

func shrine_available(index: int) -> bool:
	var chapter:=floori(float(maxi(0,GameManager.wave-1))/5.0)
	return GameManager.game_state=="fight" and index not in captured and chapter not in captured_chapters and (map.id!="observatory" or index==beacon)

func star_searching() -> bool:
	return map.id=="observatory" and GameManager.game_state=="fight" and chapter() not in captured_chapters and captured.size()<map.shrines.size()

func next_beacon() -> int:
	return (beacon+1)%map.shrines.size()

func star_time_left() -> float:
	return maxf(0,11.0-(clock-last_shift))

func chapter() -> int:
	return floori(float(maxi(0,GameManager.wave-1))/5.0)

func valve_ready() -> bool:
	return suppression<=0 and clock>=valve_ready_at

func can_earn_valve_credit() -> bool:
	return map.id=="foundry" and GameManager.game_state=="fight" and not secret_revealed and chapter() not in valve_chapters and valve_ready() and fmod(clock,9.0)>=4.8

# Shared with realm fauna: exact real warning lane/valve state, not a
# duplicated future clock. A quench cancels a vent's pending warning.
func heat_warning_at(world_position:Vector2)->bool:
	if map.is_empty() or map.id!="foundry" or GameManager.game_state!="fight":return false
	var p:=world_position-CENTER
	return suppression<=0 and fmod(clock,9.0)>=4.8 and absf(absf(p.x)-235)<45.0

func beacon_for_moth(player_position:Vector2)->Vector2:
	if map.is_empty() or map.id!="observatory" or not shrine_available(beacon):return Vector2.INF
	var target:Vector2=CENTER+map.shrines[beacon]
	return target if player_position.distance_to(target)<=SHRINE_RADIUS+20.0 else Vector2.INF

func vent_lure(player_position:Vector2)->Vector2:
	if map.is_empty() or map.id!="foundry" or GameManager.game_state!="fight":return Vector2.INF
	var local:=player_position-CENTER
	var x:=235.0 if local.x>=0 else -235.0
	return CENTER+Vector2(x,local.y) if absf(local.x-x)<=110.0 else Vector2.INF

func live_guardian():
	if GameManager.game_state!="fight": return null
	for enemy in GameManager.enemies.values():
		if is_instance_valid(enemy) and enemy.is_boss and not enemy.is_dying: return enemy
	return null

func _notice(message: String) -> void:
	status=message
	status_until=clock+4.0

func tick(delta: float) -> void:
	if map.is_empty(): return
	if GameManager.game_state=="interlude":
		_refresh()
		return
	if GameManager.game_state!="fight": return
	clock+=delta
	# First-vigil guidance follows actual paid prayer damage and actual earned
	# XP credits. No invented accomplishments or special tutorial rewards.
	if _tutorial:
		if _first_hit_wave<0 and float(GameManager.player_stats.total_damage)>0:
			_first_hit_wave=GameManager.wave
			_first_hit_until=clock+6.0
		if _first_pick_wave<0 and not GameManager.book.upgrades.is_empty():
			_first_pick_wave=GameManager.wave
			_first_pick_until=clock+6.0
	suppression=maxf(0,suppression-delta)
	heat_cooldown=maxf(0,heat_cooldown-delta)
	if map.id=="observatory" and clock-last_shift>=11.0:
		beacon=(beacon+1)%map.shrines.size()
		last_shift=clock
	var p: Vector2=host.player.global_position-CENTER
	if map.id=="foundry" and suppression<=0 and fmod(clock,9.0)>=6.5 and absf(absf(p.x)-235)<45 and heat_cooldown<=0:
		heat_cooldown=0.8
		host.player.take_damage(7)
	var chapter:=floori(float(maxi(0,GameManager.wave-1))/5.0)
	var eligible:= -1
	for i in map.shrines.size():
		if shrine_available(i) and p.distance_to(map.shrines[i])<=SHRINE_RADIUS: eligible=i
	if eligible!=active_shrine:
		active_shrine=eligible
		dwell=0.0
	if eligible>=0:
		dwell+=delta
		if dwell>=3.0:
			# Claim identity is committed before XP or wallet mutation. A real
			# three-second vigil creates a distinct earned early reward even
			# for a crowd-control/close-range prayer. Later wells give less XP.
			var xp_reward:=18 if captured.is_empty() else 6
			var offerings:=12+chapter*3
			captured.append(eligible)
			captured_chapters.append(chapter)
			GameManager.player_stats["materials"]+=offerings
			GameManager.add_xp(xp_reward)
			active_shrine=-1
			dwell=0.0
			_notice("Shrine consecrated · +%d offerings · +%d XP"%[offerings,xp_reward])
			AudioBus.play_campaign("shrine_awake")
			if map.id=="cloister" and captured.size()>=2: secret_revealed=true
			if map.id=="observatory" and captured.size()>=3: secret_revealed=true
	_refresh()

func _vigil_site()->int:
	if map.is_empty() or map.id!="cloister" or GameManager.game_state!="fight" or not host.wave_manager.surge_warning_active() or host.player.is_dead:return -1
	var p:Vector2=host.player.global_position
	for i in map.shrines.size():
		if not shrine_available(i) and i not in captured:continue
		if daring.can_arm(GameManager.run_id,GameManager.wave_id,GameManager.active_tick,i,CENTER+map.shrines[i],p,true,true):return i
	return -1

func cancel_vigil(why:String)->void:
	var event:=daring.cancel(why)
	if not event.is_empty():queue_redraw()

func advance_vigil()->void:
	if daring.state!="active":return
	var event:=daring.advance(GameManager.run_id,GameManager.wave_id,GameManager.active_tick,host.player.global_position,not host.player.is_dead,GameManager.game_state=="fight")
	if event.is_empty():return
	if event.kind=="completed":
		if GameManager.record_daring_vigil(GameManager.run_id,GameManager.wave_id):
			_notice(Ui.lang("Daring vigil kept · +6 XP","Бдение выдержано · +6 опыта"))
			AudioBus.play_feedback("shrine_awake",20)
	elif event.kind=="failed":
		_notice(Ui.lang("Daring vigil ended · bonus unclaimed","Бдение окончено · без награды"))
		if event.damage>0:host.player.take_damage(event.damage)
	_refresh()

func interact() -> bool:
	if map.is_empty(): return false
	var p: Vector2=host.player.global_position-CENTER
	if GameManager.game_state=="interlude":
		if not GameManager.is_offline_practice() and GameManager.book.has_attack():
			if p.distance_to(next_gate())<=INTERACT_RADIUS:return host.begin_next_trial()
			if p.distance_to(market_gate())<=INTERACT_RADIUS and GameManager.campaign_market_available():return host.open_market()
		if p.distance_to(altar)<=INTERACT_RADIUS:
			if GameManager.campaign_prayer_available():return host.open_altar()
			return false
	if GameManager.game_state not in ["fight","interlude"]: return false
	var vow:=_vigil_site()
	if vow>=0 and daring.arm(GameManager.run_id,GameManager.wave_id,GameManager.active_tick,vow,CENTER+map.shrines[vow],host.player.global_position,true,true):
		_notice(Ui.lang("Daring vigil · east, then west","Бдение · восток, затем запад"))
		_refresh()
		return true
	if map.id=="foundry" and p.distance_to(map.valve)<=INTERACT_RADIUS:
		if not valve_ready():
			_notice("Valve recharging.")
			_refresh()
			return true
		var credit:=can_earn_valve_credit()
		suppression=11.0
		valve_ready_at=clock+22.0
		if credit:
			valve_chapters.append(chapter())
			if valve_chapters.size()>=2:
				secret_revealed=true
				_notice("Second red quench · a Cinder Seal glows!")
			else: _notice("Red quench recorded. Repeat next chapter.")
		elif secret_revealed: _notice("Conduit cooled.")
		elif chapter() in valve_chapters: _notice("Conduit cooled. Seal quench already earned this chapter.")
		else: _notice("Conduit cooled. Seal needs a warning or hot quench in combat.")
		AudioBus.play("buy")
		_refresh()
		return true
	if secret_revealed and not secret_claimed and p.distance_to(map.secret)<=INTERACT_RADIUS:
		secret_claimed=true
		GameManager.player_stats["materials"]+=35
		host.player.heal(20)
		_notice("Hidden relic discovered · +35 offerings, +20 health")
		AudioBus.play_campaign("shrine_awake")
		_refresh()
		return true
	return false

func _refresh() -> void:
	if map.is_empty(): return
	if _large_layout!=Ui.large:
		_large_layout=Ui.large
		panel.offset_left=-108 if Ui.large else -92
		minimap.custom_minimum_size=Vector2(84,84) if Ui.large else Vector2(68,68)
		label.custom_minimum_size.x=200 if Ui.large else 144
		hint.custom_minimum_size.x=200 if Ui.large else 144
		Ui.typeface(label,14,Ui.GOLD,true)
		Ui.typeface(chapter_label,12,Ui.GOLD,true)
		Ui.typeface(encounter_label,12,Ui.MUTED,true)
		Ui.typeface(hint,12,Ui.PALE,true)
		Ui.typeface(valve_label,12,Ui.GOLD,true)
		Ui.typeface(guardian_label,12,Color("ffb28e"),true)
		Ui.typeface(star_label,12,Ui.LAVENDER,true)
	label.text=map.name+"  ·  "+str(captured.size())+"/3"
	label.tooltip_text=String(map.get("layout_name",map.name))
	var next_wave:=clampi(GameManager.wave+int(GameManager.game_state=="interlude"),1,20)
	var hard:=GameManager.is_hard_mode()
	chapter_label.text=("Next · " if GameManager.game_state=="interlude" else "")+"Chapter %d/4 · %s
%s · %d/5 · %s"%[Pacing.chapter(next_wave)+1,Pacing.chapter_name(next_wave),Pacing.phase_name(next_wave),posmod(next_wave-1,5)+1,"Hard" if hard else "Normal"]
	var surge:String=host.wave_manager.surge_status() if GameManager.game_state=="fight" else ""
	encounter_label.text=surge if surge!="" else Pacing.phase_hint(next_wave,hard)
	encounter_label.add_theme_color_override("font_color",Ui.WARN if host.wave_manager.active_surge_pattern()!="" else Ui.MUTED)
	valve_label.visible=map.id=="foundry" and not secret_claimed
	if valve_label.visible:
		valve_label.text="Seal %d/2 · quench during warning/heat in two chapters"%mini(valve_chapters.size(),2) if not secret_revealed else "Seal revealed · violet diamond"
	star_label.visible=star_searching()
	if star_label.visible:
		var remaining:=star_time_left()
		star_label.text="Star shifts in %ds · next hollow square"%ceili(remaining) if next_beacon() not in captured else "Star shifts in %ds · next star already lit"%ceili(remaining)
		if remaining < 3.0-dwell and active_shrine>=0:
			star_label.text="Shift before this vigil completes · %ds left"%ceili(remaining)
	var boss=live_guardian()
	guardian_label.visible=is_instance_valid(boss)
	if guardian_label.visible:
		guardian_label.text="Guardian %d/%d HP · hollow diamond"%[ceili(boss.hp),ceili(boss.max_hp)]
		if boss.boss_ability=="summon": guardian_label.text+="\nViolet echoes yield no offerings."

	var p: Vector2=host.player.global_position-CENTER
	var msg:=status if clock<status_until else ""
	if GameManager.game_state=="interlude":
		if not GameManager.is_offline_practice() and GameManager.book.has_attack():
			if GameManager.campaign_prayer_available() and p.distance_to(altar)<=INTERACT_RADIUS:msg=Ui.action("interact_world")+" · Pray"
			elif GameManager.campaign_market_available() and p.distance_to(market_gate())<=INTERACT_RADIUS:msg=Ui.action("interact_world")+" · Market"
			else:msg=Ui.action("interact_world")+" · Next trial" if p.distance_to(next_gate())<=INTERACT_RADIUS else "Follow mint arrow · next trial %d away"%ceili(p.distance_to(next_gate()))
		else:msg=Ui.action("interact_world")+" · Open altar" if p.distance_to(altar)<=INTERACT_RADIUS else "Follow gold arrow · altar %d away"%ceili(p.distance_to(altar))
		if _tutorial and GameManager.wave==0 and p.distance_to(altar)>INTERACT_RADIUS:
			msg="%s/%s/%s/%s · follow gold arrow"%[Ui.action("move_up"),Ui.action("move_left"),Ui.action("move_down"),Ui.action("move_right")]
	elif map.id=="foundry" and p.distance_to(map.valve)<=INTERACT_RADIUS and can_earn_valve_credit():
		msg=Ui.action("interact_world")+" · Red quench now! Step off hot lane."
	elif map.id=="foundry" and fmod(clock,9.0)>=4.8 and suppression<=0 and absf(absf(p.x)-235)<65:
		msg="HEAT WARNING · leave the copper lanes"
	elif daring.state=="active":
		var side:=daring.safe_side(GameManager.active_tick)
		var left:=float(daring.sweep_remaining(GameManager.active_tick))/60.0
		msg=(Ui.lang("Daring · East safe · %.1fs","Бдение · Восток · %.1f с")%left if side>0 else (Ui.lang("Daring · West safe · %.1fs","Бдение · Запад · %.1f с")%left if side<0 else Ui.lang("Daring · Stay inside · %.1fs","Бдение · Оставайся · %.1f с")%(float(daring.remaining(GameManager.active_tick))/60.0)))
	elif _vigil_site()>=0:
		msg=Ui.action("interact_world")+Ui.lang(" · Daring vigil · 6s · +6 XP"," · Бдение · 6 с · +6 опыта")
	elif active_shrine>=0:
		msg="Keep the vigil · %d%%" % int(dwell/3.0*100)
	elif secret_revealed and not secret_claimed and p.distance_to(map.secret)<=INTERACT_RADIUS:
		msg=Ui.action("interact_world")+" · Claim hidden relic"
	elif map.id=="foundry" and p.distance_to(map.valve)<=INTERACT_RADIUS:
		if not valve_ready(): msg="Valve recharging"
		elif not secret_revealed and chapter() not in valve_chapters: msg="Wait for red warning to earn seal · "+Ui.action("interact_world")+" cool now"
		else: msg=Ui.action("interact_world")+" · Quench furnace"
	elif msg.is_empty():
		if _tutorial and _first_pick_wave==GameManager.wave and clock<_first_pick_until:msg="Blessing chosen · your vigil continues"
		elif _tutorial and _first_hit_wave==GameManager.wave and clock<_first_hit_until:msg="Prayer hit · collect offering crystals"
		elif _tutorial and _first_hit_wave<0 and GameManager.wave==1 and GameManager.book.equipped!=null:
			msg="Move · "+Ui.trigger(GameManager.book.equipped.data.trigger)
		elif is_instance_valid(boss): msg="Reinforcements thin · follow the hollow diamond"
		elif secret_revealed and not secret_claimed: msg="Find the violet relic inlay"
		elif map.id=="cloister" and GameManager.wave%5==3 and daring.state=="available":msg=Ui.lang("Optional · moonwell vow during surge warning","По желанию · бдение при волне")
		elif captured.size()==3: msg="All shrines consecrated"
		elif floori(float(maxi(0,GameManager.wave-1))/5.0) in captured_chapters: msg="Next shrine opens next chapter"
		else: msg="Hold a shrine for 3 seconds" if map.id!="observatory" else "Follow the active star"
		if map.id=="foundry" and fmod(clock,9.0)>4.8 and suppression<=0: msg="HEAT WARNING · leave the copper lanes"
	hint.text=msg
	panel.visible=_mini_enabled and GameManager.game_state in ["fight","interlude"]
	if _mini_enabled:minimap.queue_redraw()
	queue_redraw()

func _world_prompt(at:Vector2,text:String,color:Color)->void:
	var font:=ThemeDB.fallback_font
	var size_px:=Ui.font(15)
	var width:=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px).x
	var pos:=at+Vector2(-width*0.5,-47)
	draw_string_outline(font,pos,text,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px,4,Ui.BG)
	draw_string(font,pos,text,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px,color)

func _way_arrow(p:Vector2,target:Vector2,color:Color)->void:
	if p.distance_to(target)<=INTERACT_RADIUS:return
	var direction:=p.direction_to(target)
	var side:=direction.orthogonal()
	var tip:=p+direction*86
	draw_line(p+direction*58,tip-direction*8,color,4,true)
	draw_colored_polygon(PackedVector2Array([tip,tip-direction*15+side*9,tip-direction*15-side*9]),color)

func _ring(p: Vector2,r: float,c: Color) -> void:
	draw_circle(p,r,Color(c,0.07))
	draw_arc(p,r,0,TAU,60,c,2,true)

func _marker(key: String,p: Vector2,side: float=48.0) -> void:
	var texture:Texture2D=MARKERS.get(key)
	if texture!=null:
		var extent:=Vector2.ONE*side
		draw_texture_rect(texture,Rect2(p-extent*0.5,extent),false)

func vigil_prompt()->String:
	if map.is_empty() or map.id!="cloister" or GameManager.game_state!="fight":return ""
	if daring.state=="active":
		var side:=daring.safe_side(GameManager.active_tick)
		if side>0:return Ui.lang("East safe · %.1fs","Восток · %.1f с")%(float(daring.sweep_remaining(GameManager.active_tick))/60.0)
		if side<0:return Ui.lang("West safe · %.1fs","Запад · %.1f с")%(float(daring.sweep_remaining(GameManager.active_tick))/60.0)
		return Ui.lang("Stay inside · %.1fs","Оставайся · %.1f с")%(float(daring.remaining(GameManager.active_tick))/60.0)
	return Ui.action("interact_world")+" · "+Ui.lang("Daring vigil","Бдение") if _vigil_site()>=0 else ""

func _draw_vigil()->void:
	if map.id!="cloister" or GameManager.game_state!="fight":return
	if daring.state!="active":
		var candidate:=_vigil_site()
		if candidate>=0:
			draw_arc(map.shrines[candidate],SHRINE_RADIUS+12,0,TAU,64,Ui.GOLD,3,true)
			_world_prompt(map.shrines[candidate],vigil_prompt(),Ui.GOLD)
		return
	var site:=daring.site-CENTER
	var side:int=daring.safe_side(GameManager.active_tick)
	var radius:=SHRINE_RADIUS
	if side!=0:
		# Draw the exact unsafe half with a visible divider and safe arrow;
		# geometry and text carry meaning independent of color/motion.
		var polygon:=PackedVector2Array([site])
		var begin:=PI/2.0 if side>0 else -PI/2.0
		for i in 33:polygon.append(site+Vector2.from_angle(begin+PI*float(i)/32.0)*radius)
		draw_colored_polygon(polygon,Color(Ui.WARN,0.20))
		draw_line(site+Vector2(-Daring.DEADBAND,-radius),site+Vector2(-Daring.DEADBAND,radius),Ui.WARN,2,true)
		draw_line(site+Vector2(Daring.DEADBAND,-radius),site+Vector2(Daring.DEADBAND,radius),Ui.WARN,2,true)
		var tip:=site+Vector2(float(side)*44.0,0)
		draw_polyline(PackedVector2Array([tip+Vector2(-float(side)*13,-9),tip,tip+Vector2(-float(side)*13,9)]),Ui.MINT,3,true)
	draw_arc(site,radius+8,-PI/2,-PI/2+TAU*float(daring.elapsed(GameManager.active_tick))/Daring.DURATION,64,Ui.GOLD,3,true)
	_world_prompt(site,vigil_prompt(),Ui.MINT if side!=0 else Ui.GOLD)

func _draw() -> void:
	if map.is_empty(): return
	var c:=Color(map.palette[3])
	for i in map.shrines.size():
		var p: Vector2=map.shrines[i]
		var available: bool=shrine_available(i)
		_ring(p,SHRINE_RADIUS,Ui.MINT if available else Color("4c5868"))
		var key: String="moonwell" if map.id=="cloister" else ("furnace" if map.id=="foundry" else "beacon")
		_marker(key if available else key+"_dormant",p)
		if i==active_shrine:
			draw_arc(p,SHRINE_RADIUS+5,-PI/2,-PI/2+TAU*dwell/3.0,65,c,5,true)
		if star_searching() and i==next_beacon() and i not in captured:
			draw_rect(Rect2(p-Vector2(34,34),Vector2(68,68)),Ui.LAVENDER,false,2)
	_draw_vigil()
	if GameManager.game_state=="interlude":
		var p:Vector2=host.player.global_position-CENTER
		for marker in interlude_markers():
			var at:Vector2=marker.pos
			match String(marker.id):
				"altar":
					_ring(at,INTERACT_RADIUS,c)
					_marker("altar",at)
					if p.distance_to(at)<=150:_world_prompt(at,Ui.action("interact_world")+" · "+Ui.lang("Pray","Молитва"),Ui.GOLD)
					if GameManager.is_offline_practice() or not GameManager.book.has_attack():_way_arrow(p,at,Ui.GOLD)
				"next":
					_ring(at,INTERACT_RADIUS,Ui.MINT)
					draw_polyline(PackedVector2Array([at+Vector2(-16,9),at+Vector2(0,-11),at+Vector2(16,9)]),Ui.MINT,5,true)
					if p.distance_to(at)<=150:_world_prompt(at,Ui.action("interact_world")+" · "+Ui.lang("Next trial","Испытание"),Ui.MINT)
					_way_arrow(p,at,Ui.MINT)
				"market":
					_ring(at,INTERACT_RADIUS,Ui.LAVENDER)
					draw_colored_polygon(PackedVector2Array([at+Vector2(0,-20),at+Vector2(13,-6),at+Vector2(0,20),at+Vector2(-13,-6)]),Ui.GOLD)
					if p.distance_to(at)<=150:_world_prompt(at,Ui.action("interact_world")+" · "+Ui.lang("Market","Обмен"),Ui.LAVENDER)
	if GameManager.game_state=="fight":
		var pattern:String=host.wave_manager.active_surge_pattern()
		if pattern!="":
			# Player-local double chevrons point toward the warned flank(s),
			# including a genuinely two-direction Hard pincer.
			var at:Vector2=host.player.global_position-CENTER
			var sides:Array=[-1,1] if pattern=="pincer" else ([-1] if pattern=="west" else [1])
			for side in sides:
				for distance in [76.0,95.0]:
					var tip:=at+Vector2(float(side)*distance,0)
					draw_polyline(PackedVector2Array([tip+Vector2(-float(side)*10,-10),tip,tip+Vector2(-float(side)*10,10)]),Ui.WARN,3.0,true)
	if GameManager.game_state=="fight":
		var local:Vector2=host.player.global_position-CENTER
		if active_shrine>=0 and daring.state!="active":_world_prompt(map.shrines[active_shrine],str(int(dwell/3.0*100))+"%",Ui.MINT)
		elif map.id=="foundry" and local.distance_to(map.valve)<=INTERACT_RADIUS:_world_prompt(map.valve,Ui.action("interact_world")+" · "+Ui.lang("Quench","Охладить"),Ui.GOLD)
		elif secret_revealed and not secret_claimed and local.distance_to(map.secret)<=INTERACT_RADIUS:_world_prompt(map.secret,Ui.action("interact_world")+" · "+Ui.lang("Relic","Реликвия"),Ui.LAVENDER)
	if GameManager.game_state=="fight" and host.wave_manager.clearing:
		var target:Vector2=host.wave_manager.clear_target_position()
		var local:Vector2=host.player.global_position-CENTER
		if target.is_finite() and host.player.global_position.distance_to(target)>150:
			var direction:Vector2=local.direction_to(target-CENTER)
			var tip:Vector2=local+direction*92.0
			var side:Vector2=direction.orthogonal()
			draw_polyline(PackedVector2Array([tip-direction*12.0+side*7.0,tip,tip-direction*12.0-side*7.0]),Ui.GOLD,2.0,true)
	if map.id=="foundry":
		_ring(map.valve,45,Ui.MINT if suppression>0 else Ui.WARN)
		if can_earn_valve_credit(): _ring(map.valve,INTERACT_RADIUS,Ui.GOLD)
		_marker("valve_quenched" if suppression>0 else "valve",map.valve)
		if suppression<=0 and GameManager.game_state=="fight" and fmod(clock,9.0)>=4.8:
			for x in [-235,235]:
				draw_rect(Rect2(x-45,-620,90,1240),Color(1.0,0.36,0.06,0.32 if fmod(clock,9.0)>=6.5 else 0.15))
				var edge:=Ui.WARN if fmod(clock,9.0)>=6.5 else Ui.GOLD
				draw_line(Vector2(x-45,-620),Vector2(x-45,620),edge,2,true)
				draw_line(Vector2(x+45,-620),Vector2(x+45,620),edge,2,true)
	# Even before discovery, a deliberately unusual inlay hints at the secret.
	var s: Vector2=map.secret
	if not secret_claimed:
		if secret_revealed: _ring(s,30,Ui.LAVENDER)
		_marker("relic" if secret_revealed else "inlay",s,48.0 if secret_revealed else 32.0)
		if secret_revealed and GameManager.game_state=="fight":
			var player_local:Vector2=host.player.global_position-CENTER
			if player_local.distance_to(s)>INTERACT_RADIUS:
				var direction:Vector2=player_local.direction_to(s)
				var tip:Vector2=player_local+direction*103.0
				var tangent:Vector2=direction.orthogonal()
				# Hollow violet arrow only after actual reveal; distinct from
				# solid gold altar and red danger cues. No hidden target hint.
				draw_polyline(PackedVector2Array([tip-direction*12.0+tangent*8.0,tip,tip-direction*12.0-tangent*8.0]),Ui.LAVENDER,2.0,true)
