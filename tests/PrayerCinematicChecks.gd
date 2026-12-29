extends Node
const Cine:=preload("res://scripts/ui/PrayerCinematic.gd")
const Ui:=preload("res://scripts/ui/Ui.gd")
const Facts:=preload("res://scripts/prayer/PrayerRitualFacts.gd")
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
	check(cine.ingredients.stage=="unknown" and cine.ingredients.carrier=="" and cine.ingredients.effect=="","Unknown opening has no invented facts")
	var proposed:=Facts.proposed([{"actor":"familiar","motion":"seek","foes":[],"hero":"nothing"},{"actor":"projectile","motion":"fly","foes":["poison"],"hero":"nothing"}],"auto")
	check(proposed.stage=="proposed" and proposed.carrier=="multi" and proposed.motion=="seek" and proposed.effect=="venom" and proposed.cooldown==0,"Closed priced proposal categories, no invented timing")
	cine.set_ingredients(proposed)
	check(cine.ingredients.stage=="proposed" and cine.ingredients.effect=="venom" and cine._forge_age==0.0,"Actual proposal illuminates known sigils")
	cine._process(0.5)
	var forge_progress:=cine._forge_age
	var chamber_clock:=cine._time
	cine.set_ingredients(proposed)
	check(cine._forge_age==forge_progress,"Identical proposed facts never restart formation")
	cine.set_ingredients({"stage":"proposed","carrier":"untrusted string","motion":"orbit","effect":"raw provider words"})
	check(cine.ingredients.carrier=="" and cine.ingredients.effect=="" and cine.ingredients.motion=="orbit","Only closed eligible category visible")
	cine.set_ingredients(proposed)
	cine.set_phase("checking")
	check(cine.actual_texture==null and cine.visible,"Checking without a fabricated silhouette")
	cine.set_phase("checking",texture)
	check(cine.actual_texture==texture and cine._time>=chamber_clock,"Actual checking art while chamber clock continues")
	var graph={"cast":{"trigger":"auto","cooldown":90},"bodies":[{"kind":"shot","path":{"kind":"line"}}],"payloads":[{"element":"venom","effects":[{"kind":"burn","value":2}]}],"rules":[]}
	var checked:=Facts.from_graph(graph,"checking")
	check(checked.stage=="checking" and checked.carrier=="projectile" and checked.effect=="venom" and checked.cooldown==90,"Canonical actual graph classifies venom and real timing")
	var anchored:Dictionary={"bodies":[{"kind":"zone","path":{"kind":"fixed"}}],"rules":[{"source":0,"actions":[{"kind":"create","body":1,"frame":"owner"}]}]}
	check(Facts.from_graph(anchored,"tested").motion=="follow","Actual owner-frame field is not described as stationary")
	anchored.rules.clear()
	check(Facts.from_graph(anchored,"proposed").motion=="","Incomplete fixed-path declaration does not invent an anchor")
	cine.set_ingredients(checked)
	check(cine.ingredients.carrier=="projectile" and cine.ingredients.effect=="venom","Actual checking replacement overwrites provisional facts")
	cine._process(0.3)
	var before_tested:=cine._time
	cine.set_phase("tested",texture)
	cine.set_ingredients(Facts.from_graph(graph,"tested"))
	check(cine.ritual_phase=="tested" and cine.ingredients.stage=="tested" and cine.actual_texture==texture and cine._time==before_tested and cine._reveal==0.0,"Genuine tested candidate, no final reveal or restart")
	cine.set_phase("offered",texture,"real_offer")
	cine.set_ingredients(Facts.from_graph(graph,"offered"))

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
	check(cine.ingredients.stage=="unknown" and cine.ingredients.carrier=="" and cine.ingredients.motion=="" and cine.ingredients.effect=="","Failure retires all prior ingredient claims")
	var mixed:=Facts.from_graph({"bodies":[{"kind":"actor","path":{"kind":"follow"}}],"payloads":[{"element":"storm","effects":[{"kind":"damage"}]},{"element":"venom","effects":[{"kind":"burn"}]}]},"tested")
	check(mixed.effect=="mixed" and "venom" in mixed.effects and "shock" in mixed.effects,"Actual mixed elements retain both identities")
	cine.set_ingredients({"stage":"unknown","carrier":"familiar","motion":"seek","effect":"damage"})
	check(cine.ingredients.carrier=="" and cine.ingredients.motion=="" and cine.ingredients.effect=="","Unknown stage ignores forged or stale category hints")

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
