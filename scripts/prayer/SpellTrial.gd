extends Control
## A disposable practice fight for an immutable offer. This node never receives
## a Grimoire, player inventory, provider, game enemy, or global random stream.
signal dismissed
const Ui := preload("res://scripts/ui/Ui.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const Arena := preload("res://scripts/spells/Battlefield.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
const Balance := preload("res://scripts/spells/SpellBalancer.gd")
const View := preload("res://scripts/spells/SpellView.gd")
const Lines := preload("res://scripts/prayer/DeityLines.gd")
const CampaignAuto:=preload("res://scripts/prayer/CampaignAutomatic.gd")
const PLAYER := preload("res://assets/sprites/player.png")
const TARGET := preload("res://assets/sprites/enemy_light.png")
const HEAVY := preload("res://assets/sprites/enemy_tank.png")
const BOSS := preload("res://assets/sprites/boss_dash.png")
const BALL := preload("res://assets/sprites/enemy_bullet.png")
const FLOOR := Color("20182f")
const LINE := Color("372848")
const DURATION := 1800
var runtime: Runtime
var world: Arena
var view: View
var field := Node2D.new()
var layout := 0
var _checked: Compiler.Compiled
var _seed_value: int
var _speed: float
var _quiet: bool
var _balls := []
var _clock := 0
var _next: Button
var _status: Label
var _values: Label
var _title: Label
var _back: Button
var _closed := false
var _waiting := ""

func _normal_automatic()->bool:
	return GameManager.fidelity_mode and GameManager.book.loadout_mode and not GameManager.book.authored_enabled

func start(checked: Compiler.Compiled, seed_value: int, speed: float, quiet: bool) -> void:
	_checked = checked
	_seed_value = seed_value
	_speed = speed
	_quiet = quiet
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	add_child(field)
	field.texture_filter = TEXTURE_FILTER_NEAREST
	field.draw.connect(_paint)
	field.scale = Vector2.ONE*0.91
	var header := _strip(true)
	var info := Ui.column(header,2)
	_title = Ui.label(info,"",19,Ui.GOLD)
	Ui.label(info,Ui.lang("Practice only · No rewards","Тренировка · Без наград"),14,Ui.MUTED)
	_gap(header)
	_next = Ui.button(header,"ChangeSetup",Ui.lang("Change group","Сменить группу"),advance,"quiet",16)
	Ui.button(header,"ResetTrial",Ui.lang("Reset","Сначала"),restart,"normal",16)
	_back = Ui.button(header,"ExitTrial",Ui.lang("Back to prayer","К молитве")+"    Esc",_dismiss,"gold",16)
	var bottom := _strip(false)
	var controls := Ui.column(bottom,2)
	var keys := "".join(["move_up","move_left","move_down","move_right"].map(func(k):return Ui.action(k)))
	var move := Ui.word("move")+"  "+keys+"    ·    "+(Ui.lang("Automatic prayer","Автоматическая молитва") if _normal_automatic() else Ui.word("aim"))
	Ui.label(controls,move,15,Ui.MUTED)
	_status = Ui.label(controls,"",17,Ui.GOLD)
	_gap(bottom)
	_values = Ui.label(bottom,"",16,Ui.MINT)
	_values.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	restart()
	Ui.focus(_back)

func _strip(top: bool) -> HBoxContainer:
	var panel := PanelContainer.new()
	panel.z_index = 4
	add_child(panel)
	panel.set_anchors_and_offsets_preset(PRESET_TOP_WIDE if top else PRESET_BOTTOM_WIDE)
	panel.grow_vertical = GROW_DIRECTION_END if top else GROW_DIRECTION_BEGIN
	panel.add_theme_stylebox_override("panel",Ui.box(Ui.BG if GameManager.fidelity_mode else Color("170f21"),Ui.EDGE if GameManager.fidelity_mode else LINE,15,0))
	return Ui.row(panel,12)

func _gap(bar: Control) -> void:
	var gap := Control.new()
	gap.size_flags_horizontal = SIZE_EXPAND_FILL
	bar.add_child(gap)

func _dismiss() -> void:
	if not _closed: dismissed.emit()

func advance() -> void:
	if _closed: return
	layout = (layout+1)%4
	restart()

func restart() -> void:
	if _closed: return
	if runtime!=null: runtime.stop()
	if view!=null:
		field.remove_child(view)
		view.queue_free()
	world = Arena.new()
	world.run_seed = _seed_value
	world.hp = 72
	var rules: Array = _checked.data.effective.rules
	if layout==0 and rules.any(func(r):return r.get("condition","")=="healthy"): world.hp = world.max_hp
	if layout==2 and rules.any(func(r):return r.get("condition","")=="half_hp"): world.hp = world.max_hp*0.5
	_waiting = ""
	if layout==3: world.caster.x = Arena.ARENA.end.x-100
	world.before = world.caster
	_clock = 0
	_balls.clear()
	runtime = Runtime.new(_checked,world)
	view = View.new()
	field.add_child(view)
	view.setup(runtime,_quiet)
	var setups := [Ui.lang("Swarm","Рой"),Ui.lang("Column","Колонна"),Ui.lang("Boss","Босс"),Ui.lang("At the wall","У стены")]
	_title.text = Ui.lang("Practice","Тренировка")+" · "+setups[layout] if GameManager.fidelity_mode else Ui.lang("Spell trial","Испытание")+"    /    "+setups[layout]
	if runtime.spell.trigger=="weapon_hit": _title.text += (Ui.lang(" · test hits"," · тестовые попадания") if GameManager.fidelity_mode else Ui.lang(" + test shots"," + выстрелы"))
	var amount: int = [9,6,4,6][layout]
	for i in amount:
		var offset := Vector2.from_angle(i*2.4)*(72.0+18.0*i)
		if layout==1: offset = Vector2(70+65*i,0)
		if layout==2: offset = Vector2(168,0) if i==0 else Vector2.from_angle(i*1.8)*115
		if layout==3: offset = Vector2(68,0) if i==0 else Vector2(-45-30*i,70*(i%3-1))
		var boss := layout==2 and i==0
		var hp := 520.0 if boss else (9.0 if i%3==0 else (48.0 if i%3==1 else 22.0))
		world.add(i+1,world.caster+offset,hp,boss)
		var f: Dictionary = world.foes[i+1]
		if hp>=48: f.silhouette = "tank"
		if i==2: f.hp *= 0.5
		world.facts.append({"kind":"birth","enemy":i+1,"pos":f.pos,"boss":boss})
	for i in 6: world.materials[i+1] = world.caster+Vector2.from_angle(i*1.3)*(36.0+12*i)
	_status_line()
	_redraw()

func handle(event: InputEventKey) -> bool:
	if _closed: return true
	if event.keycode==KEY_ESCAPE:
		_dismiss()
		return true
	if event.is_action_pressed("switch_spell") and runtime.switch_mode():
		_waiting = ""
		_status_line()
		return true
	if event.is_action_pressed("cast_spell"):
		runtime.invoke()
		return true
	# Arrow movement should not move keyboard focus away from the buttons.
	return event.keycode in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]

func stop() -> void:
	if _closed: return
	_closed = true
	set_physics_process(false)
	if runtime!=null: runtime.stop()
	_balls.clear()

func _exit_tree() -> void:
	stop()

func _over() -> bool:
	return runtime.stopped or world.hp<=0 or _clock>=DURATION

func _physics_process(_delta: float) -> void:
	if _closed or runtime==null or _over(): return
	var dir := Input.get_vector("move_left","move_right","move_up","move_down")
	advance_tick(dir,field.get_local_mouse_position()-world.caster)

func _foes() -> void:
	for id in world.foes:
		var f: Dictionary = world.foes[id]
		if f.held or f.stagger: continue
		var toward: Vector2 = world.caster-f.pos
		var heading := Vector2.ZERO
		if toward.length()>f.radius+11 and layout!=1: heading = toward.normalized()
		if f.order!="": heading = f.direction
		var step: Vector2 = heading*(0.50 if f.boss else 0.85)*(1.0-f.slow/100.0)
		var pad := Vector2.ONE*float(f.radius)
		f.pos = (f.pos+step).clamp(Arena.ARENA.position+pad,Arena.ARENA.end-pad).snapped(Vector2.ONE/256)
		if not Arena.contact_order(f.order): continue
		f.contact_time = Arena.contact_clock(f.get("contact_time",0.0),1.0/60.0,world.caster.distance_to(f.pos),f.boss)
		if f.contact_time>=Arena.CONTACT_INTERVAL:
			f.contact_time = 0.0
			var loss := runtime.absorb(f.damage)
			world.hp -= loss
			if loss>0 and world.hp>0: runtime.hurt()

func _volleys() -> void:
	# A visible incoming projectile exercises barriers and interception.
	if _clock%150==18:
		var ball := Balance.Volley.new()
		ball.serial = 4000+_clock
		ball.velocity = Vector2.LEFT*6 if world.caster.x<900 else Vector2.RIGHT*6
		ball.after = world.caster-ball.velocity*42
		ball.damage = 8.0
		_balls.append(ball)
	for ball in _balls:
		ball.before = ball.after
		ball.after += ball.velocity
		ball.remaining -= 1

func advance_tick(direction: Vector2, aim: Vector2) -> void:
	if _closed or _over(): return
	runtime.before_movement()
	if runtime.stopped:
		_status_line()
		return
	world.before = world.caster
	if not direction.is_zero_approx():
		world.heading = direction.normalized()
		world.move_owner(world.caster+world.heading*_speed/60.0)
	runtime.move_player()
	_foes()
	if _normal_automatic():
		world.focus=CampaignAuto.nearest_focus(world)
		world.aim=world.caster.direction_to(world.focus)
		if world.aim.is_zero_approx():world.aim=world.heading
	else:
		world.focus = world.caster+aim
		world.aim = world.heading if aim.is_zero_approx() else aim.normalized()
	_volleys()
	runtime.resolve_practice(_balls)
	# The isolated practice room has no player bullets. Use the same
	# ordinary attack as the test arena only for a weapon-triggered spell.
	if runtime.spell.trigger=="weapon_hit" and _clock%50==10 and not runtime.stopped:
		var targets := world.pick(world.caster,240,1)
		if not targets.is_empty(): runtime.weapon_hit(world.hit(-targets[0],14,0,0,"gun"))
	_balls = _balls.filter(func(ball):return not ball.done and ball.remaining>0)
	for event in runtime.events:
		if event.kind=="cast": _waiting = ""
		if event.kind=="waiting": _waiting = event.get("condition","target")
	world.hp = maxf(0,world.hp)
	view.consume()
	_clock += 1
	_status_line()
	_redraw()

func _status_line() -> void:
	var mode := ""
	if runtime.spell.choice.get("mode")=="manual":
		mode = "AB"[runtime.manual-1]+"   "+Ui.action("switch_spell")+" ↔    "
	var left := maxi(0,runtime.ready_at-runtime.tick-1)
	var message := Ui.lang("Ready","Готово") if left==0 else Ui.seconds(left)
	if _waiting!="":
		var condition := Ui.lang("a valid target","подходящая цель") if _waiting=="target" else Lines._guard(_waiting)
		message = Ui.lang("Needs ","Требуется ")+condition
	_status.text = mode+Ui.trigger(runtime.spell.trigger)+"    ·    "+message
	if _over(): _status.text = Ui.lang("Trial ended. Reset to try again.","Испытание окончено. Начни снова.")
	if runtime.fault!="": _status.text = Ui.lang("Trial stopped at a safety limit.","Испытание остановлено для безопасности.")
	var totals: Dictionary = runtime.stats
	_values.text = Ui.lang("HP %d    ·    Damage %d    ·    Casts %d","HP %d    ·    Урон %d    ·    Запуски %d")%[ceili(world.hp),totals.damage,totals.casts]
	_values.text += "\n"+Ui.lang("Blocked %d    ·    Healed %.1f    ·    Crystals %d","Блок %d    ·    Лечение %.1f    ·    Кристаллы %d")%[totals.blocked,totals.healing,world.wallet]

	if runtime.spell.bounds.get("barrier",0)>0:
		_values.text += "\n"+Ui.lang("Shielded   ·   You %.1f    ·    Companions %.1f","Щит   ·   Ты %.1f    ·    Спутники %.1f")%[runtime.hero_absorbed,runtime.helper_absorbed]

func _redraw() -> void:
	var center := size/2.0
	# Preserve room to see the nearby wall and keep both HUD strips clear.
	var margin := Vector2(518,222)
	var focus := world.caster.clamp(Arena.ARENA.position+margin,Arena.ARENA.end-margin)
	field.position = (center-focus*field.scale).round()
	field.queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Ui.VOID if GameManager.fidelity_mode else Color("0e0b19"))

func _sprite(tex: Texture2D, position_in_map: Vector2, width: int, tint := Color.WHITE) -> void:
	var extent := Vector2.ONE*width
	field.draw_circle(position_in_map+Vector2(0,width*0.37),width*0.37,Color("130e2080"))
	field.draw_texture_rect(tex,Rect2(position_in_map-extent*0.5,extent),false,tint)

func _paint() -> void:
	if world==null or _closed: return
	var floor_color:=Ui.TILE if GameManager.fidelity_mode else FLOOR
	var line_color:=Ui.EDGE.darkened(0.35) if GameManager.fidelity_mode else LINE
	field.draw_rect(Arena.ARENA,floor_color)
	var center := Arena.ARENA.get_center()
	for v in range(-600,601,80):
		field.draw_line(center+Vector2(v,-650),center+Vector2(v,650),line_color)
		field.draw_line(center+Vector2(-650,v),center+Vector2(650,v),line_color)
	field.draw_rect(Arena.ARENA,Ui.GOLD.darkened(0.25) if GameManager.fidelity_mode else Color("a57960"),false,3)
	for point in world.materials.values():
		field.draw_colored_polygon(PackedVector2Array([point+Vector2(0,-7),point+Vector2(5,0),point+Vector2(0,7),point+Vector2(-5,0)]),Ui.LAVENDER)
	for f in world.foes.values():
		if f.held: continue
		var tint := Ui.MINT if f.order=="charm" else (Color("8be2ff") if f.slow>0 else Color.WHITE)
		var radius: float = f.radius
		var icon: Texture2D = BOSS if f.boss else (HEAVY if f.silhouette=="tank" else TARGET)
		if f.order!="transfigure": _sprite(icon,f.pos,roundi(radius*2.5),tint)
		var bar := Rect2(f.pos-Vector2(radius,radius+10),Vector2(radius*2,4))
		field.draw_rect(bar,Color("110d1a"))
		bar.size.x *= f.hp/f.max_hp
		field.draw_rect(bar,Ui.MINT if f.order=="charm" else Ui.WARN)
	_sprite(PLAYER,world.caster,46,Color(1,1,1,0.26) if world.concealed else Color.WHITE)
	field.draw_arc(world.caster,29,world.aim.angle()-0.26,world.aim.angle()+0.26,10,Ui.GOLD,3)
	for ball in _balls: _sprite(BALL,ball.after,16)
