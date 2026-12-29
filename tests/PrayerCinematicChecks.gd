extends Node
const Cine:=preload("res://scripts/ui/PrayerCinematic.gd")
const Ui:=preload("res://scripts/ui/Ui.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)
func _ready()->void:
	var cine:=Cine.new()
	add_child(cine)
	check(cine.mouse_filter==Control.MOUSE_FILTER_IGNORE,"Noninteractive stage")
	check(not cine.visible and not cine.is_processing(),"Inactive at boot")
	var img:=Image.create(16,24,false,Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	var texture:=ImageTexture.create_from_image(img)
	cine.set_phase("composing",texture,"old")
	check(cine.actual_texture==null and cine.reveal_token=="" and cine.visible and cine.is_processing(),"Composing never reuses a candidate")
	cine.set_phase("checking")
	check(cine.actual_texture==null and cine.visible,"Checking without a fabricated silhouette")
	cine.set_phase("checking",texture)
	check(cine.actual_texture==texture,"Actual checking art")
	cine.set_phase("offered",texture,"real_offer")
	check(cine.actual_texture==texture and cine._reveal==0.0,"Actual offer immediate")
	cine._process(0.5)
	var progress:=cine._reveal
	cine.set_phase("offered",texture,"real_offer")
	check(progress>0.0 and cine._reveal==progress,"Same offer does not restart reveal")
	cine.set_phase("offered",texture,"new_offer")
	check(cine._reveal==0.0,"New real offer resets reveal")
	cine.set_reduced_motion(true)
	check(cine._reveal==1.0 and not cine.is_processing() and cine.actual_texture==texture,"Reduced motion immediately shows real result")
	cine.set_phase("failed",texture,"old")
	check(cine.actual_texture==null and cine.reveal_token=="" and not cine.visible and not cine.is_processing(),"Failure clears stale offer")
	cine.set_reduced_motion(false)
	cine.set_phase("composing")
	cine.set_animation_active(false)
	check(not cine.is_processing(),"Owner may stop offscreen processing")
	cine.set_animation_active(true)
	check(cine.is_processing(),"Visible phase resumes")
	for view in [Vector2(640,360),Vector2(380,276),Vector2(320,216),Vector2(600,180),Vector2(180,420)]:
		var fitted:=Cine.fitted_rect(view)
		check(fitted.position.x>=-0.01 and fitted.position.y>=-0.01 and fitted.end.x<=view.x+0.01 and fitted.end.y<=view.y+0.01,"Cinematic remains inside viewport")
		check(is_equal_approx(fitted.size.aspect(),Cine.DESIGN.aspect()),"Art aspect preserved")
	Ui.large=false
	cine.refresh_size()
	check(cine.custom_minimum_size==Vector2(240,276),"Normal stage height")
	Ui.large=true
	cine.refresh_size()
	check(cine.custom_minimum_size==Vector2(240,216),"Large type stage leaves room for controls")
	Ui.large=false
	print("RESULT prayer cinematic checks=",checks," failures=",failures)
	get_tree().quit(1 if failures>0 else 0)
