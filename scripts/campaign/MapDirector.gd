extends Node2D
const Rules := preload("res://scripts/campaign/MapRules.gd")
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
var panel: PanelContainer
var label: Label
var hint: Label
var minimap: Control
var _large_layout:=false

class MiniMap extends Control:
	var director
	func _draw() -> void:
		if director==null or director.map.is_empty(): return
		draw_rect(Rect2(Vector2.ZERO,size),Color("10182a"))
		draw_rect(Rect2(Vector2.ONE,size-Vector2(2,2)),Ui.EDGE,false,1)
		var d=director
		for i in d.map.shrines.size():
			var p: Vector2 = size*(Vector2(d.map.shrines[i])+Vector2(650,650))/1300
			draw_rect(Rect2(p-Vector2(3,3),Vector2(6,6)),Ui.MINT if d.shrine_available(i) else Ui.DIM)
		if GameManager.game_state=="interlude":
			var p:Vector2=size*(d.altar+Vector2(650,650))/1300
			draw_colored_polygon(PackedVector2Array([p+Vector2.UP*5,p+Vector2(4,4),p+Vector2(-4,4)]),Ui.GOLD)
		if d.secret_revealed and not d.secret_claimed:
			var p:Vector2=size*(Vector2(d.map.secret)+Vector2(650,650))/1300
			draw_colored_polygon(PackedVector2Array([p+Vector2.UP*5,p+Vector2.RIGHT*4,p+Vector2.DOWN*5,p+Vector2.LEFT*4]),Ui.LAVENDER)
		if d.map.id=="foundry":
			var p:Vector2=size*(Vector2(d.map.valve)+Vector2(650,650))/1300
			draw_line(p-Vector2(4,0),p+Vector2(4,0),Ui.WARN,2)
			draw_line(p-Vector2(0,4),p+Vector2(0,4),Ui.WARN,2)
		var at: Vector2=size*(d.host.player.global_position-CENTER+Vector2(650,650))/1300
		draw_circle(at,3,Color.WHITE)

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
	panel.offset_left=-268
	panel.offset_right=-12
	panel.offset_top=115
	Ui.surface(panel,Color(Ui.BG,0.93),10)
	var row:=Ui.row(panel,10)
	minimap=MiniMap.new()
	minimap.director=self
	minimap.custom_minimum_size=Vector2(74,74)
	row.add_child(minimap)
	var column:=Ui.column(row,3)
	label=Ui.label(column,"",14,Ui.GOLD,true)
	label.custom_minimum_size.x=144
	hint=Ui.label(column,"",12,Ui.PALE,true)
	hint.custom_minimum_size.x=144
	panel.hide()

func start_run() -> void:
	map=Rules.get_map(GameManager.selected_map)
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
	interlude()
	show()
	panel.show()

func interlude() -> void:
	if map.is_empty(): return
	altar=map.altars[posmod(GameManager.wave,map.altars.size())]
	active_shrine=-1
	dwell=0.0
	status="The altar is open. Approach and press "+Ui.action("interact_world")+"."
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
			captured.append(eligible)
			captured_chapters.append(chapter)
			GameManager.player_stats["materials"]+=12+chapter*3
			active_shrine=-1
			dwell=0.0
			_notice("Shrine consecrated · +%d offerings!"%(12+chapter*3))
			AudioBus.play("level_up")
			if map.id=="cloister" and captured.size()>=2: secret_revealed=true
			if map.id=="observatory" and captured.size()>=3: secret_revealed=true
	_refresh()

func interact() -> bool:
	if map.is_empty(): return false
	var p: Vector2=host.player.global_position-CENTER
	if GameManager.game_state=="interlude" and p.distance_to(altar)<=INTERACT_RADIUS:
		return host.open_altar()
	if GameManager.game_state not in ["fight","interlude"]: return false
	if map.id=="foundry" and p.distance_to(map.valve)<=INTERACT_RADIUS:
		if suppression>0 or clock<valve_ready_at:
			_notice("Valve recharging.")
			_refresh()
			return true
		suppression=11.0
		valve_ready_at=clock+22.0
		secret_revealed=true
		_notice("Conduit cooled. A Cinder Seal glows.")
		AudioBus.play("buy")
		_refresh()
		return true
	if secret_revealed and not secret_claimed and p.distance_to(map.secret)<=INTERACT_RADIUS:
		secret_claimed=true
		GameManager.player_stats["materials"]+=35
		host.player.heal(20)
		_notice("Hidden relic discovered · +35 offerings, +20 health")
		AudioBus.play("level_up")
		_refresh()
		return true
	return false

func _refresh() -> void:
	if map.is_empty(): return
	if _large_layout!=Ui.large:
		_large_layout=Ui.large
		panel.offset_left=-338 if Ui.large else -268
		label.custom_minimum_size.x=200 if Ui.large else 144
		hint.custom_minimum_size.x=200 if Ui.large else 144
		Ui.typeface(label,14,Ui.GOLD,true)
		Ui.typeface(hint,12,Ui.PALE,true)
	label.text=map.name+"  ·  "+str(captured.size())+"/3"
	var p: Vector2=host.player.global_position-CENTER
	var msg:=status if clock<status_until else ""
	if GameManager.game_state=="interlude":
		msg=Ui.action("interact_world")+" · Open altar" if p.distance_to(altar)<=INTERACT_RADIUS else "Walk to the gilded altar."
	elif map.id=="foundry" and fmod(clock,9.0)>4.8 and suppression<=0 and absf(absf(p.x)-235)<65:
		msg="HEAT WARNING · leave the copper lanes"
	elif active_shrine>=0:
		msg="Keep the vigil · %d%%" % int(dwell/3.0*100)
	elif secret_revealed and not secret_claimed and p.distance_to(map.secret)<=INTERACT_RADIUS:
		msg=Ui.action("interact_world")+" · Claim hidden relic"
	elif map.id=="foundry" and p.distance_to(map.valve)<=INTERACT_RADIUS:
		msg="Valve recharging" if suppression>0 or clock<valve_ready_at else Ui.action("interact_world")+" · Quench furnace"
	elif msg.is_empty():
		if secret_revealed and not secret_claimed: msg="Find the violet relic inlay"
		elif captured.size()==3: msg="All shrines consecrated"
		elif floori(float(maxi(0,GameManager.wave-1))/5.0) in captured_chapters: msg="Next shrine opens next chapter"
		else: msg="Hold a shrine for 3 seconds" if map.id!="observatory" else "Follow the active star"
		if map.id=="foundry" and fmod(clock,9.0)>4.8 and suppression<=0: msg="HEAT WARNING · leave the copper lanes"
	hint.text=msg
	minimap.queue_redraw()
	queue_redraw()

func _ring(p: Vector2,r: float,c: Color) -> void:
	draw_circle(p,r,Color(c,0.07))
	draw_arc(p,r,0,TAU,60,c,2,true)

func _marker(key: String,p: Vector2,side: float=48.0) -> void:
	var texture:Texture2D=MARKERS.get(key)
	if texture!=null:
		var extent:=Vector2.ONE*side
		draw_texture_rect(texture,Rect2(p-extent*0.5,extent),false)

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
	if GameManager.game_state=="interlude":
		_ring(altar,INTERACT_RADIUS,c)
		_marker("altar",altar)
	if map.id=="foundry":
		_ring(map.valve,45,Ui.MINT if suppression>0 else Ui.WARN)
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
