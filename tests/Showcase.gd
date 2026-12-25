extends Node
## F6 or launch tests/Showcase.tscn with a graphical display. Records rendered
## samples of the same production arena path and scheduled inputs as check A.
## This scene never calls the network. Excluded from every release build.
const CASES := {
	"P01":[100,"Spiral pierce"], "P02/false":[84,"Carry, cloud and release"],
	"P03":[82,"Trail from a burning enemy"], "P04":[43,"Splitting shards"],
	"P05/true":[67,"Homing rebound"], "P06":[34,"Swept blade"],
	"P07/false":[108,"A garden from two defeats"], "P08":[111,"Pull, then two fronts"],
	"P09":[160,"Echo of the previous cast"], "P10":[114,"Third ring stun"],
	"P11/loop":[186,"Branching web"], "P11/cut":[180,"Sever the branch at 150"],
	"P11/last":[180,"Ignite newest first"], "P12":[77,"Mark on the way out"],
	"P13/false":[115,"Two moving anchors"], "P14/false":[154,"Healing on return"],
	"P15":[136,"Two spectral allies"], "P16":[64,"Persistent lightning"],
	"P17/pair":[63,"Paired gates"], "P18/three":[90,"Catch, charge and burst"],
	"P19":[125,"Feathers become birds"], "P20/false":[143,"Spirits exchange roles"],
	"P21/two":[57,"Shared damage"], "P22":[134,"Retrace the orbit"],
	"P23/trio":[63,"Three voices at once"]
}
const DIR := "res://.godot/arena-replay/"
var root: Window
var main
var game
var process_frame: Signal
var physics_frame: Signal
var badge: Label
var summary: FileAccess
var failed := 0
var shown := 0

func _ready() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
		printerr("FAIL ", label)
		summary.store_line("FAIL "+label)
		summary.flush()

func witness(label: String, digest: String) -> void:
	summary.store_line("TRACE "+label+" "+digest.left(16))
	summary.flush()

func _run() -> void:
	if DisplayServer.get_name()=="headless":
		push_error("Showcase requires a real display")
		get_tree().quit(1)
		return
	root = get_tree().root
	game = root.get_node("GameManager")
	process_frame = get_tree().process_frame
	physics_frame = get_tree().physics_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	summary = FileAccess.open(DIR+"witness.txt", FileAccess.WRITE)
	summary.store_line("Offline native test transport | "+RenderingServer.get_video_adapter_name()+
		" | "+RenderingServer.get_current_rendering_method()+" | "+str(root.get_visible_rect().size))
	summary.flush()
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	get_tree().current_scene = main
	await process_frame
	await process_frame
	await _save("title",true)
	var overlay := CanvasLayer.new()
	overlay.layer = 32
	add_child(overlay)
	badge = Label.new()
	overlay.add_child(badge)
	badge.position = Vector2(25,85)
	badge.add_theme_font_size_override("font_size",16)
	badge.add_theme_color_override("font_color", Color("b8d7ee"))
	badge.add_theme_color_override("font_outline_color", Color("17192b"))
	badge.add_theme_constant_override("outline_size",5)
	for suite in ["FirstSpells","MovingShots","Fields","Control","Descendants","Links","History"]:
		var test = load("res://tests/"+suite+".gd").new()
		if not await test.run(self):
			check(false,suite+" aborted")
			break
	check(shown==CASES.size(),"one sample per required case and cut/counter")
	summary.store_line("END shows=%d failures=%d"%[shown,failed])
	summary.close()
	get_tree().quit(int(failed!=0))

func preview(a) -> void:
	badge.hide()
	if a.name not in ["P02/false","P11/loop","P11/last","P21/two","P20/false","P04"]: return
	await process_frame
	await process_frame
	await _save("offer-"+a.name.replace("/","-"),true)

func capture(a) -> void:
	if not CASES.has(a.name): return
	var tick: int = a.rt.tick
	if tick > CASES[a.name][0] or tick%3: return
	if tick == 0: shown += 1
	badge.show()
	badge.text = "OFFLINE TEST    /    %s     %s    ·    %03d t" % [a.name.left(3),CASES[a.name][1],tick]
	await _save(a.name.replace("/","-")+"-%03d"%tick,false)

func _save(stem: String, lossless: bool) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var err := img.save_png(DIR+stem+".png") if lossless else img.save_jpg(DIR+stem+".jpg",0.95)
	check(err==OK,stem+" saved")
	await process_frame
