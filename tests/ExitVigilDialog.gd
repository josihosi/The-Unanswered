extends Node
## Native UI fixture; sends synthetic keyboard input to the actual modal.
## Captures callbacks instead of quitting or abandoning a real run.
const Dialog:=preload("res://scripts/ui/ExitVigilDialog.gd")
const Ui:=preload("res://scripts/ui/Ui.gd")
var dialog
var prior:Button
var checks:=0
var failures:=0
var confirmed:=[]
var canceled:=[]
var leaked_e:=0
var mode:=""
func check(ok:bool,msg:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+mode+" "+msg)
	if not ok:failures+=1
func frames(n:=3)->void:
	for i in n:await get_tree().process_frame
func native_key(code:int)->void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.keycode=code
	e.pressed=true
	Input.parse_input_event(e)
	await frames(2)
	e=e.duplicate()
	e.pressed=false
	Input.parse_input_event(e)
	await frames(3)
func on_confirm(kind:String)->void:
	confirmed.append([kind,get_tree().paused])
func on_cancel(kind:String)->void:
	canceled.append([kind,get_tree().paused])
func _input(e:InputEvent)->void:
	if e is InputEventKey and e.pressed and e.physical_keycode==KEY_E:
		leaked_e+=1
func verify_layout()->void:
	var viewport:=get_viewport().get_visible_rect()
	var box:Rect2=dialog.panel.get_global_rect()
	check(viewport.grow(1).encloses(box),"modal fully contained in 1280×720")
	var items:Array=[dialog.title_label,dialog.body_label,dialog.keep_button,dialog.abandon_button]
	for i in items.size():
		var a:Control=items[i]
		var ar:=a.get_global_rect()
		check(a.is_visible_in_tree() and box.grow(1).encloses(ar) and ar.size.x>0 and ar.size.y>0,"visible contained "+str(a.name))
		for j in range(i+1,items.size()):
			var br:Rect2=items[j].get_global_rect()
			check(not ar.intersects(br),"non-overlap "+str(a.name)+"/"+str(items[j].name))
func _ready()->void:_run.call_deferred()
func _run()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	get_tree().root.size=Vector2i(1280,720)
	prior=Button.new()
	prior.text="Underlying resume"
	add_child(prior)
	prior.position=Vector2(20,20)
	dialog=Dialog.new()
	add_child(dialog)
	await frames(4)
	for language in ["en","ru"]:
		Ui.language=language
		for large in [false,true]:
			Ui.large=large
			mode=language+" "+("150%" if large else "100%")
			get_tree().paused=false
			prior.grab_focus()
			await frames(2)
			check(not dialog.request("invalid",on_confirm),"invalid action leaves game unpaused")
			check(dialog.request("realms",on_confirm,false,on_cancel),"return opens confirmation")
			await frames(5)
			check(dialog.is_open() and get_tree().paused and get_viewport().gui_get_focus_owner()==dialog.keep_button,"safe Keep playing default focused while modal pauses")
			verify_layout()
			var old_leaks:=leaked_e
			await native_key(KEY_E)
			check(leaked_e==old_leaks and dialog.is_open(),"gameplay hotkey intercepted while modal")
			var old_confirm:=confirmed.size()
			await native_key(KEY_ESCAPE)
			check(not dialog.is_open() and not get_tree().paused and get_viewport().gui_get_focus_owner()==prior and confirmed.size()==old_confirm,"Escape cancels, restores unpaused and old focus")
			check(canceled.back()==["realms",false],"cancel callback records prior pause state")
			get_tree().paused=true
			prior.grab_focus()
			check(dialog.request("quit",on_confirm,true,on_cancel),"exit opens confirmation from paused state")
			await frames(5)
			check(dialog.body_label.text.contains("\n") and get_viewport().gui_get_focus_owner()==dialog.keep_button,"pending prayer adds cost caution; safe focus")
			verify_layout()
			check(not dialog.request("realms",on_confirm),"second close request cannot replace existing action")
			await native_key(KEY_TAB)
			check(dialog.is_open() and get_viewport().gui_get_focus_owner()==dialog.abandon_button,"Tab explicitly reaches abandon")
			await native_key(KEY_TAB)
			check(get_viewport().gui_get_focus_owner()==dialog.keep_button,"focus trap cycles only modal controls")
			await native_key(KEY_ENTER)
			check(not dialog.is_open() and get_tree().paused and confirmed.size()==old_confirm,"Enter on safe default cancels and preserves original paused state")
			check(canceled.back()==["quit",true],"paused cancel retains pause")
			check(dialog.request("quit",on_confirm,true,on_cancel),"can request again")
			await frames(3)
			await native_key(KEY_TAB)
			await native_key(KEY_ENTER)
			check(not dialog.is_open() and confirmed.size()==old_confirm+1 and confirmed.back()==["quit",true],"explicit abandon confirms once while world stays paused for owner retirement")
			get_tree().paused=false
			# The other destructive route uses the same modal/callback contract.
			check(dialog.request("realms",on_confirm,false,on_cancel),"return opens again")
			await frames(3)
			await native_key(KEY_TAB)
			await native_key(KEY_ENTER)
			check(not dialog.is_open() and confirmed.size()==old_confirm+2 and confirmed.back()==["realms",true],"explicit return confirms exactly once with correct action")
			get_tree().paused=false
	Ui.language="en"
	Ui.large=false
	print("RESULT exit vigil dialog checks=",checks," failures=",failures)
	get_tree().quit(1 if failures else 0)
