extends Node
## Native layout/visibility/motion proof, not a gameplay screenshot or a
## performance benchmark. No provider, gameplay or global RNG consumption.
const Hero:=preload("res://scripts/ui/TitleComposition.gd")
const Ritual:=preload("res://scripts/ui/PrayerRitualArt.gd")
const Ui:=preload("res://scripts/ui/Ui.gd")
var checks:=0
var failures:=0
func check(ok:bool,what:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+what)
	if not ok:failures+=1
func frames(n:=3)->void:
	for i in n:await get_tree().process_frame
func _ready()->void:_run.call_deferred()
func _run()->void:
	for size in [Vector2(1280,720),Vector2(1920,1080),Vector2(1024,768),Vector2(3440,1440),Vector2(720,1280)]:
		var fit:=Hero.fitted_rect(size)
		check(fit.grow(0.01).encloses(Rect2(Vector2.ZERO,size)),"aspect fill covers "+str(size))
		check(is_equal_approx(fit.size.x/fit.size.y,1280.0/720.0),"composition preserves aspect "+str(size))
	check(Hero.fitted_rect(Vector2(1280,720))==Rect2(0,0,1280,720),"logical-size composition exact")
	get_tree().root.size=Vector2i(1280,720)
	seed(13955)
	var first:=randi()
	var art:=Hero.new()
	add_child(art)
	art.size=Vector2(1280,720)
	await frames(4)
	check(art.mouse_filter==Control.MOUSE_FILTER_IGNORE and art._atmosphere.mouse_filter==Control.MOUSE_FILTER_IGNORE,"art cannot consume UI clicks")
	check(art.is_processing(),"visible title atmosphere updates")
	art.set_reduced_motion(true)
	await frames(4)
	check(not art.is_processing() and art._atmosphere.elapsed==0.0,"reduced motion is static")
	art.set_reduced_motion(false)
	art.set_animation_active(false)
	await frames(3)
	check(not art.is_processing(),"owner can stop hidden title animation")
	art.set_animation_active(true)
	art.hide()
	await frames(2)
	check(not art.is_processing(),"hidden art stops redraw processing")
	art.show()
	await frames(3)
	check(art.is_processing(),"shown art resumes atmosphere")
	art.set_emphasis(0.42)
	check(is_equal_approx(art.emphasis,0.42) and is_equal_approx(art._atmosphere.emphasis,0.42),"selection emphasis dims both drawing layers")
	art.set_emphasis(5.0)
	check(art.emphasis==1.0,"emphasis safely bounded")
	var ritual:=Ritual.new()
	add_child(ritual)
	check(not ritual.is_ritual_active() and not ritual.is_processing() and not ritual.visible,"no ritual art during inactive phase")
	for phase in ["composing","checking","upgrading"]:
		ritual.set_phase(phase)
		await frames(2)
		check(ritual.is_ritual_active() and ritual.visible and ritual.is_processing() and ritual.ritual_phase==phase,"actual "+phase+" visual phase")
		ritual.set_reduced_motion(true)
		check(not ritual.is_processing() and ritual._time==0.0,"static actual "+phase+" in reduced motion")
		ritual.set_reduced_motion(false)
	Ui.large=true
	ritual.refresh_size()
	check(ritual.custom_minimum_size==Vector2(180,120),"150% ritual size")
	ritual.set_phase("offer")
	check(not ritual.is_ritual_active() and not ritual.visible and not ritual.is_processing(),"no fake waiting after actual offer")
	Ui.large=false
	ritual.refresh_size()
	check(ritual.custom_minimum_size==Vector2(144,96),"100% ritual size")
	var second:=randi()
	seed(13955)
	check(first==randi() and second==randi(),"title and ritual visual RNG do not consume global stream")
	art.queue_free()
	ritual.queue_free()
	await frames(3)
	print("RESULT title art checks=",checks," failures=",failures)
	get_tree().quit(1 if failures else 0)
