extends Node
## Pure geometry + seed isolation; no gameplay, files, saves or rendering.
const Layouts:=preload("res://scripts/campaign/RealmLayouts.gd")
const Rules:=preload("res://scripts/campaign/MapRules.gd")
const INTERACT:=92.0
const SHRINE:=72.0
const PLINTH:=94.0
const PLAYER_LIMIT:=632.0
var checks:=0
var failures:=0
func check(ok:bool,what:String)->void:
	checks+=1
	if ok:print("PASS "+what)
	if not ok:
		failures+=1
		push_error(what)
func _ready()->void:
	var seen_ids:={}
	var minimum_pair:=INF
	var largest_anchor:=0.0
	var foundry_minimum:=INF
	for base in Rules.MAPS:
		var id:String=base.id
		var original:Dictionary=base.duplicate(true)
		var variants:={}
		for run_seed in [-2147483648,-3,-2,-1,0,1,2,3,2147483647,2782374333]:
			var r:=Layouts.resolve(base,run_seed)
			check(r==Layouts.resolve(base,run_seed),"same seed repeats "+id+" "+str(run_seed))
			variants[r.layout_id]=r
			for key in ["id","name","difficulty","desc","scale","palette"]:
				check(r[key]==base[key],"metadata preserved "+id+" "+key)
			check(r.altars[0]==base.altars[0] and r.altars.size()==3 and r.shrines.size()==3,"first altar and anchor counts "+id)
			check(base==original,"canonical map unchanged "+id)
			var clone:=Layouts.resolve(base,run_seed)
			clone.palette[0]="changed"
			clone.shrines[0]=Vector2.ZERO
			clone.altars[1]=Vector2.ZERO
			clone.layout_paths[0][0]=Vector2.ZERO
			check(Layouts.resolve(base,run_seed)==r and base==original,"deep metadata and layout copy "+id)
		check(variants.size()==3,"three seed-selectable variants "+id)
		for r in variants.values():
			check(not seen_ids.has(r.layout_id),"unique layout ID "+r.layout_id)
			seen_ids[r.layout_id]=true
			var points:Array=r.shrines.duplicate()
			points.append_array(r.altars)
			points.append(r.secret)
			if id=="foundry":
				points.append(r.valve)
				check(r.valve==base.valve and r.valve==Vector2(-235,-385),"fixed real Foundry valve")
				var safe:Vector2=r.valve+Vector2(68,0)
				check(safe.distance_to(r.valve)<=INTERACT and abs(abs(safe.x)-235)>=45+18,"reachable valve from safe land without hot-lane damage")
				for shrine in r.shrines:
					var clearance:float=absf(absf(shrine.x)-235.0)-45.0
					foundry_minimum=minf(foundry_minimum,clearance)
					check(clearance>=PLINTH and clearance>=SHRINE+18,"entire shrine/well plus player clearance outside hot strip")
				for point in r.altars+[r.secret]:
					check(absf(absf(point.x)-235.0)-45.0>=INTERACT,"altar/revealed seal circle clears hot strip")
			for i in points.size():
				var p:Vector2=points[i]
				largest_anchor=maxf(largest_anchor,maxf(absf(p.x),absf(p.y)))
				check(absf(p.x)+PLINTH<=PLAYER_LIMIT and absf(p.y)+PLINTH<=PLAYER_LIMIT,"symbol and interaction remain inside traversal field "+r.layout_id)
				var projection:=preload("res://scripts/campaign/MapDirector.gd").MiniMap.project(p,68.0)
				check(projection.x>=6.0 and projection.y>=6.0 and projection.x<=62.0 and projection.y<=62.0,"entire optional minimap marker visible "+r.layout_id)
				for j in range(i+1,points.size()):
					var d:float=p.distance_to(points[j])
					minimum_pair=minf(minimum_pair,d)
					check(d>=2*INTERACT and projection.distance_to(preload("res://scripts/campaign/MapDirector.gd").MiniMap.project(points[j],68.0))>=9.0,"distinct non-overlapping world/minimap targets "+r.layout_id)
			for path in r.layout_paths:
				check(path.size()>=2,"authored route decoration "+r.layout_id)
				for point in path:
					check(absf(point.x)<=620 and absf(point.y)<=620,"route inside world field")
			if id=="observatory":
				check(r.layout_paths[0][0]==r.shrines[0] and r.layout_paths[0][1]==r.shrines[1] and r.layout_paths[0][2]==r.shrines[2],"constellation reflects actual selected stars")
			# Slowest innate pilgrim still reaches the opening objective with
			# 3-second dwell comfortably within the observatory 11s star cycle.
			check(r.altars[0].distance_to(r.shrines[0])/165.0+3.0<11.0,"first shrine accessible with slowest base pilgrim")
		check(base==original,"no canonical mutations after test "+id)
	check(seen_ids.size()==9,"all nine layouts")
	seed(92157)
	var first:=randi()
	for base in Rules.MAPS:
		for i in 12: Layouts.resolve(base,i)
	var second:=randi()
	seed(92157)
	check(first==randi() and second==randi(),"layout selection consumes no global RNG")
	print("RESULT realm layouts=",seen_ids.size()," checks=",checks," failures=",failures," minimum_anchor_distance=",minimum_pair," largest_anchor=",largest_anchor," foundry_clearance=",foundry_minimum)
	get_tree().quit(1 if failures else 0)
