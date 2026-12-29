extends Node2D
## One bounded world canvas for actual campaign presentation receipts.
## No simulation RNG, damage, clocks or gameplay mutation. Guardian death
## can finish its visual lifetime after GameObjects are retired.
const LIMIT:=24
const PALETTE:={"neutral":Color("efd49c"),"venom":Color("abd67d"),"storm":Color("a7d7f0"),"ember":Color("ffad75"),"guard":Color("a9e5d7"),"echo":Color("d9a8f3"),"guardian":Color("fff0c1")}
const INK:=Color("171629")
var marks:Array=[]
var _by_key:Dictionary={}
const CODES:={"hit":1,"fall":2,"elite_fall":3,"echo_fall":4,"guardian_arrive":5,"guardian_fall":6}
var run:=-1
var wave:=-1
var peak_count:=0

func _ready()->void:
	add_to_group("campaign_combat_fx")
	z_index=2
	set_process(false)

func begin(current_run:int,current_wave:int)->void:
	marks.clear()
	_by_key.clear()
	run=current_run
	wave=current_wave
	peak_count=0
	queue_redraw()
	set_process(false)

func leave(keep_guardian:bool)->void:
	marks=marks.filter(func(row):return keep_guardian and row.kind=="guardian_fall")
	_by_key.clear()
	for row in marks:_by_key[row.token]=row
	wave=-1
	if not keep_guardian:run=-1
	set_process(not marks.is_empty())
	queue_redraw()

func _accept(generation:int)->bool:
	return GameManager.fidelity_mode and run==GameManager.run_id and wave==generation and GameManager.live(generation)

func _add(kind:String,at:Vector2,key:int,family:String,priority:int,duration:float,extent:float)->bool:
	if not at.is_finite():return false
	# Existing marks coalesce per physical enemy/kind to avoid six slots
	# generating six explosions on the same target in the same volley.
	var token:=Vector2i(CODES[kind],key)
	if _by_key.has(token):
		var row:Dictionary=_by_key[token]
		if kind!="hit" or row.elapsed<0.08:return false
		# Refresh one existing physical target mark rather than stack
		# another canvas item or scan all marks on every received hit.
		row.at=at
		row.family=family
		row.elapsed=0.0
		row.duration=duration
		row.extent=extent
		queue_redraw()
		return true
	if marks.size()>=LIMIT:
		var candidate:=-1
		for i in marks.size():
			var old:Dictionary=marks[i]
			if old.priority>priority:continue
			if candidate<0 or old.priority<marks[candidate].priority or (old.priority==marks[candidate].priority and old.elapsed>marks[candidate].elapsed):candidate=i
		if candidate<0:return false
		_by_key.erase(marks[candidate].token)
		marks.remove_at(candidate)
	var row:Dictionary={"kind":kind,"at":at,"key":key,"token":token,"family":family,"priority":priority,"elapsed":0.0,"duration":duration,"extent":extent}
	marks.append(row)
	_by_key[token]=row
	peak_count=maxi(peak_count,marks.size())
	set_process(true)
	queue_redraw()
	return true

func payment(generation:int,event:Dictionary,family:String)->bool:
	if not _accept(generation) or event.get("kind")!="payment" or float(event.get("amount",0))<=0 or event.get("killed",false) or int(event.get("target",0))<=0:return false
	if not event.get("pos",null) is Vector2:return false
	var enemy=GameManager.enemies.get(event.target)
	if not is_instance_valid(enemy) or enemy.generation!=generation or not enemy.targetable():return false
	return _add("hit",event.pos,event.target,family,0,0.16,30.0 if enemy.is_boss else 18.0)

func defeat(generation:int,receipt:Dictionary,echo:bool=false)->bool:
	if not _accept(generation) or not receipt.get("accepted",false) or not receipt.get("killed",false) or float(receipt.get("applied",0))<=0 or int(receipt.get("serial",0))<=0:return false
	if not receipt.get("position",null) is Vector2:return false
	var boss:bool=receipt.get("boss",false)
	var elite:bool=receipt.get("silhouette","")=="elite"
	var kind:="guardian_fall" if boss else ("echo_fall" if echo else ("elite_fall" if elite else "fall"))
	return _add(kind,receipt.position,receipt.serial,"guardian" if boss else ("echo" if echo else "neutral"),3 if boss else (2 if elite else 1),0.72 if boss else (0.44 if elite else 0.26),49.0 if boss else (25.0 if elite else 17.0))

func guardian_arrival(generation:int,enemy)->bool:
	if not _accept(generation) or not is_instance_valid(enemy) or not enemy.is_boss or not enemy.targetable() or enemy.generation!=generation:return false
	return _add("guardian_arrive",enemy.global_position,enemy.serial,"guardian",3,0.48,46.0)

func _process(delta:float)->void:
	for i in range(marks.size()-1,-1,-1):
		var row:Dictionary=marks[i]
		row.elapsed+=delta
		if row.elapsed>=row.duration:
			_by_key.erase(row.token)
			marks.remove_at(i)
	queue_redraw()
	if marks.is_empty():set_process(false)

func _line(a:Vector2,b:Vector2,color:Color,width:float=1.6)->void:
	draw_line(a,b,Color(INK,color.a*0.9),width+2.6,true)
	draw_line(a,b,color,width,true)

func _diamond(at:Vector2,r:float,color:Color,filled:bool=false)->void:
	var shape:=PackedVector2Array([at+Vector2.UP*r,at+Vector2.RIGHT*r*0.72,at+Vector2.DOWN*r,at+Vector2.LEFT*r*0.72,at+Vector2.UP*r])
	if filled:draw_colored_polygon(shape.slice(0,4),color)
	else:draw_polyline(shape,color,1.8,true)

func _draw_hit(at:Vector2,r:float,family:String,color:Color,p:float,quiet:bool)->void:
	var reach:=r+(0.0 if quiet else 7.0*p)
	# Shape language independent of color; only actual paid impact uses
	# the compiled family. No added attack area, no misleading hazard.
	match family:
		"venom":
			for i in 3:
				var a:=Vector2.from_angle(-PI/2+TAU*i/3.0)*reach
				draw_arc(at+a,3.8,0,TAU,12,color,1.7,true)
		"storm":
			for i in 2:
				var axis:=Vector2.from_angle(PI/4+PI*i)
				var side:=axis.orthogonal()
				var tip:=at+axis*reach
				var points:=PackedVector2Array([tip-side*4,tip+axis*4,tip+axis*3+side*2,tip+axis*8+side*3])
				draw_polyline(points,Color(INK,color.a),4,true)
				draw_polyline(points,color,1.8,true)
		"ember":
			for i in 3:
				var axis:=Vector2.from_angle(-PI/2+TAU*i/3.0)
				var tip:=at+axis*reach
				_diamond(tip,3.6,color,true)
		_:
			for i in 3:
				var axis:=Vector2.from_angle(-PI/2+TAU*i/3.0)
				_line(at+axis*reach,at+axis*(reach+5.0),color)

func _draw()->void:
	var quiet:bool=GameManager.reduced_motion
	for row in marks:
		var p:float=clampf(row.elapsed/row.duration,0,1)
		var c:Color=PALETTE.get(row.family,PALETTE.neutral)
		c.a=clampf((1.0-p)*1.25,0,1)
		var at:Vector2=to_local(row.at)
		var radius:float=row.extent
		if row.kind=="hit":
			_draw_hit(at,radius,row.family,c,p,quiet)
			continue
		var guardian:bool=row.kind.begins_with("guardian")
		var arriving:bool=row.kind=="guardian_arrive"
		var count:int=8 if guardian else (6 if row.kind=="elite_fall" else 4)
		var reach:float=radius+(0.0 if quiet else (17.0*(1.0-p) if arriving else (32.0 if guardian else 17.0)*p))
		# Guardian identity is a broken crown, not a solid danger circle.
		# Echoes have hollow diamonds; elite and ordinary have different
		# fragment counts and silhouette, not only different hue.
		for i in count:
			var axis:=Vector2.from_angle(-PI/2+TAU*i/count)
			var tip:=at+axis*reach
			if guardian:
				_diamond(tip,5.0,c,not arriving and i%2==0)
				_line(tip-axis*9,tip-axis*5,c,2)
			elif row.kind=="echo_fall":
				_diamond(tip,3.5,c,false)
			else:
				_line(tip-axis*3,tip+axis*4,c)
				if row.kind=="elite_fall":_diamond(tip+axis.orthogonal()*5,3,c,true)
		if guardian:
			for i in 4:
				var angle:=TAU*i/4.0
				draw_arc(at,reach-10.0,angle+0.12,angle+0.66,16,c,2,true)
